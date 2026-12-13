# Kernel loop handoff (2026-12-13, night)

## What the loop is

The loop does two things, in order. First it clears the raw book files in iCloud Books: each book is summarized, checked and imported into Kernel, one at a time. Then it works on the Kernel app itself: fresh README screenshots, store builds, and the next major version. It reports back in plain English.

Alongside it runs Kernel Pro, the paid-to-free plan. Kernel and five other apps (Epiphany, Patois, Machaon, Talli, Melete) move from paid to a free tier with monthly subscriptions: StoreKit on iPhone and Mac, Stripe on the web.

## Where things stand

- Books finished and imported: The Structure of Scientific Revolutions (whole), ChatGPT For Dummies 4 to 18, Coding with AI For Dummies (whole), Claude For Dummies 17 to 22, Video Game Design For Dummies 15 to 19 and glossary. The page photos behind them are still in iCloud Books; they are deleted only after each import checks out.
- Video Game Design For Dummies chapters 10 to 12 were never photographed.
- Partial books still to finish: cocoa (intro, chapters 1 to 6), ddia (preface, chapters 1 and 2), ios (intro, chapters 1 and 2). Their text is extracted locally and is not committed.
- Data Science For Dummies chapters 1 to 19 are placeholders and the photos are gone. The PDF is needed again.
- Kernel 20.1.1 is pushed to git. It is not deployed to the web and no store build has been submitted. Mac 20.0.1 is live. iOS 20.1.0 is rejected in App Store Connect, and the reason needs a fresh App Store Connect web sign-in.
- The web changes (library.html, topics.js, sw.js) are not deployed. functions/ also holds the Kernel Pro receipt change (809abcd), and deploying the site ships functions/ too.
- Kernel Pro products: monthly $4.99, yearly $39.99, three-day trial, every territory except China. Review notes tell the reviewer where Pro lives: sign in, Account, Listening, Kernel Pro.
- The server accepts a live subscription (commit 809abcd). It is not deployed yet, and KERNEL_FREE_SINCE is not set yet.
- Paid-to-free queue: Epiphany has its Pro subscription products (monthly $1.99, yearly $14.99, 7-day trial), but its paywall review screenshot and submission are still needed. Patois, Machaon, Talli and Melete are not started.

## Next, in order

1. Finish cocoa, ddia and ios: one Haiku run per book, then `bin/check.py` from the book's text folder must say PASS. Merge into summaries/ and run `python3 scripts/import-summaries.py --service <slug>`. If a book already has a saved place, run `bin/rows.py backup` before the import and `bin/rows.py keep` after it. Delete a book's photos only after its import is checked.
2. Delete the photos for the finished books once each import is checked.
3. Add the finished books to the Books folder CLAUDE.md in iCloud.
4. Data Science For Dummies: ask Joshua for the PDF.
5. Settle the functions/ question, then deploy the web.
6. Ship 20.1.1 to the Mac App Store first, then iPhone. Submitting needs Joshua's yes.
7. Check the player gap on iPad (roomForPlayer is only checked on iPhone). Then the open feature rows in roadmap.md, toward the next major.
8. Kernel Pro: deploy the server (functions/api/speak.js and apple.js) and set KERNEL_FREE_SINCE only after Kernel is approved, then flip Kernel from $0.99 to free in App Store Connect. Then Epiphany's screenshot and submission, then Patois, Machaon, Talli and Melete, one at a time.
9. Do not submit any app without Joshua's yes. Use the asc CLI with ASC_BYPASS_KEYCHAIN=1, never the App Store Connect dashboard.

## Restart prompt

```
/loop until all our raw files in icloud books are handled, then get back to work on the kernel app itself (refresh readme with new screenshots, /loop towards next major semver etc) ultrathink
```
