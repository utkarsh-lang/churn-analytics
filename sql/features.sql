WITH cancelled_val AS(
    SELECT CustomerID, 
           SUM(CASE WHEN NOT matched THEN Revenue ELSE 0 END) AS cancelled_amt,
           COUNT(DISTINCT InvoiceNo) AS cancelled_invoices
    FROM '../data/online_retail_cancellations.parquet'
    WHERE InvoiceDate < DATE'{cutoff}' + 1 
          AND regexp_matches(StockCode, '^\d{{5}}')
    GROUP BY CustomerID
), 
  eligible_customers AS(
    SELECT CustomerID,
           DATE_DIFF('day', MAX(CAST(InvoiceDate AS DATE)), DATE'{cutoff}') AS recency,
           COUNT(DISTINCT CAST(InvoiceDate AS DATE)) AS frequency,
           SUM(Revenue) AS Rev,
           DATE_DIFF('day', MIN(CAST(InvoiceDate AS DATE)), DATE'{cutoff}') AS tenure,
           ROUND(DATE_DIFF('day', MIN(CAST(InvoiceDate AS DATE)), MAX(CAST(InvoiceDate AS DATE))) / (frequency - 1), 2) AS avg_gap_days,
           COUNT(DISTINCT StockCode) AS n_products,
           ROUND(Rev / COUNT(DISTINCT InvoiceNo), 2) AS avg_order_value,
           SUM(CASE WHEN CAST(InvoiceDate AS DATE) > DATE'{cutoff}' - 90 THEN Revenue ELSE 0 END) AS spend_last_90,
           COUNT(DISTINCT InvoiceNo) AS purchase_invoices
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
       e.Rev - COALESCE(c.cancelled_amt, 0) AS monetary,
       e.avg_gap_days AS avg_gap_days,
       e.n_products AS n_products,
       e.avg_order_value AS avg_order_value,
       e.spend_last_90 AS spend_last_90,
       COALESCE(ROUND(100 * c.cancelled_invoices / (e.purchase_invoices + c.cancelled_invoices), 2), 0)AS cancel_rate
FROM eligible_customers AS e 
LEFT JOIN cancelled_val AS c 
ON e.CustomerID = c.CustomerID
