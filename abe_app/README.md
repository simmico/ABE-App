# Glossit (`abe_app`)

Flutter multi-platform application for **Glossit** (Android, iOS, and responsive Web Admin Portal), backed by Firebase (`abe-beauty-sa-6cc5a`, region `africa-south1`) and **Peach Payments (Growth Plan)**.

---

## Quick Verification Commands
```powershell
cd abe_app
flutter pub get
flutter analyze
flutter test
```

## Build Flavours & Environment Defines
1. Copy `abe_app/.env.example` to `.env.dev.json`, `.env.staging.json`, or `.env.prod.json` (all `.env.*` files stay git-ignored).
2. Set `PEACH_ENTITY_ID`, `RECAPTCHA_V3_SITE_KEY`, and `ALLOW_DEV_SWITCHER` (`"false"` in production builds). Never place `PEACH_ACCESS_TOKEN`, `PEACH_WEBHOOK_SECRET`, or `PEACH_PAYOUT_API_KEY` in client code.
3. Build with flavour defines:
   ```powershell
   flutter build apk --release --flavor prod --dart-define-from-file=.env.prod.json
   flutter build web --release --dart-define-from-file=.env.prod.json
   ```

## Firebase & iOS Setup Notes
- **Unified Firebase Project:** `abe-beauty-sa-6cc5a` (`africa-south1`).
- **Android:** `abe_app/android/app/google-services.json` is configured for `co.za.abe.abe_app`.
- **iOS:** Download `GoogleService-Info.plist` from Firebase Console into `abe_app/ios/Runner/GoogleService-Info.plist` (and populate the iOS `apiKey` / `appId` in `abe_app/lib/firebase_options.dart`) before building on macOS/Xcode.
- **Firebase CLI:** Always invoke via `npx -y firebase-tools@latest`.
