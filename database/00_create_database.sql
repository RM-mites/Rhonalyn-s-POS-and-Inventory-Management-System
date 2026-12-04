-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 00 Create Database
-- ----------------------------------------------------------------------------
-- Run as the PostgreSQL superuser against the default 'postgres' database:
--
--   psql -U postgres -h 127.0.0.1 -d postgres -f database/00_create_database.sql
--
-- Creates the application role and database. Safe to re-run.
-- ============================================================================

\set ON_ERROR_STOP on

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rhonalyns_app') THEN
        ALTER ROLE rhonalyns_app WITH LOGIN PASSWORD 'rhonalyns_app_2026';
    ELSE
        CREATE ROLE rhonalyns_app WITH LOGIN PASSWORD 'rhonalyns_app_2026';
    END IF;
END
$$;

SELECT 'CREATE DATABASE rhonalyns_db OWNER rhonalyns_app ENCODING ''UTF8'' TEMPLATE template0'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'rhonalyns_db')
\gexec
