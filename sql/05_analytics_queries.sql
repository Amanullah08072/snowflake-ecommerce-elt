-- Analysis
SELECT * FROM customers LIMIT 5;
SELECT * FROM orders LIMIT 5;
SELECT * FROM order_items LIMIT 5;
SELECT * FROM payments LIMIT 5;
SELECT * FROM products LIMIT 5;

SELECT oi.order_id, SUM(p.price*oi.quantity) AS order_price
FROM products p
JOIN order_items oi ON oi.product_id = p.product_id
GROUP BY order_id
ORDER BY order_id;

-- Q1: Total revenue generated across all orders
SELECT SUM(p.amount) AS net_total_revenue
FROM payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.status = 'completed';

-- Q2: Top 5 products by quantity sold
SELECT p.name, SUM(oi.quantity) AS sum_of_quantity
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
GROUP BY p.name
ORDER BY sum_of_quantity DESC
LIMIT 5;

-- Q3: Number of orders per city
SELECT COUNT(o.order_id) AS no_of_orders, c.city
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
GROUP BY c.city;

-- Q4: Month wise revenue trend for 2023
SELECT SUM(p.amount), MONTH(p.payment_date) AS month
FROM payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.status = 'completed'
GROUP BY MONTH(p.payment_date)
ORDER BY month;

-- Q5: Top 3 customers by total spend
SELECT SUM(p.amount) AS total_spend, c.name
FROM payments p
JOIN orders o ON o.order_id = p.order_id
JOIN customers c ON c.customer_id = o.customer_id
GROUP BY c.name
ORDER BY total_spend DESC
LIMIT 3;

-- Q6: Revenue by product category
SELECT SUM(pr.price * oi.quantity) AS revenue, pr.category
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
JOIN products pr ON oi.product_id = pr.product_id
GROUP BY pr.category;

-- Q7: Running total of revenue by month
WITH monthly_revenue AS (
    SELECT SUM(p.amount) AS monthly_total, MONTH(p.payment_date) AS month
    FROM payments p
    JOIN orders o ON o.order_id = p.order_id
    WHERE o.status = 'completed'
    GROUP BY MONTH(p.payment_date)
)
SELECT month, monthly_total,
       SUM(monthly_total) OVER (ORDER BY month) AS running_total
FROM monthly_revenue
ORDER BY month;

-- Q8: Rank customers by spend within each city
WITH customer_sum AS (
    SELECT SUM(p.amount) AS total_revenue_per_customer, c.name, c.city
    FROM payments p
    JOIN orders o ON o.order_id = p.order_id
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.status = 'completed'
    GROUP BY c.name, c.city
)
SELECT RANK() OVER (PARTITION BY city ORDER BY total_revenue_per_customer DESC) AS rank,
       name, city
FROM customer_sum;

-- Q9: Month over month revenue growth %
WITH monthly_revenue AS (
    SELECT SUM(p.amount) AS monthly_total, MONTH(p.payment_date) AS month
    FROM payments p
    JOIN orders o ON o.order_id = p.order_id
    WHERE o.status = 'completed'
    GROUP BY MONTH(p.payment_date)
),
monthly_revenue_comparator AS (
    SELECT month,
           LAG(monthly_total, 1) OVER (ORDER BY month) AS previous_month_total,
           monthly_total AS current_month_total
    FROM monthly_revenue
)
SELECT COALESCE(ROUND((current_month_total - previous_month_total) / previous_month_total * 100), 0) AS "Growth%",
       month
FROM monthly_revenue_comparator;
