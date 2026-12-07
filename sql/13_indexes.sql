-- Foreign keys are NOT indexed automatically in PostgreSQL, so index the join and filter columns.
CREATE INDEX IF NOT EXISTS idx_fact_vehicle_key ON project_dw.fact_listing_observation (vehicle_key);
CREATE INDEX IF NOT EXISTS idx_fact_city_key ON project_dw.fact_listing_observation (city_key);
CREATE INDEX IF NOT EXISTS idx_fact_last_updated_date_key ON project_dw.fact_listing_observation (last_updated_date_key);
CREATE INDEX IF NOT EXISTS idx_fact_asking_price ON project_dw.fact_listing_observation (asking_price_pkr);
CREATE INDEX IF NOT EXISTS idx_dim_vehicle_make_model_year ON project_dw.dim_vehicle (make, model, model_year);
CREATE INDEX IF NOT EXISTS idx_dim_city_name ON project_dw.dim_city (city_name);
ANALYZE project_dw.fact_listing_observation;
ANALYZE project_dw.dim_vehicle;
ANALYZE project_dw.dim_city;
