## Next: 20.2.0 in the stores
The major stays at 20. One version per App Store submission, no tags in between (see CLAUDE.md).

- [x] iPhone and iPad 20.2.0: approved by Apple (per docs/LOOP-HANDOFF.md, 2026-12-21; was in review since 2026-12-15), with the two Pro products and the Terms of Use link Apple asked for.
- [x] iPhone and iPad 20.2.0: live, checked in App Store Connect on 2026-12-22 (was in review since 2026-12-15, with the two Pro products and the Terms of Use link Apple asked for). 20.3.0 is not sent yet.
- [x] Mac 20.2.0: live, checked in App Store Connect on 2026-12-23 (was in review since 2026-12-15). Fixed after that build, so they ship in 20.3.0: Key ideas listed chapters instead of ideas, the Continue label vanished when the window was not in front, and the command palette icons were blue.
- [ ] 20.3.0, the audiobook release: built and committed on the branch `audiobook` (PR 161, open, not merged). Not shipped. iOS 20.3.0 is PREPARE_FOR_SUBMISSION in App Store Connect, not submitted; its English, Spanish and German description and keywords are saved, with a new animated header and search video. Subtitle "PDF & EPUB to Audiobook" no longer has to wait: Mac 20.2.0 is live. TestFlight 202612212302 has the Settings tab fix but not the new Home, Library, splash or first run. The full UI test run 50987558552 on branch `shots` has not passed. Goodreads sign-in no longer jumps to the Goodreads app in that build; Joshua has not confirmed a real sign-in yet.
- [ ] A better voice for whole books. The device voice is free and offline but plain until you download a better one. Try an open voice model that runs on the phone before paying for a hosted one.
- [ ] A PDF with no outline is cut every ten pages. Find its chapter headings instead.
- [x] Mac: Kernel Pro is hidden in 20.2.0. Bring it back (AccountView, `ProOffer.ask`) once Apple approves the two Pro products.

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
- [x] (Note "Kernel") Should be a feature showing partially uploaded or summarized books. We did not have it: mark a book "Some chapters are missing" and the Partly added filter lists it (issue 159).

## Ingested 2026-12-25
- [ ] (Note "Books") Upload all the books I have screenshots of, and scan the codebase for more.
- [ ] (Note "Books") Rank the books by relevancy, which I should get etc.
