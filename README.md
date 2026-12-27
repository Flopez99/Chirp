# Chirp web and Android

Use Flutter 3.29.3. Clone the [Flask backend](https://github.com/Flopez99/Chirp-Backend)
as a sibling named `chirp_backend_flask`. Follow its README for PostgreSQL,
environment setup, recovery and backups. From that directory run `.\start.ps1`
for the cached web app or `.\start.ps1 -Rebuild` to refresh it.

For development run `flutter pub get`, `flutter test`, then `flutter run -d chrome`
while Flask is running. Local web uses loopback port 5000. Other hosts and Android
default to Render. Override with `--dart-define=API_BASE_URL=https://your-api-host`.

Firebase project chirp-60b12 provides Hosting, anonymous authentication and
photo storage. Flask handles user accounts and PostgreSQL stores the catalogue
and sightings. Verify Storage permissions and uploads with a test account.
For a reviewed release run `flutter build web --release` then
`firebase deploy --only hosting --project chirp-60b12`. Check the hosted API first.

Before Android testing, review SDK licenses with `flutter doctor --android-licenses`,
run `flutter doctor -v`, choose a permanent application ID (currently
com.example.chirp), register it in Firebase and configure platform-specific
Firebase initialization. Restrict Maps credentials for Android. Use
`flutter devices` and `flutter run -d DEVICE_ID` against a working HTTPS API.
Release signing currently uses debug keys and needs configuring before distribution.
