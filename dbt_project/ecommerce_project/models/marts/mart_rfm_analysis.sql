-- RFM (Recency, Frequency, Monetary) customer segmentation.
-- Scores each customer 1-5 on three dimensions and assigns a segment label.
-- Reference date: the max order date in the dataset (snapshot approach).

{{ config(materialized='table') }}

WITH reference_date AS (
    SELECT MAX(order_purchase_timestamp)::DATE AS max_date
    FROM {{ ref('stg_orders') }}
),

customer_metrics AS (
    SELECT
        c.customer_unique_id,
        DATEDIFF('day',
            MAX(o.order_purchase_timestamp)::DATE,
            (SELECT max_date FROM reference_date)
        ) AS recency_days,
        COUNT(DISTINCT o.order_id) AS frequency,
        COALESCE(SUM(oi.price + oi.freight_value), 0) AS monetary
    FROM {{ ref('stg_customers') }} c
    INNER JOIN {{ ref('stg_orders') }} o ON c.customer_id = o.customer_id
    INNER JOIN {{ ref('stg_order_items') }} oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

-- Score each dimension 1-5 using NTILE (5 = best)
rfm_scored AS (
    SELECT
        customer_unique_id,
        recency_days,
        frequency,
        monetary,

        -- For recency, lower days = better, so we reverse: NTILE gives 5 to the lowest bucket
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC) AS m_score
    FROM customer_metrics
)

SELECT
    customer_unique_id,
    recency_days,
    frequency,
    ROUND(monetary, 2) AS monetary,
    r_score,
    f_score,
    m_score,

    -- Combined RFM score (e.g., '555' = best customer)
    r_score * 100 + f_score * 10 + m_score AS rfm_combined,

    -- Simple average for overall ranking
    ROUND((r_score + f_score + m_score) / 3.0, 2) AS rfm_avg_score,

    -- Business-friendly segment labels
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'champions'
        WHEN r_score >= 4 AND f_score >= 2 AND f_score <= 3 THEN 'potential_loyalists'
        WHEN r_score >= 4 AND f_score <= 1 THEN 'new_customers'
        WHEN r_score >= 3 AND f_score >= 3 AND m_score >= 3 THEN 'loyal_customers'
        WHEN r_score >= 3 AND m_score >= 4 THEN 'big_spenders'
        WHEN r_score <= 2 AND f_score >= 3 THEN 'at_risk'
        WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4 THEN 'cant_lose_them'
        WHEN r_score <= 2 AND f_score <= 2 THEN 'hibernating'
        WHEN r_score <= 1 AND f_score <= 1 THEN 'lost'
        ELSE 'needs_attention'
    END AS rfm_segment

FROM rfm_scored
