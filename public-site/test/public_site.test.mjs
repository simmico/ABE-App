import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const publicDir = path.resolve(import.meta.dirname, '..');
const require = createRequire(import.meta.url);

function readPublicFile(relPath) {
  return fs.readFileSync(path.join(publicDir, relPath), 'utf8');
}

function createDomHarness() {
  const byId = new Map();
  const docListeners = new Map();

  function makeClassList(el) {
    const set = new Set();
    return {
      add: (...cls) => cls.forEach((c) => set.add(c)),
      remove: (...cls) => cls.forEach((c) => set.delete(c)),
      toggle: (c, force) => {
        if (force === undefined) {
          if (set.has(c)) {
            set.delete(c);
            return false;
          }
          set.add(c);
          return true;
        }
        if (force) set.add(c);
        else set.delete(c);
        return Boolean(force);
      },
      contains: (c) => set.has(c),
    };
  }

  function createEl(tagName, id) {
    const attrs = new Map();
    const listeners = new Map();
    const el = {
      tagName: tagName.toUpperCase(),
      id: id || '',
      name: '',
      type: 'text',
      value: '',
      checked: false,
      disabled: false,
      hidden: false,
      textContent: '',
      children: [],
      parentElement: null,
      classList: makeClassList(),
      setAttribute(k, v) {
        attrs.set(k, String(v));
      },
      getAttribute(k) {
        return attrs.has(k) ? attrs.get(k) : null;
      },
      hasAttribute(k) {
        return attrs.has(k);
      },
      removeAttribute(k) {
        attrs.delete(k);
      },
      addEventListener(type, fn) {
        if (!listeners.has(type)) listeners.set(type, []);
        listeners.get(type).push(fn);
      },
      async dispatchEvent(event) {
        event.target = event.target || el;
        const handlers = listeners.get(event.type) || [];
        for (const fn of handlers) {
          await fn(event);
        }
      },
      focus() {
        documentObj.activeElement = el;
      },
      appendChild(child) {
        child.parentElement = el;
        el.children.push(child);
        return child;
      },
      querySelector(selector) {
        if (selector === 'button[type="submit"]') {
          return el.children.find((c) => c.tagName === 'BUTTON' && c.type === 'submit') || null;
        }
        if (selector === 'a') {
          return el.children.find((c) => c.tagName === 'A') || null;
        }
        return null;
      },
      querySelectorAll(selector) {
        if (selector === 'input, select, textarea') {
          return el.children.filter((c) =>
            ['INPUT', 'SELECT', 'TEXTAREA'].includes(c.tagName)
          );
        }
        return [];
      },
      closest(selector) {
        let cur = el;
        while (cur) {
          if (selector === 'a' && cur.tagName === 'A') return cur;
          cur = cur.parentElement;
        }
        return null;
      },
      contains(target) {
        if (target === el) return true;
        return el.children.some((c) => c.contains(target));
      },
      reset() {
        for (const c of el.children) {
          if (c.tagName === 'INPUT') {
            if (c.type === 'checkbox') c.checked = false;
            else c.value = c.defaultValue ?? '';
          } else if (c.tagName === 'SELECT') {
            c.value = c.defaultValue ?? '';
          }
        }
      },
    };
    if (id) byId.set(id, el);
    return el;
  }

  const header = createEl('header', 'top');
  const toggleBtn = createEl('button', 'nav-toggle');
  toggleBtn.type = 'button';
  toggleBtn.setAttribute('aria-expanded', 'false');
  toggleBtn.setAttribute('aria-controls', 'primary-nav-list');
  const navList = createEl('ul', 'primary-nav-list');
  const navLink = createEl('a', 'nav-link-1');
  navList.appendChild(navLink);
  header.appendChild(toggleBtn);
  header.appendChild(navList);

  const documentObj = {
    activeElement: null,
    getElementById: (id) => byId.get(id) || null,
    querySelector: (selector) => (selector === '.site-header' ? header : null),
    querySelectorAll: () => [],
    createElement: (tag) => createEl(tag),
    addEventListener(type, fn) {
      if (!docListeners.has(type)) docListeners.set(type, []);
      docListeners.get(type).push(fn);
    },
    async dispatchEvent(event) {
      const handlers = docListeners.get(event.type) || [];
      for (const fn of handlers) {
        await fn(event);
      }
    },
  };

  function registerForm(formId, statusId, fieldsSpec, submitText) {
    const form = createEl('form', formId);
    const status = createEl('div', statusId);
    for (const spec of fieldsSpec) {
      const input = createEl(spec.tag || 'input', spec.id);
      input.name = spec.name;
      input.type = spec.type || 'text';
      input.value = spec.value ?? '';
      input.defaultValue = spec.defaultValue ?? '';
      input.checked = Boolean(spec.checked);
      input.setAttribute('aria-invalid', 'false');
      if (spec.errorId) {
        input.setAttribute('data-error', spec.errorId);
        const errSpan = createEl('span', spec.errorId);
        errSpan.hidden = true;
        form.appendChild(errSpan);
      }
      if (spec.describedBy) {
        input.setAttribute('aria-describedby', spec.describedBy);
      }
      form.appendChild(input);
    }
    const btn = createEl('button', `${formId}-submit`);
    btn.type = 'submit';
    btn.textContent = submitText;
    form.appendChild(btn);
    form.appendChild(status);
    return { form, btn, status };
  }

  return { documentObj, header, toggleBtn, navList, navLink, registerForm, byId };
}

class FakeFormData {
  constructor(form) {
    this._map = new Map();
    for (const field of form.querySelectorAll('input, select, textarea')) {
      if (!field.name) continue;
      if (field.type === 'checkbox') {
        if (field.checked) this._map.set(field.name, 'on');
      } else {
        this._map.set(field.name, field.value);
      }
    }
  }
  get(key) {
    return this._map.has(key) ? this._map.get(key) : null;
  }
}

function loadAppWithMocks({ fetchImpl } = {}) {
  const harness = createDomHarness();
  const prevGlobals = {
    document: globalThis.document,
    window: globalThis.window,
    FormData: globalThis.FormData,
    fetch: globalThis.fetch,
  };

  globalThis.document = harness.documentObj;
  globalThis.window = {
    location: { protocol: 'https:' },
    matchMedia: () => ({
      matches: false,
      addEventListener: () => {},
    }),
  };
  globalThis.FormData = FakeFormData;
  globalThis.fetch =
    fetchImpl ||
    (async () => ({
      ok: true,
      json: async () => ({ ok: true }),
    }));

  const appPath = path.join(publicDir, 'js', 'app.js');
  delete require.cache[appPath];
  const app = require(appPath);

  return {
    app,
    harness,
    cleanup() {
      delete require.cache[appPath];
      globalThis.document = prevGlobals.document;
      globalThis.window = prevGlobals.window;
      globalThis.FormData = prevGlobals.FormData;
      globalThis.fetch = prevGlobals.fetch;
    },
  };
}

test('Public website enforces zero em-dashes, strict CSP without inline styles/unsafe sinks, and Firebase security headers', () => {
  const files = ['index.html', 'css/styles.css', 'js/app.js'];
  for (const file of files) {
    const content = readPublicFile(file);
    assert.equal(
      content.includes('\u2014'),
      false,
      `Forbidden em-dash found in public-site/${file}`
    );
  }

  assert.equal(
    fs.existsSync(path.join(publicDir, 'admin-seeder.html')),
    false,
    'admin-seeder.html must be removed from public-site'
  );

  const firebaseConfigRaw = fs.readFileSync(
    path.resolve(publicDir, '..', 'firebase.json'),
    'utf8'
  );
  assert.equal(
    firebaseConfigRaw.includes('\u2014'),
    false,
    'Forbidden em-dash found in firebase.json'
  );

  const firebaseConfig = JSON.parse(firebaseConfigRaw);
  const publicHosting = firebaseConfig.hosting.find(
    (target) => target.target === 'public-site'
  );
  assert.ok(publicHosting, 'Missing public-site hosting target in firebase.json');

  const globalHeadersEntry = publicHosting.headers.find(
    (entry) => entry.source === '**'
  );
  assert.ok(globalHeadersEntry, 'Missing global ** headers in firebase.json');

  const headerMap = new Map(
    globalHeadersEntry.headers.map((h) => [h.key, h.value])
  );
  const csp = headerMap.get('Content-Security-Policy') || '';
  assert.ok(csp.length > 0, 'Content-Security-Policy header missing in firebase.json');
  assert.match(csp, /object-src 'none'/);
  assert.match(csp, /frame-ancestors 'none'/);
  assert.match(csp, /https:\/\/africa-south1-abe-beauty-sa-6cc5a\.cloudfunctions\.net/);
  assert.equal(headerMap.get('X-Frame-Options'), 'DENY');
  assert.equal(headerMap.get('X-Content-Type-Options'), 'nosniff');

  const seederHeadersEntry = publicHosting.headers.find(
    (entry) => entry.source === '/admin-seeder.html'
  );
  assert.equal(
    seederHeadersEntry,
    undefined,
    '/admin-seeder.html header block must be removed from firebase.json'
  );

  const indexHtml = readPublicFile('index.html');
  assert.equal(/\bstyle\s*=/.test(indexHtml), false, 'Inline style attributes violate strict CSP in index.html');
  assert.equal(/admin-seeder\.html/.test(indexHtml), false, 'Public landing page must not link admin-seeder.html');

  const js = readPublicFile('js/app.js');
  assert.equal(/\binnerHTML\b/.test(js), false, 'innerHTML must not be used in public-site/js/app.js');
  assert.equal(/\beval\s*\(/.test(js), false, 'eval() must not be used in public-site/js/app.js');
  assert.equal(/offlineQueued/.test(js), false, 'Fake offlineQueued success fallback must not exist');
  assert.equal(/initAdminSeederForm/.test(js), false, 'initAdminSeederForm must be removed from public-site/js/app.js');
  assert.match(js, /https:\/\/africa-south1-abe-beauty-sa-6cc5a\.cloudfunctions\.net/);
});

test('Public website includes CPT/JHB showcase, onboarding forms, waitlist, and SA merchant policies', () => {
  const indexHtml = readPublicFile('index.html');
  assert.match(indexHtml, /Cape Town \(CPT\)/);
  assert.match(indexHtml, /Johannesburg \(JHB\)/);
  assert.match(indexHtml, /Apply as a Founding Nail Tech/);
  assert.match(indexHtml, /List Your Salon's Empty Chairs/);
  assert.match(indexHtml, /Glossit/);
  assert.match(indexHtml, /GLOSSIT_FOUNDING_50/);
  assert.match(indexHtml, /Peach Payments/);
  assert.match(indexHtml, /100%/);
  assert.match(indexHtml, /15-minute/);
  assert.match(indexHtml, /R250/);
  assert.match(indexHtml, /POPIA/);
  assert.match(indexHtml, /support@glossit\.co\.za/);
  assert.equal(/Visual Contract/i.test(indexHtml), false, 'Visual Contract copy must be scrubbed from public-site/index.html');
  assert.equal(/Paystack|PayJustNow|75%|abe\.co\.za|R150/i.test(indexHtml), false, 'Legacy Paystack/PayJustNow/75%/abe.co.za/R150 copy must be scrubbed');

  assert.match(indexHtml, /<link\s+rel="canonical"\s+href="https:\/\/glossit\.co\.za\/"\s*\/?>/);
  assert.match(indexHtml, /<meta\s+property="og:url"\s+content="https:\/\/glossit\.co\.za\/"\s*\/?>/);

  const robotsTxt = readPublicFile('robots.txt');
  const sitemapXml = readPublicFile('sitemap.xml');
  assert.equal(/abe\.co\.za/i.test(robotsTxt), false, 'Legacy abe.co.za domain must be scrubbed from public-site/robots.txt');
  assert.equal(/admin-seeder\.html/i.test(robotsTxt), false, 'Deleted admin-seeder.html reference must be removed from public-site/robots.txt');
  assert.match(robotsTxt, /^Sitemap:\s*https:\/\/glossit\.co\.za\/sitemap\.xml\s*$/m);
  assert.equal(/abe\.co\.za/i.test(sitemapXml), false, 'Legacy abe.co.za domain must be scrubbed from public-site/sitemap.xml');
  assert.match(sitemapXml, /<loc>https:\/\/glossit\.co\.za\/<\/loc>/);
});

test('Public website uses exact anchors, waitlist store links, locked chair-fee terms, Peach Growth Plan POPIA copy, and static showcase', () => {
  const indexHtml = readPublicFile('index.html');
  const css = readPublicFile('css/styles.css');
  const js = readPublicFile('js/app.js');

  // List Empty Chairs anchor must target the exact Partner Salon card ID (not generic #onboarding)
  assert.match(indexHtml, /<a\s+href="#salon-application">List Empty Chairs<\/a>/);
  assert.match(indexHtml, /<article\s+class="form-card"\s+id="salon-application"/);
  assert.match(indexHtml, /<a\s+href="#tech-application">Apply as Tech<\/a>/);
  assert.match(indexHtml, /<article\s+class="form-card"\s+id="tech-application"/);

  // Every #anchor link in index.html must resolve to an existing element id
  const definedIds = new Set([...indexHtml.matchAll(/\bid\s*=\s*"([^"]+)"/g)].map((m) => m[1]));
  const hashTargets = [...indexHtml.matchAll(/\bhref\s*=\s*"#([^"]*)"/g)].map((m) => m[1]);
  assert.ok(hashTargets.length > 0);
  for (const target of hashTargets) {
    assert.ok(target.length > 0 && definedIds.has(target), `Broken #anchor link target "#${target}" in public-site/index.html`);
  }

  // App Store / Google Play badges must link cleanly to #waitlist with accessible labels (no dead spans or #)
  assert.equal(/<span\s+class="store-pill"/.test(indexHtml), false, 'Store badges must not be dead <span> elements');
  assert.equal(/href="#"/.test(indexHtml), false, 'Dead # links must not appear in public-site/index.html');
  assert.match(indexHtml, /<a\s+class="store-pill"\s+href="#waitlist"\s+aria-label="[^"]*iOS App Store[^"]*"/);
  assert.match(indexHtml, /<a\s+class="store-pill"\s+href="#waitlist"\s+aria-label="[^"]*Google Play[^"]*"/);

  // Locked salon chair-fee terms
  assert.match(indexHtml, /priced per 30 minutes/);
  assert.match(indexHtml, /35% of look price cap/);
  assert.match(indexHtml, /R30-R48 per 30 min recommended guide/);

  // POPIA & payment wording references Peach Payments (Growth Plan)
  assert.match(indexHtml, /Peach Payments \(Growth Plan\)/);
  assert.match(
    indexHtml,
    /Card details are tokenised via Peach Payments \(Growth Plan\)/
  );

  // Showcase gallery stays static (no live Firestore fetches)
  assert.equal(/firestore\.googleapis\.com|initializeApp|getFirestore/i.test(js), false);

  // Mobile nav markup & CSS accessibility hooks
  assert.match(indexHtml, /class="skip-link"\s+href="#main-content"/);
  assert.match(indexHtml, /id="nav-toggle"[^>]*aria-expanded="false"[^>]*aria-controls="primary-nav-list"/);
  assert.match(css, /:focus-visible/);
  assert.match(css, /\.skip-link:focus-visible/);
  assert.match(css, /@media\s*\(max-width:\s*520px\)/);
  assert.match(css, /minmax\(min\(260px,\s*100%\),\s*1fr\)/);

  // Zero US spellings in user-facing copy
  assert.equal(/\b(color|center|organize|canceled|license|program|tokenized|favorite)\b/i.test(indexHtml), false);
});

test('Client-side validation enforces R250 base price floor, strict venue policy, email, SA phone, and salon bounds', () => {
  const { app, cleanup } = loadAppWithMocks();
  try {
    // R250 base price floor checks
    assert.equal(app.validateBasePriceRange('R380 - R650').valid, true);
    assert.equal(app.validateBasePriceRange('R250').valid, true);
    assert.equal(app.validateBasePriceRange('450').valid, true);
    assert.equal(app.validateBasePriceRange('R1,200').valid, true);

    assert.equal(app.validateBasePriceRange('').valid, false);
    assert.equal(app.validateBasePriceRange('abc').valid, false);
    assert.equal(app.validateBasePriceRange('-300').valid, false);
    assert.equal(app.validateBasePriceRange('249').valid, false);
    assert.equal(app.validateBasePriceRange('249.99').valid, false);
    assert.equal(app.validateBasePriceRange('250').valid, true);
    assert.equal(app.validateBasePriceRange('R249').valid, false);
    assert.equal(app.validateBasePriceRange('R200 - R450').valid, false);
    assert.match(app.validateBasePriceRange('R200 - R450').message, /R250/);

    // Tech field validation
    const badTech = {
      fullName: 'N',
      instagramHandle: '@',
      city: 'DBN',
      email: 'bad-email',
      phone: '12345',
      venueType: 'house_call',
      basePriceRangeZar: 'R180 - R300',
      venueName: 'Home Visit Nails',
      venueAddress: '12 Main Rd residential',
      specialty: 'X',
      popiaConsent: false,
    };
    assert.ok(app.validateTechField('fullName', badTech));
    assert.ok(app.validateTechField('instagramHandle', badTech));
    assert.ok(app.validateTechField('city', badTech));
    assert.ok(app.validateTechField('email', badTech));
    assert.ok(app.validateTechField('phone', badTech));
    assert.ok(app.validateTechField('venueType', badTech));
    assert.match(app.validateTechField('basePriceRangeZar', badTech), /R250/);
    assert.match(app.validateTechField('venueName', badTech), /Strict Venue-Only Policy/);
    assert.match(app.validateTechField('venueAddress', badTech), /Strict Venue-Only Policy/);
    assert.ok(app.validateTechField('specialty', badTech));
    assert.ok(app.validateTechField('popiaConsent', badTech));

    const goodTech = {
      fullName: 'Nadia Jacobs',
      instagramHandle: '@nadia_biab_cpt',
      city: 'CPT',
      email: 'nadia@example.co.za',
      phone: '082 123 4567',
      venueType: 'verified_studio',
      basePriceRangeZar: 'R380 - R650',
      venueName: 'Atelier Rose Studio',
      venueAddress: '118 Regent Road, Sea Point, Cape Town',
      specialty: 'Structured BIAB, Micro French',
      popiaConsent: true,
    };
    for (const key of Object.keys(goodTech)) {
      assert.equal(app.validateTechField(key, goodTech), '', `Expected valid tech field ${key}`);
    }

    // Salon validation
    assert.ok(app.validateSalonField('availableChairs', { availableChairs: 0 }));
    assert.ok(app.validateSalonField('availableChairs', { availableChairs: 51 }));
    assert.ok(app.validateSalonField('suggestedChairFeeZar', { suggestedChairFeeZar: -10 }));
    assert.ok(app.validateSalonField('suggestedChairFeeZar', { suggestedChairFeeZar: 550 }));
    assert.equal(app.validateSalonField('suggestedChairFeeZar', { suggestedChairFeeZar: 35 }), '');
    assert.match(
      app.validateSalonField('salonName', { salonName: 'Private Home Nail Lounge' }),
      /Strict Venue-Only Policy/
    );
    assert.match(
      app.validateSalonField('streetAddress', { streetAddress: '12 Oak Ave, Residential' }),
      /Strict Venue-Only Policy/
    );

    // Waitlist validation
    assert.ok(app.validateWaitlistField('email', { email: 'not-an-email' }));
    assert.ok(app.validateWaitlistField('popiaConsent', { popiaConsent: false }));
    assert.equal(app.validateWaitlistField('email', { email: 'zara@example.co.za' }), '');
  } finally {
    cleanup();
  }
});

test('Forms surface inline errors on invalid submit, disable submit with aria-busy during flight, and restore in finally', async () => {
  let resolveFetch;
  let rejectNext = false;
  let fetchCalls = 0;
  let lastFetchPayload = null;

  const { app, harness, cleanup } = loadAppWithMocks({
    fetchImpl: (_url, opts) => {
      fetchCalls++;
      lastFetchPayload = opts && opts.body ? JSON.parse(opts.body) : null;
      return new Promise((resolve, reject) => {
        resolveFetch = () => {
          if (rejectNext) {
            reject(new Error('Network offline'));
          } else {
            resolve({ ok: true, json: async () => ({ ok: true }) });
          }
        };
      });
    },
  });

  try {
    const techForm = harness.registerForm(
      'tech-application-form',
      'tech-form-status',
      [
        { id: 'tech-full-name', name: 'fullName', value: 'Nadia Jacobs', errorId: 'tech-full-name-error' },
        { id: 'tech-ig', name: 'instagramHandle', value: '@nadia_biab_cpt', errorId: 'tech-ig-error' },
        { id: 'tech-city', tag: 'select', name: 'city', value: 'CPT', defaultValue: 'CPT', errorId: 'tech-city-error' },
        { id: 'tech-email', name: 'email', type: 'email', value: 'nadia@example.co.za', errorId: 'tech-email-error' },
        { id: 'tech-phone', name: 'phone', type: 'tel', value: '082 123 4567', errorId: 'tech-phone-error' },
        { id: 'tech-venue-type', tag: 'select', name: 'venueType', value: 'verified_studio', defaultValue: 'verified_studio', errorId: 'tech-venue-type-error' },
        { id: 'tech-price-range', name: 'basePriceRangeZar', value: 'R190 - R300', errorId: 'tech-price-range-error', describedBy: 'tech-price-hint' },
        { id: 'tech-venue-name', name: 'venueName', value: 'Atelier Rose Studio', errorId: 'tech-venue-name-error' },
        { id: 'tech-venue-address', name: 'venueAddress', value: '118 Regent Road, Sea Point', errorId: 'tech-venue-address-error' },
        { id: 'tech-specialty', name: 'specialty', value: 'Structured BIAB', errorId: 'tech-specialty-error' },
        { id: 'tech-popia', name: 'popiaConsent', type: 'checkbox', checked: true, errorId: 'tech-popia-error' },
      ],
      'Submit Founding Tech Application'
    );

    app.initTechForm();

    // 1. Invalid R190 base price blocks submission, sets inline error, preserves hint aria-describedby, and focuses field
    await techForm.form.dispatchEvent({ type: 'submit', preventDefault() {} });
    assert.equal(fetchCalls, 0);
    const priceInput = harness.byId.get('tech-price-range');
    const priceErr = harness.byId.get('tech-price-range-error');
    assert.equal(priceInput.getAttribute('aria-invalid'), 'true');
    assert.equal(priceInput.getAttribute('aria-describedby'), 'tech-price-hint tech-price-range-error');
    assert.equal(priceErr.hidden, false);
    assert.match(priceErr.textContent, /R250/);
    assert.equal(harness.documentObj.activeElement, priceInput);
    assert.equal(techForm.btn.disabled, false);

    // 2. Fix price to valid R380 - R650 and submit: verify in-flight disabled/aria-busy/loading state and double-submit guard
    priceInput.value = 'R380 - R650';
    const submitPromise = techForm.form.dispatchEvent({ type: 'submit', preventDefault() {} });
    const duplicateSubmitPromise = techForm.form.dispatchEvent({ type: 'submit', preventDefault() {} });
    assert.equal(fetchCalls, 1);
    assert.equal(techForm.btn.disabled, true);
    assert.equal(techForm.btn.getAttribute('aria-busy'), 'true');
    assert.equal(techForm.btn.textContent, 'Submitting...');

    resolveFetch();
    await submitPromise;
    await duplicateSubmitPromise;
    assert.equal(fetchCalls, 1);

    // 3. Restored cleanly after success
    assert.equal(techForm.btn.disabled, false);
    assert.equal(techForm.btn.getAttribute('aria-busy'), null);
    assert.equal(techForm.btn.textContent, 'Submit Founding Tech Application');
    assert.match(techForm.status.className, /success/);
    assert.equal(priceInput.getAttribute('aria-invalid'), 'false');
    assert.equal(priceInput.getAttribute('aria-describedby'), 'tech-price-hint');

    // 4. Re-fill waitlist form and verify finally restores button even on server failure
    const waitlistForm = harness.registerForm(
      'waitlist-form',
      'waitlist-form-status',
      [
        { id: 'waitlist-name', name: 'firstName', value: 'Zara', errorId: 'waitlist-name-error' },
        { id: 'waitlist-city', tag: 'select', name: 'city', value: 'JHB', defaultValue: 'CPT', errorId: 'waitlist-city-error' },
        { id: 'waitlist-email', name: 'email', type: 'email', value: 'zara@example.co.za', errorId: 'waitlist-email-error' },
        { id: 'waitlist-look', name: 'preferredLook', value: 'BIAB & Micro French' },
        { id: 'waitlist-popia', name: 'popiaConsent', type: 'checkbox', checked: true, errorId: 'waitlist-popia-error' },
      ],
      'Claim R50 Waitlist Voucher'
    );
    app.initWaitlistForm();

    rejectNext = true;
    const failPromise = waitlistForm.form.dispatchEvent({ type: 'submit', preventDefault() {} });
    assert.equal(waitlistForm.btn.disabled, true);
    assert.equal(waitlistForm.btn.getAttribute('aria-busy'), 'true');
    resolveFetch();
    await failPromise;
    assert.equal(waitlistForm.btn.disabled, false);
    assert.equal(waitlistForm.btn.getAttribute('aria-busy'), null);
    assert.equal(waitlistForm.btn.textContent, 'Claim R50 Waitlist Voucher');
    assert.match(waitlistForm.status.className, /error/);
    assert.match(waitlistForm.status.textContent, /Network offline/);

    // 5. XSS payloads in form inputs are sanitised before payload transmission and status rendering
    rejectNext = false;
    harness.byId.get('waitlist-name').value = '<script>alert(1)</script>Zara';
    harness.byId.get('waitlist-look').value = '<img src=x onerror=alert(1)>BIAB & Micro French';
    harness.byId.get('waitlist-popia').checked = true;
    const xssPromise = waitlistForm.form.dispatchEvent({ type: 'submit', preventDefault() {} });
    resolveFetch();
    await xssPromise;
    assert.equal(lastFetchPayload.firstName, 'Zara');
    assert.equal(lastFetchPayload.preferredLook, 'BIAB & Micro French');
    assert.equal(/<|>|onerror|script/i.test(waitlistForm.status.textContent), false);
  } finally {
    cleanup();
  }
});

test('Mobile navigation manages aria-expanded, Escape-to-close, and focus restoration', async () => {
  const { app, harness, cleanup } = loadAppWithMocks();
  try {
    app.initMobileNav();
    assert.equal(harness.header.classList.contains('nav-ready'), true);
    assert.equal(harness.toggleBtn.getAttribute('aria-expanded'), 'false');

    await harness.toggleBtn.dispatchEvent({ type: 'click' });
    assert.equal(harness.header.classList.contains('nav-open'), true);
    assert.equal(harness.toggleBtn.getAttribute('aria-expanded'), 'true');
    assert.equal(harness.documentObj.activeElement, harness.navLink);

    await harness.documentObj.dispatchEvent({ type: 'keydown', key: 'Escape' });
    assert.equal(harness.header.classList.contains('nav-open'), false);
    assert.equal(harness.toggleBtn.getAttribute('aria-expanded'), 'false');
    assert.equal(harness.documentObj.activeElement, harness.toggleBtn);

    // Opening then clicking a link closes the mobile nav cleanly
    await harness.toggleBtn.dispatchEvent({ type: 'click' });
    assert.equal(harness.header.classList.contains('nav-open'), true);
    await harness.navList.dispatchEvent({ type: 'click', target: harness.navLink });
    assert.equal(harness.header.classList.contains('nav-open'), false);
    assert.equal(harness.toggleBtn.getAttribute('aria-expanded'), 'false');
  } finally {
    cleanup();
  }
});
