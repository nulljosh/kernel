# Kernel loop handoff (2026-12-27, afternoon)

## What the loop is

The loop works on Kernel itself: the open rows in `roadmap.md`, the missing book chapters in `docs/summary-gaps.md`, and what a release needs. Kernel reads whole books aloud, word for word from a PDF or EPUB, and summaries are the second choice. Each step reports back in plain English.

## Where things stand

- Kernel 20.3.0 went to App Review for iPhone, iPad and Mac on 2026-12-27 (build 202612271046). It is live on iPhone and iPad; the Mac still waits for review, with 20.2.0 live there. `asc versions list --app 6792376485` has the live status. The Mac version releases itself on approval.
- The code is on main (PRs 209 and 210) and the website is deployed. PR 212 puts the new screens on the website, in the README and in the saved store sets.
- The Mac and the iPad open on a full window of covers. A picked book moves the list to the side. Every screen on iPhone, iPad and Mac was looked at for this release; the `/ui` loop found nothing left to fix except three Settings labels on the Mac that sit a few points out of line.
- The Linux Command Line is whole, from the author's free PDF. The other 14 incomplete books are in `docs/summary-gaps.md` (issue 146). No free legal copy turned up for 13 of them; *Spooky Canada* can be borrowed on archive.org. Joshua gets books from the library, the loop looks for free legal copies online.
- GitHub often has no free Mac. A job that waits about 15 minutes is cancelled with "not acquired by Runner of type hosted". That is not a failure: `gh run rerun <id> --failed`.
- Goodreads sign-in on a real account is still unconfirmed.

## Next, in order

1. Watch the Mac review. If Apple rejects it, read the message and fix that before sending it again.
2. Ingest books and page photos as they land. Check each summary against its chapter and read it back from the server.
3. Re-render the trailer with `ad/trailer.py`; it still shows the old look.
4. 20.4.0: three free books, Pro for everything, Stripe on the web, RevenueCat (`roadmap.md`).

Use the `asc` CLI, never the App Store Connect dashboard. Do not submit anything without Joshua's yes. Summaries are private: never commit or publish anything from `summaries/`.

## Restart prompt

```
/loop search for free legal copies of the incomplete books in docs/summary-gaps.md, ingest what lands, and watch the 20.3.0 review.
```
