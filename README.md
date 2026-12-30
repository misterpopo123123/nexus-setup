# NEXUS

NEXUS is a local-first notes and knowledge app with a macOS shell and optional
Apple Notes synchronization.

## Automatic publishing and updates

Every push to `main` triggers the GitHub Actions deployment. It publishes the
web app, `server.py`, a SHA-256 update manifest, and a freshly built macOS
installer.

- Web app: <https://misterpopo123123.github.io/nexus-setup/>
- Latest macOS installer: <https://misterpopo123123.github.io/nexus-setup/downloads/NEXUS-Installer.pkg>
- Windows installer: <https://misterpopo123123.github.io/nexus-setup/downloads/windows/NEXUS-Setup-unsigned.exe>
- iOS simulator build: <https://github.com/misterpopo123123/nexus-setup/actions/workflows/mobile.yml>
- Public source: <https://github.com/misterpopo123123/nexus-setup>

The installed macOS app checks for web and local-server updates at launch and
every 15 minutes. It verifies each downloaded file against `version.json` before
installing it in the current user's Application Support folder, then reloads
the app. The native Swift shell itself is not self-updating; changes to
`macos-app/main.swift` require installing the newly published `.pkg`.

The installer is not signed or notarized with an Apple Developer ID. macOS may
show a security warning when opening it.

The macOS app targets macOS 12 Monterey or later on Intel Macs. Apple Silicon
requires Rosetta 2 for this Intel build.

## Windows and iOS

NEXUS can be installed as a PWA without a paid account:

- **Windows:** open the web app in Edge or Chrome and choose **Install NEXUS**
  from the browser menu. The native Windows x64 installer is published at
  `downloads/windows/NEXUS-Setup-unsigned.exe`; it requires the Microsoft Edge
  WebView2 Runtime and is unsigned, so Windows may show a SmartScreen warning.
- **iPhone/iPad:** open the web app in Safari, tap **Share**, then **Add to Home
  Screen**. Choose **Open as Web App** if the option appears. iOS stores this
  installation's data separately from other browsers and devices.

Native wrapper projects are in `windows-app/` and `ios-app/`. The iOS project
can be built and tested with Xcode; a free Apple Personal Team can install it
for short-term device testing, but its provisioning expires after 7 days.
App Store or TestFlight distribution requires paid Apple Developer Program
membership.

## Data storage

NEXUS saves notes, resources, and projects automatically on the current device.
Text records use the browser's persistent local storage and uploaded files use
IndexedDB. The Windows, iOS, and macOS wrappers preserve that same web storage
between launches. Data is device-local, so clearing browser data or uninstalling
the web app can remove it. Cross-device cloud sync is not enabled until a cloud
project is configured.

## Cloud database

The Supabase schema is versioned in `supabase/schema.sql`. The project uses
Supabase Auth and Row Level Security so cloud records can be isolated per user.
The current release continues to work offline with local storage. Cloud login
and synchronization can be enabled after the frontend authentication flow is
connected to this schema.

## Build locally

On macOS 12 or later with Xcode command-line tools installed:

```sh
./build-macos-app.command
./create-macos-installer.command
```

The generated app is `NEXUS.app`; the installer is `NEXUS-Installer.pkg`.
