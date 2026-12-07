-- КОГОРТНЫЙ АНАЛИЗ
-- 1.1. Расчёт коэффициента удержания покупателей по месячным когортам (Retention Rate)
with first_purchase as (
	select c.customer_unique_id as customer,
	min(date_trunc('month', o.order_purchase_timestamp)::date) as cohort_month
	from customers c join orders o
	on c.customer_id = o.customer_id
	where o.order_status = 'delivered'
	group by c.customer_unique_id),
customer_activity as (
    select distinct c.customer_unique_id as customer,
    date_trunc('month', o.order_purchase_timestamp)::date as purchase_month
	from customers c join orders o
	on c.customer_id = o.customer_id
	where o.order_status = 'delivered'),
cohort_activity as (
	select fp.customer, fp.cohort_month, ca.purchase_month,
	(extract(year from ca.purchase_month)-extract(year from fp.cohort_month))*12+(extract(
	month from ca.purchase_month)-extract(month from fp.cohort_month)) as month_number
	from first_purchase fp join customer_activity ca
	on fp.customer=ca.customer),
cohort_sizes as (
	select cohort_month, count(cohort_month) as cohort_size
	from first_purchase
	group by cohort_month
	order by cohort_month),
cohort_retention as (
	select cohort_month, month_number, count(customer) as active_customers
	from cohort_activity
	group by cohort_month, month_number),
cohort_calendar as (
    select cs.cohort_month, cs.cohort_size,
    generate_series(0,
    ((extract(year from max_date)-extract(year from cs.cohort_month))*12+
    (extract(month from max_date)-extract(month from cs.cohort_month)))::int) as month_number
    from cohort_sizes cs
    cross join (select max(purchase_month) as max_date
    from customer_activity) md)	
select cc.cohort_month, cc.month_number, cc.cohort_size,
coalesce(cr.active_customers, 0) as active_customers,
round(coalesce(cr.active_customers, 0)*100.0/cc.cohort_size, 2) as retention_rate
from cohort_calendar cc left join cohort_retention cr
on cc.cohort_month=cr.cohort_month and cc.month_number=cr.month_number
order by cc.cohort_month, cc.month_number;

