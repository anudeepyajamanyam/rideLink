# Trip Share Worker (Cloudflare Workers + KV)

Hosts no-install, auto-expiring live trip-share pages showing a rider's coordinates, battery level, and ETA.

## Deploy
1. `npx wrangler kv:namespace create TRIP_SHARES`
2. Put the returned namespace ID in `wrangler.toml`.
3. `npx wrangler deploy`
4. Set `TRIP_SHARE_URL` in `.env` (e.g. `https://alongside-trip-share.<your-subdomain>.workers.dev`).
