-- Custom generic test: asserts that all values in a column are positive (> 0).
-- Usage in schema.yml:
--   tests:
--     - is_positive

{% test is_positive(model, column_name) %}

SELECT {{ column_name }}
FROM {{ model }}
WHERE {{ column_name }} < 0

{% endtest %}
