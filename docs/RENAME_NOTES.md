# Rename Notes: RideLink → Alongside

This file is the **only** place in the repository that intentionally retains the previous project name.

| Item | Old | New |
|---|---|---|
| Display name | RideLink | Alongside |
| Tagline | Ride together, stay connected | Travel together. |
| Android `applicationId` / `namespace` | `com.ridelink.ridelink` | `app.alongside.mobile` |
| Dart package name (`pubspec.yaml`) | `ridelink` | `alongside` |
| MethodChannel | `com.ridelink.ridelink/audio` | `app.alongside.mobile/audio` |
| Deep-link scheme / host | `ridelink://join`, `https://ridelink.app/join` | `alongside://join`, `https://alongside.app/join` |
| Cloudflare Workers | `ridelink-token-worker`, `ridelink-trip-share` | `alongside-token`, `alongside-trip-share` |
| GitHub Secrets prefix | `RIDELINK_*` | `ALONGSIDE_*` |
| Positioning | Motorcycle-only group riding | Group travel for bikes, cars, buses, walks & any trip |
