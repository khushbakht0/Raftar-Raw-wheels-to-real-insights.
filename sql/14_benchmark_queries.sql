-- Queries used for EXPLAIN ANALYZE before and after indexing

-- B1 Toyota Corolla 2016-2018: listings and average price per city
SELECT c.city_name, COUNT(*) AS listings, ROUND(AVG(f.asking_price_pkr)) AS avg_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE v.make = 'Toyota' AND v.model = 'Corolla' AND v.model_year BETWEEN 2016 AND 2018
GROUP BY c.city_name;

-- B2 All listings in one city (Peshawar): count and average price
SELECT COUNT(*) AS listings, ROUND(AVG(f.asking_price_pkr)) AS avg_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE c.city_name = 'Peshawar';

-- B3 Listings updated in the last three days of the extract
SELECT d.full_date, COUNT(*) AS listings
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_date d ON d.date_key = f.last_updated_date_key
WHERE f.last_updated_date_key BETWEEN 20221008 AND 20221010
GROUP BY d.full_date;

-- B4 Very expensive listings: price between 9 and 9.5 million, cheapest first
SELECT f.source_listing_id, f.asking_price_pkr, f.mileage_km
FROM project_dw.fact_listing_observation f
WHERE f.asking_price_pkr BETWEEN 9000000 AND 9500000
ORDER BY f.asking_price_pkr
LIMIT 100;

-- B5 Rare model lookup: all Honda Vezel 2021 listings with city
EXPLAIN ANALYZE
SELECT f.source_listing_id, c.city_name, f.asking_price_pkr
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE v.make = 'Honda' AND v.model = 'Vezel' AND v.model_year = 2021;

-- B6 Average price per make (reads the whole fact table, so an index should not help)
SELECT v.make, COUNT(*) AS listings, ROUND(AVG(f.asking_price_pkr)) AS avg_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
GROUP BY v.make;
