-- АНАЛИЗ ТОВАРОВ И ПРОДАВЦОВ
-- 1.1. Расчёт оборота и количества продаж по категориям товаров
select coalesce(ct.product_category_name_english, p.product_category_name, 'unknown') as category, sum(oi.price) as gmv, 
count(oi.order_item_id) as total_items 
from orders o join order_items oi on o.order_id = oi.order_id
left join products p on oi.product_id = p.product_id
left join category_translation ct on p.product_category_name=ct.product_category_name
where o.order_status = 'delivered'
group by category
order by gmv desc;

-- 1.2. Определение топ-3 товаров по обороту внутри каждой категории
with product_gmv as (
	select coalesce(ct.product_category_name_english, p.product_category_name, 'unknown') as category, 
	p.product_id as id_product, sum(oi.price) as gmv 
	from orders o join order_items oi on o.order_id = oi.order_id
	left join products p on oi.product_id = p.product_id
	left join category_translation ct on p.product_category_name=ct.product_category_name
	where o.order_status = 'delivered'
	group by category, p.product_id),
product_ranking as (
	select category, id_product, gmv,
	dense_rank() over(partition by category order by gmv desc) as product_rank
	from product_gmv)
select * from product_ranking
where product_rank <= 3;
	
-- 1.3. ABC-анализ товаров по товарному обороту
with product_gmv as (
	select oi.product_id as id_product, sum(oi.price) as gmv 
	from orders o join order_items oi on o.order_id = oi.order_id
	where o.order_status = 'delivered'
	group by oi.product_id),
product_shares as (
	select id_product, gmv, gmv*100.0/sum(gmv) over() as sales_share,
	sum(gmv) over(order by gmv desc, id_product rows between unbounded preceding and current row)*100.0/sum(gmv) over() as cumulative_share
	from product_gmv),
abc_analysis as (
	select *,
	case when cumulative_share<=80.0 then 'A'
	when cumulative_share<=95.0 then 'B'
	else 'C'
	end as abc_class
	from product_shares)
select abc_class, count(id_product) as product_count,
	round(count(id_product)*100.0/sum(count(id_product)) over(), 2) as product_share,
	sum(gmv) as total_gmv,
	round(sum(gmv)*100.0/sum(sum(gmv)) over(), 2) as gmv_share
from abc_analysis
group by abc_class
order by abc_class;

-- 1.4. Ранжирование продавцов по объёму продаж
with seller_gmv as (
	select oi.seller_id as seller, sum(oi.price) as gmv, count(oi.order_item_id) as total_items
	from order_items oi join orders o
	on o.order_id = oi.order_id
	where o.order_status = 'delivered'
	group by seller)
select *, round(gmv*100.0/sum(gmv) over (), 2) as sales_share, 
	rank() over(order by gmv desc) as seller_rank
from seller_gmv
order by seller_rank;











