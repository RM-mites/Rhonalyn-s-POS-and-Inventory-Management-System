# Rhonalyn's Furniture Enterprises

Integrated management system for a custom furniture workshop. The app is a
Flutter desktop client for Windows that connects directly to a local PostgreSQL
database.

## Features (Phase 1)

- **Accounts and access control** — admin, employee (artisan, auditor/cashier,
  inventory manager) and self-registering customers.
- **Role-based dashboards** — workshop KPIs for staff, order snapshot for
  customers.
- **Orders** — customers place custom or catalog orders with variable
  specifications; auditor/cashier and admin review, price, approve, move through
  production and complete the sale. Completing a sale is transactional:
  it records the sale, copies line items, deducts product stock and closes the
  order.
- **Inventory** — wood materials with reorder levels, ready-made products and
  workshop tools/equipment.
- **Users** — admins create staff accounts and activate/deactivate users.
- **Audit trail** — database triggers record inserts, updates and deletes.

Phase 2 (planned): sales reports with PDF/Excel export, employee workload
tracking, projects and todos, and an in-app audit log viewer.

## Tech stack

| Layer | Technology |
| --- | --- |
| Client | Flutter 3.47 / Dart 3.13 (Windows desktop) |
| Database | PostgreSQL 19 (local) |
| Packages | `postgres`, `provider`, `crypto`, `intl` |

## Requirements

- PostgreSQL 14+ running on `127.0.0.1:5432`
- Flutter SDK with Windows desktop support
- Visual Studio "Desktop development with C++" workload (for Windows builds)
- `psql` available (example path:
  `C:\Program Files\PostgreSQL\19\bin\psql.exe`)

## Database setup

The SQL scripts live in [`database/`](database/README.md) and are applied in
order: `00_create_database` through `06_seed`. See
[`database/README.md`](database/README.md) for the full walkthrough and rebuild
instructions.

The application connects with these defaults:

| Setting | Default |
| --- | --- |
| Host | `127.0.0.1` |
| Port | `5432` |
| Database | `rhonalyns_db` |
| User | `rhonalyns_app` |
| Password | `rhonalyns_app_2026` |

> Use `127.0.0.1` instead of `localhost` so the IPv4 listener is used.

Connection settings can be overridden at run/build time:

```powershell
flutter run -d windows --dart-define=DB_HOST=127.0.0.1 --dart-define=DB_PORT=5432 `
  --dart-define=DB_NAME=rhonalyns_db --dart-define=DB_USER=rhonalyns_app `
  --dart-define=DB_PASSWORD=rhonalyns_app_2026
```

## Run

```powershell
flutter pub get
flutter run -d windows
```

Build a release executable:

```powershell
flutter build windows
```

The executable is written to `build\windows\x64\runner\Release\`.

## Demo accounts

| Username | Password | Role |
| --- | --- | --- |
| `admin` | `admin123` | Admin |
| `auditor1` | `staff123` | Employee — Auditor / Cashier |
| `inventory1` | `staff123` | Employee — Inventory Manager |
| `artisan1` | `staff123` | Employee — Artisan |
| `customer1` | `customer123` | Customer |

## Project structure

```text
lib/
  main.dart                     App entrypoint, theme and auth gate
  core/
    config/db_config.dart       Database connection settings
    db/database_service.dart    PostgreSQL connection pool
    security/password_hasher.dart
    theme/app_theme.dart
    utils/formatters.dart       Currency, number and date formatting
    widgets/app_widgets.dart    Shared UI building blocks
  models/                       User, inventory and order models
  repositories/                 Auth, inventory, order and dashboard queries
  state/auth_provider.dart      Signed-in user state
  features/
    auth/                       Login and customer registration
    home/                       Sidebar shell and dashboards
    users/                      Staff account management
    inventory/                  Materials, products and tools
    orders/                     Order list, detail workflow and new orders
    customer/                   Product catalog
database/                       Schema, views, functions, triggers, grants, seed
test/                           Widget smoke test
```

## Checks

```powershell
flutter analyze
flutter test
```

## Notes

- Passwords are stored as `base64(sha256(salt || ':' || password))` with a
  random 16-byte salt, mirroring the seed data.
- PostgreSQL enum values are cast to text in application queries so they decode
  reliably in Dart.
- Sales are completed through the `fn_complete_sale` database function to keep
  stock and order updates atomic.

## Troubleshooting

- **Cannot connect** — confirm the PostgreSQL service is running and that the
  host is `127.0.0.1`.
- **Password authentication failed** — verify the `rhonalyns_app` role and
  password in [`database/00_create_database.sql`](database/00_create_database.sql),
  then make sure grants from `05_grants.sql` were applied, or override with
  `--dart-define=DB_PASSWORD=...`.
- **No tables found** — apply the scripts in `database/` in numeric order.
