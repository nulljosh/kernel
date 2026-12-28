## Next: 20.3.0 through review
The major stays at 20. One version per App Store submission, no tags in between (see CLAUDE.md).

- [ ] 20.3.0, the audiobook release: live on iPhone and iPad. The Mac version is waiting for review (submitted 2026-12-27, build 202612271046) and goes live by itself once Apple approves it. Open: a green run of the UI tests on `shots` is not on record here (issue 165).
- [ ] A better voice for whole books. The device voice is free and offline but plain until you download a better one. Try an open voice model that runs on the phone before paying for a hosted one. Built for 20.3.0: the apps switch to a better copy of the voice you picked once it is downloaded. Built on the web: an open voice model (Kokoro) that runs in the browser, picked from the voice list of a whole book. It times itself, and hands over to the device voice when the phone cannot keep up. Open: hear it on a real phone and see whether it keeps up there, then the same model in the apps (issue 163).
- [ ] A PDF with no outline is cut every ten pages. Find its chapter headings instead.

### Audiobook gaps (Mobbin pass, 2026-12-21)
Against Audible, Apple Books, Speechify, ElevenReader, Libby, BookPlayer, Bound and Voice Dream. We already match them on word highlighting, 15 and 30 second skips, sleep timer, speed, chapters, sync, offline, themes and importing files.

| Gap | Who has it | Size | Status |
|---|---|---|---|
| Resume a few words back after a break | BookPlayer | S | built on `audiobook`, not shipped |
| A cover for books you add: the PDF's first page or the EPUB's own | all | M | gold title cover built on `audiobook`, real art next |
| Hear a voice before you pick it | Speechify, ElevenReader | S | open |
| A voice budget sized for Pro: the caps in `speak.js` are for the whole app, about 20 chapters a month | all | S | needs Joshua: how much voice $4.99 pays for |
| Natural voices for whole books | Speechify, ElevenReader | L | open, needs a model on the device |
| Time played and time left under the bar | Bound, Speechify | S | open |
| Photograph pages in the app and have them read | Voice Dream | M | open |
| Send a web page or article to it | Voice Dream, Speechify | M | open |

Built rows are in `docs/roadmap-19.md`, `docs/roadmap-20.md` and `docs/roadmap-rows-built.md`.

## Left from 20.3.0
- [ ] Goodreads sign-in on a real account is still unconfirmed, iPhone and Mac.
- [ ] The trailer still shows the old look. Re-render it with `ad/trailer.py` from the new screens.
- [ ] Product Hunt: the pinned first comment still says Bookrank. New words are in `launch/producthunt.md`. The page itself is current.

## 20.4.0: free and Pro (Joshua, 2026-12-21)
- [ ] Supabase out of `functions/api/speak.js` and `narrate.js` (Joshua, 2026-12-21; the folder is gone). It is the only way builds up to 1.2.1, which people paid for, get natural voices, so confirm nobody still runs one first. Then clear the last comments and docs, and retire the old project.
- [ ] Free is 3 books in the device voice, with highlights, notes, search, Goodreads, sync and export. Pro is unlimited everything: books, natural voices, summaries, Ask a chapter. Whoever already has more than 3 books keeps them. Built in the apps. Built on the web, with a server check on summaries and Ask, and off until the web can sell Pro (next row). Open: the apps send their proof with summaries and Ask so the server can check them too, and the three-book limit in jaybulb-api, which is not in this repo.
- [ ] Apple's payment in the apps (the Mac needs Pro too), a matching Stripe subscription on the web instead of the $1 unlock. The web subscription is built on the server, and off until `STRIPE_PRO_LINK` and `STRIPE_PORTAL_LINK` are set. The steps to switch it on are in `docs/MONEY.md`. The Mac's Pro is in 20.3.0, waiting for review.
- [ ] RevenueCat, so one account has Pro everywhere. The account, Apple key, both plans and the `pro` entitlement are set up (project 292c1cce). Built on the server and off until `REVENUECAT_KEY` is set: an account that subscribed in an app has the natural voices wherever it signs in, the web included, from the first line it plays in that app (`functions/api/revenuecat.js`). No app update needed. Open, in this order: name RevenueCat in the privacy policy and the App Store privacy label (it gets the account's id and the purchase), put the project's secret API key (version 1) on the Pages project as `REVENUECAT_KEY`, then deploy. Then subscribe on an iPhone, play a line, and check that the same account gets natural voices on the web.

## Open outside the table
- [ ] Missing chapters, book by book, are in [docs/summary-gaps.md](docs/summary-gaps.md). Each needs its PDF or EPUB (issue 146). Data Science For Dummies, Agentic AI For Dummies and Becoming Steve Jobs need free legal copies first.
- [ ] (blocked: App Review, 20.0.1 iOS waiting and Mac in review 2026-11-01) French listing: Apple refused "Kernel" in fr-FR (taken). Use Noyau; the app info is locked while 19.0.0 is in review, so add it on the next version (`asc apps rename --locale fr-FR --name Noyau`).
- [ ] Joshua's checks: Kernel's actions in the Shortcuts app (v35), Handoff between iPhone and Mac (v37), Spotlight results (v40), the signed-in Mac walk, Listen on a real phone with the screen locked, Goodreads in iOS dark mode, two devices merging highlights.

## Decided 2026-12-15
No paid Workers AI or ElevenLabs plan until Kernel Pro brings in money. The icon stays. The iCloud book folders stay, as a spare copy of the summaries.

## Hazard
`scripts/sync-summaries.sh` copies iCloud over the repo, it does not merge. On 2026-08-17 it replaced a full The Optimist with a shorter iCloud copy, and git was the only place four chapters still lived. After every sync run `git diff --stat` and treat a summary that got smaller as a bug, never a change to commit.

History is in [docs/CHANGELOG.md](docs/CHANGELOG.md) and git. How to ship is in [docs/SHIPPING.md](docs/SHIPPING.md).

## Ingested 2026-12-17
- [ ] (Note "Kernel") Needs library integration: refresh what is checked out and until when. iCal integration etc.? Built on the web: a due date you set on a book, shown in the library, with a calendar file (issue 157). The apps show that day in the library, and set it and make the calendar file from the collection menu on a book's page. A Checked out filter lists every book with a due date, in the apps and on the web. Open: reading loans from a library account (needs a library's own service; not in this repo).

## Ingested 2026-12-19

## Ingested 2026-12-25
- [ ] (Note "Books") Upload all the books I have screenshots of, and scan the codebase for more.
- [ ] (Note "Books") Rank the books by relevancy, which I should get etc.
