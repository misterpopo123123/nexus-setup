# NEXUS

NEXUS is a local-first notes and knowledge app with a macOS shell and optional
Apple Notes synchronization.

## Automatic publishing and updates

Every push to `main` triggers the GitHub Actions deployment. It publishes the
web app, `server.py`, a SHA-256 update manifest, and a freshly built macOS
installer.

- Web app: <https://misterpopo123123.github.io/nexus-setup/>
- Latest macOS installer: <https://misterpopo123123.github.io/nexus-setup/downloads/NEXUS-Installer.pkg>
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

## Build locally

On macOS 12 or later with Xcode command-line tools installed:

```sh
./build-macos-app.command
./create-macos-installer.command
```

The generated app is `NEXUS.app`; the installer is `NEXUS-Installer.pkg`.
