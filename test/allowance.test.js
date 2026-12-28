// Each Kernel Pro subscription's own voice allowance, through the real route: signed transactions from the throwaway
// Apple chain in fixtures, a KV that lists with metadata in pages, and ElevenLabs and Aura faked.
import { speak, proCaps, planOf, charge } from '../functions/api/speak.js';
import { onRequest as usage } from '../functions/api/usage.js';
import { onRequestPost as forget } from '../functions/api/forget.js';
import { subProof } from '../functions/api/apple.js';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

const fx = n => readFileSync(new URL(`./fixtures/apple/${n}`, import.meta.url), 'utf8').trim();
const chain = ['leaf.b64', 'mid.b64', 'root.b64'].map(fx), der = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
const root = Buffer.from(await crypto.subtle.digest('SHA-256', der(chain[2]))).toString('hex');
const key = await crypto.subtle.importKey('pkcs8', der(fx('leaf.p8').replace(/-----[^-]+-----|\s/g, '')), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']);
const u = o => Buffer.from(JSON.stringify(o)).toString('base64url');
const day = 864e5, NOW = new Date();
const proof = async (original, o = {}) => {
  const head = `${u({ alg: 'ES256', x5c: chain })}.${u({ bundleId: 'com.heyitsmejosh.spine', productId: 'com.heyitsmejosh.spine.pro.monthly', environment: 'Production', originalTransactionId: original, transactionId: `${Math.random()}`, expiresDate: +NOW + 40 * day, ...o })}`;
  return `${head}.${Buffer.from(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, new TextEncoder().encode(head))).toString('base64url')}`;
};
const TRIAL = { offerType: 1, offerDiscountType: 'FREE_TRIAL' };

function world(vars = {}) {
  const m = new Map(), w = { m, eleven: 0, aura: 0, dead: false, block: () => false };
  const kv = {
    get: async k => m.get(k)?.v ?? null,
    put: async (k, v, o = {}) => { if (w.block(k)) throw new Error('KV PUT failed: 429'); m.set(k, { v, metadata: o.metadata }); },
    list: async ({ prefix, cursor }) => {   // two keys a page, so paging is exercised
      const all = [...m].filter(([k]) => k.startsWith(prefix)).map(([name, x]) => ({ name, metadata: x.metadata })), at = +cursor || 0;
      return { keys: all.slice(at, at + 2), list_complete: at + 2 >= all.length, cursor: String(at + 2) };
    },
  };
  const env = { TTS_KV: kv, ELEVENLABS_API_KEY: 'x', STRIPE_PAYMENT_LINK: 'x', TTS_MONTHLY_CHARS: '1', KERNEL_FREE_SINCE: '2026-12-01', ...vars,
    AI: { run: async () => { if (w.dead) throw new Error('down'); w.aura++; return new Response(new Uint8Array(6000)); } } };
  globalThis.fetch = async (url, o) => {
    if (String(url).includes('elevenlabs')) { w.eleven++; return w.dead ? new Response('', { status: 500 }) : Response.json({ audio_base64: 'AA==', alignment: null }); }
    const id = (new Headers(o?.headers).get('authorization') || '').replace('Bearer ', '');
    return id ? Response.json({ id }) : new Response('', { status: 401 });
  };
  let line = 0;
  w.say = async (who, sub, { text, now = NOW, n = 100 } = {}) => {
    text ??= `${++line} `.padEnd(n, 'a');
    const headers = { authorization: `Bearer ${who}`, ...(sub && { 'x-kernel-sub': sub }) };
    return speak({ request: new Request('https://k/api/speak', { method: 'POST', headers, body: JSON.stringify({ text, host: 'A' }) }), env }, { now, prove: (j, o) => subProof(j, { ...o, root, now: +now }) });
  };
  w.left = async who => { const r = await (await usage({ request: new Request('https://k/api/usage', { headers: { authorization: `Bearer ${who}` } }), env })).json(); return { ...r, room: Math.min(r.caps.month - r.app.month, r.caps.day - r.you.day) }; };
  w.env = env; w.kv = kv;
  return w;
}
const quiet = async f => { const real = console.error, said = []; console.error = s => said.push(s); try { await f(); } finally { console.error = real; } return said; };

test('the numbers', () => assert.deepEqual(proCaps({}), { month: 60000, trial: 15000, all: 1600000 }));

test('two subscribers do not affect each other', async () => {
  const w = world({ TTS_PRO_CHARS: '200' }), a = await proof('1'), b = await proof('2');
  assert.equal((await w.say('ann', a)).status, 200);
  assert.equal((await w.say('ann', a)).status, 200);
  assert.equal((await w.say('ann', a)).status, 429);
  assert.equal((await w.say('bob', b)).status, 200);
  assert.equal((await w.left('ann')).room, 0);
  assert.equal((await w.left('bob')).room, 100);
});

test('a second device, a restore and another account share the count', async () => {
  const w = world({ TTS_PRO_CHARS: '200' });
  await w.say('ann', await proof('1'));
  await w.say('ann2', await proof('1'));
  assert.equal((await w.say('ann', await proof('1'))).status, 429);
  assert.equal((await w.left('ann')).room, 0);
});

test('a stored line is free, even with nothing left', async () => {
  const w = world({ TTS_PRO_CHARS: '100' }), a = await proof('1'), text = 'x'.repeat(100);
  assert.equal((await w.say('ann', a, { text })).status, 200);
  const again = await w.say('ann', a, { text });
  assert.equal(again.headers.get('x-tts-cache'), 'hit');
  assert.equal((await w.left('ann')).you.month, 100);
});

test('a trial gets its own smaller total, across a month end, and paying starts fresh', async () => {
  const w = world({ TTS_PRO_TRIAL_CHARS: '200', TTS_PRO_CHARS: '300' }), end = new Date('2027-01-31T23:00:00Z'), next = new Date('2027-02-01T01:00:00Z');
  const t = await proof('1', { ...TRIAL, expiresDate: +next + day }), paid = await proof('1', { expiresDate: +next + 30 * day });
  assert.equal((await w.say('ann', t, { now: end })).status, 200);
  assert.equal((await w.say('ann', t, { now: next })).status, 200);
  assert.equal((await w.say('ann', t, { now: next })).status, 429);
  for (let i = 0; i < 3; i++) assert.equal((await w.say('ann', paid, { now: next })).status, 200);
  assert.equal((await w.say('ann', paid, { now: next })).status, 429);
});

test('a renewal in the same month keeps the count, a new month starts a new one', async () => {
  const w = world({ TTS_PRO_CHARS: '100' }), jan = new Date('2027-01-05T00:00:00Z'), feb = new Date('2027-02-05T00:00:00Z');
  await w.say('ann', await proof('1', { expiresDate: +jan + day }), { now: jan });
  assert.equal((await w.say('ann', await proof('1', { expiresDate: +jan + 31 * day }), { now: jan })).status, 429);
  assert.equal((await w.say('ann', await proof('1', { expiresDate: +feb + 31 * day }), { now: feb })).status, 200);
});

test('a lapsed, refunded or tampered plan is not a plan', async () => {
  const w = world(), good = await proof('1'), [h, p, s] = good.split('.');
  const forged = `${h}.${u({ ...JSON.parse(Buffer.from(p, 'base64url')), originalTransactionId: '9' })}.${s}`;
  for (const bad of [await proof('1', { expiresDate: +NOW - 1 }), await proof('1', { revocationDate: +NOW - day }), forged, 'junk']) assert.equal((await w.say('ann', bad)).status, 402);
  assert.equal([...w.m.keys()].length, 0);
});

test('the ceiling stops every subscriber, says so and leaves a mark', async () => {
  const w = world({ TTS_PRO_TOTAL_CHARS: '500' });
  for (const id of ['1', '2', '3', '4', '5']) assert.equal((await w.say(`u${id}`, await proof(id))).status, 200);   // three pages of keys
  const said = await quiet(async () => assert.equal((await w.say('u6', await proof('6'))).status, 429));
  assert.match(said[0], /VOICE CEILING: subscribers used 500 of 500/);
  assert.ok([...w.m.keys()].some(k => k.startsWith('alert:voice-ceiling:')));
});

test('a count that cannot be saved means the device voice, and nothing is bought', async () => {
  const w = world(), a = await proof('1');
  w.block = k => k.startsWith('pro:');
  const said = await quiet(async () => assert.equal((await w.say('ann', a)).status, 429));
  assert.match(said[0], /VOICE COUNT not saved/);
  assert.equal(w.eleven + w.aura, 0);
  assert.equal(await charge(null, await planOf({ originalTransactionId: '1' }), 1, proCaps({}), NOW), 'store');
});

test('one refused write is tried again', async () => {
  const w = world(); let n = 0;
  w.block = k => k.startsWith('pro:') && n++ === 0;
  assert.equal((await w.say('ann', await proof('1'))).status, 200);
});

test('a line no service could read is given back', async () => {
  const w = world(), a = await proof('1');
  await w.say('ann', a); w.dead = true;
  assert.equal((await w.say('ann', a)).status, 502);
  assert.equal((await w.left('ann')).you.month, 100);
});

test('ElevenLabs keeps its own month, then subscribers go to Aura past the shared caps', async () => {
  const w = world({ TTS_MONTHLY_CHARS: '100', TTS_AURA_APP_DAILY_CHARS: '1' }), a = await proof('1');
  assert.equal((await w.say('ann', a)).headers.get('x-tts-voice'), null);
  const second = await w.say('ann', a), body = await second.json();
  assert.equal(second.headers.get('x-tts-voice'), 'aura');
  assert.ok(body.audio && body.words.every(x => 'i' in x && 'n' in x && 't' in x));   // the shape the app decodes
  assert.deepEqual([w.eleven, w.aura], [1, 1]);
  assert.ok(![...w.m.keys()].some(k => k.startsWith('aura:')));
});

test('people without a subscription stay on the shared pool and its caps', async () => {
  const w = world({ TTS_AURA_APP_DAILY_CHARS: '150' });
  await w.kv.put('paid:early', '1');
  assert.equal((await w.say('early', null)).status, 200);
  assert.equal((await w.say('early', null)).status, 429);
  assert.equal((await w.say('ann', await proof('1'))).status, 200);   // and can't touch a subscriber's
  assert.ok(![...w.m.keys()].some(k => k.startsWith('plan:early')));
  assert.equal((await w.left('early')).caps.day, 8000);
});

// RevenueCat faked: it files what the app sends and answers with the `pro` entitlement.
function cat(w, ends = +NOW + 40 * day) {
  const c = { calls: [], who: new Set(), ends }, next = globalThis.fetch;
  globalThis.fetch = async (url, o = {}) => {
    if (!String(url).startsWith('https://api.revenuecat.com/')) return next(url, o);
    const method = o.method || 'GET', id = String(url).split('/').pop(), key = new Headers(o.headers).get('authorization');
    c.calls.push(`${method} ${key}`);
    if (method === 'POST') { c.who.add(JSON.parse(o.body).app_user_id); return Response.json({}); }
    if (method === 'DELETE') { c.who.delete(id); return Response.json({}); }
    const product_identifier = 'com.heyitsmejosh.spine.pro.monthly';
    return Response.json({ subscriber: { entitlements: c.who.has(id) ? { pro: { expires_date: new Date(c.ends).toISOString(), product_identifier } } : {}, subscriptions: { [product_identifier]: { period_type: 'normal' } } } });
  };
  return c;
}
const RC = { REVENUECAT_APPLE_KEY: 'pub', REVENUECAT_SECRET_KEY: 'sec' };

test('Pro bought in an app opens the web on the same account, on one count', async () => {
  const w = world({ ...RC, TTS_PRO_CHARS: '300' }), c = cat(w), a = await proof('1');
  assert.equal((await w.say('ann', null)).status, 402);
  assert.equal(c.calls.length, 0);   // an account that never subscribed is not sent
  assert.equal((await w.say('ann', a)).status, 200);
  assert.equal((await w.say('ann', a)).status, 200);
  assert.deepEqual(c.calls, ['POST Bearer pub']);   // filed once, not on every line
  assert.equal((await w.say('ann', null)).status, 200);
  assert.equal((await w.say('ann', null)).status, 429);
  assert.equal((await w.say('bob', null)).status, 402);
  c.ends = +NOW - 1;
  assert.equal((await w.say('ann', null)).status, 402);   // lapsed
});

test('deleting the account deletes it at RevenueCat too', async () => {
  const w = world(RC), c = cat(w);
  await w.say('ann', await proof('1'));
  await forget({ request: new Request('https://k/api/forget', { method: 'POST', headers: { authorization: 'Bearer ann' } }), env: { ...w.env, TTS_KV: { ...w.kv, delete: async k => w.m.delete(k) } } });
  assert.equal(c.calls.at(-1), 'DELETE Bearer sec');
  assert.ok(!c.who.has('ann') && !w.m.has('rc:ann'));
});

test('RevenueCat is never called until both keys are set', async () => {
  const w = world({ REVENUECAT_APPLE_KEY: 'pub' }), c = cat(w);
  assert.equal((await w.say('ann', await proof('1'))).status, 200);
  assert.equal((await w.say('ann', null)).status, 402);
  assert.equal(c.calls.length, 0);
});

test("Apple's sandbox gets natural voices from the shared pool", async () => {
  const w = world(), s = await proof('1', { environment: 'Sandbox' });
  assert.equal((await w.say('rev', s)).status, 200);
  assert.ok(![...w.m.keys()].some(k => k.startsWith('pro:')));
});
