# Rhonalyn's POS & Inventory

Flutter Windows desktop POS and inventory system backed by a Dart Shelf API and PostgreSQL.

## Architecture

```text
Flutter app -> HTTPS API (Dart Shelf) -> PostgreSQL (TLS)
```

- The Flutter app never connects to PostgreSQL.
- The app only knows `API_BASE_URL`; database credentials live on the server.
- Authentication uses one PostgreSQL `LOGIN` role per staff account.
- API sessions are opaque tokens stored hashed in `auth_sessions`.
- Row visibility and role checks are enforced in API queries and handlers.
- SQL is limited to tables, constraints, indexes, one `updated_at` trigger, and two views.

## Tech stack

| Layer | Technology |
| --- | --- |
| Client | Flutter, Provider, flutter_dotenv, flutter_secure_storage |
| API | Dart Shelf, shelf_router |
| Database | PostgreSQL with TLS |
| Auth | PostgreSQL native roles, DB-backed opaque sessions |

## Setup

### 1. Prepare the database

Create an empty PostgreSQL database, then apply:

```powershell
psql "$env:DATABASE_URL" -f database/001_schema.sql
psql "$env:DATABASE_URL" -f database/002_seed.sql
```

`001_schema.sql` creates the business tables, `sale_receipt_seq`, indexes, `v_sale_item_details`, `v_low_stock`, the NOLOGIN group roles (`pos_admin`, `pos_cashier`, `pos_inventory`), and the LOGIN `pos_api` role with `CREATEROLE`.

Set the `pos_api` password after running the schema if it was not set during creation:

```sql
alter role pos_api with login password 'replace-with-a-strong-password';
```

### 2. Configure the server

Copy `server/.env.example` to `server/.env` (the server loads it automatically) and set:

| Variable | Description |
| --- | --- |
| `API_HOST` | API bind host, default `0.0.0.0` |
| `API_PORT` | API port, default `8080` |
| `CORS_ORIGIN` | Allowed origin, default `*` |
| `DB_HOST` | PostgreSQL host |
| `DB_PORT` | PostgreSQL port, default `5432` |
| `DB_NAME` | Database name, default `rhonalyns_pos` |
| `DB_USER` | API database user, default `pos_api` |
| `DB_PASSWORD` | API database password, required |
| `DB_SSL_MODE` | `verifyFull`, `require`, or `disable` |
| `TLS_CERT_FILE` | Optional HTTPS certificate path |
| `TLS_KEY_FILE` | Optional HTTPS private key path |

Set `TLS_CERT_FILE` and `TLS_KEY_FILE` together to serve HTTPS directly. Otherwise, terminate TLS at a reverse proxy and keep the API bound privately.

`verifyca` is accepted as an alias for `verifyFull`; the client verifies the certificate chain and hostname.

For a local PostgreSQL instance without TLS, set `DB_SSL_MODE=disable`. Use `verifyFull` for hosted or remote databases.

### 3. Bootstrap the first administrator

```powershell
cd server
dart pub get
dart run bin/bootstrap_admin.dart
```

The script prompts for email, full name, and password. It creates the `pos_user_<uuid>` database role, grants the `pos_admin` group, and inserts the matching profile.

### 4. Start the API

```powershell
cd server
dart run bin/server.dart
```

The API exposes `GET /health`; it returns HTTP 200 with `database: ok` when PostgreSQL is reachable.

### 5. Configure the Flutter app

Copy `.env.example` to `.env` and set the API origin:

```dotenv
API_BASE_URL=https://api.example.com
```

For local development:

```dotenv
API_BASE_URL=http://localhost:8080
```

The refresh token is stored with `flutter_secure_storage`; the access token is kept in memory and refreshed automatically after a 401 response.

## Role model

| Role | Access |
| --- | --- |
| Admin | Everything, including team management, settings, voiding sales |
| Cashier | Sales, customers, credit payments, read-only catalog and inventory |
| Inventory Manager | Catalog and inventory changes, read-only sales and customers |

Each staff profile owns a quoted PostgreSQL role named `pos_user_<profile-uuid>`. That role is a member of `pos_admin`, `pos_cashier`, or `pos_inventory`. The API connects as `pos_api`, starts a transaction, executes `SET LOCAL ROLE "pos_user_<uuid>"`, then runs the request's SQL.

## API endpoints

### Auth

| Method | Path | Description |
| --- | --- | --- |
| POST | `/auth/login` | Email/password login |
| POST | `/auth/refresh` | Rotate access and refresh tokens |
| POST | `/auth/logout` | Revoke the refresh session |
| GET | `/auth/me` | Current profile |

### Catalog

| Method | Path | Description |
| --- | --- | --- |
| GET | `/categories` | List categories |
| POST | `/categories` | Create category |
| PUT | `/categories/:id` | Update category |
| DELETE | `/categories/:id` | Delete category |
| GET | `/products` | List products with variants |
| POST | `/products` | Create product |
| PUT | `/products/:id` | Update product |
| DELETE | `/products/:id` | Delete product |
| POST | `/variants` | Create variant |
| PUT | `/variants/:id` | Update variant |
| DELETE | `/variants/:id` | Delete variant |

### Inventory and customers

| Method | Path | Description |
| --- | --- | --- |
| GET | `/inventory` | List variant stock |
| GET | `/stock-movements` | List movements, optional `variantId` and `limit` |
| POST | `/inventory/adjust` | Adjust stock |
| GET | `/customers` | List customers |
| POST | `/customers` | Create customer |
| PUT | `/customers/:id` | Update customer |
| DELETE | `/customers/:id` | Delete customer |
| GET | `/customers/:id/payments` | List credit payments |
| POST | `/customers/:id/payments` | Record credit payment |

### Sales and reports

| Method | Path | Description |
| --- | --- | --- |
| POST | `/sales` | Create sale |
| GET | `/sales` | List sales, optional `limit` |
| GET | `/sales/:id` | Sale detail with items and jobs |
| POST | `/sales/:id/void` | Void sale |
| GET | `/reports?rangeDays=30` | Report data |

### Settings and team

| Method | Path | Description |
| --- | --- | --- |
| GET | `/settings` | Store settings |
| PUT | `/settings` | Update store settings |
| GET | `/team` | List staff |
| POST | `/team` | Create staff account |
| PUT | `/team/:id` | Update staff role/name/activation |
| POST | `/team/:id/reset-password` | Reset staff password |

## Project layout

```text
database/                PostgreSQL schema and seed data
server/bin/              API and admin bootstrap entrypoints
server/lib/src/          Config, auth, database, services, middleware
lib/core/config/         Client environment access
lib/data/api/            HTTP client, exceptions, token model
lib/data/models/         Shared view models
lib/data/repositories/   API-backed repositories
lib/features/            UI and state management
```

## Verification

```powershell
cd server
dart analyze
dart test
```

```powershell
flutter pub get
flutter analyze
flutter test
flutter build windows --debug
```

## Notes

- The app requires internet access; there is no offline queue in v1.
- No database credentials or staff passwords are bundled into the Flutter app.
- Receipts are displayed on screen only; printing is a future enhancement.
- No barcode scanning. Role access is enforced in the API and reflected in the UI.
