# Local Public Transportation Information and Route Assistance System

**App Name:** NammaTransit  
**Sample City:** Bengaluru (Bangalore), India — *all schedules, fares, frequencies, facilities, delay alerts, and demo accounts are clearly labelled sample data.*  
**Stack:** One shared **Flutter** codebase (Android, iOS, Web) + **Node.js / Express** backend + **MongoDB** database.  
**Connectivity:** Works online only (OpenStreetMap tiles + live REST API).

---

## Features Implemented (Mobile + Web)

1. **Location Detection:** Live GPS via `geolocator` with manual stop search fallback.
2. **Public Transit Map & Services:** Interactive `flutter_map` (OpenStreetMap) showing bus & metro route lines, stops, schedules, peak/off-peak frequencies, and fare rules.
3. **Multi-Modal Journey Planner:** Start & destination search returning **bus**, **metro**, **walking**, and **combined** options with estimated time, fare (₹), distance (km), transfers, and step-by-step legs.
4. **Route Sorting:** Sort results by **Fastest**, **Cheapest**, or **Fewest Transfers**.
5. **Nearby Transport Facilities:** Bus stops, metro stations, auto stands, taxi stands, and parking with distance, walking minutes, compass direction, in-app walking line, and external OpenStreetMap directions.
6. **Accessibility & Multilingual:** Full **English**, **Hindi (हिन्दी)**, and **Kannada (ಕನ್ನಡ)** UI + stop/route/alert names, **Voice Search** (`speech_to_text`), and a **Large Readable Text** toggle.
7. **Money & CO₂ Savings:** Compares each transit route against a private vehicle (**Petrol Car**, **Diesel Car**, or **Scooter/Bike**), with trip logging and cumulative savings tracker.
8. **Accounts, Favorites & Alerts:** JWT login/registration, saved favorite routes with one-tap relaunch, and live delay alerts (info/warning/critical).
9. **Web-Only Admin Panel:** Full CRUD management for **Stops**, **Routes / Schedules / Fares**, **Delay Alerts**, and **Facilities** (accessible only on Web with an Admin login).

---

## Layout Summary

| Platform | Layout |
| --- | --- |
| **Mobile (Android / iOS)** | Bottom navigation bar, full-screen interactive map, large accessible buttons. |
| **Web (Desktop / Wide Browser)** | Persistent side menu, route planner results displayed **beside the map**. |
| **Admin Panel** | **Web only** (hidden in mobile navigation; displays a web-only notice if opened directly on mobile). |

---

## Project Structure

```
Transport/
├── backend/                     # Node.js + Express + MongoDB API
│   ├── .env.example
│   ├── package.json
│   └── src/
│       ├── server.js            # Express app & route mounting
│       ├── seed.js              # Seeds clearly labelled Bengaluru sample data
│       ├── config/db.js         # MongoDB connection
│       ├── middleware/auth.js   # JWT & Admin role guard
│       ├── models/              # User, Stop, Route, Facility, Alert, TripHistory
│       ├── routes/              # auth, stops, routes, journey, facilities, alerts, favorites, admin
│       ├── utils/               # geo.js (Haversine/savings), routing.js (multi-modal planner)
│       └── data/seedData.js     # Bengaluru sample data
└── app/                         # Shared Flutter app (Android, iOS, Web)
    ├── pubspec.yaml
    ├── web/index.html
    └── lib/
        ├── main.dart
        ├── app.dart
        ├── config/api_config.dart
        ├── l10n/app_strings.dart
        ├── models/models.dart
        ├── services/            # api, location, voice, storage
        ├── state/app_state.dart
        ├── theme/app_theme.dart
        ├── widgets/             # transit_map, voice_search_field, route_card, savings_banner
        └── screens/             # explore_map, journey_planner, routes, nearby, alerts_favorites, settings, auth, admin, home_shell
```

---

## Demo Accounts (Sample Data)

| Role | Email | Password |
| --- | --- | --- |
| **Commuter** | `user@transit.demo` | `user123` |
| **Admin (Web only)** | `admin@transit.demo` | `admin123` |

---

## One-Click Scripts (Pre-Configured)

All required Android permissions, iOS `Info.plist` keys, `Podfile`, Gradle config, `web/manifest.json`, and `backend/.env` are **already created** in this project.

| Script | Purpose |
| --- | --- |
| `scripts/1-start-backend.ps1` | Installs npm deps, seeds MongoDB (with `-Seed`), and starts API on `http://localhost:5000` |
| `scripts/2-run-web.ps1` | Runs Flutter Web on `http://localhost:8080` |
| `scripts/3-run-android.ps1` | Auto-detects your PC Wi-Fi IP and runs the app on a connected Android phone |
| `scripts/4-build-apk.ps1` | Auto-detects your PC IP (or accepts `-ApiUrl`) and builds the release APK |
| `scripts/5-build-ios.sh` | **Mac only** — runs `flutter pub get`, `pod install`, and runs/builds the iOS IPA |

Example usage:
```powershell
# Start backend + seed sample data (first time)
.\scripts\1-start-backend.ps1 -Seed

# Run website on http://localhost:8080
.\scripts\2-run-web.ps1

# Run on Android phone (USB Debugging on, same Wi-Fi)
.\scripts\3-run-android.ps1

# Build release APK (or pass a deployed HTTPS URL)
.\scripts\4-build-apk.ps1
.\scripts\4-build-apk.ps1 -ApiUrl "https://your-api-domain.com/api"
```

---

## Step 1: Set Up & Run the Backend (Node.js + MongoDB)

### Prerequisites
- **Node.js** 18+ (installed on this machine: `v26.13.1`)
- **MongoDB** — either:
  - **Local MongoDB Community Server**, OR
  - **MongoDB Atlas** free cloud cluster (paste its connection URI into `.env`)

### Commands
```powershell
cd backend

# 1. Install dependencies
npm install

# 2. Create environment file from example
Copy-Item .env.example .env
# Edit backend/.env if using MongoDB Atlas instead of mongodb://127.0.0.1:27017/local_transit_db

# 3. Seed Bengaluru sample data (run once)
npm run seed

# 4. Start API server (runs on http://localhost:5000)
npm start
```

Verify in your browser: `http://localhost:5000/api/health`

---

## Step 2: Prepare the Flutter Project (One-Time Setup)

> Flutter SDK is not currently on PATH on this computer. Install it from https://docs.flutter.dev/get-started/install/windows and verify with `flutter doctor`.

Because this repo contains all shared Flutter source files (`lib/`, `pubspec.yaml`, `web/index.html`), generate the native platform folders (`android/`, `ios/`, `web/`) once:

```powershell
cd app

# Generate platform folders without overwriting lib/ or pubspec.yaml
flutter create . --org com.localtransit --platforms=android,ios,web

# Fetch all Flutter packages
flutter pub get
```

### Add Required Mobile Permissions

#### Android — `app/android/app/src/main/AndroidManifest.xml`
Add inside `<manifest>` (above `<application>`):
```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.RECORD_AUDIO" />
```
If your backend runs over plain HTTP (`http://<PC-IP>:5000`), add `android:usesCleartextTraffic="true"` on the `<application>` tag during local development.

#### iOS — `app/ios/Runner/Info.plist`
Add inside `<dict>`:
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>We use your location to show nearby bus stops, metro stations, auto/taxi stands, and parking.</string>
<key>NSMicrophoneUsageDescription</key>
<string>We use the microphone for voice search of bus stops and metro stations.</string>
<key>NSSpeechRecognitionUsageDescription</key>
<string>We convert your voice to text to search transit stops in English, Hindi, or Kannada.</string>
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsArbitraryLoads</key>
  <true/>
</dict>
```

---

## Step 3: Run the Website (Flutter Web)

Keep the backend running on port `5000`, then in a second terminal:

```powershell
cd app
flutter run -d chrome
```

To build a production web bundle:
```powershell
flutter build web --dart-define=API_BASE_URL=https://your-api-domain.com/api
```
Output is generated in `app/build/web/`.

To open the **Admin Panel**, click **Admin** in the left side menu on Web and log in with `admin@transit.demo` / `admin123`.

---

## Step 4: Run the App on an Android Phone

1. Connect your Android phone with **USB Debugging** enabled (Developer Options), and make sure **both phone and PC are on the same Wi-Fi network**.
2. Find your PC's Wi-Fi IP address:
   ```powershell
   ipconfig
   ```
   Look for **IPv4 Address** (example: `192.168.1.15`).
3. Allow port `5000` through Windows Firewall if prompted.
4. Run the app pointing directly at your PC's IP:
   ```powershell
   cd app
   flutter run --dart-define=API_BASE_URL=http://192.168.1.15:5000/api
   ```
   *(Tip: You can also change the Backend API URL at any time inside the app's **Settings** screen!)*

---

## Step 5: Build the Android APK File

```powershell
cd app
flutter build apk --release --dart-define=API_BASE_URL=http://192.168.1.15:5000/api
```
Replace the URL with your deployed HTTPS backend URL for public distribution.

Your installable APK will be saved at:
```
app/build/app/outputs/flutter-apk/app-release.apk
```
Copy it to any Android phone and tap to install.

---

## Step 6: Run & Build for iOS *(Requires a Mac)*

Building or signing iOS apps **requires macOS and Xcode** (it cannot be built on Windows):

1. Copy the project folder to a Mac with **Flutter**, **Xcode**, and **CocoaPods** installed.
2. Open Terminal inside `app/` and run:
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   ```
3. Open `app/ios/Runner.xcworkspace` in Xcode, select your **Team** under *Signing & Capabilities*, and connect an iPhone (or start an iOS Simulator).
4. Run or build:
   ```bash
   # Run on iOS simulator / connected iPhone
   flutter run --dart-define=API_BASE_URL=https://your-api-domain.com/api

   # Build release IPA / archive
   flutter build ipa --release --dart-define=API_BASE_URL=https://your-api-domain.com/api
   ```

---

## API Endpoints Summary

| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `GET` | `/api/health` | Public | Server status & city metadata |
| `POST` | `/api/auth/register` | Public | Create commuter account |
| `POST` | `/api/auth/login` | Public | Sign in and receive JWT |
| `GET` | `/api/auth/me` | Auth | Current user profile & favorites |
| `PATCH` | `/api/auth/preferences` | Auth | Save language & large text setting |
| `GET` | `/api/stops` | Public | Search/list stops (with optional `lat`/`lng` distances) |
| `GET` | `/api/routes` | Public | List bus & metro routes, schedules, fares, stops |
| `POST` | `/api/journey/plan` | Public | Plan bus/metro/walk/combined routes & sort |
| `GET` | `/api/facilities/nearby` | Public | Nearby stops, stations, auto/taxi stands & parking |
| `GET` | `/api/alerts` | Public | Active delay alerts |
| `GET/POST/DELETE` | `/api/favorites` | Auth | Manage saved favorite routes |
| `POST` | `/api/favorites/log-trip` | Auth | Log completed trip for CO₂ & money savings |
| `GET` | `/api/admin/overview` | Admin | Dashboard counts |
| `POST/PUT/DELETE` | `/api/admin/stops` | Admin | Create, update, delete stops |
| `POST/PUT/DELETE` | `/api/admin/routes` | Admin | Create, update, delete routes, schedules & fares |
| `POST/PUT/DELETE` | `/api/admin/alerts` | Admin | Create, update, delete delay alerts |
| `POST/PUT/DELETE` | `/api/admin/facilities` | Admin | Create, update, delete transport facilities |
# Transport
