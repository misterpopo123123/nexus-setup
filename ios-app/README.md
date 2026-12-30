# NEXUS iOS wrapper

This native SwiftUI app displays the deployed NEXUS site in a `WKWebView`. Navigation on `misterpopo123123.github.io` stays in the app; links to other sites are opened by Safari. The web view uses its default persistent website data store, so cookies and local website data persist between app launches. The app targets iOS 16 and uses only Apple frameworks.

## Run in the iOS Simulator

1. Install Xcode and its iOS Simulator runtime.
2. Open `NEXUS.xcodeproj` in Xcode.
3. Select the **NEXUS** scheme and an iOS 16-or-newer simulator.
4. Build and run with **Product → Run**.

Or build from this directory in Terminal:

```sh
xcodebuild -project NEXUS.xcodeproj -scheme NEXUS \
  -destination 'platform=iOS Simulator,name=iPhone 16' build
```

Replace the simulator name with one installed on your Mac if needed.

Every push to `main` also builds the project for a generic iOS Simulator in
GitHub Actions. This checks the native wrapper without requiring an Apple
signing certificate or publishing an App Store binary.

## Run on a device

1. Connect and trust the iPhone or iPad, then open the project in Xcode.
2. Select the device as the run destination.
3. In **Signing & Capabilities**, enable **Automatically manage signing** and select your Apple ID's **Personal Team**. Change the bundle identifier if Xcode reports that it is already in use.
4. Run from Xcode and, if prompted, trust the developer profile in the device's Settings.

A free Apple Personal Team can provision and test the app on a device; that provisioning expires after 7 days and must be renewed to continue testing. App Store or TestFlight distribution requires paid Apple Developer Program membership.
