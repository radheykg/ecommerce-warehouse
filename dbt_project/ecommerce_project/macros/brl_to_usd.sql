{%- macro brl_to_usd(column_name) -%}
    ROUND({{ column_name }} * {{ var('brl_to_usd_rate', 0.20) }}, 2)
{%- endmacro -%}
