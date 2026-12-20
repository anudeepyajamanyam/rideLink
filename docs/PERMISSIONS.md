# Android Permissions Audit

Every permission in `android/app/src/main/AndroidManifest.xml` is listed below with its runtime justification and privacy boundary.

| Permission | Used For | Justification & Privacy Note |
|---|---|---|
| `INTERNET` | WebRTC, Firebase, maps, weather, POI | Core networking for rides and maps. |
| `ACCESS_NETWORK_STATE` | `NetworkResilienceService` | Detects offline/weak signal to adjust voice bitrate or switch to local mesh pings. |
| `RECORD_AUDIO` | WebRTC voice & Silent SOS local clip | Required for intercom speech; Silent SOS recording requires explicit consent and stays local-only. |
| `MODIFY_AUDIO_SETTINGS` | Bluetooth SCO / speaker routing | Forces voice and TTS cues to helmet intercom or speakerphone fallback. |
| `BLUETOOTH`, `BLUETOOTH_ADMIN` (maxSdk 30) | Legacy BT headset detection | Scoped to Android 11 and below. |
| `BLUETOOTH_CONNECT` | Paired helmet intercom listing | Required on Android 12+ to detect and route audio to Cardo/Sena/EJEAS/generic headsets. |
| `BLUETOOTH_SCAN` (`neverForLocation`) | Nearby intercom scanning | Flagged `neverForLocation` so it cannot be used for location inference. |
| `ACCESS_FINE_LOCATION` | Live group GPS & SOS coordinates | Only active during a ride; never visible publicly. |
| `ACCESS_COARSE_LOCATION` | Fallback coarse GPS | Paired with fine location per Android guidelines. |
| `ACCESS_BACKGROUND_LOCATION` | Screen-off GPS tracking in pocket | Requested via two-step flow (`LocationPermissionFlow`) after plain-language explanation. |
| `FOREGROUND_SERVICE` | Active ride persistence | Keeps GPS, crash detection, and voice alive while screen is off. |
| `FOREGROUND_SERVICE_LOCATION` | Android 14+ typed FGS | Checked dynamically in `RideForegroundService.kt` before starting. |
| `FOREGROUND_SERVICE_MICROPHONE` | Android 14+ typed FGS | Checked dynamically in `RideForegroundService.kt` before starting. |
| `POST_NOTIFICATIONS` | Active ride & check-in alerts | Required on Android 13+ for foreground service and overdue check-in alerts. |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Prevent OEM killing during rides | Accompanied by plain-language OEM battery guide sheet (`OemBatteryGuideSheet`). |
| `SCHEDULE_EXACT_ALARM` | Safety check-in alarms | Fires `CheckInAlarmReceiver` even if the OS kills Alongside. |
| `SEND_SMS` | Optional sideload native SOS SMS | **Sideload flavor only** (`APP_FLAVOR=sideload`). Play Store (`prod`) builds never request SMS permission and use the `sms:` composer fallback. |

## Privacy Guarantees
- Personal medical card, trusted contacts, check-in state, and garage vault data are encrypted at rest via Android Keystore **AES-256-GCM** (`SecureKvStore`).
- Medical/emergency data is never written to shared Firestore ride documents.
- `android/app/google-services.json`, `.env`, and signing keys are gitignored.
