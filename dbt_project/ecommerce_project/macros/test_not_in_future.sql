-- Custom generic test: asserts that a date column has no future dates.
-- Usage in schema.yml:
--   tests:
--     - not_in_future

{% test not_in_future(model, column_name) %}

SELECT {{ column_name }}
FROM {{ model }}
WHERE {{ column_name }} > CURRENT_TIMESTAMP()

{% endtest %}
