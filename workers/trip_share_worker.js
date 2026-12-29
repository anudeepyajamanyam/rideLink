// Cloudflare Worker for Alongside auto-expiring Trip-Share links.
// Security:
// - Write endpoints require `Authorization: Bearer <TRIP_SHARE_API_KEY>`.
// - All user-supplied values rendered in HTML are strictly escaped.
// Bind a KV namespace named `TRIP_SHARES` and secret `TRIP_SHARE_API_KEY`.

function escapeHtml(value) {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function isAuthorized(request, env) {
  const expected = (env.TRIP_SHARE_API_KEY || '').trim();
  if (!expected) return { ok: false, status: 503, message: 'Trip-Share API key not configured' };
  const auth = request.headers.get('Authorization') || '';
  if (!auth.startsWith('Bearer ')) return { ok: false, status: 401, message: 'Missing bearer token' };
  const token = auth.slice(7).trim();
  if (token !== expected) return { ok: false, status: 403, message: 'Invalid bearer token' };
  return { ok: true };
}

function isValidShareToken(token) {
  return typeof token === 'string' && /^[A-Za-z0-9_-]{12,128}$/.test(token);
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method === 'POST' && url.pathname === '/api/share') {
      const auth = isAuthorized(request, env);
      if (!auth.ok) return new Response(JSON.stringify({ error: auth.message }), { status: auth.status });
      const body = await request.json();
      if (!isValidShareToken(body.token)) {
        return new Response(JSON.stringify({ error: 'Invalid token format' }), { status: 400 });
      }
      const ttlSeconds = Math.max(60, Math.min(86400, Number(body.ttlSeconds) || 21600));
      const sanitized = {
        token: body.token,
        riderName: String(body.riderName || 'Traveler').slice(0, 80),
        lat: Number.isFinite(Number(body.lat)) ? Number(body.lat) : 0,
        lng: Number.isFinite(Number(body.lng)) ? Number(body.lng) : 0,
        battery: Number.isFinite(Number(body.battery)) ? Math.max(0, Math.min(100, Math.round(Number(body.battery)))) : 0,
        etaMinutes: body.etaMinutes == null ? null : Math.max(0, Math.round(Number(body.etaMinutes) || 0)),
      };
      await env.TRIP_SHARES.put(sanitized.token, JSON.stringify(sanitized), {
        expirationTtl: ttlSeconds,
      });
      return new Response(JSON.stringify({ ok: true }), { status: 201 });
    }

    if (url.pathname.startsWith('/api/share/')) {
      const auth = isAuthorized(request, env);
      if (!auth.ok) return new Response(JSON.stringify({ error: auth.message }), { status: auth.status });
      const token = url.pathname.split('/').pop();
      if (!isValidShareToken(token)) {
        return new Response(JSON.stringify({ error: 'Invalid token format' }), { status: 400 });
      }
      if (request.method === 'PUT') {
        const existing = await env.TRIP_SHARES.get(token, 'json');
        if (!existing) return new Response('Expired', { status: 404 });
        const patch = await request.json();
        const updated = {
          ...existing,
          lat: Number.isFinite(Number(patch.lat)) ? Number(patch.lat) : existing.lat,
          lng: Number.isFinite(Number(patch.lng)) ? Number(patch.lng) : existing.lng,
          battery: Number.isFinite(Number(patch.battery)) ? Math.max(0, Math.min(100, Math.round(Number(patch.battery)))) : existing.battery,
          etaMinutes: patch.etaMinutes == null ? existing.etaMinutes : Math.max(0, Math.round(Number(patch.etaMinutes) || 0)),
        };
        await env.TRIP_SHARES.put(token, JSON.stringify(updated), { expirationTtl: 21600 });
        return new Response(JSON.stringify({ ok: true }));
      }
      if (request.method === 'DELETE') {
        await env.TRIP_SHARES.delete(token);
        return new Response(JSON.stringify({ deleted: true }));
      }
    }

    if (url.pathname.startsWith('/t/')) {
      const token = url.pathname.split('/').pop();
      if (!isValidShareToken(token)) return new Response('Not found', { status: 404 });
      const data = await env.TRIP_SHARES.get(token, 'json');
      if (!data) {
        return new Response('Trip share link expired or ended.', { status: 404 });
      }
      const safeName = escapeHtml(data.riderName);
      const safeLat = Number.isFinite(Number(data.lat)) ? Number(data.lat).toFixed(5) : '0.00000';
      const safeLng = Number.isFinite(Number(data.lng)) ? Number(data.lng).toFixed(5) : '0.00000';
      const safeBattery = Number.isFinite(Number(data.battery)) ? Math.max(0, Math.min(100, Math.round(Number(data.battery)))) : 0;
      const safeEta = data.etaMinutes == null ? '--' : escapeHtml(String(data.etaMinutes));
      const html = `<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>Alongside Live Trip</title></head>
      <body style="font-family:system-ui;background:#F4F1EA;color:#17181C;padding:24px;">
        <h2>${safeName} · Live Trip</h2>
        <p>Location: ${safeLat}, ${safeLng}</p>
        <p>Battery: ${safeBattery}% · ETA: ${safeEta} min</p>
        <p><a href="https://maps.google.com/?q=${encodeURIComponent(safeLat + ',' + safeLng)}">Open in Maps</a></p>
        <small>Expires automatically when ride ends.</small>
      </body></html>`;
      return new Response(html, {
        headers: {
          'Content-Type': 'text/html; charset=utf-8',
          'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline';",
          'X-Content-Type-Options': 'nosniff',
        },
      });
    }
    return new Response('Not found', { status: 404 });
  },
};
