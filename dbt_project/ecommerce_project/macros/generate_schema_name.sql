-- Override dbt's default schema name generation.
-- Always use the custom schema directly if provided (e.g., 'staging', 'mart').
-- Otherwise fall back to the default schema from profiles.yml.

{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
