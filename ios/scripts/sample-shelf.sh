#!/bin/sh
# Runs at the end of every app build (project.yml). Book summaries are private and must never ship: builds up to
# 20.1.0 carried 17 of them inside the app. Debug builds get a few, for screenshots; a Release build that holds any
# summary but sample.md fails here.
set -e
res="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
if [ "$CONFIGURATION" = Debug ]; then
  for s in hackers-and-painters effective-c ai-in-business data-science statistics-for-dummies good-feng-shui; do
    [ ! -f "$SRCROOT/../summaries/$s.md" ] || cp "$SRCROOT/../summaries/$s.md" "$res/"
  done
  exit 0
fi
extra=$(find "$res" -name '*.md' ! -name sample.md)
[ -z "$extra" ] || { echo "error: private summaries in a $CONFIGURATION build: $extra"; exit 1; }
