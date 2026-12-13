#!/bin/sh
# Fresh screenshots on every minor/major bump and every UI fix, so the store, README and landing never lag the app.
#   sh scripts/shots.sh readme   docs/screenshots/<Screen>-{light,dark}.jpg, iPhone. Fails if the player covers Settings.
#   sh scripts/shots.sh          the store set (fastlane snapshot, devices in fastlane/Snapfile), then sign-in and
#                                create-account on iPhone and iPad -> $SHOTS_DIR (default /tmp/kernel-shots).
set -e
cd "$(dirname "$0")/.."
# The newest simulators Xcode has, so a new Xcode does not break this script.
newest() { xcrun simctl list devices available | sed -n "s/^ *\\($1.*\\) ([0-9A-F-]\\{36\\}).*/\\1/p" | tail -1; }
phone=$(newest 'iPhone [0-9]* Pro Max'); pad=$(newest 'iPad Pro 13')
[ -n "$phone" ] && [ -n "$pad" ] || { echo "no iPhone Pro Max or 13-inch iPad Pro simulator"; exit 1; }
run() { TEST_RUNNER_SHOTS_DIR="$3" xcodebuild test -project Kernel.xcodeproj -scheme Kernel -destination "platform=iOS Simulator,name=$1" \
    -only-testing:"KernelUITests/PreviewScreenshot/$2" CODE_SIGNING_ALLOWED=NO ${DERIVED:+-derivedDataPath "$DERIVED"} >"$3/$2.log" 2>&1 \
    || { grep -E 'error:|failed' "$3/$2.log" | head -5; exit 1; }; }

if [ "$1" = readme ]; then
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"; xcrun simctl shutdown all' EXIT
  xcrun simctl boot "$phone" 2>/dev/null || true
  xcrun simctl bootstatus "$phone" >/dev/null
  xcrun simctl status_bar "$phone" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3
  for look in light dark; do
    xcrun simctl ui "$phone" appearance $look
    mkdir -p "$tmp/$look"; run "$phone" testReadme "$tmp/$look"
    for s in Library Summary Chapter Player; do
      sips -Z 1694 -s format jpeg -s formatOptions 82 "$tmp/$look/$s.png" --out "../docs/screenshots/$s-$look.jpg" >/dev/null
    done
  done
  xcrun simctl ui "$phone" appearance light
  echo "README shots in docs/screenshots ($phone)"; exit 0
fi

fastlane snapshot --devices "$phone,$pad" --only_testing KernelUITests/PreviewScreenshot/testTakeScreenshots --skip_open_summary
dir="${SHOTS_DIR:-/tmp/kernel-shots}"
for name in "$phone" "$pad"; do mkdir -p "$dir/$name"; run "$name" testSignInScreens "$dir/$name"; echo "signin shots ok $name"; done
xcrun simctl shutdown all
echo "shots in fastlane/screenshots/en-US and $dir"
