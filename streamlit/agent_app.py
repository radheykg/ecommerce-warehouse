"""
Ecommerce AI Agent — Chat with your data using Cortex Complete
Deploy as Streamlit in Snowflake app.
"""

import streamlit as st
from snowflake.snowpark.context import get_active_session
import pandas as pd

st.set_page_config(page_title="Ecommerce AI Agent", page_icon="🤖", layout="wide")
st.title("🤖 Ecommerce AI Agent")
st.caption("Ask questions about revenue, customers, sellers, and categories in plain English.")

session = get_active_session()

# Schema context for the LLM
SCHEMA_CONTEXT = """
You are a SQL expert. Generate a single Snowflake SQL query to answer the user's question.
Only return the SQL query, nothing else. No markdown, no explanation.

Available tables and columns:

ECOMMERCE.MART.MART_MONTHLY_REVENUE_KPIS:
  ORDER_MONTH (DATE), TOTAL_REVENUE (NUMBER), TOTAL_ORDERS (NUMBER), 
  AVG_ORDER_VALUE (NUMBER), NEW_CUSTOMERS (NUMBER), RETURNING_CUSTOMERS (NUMBER),
  REVENUE_MOM_GROWTH_PCT (NUMBER), CUMULATIVE_REVENUE (NUMBER), REVENUE_3M_MOVING_AVG (NUMBER)

ECOMMERCE.MART.MART_CATEGORY_PERFORMANCE:
  CATEGORY (TEXT), ORDER_MONTH (DATE), SEASON_BRAZIL (TEXT), TOTAL_ORDERS (NUMBER),
  TOTAL_REVENUE (NUMBER), AVG_REVIEW_SCORE (NUMBER), REVENUE_RANK (NUMBER)

ECOMMERCE.MART.MART_SELLER_SCORECARD:
  SELLER_ID (TEXT), SELLER_STATE (TEXT), SELLER_TIER (TEXT), COMPOSITE_SCORE (NUMBER),
  TOTAL_ORDERS (NUMBER), TOTAL_REVENUE (NUMBER), ON_TIME_PCT (NUMBER), AVG_REVIEW_SCORE (NUMBER)

ECOMMERCE.MART.MART_RFM_ANALYSIS:
  CUSTOMER_UNIQUE_ID (TEXT), RFM_SEGMENT (TEXT), RECENCY_DAYS (NUMBER), 
  FREQUENCY (NUMBER), MONETARY (NUMBER), RFM_COMBINED (TEXT)

ECOMMERCE.MART.FACT_ORDERS:
  ORDER_ID (TEXT), ORDER_ITEM_ID (TEXT), CUSTOMER_ID (TEXT), PRODUCT_ID (TEXT),
  SELLER_ID (TEXT), ORDER_STATUS (TEXT), ORDER_PURCHASE_TIMESTAMP (TIMESTAMP),
  PRICE (NUMBER), FREIGHT_VALUE (NUMBER), LINE_TOTAL (NUMBER), DELIVERY_DAYS (NUMBER)

ECOMMERCE.MART.MART_COHORT_RETENTION:
  COHORT_MONTH (DATE), MONTHS_SINCE_FIRST_ORDER (NUMBER), COHORT_SIZE (NUMBER),
  RETENTION_RATE_PCT (NUMBER)
"""

# Sidebar with example questions
st.sidebar.title("💡 Example Questions")
examples = [
    "What was the total revenue by month?",
    "Which category has the highest revenue?",
    "How many gold-tier sellers are there?",
    "Show me month-over-month revenue growth",
    "What is the average order value by category?",
    "Which sellers have the lowest on-time delivery rate?",
    "How many customers are in each RFM segment?",
    "Compare revenue across Brazilian seasons",
    "Top 10 sellers by composite score",
    "What is the average delivery days by month?",
]

selected_example = st.sidebar.selectbox("Try an example:", [""] + examples)
st.sidebar.markdown("---")
st.sidebar.info("Powered by **Snowflake Cortex Complete**")

# Input area
prompt = st.text_input("Ask a question about your ecommerce data:", value=selected_example)

if st.button("Ask Agent") and prompt:
    with st.spinner("Generating SQL..."):
        try:
            # Ask LLM to generate SQL
            full_prompt = SCHEMA_CONTEXT + "\n\nUser question: " + prompt
            sql_response = session.sql(f"""
                SELECT SNOWFLAKE.CORTEX.COMPLETE(
                    'mistral-large',
                    '{full_prompt.replace("'", "''")}'
                ) AS response
            """).collect()[0]["RESPONSE"]

            # Clean the SQL response
            generated_sql = sql_response.strip()
            generated_sql = generated_sql.replace("```sql", "").replace("```", "").strip()

            st.markdown("**Generated SQL:**")
            st.code(generated_sql, language="sql")

            # Execute the generated SQL
            with st.spinner("Running query..."):
                data = session.sql(generated_sql).to_pandas()

            st.markdown("**Results:**")
            st.dataframe(data, use_container_width=True)

            # Show a chart if numeric data exists
            if len(data.columns) >= 2 and len(data) > 1:
                numeric_cols = data.select_dtypes(include='number').columns.tolist()
                if numeric_cols:
                    st.bar_chart(data.set_index(data.columns[0])[numeric_cols[0]])

        except Exception as e:
            st.error(f"Error: {str(e)}")
            st.info("Try rephrasing your question or pick an example from the sidebar.")
