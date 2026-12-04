-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 05 Grants
-- ----------------------------------------------------------------------------
-- Run connected to rhonalyns_db as the PostgreSQL superuser:
--   psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/05_grants.sql
--
-- The application role only needs DML rights; it never owns the schema.
-- ============================================================================

\set ON_ERROR_STOP on

GRANT CONNECT ON DATABASE rhonalyns_db TO rhonalyns_app;
GRANT USAGE ON SCHEMA public TO rhonalyns_app;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO rhonalyns_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO rhonalyns_app;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO rhonalyns_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO rhonalyns_app;
