WITH eligible_customers AS(
    SELECT CustomerID
    FROM '../data/online_retail_purchases_all.parquet'
    WHERE InvoiceDate < DATE'{cutoff}' + 1
    GROUP BY CustomerID
    HAVING MIN(DATE_DIFF('day', CAST(InvoiceDate AS DATE), DATE'{cutoff}')) <= {N1}
)
SELECT DISTINCT e.CustomerID AS CustomerID,
       CASE WHEN a.CustomerID IS NULL THEN 1 ELSE 0 END AS churned
FROM eligible_customers AS e
LEFT JOIN '../data/online_retail_clean_final.parquet' AS a
ON e.CustomerID = a.CustomerID AND CAST(a.InvoiceDate AS DATE) >= DATE'{cutoff}' + 1 
       AND CAST(a.InvoiceDate AS DATE) < DATE'{cutoff}' + {N2}
 

