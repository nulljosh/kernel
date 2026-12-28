import { words, spend, pickModel, capsOf, viaApp } from '../functions/api/speak.js';
import { sigOk } from '../functions/api/stripe-webhook.js';
import assert from 'node:assert/strict';
const text = 'Hi there you';
const al = { characters: [...text], character_start_times_seconds: [...text].map((_, i) => i * 0.1) };
assert.deepEqual(words(text, al), [{ i: 0, n: 2, t: 0 }, { i: 3, n: 5, t: 0.30000000000000004 }, { i: 9, n: 3, t: 0.9 }]);
assert.deepEqual(words(text, null), []);
const kv = (() => { const m = new Map(); return { get: async k => m.get(k) ?? null, put: async (k, v) => { m.set(k, v); } }; })();
const caps = { month: 100, day: 40 }, day1 = new Date('2026-10-02T12:00:00Z'), day2 = new Date('2026-10-03T12:00:00Z');
assert.equal(await spend(null, 'u:a', 999, caps, day1), null);        // no KV: never blocks
assert.equal(await spend(kv, 'u:a', 30, caps, day1), null);
assert.equal(await spend(kv, 'u:a', 20, caps, day1), 'day');            // 50 > the day's 40
assert.equal(await spend(kv, 'u:b', 40, caps, day1), null);             // another account has its own day
assert.equal(await spend(kv, 'u:c', 31, caps, day1), 'month');          // 30+40+31 > 100 for the app
assert.equal(await spend(kv, 'u:a', 30, caps, day2), null);             // a new day resets the account
assert.equal(pickModel({}, 0), 'eleven_flash_v2_5');
assert.equal(pickModel({ TTS_MODEL_BEST: 'best' }, 0), 'best');
assert.equal(pickModel({ TTS_MODEL_BEST: 'best' }, 3), 'eleven_flash_v2_5');
const sign = async (body, secret, t) => { const k = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']); return [...new Uint8Array(await crypto.subtle.sign('HMAC', k, new TextEncoder().encode(`${t}.${body}`)))].map(b => b.toString(16).padStart(2, '0')).join(''); };
const mac = await sign('{}', 'whsec_x', 1000);
assert.equal(await sigOk('{}', `t=1000,v1=${mac}`, 'whsec_x', 1100), true);   // good signature
assert.equal(await sigOk('{"a":1}', `t=1000,v1=${mac}`, 'whsec_x', 1100), false); // body changed
assert.equal(await sigOk('{}', `t=1000,v1=${mac}`, 'whsec_y', 1100), false);  // wrong secret
assert.equal(await sigOk('{}', `t=1000,v1=${mac}`, 'whsec_x', 2000), false);  // stale
assert.equal(await sigOk('{}', '', 'whsec_x', 1100), false);                  // no header
assert.deepEqual(capsOf({}), { month: 50000, day: 8000 });
assert.deepEqual(capsOf({ TTS_MONTHLY_CHARS: '100', TTS_DAILY_CHARS: '10' }), { month: 100, day: 10 });
assert.equal(await kv.get('um:u:a:2026-10'), '60');                    // the account's month: 30 + 30 across day1 and day2
// The app header only counts for a Supabase session spark-api does not know (a web session cannot claim it).
const realFetch = globalThis.fetch;
globalThis.fetch = async url => ({ ok: String(url).includes('jaybulb') ? spark : supa });
let spark = true, supa = true;
assert.equal(await viaApp('Bearer web', 'anon'), false);                // signed in on the web: no free voices
spark = false;
assert.equal(await viaApp('Bearer app', 'anon'), true);                 // the installed app's Supabase session
assert.equal(await viaApp('Bearer app', null), false);                  // no apikey: not the app
supa = false;
assert.equal(await viaApp('Bearer junk', 'anon'), false);               // known to neither
globalThis.fetch = realFetch;
console.log('speak ok');

// A web subscription opens while it is live and closes when it ends; the $1 flag is never set by one.
import { onRequest as hook, webSub } from '../functions/api/stripe-webhook.js';
const kv3 = { m: new Map(), async get(k) { return this.m.get(k) ?? null; }, async put(k, v) { this.m.set(k, v); } };
const send = async (type, object) => {
  const body = JSON.stringify({ type, data: { object } }), t = Math.floor(Date.now() / 1000);
  const request = new Request('https://k/api/stripe-webhook', { method: 'POST', body, headers: { 'stripe-signature': `t=${t},v1=${await sign(body, 'whsec_x', t)}` } });
  assert.equal((await hook({ request, env: { STRIPE_WEBHOOK_SECRET: 'whsec_x', TTS_KV: kv3 } })).status, 200);
};
const bought = { mode: 'subscription', subscription: 'sub_1', client_reference_id: 'me', payment_status: 'no_payment_required' };
await send('checkout.session.completed', bought);
assert.equal((await webSub(kv3, 'me')).offerDiscountType, 'FREE_TRIAL');
assert.equal(await kv3.get('paid:me'), null);
await send('customer.subscription.updated', { id: 'sub_1', status: 'active' });
assert.equal((await webSub(kv3, 'me')).offerDiscountType, undefined);
await send('customer.subscription.deleted', { id: 'sub_1', status: 'canceled' });
assert.equal(await webSub(kv3, 'me'), null);
await send('checkout.session.completed', bought);                        // Stripe sending it again
assert.equal(await webSub(kv3, 'me'), null);
await send('checkout.session.completed', { ...bought, subscription: 'sub_2', payment_status: 'paid' });
await send('customer.subscription.deleted', { id: 'sub_1' });            // the old one, late
assert.equal((await webSub(kv3, 'me')).originalTransactionId, 'sub_2');
await send('checkout.session.completed', { mode: 'payment', client_reference_id: 'once', payment_status: 'paid' });
assert.equal(await kv3.get('paid:once'), '1');
console.log('web subscription ok');

import { estWords } from '../functions/api/speak.js';
const ew = estWords('one two three', 13);
assert.deepEqual(ew.map(w => [w.i, w.n]), [[0, 3], [4, 3], [8, 5]]);
assert.ok(ew[0].t === 0 && ew[1].t < ew[2].t && ew[2].t < 13);
const kv2 = { m: new Map(), async get(k) { return this.m.get(k) ?? null; }, async put(k, v) { this.m.set(k, v); } };
assert.equal(await spend(kv2, 'u:a', 50, { month: 100, day: 50 }, day1), null);
assert.equal(await spend(kv2, 'u:a', 10, { month: 100, day: 50 }, day1), 'day');                  // the ElevenLabs day is spent
assert.equal(await spend(kv2, 'u:a', 10, { month: 100, day: 50 }, day1, 'aura:'), null);         // the Aura budget is its own
console.log('aura ok');
