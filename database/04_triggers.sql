-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 04 Triggers
-- ----------------------------------------------------------------------------
-- Run connected to rhonalyns_db as the PostgreSQL superuser:
--   psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/04_triggers.sql
-- ============================================================================

\set ON_ERROR_STOP on

-- ----------------------------------------------------------------------------
-- updated_at maintenance
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'users', 'customer_profiles', 'employee_profiles', 'wood_materials',
        'products', 'tools_equipment', 'projects', 'project_todos', 'orders',
        'order_items', 'sales', 'work_logs'
    ] LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_updated_at ON %1$I', t);
        EXECUTE format(
            'CREATE TRIGGER trg_%1$s_updated_at BEFORE INSERT OR UPDATE ON %1$I
             FOR EACH ROW EXECUTE FUNCTION set_updated_at()', t);
    END LOOP;
END
$$;

-- ----------------------------------------------------------------------------
-- Order number and receipt number assignment
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_orders_set_no ON orders;
CREATE TRIGGER trg_orders_set_no
    BEFORE INSERT ON orders
    FOR EACH ROW EXECUTE FUNCTION trg_set_order_no();

DROP TRIGGER IF EXISTS trg_sales_set_receipt ON sales;
CREATE TRIGGER trg_sales_set_receipt
    BEFORE INSERT ON sales
    FOR EACH ROW EXECUTE FUNCTION trg_set_receipt_no();

-- ----------------------------------------------------------------------------
-- Keep order totals in sync with line items
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_order_items_recalc ON order_items;
CREATE TRIGGER trg_order_items_recalc
    AFTER INSERT OR UPDATE OR DELETE ON order_items
    FOR EACH ROW EXECUTE FUNCTION trg_recalc_order_total();

-- ----------------------------------------------------------------------------
-- Audit trail on critical tables
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'users', 'wood_materials', 'products', 'tools_equipment',
        'orders', 'order_items', 'sales'
    ] LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_audit ON %1$I', t);
        EXECUTE format(
            'CREATE TRIGGER trg_%1$s_audit AFTER INSERT OR UPDATE OR DELETE ON %1$I
             FOR EACH ROW EXECUTE FUNCTION fn_audit_row()', t);
    END LOOP;
END
$$;
