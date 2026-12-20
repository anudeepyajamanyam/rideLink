# Regional Offline PMTiles Hosting (Cloudflare R2)

Cloudflare R2 has **zero egress fees**, making it ideal for hosting downloadable regional vector map files for riders.

## Steps

1. Install the `pmtiles` CLI from Protomaps releases.
2. Run `./build_pmtiles.sh <protomaps-build-url>` to generate:
   - `nandi_hills.pmtiles`
   - `coorg.pmtiles`
   - `western_ghats.pmtiles`
3. Create an R2 bucket in Cloudflare (e.g. `alongside-maps`).
4. Upload the `.pmtiles` files to the bucket root.
5. Attach a custom domain or public `r2.dev` URL and set it in `.env`:
   ```env
   OFFLINE_MAPS_URL=https://maps.your-domain.com
   ```
6. Remember to retain "© OpenStreetMap contributors" attribution in all map views.
