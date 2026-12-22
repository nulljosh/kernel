## Next: 20.2.0 in the stores
The major stays at 20. One version per App Store submission, no tags in between (see CLAUDE.md).

- [ ] iPhone and iPad 20.2.0: in review since 2026-12-15, with the two Pro products and the Terms of Use link Apple asked for.
- [ ] Mac 20.2.0: in review since 2026-12-15. Fixed after that build, so they ship in 20.3.0: Key ideas listed chapters instead of ideas, the Continue label vanished when the window was not in front, and the command palette icons were blue.
- [ ] 20.3.0, the audiobook release: built, on the branch `audiobook`. Submit once 20.2.0 is out of review (one version at a time). The store text and screenshots still sell summaries and change with it.
- [ ] A better voice for whole books. The device voice is free and offline but plain until you download a better one. Try an open voice model that runs on the phone before paying for a hosted one.
- [ ] A PDF with no outline is cut every ten pages. Find its chapter headings instead.
- [ ] Mac: Kernel Pro is hidden in 20.2.0. Bring it back (AccountView, `ProOffer.ask`) once Apple approves the two Pro products.

### Audiobook gaps (Mobbin pass, 2026-12-21)
Against Audible, Apple Books, Speechify, ElevenReader, Libby, BookPlayer, Bound and Voice Dream. We already match them on word highlighting, 15 and 30 second skips, sleep timer, speed, chapters, sync, offline, themes and importing files.

| Gap | Who has it | Size | Status |
|---|---|---|---|
| Resume a few words back after a break | BookPlayer | S | done, 20.3.0 |
| A cover for books you add: the PDF's first page or the EPUB's own | all | M | gold title cover in 20.3.0, real art next |
| Hear a voice before you pick it | Speechify, ElevenReader | S | open |
| Natural voices for whole books | Speechify, ElevenReader | L | open, needs a model on the device |
| Time played and time left under the bar | Bound, Speechify | S | open |
| Photograph pages in the app and have them read | Voice Dream | M | open |
| Send a web page or article to it | Voice Dream, Speechify | M | open |

Built rows are in `docs/roadmap-19.md`, `docs/roadmap-20.md` and `docs/roadmap-rows-built.md`.

## Open outside the table
- [ ] Missing chapters, book by book, are in [docs/summary-gaps.md](docs/summary-gaps.md). Each needs its PDF or EPUB (issue 146).
- [ ] (blocked: App Review, 20.0.1 iOS waiting and Mac in review 2026-11-01) French listing: Apple refused "Kernel" in fr-FR (taken). Use Noyau; the app info is locked while 19.0.0 is in review, so add it on the next version (`asc apps rename --locale fr-FR --name Noyau`).
- [ ] Joshua's checks: Kernel's actions in the Shortcuts app (v35), Handoff between iPhone and Mac (v37), Spotlight results (v40), the signed-in Mac walk, Listen on a real phone with the screen locked, Goodreads in iOS dark mode, two devices merging highlights.

## Decided 2026-12-15
No paid Workers AI or ElevenLabs plan until Kernel Pro brings in money. The icon stays. The iCloud book folders stay, as a spare copy of the summaries.

## Hazard
`scripts/sync-summaries.sh` copies iCloud over the repo, it does not merge. On 2026-08-17 it replaced a full The Optimist with a shorter iCloud copy, and git was the only place four chapters still lived. After every sync run `git diff --stat` and treat a summary that got smaller as a bug, never a change to commit.

History is in [docs/CHANGELOG.md](docs/CHANGELOG.md) and git. How to ship is in [docs/SHIPPING.md](docs/SHIPPING.md).

## Ingested 2026-12-17
- [ ] (Note "Kernel") Needs library integration: refresh what is checked out and until when. iCal integration etc.?

## Ingested 2026-12-19
- [ ] (Note "Kernel") Should be a feature showing partially uploaded or summarized books. We may already have this, check first.
- [x] (Note "Kernel") Find "iOS Development at Scale". Introduction, 1 to 4 and 6 are in (2026-12-21). Next to photograph: 5, the pages of 6 before 199, then 7 to 17.
