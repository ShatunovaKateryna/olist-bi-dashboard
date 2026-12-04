-- =====================================================================
--  04_bi_views.sql — подання (views) для Power BI і Tableau
--  Модель «зірка»: 2 таблиці фактів + 4 довідники.
--  Запускати в базі ecommerce після 01_create_and_load_olist.sql (Alt+X).
-- =====================================================================

DROP VIEW IF EXISTS bi_fact_sales, bi_fact_orders, bi_dim_customer,
                    bi_dim_product, bi_dim_seller, bi_dim_state CASCADE;

-- ---------------------------------------------------------------------
-- Довідник штатів: назва і макрорегіон Бразилії (для карт і групування)
-- ---------------------------------------------------------------------
CREATE VIEW bi_dim_state AS
SELECT * FROM (VALUES
    ('AC','Acre','Norte'),               ('AL','Alagoas','Nordeste'),
    ('AM','Amazonas','Norte'),           ('AP','Amapá','Norte'),
    ('BA','Bahia','Nordeste'),           ('CE','Ceará','Nordeste'),
    ('DF','Distrito Federal','Centro-Oeste'), ('ES','Espírito Santo','Sudeste'),
    ('GO','Goiás','Centro-Oeste'),       ('MA','Maranhão','Nordeste'),
    ('MG','Minas Gerais','Sudeste'),     ('MS','Mato Grosso do Sul','Centro-Oeste'),
    ('MT','Mato Grosso','Centro-Oeste'), ('PA','Pará','Norte'),
    ('PB','Paraíba','Nordeste'),         ('PE','Pernambuco','Nordeste'),
    ('PI','Piauí','Nordeste'),           ('PR','Paraná','Sul'),
    ('RJ','Rio de Janeiro','Sudeste'),   ('RN','Rio Grande do Norte','Nordeste'),
    ('RO','Rondônia','Norte'),           ('RR','Roraima','Norte'),
    ('RS','Rio Grande do Sul','Sul'),    ('SC','Santa Catarina','Sul'),
    ('SE','Sergipe','Nordeste'),         ('SP','São Paulo','Sudeste'),
    ('TO','Tocantins','Norte')
) AS s(state_code, state_name, region);

-- ---------------------------------------------------------------------
-- Довідник покупців: одна строка на customer_id,
-- плюс customer_unique_id для підрахунку справжніх людей
-- ---------------------------------------------------------------------
CREATE VIEW bi_dim_customer AS
SELECT c.customer_id,
       c.customer_unique_id,
       c.customer_city  AS city,
       c.customer_state AS state_code,
       s.state_name,
       s.region
FROM customers c
LEFT JOIN bi_dim_state s ON s.state_code = c.customer_state;

-- ---------------------------------------------------------------------
-- Довідник товарів з англійською назвою категорії
-- ---------------------------------------------------------------------
CREATE VIEW bi_dim_product AS
SELECT p.product_id,
       COALESCE(t.product_category_name_english,
                p.product_category_name, 'unknown') AS category,
       p.product_weight_g
FROM products p
LEFT JOIN product_category_name_translation t
       ON t.product_category_name = p.product_category_name;

-- ---------------------------------------------------------------------
-- Довідник продавців
-- ---------------------------------------------------------------------
CREATE VIEW bi_dim_seller AS
SELECT sl.seller_id,
       sl.seller_city  AS seller_city,
       sl.seller_state AS seller_state_code,
       s.region        AS seller_region
FROM sellers sl
LEFT JOIN bi_dim_state s ON s.state_code = sl.seller_state;

-- ---------------------------------------------------------------------
-- Факт 1: продажі на рівні позиції замовлення (виручка, товари, продавці)
-- Тільки доставлені замовлення, як у SQL-аналізі
-- ---------------------------------------------------------------------
CREATE VIEW bi_fact_sales AS
SELECT oi.order_id,
       oi.order_item_id,
       o.customer_id,
       oi.product_id,
       oi.seller_id,
       o.order_purchase_timestamp::date AS order_date,
       oi.price,
       oi.freight_value
FROM order_items oi
JOIN orders o ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered';

-- ---------------------------------------------------------------------
-- Факт 2: замовлення (доставка і відгук) — одна строка на замовлення
-- ---------------------------------------------------------------------
CREATE VIEW bi_fact_orders AS
WITH reviews AS (
    SELECT order_id, ROUND(AVG(review_score), 2) AS review_score
    FROM order_reviews
    GROUP BY order_id
)
SELECT o.order_id,
       o.customer_id,
       o.order_purchase_timestamp::date                          AS order_date,
       ROUND(EXTRACT(EPOCH FROM o.order_delivered_customer_date
                              - o.order_purchase_timestamp) / 86400, 1) AS delivery_days,
       o.order_delivered_customer_date::date
     - o.order_estimated_delivery_date::date                     AS days_late,
       CASE WHEN o.order_delivered_customer_date::date
               > o.order_estimated_delivery_date::date
            THEN 1 ELSE 0 END                                    AS is_late,
       CASE
           WHEN o.order_delivered_customer_date::date
             <= o.order_estimated_delivery_date::date THEN '1. On time'
           WHEN o.order_delivered_customer_date::date
              - o.order_estimated_delivery_date::date <= 3 THEN '2. 1-3 days late'
           WHEN o.order_delivered_customer_date::date
              - o.order_estimated_delivery_date::date <= 7 THEN '3. 4-7 days late'
           ELSE '4. 7+ days late'
       END                                                       AS delivery_bucket,
       r.review_score
FROM orders o
LEFT JOIN reviews r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

-- Перевірка
SELECT 'bi_fact_sales' AS view_name, COUNT(*) AS rows FROM bi_fact_sales
UNION ALL SELECT 'bi_fact_orders',  COUNT(*) FROM bi_fact_orders
UNION ALL SELECT 'bi_dim_customer', COUNT(*) FROM bi_dim_customer
UNION ALL SELECT 'bi_dim_product',  COUNT(*) FROM bi_dim_product
UNION ALL SELECT 'bi_dim_seller',   COUNT(*) FROM bi_dim_seller
UNION ALL SELECT 'bi_dim_state',    COUNT(*) FROM bi_dim_state;

