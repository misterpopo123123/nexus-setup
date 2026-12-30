# NEXUS for Windows

This is a small WinForms wrapper around the deployed NEXUS web app. It uses
Microsoft WebView2, so the app itself is not copied or bundled: the window
loads `https://misterpopo123123.github.io/nexus-setup/`.

WebView2 keeps its profile at `%LOCALAPPDATA%\NEXUS\WebView2`, so browser
storage (including the app's local data and service worker) persists between
launches and app upgrades. Uninstalling the wrapper does not remove this data.
External HTTP(S) links open in the Windows default browser; links within the
NEXUS app stay in the wrapper.

## Requirements

- Windows x64
- .NET 10 SDK
- Microsoft Edge WebView2 Evergreen Runtime
- Inno Setup 6

The WebView2 Runtime is a separate Microsoft prerequisite and is commonly
already present on Windows. If needed, install it from the
[official WebView2 download page](https://developer.microsoft.com/microsoft-edge/webview2/).

## Build and create the unsigned installer

Run these commands in PowerShell from this directory on Windows:

```powershell
dotnet publish .\NEXUS.Windows.csproj -c Release
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" .\NEXUS-Setup.iss
```

The first command publishes a self-contained .NET x64 app to
`bin\Release\net10.0-windows\win-x64\publish`. The second packages that output
into `dist\NEXUS-Setup-unsigned.exe`. If Inno Setup is installed elsewhere,
replace its `ISCC.exe` path accordingly. The installer is unsigned; Windows
SmartScreen may display a warning.

The installer is per-user and does not require administrator privileges. This
project only documents a Windows build path; the installer must be built on a
Windows host with the listed tools installed.
