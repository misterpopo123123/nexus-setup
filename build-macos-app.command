#!/bin/bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_PATH="$APP_DIR/NEXUS.app"
CONTENTS="$APP_PATH/Contents"
RESOURCES="$CONTENTS/Resources"
MACOS="$CONTENTS/MacOS"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "NEXUS necesita las herramientas de línea de comandos de Xcode."
  echo "Abre Terminal y ejecuta: xcode-select --install"
  read -r -p "Pulsa Enter para cerrar."
  exit 1
fi

mkdir -p "$RESOURCES" "$MACOS"
cp "$APP_DIR/NEXUS-standalone.html" \
  "$APP_DIR/index.html" \
  "$APP_DIR/manifest.webmanifest" \
  "$APP_DIR/service-worker.js" \
  "$APP_DIR/nexus-icon.svg" \
  "$APP_DIR/nexus-icon-192.png" \
  "$APP_DIR/nexus-icon-512.png" \
  "$APP_DIR/apple-touch-icon.png" \
  "$APP_DIR/server.py" \
  "$RESOURCES/"
chmod 644 \
  "$RESOURCES/NEXUS-standalone.html" \
  "$RESOURCES/index.html" \
  "$RESOURCES/manifest.webmanifest" \
  "$RESOURCES/service-worker.js" \
  "$RESOURCES/nexus-icon.svg" \
  "$RESOURCES/nexus-icon-192.png" \
  "$RESOURCES/nexus-icon-512.png" \
  "$RESOURCES/apple-touch-icon.png" \
  "$RESOURCES/server.py"

ICONSET_PARENT="$(mktemp -d "${TMPDIR:-/tmp}/nexus-iconset.XXXXXX")"
ICONSET_DIR="$ICONSET_PARENT/NEXUS.iconset"
mkdir "$ICONSET_DIR"
cleanup_iconset() {
  find "$ICONSET_DIR" -type f -delete
  rmdir "$ICONSET_DIR"
  rmdir "$ICONSET_PARENT"
}
trap cleanup_iconset EXIT

create_icon() {
  local filename="$1"
  local size="$2"
  sips -s format png --resampleHeightWidth "$size" "$size" \
    "$APP_DIR/nexus-icon.svg" --out "$ICONSET_DIR/$filename" >/dev/null
}

create_icon icon_16x16.png 16
create_icon icon_16x16@2x.png 32
create_icon icon_32x32.png 32
create_icon icon_32x32@2x.png 64
create_icon icon_128x128.png 128
create_icon icon_128x128@2x.png 256
create_icon icon_256x256.png 256
create_icon icon_256x256@2x.png 512
create_icon icon_512x512.png 512
create_icon icon_512x512@2x.png 1024
iconutil --convert icns --output "$RESOURCES/NEXUS.icns" "$ICONSET_DIR"

swiftc -target x86_64-apple-macosx12.0 -swift-version 5 -O -framework AppKit -framework WebKit \
  "$APP_DIR/macos-app/main.swift" \
  -o "$MACOS/NEXUS"

cat >"$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>es</string>
  <key>CFBundleDisplayName</key>
  <string>NEXUS</string>
  <key>CFBundleExecutable</key>
  <string>NEXUS</string>
  <key>CFBundleIdentifier</key>
  <string>com.nexus.secondbrain</string>
  <key>CFBundleIconFile</key>
  <string>NEXUS.icns</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>NEXUS</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.productivity</string>
  <key>LSMinimumSystemVersion</key>
  <string>12.0</string>
  <key>NSAppleEventsUsageDescription</key>
  <string>NEXUS accede a Apple Notes para sincronizar, actualizar y eliminar las notas vinculadas entre ambas apps.</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_PATH"
fi

echo "Aplicación creada: $APP_PATH"
echo "Ábrela con doble clic o arrástrala a Aplicaciones para tenerla en el Dock."
