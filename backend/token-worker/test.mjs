import assert from "node:assert/strict";
import { webcrypto } from "node:crypto";
import { createWorkerHandler } from "./src/index.js";

if (!globalThis.crypto) globalThis.crypto = webcrypto;

function b64url(input) {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : new Uint8Array(input);
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function signTestJwt(payload, privateKey, kid = "k1") {
  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT", kid }));
  const body = b64url(JSON.stringify(payload));
  const data = `${header}.${body}`;
  const sig = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    privateKey,
    new TextEncoder().encode(data)
  );
  return `${data}.${b64url(sig)}`;
}

function makeMemoryKv() {
  const map = new Map();
  return {
    async get(k) { return map.get(k) ?? null; },
    async put(k, v) { map.set(k, v); },
  };
}

async function run() {
  const pair = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"]
  );
  const publicJwk = { ...(await crypto.subtle.exportKey("jwk", pair.publicKey)), kid: "k1" };

  const nowSec = 1_750_000_000;
  const env = {
    FIREBASE_PROJECT_ID: "alongside-prod",
    TURN_AUTH_SECRET: "super-secret-never-returned",
    TURN_SERVER_URL: "turn:turn.example.com:3478",
    TOKEN_TTL_SECONDS: "7200", // should be capped at 3600!
    RATE_LIMIT_PER_MINUTE: "2",
    RATE_LIMITS: makeMemoryKv(),
  };

  const worker = createWorkerHandler({ testPublicJwk: publicJwk, nowSec });

  // 1. Missing token -> 401
  const rMissing = await worker.fetch(
    new Request("https://worker.example/turn", { method: "POST" }),
    env
  );
  assert.equal(rMissing.status, 401, "missing token must return 401");

  // 2. Expired token -> 401
  const expiredJwt = await signTestJwt(
    {
      aud: "alongside-prod",
      iss: "https://securetoken.google.com/alongside-prod",
      sub: "rider_1",
      exp: nowSec - 10,
    },
    pair.privateKey
  );
  const rExpired = await worker.fetch(
    new Request("https://worker.example/turn", {
      method: "POST",
      headers: { Authorization: `Bearer ${expiredJwt}` },
    }),
    env
  );
  assert.equal(rExpired.status, 401, "expired token must return 401");

  // 3. Wrong audience -> 403
  const wrongAudJwt = await signTestJwt(
    {
      aud: "other-project",
      iss: "https://securetoken.google.com/other-project",
      sub: "rider_1",
      exp: nowSec + 600,
    },
    pair.privateKey
  );
  const rWrongAud = await worker.fetch(
    new Request("https://worker.example/turn", {
      method: "POST",
      headers: { Authorization: `Bearer ${wrongAudJwt}` },
    }),
    env
  );
  assert.equal(rWrongAud.status, 403, "wrong audience must return 403");

  // 4. Valid token -> 200, TTL capped at 3600, secret NOT leaked
  const validJwt = await signTestJwt(
    {
      aud: "alongside-prod",
      iss: "https://securetoken.google.com/alongside-prod",
      sub: "rider_1",
      exp: nowSec + 600,
    },
    pair.privateKey
  );
  const rValid = await worker.fetch(
    new Request("https://worker.example/turn", {
      method: "POST",
      headers: { Authorization: `Bearer ${validJwt}` },
    }),
    env
  );
  assert.equal(rValid.status, 200, "valid token must return 200");
  const body = await rValid.json();
  assert.equal(body.ttlSeconds, 3600, "TTL must be capped at 3600s");
  assert.ok(!JSON.stringify(body).includes("super-secret-never-returned"));

  // 5. Rate limit hit (limit=2 per minute) -> 3rd request returns 429
  await worker.fetch(
    new Request("https://worker.example/turn", {
      method: "POST",
      headers: { Authorization: `Bearer ${validJwt}` },
    }),
    env
  );
  const rLimited = await worker.fetch(
    new Request("https://worker.example/turn", {
      method: "POST",
      headers: { Authorization: `Bearer ${validJwt}` },
    }),
    env
  );
  assert.equal(rLimited.status, 429, "3rd call in window must hit rate limit");

  console.log("All 5 token-worker security tests passed.");
}

run().catch((err) => {
  console.error(err);
  process.exit(1);
});
