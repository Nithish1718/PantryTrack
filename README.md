# Larder

Larder is a SwiftUI iPhone app for tracking stored groceries, expiry dates, and stock. This branch uses Firebase Authentication for email and password sign-in and Cloud Firestore for pantry storage. The same account can access its pantry on multiple devices.

## Prepare the Firebase project

1. Register an Apple app using the exact bundle ID in **Larder → Signing & Capabilities** in Xcode. The default bundle ID is `org.larder.pantry`.
2. Download the app’s `GoogleService-Info.plist` from **Project settings → General → Your apps** and save it as `iOS/Firebase/GoogleService-Info.plist` in this checkout. Xcode includes the `Firebase` folder as an app resource. The file is ignored by Git.
3. In Firebase Console, open **Build → Authentication → Sign-in method** and enable **Email/Password**.
4. Open **Build → Firestore Database** and create the default database in production mode if it does not exist. In the **Rules** tab, paste the contents of this repository’s `firestore.rules` and click **Publish**. A project administrator can also publish the rules from this directory with `firebase deploy --only firestore:rules --project YOUR_PROJECT_ID`.
5. If signing requires another bundle ID, register that ID as another iOS app in the same Firebase project and download its matching configuration file.

An earlier Python/SQLite version remains available on the `larder-ios` branch. This Firebase branch starts with Firebase accounts and their own pantries. Importing earlier accounts or pantry records requires a separate migration.

## Build and test on iPhone

1. Open `Larder.xcodeproj` with Xcode 16 or newer and let Xcode resolve the Firebase Swift packages.
2. Select the **Larder** target and your development team under **Signing & Capabilities**.
3. Connect an iPhone with iOS 17 or newer, select it as the run destination, and press **Run**. Follow any Trust and Developer Mode prompts.
4. Create an account in Larder. Add a grocery, tap **Use one**, and confirm that the quantity changed. Sign in to the same account on a second phone and pull down on **Pantry** to see the update.

The simulator uses the same Firebase project. Select an iPhone simulator in Xcode or run `./run-ios.sh` on a Mac with an installed simulator. Firebase sign-in and pantry operations require internet access.

## Features

| Feature | Behavior |
| --- | --- |
| Account access | Sign in with email and password. Optional Face ID or Touch ID unlock is available on supported devices after the first password sign-in. |
| Dashboard | Total items, expiring soon, expired, out of stock, and up to three recently added groceries. |
| Pantry | Add, view, edit, delete, search, and filter by category, location, freshness, or stock status. |
| Quick stock updates | Tap **Use one** or **Add one** on an item. Quantity zero means out of stock. |
| Expiry tracking | Before today is expired. Today through the next three days is expiring soon. Four days or later is fresh. |
| Daily reminder | Set a daily notification time in **Settings → Daily expiry reminder**. |

Firestore stores items at `users/{uid}/items/{itemID}`. Rules require ownership and validate item fields. Firestore assigns the creation time, and item revision checks prevent an older edit from overwriting a newer one.

## Automated checks

```sh
./verify.sh --swift
firebase emulators:exec --only auth,firestore --project demo-larder "python3 Tests/test_firestore_rules.py"
```

The Swift check verifies the persisted record format, freshness logic, and dashboard limit. The emulator check verifies that signed-in owners can read and edit their pantry, other accounts are denied, and invalid quantities and revisions are rejected. The Python API checks cover the legacy backend included in `Backend/`. Use Xcode to verify Firebase SDK linking, sign-in, Face ID or Touch ID, and notification delivery on an iPhone.

## Verify Face ID

1. On an enrolled iPhone, sign in with your password and enable **Use Face ID next time**.
2. In Larder, open **Settings → Lock pantry**, then unlock with Face ID. Quit and relaunch to check the launch prompt.
3. Cancel the prompt and confirm email and password still open the pantry.
4. Sign out and relaunch. Confirm Larder requests sign-in before showing grocery data.

In a Face ID simulator, use **Features → Face ID → Enrolled** before signing in, then choose **Matching Face** or **Non-matching Face** while the prompt is visible.
