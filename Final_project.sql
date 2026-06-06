

WITH monthly_revenue AS(

SELECT
    date_trunc ('month', payment_date)::DATE AS payment_month,
    user_id,
    game_name,
    SUM(revenue_amount_usd) AS total_revenue
FROM project.games_payments gp
GROUP BY 1,2,3
),

join_tables AS (

SELECT 
    mr.payment_month,
    mr.user_id,
    mr.game_name,
    mr.total_revenue,
    
    gpu.LANGUAGE,
    gpu.has_older_device_model,
    gpu.age
    
FROM monthly_revenue mr

LEFT JOIN project.games_paid_users gpu
    ON mr.user_id=gpu.user_id
    AND mr.game_name=gpu.game_name
),

months_calculation AS (

SELECT
    *,
    
    (payment_month - INTERVAL '1 month')::DATE AS previous_calendar_month,
    
    (payment_month + INTERVAL '1 month')::DATE AS next_calendar_month,
    
    LAG (total_revenue) 
        OVER (
            PARTITION BY user_id 
            ORDER BY payment_month
        ) AS previous_paid_month_revenue,
        
    LAG (payment_month) 
        OVER (
            PARTITION BY user_id 
            ORDER BY payment_month
        ) AS previous_paid_month,
        
    LEAD (payment_month) 
        OVER (
            PARTITION BY user_id 
            ORDER BY payment_month
        ) AS next_paid_month,
        
    LEAD (total_revenue) 
        OVER (
            PARTITION BY user_id 
            ORDER BY payment_month
        ) AS next_paid_month_revenue,
        
    MIN (payment_month) 
        OVER (
            PARTITION BY user_id
        ) AS first_payment_month,
        
    MAX (payment_month) 
        OVER (
            PARTITION BY user_id
        ) AS last_payment_month
        
FROM join_tables
),

user_metrics AS (
    
SELECT 
    *,     
    CASE
        WHEN previous_paid_month IS NULL
        THEN 1
        ELSE 0
    END AS new_paid_user,
    
    CASE
        WHEN previous_paid_month IS NULL
        THEN total_revenue
        ELSE 0
    END AS new_mrr,
     
    CASE
        WHEN next_paid_month IS NULL
        OR
        next_paid_month != next_calendar_month
        THEN 1
        ELSE 0        
    END AS churned_user,
   
    CASE 
        WHEN next_paid_month IS NULL
        OR
        next_paid_month != next_calendar_month
        THEN total_revenue
        ELSE 0
    END AS churned_revenue,
    
    CASE 
        WHEN previous_paid_month = previous_calendar_month
        AND
        total_revenue > previous_paid_month_revenue
        THEN total_revenue - previous_paid_month_revenue
        ELSE 0
    END AS expansion_revenue,
    
    CASE
        WHEN previous_paid_month = previous_calendar_month
        AND
        total_revenue < previous_paid_month_revenue
        THEN previous_paid_month_revenue - total_revenue
        ELSE 0
    END AS contraction_revenue
    
FROM months_calculation
)   
    

SELECT
    payment_month,
    user_id,
    total_revenue,
    language,
    age,
    new_paid_user,
    new_mrr,
    churned_user,
    churned_revenue,
    expansion_revenue,
    contraction_revenue

FROM user_metrics



