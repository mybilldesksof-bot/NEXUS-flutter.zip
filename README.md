# NAXUS Flutter app (source)

Screens: auth (email, Google, forgot password, verification), responsive shell (bottom nav on phones, side rail on wide screens), friends + public feed, post card (reactions, comments, replies, edit, delete, share, hide, report, block), compose (multi-photo), friends, search, notifications (realtime), profile (cover + overlapping avatar, edit), blocked users, account (password, email, export, deactivate, delete), dark/light theme.

**Not compiled or run yet.** This code was written without a Flutter SDK, so expect to fix a few small compile errors on first `flutter run`. Needs Flutter 3.35 or newer (uses `RadioGroup`).

## Setup
1. Deploy the NAXUS backend first (rules, indexes, Cloud Functions). See the backend package's SETUP.md.
2. Create the platform folders around this code:
   ```bash
   flutter create --org com.yourcompany --project-name naxus .
   ```
   (run inside this folder; it keeps `lib/` and `pubspec.yaml`, and adds `android/`, `ios/`, `web/`)
3. `dart pub global activate flutterfire_cli && flutterfire configure` (overwrites `lib/firebase_options.dart`, adds `google-services.json`).
4. `flutter pub get` (if versions conflict: `flutter pub upgrade --major-versions`).
5. Edit `lib/core/config.dart`: set your hosting domain for the Privacy / Terms / Delete Account links.
6. Android: set `minSdkVersion` to 23 or higher in `android/app/build.gradle`; add `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>` to `AndroidManifest.xml`; add your debug and release SHA-1/SHA-256 to Firebase (needed for Google Sign-In). Crashlytics needs its Gradle plugin (FlutterFire docs).
7. Run: `flutter run`. Release: `flutter build apk --release` and `flutter build appbundle --release` (create and back up your upload keystore first).

## Notes
- App Check is activated on mobile (Play Integrity). Enforce it in the Firebase console only after testing.
- Web: Google sign-in uses a popup; App Check on web needs a reCAPTCHA v3 key (not wired in).
- Push notifications: token is saved to `users/{uid}.fcmTokens`; the `sendPush` Cloud Function delivers them. Foreground display and tap handling are not implemented.
- Chat (`messages`) has rules and database support but no screen yet.
- Mutual friends and post search are not implemented (see backend notes).

## Build without installing anything (GitHub Actions)
`.github/workflows/build.yml` builds the APK, AAB and web app in GitHub's cloud.
1. Create a GitHub repo, push this folder to the `main` branch.
2. Add repo secrets `FIREBASE_OPTIONS_DART_B64` and `GOOGLE_SERVICES_JSON_B64` (base64 of the files from `flutterfire configure`).
3. Actions tab > "Build NAXUS" > Run workflow > download `naxus-builds`. If `flutter analyze` or the build fails, paste the log to Claude and it will fix the code.
Note: the CI AAB/APK is signed with the Flutter debug key. For Google Play you must sign with your own upload keystore (https://docs.flutter.dev/deployment/android#sign-the-app).
