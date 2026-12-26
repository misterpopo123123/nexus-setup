#!/bin/bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_PATH="$APP_DIR/NEXUS.app"
APP_EXECUTABLE="$APP_PATH/Contents/MacOS/NEXUS"
NEEDS_BUILD=0

if [ ! -x "$APP_EXECUTABLE" ]; then
  NEEDS_BUILD=1
else
  for source in \
    "$APP_DIR/build-macos-app.command" \
    "$APP_DIR/NEXUS-standalone.html" \
    "$APP_DIR/index.html" \
    "$APP_DIR/manifest.webmanifest" \
    "$APP_DIR/service-worker.js" \
    "$APP_DIR/nexus-icon.svg" \
    "$APP_DIR/server.py" \
    "$APP_DIR/macos-app/main.swift"; do
    if [ "$source" -nt "$APP_EXECUTABLE" ]; then
      NEEDS_BUILD=1
      break
    fi
  done
fi

if [ "$NEEDS_BUILD" -eq 1 ]; then
  "$APP_DIR/build-macos-app.command"
fi

open "$APP_PATH"
