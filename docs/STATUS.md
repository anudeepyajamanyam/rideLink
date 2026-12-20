# RideLink Release Status & Device Test Checklist

Updated after completing **Phases 0–8**.

## Feature Status Table

| Feature | Status | Evidence | Notes |
|---|---|---|---|
| AppConfig flavors (`demo` / `prod` / `sideload`) & zero hardcoded URLs | **DONE** | `lib/core/config/app_config.dart`, `.env.example`, `test/app_config_test.dart` | Real services default in `prod`/`sideload`; demo only when `APP_FLAVOR=demo`. |
| Missing `google-services.json` graceful banner | **DONE** | `lib/main.dart`, `docs/MANUAL_SETUP.md` | Shows clear offline banner in non-demo builds when Firebase is unconfigured. |
| Two-step background location & Android 14+ FGS type guard | **DONE** | `lib/ui/features/onboarding/location_permission_flow.dart`, `RideForegroundService.kt` | Guards `location`/`microphone` FGS types dynamically against granted permissions. |
| Encrypted Emergency Card & trusted contacts | **DONE** | `lib/core/security/secure_kv_store.dart`, `lib/data/services/emergency_card_repository.dart` | AES-256-GCM via Android Keystore with one-time migration from legacy prefs. |
| Flavor-gated SOS SMS (`sideload` native vs `prod` composer) | **DONE** | `lib/data/services/sos_service.dart`, `test/phase1_real_defaults_test.dart` | Play Store `prod` flavor never calls `SmsManager` or requests SMS permission. |
| Silent SOS local audio recording (consent-gated) | **DONE** | `lib/data/services/silent_sos_audio_service.dart`, `MainActivity.kt` | Saved locally in `filesDir/silent_sos/`; never auto-uploaded. |
| Real defaults in `TrackingViewModel` | **DONE** | `lib/ui/features/tracking/view_models/tracking_view_model.dart` | Uses `AndroidSosService`, `EncryptedEmergencyCardRepository`, `OpenRouteServiceRouting`, `OpenMeteoWeatherService`. |
| WebRTC TURN support + coturn Docker Compose | **DONE** | `lib/data/services/webrtc_intercom_service.dart`, `backend/coturn/` | Requires user VPS deployment + `.env` credentials. |
| Real VAD (threshold + hangover), bitrate caps & auto-rejoin | **DONE** | `lib/data/services/webrtc_intercom_service.dart`, `test/phase2_voice_test.dart` | Uses `getStats()` for audio levels & byte counters; exponential backoff rejoin. |
| LiveKit SFU token worker | **PARTIAL** | `backend/token-worker/`, `lib/data/services/voice_transport.dart` | Worker & token client ready; add `livekit_client` package once LiveKit server is provisioned. |
| Live GPS off Firestore (`LocationTransport`: RTDB & WebSocket) | **DONE** | `lib/data/services/location_transport.dart`, `backend/rules/database.rules.json` | Adaptive throttling preserved; retry/backoff + surfaced errors added. |
| Multi-room coordinator (3-room cap, mute-on-switch, standby badges) | **DONE** | `lib/data/services/multi_room_coordinator.dart`, `test/phase3_location_multiroom_test.dart` | Real byte tracking and leader-only priority talk enforced; UI integration with live rooms still needs backend testing. |
| Check-in persistence & Android AlarmManager exact alarm | **DONE** | `lib/data/services/check_in_service.dart`, `CheckInAlarmReceiver.kt`, `test/phase4_safety_reliability_test.dart` | Survives process death on Android. |
| Crash detection sample IMU tests & OEM battery guide | **DONE** | `lib/domain/use_cases/crash_detector.dart`, `lib/ui/features/safety/oem_battery_guide_sheet.dart` | Verified on impact, pothole, drop, and still-phone traces; needs real-world tuning. |
| Roles policy, admin handover, fuel/rest reminders, ride summary | **DONE** | `lib/domain/use_cases/ride_role_policy.dart`, `ride_reminder_engine.dart`, `ride_summary.dart` | Covered by `test/phase5_roles_management_test.dart`. |
| Encrypted Garage vault, fuel/mileage log & expiry checker | **DONE** | `lib/data/services/garage_repository.dart`, `test/phase6_garage_test.dart` | AES-256-GCM storage; starts empty in prod. File/photo picker UI not yet wired. |
| Offline PMTiles scripts & Cloudflare trip-share Worker | **DONE** | `backend/maps/`, `backend/trip-share/` | Ready to build & deploy with your Cloudflare account. |
| Scheduled rides backend sync & photo picker for garage docs | **PARTIAL** | `lib/data/services/garage_repository.dart` | Ready for Firestore collection hookup & `image_picker` / SAF document picker. |

## Manual Real-Device Test Checklist
1. **2-phone voice test (cellular, Wi-Fi OFF):** Pair Bluetooth intercoms on both phones, join the same room with Firebase + coturn configured, verify two-way audio, Low-BW mode bitrate cap, and auto-rejoin after toggling airplane mode.
2. **Background GPS test:** Start a ride, lock screen inside pocket for 15+ minutes, verify ongoing notification, no OEM kill, and continuous position updates.
3. **Crash simulation test:** Trigger simulated high-G impact + 3s stillness, confirm 20s countdown, test `"I'm OK"` cancel path, and verify SMS composer / SOS alert.
4. **Check-in after app kill:** Start a 2-minute check-in, swipe-kill RideLink from Recents, wait for alarm, verify `CheckInAlarmReceiver` notification fires.
5. **Offline map download test:** Deploy Karnataka PMTiles to Cloudflare R2, set `OFFLINE_MAPS_URL`, download region, turn on airplane mode, and verify map tiles load.
