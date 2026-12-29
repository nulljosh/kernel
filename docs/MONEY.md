# Kernel Money

How Kernel makes money. The company plan is `REVENUE.md` in the Code root; the ledger is `GTM.md`.

## Price and rail

Free on iPhone, iPad and Mac since 2026-12-21 (ASC 6792376485), with Kernel Pro for the natural voices: a monthly and a yearly subscription, both approved. Pro is in the Mac app from 20.3.0. Everyone who bought the app keeps the natural voices: `KERNEL_FREE_SINCE` on the Pages project (2026-12-23T08:00Z) is the cutoff the server checks. The web is free to read; its natural voices are a one-time $1 through Stripe.

A web subscription is built but off. To switch it on: make a Stripe subscription Payment Link matching the Apple plans, turn on the customer portal, set `STRIPE_PRO_LINK` and `STRIPE_PORTAL_LINK` on the Pages project, send the webhook `checkout.session.completed` and `customer.subscription.created`, `updated` and `deleted`, and update the privacy policy, which still describes only the $1. Past $1 buyers keep their voices.

From 20.4.0 the apps hold three books for free, in the device voice. Pro is unlimited books, natural voices, summaries and Ask. Books already on a shelf stay, and a copy bought before the cutoff counts as Pro (`API.isPro`). The web has the same limits, off until it sells Pro: setting `STRIPE_PRO_LINK` and `STRIPE_PORTAL_LINK` turns them on, for $1 buyers too, who keep their voices. Set `REVENUECAT_KEY` first, or people who subscribed in an app count as free on the web. A copy bought before the cutoff can't be seen from the web, so it counts as free there.

The plans open once someone without Pro has heard a chapter of a summary to its end, at most once a day (`ProOffer.swift`). Settings, the voice menu and Download lead there too.

## What is actually sold

The natural voices, not the summaries. The summaries are of books other people wrote, and the authors and publishers own those words. The voice costs money every time it reads a new line, so the voice is what we charge for. The risk is the books. A paid voice reading someone else's book is closer to their copyright than the free summary alone.

## Who pays and why

A reader who would rather hear a chapter summary in a natural voice than in the device voice. They pay by the month or the year, because every new line of natural voice costs money to make.

## Cost to serve

ElevenLabs reads through `/api/speak`. The caps in the code: a monthly character budget for the whole app (default 50,000) and a daily budget per account (default 8,000), sized for the $5 ElevenLabs plan. Past those, the line goes to Cloudflare Aura-2 with its own caps (default 2,000,000 characters a month, 60,000 a day per account, and 2,500 a day for the whole app, `TTS_AURA_APP_DAILY_CHARS`). That last cap exists because Aura costs ~2,727 neurons per 1,000 characters and the Workers free plan gives the whole Cloudflare account 10,000 neurons a day, shared with Turing. The account has been on Workers Paid since 2026-11-21, and the cap stays for listeners who don't pay. Past those, the device voice. Every line is stored once, so a repeat costs nothing. `/api/ask` runs on Workers AI with its own caps (defaults 150,000 characters a day and 5,000,000 a month). The worst case is those caps. Lower `ASK_MONTHLY_CHARS` if the Ask bill matters.

### What a subscriber gets

Each Kernel Pro subscription has its own count, so one listener can't use up what another paid for. A chapter is about 2,500 characters and Aura costs $0.03 per 1,000.

| | Characters | Chapters | Most it can cost | Setting |
|---|---|---|---|---|
| Paying | 60,000 a calendar month (UTC) | 24 | US$1.80 | `TTS_PRO_CHARS` |
| Free trial | 15,000 in all | 6 | US$0.45 | `TTS_PRO_TRIAL_CHARS` |
| All subscribers together | 1,600,000 a month | 640 | US$48 | `TTS_PRO_TOTAL_CHARS` |

- The count belongs to the original transaction id in Apple's signed transaction, kept as a hash. Renewing, Restore, a second device or another account on the same subscription all share it. Characters used on the trial don't come out of the first paid month.
- Lines already stored are free. A line neither service could read is given back.
- ElevenLabs keeps its own 50,000 a month for everyone; a subscriber's line goes to Aura past that, skipping the shared Aura caps.
- At the ceiling, or when a count can't be saved, the device voice reads. The ceiling logs `VOICE CEILING` and leaves the time in KV as `alert:voice-ceiling:<month>`, because Pages keeps no logs. It is reached by 27 people who each use a whole plan, so raise it before then.
- Early buyers, the $1 web unlock and Apple's sandbox (TestFlight, App Review) stay on the shared pool and its caps. The $1 is a one-time payment, not a subscription, so there is no Stripe customer to count by yet.
- `/api/usage` shows a subscriber's own plan from their first new line on. Before that it shows the shared pool.
- The plans screen says the first two rows before anyone pays: natural voices read summaries, about 24 chapters a month, or 6 in the free trial. A subscription has no daily limit. The words are in `ProView.swift`, in four languages in `Localizable.xcstrings`, and `PaywallTests` checks them, so a change to `TTS_PRO_CHARS` or `TTS_PRO_TRIAL_CHARS` changes all three.

## Where we are

- 2026-10-02: $0.99 upfront, no in-app purchase.
- 2026-12-21: iPhone 20.2.0 approved with both Pro plans, and the app free. The Mac's 20.2.0 has no Pro; 20.3.0 brings it.
- 2026-10-28: renamed from Bookrank to Kernel. kernel.jaybulb.com is live (2026-10-29).
- Revenue: no verified number (the App Store Connect key cannot read sales yet).

## Role in the company plan

Hero candidate. GTM.md names Kernel as one of the three hero apps. It serves Stage 0 with one clear purchase, the natural voices, which is easy to explain to a stranger. Stage 1 needs it on the store charts in its category.

## Next

Give the App Store Connect key the Sales role, then check the ElevenLabs spend against the App Store sales. The voice budget only holds if the caps hold.

## Million, billion, trillion

**A million.** Kernel is the book summary app people listen to on a walk, with the natural voice as the one thing they pay for.

**A billion.** Kernel is the default way to take in a book on every Jaybulb device, with the authors still paid through their own sales.

**A trillion.** Kernel would need licensed summaries and licensed voices from every publisher, which makes it a rights business, a different company.

## Change it

The plans' prices: `asc subscriptions pricing prices set`. No build, no review. Web voices: the `STRIPE_PAYMENT_LINK` secret on the Pages project. Only with Joshua's yes in chat.

Anyone who got Kernel while it was free keeps it free.

*ASC 6792376485. Verified 2026-12-23.*
