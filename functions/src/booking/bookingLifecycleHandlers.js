import crypto from 'node:crypto';
import {
  sanitiseFirestoreId,
  sanitiseSingleLine,
  stripPrototypeKeys,
  validateCommercialVenue,
  validateLaunchCity,
} from '../security/sanitiser.js';

const MIN_CATALOGUE_PRICE_ZAR = 250;
const MIN_CATALOGUE_PRICE_CENTS = 25000;
const MAX_CHAIR_FEE_PCT = 35;
const PLATFORM_FEE_RATE = 0.15;
const FOUNDING_ZERO_FEE_BOOKINGS = 3;
const MAX_PIN_ATTEMPTS = 5;
const PIN_LOCKOUT_MS = 15 * 60_000;
const NO_SHOW_CUTOFF_MS = 15 * 60_000;
const COLLUSION_WINDOW_MS = 30 * 24 * 60 * 60_000;

function makeError(message, statusCode = 400, code = 'invalid-argument') {
  const err = new Error(message);
  err.statusCode = statusCode;
  err.code = code;
  return err;
}

function isValidFirebaseStorageHttpsUrl(url) {
  if (typeof url !== 'string') return false;
  const trimmed = url.trim();
  if (trimmed.length < 10 || trimmed.length > 500) return false;
  if (
    process.env.FUNCTIONS_EMULATOR === 'true' &&
    /^http:\/\/(127\.0\.0\.1|localhost|10\.0\.2\.2):9199\//.test(trimmed)
  ) {
    return true;
  }
  return (
    trimmed.startsWith('https://firebasestorage.googleapis.com/') ||
    trimmed.startsWith('https://storage.googleapis.com/') ||
    trimmed.startsWith('https://abe-beauty-sa-6cc5a.firebasestorage.app/')
  );
}

function constantTimePinEquals(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string') return false;
  const bufA = Buffer.from(a, 'utf8');
  const bufB = Buffer.from(b, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

function isFirstBookingPromo(voucher) {
  if (!voucher) return false;
  if (voucher.isFirstBookingPromo === true) return true;
  const code = String(voucher.code || '').toUpperCase();
  const reason = String(voucher.issuedForReason || '').toLowerCase();
  return (
    code.includes('WELCOME') ||
    code.includes('FOUNDING') ||
    reason.includes('first booking') ||
    reason.includes('waitlist')
  );
}

export function calculateChairFeeCents(durationMinutes, hourlyChairRateCents) {
  const safeRate = Math.max(0, Math.round(Number(hourlyChairRateCents || 0)));
  if (safeRate <= 0) return 0;
  const billedHalfHourBlocks = Math.floor((Math.max(1, Math.round(durationMinutes)) + 29) / 30);
  return Math.round((billedHalfHourBlocks * safeRate) / 2);
}

export function computeVoucherDiscountCents(voucher, grossTotalCents) {
  if (!voucher) return 0;
  const grossZar = Math.round(grossTotalCents / 100);
  const minSpendZar = Math.max(0, Math.round(Number(voucher.minSpendZar || 0)));
  if (grossZar < minSpendZar) {
    throw makeError(
      `Voucher ${voucher.code} requires a minimum spend of R${minSpendZar}.`,
      400,
      'failed-precondition'
    );
  }
  const discountType = String(voucher.discountType || 'fixed_zar');
  if (discountType === 'percentage') {
    const pct = Math.min(100, Math.max(0, Number(voucher.discountValue || 0)));
    return Math.min(grossTotalCents, Math.round((grossTotalCents * pct) / 100));
  }
  const fixedZar = Number(voucher.discountValue ?? voucher.discountAmountZar ?? 0);
  return Math.min(grossTotalCents, Math.max(0, Math.round(fixedZar * 100)));
}

const DEFAULT_PEACH_ENTITY_ID = '8ac7a4ca_abe_sandbox_entity';
const DEFAULT_PEACH_CHECKOUT_URL = 'https://testsecure.peachpayments.com/v2/checkout';
const DEFAULT_PEACH_OAUTH_URL = 'https://sandbox-dashboard.peachpayments.com/api/oauth/token';

export function isRealPeachCredential(value) {
  const clean = String(value || '').trim();
  if (!clean) return false;
  return !/^(sandbox_peach_|emulator_test_|replace_with_|8ac7a4ca_abe_sandbox_entity)/i.test(clean);
}

export function buildPeachMerchantTransactionId(bookingId) {
  const clean = String(bookingId || '').replace(/[^A-Za-z0-9]/g, '').toUpperCase();
  const hash = crypto.createHash('sha256').update(String(bookingId || '')).digest('hex').toUpperCase();
  const suffix = (clean.slice(0, 4) + hash).replace(/[^A-Z0-9]/g, '').slice(0, 9);
  return `GLOSSIT${suffix}`;
}

export function buildPeachCheckoutV2Payload({
  entityId,
  merchantTransactionId,
  amountCents,
  shopperResultUrl,
  bookingId,
  idempotencyKey,
  nonce,
}) {
  if (!/^[A-Za-z0-9]{8,16}$/.test(String(merchantTransactionId || ''))) {
    throw makeError('Peach Checkout V2 merchantTransactionId must be 8..16 alphanumeric characters.', 400);
  }
  if (!Number.isInteger(amountCents) || amountCents <= 0) {
    throw makeError('Peach Checkout V2 amountCents must be a positive integer.', 400);
  }
  return {
    authentication: {
      entityId: sanitiseSingleLine(String(entityId || ''), 64),
    },
    merchantTransactionId,
    amount: Number((amountCents / 100).toFixed(2)),
    currency: 'ZAR',
    paymentType: 'DB',
    nonce: sanitiseSingleLine(String(nonce || crypto.randomUUID().replace(/-/g, '')), 64),
    shopperResultUrl: sanitiseSingleLine(String(shopperResultUrl || ''), 250),
    customParameters: {
      bookingId: String(bookingId),
      idempotencyKey: String(idempotencyKey || merchantTransactionId),
    },
  };
}

export async function resolvePeachBearerToken({ accessToken, oauthTokenUrl, fetchFn = fetch }) {
  const raw = String(accessToken || '').trim();
  if (!raw) {
    throw makeError('Peach access token is not configured.', 500, 'failed-precondition');
  }
  if (raw.startsWith('{')) {
    const creds = JSON.parse(raw);
    const res = await fetchFn(oauthTokenUrl || DEFAULT_PEACH_OAUTH_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({
        clientId: creds.clientId,
        clientSecret: creds.clientSecret,
        merchantId: creds.merchantId,
      }),
    });
    const data = await res.json();
    if (!res.ok || !data?.access_token) {
      throw makeError('Peach OAuth token exchange failed.', 502, 'aborted');
    }
    return data.access_token;
  }
  return raw;
}

export async function initiatePeachCheckoutV2({
  checkoutUrl = DEFAULT_PEACH_CHECKOUT_URL,
  oauthTokenUrl = DEFAULT_PEACH_OAUTH_URL,
  accessToken,
  payload,
  fetchFn = fetch,
}) {
  const bearer = await resolvePeachBearerToken({ accessToken, oauthTokenUrl, fetchFn });
  const res = await fetchFn(checkoutUrl, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${bearer}`,
      'Content-Type': 'application/json',
      Accept: 'application/json',
    },
    body: JSON.stringify(payload),
  });
  const data = await res.json();
  if (!res.ok) {
    const msg = data?.result?.description || data?.message || `HTTP ${res.status}`;
    throw makeError(`Peach Checkout V2 initiation failed: ${msg}`, 502, 'aborted');
  }
  return {
    checkoutId: data.checkoutId || data.id || null,
    redirectUrl: data.redirectUrl || null,
  };
}

export class BookingLifecycleService {
  constructor({
    store,
    peachConfig = {},
    pinGenerator,
    nowFn = () => new Date(),
  } = {}) {
    this.store = store || new InMemoryBookingLifecycleStore();
    this.peachConfig = {
      entityId: peachConfig.entityId || process.env.PEACH_ENTITY_ID || DEFAULT_PEACH_ENTITY_ID,
      accessToken: peachConfig.accessToken || '',
      checkoutUrl:
        peachConfig.checkoutUrl || process.env.PEACH_CHECKOUT_URL || DEFAULT_PEACH_CHECKOUT_URL,
      oauthTokenUrl:
        peachConfig.oauthTokenUrl || process.env.PEACH_OAUTH_TOKEN_URL || DEFAULT_PEACH_OAUTH_URL,
      shopperResultUrl: peachConfig.shopperResultUrl || 'https://glossit.co.za/checkout/peach-return',
      fetchFn: peachConfig.fetchFn || null,
    };
    this.pinGenerator = pinGenerator || (() => String(crypto.randomInt(1000, 10000)));
    this.nowFn = nowFn;
  }

  async createCheckoutSession({ actorUid, payload }) {
    if (!actorUid || typeof actorUid !== 'string') {
      throw makeError('Authentication required.', 401, 'unauthenticated');
    }
    const cleanPayload = stripPrototypeKeys(payload || {});
    const lookId = sanitiseFirestoreId(
      cleanPayload.lookId || cleanPayload.visualContractItemId || '',
      'lookId'
    );
    const scheduledAtIso = sanitiseSingleLine(String(cleanPayload.scheduledAtIso || ''), 64);
    if (!scheduledAtIso || Number.isNaN(Date.parse(scheduledAtIso))) {
      throw makeError('A valid ISO 8601 scheduledAtIso timestamp is required.', 400);
    }

    const bookingId = cleanPayload.bookingId
      ? sanitiseFirestoreId(cleanPayload.bookingId, 'bookingId')
      : `bk_${crypto.randomUUID().slice(0, 12)}`;
    const deviceId = cleanPayload.deviceId
      ? sanitiseSingleLine(String(cleanPayload.deviceId), 128)
      : null;
    const rawVoucherCode = cleanPayload.voucherCode
      ? sanitiseSingleLine(String(cleanPayload.voucherCode), 40).toUpperCase()
      : null;
    const applyWallet = cleanPayload.applyWallet !== false;
    const maxWalletToApplyCents =
      cleanPayload.maxWalletToApplyCents != null
        ? Math.max(0, Math.round(Number(cleanPayload.maxWalletToApplyCents)))
        : null;

    const nowIso = this.nowFn().toISOString();

    let pendingCollusionFlag = null;
    let txResult;
    try {
      txResult = await this.store.runTransaction(async (tx) => {
        const user = await tx.getUser(actorUid);
        if (user && user.isActive === false) {
          throw makeError('Account access has been revoked.', 403, 'permission-denied');
        }

        const look = await tx.getLook(lookId);
        if (!look) {
          throw makeError(`Nail look ${lookId} not found.`, 404, 'not-found');
        }
        if (look.moderationStatus === 'hidden') {
          throw makeError('This nail look is currently unavailable.', 400, 'failed-precondition');
        }
        const basePriceZar = Math.round(Number(look.basePriceZar || 0));
        const baseDurationMinutes = Math.round(Number(look.baseDurationMinutes || 0));
        if (!Number.isFinite(basePriceZar) || basePriceZar < MIN_CATALOGUE_PRICE_ZAR) {
          throw makeError(
            `Catalogue floor violation: basePriceZar must be at least R${MIN_CATALOGUE_PRICE_ZAR}.`,
            400,
            'failed-precondition'
          );
        }
        if (!Number.isFinite(baseDurationMinutes) || baseDurationMinutes <= 0) {
          throw makeError('Look baseDurationMinutes must be positive.', 400);
        }

        const city = validateLaunchCity(look.city);

        // Compute modifiers strictly from server-side look.allowedModifiers
        const allowedMods = Array.isArray(look.allowedModifiers) ? look.allowedModifiers : [];
        const modMap = new Map();
        for (const mod of allowedMods) {
          if (mod && mod.id) {
            modMap.set(String(mod.id), mod);
          }
        }

        let modifiersPriceCents = 0;
        let modifiersDurationMinutes = 0;
        const selectedModifierIds = [];
        const quantities =
          cleanPayload.selectedQuantities && typeof cleanPayload.selectedQuantities === 'object'
            ? cleanPayload.selectedQuantities
            : null;

        if (quantities) {
          for (const [modId, rawQty] of Object.entries(quantities)) {
            const mod = modMap.get(modId);
            if (!mod) {
              throw makeError(`Unknown booking add-on "${modId}".`, 400);
            }
            const maxQty = Math.max(1, Math.round(Number(mod.maxQuantity || 10)));
            const qty = Math.min(maxQty, Math.max(0, Math.round(Number(rawQty || 0))));
            if (qty <= 0) continue;
            const unitPriceZar = Number(mod.additionalPriceZar ?? mod.priceZar ?? 0);
            const unitDuration = Number(mod.additionalDurationMinutes ?? mod.durationMinutes ?? 0);
            modifiersPriceCents += Math.round(unitPriceZar * 100) * qty;
            modifiersDurationMinutes += Math.round(unitDuration) * qty;
            selectedModifierIds.push(modId);
          }
        } else if (Array.isArray(cleanPayload.selectedModifierIds)) {
          for (const rawModId of cleanPayload.selectedModifierIds.slice(0, 15)) {
            const modId = sanitiseFirestoreId(String(rawModId), 'modifierId');
            const mod = modMap.get(modId);
            if (!mod) {
              throw makeError(`Unknown booking add-on "${modId}".`, 400);
            }
            const unitPriceZar = Number(mod.additionalPriceZar ?? mod.priceZar ?? 0);
            const unitDuration = Number(mod.additionalDurationMinutes ?? mod.durationMinutes ?? 0);
            modifiersPriceCents += Math.round(unitPriceZar * 100);
            modifiersDurationMinutes += Math.round(unitDuration);
            selectedModifierIds.push(modId);
          }
        }

        const grossTotalCents = basePriceZar * 100 + modifiersPriceCents;
        const totalPriceZar = Math.round(grossTotalCents / 100);
        const totalDurationMinutes = baseDurationMinutes + modifiersDurationMinutes;

        if (grossTotalCents < MIN_CATALOGUE_PRICE_CENTS || totalPriceZar < MIN_CATALOGUE_PRICE_ZAR) {
          throw makeError(
            `Pre-voucher gross contract subtotal must be at least R${MIN_CATALOGUE_PRICE_ZAR}.`,
            400,
            'failed-precondition'
          );
        }

        // Strict Venue-Only Policy + Addendum + 35% Chair-Fee Guard
        const requestedVenueId = cleanPayload.venueId
          ? sanitiseFirestoreId(cleanPayload.venueId, 'venueId')
          : sanitiseFirestoreId(look.venueId, 'venueId');
        const requestedVenueType = cleanPayload.venueType || look.venueType || 'verified_studio';
        const venueCheck = validateCommercialVenue({
          venueType: requestedVenueType,
          venueId: requestedVenueId,
          venueAddress: cleanPayload.venueAddress || look.venueName || '',
        });

        const venue = await tx.getVenue(venueCheck.venueId);
        if (!venue || venue.isVerified !== true) {
          throw makeError(
            'Strict Venue-Only Policy: referenced commercial venue is not verified.',
            400,
            'failed-precondition'
          );
        }
        if (venue.city && validateLaunchCity(venue.city) !== city) {
          throw makeError('Venue city does not match nail look city.', 400);
        }

        const rawVenueType = String(venue.type || venue.venueType || venueCheck.venueType).toLowerCase();
        const isPartnerSalon =
          rawVenueType === 'partner_salon' || rawVenueType === 'partner_salon_chair';

        let verifiedStudioId = null;
        let partnerSalonChairSlotId = null;
        let salonOwnerId = null;
        let hourlyChairRateCentsSnapshot = 0;
        let chairFeeCents = 0;
        let canonicalVenueType = 'verified_studio';

        if (isPartnerSalon) {
          canonicalVenueType = 'partner_salon';
          if (venue.addendumAccepted !== true) {
            throw makeError(
              'Partner Salon 1-page addendum must be accepted before accepting chair bookings.',
              400,
              'failed-precondition'
            );
          }
          const slotIdRaw =
            cleanPayload.partnerSalonChairSlotId || cleanPayload.chairSlotId || `slot_${venue.id}`;
          partnerSalonChairSlotId = sanitiseFirestoreId(slotIdRaw, 'partnerSalonChairSlotId');
          const slot = await tx.getChairSlot(partnerSalonChairSlotId);
          if (slot) {
            if (slot.isAvailable === false) {
              throw makeError('Selected partner salon chair slot is no longer available.', 409, 'aborted');
            }
            if (slot.venueId && slot.venueId !== venue.id) {
              throw makeError('Chair slot does not belong to the selected partner salon.', 400);
            }
          }

          const rateFromVenue =
            typeof venue.hourlyChairRateCents === 'number'
              ? venue.hourlyChairRateCents
              : typeof slot?.hourlyChairRateCents === 'number'
                ? slot.hourlyChairRateCents
                : Math.round(
                    Number(venue.emptyChairFeeZar ?? venue.defaultChairFeeZar ?? slot?.chairFeeZar ?? 0) * 100
                  );
          hourlyChairRateCentsSnapshot = Math.max(0, Math.round(rateFromVenue));
          chairFeeCents = calculateChairFeeCents(totalDurationMinutes, hourlyChairRateCentsSnapshot);

          if (chairFeeCents * 100 > grossTotalCents * MAX_CHAIR_FEE_PCT) {
            throw makeError(
              `Chair fee (R${(chairFeeCents / 100).toFixed(2)}) exceeds ${MAX_CHAIR_FEE_PCT}% of the pre-voucher look price.`,
              400,
              'failed-precondition'
            );
          }
          salonOwnerId = venue.ownerId || null;
        } else {
          verifiedStudioId = venue.id;
        }

        // Self-booking collusion guard (EGM-07)
        if (actorUid === look.techId) {
          pendingCollusionFlag = {
            id: `col_self_${bookingId}_${crypto.randomUUID().slice(0, 6)}`,
            flagType: 'self_booking_attempt',
            bookingId,
            clientId: actorUid,
            techId: look.techId,
            deviceId,
            createdAtIso: nowIso,
          };
          throw makeError('Technicians cannot book their own nail looks.', 403, 'permission-denied');
        }

        const techProfile = await tx.getTechProfile(look.techId);
        if (techProfile?.isSuspended === true) {
          throw makeError('Selected nail artist is currently suspended.', 400, 'failed-precondition');
        }
        const completedCount = Number(techProfile?.completedBookingsCount || 0);
        const isFoundingZeroFee = completedCount < FOUNDING_ZERO_FEE_BOOKINGS;

        // Voucher read & validation (all reads before writes)
        let voucher = null;
        let voucherDiscountCents = 0;
        if (rawVoucherCode) {
          if (user?.promoRestricted === true) {
            throw makeError(
              'Promo redemption is restricted on this account due to security policy.',
              403,
              'permission-denied'
            );
          }
          voucher = await tx.getVoucherByCode(rawVoucherCode);
          if (!voucher || voucher.isActive !== true) {
            throw makeError(`Voucher "${rawVoucherCode}" is invalid or inactive.`, 400);
          }
          if (voucher.expiresAtIso && Date.parse(voucher.expiresAtIso) <= Date.parse(nowIso)) {
            throw makeError(`Voucher "${voucher.code}" has expired.`, 400);
          }
          if (voucher.assignedToUserId && voucher.assignedToUserId !== actorUid) {
            throw makeError(`Voucher "${voucher.code}" is assigned to another account.`, 403, 'permission-denied');
          }
          const currentRedemptions = Number(voucher.currentRedemptions ?? voucher.currentUses ?? 0);
          const maxRedemptions = Number(voucher.maxRedemptions ?? voucher.maxUses ?? 1);
          if (currentRedemptions >= maxRedemptions) {
            throw makeError(`Voucher "${voucher.code}" has reached its redemption limit.`, 400);
          }
          const perUserLimit = Math.max(1, Number(voucher.perUserLimit ?? 1));
          const userRedemptions = await tx.getUserVoucherRedemptionCount(voucher.id, actorUid);
          if (userRedemptions >= perUserLimit) {
            throw makeError(
              `Voucher "${voucher.code}" has already been redeemed on this account.`,
              400,
              'failed-precondition'
            );
          }
          voucherDiscountCents = computeVoucherDiscountCents(voucher, grossTotalCents);
        }

        // EGM-07 Anti-collusion deviceId read
        let collusionFeeOverride = false;
        let collusionFlagToWriteInTx = null;
        const firstPromo = isFirstBookingPromo(voucher);
        const priorClients =
          deviceId && (firstPromo || isFoundingZeroFee)
            ? await tx.getDeviceClientIds(deviceId)
            : [];

        // Wallet read (before any writes)
        const afterVoucherCents = Math.max(0, grossTotalCents - voucherDiscountCents);
        const clientWallet =
          applyWallet && afterVoucherCents > 0 ? await tx.getClientWallet(actorUid) : null;

        if (deviceId && (firstPromo || isFoundingZeroFee)) {
          const otherClientSeen = priorClients.some((cid) => cid !== actorUid);
          if (otherClientSeen) {
            const flagRecord = {
              id: `col_dev_${bookingId}_${crypto.randomUUID().slice(0, 6)}`,
              flagType: 'duplicate_device_promo_or_founding',
              bookingId,
              clientId: actorUid,
              techId: look.techId,
              deviceId,
              priorClientIds: priorClients,
              voucherCode: rawVoucherCode,
              createdAtIso: nowIso,
            };
            if (firstPromo) {
              pendingCollusionFlag = flagRecord;
              throw makeError(
                'First-booking promo eligibility failed: device already linked to another client account.',
                403,
                'permission-denied'
              );
            }
            collusionFlagToWriteInTx = flagRecord;
            collusionFeeOverride = true;
          }
        }

        // --- All reads complete; execute atomic writes ---
        if (collusionFlagToWriteInTx) {
          await tx.saveCollusionFlag(collusionFlagToWriteInTx);
        }
        if (deviceId && (firstPromo || isFoundingZeroFee)) {
          await tx.recordDeviceClient(deviceId, actorUid, nowIso);
        }
        if (voucher) {
          await tx.markVoucherRedeemed(voucher.id, actorUid, bookingId, nowIso);
        }

        const platformFeeCents =
          isFoundingZeroFee && !collusionFeeOverride
            ? 0
            : Math.round(grossTotalCents * PLATFORM_FEE_RATE);
        const techNetCents = grossTotalCents - platformFeeCents - chairFeeCents;

        let walletAppliedCents = 0;
        if (applyWallet && afterVoucherCents > 0) {
          const balanceCents = Math.max(0, Math.round(Number(clientWallet?.balanceCents || 0)));
          const capCents =
            maxWalletToApplyCents != null
              ? Math.min(afterVoucherCents, maxWalletToApplyCents)
              : afterVoucherCents;
          walletAppliedCents = Math.min(balanceCents, capCents);
          if (walletAppliedCents > 0) {
            await tx.debitClientWallet({
              clientId: actorUid,
              amountCents: walletAppliedCents,
              bookingId,
              nowIso,
            });
          }
        }

        const expectedGatewayDueCents = Math.max(0, afterVoucherCents - walletAppliedCents);
        const isFullyCovered = expectedGatewayDueCents === 0;
        const status = isFullyCovered ? 'confirmed' : 'pending_payment';
        const paymentReference = isFullyCovered
          ? `WALLET_${bookingId}`
          : `GLOSSIT_PP_${bookingId.replace(/[^A-Za-z0-9]/g, '').toUpperCase().slice(0, 18)}`;
        const merchantTransactionId = isFullyCovered
          ? null
          : buildPeachMerchantTransactionId(bookingId);
        const idempotencyKey = sanitiseSingleLine(
          String(cleanPayload.idempotencyKey || paymentReference),
          64
        );

        const bookingRecord = {
          id: bookingId,
          clientId: actorUid,
          techId: look.techId,
          visualContractItemId: look.id,
          venueType: canonicalVenueType,
          venueId: venue.id,
          ...(verifiedStudioId ? { verifiedStudioId } : {}),
          ...(partnerSalonChairSlotId ? { partnerSalonChairSlotId } : {}),
          ...(salonOwnerId ? { salonOwnerId } : {}),
          city,
          status,
          totalPriceZar,
          grossTotalCents,
          totalDurationMinutes,
          selectedModifierIds,
          scheduledAtIso,
          chairFeeCents,
          hourlyChairRateCentsSnapshot,
          platformFeeCents,
          techNetCents,
          voucherDiscountCents,
          walletAppliedCents,
          expectedGatewayDueCents,
          venueName: sanitiseSingleLine(venue.name || look.venueName || 'Verified Studio', 140),
          venueAddress: sanitiseSingleLine(venue.address || '', 240),
          biometricVerified: false,
          pinVerified: false,
          ...(collusionFeeOverride ? { collusionFeeOverride: true } : {}),
          ...(deviceId ? { deviceId } : {}),
          ...(merchantTransactionId ? { merchantTransactionId } : {}),
          ...(isFullyCovered
            ? {
                paymentProvider: 'abe_wallet',
                paymentReference,
                confirmedAtIso: nowIso,
              }
            : {}),
          createdAtIso: nowIso,
        };

        await tx.saveBooking(bookingRecord);

        if (isFullyCovered) {
          const pinCode = this.pinGenerator();
          if (!/^\d{4}$/.test(pinCode)) {
            throw new Error('Generated booking PIN must be exactly 4 digits.');
          }
          await tx.saveBookingPin({
            bookingId,
            clientId: actorUid,
            techId: look.techId,
            pinCode,
            failedAttempts: 0,
            supportAlertTriggered: false,
            biometricVerified: false,
            pinVerified: false,
            createdAtIso: nowIso,
          });
        }

        const checkoutV2Payload = isFullyCovered
          ? null
          : buildPeachCheckoutV2Payload({
              entityId: this.peachConfig.entityId,
              merchantTransactionId,
              amountCents: expectedGatewayDueCents,
              shopperResultUrl: this.peachConfig.shopperResultUrl,
              bookingId,
              idempotencyKey,
            });

        return {
          bookingId,
          status,
          totalPriceZar,
          grossTotalCents,
          totalDurationMinutes,
          chairFeeCents,
          hourlyChairRateCentsSnapshot,
          platformFeeCents,
          techNetCents,
          voucherDiscountCents,
          walletAppliedCents,
          expectedGatewayDueCents,
          pinGenerated: isFullyCovered,
          checkoutSession: isFullyCovered
            ? null
            : {
                provider: 'peach_payments',
                entityId: this.peachConfig.entityId,
                shopperResultUrl: this.peachConfig.shopperResultUrl,
                reference: paymentReference,
                merchantTransactionId,
                amountDueZarCents: expectedGatewayDueCents,
                currency: 'ZAR',
                bookingId,
                checkoutV2Payload,
              },
        };
      });
    } catch (err) {
      if (pendingCollusionFlag && typeof this.store.recordCollusionFlag === 'function') {
        await this.store.recordCollusionFlag(pendingCollusionFlag);
      }
      throw err;
    }

    if (txResult.checkoutSession) {
      const shouldCallPeach =
        typeof this.peachConfig.fetchFn === 'function' ||
        (process.env.FUNCTIONS_EMULATOR !== 'true' &&
          isRealPeachCredential(this.peachConfig.accessToken) &&
          isRealPeachCredential(this.peachConfig.entityId));
      if (shouldCallPeach) {
        const remote = await initiatePeachCheckoutV2({
          checkoutUrl: this.peachConfig.checkoutUrl,
          oauthTokenUrl: this.peachConfig.oauthTokenUrl,
          accessToken: this.peachConfig.accessToken,
          payload: txResult.checkoutSession.checkoutV2Payload,
          fetchFn: this.peachConfig.fetchFn || fetch,
        });
        if (remote.checkoutId) {
          txResult.checkoutSession.checkoutId = remote.checkoutId;
          txResult.checkoutSession.sessionId = remote.checkoutId;
        }
        if (remote.redirectUrl) {
          txResult.checkoutSession.authorizationUrl = remote.redirectUrl;
        }
      }
    }

    return txResult;
  }

  async verifyAppointmentStartLock({ actorUid, payload }) {
    if (!actorUid || typeof actorUid !== 'string') {
      throw makeError('Authentication required.', 401, 'unauthenticated');
    }
    const clean = stripPrototypeKeys(payload || {});
    const bookingId = sanitiseFirestoreId(clean.bookingId || '', 'bookingId');
    const enteredPin = String(clean.enteredPin || '').trim();
    const biometricVerified = clean.biometricVerified === true;
    const nowMs = this.nowFn().getTime();
    const nowIso = new Date(nowMs).toISOString();

    return this.store.runTransaction(async (tx) => {
      const booking = await tx.getBooking(bookingId);
      if (!booking) {
        throw makeError(`Booking ${bookingId} not found.`, 404, 'not-found');
      }
      if (booking.techId !== actorUid) {
        throw makeError(
          'Access denied: only the assigned nail technician may start this appointment.',
          403,
          'permission-denied'
        );
      }
      if (booking.status !== 'confirmed') {
        throw makeError(
          `Booking ${bookingId} cannot be started from status "${booking.status}".`,
          400,
          'failed-precondition'
        );
      }
      if (!biometricVerified) {
        throw makeError(
          'Biometric verification is required before entering the client 4-digit PIN.',
          400,
          'failed-precondition'
        );
      }

      const pinRecord = await tx.getBookingPin(bookingId);
      if (!pinRecord) {
        throw makeError(`No start PIN found for booking ${bookingId}.`, 404, 'not-found');
      }

      if (pinRecord.lockedUntilIso && Date.parse(pinRecord.lockedUntilIso) > nowMs) {
        return {
          success: false,
          bookingStatus: booking.status,
          remainingAttempts: 0,
          isLocked: true,
          lockedUntilIso: pinRecord.lockedUntilIso,
          supportAlertTriggered: true,
          message: 'PIN entry is locked for 15 minutes after 5 failed attempts. Support has been alerted.',
        };
      }

      // Reset attempts if an earlier lockout has expired
      let currentFailedAttempts = Number(pinRecord.failedAttempts || 0);
      if (pinRecord.lockedUntilIso && Date.parse(pinRecord.lockedUntilIso) <= nowMs) {
        currentFailedAttempts = 0;
      }

      if (!/^\d{4}$/.test(enteredPin)) {
        throw makeError('Entered PIN must be exactly 4 numeric digits.', 400);
      }

      if (constantTimePinEquals(enteredPin, String(pinRecord.pinCode))) {
        await tx.updateBookingPin(bookingId, {
          failedAttempts: 0,
          lockedUntilIso: null,
          biometricVerified: true,
          pinVerified: true,
          verifiedAtIso: nowIso,
        });
        await tx.updateBooking(bookingId, {
          status: 'in_progress',
          biometricVerified: true,
          pinVerified: true,
          startedAtIso: nowIso,
        });
        return {
          success: true,
          bookingStatus: 'in_progress',
          remainingAttempts: MAX_PIN_ATTEMPTS,
          isLocked: false,
          message: 'Biometric and 4-digit PIN verified. Appointment is now in progress.',
        };
      }

      const nextFailed = currentFailedAttempts + 1;
      const shouldLock = nextFailed >= MAX_PIN_ATTEMPTS;
      const lockedUntilIso = shouldLock ? new Date(nowMs + PIN_LOCKOUT_MS).toISOString() : null;

      await tx.updateBookingPin(bookingId, {
        failedAttempts: nextFailed,
        lockedUntilIso,
        supportAlertTriggered: shouldLock || Boolean(pinRecord.supportAlertTriggered),
      });

      if (shouldLock) {
        const alertId = `alert_pin_${bookingId}_${nowMs}`;
        await tx.saveSupportSecurityAlert({
          id: alertId,
          bookingId,
          clientId: booking.clientId,
          techId: booking.techId,
          alertType: 'pin_lockout',
          message: `5 consecutive failed PIN attempts on booking ${bookingId}. Entry locked for 15 minutes.`,
          createdAtIso: nowIso,
          isResolved: false,
        });
        return {
          success: false,
          bookingStatus: booking.status,
          remainingAttempts: 0,
          isLocked: true,
          lockedUntilIso,
          supportAlertTriggered: true,
          alertId,
          message: 'PIN entry locked for 15 minutes after 5 failed attempts. Support and Admin have been notified.',
        };
      }

      const remaining = MAX_PIN_ATTEMPTS - nextFailed;
      return {
        success: false,
        bookingStatus: booking.status,
        remainingAttempts: remaining,
        isLocked: false,
        supportAlertTriggered: false,
        message: `Incorrect 4-digit PIN. ${remaining} ${remaining === 1 ? 'attempt' : 'attempts'} remaining.`,
      };
    });
  }

  async completeAppointmentAndSettle({ actorUid, payload }) {
    if (!actorUid || typeof actorUid !== 'string') {
      throw makeError('Authentication required.', 401, 'unauthenticated');
    }
    const clean = stripPrototypeKeys(payload || {});
    const bookingId = sanitiseFirestoreId(clean.bookingId || '', 'bookingId');
    const photoSource = sanitiseSingleLine(String(clean.photoSource || ''), 32).toLowerCase();
    const liveCompletionPhotoUrl = sanitiseSingleLine(String(clean.liveCompletionPhotoUrl || ''), 500);

    if (photoSource !== 'camera') {
      throw makeError(
        'Appointment Completion Lock: only live in-app camera captures (photoSource: "camera") are permitted.',
        400,
        'failed-precondition'
      );
    }
    if (!isValidFirebaseStorageHttpsUrl(liveCompletionPhotoUrl)) {
      throw makeError(
        'Appointment Completion Lock: a valid HTTPS Firebase Storage liveCompletionPhotoUrl is required.',
        400,
        'failed-precondition'
      );
    }

    const nowIso = this.nowFn().toISOString();

    return this.store.runTransaction(async (tx) => {
      const booking = await tx.getBooking(bookingId);
      if (!booking) {
        throw makeError(`Booking ${bookingId} not found.`, 404, 'not-found');
      }
      if (booking.techId !== actorUid) {
        throw makeError(
          'Access denied: only the assigned nail technician may complete this booking.',
          403,
          'permission-denied'
        );
      }
      if (booking.status === 'completed') {
        return {
          completed: true,
          idempotentReplay: true,
          bookingId,
          bookingStatus: 'completed',
          liveCompletionPhotoUrl: booking.liveCompletionPhotoUrl,
        };
      }
      if (booking.status !== 'in_progress') {
        throw makeError(
          `Cannot complete booking ${bookingId} from status "${booking.status}". Start lock must run first.`,
          400,
          'failed-precondition'
        );
      }

      const grossTotalCents =
        typeof booking.grossTotalCents === 'number'
          ? Math.round(booking.grossTotalCents)
          : Math.round(Number(booking.totalPriceZar || 0) * 100);
      if (!Number.isFinite(grossTotalCents) || grossTotalCents < MIN_CATALOGUE_PRICE_CENTS) {
        throw makeError('Booking has invalid pre-voucher gross total.', 400);
      }

      const chairFeeCents = Math.max(0, Math.round(Number(booking.chairFeeCents || 0)));
      if (chairFeeCents * 100 > grossTotalCents * MAX_CHAIR_FEE_PCT) {
        throw makeError('Booking chair fee exceeds 35% cap.', 400, 'failed-precondition');
      }

      const techProfile = await tx.getTechProfile(booking.techId);
      const completedCount = Number(techProfile?.completedBookingsCount || 0);
      const isFoundingZeroFee = completedCount < FOUNDING_ZERO_FEE_BOOKINGS && !booking.collusionFeeOverride;
      const platformFeeCents =
        typeof booking.platformFeeCents === 'number'
          ? Math.round(booking.platformFeeCents)
          : isFoundingZeroFee
            ? 0
            : Math.round(grossTotalCents * PLATFORM_FEE_RATE);
      const techNetCents = grossTotalCents - platformFeeCents - chairFeeCents;

      await tx.updateBooking(bookingId, {
        status: 'completed',
        liveCompletionPhotoUrl,
        completionPhotoSource: 'camera',
        completedAtIso: nowIso,
      });

      const ledgerEntries = [
        {
          id: `led_settle_plat_${bookingId}`,
          idempotencyKey: `settle:${bookingId}:platform`,
          userId: 'glossit_platform',
          entryType: 'platform_commission_15pct',
          amountZarCents: platformFeeCents,
          amountZar: platformFeeCents / 100,
          direction: 'credit',
          description:
            platformFeeCents === 0
              ? `Founding Artist 0% platform fee on booking ${bookingId}`
              : `15% platform fee on completed booking ${bookingId}`,
          bookingId,
          createdAtIso: nowIso,
        },
        ...(chairFeeCents > 0
          ? [
              {
                id: `led_settle_salon_${bookingId}`,
                idempotencyKey: `settle:${bookingId}:salon`,
                userId: booking.salonOwnerId || booking.venueId,
                entryType: 'salon_chair_fee_credit',
                amountZarCents: chairFeeCents,
                amountZar: chairFeeCents / 100,
                direction: 'credit',
                description: `Partner salon chair-use credit for booking ${bookingId}`,
                bookingId,
                createdAtIso: nowIso,
              },
            ]
          : []),
        {
          id: `led_settle_tech_${bookingId}`,
          idempotencyKey: `settle:${bookingId}:tech`,
          userId: booking.techId,
          entryType: 'tech_net_earning',
          amountZarCents: techNetCents,
          amountZar: techNetCents / 100,
          direction: 'credit',
          description: `Net artist earnings for completed booking ${bookingId}`,
          bookingId,
          createdAtIso: nowIso,
        },
      ];

      for (const entry of ledgerEntries) {
        await tx.appendLedgerEntry(entry);
      }

      await tx.incrementTechCompletedCount(booking.techId, 1);
      await tx.creditEarningsWallet({
        walletId: `tech_${booking.techId}`,
        ownerId: booking.techId,
        beneficiaryType: 'tech',
        amountCents: techNetCents,
        nowIso,
      });

      if (chairFeeCents > 0 && booking.salonOwnerId) {
        await tx.creditEarningsWallet({
          walletId: `salon_${booking.salonOwnerId}`,
          ownerId: booking.salonOwnerId,
          beneficiaryType: 'salon_partner',
          amountCents: chairFeeCents,
          nowIso,
        });
      }

      return {
        completed: true,
        idempotentReplay: false,
        bookingId,
        bookingStatus: 'completed',
        liveCompletionPhotoUrl,
        grossTotalCents,
        platformFeeCents,
        chairFeeCents,
        techNetCents,
      };
    });
  }

  async cancelBooking({ actorUid, payload }) {
    if (!actorUid || typeof actorUid !== 'string') {
      throw makeError('Authentication required.', 401, 'unauthenticated');
    }
    const clean = stripPrototypeKeys(payload || {});
    const bookingId = sanitiseFirestoreId(clean.bookingId || '', 'bookingId');
    const reason = sanitiseSingleLine(String(clean.reason || ''), 240);
    const nowMs = this.nowFn().getTime();
    const nowIso = new Date(nowMs).toISOString();

    return this.store.runTransaction(async (tx) => {
      const booking = await tx.getBooking(bookingId);
      if (!booking) {
        throw makeError(`Booking ${bookingId} not found.`, 404, 'not-found');
      }
      const isClient = booking.clientId === actorUid;
      const isTech = booking.techId === actorUid;
      if (!isClient && !isTech) {
        throw makeError(
          'Access denied: only the booking client or nail artist may cancel.',
          403,
          'permission-denied'
        );
      }
      if (booking.status !== 'pending_payment' && booking.status !== 'confirmed') {
        throw makeError(
          `Booking ${bookingId} cannot be cancelled from status "${booking.status}".`,
          400,
          'failed-precondition'
        );
      }

      const paidCents =
        booking.status === 'pending_payment'
          ? Math.max(0, Math.round(Number(booking.walletAppliedCents || 0)))
          : booking.expectedGatewayDueCents != null || booking.walletAppliedCents != null
            ? Math.max(
                0,
                Math.round(Number(booking.expectedGatewayDueCents || 0)) +
                  Math.round(Number(booking.walletAppliedCents || 0))
              )
            : Math.max(
                0,
                Math.round(Number(booking.grossTotalCents ?? Number(booking.totalPriceZar || 0) * 100))
              );

      if (isClient) {
        const scheduledMs = Date.parse(booking.scheduledAtIso || '');
        if (!Number.isNaN(scheduledMs) && nowMs > scheduledMs + NO_SHOW_CUTOFF_MS) {
          await tx.updateBooking(bookingId, {
            status: 'no_show_review',
            cancelledAtIso: nowIso,
            ...(reason ? { cancellationReason: reason } : {}),
          });
          await tx.incrementUserField(booking.clientId, 'noShowStrikesLast90Days', 1);
          await tx.cancelBookingReminders(bookingId, nowIso);
          return {
            ok: false,
            refunded: false,
            status: 'no_show_review',
            refundedCents: 0,
            selfServiceRefundBlocked: true,
            message: 'Past the 15-minute no-show cutoff. Self-service refund is blocked and routed to Admin review.',
          };
        }

        // Read prior cancellations before any writes
        const cutoffIso = new Date(nowMs - COLLUSION_WINDOW_MS).toISOString();
        const priorCancels = await tx.countRecentClientTechCancellations(
          booking.clientId,
          booking.techId,
          cutoffIso
        );
        const totalCancelsIn30Days = priorCancels + 1;

        await tx.updateBooking(bookingId, {
          status: 'cancelled_by_client',
          cancelledAtIso: nowIso,
          ...(reason ? { cancellationReason: reason } : {}),
        });
        if (paidCents > 0) {
          await tx.creditClientWallet({
            clientId: booking.clientId,
            amountCents: paidCents,
            nowIso,
          });
          await tx.appendLedgerEntry({
            id: `led_cancel_client_${bookingId}`,
            idempotencyKey: `cancel_client:${bookingId}`,
            userId: booking.clientId,
            entryType: 'client_late_cancel_refund',
            amountZarCents: paidCents,
            amountZar: paidCents / 100,
            direction: 'credit',
            description: `100% Glossit Wallet refund for cancelled booking ${bookingId}`,
            bookingId,
            createdAtIso: nowIso,
          });
        }
        await tx.incrementUserField(booking.clientId, 'cancellationStrikesLast90Days', 1);

        if (totalCancelsIn30Days >= 2) {
          await tx.saveCollusionFlag({
            id: `col_cancel_${bookingId}_${crypto.randomUUID().slice(0, 6)}`,
            flagType: 'repeated_client_tech_cancellation',
            bookingId,
            clientId: booking.clientId,
            techId: booking.techId,
            cancellationsIn30Days: totalCancelsIn30Days,
            createdAtIso: nowIso,
          });
        }

        await tx.cancelBookingReminders(bookingId, nowIso);
        return {
          ok: true,
          refunded: true,
          status: 'cancelled_by_client',
          refundedCents: paidCents,
          message: '100% credited to your Glossit Wallet.',
        };
      }

      // Tech cancellation
      await tx.updateBooking(bookingId, {
        status: 'cancelled_by_tech',
        cancelledAtIso: nowIso,
        ...(reason ? { cancellationReason: reason } : {}),
      });
      if (paidCents > 0) {
        await tx.creditClientWallet({
          clientId: booking.clientId,
          amountCents: paidCents,
          nowIso,
        });
        await tx.appendLedgerEntry({
          id: `led_cancel_tech_${bookingId}`,
          idempotencyKey: `cancel_tech:${bookingId}`,
          userId: booking.clientId,
          entryType: 'tech_cancel_full_refund',
          amountZarCents: paidCents,
          amountZar: paidCents / 100,
          direction: 'credit',
          description: `100% tech cancellation wallet refund for booking ${bookingId}`,
          bookingId,
          createdAtIso: nowIso,
        });
      }

      const voucherCode = `GLOSSIT_CARE_${bookingId.replace(/[^A-Za-z0-9]/g, '').toUpperCase().slice(0, 10)}_${crypto.randomBytes(2).toString('hex').toUpperCase()}`;
      const voucher = {
        id: `vch_care_${bookingId}`,
        code: voucherCode.slice(0, 40),
        discountType: 'fixed_zar',
        discountValue: 75,
        discountAmountZar: 75,
        minSpendZar: 250,
        maxRedemptions: 1,
        currentRedemptions: 0,
        perUserLimit: 1,
        maxUses: 1,
        currentUses: 0,
        isActive: true,
        assignedToUserId: booking.clientId,
        issuedForReason: 'Tech cancellation courtesy voucher',
        expiresAtIso: new Date(nowMs + 90 * 24 * 60 * 60_000).toISOString(),
      };
      await tx.saveVoucher(voucher);
      await tx.incrementTechCancellations90d(booking.techId, 1);
      await tx.cancelBookingReminders(bookingId, nowIso);

      return {
        ok: true,
        refunded: true,
        status: 'cancelled_by_tech',
        refundedCents: paidCents,
        apologyVoucher: voucher,
        message: `100% credited to client Glossit Wallet plus single-use voucher ${voucher.code} (R75 off, min spend R250).`,
      };
    });
  }
}

export class InMemoryBookingLifecycleStore {
  constructor({
    users = [],
    looks = [],
    venues = [],
    chairSlots = [],
    techProfiles = [],
    vouchers = [],
    wallets = [],
    bookings = [],
    bookingPins = [],
  } = {}) {
    this.users = new Map(users.map((u) => [u.id, { ...u }]));
    this.looks = new Map(looks.map((l) => [l.id, { ...l }]));
    this.venues = new Map(venues.map((v) => [v.id, { ...v }]));
    this.chairSlots = new Map(chairSlots.map((s) => [s.slotId || s.id, { ...s }]));
    this.techProfiles = new Map(techProfiles.map((t) => [t.userId || t.id, { ...t }]));
    this.vouchers = new Map(vouchers.map((v) => [v.id, { ...v }]));
    this.voucherRedemptions = new Map();
    this.wallets = new Map(wallets.map((w) => [w.id || w.clientId || w.techId, { ...w }]));
    this.bookings = new Map(bookings.map((b) => [b.id, { ...b }]));
    this.bookingPins = new Map(bookingPins.map((p) => [p.bookingId, { ...p }]));
    this.ledgerEntries = [];
    this.supportSecurityAlerts = [];
    this.collusionFlags = [];
    this.deviceClients = new Map();
    this.scheduledReminders = [];
  }

  async recordCollusionFlag(flag) {
    this.collusionFlags.push(flag);
  }

  async runTransaction(fn) {
    const tx = {
      getUser: async (uid) => this.users.get(uid) || null,
      getLook: async (lookId) => this.looks.get(lookId) || null,
      getVenue: async (venueId) => this.venues.get(venueId) || null,
      getChairSlot: async (slotId) => this.chairSlots.get(slotId) || null,
      getTechProfile: async (techId) => this.techProfiles.get(techId) || null,
      getVoucherByCode: async (code) => {
        for (const v of this.vouchers.values()) {
          if (String(v.code || '').toUpperCase() === code.toUpperCase()) return v;
        }
        return null;
      },
      getUserVoucherRedemptionCount: async (voucherId, uid) =>
        this.voucherRedemptions.get(`${voucherId}_${uid}`) || 0,
      markVoucherRedeemed: async (voucherId, uid) => {
        const v = this.vouchers.get(voucherId);
        if (v) {
          v.currentRedemptions = Number(v.currentRedemptions ?? v.currentUses ?? 0) + 1;
          v.currentUses = v.currentRedemptions;
        }
        const key = `${voucherId}_${uid}`;
        this.voucherRedemptions.set(key, (this.voucherRedemptions.get(key) || 0) + 1);
      },
      getDeviceClientIds: async (deviceId) =>
        Array.from(this.deviceClients.get(deviceId) || []),
      recordDeviceClient: async (deviceId, uid) => {
        const set = this.deviceClients.get(deviceId) || new Set();
        set.add(uid);
        this.deviceClients.set(deviceId, set);
      },
      saveCollusionFlag: async (flag) => {
        this.collusionFlags.push(flag);
      },
      getClientWallet: async (uid) => this.wallets.get(uid) || null,
      debitClientWallet: async ({ clientId, amountCents, bookingId, nowIso }) => {
        const w = this.wallets.get(clientId) || {
          clientId,
          balanceCents: 0,
          supportsCashWithdrawal: false,
        };
        w.balanceCents = Math.max(0, Number(w.balanceCents || 0) - amountCents);
        w.supportsCashWithdrawal = false;
        w.updatedAtIso = nowIso;
        this.wallets.set(clientId, w);
        this.ledgerEntries.push({
          id: `led_wspend_${bookingId}_${this.ledgerEntries.length + 1}`,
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
      saveBooking: async (booking) => {
        this.bookings.set(booking.id, { ...booking });
      },
      getBooking: async (bookingId) => this.bookings.get(bookingId) || null,
      updateBooking: async (bookingId, patch) => {
        const existing = this.bookings.get(bookingId);
        if (existing) {
          this.bookings.set(bookingId, { ...existing, ...patch });
        }
      },
      saveBookingPin: async (pinDoc) => {
        this.bookingPins.set(pinDoc.bookingId, { ...pinDoc });
      },
      getBookingPin: async (bookingId) => this.bookingPins.get(bookingId) || null,
      updateBookingPin: async (bookingId, patch) => {
        const existing = this.bookingPins.get(bookingId);
        if (existing) {
          const next = { ...existing, ...patch };
          if (patch.lockedUntilIso === null) delete next.lockedUntilIso;
          this.bookingPins.set(bookingId, next);
        }
      },
      saveSupportSecurityAlert: async (alert) => {
        this.supportSecurityAlerts.push(alert);
      },
      appendLedgerEntry: async (entry) => {
        if (!this.ledgerEntries.some((e) => e.id === entry.id)) {
          this.ledgerEntries.push(entry);
        }
      },
      incrementTechCompletedCount: async (techId, delta) => {
        const prof = this.techProfiles.get(techId) || { userId: techId, completedBookingsCount: 0 };
        prof.completedBookingsCount = Number(prof.completedBookingsCount || 0) + delta;
        this.techProfiles.set(techId, prof);
      },
      incrementTechCancellations90d: async (techId, delta) => {
        const prof = this.techProfiles.get(techId) || { userId: techId, cancellationsLast90Days: 0 };
        prof.cancellationsLast90Days = Number(prof.cancellationsLast90Days || 0) + delta;
        this.techProfiles.set(techId, prof);
      },
      incrementUserField: async (uid, field, delta) => {
        const u = this.users.get(uid) || { id: uid };
        u[field] = Number(u[field] || 0) + delta;
        this.users.set(uid, u);
      },
      countRecentClientTechCancellations: async (clientId, techId, cutoffIso) => {
        let count = 0;
        for (const b of this.bookings.values()) {
          if (
            b.clientId === clientId &&
            b.techId === techId &&
            b.status === 'cancelled_by_client' &&
            (!b.cancelledAtIso || b.cancelledAtIso >= cutoffIso)
          ) {
            count++;
          }
        }
        return count;
      },
      saveVoucher: async (voucher) => {
        this.vouchers.set(voucher.id, voucher);
      },
      cancelBookingReminders: async (bookingId, nowIso) => {
        for (const r of this.scheduledReminders) {
          if (r.bookingId === bookingId && r.status === 'scheduled') {
            r.status = 'cancelled';
            r.cancelledAtIso = nowIso;
          }
        }
      },
    };
    return fn(tx);
  }
}
