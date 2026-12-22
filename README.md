<img src="icon.svg" width="80">

![version](https://img.shields.io/github/v/release/nulljosh/kernel?label=version) ![license](https://img.shields.io/badge/license-Apache%202.0-blue) [![App Store](https://img.shields.io/badge/App%20Store-iPhone%2C%20iPad%2C%20Mac-0D96F6?logo=apple&logoColor=white)](https://apps.apple.com/us/app/kernel/id6792376485)

**Kernel.** You own books you never get to. Kernel reads them to you. Add a PDF or EPUB and it becomes an audiobook, word for word, with your place kept.

[![Kernel, 32 seconds. Click to play.](ad/ad-poster.jpg)](https://github.com/nulljosh/kernel/releases/download/v1.0.2/kernel-ad.mp4)

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="web/screens/mac-dark.jpg"><img src="web/screens/mac-light.jpg" width="820" alt="Kernel on the Mac: the library, a book and a chapter"></picture></p>

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Library-dark.jpg"><img src="docs/screenshots/Library-light.jpg" width="200" alt="Library"></picture> <picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Summary-dark.jpg"><img src="docs/screenshots/Summary-light.jpg" width="200" alt="A book and its key ideas"></picture> <picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Chapter-dark.jpg"><img src="docs/screenshots/Chapter-light.jpg" width="200" alt="Reading a chapter"></picture> <picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Player-dark.jpg"><img src="docs/screenshots/Player-light.jpg" width="200" alt="Listening from the library"></picture></p>

Free on the [web](https://kernel.jaybulb.com), $0.99 on iPhone, iPad and Mac. Formerly Bookrank.

- **The book itself.** Every word, chapter by chapter. Page numbers and running heads are left out, and scanned pages are read on your device.
- **Follow along.** Each word lights up as you hear it. Skip 15 seconds back or 30 on, set the speed, set a sleep timer.
- **Lock screen and headphones.** Play, pause and skip without opening the app.
- **The short version, too.** Ask for a summary instead and each chapter becomes a few key ideas.
- **Highlights and questions.** Save a line, or ask the chapter something.
- **Goodreads.** Your shelves show up next to your books.
- **Search.** Find words inside your chapters, or ideas close in meaning.
- **Bring your highlights.** From Kindle or Readwise.
- **Four languages.** English, French, Spanish and German, narration included.
- **Read your way.** Light, dark, sepia or true black; your place is saved whether you listen or read.
- **Offline.** Your books and the voice are on the device, and saves made offline go up later.
- **Yours.** Only you can see your books, and the text of one can never be shared by link. Export everything as one zip. Deleting your account deletes all of it.

## Run it

```
node --test              # tests
sh scripts/build-site.sh # builds dist/, then wrangler pages deploy dist
```

The apps come from `ios/project.yml` with xcodegen.

[Changelog](docs/CHANGELOG.md) · [Roadmap](roadmap.md) · [Architecture](docs/ARCHITECTURE.md) · [API](docs/API.md) · [Shipping](docs/SHIPPING.md) · [Whitepaper](docs/WHITEPAPER.md)
