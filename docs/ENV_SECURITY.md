# Environment Variable Security Review

Every `--dart-define` value in `.env` is **compiled into the Android APK** and can be extracted by anyone with `strings` or APK decompilers. Therefore **no true secrets** may live in `.env`.

| Variable | In APK? | True Secret? | Where It Belongs |
|---|---|---|---|
| `APP_FLAVOR` | Yes | No | Public build mode (`demo` / `prod` / `sideload`) |
| `FIREBASE_RTDB_URL` | Yes | No | Public endpoint; protected by `backend/rules/database.rules.json` |
| `LOCATION_WS_URL` | Yes | No | Public endpoint; protected by auth token on server |
| `TRIP_SHARE_URL` | Yes | No | Public Worker URL; tokens generated server-side |
| `TOKEN_WORKER_URL` | Yes | No | Public Worker URL; mints ephemeral TURN & LiveKit creds |
| `OFFLINE_MAPS_URL` | Yes | No | Public R2 bucket / CDN URL for PMTiles |
| `TURN_SERVER_URL` | Yes | No | Public `turn:host:3478` address only |
| `ENABLE_LIVEKIT` | Yes | No | Feature flag (`false` by default) |
| `LIVEKIT_URL` | Yes | No | Public `wss://` endpoint (when flag is enabled) |
| `ORS_API_KEY` | Optional | Low/Quota-only | Free-tier public-client key (rate-limited; proxy via Worker before high scale) |
| `OVERPASS_ENDPOINT` | Yes | No | Public/self-hosted URL |
| `WEATHER_ENDPOINT` | Yes | No | Public/self-hosted URL |
| `APP_DOMAIN` | Yes | No | Deep link host |

## Secrets Moved Strictly to Cloudflare Worker / Server
- `TURN_AUTH_SECRET` — **removed from client `.env` & APK**. Stored in `wrangler secret put TURN_AUTH_SECRET` and `backend/coturn/turnserver.conf`.
- `TURN_USERNAME` / `TURN_CREDENTIAL` — **removed completely**; Worker issues ephemeral ~1-hour credentials via `POST /turn`.
- `LIVEKIT_API_KEY` / `LIVEKIT_API_SECRET` — never in `.env` or APK; stored only in `backend/token-worker` via `wrangler secret put`.
