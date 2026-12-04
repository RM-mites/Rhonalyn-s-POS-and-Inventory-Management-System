-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 02 Views
-- ----------------------------------------------------------------------------
-- Run connected to rhonalyns_db as the PostgreSQL superuser:
--   psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/02_views.sql
--
-- Reporting and convenience views.
-- ============================================================================

\set ON_ERROR_STOP on

-- ----------------------------------------------------------------------------
-- Sales reports (weekly / monthly / yearly aggregations)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_sales_daily AS
SELECT (sale_date AT TIME ZONE 'Asia/Manila')::date AS sale_day,
       count(*)                     AS sale_count,
       COALESCE(sum(subtotal), 0)   AS subtotal,
       COALESCE(sum(discount), 0)   AS discount,
       COALESCE(sum(tax), 0)        AS tax,
       COALESCE(sum(total), 0)      AS gross_sales
FROM sales
WHERE status = 'completed'
GROUP BY 1;

CREATE OR REPLACE VIEW vw_sales_weekly AS
SELECT date_trunc('week', sale_date AT TIME ZONE 'Asia/Manila')::date AS week_start,
       count(*)                     AS sale_count,
       COALESCE(sum(subtotal), 0)   AS subtotal,
       COALESCE(sum(discount), 0)   AS discount,
       COALESCE(sum(tax), 0)        AS tax,
       COALESCE(sum(total), 0)      AS gross_sales
FROM sales
WHERE status = 'completed'
GROUP BY 1;

CREATE OR REPLACE VIEW vw_sales_monthly AS
SELECT date_trunc('month', sale_date AT TIME ZONE 'Asia/Manila')::date AS month_start,
       count(*)                     AS sale_count,
       COALESCE(sum(subtotal), 0)   AS subtotal,
       COALESCE(sum(discount), 0)   AS discount,
       COALESCE(sum(tax), 0)        AS tax,
       COALESCE(sum(total), 0)      AS gross_sales
FROM sales
WHERE status = 'completed'
GROUP BY 1;

CREATE OR REPLACE VIEW vw_sales_yearly AS
SELECT date_trunc('year', sale_date AT TIME ZONE 'Asia/Manila')::date AS year_start,
       count(*)                     AS sale_count,
       COALESCE(sum(subtotal), 0)   AS subtotal,
       COALESCE(sum(discount), 0)   AS discount,
       COALESCE(sum(tax), 0)        AS tax,
       COALESCE(sum(total), 0)      AS gross_sales
FROM sales
WHERE status = 'completed'
GROUP BY 1;

-- ----------------------------------------------------------------------------
-- Inventory
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_low_stock_materials AS
SELECT material_id, name, material_type, unit, quantity, reorder_level, unit_cost, supplier
FROM wood_materials
WHERE quantity <= reorder_level
ORDER BY quantity ASC;

-- ----------------------------------------------------------------------------
-- Orders
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_open_orders AS
SELECT o.order_id,
       o.order_no,
       o.status,
       o.order_date,
       u.full_name          AS customer_name,
       count(oi.order_item_id) AS item_count,
       o.total_amount
FROM orders o
JOIN customer_profiles cp ON cp.customer_id = o.customer_id
JOIN users u              ON u.user_id = cp.user_id
LEFT JOIN order_items oi  ON oi.order_id = o.order_id
WHERE o.status NOT IN ('completed', 'cancelled')
GROUP BY o.order_id, u.full_name;

CREATE OR REPLACE VIEW vw_customer_order_summary AS
SELECT cp.customer_id,
       u.full_name,
       u.email,
       count(o.order_id) AS total_orders,
       count(o.order_id) FILTER (WHERE o.status = 'completed') AS completed_orders,
       COALESCE(sum(o.total_amount) FILTER (WHERE o.status = 'completed'), 0) AS completed_value
FROM customer_profiles cp
JOIN users u             ON u.user_id = cp.user_id
LEFT JOIN orders o       ON o.customer_id = cp.customer_id
GROUP BY cp.customer_id, u.full_name, u.email;

-- ----------------------------------------------------------------------------
-- Employee workload
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_employee_weekly_output AS
SELECT ep.employee_id,
       u.full_name,
       date_trunc('week', wl.work_date)::date AS week_start,
       COALESCE(sum(wl.hours_worked), 0)      AS total_hours,
       COALESCE(sum(wl.units_completed), 0)   AS total_units,
       count(wl.log_id)                       AS log_count
FROM employee_profiles ep
JOIN users u           ON u.user_id = ep.user_id
LEFT JOIN work_logs wl ON wl.employee_id = ep.employee_id
GROUP BY ep.employee_id, u.full_name, date_trunc('week', wl.work_date);
