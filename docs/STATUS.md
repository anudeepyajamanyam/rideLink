# Alongside Verification & Release Status

Updated after the **verification and hardening pass**.
Rule: An item is marked **DONE** only if proven by an automated unit/widget test in this repo. Anything requiring live servers, physical Bluetooth/cellular hardware, or real-device OEM testing is marked **PARTIAL**.

| Feature | Status | Evidence | Notes |
|---|---|---|---|
| AppConfig flavors (`demo` / `prod` / `sideload`), no `Demo*` in prod | **DONE** | `test/app_config_test.dart`, `test/prod_no_demo_test.dart` | Proven by automated tests; zero static TURN creds in client config. |
| Ephemeral ~1h TURN credentials (HMAC-SHA1 `use-auth-secret`) | **PARTIAL** | `backend/token-worker/src/index.js`, `lib/data/services/turn_credential_client.dart`, `test/phase2_voice_test.dart` | Client & Worker logic tested; requires VPS coturn + Cloudflare Worker deploy + 2-phone cellular test. |
| `.env` security review (no true secrets in APK) | **DONE** | `docs/ENV_SECURITY.md`, `.env.example` | Static TURN creds removed from APK; only public endpoints remain. |
| Trip-share Worker (random 128-bit token, minimal HTML) | **PARTIAL** | `backend/trip-share/src/index.js` | Shows only name, location, and last-updated time; needs Cloudflare KV deploy. |
| RTDB & Firestore security rules + emulator test script | **PARTIAL** | `backend/rules/database.rules.json`, `backend/rules/rules.test.js` | Strict membership & self-write rules written; run against Firebase Emulator before launch. |
| Encrypted Emergency Card & contacts (AES-256-GCM) | **DONE** | `test/phase1_real_defaults_test.dart`, `lib/data/services/emergency_card_repository.dart` | Logic & migration verified; real Keystore encryption needs device smoke test. |
| Flavor-gated SOS SMS (`sideload` native vs `prod` composer) | **DONE** | `test/phase1_real_defaults_test.dart`, `lib/data/services/sos_service.dart` | Play Store `prod` flavor never calls `SmsManager`. |
| Silent SOS local audio recording (consent-gated) | **PARTIAL** | `test/phase1_real_defaults_test.dart`, `MainActivity.kt` | Consent gate tested; `MediaRecorder` needs physical Android test. |
| Real VAD (threshold + hangover), backoff, large-group cap | **DONE** | `test/phase2_voice_test.dart`, `lib/data/services/voice_transport.dart` | P2P default up to 4 riders; >4 shows `"Large groups need LiveKit, coming soon"` when flag is off. |
| LocationTransport (RTDB/WS) & MultiRoomCoordinator | **DONE** | `test/phase3_location_multiroom_test.dart`, `test/phase4_realtime_test.dart` | 3-room cap, mute-on-switch, standby badges, leader-only priority talk, real byte counters. |
| Check-in persistence & AlarmManager exact alarm | **PARTIAL** | `test/phase4_safety_reliability_test.dart`, `CheckInAlarmReceiver.kt` | Persistence tested; swipe-kill alarm firing requires Test #3 in `docs/DEVICE_TEST_CHECKLIST.md`. |
| Crash detection IMU trace tests | **DONE** | `test/phase4_safety_reliability_test.dart` | Verified on impact+stillness, pothole, drop, and still-phone traces. Needs field calibration. |
| Roles, admin handover, reminders, ride summary | **DONE** | `test/phase5_roles_management_test.dart` | Pure domain logic fully tested. |
| Scheduled rides Firestore repository | **PARTIAL** | `lib/data/services/scheduled_rides_repository.dart` | Hardcoded Coorg ride removed from prod; requires Firebase `google-services.json` to run live. |
| Encrypted Garage vault, fuel/mileage log & expiry checker | **DONE** | `test/phase6_garage_test.dart`, `test/garage_doc_picker_test.dart` | Keystore AES-256-GCM encryption, `ACTION_OPEN_DOCUMENT` picker, secure delete, and round-trip encrypt/decrypt tested. |
| Worker Firebase ID token verification & rate limiting | **DONE** | `backend/token-worker/test.mjs`, `backend/token-worker/src/index.js`, `backend/trip-share/src/index.js` | All 5 Node tests pass (missing, expired, wrong audience, valid 1h cap + no secret leak, rate limit 429). |
| Pre-flight self-check screen | **DONE** | `lib/ui/features/debug/preflight_check_screen.dart` | Actionable buttons for Firebase, TURN, mic/location/bg/notifications, battery exemption, FGS status. |
| CI APK builds (`demo` / `prod` / `sideload` debug + `prod` release) | **PARTIAL** | `.github/workflows/ci.yml`, `android/app/build.gradle.kts`, `android/app/proguard-rules.pro` | Configured with env-based signing & R8 keep rules; awaits push to trigger GitHub Actions runner. |
