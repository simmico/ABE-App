import test, { before } from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { initializeApp, getApps } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';

const PROJECT_ID = process.env.GCLOUD_PROJECT || 'abe-beauty-sa-6cc5a';
const STORAGE_BUCKET = `${PROJECT_ID}.firebasestorage.app`;
const FIRESTORE_HOST = process.env.FIRESTORE_EMULATOR_HOST || '';
const AUTH_HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST || '127.0.0.1:9099';
const STORAGE_HOST = process.env.FIREBASE_STORAGE_EMULATOR_HOST || '127.0.0.1:9199';
const FUNCTIONS_HOST = process.env.FUNCTIONS_EMULATOR_HOST || '127.0.0.1:5001';
const REGION = 'africa-south1';
const EMULATOR_PEACH_SECRET =
  process.env.PEACH_WEBHOOK_SECRET || 'emulator_test_peach_secret';

const HAS_EMULATOR = Boolean(FIRESTORE_HOST);
const REQUIRE_EMULATOR = process.env.npm_lifecycle_event === 'test:emulator';

if (!HAS_EMULATOR && REQUIRE_EMULATOR) {
  test('Firebase Emulator Integration Suite requires FIRESTORE_EMULATOR_HOST', () => {
    assert.fail(
      'FIRESTORE_EMULATOR_HOST is not set. Run via: npx -y firebase-tools@latest emulators:exec --only auth,firestore,storage,functions "cd functions; npm test"'
    );
  });
} else if (!HAS_EMULATOR) {
  test(
    'Firebase Emulator Integration Suite (skipped offline when FIRESTORE_EMULATOR_HOST is unset)',
    { skip: 'FIRESTORE_EMULATOR_HOST unset; run inside firebase emulators:exec' },
    () => {}
  );
} else {
  if (getApps().length === 0) {
    initializeApp({ projectId: PROJECT_ID, storageBucket: STORAGE_BUCKET });
  }
  const db = getFirestore();
  const auth = getAuth();

  function toFirestoreValue(val) {
    if (val === null || val === undefined) return { nullValue: null };
    if (typeof val === 'string') return { stringValue: val };
    if (typeof val === 'boolean') return { booleanValue: val };
    if (typeof val === 'number') {
      return Number.isInteger(val)
        ? { integerValue: String(val) }
        : { doubleValue: val };
    }
    if (Array.isArray(val)) {
      return { arrayValue: { values: val.map(toFirestoreValue) } };
    }
    if (typeof val === 'object') {
      const fields = {};
      for (const [k, v] of Object.entries(val)) {
        if (v !== undefined) fields[k] = toFirestoreValue(v);
      }
      return { mapValue: { fields } };
    }
    throw new Error(`Unsupported Firestore value type: ${typeof val}`);
  }

  function toFirestoreDoc(obj) {
    const fields = {};
    for (const [k, v] of Object.entries(obj)) {
      if (v !== undefined) fields[k] = toFirestoreValue(v);
    }
    return { fields };
  }

  async function ensureAuthUserAndToken(uid, email) {
    try {
      await auth.deleteUser(uid);
    } catch {
      // User did not exist yet.
    }
    await auth.createUser({
      uid,
      email,
      password: 'Password123!',
      emailVerified: true,
    });
    const res = await fetch(
      `http://${AUTH_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-emulator-key`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email,
          password: 'Password123!',
          returnSecureToken: true,
        }),
      }
    );
    assert.equal(res.status, 200, `Auth signInWithPassword failed for ${uid}`);
    const body = await res.json();
    return body.idToken;
  }

  async function firestoreRest(method, docPath, idToken, data = null) {
    const url = `http://${FIRESTORE_HOST}/v1/projects/${PROJECT_ID}/databases/(default)/documents/${docPath}`;
    const headers = {};
    if (idToken) headers.Authorization = `Bearer ${idToken}`;
    if (data !== null) headers['Content-Type'] = 'application/json';
    const res = await fetch(url, {
      method,
      headers,
      body: data !== null ? JSON.stringify(toFirestoreDoc(data)) : undefined,
    });
    const text = await res.text();
    let json = null;
    try {
      json = JSON.parse(text);
    } catch {
      json = { raw: text };
    }
    return { status: res.status, body: json };
  }

  async function callFunction(fnName, data, idToken = null) {
    const url = `http://${FUNCTIONS_HOST}/${PROJECT_ID}/${REGION}/${fnName}`;
    const headers = { 'Content-Type': 'application/json' };
    if (idToken) headers.Authorization = `Bearer ${idToken}`;
    const res = await fetch(url, {
      method: 'POST',
      headers,
      body: JSON.stringify({ data }),
    });
    const json = await res.json();
    return { status: res.status, body: json };
  }

  async function uploadToStorageEmulator(objectPath, idToken, { contentType, metadata = {}, bytes = 'glossit-test-bytes' }) {
    const boundary = `glossit_boundary_${crypto.randomUUID().slice(0, 8)}`;
    const metaJson = JSON.stringify({ contentType, metadata });
    const payload = Buffer.concat([
      Buffer.from(
        `--${boundary}\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${metaJson}\r\n` +
          `--${boundary}\r\nContent-Type: ${contentType}\r\n\r\n`
      ),
      Buffer.isBuffer(bytes) ? bytes : Buffer.from(bytes, 'utf8'),
      Buffer.from(`\r\n--${boundary}--\r\n`),
    ]);

    const url = `http://${STORAGE_HOST}/v0/b/${STORAGE_BUCKET}/o?name=${encodeURIComponent(objectPath)}`;
    const headers = {
      'Content-Type': `multipart/related; boundary=${boundary}`,
      'X-Goog-Upload-Protocol': 'multipart',
    };
    if (idToken) headers.Authorization = `Firebase ${idToken}`;
    const res = await fetch(url, { method: 'POST', headers, body: payload });
    const text = await res.text();
    return { status: res.status, body: text };
  }

  async function readFromStorageEmulator(objectPath, idToken = null) {
    const url = `http://${STORAGE_HOST}/v0/b/${STORAGE_BUCKET}/o/${encodeURIComponent(objectPath)}?alt=media`;
    const headers = {};
    if (idToken) headers.Authorization = `Firebase ${idToken}`;
    const res = await fetch(url, { method: 'GET', headers });
    return { status: res.status, text: await res.text() };
  }

  const tokens = {};
  const futureIso = new Date(Date.now() + 24 * 60 * 60_000).toISOString();

  before(async () => {
    await fetch(
      `http://${FIRESTORE_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`,
      { method: 'DELETE' }
    );

    const accounts = [
      ['client_e2e', 'client.e2e@glossit.co.za', 'client', true, []],
      ['client_other', 'other.e2e@glossit.co.za', 'client', true, []],
      ['tech_e2e', 'tech.e2e@glossit.co.za', 'tech', true, []],
      ['salon_owner_e2e', 'salon.e2e@glossit.co.za', 'salon_partner', true, []],
      ['staff_active', 'staff.active@glossit.co.za', 'support_agent', true, []],
      ['staff_inactive', 'staff.inactive@glossit.co.za', 'support_agent', false, []],
    ];

    for (const [uid, email, uacGroupId, isActive, permissions] of accounts) {
      tokens[uid] = await ensureAuthUserAndToken(uid, email);
      await db.collection('users').doc(uid).set({
        id: uid,
        name: uid,
        email,
        uacGroupId,
        city: 'CPT',
        permissions,
        isActive,
        walletBalanceZar: 0,
      });
    }

    await db.collection('tech_profiles').doc('tech_e2e').set({
      userId: 'tech_e2e',
      displayName: 'Nadia Jacobs',
      tierBadge: 'certified_pro',
      verifiedStudioId: 'studio_cpt_verified',
      city: 'CPT',
      bio: 'Cape Town nail artist.',
      pendingStoreCreditZar: 0,
      rating: 4.9,
      completedBookingsCount: 5,
      isApproved: true,
      isSuspended: false,
    });

    await db.collection('commercial_venues').doc('studio_cpt_verified').set({
      id: 'studio_cpt_verified',
      name: 'Atelier Rose Studio',
      city: 'CPT',
      suburb: 'Sea Point',
      address: '118 Regent Road, Sea Point, Cape Town',
      type: 'verified_studio',
      isVerified: true,
      emptyChairFeeZar: 0,
      hourlyChairRateCents: 0,
    });

    await db.collection('commercial_venues').doc('salon_cpt_partner').set({
      id: 'salon_cpt_partner',
      ownerId: 'salon_owner_e2e',
      name: 'Velvet Lounge Claremont',
      city: 'CPT',
      suburb: 'Claremont',
      address: '42 Main Road, Claremont, Cape Town',
      type: 'partner_salon',
      isVerified: true,
      addendumAccepted: true,
      addendumVersion: 'v1.0',
      hourlyChairRateCents: 8000,
    });

    await db.collection('empty_chair_slots').doc('slot_cpt_partner_01').set({
      slotId: 'slot_cpt_partner_01',
      ownerId: 'salon_owner_e2e',
      venueId: 'salon_cpt_partner',
      venueName: 'Velvet Lounge Claremont',
      city: 'CPT',
      suburb: 'Claremont',
      address: '42 Main Road, Claremont, Cape Town',
      chairFeeZar: 40,
      chairFeeCents: 4000,
      windowLabel: 'Tue 10:00 - 14:00',
      isAvailable: true,
    });

    await db.collection('commercial_venues').doc('venue_unverified').set({
      id: 'venue_unverified',
      name: 'Pending Salon Studio',
      city: 'CPT',
      suburb: 'Gardens',
      address: '12 Kloof Street, Gardens',
      type: 'verified_studio',
      isVerified: false,
      emptyChairFeeZar: 0,
    });

    await db.collection('visual_contract_items').doc('look_studio_400').set({
      id: 'look_studio_400',
      techId: 'tech_e2e',
      techDisplayName: 'Nadia Jacobs',
      techTierBadge: 'certified_pro',
      photoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/look.jpg',
      title: 'Sculpted Almond BIAB',
      basePriceZar: 400,
      baseDurationMinutes: 75,
      city: 'CPT',
      venueId: 'studio_cpt_verified',
      venueName: 'Atelier Rose Studio',
      venueType: 'verified_studio',
      styleCategory: 'BIAB',
      moderationStatus: 'approved',
      allowedModifiers: [],
    });

    await db.collection('visual_contract_items').doc('look_partner_400').set({
      id: 'look_partner_400',
      techId: 'tech_e2e',
      techDisplayName: 'Nadia Jacobs',
      techTierBadge: 'certified_pro',
      photoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/look2.jpg',
      title: 'French Chrome Gel',
      basePriceZar: 400,
      baseDurationMinutes: 75,
      city: 'CPT',
      venueId: 'salon_cpt_partner',
      venueName: 'Velvet Lounge Claremont',
      venueType: 'partner_salon',
      styleCategory: 'French',
      moderationStatus: 'approved',
      allowedModifiers: [],
    });
  });

  test('Emulator Venue-only booking enforcement: firestore.rules + createCheckoutSession', async () => {
    // 1. Direct client SDK / REST booking creation is blocked by firestore.rules (allow create: if false)
    const directValidRes = await firestoreRest(
      'PATCH',
      'bookings/bk_direct_blocked',
      tokens.client_e2e,
      {
        id: 'bk_direct_blocked',
        clientId: 'client_e2e',
        techId: 'tech_e2e',
        visualContractItemId: 'look_studio_400',
        venueType: 'verified_studio',
        venueId: 'studio_cpt_verified',
        verifiedStudioId: 'studio_cpt_verified',
        city: 'CPT',
        status: 'pending_payment',
        totalPriceZar: 400,
        totalDurationMinutes: 75,
      }
    );
    assert.equal(directValidRes.status, 403);

    // 2. Tech trying to register a residential/house-call commercial venue is rejected by firestore.rules
    const residentialVenueRes = await firestoreRest(
      'PATCH',
      'commercial_venues/venue_residential_bad',
      tokens.tech_e2e,
      {
        id: 'venue_residential_bad',
        ownerId: 'tech_e2e',
        name: 'Mobile Tech Home Visit',
        city: 'CPT',
        suburb: 'Sea Point',
        address: 'Private residential home visit',
        type: 'verified_studio',
        isVerified: false,
        emptyChairFeeZar: 0,
      }
    );
    assert.equal(residentialVenueRes.status, 403);

    // 3. Verified studio checkout succeeds via createCheckoutSession
    const studioRes = await callFunction(
      'createCheckoutSession',
      {
        bookingId: 'bk_e2e_studio',
        lookId: 'look_studio_400',
        venueId: 'studio_cpt_verified',
        venueType: 'verified_studio',
        scheduledAtIso: futureIso,
      },
      tokens.client_e2e
    );
    assert.equal(studioRes.status, 200);
    assert.equal(studioRes.body.result.status, 'pending_payment');
    const studioDoc = (await db.collection('bookings').doc('bk_e2e_studio').get()).data();
    assert.equal(studioDoc.verifiedStudioId, 'studio_cpt_verified');

    // 4. Unverified or residential venue checkout is rejected by createCheckoutSession
    for (const badPayload of [
      {
        lookId: 'look_studio_400',
        venueId: 'venue_unverified',
        venueType: 'verified_studio',
        scheduledAtIso: futureIso,
      },
      {
        lookId: 'look_studio_400',
        venueId: 'studio_cpt_verified',
        venueType: 'house_call',
        venueAddress: 'Private residential home visit',
        scheduledAtIso: futureIso,
      },
    ]) {
      const badRes = await callFunction('createCheckoutSession', badPayload, tokens.client_e2e);
      assert.notEqual(badRes.status, 200);
    }
  });

  test('Emulator Closed-loop wallet protection: firestore.rules + cancelBooking 100% refund', async () => {
    // 1. Direct client write to users/{uid}.walletBalanceZar is denied (403)
    const userWalletMut = await firestoreRest(
      'PATCH',
      'users/client_e2e',
      tokens.client_e2e,
      {
        id: 'client_e2e',
        name: 'client_e2e',
        email: 'client.e2e@glossit.co.za',
        uacGroupId: 'client',
        city: 'CPT',
        permissions: [],
        isActive: true,
        walletBalanceZar: 5000,
      }
    );
    assert.equal(userWalletMut.status, 403);

    // 2. Direct client write to wallets/{uid} is denied (403)
    const directWalletWrite = await firestoreRest(
      'PATCH',
      'wallets/client_e2e',
      tokens.client_e2e,
      {
        clientId: 'client_e2e',
        balanceCents: 99900,
        supportsCashWithdrawal: false,
      }
    );
    assert.equal(directWalletWrite.status, 403);

    // 3. Server-authoritative cancelBooking before 15-min cutoff credits 100% to wallets/{uid}
    const checkout = await callFunction(
      'createCheckoutSession',
      {
        bookingId: 'bk_e2e_cancel',
        lookId: 'look_studio_400',
        scheduledAtIso: futureIso,
      },
      tokens.client_e2e
    );
    assert.equal(checkout.status, 200);

    await db.collection('bookings').doc('bk_e2e_cancel').update({
      status: 'confirmed',
      paymentProvider: 'peach_payments',
      confirmedAtIso: new Date().toISOString(),
    });

    const cancelRes = await callFunction(
      'cancelBooking',
      { bookingId: 'bk_e2e_cancel', reason: 'Schedule change' },
      tokens.client_e2e
    );
    assert.equal(cancelRes.status, 200);
    assert.equal(cancelRes.body.result.refunded, true);
    assert.equal(cancelRes.body.result.status, 'cancelled_by_client');
    assert.equal(cancelRes.body.result.refundedCents, 40000);

    const walletSnap = await db.collection('wallets').doc('client_e2e').get();
    assert.equal(walletSnap.exists, true);
    assert.equal(walletSnap.data().balanceCents, 40000);
    assert.equal(walletSnap.data().supportsCashWithdrawal, false);
  });

  test('Emulator 3-line ledger settlement + Staff UAC Storage access (Auth, Firestore, Storage, Functions)', async () => {
    const bookingId = 'bk_e2e_settle';

    // 1. Checkout at Partner Salon (R400 gross, 75m -> 3 half-hour blocks * R80/hr / 2 = R120 chair fee = 30% <= 35%; 15% platform fee = R60; net = R220)
    const coRes = await callFunction(
      'createCheckoutSession',
      {
        bookingId,
        lookId: 'look_partner_400',
        venueId: 'salon_cpt_partner',
        venueType: 'partner_salon',
        partnerSalonChairSlotId: 'slot_cpt_partner_01',
        scheduledAtIso: futureIso,
        applyWallet: false,
      },
      tokens.client_e2e
    );
    assert.equal(coRes.status, 200);
    assert.equal(coRes.body.result.chairFeeCents, 12000);
    assert.equal(coRes.body.result.platformFeeCents, 6000);
    assert.equal(coRes.body.result.techNetCents, 22000);

    // 2. Confirm booking via live peachWebhook with HMAC-SHA256 signature
    const webhookBody = JSON.stringify({
      id: 'pp_tx_e2e_01',
      type: 'DB',
      merchantTransactionId: `GLOSSIT_PP_${bookingId}`,
      amount: '400.00',
      currency: 'ZAR',
      result: { code: '000.100.110' },
      customParameters: { bookingId, idempotencyKey: `idem_${bookingId}` },
    });
    const sig = crypto
      .createHmac('sha256', EMULATOR_PEACH_SECRET)
      .update(Buffer.from(webhookBody, 'utf8'))
      .digest('hex');

    const whRes = await fetch(
      `http://${FUNCTIONS_HOST}/${PROJECT_ID}/${REGION}/peachWebhook`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-peach-signature': sig,
        },
        body: webhookBody,
      }
    );
    assert.equal(whRes.status, 200);
    const whJson = await whRes.json();
    assert.equal(whJson.status, 'confirmed');
    assert.equal(whJson.pinGenerated, true);

    // Client can read booking PIN via firestore.rules; tech cannot
    const clientPinRead = await firestoreRest('GET', `booking_pins/${bookingId}`, tokens.client_e2e);
    assert.equal(clientPinRead.status, 200);
    const techPinRead = await firestoreRest('GET', `booking_pins/${bookingId}`, tokens.tech_e2e);
    assert.equal(techPinRead.status, 403);
    const pinCode = clientPinRead.body.fields.pinCode.stringValue;
    assert.match(pinCode, /^\d{4}$/);

    // 3. Start lock via verifyAppointmentStartLock -> in_progress
    const startRes = await callFunction(
      'verifyAppointmentStartLock',
      { bookingId, enteredPin: pinCode, biometricVerified: true },
      tokens.tech_e2e
    );
    assert.equal(startRes.status, 200);
    assert.equal(startRes.body.result.bookingStatus, 'in_progress');

    // 4. Storage Rules: upload completion without captureSource=camera is denied (403); with captureSource=camera succeeds (200)
    const missingCameraMeta = await uploadToStorageEmulator(
      `completions/${bookingId}/bad.jpg`,
      tokens.tech_e2e,
      { contentType: 'image/jpeg', metadata: { captureSource: 'gallery' } }
    );
    assert.equal(missingCameraMeta.status, 403);

    const completionPath = `completions/${bookingId}/proof.jpg`;
    const validUpload = await uploadToStorageEmulator(completionPath, tokens.tech_e2e, {
      contentType: 'image/jpeg',
      metadata: { captureSource: 'camera' },
    });
    assert.equal(validUpload.status, 200);

    // Upload KYC doc as tech
    const kycPath = 'kyc_documents/tech_e2e/id.pdf';
    const kycUpload = await uploadToStorageEmulator(kycPath, tokens.tech_e2e, {
      contentType: 'application/pdf',
    });
    assert.equal(kycUpload.status, 200);

    // 5. Complete & settle 3-line ledger via completeAppointmentAndSettle
    const storageEmulatorUrl = `http://${STORAGE_HOST}/v0/b/${STORAGE_BUCKET}/o/${encodeURIComponent(completionPath)}?alt=media`;
    const settleRes = await callFunction(
      'completeAppointmentAndSettle',
      {
        bookingId,
        photoSource: 'camera',
        liveCompletionPhotoUrl: storageEmulatorUrl,
      },
      tokens.tech_e2e
    );
    assert.equal(settleRes.status, 200);
    assert.equal(settleRes.body.result.completed, true);
    assert.equal(settleRes.body.result.platformFeeCents, 6000);
    assert.equal(settleRes.body.result.chairFeeCents, 12000);
    assert.equal(settleRes.body.result.techNetCents, 22000);

    // Assert 3 immutable ledger docs + earnings wallets
    const platSnap = await db.collection('financial_ledger').doc(`led_settle_plat_${bookingId}`).get();
    const salonSnap = await db.collection('financial_ledger').doc(`led_settle_salon_${bookingId}`).get();
    const techSnap = await db.collection('financial_ledger').doc(`led_settle_tech_${bookingId}`).get();
    assert.equal(platSnap.data().entryType, 'platform_commission_15pct');
    assert.equal(platSnap.data().amountZarCents, 6000);
    assert.equal(salonSnap.data().entryType, 'salon_chair_fee_credit');
    assert.equal(salonSnap.data().amountZarCents, 12000);
    assert.equal(techSnap.data().entryType, 'tech_net_earning');
    assert.equal(techSnap.data().amountZarCents, 22000);

    const techWallet = (await db.collection('wallets').doc('tech_tech_e2e').get()).data();
    const salonWallet = (await db.collection('wallets').doc('salon_salon_owner_e2e').get()).data();
    assert.equal(techWallet.unpaidNetEarningsCents, 22000);
    assert.equal(salonWallet.unpaidNetEarningsCents, 12000);

    // Client direct write to financial_ledger is denied (403)
    const forgedLedger = await firestoreRest(
      'PATCH',
      `financial_ledger/led_forged_${bookingId}`,
      tokens.tech_e2e,
      {
        id: `led_forged_${bookingId}`,
        idempotencyKey: `forged:${bookingId}`,
        userId: 'tech_e2e',
        entryType: 'tech_net_earning',
        amountZarCents: 99999,
        direction: 'credit',
        description: 'Forged entry',
        createdAtIso: new Date().toISOString(),
      }
    );
    assert.equal(forgedLedger.status, 403);

    // Upload dispute evidence as owning client (allowed when booking is completed)
    const disputePath = `disputes/${bookingId}/evidence.jpg`;
    const disputeUpload = await uploadToStorageEmulator(disputePath, tokens.client_e2e, {
      contentType: 'image/jpeg',
    });
    assert.equal(disputeUpload.status, 200);

    // 6. Staff UAC Storage access checks across completions/, disputes/, and kyc_documents/
    const accessMatrix = [
      { label: 'active staff', token: tokens.staff_active, expectedStatus: 200 },
      { label: 'inactive staff', token: tokens.staff_inactive, expectedStatus: 403 },
      { label: 'unrelated user', token: tokens.client_other, expectedStatus: 403 },
      { label: 'unauthenticated', token: null, expectedStatus: 403 },
    ];

    for (const path of [completionPath, disputePath, kycPath]) {
      for (const actor of accessMatrix) {
        const res = await readFromStorageEmulator(path, actor.token);
        assert.equal(
          res.status,
          actor.expectedStatus,
          `Expected HTTP ${actor.expectedStatus} for ${actor.label} reading ${path}, got ${res.status}`
        );
      }
    }
  });
}
