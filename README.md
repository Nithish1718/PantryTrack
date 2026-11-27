# PantryTrack

A portrait iPhone app for household grocery inventory. It uses SwiftUI and MVVM, stores inventory as local JSON, and works offline. The deployment target is iOS 17.

## Run it on the Mac

1. Double-click the ZIP to extract the **PantryTrack** folder.
2. Open **PantryTrack.xcodeproj** in Xcode 15 or later.
3. Select the **PantryTrack** scheme and an **iPhone simulator** using an iOS 17 or later runtime. If Xcode has no simulator runtime installed, download one from its settings.
4. Press **⌘R**. Create a PantryTrack password with at least eight characters.
5. To try the example dashboard, open **Profile → Load sample groceries** before adding your own items.

To run on a physical iPhone, connect it to the Mac and select it in Xcode. In the PantryTrack target’s **Signing & Capabilities** tab, select your development team and set a unique bundle identifier if Xcode requests one. Follow the device’s Developer Mode prompts if required.

See [Apple’s Xcode compatibility table](https://developer.apple.com/xcode/system-requirements/) to find a version that runs on your Mac.

## Try the app

- **Home** shows total item records, in-stock items expiring soon, in-stock expired items, out-of-stock items and recently added groceries. Tap a count to open its filtered list.
- **Pantry** searches names, categories and storage locations. Filters can be combined. Tap an item to see its details, edit it, or delete it with confirmation.
- **Add item** records the name, category, quantity, unit, storage location, expiry date and optional notes. Set quantity to zero to mark the item out of stock.
- **Profile** locks the app on demand and can load examples into an empty pantry.
- An expiry date is a local calendar day. Items are fresh with more than three days remaining, expiring soon with zero to three days remaining, and expired once the date has passed. Out-of-stock items have a separate badge and count. These labels track the date you enter.

## Unlocking

The first launch creates an app password. On later visits the unlock screen offers Face ID or Touch ID when enrolled, alongside the password. The app locks when it goes into the background. The password verifier lives in the iOS Keychain. There is no account server or password recovery, so keep your password somewhere safe.

For a simulator demo, enroll simulated biometrics using the Simulator’s **Features** menu. Lock the pantry, tap the biometric unlock button, then use the menu to simulate a matching biometric. The app password also works in the simulator.

## Project layout and checks

- **Models** holds grocery data, calendar-day rules, validation and search/filter criteria.
- **ViewModels** handles authentication state, inventory changes and dashboard summaries.
- **Views** holds SwiftUI screens and reusable components.
- **Services** handles authentication and local JSON persistence.
- **Assets.xcassets** holds the app icon.

Run `swift test` from the project folder to check the pantry rules and storage using Swift Package Manager. The included GitHub Actions workflow runs those tests and builds the unsigned iOS Simulator target when the project is pushed to GitHub. The Xcode project itself has no external dependencies.

On the Mac, verify the UI by loading samples, adding an item, editing it to zero stock, searching and filtering, deleting it, then relaunching and unlocking to check persistence. Try matching and non-matching biometrics and the password fallback.
