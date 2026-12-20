# Real-Device Reliability Test Checklist

Run these 6 tests on physical Android phones before any public release. Record pass/fail and measured numbers.

## 1. Two phones on different mobile networks — 10-minute voice test
- **Setup:** Phone A on Jio/Airtel 4G/5G (Wi-Fi OFF), Phone B on a different carrier (Wi-Fi OFF). Pair Bluetooth helmet intercoms. Firebase + coturn + `token-worker` deployed.
- **Steps:** Both join the same ride room, enable open mic or PTT, and talk continuously/intermittently for 10 minutes.
- **Expected:** Two-way audio with < 1s delay, no drops; Debug Diagnostics shows `TURN Relay` or `Direct P2P / STUN` and live byte counter increasing.

## 2. Screen off & phone in pocket — 30-minute ride test
- **Setup:** Grant foreground + background location ("Allow all the time") and follow `OemBatteryGuideSheet`.
- **Steps:** Start a ride, verify ongoing notification, lock the screen, place phone in jacket pocket for 30 minutes while riding.
- **Expected:** GPS continues updating every 5–9s while moving (visible on partner phone), foreground service stays `ACTIVE`, voice stays connected.

## 3. App swiped away with active check-in timer
- **Setup:** Set a check-in timer for 2 minutes in the future.
- **Steps:** Swipe-kill Alongside from Android Recents. Wait 2 minutes with screen locked.
- **Expected:** `CheckInAlarmReceiver` fires a high-priority overdue notification even after process death. Reopening Alongside restores the persisted check-in state.

## 4. Crash simulation (debug trigger)
- **Setup:** Open `RideDiagnosticsScreen` (debug builds only).
- **Steps:** Tap **Simulate Crash Trigger**. Test (a) tapping `"I'm OK"` before 20s expires (must cancel cleanly, zero SOS sent), then (b) letting 20s expire (must trigger pack alert + SMS/composer + 112 prompt).
- **Expected:** Zero false alerts on cancel; full alert dispatch on timeout.

## 5. Airplane mode for 60 seconds → reconnect
- **Setup:** Active voice call between two phones.
- **Steps:** Turn ON airplane mode on Phone A for 60 seconds, then turn it OFF.
- **Expected:** Exponential backoff retries, refreshes ephemeral TURN credentials from `TOKEN_WORKER_URL/turn`, rejoins room automatically, and plays spoken `"reconnected"` cue.

## 6. Battery usage per hour (mid-range Android)
- **Setup:** Charge phone to 80–100%, note exact %, close other heavy apps.
- **Steps:** Ride for 60 minutes with active GPS + WebRTC voice + Bluetooth headset + screen off.
- **Expected:** Record `____ % / hour` (target: ≤ 12–15% / hour on a mid-range 5000 mAh device).
