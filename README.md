# Larder

Larder is a portrait-only iPhone app for tracking groceries, stock, and expiry dates. The native SwiftUI client connects to an HTTP API backed by SQLite. Sign in to the same account on multiple iPhones to access the same pantry.

## Run on a Mac

Requires Xcode 16 or newer, an iPhone simulator with iOS 17 or newer, and Python 3.9 or newer. Open Xcode once to finish its setup and install an iOS simulator runtime.

1. Extract the ZIP.
2. Open Terminal in the extracted `Larder` folder and run `./run-ios.sh`.
3. In Larder, choose **Create an account** and register with an email address and a password of at least eight characters.
4. Tap **+** to stock your first item. Keep the launcher terminal open while you use the local server.

The launcher starts the API on your Mac, picks an iPhone simulator, builds the shared Xcode scheme, and opens the app. Data stays in `Backend/data/larder.sqlite3` between runs. To use a specific simulator, run `LARDER_SIMULATOR="iPhone 16" ./run-ios.sh` with a simulator you have installed.

To run directly from Xcode, start `./run-server.sh` in Terminal, open `Larder.xcodeproj`, choose the **Larder** scheme and an iPhone simulator, then press **Run**. The default simulator API address is `http://localhost:8765`.

## Use online from an iPhone

Deploy the included API on a host reachable from the internet. The included Docker Compose configuration runs Larder behind Caddy with HTTPS and keeps the SQLite data in a named volume.

1. Point a DNS name at a server with Docker and Docker Compose. Make TCP ports 80 and 443 reachable so Caddy can get and renew the certificate.
2. Copy the project to the server, open the `Backend` directory, and run the following command with your own DNS name.

   ```sh
   LARDER_DOMAIN=pantry.example.com docker compose up -d --build
   ```

3. Open `https://pantry.example.com/health` with your hostname. The response reports `"service": "larder"` and `"status": "ok"`.
4. In Larder’s sign-in screen, open **Connection** using the server icon. Save the HTTPS address and then create an account on that server. Sign in to that same server and account on other devices. Pull down on Dashboard or Pantry to refresh on demand.

For a physical iPhone, open the Xcode project, select the **Larder** target, choose your team under **Signing & Capabilities**, select your iPhone, and press **Run**. App signing and Developer Mode follow Xcode’s device prompts. Use the deployed HTTPS URL on the iPhone. You can also set a default server for simulator builds with `LARDER_API_URL=https://pantry.example.com ./run-ios.sh`. An address already saved under **Connection** takes precedence.

The Docker Compose deployment uses one API instance and a persistent `pantry-data` volume. Back up that volume for hosted use. Use `docker compose down` to stop the service while keeping its data.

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
| Dashboard | Total items, expiring soon, expired, out-of-stock alerts, and the five most recently added items. Each metric opens the matching pantry view. |
| Pantry list | Scrollable rows with thumbnail, name, storage location, expiry date, and freshness. |
| Add, view, edit, and delete | Dedicated form and details screens. Set the category, location, quantity, date, and notes. Delete uses a confirmation and updates the server. |
| Search and filters | Case-insensitive, accent-insensitive name search. Combine category, location, and availability filters. |
| Freshness | Expired before today, Expiring Soon from today through the next three days, and Fresh starting four days out. Quantity zero separately marks an item out of stock. |
| iPhone and MVVM | Portrait-only SwiftUI app with separate views, models, and view models, original category thumbnails and app icon, plus a shared Xcode scheme. |

`iOS/App` contains app entry and navigation. `iOS/Features` contains the screens, view models, and feature-specific models. `iOS/Core` contains shared models, date rules, and the networking client. `Backend` contains the API and hosting configuration. The site address and biometric preference remain on each device. Pantry data lives in the account’s database records.

## Run checks

```sh
./verify.sh
./verify.sh --swift
```

The first command tests the live API using temporary data, including login, logout, validation, account isolation, stock changes, stale edits, retries, and persistence across server restarts. The second also checks Swift source syntax, type-checks the shared client and inventory view model with warnings treated as errors, and runs the Swift client against a temporary API to check two-session sync, search, filters, dashboard totals, and expiry status. Use Xcode for the full iPhone app build and device or simulator checks.
