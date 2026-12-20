# LiveKit Token Worker (Cloudflare Workers)

Mints short-lived LiveKit JWT tokens so Alongside never embeds API secrets inside the APK.

## Deploy
1. Create a free LiveKit Cloud project (or self-host LiveKit).
2. In `backend/token-worker/`:
   ```bash
   npx wrangler secret put LIVEKIT_API_KEY
   npx wrangler secret put LIVEKIT_API_SECRET
   npx wrangler deploy
   ```
3. Set `LIVEKIT_URL` and `TOKEN_WORKER_URL` in `.env`.
4. Add `livekit_client` to `pubspec.yaml` when ready to enable 5+ rider SFU rooms.
