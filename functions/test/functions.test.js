import test from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';

import {
  computeHmacSignature,
  verifyPeachSignature,
  verifyPeachCheckoutWebhookSignature,
  verifyGatewayWebhookSignature,
} from '../src/webhooks/signatureVerifier.js';
import {
  InMemoryWebhookStore,
  PaymentWebhookProcessor,
  normaliseGatewayPayload,
  parsePeachWebhookBody,
} from '../src/webhooks/paymentWebhookProcessor.js';
import {
  AppointmentNotificationDispatcher,
  InMemoryNotificationTransport,
  ScheduledReminderJob,
} from '../src/notifications/reminderDispatcher.js';
import {
  InMemoryOnboardingStore,
  PublicOnboardingHandlers,
} from '../src/publicApi/onboardingHandlers.js';
import {
  BookingLifecycleService,
  InMemoryBookingLifecycleStore,
  buildPeachCheckoutV2Payload,
  buildPeachMerchantTransactionId,
  calculateChairFeeCents,
} from '../src/booking/bookingLifecycleHandlers.js';
import {
  DisputeResolutionHandler,
  InMemoryDisputeStore,
} from '../src/disputes/disputeHandlers.js';
import {
  InMemoryPayoutBatchStore,
  PeachPayoutAdapter,
  PayoutBatchService,
  buildPeachRealtimeEftPayoutItem,
} from '../src/payouts/payoutBatchHandler.js';
import { SlidingWindowRateLimiter, sanitiseText } from '../src/security/sanitiser.js';

const PEACH_SECRET = 'whsec_test_peach_za_secret_67890';
const SECRETS = {
  peach_payments: PEACH_SECRET,
};

function seedBooking(overrides = {}) {
  return {
    id: 'bk_za_1001',
    clientId: 'client_zara',
    clientName: 'Zara Daniels',
    clientEmail: 'zara@glossit.co.za',
    clientPhone: '+27821234567',
    techId: 'tech_nadia',
    techName: 'Nadia Jacobs',
    venueType: 'verified_studio',
    venueId: 'venue_cpt_seapoint_01',
    venueName: 'Atelier Rose Studio, Sea Point',
    venueAddress: '118 Regent Road, Sea Point, Cape Town',
    city: 'CPT',
    scheduledAtIso: '2026-12-01T10:00:00.000Z',
    expectedGatewayDueCents: 35000,
    totalPriceZar: 350,
    grossTotalCents: 35000,
    status: 'pending_payment',
    ...overrides,
  };
}

test('Peach Payments signature verification rejects tampered bodies, wrong secrets, and unsupported providers with HTTP 400', () => {
  const rawBody = JSON.stringify({
    result: { code: '000.100.110' },
    amount: '350.00',
    currency: 'ZAR',
  });

  const peachSig = computeHmacSignature('sha256', rawBody, PEACH_SECRET);
  assert.equal(verifyPeachSignature(rawBody, peachSig, PEACH_SECRET), true);
  assert.equal(verifyPeachSignature(rawBody + ' ', peachSig, PEACH_SECRET), false);
  assert.equal(verifyPeachSignature(rawBody, 'deadbeef', PEACH_SECRET), false);
  assert.equal(verifyPeachSignature(rawBody, peachSig, 'wrong_secret'), false);

  assert.throws(
    () =>
      verifyGatewayWebhookSignature({
        provider: 'paystack',
        rawBody,
        signatureHeader: peachSig,
        secret: PEACH_SECRET,
      }),
    (err) => err.statusCode === 400 && /Unsupported payment webhook provider/.test(err.message)
  );
});

test('PaymentWebhookProcessor enforces peach_payments only, confirms idempotently, records cardFingerprint/registrationId, and defaults to Phase 1 FCM Push', async () => {
  const store = new InMemoryWebhookStore([
    seedBooking(),
    seedBooking({
      id: 'bk_za_1002',
      clientId: 'client_second',
      expectedGatewayDueCents: 45000,
      totalPriceZar: 450,
    }),
  ]);
  const transport = new InMemoryNotificationTransport();
  const dispatcher = new AppointmentNotificationDispatcher({ transport });
  const processor = new PaymentWebhookProcessor({
    store,
    notificationDispatcher: dispatcher,
    secrets: SECRETS,
    pinGenerator: () => '4829',
  });

  // Unsupported provider returns 400
  await assert.rejects(
    () =>
      processor.processWebhook({
        provider: 'paystack',
        rawBody: '{}',
        signatureHeader: 'abc',
      }),
    (err) => err.statusCode === 400
  );

  const peachPayload = {
    id: '8ac7a4a12345',
    type: 'DB',
    merchantTransactionId: 'GLOSSIT_PP_BK1001',
    amount: '350.00',
    currency: 'ZAR',
    paymentBrand: 'VISA',
    registrationId: 'REG_PEACH_TOKEN_991',
    card: {
      bin: '411111',
      last4: '4242',
      expiryMonth: '08',
      expiryYear: '2029',
      issuer: 'FNB South Africa',
    },
    result: { code: '000.100.110', description: 'Request successfully processed' },
    customParameters: {
      bookingId: 'bk_za_1001',
      idempotencyKey: 'idem_pp_1001',
    },
  };
  const rawBody = JSON.stringify(peachPayload);
  const sig = computeHmacSignature('sha256', rawBody, PEACH_SECRET);

  const first = await processor.processWebhook({
    provider: 'peach_payments',
    rawBody,
    signatureHeader: sig,
  });

  assert.equal(first.status, 'confirmed');
  assert.equal(first.idempotentReplay, false);
  assert.equal(first.pinGenerated, true);
  // Phase 1 default: 2 FCM pushes only (client push + tech push)
  assert.equal(first.notificationsDispatched, 2);
  assert.ok(first.cardFingerprint);
  assert.equal(first.registrationId, 'REG_PEACH_TOKEN_991');

  const updatedBooking = await store.getBooking('bk_za_1001');
  assert.equal(updatedBooking.status, 'confirmed');
  assert.equal(updatedBooking.paymentProvider, 'peach_payments');
  assert.equal(store.bookingPins.get('bk_za_1001').pinCode, '4829');
  assert.equal(store.ledgerEntries.length, 1);
  assert.equal(store.savedCardTokens.size, 1);

  const clientMsgs = transport.sentMessages.filter((m) => m.metadata.pinIncluded === true);
  const techMsgs = transport.sentMessages.filter((m) => m.recipientId === 'tech_nadia');
  assert.equal(clientMsgs.length, 1);
  assert.equal(techMsgs.length, 1);
  assert.equal(techMsgs[0].body.includes('4829'), false);
  assert.equal(transport.scheduledReminders.length, 2);
  assert.deepEqual(transport.scheduledReminders[0].channels, ['push']);

  // Duplicate webhook replay must NOT double-write ledger or regenerate PIN
  const replay = await processor.processWebhook({
    provider: 'peach_payments',
    rawBody,
    signatureHeader: sig,
  });
  assert.equal(replay.status, 'already_processed');
  assert.equal(replay.idempotentReplay, true);
  assert.equal(store.ledgerEntries.length, 1);

  // Same card fingerprint used by a second client triggers EGM-07 collusion flag
  const secondPayload = {
    ...peachPayload,
    merchantTransactionId: 'GLOSSIT_PP_BK1002',
    amount: '450.00',
    customParameters: { bookingId: 'bk_za_1002', idempotencyKey: 'idem_pp_1002' },
  };
  const secondRaw = JSON.stringify(secondPayload);
  const secondRes = await processor.processWebhook({
    provider: 'peach_payments',
    rawBody: secondRaw,
    signatureHeader: computeHmacSignature('sha256', secondRaw, PEACH_SECRET),
  });
  assert.equal(secondRes.collusionFlagged, true);
  assert.equal(store.collusionFlags.length, 1);
  assert.equal(store.collusionFlags[0].flagType, 'duplicate_card_fingerprint');
});

test('PaymentWebhookProcessor blocks 1-cent underpayment, path injection, house calls, and state rollback', async () => {
  const houseCallBooking = seedBooking({
    id: 'bk_house_call',
    venueType: 'house_call',
    venueAddress: 'Private residential home visit',
  });
  const totalPriceBooking = seedBooking({
    id: 'bk_total_zar',
    venueType: 'partner_salon',
    expectedGatewayDueCents: undefined,
    totalPriceZar: 450,
  });
  const completedBooking = seedBooking({
    id: 'bk_done_99',
    status: 'completed',
    expectedGatewayDueCents: 45000,
  });
  const store = new InMemoryWebhookStore([
    houseCallBooking,
    totalPriceBooking,
    completedBooking,
  ]);
  const processor = new PaymentWebhookProcessor({
    store,
    secrets: SECRETS,
    pinGenerator: () => '7391',
  });

  const underpayRaw = JSON.stringify({
    merchantTransactionId: 'GLOSSIT_PP_UNDER',
    amount: '0.01',
    currency: 'ZAR',
    result: { code: '000.100.110' },
    customParameters: { bookingId: 'bk_total_zar', idempotencyKey: 'idem_under' },
  });
  await assert.rejects(
    () =>
      processor.processWebhook({
        provider: 'peach_payments',
        rawBody: underpayRaw,
        signatureHeader: computeHmacSignature('sha256', underpayRaw, PEACH_SECRET),
      }),
    /Amount mismatch/
  );

  const pathRaw = JSON.stringify({
    merchantTransactionId: 'GLOSSIT_PP_PATH',
    amount: '450.00',
    currency: 'ZAR',
    result: { code: '000.100.110' },
    customParameters: { bookingId: '../wallets/client_zara', idempotencyKey: 'idem_path' },
  });
  await assert.rejects(
    () =>
      processor.processWebhook({
        provider: 'peach_payments',
        rawBody: pathRaw,
        signatureHeader: computeHmacSignature('sha256', pathRaw, PEACH_SECRET),
      }),
    /Invalid bookingId/
  );

  const houseRaw = JSON.stringify({
    merchantTransactionId: 'GLOSSIT_PP_HOUSE',
    amount: '350.00',
    currency: 'ZAR',
    result: { code: '000.100.110' },
    customParameters: { bookingId: 'bk_house_call', idempotencyKey: 'idem_house' },
  });
  await assert.rejects(
    () =>
      processor.processWebhook({
        provider: 'peach_payments',
        rawBody: houseRaw,
        signatureHeader: computeHmacSignature('sha256', houseRaw, PEACH_SECRET),
      }),
    /Strict Venue-Only Policy/
  );

  const rollbackRaw = JSON.stringify({
    merchantTransactionId: 'GLOSSIT_PP_DONE',
    amount: '450.00',
    currency: 'ZAR',
    result: { code: '000.100.110' },
    customParameters: { bookingId: 'bk_done_99', idempotencyKey: 'idem_done_new' },
  });
  const rollbackRes = await processor.processWebhook({
    provider: 'peach_payments',
    rawBody: rollbackRaw,
    signatureHeader: computeHmacSignature('sha256', rollbackRaw, PEACH_SECRET),
  });
  assert.equal(rollbackRes.status, 'already_processed');
  assert.equal((await store.getBooking('bk_done_99')).status, 'completed');

  const validRaw = JSON.stringify({
    merchantTransactionId: 'GLOSSIT_PP_VALID',
    amount: '450.00',
    currency: 'ZAR',
    result: { code: '000.100.110' },
    customParameters: { bookingId: 'bk_total_zar', idempotencyKey: 'idem_valid_pp' },
  });
  const validRes = await processor.processWebhook({
    provider: 'peach_payments',
    rawBody: validRaw,
    signatureHeader: computeHmacSignature('sha256', validRaw, PEACH_SECRET),
  });
  assert.equal(validRes.status, 'confirmed');
  assert.equal(store.bookingPins.get('bk_total_zar').pinCode, '7391');
});

test('AppointmentNotificationDispatcher supports gated WhatsApp/Email without Visual Contract strings and ScheduledReminderJob dispatches FCM pushes', async () => {
  const transport = new InMemoryNotificationTransport();
  const dispatcher = new AppointmentNotificationDispatcher({
    transport,
    enableWhatsApp: true,
    enableEmail: true,
  });

  const outcome = await dispatcher.sendBookingConfirmedNotifications({
    bookingId: 'bk_notify_01',
    clientId: 'client_1',
    clientName: 'Lebo',
    clientEmail: 'lebo@example.com',
    clientPhone: '+27820001111',
    techId: 'tech_1',
    techName: 'Nadia',
    venueName: 'Atelier Rose Studio',
    venueAddress: '118 Regent Rd, Sea Point',
    city: 'CPT',
    scheduledAtIso: '2026-12-15T12:00:00.000Z',
    amountPaidZarCents: 45000,
    clientBookingPin: '5192',
  });

  assert.equal(outcome.dispatched.length, 4);
  const waMsg = outcome.dispatched.find((m) => m.channel === 'whatsapp');
  const emailMsg = outcome.dispatched.find((m) => m.channel === 'email');
  assert.equal(waMsg.templateName, 'glossit_booking_confirmed_client_za');
  assert.equal(emailMsg.body.includes('Visual Contract'), false);
  assert.equal(emailMsg.body.includes('Glossit nail booking'), true);

  // ScheduledReminderJob test
  const dueReminders = [
    {
      id: 'rem_due_1',
      bookingId: 'bk_notify_01',
      clientId: 'client_with_token',
      sendAtIso: '2026-12-11T08:00:00.000Z',
      message: 'Appointment tomorrow at 10:00.',
      status: 'scheduled',
    },
    {
      id: 'rem_due_2',
      bookingId: 'bk_notify_02',
      clientId: 'client_no_token',
      sendAtIso: '2026-12-11T08:10:00.000Z',
      message: 'Appointment in 2 hours.',
      status: 'scheduled',
    },
  ];
  const users = new Map([
    ['client_with_token', { fcmToken: 'fcm_tok_abc', bookingRemindersEnabled: true }],
    ['client_no_token', { fcmToken: '', bookingRemindersEnabled: true }],
  ]);
  const sentPushes = [];
  const job = new ScheduledReminderJob({
    nowFn: () => new Date('2026-12-11T08:30:00.000Z'),
    store: {
      listDueScheduledReminders: async (nowIso) =>
        dueReminders.filter((r) => r.status === 'scheduled' && r.sendAtIso <= nowIso),
      getUser: async (uid) => users.get(uid) || null,
      markReminderStatus: async (id, patch) => {
        const found = dueReminders.find((r) => r.id === id);
        if (found) Object.assign(found, patch);
      },
    },
    messaging: {
      send: async (msg) => {
        sentPushes.push(msg);
      },
    },
  });

  const jobRes = await job.run();
  assert.equal(jobRes.processedCount, 2);
  assert.equal(jobRes.sentCount, 1);
  assert.equal(jobRes.skippedCount, 1);
  assert.equal(sentPushes[0].token, 'fcm_tok_abc');
  assert.equal(dueReminders[0].status, 'sent');
  assert.equal(dueReminders[1].status, 'skipped_no_token');
});

test('PublicOnboardingHandlers sanitises nested XSS, enforces Strict Venue-Only, blocks prototype pollution, rate-limits, and enforces R250 floor in seeder', async () => {
  assert.equal(sanitiseText('javajavascript:script:alert(1)'), 'alert(1)');

  const store = new InMemoryOnboardingStore();
  const rateLimiter = new SlidingWindowRateLimiter({ maxRequests: 2, windowMs: 60_000 });
  const handlers = new PublicOnboardingHandlers({ store, rateLimiter });

  const polluted = JSON.parse('{"fullName":"Test","__proto__":{"isAdmin":true}}');
  await assert.rejects(
    () => handlers.submitFoundingTechApplication({ payload: polluted, actorKey: '127.0.0.1' }),
    /forbidden key/
  );

  const techApp = await handlers.submitFoundingTechApplication({
    actorKey: '10.0.0.1',
    payload: {
      fullName: '<script>alert(1)</script>Kagiso M.',
      instagramHandle: '@kagisonails',
      email: 'kagiso@glossit.co.za',
      phone: '0829991122',
      city: 'JHB',
      venueType: 'verified_studio',
      venueName: 'Rosebank Velvet Lounge',
      venueAddress: '19 Cradock Ave, Rosebank, Johannesburg',
      specialty: 'BIAB & Chrome',
      basePriceRangeZar: 'R400 - R650',
      popiaConsent: true,
    },
  });
  assert.equal(techApp.fullName, 'Kagiso M.');
  assert.equal(techApp.city, 'JHB');

  await assert.rejects(
    () =>
      handlers.submitFoundingTechApplication({
        actorKey: '10.0.0.2',
        payload: {
          fullName: 'Mobile Tech',
          instagramHandle: '@mobile',
          email: 'mob@glossit.co.za',
          phone: '0821112222',
          city: 'CPT',
          venueType: 'house_call',
          venueName: 'Client home',
          venueAddress: 'House call to residential home',
          specialty: 'Gel',
          basePriceRangeZar: 'R350',
          popiaConsent: true,
        },
      }),
    /Strict Venue-Only Policy/
  );

  await handlers.submitFoundingTechApplication({
    actorKey: '10.0.0.1',
    payload: {
      fullName: 'Second Tech',
      instagramHandle: '@second',
      email: 'second@glossit.co.za',
      phone: '0823334444',
      city: 'CPT',
      venueType: 'verified_studio',
      venueName: 'Sea Point Studio',
      venueAddress: '118 Regent Rd, Sea Point',
      specialty: 'French',
      basePriceRangeZar: 'R450',
      popiaConsent: true,
    },
  });

  await assert.rejects(
    () =>
      handlers.submitFoundingTechApplication({
        actorKey: '10.0.0.1',
        payload: {
          fullName: 'Third Tech',
          instagramHandle: '@third',
          email: 'third@glossit.co.za',
          phone: '0825556666',
          city: 'CPT',
          venueType: 'verified_studio',
          venueName: 'Sea Point Studio',
          venueAddress: '118 Regent Rd, Sea Point',
          specialty: 'French',
          basePriceRangeZar: 'R450',
          popiaConsent: true,
        },
      }),
    /Too many submissions/
  );

  // Admin Quick Profile Seeder UAC enforcement + R250 floor + schema alignment
  await assert.rejects(
    () =>
      handlers.adminSeedFoundingProfile({
        actor: { uid: 'revoked_staff', isActive: false, permissions: ['techs.approve'] },
        payload: {},
      }),
    /Access revoked/
  );

  await assert.rejects(
    () =>
      handlers.adminSeedFoundingProfile({
        actor: { uid: 'rio_admin', uacGroupId: 'super_admin', isActive: true, permissions: [] },
        payload: {
          techId: 'tech_nadia_cpt',
          techDisplayName: 'Nadia Jacobs',
          city: 'CPT',
          tierBadge: 'certified_pro',
          venueType: 'partner_salon_chair',
          venueId: 'venue_cpt_seapoint_01',
          venueName: 'Atelier Rose Studio, Sea Point',
          styleCategory: 'BIAB & Micro French',
          lookTitle: 'Under Floor Look',
          basePriceZar: 249,
          baseDurationMinutes: 90,
          photoUrl: 'https://cdn.glossit.co.za/cpt/nadia_biab.jpg',
        },
      }),
    /R250 to R5,000/
  );

  const seeded = await handlers.adminSeedFoundingProfile({
    actor: {
      uid: 'rio_admin',
      uacGroupId: 'super_admin',
      isActive: true,
      permissions: [],
    },
    payload: {
      techId: 'tech_nadia_cpt',
      techDisplayName: 'Nadia Jacobs',
      city: 'CPT',
      tierBadge: 'certified_pro',
      venueType: 'partner_salon_chair',
      venueId: 'venue_cpt_seapoint_01',
      venueName: 'Atelier Rose Studio, Sea Point',
      styleCategory: 'BIAB & Micro French',
      lookTitle: 'Sculpted Almond BIAB',
      basePriceZar: 450,
      baseDurationMinutes: 90,
      photoUrl: 'https://cdn.glossit.co.za/cpt/nadia_biab.jpg',
    },
  });
  assert.equal(seeded.city, 'CPT');
  assert.equal(seeded.techTierBadge, 'certified_pro');
  assert.equal(seeded.venueType, 'partner_salon');
  assert.equal(seeded.moderationStatus, 'approved');
  assert.equal(seeded.seededBy, 'rio_admin');
  assert.ok(seeded.createdAtIso);
  assert.equal(store.staffAuditLogs.length, 1);
  assert.equal(store.staffAuditLogs[0].actorUacGroup, 'super_admin');
});

test('BookingLifecycleService createCheckoutSession enforces R250 floor, addendum, 35% chair cap, Founding 0%, EGM-07 collusion, and atomic voucher+wallet', async () => {
  assert.equal(calculateChairFeeCents(75, 8000), 12000); // 3 half-hour blocks * R80/hr / 2 = R120

  const store = new InMemoryBookingLifecycleStore({
    users: [
      { id: 'client_1', isActive: true },
      { id: 'client_2', isActive: true },
      { id: 'tech_founding', isActive: true },
    ],
    looks: [
      {
        id: 'look_biab_400',
        techId: 'tech_founding',
        city: 'CPT',
        venueId: 'salon_signed',
        venueType: 'partner_salon',
        venueName: 'Sea Point Velvet',
        basePriceZar: 400,
        baseDurationMinutes: 75,
        moderationStatus: 'approved',
        allowedModifiers: [
          { id: 'mod_chrome', name: 'Full Chrome', additionalPriceZar: 100, additionalDurationMinutes: 30 },
        ],
      },
      {
        id: 'look_cheap_200',
        techId: 'tech_founding',
        city: 'CPT',
        venueId: 'studio_ok',
        venueType: 'verified_studio',
        basePriceZar: 200,
        baseDurationMinutes: 60,
        allowedModifiers: [],
      },
      {
        id: 'look_low_250',
        techId: 'tech_founding',
        city: 'CPT',
        venueId: 'salon_expensive',
        venueType: 'partner_salon',
        basePriceZar: 250,
        baseDurationMinutes: 90,
        allowedModifiers: [],
      },
    ],
    venues: [
      {
        id: 'salon_signed',
        ownerId: 'salon_owner_1',
        name: 'Sea Point Velvet',
        address: '118 Regent Rd, Sea Point',
        city: 'CPT',
        type: 'partner_salon',
        isVerified: true,
        addendumAccepted: true,
        hourlyChairRateCents: 8000,
      },
      {
        id: 'salon_unsigned',
        ownerId: 'salon_owner_2',
        name: 'Unsigned Salon',
        address: '10 Main Rd, Claremont',
        city: 'CPT',
        type: 'partner_salon',
        isVerified: true,
        addendumAccepted: false,
        hourlyChairRateCents: 7000,
      },
      {
        id: 'salon_expensive',
        ownerId: 'salon_owner_3',
        name: 'Expensive Salon',
        address: '99 Kloof St, Gardens',
        city: 'CPT',
        type: 'partner_salon',
        isVerified: true,
        addendumAccepted: true,
        hourlyChairRateCents: 9000, // 90m -> 3 blocks -> R135 > 35% of R250 (R87.50)
      },
      {
        id: 'studio_ok',
        name: 'Nadia Studio',
        address: '45 Bree St, Cape Town',
        city: 'CPT',
        type: 'verified_studio',
        isVerified: true,
      },
    ],
    techProfiles: [{ userId: 'tech_founding', completedBookingsCount: 1, isSuspended: false }],
    vouchers: [
      {
        id: 'vch_welcome',
        code: 'GLOSSIT_FOUNDING_50',
        discountType: 'fixed_zar',
        discountValue: 50,
        minSpendZar: 250,
        maxRedemptions: 100,
        currentRedemptions: 0,
        perUserLimit: 1,
        isActive: true,
        isFirstBookingPromo: true,
      },
      {
        id: 'vch_full_cover',
        code: 'FULLCOVER400',
        discountType: 'fixed_zar',
        discountValue: 400,
        minSpendZar: 250,
        maxRedemptions: 10,
        currentRedemptions: 0,
        perUserLimit: 1,
        isActive: true,
      },
    ],
    wallets: [{ clientId: 'client_1', balanceCents: 10000, supportsCashWithdrawal: false }],
  });

  const service = new BookingLifecycleService({
    store,
    pinGenerator: () => '6248',
    nowFn: () => new Date('2026-12-11T10:00:00.000Z'),
  });

  // 1. Rejects < R250 look
  await assert.rejects(
    () =>
      service.createCheckoutSession({
        actorUid: 'client_1',
        payload: { lookId: 'look_cheap_200', scheduledAtIso: '2026-12-15T10:00:00.000Z' },
      }),
    /Catalogue floor violation/
  );

  // 2. Rejects unsigned partner salon addendum
  await assert.rejects(
    () =>
      service.createCheckoutSession({
        actorUid: 'client_1',
        payload: {
          lookId: 'look_biab_400',
          venueId: 'salon_unsigned',
          venueType: 'partner_salon',
          scheduledAtIso: '2026-12-15T10:00:00.000Z',
        },
      }),
    /addendum/
  );

  // 3. Rejects chairFee > 35% of pre-voucher look price
  await assert.rejects(
    () =>
      service.createCheckoutSession({
        actorUid: 'client_1',
        payload: {
          lookId: 'look_low_250',
          scheduledAtIso: '2026-12-15T10:00:00.000Z',
        },
      }),
    /exceeds 35%/
  );

  // 4. Rejects self-booking and records collusion flag
  await assert.rejects(
    () =>
      service.createCheckoutSession({
        actorUid: 'tech_founding',
        payload: {
          lookId: 'look_biab_400',
          scheduledAtIso: '2026-12-15T10:00:00.000Z',
        },
      }),
    /cannot book their own/
  );
  assert.equal(store.collusionFlags.some((f) => f.flagType === 'self_booking_attempt'), true);

  // 5. Valid checkout with Founding 0% fee + voucher + wallet partial cover
  const session = await service.createCheckoutSession({
    actorUid: 'client_1',
    payload: {
      bookingId: 'bk_co_01',
      lookId: 'look_biab_400',
      selectedModifierIds: ['mod_chrome'], // +R100, +30m -> R500 gross, 105m -> 4 blocks -> R160 chair fee (32% <= 35%)
      scheduledAtIso: '2026-12-15T10:00:00.000Z',
      voucherCode: 'GLOSSIT_FOUNDING_50',
      deviceId: 'dev_shared_iphone',
    },
  });
  assert.equal(session.status, 'pending_payment');
  assert.equal(session.grossTotalCents, 50000);
  assert.equal(session.totalPriceZar, 500);
  assert.equal(session.chairFeeCents, 16000); // 4 * 8000 / 2
  assert.equal(session.platformFeeCents, 0); // Founding Artist (<3 completed)
  assert.equal(session.techNetCents, 34000);
  assert.equal(session.voucherDiscountCents, 5000);
  assert.equal(session.walletAppliedCents, 10000);
  assert.equal(session.expectedGatewayDueCents, 35000);
  assert.equal(session.checkoutSession.provider, 'peach_payments');
  assert.equal(store.wallets.get('client_1').balanceCents, 0);

  // 6. perUserLimit == 1 prevents same client reusing voucher
  await assert.rejects(
    () =>
      service.createCheckoutSession({
        actorUid: 'client_1',
        payload: {
          lookId: 'look_biab_400',
          scheduledAtIso: '2026-12-16T10:00:00.000Z',
          voucherCode: 'GLOSSIT_FOUNDING_50',
          deviceId: 'dev_shared_iphone',
        },
      }),
    /already been redeemed/
  );

  // 7. Second client using same deviceId on first-booking promo is blocked + flagged
  await assert.rejects(
    () =>
      service.createCheckoutSession({
        actorUid: 'client_2',
        payload: {
          lookId: 'look_biab_400',
          scheduledAtIso: '2026-12-16T10:00:00.000Z',
          voucherCode: 'GLOSSIT_FOUNDING_50',
          deviceId: 'dev_shared_iphone',
        },
      }),
    /First-booking promo eligibility failed/
  );
  assert.equal(
    store.collusionFlags.some((f) => f.flagType === 'duplicate_device_promo_or_founding'),
    true
  );

  // 8. Full voucher cover confirms immediately with 4-digit PIN and keeps pre-voucher gross total >= R250
  const freeCheckout = await service.createCheckoutSession({
    actorUid: 'client_2',
    payload: {
      bookingId: 'bk_co_free',
      lookId: 'look_biab_400',
      scheduledAtIso: '2026-12-17T10:00:00.000Z',
      voucherCode: 'FULLCOVER400',
    },
  });
  assert.equal(freeCheckout.status, 'confirmed');
  assert.equal(freeCheckout.expectedGatewayDueCents, 0);
  assert.equal(freeCheckout.totalPriceZar, 400);
  assert.equal(freeCheckout.pinGenerated, true);
  assert.equal(store.bookingPins.get('bk_co_free').pinCode, '6248');
});

test('BookingLifecycleService start lock (biometric + constant-time PIN + 5-attempt lockout) and completion lock (camera + 3-line ledger)', async () => {
  let currentMs = Date.parse('2026-12-11T10:00:00.000Z');
  const store = new InMemoryBookingLifecycleStore({
    techProfiles: [{ userId: 'tech_1', completedBookingsCount: 2 }], // 3rd booking still Founding 0%
    wallets: [
      // Tech also has a separate closed-loop client wallet under wallets/{uid}
      { clientId: 'tech_1', balanceCents: 15000, supportsCashWithdrawal: false },
    ],
    bookings: [
      {
        id: 'bk_lock_1',
        clientId: 'client_1',
        techId: 'tech_1',
        venueType: 'partner_salon',
        venueId: 'salon_1',
        salonOwnerId: 'salon_owner_1',
        city: 'CPT',
        status: 'confirmed',
        totalPriceZar: 400,
        grossTotalCents: 40000,
        chairFeeCents: 8000,
        platformFeeCents: 0,
        scheduledAtIso: '2026-12-11T10:00:00.000Z',
      },
    ],
    bookingPins: [
      {
        bookingId: 'bk_lock_1',
        clientId: 'client_1',
        techId: 'tech_1',
        pinCode: '9182',
        failedAttempts: 0,
        supportAlertTriggered: false,
        biometricVerified: false,
        pinVerified: false,
      },
    ],
  });

  const service = new BookingLifecycleService({
    store,
    nowFn: () => new Date(currentMs),
  });

  // Wrong tech blocked
  await assert.rejects(
    () =>
      service.verifyAppointmentStartLock({
        actorUid: 'tech_other',
        payload: { bookingId: 'bk_lock_1', enteredPin: '9182', biometricVerified: true },
      }),
    /Access denied/
  );

  // Missing biometric blocked
  await assert.rejects(
    () =>
      service.verifyAppointmentStartLock({
        actorUid: 'tech_1',
        payload: { bookingId: 'bk_lock_1', enteredPin: '9182', biometricVerified: false },
      }),
    /Biometric verification is required/
  );

  // 5 failed PIN attempts -> 15 min lockout + security alert
  for (let i = 1; i <= 4; i++) {
    const res = await service.verifyAppointmentStartLock({
      actorUid: 'tech_1',
      payload: { bookingId: 'bk_lock_1', enteredPin: '0000', biometricVerified: true },
    });
    assert.equal(res.success, false);
    assert.equal(res.isLocked, false);
    assert.equal(res.remainingAttempts, 5 - i);
  }
  const lockRes = await service.verifyAppointmentStartLock({
    actorUid: 'tech_1',
    payload: { bookingId: 'bk_lock_1', enteredPin: '0000', biometricVerified: true },
  });
  assert.equal(lockRes.isLocked, true);
  assert.equal(lockRes.supportAlertTriggered, true);
  assert.equal(store.supportSecurityAlerts.length, 1);

  // Correct PIN blocked during 15-min lockout window
  const duringLock = await service.verifyAppointmentStartLock({
    actorUid: 'tech_1',
    payload: { bookingId: 'bk_lock_1', enteredPin: '9182', biometricVerified: true },
  });
  assert.equal(duringLock.success, false);
  assert.equal(duringLock.isLocked, true);

  // Advance 16 minutes -> lockout expires and valid PIN starts appointment
  currentMs += 16 * 60_000;
  const startRes = await service.verifyAppointmentStartLock({
    actorUid: 'tech_1',
    payload: { bookingId: 'bk_lock_1', enteredPin: '9182', biometricVerified: true },
  });
  assert.equal(startRes.success, true);
  assert.equal(startRes.bookingStatus, 'in_progress');
  assert.equal(store.bookings.get('bk_lock_1').pinVerified, true);

  // Completion lock rejects gallery upload and non-Firebase URL
  await assert.rejects(
    () =>
      service.completeAppointmentAndSettle({
        actorUid: 'tech_1',
        payload: {
          bookingId: 'bk_lock_1',
          photoSource: 'gallery',
          liveCompletionPhotoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe/o/done.jpg',
        },
      }),
    /camera/
  );

  await assert.rejects(
    () =>
      service.completeAppointmentAndSettle({
        actorUid: 'tech_1',
        payload: {
          bookingId: 'bk_lock_1',
          photoSource: 'camera',
          liveCompletionPhotoUrl: 'https://evil.example.com/fake.jpg',
        },
      }),
    /Firebase Storage/
  );

  // Valid live camera completion settles 3-line ledger and credits tech + salon wallets
  const completeRes = await service.completeAppointmentAndSettle({
    actorUid: 'tech_1',
    payload: {
      bookingId: 'bk_lock_1',
      photoSource: 'camera',
      liveCompletionPhotoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe/o/completions%2Fbk_lock_1.jpg',
    },
  });
  assert.equal(completeRes.completed, true);
  assert.equal(completeRes.platformFeeCents, 0); // Founding 0%
  assert.equal(completeRes.chairFeeCents, 8000);
  assert.equal(completeRes.techNetCents, 32000);
  assert.equal(store.techProfiles.get('tech_1').completedBookingsCount, 3);
  assert.equal(store.wallets.get('tech_tech_1').unpaidNetEarningsCents, 32000);
  assert.equal(store.wallets.get('tech_1').balanceCents, 15000); // Closed-loop client wallet untouched
  assert.equal(store.wallets.get('salon_salon_owner_1').unpaidNetEarningsCents, 8000);
  assert.equal(store.ledgerEntries.length, 3);
  assert.deepEqual(
    store.ledgerEntries.map((e) => e.entryType),
    ['platform_commission_15pct', 'salon_chair_fee_credit', 'tech_net_earning']
  );
});

test('BookingLifecycleService cancelBooking enforces 15-min no-show cutoff, 100% wallet refund, collusion flag, and tech R75 apology voucher', async () => {
  const scheduledIso = '2026-12-11T12:00:00.000Z';
  const store = new InMemoryBookingLifecycleStore({
    users: [{ id: 'client_1', cancellationStrikesLast90Days: 0, noShowStrikesLast90Days: 0 }],
    techProfiles: [{ userId: 'tech_1', cancellationsLast90Days: 0 }],
    bookings: [
      // Prior client-tech cancellation in 30 days to trigger >= 2 collusion flag
      {
        id: 'bk_prev_cancel',
        clientId: 'client_1',
        techId: 'tech_1',
        status: 'cancelled_by_client',
        cancelledAtIso: '2026-12-05T10:00:00.000Z',
      },
      {
        id: 'bk_before_cutoff',
        clientId: 'client_1',
        techId: 'tech_1',
        status: 'confirmed',
        scheduledAtIso: scheduledIso,
        expectedGatewayDueCents: 30000,
        walletAppliedCents: 5000,
      },
      {
        id: 'bk_past_cutoff',
        clientId: 'client_1',
        techId: 'tech_1',
        status: 'confirmed',
        scheduledAtIso: scheduledIso,
        expectedGatewayDueCents: 35000,
        walletAppliedCents: 0,
      },
      {
        id: 'bk_tech_cancel',
        clientId: 'client_1',
        techId: 'tech_1',
        status: 'confirmed',
        scheduledAtIso: scheduledIso,
        expectedGatewayDueCents: 40000,
        walletAppliedCents: 0,
      },
    ],
  });

  // 1. Client cancel BEFORE 15-min cutoff -> 100% wallet credit + strike + collusion flag
  const beforeService = new BookingLifecycleService({
    store,
    nowFn: () => new Date('2026-12-11T12:10:00.000Z'), // +10 mins (within 15 min cutoff)
  });
  const clientOk = await beforeService.cancelBooking({
    actorUid: 'client_1',
    payload: { bookingId: 'bk_before_cutoff', reason: 'Traffic delay' },
  });
  assert.equal(clientOk.refunded, true);
  assert.equal(clientOk.status, 'cancelled_by_client');
  assert.equal(clientOk.refundedCents, 35000);
  assert.equal(store.wallets.get('client_1').balanceCents, 35000);
  assert.equal(store.users.get('client_1').cancellationStrikesLast90Days, 1);
  assert.equal(
    store.collusionFlags.some((f) => f.flagType === 'repeated_client_tech_cancellation'),
    true
  );

  // 2. Client cancel PAST 15-min cutoff -> no_show_review + noShowStrikesLast90Days + blocked refund
  const afterService = new BookingLifecycleService({
    store,
    nowFn: () => new Date('2026-12-11T12:20:00.000Z'), // +20 mins (past 15 min cutoff)
  });
  const noShowRes = await afterService.cancelBooking({
    actorUid: 'client_1',
    payload: { bookingId: 'bk_past_cutoff' },
  });
  assert.equal(noShowRes.refunded, false);
  assert.equal(noShowRes.status, 'no_show_review');
  assert.equal(noShowRes.refundedCents, 0);
  assert.equal(noShowRes.selfServiceRefundBlocked, true);
  assert.equal(store.users.get('client_1').noShowStrikesLast90Days, 1);
  assert.equal(store.wallets.get('client_1').balanceCents, 35000); // unchanged

  // 3. Tech cancel -> 100% wallet credit + single-use R75 GLOSSIT_CARE_ voucher + tech strike
  const techRes = await beforeService.cancelBooking({
    actorUid: 'tech_1',
    payload: { bookingId: 'bk_tech_cancel', reason: 'Unwell' },
  });
  assert.equal(techRes.status, 'cancelled_by_tech');
  assert.equal(techRes.refundedCents, 40000);
  assert.equal(store.wallets.get('client_1').balanceCents, 75000);
  assert.equal(techRes.apologyVoucher.discountValue, 75);
  assert.equal(techRes.apologyVoucher.minSpendZar, 250);
  assert.equal(techRes.apologyVoucher.assignedToUserId, 'client_1');
  assert.ok(techRes.apologyVoucher.code.startsWith('GLOSSIT_CARE_'));
  assert.equal(store.techProfiles.get('tech_1').cancellationsLast90Days, 1);
});

test('DisputeResolutionHandler enforces UAC permissions, uses real booking amount (no R450 fallback), and supports refund/payout/split + audit log', async () => {
  const store = new InMemoryDisputeStore({
    staff: [
      { uid: 'support_no_wallet', uacGroupId: 'support_agent', isActive: true, permissions: ['disputes.resolve'] },
      { uid: 'ops_admin_1', uacGroupId: 'ops_admin', isActive: true, permissions: ['disputes.resolve', 'wallet.credit_client'] },
    ],
    techProfiles: [{ userId: 'tech_1', completedBookingsCount: 5 }],
    bookings: [
      { id: 'bk_d1', totalPriceZar: 600, grossTotalCents: 60000, chairFeeCents: 12000, salonOwnerId: 'salon_1', status: 'disputed' },
      { id: 'bk_d2', totalPriceZar: 800, grossTotalCents: 80000, chairFeeCents: 0, status: 'disputed' },
    ],
    tickets: [
      { id: 'disp_1', bookingId: 'bk_d1', clientId: 'client_1', techId: 'tech_1', bookingAmountCents: 60000, createdAtIso: '2026-12-11T13:00:00.000Z', status: 'open' },
      { id: 'disp_2', bookingId: 'bk_d2', clientId: 'client_2', techId: 'tech_1', bookingAmountCents: 80000, createdAtIso: '2026-12-11T13:05:00.000Z', status: 'under_review' },
    ],
  });

  const handler = new DisputeResolutionHandler({
    store,
    nowFn: () => new Date('2026-12-11T14:00:00.000Z'),
  });

  // Lacks wallet.credit_client on refund
  await assert.rejects(
    () =>
      handler.resolveDispute({
        actorUid: 'support_no_wallet',
        payload: { ticketId: 'disp_1', resolution: 'resolved_refund_client' },
      }),
    /wallet\.credit_client/
  );

  // Split resolution (40% to client, 60% settled to tech & salon) on actual R600 booking
  const splitRes = await handler.resolveDispute({
    actorUid: 'ops_admin_1',
    payload: {
      ticketId: 'disp_1',
      resolution: 'resolved_split',
      refundSplitClientPct: 40,
      resolutionNotes: 'Partial credit for thumb chip.',
    },
  });
  assert.equal(splitRes.bookingAmountCents, 60000);
  assert.equal(splitRes.clientRefundCents, 24000);
  assert.equal(store.wallets.get('client_1').balanceCents, 24000);
  assert.equal(store.wallets.get('tech_tech_1').unpaidNetEarningsCents > 0, true);
  assert.equal(store.wallets.get('salon_salon_1').unpaidNetEarningsCents > 0, true);
  assert.equal(store.staffAuditLogs.length, 1);
  assert.equal(store.staffAuditLogs[0].action, 'dispute.resolved_split');

  // Full refund on actual R800 booking (proves zero R450 fallback)
  const refundRes = await handler.resolveDispute({
    actorUid: 'ops_admin_1',
    payload: {
      ticketId: 'disp_2',
      resolution: 'resolved_refund_client',
      resolutionNotes: 'Set lifted within 24h.',
    },
  });
  assert.equal(refundRes.bookingAmountCents, 80000);
  assert.equal(refundRes.clientRefundCents, 80000);
  assert.equal(store.wallets.get('client_2').balanceCents, 80000);
  assert.equal(store.bookings.get('bk_d2').status, 'cancelled_by_client');
});

test('PayoutBatchService gates admin trigger on ledger.export, skips 53* Capitec/GoTyme accounts and unverified banks, and settles batch', async () => {
  const store = new InMemoryPayoutBatchStore({
    staff: [
      { uid: 'support_1', uacGroupId: 'support_agent', isActive: true, permissions: ['disputes.view'] },
      { uid: 'ops_1', uacGroupId: 'ops_admin', isActive: true, permissions: ['ledger.export'] },
    ],
    wallets: [
      { id: 'tech_tech_ok', techId: 'tech_ok', beneficiaryType: 'tech', unpaidNetEarningsCents: 85000, openStoreOrdersCents: 0, paidOutTotalCents: 0 },
      { id: 'salon_salon_ok', techId: 'salon_ok', salonOwnerId: 'salon_ok', beneficiaryType: 'salon_partner', unpaidNetEarningsCents: 24000, openStoreOrdersCents: 0, paidOutTotalCents: 0 },
      { id: 'tech_tech_53', techId: 'tech_53', beneficiaryType: 'tech', unpaidNetEarningsCents: 50000, openStoreOrdersCents: 0, paidOutTotalCents: 0 },
      { id: 'tech_tech_unverified', techId: 'tech_unverified', beneficiaryType: 'tech', unpaidNetEarningsCents: 30000, openStoreOrdersCents: 0, paidOutTotalCents: 0 },
    ],
    bankAccounts: [
      { beneficiaryId: 'tech_ok', beneficiaryName: 'Nadia Jacobs', bankDetailsVerified: true, accountNumber: '62001234567', branchCode: '250655' },
      { beneficiaryId: 'salon_ok', beneficiaryName: 'Atelier Rose Pty', bankDetailsVerified: true, accountNumber: '4099887766', branchCode: '632005' },
      { beneficiaryId: 'tech_53', beneficiaryName: 'GoTyme User', bankDetailsVerified: true, accountNumber: '53001122334', branchCode: '470010' },
      { beneficiaryId: 'tech_unverified', beneficiaryName: 'Unverified Artist', bankDetailsVerified: false, accountNumber: '62009999999', branchCode: '250655' },
    ],
  });

  const service = new PayoutBatchService({
    store,
    nowFn: () => new Date('2026-12-17T06:00:00.000Z'), // Thursday 08:00 SAST
  });

  await assert.rejects(
    () => service.runWeeklyPayoutBatch({ actorUid: 'support_1', requireAdminAuth: true }),
    /ledger\.export/
  );

  const summary = await service.runWeeklyPayoutBatch({
    actorUid: 'ops_1',
    requireAdminAuth: true,
  });

  assert.equal(summary.status, 'partial_failure');
  assert.equal(summary.techCount, 1);
  assert.equal(summary.salonCount, 1);
  assert.equal(summary.totalAmountCents, 109000);
  assert.equal(summary.failedBeneficiaries.length, 2);
  assert.equal(store.payouts.length, 2);
  assert.equal(store.ledgerEntries.length, 2);
  assert.equal(store.wallets.get('tech_tech_ok').unpaidNetEarningsCents, 0);
  assert.equal(store.wallets.get('tech_tech_ok').paidOutTotalCents, 85000);
  assert.equal(store.wallets.get('salon_salon_ok').unpaidNetEarningsCents, 0);
  assert.equal(store.wallets.get('salon_salon_ok').paidOutTotalCents, 24000);
  assert.equal(store.wallets.get('tech_tech_53').unpaidNetEarningsCents, 50000);
});

test('ScheduledReminderJob cancels and skips FCM for cancelled/completed/missing bookings while sending for confirmed bookings', async () => {
  const dueReminders = [
    {
      id: 'rem_confirmed',
      bookingId: 'bk_confirmed',
      clientId: 'client_ok',
      sendAtIso: '2026-12-11T08:00:00.000Z',
      message: 'Confirmed appointment reminder.',
      status: 'scheduled',
    },
    {
      id: 'rem_cancelled_client',
      bookingId: 'bk_cancelled_client',
      clientId: 'client_ok',
      sendAtIso: '2026-12-11T08:05:00.000Z',
      message: 'Cancelled by client.',
      status: 'scheduled',
    },
    {
      id: 'rem_cancelled_tech',
      bookingId: 'bk_cancelled_tech',
      clientId: 'client_ok',
      sendAtIso: '2026-12-11T08:06:00.000Z',
      message: 'Cancelled by tech.',
      status: 'scheduled',
    },
    {
      id: 'rem_no_show',
      bookingId: 'bk_no_show',
      clientId: 'client_ok',
      sendAtIso: '2026-12-11T08:07:00.000Z',
      message: 'No-show review.',
      status: 'scheduled',
    },
    {
      id: 'rem_completed',
      bookingId: 'bk_completed',
      clientId: 'client_ok',
      sendAtIso: '2026-12-11T08:08:00.000Z',
      message: 'Completed booking.',
      status: 'scheduled',
    },
    {
      id: 'rem_missing_booking',
      bookingId: 'bk_missing',
      clientId: 'client_ok',
      sendAtIso: '2026-12-11T08:09:00.000Z',
      message: 'Missing booking.',
      status: 'scheduled',
    },
  ];
  const bookings = new Map([
    ['bk_confirmed', { id: 'bk_confirmed', status: 'confirmed' }],
    ['bk_cancelled_client', { id: 'bk_cancelled_client', status: 'cancelled_by_client' }],
    ['bk_cancelled_tech', { id: 'bk_cancelled_tech', status: 'cancelled_by_tech' }],
    ['bk_no_show', { id: 'bk_no_show', status: 'no_show_review' }],
    ['bk_completed', { id: 'bk_completed', status: 'completed' }],
  ]);
  const users = new Map([
    ['client_ok', { fcmToken: 'fcm_tok_confirmed', bookingRemindersEnabled: true }],
  ]);
  const sentPushes = [];

  const job = new ScheduledReminderJob({
    nowFn: () => new Date('2026-12-11T08:30:00.000Z'),
    store: {
      listDueScheduledReminders: async (nowIso) =>
        dueReminders.filter((r) => r.status === 'scheduled' && r.sendAtIso <= nowIso),
      getBooking: async (bookingId) => bookings.get(bookingId) || null,
      getUser: async (uid) => users.get(uid) || null,
      markReminderStatus: async (id, patch) => {
        const found = dueReminders.find((r) => r.id === id);
        if (found) Object.assign(found, patch);
      },
    },
    messaging: {
      send: async (msg) => {
        sentPushes.push(msg);
      },
    },
  });

  const res = await job.run();
  assert.equal(res.processedCount, 6);
  assert.equal(res.sentCount, 1);
  assert.equal(res.skippedCount, 5);
  assert.equal(sentPushes.length, 1);
  assert.equal(sentPushes[0].data.bookingId, 'bk_confirmed');
  assert.equal(dueReminders[0].status, 'sent');
  for (const rem of dueReminders.slice(1)) {
    assert.equal(rem.status, 'cancelled');
    assert.equal(rem.processedAtIso, '2026-12-11T08:30:00.000Z');
  }
});

test('Peach Checkout V2 payload contract: PEACH_ENTITY_ID, decimal ZAR amount, 8..16 alphanumeric merchantTransactionId, and OAuth/Checkout HTTP initiation', async () => {
  const txId = buildPeachMerchantTransactionId('bk_checkout_contract_01');
  assert.match(txId, /^[A-Za-z0-9]{8,16}$/);

  const v2Payload = buildPeachCheckoutV2Payload({
    entityId: '8ac7a4c7890123456789012345678901',
    merchantTransactionId: txId,
    amountCents: 35050,
    shopperResultUrl: 'https://glossit.co.za/checkout/peach-return',
    bookingId: 'bk_checkout_contract_01',
    idempotencyKey: 'idem_contract_01',
    nonce: 'nonce12345',
  });
  assert.equal(v2Payload.authentication.entityId, '8ac7a4c7890123456789012345678901');
  assert.equal(v2Payload.amount, 350.5);
  assert.equal(typeof v2Payload.amount, 'number');
  assert.equal(v2Payload.currency, 'ZAR');
  assert.equal(v2Payload.paymentType, 'DB');
  assert.equal(v2Payload.customParameters.bookingId, 'bk_checkout_contract_01');
  assert.equal(v2Payload.customParameters.idempotencyKey, 'idem_contract_01');

  const httpCalls = [];
  const store = new InMemoryBookingLifecycleStore({
    users: [{ id: 'client_v2', isActive: true }],
    looks: [
      {
        id: 'look_v2',
        techId: 'tech_v2',
        city: 'JHB',
        venueId: 'studio_jhb',
        venueType: 'verified_studio',
        venueName: 'Rosebank Velvet',
        basePriceZar: 450,
        baseDurationMinutes: 60,
        moderationStatus: 'approved',
        allowedModifiers: [],
      },
    ],
    venues: [
      {
        id: 'studio_jhb',
        name: 'Rosebank Velvet',
        address: '19 Cradock Ave, Rosebank, Johannesburg',
        city: 'JHB',
        type: 'verified_studio',
        isVerified: true,
      },
    ],
    techProfiles: [{ userId: 'tech_v2', completedBookingsCount: 5, isSuspended: false }],
  });

  const service = new BookingLifecycleService({
    store,
    peachConfig: {
      entityId: '8ac7a4c7890123456789012345678901',
      accessToken: JSON.stringify({
        clientId: 'cid_test',
        clientSecret: 'csec_test',
        merchantId: 'mid_test',
      }),
      fetchFn: async (url, init) => {
        httpCalls.push({ url, init });
        if (url.includes('/api/oauth/token')) {
          return new Response(JSON.stringify({ access_token: 'oauth_jwt_token_123' }), {
            status: 200,
            headers: { 'Content-Type': 'application/json' },
          });
        }
        return new Response(
          JSON.stringify({
            checkoutId: 'chk_live_sandbox_999',
            redirectUrl: 'https://testsecure.peachpayments.com/v2/checkout/chk_live_sandbox_999',
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } }
        );
      },
    },
  });

  const res = await service.createCheckoutSession({
    actorUid: 'client_v2',
    payload: {
      bookingId: 'bk_v2_live',
      lookId: 'look_v2',
      scheduledAtIso: '2026-12-20T10:00:00.000Z',
      idempotencyKey: 'idem_v2_live',
    },
  });

  assert.equal(httpCalls.length, 2);
  assert.equal(httpCalls[0].url, 'https://sandbox-dashboard.peachpayments.com/api/oauth/token');
  assert.equal(httpCalls[1].url, 'https://testsecure.peachpayments.com/v2/checkout');
  assert.equal(httpCalls[1].init.headers.Authorization, 'Bearer oauth_jwt_token_123');
  const sentCheckoutBody = JSON.parse(httpCalls[1].init.body);
  assert.equal(sentCheckoutBody.authentication.entityId, '8ac7a4c7890123456789012345678901');
  assert.match(sentCheckoutBody.merchantTransactionId, /^[A-Za-z0-9]{8,16}$/);
  assert.equal(sentCheckoutBody.amount, 450);
  assert.equal(sentCheckoutBody.currency, 'ZAR');
  assert.equal(res.checkoutSession.checkoutId, 'chk_live_sandbox_999');
  assert.equal(res.checkoutSession.sessionId, 'chk_live_sandbox_999');
  assert.equal(
    res.checkoutSession.authorizationUrl,
    'https://testsecure.peachpayments.com/v2/checkout/chk_live_sandbox_999'
  );
});

test('Peach Checkout V2 webhook compatibility: form-urlencoded payload, x-webhook-signature, AES-256-GCM, and 000.200.100 pending ignore', async () => {
  const webhookUrl = 'https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/peachWebhook';
  const store = new InMemoryWebhookStore([
    seedBooking({ id: 'bk_form_01', expectedGatewayDueCents: 35000, totalPriceZar: 350 }),
    seedBooking({ id: 'bk_enc_01', expectedGatewayDueCents: 40000, totalPriceZar: 400 }),
  ]);
  const processor = new PaymentWebhookProcessor({
    store,
    secrets: SECRETS,
    pinGenerator: () => '3142',
  });

  // 1. Checkout created (000.200.100) via form-urlencoded + x-webhook-signature must NOT confirm booking
  const pendingForm = new URLSearchParams({
    checkoutId: 'chk_abc_01',
    merchantTransactionId: 'GLOSSIT123456789',
    amount: '350.00',
    currency: 'ZAR',
    'result.code': '000.200.100',
    'customParameters[bookingId]': 'bk_form_01',
  }).toString();
  const pendingHeaders = {
    'content-type': 'application/x-www-form-urlencoded',
    'x-webhook-timestamp': '2026-12-17 10:00:00',
    'x-webhook-id': 'wh_pending_1',
    'x-webhook-signature': computeHmacSignature(
      'sha256',
      `2026-12-17 10:00:00.wh_pending_1.${webhookUrl}.${pendingForm}`,
      PEACH_SECRET
    ),
  };
  assert.equal(
    verifyPeachCheckoutWebhookSignature({
      rawBody: pendingForm,
      headers: pendingHeaders,
      secret: PEACH_SECRET,
      webhookUrl,
    }),
    true
  );
  const pendingOutcome = await processor.processWebhook({
    provider: 'peach_payments',
    rawBody: Buffer.from(pendingForm, 'utf8'),
    headers: pendingHeaders,
    webhookUrl,
    contentType: 'application/x-www-form-urlencoded',
  });
  assert.equal(pendingOutcome.status, 'ignored_non_settlement_event');
  assert.equal((await store.getBooking('bk_form_01')).status, 'pending_payment');

  // 2. Settlement (000.000.000) via form-urlencoded + x-webhook-signature confirms booking
  const paidForm = new URLSearchParams({
    checkoutId: 'chk_abc_01',
    merchantTransactionId: 'GLOSSIT123456789',
    amount: '350.00',
    currency: 'ZAR',
    paymentType: 'DB',
    'result.code': '000.000.000',
    'customParameters[bookingId]': 'bk_form_01',
    'customParameters[idempotencyKey]': 'idem_form_01',
    'card.bin': '411111',
    'card.last4': '4242',
    'card.expiryMonth': '09',
    'card.expiryYear': '2029',
    registrationId: 'REG_FORM_01',
  }).toString();
  const parsedForm = parsePeachWebhookBody(paidForm, 'application/x-www-form-urlencoded');
  const normalisedForm = normaliseGatewayPayload('peach_payments', parsedForm);
  assert.equal(normalisedForm.bookingId, 'bk_form_01');
  assert.equal(normalisedForm.amountPaidCents, 35000);
  assert.equal(normalisedForm.registrationId, 'REG_FORM_01');

  const paidHeaders = {
    'content-type': 'application/x-www-form-urlencoded',
    'x-webhook-timestamp': '2026-12-17 10:01:00',
    'x-webhook-id': 'wh_paid_1',
    'x-webhook-signature': computeHmacSignature(
      'sha256',
      `2026-12-17 10:01:00.wh_paid_1.${webhookUrl}.${paidForm}`,
      PEACH_SECRET
    ),
  };
  const paidOutcome = await processor.processWebhook({
    provider: 'peach_payments',
    rawBody: Buffer.from(paidForm, 'utf8'),
    headers: paidHeaders,
    webhookUrl,
    contentType: 'application/x-www-form-urlencoded',
  });
  assert.equal(paidOutcome.status, 'confirmed');
  assert.equal((await store.getBooking('bk_form_01')).status, 'confirmed');

  // 3. Encrypted OPPWA AES-256-GCM webhook decryption + tamper rejection
  const aesSecretHex = crypto.randomBytes(32).toString('hex');
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', Buffer.from(aesSecretHex, 'hex'), iv);
  const plainJson = JSON.stringify({
    id: 'oppwa_tx_01',
    type: 'DB',
    merchantTransactionId: 'GLOSSITENC000001',
    amount: '400.00',
    currency: 'ZAR',
    result: { code: '000.100.110' },
    customParameters: { bookingId: 'bk_enc_01', idempotencyKey: 'idem_enc_01' },
  });
  const encryptedHex = Buffer.concat([
    cipher.update(plainJson, 'utf8'),
    cipher.final(),
  ]).toString('hex');
  const authTagHex = cipher.getAuthTag().toString('hex');

  const encProcessor = new PaymentWebhookProcessor({
    store,
    secrets: { peach_payments: aesSecretHex },
    pinGenerator: () => '8421',
  });

  await assert.rejects(
    () =>
      encProcessor.processWebhook({
        provider: 'peach_payments',
        rawBody: Buffer.from(JSON.stringify({ encryptedBody: encryptedHex }), 'utf8'),
        headers: {
          'x-initialization-vector': iv.toString('hex'),
          'x-authentication-tag': '00'.repeat(16),
        },
      }),
    (err) => err.statusCode === 401
  );

  const encOutcome = await encProcessor.processWebhook({
    provider: 'peach_payments',
    rawBody: Buffer.from(JSON.stringify({ encryptedBody: encryptedHex }), 'utf8'),
    headers: {
      'x-initialization-vector': iv.toString('hex'),
      'x-authentication-tag': authTagHex,
    },
  });
  assert.equal(encOutcome.status, 'confirmed');
  assert.equal((await store.getBooking('bk_enc_01')).status, 'confirmed');
});

test('Peach realtime-eft payout batch contract: UUID v4 payoutId, 6-digit branchCode, bankName enum, 53* exclusion, HTTP adapter, and dryRun zero-mutation', async () => {
  const item = buildPeachRealtimeEftPayoutItem({
    reference: 'Glossit batch123',
    merchantReference: 'po_20261217_tech_ok',
    amountCents: 85000,
    accountNumber: '62001234567',
    branchCode: '250655',
    bankName: 'First National Bank',
    accountHolder: 'Nadia Jacobs',
  });
  assert.match(
    item.payoutId,
    /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
  );
  assert.equal(item.payoutMethod, 'realtime-eft');
  assert.equal(item.currency, 'ZAR');
  assert.equal(item.amount, 85000);
  assert.equal(item.branchCode, '250655');
  assert.equal(item.bankName, 'FNB');
  assert.equal(item.accountHolder, 'Nadia Jacobs');

  const store = new InMemoryPayoutBatchStore({
    staff: [{ uid: 'ops_1', uacGroupId: 'ops_admin', isActive: true, permissions: ['ledger.export'] }],
    wallets: [
      { id: 'tech_tech_ok', techId: 'tech_ok', beneficiaryType: 'tech', unpaidNetEarningsCents: 85000, openStoreOrdersCents: 0, paidOutTotalCents: 0 },
      { id: 'tech_tech_53', techId: 'tech_53', beneficiaryType: 'tech', unpaidNetEarningsCents: 50000, openStoreOrdersCents: 0, paidOutTotalCents: 0 },
    ],
    bankAccounts: [
      { beneficiaryId: 'tech_ok', beneficiaryName: 'Nadia Jacobs', bankDetailsVerified: true, accountNumber: '62001234567', branchCode: '250655', bankName: 'FNB' },
      { beneficiaryId: 'tech_53', beneficiaryName: 'Capitec Live Better', bankDetailsVerified: true, accountNumber: '53001122334', branchCode: '470010', bankName: 'CAPITEC BANK' },
    ],
  });

  const payoutHttpCalls = [];
  const adapter = new PeachPayoutAdapter({
    apiKey: 'jwt_payout_token_test',
    merchantId: 'merchant_sandbox_01',
    fetchFn: async (url, init) => {
      payoutHttpCalls.push({ url, init });
      return new Response(JSON.stringify({ batchId: 'PEACH_LIVE_BATCH_1', rejected: [] }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      });
    },
  });

  const service = new PayoutBatchService({
    store,
    peachPayoutAdapter: adapter,
    nowFn: () => new Date('2026-12-17T06:00:00.000Z'),
  });

  // 1. dryRun: true makes ZERO HTTP calls and ZERO Firestore/store mutations
  const drySummary = await service.runWeeklyPayoutBatch({
    actorUid: 'ops_1',
    requireAdminAuth: true,
    dryRun: true,
  });
  assert.equal(drySummary.dryRun, true);
  assert.equal(drySummary.eligibleCount, 1);
  assert.equal(drySummary.totalAmountCents, 85000);
  assert.equal(drySummary.failedBeneficiaries.length, 1);
  assert.equal(drySummary.payloadPreview.payouts.length, 1);
  assert.equal(drySummary.payloadPreview.payouts[0].payoutMethod, 'realtime-eft');
  assert.equal(drySummary.payloadPreview.payouts[0].currency, 'ZAR');
  assert.equal(drySummary.payloadPreview.payouts[0].amount, 85000);
  assert.equal(payoutHttpCalls.length, 0);
  assert.equal(store.payouts.length, 0);
  assert.equal(store.ledgerEntries.length, 0);
  assert.equal(store.payoutBatches.size, 0);
  assert.equal(store.wallets.get('tech_tech_ok').unpaidNetEarningsCents, 85000);

  // 2. Live execution posts official realtime-eft payload to Peach Payouts API
  const liveSummary = await service.runWeeklyPayoutBatch({
    actorUid: 'ops_1',
    requireAdminAuth: true,
    dryRun: false,
  });
  assert.equal(liveSummary.peachBatchReference, 'PEACH_LIVE_BATCH_1');
  assert.equal(payoutHttpCalls.length, 1);
  assert.equal(
    payoutHttpCalls[0].url,
    'https://sandbox-payouts.peachpayments.com/api/merchants/merchant_sandbox_01/payouts'
  );
  assert.equal(payoutHttpCalls[0].init.headers.Authorization, 'Bearer jwt_payout_token_test');
  const postedBody = JSON.parse(payoutHttpCalls[0].init.body);
  assert.equal(postedBody.payouts[0].payoutMethod, 'realtime-eft');
  assert.equal(postedBody.payouts[0].accountHolder, 'Nadia Jacobs');
  assert.equal(store.payouts.length, 1);
  assert.equal(store.wallets.get('tech_tech_ok').unpaidNetEarningsCents, 0);
});
