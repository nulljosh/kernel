#!/bin/sh
# The Mac app's screens, light and dark, silent: scripts/mac-shots.sh <out folder>. Runs on GitHub (shots.yml): it puts
# the app in front, and macOS there lets a script photograph a window.
set -u
[ -n "${CI:-}" ] || { echo "this takes over the screen; it only runs on GitHub"; exit 1; }
cd "$(dirname "$0")/.." && mkdir -p "$1" && out=$(cd "$1" && pwd)
app=ios/dd/Build/Products/Debug/Kernel.app/Contents/MacOS/Kernel; fail=0
cat > "$RUNNER_TEMP/win.swift" <<'S'
import CoreGraphics
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
for w in all where String(w["kCGWindowOwnerPID"] as? Int ?? 0) == CommandLine.arguments[1] && w["kCGWindowLayer"] as? Int == 0 { print(w["kCGWindowNumber"] as? Int ?? 0) }
S
swiftc -O "$RUNNER_TEMP/win.swift" -o "$RUNNER_TEMP/win" || exit 1
shot() {
  name=$1; shift
  "$app" -UITEST_SNAPSHOT 1 -spine-theme "$look" "$@" > "$out/$name.log" 2>&1 & pid=$!
  sleep 4; osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $pid) to true" 2>/dev/null
  sleep 9; id=$("$RUNNER_TEMP/win" $pid | head -1)   # the front window, a sheet included
  if [ -n "$id" ] && screencapture -x -o -l"$id" "$out/$name-$look.png"; then echo "ok $name $look"; else echo "no window: $name $look"; fail=1; fi
  kill $pid 2>/dev/null; wait $pid 2>/dev/null
}
for look in light dark; do
  shot covers -kernel.onboarded YES
  shot library -kernel.onboarded YES -UITEST_OPEN the-art-of-war
  shot book -kernel.onboarded YES -UITEST_OPEN the-art-of-war -UITEST_CHAPTER 1
  shot summary -kernel.onboarded YES -UITEST_OPEN effective-c -UITEST_CHAPTER 0
  shot player -kernel.onboarded YES -UITEST_PLAYER 1
  shot settings -kernel.onboarded YES -UITEST_ACCOUNT 1
  for page in Account Goodreads Notifications Data; do shot "settings-$page" -kernel.onboarded YES -UITEST_ACCOUNT 1 -UITEST_PAGE $page; done
done
exit $fail
