#!/bin/zsh
#
#  build-app.sh
#  Disk Health
#
#  Copyright © 2026 Advandz Technologies, LLC.
#

# Builds the universal (Apple silicon + Intel) Disk Health.app, its release disk image, and the
# image's update signature.
#   ./build-app.sh            build/Disk Health.app, build/Disk-Health-<version>.dmg and .dmg.sig
#   ./build-app.sh --open     the same, then opens the app
#   ./build-app.sh debug      a debug build
#
# The version comes from Resources/Info.plist. VERSION=1.2.3 overrides it in the built copy only,
# which is handy for testing the updater with a "newer" app. SIGN_IDENTITY picks a Developer ID
# certificate; the default "-" signs ad hoc.
set -euo pipefail
cd "${0:A:h}"

CONFIG=release
OPEN=false
for arg in "$@"; do
  case "$arg" in
    --open) OPEN=true ;;
    debug|release) CONFIG="$arg" ;;
    *) echo "usage: ./build-app.sh [release|debug] [--open]" >&2; exit 2 ;;
  esac
done

APP_NAME="Disk Health"
EXECUTABLE="DiskHealth"
APP="build/$APP_NAME.app"
INFO="$APP/Contents/Info.plist"
VERSION="${VERSION:-$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)}"
# The update signature covers this exact text, and the updater compares three-part versions.
if [[ ! "$VERSION" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]]; then
  echo "✗ The version must have three numeric parts, like 1.0.0 (got \"$VERSION\")." >&2
  exit 1
fi

# MARK: - Universal binary

# One build per architecture, merged with lipo. (`swift build --arch arm64 --arch x86_64` goes through
# xcbuild, which breaks on packages with build plugins.) Each architecture gets its own build folder:
# sharing one corrupts incremental builds.
echo "▸ Building $EXECUTABLE ($CONFIG, arm64 + x86_64)…"
SLICES=()
for ARCH in arm64 x86_64; do
  ARGS=(-c "$CONFIG" --triple "$ARCH-apple-macosx26.0" --scratch-path ".build/$ARCH")
  swift build "${ARGS[@]}" --product "$EXECUTABLE"
  SLICES+=("$(swift build "${ARGS[@]}" --show-bin-path)/$EXECUTABLE")
done
mkdir -p build
lipo -create "${SLICES[@]}" -output "build/$EXECUTABLE-universal"

# MARK: - App bundle

echo "▸ Assembling $APP_NAME.app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "build/$EXECUTABLE-universal" "$APP/Contents/MacOS/$EXECUTABLE"
cp Resources/Info.plist "$INFO"
# Only the built copy is edited: PlistBuddy rewrites the whole file and would drop the copyright
# comment from Resources/Info.plist.
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$INFO"

# App icon: Resources/AppIcon.icon is an Icon Composer document (Liquid Glass, with Default, Dark,
# Clear and Tinted appearances). actool compiles it into Assets.car. The static AppIcon.icns rendered
# from it by Scripts/make-icon.sh is the fallback when actool isn't available. Absolute paths, because
# actool's helper daemon resolves paths against its own working directory.
[[ -f Resources/AppIcon.icns ]] || Scripts/make-icon.sh
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
ICON_TMP="$(mktemp -d)"
if xcrun --find actool >/dev/null 2>&1 && xcrun actool "$PWD/Resources/AppIcon.icon" \
    --compile "$PWD/$APP/Contents/Resources" \
    --platform macosx --target-device mac \
    --minimum-deployment-target "$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" Resources/Info.plist)" \
    --app-icon AppIcon --include-all-app-icons \
    --output-partial-info-plist "$ICON_TMP/partial.plist" --errors --warnings >/dev/null; then
  echo "▸ Compiled the Liquid Glass icon"
else
  echo "▸ Using the static icon: Xcode 26's actool couldn't compile Resources/AppIcon.icon" >&2
  /usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$INFO"
fi
rm -rf "$ICON_TMP"

# Localizations: compile the String Catalogs into <lang>.lproj folders of the main bundle (where both
# the SwiftUI views and DiskHealthCore look strings up) and declare every language, so macOS and the
# standard menus offer it. Scripts/update-strings.sh refreshes Localizable; InfoPlist holds the
# Info.plist text (name and copyright) and is edited by hand.
for catalog in Localizable InfoPlist; do
  xcrun xcstringstool compile "Resources/${catalog}.xcstrings" --output-directory "$APP/Contents/Resources" >/dev/null
done
/usr/libexec/PlistBuddy -c "Add :CFBundleLocalizations array" "$INFO"
for dir in "$APP"/Contents/Resources/*.lproj; do
  /usr/libexec/PlistBuddy -c "Add :CFBundleLocalizations: string $(basename "$dir" .lproj)" "$INFO"
done

# Not sandboxed: S.M.A.R.T. user clients aren't available inside the App Sandbox. Hardened runtime
# either way, so the same build can be notarized when signed with a Developer ID.
if ! SIGN_OUTPUT="$(codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime "$APP" 2>&1)"; then
  echo "$SIGN_OUTPUT" >&2
  exit 1
fi

echo "▸ Version $VERSION · $(lipo -archs "$APP/Contents/MacOS/$EXECUTABLE")"
echo "▸ Languages: $(cd "$APP/Contents/Resources" && ls -d *.lproj | sed 's/\.lproj//' | tr '\n' ' ')"
echo "✓ Built: $APP"

# MARK: - Disk image

# The app plus a shortcut to /Applications to drag it onto. Attach it to the GitHub release; the
# in-app updater downloads it from there.
DMG="build/Disk-Health-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "${STAGE:?}"' EXIT
mkdir "$STAGE/content"
ditto "$APP" "$STAGE/content/$APP_NAME.app"
ln -s /Applications "$STAGE/content/Applications"
rm -f "$DMG"
# A read-write image first, then compressed. Creating the compressed image in one step
# (`hdiutil create -srcfolder … -format UDZO`) writes an image that hdiutil itself reports as
# corrupt on macOS 26.4.
hdiutil create -volname "$APP_NAME $VERSION" -srcfolder "$STAGE/content" -fs HFS+ -format UDRW \
  "$STAGE/image.dmg" >/dev/null
hdiutil convert "$STAGE/image.dmg" -format UDZO -o "$DMG" >/dev/null
if ! hdiutil verify "$DMG" >/dev/null 2>&1; then
  echo "✗ $DMG failed hdiutil verify" >&2
  exit 1
fi
echo "✓ Packed: $DMG"

# MARK: - Update signature

# Installed copies only install an image whose .sig verifies against the public key built into them
# (UpdateSigning.publicKey), for this exact version. The private key lives outside the repository;
# see Scripts/sign-update.swift. Sign last: anything that changes the image afterwards (notarizing,
# stapling) invalidates the signature.
KEY="${DISK_HEALTH_SIGNING_KEY:-$HOME/.com.advandz.diskhealth/update-signing.key}"
rm -f "$DMG.sig"
if [[ -f "$KEY" ]]; then
  swift Scripts/sign-update.swift sign "$DMG" "$VERSION" >/dev/null
  # Check it exactly as installed copies will, with the public key compiled into this build. A mismatch
  # (say, a regenerated key) would ship a release that no installed copy can install.
  PUBLIC_KEY="$(sed -n 's/.*static let publicKey = "\([^"]*\)".*/\1/p' Sources/DiskHealthCore/Updates/UpdateSigning.swift)"
  if ! swift Scripts/sign-update.swift verify "$DMG" "$VERSION" "$PUBLIC_KEY" >/dev/null; then
    rm -f "$DMG.sig"
    echo "✗ The signing key doesn't match UpdateSigning.publicKey; the DMG was left unsigned." >&2
    exit 1
  fi
  echo "✓ Signed and verified: $DMG.sig"
else
  echo "▸ Not signed: no update signing key at $KEY. The updater won't install this DMG." >&2
fi

if $OPEN; then
  open "$APP"
fi
