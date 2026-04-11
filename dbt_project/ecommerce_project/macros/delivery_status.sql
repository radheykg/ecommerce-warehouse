{%- macro delivery_status(delivered_date, estimated_date) -%}
    CASE
        WHEN {{ delivered_date }} <= {{ estimated_date }} THEN 'on_time'
        WHEN {{ delivered_date }} > {{ estimated_date }} THEN 'late'
        ELSE 'pending'
    END
{%- endmacro -%}
