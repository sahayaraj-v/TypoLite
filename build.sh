#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="TypoLite"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

UNIVERSAL=false
RUN_AFTER=false
INSTALL_APP=false

for arg in "$@"; do
  case "$arg" in
    --universal) UNIVERSAL=true ;;
    --run) RUN_AFTER=true ;;
    --install) INSTALL_APP=true ;;
    -h|--help)
      echo "Usage: ./build.sh [--universal] [--run] [--install]"
      echo "  --universal  Build a Universal binary (arm64 + x86_64)"
      echo "  --run        Launch TypoLite.app after building"
      echo "  --install    Copy TypoLite.app to /Applications"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: TypoLite.app must be built on macOS (detected $(uname -s))." >&2
  exit 1
fi

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Error: swiftc not found. Install Xcode Command Line Tools with:" >&2
  echo "  xcode-select --install" >&2
  exit 1
fi

SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
SWIFT_FILES=("$ROOT_DIR"/Sources/TypoLite/*.swift)

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

COMMON_FLAGS=(
  -swift-version 5
  -O
  -module-name "$APP_NAME"
  -sdk "$SDK_PATH"
  -framework AppKit
  -framework UniformTypeIdentifiers
)

if [[ "$UNIVERSAL" == true ]]; then
  echo "Building $APP_NAME (Universal: arm64 + x86_64)..."
  swiftc "${COMMON_FLAGS[@]}" -target arm64-apple-macos12.0 "${SWIFT_FILES[@]}" -o "$BUILD_DIR/$APP_NAME-arm64"
  swiftc "${COMMON_FLAGS[@]}" -target x86_64-apple-macos12.0 "${SWIFT_FILES[@]}" -o "$BUILD_DIR/$APP_NAME-x86_64"
  lipo -create "$BUILD_DIR/$APP_NAME-arm64" "$BUILD_DIR/$APP_NAME-x86_64" -output "$MACOS_DIR/$APP_NAME"
  rm -f "$BUILD_DIR/$APP_NAME-arm64" "$BUILD_DIR/$APP_NAME-x86_64"
else
  ARCH="$(uname -m)"
  echo "Building $APP_NAME ($ARCH)..."
  swiftc "${COMMON_FLAGS[@]}" -target "${ARCH}-apple-macos12.0" "${SWIFT_FILES[@]}" -o "$MACOS_DIR/$APP_NAME"
fi

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

# Generate native macOS .icns app icon
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
if swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR" && command -v iconutil >/dev/null 2>&1; then
  iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
  rm -rf "$ICONSET_DIR"
else
  echo "Warning: skipped icon generation."
fi

# Ad-hoc codesign for clean local launch on Apple Silicon & Intel
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
fi

echo "Built: $APP_BUNDLE"

if [[ "$INSTALL_APP" == true ]]; then
  echo "Installing to /Applications/$APP_NAME.app..."
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP_BUNDLE" "/Applications/$APP_NAME.app"
  echo "Installed: /Applications/$APP_NAME.app"
fi

if [[ "$RUN_AFTER" == true ]]; then
  open "$APP_BUNDLE"
fi
