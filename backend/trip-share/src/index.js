// Cloudflare Worker providing auto-expiring live trip-share links
// with a tiny zero-install HTML page.

function htmlPage(token, data) {
  const safeName = String(data.riderName || "Rider").replace(/[<>&"]/g, "");
  const lat = Number(data.lat || 0).toFixed(5);
  const lng = Number(data.lng || 0).toFixed(5);
  const battery = Number(data.battery ?? 0);
  const eta = data.etaMinutes != null ? `${Number(data.etaMinutes)} min` : "Updating…";
  const mapsUrl = `https://www.openstreetmap.org/?mlat=${lat}&mlon=${lng}#map=14/${lat}/${lng}`;

  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>RideLink Live Share — ${safeName}</title>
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
    <h1>${safeName} is riding live</h1>
    <div class="row"><span>Coordinates</span><span>${lat}, ${lng}</span></div>
    <div class="row"><span>Battery</span><span>${battery}%</span></div>
    <div class="row"><span>ETA</span><span>${eta}</span></div>
    <a class="btn" href="${mapsUrl}" target="_blank" rel="noopener">Open on OpenStreetMap</a>
    <small>Link token: ${token} · Expires automatically when the ride ends. © OpenStreetMap contributors</small>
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
        headers: {
          "Content-Type": "application/json",
          "Access-Control-Allow-Origin": "*",
        },
      });

    if (request.method === "POST" && url.pathname === "/api/share") {
      const body = await request.json().catch(() => null);
      if (!body || !body.token) return json({ error: "token required" }, 400);
      const ttl = Math.min(Math.max(Number(body.ttlSeconds || 21600), 300), 86400);
      await env.TRIP_SHARES.put(body.token, JSON.stringify(body), { expirationTtl: ttl });
      return json({ ok: true, token: body.token });
    }

    if (request.method === "PUT" && url.pathname.startsWith("/api/share/")) {
      const token = url.pathname.replace("/api/share/", "");
      const existing = await env.TRIP_SHARES.get(token, "json");
      if (!existing) return json({ error: "Expired or not found" }, 404);
      const update = await request.json().catch(() => ({}));
      const merged = { ...existing, ...update, updatedAt: new Date().toISOString() };
      await env.TRIP_SHARES.put(token, JSON.stringify(merged), { expirationTtl: 21600 });
      return json({ ok: true });
    }

    if (request.method === "DELETE" && url.pathname.startsWith("/api/share/")) {
      const token = url.pathname.replace("/api/share/", "");
      await env.TRIP_SHARES.delete(token);
      return json({ ok: true });
    }

    if (request.method === "GET" && url.pathname.startsWith("/t/")) {
      const token = url.pathname.replace("/t/", "");
      const data = await env.TRIP_SHARES.get(token, "json");
      if (!data) {
        return new Response("This RideLink trip-share link has expired.", {
          status: 404,
          headers: { "Content-Type": "text/plain; charset=utf-8" },
        });
      }
      return new Response(htmlPage(token, data), {
        headers: { "Content-Type": "text/html; charset=utf-8" },
      });
    }

    return json({ error: "Not found" }, 404);
  },
};
