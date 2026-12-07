-- БЛОК 1. Первичное исследование данных
-- 1.1. Количество записей в каждой таблице
select 'customers' as table_name, count(*) as row_count
from customers
union all
select 'orders', count(*) from orders
union all
select 'products', count(*) from products
union all
select 'sellers', count(*) from sellers
union all
select 'category_translation', count(*) from category_translation
union all
select 'geolocation', count(*) from geolocation
union all
select 'order_items', count(*) from order_items
union all
select 'order_payments', count(*) from order_payments
union all
select 'order_reviews', count(*) from order_reviews;

-- 1.2. Количество уникальных покупателей
select count(distinct customer_unique_id) as unique_customers
from customers;

-- 1.3 Количество уникальных заказов
select count(*) as unique_orders
from orders;

-- 1.4 Самая ранняя и самая поздняя дата оформления заказа
select min(order_purchase_timestamp) as min_date, max(order_purchase_timestamp) as max_date
from orders;

-- 1.5 Распределение заказов по статусам, по убыванию количества
select order_status, count(*) as order_count
from orders
group by order_status
order by order_count desc;


-- БЛОК 2. Дубликаты, пропуски и аномалии
-- 2.1. Поиск повторяющихся идентификаторов отзывов и количества их повторений
select review_id, count(*) as duplicate_count
from order_reviews
group by review_id
having count(*)>1;

-- 2.2. Подсчёт полностью идентичных дублирующихся строк в таблице geolocation (сверх первой записи)
select (count(*)-count(distinct (geolocation_zip_code_prefix,geolocation_lat,geolocation_lng,geolocation_city,geolocation_state))) as duplicate_count
from geolocation;

-- 2.3. Подсчёт пропущенных значений в каждом из пяти столбцов с датами в таблице orders
select count(*)-count(order_purchase_timestamp) as null_order_purchase_timestamp, 
	count(*)-count(order_approved_at) as null_order_approved_at, 
	count(*)-count(order_delivered_carrier_date) as null_order_delivered_carrier_date, 
	count(*)-count(order_delivered_customer_date) as null_order_delivered_customer_date, 
	count(*)-count(order_estimated_delivery_date) as null_order_estimated_delivery_date
from orders;

-- 2.4. Подсчёт товаров с отсутствующим названием категории
select count(*) as missing_category_count
from products
where product_category_name  is null;

-- 2.5. Поиск товаров с нулевой или отрицательной стоимостью либо отрицательной стоимостью доставки
select *
from order_items
where price<=0 or freight_value<0;

-- 2.6. Поиск отзывов с оценками за пределами диапазона от 1 до 5
select *
from order_reviews
where review_score not between 1 and 5;

-- 2.7. Поиск заказов, фактическая дата доставки которых предшествует дате оформления
select *
from orders
where order_purchase_timestamp>order_delivered_customer_date;

-- 2.8. Поиск категорий товаров, для которых отсутствует английский перевод
select distinct p.product_category_name
from products p left join category_translation ct 
on p.product_category_name = ct.product_category_name 
where ct.product_category_name_english is null and p.product_category_name is not null;


-- БЛОК 3. Проверка согласованности данных
-- 3.1. Поиск заказов без товарных позиций
select o.order_id
from orders o left join order_items oi 
on o.order_id = oi.order_id
where oi.order_id is null;

-- 3.2. Поиск заказов без информации об оплате
select o.order_id
from orders o left join order_payments op  
on o.order_id = op.order_id
where op.order_id is null;

-- 3.3. Поиск заказов без отзывов
select o.order_id
from orders o left join order_reviews t
on o.order_id = t.order_id
where t.order_id is null;

-- 3.4. Поиск доставленных заказов без фактической даты доставки
select order_id
from orders
where order_status = 'delivered' and order_delivered_customer_date is null;

-- 3.5. Проверка соответствия суммы платежей стоимости товаров и доставки
select t1.order_id, t1.total_order_value, t2.total_payment, t1.total_order_value - t2.total_payment as difference
from (select order_id, sum(price) + sum(freight_value) as total_order_value
    from order_items
    group by order_id
) t1
join (
    select order_id,
           sum(payment_value) as total_payment
    from order_payments
    group by order_id
) t2
on t1.order_id = t2.order_id
where t1.total_order_value-t2.total_payment!=0;

-- 3.6. Поиск заказов с несколькими отзывами
select order_id, count(*) as review_count
from order_reviews
group by order_id 
having count(review_id)>1
order by count(review_id) desc;


