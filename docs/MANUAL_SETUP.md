# Manual Setup Required

This file lists every account, API key, server deployment, or credential that **only you** can create before a production release.

## 1. Firebase Project (`android/app/google-services.json`)

Alongside runs in local/offline mode without Firebase, and shows a clear in-app notice in `prod`/`sideload` builds when Firebase is missing.

1. Go to https://console.firebase.google.com/ and create a project (Spark free plan is sufficient to start).
2. Enable **Authentication** → **Email/Password** and **Anonymous** (for guest rides).
3. Enable **Cloud Firestore** (for rides, members, pins, expenses, scheduled rides).
4. Enable **Realtime Database** (optional; recommended simplest live-location transport).
   - Copy the RTDB URL into `FIREBASE_RTDB_URL` in `.env`.
5. Register an Android app with package name `app.alongside.mobile`.
6. Download `google-services.json` and place it at:
   `android/app/google-services.json` (gitignored — do not commit).
7. Deploy the security rules from `/backend/rules/` (Firestore and RTDB).

## 2. Environment Variables (`.env`)

Copy `.env.example` to `.env` (gitignored) and run with:

```bash
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```

Flavors via `APP_FLAVOR`:
- `demo` — enables mock/demo implementations (zero setup).
- `prod` — Play Store safe (real services, `sms:` composer fallback only).
- `sideload` — direct APK (real services, native `SmsManager` allowed).

## 3. OpenRouteService API Key (Optional)

1. Sign up free at https://openrouteservice.org/.
2. Create a standard API token and set `ORS_API_KEY` in `.env`.
3. If omitted or offline, routing falls back cleanly to local route waypoints / imported GPX.

## 4. coturn TURN Server (Required for Reliable Cellular Voice)

See `/backend/coturn/README.md` for Docker Compose setup on a small VPS (e.g. Oracle Always Free or low-cost Indian VPS). Set `TURN_SERVER_URL`, `TURN_USERNAME`, and `TURN_CREDENTIAL` in `.env`.

## 5. LiveKit SFU + Token Worker (Optional for Groups > 4 Riders)

See `/backend/token-worker/README.md`. Create a free LiveKit Cloud project (or self-host), deploy the Cloudflare Worker, and set `LIVEKIT_URL` and `TOKEN_WORKER_URL` in `.env`.

## 6. Cloudflare Workers Trip Share & R2 Offline Maps

- Trip share live web page: see `/backend/trip-share/README.md`. Set `TRIP_SHARE_URL` in `.env`.
- Offline PMTiles regions: see `/backend/maps/README.md`. Set `OFFLINE_MAPS_URL` in `.env`.

## 7. Release Signing Keystore (Required for Play Store)

Never commit your keystore or passwords.

1. Generate a keystore locally:
   ```bash
   keytool -genkey -v -keystore alongside-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias alongside
   ```
2. Set these environment variables locally or in **GitHub Repository → Settings → Secrets and variables → Actions**:
   - `ALONGSIDE_KEYSTORE_PATH` (absolute path to `alongside-upload.jks`)
   - `ALONGSIDE_KEYSTORE_PASSWORD`
   - `ALONGSIDE_KEY_ALIAS` (`alongside`)
   - `ALONGSIDE_KEY_PASSWORD`
3. `android/app/build.gradle.kts` automatically picks up these env vars for signed release builds.

## 8. Worker Secrets (Never Put in `.env` or APK)

In `backend/token-worker/`:
```bash
npx wrangler kv:namespace create RATE_LIMITS
npx wrangler secret put TURN_AUTH_SECRET
npx wrangler secret put TURN_SERVER_URL
npx wrangler secret put LIVEKIT_API_KEY
npx wrangler secret put LIVEKIT_API_SECRET
npx wrangler deploy
```
Set `FIREBASE_PROJECT_ID` (and optional `ALLOWED_ORIGIN`) in `backend/token-worker/wrangler.toml`.
