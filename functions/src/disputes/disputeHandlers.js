import crypto from 'node:crypto';
import {
  sanitiseFirestoreId,
  sanitiseSingleLine,
  stripPrototypeKeys,
} from '../security/sanitiser.js';

const PLATFORM_FEE_RATE = 0.15;
const MAX_CHAIR_FEE_PCT = 35;

function makeError(message, statusCode = 400, code = 'invalid-argument') {
  const err = new Error(message);
  err.statusCode = statusCode;
  err.code = code;
  return err;
}

export class DisputeResolutionHandler {
  constructor({ store, nowFn = () => new Date() } = {}) {
    this.store = store || new InMemoryDisputeStore();
    this.nowFn = nowFn;
  }

  async resolveDispute({ actorUid, payload }) {
    if (!actorUid || typeof actorUid !== 'string') {
      throw makeError('Authentication required.', 401, 'unauthenticated');
    }
    const clean = stripPrototypeKeys(payload || {});
    const ticketId = sanitiseFirestoreId(clean.ticketId || '', 'ticketId');
    const resolution = sanitiseSingleLine(String(clean.resolution || ''), 40);
    const resolutionNotes = sanitiseSingleLine(
      String(clean.resolutionNotes || 'Resolved by Glossit Support.'),
      800
    );

    if (
      resolution !== 'resolved_refund_client' &&
      resolution !== 'resolved_payout_tech' &&
      resolution !== 'resolved_split'
    ) {
      throw makeError(
        'Invalid resolution: must be resolved_refund_client, resolved_payout_tech, or resolved_split.',
        400
      );
    }

    let refundSplitClientPct = null;
    if (resolution === 'resolved_split') {
      refundSplitClientPct = Number(clean.refundSplitClientPct);
      if (
        !Number.isInteger(refundSplitClientPct) ||
        refundSplitClientPct < 1 ||
        refundSplitClientPct > 99
      ) {
        throw makeError('refundSplitClientPct must be an integer between 1 and 99.', 400);
      }
    }

    const nowIso = this.nowFn().toISOString();

    return this.store.runTransaction(async (tx) => {
      const actor = await tx.getStaffActor(actorUid);
      if (!actor || actor.isActive !== true) {
        throw makeError('Access revoked: inactive or missing staff actor.', 403, 'permission-denied');
      }

      const perms = new Set(actor.permissions || []);
      const isSuperAdmin = actor.uacGroupId === 'super_admin';
      if (!isSuperAdmin && !perms.has('disputes.resolve')) {
        throw makeError(
          'UAC Permission denied: disputes.resolve is required.',
          403,
          'permission-denied'
        );
      }

      const needsWalletCredit =
        resolution === 'resolved_refund_client' || resolution === 'resolved_split';
      if (needsWalletCredit && !isSuperAdmin && !perms.has('wallet.credit_client')) {
        throw makeError(
          'UAC Permission denied: wallet.credit_client is required for refunds or splits.',
          403,
          'permission-denied'
        );
      }

      const ticket = await tx.getDisputeTicket(ticketId);
      if (!ticket) {
        throw makeError(`Dispute ticket ${ticketId} not found.`, 404, 'not-found');
      }
      if (ticket.status !== 'open' && ticket.status !== 'under_review') {
        throw makeError(`Dispute ticket ${ticketId} is already resolved (${ticket.status}).`, 400, 'failed-precondition');
      }

      const booking = await tx.getBooking(ticket.bookingId);
      if (!booking) {
        throw makeError(`Booking ${ticket.bookingId} not found for dispute ${ticketId}.`, 404, 'not-found');
      }

      const grossTotalCents =
        typeof booking.grossTotalCents === 'number'
          ? Math.round(booking.grossTotalCents)
          : Math.round(Number(booking.totalPriceZar || 0) * 100);
      if (!Number.isFinite(grossTotalCents) || grossTotalCents <= 0) {
        throw makeError(`Booking ${booking.id} does not have a valid positive booking amount.`, 400);
      }

      let clientRefundCents = 0;
      let techNetCents = 0;
      let salonChairFeeCents = 0;
      let platformFeeCents = 0;
      let nextBookingStatus = 'completed';

      if (resolution === 'resolved_refund_client') {
        clientRefundCents = grossTotalCents;
        nextBookingStatus = 'cancelled_by_client';
        await tx.creditClientWallet({
          clientId: ticket.clientId,
          amountCents: clientRefundCents,
          nowIso,
        });
        await tx.appendLedgerEntry({
          id: `led_disp_refund_${ticket.id}`,
          idempotencyKey: `dispute:${ticket.id}:refund`,
          userId: ticket.clientId,
          entryType: 'dispute_resolution_adjustment',
          amountZarCents: clientRefundCents,
          amountZar: clientRefundCents / 100,
          direction: 'credit',
          description: `Dispute ${ticket.id} 100% client wallet credit`,
          bookingId: ticket.bookingId,
          createdAtIso: nowIso,
        });
      } else {
        const techProfile = await tx.getTechProfile(ticket.techId);
        const remainderCents =
          resolution === 'resolved_split'
            ? grossTotalCents - Math.round((grossTotalCents * refundSplitClientPct) / 100)
            : grossTotalCents;
        clientRefundCents = grossTotalCents - remainderCents;

        if (clientRefundCents > 0) {
          await tx.creditClientWallet({
            clientId: ticket.clientId,
            amountCents: clientRefundCents,
            nowIso,
          });
          await tx.appendLedgerEntry({
            id: `led_disp_split_client_${ticket.id}`,
            idempotencyKey: `dispute:${ticket.id}:split_client`,
            userId: ticket.clientId,
            entryType: 'dispute_resolution_adjustment',
            amountZarCents: clientRefundCents,
            amountZar: clientRefundCents / 100,
            direction: 'credit',
            description: `Dispute ${ticket.id} partial wallet credit (${refundSplitClientPct}%)`,
            bookingId: ticket.bookingId,
            createdAtIso: nowIso,
          });
        }

        const completedCount = Number(techProfile?.completedBookingsCount || 0);
        const origChairCents = Math.max(0, Math.round(Number(booking.chairFeeCents || 0)));
        salonChairFeeCents = Math.min(
          origChairCents,
          Math.floor((remainderCents * MAX_CHAIR_FEE_PCT) / 100)
        );
        platformFeeCents =
          completedCount < 3 && !booking.collusionFeeOverride
            ? 0
            : Math.round(remainderCents * PLATFORM_FEE_RATE);
        techNetCents = Math.max(0, remainderCents - platformFeeCents - salonChairFeeCents);

        await tx.appendLedgerEntry({
          id: `led_disp_plat_${ticket.id}`,
          idempotencyKey: `dispute:${ticket.id}:platform`,
          userId: 'glossit_platform',
          entryType: 'platform_commission_15pct',
          amountZarCents: platformFeeCents,
          amountZar: platformFeeCents / 100,
          direction: 'credit',
          description: `Dispute ${ticket.id} platform fee settlement`,
          bookingId: ticket.bookingId,
          createdAtIso: nowIso,
        });

        if (salonChairFeeCents > 0) {
          await tx.appendLedgerEntry({
            id: `led_disp_salon_${ticket.id}`,
            idempotencyKey: `dispute:${ticket.id}:salon`,
            userId: booking.salonOwnerId || booking.venueId,
            entryType: 'salon_chair_fee_credit',
            amountZarCents: salonChairFeeCents,
            amountZar: salonChairFeeCents / 100,
            direction: 'credit',
            description: `Dispute ${ticket.id} salon chair fee settlement`,
            bookingId: ticket.bookingId,
            createdAtIso: nowIso,
          });
          if (booking.salonOwnerId) {
            await tx.creditEarningsWallet({
              walletId: `salon_${booking.salonOwnerId}`,
              ownerId: booking.salonOwnerId,
              beneficiaryType: 'salon_partner',
              amountCents: salonChairFeeCents,
              nowIso,
            });
          }
        }

        if (techNetCents > 0) {
          await tx.appendLedgerEntry({
            id: `led_disp_tech_${ticket.id}`,
            idempotencyKey: `dispute:${ticket.id}:tech`,
            userId: ticket.techId,
            entryType: 'tech_net_earning',
            amountZarCents: techNetCents,
            amountZar: techNetCents / 100,
            direction: 'credit',
            description: `Dispute ${ticket.id} net tech payout release`,
            bookingId: ticket.bookingId,
            createdAtIso: nowIso,
          });
          await tx.creditEarningsWallet({
            walletId: `tech_${ticket.techId}`,
            ownerId: ticket.techId,
            beneficiaryType: 'tech',
            amountCents: techNetCents,
            nowIso,
          });
        }
      }

      await tx.updateDisputeTicket(ticket.id, {
        status: resolution,
        resolutionNotes,
        resolvedBy: actorUid,
        resolvedAtIso: nowIso,
        ...(refundSplitClientPct != null ? { refundSplitClientPct } : {}),
      });
      await tx.updateBooking(booking.id, { status: nextBookingStatus });

      const auditLog = {
        id: `audit_${crypto.randomUUID()}`,
        actorId: actorUid,
        actorUacGroup: actor.uacGroupId || 'support_agent',
        action: `dispute.${resolution}`,
        targetId: ticket.id,
        timestampIso: nowIso,
        notes: resolutionNotes,
      };
      await tx.appendAuditLog(auditLog);

      return {
        ticketId: ticket.id,
        bookingId: booking.id,
        status: resolution,
        bookingAmountCents: grossTotalCents,
        clientRefundCents,
        platformFeeCents,
        salonChairFeeCents,
        techNetCents,
        auditLogId: auditLog.id,
      };
    });
  }
}

export class InMemoryDisputeStore {
  constructor({ staff = [], tickets = [], bookings = [], techProfiles = [], wallets = [] } = {}) {
    this.staff = new Map(staff.map((s) => [s.uid || s.id, { ...s }]));
    this.tickets = new Map(tickets.map((t) => [t.id, { ...t }]));
    this.bookings = new Map(bookings.map((b) => [b.id, { ...b }]));
    this.techProfiles = new Map(techProfiles.map((p) => [p.userId || p.id, { ...p }]));
    this.wallets = new Map(wallets.map((w) => [w.id || w.clientId || w.techId, { ...w }]));
    this.ledgerEntries = [];
    this.staffAuditLogs = [];
  }

  async runTransaction(fn) {
    const tx = {
      getStaffActor: async (uid) => this.staff.get(uid) || null,
      getDisputeTicket: async (ticketId) => this.tickets.get(ticketId) || null,
      getBooking: async (bookingId) => this.bookings.get(bookingId) || null,
      getTechProfile: async (techId) => this.techProfiles.get(techId) || null,
      creditClientWallet: async ({ clientId, amountCents, nowIso }) => {
        const w = this.wallets.get(clientId) || {
          clientId,
          balanceCents: 0,
          supportsCashWithdrawal: false,
        };
        w.balanceCents = Number(w.balanceCents || 0) + amountCents;
        w.supportsCashWithdrawal = false;
        w.updatedAtIso = nowIso;
        this.wallets.set(clientId, w);
      },
      creditEarningsWallet: async ({ walletId, ownerId, beneficiaryType, amountCents, nowIso }) => {
        const w = this.wallets.get(walletId) || {
          id: walletId,
          techId: ownerId,
          ...(beneficiaryType === 'salon_partner' ? { salonOwnerId: ownerId } : {}),
          beneficiaryType,
          unpaidNetEarningsCents: 0,
          openStoreOrdersCents: 0,
          paidOutTotalCents: 0,
          payoutCadence: 'weekly',
        };
        w.unpaidNetEarningsCents = Number(w.unpaidNetEarningsCents || 0) + amountCents;
        w.updatedAtIso = nowIso;
        this.wallets.set(walletId, w);
      },
      appendLedgerEntry: async (entry) => {
        this.ledgerEntries.push(entry);
      },
      updateDisputeTicket: async (ticketId, patch) => {
        const existing = this.tickets.get(ticketId);
        if (existing) {
          this.tickets.set(ticketId, { ...existing, ...patch });
        }
      },
      updateBooking: async (bookingId, patch) => {
        const existing = this.bookings.get(bookingId);
        if (existing) {
          this.bookings.set(bookingId, { ...existing, ...patch });
        }
      },
      appendAuditLog: async (log) => {
        this.staffAuditLogs.push(log);
      },
    };
    return fn(tx);
  }
}
