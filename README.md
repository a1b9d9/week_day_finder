# Weekday Finder (Flutter)

A Flutter mobile client that finds which **months of the year** (within a year range) have a given **day-of-month** falling on a given **weekday** (e.g. _"the 15th was a Sunday in..."_). It talks to a Django backend, caches results locally, and logs queries for analytics. The server URL is configurable at runtime from the UI.

---

## Table of contents

1. [What this project does](#what-this-project-does)
2. [Architecture overview](#architecture-overview)
3. [Project structure](#project-structure)
4. [Prerequisites](#prerequisites)
5. [Pre-built release APK (Google Drive)](#pre-built-release-apk-google-drive)
6. [Run from A to Z](#run-from-a-to-z)
7. [Configuring the server URL from the UI](#configuring-the-server-url-from-the-ui)
8. [How the backend is called](#how-the-backend-is-called)
9. [Local cache (SQLite)](#local-cache-sqlite)
10. [Troubleshooting](#troubleshooting)
11. [Tech stack](#tech-stack)

---

## What this project does

Given:

- a **day of month** (1–31),
- a **day of week** (Sunday … Saturday),
- a **year range** (`yearStart`, `yearEnd`),

the app asks the backend for every `(year, month)` where that day-of-month falls on that weekday, then displays the matches.

Key behaviors implemented in the client:

- **Offline-first cache.** Every successful server response is stored in a local SQLite cache keyed by the normalized query. Re-running the same query returns instantly from cache and fires off a background log request (`source = "mobile_cache"`) without blocking the UI.
- **Connectivity check.** If there is no saved cache and no internet, the app returns a clean `NetworkFailure` instead of crashing on a Dio timeout.
- **Clean-architecture layering.** Presentation (BLoC + screens) → Domain (entities + use cases + repo contract) → Data (Dio remote source + SQLite local source + repo impl). Domain has no Flutter, Dio, or SQLite imports.
- **Typed errors.** `Either<Failure, T>` (dartz) across the domain boundary; `ServerException` / `CacheException` / `NetworkException` exist only inside the data layer and are mapped to `Failure`s by the repository.
- **Runtime-configurable API base URL.** A settings icon on the top-right of the search screen opens a dialog to change the base URL. The new URL is persisted via `shared_preferences` and applied live to the shared Dio client — no app restart.
- **Background logging.** `POST /api/log/` is fire-and-forget and never blocks the critical path; failures are swallowed.

---

## Architecture overview

```
Presentation (search screen, results screen, BLoC)
       │  calls use cases, emits states
       ▼
Domain       (QueryEntity, QueryRepository, GetQueryResult)
       │  returns Either<Failure, Entity>
       ▼
Data         (QueryModel, Dio remote source, SQLite local source, repo impl)
       │
       ▼
External     (Django API, device SQLite, SharedPreferences, connectivity)
```

- **`DioClient`** is a singleton managed by GetIt. Its `baseUrl` is loaded from `SharedPreferences` before first use and can be swapped at runtime.
- **`LocalDataSource`** uses `sqflite` and owns the `local_query_cache` table.
- **`RemoteDataSource`** talks to `/api/search/` (GET) and `/api/log/` (POST).
- **`QueryRepositoryImpl`** orchestrates: check cache → check connectivity → call remote → write cache.
- **`QueryBloc`** is dispatched from the UI; it only calls the `GetQueryResult` use case and emits `QueryLoading`, `QueryLoaded`, `QueryEmpty`, or `QueryError`.

---

## Project structure

```
weekday_finder/
├── lib/
│   ├── core/
│   │   ├── config/
│   │   │   └── base_url_config.dart        # SharedPreferences-backed base URL storage
│   │   ├── errors/                         # exceptions, failures, failure messages
│   │   ├── network/
│   │   │   ├── api_endpoints.dart          # default base URL + endpoint paths
│   │   │   ├── dio_client.dart             # singleton Dio wrapper, supports live base URL swap
│   │   │   └── network_info.dart           # connectivity check
│   │   └── usecase/
│   │       └── usecase.dart                # base UseCase<Type, Params> contract
│   │
│   ├── features/
│   │   ├── query/
│   │   │   ├── data/
│   │   │   │   ├── datasources/            # local (sqflite) + remote (Dio)
│   │   │   │   ├── models/                 # QueryModel (fromJson / toJson)
│   │   │   │   └── repositories/           # QueryRepositoryImpl
│   │   │   ├── domain/
│   │   │   │   ├── entities/               # pure QueryEntity
│   │   │   │   ├── repositories/           # QueryRepository contract
│   │   │   │   └── usecases/               # GetQueryResult
│   │   │   └── presentation/
│   │   │       ├── controllers/            # QueryBloc + events + states
│   │   │       └── screens/                # SearchScreen, ResultsScreen
│   │   └── settings/
│   │       └── presentation/
│   │           └── widgets/
│   │               └── server_settings_dialog.dart   # runtime base URL editor
│   │
│   ├── injection_container.dart            # GetIt wiring
│   └── main.dart
│
├── pubspec.yaml
└── README.md
```

---

## Prerequisites

- **Flutter SDK** — Dart `^3.11.4` (matches `pubspec.yaml`).
- **Android Studio** or **Xcode** for device/emulator.
- A running **Django backend** exposing:
  - `GET /api/search/?day_of_month=…&day_of_week=…&year_start=…&year_end=…`
  - `POST /api/log/` (snake_case body; see [How the backend is called](#how-the-backend-is-called))

Verify Flutter first:

```bash
flutter --version
flutter doctor
```

---

## Pre-built release APK (Google Drive)

You can install a **release build** of the app without compiling locally:

**Download:** [weekday.apk on Google Drive](https://drive.google.com/file/d/1knXeCfRCR0h0-HhTxK2rMILK8wN8ARxt/view?usp=sharing)

**Important:** This app is **not standalone**. It expects your **Django backend** to be running and reachable (see [How the backend is called](#how-the-backend-is-called)). Before using the APK:

1. Start the API on your machine or server (for example `python manage.py runserver 0.0.0.0:8000`).
2. On the phone, open the app and tap the **settings** icon (top-right on the search screen).
3. Set the **base URL** to match your setup (for a physical phone on the same Wi‑Fi, use your PC’s LAN address, e.g. `http://192.168.x.x:8000`; Android emulator often uses `http://10.0.2.2:8000`).

If the backend is down or the URL is wrong, searches will fail until you fix connectivity and the saved URL.

---

## Run from A to Z

### 1. Clone and enter the project

```bash
cd path/to/weekday_finder
```

### 2. Install dependencies

```bash
flutter pub get
```

### 3. Start the Django backend (so the phone/emulator can reach it)

On the machine running Django, bind to all interfaces (**not** just `localhost`) so phones on the same Wi-Fi can connect:

```bash
python manage.py runserver 0.0.0.0:8000
```

On Windows, allow inbound TCP `8000` in Windows Defender Firewall the first time.

### 4. Pick the right base URL for your run target

| Run target                          | Base URL to use                          |
| ----------------------------------- | ---------------------------------------- |
| Android **emulator**                | `http://10.0.2.2:8000`                   |
| iOS **simulator**                   | `http://127.0.0.1:8000`                  |
| **Physical phone** on the same Wi-Fi| `http://<your-pc-lan-ip>:8000` (e.g. `http://192.168.1.13:8000`) |

You can find your PC's LAN IP with `ipconfig` (Windows) / `ifconfig` or `ip addr` (macOS/Linux).

You have **two ways** to set the base URL:

**Option A — set the default once in code** (used on first launch):

Edit `lib/core/network/api_endpoints.dart`:

```dart
static const String defaultBaseUrl = 'http://192.168.1.13:8000';
```

**Option B — change it from the UI at any time** (preferred, persists across restarts):

See [Configuring the server URL from the UI](#configuring-the-server-url-from-the-ui).

### 5. List connected devices and run

```bash
flutter devices
flutter run                    # picks a default device
# or target a specific one:
flutter run -d emulator-5554
flutter run -d <device-id>
```

### 6. Build a release APK (optional)

```bash
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

---

## Configuring the server URL from the UI

On the **top-right of the search screen** there is a settings icon. Tap it to open the **Server Settings** dialog.

- The text field is prefilled with the current base URL.
- Enter a full URL, for example:

  ```
  http://192.168.1.13:8000
  ```

- Validation: must be an absolute URL with `http` or `https` scheme and a non-empty host. Trailing slashes are stripped.
- **Save** persists the value via `shared_preferences` and swaps the base URL on the shared `Dio` instance **live** — no restart.
- **Reset to default** refills the field with `ApiEndpoints.defaultBaseUrl` (you still need to press Save).

Under the hood:

- `BaseUrlConfig.save(url)` → `SharedPreferences`
- `DioClient.updateBaseUrl(url)` → mutates `dio.options.baseUrl`
- On next app launch, `injection_container.dart` calls `BaseUrlConfig.load()` **before** creating `DioClient` so the very first request targets the saved URL.

---

## How the backend is called

### Search (GET)

```
GET /api/search/?day_of_month=15&day_of_week=Sunday&year_start=2020&year_end=2025
```

Expected response (abridged):

```json
{
  "query": {
    "day_of_month": 15,
    "day_of_week": "Sunday",
    "year_start": 2020,
    "year_end": 2025
  },
  "matches": [
    { "year": 2020, "month": 3, "label": "Mar-2020" }
  ],
  "result_count": 1,
  "source": "computed"
}
```

### Log (POST, fire-and-forget)

```
POST /api/log/
Content-Type: application/json
```

Body (snake_case, `results` not `matches`):

```json
{
  "day_of_month": 15,
  "day_of_week": "Sunday",
  "year_start": 2020,
  "year_end": 2025,
  "results": [
    { "year": 2020, "month": 3, "label": "Mar-2020" }
  ],
  "result_count": 1,
  "source": "mobile_cache",
  "platform": "mobile"
}
```

Field rules enforced by the backend:

- `day_of_month`: integer 1–31
- `day_of_week`: weekday name, any casing
- `year_start` / `year_end`: integers
- `results`: array of `{ year, month, label }` (empty array allowed)
- `result_count`: integer ≥ 0
- `source`: one of `"computed"`, `"cache"`, `"mobile_cache"` (this app always sends `"mobile_cache"` on cache hits)
- `platform`: optional string, max 20 chars

The app only sends the log on **cache hits** (background, non-blocking).

---

## Local cache (SQLite)

- Engine: `sqflite`
- Database: `weekday_finder.db`
- Table: `local_query_cache`
- Key: `query_key = "${dayOfWeek.toLowerCase()}|$dayOfMonth|$yearStart|$yearEnd"`
- Conflict policy: `ConflictAlgorithm.replace`
- `matches` is stored as a JSON-encoded `TEXT` column.

Clearing the cache requires uninstalling the app (or adding a "clear cache" button — not implemented).

> Note: `sqflite` targets Android/iOS. Running the app on **Windows/Linux/macOS desktop** would require adding `sqflite_common_ffi` and initializing FFI in `main.dart`. This is out of scope for the mobile build.

---

## Troubleshooting

- **`SocketException` / `Connection refused` on a physical phone**
  - The phone cannot reach `localhost`. Set the base URL to your PC's LAN IP via the settings dialog.
  - Ensure Django was started with `0.0.0.0:8000`, not just `python manage.py runserver`.
  - Check that the phone and PC are on the same Wi-Fi.
  - Open TCP `8000` in Windows Firewall.
- **`CLEARTEXT_NOT_PERMITTED` (Android)**
  - Android 9+ blocks plain HTTP by default. Either use `https://` or add a `network_security_config.xml` that allows cleartext for your dev IP.
- **Logs show a stale base URL after changing it in the dialog**
  - In-flight requests keep the previous base URL (Dio snapshots it per request). New requests after Save will use the updated URL.
- **Cache returning results from the wrong server after switching URLs**
  - The local SQLite cache is keyed by the query, not by server. If this matters during development, uninstall the app to reset the cache.
- **`dart analyze` passes but the app won't build**
  - Run `flutter clean && flutter pub get` and retry.

---

## Tech stack

- **Flutter** (Dart `^3.11.4`)
- **flutter_bloc** — state management
- **dartz** — `Either` for functional error handling
- **equatable** — value equality for entities / states / events
- **dio** — HTTP client (single shared instance with interceptors)
- **sqflite** + **path** — local query cache
- **shared_preferences** — persisted base URL
- **get_it** — dependency injection
- **internet_connection_checker_plus** — connectivity probe

---
