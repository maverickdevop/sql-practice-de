-- Немного реальной грязи. Что именно испорчено — не подсматривай, это часть задач по Data QA.
SET search_path TO shop;
SELECT setseed(0.17) \g /dev/null
\echo '>>> добавляем грязь'

UPDATE customers SET email = NULL WHERE customer_id % 211 = 0;
UPDATE customers SET email = upper(email) WHERE customer_id % 997 = 0;
INSERT INTO customers
SELECT customer_id + 10000000, upper(email), full_name, country_code, city, segment, signup_at + interval '3 days', birth_year
FROM customers WHERE customer_id % 1499 = 0 AND email IS NOT NULL;
UPDATE customers SET birth_year = 1900 WHERE customer_id % 2003 = 0;
UPDATE customers SET birth_year = 2031 WHERE customer_id % 3001 = 0;
UPDATE customers SET city = ' ' || city || ' ' WHERE customer_id % 401 = 0;

INSERT INTO customer_profile_changes (customer_id, email, city, segment, changed_at, loaded_at)
SELECT customer_id, email, city, segment, changed_at, loaded_at + interval '1 day'
FROM customer_profile_changes WHERE change_id % 157 = 0;

UPDATE order_items SET quantity = 0 WHERE (order_id * 31 + line_no) % 4999 = 0;
UPDATE order_items SET quantity = -1 WHERE (order_id * 17 + line_no) % 9973 = 0;
UPDATE order_items SET product_id = product_id + 900000 WHERE (order_id * 7 + line_no) % 7919 = 0;
INSERT INTO order_items SELECT * FROM order_items WHERE (order_id * 13 + line_no) % 6007 = 0;

INSERT INTO payments
SELECT payment_id + 50000000, order_id, attempt_no, paid_at + interval '2 seconds', amount, method, status
FROM payments WHERE status = 'success' AND payment_id % 541 = 0;
UPDATE payments SET amount = amount + 0.01 WHERE status = 'success' AND payment_id % 2311 = 0;

UPDATE orders SET order_ts = order_ts - interval '5 years' WHERE order_id % 50021 = 0;
UPDATE shipments SET delivered_at = shipped_at - interval '2 days' WHERE order_id % 3511 = 0 AND delivered_at IS NOT NULL;

UPDATE events SET customer_id = customer_id + 20000000 WHERE event_id % 30011 = 0 AND customer_id IS NOT NULL;
INSERT INTO events SELECT event_id + 100000000, customer_id, session_id, event_ts, event_type, product_id, device
FROM events WHERE event_id % 9001 = 0;

UPDATE reviews SET rating = 6 WHERE review_id % 4441 = 0;

\echo '>>> статистика'
ANALYZE;
\echo '>>> ShopFlow готова. Подключайся: localhost:5433, база shopflow, пользователь student'
