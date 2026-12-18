#!/bin/zsh
# Usage: ./build.sh            builds build/Octamidisyx.app
#        ./build.sh --test     builds and runs the tests
#        ./build.sh --install  builds, then replaces the app in $INSTALL_DIR
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build

# The macOS 27 SDK needs a SwiftUI macro plug-in that only ships with Xcode, so an older SDK comes first.
SDK_DIR=/Library/Developer/CommandLineTools/SDKs
SDK=${SDKROOT:-}
for candidate in MacOSX26.5.sdk MacOSX26.sdk MacOSX15.2.sdk MacOSX.sdk; do
  [[ -z $SDK && -d $SDK_DIR/$candidate ]] && SDK=$SDK_DIR/$candidate
done
compile() {
  swiftc -swift-version 6 -warnings-as-errors -sdk "$SDK" -target arm64-apple-macos14.0 "$@"
}

if [[ ${1:-} == --test ]]; then
  compile -Onone -module-name OctamidisyxTests Sources/Core/*.swift Tests/*.swift -o build/tests
  exec build/tests
fi

APP=build/Octamidisyx.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
compile -O -parse-as-library -module-name Octamidisyx \
  Sources/Core/*.swift Sources/App/*.swift Sources/App/Views/*.swift -o "$APP/Contents/MacOS/Octamidisyx"
cp Resources/Info.plist "$APP/Contents/Info.plist"
[[ -f build/AppIcon.icns && build/AppIcon.icns -nt Tools/make_icon.swift ]] || swift Tools/make_icon.swift build
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "built $APP"

if [[ ${1:-} == --install ]]; then
  INSTALL_DIR=${INSTALL_DIR:-/Applications/Avocado/MIDI & USB}
  if pgrep -xq Octamidisyx || pgrep -xq Octamidsyx; then
    echo "Octamidisyx is open and may be sending. Quit it, then install again." >&2
    exit 1
  fi
  # Copied next to the old app first, so a failed copy never leaves the Mac without one.
  STAGED="$INSTALL_DIR/.Octamidisyx.new.app"
  rm -rf "$STAGED"
  ditto "$APP" "$STAGED"
  OLD="$INSTALL_DIR/.Octamidisyx.old.app"
  rm -rf "$OLD"
  [[ -d "$INSTALL_DIR/Octamidisyx.app" ]] && mv "$INSTALL_DIR/Octamidisyx.app" "$OLD"
  mv "$STAGED" "$INSTALL_DIR/Octamidisyx.app"
  rm -rf "$OLD"
  # The app was called Octamidsyx before 0.2.0; remove that copy so only one remains.
  rm -rf "$INSTALL_DIR/Octamidsyx.app"
  echo "installed $INSTALL_DIR/Octamidisyx.app"
fi
