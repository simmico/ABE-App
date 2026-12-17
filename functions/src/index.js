import crypto from 'node:crypto';
import { onRequest, onCall, HttpsError } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { defineSecret } from 'firebase-functions/params';
import { initializeApp, getApps } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';

import {
  AppointmentNotificationDispatcher,
  ScheduledReminderJob,
} from './notifications/reminderDispatcher.js';
import { PaymentWebhookProcessor } from './webhooks/paymentWebhookProcessor.js';
import { PublicOnboardingHandlers } from './publicApi/onboardingHandlers.js';
import { BookingLifecycleService } from './booking/bookingLifecycleHandlers.js';
import { DisputeResolutionHandler } from './disputes/disputeHandlers.js';
import { PeachPayoutAdapter, PayoutBatchService } from './payouts/payoutBatchHandler.js';
import { sanitiseFirestoreId, sanitiseSingleLine, stripPrototypeKeys } from './security/sanitiser.js';

if (getApps().length === 0) {
  initializeApp();
}

const REGION = 'africa-south1';
const SCHEDULER_REGION = 'europe-west1';
const ENFORCE_APP_CHECK =
  process.env.FUNCTIONS_EMULATOR === 'true'
    ? false
    : process.env.ABE_ENFORCE_APP_CHECK !== 'false';
const PUBLIC_CORS_ORIGINS = [
  'https://abe-beauty-sa-6cc5a.web.app',
  'https://glossit.co.za',
  'https://www.glossit.co.za',
];

const PEACH_WEBHOOK_SECRET = defineSecret('PEACH_WEBHOOK_SECRET');
const PEACH_ACCESS_TOKEN = defineSecret('PEACH_ACCESS_TOKEN');
const PEACH_PAYOUT_API_KEY = defineSecret('PEACH_PAYOUT_API_KEY');
const PEACH_WEBHOOK_URL =
  process.env.PEACH_WEBHOOK_URL ||
  'https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/peachWebhook';

const SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'Cache-Control': 'no-store',
};

function applySecurityHeaders(res) {
  for (const [k, v] of Object.entries(SECURITY_HEADERS)) {
    res.setHeader(k, v);
  }
}

function readSecretSafely(secretParam, envFallbackName) {
  try {
    return secretParam.value() || process.env[envFallbackName] || '';
  } catch {
    return process.env[envFallbackName] || '';
  }
}

function mapErrorToHttpsError(err) {
  if (err instanceof HttpsError) {
    return err;
  }
  const status = err?.statusCode;
  let code = err?.code || 'invalid-argument';
  if (status === 401) code = 'unauthenticated';
  else if (status === 403) code = 'permission-denied';
  else if (status === 404) code = 'not-found';
  else if (status === 409) code = 'aborted';
  else if (status === 429) code = 'resource-exhausted';
  const validCodes = new Set([
    'unauthenticated',
    'permission-denied',
    'not-found',
    'aborted',
    'resource-exhausted',
    'failed-precondition',
    'invalid-argument',
  ]);
  return new HttpsError(
    validCodes.has(code) ? code : 'invalid-argument',
    sanitiseSingleLine(err?.message || 'Request failed.', 240)
  );
}

async function loadEffectiveStaffActor(db, uid) {
  const userSnap = await db.collection('users').doc(uid).get();
  if (!userSnap.exists) {
    return null;
  }
  const userData = userSnap.data() || {};
  let groupPerms = [];
  if (typeof userData.uacGroupId === 'string' && userData.uacGroupId.trim().length > 0) {
    const groupSnap = await db.collection('uac_groups').doc(userData.uacGroupId).get();
    if (groupSnap.exists && groupSnap.data().isActive) {
      groupPerms = groupSnap.data().permissions || [];
    }
  }
  const effectivePerms = Array.from(new Set([...(userData.permissions || []), ...groupPerms]));
  return {
    uid,
    uacGroupId: userData.uacGroupId || '',
    isActive: Boolean(userData.isActive),
    permissions: effectivePerms,
  };
}

class FirestoreRateLimiter {
  constructor(db, { maxRequests = 6, windowMs = 60_000 } = {}) {
    this.db = db;
    this.maxRequests = maxRequests;
    this.windowMs = windowMs;
  }

  async checkAndRecord(actorKey) {
    const hash = crypto.createHash('sha256').update(String(actorKey)).digest('hex').slice(0, 32);
    const ref = this.db.collection('rate_limits').doc(hash);
    const now = Date.now();
    const cutoff = now - this.windowMs;

    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const timestamps = snap.exists ? (snap.data().timestamps || []) : [];
      const recent = timestamps.filter((ts) => typeof ts === 'number' && ts > cutoff);
      if (recent.length >= this.maxRequests) {
        return { allowed: false, remaining: 0 };
      }
      recent.push(now);
      tx.set(ref, { timestamps: recent, updatedAtMs: now });
      return { allowed: true, remaining: this.maxRequests - recent.length };
    });
  }
}

class FirestoreWebhookStore {
  constructor(db) {
    this.db = db;
  }

  async getProcessedWebhook(dedupeKey) {
    const snap = await this.db.collection('processed_webhooks').doc(dedupeKey).get();
    return snap.exists ? snap.data() : null;
  }

  async getBooking(bookingId) {
    const snap = await this.db.collection('bookings').doc(bookingId).get();
    return snap.exists ? { id: snap.id, ...snap.data() } : null;
  }

  async verifyCommercialVenueExists(venueId) {
    const venueSnap = await this.db.collection('commercial_venues').doc(venueId).get();
    if (venueSnap.exists && venueSnap.data().isVerified === true) {
      const v = venueSnap.data();
      if (v.type === 'partner_salon') return v.addendumAccepted === true;
      return true;
    }
    const partnerSnap = await this.db.collection('salon_partners').doc(venueId).get();
    return (
      partnerSnap.exists &&
      partnerSnap.data().isVerified === true &&
      partnerSnap.data().addendumAccepted === true
    );
  }

  async commitConfirmedBooking({
    dedupeKey,
    bookingId,
    clientId,
    techId,
    provider,
    reference,
    amountPaidCents,
    pinCode,
    cardFingerprint = null,
    registrationId = null,
    cardMeta = null,
    nowIso,
  }) {
    return this.db.runTransaction(async (tx) => {
      const dedupeRef = this.db.collection('processed_webhooks').doc(dedupeKey);
      const dedupeSnap = await tx.get(dedupeRef);
      if (dedupeSnap.exists) {
        return { idempotentReplay: true };
      }

      const bookingRef = this.db.collection('bookings').doc(bookingId);
      const bookingSnap = await tx.get(bookingRef);
      if (!bookingSnap.exists) {
        throw new Error(`Booking ${bookingId} missing during transaction commit.`);
      }
      if (bookingSnap.data().status !== 'pending_payment') {
        return { idempotentReplay: true };
      }

      let fpRef = null;
      let fpSnap = null;
      if (cardFingerprint) {
        const fpHash = crypto
          .createHash('sha256')
          .update(String(cardFingerprint))
          .digest('hex')
          .slice(0, 32);
        fpRef = this.db.collection('promo_card_fingerprints').doc(fpHash);
        fpSnap = await tx.get(fpRef);
      }

      const pinRef = this.db.collection('booking_pins').doc(bookingId);
      const ledgerRef = this.db.collection('financial_ledger').doc(`led_${dedupeKey}`);

      let collusionFlagged = false;
      if (fpRef) {
        const existingClients = fpSnap && fpSnap.exists ? fpSnap.data().clientIds || [] : [];
        if (existingClients.length > 0 && !existingClients.includes(clientId)) {
          collusionFlagged = true;
          const flagRef = this.db.collection('collusion_flags').doc(`col_card_${bookingId}`);
          tx.set(flagRef, {
            id: flagRef.id,
            flagType: 'duplicate_card_fingerprint',
            bookingId,
            clientId,
            techId,
            cardFingerprint,
            registrationId,
            priorClientIds: existingClients,
            createdAtIso: nowIso,
          });
        }
        tx.set(
          fpRef,
          {
            cardFingerprint,
            clientIds: Array.from(new Set([...existingClients, clientId])),
            updatedAtIso: nowIso,
          },
          { merge: true }
        );
      }

      tx.update(bookingRef, {
        status: 'confirmed',
        paymentProvider: provider,
        paymentReference: reference,
        confirmedAtIso: nowIso,
        ...(cardFingerprint ? { cardFingerprint } : {}),
        ...(registrationId ? { registrationId } : {}),
      });

      tx.set(pinRef, {
        bookingId,
        clientId,
        techId,
        pinCode,
        failedAttempts: 0,
        supportAlertTriggered: false,
        biometricVerified: false,
        pinVerified: false,
        createdAtIso: nowIso,
      });

      tx.set(ledgerRef, {
        id: ledgerRef.id,
        idempotencyKey: dedupeKey,
        userId: clientId,
        entryType: 'booking_gross_payment',
        amountZarCents: amountPaidCents,
        amountZar: amountPaidCents / 100,
        direction: 'credit',
        description: `Upfront ${provider} ZAR payment confirmed (${reference})`,
        bookingId,
        createdAtIso: nowIso,
      });

      if (registrationId && cardMeta) {
        const tokenId = `tok_pp_${sanitiseFirestoreId(registrationId, 'registrationId').slice(0, 48)}`;
        tx.set(this.db.collection('saved_card_tokens').doc(tokenId), {
          id: tokenId,
          clientId,
          provider,
          authorizationCode: registrationId,
          ...cardMeta,
          createdAtIso: nowIso,
        });
      }

      tx.set(dedupeRef, {
        dedupeKey,
        bookingId,
        reference,
        provider,
        amountPaidCents,
        cardFingerprint,
        registrationId,
        processedAtIso: nowIso,
      });
      return { idempotentReplay: false, collusionFlagged };
    });
  }
}

class FirestoreNotificationTransport {
  constructor(db) {
    this.db = db;
  }

  async sendImmediate(message) {
    const ref = this.db.collection('notification_outbox').doc();
    const record = { id: ref.id, ...message, sentAtIso: new Date().toISOString() };
    await ref.set(record);
    return record;
  }

  async scheduleReminder(reminder) {
    const ref = this.db.collection('scheduled_reminders').doc(reminder.id);
    await ref.set(reminder, { merge: true });
    return reminder;
  }
}

class FirestoreReminderStore {
  constructor(db) {
    this.db = db;
  }

  async listDueScheduledReminders(nowIso) {
    const snap = await this.db
      .collection('scheduled_reminders')
      .where('status', '==', 'scheduled')
      .where('sendAtIso', '<=', nowIso)
      .limit(100)
      .get();
    return snap.docs.map((d) => ({ id: d.id, ...d.data() }));
  }

  async getBooking(bookingId) {
    const snap = await this.db.collection('bookings').doc(bookingId).get();
    return snap.exists ? { id: snap.id, ...snap.data() } : null;
  }

  async getUser(uid) {
    const snap = await this.db.collection('users').doc(uid).get();
    return snap.exists ? snap.data() : null;
  }

  async markReminderStatus(reminderId, patch) {
    await this.db.collection('scheduled_reminders').doc(reminderId).update(patch);
  }
}

class FirestoreOnboardingStore {
  constructor(db) {
    this.db = db;
  }

  async verifyCommercialVenueExists(venueId) {
    const venueSnap = await this.db.collection('commercial_venues').doc(venueId).get();
    if (venueSnap.exists && venueSnap.data().isVerified === true) {
      return true;
    }
    const partnerSnap = await this.db.collection('salon_partners').doc(venueId).get();
    return partnerSnap.exists && partnerSnap.data().isVerified === true;
  }

  async saveTechApplication(record) {
    await this.db.collection('tech_onboarding_applications').doc(record.id).set(record);
  }

  async saveSalonApplication(record) {
    await this.db.collection('salon_partner_applications').doc(record.id).set(record);
  }

  async saveWaitlistEntry(record) {
    await this.db.collection('client_waitlist').doc(record.id).set(record);
  }

  async saveSeededProfile(profile, auditLog) {
    const batch = this.db.batch();
    batch.set(this.db.collection('visual_contract_items').doc(profile.id), profile);
    batch.set(this.db.collection('staff_audit_logs').doc(auditLog.id), auditLog);
    await batch.commit();
  }
}

class FirestoreBookingLifecycleStore {
  constructor(db) {
    this.db = db;
  }

  async recordCollusionFlag(flag) {
    await this.db.collection('collusion_flags').doc(flag.id).set(flag);
  }

  async runTransaction(fn) {
    let pendingReminderCancellations = [];
    const result = await this.db.runTransaction(async (tx) => {
      pendingReminderCancellations = [];
      const db = this.db;
      const adapter = {
        getUser: async (uid) => {
          const snap = await tx.get(db.collection('users').doc(uid));
          return snap.exists ? { id: snap.id, ...snap.data() } : null;
        },
        getLook: async (lookId) => {
          const snap = await tx.get(db.collection('visual_contract_items').doc(lookId));
          return snap.exists ? { id: snap.id, ...snap.data() } : null;
        },
        getVenue: async (venueId) => {
          const vSnap = await tx.get(db.collection('commercial_venues').doc(venueId));
          if (vSnap.exists) return { id: vSnap.id, ...vSnap.data() };
          const pSnap = await tx.get(db.collection('salon_partners').doc(venueId));
          return pSnap.exists ? { id: pSnap.id, ...pSnap.data() } : null;
        },
        getChairSlot: async (slotId) => {
          const snap = await tx.get(db.collection('empty_chair_slots').doc(slotId));
          return snap.exists ? { slotId: snap.id, ...snap.data() } : null;
        },
        getTechProfile: async (techId) => {
          const snap = await tx.get(db.collection('tech_profiles').doc(techId));
          return snap.exists ? { userId: snap.id, ...snap.data() } : null;
        },
        getVoucherByCode: async (code) => {
          const q = db.collection('vouchers').where('code', '==', code.toUpperCase()).limit(1);
          const snap = await tx.get(q);
          if (snap.empty) return null;
          const doc = snap.docs[0];
          return { id: doc.id, ...doc.data() };
        },
        getUserVoucherRedemptionCount: async (voucherId, uid) => {
          const snap = await tx.get(
            db.collection('voucher_redemptions').doc(`${voucherId}_${uid}`)
          );
          return snap.exists ? Number(snap.data().count || 0) : 0;
        },
        markVoucherRedeemed: async (voucherId, uid, bookingId, nowIso) => {
          tx.update(db.collection('vouchers').doc(voucherId), {
            currentRedemptions: FieldValue.increment(1),
            currentUses: FieldValue.increment(1),
          });
          tx.set(
            db.collection('voucher_redemptions').doc(`${voucherId}_${uid}`),
            {
              voucherId,
              userId: uid,
              lastBookingId: bookingId,
              count: FieldValue.increment(1),
              updatedAtIso: nowIso,
            },
            { merge: true }
          );
        },
        getDeviceClientIds: async (deviceId) => {
          const devHash = crypto.createHash('sha256').update(deviceId).digest('hex').slice(0, 32);
          const snap = await tx.get(db.collection('device_fingerprints').doc(devHash));
          return snap.exists ? snap.data().clientIds || [] : [];
        },
        recordDeviceClient: async (deviceId, uid, nowIso) => {
          const devHash = crypto.createHash('sha256').update(deviceId).digest('hex').slice(0, 32);
          tx.set(
            db.collection('device_fingerprints').doc(devHash),
            {
              deviceIdHash: devHash,
              clientIds: FieldValue.arrayUnion(uid),
              updatedAtIso: nowIso,
            },
            { merge: true }
          );
        },
        saveCollusionFlag: async (flag) => {
          tx.set(db.collection('collusion_flags').doc(flag.id), flag);
        },
        getClientWallet: async (uid) => {
          const snap = await tx.get(db.collection('wallets').doc(uid));
          return snap.exists ? { clientId: uid, ...snap.data() } : null;
        },
        debitClientWallet: async ({ clientId, amountCents, bookingId, nowIso }) => {
          tx.set(
            db.collection('wallets').doc(clientId),
            {
              clientId,
              balanceCents: FieldValue.increment(-amountCents),
              supportsCashWithdrawal: false,
              updatedAtIso: nowIso,
            },
            { merge: true }
          );
          const ledgerRef = db.collection('financial_ledger').doc(`led_wspend_${bookingId}`);
          tx.set(ledgerRef, {
            id: ledgerRef.id,
            idempotencyKey: `wallet_spend:${bookingId}`,
            userId: clientId,
            entryType: 'client_wallet_spend',
            amountZarCents: amountCents,
            amountZar: amountCents / 100,
            direction: 'debit',
            description: `Wallet credit used for booking ${bookingId}`,
            bookingId,
            createdAtIso: nowIso,
          });
        },
        creditClientWallet: async ({ clientId, amountCents, nowIso }) => {
          tx.set(
            db.collection('wallets').doc(clientId),
            {
              clientId,
              balanceCents: FieldValue.increment(amountCents),
              supportsCashWithdrawal: false,
              updatedAtIso: nowIso,
            },
            { merge: true }
          );
        },
        creditEarningsWallet: async ({ walletId, ownerId, beneficiaryType, amountCents, nowIso }) => {
          tx.set(
            db.collection('wallets').doc(walletId),
            {
              id: walletId,
              techId: ownerId,
              ...(beneficiaryType === 'salon_partner' ? { salonOwnerId: ownerId } : {}),
              beneficiaryType,
              unpaidNetEarningsCents: FieldValue.increment(amountCents),
              openStoreOrdersCents: FieldValue.increment(0),
              paidOutTotalCents: FieldValue.increment(0),
              payoutCadence: 'weekly',
              updatedAtIso: nowIso,
            },
            { merge: true }
          );
        },
        saveBooking: async (booking) => {
          tx.set(db.collection('bookings').doc(booking.id), booking);
        },
        getBooking: async (bookingId) => {
          const snap = await tx.get(db.collection('bookings').doc(bookingId));
          return snap.exists ? { id: snap.id, ...snap.data() } : null;
        },
        updateBooking: async (bookingId, patch) => {
          tx.update(db.collection('bookings').doc(bookingId), patch);
        },
        saveBookingPin: async (pinDoc) => {
          tx.set(db.collection('booking_pins').doc(pinDoc.bookingId), pinDoc);
        },
        getBookingPin: async (bookingId) => {
          const snap = await tx.get(db.collection('booking_pins').doc(bookingId));
          return snap.exists ? snap.data() : null;
        },
        updateBookingPin: async (bookingId, patch) => {
          const cleanPatch = { ...patch };
          if (cleanPatch.lockedUntilIso === null) {
            cleanPatch.lockedUntilIso = FieldValue.delete();
          }
          tx.update(db.collection('booking_pins').doc(bookingId), cleanPatch);
        },
        saveSupportSecurityAlert: async (alert) => {
          tx.set(db.collection('support_security_alerts').doc(alert.id), alert);
        },
        appendLedgerEntry: async (entry) => {
          tx.set(db.collection('financial_ledger').doc(entry.id), entry);
        },
        incrementTechCompletedCount: async (techId, delta) => {
          tx.set(
            db.collection('tech_profiles').doc(techId),
            { completedBookingsCount: FieldValue.increment(delta) },
            { merge: true }
          );
        },
        incrementTechCancellations90d: async (techId, delta) => {
          tx.set(
            db.collection('tech_profiles').doc(techId),
            { cancellationsLast90Days: FieldValue.increment(delta) },
            { merge: true }
          );
        },
        incrementUserField: async (uid, field, delta) => {
          tx.set(
            db.collection('users').doc(uid),
            { [field]: FieldValue.increment(delta) },
            { merge: true }
          );
        },
        countRecentClientTechCancellations: async (clientId, techId, cutoffIso) => {
          const q = db
            .collection('bookings')
            .where('clientId', '==', clientId)
            .where('techId', '==', techId)
            .where('status', '==', 'cancelled_by_client');
          const snap = await tx.get(q);
          let count = 0;
          for (const doc of snap.docs) {
            const d = doc.data();
            if (!d.cancelledAtIso || d.cancelledAtIso >= cutoffIso) {
              count++;
            }
          }
          return count;
        },
        saveVoucher: async (voucher) => {
          tx.set(db.collection('vouchers').doc(voucher.id), voucher);
        },
        cancelBookingReminders: async (bookingId, nowIso) => {
          pendingReminderCancellations.push({ bookingId, nowIso });
        },
      };
      return fn(adapter);
    });

    // Execute reminder cancellations post-commit to preserve Firestore's read-before-write transaction invariant.
    for (const { bookingId, nowIso } of pendingReminderCancellations) {
      const snap = await this.db
        .collection('scheduled_reminders')
        .where('bookingId', '==', bookingId)
        .where('status', '==', 'scheduled')
        .get();
      if (!snap.empty) {
        const batch = this.db.batch();
        const cancelledAtIso = nowIso || new Date().toISOString();
        for (const doc of snap.docs) {
          batch.update(doc.ref, {
            status: 'cancelled',
            cancelledAtIso,
          });
        }
        await batch.commit();
      }
    }

    return result;
  }
}

class FirestoreDisputeStore {
  constructor(db) {
    this.db = db;
  }

  async runTransaction(fn) {
    let pendingReminderCancellations = [];
    const result = await this.db.runTransaction(async (tx) => {
      pendingReminderCancellations = [];
      const db = this.db;
      const adapter = {
        getStaffActor: async (uid) => {
          const userSnap = await tx.get(db.collection('users').doc(uid));
          if (!userSnap.exists) return null;
          const userData = userSnap.data() || {};
          let groupPerms = [];
          if (typeof userData.uacGroupId === 'string' && userData.uacGroupId.trim()) {
            const groupSnap = await tx.get(db.collection('uac_groups').doc(userData.uacGroupId));
            if (groupSnap.exists && groupSnap.data().isActive) {
              groupPerms = groupSnap.data().permissions || [];
            }
          }
          return {
            uid,
            uacGroupId: userData.uacGroupId || '',
            isActive: Boolean(userData.isActive),
            permissions: Array.from(new Set([...(userData.permissions || []), ...groupPerms])),
          };
        },
        getDisputeTicket: async (ticketId) => {
          const snap = await tx.get(db.collection('dispute_tickets').doc(ticketId));
          return snap.exists ? { id: snap.id, ...snap.data() } : null;
        },
        getBooking: async (bookingId) => {
          const snap = await tx.get(db.collection('bookings').doc(bookingId));
          return snap.exists ? { id: snap.id, ...snap.data() } : null;
        },
        getTechProfile: async (techId) => {
          const snap = await tx.get(db.collection('tech_profiles').doc(techId));
          return snap.exists ? { userId: snap.id, ...snap.data() } : null;
        },
        creditClientWallet: async ({ clientId, amountCents, nowIso }) => {
          tx.set(
            db.collection('wallets').doc(clientId),
            {
              clientId,
              balanceCents: FieldValue.increment(amountCents),
              supportsCashWithdrawal: false,
              updatedAtIso: nowIso,
            },
            { merge: true }
          );
        },
        creditEarningsWallet: async ({ walletId, ownerId, beneficiaryType, amountCents, nowIso }) => {
          tx.set(
            db.collection('wallets').doc(walletId),
            {
              id: walletId,
              techId: ownerId,
              ...(beneficiaryType === 'salon_partner' ? { salonOwnerId: ownerId } : {}),
              beneficiaryType,
              unpaidNetEarningsCents: FieldValue.increment(amountCents),
              openStoreOrdersCents: FieldValue.increment(0),
              paidOutTotalCents: FieldValue.increment(0),
              payoutCadence: 'weekly',
              updatedAtIso: nowIso,
            },
            { merge: true }
          );
        },
        appendLedgerEntry: async (entry) => {
          tx.set(db.collection('financial_ledger').doc(entry.id), entry);
        },
        updateDisputeTicket: async (ticketId, patch) => {
          tx.update(db.collection('dispute_tickets').doc(ticketId), patch);
        },
        updateBooking: async (bookingId, patch) => {
          tx.update(db.collection('bookings').doc(bookingId), patch);
        },
        appendAuditLog: async (log) => {
          tx.set(db.collection('staff_audit_logs').doc(log.id), log);
        },
      };
      return fn(adapter);
    });
  }
}

class FirestorePayoutBatchStore {
  constructor(db) {
    this.db = db;
  }

  async getStaffActor(uid) {
    return loadEffectiveStaffActor(this.db, uid);
  }

  async listUnpaidEarningsWallets() {
    const snap = await this.db
      .collection('wallets')
      .where('unpaidNetEarningsCents', '>', 0)
      .get();
    return snap.docs.map((d) => ({ id: d.id, ...d.data() }));
  }

  async getBeneficiaryBankDetails(beneficiaryId, wallet) {
    const bankSnap = await this.db.collection('bank_accounts').doc(beneficiaryId).get();
    if (bankSnap.exists) {
      return bankSnap.data();
    }
    const venueSnap = await this.db.collection('commercial_venues').doc(beneficiaryId).get();
    if (venueSnap.exists) {
      const v = venueSnap.data();
      return {
        beneficiaryId,
        beneficiaryName: v.name,
        bankDetailsVerified: Boolean(v.bankDetailsVerified),
        accountNumber: v.accountNumber || wallet.accountNumber || '',
        branchCode: v.branchCode || wallet.branchCode || '',
      };
    }
    if (wallet.accountNumber) {
      return {
        beneficiaryId,
        beneficiaryName: wallet.beneficiaryName || beneficiaryId,
        bankDetailsVerified: Boolean(wallet.bankDetailsVerified),
        accountNumber: wallet.accountNumber,
        branchCode: wallet.branchCode || '',
      };
    }
    return null;
  }

  async commitSinglePayout({ payout, ledgerEntry, walletId, debitCents, nowIso }) {
    const batch = this.db.batch();
    batch.update(this.db.collection('wallets').doc(walletId), {
      unpaidNetEarningsCents: FieldValue.increment(-debitCents),
      paidOutTotalCents: FieldValue.increment(debitCents),
      updatedAtIso: nowIso,
    });
    batch.set(this.db.collection('payouts').doc(payout.id), payout);
    batch.set(this.db.collection('financial_ledger').doc(ledgerEntry.id), ledgerEntry);
    await batch.commit();
  }

  async savePayoutBatch(summary) {
    await this.db.collection('payout_batches').doc(summary.id).set(summary);
  }
}

export const peachWebhook = onRequest(
  { region: REGION, secrets: [PEACH_WEBHOOK_SECRET] },
  async (req, res) => {
    applySecurityHeaders(res);
    if (req.method !== 'POST') {
      res.status(405).json({ error: 'Method Not Allowed' });
      return;
    }
    if (!Buffer.isBuffer(req.rawBody)) {
      res.status(400).json({ error: 'Missing raw webhook request buffer.' });
      return;
    }

    const db = getFirestore();
    const processor = new PaymentWebhookProcessor({
      store: new FirestoreWebhookStore(db),
      notificationDispatcher: new AppointmentNotificationDispatcher({
        transport: new FirestoreNotificationTransport(db),
      }),
      secrets: {
        peach_payments:
          process.env.FUNCTIONS_EMULATOR === 'true'
            ? readSecretSafely(PEACH_WEBHOOK_SECRET, 'PEACH_WEBHOOK_SECRET') ||
              'emulator_test_peach_secret'
            : PEACH_WEBHOOK_SECRET.value(),
      },
    });

    try {
      const result = await processor.processWebhook({
        provider: 'peach_payments',
        rawBody: req.rawBody,
        signatureHeader: req.get('x-peach-signature'),
        headers: req.headers,
        webhookUrl: PEACH_WEBHOOK_URL,
        contentType: req.get('content-type') || '',
      });
      res.status(200).json(result);
    } catch (err) {
      const code = err.statusCode || 400;
      if (code === 401) {
        res.status(401).json({ error: 'Unauthorized webhook signature.' });
        return;
      }
      if (code >= 500) {
        res.status(500).json({ error: 'Webhook processing failed.' });
        return;
      }
      res.status(code).json({ error: sanitiseSingleLine(err.message, 200) });
    }
  }
);

function buildPublicOnboardingEndpoint(handlerMethod, extraResponseFields = () => ({})) {
  return onRequest(
    { region: REGION, cors: PUBLIC_CORS_ORIGINS },
    async (req, res) => {
      applySecurityHeaders(res);
      if (req.method !== 'POST') {
        res.status(405).json({ error: 'Method Not Allowed' });
        return;
      }

      const db = getFirestore();
      const handlers = new PublicOnboardingHandlers({
        store: new FirestoreOnboardingStore(db),
        rateLimiter: new FirestoreRateLimiter(db, { maxRequests: 6, windowMs: 60_000 }),
      });

      const forwardedFor = req.get('x-forwarded-for');
      const actorIp = forwardedFor ? forwardedFor.split(',')[0].trim() : req.ip || 'unknown';

      try {
        const cleanBody = stripPrototypeKeys(req.body);
        const record = await handlers[handlerMethod]({
          payload: cleanBody,
          actorKey: actorIp,
        });
        res.status(201).json({ ok: true, id: record.id, ...extraResponseFields(record) });
      } catch (err) {
        res.status(err.statusCode || 400).json({ error: sanitiseSingleLine(err.message, 200) });
      }
    }
  );
}

export const submitTechApplication = buildPublicOnboardingEndpoint('submitFoundingTechApplication');
export const submitSalonApplication = buildPublicOnboardingEndpoint('submitSalonEmptyChairApplication');
export const submitWaitlistClaim = buildPublicOnboardingEndpoint(
  'submitClientWaitlistClaim',
  (record) => ({ voucherCode: record.voucherCodeIssued })
);

export const adminSeedFoundingProfile = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const db = getFirestore();
    const actor = await loadEffectiveStaffActor(db, request.auth.uid);
    if (!actor) {
      throw new HttpsError('permission-denied', 'User record missing.');
    }
    const handlers = new PublicOnboardingHandlers({
      store: new FirestoreOnboardingStore(db),
    });
    try {
      const cleanPayload = stripPrototypeKeys(request.data);
      return await handlers.adminSeedFoundingProfile({ actor, payload: cleanPayload });
    } catch (err) {
      throw mapErrorToHttpsError(err);
    }
  }
);

export const createCheckoutSession = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK, secrets: [PEACH_ACCESS_TOKEN] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const peachAccessToken = readSecretSafely(PEACH_ACCESS_TOKEN, 'PEACH_ACCESS_TOKEN');
    const db = getFirestore();
    const service = new BookingLifecycleService({
      store: new FirestoreBookingLifecycleStore(db),
      peachConfig: {
        entityId: process.env.PEACH_ENTITY_ID || '',
        accessToken: peachAccessToken,
      },
    });
    try {
      return await service.createCheckoutSession({
        actorUid: request.auth.uid,
        payload: request.data,
      });
    } catch (err) {
      throw mapErrorToHttpsError(err);
    }
  }
);

export const verifyAppointmentStartLock = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const db = getFirestore();
    const service = new BookingLifecycleService({
      store: new FirestoreBookingLifecycleStore(db),
    });
    try {
      return await service.verifyAppointmentStartLock({
        actorUid: request.auth.uid,
        payload: request.data,
      });
    } catch (err) {
      throw mapErrorToHttpsError(err);
    }
  }
);

export const completeAppointmentAndSettle = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const db = getFirestore();
    const service = new BookingLifecycleService({
      store: new FirestoreBookingLifecycleStore(db),
    });
    try {
      return await service.completeAppointmentAndSettle({
        actorUid: request.auth.uid,
        payload: request.data,
      });
    } catch (err) {
      throw mapErrorToHttpsError(err);
    }
  }
);

export const cancelBooking = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const db = getFirestore();
    const service = new BookingLifecycleService({
      store: new FirestoreBookingLifecycleStore(db),
    });
    try {
      return await service.cancelBooking({
        actorUid: request.auth.uid,
        payload: request.data,
      });
    } catch (err) {
      throw mapErrorToHttpsError(err);
    }
  }
);

export const resolveDispute = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const db = getFirestore();
    const handler = new DisputeResolutionHandler({
      store: new FirestoreDisputeStore(db),
    });
    try {
      return await handler.resolveDispute({
        actorUid: request.auth.uid,
        payload: request.data,
      });
    } catch (err) {
      throw mapErrorToHttpsError(err);
    }
  }
);

export const runWeeklyPayoutBatch = onSchedule(
  {
    schedule: '0 8 * * 4',
    timeZone: 'Africa/Johannesburg',
    region: SCHEDULER_REGION,
    secrets: [PEACH_PAYOUT_API_KEY],
  },
  async () => {
    const payoutApiKey = readSecretSafely(PEACH_PAYOUT_API_KEY, 'PEACH_PAYOUT_API_KEY');
    const db = getFirestore();
    const service = new PayoutBatchService({
      store: new FirestorePayoutBatchStore(db),
      peachPayoutAdapter: new PeachPayoutAdapter({
        apiKey: payoutApiKey,
        merchantId: process.env.PEACH_MERCHANT_ID || '',
      }),
    });
    await service.runWeeklyPayoutBatch({ requireAdminAuth: false });
  }
);

export const triggerWeeklyPayoutBatch = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK, secrets: [PEACH_PAYOUT_API_KEY] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign in required.');
    }
    const payoutApiKey = readSecretSafely(PEACH_PAYOUT_API_KEY, 'PEACH_PAYOUT_API_KEY');
    const db = getFirestore();
    const service = new PayoutBatchService({
      store: new FirestorePayoutBatchStore(db),
      peachPayoutAdapter: new PeachPayoutAdapter({
        apiKey: payoutApiKey,
        merchantId: process.env.PEACH_MERCHANT_ID || '',
      }),
    });
    try {
      return await service.runWeeklyPayoutBatch({
        actorUid: request.auth.uid,
        requireAdminAuth: true,
        dryRun: Boolean(request.data?.dryRun),
      });
    } catch (err) {
      throw mapErrorToHttpsError(err);
    }
  }
);

export const dispatchScheduledReminders = onSchedule(
  {
    schedule: 'every 15 minutes',
    region: SCHEDULER_REGION,
  },
  async () => {
    const db = getFirestore();
    const job = new ScheduledReminderJob({
      store: new FirestoreReminderStore(db),
      messaging: getMessaging(),
    });
    await job.run();
  }
);
