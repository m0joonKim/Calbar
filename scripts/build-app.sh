#!/bin/bash
# Builds CalBar.app and a zip of it in dist/, signed ad hoc.
#
#   scripts/build-app.sh [version]
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-0.1.0}"
APP="dist/CalBar.app"
ID="io.github.calbar.CalBar"

swift build -c release
BIN="$(swift build -c release --show-bin-path)"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/CalBar" "$APP/Contents/MacOS/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
sed -e "s/\$(BUNDLE_IDENTIFIER)/$ID/" \
    -e "s/\$(VERSION)/$VERSION/" -e "s/\$(BUILD_NUMBER)/1/" \
    Resources/Info.plist > "$APP/Contents/Info.plist"
# An ad hoc signature normally identifies one exact build, so macOS would forget
# the calendar permission after each. This identifies the app by its name
# instead. Any app using the same identifier would pass as this one: sign with a
# certificate before giving the app to others.
# The widgets: an extension inside the app, which has to be sandboxed.
WIDGET="$APP/Contents/PlugIns/CalBarWidget.appex"
mkdir -p "$WIDGET/Contents/MacOS"
cp "$BIN/CalBarWidget" "$WIDGET/Contents/MacOS/"
sed -e "s/\$(BUNDLE_IDENTIFIER)/$ID.Widget/" \
    -e "s/\$(VERSION)/$VERSION/" -e "s/\$(BUILD_NUMBER)/1/" \
    Resources/Widget-Info.plist > "$WIDGET/Contents/Info.plist"
codesign --force --sign - --entitlements Resources/Widget.entitlements "$WIDGET"
codesign --force --sign - --requirements "=designated => identifier \"$ID\"" "$APP"
codesign --verify --strict "$APP"
ZIP="dist/CalBar-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "Built $APP and $ZIP"
