{{ config(materialized='table') }}

WITH date_spine AS (
    {{ dbt_utils.date_spine(
        datepart="day",
        start_date="cast('" ~ var('date_spine_start') ~ "' as date)",
        end_date="cast('" ~ var('date_spine_end') ~ "' as date)"
    ) }}
)

SELECT
    date_day AS date_key,
    date_day,
    EXTRACT(year FROM date_day) AS year,
    EXTRACT(month FROM date_day) AS month,
    EXTRACT(day FROM date_day) AS day_of_month,
    EXTRACT(dayofweek FROM date_day) AS day_of_week,
    EXTRACT(quarter FROM date_day) AS quarter,
    EXTRACT(week FROM date_day) AS week_of_year,
    TO_CHAR(date_day, 'MMMM') AS month_name,
    TO_CHAR(date_day, 'Mon') AS month_short,
    TO_CHAR(date_day, 'DY') AS day_name_short,
    TO_CHAR(date_day, 'Day') AS day_name,
    CASE
        WHEN EXTRACT(dayofweek FROM date_day) IN (0, 6) THEN TRUE
        ELSE FALSE
    END AS is_weekend,
    CASE
        WHEN EXTRACT(month FROM date_day) IN (12, 1, 2) THEN 'Summer'   -- Southern hemisphere (Brazil)
        WHEN EXTRACT(month FROM date_day) IN (3, 4, 5) THEN 'Autumn'
        WHEN EXTRACT(month FROM date_day) IN (6, 7, 8) THEN 'Winter'
        ELSE 'Spring'
    END AS season_brazil,
    date_day = LAST_DAY(date_day) AS is_month_end,
    date_day = DATE_TRUNC('month', date_day) AS is_month_start,

    -- Holiday enrichment from seed
    h.holiday_name,
    h.holiday_type,
    CASE WHEN h.holiday_date IS NOT NULL THEN TRUE ELSE FALSE END AS is_holiday

FROM date_spine
LEFT JOIN {{ ref('brazilian_holidays') }} h ON date_spine.date_day = h.holiday_date::DATE
