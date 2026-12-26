select 'categories' as table_name, count(*) as row_count from categories
union all
select 'countries' as table_name, count(*) as row_count from countries
union all
select 'customer_profile_changes' as table_name, count(*) as row_count from customer_profile_changes
union all
select 'customers' as table_name, count(*) as row_count from customers
union all
select 'events' as table_name, count(*) as row_count from events
union all
select 'fx_rates' as table_name, count(*) as row_count from fx_rates
union all
select 'order_items' as table_name, count(*) as row_count from order_items
union all
select 'orders' as table_name, count(*) as row_count from orders
union all
select 'payments' as table_name, count(*) as row_count from payments
union all
select 'products' as table_name, count(*) as row_count from products
union all
select 'reviews' as table_name, count(*) as row_count from reviews
union all
select 'sellers' as table_name, count(*) as row_count from sellers
union all
select 'shipments' as table_name, count(*) as row_count from shipments
order by row_count desc