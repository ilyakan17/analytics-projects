-- БЛОК 1. Основные бизнес-метрики
-- 1.1. Расчёт общего оборота проданных товаров (GMV)
select sum(oi.price) as GMV
from orders o join order_items oi 
on o.order_id = oi.order_id
where o.order_status = 'delivered';

-- 1.2. Расчёт общей стоимости доставки
select sum(oi.freight_value) as total_freight
from orders o join order_items oi 
on o.order_id = oi.order_id
where o.order_status = 'delivered';

-- 1.3. Расчёт общей суммы платежей покупателей
select sum(op.payment_value) as total_payments
from orders o join order_payments op
on o.order_id = op.order_id
where o.order_status = 'delivered';

-- 1.4. Расчёт среднего чека (AOV)
select round((sum(oi.price)+sum(oi.freight_value))/count(distinct o.order_id), 2) as AOV
from orders o join order_items oi 
on o.order_id = oi.order_id
where o.order_status = 'delivered';

-- 1.5. Расчёт среднего количества товаров в заказе
select round(count(oi.order_item_id)::numeric/count(distinct o.order_id), 2) as avg_items_per_order
from order_items oi join orders o 
on o.order_id = oi.order_id
where o.order_status = 'delivered';

-- 1.6. Расчёт доли отменённых заказов
select round((select count(order_id) from orders where order_status='canceled')*100.0/count(order_id), 2) as cancellation_rate
from orders;

-- 1.7. Расчёт доли доставленных заказов
select round((select count(order_id) from orders where order_status='delivered')*100.0/count(order_id), 2) as delivery_rate
from orders;

-- 1.8. Расчёт средней стоимости доставки одного заказа
select round(sum(oi.freight_value)::numeric/count(distinct o.order_id), 2) as avg_freight_per_order
from order_items oi join orders o 
on oi.order_id = o.order_id
where o.order_status='delivered';

-- 1.9. Сводный отчёт по основным бизнес-метрикам
with items_data as (
    select sum(oi.price) as gmv,
           sum(oi.freight_value) as total_freight,
           count(oi.order_item_id) as total_items,
           count(distinct o.order_id) as total_orders
    from orders o join order_items oi
    on o.order_id = oi.order_id
    where o.order_status = 'delivered'
),
payments_data as (
    select sum(op.payment_value) as total_payments
    from orders o join order_payments op
    on o.order_id = op.order_id
    where o.order_status = 'delivered'
),
orders_data as (
    select count(*) as all_orders,
           count(*) filter (where order_status = 'canceled') as canceled_orders,
           count(*) filter (where order_status = 'delivered') as delivered_orders
    from orders
)
select i.gmv,
       i.total_freight,
       p.total_payments,
       round((i.gmv+i.total_freight)/i.total_orders, 2) as aov,
       round(i.total_items::numeric/i.total_orders, 2) as avg_items_per_order,
       round(o.canceled_orders*100.0/o.all_orders, 2) as cancellation_rate,
       round(o.delivered_orders*100.0/o.all_orders, 2) as delivery_rate,
       round(i.total_freight/i.total_orders, 2) as avg_freight_per_order
from items_data i
cross join payments_data p
cross join orders_data o;


-- БЛОК 2. Динамика и структура продаж
-- 2.1. Расчёт оборота, количества заказов и среднего чека по месяцам
select date_trunc('month', o.order_purchase_timestamp) as month,
sum(oi.price) as GMV, count(distinct o.order_id) as total_orders,
round((sum(oi.price)+sum(oi.freight_value))/count(distinct o.order_id), 2) as AOV
from order_items oi join orders o 
on oi.order_id = o.order_id
where o.order_status = 'delivered'
group by month
order by month;

-- 2.2. Расчёт темпа прироста оборота месяц к месяцу
with mom as (
	select date_trunc('month', o.order_purchase_timestamp) as month,
	sum(oi.price) as gmv
	from order_items oi join orders o 
	on oi.order_id = o.order_id
	where o.order_status = 'delivered'
	group by month
	order by month),
previous_data as (
	select month, gmv,
	lag(gmv) over(order by month) as previous_gmv,
	lag(month) over(order by month) as previous_month
	from mom)
select month, gmv,
case when previous_month = month - interval '1 month'
then previous_gmv
else null
end as previous_gmv,
case when previous_month = month - interval '1 month'
then round((gmv-previous_gmv)*100.0/nullif(previous_gmv, 0), 2)
else null
end as mom_growth
from previous_data
order by month;

-- 2.3. Расчёт накопительного оборота
with mom as (
	select date_trunc('month', o.order_purchase_timestamp) as month,
	sum(oi.price) as gmv
	from order_items oi join orders o 
	on oi.order_id = o.order_id
	where o.order_status = 'delivered'
	group by month
	order by month)
select month, gmv, sum(gmv) over(order by month) as running_total
from mom
order by month;

-- 2.4. Расчёт скользящего среднего оборота за три месяца
with mom as (
	select date_trunc('month', o.order_purchase_timestamp) as month,
	sum(oi.price) as gmv
	from order_items oi join orders o 
	on oi.order_id = o.order_id
	where o.order_status = 'delivered'
	group by month
	order by month)
select month, gmv,
case when lag(month, 2) over(order by month) = month - interval '2 months'
then round(avg(gmv) over(order by month rows between 2 preceding and current row), 2) 
else null
end as moving_avg_3m
from mom
order by month;

-- 2.5. Анализ оборота по регионам и их долей в общем обороте
with reg_gmv as (
	select c.customer_state, sum(oi.price) as r_gmv
	from customers c join orders o on c.customer_id = o.customer_id
	join order_items oi on o.order_id=oi.order_id
	where o.order_status='delivered'
	group by c.customer_state)
select customer_state as state, r_gmv, round(r_gmv*100.0/sum(r_gmv) over(), 2) as sales_share
from reg_gmv
order by r_gmv desc;







