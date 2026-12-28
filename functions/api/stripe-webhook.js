// Stripe tells us a $1 checkout finished (or a 100% promo code, which Stripe calls no_payment_required); flag that account as paid in KV so /api/speak opens up.
// For Kernel Pro on the web it also sends checkout.session.completed and customer.subscription.created, updated and deleted.
// Env: STRIPE_WEBHOOK_SECRET, TTS_KV (binding). Signature is checked with WebCrypto (no SDK on Workers).
export async function onRequest({ request, env }) {
  if (request.method !== "POST") return new Response("POST only", { status: 405 });
  const body = await request.text();
  if (!(await sigOk(body, request.headers.get("stripe-signature") || "", env.STRIPE_WEBHOOK_SECRET || "", Date.now() / 1000))) {
    return new Response("bad signature", { status: 400 });
  }
  const ev = JSON.parse(body);
  const s = ev.data?.object;
  const kv = env.TTS_KV;
  if (ev.type === "checkout.session.completed" && ["paid", "no_payment_required"].includes(s?.payment_status) && s.client_reference_id && kv) {
    // A subscription only links the account to it (a free trial must not count as the $1, which never ends).
    if (s.mode === "subscription") await kv.put(`stripe:${s.client_reference_id}`, s.subscription);
    else await kv.put(`paid:${s.client_reference_id}`, "1");
  }
  if (/^customer\.subscription\.(created|updated|deleted)$/.test(ev.type) && kv) {
    const key = `stripesub:${s.id}`, old = JSON.parse(await kv.get(key) || "null");
    // Stripe does not deliver in order: an older event, or "created" from the same second, changes nothing.
    const stale = old && (old.at > ev.created || (old.at === ev.created && ev.type.endsWith("created")) || old.status === "canceled");
    const end = s.items?.data?.[0]?.current_period_end ?? s.current_period_end;   // newer API versions keep it on the item
    if (!stale) await kv.put(key, JSON.stringify({ status: s.status, until: end * 1000, at: ev.created }));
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
