// One account has Pro everywhere. An app proves its subscription with Apple's signed transaction (apple.js); the first
// time an account does, that transaction goes to RevenueCat under the account's id. After that the same account has Pro
// where there is no Apple proof to send, like the web. RevenueCat follows renewals and refunds.
// Env: REVENUECAT_KEY, the project's secret API key (version 1). Unset, nothing is sent and nothing here unlocks.
// KV: rc:<uid> holds { id, trial, until, at }: the plan the account counts as (planOf in speak.js) and when it was last checked.
const RC = "https://api.revenuecat.com/v1";
const HOUR = 36e5, DAY = 24 * HOUR;

const call = (env, path, o = {}) => fetch(`${RC}${path}`, { ...o, signal: AbortSignal.timeout(3000), headers: { Authorization: `Bearer ${env.REVENUECAT_KEY}`, "Content-Type": "application/json", ...o.headers } });
const linkOf = async (env, uid) => JSON.parse(await env.TTS_KV.get(`rc:${uid}`) || "null");
const save = (env, uid, plan, now) => env.TTS_KV.put(`rc:${uid}`, JSON.stringify({ ...plan, at: +now })).catch(() => {});

/** Tell RevenueCat which account a checked subscription belongs to: once, then again after each renewal. */
export async function linkPro(env, uid, plan, jws, now) {
  if (!env.REVENUECAT_KEY || !env.TTS_KV) return;
  try {
    const link = await linkOf(env, uid);
    if (link?.id === plan.id && link.until > plan.until - 1000) return;   // RevenueCat's dates have no milliseconds
    const r = await call(env, "/receipts", { method: "POST", headers: { "X-Platform": "ios" }, body: JSON.stringify({ app_user_id: uid, fetch_token: jws }) });
    if (r.ok) await save(env, uid, plan, now);
    else console.error(`REVENUECAT did not take a subscription: ${r.status}`);
  } catch (e) { console.error(`REVENUECAT did not answer: ${e?.message || e}`); }
}

/** The account's plan with no Apple proof in the request, or null. RevenueCat is asked once a day, at the end of the
 *  period, and once an hour after a lapse. While it is down, a period already paid for still counts. */
export async function proOf(env, uid, now) {
  if (!env.REVENUECAT_KEY || !env.TTS_KV) return null;
  let live = null;
  try {
    const link = await linkOf(env, uid);
    if (!link) return null;
    const { at, ...plan } = link;
    live = plan.until > now ? plan : null;
    if (now - at < (plan.until ? DAY : HOUR) && (live || !plan.until)) return live;
    const r = await call(env, `/subscribers/${encodeURIComponent(uid)}`);
    if (!r.ok) return live;
    const { subscriber } = await r.json(), pro = subscriber.entitlements?.pro, until = Date.parse(pro?.expires_date) || 0;
    const next = { id: plan.id, trial: subscriber.subscriptions?.[pro?.product_identifier]?.period_type === "trial", until: until > now ? until : 0 };
    await save(env, uid, next, now);
    return next.until ? next : null;
  } catch { return live; }
}

/** The account is being deleted: RevenueCat drops it too. */
export async function forgetPro(env, uid) {
  if (!env.REVENUECAT_KEY) return;
  try {
    if (!await linkOf(env, uid)) return;
    const r = await call(env, `/subscribers/${encodeURIComponent(uid)}`, { method: "DELETE" });
    if (!r.ok) console.error(`REVENUECAT did not delete an account: ${r.status}`);
  } catch (e) { console.error(`REVENUECAT did not delete an account: ${e?.message || e}`); }
}
