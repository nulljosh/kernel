# Kernel (ex-Bookrank)

Reads you the books you own: a PDF or EPUB becomes an audiobook, word for word, on the web, iPhone, iPad and Mac. Summaries are the second choice (Joshua, 2026-12-21). Renamed Bookrank to Kernel on 2026-10-28; earlier names were Books, Spine and Uprighty. Folder `~/Documents/Code/kernel` (`bookrank` is a symlink to it), repo `nulljosh/kernel`, ASC app `6792376485` (one record, iOS and Mac). History is in `docs/CHANGELOG.md`, the plan in `roadmap.md`, the loop state in `docs/LOOP-HANDOFF.md`, how to ship in `docs/SHIPPING.md`.

**Old names kept on purpose** (renaming breaks installs, settings or the API): bundle id `com.heyitsmejosh.spine`, `spine-theme`, the `bookrank_summaries` table, `bookrank.*` UserDefaults and localStorage keys, the `bookrank` onboarding key, the `bookrank-data` cache, the `X-Bookrank-App` header, the KMP package `com.nulljosh.bookrank`, the Pages project `bookrank`, the Mac profile "Bookrank Mac App Store", and bookrank.jaybulb.com (the old host, still served beside kernel.jaybulb.com, which is canonical).

## Map
- `web/`: the whole website. `web/library.html` is the web app (your summaries, the player, highlights, Ask, Goodreads). Its data layer is `rows`; every read goes through `cached()` so it works offline.
- **Two kinds of book.** A row with `notes.full` is the book itself; without it, a summary. `SummaryEntry.full` in the apps, `api.full` in `listen.js`. A full book is read by the device voice, or on the web by the open voice that runs in the browser (`openvoice.js`), never a hosted one (it would eat ten months of the shared voice budget), is never shared by link, and skips recaps, quizzes and search by meaning.
- `web/lines.js` and `SpeakerExtras.swift` cut text into the same lines (`passages`), and `epub.js` and `Ebook.swift` clean pages the same way (`reflow`). Change both together: a saved place is a line number.
- `web/listen.js` + `listen.css`: the player, shared by `library.html` and `share.html`. `marks.js` merges highlights, `goal.js` the weekly goal.
- `outbox.js` (web) and `Outbox.swift` (apps) hold saves made offline; `i18n.js` and `ios/Kernel/Localizable.xcstrings` carry French, Spanish and German. New fixed text needs a translation in both.
- `spark.js`: the client for jaybulb-api (api.jaybulb.com). `functions/api/`: speak, narrate, ask, summarize, goodreads, apple receipts, pay. The whole picture is `docs/ARCHITECTURE.md`.
- `sw.js`: the service worker. Bump `CACHE` on every web change that touches a precached file.
- `ios/`: SwiftUI app for iPhone, iPad and Mac from `ios/project.yml`. Run `git checkout ios/Kernel/Info.plist` after xcodegen or xcodebuild.
- `books.json`: feeds the public /api, the MCP tools and cover matching.
- Deploy the web: `sh scripts/build-site.sh` then `npx wrangler pages deploy dist --project-name bookrank --branch main --commit-dirty=true`. A push deploys nothing.

Docs live in `docs/`, tests in `test/`, scripts in `scripts/`. The website lives in `web/`, the brand kit in `brand/`; `scripts/build-site.sh` joins them into `dist/`. `functions/` stays at the root because wrangler looks for it there. Nothing else goes loose in the root.

## Rules
- **KV writes run out.** A new voice line costs 4 puts, and the free plan allows 1,000 a day. Never leave a `put` unguarded in `speak.js`; `spend` stops paid voices when it cannot count.
- **updated_at moves only on content edits.** jaybulb-api ignores a client `updated_at` and stamps a new one only when `content` is in the body. `listen.for` must equal the row's `updated_at` or the saved position and scripts are dropped.
- **Auth listener.** `onAuthStateChange` fires on every tab focus and refresh. `library.html` reacts only when signed-in state flips, or the list rebuilds and playback dies.
- **Chapters** are the coarsest heading level with two or more, `#` before `##`. `Speaker.swift`, `listen.js` and the KMP reader follow the same rule.
- **Covers.** Never save a cover from a title-only search, and never cache a failed lookup as a miss. Icons come from `scripts/make-appicon.sh`, never a hand export.
- **Goodreads** cookies and shelves stay on the device. Never send them to the server, and never sign in as Joshua.
- **No audio in QA.** `Speaker.play` returns under `UITEST_PLAYER` and `UITEST_SNAPSHOT`; never press Listen in a simulator.
- **Screenshots on every UI change**, light and dark: `sh ios/scripts/shots.sh readme` for the README, no argument for the store set (headless simulators, shut down after). The Mac Mini has no simulators and blocks window capture: push to the branch `shots` and `gh run download` (`.github/workflows/shots.yml`). The trailer is `ad/trailer.py`, made from `web/screens`. On the Mac pass flags dash-style (`-UITEST_SNAPSHOT 1`), or AppKit opens them as files.
- **Versions: the major stays at 20.** Features bump the minor (20.2, 20.3), fixes bump the patch. One version per App Store submission: work in between goes under the next version's changelog entry, with no bump, tag or GitHub release of its own. Tag only a build that went to Apple. A new major only for a real break, like dropping an old sign-in path. The App Store never lets a version go back down.
- **Summaries never ship.** Only `sample.md` belongs in `ios/Kernel/Resources/summaries`; everything in that folder goes into the app. `ios/scripts/sample-shelf.sh` copies a few into Debug builds for screenshots and fails a Release build that holds more.
- **Store screenshots** avoid objectionable book text (The Contrarian, The Optimist).

## Auth and paying
Web and apps sign in through jaybulb-api. The apps keep the refresh token in the data-protection keychain and refresh single-flight (refresh tokens are single use). Natural voices come with Kernel Pro: the apps send the signed subscription as `X-Kernel-Sub`, and StoreKit's AppTransaction as `X-Kernel-Receipt` for copies bought before the app went free, checked in `functions/api/apple.js`. A 402 never opens the plans by itself; `ProOffer.swift` waits for the end of a chapter. Builds up to 1.2.1 still send `X-Bookrank-App` with a Supabase token; keep that path and the Supabase project until nobody runs 1.2.x.

## The loop
The loop state and its restart prompt live in `docs/LOOP-HANDOFF.md`. Read it first. Semver is honest: a feature is a minor, a fix is a patch, a major only on Joshua's call. Never aim a loop at a version number.
