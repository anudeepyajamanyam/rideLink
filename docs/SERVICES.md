# Alongside External Services & Free-Tier Limits

All external services are wrapped behind Dart interfaces (`lib/data/services/` and `lib/data/repositories/`) with local/demo fallbacks so Alongside runs with zero API keys or billing setup.

| Service | Purpose | Free-Tier Limit & Terms (Verified) | Fallback / Self-Host Plan |
| :--- | :--- | :--- | :--- |
| **OpenFreeMap** | Online vector map tiles (Phase 2) | **No daily view cap**, no API key, commercial use allowed. Offline downloads capped at **3,000 tiles / 50 MB** per region, max 4 parallel requests, unique `User-Agent` required. No SLA. | Self-host OpenFreeMap stack or serve Protomaps PMTiles from Cloudflare R2. |
| **Cloudflare R2 + Pages + Workers** | Offline PMTiles regions & Live Trip-Share page | **R2**: 10 GB storage, 1M Class A ops, 10M Class B ops/mo, **0 egress fees**. **Pages**: unlimited static requests, 500 builds/mo. **Workers**: 100k req/day, 10 ms CPU/req. | Serve offline regions from VPS Nginx or bundled local assets; disable live trip-share if Worker quota hit. |
| **OpenRouteService (ORS)** | Turn-by-turn routing (Phase 2) | Free Standard Tier: **2,000 Directions/day** (40/min), **3,000 Geocoding/day** (100/min), **500 Matrix/day**. | Behind `RoutingService` interface; swap to self-hosted **Valhalla** or **GraphHopper** on VPS. |
| **OSM Overpass API** | Petrol pumps, hospitals, police, mechanics, ATMs | Public Overpass fair-use (~2 concurrent queries/IP). Must **not** be called directly from every phone. | Query via VPS cache server (Redis/SQLite TTL 24h) or fallback to cached regional POIs. |
| **Open-Meteo** | Rain-ahead & sunset warnings | Free API (`api.open-meteo.com`): **<10,000 calls/day**, **<5,000/hr**, **<600/min**. **Non-commercial only** (CC BY 4.0 attribution required). | Cache on VPS/device (30-min TTL). For commercial release, **self-host Open-Meteo (AGPLv3)** or upgrade to commercial plan. |
| **LiveKit Cloud** | Group voice SFU for >4-5 riders (Phase 4) | Build (free) plan: **5,000 WebRTC participant min/mo** (hard cap, no credit card). | Use P2P WebRTC for ≤5 riders; self-host open-source **LiveKit Server** on VPS. |
| **Firebase Spark (Free)** | Auth, Firestore (metadata/expenses), FCM, Crashlytics | Free Spark quotas (50k Firestore reads/day, 20k writes/day). **Live GPS is kept OUT of Firestore** to stay well within free limits. | `LocalRideRepository` (in-memory) or Supabase alternative behind `RideRepository`. |
| **NHTSA vPIC API** | Motorcycle make & model autocomplete | Free public US DOT API (`vpic.nhtsa.dot.gov`), **no API key**, no published hard cap (fair use). | Curated local Indian & global motorcycle catalog (`BikeCatalogService`). |
| **Wikipedia / Wikimedia REST** | Motorcycle photo thumbnails & summaries | Free CC-licensed API (`en.wikipedia.org/api/rest_v1/page/summary/`), **no API key**, fair use with `User-Agent`. | Clean icon fallback when offline or thumbnail unavailable. |
| **Oracle Always Free / VPS** | WebSocket + Redis live location, coturn TURN, Overpass cache | Oracle Always Free ARM (up to 4 OCPU / 24 GB RAM) or low-cost Indian VPS. | Firebase Realtime Database behind `LocationTransport` interface. |

## Cost-Control & Quota Logging Rules
- Live GPS updates are sent every **5–10 seconds** and **only while moving** (adaptive rate: faster in turns, slower on straights).
- Never use public `tile.openstreetmap.org` or public OSRM demo servers in production traffic.
- All maps display `© OpenStreetMap contributors`.
- Service quota counters are logged locally in `QuotaLogger` so approaching limits trigger graceful degradation.
