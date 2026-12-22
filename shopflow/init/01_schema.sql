-- ShopFlow: учебная база интернет-маркетплейса для практики SQL и Data Engineering.
-- Схема shop — «сырые» данные из продакшена. Как в жизни, в них есть грязь: ищи её сам.

CREATE SCHEMA IF NOT EXISTS shop;
SET search_path TO shop;
-- чтобы в запросах можно было писать просто orders, а не shop.orders
DO $$ BEGIN EXECUTE format('ALTER DATABASE %I SET search_path TO shop, public', current_database()); END $$;

-- Справочник стран и валют
CREATE TABLE countries (
    country_code  char(2) PRIMARY KEY,
    country_name  text    NOT NULL,
    currency      char(3) NOT NULL,
    region        text    NOT NULL
);

-- Ежедневные курсы валют к EUR
CREATE TABLE fx_rates (
    rate_date    date        NOT NULL,
    currency     char(3)     NOT NULL,
    rate_to_eur  numeric(12,6) NOT NULL,   -- 1 единица валюты = rate_to_eur EUR
    PRIMARY KEY (rate_date, currency)
);

-- Покупатели (текущее состояние профиля)
CREATE TABLE customers (
    customer_id   bigint PRIMARY KEY,
    email         text,
    full_name     text,
    country_code  char(2),
    city          text,
    segment       text,          -- regular / silver / gold / vip
    signup_at     timestamptz NOT NULL,
    birth_year    int
);

-- История изменений профиля (выгрузка из CDC): основа для SCD type 2
CREATE TABLE customer_profile_changes (
    change_id     bigserial PRIMARY KEY,
    customer_id   bigint      NOT NULL,
    email         text,
    city          text,
    segment       text,
    changed_at    timestamptz NOT NULL,
    loaded_at     timestamptz NOT NULL       -- когда запись попала в хранилище
);

-- Продавцы маркетплейса
CREATE TABLE sellers (
    seller_id     int PRIMARY KEY,
    seller_name   text NOT NULL,
    country_code  char(2) NOT NULL,
    joined_at     date NOT NULL,
    rating        numeric(2,1)
);

-- Дерево категорий (parent_id → для рекурсивных CTE)
CREATE TABLE categories (
    category_id   int PRIMARY KEY,
    category_name text NOT NULL,
    parent_id     int REFERENCES categories(category_id)
);

-- Товары
CREATE TABLE products (
    product_id    int PRIMARY KEY,
    product_name  text NOT NULL,
    category_id   int NOT NULL,
    seller_id     int NOT NULL,
    list_price    numeric(10,2) NOT NULL,   -- в EUR
    created_at    date NOT NULL,
    is_active     boolean NOT NULL DEFAULT true
);

-- Заказы
CREATE TABLE orders (
    order_id         bigint PRIMARY KEY,
    customer_id      bigint NOT NULL,
    order_ts         timestamptz NOT NULL,
    status           text NOT NULL,      -- created / paid / shipped / delivered / cancelled / returned
    currency         char(3) NOT NULL,
    shipping_country char(2),
    promo_code       text,
    channel          text NOT NULL       -- web / ios / android
);

-- Позиции заказа (без внешних ключей — как в сырых выгрузках)
CREATE TABLE order_items (
    order_id     bigint  NOT NULL,
    line_no      int     NOT NULL,
    product_id   int     NOT NULL,
    quantity     int     NOT NULL,
    unit_price   numeric(10,2) NOT NULL,   -- в валюте заказа
    discount_pct numeric(4,1)  NOT NULL DEFAULT 0
);

-- Платежи (бывают ретраи, неудачные попытки и дубли от платёжного шлюза)
CREATE TABLE payments (
    payment_id   bigint PRIMARY KEY,
    order_id     bigint NOT NULL,
    attempt_no   int    NOT NULL,
    paid_at      timestamptz NOT NULL,
    amount       numeric(12,2) NOT NULL,   -- в валюте заказа
    method       text NOT NULL,            -- card / paypal / apple_pay / bank_transfer
    status       text NOT NULL             -- success / failed / refunded
);

-- Доставка
CREATE TABLE shipments (
    order_id      bigint NOT NULL,
    carrier       text   NOT NULL,
    shipped_at    timestamptz,
    delivered_at  timestamptz
);

-- Кликстрим: события на сайте и в приложении (самая большая таблица)
CREATE TABLE events (
    event_id     bigint PRIMARY KEY,
    customer_id  bigint,                   -- NULL для анонимных
    session_id   text   NOT NULL,
    event_ts     timestamptz NOT NULL,
    event_type   text   NOT NULL,          -- page_view / product_view / add_to_cart / checkout / purchase
    product_id   int,
    device       text   NOT NULL
);

-- Отзывы
CREATE TABLE reviews (
    review_id    bigint PRIMARY KEY,
    product_id   int    NOT NULL,
    customer_id  bigint NOT NULL,
    rating       int    NOT NULL,
    created_at   timestamptz NOT NULL
);
