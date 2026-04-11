"""
Ecommerce Data Warehouse - Streamlit Dashboard
Connects to Snowflake and visualizes mart-layer analytics.

Run locally:     streamlit run app.py
Run in Snowflake: Deploy as Streamlit in Snowflake (SiS) app
"""

import streamlit as st
import pandas as pd
import plotly.graph_objects as go
from snowflake.snowpark.context import get_active_session

# ============================================================
# Config
# ============================================================
st.set_page_config(
    page_title="Ecommerce Analytics Dashboard",
    page_icon="📊",
    layout="wide",
    initial_sidebar_state="expanded"
)


@st.cache_resource
def get_session():
    """Get the active Snowpark session (provided by Streamlit in Snowflake)."""
    return get_active_session()


@st.cache_data(ttl=600)
def run_query(query: str) -> pd.DataFrame:
    """Execute a query and return a DataFrame. Cached for 10 minutes."""
    session = get_session()
    return session.sql(query).to_pandas()


# ============================================================
# Sidebar Navigation
# ============================================================
st.sidebar.title("📊 Ecommerce Analytics")
page = st.sidebar.radio(
    "Navigate to:",
    [
        "🏠 Executive Summary",
        "👥 Customer Segments",
        "🏪 Seller Scorecard",
        "🚚 Delivery Performance",
        "📦 Category Analysis",
        "🔄 Cohort Retention",
    ]
)

st.sidebar.markdown("---")
st.sidebar.info(
    "**Data Source:** Brazilian Ecommerce (Olist)\n\n"
    "**Stack:** Snowflake + dbt + Streamlit"
)


# ============================================================
# Page 1: Executive Summary
# ============================================================
if page == "🏠 Executive Summary":
    st.title("🏠 Executive Summary")

    # Load monthly KPIs
    df_kpis = run_query("""
        SELECT * FROM ECOMMERCE.MART.MART_MONTHLY_REVENUE_KPIS
        ORDER BY order_month
    """)

    if df_kpis.empty:
        st.warning("No data found in MART_MONTHLY_REVENUE_KPIS. Please run `dbt run` first.")
        st.stop()

    # Ensure date columns are strings for plotly in SiS
    df_kpis['ORDER_MONTH'] = df_kpis['ORDER_MONTH'].astype(str)

    # Top-line metrics
    latest = df_kpis.iloc[-1]
    prev = df_kpis.iloc[-2] if len(df_kpis) > 1 else latest

    col1, col2, col3, col4 = st.columns(4)
    col1.metric(
        "Monthly Revenue (BRL)",
        f"R$ {latest['TOTAL_REVENUE']:,.0f}",
        f"{latest['REVENUE_MOM_GROWTH_PCT']:.1f}%" if pd.notna(latest['REVENUE_MOM_GROWTH_PCT']) else None
    )
    col2.metric(
        "Total Orders",
        f"{latest['TOTAL_ORDERS']:,.0f}",
        f"{latest['ORDERS_MOM_GROWTH_PCT']:.1f}%" if pd.notna(latest['ORDERS_MOM_GROWTH_PCT']) else None
    )
    col3.metric("Avg Order Value", f"R$ {latest['AVG_ORDER_VALUE']:,.2f}")
    col4.metric("New Customers", f"{latest['NEW_CUSTOMERS']:,.0f}")

    st.markdown("---")

    # Revenue trend chart
    col_left, col_right = st.columns(2)

    with col_left:
        st.subheader("Revenue Trend")
        fig = go.Figure()
        fig.add_trace(go.Scatter(
            x=df_kpis['ORDER_MONTH'].tolist(), y=df_kpis['TOTAL_REVENUE'].tolist(),
            name='Monthly Revenue', mode='lines+markers',
            line=dict(color='#1f77b4')
        ))
        fig.add_trace(go.Scatter(
            x=df_kpis['ORDER_MONTH'].tolist(), y=df_kpis['REVENUE_3M_MOVING_AVG'].tolist(),
            name='3M Moving Avg', mode='lines',
            line=dict(color='#ff7f0e', dash='dash')
        ))
        fig.update_layout(height=400, xaxis_title="Month", yaxis_title="Revenue (BRL)")
        st.plotly_chart(fig, use_container_width=True)

    with col_right:
        st.subheader("Orders: New vs Returning Customers")
        fig2 = go.Figure()
        fig2.add_trace(go.Bar(
            x=df_kpis['ORDER_MONTH'].tolist(), y=df_kpis['NEW_CUSTOMERS'].tolist(),
            name='New', marker_color='#2ca02c'
        ))
        fig2.add_trace(go.Bar(
            x=df_kpis['ORDER_MONTH'].tolist(), y=df_kpis['RETURNING_CUSTOMERS'].tolist(),
            name='Returning', marker_color='#9467bd'
        ))
        fig2.update_layout(barmode='stack', height=400, xaxis_title="Month", yaxis_title="Customers")
        st.plotly_chart(fig2, use_container_width=True)

    # Cumulative revenue
    st.subheader("Cumulative Revenue")
    fig3 = go.Figure()
    fig3.add_trace(go.Scatter(
        x=df_kpis['ORDER_MONTH'].tolist(),
        y=df_kpis['CUMULATIVE_REVENUE'].tolist(),
        fill='tozeroy', mode='lines',
        line=dict(color='#1f77b4')
    ))
    fig3.update_layout(height=350, xaxis_title="Month", yaxis_title="Cumulative Revenue (BRL)")
    st.plotly_chart(fig3, use_container_width=True)


# ============================================================
# Page 2: Customer Segments (RFM)
# ============================================================
elif page == "👥 Customer Segments":
    st.title("👥 Customer Segmentation (RFM)")

    df_rfm = run_query("""
        SELECT * FROM ECOMMERCE.MART.MART_RFM_ANALYSIS
    """)

    if df_rfm.empty:
        st.warning("No data in MART_RFM_ANALYSIS.")
        st.stop()

    st.write(f"Loaded {len(df_rfm):,} rows")

    # Segment distribution
    col1, col2 = st.columns(2)

    with col1:
        st.subheader("Segment Distribution")
        segment_counts = df_rfm['RFM_SEGMENT'].value_counts().reset_index()
        segment_counts.columns = ['Segment', 'Count']
        fig = go.Figure(data=go.Pie(
            labels=segment_counts['Segment'].tolist(),
            values=segment_counts['Count'].tolist()
        ))
        fig.update_layout(height=450)
        st.plotly_chart(fig, use_container_width=True)

    with col2:
        st.subheader("Revenue by Segment")
        seg_revenue = df_rfm.groupby('RFM_SEGMENT')['MONETARY'].sum().sort_values(ascending=True).reset_index()
        fig2 = go.Figure(data=go.Bar(
            x=seg_revenue['MONETARY'].tolist(),
            y=seg_revenue['RFM_SEGMENT'].tolist(),
            orientation='h'
        ))
        fig2.update_layout(height=450, xaxis_title="Total Revenue (BRL)")
        st.plotly_chart(fig2, use_container_width=True)

    # RFM scatter
    st.subheader("RFM Scatter: Recency vs Monetary")
    fig3 = go.Figure()
    for segment in df_rfm['RFM_SEGMENT'].unique():
        seg_data = df_rfm[df_rfm['RFM_SEGMENT'] == segment]
        fig3.add_trace(go.Scatter(
            x=seg_data['RECENCY_DAYS'].tolist(),
            y=seg_data['MONETARY'].tolist(),
            name=str(segment), mode='markers'
        ))
    fig3.update_layout(height=500, xaxis_title="Recency (Days)", yaxis_title="Total Spend (BRL)")
    st.plotly_chart(fig3, use_container_width=True)

    # Segment summary table
    st.subheader("Segment Summary")
    summary = df_rfm.groupby('RFM_SEGMENT').agg(
        customers=('RFM_SEGMENT', 'count'),
        avg_recency=('RECENCY_DAYS', 'mean'),
        avg_frequency=('FREQUENCY', 'mean'),
        avg_monetary=('MONETARY', 'mean')
    ).round(1).sort_values('avg_monetary', ascending=False)
    st.dataframe(summary, use_container_width=True)


# ============================================================
# Page 3: Seller Scorecard
# ============================================================
elif page == "🏪 Seller Scorecard":
    st.title("🏪 Seller Scorecard")

    df_sellers = run_query("""
        SELECT * FROM ECOMMERCE.MART.MART_SELLER_SCORECARD
        ORDER BY COMPOSITE_SCORE DESC
    """)

    if df_sellers.empty:
        st.warning("No data in MART_SELLER_SCORECARD.")
        st.stop()

    st.write(f"Loaded {len(df_sellers):,} sellers")

    # Tier distribution
    col1, col2, col3, col4 = st.columns(4)
    tier_counts = df_sellers['SELLER_TIER'].value_counts()
    col1.metric("🥇 Gold", tier_counts.get('gold', 0))
    col2.metric("🥈 Silver", tier_counts.get('silver', 0))
    col3.metric("🥉 Bronze", tier_counts.get('bronze', 0))
    col4.metric("⚠️ At Risk", tier_counts.get('at_risk', 0))

    st.markdown("---")

    # Filter by tier
    selected_tier = st.selectbox("Filter by Tier:", ['All'] + sorted(df_sellers['SELLER_TIER'].unique().tolist()))
    if selected_tier != 'All':
        df_filtered = df_sellers[df_sellers['SELLER_TIER'] == selected_tier]
    else:
        df_filtered = df_sellers

    col_left, col_right = st.columns(2)

    with col_left:
        st.subheader("Score Distribution")
        fig = go.Figure(data=go.Histogram(
            x=df_filtered['COMPOSITE_SCORE'].tolist(),
            nbinsx=30
        ))
        fig.update_layout(height=400, xaxis_title="Composite Score", yaxis_title="Count")
        st.plotly_chart(fig, use_container_width=True)

    with col_right:
        st.subheader("SLA vs Review Score")
        fig2 = go.Figure()
        for tier in df_filtered['SELLER_TIER'].unique():
            tier_data = df_filtered[df_filtered['SELLER_TIER'] == tier]
            fig2.add_trace(go.Scatter(
                x=tier_data['ON_TIME_PCT'].tolist(),
                y=tier_data['AVG_REVIEW_SCORE'].tolist(),
                name=str(tier), mode='markers'
            ))
        fig2.update_layout(height=400, xaxis_title="On-Time %", yaxis_title="Avg Review Score")
        st.plotly_chart(fig2, use_container_width=True)

    # Top/bottom sellers table
    st.subheader(f"Top 20 Sellers ({selected_tier})")
    display_cols = ['SELLER_ID', 'SELLER_STATE', 'SELLER_TIER', 'COMPOSITE_SCORE',
                    'TOTAL_ORDERS', 'TOTAL_REVENUE', 'ON_TIME_PCT', 'AVG_REVIEW_SCORE']
    st.dataframe(df_filtered[display_cols].head(20), use_container_width=True)


# ============================================================
# Page 4: Delivery Performance
# ============================================================
elif page == "🚚 Delivery Performance":
    st.title("🚚 Delivery Performance")

    df_delivery = run_query("""
        SELECT * FROM ECOMMERCE.INTERMEDIATE.INT_ORDER_DELIVERY_FUNNEL
    """)

    if df_delivery.empty:
        st.warning("No data in INT_ORDER_DELIVERY_FUNNEL.")
        st.stop()

    st.write(f"Loaded {len(df_delivery):,} rows")

    # Overall metrics
    col1, col2, col3, col4 = st.columns(4)
    col1.metric("Avg Fulfillment Days", f"{df_delivery['DAYS_TOTAL_FULFILLMENT'].mean():.1f}")
    col2.metric("Avg Hours to Approve", f"{df_delivery['HOURS_TO_APPROVE'].mean():.1f}")
    col3.metric("Avg Hours to Ship", f"{df_delivery['HOURS_TO_SHIP'].mean():.1f}")
    col4.metric("On-Time %",
                f"{(df_delivery['DELIVERY_STATUS'] == 'on_time').mean() * 100:.1f}%")

    st.markdown("---")

    col_left, col_right = st.columns(2)

    with col_left:
        st.subheader("Bottleneck Distribution")
        bottleneck = df_delivery['BOTTLENECK_STAGE'].value_counts().reset_index()
        bottleneck.columns = ['Stage', 'Count']
        fig = go.Figure(data=go.Pie(
            labels=bottleneck['Stage'].tolist(),
            values=bottleneck['Count'].tolist()
        ))
        fig.update_layout(height=400)
        st.plotly_chart(fig, use_container_width=True)

    with col_right:
        st.subheader("Fulfillment Time Distribution")
        fig2 = go.Figure(data=go.Histogram(
            x=df_delivery['DAYS_TOTAL_FULFILLMENT'].tolist(),
            nbinsx=50
        ))
        fig2.update_layout(height=400, xaxis_title="Days to Deliver", yaxis_title="Count")
        st.plotly_chart(fig2, use_container_width=True)

    # Stage breakdown boxplot
    st.subheader("Hours per Stage (Distribution)")
    stage_data = pd.melt(
        df_delivery[['HOURS_TO_APPROVE', 'HOURS_TO_SHIP', 'HOURS_IN_TRANSIT']],
        var_name='Stage', value_name='Hours'
    )
    stage_data['Stage'] = stage_data['Stage'].map({
        'HOURS_TO_APPROVE': 'Payment Approval',
        'HOURS_TO_SHIP': 'Seller Handling',
        'HOURS_IN_TRANSIT': 'Carrier Transit'
    })
    fig3 = go.Figure()
    for stage_name in ['Payment Approval', 'Seller Handling', 'Carrier Transit']:
        stage_vals = stage_data[stage_data['Stage'] == stage_name]['Hours'].tolist()
        fig3.add_trace(go.Box(y=stage_vals, name=stage_name))
    fig3.update_layout(height=400, showlegend=False, yaxis_title="Hours")
    fig3.update_yaxes(range=[0, 500])
    st.plotly_chart(fig3, use_container_width=True)


# ============================================================
# Page 5: Category Analysis
# ============================================================
elif page == "📦 Category Analysis":
    st.title("📦 Category Performance")

    df_cat = run_query("""
        SELECT * FROM ECOMMERCE.MART.MART_CATEGORY_PERFORMANCE
        ORDER BY ORDER_MONTH, REVENUE_RANK
    """)

    if df_cat.empty:
        st.warning("No data in MART_CATEGORY_PERFORMANCE.")
        st.stop()

    st.write(f"Loaded {len(df_cat):,} rows, columns: {list(df_cat.columns)}")

    # Ensure ORDER_MONTH is string for plotly compatibility
    df_cat['ORDER_MONTH'] = df_cat['ORDER_MONTH'].astype(str)

    # Get top N categories by total revenue
    top_n = st.slider("Top N categories:", 5, 20, 10)
    top_categories = (
        df_cat.groupby('CATEGORY')['TOTAL_REVENUE']
        .sum().nlargest(top_n).index.tolist()
    )
    df_top = df_cat[df_cat['CATEGORY'].isin(top_categories)]

    # Debug: show sample data
    st.write(f"Top categories: {top_categories}")
    st.write(f"df_top shape: {df_top.shape}")
    st.write("Sample data:", df_top[['CATEGORY', 'ORDER_MONTH', 'TOTAL_REVENUE']].head(10))

    # Revenue trend by category
    st.subheader(f"Revenue Trend — Top {top_n} Categories")
    fig = go.Figure()
    for cat in top_categories:
        cat_data = df_top[df_top['CATEGORY'] == cat].sort_values('ORDER_MONTH')
        fig.add_trace(go.Scatter(
            x=cat_data['ORDER_MONTH'].tolist(),
            y=cat_data['TOTAL_REVENUE'].tolist(),
            name=str(cat), mode='lines+markers'
        ))
    fig.update_layout(height=500, xaxis_title="Month", yaxis_title="Revenue (BRL)")
    st.plotly_chart(fig, use_container_width=True)

    # Seasonality heatmap
    st.subheader("Revenue by Category & Season")
    season_pivot = df_top.pivot_table(
        index='CATEGORY', columns='SEASON_BRAZIL',
        values='TOTAL_REVENUE', aggfunc='sum'
    ).fillna(0)
    fig2 = go.Figure(data=go.Heatmap(
        z=season_pivot.values,
        x=season_pivot.columns.tolist(),
        y=season_pivot.index.tolist(),
        colorscale='YlOrRd'
    ))
    fig2.update_layout(height=500, xaxis_title="Season", yaxis_title="Category")
    st.plotly_chart(fig2, use_container_width=True)

    # Review quality vs revenue scatter
    st.subheader("Revenue vs Review Quality by Category")
    cat_summary = df_cat.groupby('CATEGORY').agg(
        total_revenue=('TOTAL_REVENUE', 'sum'),
        avg_review=('AVG_REVIEW_SCORE', 'mean'),
        total_orders=('TOTAL_ORDERS', 'sum')
    ).reset_index()
    fig3 = go.Figure(data=go.Scatter(
        x=cat_summary['avg_review'].tolist(),
        y=cat_summary['total_revenue'].tolist(),
        text=cat_summary['CATEGORY'].tolist(),
        mode='markers+text',
        textposition='top center',
        textfont=dict(size=8)
    ))
    fig3.update_layout(height=500, xaxis_title="Avg Review Score", yaxis_title="Total Revenue")
    st.plotly_chart(fig3, use_container_width=True)


# ============================================================
# Page 6: Cohort Retention
# ============================================================
elif page == "🔄 Cohort Retention":
    st.title("🔄 Cohort Retention Analysis")

    df_cohort = run_query("""
        SELECT * FROM ECOMMERCE.MART.MART_COHORT_RETENTION
        WHERE MONTHS_SINCE_FIRST_ORDER <= 12
        ORDER BY COHORT_MONTH, MONTHS_SINCE_FIRST_ORDER
    """)

    if df_cohort.empty:
        st.warning("No data in MART_COHORT_RETENTION.")
        st.stop()

    st.write(f"Loaded {len(df_cohort):,} rows")

    # Ensure date columns are strings for plotly in SiS
    df_cohort['COHORT_MONTH'] = df_cohort['COHORT_MONTH'].astype(str)

    # Pivot to retention matrix
    retention_matrix = df_cohort.pivot_table(
        index='COHORT_MONTH', columns='MONTHS_SINCE_FIRST_ORDER',
        values='RETENTION_RATE_PCT'
    ).fillna(0)

    st.subheader("Retention Heatmap (% of cohort returning)")
    fig = go.Figure(data=go.Heatmap(
        z=retention_matrix.values,
        x=[str(c) for c in retention_matrix.columns.tolist()],
        y=[str(r) for r in retention_matrix.index.tolist()],
        colorscale='RdYlGn',
        zmin=0, zmax=100
    ))
    fig.update_layout(height=600, xaxis_title="Months Since First Order", yaxis_title="Cohort Month")
    st.plotly_chart(fig, use_container_width=True)

    # Cohort sizes
    st.subheader("Cohort Sizes Over Time")
    cohort_sizes = df_cohort[df_cohort['MONTHS_SINCE_FIRST_ORDER'] == 0][
        ['COHORT_MONTH', 'COHORT_SIZE']
    ].sort_values('COHORT_MONTH')
    fig2 = go.Figure(data=go.Bar(
        x=cohort_sizes['COHORT_MONTH'].tolist(),
        y=cohort_sizes['COHORT_SIZE'].tolist(),
        marker_color='steelblue'
    ))
    fig2.update_layout(height=350, xaxis_title="Cohort Month", yaxis_title="New Customers")
    st.plotly_chart(fig2, use_container_width=True)

    # Average retention curve
    st.subheader("Average Retention Curve (All Cohorts)")
    avg_retention = df_cohort.groupby('MONTHS_SINCE_FIRST_ORDER')['RETENTION_RATE_PCT'].mean().reset_index()
    fig3 = go.Figure(data=go.Scatter(
        x=avg_retention['MONTHS_SINCE_FIRST_ORDER'].tolist(),
        y=avg_retention['RETENTION_RATE_PCT'].tolist(),
        mode='lines+markers'
    ))
    fig3.update_layout(height=350, xaxis_title="Months Since First Order", yaxis_title="Avg Retention %")
    st.plotly_chart(fig3, use_container_width=True)
