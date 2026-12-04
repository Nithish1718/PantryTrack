# Larder

Larder is a portrait-only iPhone app for tracking groceries, stock, and expiry dates. Sign in with one account to access the same pantry across devices through the Python API and SQLite. The app build supplies the server address.

## Run on a Mac

Requires Xcode 16 or newer, an iPhone simulator with iOS 17 or newer, and Python 3.9 or newer. Open Xcode once to finish its setup and install an iOS simulator runtime.

1. Extract the ZIP.
2. Open Terminal in the extracted `Larder` folder and run `./run-ios.sh`.
3. In Larder, choose **Create an account** and register with an email address and a password of at least eight characters.
4. Tap **+** to stock your first item. Keep the launcher terminal open while you use the local server.

The launcher starts the API on your Mac, picks an iPhone simulator, builds the shared Xcode scheme, and opens the app. Data stays in `Backend/data/larder.sqlite3` between runs. To use a specific simulator, run `LARDER_SIMULATOR="iPhone 16" ./run-ios.sh` with a simulator you have installed.

To run directly from Xcode, start `./run-server.sh` in Terminal, open `Larder.xcodeproj`, choose the **Larder** scheme and an iPhone simulator, then press **Run**. The default simulator API address is `http://localhost:8765`.

## Run online on a physical iPhone

Deploy one copy of the API on a server reachable by the iPhone. The Docker Compose configuration runs Larder behind Caddy with HTTPS and keeps the SQLite database in the persistent `pantry-data` volume.

1. Point a DNS name at a server with Docker and Docker Compose. Make TCP ports 80 and 443 reachable so Caddy can obtain and renew its certificate.
2. Copy the project to the server, open the `Backend` directory, and run this command with your own DNS name.

   ```sh
   LARDER_DOMAIN=pantry.example.com docker compose up -d --build
   ```

3. Visit `https://pantry.example.com/health` using your hostname. Check that the response reports `"service": "larder"` and `"status": "ok"`.
4. On your Mac, open `Larder.xcodeproj`. Select the **Larder** target and choose your Apple development team under **Signing & Capabilities**.
5. Under **Build Settings**, select **All**, search for `LARDER_API_URL`, and set it to your deployed HTTPS base URL. Use the base URL without `/health` or `/v1`. Set it for the build configuration you are running.
6. Connect and unlock an iPhone running iOS 17 or newer. Accept any Trust or Developer Mode prompts. Select your iPhone as the run destination in Xcode and press **Run**.
7. Open Larder and create an account or sign in to that server. To see changes made on another device, sign in to the same account and pull down on **Pantry** or **Dashboard**.

To test the hosted server from your simulator, use `LARDER_API_URL=https://pantry.example.com ./run-ios.sh` with your server address. A simulator build with an empty server setting uses `http://localhost:8765`. A physical iPhone build requires an HTTPS address.

Account records created in the older offline version belong to that installation. Create a server account to start an online pantry. Existing server accounts and groceries are available if this build uses the same server address.

## Check Face ID or Touch ID

1. Enroll Face ID or Touch ID on your iPhone. In Simulator, choose **Features → Face ID → Enrolled** before signing in, then reopen Larder if it was already running.
2. Sign in with your password and leave **Use Face ID next time** or **Use Touch ID next time** enabled. The app protects the saved session with the device’s biometric Keychain.
3. Quit and relaunch Larder. In Simulator, use **Features → Face ID → Matching Face** while the prompt is shown. On iPhone, authenticate normally.
4. To check fallback, cancel or reject the prompt and sign in with your password. You can also test locally with **Settings → Lock pantry**, then tap the biometric unlock button.

Biometrics are set up per device after a successful password sign-in. Sessions expire after 30 days. **Sign out** clears the device’s saved session.

## Project requirements

| Requirement | Implementation |
| --- | --- |
| Biometric authentication | Face ID and Touch ID on launch after enrollment. Email and password registration and sign-in with validation. |
| Dashboard | Total items, expiring soon, expired, out-of-stock alerts, and up to three recently added items. Each metric opens the matching pantry view. |
| Pantry list | Scrollable rows with thumbnail, name, storage location, expiry date, and freshness. |
| Add, view, edit, and delete | Dedicated form and details screens. Set the category, location, quantity, date, and notes. Delete uses a confirmation and updates the server. |
| Search and filters | Case-insensitive, accent-insensitive name search. Combine category, location, and availability filters. |
| Freshness | Expired before today, Expiring Soon from today through the next three days, and Fresh starting four days out. Quantity zero separately marks an item out of stock. |
| One online sign-in | The backend address is configured when the app is built. Users sign in or create a server account. |
| Quick stock updates | Tap **Use one** or **Add one** from an item's details. |
| Daily expiry reminder | Set a daily time under **Settings** to receive a notification to check the pantry. |
| iPhone and MVVM | Portrait-only SwiftUI app with separate views, models, and view models, original category thumbnails and app icon, plus a shared Xcode scheme. |

`iOS/App` contains app entry and navigation. `iOS/Features` contains the screens, view models, and feature-specific models. `iOS/Core` contains shared models, date rules, and the networking client. `Backend` contains the API and hosting configuration. The build settings supply the server address, the biometric preference stays on the device, and pantry data lives in the account’s SQLite records.

## Run checks

```sh
./verify.sh
./verify.sh --swift
```

The first command tests the live API using temporary data, including login, logout, validation, account isolation, stock changes, stale edits, retries, and persistence across server restarts. The second also checks Swift source syntax, type-checks the shared client and inventory view model with warnings treated as errors, and runs the Swift client against a temporary API to check two-session sync, server build configuration, search, filters, dashboard totals, the three-item limit, and expiry status. Use Xcode for the full iPhone app build and device or simulator checks.
