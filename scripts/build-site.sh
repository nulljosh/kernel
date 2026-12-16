#!/bin/sh
# ponytail: the site is the repo root, but the repo also holds ios/, metadata/, content/
# and screenshots/. Copy the web subset into dist/ so a Pages deploy ships the site and
# nothing else. functions/ stays at the root — wrangler picks it up from there, not dist/.
set -e
cd "$(dirname "$0")/.."
rm -rf dist && mkdir -p dist
cp index.html hero.js footer-band.js spark.js _redirects _headers library.html share.html profile.html listen.js listen.css covers.js goal.js marks.js voices.js search.js meaning.js card.js goodreads-export.js kindle.js epub.js privacy.html tokens.css webmcp.js sw.js onboarding.js i18n.js public-profile.js outbox.js keys.js reading.js study.js topics.js thumbs.js library.css landing.css \
   manifest.webmanifest books.json icon.svg icon-192.png icon-512.png \
   icon-512-maskable.png architecture.svg ad.mp4 ad-poster.jpg og.png favicon.svg favicon-32.png apple-touch-icon.png dist/
cp -R fonts brand i18n screens covers dist/
cp ios/Kernel/Resources/summaries/sample.md dist/sample.md
mkdir -p dist/scripts && cp scripts/covers.json dist/scripts/
echo "built dist/"
