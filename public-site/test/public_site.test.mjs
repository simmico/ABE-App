import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const publicDir = path.resolve(import.meta.dirname, '..');

function readPublicFile(relPath) {
  return fs.readFileSync(path.join(publicDir, relPath), 'utf8');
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

  const robotsTxt = readPublicFile('robots.txt');
  const sitemapXml = readPublicFile('sitemap.xml');
  assert.equal(/abe\.co\.za/i.test(robotsTxt), false, 'Legacy abe.co.za domain must be scrubbed from public-site/robots.txt');
  assert.equal(/admin-seeder\.html/i.test(robotsTxt), false, 'Deleted admin-seeder.html reference must be removed from public-site/robots.txt');
  assert.equal(/abe\.co\.za/i.test(sitemapXml), false, 'Legacy abe.co.za domain must be scrubbed from public-site/sitemap.xml');
});
