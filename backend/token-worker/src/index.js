// Cloudflare Worker minting:
// 1. Time-limited coturn TURN credentials (`POST /turn`, capped at 1 hour, HMAC-SHA1 use-auth-secret)
// 2. Short-lived LiveKit HS256 JWT access tokens (`POST /token`, capped at 1 hour)
//
// Security:
// - Requires valid Firebase ID token (`Authorization: Bearer <jwt>`):
//   RS256 signature verified against Google JWKs, plus aud, iss, exp, sub checks.
// - Per-user KV rate limiting.
// - Never returns any shared secret.
// - CORS restricted to env.ALLOWED_ORIGIN when set (omitted otherwise).

const FIREBASE_JWKS_URL =
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

let cachedJwks = null;
let cachedJwksFetchedAt = 0;

function base64UrlToBytes(b64url) {
  const padded = b64url.replace(/-/g, "+").replace(/_/g, "/") +
    "=".repeat((4 - (b64url.length % 4)) % 4);
  const bin = atob(padded);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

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

async function getFirebaseJwks(jwksFetcher) {
  const now = Date.now();
  if (cachedJwks && now - cachedJwksFetchedAt < 3600_000) {
    return cachedJwks;
  }
  const resp = await jwksFetcher(FIREBASE_JWKS_URL);
  if (!resp.ok) throw new Error("Failed to fetch Firebase JWKS");
  const json = await resp.json();
  cachedJwks = json.keys || [];
  cachedJwksFetchedAt = now;
  return cachedJwks;
}

/**
 * Verifies a Firebase ID token JWT (RS256 signature, aud, iss, exp, sub).
 * Exported for unit tests.
 */
export async function verifyFirebaseIdToken(authHeader, env, options = {}) {
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return { ok: false, status: 401, error: "Missing Authorization Bearer token" };
  }
  const token = authHeader.slice(7).trim();
  const parts = token.split(".");
  if (parts.length !== 3) {
    return { ok: false, status: 401, error: "Malformed JWT" };
  }

  let header;
  let payload;
  try {
    header = JSON.parse(new TextDecoder().decode(base64UrlToBytes(parts[0])));
    payload = JSON.parse(new TextDecoder().decode(base64UrlToBytes(parts[1])));
  } catch {
    return { ok: false, status: 401, error: "Invalid JWT encoding" };
  }

  const nowSec = options.nowSec ?? Math.floor(Date.now() / 1000);
  if (!payload.exp || payload.exp <= nowSec) {
    return { ok: false, status: 401, error: "Token expired" };
  }
  const projectId = env.FIREBASE_PROJECT_ID;
  if (!projectId || payload.aud !== projectId) {
    return { ok: false, status: 403, error: "Invalid token audience" };
  }
  if (payload.iss !== `https://securetoken.google.com/${projectId}`) {
    return { ok: false, status: 403, error: "Invalid token issuer" };
  }
  if (!payload.sub || typeof payload.sub !== "string") {
    return { ok: false, status: 401, error: "Missing subject" };
  }
  if (header.alg !== "RS256" || !header.kid) {
    return { ok: false, status: 401, error: "Unsupported JWT algorithm" };
  }

  let jwk;
  if (options.testPublicJwk) {
    jwk = options.testPublicJwk;
  } else {
    const jwks = await getFirebaseJwks(options.jwksFetcher ?? fetch);
    jwk = jwks.find((k) => k.kid === header.kid);
  }
  if (!jwk) {
    return { ok: false, status: 401, error: "Signing key not found" };
  }

  const key = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"]
  );
  const sigValid = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    key,
    base64UrlToBytes(parts[2]),
    new TextEncoder().encode(`${parts[0]}.${parts[1]}`)
  );
  if (!sigValid) {
    return { ok: false, status: 401, error: "Invalid token signature" };
  }

  return { ok: true, uid: payload.sub, payload };
}

/**
 * Simple per-user per-minute rate limiter backed by Cloudflare KV.
 * Exported for unit tests.
 */
export async function checkRateLimit(uid, env, nowSec = Math.floor(Date.now() / 1000)) {
  if (!env.RATE_LIMITS) return { allowed: true };
  const limit = Number(env.RATE_LIMIT_PER_MINUTE || 20);
  const bucket = Math.floor(nowSec / 60);
  const key = `rl:${uid}:${bucket}`;
  const current = Number((await env.RATE_LIMITS.get(key)) || "0");
  if (current >= limit) {
    return { allowed: false, retryAfterSeconds: 60 - (nowSec % 60) };
  }
  await env.RATE_LIMITS.put(key, String(current + 1), { expirationTtl: 120 });
  return { allowed: true };
}

function corsHeaders(env) {
  const origin = env.ALLOWED_ORIGIN;
  if (!origin) return {};
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization",
  };
}

export function createWorkerHandler(options = {}) {
  return {
    async fetch(request, env) {
      const cors = corsHeaders(env);
      if (request.method === "OPTIONS") {
        return new Response(null, { status: 204, headers: cors });
      }

      const json = (obj, status = 200, extraHeaders = {}) =>
        new Response(JSON.stringify(obj), {
          status,
          headers: { "Content-Type": "application/json", ...cors, ...extraHeaders },
        });

      const url = new URL(request.url);
      if (request.method !== "POST" || (url.pathname !== "/turn" && url.pathname !== "/token")) {
        return json({ error: "Not found" }, 404);
      }

      const auth = await verifyFirebaseIdToken(
        request.headers.get("Authorization"),
        env,
        options
      );
      if (!auth.ok) {
        return json({ error: auth.error }, auth.status);
      }

      const rl = await checkRateLimit(auth.uid, env, options.nowSec);
      if (!rl.allowed) {
        return json(
          { error: "Rate limit exceeded" },
          429,
          { "Retry-After": String(rl.retryAfterSeconds) }
        );
      }

      // Hard cap at 1 hour (3600s)
      const ttl = Math.min(Math.max(Number(env.TOKEN_TTL_SECONDS || 3600), 60), 3600);
      const nowSec = options.nowSec ?? Math.floor(Date.now() / 1000);

      if (url.pathname === "/turn") {
        if (!env.TURN_AUTH_SECRET || !env.TURN_SERVER_URL) {
          return json({ error: "TURN service unavailable" }, 500);
        }
        const expiry = nowSec + ttl;
        const username = `${expiry}:${auth.uid}`;
        const credential = await signHmacSha1Base64(username, env.TURN_AUTH_SECRET);
        return json({
          urls: [env.TURN_SERVER_URL],
          username,
          credential,
          expiresAt: expiry,
          ttlSeconds: ttl,
        });
      }

      // POST /token (LiveKit SFU)
      if (!env.LIVEKIT_API_KEY || !env.LIVEKIT_API_SECRET) {
        return json({ error: "LiveKit service unavailable" }, 500);
      }
      const { room } = await request.json().catch(() => ({}));
      if (!room) {
        return json({ error: "room is required" }, 400);
      }
      const token = await signJwtHS256(
        {
          iss: env.LIVEKIT_API_KEY,
          sub: auth.uid,
          nbf: nowSec - 5,
          exp: nowSec + ttl,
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
    },
  };
}

export default createWorkerHandler();
