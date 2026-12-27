# Summary gaps (2026-12-27)

The one list of what is missing (GitHub issue 146). Checked chapter by chapter against each summary file, and on 2026-12-15 against every older copy on the Mac, in iCloud and in git history: none of them holds a missing chapter. Each gap needs its PDF or EPUB, dropped into iCloud Books.

## Missing chapters

| Book | Have | Missing |
|---|---|---|
| Data Science For Dummies | 20 | Introduction, 1 to 19 (the files are placeholders) |
| Agentic AI For Dummies | 12 to 16 (16 only in part) | 1 to 11, and the end of 16 |
| Becoming Steve Jobs | 1 to 4, 11 to 17 (4, 11 and 12 only in part) | 5 to 10, and the rest of 4, 11 and 12 |
| Video Game Design For Dummies | 1 to 9, 13 to 19 | 10 to 12 |
| Cocoa Design Patterns | Introduction, 1 to 10 | 11 to 32 |
| iOS Development at Scale | Introduction, 1 to 4, 6 from page 199 | 5, the pages of 6 before 199, 7 to 17 |
| Computer Science from Scratch | Introduction, 1 | 2 to 8 |
| Cybersecurity for Small Networks | Introduction, 1 | 2 to 11 |
| Learning Modern C++ for Finance | Preface, 1 | 2 to 10 |
| The Linux Command Line | Introduction | 1 to 36 |
| Spooky Canada | Introduction, 1, 2 | 3 on |
| Dive Into Algorithms | Introduction, 1 to 5 | 6 on |
| Math for Programming | Introduction, 1 to 3 | 4 on |
| Math for Security | Introduction, 1, 2 | 3 on |
| Software Project Management For Dummies | Introduction, 1 | 2 on |

Each of these books carries its missing chapters by name in its Kernel notes (`partial` and `missing`), added 2026-12-27, so the app shows them on the book page. When a chapter comes in, take its line out; when the last one does, choose "All chapters are here". The titles of iOS Development at Scale 8, 14, 16 and 17 come from one search result, so check them against the book.

## Thin chapters

- TI-89 Graphing Calculator For Dummies: 12 chapters under 150 words. The PDF is in iCloud Books.
- Writing a C Compiler: 6 chapters under 150 words (6, 7, 8, 11, 12, 18). The PDF is in iCloud Books.
- Apple, about 150 to 200 words each: 2 and 3 (one shared summary), 18 to 20, 22 to 24, 31, 37, 48. Joshua owns the book, so page photos will do.
- Brothers: chapters are summarized three at a time, some in under 150 words.
- AI in Business: 11 to 14. Good Feng Shui: 3, 4, 15, 17 to 19. Calculus: 1 to 3. No source left for these.

## No file yet

Zero to One (bought on Apple Books, which locks the file, so it needs another copy), Cracking AP Computer Science, The Man Who Solved the Market (one page on disk), and the ten books in `Raw/raw.pdf` (covers only).

## Restored

The Optimist 11 to 14 and its epilogue, and Exercise Science 1 and 2, came back from an older copy on 2026-12-13. A one-way sync had dropped them, so check `git diff --stat` or a backup before overwriting a summary.

## Checked 2026-12-27

All 50 books, for missing chapters, repeats and headings. No new gaps. Apple held chapters 1 to 13 twice and Adult Autism held two versions of 3 and 4 on the server. Ten books had chapters at mixed heading levels, so the app joined several into one; IBS showed 3 entries instead of 24. The server also still had an old Fiend with the wrong plot, because the import skips a file that shrinks by more than a fifth: use `FORCE=1` for a rewrite, then read it back.
