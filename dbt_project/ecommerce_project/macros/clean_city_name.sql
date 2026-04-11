{%- macro clean_city_name(column_name) -%}
    TRIM(LOWER({{ column_name }}))
{%- endmacro -%}
