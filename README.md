# Calendar Query Backend

A production-grade Django REST Framework backend that finds all month-year pairs where a given day of the month falls on a given day of the week within a year range.

**Example:**
Input: day=15, weekday=Saturday, start=2025, end=2027
Output: Feb-2025, Mar-2025, Nov-2025, Aug-2026, May-2027

---

## Quick Start (TL;DR)

Follow these steps in order to go from zero to a running server:

```bash
# 1. Clone and enter the project
git clone <repository-url> calendar_backend
cd calendar_backend

# 2. Create and activate virtual environment
python -m venv venv
# Windows PowerShell:
venv\Scripts\activate
# Linux / macOS:
# source venv/bin/activate

# 3. Install dependencies
pip install -r requirements.txt

# 4. Create .env from the example
# Windows:
copy .env.example .env
# Linux / macOS:
# cp .env.example .env

# 5. Edit .env — set your PostgreSQL password and any other values
# (see Environment Variables section below)

# 6. Create PostgreSQL database
# psql -U postgres -c "CREATE DATABASE calendar_db;"

# 7. Run migrations
python manage.py migrate

# 8. Verify the project is wired correctly
python manage.py check

# 9. Start the development server
python manage.py runserver

# 10. Open in browser
# http://127.0.0.1:8000/api/docs/       (Swagger UI)
# http://127.0.0.1:8000/api/search/?day_of_month=15&day_of_week=Saturday&year_start=2025&year_end=2027
```

---

## Table of Contents

1. [Architecture](#architecture)
2. [Project Structure](#project-structure)
3. [Prerequisites](#prerequisites)
4. [Setup](#setup)
5. [Environment Variables](#environment-variables)
6. [Database Setup (PostgreSQL)](#database-setup-postgresql)
7. [Cache Setup (Redis)](#cache-setup-redis)
8. [Running Migrations](#running-migrations)
9. [Create Admin User (Optional)](#create-admin-user-optional)
10. [Verify Project Setup](#verify-project-setup)
11. [Running the Development Server](#running-the-development-server)
12. [Accessing from Mobile / LAN](#accessing-from-mobile--lan)
13. [API Documentation (Swagger)](#api-documentation-swagger)
14. [API Endpoints](#api-endpoints)
15. [Testing with curl](#testing-with-curl)
16. [Retry Failed Logs](#retry-failed-logs)
17. [Common Pitfalls](#common-pitfalls)
18. [Failure Handling](#failure-handling)
19. [Scalability Notes](#scalability-notes)

---

## Architecture

```
Client Request
      |
      v
  +---------+     +--------------+     +-----------+
  |  Views   |--->|  Serializers  |--->| Validators |
  | (thin)   |    |  (validate)   |    | (rules)    |
  +----+-----+    +--------------+     +-----------+
       |
       +---> cache.py ---> Redis (get/set)
       |
       +---> algorithm.py ---> Pure computation
       |
       +---> logger.py ---> PostgreSQL (best-effort)
                                |
                                v (on failure)
                           Redis retry queue
```

**Layer responsibilities:**

| Layer | Files | Role |
|-------|-------|------|
| API | `views.py`, `urls.py`, `serializers.py` | Receive requests, validate, return responses |
| Business Logic | `algorithm.py`, `validators.py`, `utils.py` | Core computation, validation rules, helpers |
| Data Access | `models.py`, `cache.py`, `logger.py` | PostgreSQL model, Redis cache, DB logging |

---

## Project Structure

```
calendar_backend/
├── manage.py
├── requirements.txt
├── .env
├── .env.example
├── README.md
├── calendar_backend/
│   ├── __init__.py
│   ├── urls.py
│   ├── asgi.py
│   ├── wsgi.py
│   └── settings/
│       ├── __init__.py
│       ├── base.py            # Shared settings (DB, Redis, DRF, apps)
│       ├── development.py     # DEBUG=True, browsable API
│       └── production.py      # DEBUG=False, security hardening
└── calendar_api/
    ├── __init__.py
    ├── apps.py
    ├── admin.py
    ├── urls.py                # /api/search/ and /api/log/
    ├── models.py              # RequestLog model
    ├── serializers.py         # Input + output serializers
    ├── validators.py          # Input validation logic
    ├── algorithm.py           # Core date-matching algorithm
    ├── cache.py               # Redis read/write helpers
    ├── logger.py              # PostgreSQL log writer + retry queue
    ├── utils.py               # Query key, hashing, label helpers
    ├── views.py               # API endpoints (SearchView, LogView)
    ├── tests.py
    ├── migrations/
    │   ├── __init__.py
    │   └── 0001_initial.py
    └── management/
        └── commands/
            └── retry_failed_logs.py
```

---

## Prerequisites

- **Python** 3.10+
- **PostgreSQL** 13+
- **Redis** 6+ (optional — the app degrades gracefully without it)

---

## Setup

### 1. Clone the repository

```bash
cd /path/to/your/projects
git clone <repository-url> calendar_backend
cd calendar_backend
```

### 2. Create a virtual environment

```bash
python -m venv venv
```

### 3. Activate the virtual environment

**Windows (PowerShell):**
```powershell
venv\Scripts\activate
```

**Windows (CMD):**
```cmd
venv\Scripts\activate.bat
```

**Linux / macOS:**
```bash
source venv/bin/activate
```

### 4. Install dependencies

```bash
pip install -r requirements.txt
```

---

## Environment Variables

Copy the example file and fill in your values:

**Windows:**
```powershell
copy .env.example .env
```

**Linux / macOS:**
```bash
cp .env.example .env
```

Then edit `.env` with your actual values:

| Variable | Description | Default |
|----------|-------------|---------|
| `SECRET_KEY` | Django secret key | `your-secret-key` |
| `DEBUG` | Enable debug mode | `True` |
| `ALLOWED_HOSTS` | Comma-separated hosts | `127.0.0.1,localhost` |
| `DB_NAME` | PostgreSQL database name | `calendar_db` |
| `DB_USER` | PostgreSQL user | `postgres` |
| `DB_PASSWORD` | PostgreSQL password | `yourpassword` |
| `DB_HOST` | PostgreSQL host | `localhost` |
| `DB_PORT` | PostgreSQL port | `5432` |
| `REDIS_URL` | Redis connection URL | `redis://localhost:6379/0` |
| `REDIS_TTL_SECONDS` | Cache TTL in seconds | `86400` (1 day) |
| `MAX_YEAR_RANGE` | Maximum allowed year span | `200` |

---

## Database Setup (PostgreSQL)

### 1. Create the database

```sql
-- Connect to PostgreSQL as superuser
psql -U postgres

-- Create the database
CREATE DATABASE calendar_db;

-- Verify
\l
```

### 2. Update .env with your credentials

```
DB_NAME=calendar_db
DB_USER=postgres
DB_PASSWORD=yourpassword
DB_HOST=localhost
DB_PORT=5432
```

---

## Cache Setup (Redis)

### Install and start Redis

**Linux (apt):**
```bash
sudo apt install redis-server
sudo systemctl start redis
sudo systemctl enable redis
```

**macOS (Homebrew):**
```bash
brew install redis
brew services start redis
```

**Windows:**
Download from https://github.com/tporadowski/redis/releases or use WSL.

### Verify Redis is running

```bash
redis-cli ping
# Expected: PONG
```

### Update .env

```
REDIS_URL=redis://localhost:6379/0
```

> **Note:** Redis is optional. If Redis is not available, the application will still work correctly — it will simply compute every result fresh instead of serving from cache.

---

## Running Migrations

```bash
python manage.py migrate
```

Expected output:
```
Operations to perform:
  Apply all migrations: admin, auth, calendar_api, contenttypes, sessions
Running migrations:
  Applying calendar_api.0001_initial... OK
```

---

## Create Admin User (Optional)

If you want to access the Django admin panel at `/admin/`:

```bash
python manage.py createsuperuser
```

You will be prompted for a username, email (optional), and password.

Then log in at http://127.0.0.1:8000/admin/

> This is not required for using the API endpoints. The `/api/search/` and `/api/log/` endpoints are public and do not require authentication.

---

## Verify Project Setup

Before starting the server, confirm everything is wired correctly:

```bash
python manage.py check
```

Expected output:
```
System check identified no issues (0 silenced).
```

If you see errors, fix your `.env` or database configuration before proceeding.

---

## Running the Development Server

**Local only (default):**
```bash
python manage.py runserver
```

The server starts at http://127.0.0.1:8000/

**To allow access from other devices (mobile, other PCs on the same network):**
```bash
python manage.py runserver 0.0.0.0:8000
```

See [Accessing from Mobile / LAN](#accessing-from-mobile--lan) for additional setup.

---

## Accessing from Mobile / LAN

To call the API from a phone or another device on the same Wi-Fi network:

### 1. Start the server on all interfaces

```bash
python manage.py runserver 0.0.0.0:8000
```

### 2. Find your PC's local IP

**Windows (PowerShell):**
```powershell
ipconfig
```

Look for the **IPv4 Address** under your active network adapter (e.g. `192.168.1.42`).

**Linux / macOS:**
```bash
hostname -I
```

### 3. Add your IP to ALLOWED_HOSTS

Edit `.env` and add your LAN IP.

**Single LAN IP example:**
```
ALLOWED_HOSTS=127.0.0.1,localhost,192.168.1.42
```

**Multiple LAN IPs example (if needed):**
```
ALLOWED_HOSTS=127.0.0.1,localhost,192.168.1.42,192.168.1.50
```

You can list multiple hosts/IPs separated by commas.
Restart the server after changing `.env`.

### 4. Use http, not https

The Django development server only supports plain HTTP. From your phone use:

- `http://192.168.1.42:8000/api/search/?...`
- `http://192.168.1.42:8000/api/log/`
- `http://192.168.1.42:8000/api/docs/`

Do **not** use `https://` — it will fail.

### 5. Windows Firewall

If the phone cannot connect, allow inbound TCP traffic on port 8000:

1. Open **Windows Defender Firewall** > **Advanced Settings**
2. **Inbound Rules** > **New Rule**
3. Select **Port** > **TCP** > **Specific local port: 8000**
4. Allow the connection > Apply to all profiles > Give it a name (e.g. "Django Dev")

### 6. Same network required

The phone and PC must be on the **same Wi-Fi network**. Guest/isolated networks often block device-to-device traffic.

### 7. Android cleartext note

Android 9+ blocks plain `http://` by default. If your Android app cannot connect, you need to allow cleartext traffic in your app's network security config for your dev host IP.

---

## API Documentation (Swagger)

Once the server is running:

| URL | Description |
|-----|-------------|
| http://127.0.0.1:8000/api/docs/ | Swagger UI (interactive documentation) |
| http://127.0.0.1:8000/api/schema/ | OpenAPI 3.0 schema (JSON/YAML) |

The Swagger UI lets you test both endpoints directly from the browser.

> **Note about the "Authorize" popup:** Swagger may show an Authorize dialog with basicAuth and cookieAuth fields. These API endpoints are **public and do not require authentication**. Simply close the popup and test endpoints directly.

---

## API Endpoints

> **Important:** All URLs must end with a trailing slash (`/`).
> Use `/api/search/` and `/api/log/`, **not** `/api/search` or `/api/log`.
> POST requests to URLs without a trailing slash will fail with a 500 error because Django cannot redirect a POST while preserving the request body.

### 1. Search Endpoint

```
GET /api/search/
```

**Query Parameters:**

| Parameter | Type | Required | Constraints |
|-----------|------|----------|-------------|
| `day_of_month` | int | yes | 1-31 |
| `day_of_week` | string | yes | Sunday, Monday, Tuesday, Wednesday, Thursday, Friday, Saturday |
| `year_start` | int | yes | any year |
| `year_end` | int | yes | >= year_start, range <= 200 |

**Success Response (200):**
```json
{
  "query": {
    "day_of_month": 15,
    "day_of_week": "Saturday",
    "year_start": 2025,
    "year_end": 2027
  },
  "matches": [
    { "year": 2025, "month": 2, "label": "Feb-2025" },
    { "year": 2025, "month": 3, "label": "Mar-2025" },
    { "year": 2025, "month": 11, "label": "Nov-2025" },
    { "year": 2026, "month": 8, "label": "Aug-2026" },
    { "year": 2027, "month": 5, "label": "May-2027" }
  ],
  "result_count": 5,
  "source": "computed"
}
```

**Error Responses:**

| Status | When | Body |
|--------|------|------|
| 400 | Invalid input | `{"day_of_month": ["Ensure this value is greater than or equal to 1."]}` |
| 400 | Range too large | `{"error": "Year range cannot exceed 200 years"}` |
| 503 | Unexpected failure | `{"error": "Service temporarily unavailable"}` |

### 2. Log Endpoint

```
POST /api/log/
```

**Headers:**
```
Content-Type: application/json
```

**Request Body:**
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

**Field rules:**

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| `day_of_month` | int | yes | 1-31 |
| `day_of_week` | string | yes | Valid weekday name |
| `year_start` | int | yes | |
| `year_end` | int | yes | |
| `results` | array of objects | yes | Each: `{"year": int, "month": int, "label": "str"}`. Empty `[]` is valid. |
| `result_count` | int | yes | >= 0 |
| `source` | string | yes | Must be one of: `computed`, `cache`, `mobile_cache` |
| `platform` | string | no | Optional, max 20 chars |

**Success Response (200):**
```json
{ "status": "ok" }
```

**Error Responses:**

| Status | When | Body |
|--------|------|------|
| 400 | Invalid input | Serializer error details (field-level messages) |
| 500 | Unexpected failure | `{"error": "Internal server error"}` |

---

## Testing with curl

> **Windows PowerShell note:** The curl examples below use Linux/macOS syntax with `\` for line breaks and single quotes `'` for JSON. On Windows PowerShell:
> - Replace `\` line continuations with backtick `` ` ``
> - Replace single quotes `'` with double quotes `"` around the JSON body
> - Escape inner double quotes with backslash `\"`
>
> Alternatively, use **Git Bash** on Windows, which supports the Linux syntax as-is.

### Search -- valid request

```bash
curl "http://127.0.0.1:8000/api/search/?day_of_month=15&day_of_week=Saturday&year_start=2025&year_end=2027"
```

### Search -- invalid day_of_month

```bash
curl "http://127.0.0.1:8000/api/search/?day_of_month=0&day_of_week=Sunday&year_start=2020&year_end=2025"
```

### Search -- range too large

```bash
curl "http://127.0.0.1:8000/api/search/?day_of_month=15&day_of_week=Sunday&year_start=1800&year_end=2100"
```

### Search -- missing parameters

```bash
curl "http://127.0.0.1:8000/api/search/?day_of_month=15"
```

### Log -- valid request

**Linux / macOS / Git Bash:**
```bash
curl -X POST http://127.0.0.1:8000/api/log/ \
  -H "Content-Type: application/json" \
  -d '{
    "day_of_month": 15,
    "day_of_week": "Sunday",
    "year_start": 2020,
    "year_end": 2025,
    "results": [{"year": 2020, "month": 3, "label": "Mar-2020"}],
    "result_count": 1,
    "source": "mobile_cache",
    "platform": "mobile"
  }'
```

**Windows PowerShell:**
```powershell
curl -X POST http://127.0.0.1:8000/api/log/ `
  -H "Content-Type: application/json" `
  -d "{\"day_of_month\":15,\"day_of_week\":\"Sunday\",\"year_start\":2020,\"year_end\":2025,\"results\":[{\"year\":2020,\"month\":3,\"label\":\"Mar-2020\"}],\"result_count\":1,\"source\":\"mobile_cache\",\"platform\":\"mobile\"}"
```

### Log -- invalid source value

```bash
curl -X POST http://127.0.0.1:8000/api/log/ \
  -H "Content-Type: application/json" \
  -d '{
    "day_of_month": 15,
    "day_of_week": "Sunday",
    "year_start": 2020,
    "year_end": 2025,
    "results": [],
    "result_count": 0,
    "source": "invalid_source"
  }'
```

---

## Retry Failed Logs

When PostgreSQL is temporarily down, failed log entries are pushed to a Redis retry queue. To replay them:

```bash
python manage.py retry_failed_logs
```

**Output examples:**

```
Starting retry of failed logs...
No failed logs in the queue.
```

```
Starting retry of failed logs...
  Total entries found:  5
  Successfully written: 5
  Still failing:        0

All 5 entries replayed successfully.
```

You can schedule this as a cron job:

```bash
# Every 5 minutes (Linux)
*/5 * * * * cd /path/to/project && venv/bin/python manage.py retry_failed_logs
```

---

## Common Pitfalls

### Trailing slash required on all URLs

All API endpoints require a trailing slash:
- `/api/search/` (not `/api/search`)
- `/api/log/` (not `/api/log`)

POST requests to URLs without a trailing slash will return a **500 error** because Django's `APPEND_SLASH` middleware cannot redirect a POST while preserving the request body.

### Swagger "Authorize" popup

When opening the Swagger UI at `/api/docs/`, you may see an "Authorize" button with basicAuth and cookieAuth fields. **Ignore it.** Both API endpoints are public and require no authentication. Close the popup and test directly.

### HTTPS does not work with the dev server

The Django development server (`runserver`) only supports **plain HTTP**. If your client sends an HTTPS request to the dev server, it will fail. Always use `http://`.

### Windows PowerShell curl differences

PowerShell's `curl` is an alias for `Invoke-WebRequest`, which behaves differently from Linux curl. If you see unexpected errors:
- Use **Git Bash** instead of PowerShell for the curl examples in this README
- Or use `curl.exe` explicitly (e.g. `curl.exe "http://..."`)
- JSON bodies in PowerShell require double quotes with escaped inner quotes: `"{\"key\":\"value\"}"`

### Field names are snake_case

The API uses `snake_case` for all field names: `day_of_month`, `day_of_week`, `year_start`, `year_end`, `result_count`, `mobile_cache`. Do not use camelCase (`dayOfMonth`) — the request will fail validation.

### Content-Type header required for POST

The `POST /api/log/` endpoint requires `Content-Type: application/json`. Without it, Django will not parse the request body and all fields will appear missing.

---

## Failure Handling

| Scenario | Behaviour | API Impact |
|----------|-----------|------------|
| **Redis down** | Cache read/write silently skipped, warning logged | None — algorithm runs every time |
| **PostgreSQL log write fails** | Payload pushed to Redis retry queue | None — result still returned |
| **Both Redis and PostgreSQL down** | Log entry lost, errors logged | None — result still returned |
| **Invalid input** | 400 returned immediately | No Redis or DB touched |
| **Year range too large** | 400 returned immediately | No computation performed |
| **Unexpected error in search** | 503 with clean JSON | No stack trace exposed |
| **Unexpected error in log** | 500 with clean JSON | No stack trace exposed |

---

## Scalability Notes

- **Stateless API** — can run multiple instances behind a load balancer.
- **Shared Redis** — cache is consistent across all instances.
- **PostgreSQL connection pooling** — ready for tools like PgBouncer.
- **Rate limiting** — can be added at nginx / load balancer level.
- **Algorithm performance** — O(Y x 12), completes in under 1ms for typical ranges.
- **Async logging** — can be offloaded to Celery if write volume demands it.
- **Retry queue** — survives PostgreSQL outages without data loss (while Redis is up).
