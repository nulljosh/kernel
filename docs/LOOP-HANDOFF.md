# Kernel loop handoff (2026-11-29, afternoon)

## What the loop is

The loop is about getting Kernel Pro and the rest of the paid-to-free plan through review and live, one app at a time. Joshua's plan for six apps (Kernel, Epiphany, Patois, Machaon, Talli, Melete) is a free tier with monthly subscriptions: StoreKit on iPhone and Mac, Stripe on the web. The loop works through that queue in order and reports back in plain English.

The earlier library work (chapter completeness for the summaries) is parked. Its notes are in git history under the 2026-11-23 handoff.

## Where things stand

- Kernel 20.1.0 with Kernel Pro is WAITING_FOR_REVIEW in App Store Connect, submitted with both subscriptions and their group. Build bump is committed in da93345.
- Review notes tell the reviewer where Pro lives: sign in, Account, Listening, Kernel Pro.
- Kernel Pro products: monthly $4.99, yearly $39.99, three-day trial, every territory except China.
- The server accepts a live subscription (commit 809abcd). It is not deployed yet, and KERNEL_FREE_SINCE is not set yet.
- Epiphany: the Pro subscription products exist in App Store Connect (monthly $1.99, yearly $14.99, 7-day trial). A paywall review screenshot and a submission are still needed.
- Patois, Machaon, Talli and Melete: not started.
- Session usage was 82% when this was written. The loop is paused and resumes after the 00:39 reset.

## Next, in order

1. Epiphany: make the paywall review screenshot, attach it to the subscriptions, submit.
2. Patois, then Machaon, Talli and Melete: same pattern, one at a time, each with its own plans in App Store Connect.
3. Once Kernel is approved: deploy the server (functions/api/speak.js and apple.js), set KERNEL_FREE_SINCE, then flip Kernel from $0.99 to free in App Store Connect.
4. Do not submit any app without Joshua's yes. Do not touch the App Store Connect dashboard; use the asc CLI with ASC_BYPASS_KEYCHAIN=1.

## Restart prompt

```
/loop until it's all handled? ultrathink
keep eye on claude usage.
```
