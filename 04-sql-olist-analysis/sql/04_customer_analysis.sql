-- АНАЛИЗ КЛИЕНТОВ И RFM-СЕГМЕНТАЦИЯ
-- 1.1. Расчёт доли покупателей с повторными покупками
with orders_unique_customers as (
	select c.customer_unique_id as customer, count(o.order_id) as o_count
	from customers c join orders o 
	on c.customer_id = o.customer_id
	where o.order_status = 'delivered'
	group by c.customer_unique_id)
select count(customer) as total_customers, count(*) filter (where o_count>1) as repeat_customers,
round(count(*) filter (where o_count>1)*100.0/count(customer), 2) as repeat_purchase_rate
from orders_unique_customers ouc;

-- 1.2. Расчёт средней частоты покупок
select round(count(o.order_id)::numeric/count(distinct c.customer_unique_id), 2) as purchase_frequency
from customers c join orders o 
on c.customer_id = o.customer_id
where o.order_status = 'delivered';

-- 1.3. Определение топ-10 покупателей по сумме покупок
with total_spent_cust as (
	select c.customer_unique_id as customer, sum(oi.price) as total_spent
	from customers c join orders o 
	on c.customer_id = o.customer_id
	join order_items oi on o.order_id = oi.order_id
	where o.order_status = 'delivered'
	group by c.customer_unique_id),
rank_cust as (
	select customer, total_spent, dense_rank() over(order by total_spent desc) as customer_rank
	from total_spent_cust)
select * from rank_cust
where customer_rank <= 10
order by customer_rank;

-- 1.4. Расчёт среднего интервала между повторными покупками
with purchase_dates as (
    select c.customer_unique_id as customer,
    o.order_purchase_timestamp::date as purchase_date,
    lag(o.order_purchase_timestamp::date) over(partition by c.customer_unique_id order by o.order_purchase_timestamp) as previous_purchase
    from customers c join orders o
    on c.customer_id = o.customer_id
    where o.order_status = 'delivered')
select round(avg(purchase_date-previous_purchase), 2) as avg_days_between_purchases
from purchase_dates;

-- 1.5. RFM-сегментация клиентской базы
with rfm as (
    select c.customer_unique_id as customer,
    (select max(order_purchase_timestamp)::date + 1
    from orders
    where order_status = 'delivered') - max(o.order_purchase_timestamp)::date as recency,
    count(distinct o.order_id) as frequency,
    sum(oi.price) as monetary
    from customers c join orders o
    on c.customer_id = o.customer_id
    join order_items oi on o.order_id = oi.order_id
    where o.order_status = 'delivered'
    group by c.customer_unique_id),
rfm_scores as (
	select customer, recency, frequency, monetary,
	ntile(5) over(order by recency desc) as r_score,
	case when frequency=1 then 1
	when frequency=2 then 2
	when frequency=3 then 3
	when frequency=4 then 4
	else 5
	end as f_score,
	ntile(5) over(order by monetary) as m_score
	from rfm),
rfm_segments as (
	select *, 
	case when r_score>=4 and f_score>=3 and m_score>=4 then 'Champions'
	when r_score>=3 and f_score>=2 then 'Loyal Customers'
	when r_score>=4 and f_score=1 then 'New Customers'
	when r_score<=2 and f_score>=2 then 'At Risk'
	when r_score<=2 and f_score=1 then 'Lost Customers'
	else 'Regular Customers'
	end as segment
	from rfm_scores),
segment_summary as (
	select segment, count(customer) as customer_count, sum(monetary) as customer_monetary
	from rfm_segments
	group by segment)
select segment, customer_count, 
	round(customer_count*100.0/sum(customer_count) over(), 2) as customer_share,
	customer_monetary as total_monetary,
	round(customer_monetary*100.0/sum(customer_monetary) over(), 2) as monetary_share
	from segment_summary
	order by customer_monetary desc;

































