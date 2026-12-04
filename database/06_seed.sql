-- ============================================================================
-- Rhonalyn's Furniture Enterprises - 06 Seed
-- ----------------------------------------------------------------------------
-- Run connected to rhonalyns_db as the PostgreSQL superuser:
--   psql -U postgres -h 127.0.0.1 -d rhonalyns_db -f database/06_seed.sql
--
-- Demo accounts, inventory, a sample project and a sample custom order.
-- Passwords are hashed as base64(sha256(salt || ':' || password)).
--
--   admin      / admin123     (admin)
--   auditor1   / staff123     (employee - auditor/cashier)
--   inventory1 / staff123     (employee - inventory manager)
--   artisan1   / staff123     (employee - artisan)
--   customer1  / customer123  (customer)
-- ============================================================================

\set ON_ERROR_STOP on

-- ----------------------------------------------------------------------------
-- Accounts
-- ----------------------------------------------------------------------------
WITH seed(username, password, full_name, email, phone, role, job_title) AS (
    VALUES
        ('admin',      'admin123',    'System Administrator', 'admin@rhonalyns.local',      '09170000001', 'admin',    NULL),
        ('auditor1',   'staff123',    'Maria Santos',         'auditor1@rhonalyns.local',   '09170000002', 'employee', 'auditor_cashier'),
        ('inventory1', 'staff123',    'Jose Cruz',            'inventory1@rhonalyns.local', '09170000003', 'employee', 'inventory_manager'),
        ('artisan1',   'staff123',    'Pedro Reyes',          'artisan1@rhonalyns.local',   '09170000004', 'employee', 'artisan'),
        ('customer1',  'customer123', 'Ana Dela Cruz',        'customer1@example.com',      '09170000005', 'customer', NULL)
),
prepared AS (
    SELECT *, encode(gen_random_bytes(16), 'base64') AS salt FROM seed
)
INSERT INTO users (username, password_salt, password_hash, full_name, email, phone, role, job_title)
SELECT username,
       salt,
       encode(digest(salt || ':' || password, 'sha256'), 'base64'),
       full_name,
       email,
       phone,
       role::user_role,
       job_title::job_title
FROM prepared
ON CONFLICT (username) DO NOTHING;

INSERT INTO customer_profiles (user_id, address, city)
SELECT u.user_id, '123 Mabini Street, Barangay San Roque', 'Quezon City'
FROM users u
WHERE u.username = 'customer1'
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO employee_profiles (user_id, hire_date, weekly_target_hours)
SELECT u.user_id, (CURRENT_DATE - INTERVAL '18 months')::date, 40
FROM users u
WHERE u.role = 'employee'
ON CONFLICT (user_id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- Wood materials
-- ----------------------------------------------------------------------------
INSERT INTO wood_materials
    (name, material_type, unit, quantity, reorder_level, unit_cost, supplier, storage_location)
VALUES
    ('Narra Lumber',    'Narra',    'board_ft', 120, 30, 95.00,  'TimberSource Inc.', 'Rack A1'),
    ('Mahogany Board',  'Mahogany', 'board_ft',  80, 25, 120.00, 'TimberSource Inc.', 'Rack A2'),
    ('Plywood 3/4 in',  'Plywood',  'sheet',     40, 10, 850.00, 'BuildMart Supply',  'Rack B1'),
    ('Sandpaper #120',  'Abrasive', 'pc',       200, 50, 15.00,  'BuildMart Supply',  'Shelf C3'),
    ('Wood Glue 1L',    'Adhesive', 'bottle',    25,  8, 220.00, 'BuildMart Supply',  'Shelf C1')
ON CONFLICT (name) DO NOTHING;

-- ----------------------------------------------------------------------------
-- Ready-made products
-- ----------------------------------------------------------------------------
INSERT INTO products (name, description, category, price, stock_quantity)
VALUES
    ('Narra Dining Chair',       'Solid narra dining chair with natural finish',      'Dining',      2500.00, 12),
    ('Mahogany Coffee Table',    'Handcrafted mahogany coffee table',                 'Living Room', 5500.00,  5),
    ('Study Desk',               'Compact wooden study desk with two drawers',        'Office',      4200.00,  7),
    ('Wooden Storage Cabinet',   'Three-door storage cabinet with narra finish',      'Storage',     7800.00,  3),
    ('Garden Bench',             'Weather-treated outdoor wooden bench',              'Outdoor',     3600.00,  4)
ON CONFLICT (name) DO NOTHING;

-- ----------------------------------------------------------------------------
-- Workshop tools and equipment (internal only)
-- ----------------------------------------------------------------------------
INSERT INTO tools_equipment
    (name, category, quantity, tool_condition, status, purchase_date, last_maintenance)
VALUES
    ('Circular Saw',  'Power Tool',           2, 'good',         'available', (CURRENT_DATE - INTERVAL '2 years')::date,   (CURRENT_DATE - INTERVAL '3 months')::date),
    ('Electric Drill','Power Tool',           3, 'good',         'available', (CURRENT_DATE - INTERVAL '18 months')::date, (CURRENT_DATE - INTERVAL '2 months')::date),
    ('Hand Plane',    'Hand Tool',            5, 'needs_repair', 'available', (CURRENT_DATE - INTERVAL '3 years')::date,    (CURRENT_DATE - INTERVAL '8 months')::date),
    ('Workbench',     'Workshop Furniture',   4, 'good',         'in_use',    (CURRENT_DATE - INTERVAL '4 years')::date,    NULL)
ON CONFLICT (name) DO NOTHING;

-- ----------------------------------------------------------------------------
-- Sample project and todo
-- ----------------------------------------------------------------------------
INSERT INTO projects (name, description, customer_id, status, start_date, target_date, created_by)
SELECT 'Custom Dining Set for Ana',
       'Six-seater narra dining set with matching bench',
       cp.customer_id,
       'planned',
       CURRENT_DATE,
       (CURRENT_DATE + INTERVAL '30 days')::date,
       (SELECT user_id FROM users WHERE username = 'admin')
FROM customer_profiles cp
JOIN users uc ON uc.user_id = cp.user_id
WHERE uc.username = 'customer1'
  AND NOT EXISTS (SELECT 1 FROM projects WHERE name = 'Custom Dining Set for Ana');

INSERT INTO project_todos (project_id, title, description, assigned_to, status, priority, due_date)
SELECT p.project_id,
       'Prepare narra lumber',
       'Cut and plane narra boards for the tabletop',
       ep.employee_id,
       'todo',
       'high',
       (CURRENT_DATE + INTERVAL '5 days')::date
FROM projects p
JOIN employee_profiles ep ON TRUE
JOIN users u ON u.user_id = ep.user_id
WHERE p.name = 'Custom Dining Set for Ana'
  AND u.username = 'artisan1'
  AND NOT EXISTS (SELECT 1 FROM project_todos WHERE title = 'Prepare narra lumber');

-- ----------------------------------------------------------------------------
-- Sample variable-specification order awaiting manual review
-- ----------------------------------------------------------------------------
WITH cust AS (
    SELECT cp.customer_id
    FROM customer_profiles cp
    JOIN users u ON u.user_id = cp.user_id
    WHERE u.username = 'customer1'
),
creator AS (
    SELECT user_id FROM users WHERE username = 'auditor1'
),
new_order AS (
    INSERT INTO orders (customer_id, created_by, status, notes)
    SELECT cust.customer_id, creator.user_id, 'pending',
           'Custom dining set - please quote per item.'
    FROM cust CROSS JOIN creator
    WHERE NOT EXISTS (
        SELECT 1 FROM orders WHERE notes = 'Custom dining set - please quote per item.'
    )
    RETURNING order_id
),
items(item_name, quantity, specifications, special_instructions) AS (
    VALUES
        ('Narra Dining Chair', 6,
         '{"dimensions":"45cm x 50cm x 95cm","wood":"Narra","finish":"Natural matte","color":"Honey brown"}'::jsonb,
         'Round the seat edges.'),
        ('Custom Dining Table', 1,
         '{"dimensions":"180cm x 90cm x 75cm","wood":"Narra","finish":"Glossy","color":"Honey brown","legs":"6"}'::jsonb,
         'Detachable legs for delivery.')
)
INSERT INTO order_items (order_id, item_name, quantity, specifications, special_instructions)
SELECT o.order_id, i.item_name, i.quantity, i.specifications, i.special_instructions
FROM new_order o
CROSS JOIN items i;
