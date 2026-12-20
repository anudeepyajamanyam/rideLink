// Cloudflare Worker minting:
// 1. Time-limited coturn TURN credentials (`POST /turn`, ~1 hour TTL, HMAC-SHA1 use-auth-secret)
// 2. Short-lived LiveKit HS256 JWT access tokens (`POST /token`, ~1 hour TTL)
//
// Deploy with:
//   npx wrangler secret put TURN_AUTH_SECRET
//   npx wrangler secret put TURN_SERVER_URL
//   npx wrangler secret put LIVEKIT_API_KEY
//   npx wrangler secret put LIVEKIT_API_SECRET
//   npx wrangler deploy

function base64UrlEncode(input) {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : new Uint8Array(input);
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function base64Encode(buffer) {
  const bytes = new Uint8Array(buffer);
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary);
}

async function signHmacSha1Base64(data, secret) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-1" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(data));
  return base64Encode(sig);
}

async function signJwtHS256(payload, secret) {
  const header = base64UrlEncode(JSON.stringify({ alg: "HS256", typ: "JWT" }));
  const body = base64UrlEncode(JSON.stringify(payload));
  const data = `${header}.${body}`;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(data));
  return `${data}.${base64UrlEncode(sig)}`;
}

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { headers: CORS });
    }

    const url = new URL(request.url);
    const json = (obj, status = 200) =>
      new Response(JSON.stringify(obj), {
        status,
        headers: { "Content-Type": "application/json", ...CORS },
      });

    // Time-limited coturn TURN REST credentials (RFC draft / use-auth-secret)
    if (request.method === "POST" && url.pathname === "/turn") {
      if (!env.TURN_AUTH_SECRET || !env.TURN_SERVER_URL) {
        return json({ error: "TURN secrets not configured on worker" }, 500);
      }
      const { identity } = await request.json().catch(() => ({}));
      if (!identity) return json({ error: "identity is required" }, 400);

      const ttl = Number(env.TOKEN_TTL_SECONDS || 3600);
      const expiry = Math.floor(Date.now() / 1000) + ttl;
      const username = `${expiry}:${String(identity)}`;
      const credential = await signHmacSha1Base64(username, env.TURN_AUTH_SECRET);

      return json({
        urls: [env.TURN_SERVER_URL],
        username,
        credential,
        expiresAt: expiry,
        ttlSeconds: ttl,
      });
    }

    // LiveKit SFU JWT token (optional, behind feature flag)
    if (request.method === "POST" && url.pathname === "/token") {
      if (!env.LIVEKIT_API_KEY || !env.LIVEKIT_API_SECRET) {
        return json({ error: "LiveKit secrets not configured" }, 500);
      }

      const { room, identity } = await request.json().catch(() => ({}));
      if (!room || !identity) {
        return json({ error: "room and identity are required" }, 400);
      }

      const now = Math.floor(Date.now() / 1000);
      const ttl = Number(env.TOKEN_TTL_SECONDS || 3600);
      const token = await signJwtHS256(
        {
          iss: env.LIVEKIT_API_KEY,
          sub: String(identity),
          nbf: now - 5,
          exp: now + ttl,
          video: {
            room: String(room),
            roomJoin: true,
            canPublish: true,
            canSubscribe: true,
          },
        },
        env.LIVEKIT_API_SECRET
      );

      return json({ token, expiresIn: ttl });
    }

    return json({ error: "Not found" }, 404);
  },
};
