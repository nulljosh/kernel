# Kernel loop handoff (2026-12-21, evening)

## What the loop is

The loop works on Kernel itself: the open rows in `roadmap.md`, the 20.3.0 release, and the screenshots and trailer that go with it. Kernel reads whole books aloud now, word for word from a PDF or EPUB, and summaries are the second choice. Each step reports back in plain English.

## Where things stand

- Kernel 20.3.0 is built and committed on the branch `audiobook` (latest commit 90384db). PR 161 is open against main, not merged.
- Not shipped. iOS 20.3.0 is PREPARE_FOR_SUBMISSION in App Store Connect and not submitted. Its English, Spanish and German description and keywords are saved, with a new animated header and search video attached. The new subtitle "PDF & EPUB to Audiobook" no longer has to wait: Mac 20.2.0 has cleared review.
- iPhone and Mac 20.2.0 are both live, checked in App Store Connect on 2026-12-23.
- TestFlight build 202612212302 has the Settings tab fix. It does not have the new Home, Library, splash or first run.
- Goodreads sign-in used to jump to the Goodreads app. The fix is in the TestFlight build. Joshua has not confirmed a real sign-in yet.
- UI test run 50987558552 on GitHub, branch `shots`, is queued. It has not passed.
- The web landing is live. Its phone screenshots section is hidden until new shots exist.
- Mac: Kernel Pro is hidden in 20.2.0 until Apple approves the two Pro products.

## Next, in order

1. Read run 50987558552 with `gh run view`. Fix the failures and push `audiobook:shots` again until the run is green. Never force-push `shots` or cancel its runs.
2. Make a TestFlight build with everything in it: Home, Library, splash, first run, Settings.
3. Replace the landing phone and Mac shots in `web/screens`, unhide `#screens` and restore its nav link, re-render the trailer with `ad/trailer.py`, and deploy the web.
4. Upload the new store screenshots, attach the build, run `asc validate`, and submit iOS 20.3.0. Joshua has already said to submit once this is done.
5. Mac 20.3.0 and the new subtitle. Mac 20.2.0 is live, so review no longer holds this up.
6. PR 161 green, then merge to main.
7. Ingest the remaining photographed book chapters as they land. Track them in `roadmap.md` under "Ingested".

Use the `asc` CLI, never the App Store Connect dashboard. Do not submit anything without Joshua's yes, except the iOS 20.3.0 submit he has already approved.

## Restart prompt

```
/loop QA all the features in Kernel, /ui /mobbin until A+.
```
