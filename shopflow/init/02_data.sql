-- Генерация данных. Объёмы можно менять здесь (по умолчанию ~20 млн строк, 2–5 минут на ноутбуке, ~2.5 ГБ на диске).
\set n_customers 200000
\set n_sellers   500
\set n_products  5000
\set n_orders    2000000
\set n_events    10000000
\set n_reviews   300000

\echo '>>> ShopFlow: генерация данных началась'
SET search_path TO shop;
SELECT setseed(0.42) \g /dev/null

-- ---------- справочники ----------
INSERT INTO countries VALUES
 ('DE','Germany','EUR','EU'), ('ES','Spain','EUR','EU'), ('IT','Italy','EUR','EU'),
 ('PT','Portugal','EUR','EU'), ('FR','France','EUR','EU'), ('NL','Netherlands','EUR','EU'),
 ('PL','Poland','PLN','EU'), ('SE','Sweden','SEK','EU'), ('GB','United Kingdom','GBP','Europe'),
 ('US','United States','USD','North America'), ('GE','Georgia','GEL','Caucasus'), ('AM','Armenia','AMD','Caucasus');

-- курсы: плавное колебание + шум вокруг базового значения
INSERT INTO fx_rates (rate_date, currency, rate_to_eur)
SELECT d::date, c.cur,
       round((c.base * (1 + 0.04 * sin(extract(doy FROM d) / 58.0 + c.phase) + 0.01 * (random() - 0.5)))::numeric, 6)
FROM generate_series('2023-01-01'::date, '2026-12-31'::date, interval '1 day') d
CROSS JOIN (VALUES ('EUR',1.0,0.0), ('USD',0.92,1.0), ('GBP',1.17,2.0), ('PLN',0.23,3.0),
                   ('SEK',0.087,4.0), ('GEL',0.34,5.0), ('AMD',0.0023,6.0)) AS c(cur, base, phase)
WHERE NOT (c.cur = 'EUR' AND false);
UPDATE fx_rates SET rate_to_eur = 1 WHERE currency = 'EUR';
-- в выгрузке курсов есть пропуски (выходные у одного провайдера)
DELETE FROM fx_rates WHERE currency = 'GEL' AND extract(isodow FROM rate_date) IN (6, 7);

\echo '>>> customers'
WITH first_names AS (SELECT array['Anna','Luca','Maria','Jonas','Sofia','Mateo','Elena','Noah','Clara','Hugo',
                                   'Nino','Giorgi','Ani','Davit','Olga','Pedro','Ines','Lukas','Emma','Marco'] AS a),
     last_names  AS (SELECT array['Muller','Garcia','Rossi','Silva','Martin','Kowalski','Andersson','Smith',
                                  'Beridze','Petrosyan','Novak','Costa','Fischer','Lopez','Bianchi','Dubois'] AS a),
     cities AS (SELECT * FROM (VALUES
        ('DE', array['Berlin','Munich','Hamburg','Cologne']), ('ES', array['Madrid','Barcelona','Valencia','Seville']),
        ('IT', array['Rome','Milan','Turin','Naples']), ('PT', array['Lisbon','Porto','Braga']),
        ('FR', array['Paris','Lyon','Marseille']), ('NL', array['Amsterdam','Rotterdam','Utrecht']),
        ('PL', array['Warsaw','Krakow','Gdansk']), ('SE', array['Stockholm','Gothenburg']),
        ('GB', array['London','Manchester','Leeds']), ('US', array['New York','Austin','Seattle']),
        ('GE', array['Tbilisi','Batumi','Kutaisi']), ('AM', array['Yerevan','Gyumri'])) AS t(cc, arr)),
     base AS (
        SELECT g AS customer_id,
               (array['DE','DE','DE','ES','ES','IT','IT','PT','FR','FR','NL','PL','SE','GB','GB','US','GE','AM'])
                   [1 + floor(random() * 18)::int] AS cc,
               1 + floor(random() * 20)::int AS fn, 1 + floor(random() * 16)::int AS ln,
               timestamptz '2023-01-01' + random() * (timestamptz '2026-12-01' - timestamptz '2023-01-01') AS signup_at,
               random() AS r1, random() AS r2
        FROM generate_series(1, :n_customers) g)
INSERT INTO customers
SELECT b.customer_id,
       lower(fn.a[b.fn] || '.' || ln.a[b.ln] || b.customer_id || '@' ||
             (array['gmail.com','outlook.com','yahoo.com','proton.me','mail.de'])[1 + floor(b.r1 * 5)::int]),
       fn.a[b.fn] || ' ' || ln.a[b.ln],
       b.cc,
       c.arr[1 + floor(b.r2 * array_length(c.arr, 1))::int],
       CASE WHEN b.r1 < 0.70 THEN 'regular' WHEN b.r1 < 0.88 THEN 'silver' WHEN b.r1 < 0.97 THEN 'gold' ELSE 'vip' END,
       b.signup_at,
       1955 + floor(random() * 52)::int
FROM base b, first_names fn, last_names ln, cities c
WHERE c.cc = b.cc;

\echo '>>> customer_profile_changes'
INSERT INTO customer_profile_changes (customer_id, email, city, segment, changed_at, loaded_at)
SELECT c.customer_id,
       CASE WHEN random() < 0.3 THEN replace(c.email, '@', '.' || k || '@') ELSE c.email END,
       CASE WHEN random() < 0.4 THEN (array['Berlin','Madrid','Lisbon','Tbilisi','Milan','Warsaw'])[1 + floor(random() * 6)::int] ELSE c.city END,
       (array['regular','silver','gold','vip'])[least(4, k)],
       ch.changed_at,
       ch.changed_at + CASE WHEN random() < 0.03 THEN interval '9 days' * random() ELSE interval '1 hour' * random() END
FROM customers c
CROSS JOIN LATERAL generate_series(1, 1 + floor(random() * 4 + c.customer_id * 0)::int) k
CROSS JOIN LATERAL (SELECT c.signup_at + (timestamptz '2026-12-15' - c.signup_at) * (k / 5.0 + random() * 0.15 + k * 0) AS changed_at) ch
WHERE c.customer_id % 10 < 3;

\echo '>>> sellers, categories, products'
INSERT INTO sellers
SELECT g, 'Seller ' || to_char(g, 'FM0000'),
       (array['DE','ES','IT','PT','FR','NL','PL','GB','US'])[1 + floor(random() * 9)::int],
       date '2022-01-01' + floor(random() * 1400)::int,
       round((3 + random() * 2)::numeric, 1)
FROM generate_series(1, :n_sellers) g;

INSERT INTO categories VALUES
 (1,'Electronics',NULL),(2,'Home & Kitchen',NULL),(3,'Fashion',NULL),(4,'Sports',NULL),(5,'Books',NULL),(6,'Beauty',NULL);
INSERT INTO categories
SELECT 10 + row_number() OVER (), name, parent FROM (VALUES
 ('Phones',1),('Laptops',1),('Audio',1),('Cameras',1),('Accessories',1),
 ('Cookware',2),('Furniture',2),('Lighting',2),('Appliances',2),
 ('Men',3),('Women',3),('Kids',3),('Shoes',3),
 ('Running',4),('Cycling',4),('Fitness',4),('Outdoor',4),
 ('Fiction',5),('Tech books',5),('Kids books',5),
 ('Skincare',6),('Makeup',6),('Fragrance',6)) AS t(name, parent);
-- третий уровень дерева
INSERT INTO categories
SELECT 100 + row_number() OVER (), c.category_name || ' / ' || s.suffix, c.category_id
FROM categories c CROSS JOIN (VALUES ('Budget'), ('Premium')) s(suffix)
WHERE c.parent_id IS NOT NULL;

INSERT INTO products
SELECT g,
       (array['Ultra','Smart','Classic','Eco','Pro','Mini','Max','Urban'])[1 + floor(random() * 8)::int] || ' ' ||
           (array['Item','Kit','Set','Edition','Model','Pack'])[1 + floor(random() * 6)::int] || ' ' || g,
       (SELECT category_id FROM categories WHERE category_id >= 100 ORDER BY random() + g * 0 LIMIT 1),
       1 + floor(random() * :n_sellers)::int,
       round((5 + random() ^ 3 * 1500)::numeric, 2),
       date '2022-06-01' + floor(random() * 1600)::int,
       random() > 0.08
FROM generate_series(1, :n_products) g;

\echo '>>> orders'
-- покупатель выбирается со смещением: небольшая часть покупает очень часто.
-- Заказ всегда после регистрации; в ноябре-декабре заказов больше (сезонность).
INSERT INTO orders
SELECT o.order_id, c.customer_id,
       CASE WHEN o.seasonal AND o.season_ts > greatest(c.signup_at, timestamptz '2024-01-01')
            THEN o.season_ts
            ELSE greatest(c.signup_at, timestamptz '2024-01-01')
                 + o.r3 * (timestamptz '2026-12-15' - greatest(c.signup_at, timestamptz '2024-01-01')) END,
       CASE WHEN o.r < 0.04 THEN 'created' WHEN o.r < 0.10 THEN 'cancelled' WHEN o.r < 0.14 THEN 'paid'
            WHEN o.r < 0.20 THEN 'shipped' WHEN o.r < 0.95 THEN 'delivered' ELSE 'returned' END,
       co.currency,
       CASE WHEN o.r2 < 0.01 THEN NULL ELSE c.country_code END,
       CASE WHEN o.r2 < 0.12 THEN (array['WELCOME10','BLACKFRIDAY','SUMMER15','VIP20'])[1 + floor(o.r2 * 33)::int] END,
       (array['web','web','ios','android'])[1 + floor(random() * 4)::int]
FROM (
    SELECT g AS order_id,
           1 + floor((random() ^ 2.2) * :n_customers)::bigint AS cust,
           random() AS r, random() AS r2, random() AS r3,
           random() < 0.18 AS seasonal,
           make_timestamptz((2024 + floor(random() * 3))::int, 11, 1, 0, 0, 0) + random() * interval '44 days' AS season_ts
    FROM generate_series(1, :n_orders) g) o
JOIN customers c ON c.customer_id = o.cust
JOIN countries co ON co.country_code = c.country_code;

\echo '>>> order_items'
INSERT INTO order_items
SELECT o.order_id, k,
       1 + floor(random() * :n_products)::int,
       CASE WHEN random() < 0.85 THEN 1 ELSE 2 + floor(random() * 3)::int END,
       0, CASE WHEN o.promo_code IS NOT NULL THEN 10 WHEN random() < 0.1 THEN 5 ELSE 0 END
FROM orders o
CROSS JOIN LATERAL generate_series(1, 1 + floor(random() ^ 2 * 5)::int + (o.order_id * 0)::int) k;

-- цена позиции в валюте заказа по курсу на дату заказа (курс берём от ближайшей прошлой даты)
UPDATE order_items oi
SET unit_price = round(p.list_price / fx.rate_to_eur, 2)
FROM orders o, products p,
     LATERAL (SELECT rate_to_eur FROM fx_rates f
              WHERE f.currency = o.currency AND f.rate_date <= o.order_ts::date
              ORDER BY f.rate_date DESC LIMIT 1) fx
WHERE o.order_id = oi.order_id AND p.product_id = oi.product_id;

\echo '>>> payments'
CREATE TEMP TABLE order_totals AS
SELECT order_id, round(sum(quantity * unit_price * (1 - discount_pct / 100)), 2) AS total
FROM order_items GROUP BY order_id;

CREATE TEMP SEQUENCE pay_seq;
-- неудачная попытка перед успешной (~7% заказов)
INSERT INTO payments
SELECT nextval('pay_seq'), o.order_id, 1, o.order_ts + interval '1 minute' * random() * 5, t.total,
       (array['card','card','card','paypal','apple_pay','bank_transfer'])[1 + floor(random() * 6)::int], 'failed'
FROM orders o JOIN order_totals t USING (order_id)
WHERE o.status NOT IN ('created','cancelled') AND random() < 0.07;
-- успешные оплаты
INSERT INTO payments
SELECT nextval('pay_seq'), o.order_id, coalesce(p.max_attempt, 0) + 1,
       o.order_ts + interval '10 minutes' + interval '1 hour' * random() * 2, t.total,
       (array['card','card','card','paypal','apple_pay','bank_transfer'])[1 + floor(random() * 6)::int], 'success'
FROM orders o JOIN order_totals t USING (order_id)
LEFT JOIN (SELECT order_id, max(attempt_no) AS max_attempt FROM payments GROUP BY order_id) p USING (order_id)
WHERE o.status NOT IN ('created','cancelled');
-- возвраты денег по возвращённым заказам
INSERT INTO payments
SELECT nextval('pay_seq'), p.order_id, p.attempt_no + 1, p.paid_at + interval '1 day' * (7 + random() * 20), -p.amount, p.method, 'refunded'
FROM payments p JOIN orders o USING (order_id)
WHERE o.status = 'returned' AND p.status = 'success';

\echo '>>> shipments'
INSERT INTO shipments
SELECT o.order_id,
       (array['DHL','UPS','GLS','DPD','Correos','CTT'])[1 + floor(random() * 6)::int],
       s.shipped_at,
       CASE WHEN o.status IN ('delivered','returned') THEN s.shipped_at + interval '1 hour' * (12 + random() * 150) END
FROM orders o
CROSS JOIN LATERAL (SELECT o.order_ts + interval '1 hour' * (6 + random() * 72) AS shipped_at) s
WHERE o.status IN ('shipped','delivered','returned');

\echo '>>> events (самая долгая часть)'
INSERT INTO events
SELECT g,
       CASE WHEN random() < 0.25 THEN NULL ELSE 1 + floor((random() ^ 2) * :n_customers)::bigint END,
       md5((g / 7)::text),           -- примерно по 7 событий на сессию
       timestamptz '2024-01-01' + ((g / 7) * 1.0 / (:n_events / 7)) * (timestamptz '2026-12-15' - timestamptz '2024-01-01')
           + interval '1 second' * (g % 7) * (20 + random() * 200),
       CASE WHEN e.r < 0.45 THEN 'page_view' WHEN e.r < 0.80 THEN 'product_view' WHEN e.r < 0.92 THEN 'add_to_cart'
            WHEN e.r < 0.97 THEN 'checkout' ELSE 'purchase' END,
       CASE WHEN e.r >= 0.45 THEN 1 + floor(random() * :n_products)::int END,
       (array['desktop','desktop','mobile','mobile','tablet'])[1 + floor(random() * 5)::int]
FROM generate_series(1, :n_events) g
CROSS JOIN LATERAL (SELECT random() + g * 0 AS r) e;

\echo '>>> reviews'
INSERT INTO reviews
SELECT g, 1 + floor(random() * :n_products)::int, 1 + floor(random() * :n_customers)::bigint,
       (array[1,2,3,4,4,5,5,5])[1 + floor(random() * 8)::int],
       timestamptz '2024-01-01' + random() * (timestamptz '2026-12-15' - timestamptz '2024-01-01')
FROM generate_series(1, :n_reviews) g;
