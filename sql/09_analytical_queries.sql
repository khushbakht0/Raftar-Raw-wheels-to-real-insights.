-- Phase 3 analytical SQL. Prices are ASKING prices, never revenue. Window used: last-updated date Aug-Oct 2022.

-- A1 Market KPIs (COUNT, SUM, AVG)
SELECT COUNT(*)                         AS total_listings,
       SUM(f.listing_count)             AS listing_count_sum,
       COUNT(DISTINCT v.make)           AS makes,
       COUNT(DISTINCT v.make || v.model) AS models,
       COUNT(DISTINCT c.city_name)      AS cities,
       ROUND(AVG(f.asking_price_pkr))   AS avg_asking_price,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_asking_price,
       ROUND(AVG(f.mileage_km))         AS avg_mileage_km
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key;

-- A2 Monthly listings and price trend with growth (LAG). Oct 2022 covers only 10 days, so use per-day rate too.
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
SELECT year, month_name, listings, days_covered,
       ROUND(listings * 1.0 / days_covered) AS listings_per_day,
       avg_price, median_price,
       ROUND((median_price - LAG(median_price) OVER (ORDER BY year, month)) * 100.0
             / LAG(median_price) OVER (ORDER BY year, month), 2) AS median_price_growth_pct,
       ROUND((listings * 1.0 / days_covered - LAG(listings * 1.0 / days_covered) OVER (ORDER BY year, month)) * 100.0
             / LAG(listings * 1.0 / days_covered) OVER (ORDER BY year, month), 2) AS listings_per_day_growth_pct
FROM monthly
ORDER BY year, month;

-- A3 Make performance: listings, share, price, rank. Total advertised value = size of the listed market, NOT sales revenue.
SELECT v.make,
       COUNT(*) AS listings,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_pct,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price,
       ROUND(AVG(f.mileage_km)) AS avg_mileage_km,
       SUM(f.asking_price_pkr) AS total_advertised_value_pkr,
       RANK() OVER (ORDER BY COUNT(*) DESC) AS listing_rank
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY v.make
ORDER BY listings DESC
LIMIT 15;

-- A4 Top 20 models by listing count
SELECT v.make, v.model,
       COUNT(*) AS listings,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price,
       MIN(f.asking_price_pkr) AS min_price,
       MAX(f.asking_price_pkr) AS max_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY v.make, v.model
ORDER BY listings DESC
LIMIT 20;

-- A5 Value by model year for Toyota Corolla with year-on-year change (LAG)
WITH by_year AS (
    SELECT v.model_year, COUNT(*) AS listings,
           (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
    FROM project_dw.fact_listing_observation f
    JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
    WHERE v.make = 'Toyota' AND v.model = 'Corolla' AND v.model_year >= 2000
    GROUP BY v.model_year
    HAVING COUNT(*) >= 30
)
SELECT model_year, listings, median_price,
       ROUND((median_price - LAG(median_price) OVER (ORDER BY model_year)) * 100.0
             / LAG(median_price) OVER (ORDER BY model_year), 1) AS change_vs_previous_year_pct
FROM by_year
ORDER BY model_year;

-- A6 City analysis: median price vs national median (premium %)
SELECT c.province, c.city_name,
       COUNT(*) AS listings,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr)
              / (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY asking_price_pkr) FROM project_dw.fact_listing_observation) - 1) * 100) AS vs_national_median_pct
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE c.city_name <> 'Unknown'
GROUP BY c.province, c.city_name
HAVING COUNT(*) >= 500
ORDER BY listings DESC;

-- A7 Same model, different city: Toyota Corolla median price
SELECT c.city_name, COUNT(*) AS listings,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE v.make = 'Toyota' AND v.model = 'Corolla' AND v.model_year BETWEEN 2014 AND 2018
GROUP BY c.city_name
HAVING COUNT(*) >= 50
ORDER BY median_price DESC;

-- A8 Automatic vs Manual premium inside the same make, model and year (like-for-like)
WITH pairs AS (
    SELECT v.make, v.model, v.model_year,
           COUNT(*) FILTER (WHERE v.transmission = 'Automatic') AS auto_n,
           COUNT(*) FILTER (WHERE v.transmission = 'Manual') AS manual_n,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) FILTER (WHERE v.transmission = 'Automatic') AS auto_median,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) FILTER (WHERE v.transmission = 'Manual') AS manual_median
    FROM project_dw.fact_listing_observation f
    JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
    WHERE v.model_year IS NOT NULL
    GROUP BY v.make, v.model, v.model_year
)
SELECT COUNT(*) AS comparable_groups,
       ROUND(AVG((auto_median - manual_median) * 100.0 / manual_median)::NUMERIC, 1) AS avg_auto_premium_pct,
       SUM(CASE WHEN auto_median > manual_median THEN 1 ELSE 0 END) AS groups_auto_higher
FROM pairs
WHERE auto_n >= 5 AND manual_n >= 5;

-- A9 Fuel type mix and median price
SELECT v.fuel_type, COUNT(*) AS listings,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_pct,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY v.fuel_type
ORDER BY listings DESC;

-- A10 Mileage band vs median price (all cars)
SELECT CASE WHEN f.mileage_km IS NULL THEN '6 Unknown'
            WHEN f.mileage_km < 100 THEN '0 Under 100 km'
            WHEN f.mileage_km < 25000 THEN '1 100 - 24,999'
            WHEN f.mileage_km < 50000 THEN '2 25,000 - 49,999'
            WHEN f.mileage_km < 100000 THEN '3 50,000 - 99,999'
            WHEN f.mileage_km < 150000 THEN '4 100,000 - 149,999'
            ELSE '5 150,000+' END AS mileage_band,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price
FROM project_dw.fact_listing_observation f
GROUP BY 1
ORDER BY 1;

-- A11 Body type segments
SELECT v.body_type, COUNT(*) AS listings,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_pct,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY v.body_type
ORDER BY listings DESC;

-- A12 Stock age: share of listings and median price by model year bucket
SELECT CASE WHEN v.model_year IS NULL THEN 'Unknown'
            WHEN v.model_year >= 2020 THEN '2020 - 2022'
            WHEN v.model_year >= 2015 THEN '2015 - 2019'
            WHEN v.model_year >= 2010 THEN '2010 - 2014'
            WHEN v.model_year >= 2000 THEN '2000 - 2009'
            ELSE 'Before 2000' END AS model_year_bucket,
       COUNT(*) AS listings,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_pct,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr) AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY 1
HAVING COUNT(*) > 0
ORDER BY 1;
