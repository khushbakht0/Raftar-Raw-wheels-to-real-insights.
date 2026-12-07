DROP INDEX IF EXISTS project_dw.idx_fact_vehicle_key;
DROP INDEX IF EXISTS project_dw.idx_fact_city_key;
DROP INDEX IF EXISTS project_dw.idx_fact_last_updated_date_key;
DROP INDEX IF EXISTS project_dw.idx_fact_asking_price;
DROP INDEX IF EXISTS project_dw.idx_dim_vehicle_make_model_year;
DROP INDEX IF EXISTS project_dw.idx_dim_city_name;
ANALYZE project_dw.fact_listing_observation;
ANALYZE project_dw.dim_vehicle;
ANALYZE project_dw.dim_city;
