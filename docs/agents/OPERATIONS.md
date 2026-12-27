# Flutter operations

## From a checkout

Use the Flutter repository root. Local verification used Flutter 3.29.3 and Chrome. The baseline CI file pins 3.32.8, so check both before diagnosing SDK differences. The release uses the sibling Flask checkout for local API work. See the [backend runbook](../../../chirp_backend_flask/docs/agents/OPERATIONS.md) when available.

~~~powershell
flutter doctor -v
flutter pub get
flutter test
flutter analyze
flutter run -d chrome
~~~

The web implementation of ApiConfig uses the host of the page. localhost and 127.0.0.1 select http://127.0.0.1:5000. The native implementation defaults to Render. Both accept an API_BASE_URL build define. Example for a deliberate remote read:

~~~powershell
flutter run -d chrome --dart-define=API_BASE_URL=https://chirp-backend-6dhr.onrender.com
~~~

Local Flutter still initializes the configured Firebase project. Changing the API base does not isolate Storage or Auth. Use mocks or separate test services for writes. Do not store server secrets in Flutter build defines. Check anonymous sign-in, upload permissions and account session independently.

## Release

1. Confirm current branch, clean diff, intended API and Firebase target. Check that the matching backend contract is live. GET / alone is insufficient. Try a small catalogue search and verify anonymous sighting requests fail.
2. Run the tests and analyzer. Build with `flutter build web --release` without a local API override. If removed packages appear in generated web registrants, refresh dependencies and regenerate the Flutter build cache. Never hand-edit registrants.
3. For an authorized production release use `firebase deploy --only hosting --project chirp-60b12` in this directory. The public directory is build/web. This command does not publish database changes or Storage rules.
4. Compare deployed main.dart.js against the build if a stale release is suspected. Test a fresh browser session, a nonempty search, returning to login and the intended account's sightings. Use a dedicated test account for mutations. Distinguish a blank feed after 401 from a genuine empty list.
5. Android requires platform-specific Firebase configuration, correct application ID, Maps credentials, SDK licenses and signing review. Inspect android/app/build.gradle.kts and the manifest. A phone's localhost is the phone. Prefer a working HTTPS API. No device deployment was validated for this checkpoint.

## Quick debugging

| Symptom | First checks |
|---|---|
| Blank app before login | Browser console, compiled asset availability, Firebase init and main.dart. |
| Only cached birds | Host selection, /birds response, timeout, cursor and Hive initialization. |
| Wrong search results after fast typing | Search generation guard, debounce and remote/local fallback. |
| Sighting list empty after waiting | Bearer session expiry, response status and screen catch blocks. |
| Photo unavailable after successful login | Anonymous Firebase identity, Storage object existence and link permissions. |
| Pin missing | Both coordinates required, device/browser permission and Maps configuration. |
| ID works but save fails | ID, file upload and authenticated database write are separate operations. Check each status without logging tokens or URLs. |
