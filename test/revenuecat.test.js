// One account has Pro everywhere: subscribed in an app, then listening on the web with no Apple proof. RevenueCat is faked.
import { speak } from '../functions/api/speak.js';
import { onRequestPost as forget } from '../functions/api/forget.js';
import test from 'node:test';
import assert from 'node:assert/strict';

const day = 864e5, NOW = new Date(), later = n => new Date(+NOW + n * day);
const SUB = { originalTransactionId: '1', environment: 'Production', expiresDate: +NOW + 30 * day };

function world(vars = {}) {
  const m = new Map(), w = { m, calls: [], until: SUB.expiresDate, down: false };
  const kv = {
    get: async k => m.get(k)?.v ?? null,
    put: async (k, v, o = {}) => { m.set(k, { v, metadata: o.metadata }); },
    delete: async k => { m.delete(k); },
    list: async ({ prefix }) => ({ keys: [...m].filter(([k]) => k.startsWith(prefix)).map(([name, x]) => ({ name, metadata: x.metadata })), list_complete: true }),
  };
  const env = { TTS_KV: kv, ELEVENLABS_API_KEY: 'x', STRIPE_PAYMENT_LINK: 'x', REVENUECAT_KEY: 'sk', ...vars };
  globalThis.fetch = async (url, o = {}) => {
    url = String(url);
    if (url.includes('elevenlabs')) return Response.json({ audio_base64: 'AA==', alignment: null });
    if (url.includes('revenuecat')) {
      w.calls.push(`${o.method || 'GET'} ${url.split('/v1')[1]}`);
      if (o.method === 'POST') w.sent = JSON.parse(o.body);
      if (w.down) return new Response('', { status: 500 });
      const product = 'com.heyitsmejosh.spine.pro.monthly';
      return Response.json({ subscriber: { entitlements: w.until ? { pro: { expires_date: new Date(w.until).toISOString(), product_identifier: product } } : {}, subscriptions: { [product]: { period_type: 'normal' } } } });
    }
    if (url.includes('/rest/')) return Response.json([]);
    return Response.json({ id: new Headers(o.headers).get('authorization').replace('Bearer ', '') });
  };
  let line = 0;
  w.say = async (who, sub, now = NOW) => (await speak({ env, request: new Request('https://k/api/speak', { method: 'POST',
    headers: { authorization: `Bearer ${who}`, ...(sub && { 'x-kernel-sub': 'signed' }) }, body: JSON.stringify({ text: `${++line} `.padEnd(100, 'a') }) }) },
  { now, prove: async () => sub })).status;
  w.forget = who => forget({ env, request: new Request('https://k/api/forget', { method: 'POST', headers: { authorization: `Bearer ${who}` } }) });
  return w;
}

test('subscribed in the app, Pro on the web, on one count', async () => {
  const w = world({ TTS_PRO_CHARS: '300' });
  assert.equal(await w.say('ann', null), 402);   // not linked yet, and RevenueCat is not asked
  assert.deepEqual(w.calls, []);
  assert.equal(await w.say('ann', SUB), 200);
  assert.deepEqual(w.sent, { app_user_id: 'ann', fetch_token: 'signed' });
  assert.equal(await w.say('ann', SUB), 200);
  assert.equal(await w.say('ann', null), 200);
  assert.equal(await w.say('ann', null), 429);   // the app's lines and the web's share the plan
  assert.deepEqual(w.calls, ['POST /receipts']);
  assert.equal(await w.say('bob', null), 402);
});

test('a renewal carries on, a refund stops within a day', async () => {
  const w = world();
  await w.say('ann', SUB);
  w.until = +later(60);
  assert.equal(await w.say('ann', null, later(31)), 200);
  w.until = 0;
  assert.equal(await w.say('ann', null, later(33)), 402);
  const asked = w.calls.length;
  assert.equal(await w.say('ann', null, later(33)), 402);
  assert.equal(w.calls.length, asked);
});

test('while RevenueCat is down, only the paid period counts', async () => {
  const w = world();
  await w.say('ann', SUB); w.down = true;
  assert.equal(await w.say('ann', null, later(2)), 200);
  assert.equal(await w.say('ann', null, later(31)), 402);
});

test('no key, or a sandbox purchase, sends nothing', async () => {
  const off = world({ REVENUECAT_KEY: '' });
  assert.equal(await off.say('ann', SUB), 200);
  assert.equal(await off.say('ann', null), 402);
  assert.deepEqual(off.calls, []);
  const w = world();
  assert.equal(await w.say('rev', { ...SUB, environment: 'Sandbox' }), 200);
  assert.deepEqual(w.calls, []);
});

test('deleting an account deletes it at RevenueCat', async () => {
  const w = world();
  await w.forget('bob');
  assert.deepEqual(w.calls, []);
  await w.say('ann', SUB); await w.forget('ann');
  assert.equal(w.calls.at(-1), 'DELETE /subscribers/ann');
  assert.ok(!w.m.has('rc:ann'));
});
