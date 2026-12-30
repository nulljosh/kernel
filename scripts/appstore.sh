#!/bin/bash
# Signs the iPhone app GitHub built (artifact "store" of the store workflow) and makes the file to upload:
#   scripts/appstore.sh <folder with Kernel-iOS.zip> [out folder]
# The certificates and profiles are in ~/.appstoreconnect and never leave this Mac. It doesn't upload or submit.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
KEYS=${KEYS:-$HOME/.appstoreconnect}; IN=$(cd "$1" && pwd); OUT=$(mkdir -p "${2:-build/appstore}" && cd "${2:-build/appstore}" && pwd)
PASS="$KEYS/ios/dist.p12.pass"; PRO="$KEYS/kernel"; TEAM=QMM486NPYC; ID=com.heyitsmejosh.spine
WORK=$(mktemp -d); KC="$WORK/sign.keychain-db"; KP=$(uuidgen)
BEFORE=$(security list-keychains -d user | tr -d '" ')
cleanup() { security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true; rm -rf "${WORK:?}"; }
trap cleanup EXIT

# On macOS 13 a new keychain sometimes can't find Apple's chain, however long you wait, so each one is tried on a small file first
keys() {
  security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true
  KC="$WORK/sign$(uuidgen).keychain-db"   # a new name each time: a bad one is remembered by its path
  security create-keychain -p "$KP" "$KC"; security unlock-keychain -p "$KP" "$KC"; security set-keychain-settings "$KC"
  security import "$KEYS/ios/dist.p12" -k "$KC" -P "$(cat "$PASS")" -T /usr/bin/codesign > /dev/null
  security import "$KEYS/wwdr-g3.cer" -k "$KC" > /dev/null
  security set-key-partition-list -S apple-tool:,apple: -s -k "$KP" "$KC" > /dev/null
  security list-keychains -d user -s "$KC" $BEFORE
  WHO=$(security find-identity -v -p codesigning "$KC" | awk '/Apple Distribution/ {print $2; exit}')
  [ -n "$WHO" ] || { echo "a signing certificate is missing"; exit 1; }
  cp /bin/ls "$WORK/try"; codesign --force -s "$WHO" "$WORK/try" 2> /dev/null && echo "keychain ready after $n"
}
for n in 1 2 3 4 5 6 7 8 9 10; do keys && break; [ $n = 10 ] && { echo "codesign can't use the certificate"; exit 1; }; sleep 15; done

# ours <project entitlements> <app id> <out>: what the project asks for, plus the ids the store wants in the signature
ours() {
  cp "$1" "$3"; /usr/libexec/PlistBuddy -c "Delete :application-identifier" "$3" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :application-identifier string $TEAM.$2" -c "Add :com.apple.developer.team-identifier string $TEAM" "$3"
}

mkdir "$WORK/Payload"; ditto -x -k "$IN/Kernel-iOS.zip" "$WORK/Payload"; APP="$WORK/Payload/Kernel.app"
W="$APP/PlugIns/KernelWidgets.appex"; S="$APP/PlugIns/KernelShare.appex"; C="$APP/Watch/KernelWatch.app"
[ "$(defaults read "$APP/Info.plist" CFBundleIdentifier)" = $ID ] && [ -d "$W" ] && [ -d "$S" ] && [ -d "$C" ] || { echo "not Kernel with its widgets, share sheet and watch app"; exit 1; }
VERSION=$(defaults read "$APP/Info.plist" CFBundleShortVersionString); BUILD=$(defaults read "$APP/Info.plist" CFBundleVersion)
# XcodeGen writes version 1 into the parts' Info.plist; the store wants them to match the app
for x in "$W" "$S" "$C"; do /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" -c "Set :CFBundleShortVersionString $VERSION" "$x/Info.plist"; done
cp "$PRO/APP.profile" "$APP/embedded.mobileprovision"; cp "$PRO/WIDGETS.profile" "$W/embedded.mobileprovision"; cp "$PRO/SHARE.profile" "$S/embedded.mobileprovision"; cp "$PRO/WATCH.profile" "$C/embedded.mobileprovision"
xattr -cr "$APP"; chmod -R a+rX "$APP"
ours "$HERE/../ios/Widgets/KernelWidgets.entitlements" $ID.widgets "$WORK/w.plist"
ours "$HERE/../ios/Share/KernelShare.entitlements" $ID.share "$WORK/s.plist"
ours "$HERE/../ios/Kernel/Kernel.entitlements" $ID "$WORK/a.plist"
plutil -create xml1 "$WORK/none.plist"; ours "$WORK/none.plist" $ID.watchkitapp "$WORK/c.plist"   # the watch app asks for nothing of its own
codesign --force --timestamp --entitlements "$WORK/w.plist" -s "$WHO" "$W"   # the parts before the app around them
codesign --force --timestamp --entitlements "$WORK/s.plist" -s "$WHO" "$S"
codesign --force --timestamp --entitlements "$WORK/c.plist" -s "$WHO" "$C"
codesign --force --timestamp --entitlements "$WORK/a.plist" -s "$WHO" "$APP"
codesign --verify --strict --deep "$APP"
(cd "$WORK" && rm -f "$OUT/Kernel-$VERSION.ipa" && zip -qry "$OUT/Kernel-$VERSION.ipa" Payload)
echo "ready: $OUT/Kernel-$VERSION.ipa ($BUILD)"
