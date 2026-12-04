# Database setup

Local PostgreSQL database for Rhonalyn's Furniture Enterprises.

## Requirements

- PostgreSQL 14+ installed and running on `127.0.0.1:5432`
- `psql` available (this machine: `C:\Program Files\PostgreSQL\19\bin\psql.exe`)

## Objects

| File | Purpose |
| --- | --- |
| `00_create_database.sql` | Creates role `rhonalyns_app` and database `rhonalyns_db` |
| `01_schema.sql` | Enumerated types, tables, constraints and indexes |
| `02_views.sql` | Sales, inventory, order and workload views |
| `03_functions.sql` | Document numbering, audit, order totals, `fn_complete_sale` |
| `04_triggers.sql` | `updated_at`, document numbers, totals, audit triggers |
| `05_grants.sql` | Least-privilege grants for `rhonalyns_app` |
| `06_seed.sql` | Demo accounts, inventory, project and sample order |
| `99_reset.sql` | Drops the public schema for a clean rebuild |

## Apply

Run from the project root. Use `127.0.0.1` rather than `localhost` so the IPv4
listener is used.

```powershell
$psql = 'C:\Program Files\PostgreSQL\19\bin\psql.exe'
$env:PGPASSWORD = '<superuser password>'

& $psql -U postgres -h 127.0.0.1 -d postgres        -f database/00_create_database.sql
& $psql -U postgres -h 127.0.0.1 -d rhonalyns_db    -f database/01_schema.sql
& $psql -U postgres -h 127.0.0.1 -d rhonalyns_db    -f database/02_views.sql
& $psql -U postgres -h 127.0.0.1 -d rhonalyns_db    -f database/03_functions.sql
& $psql -U postgres -h 127.0.0.1 -d rhonalyns_db    -f database/04_triggers.sql
& $psql -U postgres -h 127.0.0.1 -d rhonalyns_db    -f database/05_grants.sql
& $psql -U postgres -h 127.0.0.1 -d rhonalyns_db    -f database/06_seed.sql
```

## Rebuild from scratch

```powershell
& $psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/99_reset.sql
# then re-run 01 through 06
```

## Application connection

The Flutter app connects as `rhonalyns_app`:

| Setting | Default |
| --- | --- |
| Host | `127.0.0.1` |
| Port | `5432` |
| Database | `rhonalyns_db` |
| User | `rhonalyns_app` |
| Password | `rhonalyns_app_2026` |

Override at build/run time with `--dart-define`, for example:

```powershell
flutter run -d windows --dart-define=DB_PASSWORD=another_password
```

## Demo accounts

| Username | Password | Role |
| --- | --- | --- |
| `admin` | `admin123` | admin |
| `auditor1` | `staff123` | employee - auditor/cashier |
| `inventory1` | `staff123` | employee - inventory manager |
| `artisan1` | `staff123` | employee - artisan |
| `customer1` | `customer123` | customer |
