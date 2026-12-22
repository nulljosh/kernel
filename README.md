<img src="icon.svg" width="80">

![version](https://img.shields.io/github/v/release/nulljosh/kernel?label=version) ![license](https://img.shields.io/badge/license-Apache%202.0-blue)

**Kernel** reads you the books you never get to. Add a PDF or EPUB you own and it becomes an audiobook, word for word.

[Open it on the web](https://kernel.jaybulb.com) · [Get it on the App Store](https://apps.apple.com/us/app/kernel/id6792376485) · [Watch the trailer](https://kernel.jaybulb.com/#trailer)

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="web/screens/mac-dark.jpg"><img src="web/screens/mac-light.jpg" width="820" alt="Kernel on the Mac: the library, a book and a chapter"></picture></p>

## Features

- **The whole book.** Every word, chapter by chapter, with page numbers and running heads left out. Scanned pages work too.
- **Follow along.** Each word lights up as you hear it, and your place is kept on every device.
- **Works offline.** Your books and the voice are on your device.
- **The short version.** Ask for a summary and each chapter becomes a few key ideas.
- **Highlights, notes and search.** Bring your Goodreads shelves and your Kindle or Readwise highlights.
- **Private.** Only you can see your books. Export everything, or delete it all with your account.

In English, French, Spanish and German.

## Run it

```
node --test                # tests
sh scripts/build-site.sh   # builds the site into dist/
cd ios && xcodegen         # makes the Xcode project
```

[Changelog](docs/CHANGELOG.md) · [Roadmap](roadmap.md) · [Architecture](docs/ARCHITECTURE.md) · [API](docs/API.md) · [Shipping](docs/SHIPPING.md) · [Whitepaper](docs/WHITEPAPER.md)
