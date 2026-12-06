
----1)Monthly bookings.
SELECT
    FORMAT(booked_at, 'yyyy-MM') AS booking_month,
    YEAR(booked_at)  AS booking_year,
    MONTH(booked_at)   AS month_number,
    COUNT(*) AS total_bookings,
    SUM(CASE WHEN status = 'Completed'   THEN 1 ELSE 0 END) AS completed_bookings,
    SUM(CASE WHEN status = 'Pending'     THEN 1 ELSE 0 END) AS pending_bookings,
    SUM(CASE WHEN status = 'In Progress' THEN 1 ELSE 0 END) AS in_progress_bookings,
    SUM(CASE WHEN status = 'Cancelled'   THEN 1 ELSE 0 END) AS cancelled_bookings,
    SUM(CASE WHEN status = 'No-show'     THEN 1 ELSE 0 END) AS noshow_bookings,
    SUM(quoted_price_pkr)        AS total_quoted_pkr,
    SUM(CASE WHEN status = 'Completed' THEN quoted_price_pkr ELSE 0 END) AS completed_quoted_pkr
FROM dbo.bookings
GROUP BY
    FORMAT(booked_at, 'yyyy-MM'),
    YEAR(booked_at),
    MONTH(booked_at)
ORDER BY
    booking_year,
    month_number;





-----2) Top 10 services by revenue (payments).
SELECT TOP 10
    s.service_id,
    s.service_name,
    s.category,
    COUNT(p.payment_id) AS total_payments,
    SUM(p.amount_pkr)  AS total_revenue_pkr,
    CAST(AVG(CAST(p.amount_pkr AS DECIMAL(12,2))) AS DECIMAL(10,2)) AS avg_payment_pkr,
    SUM(CASE WHEN p.is_flagged_fraud = 0 THEN p.amount_pkr ELSE 0 END) AS verified_revenue_pkr
FROM dbo.payments p
INNER JOIN dbo.bookings b
    ON p.booking_id = b.booking_id
INNER JOIN dbo.services s
    ON b.service_id = s.service_id
GROUP BY
    s.service_id,
    s.service_name,
    s.category
ORDER BY
    total_revenue_pkr DESC;




----3)Bookings by status.
SELECT
    status,
    COUNT(*) AS booking_count,
    CAST(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS pct_share,
    SUM(quoted_price_pkr) AS total_quoted_pkr,
    CAST(AVG(CAST(quoted_price_pkr AS DECIMAL(12,2))) AS DECIMAL(10,2)) AS avg_quoted_pkr
FROM dbo.bookings
GROUP BY
    status
ORDER BY
    booking_count DESC;



-------------4) Customers and revenue per area.


SELECT
    b.area,
    COUNT(DISTINCT b.customer_id) AS total_customers,
    SUM(p.amount_pkr)             AS total_revenue_pkr
FROM dbo.bookings b
JOIN dbo.payments p
    ON b.booking_id = p.booking_id
GROUP BY
    b.area
ORDER BY
    total_revenue_pkr DESC;

----5)Average rating per category (min 50 reviews)

SELECT
    s.category,
    COUNT(r.review_id) AS review_count,
    ROUND(AVG(CAST(r.rating AS FLOAT)), 2) AS avg_rating
FROM dbo.reviews r
JOIN dbo.bookings b ON r.booking_id = b.booking_id
JOIN dbo.services s ON b.service_id = s.service_id
GROUP BY s.category
HAVING COUNT(r.review_id) >= 50
ORDER BY avg_rating DESC;




-----6) Payment methodshare with average amount.
SELECT
    method,
    COUNT(*) AS payment_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_pct,
    ROUND(AVG(CAST(amount_pkr AS FLOAT)), 2) AS avg_amount_pkr,
    SUM(amount_pkr) AS total_amount_pkr
FROM dbo.payments
GROUP BY method
ORDER BY payment_count DESC;


---7) Average days from booking to
scheduled date per area.
SELECT
    area,
    COUNT(*) AS booking_count,
    ROUND(AVG(CAST(DATEDIFF(DAY, booked_at, scheduled_for) AS FLOAT)), 2) AS avg_days_to_schedule
FROM dbo.bookings
GROUP BY area
ORDER BY avg_days_to_schedule DESC;


----8) Top 10 providers by revenue withaverage rating.

SELECT TOP 10
    pr.provider_id,
    pr.provider_name,
    pr.category,
    SUM(py.amount_pkr) AS total_revenue_pkr,
    pr.rating_avg      AS avg_rating
FROM dbo.providers pr
JOIN dbo.bookings b
    ON pr.provider_id = b.provider_id
JOIN dbo.payments py
    ON b.booking_id = py.booking_id
GROUP BY
    pr.provider_id,
    pr.provider_name,
    pr.category,
    pr.rating_avg
ORDER BY
    total_revenue_pkr DESC;


------- 9) Monthly revenue with month-over-month growth%.
WITH MonthlyRev AS (
    SELECT
        FORMAT(paid_at, 'yyyy-MM') AS payment_month,
        SUM(amount_pkr)            AS revenue_pkr
    FROM dbo.payments
    GROUP BY FORMAT(paid_at, 'yyyy-MM')
)
SELECT
   payment_month,
   revenue_pkr,
   LAG(revenue_pkr) OVER (ORDER BY payment_month) AS prev_month_revenue,
   ROUND(
   (revenue_pkr - LAG(revenue_pkr) OVER (ORDER BY payment_month)) * 100.0
   / LAG(revenue_pkr) OVER (ORDER BY payment_month),
   2
    ) AS mom_growth_pct
FROM MonthlyRev
ORDER BY payment_month;



----10) Top 3 services by revenue within each area (window function).

WITH AreaServiceRev AS (
    SELECT
        b.area,
        s.service_id,
        s.service_name,
        SUM(p.amount_pkr) AS revenue_pkr,
        DENSE_RANK() OVER (
        PARTITION BY b.area
        ORDER BY SUM(p.amount_pkr) DESC
        ) AS rnk
    FROM dbo.payments p
    JOIN dbo.bookings b ON p.booking_id = b.booking_id
    JOIN dbo.services s ON b.service_id = s.service_id
    GROUP BY
        b.area,
        s.service_id,
        s.service_name
)
SELECT
    area,
    rnk,
    service_id,
    service_name,
    revenue_pkr
FROM AreaServiceRev
WHERE rnk <= 3
ORDER BY
    area,
    rnk;



------11) Average quoted price per category.

SELECT
    s.category,
    COUNT(b.booking_id) AS booking_count,
    AVG(b.quoted_price_pkr) AS avg_quoted_price_pkr
FROM dbo.bookings b
JOIN dbo.services s ON b.service_id = s.service_id
GROUP BY s.category
ORDER BY avg_quoted_price_pkr DESC;



-----12) Customers with more than 10 bookings.
sELECT
    c.customer_id,
    c.full_name,
    c.area,
    COUNT(b.booking_id) AS total_bookings
FROM dbo.customers c
JOIN dbo.bookings b ON c.customer_id = b.customer_id
GROUP BY
    c.customer_id,
    c.full_name,
    c.area
HAVING COUNT(b.booking_id) > 10
ORDER BY total_bookings DESC, c.customer_id;
