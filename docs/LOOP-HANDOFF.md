# Kernel loop handoff (2026-12-27, morning)

## What the loop is

The loop works on Kernel itself: the open rows in `roadmap.md`, the 20.3.0 release, the missing book chapters in `docs/summary-gaps.md`, and the screenshots and trailer that go with the release. Kernel reads whole books aloud now, word for word from a PDF or EPUB, and summaries are the second choice. Each step reports back in plain English.

## Where things stand

- Main is at 2b53fa7. Data-Intensive Applications is whole, and Dive Into Algorithms, Learning Modern C++ for Finance, Computer Science from Scratch and The Linux Command Line gained chapters from 409 more book photos.
- The photos are in the Trash. The book folders are in iCloud `Documents/Misc/Books 2`. `Documents/Misc/Books` holds 26 old photos and is left alone.
- Missing chapters, book by book, are in `docs/summary-gaps.md` (GitHub issue 146, still open). Each gap needs its PDF or EPUB dropped into iCloud Books.
- Kernel 20.3.0 is still PREPARE_FOR_SUBMISSION in App Store Connect and is not submitted. PR 161 merged to main on 2026-12-22, so main is ahead of the `audiobook` branch.
- Eleven commits made after that merge (the Mac sign-in page, landing and Product Hunt pictures, store text) were left on `audiobook`. They came over with the branch `mac-fixes`, with the fix for two Mac bugs (a cut-off "Add to a collection", two Back buttons in settings) and for `testHighlightsPage`, which failed because the share sheet opened late.
- Get pictures of any branch with `gh workflow run shots.yml --ref <branch>`. The `shots` branch has diverged and is not needed.
- TestFlight build 202612212302 has the Settings tab fix but not the new Home, Library, splash or first run.
- Goodreads sign-in no longer jumps to the Goodreads app in that build. Joshua has not confirmed a real sign-in yet.
- The web landing is live. Its phone screenshots section is hidden until new shots exist.
- Mac: Kernel Pro is hidden in 20.2.0 until Apple approves the two Pro products (as of 2026-12-23).

## Next, in order

1. Ingest the missing book files as they land, starting with the list in `docs/summary-gaps.md`. Check each summary against its chapter and read it back from the server.
2. Run `gh workflow run shots.yml --ref main` and fix what fails until it is green. Never cancel a run.
3. Make a TestFlight build with everything in it: Home, Library, splash, first run, Settings.
4. Replace the landing phone and Mac shots in `web/screens`, unhide `#screens`, re-render the trailer with `ad/trailer.py`, and deploy the web.
5. Upload the store screenshots, attach the build, run `asc validate`, and submit iOS 20.3.0. Joshua said on 2026-12-21 to submit once these steps are done; that yes covers only this submit.
6. Mac 20.3.0 and its new subtitle. Mac 20.2.0 is live.

Use the `asc` CLI, never the App Store Connect dashboard. Do not submit anything without Joshua's yes, except the iOS 20.3.0 submit described above. Summaries are private: never commit or publish anything from `summaries/`.

## Restart prompt

```
/loop QA all the features in Kernel, /ui /mobbin until A+.
```
