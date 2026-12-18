# Glossit iOS & Store Release Guide

Concise macOS, iOS, and Android Play Store release runbook for Firebase project `abe-beauty-sa-6cc5a` and canonical bundle/application ID `co.za.abe.abe_app`.

---

## 1. iOS Firebase Setup (`GoogleService-Info.plist` on macOS)

1. In Firebase Console (`abe-beauty-sa-6cc5a`), open **Project Settings -> Add app -> iOS**.
2. Register Apple bundle ID `co.za.abe.abe_app` (aligned across `abe_app/ios/Runner.xcodeproj/project.pbxproj` and `abe_app/lib/firebase_options.dart`) and download `GoogleService-Info.plist`.
3. Open `abe_app/ios/Runner.xcodeproj` in Xcode (Glossit uses Swift Package Manager via `FlutterGeneratedPluginSwiftPackage`; no `Podfile` is needed).
4. Drag `GoogleService-Info.plist` into the `Runner` group (`abe_app/ios/Runner/`), tick **Copy items if needed**, and ensure **Runner** is ticked under **Add to targets**.
5. Sync `DefaultFirebaseOptions.ios` (`apiKey` and `appId`) in `abe_app/lib/firebase_options.dart` using either:
   - `flutterfire configure --project=abe-beauty-sa-6cc5a --platforms=ios` (verify `iosBundleId` remains `'co.za.abe.abe_app'`), or
   - Copying `API_KEY` and `GOOGLE_APP_ID` directly from `GoogleService-Info.plist` into `DefaultFirebaseOptions.ios`.

---

## 2. Xcode Signing, Capabilities & Google Sign-In

1. In Xcode, select the **Runner** target -> **Signing & Capabilities**:
   - Select your Apple Developer Team and enable **Automatically manage signing**.
   - Confirm Bundle Identifier is `co.za.abe.abe_app` (`RunnerTests` is `co.za.abe.abe_app.RunnerTests`).
2. Click **+ Capability** and add:
   - **Push Notifications** (creates `Runner.entitlements` with `aps-environment`).
   - **Background Modes** -> tick **Remote notifications**.
   - **Sign in with Apple**.
3. **APNs Key for FCM:** In Apple Developer Portal (**Certificates, Identifiers & Profiles -> Keys**), create an **Apple Push Notifications service (APNs)** `.p8` key, then upload it (with Key ID and Team ID) in Firebase Console under **Project Settings -> Cloud Messaging -> Apple app configuration**.
4. **Google Sign-In URL Scheme:** Copy `REVERSED_CLIENT_ID` from `GoogleService-Info.plist` and add it to `abe_app/ios/Runner/Info.plist` under `CFBundleURLTypes`:

```xml
<key>CFBundleURLTypes</key>
<array>
	<dict>
		<key>CFBundleTypeRole</key>
		<string>Editor</string>
		<key>CFBundleURLSchemes</key>
		<array>
			<string>REPLACE_WITH_REVERSED_CLIENT_ID</string>
		</array>
	</dict>
</array>
```

> `abe_app/ios/Runner/Info.plist` already includes `NSCameraUsageDescription`, `NSFaceIDUsageDescription`, and `NSLocationWhenInUseUsageDescription`.

---

## 3. Xcode Crashlytics dSYM Run Script (Swift Package Manager) & Archive Export

`abe_app/ios/Runner.xcodeproj/project.pbxproj` already sets `DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym"` for `Release` and `Profile`.

1. In Xcode, open **Runner target -> Build Phases -> + -> New Run Script Phase**, name it `Upload Crashlytics dSYMs`, and drag it to the end (after `Thin Binary`).
2. Set Shell to `/bin/sh` and paste:

```sh
"${BUILD_DIR%/Build/*}/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run"
```

3. Add these exact **Input Files**:
   - `${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}`
   - `${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Resources/DWARF/${PRODUCT_NAME}`
   - `${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Info.plist`
   - `$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/GoogleService-Info.plist`
   - `$(TARGET_BUILD_DIR)/$(EXECUTABLE_PATH)`

4. **Archive & Export (`ExportOptions.plist`):** `abe_app/ios/ExportOptions.plist` already sets `method = app-store-connect`, `signingStyle = automatic`, `uploadSymbols = true`, and `teamID = $(APPLE_TEAM_ID)`. Set `APPLE_TEAM_ID` in your shell/CI or export via Xcode Organizer after:

```sh
cd abe_app
flutter build ipa --release --export-options-plist=ios/ExportOptions.plist \
  --dart-define=ABE_ENV=prod \
  --dart-define=PEACH_ENTITY_ID=<LIVE_ENTITY_ID> \
  --dart-define=RECAPTCHA_V3_SITE_KEY=<LIVE_SITE_KEY> \
  --dart-define=ALLOW_DEV_SWITCHER=false
```

---

## 4. Android Google Play, SHA Fingerprints & Crashlytics

### A. SHA-1 and SHA-256 Registration (`co.za.abe.abe_app`)
Google Sign-In and Firebase App Check (**Play Integrity**) require registering the active signing certificate fingerprints in Firebase Console (**Project Settings -> Your apps -> `co.za.abe.abe_app`**):

1. **Local Debug Keystore** (used by fallback local QA release APKs when `key.properties` is absent):
   ```powershell
   keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
   ```
2. **Release Upload Keystore** (for signed `.aab` uploads):
   ```powershell
   keytool -list -v -keystore "<PATH_TO_ABE_RELEASE_JKS>" -alias abe_release
   ```
3. **Google Play App Signing Key:** Once the first `.aab` is uploaded in Google Play Console (**Setup -> App integrity -> App signing**), copy the **App signing key certificate** SHA-1 and SHA-256 into Firebase Console as well.
4. Enable **Play Integrity** under Firebase Console (**App Check -> Apps -> `co.za.abe.abe_app`**).

### B. Release Signing (`abe_app/android/key.properties`)
`abe_app/android/app/build.gradle.kts` falls back to `debug` signing if `key.properties` and `ABE_KEYSTORE_PATH` are absent. Before building a Play Store `.aab`:
1. Copy `abe_app/android/key.properties.example` to `abe_app/android/key.properties` (git-ignored).
2. Populate `storePassword`, `keyPassword`, `keyAlias=abe_release`, and `storeFile=../../keystore/abe-release.jks` (or export `ABE_KEYSTORE_PATH`, `ABE_KEYSTORE_PASSWORD`, `ABE_KEY_ALIAS`, `ABE_KEY_PASSWORD`).

### C. QA APK vs Store `.aab` Build Commands
`--flavor prod` selects Android package `co.za.abe.abe_app` and app name `Glossit`; it does **not** set `ABE_ENV=prod`. Passing `--dart-define=ABE_ENV=prod` enforces live `PEACH_ENTITY_ID`, non-empty `RECAPTCHA_V3_SITE_KEY`, and `ALLOW_DEV_SWITCHER=false`.

- **Physical-Device QA APK** (safe before live Peach onboarding; enables release Crashlytics mapping upload and disables dev switcher):
  ```powershell
  cd abe_app; flutter build apk --release --flavor prod --dart-define=ALLOW_DEV_SWITCHER=false
  ```

- **Google Play Store `.aab`** (requires live Peach Entity ID and Web App Check key):
  ```powershell
  cd abe_app; flutter build appbundle --release --flavor prod --dart-define=ABE_ENV=prod --dart-define=PEACH_ENTITY_ID=<LIVE_ENTITY_ID> --dart-define=RECAPTCHA_V3_SITE_KEY=<LIVE_SITE_KEY> --dart-define=ALLOW_DEV_SWITCHER=false
  ```

> Never place server secrets (`PEACH_ACCESS_TOKEN`, `PEACH_WEBHOOK_SECRET`, `PEACH_PAYOUT_API_KEY`) in Flutter `--dart-define` flags or `.env*` files.
