// One account, Pro everywhere. The apps already send Apple's signed subscription with a signed-in account; once it is
// checked, it is filed at RevenueCat under that account's id, and the web asks RevenueCat whether the account has `pro`.
// Off until both keys are set on the Pages project: REVENUECAT_APPLE_KEY (the public Apple key) and REVENUECAT_SECRET_KEY,
// which deletes the customer again when the account goes. The privacy policy has to name RevenueCat before they are set.
// Only accounts that subscribed in an app are ever sent. TTS_KV `rc:<uid>` marks them: "<plan id>:<expiry>".
const API = "https://api.revenuecat.com/v1";
const on = env => !!(env.REVENUECAT_APPLE_KEY && env.REVENUECAT_SECRET_KEY && env.TTS_KV);
const call = (path, key, o = {}) => fetch(`${API}${path}`, { ...o, headers: { authorization: `Bearer ${key}`, "content-type": "application/json", ...o.headers }, signal: AbortSignal.timeout(3000) });

/** File a checked subscription under this account. Sent once, and again only when it renews. A miss is tried on the next line. */
export async function link(env, uid, plan, jws) {
  if (!on(env)) return;
  try {
    const key = `rc:${uid}`, value = `${plan.id}:${plan.until}`;
    if (await env.TTS_KV.get(key) === value) return;
    const r = await call("/receipts", env.REVENUECAT_APPLE_KEY, { method: "POST", headers: { "x-platform": "ios" }, body: JSON.stringify({ app_user_id: uid, fetch_token: jws }) });
    if (r.ok) await env.TTS_KV.put(key, value);
  } catch {}
}

/** The account's plan when no app sent proof, or null. The id is the app's own, so both count against one allowance. */
export async function linkedPlan(env, uid, now) {
  if (!on(env)) return null;
  try {
    const mark = await env.TTS_KV.get(`rc:${uid}`);
    if (!mark) return null;
    const r = await call(`/subscribers/${encodeURIComponent(uid)}`, env.REVENUECAT_APPLE_KEY);
    if (!r.ok) return null;
    const { subscriber } = await r.json(), pro = subscriber?.entitlements?.pro;
    const until = Date.parse(pro?.grace_period_expires_date || pro?.expires_date || "");
    if (!(until > now)) return null;
    return { id: mark.split(":")[0], trial: subscriber.subscriptions?.[pro.product_identifier]?.period_type === "trial", until };
  } catch { return null; }
}

/** Delete the customer at RevenueCat, for an account that is being deleted. */
export async function unlink(env, uid) {
  if (!on(env)) return;
  try {
    if (await env.TTS_KV.get(`rc:${uid}`)) await call(`/subscribers/${encodeURIComponent(uid)}`, env.REVENUECAT_SECRET_KEY, { method: "DELETE" });
  } catch {}
}
