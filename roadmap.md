## Next: 20.2.0 in the stores
The major stays at 20. One version per App Store submission, no tags in between (see CLAUDE.md).

- [ ] 20.3.0, the audiobook release: merged to main on 2026-12-22 (PR 161). Not shipped. iOS 20.3.0 is PREPARE_FOR_SUBMISSION in App Store Connect, not submitted; its English, Spanish and German description and keywords are saved, with a new animated header and search video. Subtitle "PDF & EPUB to Audiobook" no longer has to wait: Mac 20.2.0 is live. TestFlight 202612212302 has the Settings tab fix but not the new Home, Library, splash or first run. The full UI test run 50987558552 on branch `shots` has not passed. Goodreads sign-in no longer jumps to the Goodreads app in that build; Joshua has not confirmed a real sign-in yet.
- [ ] A better voice for whole books. The device voice is free and offline but plain until you download a better one. Try an open voice model that runs on the phone before paying for a hosted one. Built for 20.3.0: the apps switch to a better copy of the voice you picked once it is downloaded. Open: the voice model itself (issue 163).
- [ ] A PDF with no outline is cut every ten pages. Find its chapter headings instead.

### Audiobook gaps (Mobbin pass, 2026-12-21)
Against Audible, Apple Books, Speechify, ElevenReader, Libby, BookPlayer, Bound and Voice Dream. We already match them on word highlighting, 15 and 30 second skips, sleep timer, speed, chapters, sync, offline, themes and importing files.

| Gap | Who has it | Size | Status |
|---|---|---|---|
| Resume a few words back after a break | BookPlayer | S | built on `audiobook`, not shipped |
| A cover for books you add: the PDF's first page or the EPUB's own | all | M | gold title cover built on `audiobook`, real art next |
| Hear a voice before you pick it | Speechify, ElevenReader | S | open |
| Natural voices for whole books | Speechify, ElevenReader | L | open, needs a model on the device |
| Time played and time left under the bar | Bound, Speechify | S | open |
| Photograph pages in the app and have them read | Voice Dream | M | open |
| Send a web page or article to it | Voice Dream, Speechify | M | open |

Built rows are in `docs/roadmap-19.md`, `docs/roadmap-20.md` and `docs/roadmap-rows-built.md`.

## Finish 20.3.0 (left 2026-12-21, late)
- [ ] First: run on 7299c2b had one failure, so 20.3.0 was NOT submitted. `LibraryWalk.testHighlightsPage` (line 124): the share button on Highlights is not hittable. iPad, dark, screens and Mac jobs passed. Build 202612212339 is on TestFlight.
- [ ] Mac, before 20.3.0 goes in: the login is lost on restart. The keychain refuses Kernel's reads and saves with -34018 (no application-identifier), though codesign shows the entitlement; seen on a local Debug build, not checked on a store build. `KeychainHelper.save` also hides the error.
- [ ] Mac: Command-comma opens Settings, and the profile button moves from the top of the sidebar to the bottom (Joshua, 2026-12-21).
- [ ] Goodreads sign-in on a real account is still unconfirmed, iPhone and Mac.
- [ ] Read the simulator run on `shots`, fix what fails, then TestFlight with the new Home, Library, splash and first run.
- [ ] New phone shots into the README, the landing (`#screens` is hidden until then), the trailer and the store.
- [ ] Product Hunt: the pinned first comment still says Bookrank. New words are in `launch/producthunt.md`. The page itself is current.
- [ ] The local Mac build shows the wrong version number (1.0). Check it before the Mac archive.
- [ ] Add a Kernel Pro line to the store description, re-apply `docs/store/whats-new.json`, submit iOS 20.3.0. Subtitle and Mac 20.3.0 wait for Mac 20.2.0 to clear review.
- [ ] After PR 161 is squashed, move the commits after 47f6392 onto main in a new PR.

## 20.4.0: free and Pro (Joshua, 2026-12-21)
- [ ] Supabase out of `functions/api/speak.js` and `narrate.js` (Joshua, 2026-12-21; the folder is gone). It is the only way builds up to 1.2.1, which people paid for, get natural voices, so confirm nobody still runs one first. Then clear the last comments and docs, and retire the old project.
- [ ] Free is 3 books in the device voice, with highlights, notes, search, Goodreads, sync and export. Pro is unlimited everything: books, natural voices, summaries, Ask a chapter. Whoever already has more than 3 books keeps them.
- [ ] Apple's payment in the apps (the Mac needs Pro too), a matching Stripe subscription on the web instead of the $1 unlock.
- [ ] RevenueCat, so one account has Pro everywhere. The account, Apple key, both plans and the `pro` entitlement are set up (project 292c1cce); the app does not use it yet. The privacy label and policy have to name it.

## Open outside the table
- [ ] 20.3.0 release, in order (full steps in `docs/LOOP-HANDOFF.md`): a green UI run on `shots`, a TestFlight build with everything, landing phone and Mac shots, store screenshots and iOS submit (20.2.0 is live on iPhone and iPad; 20.3.0 is not sent yet, checked in App Store Connect on 2026-12-23), Mac (20.2.0 is live on Mac, checked in App Store Connect on 2026-12-23), PR 161 merged to main.
- [ ] Missing chapters, book by book, are in [docs/summary-gaps.md](docs/summary-gaps.md). Each needs its PDF or EPUB (issue 146).
- [ ] (blocked: App Review, 20.0.1 iOS waiting and Mac in review 2026-11-01) French listing: Apple refused "Kernel" in fr-FR (taken). Use Noyau; the app info is locked while 19.0.0 is in review, so add it on the next version (`asc apps rename --locale fr-FR --name Noyau`).
- [ ] Joshua's checks: Kernel's actions in the Shortcuts app (v35), Handoff between iPhone and Mac (v37), Spotlight results (v40), the signed-in Mac walk, Listen on a real phone with the screen locked, Goodreads in iOS dark mode, two devices merging highlights.

## Decided 2026-12-15
No paid Workers AI or ElevenLabs plan until Kernel Pro brings in money. The icon stays. The iCloud book folders stay, as a spare copy of the summaries.

## Hazard
`scripts/sync-summaries.sh` copies iCloud over the repo, it does not merge. On 2026-08-17 it replaced a full The Optimist with a shorter iCloud copy, and git was the only place four chapters still lived. After every sync run `git diff --stat` and treat a summary that got smaller as a bug, never a change to commit.

History is in [docs/CHANGELOG.md](docs/CHANGELOG.md) and git. How to ship is in [docs/SHIPPING.md](docs/SHIPPING.md).

## Ingested 2026-12-17
- [ ] (Note "Kernel") Needs library integration: refresh what is checked out and until when. iCal integration etc.? Built on the web: a due date you set on a book, shown in the library, with a calendar file (issue 157). The apps show that day in the library, and set it and make the calendar file from the collection menu on a book's page. Open: reading loans from a library account (needs a library's own service; not in this repo).

## Ingested 2026-12-19

## Ingested 2026-12-25
- [ ] (Note "Books") Upload all the books I have screenshots of, and scan the codebase for more.
- [ ] (Note "Books") Rank the books by relevancy, which I should get etc.
