// Kernel Pro on the web: the Stripe webhook's events, and what they open.
import { onRequest as hook } from '../functions/api/stripe-webhook.js';
import { webPlan, proLink, needsPro } from '../functions/api/speak.js';
import test from 'node:test';
import assert from 'node:assert/strict';

const NOW = new Date('2027-01-05T00:00:00Z'), end = +NOW / 1000 + 30 * 86400;
function world() {
  const m = new Map(), kv = { get: async k => m.get(k) ?? null, put: async (k, v) => { m.set(k, v); } };
  const send = async (type, object, created = 100) => {
    const body = JSON.stringify({ type, created, data: { object } }), t = Math.floor(Date.now() / 1000);
    const key = await crypto.subtle.importKey('raw', new TextEncoder().encode('whsec'), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
    const v1 = Buffer.from(await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(`${t}.${body}`))).toString('hex');
    const request = new Request('https://k/api/stripe-webhook', { method: 'POST', headers: { 'stripe-signature': `t=${t},v1=${v1}` }, body });
    assert.equal((await hook({ request, env: { TTS_KV: kv, STRIPE_WEBHOOK_SECRET: 'whsec' } })).status, 200);
  };
  return { m, kv, send };
}
const checkout = { mode: 'subscription', subscription: 'sub_1', client_reference_id: 'ann', payment_status: 'no_payment_required' };
const sub = status => ({ id: 'sub_1', status, items: { data: [{ current_period_end: end }] } });

test('a subscription opens Pro and never counts as the $1', async () => {
  const w = world();
  await w.send('customer.subscription.created', sub('trialing'));
  await w.send('checkout.session.completed', checkout);
  assert.equal((await webPlan(w.kv, 'ann', NOW)).trial, true);
  assert.ok(!w.m.has('paid:ann'));
  assert.equal(await webPlan(w.kv, 'bob', NOW), null);
});

test('it ends when cancelled or run out, and late events do not bring it back', async () => {
  const w = world();
  await w.send('checkout.session.completed', checkout);
  await w.send('customer.subscription.updated', sub('active'));
  await w.send('customer.subscription.created', sub('incomplete'));   // same second, delivered late
  assert.equal((await webPlan(w.kv, 'ann', NOW)).trial, false);
  assert.equal(await webPlan(w.kv, 'ann', new Date((end + 2 * 86400) * 1000)), null);
  await w.send('customer.subscription.deleted', sub('canceled'), 200);
  await w.send('customer.subscription.updated', sub('active'), 150);
  assert.equal(await webPlan(w.kv, 'ann', NOW), null);
});

test('summaries and Ask need Pro on the web once it is sold, and never stop the apps', async () => {
  const w = world(), env = { TTS_KV: w.kv, STRIPE_PRO_LINK: 'x', STRIPE_PORTAL_LINK: 'y' };
  const web = new Request('https://k/api/ask', { method: 'POST', headers: { origin: 'https://k' } }), app = new Request('https://k/api/ask', { method: 'POST' });
  assert.equal(await needsPro(web, { TTS_KV: w.kv }, 'ann', NOW), false);   // not sold yet
  assert.equal(await needsPro(web, env, 'ann', NOW), true);
  assert.equal(await needsPro(app, env, 'ann', NOW), false);
  await w.send('customer.subscription.created', sub('active'));
  await w.send('checkout.session.completed', checkout);
  assert.equal(await needsPro(web, env, 'ann', NOW), false);
});

test('proof an app sends with summaries and Ask is checked', async () => {
  const w = world(), env = { TTS_KV: w.kv, STRIPE_PRO_LINK: 'x', STRIPE_PORTAL_LINK: 'y' };
  const app = headers => new Request('https://k/api/ask', { method: 'POST', headers }), prove = async jws => jws === 'good' ? {} : null;
  assert.equal(await needsPro(app({ 'x-kernel-sub': 'good' }), env, 'ann', NOW, prove), false);
  assert.equal(await needsPro(app({ 'x-kernel-sub': 'bad' }), env, 'ann', NOW, prove), true);
  assert.equal(await needsPro(app({ 'x-kernel-receipt': 'bad' }), env, 'ann', NOW, prove), true);
  assert.equal(await needsPro(app({ 'x-kernel-sub': 'bad' }), { TTS_KV: w.kv }, 'ann', NOW, prove), false);   // not sold yet
  await w.send('customer.subscription.created', sub('active'));
  await w.send('checkout.session.completed', checkout);
  assert.equal(await needsPro(app({ 'x-kernel-receipt': 'bad' }), env, 'ann', NOW, prove), false);   // subscribed on the web, using the app
});

test('no subscription is sold without a way to cancel it', () => {
  assert.ok(!proLink({ STRIPE_PRO_LINK: 'x' }));
  assert.equal(proLink({ STRIPE_PRO_LINK: 'x', STRIPE_PORTAL_LINK: 'y' }), 'x');
});
