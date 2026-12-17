# Glossit Custom Domain Setup Checklist (`glossit.co.za`)

> **Firebase Project:** `abe-beauty-sa-6cc5a`
> **Hosting Targets (`firebase.json`):** `public-site` (marketing & waitlist landing site) and `web-dashboards` (Flutter Web app & Admin Command Centre)
> **Support Email:** `support@glossit.co.za`

---

## 1. Confirm Hosting Site Targets (`.firebaserc` & `firebase.json`)

- [ ] Verify the Hosting site IDs in Firebase Console (`https://console.firebase.google.com/project/abe-beauty-sa-6cc5a/hosting`):
  - `abe-beauty-sa-6cc5a` is currently mapped to target `web-dashboards` in `.firebaserc`.
  - Create or confirm the dedicated Hosting site for the marketing site (for example `glossit-public-site`) and map it to target `public-site`:
    ```powershell
    npx -y firebase-tools@latest hosting:sites:create glossit-public-site --project abe-beauty-sa-6cc5a
    npx -y firebase-tools@latest target:apply hosting public-site glossit-public-site --project abe-beauty-sa-6cc5a
    ```
- [ ] Deploy both targets once targets are bound:
  ```powershell
  npx -y firebase-tools@latest deploy --only hosting:public-site,hosting:web-dashboards --project abe-beauty-sa-6cc5a
  ```

---

## 2. Connect Custom Domains in Firebase Hosting

- [ ] **Primary Marketing Domain (`public-site` target):**
  - Open Firebase Console -> Hosting -> `public-site` -> **Add custom domain**.
  - Add `glossit.co.za` and `www.glossit.co.za` (configure `www.glossit.co.za` to redirect to `glossit.co.za`, or vice versa, consistently across canonical links).
- [ ] **Web App & Admin Domain (`web-dashboards` target, optional at launch):**
  - Open Firebase Console -> Hosting -> `web-dashboards` -> **Add custom domain**.
  - Add `app.glossit.co.za` if exposing the Flutter Web client/admin workspace on a branded subdomain instead of `https://abe-beauty-sa-6cc5a.web.app`.

---

## 3. DNS Records & Email Deliverability

Update DNS records at the `.co.za` domain registrar (temporarily set TTL to 300s during cutover):

- [ ] **Domain Ownership Verification (`TXT`):** Add the exact `google-site-verification=...` `TXT` record issued by the Firebase Hosting wizard.
- [ ] **Apex & Subdomain Routing (`A` / `CNAME`):**
  - Add the exact `A` records provided by Firebase Hosting for `glossit.co.za` (and `www` / `app` records as instructed by the wizard).
  - Remove any stale parking `A` or `AAAA` records so SSL validation does not fail.
- [ ] **Auth Email Deliverability (`SPF`, `DKIM`, `DMARC`):**
  - Add Firebase Auth's `SPF` include and `DKIM` `CNAME` records from `Authentication -> Templates -> SMTP / Customise sender domain` so verification, password reset, and email change messages from `support@glossit.co.za` do not land in spam.
  - Ensure a valid `DMARC` `TXT` record (`_dmarc.glossit.co.za`, starting with `v=DMARC1; p=none; rua=mailto:support@glossit.co.za` and tightening to `p=quarantine` after monitoring).

---

## 4. SSL Certificate Provisioning

- [ ] Wait for Firebase Hosting to mark `glossit.co.za` and `www.glossit.co.za` (plus `app.glossit.co.za` if added) as **Connected** (TLS certificate provisioned automatically, usually within 1 to 24 hours after DNS propagation).
- [ ] Confirm HTTPS enforcement and HSTS headers (`Strict-Transport-Security: max-age=63072000; includeSubDomains; preload`) on `https://glossit.co.za`:
  ```powershell
  curl.exe -I https://glossit.co.za
  ```

---

## 5. Firebase Auth Authorised Domains

Open `https://console.firebase.google.com/project/abe-beauty-sa-6cc5a/authentication/settings` -> **Authorised domains** and verify all of the following are present (required for Google SSO, Sign in with Apple, and email action links):

- [ ] `glossit.co.za`
- [ ] `www.glossit.co.za`
- [ ] `app.glossit.co.za` *(if connected to `web-dashboards`)*
- [ ] `abe-beauty-sa-6cc5a.web.app`
- [ ] `abe-beauty-sa-6cc5a.firebaseapp.com`
- [ ] `localhost` *(local testing & Firebase Emulator Suite)*

---

## 6. CSP & Peach Payments Return URL Checks

- [ ] **Content-Security-Policy (`firebase.json` & `abe_app/web/index.html`):**
  - Confirm `public-site` CSP in `firebase.json` permits `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net` in `connect-src` and `https://firebasestorage.googleapis.com` in `img-src`.
  - Confirm `abe_app/web/index.html` CSP permits `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net` and `https://*.peachpayments.com` in `connect-src` (plus `https://*.googleapis.com` and `https://www.gstatic.com` for Firebase Auth / App Check).
  - If Google Sign-In popup/redirect is used on Web (`app.glossit.co.za` or `abe-beauty-sa-6cc5a.web.app`), verify `Cross-Origin-Opener-Policy` is not set to `same-origin` in a way that blocks `signInWithPopup`, and verify `https://accounts.google.com` / `https://apis.google.com` are permitted if CSP `script-src` / `frame-src` are tightened.
- [ ] **Peach Payments (Growth Plan) Allowed Return & Webhook URLs:**
  - Whitelist `https://glossit.co.za` and `https://abe-beauty-sa-6cc5a.web.app` (plus `https://app.glossit.co.za` if used) as allowed shopper return origins in the Peach Payments merchant portal.
  - Keep `peachWebhook` pointed strictly at `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/peachWebhook`.
- [ ] **Smoke Test After Cutover:**
  - Open `https://glossit.co.za` on mobile and desktop browsers, test a waitlist/application submission, verify Auth email links open over HTTPS, and confirm Google Sign-In popup/redirect works on the live domain.
