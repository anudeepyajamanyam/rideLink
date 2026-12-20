// Cloudflare Worker for Alongside auto-expiring Trip-Share links (Free tier: 100k req/day).
// Bind a KV namespace named `TRIP_SHARES` with automatic TTL expiration.
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === 'POST' && url.pathname === '/api/share') {
      const body = await request.json();
      const ttlSeconds = Math.max(60, Math.min(86400, 21600));
      await env.TRIP_SHARES.put(body.token, JSON.stringify(body), {
        expirationTtl: ttlSeconds,
      });
      return new Response(JSON.stringify({ ok: true }), { status: 201 });
    }
    if (url.pathname.startsWith('/api/share/')) {
      const token = url.pathname.split('/').pop();
      if (request.method === 'PUT') {
        const existing = await env.TRIP_SHARES.get(token, 'json');
        if (!existing) return new Response('Expired', { status: 404 });
        const patch = await request.json();
        await env.TRIP_SHARES.put(token, JSON.stringify({ ...existing, ...patch }), {
          expirationTtl: 21600,
        });
        return new Response(JSON.stringify({ ok: true }));
      }
      if (request.method === 'DELETE') {
        await env.TRIP_SHARES.delete(token);
        return new Response(JSON.stringify({ deleted: true }));
      }
    }
    if (url.pathname.startsWith('/t/')) {
      const token = url.pathname.split('/').pop();
      const data = await env.TRIP_SHARES.get(token, 'json');
      if (!data) {
        return new Response('Trip share link expired or ended.', { status: 404 });
      }
      const html = `<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>Alongside Live Trip</title></head>
      <body style="font-family:system-ui;background:#F4F1EA;color:#17181C;padding:24px;">
        <h2>${data.riderName} · Live Trip</h2>
        <p>Location: ${data.lat}, ${data.lng}</p>
        <p>Battery: ${data.battery}% · ETA: ${data.etaMinutes ?? '--'} min</p>
        <p><a href="https://maps.google.com/?q=${data.lat},${data.lng}">Open in Maps</a></p>
        <small>Expires automatically when ride ends.</small>
      </body></html>`;
      return new Response(html, { headers: { 'Content-Type': 'text/html' } });
    }
    return new Response('Not found', { status: 404 });
  },
};
