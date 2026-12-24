WITH purchases AS(
    SELECT CustomerID,
           DATE_TRUNC('month', InvoiceDate) AS purchase_month,
           DATE_TRUNC('month', MIN(InvoiceDate) OVER(PARTITION BY CustomerID))
                      AS cohort_month
    FROM '../data/online_retail_clean_final.parquet' 
    WHERE InvoiceDate < '2011-12-01'
), cohort_size AS(
    SELECT cohort_month, COUNT(DISTINCT CustomerID) AS size
    FROM purchases
    GROUP BY cohort_month
), t1 AS (
    SELECT cohort_month, 
       DATE_DIFF('month', cohort_month, purchase_month) AS month_index,
       COUNT(DISTINCT CustomerID) AS active
FROM purchases
GROUP BY cohort_month, month_index
)

SELECT a.cohort_month AS cohort_month,
       a.month_index AS month_index,
       a.active AS active,
       b.size AS cohort_size,
       ROUND(100 * a.active / b.size, 2) AS retention_pct
FROM t1 AS a 
LEFT JOIN cohort_size AS b
ON a.cohort_month = b.cohort_month
ORDER BY a.cohort_month, a.month_index

