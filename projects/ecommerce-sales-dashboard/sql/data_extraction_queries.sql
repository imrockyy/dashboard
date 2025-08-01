-- =====================================================
-- E-commerce Sales Dashboard - Data Extraction Queries
-- =====================================================
-- Author: Alex Rodriguez
-- Date: June 2023
-- Project: TechMart Sales Performance Dashboard
-- Database: SQL Server
-- =====================================================

-- =====================================================
-- 1. SALES PERFORMANCE METRICS
-- =====================================================

-- Monthly Sales Summary with Growth Rates
WITH monthly_sales AS (
    SELECT 
        YEAR(order_date) as year,
        MONTH(order_date) as month,
        DATE_TRUNC('month', order_date) as month_year,
        COUNT(DISTINCT order_id) as total_orders,
        COUNT(DISTINCT customer_id) as unique_customers,
        SUM(order_total) as total_revenue,
        AVG(order_total) as avg_order_value,
        SUM(quantity) as total_units_sold
    FROM sales_fact sf
    WHERE order_date >= DATEADD(year, -2, GETDATE())
    GROUP BY YEAR(order_date), MONTH(order_date), DATE_TRUNC('month', order_date)
),
monthly_growth AS (
    SELECT *,
        LAG(total_revenue, 1) OVER (ORDER BY month_year) as prev_month_revenue,
        LAG(total_orders, 1) OVER (ORDER BY month_year) as prev_month_orders,
        CASE 
            WHEN LAG(total_revenue, 1) OVER (ORDER BY month_year) IS NOT NULL 
            THEN ((total_revenue - LAG(total_revenue, 1) OVER (ORDER BY month_year)) / 
                  LAG(total_revenue, 1) OVER (ORDER BY month_year)) * 100
            ELSE NULL 
        END as revenue_growth_rate,
        CASE 
            WHEN LAG(total_orders, 1) OVER (ORDER BY month_year) IS NOT NULL 
            THEN ((total_orders - LAG(total_orders, 1) OVER (ORDER BY month_year)) / 
                  LAG(total_orders, 1) OVER (ORDER BY month_year)) * 100
            ELSE NULL 
        END as order_growth_rate
    FROM monthly_sales
)
SELECT 
    year,
    month,
    month_year,
    total_orders,
    unique_customers,
    FORMAT(total_revenue, 'C') as total_revenue_formatted,
    total_revenue,
    FORMAT(avg_order_value, 'C') as avg_order_value_formatted,
    avg_order_value,
    total_units_sold,
    ROUND(revenue_growth_rate, 2) as revenue_growth_pct,
    ROUND(order_growth_rate, 2) as order_growth_pct
FROM monthly_growth
ORDER BY month_year DESC;

-- =====================================================
-- 2. CUSTOMER SEGMENTATION ANALYSIS (RFM)
-- =====================================================

-- RFM Analysis for Customer Segmentation
WITH customer_metrics AS (
    SELECT 
        customer_id,
        MAX(order_date) as last_order_date,
        DATEDIFF(day, MAX(order_date), GETDATE()) as recency_days,
        COUNT(DISTINCT order_id) as frequency,
        SUM(order_total) as monetary_value,
        AVG(order_total) as avg_order_value,
        MIN(order_date) as first_order_date,
        DATEDIFF(day, MIN(order_date), MAX(order_date)) as customer_lifespan_days
    FROM sales_fact
    WHERE order_date >= DATEADD(year, -1, GETDATE())
    GROUP BY customer_id
),
rfm_scores AS (
    SELECT *,
        NTILE(5) OVER (ORDER BY recency_days ASC) as recency_score,
        NTILE(5) OVER (ORDER BY frequency DESC) as frequency_score,
        NTILE(5) OVER (ORDER BY monetary_value DESC) as monetary_score
    FROM customer_metrics
),
rfm_segments AS (
    SELECT *,
        CAST(recency_score AS VARCHAR) + CAST(frequency_score AS VARCHAR) + 
        CAST(monetary_score AS VARCHAR) as rfm_score,
        CASE 
            WHEN recency_score >= 4 AND frequency_score >= 4 AND monetary_score >= 4 
                THEN 'Champions'
            WHEN recency_score >= 3 AND frequency_score >= 3 AND monetary_score >= 3 
                THEN 'Loyal Customers'
            WHEN recency_score >= 4 AND frequency_score <= 2 
                THEN 'New Customers'
            WHEN recency_score >= 3 AND frequency_score <= 2 AND monetary_score >= 3 
                THEN 'Potential Loyalists'
            WHEN recency_score <= 2 AND frequency_score >= 3 AND monetary_score >= 3 
                THEN 'At Risk'
            WHEN recency_score <= 2 AND frequency_score >= 2 AND monetary_score <= 2 
                THEN 'Cannot Lose Them'
            WHEN recency_score <= 2 AND frequency_score <= 2 AND monetary_score >= 3 
                THEN 'Hibernating'
            ELSE 'Lost Customers'
        END as customer_segment
    FROM rfm_scores
)
SELECT 
    customer_segment,
    COUNT(*) as customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) as segment_percentage,
    AVG(recency_days) as avg_recency_days,
    AVG(frequency) as avg_frequency,
    FORMAT(AVG(monetary_value), 'C') as avg_monetary_value,
    FORMAT(SUM(monetary_value), 'C') as total_segment_value,
    ROUND(SUM(monetary_value) * 100.0 / SUM(SUM(monetary_value)) OVER(), 2) as revenue_contribution_pct
FROM rfm_segments
GROUP BY customer_segment
ORDER BY revenue_contribution_pct DESC;

-- =====================================================
-- 3. PRODUCT PERFORMANCE ANALYSIS
-- =====================================================

-- Top Performing Products with Trend Analysis
WITH product_performance AS (
    SELECT 
        p.product_id,
        p.product_name,
        p.category,
        p.subcategory,
        COUNT(DISTINCT sf.order_id) as total_orders,
        SUM(sf.quantity) as total_units_sold,
        SUM(sf.line_total) as total_revenue,
        AVG(sf.unit_price) as avg_selling_price,
        AVG(p.cost_price) as avg_cost_price,
        SUM(sf.line_total - (sf.quantity * p.cost_price)) as total_profit,
        CASE 
            WHEN SUM(sf.line_total) > 0 
            THEN (SUM(sf.line_total - (sf.quantity * p.cost_price)) / SUM(sf.line_total)) * 100
            ELSE 0 
        END as profit_margin_pct
    FROM sales_fact sf
    JOIN product_dim p ON sf.product_id = p.product_id
    WHERE sf.order_date >= DATEADD(month, -6, GETDATE())
    GROUP BY p.product_id, p.product_name, p.category, p.subcategory
),
product_rankings AS (
    SELECT *,
        ROW_NUMBER() OVER (ORDER BY total_revenue DESC) as revenue_rank,
        ROW_NUMBER() OVER (ORDER BY total_units_sold DESC) as units_rank,
        ROW_NUMBER() OVER (ORDER BY profit_margin_pct DESC) as margin_rank,
        ROW_NUMBER() OVER (ORDER BY total_profit DESC) as profit_rank
    FROM product_performance
)
SELECT 
    product_name,
    category,
    subcategory,
    total_orders,
    total_units_sold,
    FORMAT(total_revenue, 'C') as total_revenue_formatted,
    FORMAT(avg_selling_price, 'C') as avg_selling_price_formatted,
    FORMAT(total_profit, 'C') as total_profit_formatted,
    ROUND(profit_margin_pct, 2) as profit_margin_pct,
    revenue_rank,
    units_rank,
    margin_rank,
    profit_rank
FROM product_rankings
WHERE revenue_rank <= 50  -- Top 50 products by revenue
ORDER BY revenue_rank;

-- =====================================================
-- 4. SEASONAL AND TREND ANALYSIS
-- =====================================================

-- Seasonal Sales Patterns by Category
SELECT 
    p.category,
    DATEPART(quarter, sf.order_date) as quarter,
    DATENAME(month, sf.order_date) as month_name,
    MONTH(sf.order_date) as month_num,
    COUNT(DISTINCT sf.order_id) as total_orders,
    SUM(sf.quantity) as total_units,
    SUM(sf.line_total) as total_revenue,
    AVG(sf.line_total) as avg_order_line_value,
    -- Calculate percentage of annual sales for seasonality index
    ROUND(SUM(sf.line_total) * 100.0 / 
          SUM(SUM(sf.line_total)) OVER (PARTITION BY p.category), 2) as monthly_revenue_pct
FROM sales_fact sf
JOIN product_dim p ON sf.product_id = p.product_id
WHERE sf.order_date >= DATEADD(year, -1, GETDATE())
GROUP BY p.category, DATEPART(quarter, sf.order_date), 
         DATENAME(month, sf.order_date), MONTH(sf.order_date)
ORDER BY p.category, month_num;

-- =====================================================
-- 5. GEOGRAPHIC PERFORMANCE ANALYSIS
-- =====================================================

-- Sales Performance by Region and State
WITH geographic_performance AS (
    SELECT 
        c.state,
        c.region,
        c.city,
        COUNT(DISTINCT sf.customer_id) as unique_customers,
        COUNT(DISTINCT sf.order_id) as total_orders,
        SUM(sf.order_total) as total_revenue,
        AVG(sf.order_total) as avg_order_value,
        SUM(sf.quantity) as total_units_sold,
        -- Customer metrics
        COUNT(DISTINCT sf.customer_id) as customer_count,
        SUM(sf.order_total) / COUNT(DISTINCT sf.customer_id) as revenue_per_customer
    FROM sales_fact sf
    JOIN customer_dim c ON sf.customer_id = c.customer_id
    WHERE sf.order_date >= DATEADD(month, -12, GETDATE())
    GROUP BY c.state, c.region, c.city
),
regional_rankings AS (
    SELECT *,
        ROW_NUMBER() OVER (ORDER BY total_revenue DESC) as revenue_rank,
        ROW_NUMBER() OVER (ORDER BY customer_count DESC) as customer_rank,
        ROW_NUMBER() OVER (ORDER BY avg_order_value DESC) as aov_rank,
        -- Calculate percentage of total revenue
        ROUND(total_revenue * 100.0 / SUM(total_revenue) OVER(), 2) as revenue_contribution_pct
    FROM geographic_performance
)
SELECT 
    region,
    state,
    city,
    unique_customers,
    total_orders,
    FORMAT(total_revenue, 'C') as total_revenue_formatted,
    FORMAT(avg_order_value, 'C') as avg_order_value_formatted,
    FORMAT(revenue_per_customer, 'C') as revenue_per_customer_formatted,
    revenue_contribution_pct,
    revenue_rank,
    customer_rank,
    aov_rank
FROM regional_rankings
ORDER BY revenue_rank;

-- =====================================================
-- 6. COHORT ANALYSIS FOR CUSTOMER RETENTION
-- =====================================================

-- Monthly Cohort Analysis
WITH customer_cohorts AS (
    SELECT 
        customer_id,
        DATE_TRUNC('month', MIN(order_date)) as cohort_month,
        MIN(order_date) as first_order_date
    FROM sales_fact
    GROUP BY customer_id
),
customer_activities AS (
    SELECT 
        sf.customer_id,
        cc.cohort_month,
        DATE_TRUNC('month', sf.order_date) as order_month,
        DATEDIFF(month, cc.cohort_month, DATE_TRUNC('month', sf.order_date)) as period_number
    FROM sales_fact sf
    JOIN customer_cohorts cc ON sf.customer_id = cc.customer_id
),
cohort_table AS (
    SELECT 
        cohort_month,
        period_number,
        COUNT(DISTINCT customer_id) as customers_count
    FROM customer_activities
    GROUP BY cohort_month, period_number
),
cohort_sizes AS (
    SELECT 
        cohort_month,
        COUNT(DISTINCT customer_id) as cohort_size
    FROM customer_cohorts
    GROUP BY cohort_month
)
SELECT 
    ct.cohort_month,
    cs.cohort_size,
    ct.period_number,
    ct.customers_count,
    ROUND(ct.customers_count * 100.0 / cs.cohort_size, 2) as retention_rate
FROM cohort_table ct
JOIN cohort_sizes cs ON ct.cohort_month = cs.cohort_month
WHERE ct.cohort_month >= DATEADD(month, -12, GETDATE())
ORDER BY ct.cohort_month, ct.period_number;

-- =====================================================
-- 7. INVENTORY AND STOCK ANALYSIS
-- =====================================================

-- Inventory Turnover and Stock Performance
WITH inventory_metrics AS (
    SELECT 
        p.product_id,
        p.product_name,
        p.category,
        p.current_stock_level,
        p.reorder_point,
        p.cost_price,
        -- Sales metrics for last 90 days
        COALESCE(SUM(sf.quantity), 0) as units_sold_90d,
        COALESCE(SUM(sf.line_total), 0) as revenue_90d,
        -- Calculate days of inventory
        CASE 
            WHEN SUM(sf.quantity) > 0 
            THEN (p.current_stock_level * 90.0) / SUM(sf.quantity)
            ELSE NULL 
        END as days_of_inventory,
        -- Stock status
        CASE 
            WHEN p.current_stock_level <= p.reorder_point THEN 'Reorder Required'
            WHEN p.current_stock_level <= (p.reorder_point * 1.5) THEN 'Low Stock'
            WHEN p.current_stock_level >= (p.reorder_point * 5) THEN 'Overstock'
            ELSE 'Normal'
        END as stock_status
    FROM product_dim p
    LEFT JOIN sales_fact sf ON p.product_id = sf.product_id 
        AND sf.order_date >= DATEADD(day, -90, GETDATE())
    GROUP BY p.product_id, p.product_name, p.category, 
             p.current_stock_level, p.reorder_point, p.cost_price
)
SELECT 
    product_name,
    category,
    current_stock_level,
    reorder_point,
    units_sold_90d,
    FORMAT(revenue_90d, 'C') as revenue_90d_formatted,
    ROUND(days_of_inventory, 1) as days_of_inventory,
    stock_status,
    FORMAT(current_stock_level * cost_price, 'C') as inventory_value
FROM inventory_metrics
WHERE stock_status IN ('Reorder Required', 'Low Stock', 'Overstock')
ORDER BY 
    CASE stock_status 
        WHEN 'Reorder Required' THEN 1
        WHEN 'Low Stock' THEN 2
        WHEN 'Overstock' THEN 3
        ELSE 4
    END,
    days_of_inventory;

-- =====================================================
-- 8. DASHBOARD KPI SUMMARY VIEW
-- =====================================================

-- Executive Dashboard KPIs
WITH kpi_metrics AS (
    SELECT 
        -- Current period (last 30 days)
        COUNT(DISTINCT CASE WHEN order_date >= DATEADD(day, -30, GETDATE()) THEN order_id END) as orders_30d,
        SUM(CASE WHEN order_date >= DATEADD(day, -30, GETDATE()) THEN order_total ELSE 0 END) as revenue_30d,
        COUNT(DISTINCT CASE WHEN order_date >= DATEADD(day, -30, GETDATE()) THEN customer_id END) as customers_30d,
        AVG(CASE WHEN order_date >= DATEADD(day, -30, GETDATE()) THEN order_total END) as aov_30d,
        
        -- Previous period (31-60 days ago)
        COUNT(DISTINCT CASE WHEN order_date BETWEEN DATEADD(day, -60, GETDATE()) AND DATEADD(day, -31, GETDATE()) THEN order_id END) as orders_prev_30d,
        SUM(CASE WHEN order_date BETWEEN DATEADD(day, -60, GETDATE()) AND DATEADD(day, -31, GETDATE()) THEN order_total ELSE 0 END) as revenue_prev_30d,
        COUNT(DISTINCT CASE WHEN order_date BETWEEN DATEADD(day, -60, GETDATE()) AND DATEADD(day, -31, GETDATE()) THEN customer_id END) as customers_prev_30d,
        AVG(CASE WHEN order_date BETWEEN DATEADD(day, -60, GETDATE()) AND DATEADD(day, -31, GETDATE()) THEN order_total END) as aov_prev_30d
    FROM sales_fact
    WHERE order_date >= DATEADD(day, -60, GETDATE())
)
SELECT 
    -- Current metrics
    orders_30d,
    FORMAT(revenue_30d, 'C') as revenue_30d_formatted,
    customers_30d,
    FORMAT(aov_30d, 'C') as aov_30d_formatted,
    
    -- Growth calculations
    CASE 
        WHEN orders_prev_30d > 0 
        THEN ROUND(((orders_30d - orders_prev_30d) * 100.0 / orders_prev_30d), 2)
        ELSE NULL 
    END as orders_growth_pct,
    
    CASE 
        WHEN revenue_prev_30d > 0 
        THEN ROUND(((revenue_30d - revenue_prev_30d) * 100.0 / revenue_prev_30d), 2)
        ELSE NULL 
    END as revenue_growth_pct,
    
    CASE 
        WHEN customers_prev_30d > 0 
        THEN ROUND(((customers_30d - customers_prev_30d) * 100.0 / customers_prev_30d), 2)
        ELSE NULL 
    END as customers_growth_pct,
    
    CASE 
        WHEN aov_prev_30d > 0 
        THEN ROUND(((aov_30d - aov_prev_30d) * 100.0 / aov_prev_30d), 2)
        ELSE NULL 
    END as aov_growth_pct
FROM kpi_metrics;

-- =====================================================
-- 9. DATA QUALITY AND COMPLETENESS CHECK
-- =====================================================

-- Data Quality Assessment
SELECT 
    'Sales Fact Table' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT order_id) as unique_orders,
    COUNT(DISTINCT customer_id) as unique_customers,
    COUNT(DISTINCT product_id) as unique_products,
    SUM(CASE WHEN order_total IS NULL THEN 1 ELSE 0 END) as null_order_totals,
    SUM(CASE WHEN order_date IS NULL THEN 1 ELSE 0 END) as null_order_dates,
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) as null_customer_ids,
    MIN(order_date) as earliest_date,
    MAX(order_date) as latest_date,
    ROUND(AVG(order_total), 2) as avg_order_total
FROM sales_fact

UNION ALL

SELECT 
    'Customer Dimension' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT customer_id) as unique_customers,
    NULL as unique_orders,
    NULL as unique_products,
    SUM(CASE WHEN email IS NULL THEN 1 ELSE 0 END) as null_emails,
    SUM(CASE WHEN state IS NULL THEN 1 ELSE 0 END) as null_states,
    SUM(CASE WHEN registration_date IS NULL THEN 1 ELSE 0 END) as null_reg_dates,
    MIN(registration_date) as earliest_date,
    MAX(registration_date) as latest_date,
    NULL as avg_order_total
FROM customer_dim

UNION ALL

SELECT 
    'Product Dimension' as table_name,
    COUNT(*) as total_records,
    NULL as unique_customers,
    NULL as unique_orders,
    COUNT(DISTINCT product_id) as unique_products,
    SUM(CASE WHEN product_name IS NULL THEN 1 ELSE 0 END) as null_product_names,
    SUM(CASE WHEN category IS NULL THEN 1 ELSE 0 END) as null_categories,
    SUM(CASE WHEN cost_price IS NULL THEN 1 ELSE 0 END) as null_cost_prices,
    NULL as earliest_date,
    NULL as latest_date,
    ROUND(AVG(cost_price), 2) as avg_cost_price
FROM product_dim;

-- =====================================================
-- END OF QUERIES
-- =====================================================

/*
NOTES FOR DASHBOARD IMPLEMENTATION:
1. These queries are optimized for SQL Server
2. Indexes recommended on: order_date, customer_id, product_id
3. Consider partitioning sales_fact table by order_date for large datasets
4. Implement incremental refresh for real-time dashboard updates
5. Create stored procedures for frequently used queries
6. Add appropriate error handling and logging
*/