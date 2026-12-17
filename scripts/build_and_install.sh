#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_NAME="RightClickNewFile.app"
APP_BUNDLE="$BUILD_DIR/$APP_NAME"
APPEX_BUNDLE="$APP_BUNDLE/Contents/PlugIns/RightClickNewFileFinderSync.appex"
INSTALL_APP="/Applications/$APP_NAME"
EXT_ID="io.github.ythgithub.RightClickNewFile.FinderSync"

BUILD_ONLY=false
ARCH_MODE="universal"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --build-only)
      BUILD_ONLY=true
      shift
      ;;
    --arch)
      if [[ $# -lt 2 ]]; then
        echo "Missing argument for --arch (expected universal|native)" >&2
        exit 1
      fi
      ARCH_MODE="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--build-only] [--arch universal|native]" >&2
      exit 1
      ;;
  esac
done

if [[ "$ARCH_MODE" != "universal" && "$ARCH_MODE" != "native" ]]; then
  echo "Invalid --arch value: $ARCH_MODE (expected universal|native)" >&2
  exit 1
fi

echo "==> Generating OOXML templates..."
python3 "$ROOT_DIR/scripts/generate_templates.py"

echo "==> Preparing bundle layout..."
rm -rf "$APP_BUNDLE" "$BUILD_DIR/AppIcon.iconset" "$BUILD_DIR/AppIcon.icns" "$BUILD_DIR/tmp-bin"
mkdir -p "$BUILD_DIR/ModuleCache" "$BUILD_DIR/tmp-bin"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources/Templates"
mkdir -p "$APPEX_BUNDLE/Contents/MacOS"
mkdir -p "$APPEX_BUNDLE/Contents/Resources/Templates"

echo "==> Generating AppIcon.icns..."
swiftc -O \
  -module-cache-path "$BUILD_DIR/ModuleCache" \
  "$ROOT_DIR/scripts/generate_icon.swift" \
  -o "$BUILD_DIR/tmp-bin/generate_icon"
"$BUILD_DIR/tmp-bin/generate_icon" "$BUILD_DIR/AppIcon.icns"

cp "$ROOT_DIR/Resources/HostApp-Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/FinderSync-Info.plist" "$APPEX_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/Templates/"* "$APP_BUNDLE/Contents/Resources/Templates/"
cp "$ROOT_DIR/Resources/Templates/"* "$APPEX_BUNDLE/Contents/Resources/Templates/"
cp "$BUILD_DIR/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
cp "$BUILD_DIR/AppIcon.icns" "$APPEX_BUNDLE/Contents/Resources/AppIcon.icns"

compile_host() {
  local target_arch="$1"
  local out_path="$2"
  swiftc -O \
    -module-cache-path "$BUILD_DIR/ModuleCache" \
    -target "${target_arch}-apple-macosx14.0" \
    -framework Cocoa \
    -framework SwiftUI \
    "$ROOT_DIR/Sources/Shared/AppConfig.swift" \
    "$ROOT_DIR/Sources/HostApp/RightClickNewFileApp.swift" \
    -o "$out_path"
}

compile_ext() {
  local target_arch="$1"
  local out_path="$2"
  swiftc -O \
    -module-cache-path "$BUILD_DIR/ModuleCache" \
    -parse-as-library \
    -target "${target_arch}-apple-macosx14.0" \
    -module-name RightClickNewFileFinderSync \
    -Xlinker -e -Xlinker _NSExtensionMain \
    -framework Cocoa \
    -framework FinderSync \
    "$ROOT_DIR/Sources/Shared/AppConfig.swift" \
    "$ROOT_DIR/Sources/FinderSync/FinderSync.swift" \
    -o "$out_path"
}

if [[ "$ARCH_MODE" == "universal" ]]; then
  echo "==> Compiling Universal Binary (arm64 + x86_64)..."
  compile_host arm64 "$BUILD_DIR/tmp-bin/RightClickNewFile-arm64"
  compile_host x86_64 "$BUILD_DIR/tmp-bin/RightClickNewFile-x86_64"
  lipo -create \
    "$BUILD_DIR/tmp-bin/RightClickNewFile-arm64" \
    "$BUILD_DIR/tmp-bin/RightClickNewFile-x86_64" \
    -output "$APP_BUNDLE/Contents/MacOS/RightClickNewFile"

  compile_ext arm64 "$BUILD_DIR/tmp-bin/RightClickNewFileFinderSync-arm64"
  compile_ext x86_64 "$BUILD_DIR/tmp-bin/RightClickNewFileFinderSync-x86_64"
  lipo -create \
    "$BUILD_DIR/tmp-bin/RightClickNewFileFinderSync-arm64" \
    "$BUILD_DIR/tmp-bin/RightClickNewFileFinderSync-x86_64" \
    -output "$APPEX_BUNDLE/Contents/MacOS/RightClickNewFileFinderSync"
else
  HOST_ARCH="$(uname -m)"
  echo "==> Compiling Native Binary ($HOST_ARCH)..."
  compile_host "$HOST_ARCH" "$APP_BUNDLE/Contents/MacOS/RightClickNewFile"
  compile_ext "$HOST_ARCH" "$APPEX_BUNDLE/Contents/MacOS/RightClickNewFileFinderSync"
fi

echo "==> Ad-hoc code signing..."
codesign --force --sign - --entitlements "$ROOT_DIR/Resources/FinderSync.entitlements" "$APPEX_BUNDLE"
codesign --force --sign - "$APP_BUNDLE"

if [[ "$BUILD_ONLY" == "true" ]]; then
  echo "==> Build complete: $APP_BUNDLE"
  exit 0
fi

echo "==> Installing to $INSTALL_APP..."
pkill -x RightClickNewFile || true
pkill -x RightClickNewFileFinderSync || true
rm -rf "$INSTALL_APP"
ditto "$APP_BUNDLE" "$INSTALL_APP"

echo "==> Registering and enabling Finder Sync Extension..."
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f -R -trusted "$INSTALL_APP"
pluginkit -a "$INSTALL_APP/Contents/PlugIns/RightClickNewFileFinderSync.appex"
pluginkit -e use -i "$EXT_ID"
pluginkit -m -v -i "$EXT_ID"

echo "==> Done. If the menu does not appear immediately, run: killall Finder"
