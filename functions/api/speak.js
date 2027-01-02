// POST { text, host: "A"|"B", ch?, token? } -> { audio: base64 mp3, words: [{ i, n, t }] }
// Natural voices through ElevenLabs, with the time each word starts (i = char index, n = length,
// t = seconds) so the player can light the word as it is spoken. Same gate as /api/narrate:
// signed in, or a live share token.
//
// The plan is a few dollars a month, so this spends carefully:
//  - every line is stored for good in KV by (model, voice, text): a line is paid for once, ever
//  - a monthly character budget for the whole app and a daily one per account; over either (or when
//    the ElevenLabs plan itself runs dry) the line goes to Cloudflare's Aura voice, with its own
//    larger caps; only past those is the answer 429 and the player drops to the device voice
//  - chapter one of a book gets the better model (TTS_MODEL_BEST); the rest use the cheap one
// Natural voices are what the $1 buys. The App Store apps are paid upfront, so they say so with an
// X-Bookrank-App header; on the web a signed-in account needs a paid flag in KV (set by the Stripe
// webhook), or a live Stripe subscription once STRIPE_PRO_LINK and STRIPE_PORTAL_LINK are set. Unpaid gets 402 and the player uses the device voice. Share links stay open. The header is
// not proof, only the cheap check; the gate stays off until STRIPE_PAYMENT_LINK is set, so nothing breaks before checkout exists; the character caps below bound the cost either way.
// Someone paying for Kernel Pro has an allowance of their own (see charge below) and never touches the shared Aura caps.
// Env (all optional): TTS_PRO_CHARS (default 60000), TTS_PRO_TRIAL_CHARS (15000), TTS_PRO_TOTAL_CHARS (1600000), ELEVENLABS_API_KEY, TTS_KV (binding), TTS_MODEL, TTS_MODEL_BEST, TTS_VOICE_A,
// TTS_VOICE_B, TTS_MONTHLY_CHARS (default 50000), TTS_DAILY_CHARS (default 8000), AI (binding),
// TTS_AURA_VOICE (default thalia), TTS_AURA_MONTHLY_CHARS (default 2000000), TTS_AURA_DAILY_CHARS (default 60000).
import { isSignedIn, isShared } from "./narrate.js";
import { appProof, subProof } from "./apple.js";
import { linkPro, proOf } from "./revenuecat.js";

const API = "https://api.jaybulb.com";
const BUNDLE = "com.heyitsmejosh.spine";
export const DEFAULTS = { A: "Xb7hH8MSUJpSbSDYk0k2", B: "JBFqnCBsd6RMkjVDRZzb" }; // Alice, George: voices the free plan can use
const MAX = 600;

export const onRequest = ctx => speak(ctx);

/** `prove` and `now` are only for the tests; Pages calls onRequest, so a request can never set them. */
export async function speak({ request, env, waitUntil }, { prove = subProof, now = new Date() } = {}) {
  if (request.method !== "POST") return json({ error: "POST only" }, 405);
  if (!env.ELEVENLABS_API_KEY) return json({ error: "Natural voices are off." }, 503);
  const body = await request.json().catch(() => ({}));
  const text = String(body.text || "").trim().slice(0, MAX);
  const host = body.host === "B" ? "B" : "A";
  if (!text) return json({ error: "Nothing to say." }, 400);
  const token = typeof body.token === "string" && body.token.length > 8 ? body.token : "";
  const auth = request.headers.get("authorization") || "";
  if (!(token ? await isShared(token) : await isSignedIn(auth, request.headers.get("apikey")))) return json({ error: "Sign in required." }, 401);

  const uid = token ? null : await userOf(auth, request.headers.get("apikey"));
  const proof = request.headers.get("x-kernel-sub");
  const sub = !token && proof ? await prove(proof, { bundleId: BUNDLE }) : null, paying = await planOf(sub);
  if (paying && uid) {
    const job = linkPro(env, uid, paying, proof, now);   // so this account has Pro on the web too; the voice does not wait for it
    if (waitUntil) waitUntil(job); else await job;
  }
  // No Apple proof in the request: the web's own Stripe subscription, or else Pro bought in an app (RevenueCat).
  const plan = paying || await webPlan(env.TTS_KV, uid, now) || (uid && !sub ? await proOf(env, uid, now) : null);
  const pro = !!proLink(env);
  if ((pro || env.STRIPE_PAYMENT_LINK) && !token && !sub && !plan && !(await boughtApp(request, auth, env) || (uid && env.TTS_KV && await env.TTS_KV.get(`paid:${uid}`)))) {
    return json({ error: pro ? "Natural voices need Kernel Pro." : "Natural voices are $1.", pay: true, pro }, 402);
  }

  const voice = (host === "B" ? env.TTS_VOICE_B : env.TTS_VOICE_A) || DEFAULTS[host];
  const model = pickModel(env, +body.ch);
  const key = `a:${await sha(`${model}|${voice}|${text}`)}`;
  const hdr = { ...JSON_HEADERS, "X-Tts-Store": env.TTS_KV ? "kv" : "none" };  // whether the line store is bound, for QA

  if (env.TTS_KV) {
    const hit = await env.TTS_KV.get(key);
    if (hit) return new Response(hit, { headers: { ...hdr, "X-Tts-Cache": "hit" } });
  }

  // A subscriber's own count comes first. Whatever is stored already, in either voice, is free.
  if (plan) {
    const hit = await auraHit(env, text, hdr);
    if (hit) return hit;
    const no = await charge(env.TTS_KV, plan, text.length, proCaps(env), now);
    if (no) return json({ error: `${PRO_STOPS[no]} Using the device voice.` }, 429);
    if (uid) await remember(env.TTS_KV, uid, plan);
  }

  const who = token ? `t:${token.slice(0, 12)}` : `u:${uid || "x"}`;
  const over = await spend(env.TTS_KV, who, text.length, capsOf(env), now);

  // ElevenLabs while its budget lasts; past it, or when its plan runs dry, Cloudflare's own
  // Aura voice, so Listen keeps a natural voice instead of dropping to the device one.
  const r = over ? null : await fetch(`https://api.elevenlabs.io/v1/text-to-speech/${voice}/with-timestamps?output_format=mp3_44100_64`, {
    method: "POST",
    headers: { "xi-api-key": env.ELEVENLABS_API_KEY, "Content-Type": "application/json" },
    body: JSON.stringify({ text, model_id: model }),
  });
  if (r?.ok) {
    const out = await r.json();
    const payload = JSON.stringify({ audio: out.audio_base64, words: words(text, out.alignment || out.normalized_alignment) });
    if (env.TTS_KV) await env.TTS_KV.put(key, payload).catch(() => {});  // the line is paid for, so send it even if the store is full
    return new Response(payload, { headers: { ...hdr, "X-Tts-Cache": "miss" } });
  }
  if (!plan) return aura(env, text, who, hdr, over);
  const res = await aura(env, text, who, hdr, null, true);
  if (!res.ok) await charge(env.TTS_KV, plan, -text.length, proCaps(env), now);   // nothing was read, so nothing is used
  return res;
}

/** Cloudflare Workers AI's Aura-2 voice: $0.03 per 1,000 characters, no monthly wall. Stored for
 *  good like the ElevenLabs lines, with its own daily cap per account so one listener can't run up the bill. */
// Aura bills ~2,727 neurons per 1,000 characters, and the Workers free plan gives the whole Cloudflare
// account 10,000 neurons a day, shared with Turing's demo and the other Workers. Past ~3,600 characters
// every AI call on the account fails until 00:00 UTC (2026-11-21: 209 Aura lines spent 56,915 neurons
// and Turing's drawings all failed). So the whole app gets 2,500 characters a day (~6,800 neurons) and
// the rest of the account keeps ~3,000. Raise TTS_AURA_APP_DAILY_CHARS on the Workers Paid plan.
const AURA_APP_DAY = 2500;

const auraKey = async (env, text) => `a:${await sha(`aura-2|${env.TTS_AURA_VOICE || "thalia"}|${text}`)}`;
async function auraHit(env, text, hdr) {
  const hit = env.TTS_KV && await env.TTS_KV.get(await auraKey(env, text));
  return hit ? new Response(hit, { headers: { ...hdr, "X-Tts-Cache": "hit", "X-Tts-Voice": "aura" } }) : null;
}

/** `paid`: the line is already counted on the listener's own plan, so the shared caps don't apply. */
async function aura(env, text, who, hdr, why, paid) {
  const fail = json({ error: why ? `Voice limit reached (${why}). Using the device voice.` : "The voice service did not answer." }, why ? 429 : 502);
  if (!env.AI) return fail;
  const speaker = env.TTS_AURA_VOICE || "thalia";
  const key = await auraKey(env, text), hit = await auraHit(env, text, hdr);
  if (hit) return hit;
  const over = paid ? null : await spend(env.TTS_KV, who, text.length, { month: +env.TTS_AURA_MONTHLY_CHARS || 2000000, day: +env.TTS_AURA_DAILY_CHARS || 60000, all: +env.TTS_AURA_APP_DAILY_CHARS || AURA_APP_DAY }, new Date(), "aura:");
  if (over) return json({ error: `Voice limit reached (${over}). Using the device voice.` }, 429);
  let mp3;
  try {
    const out = await env.AI.run("@cf/deepgram/aura-2-en", { text, speaker, encoding: "mp3", bit_rate: AURA_BPS }, { returnRawResponse: true });
    mp3 = new Uint8Array(await new Response(out.body ?? out).arrayBuffer());
  } catch { return fail; }
  if (!mp3.length) return fail;
  const payload = JSON.stringify({ audio: b64(mp3), words: estWords(text, mp3.length * 8 / AURA_BPS) });
  if (env.TTS_KV) await env.TTS_KV.put(key, payload).catch(() => {});  // the line is paid for, so send it even if the store is full
  return new Response(payload, { headers: { ...hdr, "X-Tts-Cache": "miss", "X-Tts-Voice": "aura" } });
}
const AURA_BPS = 48000;  // constant-bitrate mp3, so bytes give the length in seconds

/** Aura gives no timings; spread the words over the clip by character position. ponytail: close
 *  enough to light the right word; real timings would need a speech-to-text pass. */
export function estWords(text, secs) {
  return [...text.matchAll(/\S+/g)].map(m => ({ i: m.index, n: m[0].length, t: +(secs * m.index / text.length).toFixed(3) }));
}

function b64(bytes) {
  let s = "";
  for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(s);
}

/** Chapter one (index 0) of a book gets the better model, everything else the cheap one. */
export function pickModel(env, ch) {
  const cheap = env.TTS_MODEL || "eleven_flash_v2_5";
  return ch === 0 && env.TTS_MODEL_BEST ? env.TTS_MODEL_BEST : cheap;
}

/** One place for the budget. ~2,500 characters is a chapter; 50,000 a month fits the $5 ElevenLabs plan, 8,000 a day is about three chapters. */
export const capsOf = env => ({ month: +env.TTS_MONTHLY_CHARS || 50000, day: +env.TTS_DAILY_CHARS || 8000 });

/** Charge `chars` against the month and the day. Returns "month" or "day" when a cap is hit, else null.
 *  Without a KV binding there is nothing to count against, so it does not block (the plan itself still caps). */
export async function spend(kv, who, chars, caps, now, pre = "") {
  if (!kv) return null;
  const day = now.toISOString().slice(0, 10), month = day.slice(0, 7);
  const mk = `${pre}m:${month}`, dk = `${pre}d:${who}:${day}`, uk = `${pre}um:${who}:${month}`, ak = `${pre}a:${day}`;
  const [m, d, a] = await Promise.all([kv.get(mk), kv.get(dk), caps.all ? kv.get(ak) : null]).then(r => r.map(v => +v || 0));
  if (m + chars > caps.month) return "month";
  if (d + chars > caps.day) return "day";
  if (caps.all && a + chars > caps.all) return "day";  // the whole app's day, not one account's
  const u = +(await kv.get(uk)) || 0;   // what this account spent this month, for the usage readout
  // KV blocks writes past its daily limit. With no count there is no cap, so stop spending instead of guessing.
  const saved = await Promise.all([kv.put(mk, String(m + chars)), kv.put(dk, String(d + chars), { expirationTtl: 172800 }), kv.put(uk, String(u + chars), { expirationTtl: 3456000 }), caps.all ? kv.put(ak, String(a + chars), { expirationTtl: 172800 }) : null]).then(() => true, () => false);
  if (!saved) return "store";
  return null;
}

// ---- Kernel Pro: an allowance for each subscription ----
// Aura costs $0.03 per 1,000 characters, so 60,000 is at most $1.80 of the $4.24 a monthly plan brings in. The ceiling is
// for all subscribers together (about $48), a guard against abuse or a bug, not a budget anyone should meet.
export const proCaps = env => ({ month: +env.TTS_PRO_CHARS || 60000, trial: +env.TTS_PRO_TRIAL_CHARS || 15000, all: +env.TTS_PRO_TOTAL_CHARS || 1600000 });
const PRO_STOPS = {
  plan: "This month's natural voice is used up. It starts again on the 1st.",
  trial: "The free trial's natural voice is used up.",
  all: "Natural voices are resting until the 1st.",
  store: "The voice service could not keep count.",
};

/** Who a subscription counts as, from Apple's signed and already checked transaction. The original transaction id stays
 *  the same through renewals, Restore, a second device and coming back after a lapse. It is kept only as a hash.
 *  Null without a subscription, and for Apple's sandbox (TestFlight, App Review), where nobody pays: the shared pool. */
export async function planOf(sub) {
  if (!sub?.originalTransactionId || (sub.environment && sub.environment !== "Production")) return null;
  const trial = sub.offerType === 1 || sub.offerDiscountType === "FREE_TRIAL";   // the first one is our only introductory offer
  return { id: (await sha(`sub|${sub.originalTransactionId}`)).slice(0, 32), trial, until: sub.expiresDate };
}

/** The web's subscription link. Off unless subscribers also have somewhere to cancel (Stripe's customer portal). */
export const proLink = env => env.STRIPE_PORTAL_LINK && env.STRIPE_PRO_LINK;

/** An account's live Stripe subscription, from what the webhook wrote, with the same allowance as Apple's. A day's
 *  grace past the period end, for a renewal Stripe has not told us about yet. */
export async function webPlan(kv, uid, now) {
  const id = uid && kv && await kv.get(`stripe:${uid}`);
  const s = id && JSON.parse(await kv.get(`stripesub:${id}`) || "null");
  if (!s || !["active", "trialing"].includes(s.status) || !(s.until + 864e5 > +now)) return null;
  return { id: (await sha(`stripe|${id}`)).slice(0, 32), trial: s.status === "trialing", until: s.until };
}

/** Whether an account has Pro with no Apple proof in the request: subscribed on the web, or in an app (RevenueCat). */
export const hasPro = async (env, uid, now = new Date()) => !!(await webPlan(env.TTS_KV, uid, now) || await proOf(env, uid, now));

/** Summaries and Ask are Pro once the web sells Pro. The apps send Apple's proof with these two from 20.4.0, and it is
 *  checked like a voice line's. A browser puts Origin on every POST and the apps never do; builds up to 20.3.0 check Pro
 *  themselves or have these two free, and send no proof, so they are let through.
 *  ponytail: a script can leave Origin and the proof out; close that once nobody runs those builds. `prove` is only for the tests. */
export async function needsPro(request, env, uid, now, prove = subProof) {
  if (!proLink(env)) return false;
  const sub = request.headers.get("x-kernel-sub"), receipt = request.headers.get("x-kernel-receipt");
  if (!request.headers.get("origin") && !sub && !receipt) return false;
  if (sub && await prove(sub, { bundleId: BUNDLE })) return false;
  if (receipt && await boughtApp(request, "", env)) return false;
  return !await hasPro(env, uid, now);
}

const monthOf = (now, back = 0) => new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - back, 1)).toISOString().slice(0, 7);
const planKey = (plan, month) => `pro:${month}:${plan.id}${plan.trial ? ":t" : ""}`;

/** Characters used: this calendar month on a plan, all of it on a trial (three days, so two months at most). */
export async function planUsed(kv, plan, now) {
  const n = await Promise.all((plan.trial ? [0, 1] : [0]).map(back => kv.get(planKey(plan, monthOf(now, back)))));
  return { now: +n[0] || 0, all: n.reduce((a, b) => a + (+b || 0), 0) };
}

/** Count a line on a subscription. Null, or why not: "plan", "trial", "all" (the ceiling) or "store" (no way to count).
 *  Each count is also its key's metadata, so the ceiling is a listing of the month and no key is shared: KV takes one
 *  write a second per key, and a shared one would push paying listeners to the device voice.
 *  ponytail: KV has no locks, so two devices at the same instant can miss a line of each other's. Durable Objects would not. */
export async function charge(kv, plan, chars, caps, now) {
  if (!kv) return "store";
  const month = monthOf(now);
  try {
    const used = await planUsed(kv, plan, now);
    if (used.all + chars > (plan.trial ? caps.trial : caps.month)) return plan.trial ? "trial" : "plan";
    let total = 0, cursor;
    do {
      const page = await kv.list({ prefix: `pro:${month}:`, cursor });
      for (const k of page.keys) total += k.metadata?.n || 0;
      cursor = page.list_complete ? null : page.cursor;
    } while (cursor);
    if (total + chars > caps.all) {
      console.error(`VOICE CEILING: subscribers used ${total} of ${caps.all} characters in ${month}; natural voices are off for them until the 1st.`);
      const mark = `alert:voice-ceiling:${month}`;   // Pages keeps no logs, so the first time is written down
      if (!await kv.get(mark)) await kv.put(mark, now.toISOString()).catch(() => {});
      return "all";
    }
    const n = used.now + chars, save = () => kv.put(planKey(plan, month), String(n), { metadata: { n }, expirationTtl: 70 * 86400 });
    await save().catch(async () => { await new Promise(r => setTimeout(r, 1100)); await save(); });   // one write a second per key
    return null;
  } catch (e) {
    console.error(`VOICE COUNT not saved: ${e?.message || e}`);
    return "store";
  }
}

/** Which plan an account listens on, so /api/usage can show its count: the apps send that route no proof. Never used to
 *  unlock or to charge. Written only when it changes, gone when the plan runs out or the account is deleted. */
async function remember(kv, uid, plan) {
  try {
    const key = `plan:${uid}`, value = JSON.stringify(plan);
    if (await kv.get(key) !== value) await kv.put(key, value, { expiration: Math.ceil(plan.until / 1000) + 60 });
  } catch {}
}

/** ElevenLabs gives a start time per character; the player wants one per word. */
export function words(text, al) {
  if (!al?.characters?.length) return [];
  const starts = al.character_start_times_seconds;
  const list = [];
  for (const m of text.matchAll(/\S+/g)) {
    const t = starts[Math.min(m.index, starts.length - 1)];
    if (typeof t === "number") list.push({ i: m.index, n: m[0].length, t });
  }
  return list;
}

// App builds up to 1.2.1 sign in through Supabase and send its anon key as `apikey`; a token
// jaybulb-api does not know is looked up there so their daily cap and usage meter work. Drop once nobody runs those builds.
export async function userOf(auth, apikey = null) {
  if (!auth.startsWith("Bearer ")) return null;
  const r = await fetch(`${API}/auth/user`, { headers: { authorization: auth } });
  if (r.ok) return (await r.json()).id || null;
  if (!apikey) return null;
  const sb = await fetch("https://tjsxsqlxjmanwvmywwvw.supabase.co/auth/v1/user", { headers: { authorization: auth, apikey } });
  return sb.ok ? (await sb.json()).id || null : null;
}

// The header alone let any signed-in web user skip the $1, so it only counts for a session that
// app builds up to 1.2.1 hold: a Supabase token that jaybulb-api does not know.
// ponytail: someone who signs up on Supabase directly can still pass this; dropping the old header closes it.
// The App Store price pays for the voices: a signed AppTransaction from a bought copy (new builds),
// or the old header from a build up to 1.2.1.
// Without a subscription, natural voices also open for a copy bought before the app went free, on the shared pool. KERNEL_FREE_SINCE is that cutoff (an ISO date); unset, every bought copy still counts, so
// nothing changes until the App Store price does.
async function boughtApp(request, auth, env = {}) {
  const proof = request.headers.get("x-kernel-receipt");
  if (proof) {
    const app = await appProof(proof, { bundleId: BUNDLE });
    const since = Date.parse(env.KERNEL_FREE_SINCE || "");
    return !!app && (Number.isNaN(since) || app.originalPurchaseDate < since);
  }
  return !!request.headers.get("x-bookrank-app") && await viaApp(auth, request.headers.get("apikey"));
}

export async function viaApp(auth, apikey) {
  if (!auth.startsWith("Bearer ") || !apikey) return false;
  if ((await fetch(`${API}/auth/user`, { headers: { authorization: auth } })).ok) return false;
  return (await fetch("https://tjsxsqlxjmanwvmywwvw.supabase.co/auth/v1/user", { headers: { authorization: auth, apikey } })).ok;
}

export async function sha(s) {
  return [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)))].map(b => b.toString(16).padStart(2, "0")).join("");
}

const JSON_HEADERS = { "Content-Type": "application/json", "Cache-Control": "public, max-age=31536000, immutable" };
function json(body, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}
