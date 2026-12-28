// Stripe tells us a $1 checkout finished (or a 100% promo code, which Stripe calls no_payment_required); flag that account as paid in KV so /api/speak opens up.
// A subscription checkout is kept apart, as `sub:<uid>`, and follows customer.subscription.updated and .deleted, so it ends when the subscription does.
// Env: STRIPE_WEBHOOK_SECRET, TTS_KV (binding). Signature is checked with WebCrypto (no SDK on Workers).
const LIVE = ["active", "trialing"];

/** The account's live web subscription in the shape planOf (speak.js) reads from Apple's, or null. */
export async function webSub(kv, uid) {
  const s = kv && uid ? JSON.parse(await kv.get(`sub:${uid}`) || "null") : null;
  if (!s || !LIVE.includes(s.status)) return null;
  return { originalTransactionId: s.id, expiresDate: s.until, ...(s.status === "trialing" && { offerDiscountType: "FREE_TRIAL" }) };
}

/** `until` only says how long /api/usage remembers the plan; Stripe's events are what end it. */
async function keepSub(kv, uid, id, status) {
  await kv.put(`sub:${uid}`, JSON.stringify({ id, status, until: Date.now() + 400 * 86400000 }));
}

export async function onRequest({ request, env }) {
  if (request.method !== "POST") return new Response("POST only", { status: 405 });
  const body = await request.text();
  if (!(await sigOk(body, request.headers.get("stripe-signature") || "", env.STRIPE_WEBHOOK_SECRET || "", Date.now() / 1000))) {
    return new Response("bad signature", { status: 400 });
  }
  const ev = JSON.parse(body);
  const s = ev.data?.object;
  if (ev.type === "checkout.session.completed" && ["paid", "no_payment_required"].includes(s?.payment_status) && s.client_reference_id && env.TTS_KV) {
    const uid = s.client_reference_id;
    if (s.mode !== "subscription") await env.TTS_KV.put(`paid:${uid}`, "1");
    else {
      // Later events name only the subscription, so note whose it is. A repeat of this event changes nothing.
      if (!await env.TTS_KV.get(`subref:${s.subscription}`)) {
        await keepSub(env.TTS_KV, uid, s.subscription, s.payment_status === "paid" ? "active" : "trialing");  // nothing paid yet: the trial's allowance
        await env.TTS_KV.put(`subref:${s.subscription}`, uid);
      }
    }
  }
  if (["customer.subscription.updated", "customer.subscription.deleted"].includes(ev.type) && env.TTS_KV) {
    const uid = await env.TTS_KV.get(`subref:${s.id}`);
    if (uid) {
      const status = ev.type.endsWith("deleted") ? "canceled" : s.status;
      const was = JSON.parse(await env.TTS_KV.get(`sub:${uid}`) || "null");
      // An old subscription ending must not end the newer one that replaced it.
      if (LIVE.includes(status) || was?.id === s.id) await keepSub(env.TTS_KV, uid, s.id, status);
    }
  }
  return new Response("ok");
}

/** Stripe-Signature is "t=<unix>,v1=<hex hmac of `t.body`>". Reject stale (over 5 minutes) or wrong signatures. */
export async function sigOk(body, header, secret, now) {
  const parts = Object.fromEntries(header.split(",").map(p => p.split("=")));
  if (!secret || !parts.t || !parts.v1 || Math.abs(now - +parts.t) > 300) return false;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = [...new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${parts.t}.${body}`)))].map(b => b.toString(16).padStart(2, "0")).join("");
  return mac === parts.v1;
}
