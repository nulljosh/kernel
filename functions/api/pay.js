// GET -> { paid, pro?, manage? } for the signed-in account; `pro` only while the web sells Kernel Pro. POST -> { url } of a Stripe page: the Kernel Pro
// subscription when it is set up, else the $1 Payment Link that unlocks natural voices on the web. An account
// that already has a subscription gets Stripe's customer portal instead, so it is never charged twice.
// The webhook records what was bought.
// Env: STRIPE_PAYMENT_LINK, STRIPE_PRO_LINK, STRIPE_PORTAL_LINK, TTS_KV (binding).
import { userOf, webPlan, proLink, hasPro } from "./speak.js";

export async function onRequest({ request, env }) {
  const uid = await userOf(request.headers.get("authorization") || "");
  if (!uid) return json({ error: "Sign in required." }, 401);
  const kv = env.TTS_KV;
  const id = kv && await kv.get(`stripe:${uid}`);
  const status = id && JSON.parse(await kv.get(`stripesub:${id}`) || "null")?.status;
  // A subscription that is not over yet, including one with a failed payment.
  const manage = id && !["canceled", "incomplete_expired"].includes(status) ? env.STRIPE_PORTAL_LINK : undefined;
  if (request.method === "GET") return json({ paid: !!(kv && (await kv.get(`paid:${uid}`) || await webPlan(kv, uid, new Date()))), pro: proLink(env) ? await hasPro(env, uid) : undefined, manage });
  if (request.method !== "POST") return json({ error: "GET or POST" }, 405);
  if (manage) return json({ url: manage });
  const link = proLink(env) || env.STRIPE_PAYMENT_LINK;
  if (!link) return json({ error: "Checkout is off." }, 503);
  // A Stripe Payment Link needs no API key: client_reference_id rides along and comes back in the webhook.
  return json({ url: `${link}?client_reference_id=${encodeURIComponent(uid)}` });
}

function json(body, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}
