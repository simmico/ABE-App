import crypto from 'node:crypto';
import {
  sanitiseFirestoreId,
  sanitiseSingleLine,
  stripPrototypeKeys,
  validateCommercialVenue,
  validateLaunchCity,
} from '../security/sanitiser.js';
import {
  decryptPeachEncryptedWebhook,
  verifyGatewayWebhookSignature,
} from './signatureVerifier.js';

const FORBIDDEN_KEYS = new Set(['__proto__', 'constructor', 'prototype']);

function getHeaderCaseInsensitive(headers, name) {
  if (!headers || typeof headers !== 'object') return '';
  const target = name.toLowerCase();
  for (const [k, v] of Object.entries(headers)) {
    if (k.toLowerCase() === target) return String(v || '');
  }
  return '';
}

export function parsePeachWebhookBody(rawText, contentType = '') {
  const trimmed = String(rawText || '').trim();
  const isForm =
    String(contentType || '').toLowerCase().includes('application/x-www-form-urlencoded') ||
    (!trimmed.startsWith('{') && !trimmed.startsWith('[') && trimmed.includes('='));

  if (!isForm) {
    return stripPrototypeKeys(JSON.parse(trimmed));
  }

  const params = new URLSearchParams(trimmed);
  const root = Object.create(null);
  for (const [rawKey, val] of params.entries()) {
    const parts = rawKey
      .replace(/\[([^\]]*)\]/g, '.$1')
      .split('.')
      .filter((p) => p.length > 0);
    if (parts.length === 0 || parts.some((p) => FORBIDDEN_KEYS.has(p))) {
      throw new Error('Security rejection: invalid form parameter key.');
    }
    let cursor = root;
    for (let i = 0; i < parts.length - 1; i++) {
      const part = parts[i];
      if (!cursor[part] || typeof cursor[part] !== 'object') {
        cursor[part] = Object.create(null);
      }
      cursor = cursor[part];
    }
    cursor[parts[parts.length - 1]] = val;
  }
  return stripPrototypeKeys(root);
}

/**
 * Idempotent South African Peach Payments (Growth Plan) webhook processor.
 *
 * Enforces `peach_payments` only, verifies HMAC-SHA256 signatures, enforces positive
 * ZAR amounts, Strict Venue-Only checks, pending_payment -> confirmed state guards,
 * records cardFingerprint / registrationId for EGM-07 anti-collusion, generates a
 * CSPRNG 4-digit client-only PIN, appends an immutable ledger record, and triggers
 * confirmation notifications.
 */
export class PaymentWebhookProcessor {
  constructor({ store, notificationDispatcher, secrets, pinGenerator } = {}) {
    this.store = store || new InMemoryWebhookStore();
    this.notificationDispatcher = notificationDispatcher;
    this.secrets = secrets || {};
    this.pinGenerator = pinGenerator || (() => String(crypto.randomInt(1000, 10000)));
  }

  async processWebhook({
    provider,
    rawBody,
    signatureHeader,
    headers = null,
    webhookUrl = '',
    contentType = '',
  }) {
    const cleanProvider = sanitiseSingleLine(provider, 32).toLowerCase();
    if (cleanProvider !== 'peach_payments') {
      const error = new Error(
        `Unsupported payment webhook provider "${cleanProvider}". Only peach_payments is accepted.`
      );
      error.statusCode = 400;
      throw error;
    }

    const secret = this.secrets[cleanProvider];
    const ivHex = getHeaderCaseInsensitive(headers, 'x-initialization-vector');
    const authTagHex = getHeaderCaseInsensitive(headers, 'x-authentication-tag');
    const checkoutSig = getHeaderCaseInsensitive(headers, 'x-webhook-signature');

    let rawText;
    if (!signatureHeader && !checkoutSig && ivHex && authTagHex) {
      try {
        rawText = decryptPeachEncryptedWebhook({
          rawBody,
          ivHex,
          authTagHex,
          secretHex: secret,
        });
      } catch {
        const error = new Error(`Invalid ${cleanProvider} encrypted webhook payload.`);
        error.statusCode = 401;
        throw error;
      }
    } else {
      const signatureValid = verifyGatewayWebhookSignature({
        provider: cleanProvider,
        rawBody,
        signatureHeader,
        headers,
        webhookUrl,
        secret,
      });
      if (!signatureValid) {
        const error = new Error(`Invalid ${cleanProvider} webhook signature.`);
        error.statusCode = 401;
        throw error;
      }
      rawText = Buffer.isBuffer(rawBody) ? rawBody.toString('utf8') : String(rawBody || '');
    }

    const effectiveContentType =
      contentType || getHeaderCaseInsensitive(headers, 'content-type');
    const parsed = parsePeachWebhookBody(rawText, effectiveContentType);
    const normalised = normaliseGatewayPayload(cleanProvider, parsed);

    if (!normalised.isPaidEvent) {
      return {
        status: 'ignored_non_settlement_event',
        provider: cleanProvider,
        eventType: normalised.eventType,
      };
    }

    if (normalised.currency !== 'ZAR') {
      throw new Error(`Unsupported currency "${normalised.currency}". Glossit settles strictly in ZAR.`);
    }

    if (!Number.isInteger(normalised.amountPaidCents) || normalised.amountPaidCents <= 0) {
      throw new Error('Settlement amountPaidCents must be a positive integer.');
    }

    const dedupeKey = sanitiseFirestoreId(
      `${cleanProvider}_${normalised.idempotencyKey}`,
      'dedupeKey'
    );
    const existingWebhook = await this.store.getProcessedWebhook(dedupeKey);
    if (existingWebhook) {
      return {
        status: 'already_processed',
        idempotentReplay: true,
        bookingId: existingWebhook.bookingId,
        reference: existingWebhook.reference,
      };
    }

    const booking = await this.store.getBooking(normalised.bookingId);
    if (!booking) {
      const error = new Error(`Booking ${normalised.bookingId} not found.`);
      error.statusCode = 404;
      throw error;
    }

    if (booking.status !== 'pending_payment') {
      return {
        status: 'already_processed',
        idempotentReplay: true,
        bookingId: booking.id,
        reference: booking.paymentReference || normalised.reference,
      };
    }

    // Strict Venue-Only Policy verification
    const venueCheck = validateCommercialVenue({
      venueType: booking.venueType,
      venueId: booking.venueId,
      venueAddress: booking.venueAddress || '',
    });
    validateLaunchCity(booking.city);

    if (typeof this.store.verifyCommercialVenueExists === 'function') {
      const venueVerified = await this.store.verifyCommercialVenueExists(venueCheck.venueId);
      if (!venueVerified) {
        throw new Error('Strict Venue-Only Policy: referenced commercial venue is not verified.');
      }
    }

    const expectedDueCents =
      typeof booking.expectedGatewayDueCents === 'number'
        ? Math.round(booking.expectedGatewayDueCents)
        : Math.round(Number(booking.totalPriceZar || 0) * 100);

    if (!Number.isFinite(expectedDueCents) || expectedDueCents <= 0) {
      throw new Error(`Booking ${booking.id} is missing a valid positive expected ZAR amount.`);
    }

    if (normalised.amountPaidCents !== expectedDueCents) {
      throw new Error(
        `Amount mismatch for booking ${booking.id}: expected ${expectedDueCents} cents, got ${normalised.amountPaidCents} cents.`
      );
    }

    const pinCode = this.pinGenerator();
    if (!/^\d{4}$/.test(pinCode)) {
      throw new Error('Generated booking PIN must be exactly 4 digits.');
    }

    const nowIso = new Date().toISOString();
    const commitOutcome = await this.store.commitConfirmedBooking({
      dedupeKey,
      bookingId: booking.id,
      clientId: booking.clientId,
      techId: booking.techId,
      provider: cleanProvider,
      reference: normalised.reference,
      amountPaidCents: normalised.amountPaidCents,
      pinCode,
      cardFingerprint: normalised.cardFingerprint,
      registrationId: normalised.registrationId,
      cardMeta: normalised.cardMeta,
      nowIso,
    });

    if (commitOutcome && commitOutcome.idempotentReplay) {
      return {
        status: 'already_processed',
        idempotentReplay: true,
        bookingId: booking.id,
        reference: normalised.reference,
      };
    }

    let notificationResult = null;
    if (this.notificationDispatcher) {
      notificationResult = await this.notificationDispatcher.sendBookingConfirmedNotifications({
        bookingId: booking.id,
        clientId: booking.clientId,
        clientName: booking.clientName,
        clientEmail: booking.clientEmail,
        clientPhone: booking.clientPhone,
        techId: booking.techId,
        techName: booking.techName,
        venueName: booking.venueName,
        venueAddress: booking.venueAddress,
        city: booking.city,
        scheduledAtIso: booking.scheduledAtIso,
        amountPaidZarCents: normalised.amountPaidCents,
        clientBookingPin: pinCode,
      });
    }

    return {
      status: 'confirmed',
      idempotentReplay: false,
      provider: cleanProvider,
      bookingId: booking.id,
      reference: normalised.reference,
      amountPaidCents: normalised.amountPaidCents,
      cardFingerprint: normalised.cardFingerprint,
      registrationId: normalised.registrationId,
      collusionFlagged: Boolean(commitOutcome?.collusionFlagged),
      pinGenerated: true,
      notificationsDispatched: notificationResult ? notificationResult.dispatched.length : 0,
    };
  }
}

function buildCardFingerprint(body, registrationId) {
  const explicit = sanitiseSingleLine(
    String(body.cardFingerprint || body.card?.fingerprint || ''),
    128
  );
  if (explicit) {
    return explicit;
  }
  const bin = sanitiseSingleLine(String(body.card?.bin || ''), 12);
  const last4 = sanitiseSingleLine(String(body.card?.last4 || ''), 4);
  const expMonth = sanitiseSingleLine(String(body.card?.expiryMonth || ''), 2);
  const expYear = sanitiseSingleLine(String(body.card?.expiryYear || ''), 4);
  if (bin && last4) {
    return crypto
      .createHash('sha256')
      .update(`${bin}:${last4}:${expMonth}:${expYear}`)
      .digest('hex')
      .slice(0, 32);
  }
  return registrationId || null;
}

export function normaliseGatewayPayload(provider, body) {
  if (!body || typeof body !== 'object') {
    throw new Error('Malformed webhook JSON payload.');
  }

  if (provider !== 'peach_payments') {
    const err = new Error(`Unsupported payment webhook provider: ${provider}`);
    err.statusCode = 400;
    throw err;
  }

  const resultCode = String(body.result?.code || body['result.code'] || '');
  const isSuccess = /^000\.(000|100)\./.test(resultCode) || body.status === 'succeeded';
  const eventType = sanitiseSingleLine(String(body.type || body.paymentType || 'payment'), 64);
  if (!isSuccess) {
    return { eventType, isPaidEvent: false };
  }

  let custom = body.customParameters || {};
  if (typeof custom.auxData === 'string' && !custom.bookingId) {
    try {
      const aux = stripPrototypeKeys(JSON.parse(custom.auxData));
      custom = { ...aux, ...custom };
    } catch {
      // Ignore malformed auxData and rely on explicit customParameters.
    }
  }
  const reference = sanitiseFirestoreId(
    String(body.merchantTransactionId || body.checkoutId || body.id || ''),
    'reference'
  );
  const bookingId = sanitiseFirestoreId(String(custom.bookingId || ''), 'bookingId');
  const idempotencyKey = sanitiseFirestoreId(
    String(custom.idempotencyKey || body.ndc || reference),
    'idempotencyKey'
  );
  const amountCents = Math.round(Number(body.amount || 0) * 100);
  const rawRegId = String(body.registrationId || body.card?.registrationId || custom.registrationId || '');
  const registrationId = rawRegId.trim() ? sanitiseSingleLine(rawRegId, 160) : null;
  const cardFingerprint = buildCardFingerprint(body, registrationId);

  const last4 = sanitiseSingleLine(String(body.card?.last4 || ''), 4);
  const cardMeta =
    registrationId && /^\d{4}$/.test(last4)
      ? {
          last4,
          cardBrand: sanitiseSingleLine(String(body.paymentBrand || body.card?.brand || 'Card'), 40),
          expiryMonth: sanitiseSingleLine(String(body.card?.expiryMonth || '01'), 2).padStart(2, '0'),
          expiryYear: sanitiseSingleLine(String(body.card?.expiryYear || '29'), 4),
          bankName: sanitiseSingleLine(String(body.card?.issuer || ''), 80),
        }
      : null;

  return {
    eventType,
    isPaidEvent: true,
    reference,
    bookingId,
    idempotencyKey,
    amountPaidCents: amountCents,
    currency: sanitiseSingleLine(String(body.currency || 'ZAR'), 8).toUpperCase(),
    registrationId,
    cardFingerprint,
    cardMeta,
  };
}

export class InMemoryWebhookStore {
  constructor(seedBookings = []) {
    this.bookings = new Map();
    this.bookingPins = new Map();
    this.processedWebhooks = new Map();
    this.ledgerEntries = [];
    this.savedCardTokens = new Map();
    this.cardFingerprints = new Map(); // fingerprint -> Set(clientIds)
    this.collusionFlags = [];
    for (const b of seedBookings) {
      this.bookings.set(b.id, { ...b });
    }
  }

  async getProcessedWebhook(dedupeKey) {
    return this.processedWebhooks.get(dedupeKey) || null;
  }

  async getBooking(bookingId) {
    return this.bookings.get(bookingId) || null;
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
    if (this.processedWebhooks.has(dedupeKey)) {
      return { idempotentReplay: true };
    }
    const existing = this.bookings.get(bookingId);
    if (!existing) {
      throw new Error(`Booking ${bookingId} missing during transaction commit.`);
    }
    if (existing.status !== 'pending_payment') {
      return { idempotentReplay: true };
    }

    let collusionFlagged = false;
    if (cardFingerprint) {
      const seenClients = this.cardFingerprints.get(cardFingerprint) || new Set();
      if (seenClients.size > 0 && !seenClients.has(clientId)) {
        collusionFlagged = true;
        this.collusionFlags.push({
          id: `col_card_${this.collusionFlags.length + 1}`,
          flagType: 'duplicate_card_fingerprint',
          bookingId,
          clientId,
          techId,
          cardFingerprint,
          registrationId,
          priorClientIds: Array.from(seenClients),
          createdAtIso: nowIso,
        });
      }
      seenClients.add(clientId);
      this.cardFingerprints.set(cardFingerprint, seenClients);
    }

    this.bookings.set(bookingId, {
      ...existing,
      status: 'confirmed',
      paymentProvider: provider,
      paymentReference: reference,
      confirmedAtIso: nowIso,
      ...(cardFingerprint ? { cardFingerprint } : {}),
      ...(registrationId ? { registrationId } : {}),
    });

    this.bookingPins.set(bookingId, {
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

    this.ledgerEntries.push({
      id: `led_wh_${this.ledgerEntries.length + 1}`,
      idempotencyKey: dedupeKey,
      userId: clientId,
      entryType: 'booking_gross_payment',
      amountZarCents: amountPaidCents,
      direction: 'credit',
      description: `Upfront ${provider} ZAR payment confirmed (${reference})`,
      bookingId,
      createdAtIso: nowIso,
    });

    if (registrationId && cardMeta) {
      const tokenId = `tok_pp_${sanitiseFirestoreId(registrationId, 'registrationId').slice(0, 48)}`;
      this.savedCardTokens.set(tokenId, {
        id: tokenId,
        clientId,
        provider,
        authorizationCode: registrationId,
        ...cardMeta,
        createdAtIso: nowIso,
      });
    }

    this.processedWebhooks.set(dedupeKey, {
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
  }
}
