## Next: 20.2.0 in the stores
The major stays at 20. One version per App Store submission, no tags in between (see CLAUDE.md).

- [ ] iPhone and iPad 20.2.0: in review since 2026-12-15, with the two Pro products and the Terms of Use link Apple asked for.
- [ ] Mac 20.2.0: in review since 2026-12-15. Fixed after that build, so they ship in 20.2.1: Key ideas listed chapters instead of ideas, the Continue label vanished when the window was not in front, and the command palette icons were blue.
- [ ] Mac: Kernel Pro is hidden in 20.2.0. Bring it back (AccountView, `ProOffer.ask`) once Apple approves the two Pro products.

## 19.x: gaps from the 19.0 Mobbin pass (2026-10-30)
All rows done. Detail moved to `docs/roadmap-19.md`.
20.0.0 detail moved to `docs/roadmap-20.md`.

## Rows built (2026-10-28 to 10-30)
Moved to docs/roadmap-rows-built.md (rows 3 to 99, all built; 67 and 93 still wait on the store and Workers AI).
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
