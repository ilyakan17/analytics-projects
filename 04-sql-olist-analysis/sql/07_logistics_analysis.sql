-- АНАЛИЗ ЛОГИСТИКИ
-- 1.1. Расчёт среднего и медианного времени доставки
with delivery_duration as (
	select order_delivered_customer_date::date-order_purchase_timestamp::date as duration
	from orders
	where order_status = 'delivered' and order_delivered_customer_date is not null)
select round(avg(duration), 2) as avg_delivery_days,
	round(percentile_cont(0.5) within group(order by duration)::numeric, 2) median_delivery_days
from delivery_duration;
	
-- 1.2. Расчёт доли просроченных доставок по регионам
select c.customer_state as state, count(o.order_id) as total_deliveries,
	count(*) filter (where o.order_estimated_delivery_date::date<o.order_delivered_customer_date::date) as late_deliveries,
	round(count(*) filter 
	(where o.order_estimated_delivery_date::date<o.order_delivered_customer_date::date)*100.0/count(o.order_id), 2) as late_delivery_rate
from orders o join customers c
on o.customer_id=c.customer_id
where o.order_status = 'delivered' and o.order_delivered_customer_date is not null
	and o.order_estimated_delivery_date is not null
group by state
order by late_delivery_rate desc;

-- 1.3. Сравнение оценок покупателей при своевременной и просроченной доставке
with reviews_data as (
    select order_id as id, avg(review_score) as avg_score
    from order_reviews
    where review_score is not null
    group by order_id),
delivery_data as (
	select order_id as id, 
	case when order_estimated_delivery_date::date<order_delivered_customer_date::date then 'Late'
	else 'On Time'
	end as delivery_status
	from orders
	where order_status = 'delivered' and order_delivered_customer_date is not null
	and order_estimated_delivery_date is not null)
select dd.delivery_status as status, count(dd.id) as total_orders, round(avg(rd.avg_score), 2) as avg_review_score, 
	round(count(*) filter (where rd.avg_score<3)*100.0/count(dd.id), 2) as negative_reviews_rate
from reviews_data rd join delivery_data dd
on rd.id=dd.id
group by status;













