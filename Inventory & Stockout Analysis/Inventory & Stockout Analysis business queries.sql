
-- ============================================================
--  SECTION 3: BUSINESS QUERIES
-- ============================================================

-- ---------------------------------------------------------------
-- Q1. Products currently below reorder level (need restocking)
-- ---------------------------------------------------------------
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    p.current_stock,
    p.reorder_level,
    p.reorder_quantity,
    (p.reorder_level - p.current_stock) AS stock_deficit,
    s.supplier_name,
    s.lead_time_days
FROM products p
JOIN categories c  ON p.category_id  = c.category_id
JOIN suppliers  s  ON p.supplier_id   = s.supplier_id
WHERE p.current_stock < p.reorder_level
ORDER BY stock_deficit DESC;


-- ---------------------------------------------------------------
-- Q2. Products that are completely out of stock (stockout = 0)
-- ---------------------------------------------------------------
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    w.warehouse_name,
    p.current_stock,
    p.reorder_quantity,
    s.supplier_name
FROM products p
JOIN categories c  ON p.category_id  = c.category_id
JOIN warehouses w  ON p.warehouse_id  = w.warehouse_id
JOIN suppliers  s  ON p.supplier_id   = s.supplier_id
WHERE p.current_stock = 0;


-- ---------------------------------------------------------------
-- Q3. Monthly sales quantity and revenue per product
-- ---------------------------------------------------------------
SELECT
    p.product_name,
    c.category_name,
    DATE_FORMAT(st.sale_date, '%Y-%m') AS sale_month,
    SUM(st.quantity_sold)              AS total_units_sold,
    ROUND(SUM(st.quantity_sold * st.sale_price), 2) AS total_revenue
FROM sales_transactions st
JOIN products   p ON st.product_id  = p.product_id
JOIN categories c ON p.category_id  = c.category_id
GROUP BY p.product_name, c.category_name, sale_month
ORDER BY sale_month, total_revenue DESC;


-- ---------------------------------------------------------------
-- Q4. Average daily sales rate and days of stock remaining
--     (helps predict when stockout will occur)
-- ---------------------------------------------------------------
WITH daily_sales AS (
    SELECT
        product_id,
        SUM(quantity_sold)                                      AS total_sold,
        DATEDIFF(MAX(sale_date), MIN(sale_date)) + 1            AS days_active,
        ROUND(SUM(quantity_sold) /
              (DATEDIFF(MAX(sale_date), MIN(sale_date)) + 1), 2) AS avg_daily_sales
    FROM sales_transactions
    GROUP BY product_id
)
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    p.current_stock,
    ds.avg_daily_sales,
    CASE
        WHEN ds.avg_daily_sales > 0
        THEN ROUND(p.current_stock / ds.avg_daily_sales, 0)
        ELSE NULL
    END AS days_of_stock_left,
    CASE
        WHEN ds.avg_daily_sales > 0 AND
             ROUND(p.current_stock / ds.avg_daily_sales, 0) < 30
        THEN 'URGENT REORDER'
        WHEN ds.avg_daily_sales > 0 AND
             ROUND(p.current_stock / ds.avg_daily_sales, 0) < 60
        THEN 'REORDER SOON'
        ELSE 'SUFFICIENT'
    END AS stock_status
FROM products p
JOIN categories c ON p.category_id = c.category_id
JOIN daily_sales ds ON p.product_id = ds.product_id
ORDER BY days_of_stock_left ASC;


-- ---------------------------------------------------------------
-- Q5. Top 5 fastest-selling products (by total units sold)
-- ---------------------------------------------------------------
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    SUM(st.quantity_sold)                                    AS total_units_sold,
    ROUND(SUM(st.quantity_sold * st.sale_price), 2)          AS total_revenue,
    RANK() OVER (ORDER BY SUM(st.quantity_sold) DESC)        AS sales_rank
FROM sales_transactions st
JOIN products   p ON st.product_id = p.product_id
JOIN categories c ON p.category_id = c.category_id
GROUP BY p.product_id, p.product_name, c.category_name
ORDER BY total_units_sold DESC
LIMIT 5;


-- ---------------------------------------------------------------
-- Q6. Slow-moving products (low sales in last 90 days)
-- ---------------------------------------------------------------
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    p.current_stock,
    COALESCE(SUM(st.quantity_sold), 0) AS units_sold_last_90_days,
    ROUND(p.current_stock * p.unit_price, 2) AS stock_value_at_risk
FROM products p
JOIN categories c ON p.category_id = c.category_id
LEFT JOIN sales_transactions st
    ON st.product_id = p.product_id
   AND st.sale_date >= DATE_SUB(CURDATE(), INTERVAL 90 DAY)
GROUP BY p.product_id, p.product_name, c.category_name,
         p.current_stock, p.unit_price
HAVING units_sold_last_90_days < 15
ORDER BY stock_value_at_risk DESC;


-- ---------------------------------------------------------------
-- Q7. Products expiring within the next 60 days
-- ---------------------------------------------------------------
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    p.current_stock,
    p.expiry_date,
    DATEDIFF(p.expiry_date, CURDATE()) AS days_to_expiry,
    ROUND(p.current_stock * p.unit_price, 2) AS at_risk_stock_value,
    CASE
        WHEN DATEDIFF(p.expiry_date, CURDATE()) <= 30  THEN 'CRITICAL'
        WHEN DATEDIFF(p.expiry_date, CURDATE()) <= 60  THEN 'WARNING'
        ELSE 'MONITOR'
    END AS urgency_flag
FROM products p
JOIN categories c ON p.category_id = c.category_id
WHERE p.expiry_date IS NOT NULL
  AND p.expiry_date <= DATE_ADD(CURDATE(), INTERVAL 60 DAY)
ORDER BY days_to_expiry ASC;


-- ---------------------------------------------------------------
-- Q8. Supplier-wise purchase order performance
--     (on-time delivery, partial deliveries, pending orders)
-- ---------------------------------------------------------------
SELECT
    s.supplier_name,
    COUNT(po.order_id)                                    AS total_orders,
    SUM(CASE WHEN po.status = 'Received' THEN 1 ELSE 0 END) AS fully_received,
    SUM(CASE WHEN po.status = 'Partial'  THEN 1 ELSE 0 END) AS partial_delivery,
    SUM(CASE WHEN po.status = 'Pending'  THEN 1 ELSE 0 END) AS pending_orders,
    SUM(CASE WHEN po.status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
    ROUND(AVG(DATEDIFF(po.received_date, po.order_date)), 1) AS avg_actual_lead_days,
    s.lead_time_days                                      AS promised_lead_days
FROM purchase_orders po
JOIN suppliers s ON po.supplier_id = s.supplier_id
GROUP BY s.supplier_id, s.supplier_name, s.lead_time_days
ORDER BY total_orders DESC;


-- ---------------------------------------------------------------
-- Q9. Category-wise inventory value and stockout risk summary
-- ---------------------------------------------------------------
SELECT
    c.category_name,
    COUNT(p.product_id)                               AS total_products,
    SUM(p.current_stock)                              AS total_units_in_stock,
    ROUND(SUM(p.current_stock * p.unit_price), 2)    AS total_inventory_value,
    SUM(CASE WHEN p.current_stock = 0 THEN 1 ELSE 0 END)                   AS stockout_count,
    SUM(CASE WHEN p.current_stock < p.reorder_level THEN 1 ELSE 0 END)     AS below_reorder_count,
    ROUND(
        SUM(CASE WHEN p.current_stock < p.reorder_level THEN 1 ELSE 0 END)
        / COUNT(p.product_id) * 100, 1
    ) AS pct_at_risk
FROM products p
JOIN categories c ON p.category_id = c.category_id
GROUP BY c.category_id, c.category_name
ORDER BY pct_at_risk DESC;


-- ---------------------------------------------------------------
-- Q10. Stock movement trend — monthly IN vs OUT per product
--      (to identify demand spikes or supply gaps)
-- ---------------------------------------------------------------
SELECT
    p.product_name,
    DATE_FORMAT(sm.movement_date, '%Y-%m')           AS month,
    SUM(CASE WHEN sm.movement_type = 'IN'  THEN sm.quantity ELSE 0 END) AS stock_in,
    SUM(CASE WHEN sm.movement_type = 'OUT' THEN sm.quantity ELSE 0 END) AS stock_out,
    SUM(CASE WHEN sm.movement_type = 'IN'  THEN sm.quantity ELSE 0 END)
    - SUM(CASE WHEN sm.movement_type = 'OUT' THEN sm.quantity ELSE 0 END) AS net_change
FROM stock_movements sm
JOIN products p ON sm.product_id = p.product_id
GROUP BY p.product_name, month
ORDER BY p.product_name, month;


-- ---------------------------------------------------------------
-- Q11. Warehouse-wise stock health summary
-- ---------------------------------------------------------------
SELECT
    w.warehouse_name,
    w.location,
    COUNT(p.product_id)                             AS total_skus,
    SUM(p.current_stock)                            AS total_units,
    ROUND(SUM(p.current_stock * p.unit_price), 2)  AS inventory_value,
    SUM(CASE WHEN p.current_stock = 0 THEN 1 ELSE 0 END)               AS stockouts,
    SUM(CASE WHEN p.current_stock < p.reorder_level THEN 1 ELSE 0 END) AS low_stock_items
FROM warehouses w
JOIN products p ON w.warehouse_id = p.warehouse_id
GROUP BY w.warehouse_id, w.warehouse_name, w.location
ORDER BY inventory_value DESC;


-- ---------------------------------------------------------------
-- Q12. Reorder recommendation report
--      (suggested order quantity with estimated cost)
-- ---------------------------------------------------------------
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    s.supplier_name,
    p.current_stock,
    p.reorder_level,
    p.reorder_quantity                               AS suggested_order_qty,
    ROUND(p.reorder_quantity * po_avg.avg_unit_cost, 2) AS estimated_order_cost,
    s.lead_time_days,
    DATE_ADD(CURDATE(), INTERVAL s.lead_time_days DAY) AS expected_arrival_date
FROM products p
JOIN categories c ON p.category_id = c.category_id
JOIN suppliers  s ON p.supplier_id  = s.supplier_id
LEFT JOIN (
    SELECT product_id, ROUND(AVG(unit_cost), 2) AS avg_unit_cost
    FROM purchase_orders
    WHERE status IN ('Received', 'Partial')
    GROUP BY product_id
) po_avg ON p.product_id = po_avg.product_id
WHERE p.current_stock < p.reorder_level
ORDER BY (p.reorder_level - p.current_stock) DESC;
