WITH cancelled_val AS(
    SELECT CustomerID, SUM(Revenue) AS cancelled_amt
    FROM '../data/online_retail_cancellations.parquet'
    WHERE InvoiceDate < DATE'{cutoff}' + 1 
          AND NOT matched 
          AND regexp_matches(StockCode, '^\d{{5}}')
    GROUP BY CustomerID
), 
  eligible_customers AS(
    SELECT CustomerID,
           DATE_DIFF('day', MAX(CAST(InvoiceDate AS DATE)), DATE'{cutoff}') AS recency,
           COUNT(DISTINCT CAST(InvoiceDate AS DATE)) AS frequency,
           SUM(Revenue) AS Rev,
           DATE_DIFF('day', MIN(CAST(InvoiceDate AS DATE)), DATE'{cutoff}') AS tenure
    FROM '../data/online_retail_purchases_all.parquet'
    WHERE InvoiceDate < DATE'{cutoff}' + 1 
          AND (cancellation_date IS NULL OR cancellation_date >= DATE'{cutoff}' + 1)
    GROUP BY CustomerID
    HAVING MIN(DATE_DIFF('day', CAST(InvoiceDate AS DATE), DATE'{cutoff}')) <= {N1}
)

SELECT e.CustomerID AS CustomerID,
       e.recency AS recency,
       e.frequency AS frequency,
       e.tenure AS tenure,
       e.Rev - COALESCE(c.cancelled_amt, 0) AS monetary
FROM eligible_customers AS e 
LEFT JOIN cancelled_val AS c 
ON e.CustomerID = c.CustomerID
