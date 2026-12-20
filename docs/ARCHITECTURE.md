# Alongside Architecture

Alongside follows a layered MVVM + Repository/Service architecture so every external dependency can be swapped or run offline in Demo Mode.

## Layers
- **`lib/domain/models/`**: Immutable domain entities (`Rider`, `RideGroup`, `RidePin`, `Expense`, `HeadsetDevice`, `EmergencyCard`).
- **`lib/domain/use_cases/`**: Pure business logic (`DebtSimplifier`, `CrashDetector`, `PackMonitor`) with zero platform dependencies, fully covered by unit tests.
- **`lib/data/repositories/`**: `RideRepository` (`FirebaseRideRepository` + `LocalDemoRideRepository`), `EmergencyCardRepository`.
- **`lib/data/services/`**:
  - `BluetoothAudioService`: Android `MethodChannel` (`app.alongside.mobile/audio`) for paired/connected HFP/BLE/A2DP intercoms and SCO routing.
  - `SosService`: `AndroidSosService` (native `SmsManager` fallback + `112` dialer via `url_launcher`) + `DemoSosService`.
  - `BackgroundRideService`: Android Foreground Service (`RideForegroundService.kt`) + battery optimization exemption.
  - `DeepLinkService`: `app_links` + `share_plus` room invite links (no Firebase Dynamic Links).
  - `NetworkResilienceService`: Adaptive bitrate / Low-BW / experimental UDP mesh.
- **`lib/ui/features/`**: Feature-grouped Views & `ChangeNotifier` ViewModels (`intercom`, `tracking`, `expenses`, `safety`).

## Real-Device Validation Checklist
The following features require physical Android hardware testing:
1. **Crash / Fall Detection**: Accelerometer + gyroscope impact spike + 20s stillness countdown (`sensors_plus`).
2. **SOS SMS Fallback**: Native `SmsManager` / `sms:` intent delivery in weak/no-data zones.
3. **Background GPS & Audio**: `RideForegroundService` running with screen locked and battery optimization exempted.
4. **Bluetooth Intercom Routing**: SCO/HFP routing to Cardo / Sena / FreedConn / BluArmor headsets.
5. **Silent SOS**: Hardware button/shake trigger without visible screen or loud alarm.
