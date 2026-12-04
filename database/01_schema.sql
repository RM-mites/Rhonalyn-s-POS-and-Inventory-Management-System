-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 01 Schema
-- ----------------------------------------------------------------------------
-- Run connected to rhonalyns_db as the PostgreSQL superuser:
--   psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/01_schema.sql
--
-- Creates enumerated types, tables and indexes.
-- ============================================================================

\set ON_ERROR_STOP on

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
-- Enumerated types
-- ----------------------------------------------------------------------------
DO $$ BEGIN
    CREATE TYPE user_role AS ENUM ('admin', 'employee', 'customer');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE job_title AS ENUM ('artisan', 'auditor_cashier', 'inventory_manager');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE order_status AS ENUM (
        'pending', 'under_review', 'approved', 'in_production',
        'ready', 'completed', 'cancelled'
    );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE project_status AS ENUM ('planned', 'in_progress', 'on_hold', 'completed', 'cancelled');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE todo_status AS ENUM ('todo', 'in_progress', 'done', 'blocked');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE priority AS ENUM ('low', 'medium', 'high', 'urgent');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE tool_condition AS ENUM ('good', 'needs_repair', 'damaged', 'retired');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE payment_method AS ENUM ('cash', 'gcash', 'bank_transfer', 'card');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE sale_status AS ENUM ('completed', 'refunded', 'void');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ----------------------------------------------------------------------------
-- Sequences used for human-readable document numbers
-- ----------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS order_no_seq START WITH 1;
CREATE SEQUENCE IF NOT EXISTS receipt_no_seq START WITH 1;

-- ----------------------------------------------------------------------------
-- Accounts
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    user_id        BIGSERIAL PRIMARY KEY,
    username       VARCHAR(50)  NOT NULL UNIQUE,
    password_hash  TEXT         NOT NULL,
    password_salt  TEXT         NOT NULL,
    full_name      VARCHAR(120) NOT NULL,
    email          VARCHAR(120) UNIQUE,
    phone          VARCHAR(30),
    role           user_role    NOT NULL,
    job_title      job_title,
    is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT users_job_title_chk CHECK (
        (role = 'employee' AND job_title IS NOT NULL)
        OR (role <> 'employee' AND job_title IS NULL)
    )
);

CREATE TABLE IF NOT EXISTS customer_profiles (
    customer_id  BIGSERIAL PRIMARY KEY,
    user_id      BIGINT NOT NULL UNIQUE REFERENCES users(user_id) ON DELETE CASCADE,
    address      TEXT,
    city         VARCHAR(80),
    notes        TEXT,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS employee_profiles (
    employee_id         BIGSERIAL PRIMARY KEY,
    user_id             BIGINT NOT NULL UNIQUE REFERENCES users(user_id) ON DELETE CASCADE,
    hire_date           DATE,
    weekly_target_hours NUMERIC(5,2) NOT NULL DEFAULT 40 CHECK (weekly_target_hours >= 0),
    is_available        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Inventory: wood materials, ready-made products, workshop tools
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS wood_materials (
    material_id      BIGSERIAL PRIMARY KEY,
    name             VARCHAR(120) NOT NULL UNIQUE,
    material_type    VARCHAR(80),
    unit             VARCHAR(20)  NOT NULL DEFAULT 'pc',
    quantity         NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (quantity >= 0),
    reorder_level    NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (reorder_level >= 0),
    unit_cost        NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (unit_cost >= 0),
    supplier         VARCHAR(120),
    storage_location VARCHAR(120),
    notes            TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS products (
    product_id     BIGSERIAL PRIMARY KEY,
    name           VARCHAR(120) NOT NULL UNIQUE,
    description    TEXT,
    category       VARCHAR(80),
    price          NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (price >= 0),
    stock_quantity INTEGER       NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    image_url      TEXT,
    is_active      BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ   NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ   NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS tools_equipment (
    tool_id          BIGSERIAL PRIMARY KEY,
    name             VARCHAR(120) NOT NULL UNIQUE,
    category         VARCHAR(80),
    quantity         INTEGER NOT NULL DEFAULT 1 CHECK (quantity >= 0),
    tool_condition   tool_condition NOT NULL DEFAULT 'good',
    status           VARCHAR(20) NOT NULL DEFAULT 'available'
                     CHECK (status IN ('available', 'in_use', 'maintenance', 'retired')),
    purchase_date    DATE,
    last_maintenance DATE,
    notes            TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Projects and their todo list
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS projects (
    project_id   BIGSERIAL PRIMARY KEY,
    name         VARCHAR(150) NOT NULL,
    description  TEXT,
    customer_id  BIGINT REFERENCES customer_profiles(customer_id) ON DELETE SET NULL,
    status       project_status NOT NULL DEFAULT 'planned',
    start_date   DATE,
    target_date  DATE,
    created_by   BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS project_todos (
    todo_id      BIGSERIAL PRIMARY KEY,
    project_id   BIGINT NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
    title        VARCHAR(150) NOT NULL,
    description  TEXT,
    assigned_to  BIGINT REFERENCES employee_profiles(employee_id) ON DELETE SET NULL,
    status       todo_status NOT NULL DEFAULT 'todo',
    priority     priority NOT NULL DEFAULT 'medium',
    due_date     DATE,
    completed_at TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Orders (customer requirements captured with variable specifications)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS orders (
    order_id     BIGSERIAL PRIMARY KEY,
    order_no     VARCHAR(30) NOT NULL UNIQUE,
    customer_id  BIGINT NOT NULL REFERENCES customer_profiles(customer_id) ON DELETE RESTRICT,
    created_by   BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    status       order_status NOT NULL DEFAULT 'pending',
    order_date   TIMESTAMPTZ NOT NULL DEFAULT now(),
    notes        TEXT,
    total_amount NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (total_amount >= 0),
    reviewed_by  BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    reviewed_at  TIMESTAMPTZ,
    review_notes TEXT,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS order_items (
    order_item_id        BIGSERIAL PRIMARY KEY,
    order_id             BIGINT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id           BIGINT REFERENCES products(product_id) ON DELETE SET NULL,
    item_name            VARCHAR(150) NOT NULL,
    quantity             INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price           NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (unit_price >= 0),
    estimated_price      NUMERIC(12,2) CHECK (estimated_price >= 0),
    specifications       JSONB NOT NULL DEFAULT '{}'::jsonb,
    special_instructions TEXT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Sales
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sales (
    sale_id        BIGSERIAL PRIMARY KEY,
    receipt_no     VARCHAR(30) NOT NULL UNIQUE,
    order_id       BIGINT NOT NULL REFERENCES orders(order_id) ON DELETE RESTRICT,
    cashier_id     BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    sale_date      TIMESTAMPTZ NOT NULL DEFAULT now(),
    subtotal       NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
    discount       NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (discount >= 0),
    tax            NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (tax >= 0),
    total          NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (total >= 0),
    amount_tendered NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (amount_tendered >= 0),
    change_due     NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (change_due >= 0),
    payment_method payment_method NOT NULL DEFAULT 'cash',
    status         sale_status NOT NULL DEFAULT 'completed',
    notes          TEXT,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS sale_items (
    sale_item_id  BIGSERIAL PRIMARY KEY,
    sale_id       BIGINT NOT NULL REFERENCES sales(sale_id) ON DELETE CASCADE,
    order_item_id BIGINT REFERENCES order_items(order_item_id) ON DELETE SET NULL,
    product_id    BIGINT REFERENCES products(product_id) ON DELETE SET NULL,
    item_name     VARCHAR(150) NOT NULL,
    quantity      INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price    NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (unit_price >= 0),
    line_total    NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (line_total >= 0)
);

-- ----------------------------------------------------------------------------
-- Employee workload tracking
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS work_logs (
    log_id             BIGSERIAL PRIMARY KEY,
    employee_id        BIGINT NOT NULL REFERENCES employee_profiles(employee_id) ON DELETE CASCADE,
    project_id         BIGINT REFERENCES projects(project_id) ON DELETE SET NULL,
    order_item_id      BIGINT REFERENCES order_items(order_item_id) ON DELETE SET NULL,
    work_date          DATE NOT NULL DEFAULT CURRENT_DATE,
    hours_worked       NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK (hours_worked >= 0),
    units_completed    INTEGER NOT NULL DEFAULT 0 CHECK (units_completed >= 0),
    output_description TEXT,
    verified_by        BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    verified_at        TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Audit trail
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS audit_logs (
    log_id     BIGSERIAL PRIMARY KEY,
    user_id    BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    action     VARCHAR(20) NOT NULL,
    entity     VARCHAR(60) NOT NULL,
    entity_id  TEXT,
    details    JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Indexes
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_users_role             ON users(role);
CREATE INDEX IF NOT EXISTS idx_customers_user         ON customer_profiles(user_id);
CREATE INDEX IF NOT EXISTS idx_employees_user         ON employee_profiles(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_customer        ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_status          ON orders(status);
CREATE INDEX IF NOT EXISTS idx_orders_date            ON orders(order_date);
CREATE INDEX IF NOT EXISTS idx_order_items_order      ON order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product    ON order_items(product_id);
CREATE INDEX IF NOT EXISTS idx_order_items_specs      ON order_items USING GIN (specifications);
CREATE INDEX IF NOT EXISTS idx_sales_order            ON sales(order_id);
CREATE INDEX IF NOT EXISTS idx_sales_cashier          ON sales(cashier_id);
CREATE INDEX IF NOT EXISTS idx_sales_date             ON sales(sale_date);
CREATE INDEX IF NOT EXISTS idx_sale_items_sale        ON sale_items(sale_id);
CREATE INDEX IF NOT EXISTS idx_projects_customer      ON projects(customer_id);
CREATE INDEX IF NOT EXISTS idx_project_todos_project  ON project_todos(project_id);
CREATE INDEX IF NOT EXISTS idx_project_todos_assigned ON project_todos(assigned_to);
CREATE INDEX IF NOT EXISTS idx_work_logs_employee     ON work_logs(employee_id, work_date);
CREATE INDEX IF NOT EXISTS idx_products_active        ON products(is_active);
CREATE INDEX IF NOT EXISTS idx_audit_logs_created     ON audit_logs(created_at);
