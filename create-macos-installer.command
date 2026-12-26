#!/bin/bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_PATH="$APP_DIR/NEXUS.app"
INSTALLER_PATH="$APP_DIR/NEXUS-Installer.pkg"
PACKAGE_VERSION="${NEXUS_PACKAGE_VERSION:-1.0}"

if ! command -v pkgbuild >/dev/null 2>&1; then
  echo "NEXUS necesita pkgbuild, incluido con las herramientas de macOS."
  exit 1
fi

"$APP_DIR/build-macos-app.command"

if [[ -e "$INSTALLER_PATH" ]]; then
  rm -f "$INSTALLER_PATH"
fi

pkgbuild \
  --root "$APP_PATH" \
  --install-location /Applications/NEXUS.app \
  --identifier com.nexus.secondbrain \
  --version "$PACKAGE_VERSION" \
  "$INSTALLER_PATH"

echo "Instalador creado: $INSTALLER_PATH"
