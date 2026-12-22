# ShopFlow — учебная база для практики SQL и Data Engineering

Локальная PostgreSQL-база интернет-маркетплейса: около 20 млн строк за 2024–2026 годы. Покупатели, заказы, платежи, доставка, кликстрим, курсы валют и история изменений профилей. Как в настоящем продакшене, в данных есть грязь: дубли, пропуски, невозможные значения, «сироты». Находить её — часть задач.

## Запуск

Нужен Docker Desktop.

```bash
cd ~/Desktop/sql-practice-de/shopflow
docker compose up -d
docker compose logs -f        # ждём строку «ShopFlow готова» (2–5 минут), затем Ctrl+C
```

Генерация идёт только при первом запуске. Дальше база стартует за секунды.

**Подключение** (DataGrip, DBeaver, psql):

| Параметр | Значение |
|---|---|
| Host | localhost |
| Port | 5433 |
| Database | shopflow |
| User / Password | student / student |

```bash
psql postgresql://student:student@localhost:5433/shopflow
```

**Остановить:** `docker compose stop`. **Пересоздать базу с нуля:** `docker compose down -v && docker compose up -d`.

Объёмы данных меняются в начале `init/02_data.sql` (`\set n_orders ...`). После изменения пересоздай базу.

## Схема (`shop`)

| Таблица | Строк | Что внутри |
|---|---|---|
| `countries` | 12 | страна, валюта, регион |
| `fx_rates` | ~9 тыс. | ежедневный курс валюты к EUR (`rate_to_eur`) |
| `customers` | ~200 тыс. | текущий профиль покупателя: email, страна, город, сегмент, дата регистрации |
| `customer_profile_changes` | ~150 тыс. | история изменений профиля из CDC (`changed_at`, `loaded_at`) — для SCD type 2 |
| `sellers` | 500 | продавцы маркетплейса |
| `categories` | 75 | дерево категорий из трёх уровней (`parent_id`) |
| `products` | 5 тыс. | товары, цена в EUR, категория, продавец |
| `orders` | 2 млн | заказы: время, статус, валюта, промокод, канал |
| `order_items` | ~4,5 млн | позиции заказа, цена в валюте заказа, скидка |
| `payments` | ~2 млн | платежи: попытки, неудачные оплаты, возвраты (отрицательная сумма) |
| `shipments` | ~1,7 млн | доставка: перевозчик, отгрузка, вручение |
| `events` | 10 млн | кликстрим: page_view → product_view → add_to_cart → checkout → purchase |
| `reviews` | 300 тыс. | отзывы, оценка 1–5 |

Связи: `orders.customer_id → customers`, `order_items.order_id → orders`, `order_items.product_id → products`, `payments.order_id → orders`, `shipments.order_id → orders`, `events.customer_id → customers`, `products.category_id → categories`, `products.seller_id → sellers`.

Внешних ключей и индексов (кроме первичных ключей) специально нет, как в сырых выгрузках. Индексы ты добавишь сам, когда дойдём до `EXPLAIN`.

## Как работать с задачами

- Задачи лежат в `tasks/day-XX.md`.
- Решения сохраняй в `solutions/day-XX/task-N.sql` и коммить в GitHub.
- Застрял — спроси подсказку, а не готовое решение.
