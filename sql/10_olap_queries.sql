-- Phase 3 OLAP queries: ROLLUP, CUBE, GROUPING SETS. GROUPING(col) = 1 marks a subtotal row.

-- O1 ROLLUP Province > City: city rows, province totals, grand total (top provinces, cities with 1000+ listings)
SELECT CASE WHEN GROUPING(c.province) = 1 THEN 'GRAND TOTAL' ELSE c.province END AS province,
       CASE WHEN GROUPING(c.province) = 1 THEN ''
            WHEN GROUPING(c.city_name) = 1 THEN 'PROVINCE TOTAL' ELSE c.city_name END AS city,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE c.city_name <> 'Unknown'
  AND c.city_name IN (SELECT c2.city_name FROM project_dw.fact_listing_observation f2
                      JOIN project_dw.dim_city c2 ON c2.city_key = f2.city_key
                      GROUP BY c2.city_name HAVING COUNT(*) >= 2000)
GROUP BY ROLLUP (c.province, c.city_name)
ORDER BY GROUPING(c.province), c.province, GROUPING(c.city_name), listings DESC;

-- O2 ROLLUP Make > Model: model rows, make totals, grand total (big three makes)
SELECT CASE WHEN GROUPING(v.make) = 1 THEN 'GRAND TOTAL' ELSE v.make END AS make,
       CASE WHEN GROUPING(v.make) = 1 THEN ''
            WHEN GROUPING(v.model) = 1 THEN 'MAKE TOTAL' ELSE v.model END AS model,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
WHERE v.make IN ('Toyota', 'Suzuki', 'Honda')
  AND v.model IN ('Corolla', 'Vitz', 'Yaris', 'Cultus', 'Alto', 'Mehran', 'Civic', 'City', 'Vezel')
GROUP BY ROLLUP (v.make, v.model)
ORDER BY GROUPING(v.make), v.make, GROUPING(v.model), listings DESC;

-- O3 ROLLUP three levels Make > Model > Model year (Toyota Corolla and Honda Civic, years 2016 to 2019)
SELECT CASE WHEN GROUPING(v.make) = 1 THEN 'GRAND TOTAL' ELSE v.make END AS make,
       CASE WHEN GROUPING(v.model) = 1 THEN 'ALL MODELS' ELSE v.model END AS model,
       CASE WHEN GROUPING(v.model_year) = 1 THEN 'ALL YEARS' ELSE v.model_year::TEXT END AS model_year,
       COUNT(*) AS listings,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
WHERE ((v.make = 'Toyota' AND v.model = 'Corolla') OR (v.make = 'Honda' AND v.model = 'Civic'))
  AND v.model_year BETWEEN 2016 AND 2019
GROUP BY ROLLUP (v.make, v.model, v.model_year)
ORDER BY GROUPING(v.make), v.make, GROUPING(v.model), v.model, GROUPING(v.model_year), v.model_year;

-- O4 ROLLUP on the date hierarchy Year > Quarter > Month (last-updated date, Aug-Oct 2022)
SELECT CASE WHEN GROUPING(d.year) = 1 THEN 'ALL' ELSE d.year::TEXT END AS year,
       CASE WHEN GROUPING(d.quarter) = 1 THEN 'ALL' ELSE 'Q' || d.quarter END AS quarter,
       CASE WHEN GROUPING(d.month_name) = 1 THEN 'ALL' ELSE d.month_name END AS month,
       COUNT(*) AS listings,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_date d ON d.date_key = f.last_updated_date_key
WHERE d.full_date >= DATE '2022-08-01'
GROUP BY ROLLUP (d.year, d.quarter, d.month, d.month_name)
HAVING GROUPING(d.month) = GROUPING(d.month_name)
ORDER BY GROUPING(d.year), d.year, GROUPING(d.quarter), d.quarter, GROUPING(d.month), d.month;

-- O5 CUBE Province x Transmission: every combination plus all subtotals
SELECT CASE WHEN GROUPING(c.province) = 1 THEN 'ALL PROVINCES' ELSE c.province END AS province,
       CASE WHEN GROUPING(v.transmission) = 1 THEN 'ALL TRANSMISSIONS' ELSE v.transmission END AS transmission,
       COUNT(*) AS listings,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE c.province IN ('Punjab', 'Sindh', 'Khyber Pakhtunkhwa', 'Islamabad Capital Territory')
  AND v.transmission <> 'Unknown'
GROUP BY CUBE (c.province, v.transmission)
ORDER BY GROUPING(c.province), c.province, GROUPING(v.transmission), v.transmission;

-- O6 CUBE Body type x Fuel type
SELECT CASE WHEN GROUPING(v.body_type) = 1 THEN 'ALL BODY TYPES' ELSE v.body_type END AS body_type,
       CASE WHEN GROUPING(v.fuel_type) = 1 THEN 'ALL FUELS' ELSE v.fuel_type END AS fuel_type,
       COUNT(*) AS listings,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
WHERE v.body_type IN ('Sedan', 'Hatchback', 'SUV', 'Crossover')
  AND v.fuel_type IN ('Petrol', 'Diesel', 'Hybrid')
GROUP BY CUBE (v.body_type, v.fuel_type)
ORDER BY GROUPING(v.body_type), v.body_type, GROUPING(v.fuel_type), v.fuel_type;

-- O7 GROUPING SETS: three different summaries in one pass (by make+transmission, by city, grand total)
SELECT v.make, v.transmission, c.city_name,
       COUNT(*) AS listings,
       ROUND(AVG(f.asking_price_pkr)) AS avg_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE v.make IN ('Toyota', 'Suzuki', 'Honda') AND c.city_name IN ('Lahore', 'Karachi', 'Islamabad')
  AND v.transmission <> 'Unknown'
GROUP BY GROUPING SETS ((v.make, v.transmission), (c.city_name), ())
ORDER BY GROUPING(v.make), v.make, v.transmission, c.city_name;

-- O8 Slice (one value fixed) and Dice (several values fixed): Punjab only, automatic Toyotas and Hondas, 2015 and newer
SELECT c.city_name, v.make, COUNT(*) AS listings,
       (PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.asking_price_pkr))::NUMERIC AS median_price
FROM project_dw.fact_listing_observation f
JOIN project_dw.dim_vehicle v ON v.vehicle_key = f.vehicle_key
JOIN project_dw.dim_city c ON c.city_key = f.city_key
WHERE c.province = 'Punjab' AND v.transmission = 'Automatic'
  AND v.make IN ('Toyota', 'Honda') AND v.model_year >= 2015
GROUP BY c.city_name, v.make
HAVING COUNT(*) >= 100
ORDER BY listings DESC;
