#!/bin/sh
# web/ is the site. The brand kit, the icon, the diagram and the sample chapter live elsewhere in the repo and are
# copied in. functions/ stays at the root: wrangler picks it up from there, not from dist/.
set -e
cd "$(dirname "$0")/.."
rm -rf dist && cp -R web dist
cp -R brand dist/
cp icon.svg docs/architecture.svg ios/Kernel/Resources/summaries/sample.md dist/
mkdir -p dist/scripts && cp scripts/covers.json dist/scripts/
echo "built dist/"
