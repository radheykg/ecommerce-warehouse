SELECT
    {{ dbt_utils.generate_surrogate_key(['review_id', 'order_id']) }} AS review_sk,
    review_id,
    order_id,
    review_score,
    CASE
        WHEN review_score >= 4 THEN 'positive'
        WHEN review_score = 3 THEN 'neutral'
        ELSE 'negative'
    END AS review_sentiment,
    review_comment_title,
    review_comment_message,
    has_comment,
    review_creation_date,
    review_answer_timestamp,
    DATEDIFF('hour', review_creation_date, review_answer_timestamp) AS response_time_hours
FROM {{ ref('stg_reviews') }}