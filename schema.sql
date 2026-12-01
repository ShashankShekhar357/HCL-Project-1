CREATE TABLE dim_customer (
    customer_id   NUMBER(10) PRIMARY KEY
);

CREATE TABLE dim_country (
    country_id    NUMBER(5) PRIMARY KEY,
    country_name  VARCHAR2(60) NOT NULL UNIQUE
);

CREATE TABLE dim_product (
    stock_code    VARCHAR2(20) PRIMARY KEY,
    description   VARCHAR2(255)
);

CREATE TABLE dim_date (
    date_key      NUMBER(8) PRIMARY KEY,
    full_date     DATE NOT NULL UNIQUE,
    year_num      NUMBER(4) NOT NULL,
    quarter_num   NUMBER(1) NOT NULL,
    month_num     NUMBER(2) NOT NULL,
    month_name    VARCHAR2(3) NOT NULL,
    day_of_week   VARCHAR2(3) NOT NULL
);

CREATE TABLE fact_sales (
    sales_id      NUMBER(10) PRIMARY KEY,
    invoice_no    VARCHAR2(20) NOT NULL,
    invoice_date  DATE NOT NULL,
    date_key      NUMBER(8) NOT NULL REFERENCES dim_date (date_key),
    customer_id   NUMBER(10) NOT NULL REFERENCES dim_customer (customer_id),
    stock_code    VARCHAR2(20) NOT NULL REFERENCES dim_product (stock_code),
    country_id    NUMBER(5) NOT NULL REFERENCES dim_country (country_id),
    quantity      NUMBER(10) NOT NULL CHECK (quantity > 0),
    unit_price    NUMBER(10,2) NOT NULL CHECK (unit_price >= 0),
    total_amount  NUMBER(12,2) NOT NULL
);

CREATE INDEX ix_fact_customer ON fact_sales (customer_id);
CREATE INDEX ix_fact_date ON fact_sales (date_key);
CREATE INDEX ix_fact_product ON fact_sales (stock_code);
CREATE INDEX ix_fact_country ON fact_sales (country_id);

INSERT INTO dim_customer (customer_id)
SELECT DISTINCT customer_id
FROM transactions;

INSERT INTO dim_country (country_id, country_name)
SELECT ROW_NUMBER() OVER (ORDER BY country), country
FROM (SELECT DISTINCT country FROM transactions);

INSERT INTO dim_product (stock_code, description)
SELECT stock_code, MAX(description)
FROM transactions
GROUP BY stock_code;

INSERT INTO dim_date (date_key, full_date, year_num, quarter_num, month_num, month_name, day_of_week)
SELECT
    TO_NUMBER(TO_CHAR(d, 'YYYYMMDD')),
    d,
    EXTRACT(YEAR FROM d),
    TO_NUMBER(TO_CHAR(d, 'Q')),
    EXTRACT(MONTH FROM d),
    TO_CHAR(d, 'Mon', 'NLS_DATE_LANGUAGE=ENGLISH'),
    TO_CHAR(d, 'Dy', 'NLS_DATE_LANGUAGE=ENGLISH')
FROM (SELECT DISTINCT TRUNC(invoice_date) AS d FROM transactions);

INSERT INTO fact_sales (sales_id, invoice_no, invoice_date, date_key, customer_id, stock_code, country_id, quantity, unit_price, total_amount)
SELECT
    ROW_NUMBER() OVER (ORDER BY t.invoice_no, t.stock_code, t.rowid),
    t.invoice_no,
    t.invoice_date,
    TO_NUMBER(TO_CHAR(TRUNC(t.invoice_date), 'YYYYMMDD')),
    t.customer_id,
    t.stock_code,
    c.country_id,
    t.quantity,
    t.unit_price,
    t.total_amount
FROM transactions t
JOIN dim_country c ON c.country_name = t.country;

COMMIT;

SELECT 'dim_customer' AS table_name, COUNT(*) AS row_count FROM dim_customer
UNION ALL SELECT 'dim_country', COUNT(*) FROM dim_country
UNION ALL SELECT 'dim_product', COUNT(*) FROM dim_product
UNION ALL SELECT 'dim_date', COUNT(*) FROM dim_date
UNION ALL SELECT 'fact_sales', COUNT(*) FROM fact_sales;

SELECT
    (SELECT COUNT(*) FROM transactions) AS transactions_rows,
    (SELECT COUNT(*) FROM fact_sales) AS fact_rows,
    (SELECT ROUND(SUM(total_amount), 2) FROM transactions) AS transactions_revenue,
    (SELECT ROUND(SUM(total_amount), 2) FROM fact_sales) AS fact_revenue
FROM dual;

SELECT s.segment, COUNT(DISTINCT s.customer_id) AS customers, ROUND(SUM(f.total_amount), 2) AS revenue
FROM vw_rfm_segments s
JOIN fact_sales f ON f.customer_id = s.customer_id
GROUP BY s.segment
ORDER BY revenue DESC;
