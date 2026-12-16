#!/bin/zsh
# Usage: ./build.sh            builds build/Octamidsyx.app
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
  compile -Onone -module-name OctamidsyxTests Sources/Core/*.swift Tests/*.swift -o build/tests
  exec build/tests
fi

APP=build/Octamidsyx.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
compile -O -parse-as-library -module-name Octamidsyx \
  Sources/Core/*.swift Sources/App/*.swift Sources/App/Views/*.swift -o "$APP/Contents/MacOS/Octamidsyx"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "built $APP"

if [[ ${1:-} == --install ]]; then
  INSTALL_DIR=${INSTALL_DIR:-/Applications/Avocado/MIDI & USB}
  if pgrep -xq Octamidsyx; then
    echo "Octamidsyx is open and may be sending. Quit it, then install again." >&2
    exit 1
  fi
  # Copied next to the old app first, so a failed copy never leaves the Mac without one.
  STAGED="$INSTALL_DIR/.Octamidsyx.new.app"
  rm -rf "$STAGED"
  ditto "$APP" "$STAGED"
  rm -rf "$INSTALL_DIR/Octamidsyx.app"
  mv "$STAGED" "$INSTALL_DIR/Octamidsyx.app"
  echo "installed $INSTALL_DIR/Octamidsyx.app"
fi
