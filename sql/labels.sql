WITH eligible_customers AS (
    SELECT CustomerID
    FROM '../data/online_retail_purchases_all.parquet'
    WHERE CAST(InvoiceDate AS DATE) <= DATE '{cutoff}'
      AND (cancellation_date IS NULL
           OR CAST(cancellation_date AS DATE) > DATE '{cutoff}')
    GROUP BY CustomerID
    HAVING DATE_DIFF('day', MAX(CAST(InvoiceDate AS DATE)), DATE '{cutoff}') <= {N1}
)
SELECT DISTINCT e.CustomerID,
       CASE WHEN a.CustomerID IS NULL THEN 1 ELSE 0 END AS churned
FROM eligible_customers AS e
LEFT JOIN '../data/online_retail_clean_final.parquet' AS a
  ON e.CustomerID = a.CustomerID
 AND CAST(a.InvoiceDate AS DATE) >  DATE '{cutoff}'
 AND CAST(a.InvoiceDate AS DATE) <= DATE '{cutoff}' + {N2}