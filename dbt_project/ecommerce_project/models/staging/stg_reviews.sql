SELECT
    review_id,
    order_id,
    review_score::INT as review_score,
    review_comment_title,
    review_comment_message,
    CASE WHEN LENGTH(TRIM(COALESCE(review_comment_message, ''))) > 0 THEN TRUE ELSE FALSE END as has_comment,
    review_creation_date::TIMESTAMP_NTZ as review_creation_date,
    review_answer_timestamp::TIMESTAMP_NTZ as review_answer_timestamp
FROM {{ source('raw', 'olist_order_reviews') }}
WHERE review_id IS NOT NULL
  AND order_id IS NOT NULL
  AND review_score > 0 AND review_score <= 5
