CREATE TABLE transactions (
    invoice_no    VARCHAR2(20),
    stock_code    VARCHAR2(20),
    description   VARCHAR2(255),
    quantity      NUMBER(10),
    invoice_date  DATE,
    unit_price    NUMBER(10,2),
    customer_id   NUMBER(10),
    country       VARCHAR2(60),
    total_amount  NUMBER(12,2)
);

CREATE OR REPLACE VIEW vw_rfm_base AS
SELECT
    customer_id,
    TRUNC((SELECT MAX(invoice_date) FROM transactions) + 1 - MAX(invoice_date)) AS recency,
    COUNT(DISTINCT invoice_no) AS frequency,
    ROUND(SUM(total_amount), 2) AS monetary
FROM transactions
GROUP BY customer_id;

CREATE OR REPLACE VIEW vw_rfm_scores AS
SELECT
    customer_id,
    recency,
    frequency,
    monetary,
    NTILE(5) OVER (ORDER BY recency DESC, customer_id DESC) AS r_score,
    CASE
        WHEN frequency = 1 THEN 1
        WHEN frequency = 2 THEN 2
        WHEN frequency <= 4 THEN 3
        WHEN frequency <= 9 THEN 4
        ELSE 5
    END AS f_score,
    NTILE(5) OVER (ORDER BY monetary, customer_id) AS m_score
FROM vw_rfm_base;

CREATE OR REPLACE VIEW vw_rfm_segments AS
SELECT
    customer_id,
    recency,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
        WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal'
        WHEN r_score <= 2 AND f_score >= 3 THEN 'At Risk'
        WHEN r_score >= 4 AND f_score <= 2 THEN 'Potential Loyalist'
        WHEN r_score <= 2 AND f_score <= 2 THEN 'Lost'
        ELSE 'Needs Attention'
    END AS segment
FROM vw_rfm_scores;

SELECT
    segment,
    COUNT(*) AS customers,
    ROUND(SUM(monetary), 2) AS revenue,
    ROUND(AVG(recency), 2) AS avg_recency,
    ROUND(AVG(frequency), 2) AS avg_frequency
FROM vw_rfm_segments
GROUP BY segment
ORDER BY revenue DESC;

SELECT COUNT(*) AS total_customers FROM vw_rfm_segments;

SELECT customer_id, recency, frequency, monetary, r_score, f_score, m_score, segment
FROM vw_rfm_segments
WHERE customer_id IN (12347, 12348, 12349)
ORDER BY customer_id;
