-- ============================================================
--  PROJECT: Inventory & Stockout Analysis
--  Tool   : MySQL
--  Domain : Retail / Supply Chain
-- =============================================================
--  SECTION 1: SCHEMA CREATION
-- ============================================================

CREATE DATABASE IF NOT EXISTS inventory_db;
USE inventory_db;

-- 1. Categories
CREATE TABLE categories (
    category_id   INT PRIMARY KEY AUTO_INCREMENT,
    category_name VARCHAR(100) NOT NULL,
    description   VARCHAR(255)
);

-- 2. Suppliers
CREATE TABLE suppliers (
    supplier_id   INT PRIMARY KEY AUTO_INCREMENT,
    supplier_name VARCHAR(150) NOT NULL,
    contact_email VARCHAR(150),
    city VARCHAR(100),
    lead_time_days INT  -- avg days to deliver after order
);

-- 3. Warehouses
CREATE TABLE warehouses (
    warehouse_id   INT PRIMARY KEY AUTO_INCREMENT,
    warehouse_name VARCHAR(100) NOT NULL,
    location       VARCHAR(100)
);

-- 4. Products
CREATE TABLE products (
    product_id        INT PRIMARY KEY AUTO_INCREMENT,
    product_name      VARCHAR(150) NOT NULL,
    category_id       INT, -- for 
    supplier_id       INT, -- for
    warehouse_id      INT, -- for
    unit_price        DECIMAL(10,2),
    reorder_level     INT,   -- minimum stock before reorder is triggered
    reorder_quantity  INT,   -- quantity to order when restocking
    current_stock     INT,
    expiry_date       DATE,  -- NULL for non-perishable items
    FOREIGN KEY (category_id)  REFERENCES categories(category_id),
    FOREIGN KEY (supplier_id)  REFERENCES suppliers(supplier_id),
    FOREIGN KEY (warehouse_id) REFERENCES warehouses(warehouse_id)
);

-- 5. Sales Transactions
CREATE TABLE sales_transactions (
    sale_id       INT PRIMARY KEY AUTO_INCREMENT,
    product_id    INT, -- for 
    sale_date     DATE,
    quantity_sold INT,
    sale_price    DECIMAL(10,2),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- 6. Purchase Orders (restocking orders placed to suppliers)
CREATE TABLE purchase_orders (
    order_id         INT PRIMARY KEY AUTO_INCREMENT,
    product_id       INT, --  foreign key
    supplier_id      INT,  --  foreign key
    order_date       DATE,
    expected_date    DATE,
    received_date    DATE,   -- NULL if not yet received
    quantity_ordered INT,
    quantity_received INT,
    unit_cost        DECIMAL(10,2),
    status           ENUM('Pending','Received','Partial','Cancelled'),
    FOREIGN KEY (product_id)  REFERENCES products(product_id),
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id)
);

-- 7. Stock Movements (all in/out movements for audit trail)
CREATE TABLE stock_movements (
    movement_id   INT PRIMARY KEY AUTO_INCREMENT,
    product_id    INT,
    movement_date DATE,
    movement_type ENUM('IN','OUT','ADJUSTMENT','RETURN'),
    quantity      INT,
    reason        VARCHAR(200),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

