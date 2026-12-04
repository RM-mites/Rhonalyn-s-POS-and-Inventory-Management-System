-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 03 Functions
-- ----------------------------------------------------------------------------
-- Run connected to rhonalyns_db as the PostgreSQL superuser:
--   psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/03_functions.sql
-- ============================================================================

\set ON_ERROR_STOP on

-- ----------------------------------------------------------------------------
-- Human-readable document numbers
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_next_order_no() RETURNS text AS $$
    SELECT 'ORD-' || to_char(now(), 'YYMMDD') || '-' ||
           lpad(nextval('order_no_seq')::text, 4, '0');
$$ LANGUAGE sql;

CREATE OR REPLACE FUNCTION fn_next_receipt_no() RETURNS text AS $$
    SELECT 'RCPT-' || to_char(now(), 'YYMMDD') || '-' ||
           lpad(nextval('receipt_no_seq')::text, 4, '0');
$$ LANGUAGE sql;

-- ----------------------------------------------------------------------------
-- Generic updated_at maintenance
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ----------------------------------------------------------------------------
-- Order number / receipt number assignment
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_set_order_no() RETURNS trigger AS $$
BEGIN
    IF NEW.order_no IS NULL OR NEW.order_no = '' THEN
        NEW.order_no := fn_next_order_no();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION trg_set_receipt_no() RETURNS trigger AS $$
BEGIN
    IF NEW.receipt_no IS NULL OR NEW.receipt_no = '' THEN
        NEW.receipt_no := fn_next_receipt_no();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ----------------------------------------------------------------------------
-- Recalculate an order's total whenever its line items change
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_recalc_order_total() RETURNS trigger AS $$
DECLARE
    v_order_id BIGINT;
BEGIN
    v_order_id := COALESCE(NEW.order_id, OLD.order_id);

    UPDATE orders
       SET total_amount = COALESCE((
               SELECT sum(quantity * COALESCE(estimated_price, unit_price))
               FROM order_items
               WHERE order_id = v_order_id
           ), 0),
           updated_at = now()
     WHERE order_id = v_order_id;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- ----------------------------------------------------------------------------
-- Generic audit trail
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_audit_row() RETURNS trigger AS $$
DECLARE
    v_row       JSONB;
    v_actor     BIGINT;
    v_entity_id TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_row := to_jsonb(OLD);
    ELSE
        v_row := to_jsonb(NEW);
    END IF;

    BEGIN
        v_actor := NULLIF(current_setting('app.current_user_id', true), '')::BIGINT;
    EXCEPTION WHEN others THEN
        v_actor := NULL;
    END;

    v_entity_id := COALESCE(
        v_row->>'user_id',
        v_row->>'order_id',
        v_row->>'order_item_id',
        v_row->>'sale_id',
        v_row->>'sale_item_id',
        v_row->>'product_id',
        v_row->>'material_id',
        v_row->>'tool_id',
        v_row->>'customer_id',
        v_row->>'employee_id',
        v_row->>'project_id',
        v_row->>'todo_id',
        v_row->>'log_id'
    );

    INSERT INTO audit_logs (user_id, action, entity, entity_id, details)
    VALUES (v_actor, TG_OP, TG_TABLE_NAME, v_entity_id, v_row);

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- ----------------------------------------------------------------------------
-- Atomically complete an order: create the sale, copy line items, deduct stock
-- and mark the order completed. Returns the new sale_id.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_complete_sale(
    p_order_id       BIGINT,
    p_cashier_id     BIGINT,
    p_payment_method payment_method DEFAULT 'cash',
    p_amount_tendered NUMERIC DEFAULT 0,
    p_discount       NUMERIC DEFAULT 0,
    p_tax_rate       NUMERIC DEFAULT 0
) RETURNS BIGINT AS $$
DECLARE
    v_order    orders%ROWTYPE;
    v_subtotal NUMERIC(12,2) := 0;
    v_tax      NUMERIC(12,2);
    v_total    NUMERIC(12,2);
    v_change   NUMERIC(12,2);
    v_sale_id  BIGINT;
    v_item     RECORD;
BEGIN
    SELECT * INTO v_order FROM orders WHERE order_id = p_order_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order % not found', p_order_id;
    END IF;
    IF v_order.status = 'completed' THEN
        RAISE EXCEPTION 'Order % is already completed', p_order_id;
    END IF;
    IF v_order.status = 'cancelled' THEN
        RAISE EXCEPTION 'Order % is cancelled', p_order_id;
    END IF;
    IF v_order.status NOT IN ('approved', 'in_production', 'ready') THEN
        RAISE EXCEPTION 'Order % must be approved before checkout (current status: %)',
            p_order_id, v_order.status;
    END IF;

    SELECT COALESCE(sum(quantity * COALESCE(estimated_price, unit_price)), 0)
      INTO v_subtotal
      FROM order_items
     WHERE order_id = p_order_id;

    v_tax   := round(v_subtotal * COALESCE(p_tax_rate, 0), 2);
    v_total := round(v_subtotal - COALESCE(p_discount, 0) + v_tax, 2);

    IF p_amount_tendered < v_total THEN
        RAISE EXCEPTION 'Insufficient payment: tendered %, total %', p_amount_tendered, v_total;
    END IF;
    v_change := round(p_amount_tendered - v_total, 2);

    INSERT INTO sales (receipt_no, order_id, cashier_id, subtotal, discount, tax, total,
                       amount_tendered, change_due, payment_method, status)
    VALUES (fn_next_receipt_no(), p_order_id, p_cashier_id, v_subtotal,
            COALESCE(p_discount, 0), v_tax, v_total, p_amount_tendered, v_change,
            p_payment_method, 'completed')
    RETURNING sale_id INTO v_sale_id;

    FOR v_item IN SELECT * FROM order_items WHERE order_id = p_order_id LOOP
        INSERT INTO sale_items (sale_id, order_item_id, product_id, item_name, quantity, unit_price, line_total)
        VALUES (v_sale_id, v_item.order_item_id, v_item.product_id, v_item.item_name, v_item.quantity,
                COALESCE(v_item.estimated_price, v_item.unit_price),
                v_item.quantity * COALESCE(v_item.estimated_price, v_item.unit_price));

        IF v_item.product_id IS NOT NULL THEN
            UPDATE products
               SET stock_quantity = stock_quantity - v_item.quantity,
                   updated_at = now()
             WHERE product_id = v_item.product_id
               AND stock_quantity >= v_item.quantity;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'Insufficient stock for product %', v_item.item_name;
            END IF;
        END IF;
    END LOOP;

    UPDATE orders
       SET status = 'completed',
           total_amount = v_total,
           updated_at = now()
     WHERE order_id = p_order_id;

    RETURN v_sale_id;
END;
$$ LANGUAGE plpgsql;
