#!/bin/sh
# Runs at the end of every app build (project.yml). Book summaries are private and must never ship. Debug builds get a few, for screenshots; a Release build that holds any
# summary but sample.md fails here.
set -e
res="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
if [ "$CONFIGURATION" = Debug ]; then
  for s in hackers-and-painters effective-c ai-in-business data-science statistics-for-dummies good-feng-shui; do
    # The real ones are private and only on Joshua's Macs; everywhere else a short summary written for the tests.
    from="$SRCROOT/../summaries/$s.md"; [ -f "$from" ] || from="$SRCROOT/UITests/shelf-summary.md"
    cp "$from" "$res/$s.md"
  done
  exit 0
fi
extra=$(find "$res" -name '*.md' ! -name sample.md)
[ -z "$extra" ] || { echo "error: private summaries in a $CONFIGURATION build: $extra"; exit 1; }
