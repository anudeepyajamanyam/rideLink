// Cloudflare Worker minting short-lived LiveKit HS256 JWT access tokens.
// Deploy with: npx wrangler deploy

function base64UrlEncode(input) {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : new Uint8Array(input);
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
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

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, {
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Methods": "POST, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type, Authorization",
        },
      });
    }

    const url = new URL(request.url);
    if (request.method !== "POST" || url.pathname !== "/token") {
      return new Response(JSON.stringify({ error: "Not found" }), { status: 404 });
    }

    if (!env.LIVEKIT_API_KEY || !env.LIVEKIT_API_SECRET) {
      return new Response(
        JSON.stringify({ error: "LiveKit secrets not configured" }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }

    const { room, identity } = await request.json().catch(() => ({}));
    if (!room || !identity) {
      return new Response(
        JSON.stringify({ error: "room and identity are required" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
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

    return new Response(JSON.stringify({ token, expiresIn: ttl }), {
      headers: {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
      },
    });
  },
};
