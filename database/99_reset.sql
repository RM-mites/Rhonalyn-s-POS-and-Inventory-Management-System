-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 99 Reset
-- ----------------------------------------------------------------------------
-- DESTRUCTIVE. Drops every object in the public schema of rhonalyns_db.
-- Run connected to rhonalyns_db as the PostgreSQL superuser:
--   psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/99_reset.sql
--
-- Then re-apply 01_schema.sql through 06_seed.sql.
-- ============================================================================

\set ON_ERROR_STOP on

DROP SCHEMA IF EXISTS public CASCADE;
CREATE SCHEMA public;

ALTER SCHEMA public OWNER TO postgres;
GRANT ALL ON SCHEMA public TO postgres;
GRANT ALL ON SCHEMA public TO public;
