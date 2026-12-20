// Cloudflare Worker providing auto-expiring live trip-share links.
// Security & privacy guarantees:
// - Creating/updating/deleting a share token REQUIRES a valid Firebase ID token.
// - Public GET /t/<token> remains unauthenticated and read-only.
// - Server generates a cryptographically random 128-bit hex token (unguessable).
// - Public web page displays ONLY rider name, coordinates, and last-updated time.

import { verifyFirebaseIdToken } from "../../token-worker/src/index.js";

function generateToken() {
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function htmlPage(data) {
  const safeName = String(data.riderName || "Rider").replace(/[<>&"]/g, "");
  const lat = Number(data.lat || 0).toFixed(5);
  const lng = Number(data.lng || 0).toFixed(5);
  const updatedAt = String(data.updatedAt || "Just now").replace(/[<>&"]/g, "");
  const mapsUrl = `https://www.openstreetmap.org/?mlat=${lat}&mlon=${lng}#map=14/${lat}/${lng}`;

  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Alongside Live Location — ${safeName}</title>
  <style>
    body { font-family: system-ui, sans-serif; background:#111214; color:#f7f7f8; margin:0; padding:24px; }
    .card { max-width:460px; margin:0 auto; background:#1c1e22; border-radius:16px; padding:20px; border:1px solid #2e3238; }
    h1 { margin:0 0 8px; font-size:20px; color:#f95e13; }
    .row { display:flex; justify-content:space-between; padding:10px 0; border-bottom:1px solid #2e3238; }
    a.btn { display:block; margin-top:16px; text-align:center; background:#f95e13; color:#fff; text-decoration:none; padding:12px; border-radius:12px; font-weight:700; }
    small { color:#9ca3af; display:block; margin-top:12px; }
  </style>
</head>
<body>
  <div class="card">
    <h1>${safeName}</h1>
    <div class="row"><span>Location</span><span>${lat}, ${lng}</span></div>
    <div class="row"><span>Last updated</span><span>${updatedAt}</span></div>
    <a class="btn" href="${mapsUrl}" target="_blank" rel="noopener">Open on OpenStreetMap</a>
    <small>This link expires automatically when the ride ends. © OpenStreetMap contributors</small>
  </div>
</body>
</html>`;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const json = (obj, status = 200) =>
      new Response(JSON.stringify(obj), {
        status,
        headers: { "Content-Type": "application/json" },
      });

    // Public read-only live view (unauthenticated)
    if (request.method === "GET" && url.pathname.startsWith("/t/")) {
      const token = url.pathname.replace("/t/", "");
      if (!/^[a-f0-9]{32}$/.test(token)) {
        return new Response("Invalid trip-share link.", { status: 400 });
      }
      const data = await env.TRIP_SHARES.get(token, "json");
      if (!data) {
        return new Response("This Alongside trip-share link has expired.", {
          status: 404,
          headers: { "Content-Type": "text/plain; charset=utf-8" },
        });
      }
      return new Response(htmlPage(data), {
        headers: { "Content-Type": "text/html; charset=utf-8" },
      });
    }

    // All mutating endpoints require a valid Firebase ID token
    const auth = await verifyFirebaseIdToken(request.headers.get("Authorization"), env);
    if (!auth.ok) return json({ error: auth.error }, auth.status);

    if (request.method === "POST" && url.pathname === "/api/share") {
      const body = await request.json().catch(() => null);
      if (!body || typeof body.lat !== "number" || typeof body.lng !== "number") {
        return json({ error: "valid lat/lng required" }, 400);
      }
      const token = generateToken();
      const ttl = Math.min(Math.max(Number(body.ttlSeconds || 21600), 300), 86400);
      const record = {
        ownerUid: auth.uid,
        riderName: String(body.riderName || "Rider").slice(0, 48),
        lat: body.lat,
        lng: body.lng,
        updatedAt: new Date().toISOString(),
      };
      await env.TRIP_SHARES.put(token, JSON.stringify(record), { expirationTtl: ttl });
      return json({
        ok: true,
        token,
        shareUrl: `${url.origin}/t/${token}`,
        expiresInSeconds: ttl,
      });
    }

    if (request.method === "PUT" && url.pathname.startsWith("/api/share/")) {
      const token = url.pathname.replace("/api/share/", "");
      if (!/^[a-f0-9]{32}$/.test(token)) return json({ error: "Invalid token" }, 400);
      const existing = await env.TRIP_SHARES.get(token, "json");
      if (!existing) return json({ error: "Expired or not found" }, 404);
      if (existing.ownerUid !== auth.uid) return json({ error: "Forbidden" }, 403);
      const update = await request.json().catch(() => ({}));
      const merged = {
        ownerUid: existing.ownerUid,
        riderName: existing.riderName,
        lat: typeof update.lat === "number" ? update.lat : existing.lat,
        lng: typeof update.lng === "number" ? update.lng : existing.lng,
        updatedAt: new Date().toISOString(),
      };
      await env.TRIP_SHARES.put(token, JSON.stringify(merged), { expirationTtl: 21600 });
      return json({ ok: true });
    }

    if (request.method === "DELETE" && url.pathname.startsWith("/api/share/")) {
      const token = url.pathname.replace("/api/share/", "");
      if (!/^[a-f0-9]{32}$/.test(token)) return json({ error: "Invalid token" }, 400);
      const existing = await env.TRIP_SHARES.get(token, "json");
      if (existing && existing.ownerUid !== auth.uid) {
        return json({ error: "Forbidden" }, 403);
      }
      await env.TRIP_SHARES.delete(token);
      return json({ ok: true });
    }

    return json({ error: "Not found" }, 404);
  },
};
