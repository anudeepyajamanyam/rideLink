# Alongside

All-in-one Flutter app for motorcycle rider groups that bridges **cross-brand helmet intercoms** (Cardo, Sena, FreedConn, BluArmor, generic Bluetooth headsets) into a single **Group Voice Room**, with **Live Group GPS Tracking** and a **Splitwise-style Expense Splitter**.

## How Cross-Brand Intercom Bridging Works
Proprietary helmet intercoms cannot pair directly across brands. Alongside uses the **Phone-as-a-Bridge** pattern:
1. Each rider pairs their own Bluetooth helmet intercom to their own phone.
2. Alongside connects all phones in a ride group into a single WebRTC voice mesh (signaled via Cloud Firestore).
3. On Android, `MainActivity.kt` exposes a `MethodChannel` (`app.alongside.mobile/audio`) to detect connected HFP/BLE/A2DP headsets and route voice communication audio (`MODE_IN_COMMUNICATION` / SCO / BLE headset) directly to the rider's helmet intercom.

## Features
- **Group Intercom**: Create/join rides via 6-character code, scan & select paired Bluetooth headsets, Connect Group Voice, Open Mic toggle, and glove-friendly Hold-to-Talk (PTT).
- **Live Ride Map**: OpenStreetMap live tracking of all riders, speed & pack average, plus quick-drop pins (`Fuel`, `Chai Stop`, `Hazard`, `Regroup`, `SOS`).
- **Ride Splitwise**: Add shared expenses (Fuel, Food, Tolls, Stay, Repair), automatic minimum-transfer debt simplification, and one-tap **Settle**.
- **Automatic Demo Fallback**: If Firebase isn't configured yet, the app automatically boots with `LocalDemoRideRepository` so you can test every screen immediately.

## Project Structure
```text
lib/
├── data/
│   ├── repositories/ride_repository.dart   # Firebase + Local Demo repositories
│   └── services/                           # Bluetooth audio, GPS, WebRTC signaling
├── domain/
│   ├── models/                             # Rider, RideGroup, RidePin, Expense, HeadsetDevice
│   └── use_cases/debt_simplifier.dart      # Splitwise-style balance & transfer solver
└── ui/
    ├── core/theme.dart                     # High-contrast dark rider theme
    └── features/
        ├── intercom/                       # IntercomView & IntercomViewModel
        ├── tracking/                       # TrackingView & TrackingViewModel
        └── expenses/                       # ExpensesView & ExpensesViewModel
```

## Enabling Live Firebase Sync
1. Log in to Firebase CLI:
   ```powershell
   npx -y firebase-tools@latest login
   ```
2. Create or select a Firebase project and enable **Anonymous Authentication** and **Cloud Firestore**.
3. Configure FlutterFire (downloads `google-services.json` and `GoogleService-Info.plist`):
   ```powershell
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
4. Deploy the included security rules from `firestore.rules`:
   ```powershell
   npx -y firebase-tools@latest deploy --only firestore:rules
   ```

## Running the App
```powershell
cd alongside
flutter pub get
flutter test
flutter run
```
