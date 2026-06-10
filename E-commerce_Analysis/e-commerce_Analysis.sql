use e_commerce;
select * from customers;
select * from employees;
select * from order_items;
select * from orders;
select * from products;



 -- SQL QUERIES FOR ANALYSES-- 

-- List all customers from Hyderabad
SELECT * FROM CUSTOMERS WHERE CITY='Hyderabad';

-- Find customers in a specific city JOIN AFTER 2019
SELECT * FROM CUSTOMERS WHERE CITY='Hyderabad' AND signup_date >= '2019-12-31';

-- Show all products with price above ₹1000, sorted highest first
SELECT * FROM PRODUCTS WHERE PRICE >1000
ORDER BY PRICE DESC;

-- How many orders has each customer placed?
SELECT CUSTOMER_ID,COUNT(ORDER_ID) AS TOTAL_ORDERS FROM ORDERS
GROUP BY CUSTOMER_ID;

-- What is the total quantity sold for each product?
-- Inventory team needs to know which products move fastest.
SELECT P.PRODUCT_ID,P.PRODUCT_NAME, SUM(O.QUANTITY) AS QUANTITY_SOLD FROM PRODUCTS P
JOIN ORDER_ITEMS O ON P.PRODUCT_ID= O.PRODUCT_ID
GROUP BY P.PRODUCT_ID;

-- List all orders placed in March 2024
-- Monthly reporting — pull all activity for a given month.
SELECT * FROM ORDERS
WHERE ORDER_DATE BETWEEN '2024-03-01' AND '2024-03-31';

-- What is the total revenue generated per month?
-- Finance team needs a monthly revenue trend to track growth.
SELECT  DATE_FORMAT(O.order_date, '%m') as months ,SUM(OI.quantity * P.price) as total_revenue FROM ORDERS O
JOIN ORDER_ITEMS OI ON O.ORDER_ID=OI.ORDER_ID
JOIN PRODUCTS P ON P.PRODUCT_ID=OI.PRODUCT_ID
GROUP BY O.order_date,'m';

-- Who are the top 3 customers by total spending?
-- Loyalty team wants to identify VIP customers for special offers.
select c.customer_id,c.name,sum(oi.quantity*p.price) as total_spend from customers c
join orders o on c.customer_id=o.customer_id
join order_items oi on oi.order_id=o.order_id
join products p on p.product_id=oi.product_id
group by c.customer_id
order by total_spend desc limit 3;

-- Which product category generates the most revenue?
-- Category managers need to know where to invest more budget.
select p.product_id,p.product_name,sum(o.quantity*p.price) as most_revenue from products p
join order_items o on p.product_id=o.product_id
group by p.product_id
order by most_revenue desc limit 1;


-- Find customers who have placed more than 2 orders
-- Identify repeat buyers — they are more likely to convert on upsells.
use e_commerce;
select c.customer_id,c.name,count(o.order_id) as order_count from customers c
join orders o on c.customer_id=o.customer_id
group by c.customer_id
having count(o.order_id) >1;



-- What is the average order value (revenue per order)?
-- Key e-commerce KPI — helps benchmark basket size.
select round(avg(order_rev),2) as avg_value from (
select o.order_id,sum(oi.quantity * p.price) as order_rev from orders o
join order_items oi on o.order_id=oi.order_id
join products p on oi.product_id=p.product_id
group by o.order_id
) as order_total;


-- Which city has the highest number of orders?
-- Logistics team wants to know which cities drive the most volume.
select c.city,count(o.order_id) as total_orders from customers c 
join orders o on c.customer_id = o.customer_id
group by c.city
order by total_orders desc
limit 1;

-- Find customers who signed up but never placed an order (churned before buying)- Advanced
-- Marketing wants to target these users with a re-engagement campaign.
select  c.customer_id,
    c.name,
    c.city,
    c.signup_date from customers c 
Left join orders o on c.customer_id = o.customer_id
where O.order_id IS NULL;

-- For each month, which was the best-selling product by quantity?
-- Trend analysis — spot seasonal winners and plan promotions.
WITH monthly_sales AS (
    SELECT  DATE_FORMAT(o.order_date, '%Y-%m')  AS month,
        p.product_name,SUM(oi.quantity) AS total_qty_sold FROM orders o
    JOIN order_items oi ON o.order_id  = oi.order_id
    JOIN products p     ON oi.product_id = p.product_id
    GROUP BY month, p.product_id, p.product_name
),
ranked_products AS (
    SELECT 
        month,product_name,total_qty_sold,
        RANK() OVER ( PARTITION BY month 
            ORDER BY total_qty_sold DESC
        ) AS rnk
    FROM monthly_sales
    )
    
SELECT month,product_name,total_qty_sold,rnk FROM ranked_products
WHERE rnk = 1
ORDER BY month;


-- Calculate each customer's lifetime value and classify them as Gold, Silver, or Bronze - Advanced
-- Customer segmentation for tiered loyalty programs.
-- 1 Calculate total spend per customer
WITH customer_spend AS (
    SELECT  c.customer_id,c.name, c.city, c.signup_date,
 count( distinct o.order_id) AS total_orders,
SUM(oi.quantity * p.price)  AS lifetime_value
    FROM customers c
    JOIN orders o      ON c.customer_id  = o.customer_id
    JOIN order_items oi ON o.order_id   = oi.order_id
    JOIN products p     ON oi.product_id = p.product_id
    GROUP BY c.customer_id, c.name, c.city, c.signup_date
),

classified AS (
    SELECT customer_id,name, city, signup_date, total_orders,
	ROUND(lifetime_value, 2) AS lifetime_value,
        CASE 
            WHEN lifetime_value >= 10000 THEN 'Gold'
            WHEN lifetime_value >= 5000  THEN 'Silver'
            ELSE                              'Bronze'
        END AS tier,
        RANK() OVER (
            ORDER BY lifetime_value DESC) AS value_rank
    FROM customer_spend
)
SELECT value_rank,name,city,total_orders,lifetime_value,tier,DATEDIFF(CURDATE(), signup_date)  AS days_as_customer
FROM classified
ORDER BY value_rank;
