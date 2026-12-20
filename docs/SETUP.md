# Alongside Setup Guide

## Run Immediately (Demo Mode — Zero Setup)
```powershell
cd alongside
flutter pub get
flutter test
flutter run
```
When `google-services.json` is not present, Alongside automatically boots `LocalDemoRideRepository` with a 4-rider Nandi Hills ride, 6 demo intercoms, simulated SOS/SMS, and sample expenses.

## Enable Live Firebase Sync (Optional)
1. Install & log in to Firebase CLI:
   ```powershell
   npx -y firebase-tools@latest login
   ```
2. Create a Firebase project on the free Spark tier and enable **Anonymous Authentication** (and Phone Auth if using Women-Only verification).
3. Run FlutterFire inside `alongside/`:
   ```powershell
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
4. Deploy `firestore.rules`:
   ```powershell
   npx -y firebase-tools@latest deploy --only firestore:rules
   ```
