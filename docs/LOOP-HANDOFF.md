# Kernel loop handoff (2026-12-13, night)

## What the loop is

The loop works on the Kernel app itself: the open rows in `roadmap.md`, fresh README screenshots and store builds. The book pass that came first is finished. It reports back in plain English.

Alongside it runs Kernel Pro, the paid-to-free plan. Kernel and five other apps (Epiphany, Patois, Machaon, Talli, Melete) move from paid to a free tier with monthly subscriptions: StoreKit on iPhone and Mac, Stripe on the web.

## Where things stand

- The book pass is done (2026-12-13). Every page photo in iCloud Books is summarized, imported and cleared. Missing chapters are in `docs/summary-gaps.md`; each needs its PDF from Joshua.
- Kernel 20.2.0 is pushed to git. The web half is live. No store build has been submitted. Mac 20.0.1 is live. iOS 20.1.0 is rejected in App Store Connect, and the reason needs a fresh App Store Connect web sign-in.
- The web was deployed on 2026-12-13 with the older `functions/api/speak.js` and `apple.js`, because the Kernel Pro receipt change (9c456d2) waits for approval. Until then, deploy from a worktree with those two files checked out from `9c456d2^`.
- Kernel Pro products: monthly $4.99, yearly $39.99, three-day trial, every territory except China. Review notes tell the reviewer where Pro lives: sign in, Account, Listening, Kernel Pro.
- The server accepts a live subscription (commit 9c456d2). It is not deployed yet, and KERNEL_FREE_SINCE is not set yet.
- Paid-to-free queue: Epiphany has its Pro subscription products (monthly $1.99, yearly $14.99, 7-day trial), but its paywall review screenshot and submission are still needed. Patois, Machaon, Talli and Melete are not started.

## Next, in order

1. Ship 20.2.0 to the Mac App Store first, then iPhone. Submitting needs Joshua's yes.
2. Check the player gap on iPad (roomForPlayer is only checked on iPhone). Then the open feature rows in roadmap.md, toward the next major.
3. Kernel Pro: deploy the server (functions/api/speak.js and apple.js) and set KERNEL_FREE_SINCE only after Kernel is approved, then flip Kernel from $0.99 to free in App Store Connect. Then Epiphany's screenshot and submission, then Patois, Machaon, Talli and Melete, one at a time.
4. Do not submit any app without Joshua's yes. Use the asc CLI with ASC_BYPASS_KEYCHAIN=1, never the App Store Connect dashboard.

## Restart prompt

```
/loop work on the kernel app itself: the open rows in roadmap.md, one at a time, with fresh README screenshots after each UI change. ultrathink
```
