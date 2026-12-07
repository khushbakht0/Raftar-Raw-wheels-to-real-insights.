-- Phase 3 reporting views (Power BI ready). Mapping to the brief: vw_monthly_listings = vw_monthly_sales,
-- vw_market_segment_analysis = vw_customer_analysis, vw_make_model_performance = vw_product_performance.

CREATE OR REPLACE VIEW project_reporting.vw_monthly_listings AS
WITH monthly AS (
    SELECT d.year, d.month, d.month_name,
           COUNT(*) AS listings,
           COUNT(DISTINCT d.full_date) AS days_covered,
           ROUND(AVG(f.asking_price_pkr)) AS avg_price,
           (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
    FROM project_dw.fact_listing_observation f
    JOIN project_dw.dim_date d ON d.date_key = f.last_updated_date_key
    WHERE d.full_date >= DATE '2022-08-01'
    GROUP BY d.year, d.month, d.month_name
)
SELECT year, month, month_name, listings, days_covered,
       ROUND(listings * 1.0 / days_covered) AS listings_per_day,
       avg_price, median_price,
       ROUND((median_price - LAG(median_price) OVER (ORDER BY year, month)) * 100.0
             / LAG(median_price) OVER (ORDER BY year, month), 2) AS median_price_growth_pct
FROM monthly;

CREATE OR REPLACE VIEW project_reporting.vw_daily_trend AS
SELECT d.full_date, d.year, d.month, d.month_name,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_date d ON d.date_key = f.last_updated_date_key
WHERE d.full_date >= DATE '2022-08-01'
GROUP BY d.full_date, d.year, d.month, d.month_name;

CREATE OR REPLACE VIEW project_reporting.vw_make_model_performance AS
SELECT v.make, v.model,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price,
       MIN(f.asking_price_pkr) AS min_price,
       MAX(f.asking_price_pkr) AS max_price,
       ROUND(AVG(f.mileage_km)) AS avg_mileage_km,
       RANK() OVER (ORDER BY COUNT(*) DESC) AS listing_rank
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY v.make, v.model;

CREATE OR REPLACE VIEW project_reporting.vw_city_analysis AS
SELECT c.province, c.city_name,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price,
       ROUND(AVG(f.mileage_km)) AS avg_mileage_km
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE c.city_name <> 'Unknown'
GROUP BY c.province, c.city_name;

CREATE OR REPLACE VIEW project_reporting.vw_market_segment_analysis AS
SELECT v.body_type, v.fuel_type, v.transmission,
       CASE WHEN f.asking_price_pkr < 1000000 THEN '1 Budget (under 10 lacs)'
            WHEN f.asking_price_pkr < 3000000 THEN '2 Mid (10 - 30 lacs)'
            WHEN f.asking_price_pkr < 10000000 THEN '3 Premium (30 lacs - 1 crore)'
            ELSE '4 Luxury (1 crore and above)' END AS price_segment,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY v.body_type, v.fuel_type, v.transmission, 4;

CREATE OR REPLACE VIEW project_reporting.vw_model_year_value AS
SELECT v.make, v.model, v.model_year,
       COUNT(*) AS listings,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
WHERE v.model_year IS NOT NULL
GROUP BY v.make, v.model, v.model_year;

CREATE OR REPLACE VIEW project_reporting.vw_executive_kpis AS
SELECT COUNT(*) AS total_listings,
       COUNT(DISTINCT v.make) AS makes,
       COUNT(DISTINCT c.city_name) AS cities,
       ROUND(AVG(f.asking_price_pkr)) AS avg_asking_price,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_asking_price,
       ROUND(AVG(f.mileage_km)) AS avg_mileage_km
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key;

CREATE OR REPLACE VIEW project_reporting.vw_listing_detail AS
SELECT f.listing_observation_key, f.source_listing_id,
       d.full_date AS last_updated_date,
       v.make, v.model, v.model_year, v.variant, v.body_type, v.fuel_type, v.transmission, v.engine_cc,
       c.city_name, c.province,
       f.asking_price_pkr, f.mileage_km, f.listing_count,
       CASE WHEN f.asking_price_pkr < 1000000 THEN '1 Under 10 lacs'
            WHEN f.asking_price_pkr < 2000000 THEN '2 10 - 20 lacs'
            WHEN f.asking_price_pkr < 3000000 THEN '3 20 - 30 lacs'
            WHEN f.asking_price_pkr < 5000000 THEN '4 30 - 50 lacs'
            WHEN f.asking_price_pkr < 10000000 THEN '5 50 lacs - 1 crore'
            ELSE '6 1 crore and above' END AS price_band,
       CASE WHEN f.mileage_km IS NULL THEN '6 Unknown'
            WHEN f.mileage_km < 100 THEN '0 Under 100 km'
            WHEN f.mileage_km < 25000 THEN '1 100 - 24,999'
            WHEN f.mileage_km < 50000 THEN '2 25,000 - 49,999'
            WHEN f.mileage_km < 100000 THEN '3 50,000 - 99,999'
            WHEN f.mileage_km < 150000 THEN '4 100,000 - 149,999'
            ELSE '5 150,000+' END AS mileage_band
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key
JOIN project_dw.dim_date d ON d.date_key = f.last_updated_date_key;
