PY ?= python
DBT = dbt

.PHONY: sample load-sample load build summary docs clean

sample:            ## generate synthetic data (same schema as Olist)
	$(PY) scripts/generate_sample_data.py --out data/sample --orders 3000

load-sample: sample
	$(PY) src/load_raw.py --raw-dir data/sample --db warehouse.duckdb

load:              ## load the real Kaggle CSVs placed in data/raw
	$(PY) src/load_raw.py --raw-dir data/raw --db warehouse.duckdb

build:             ## run all models and all tests
	$(DBT) build --profiles-dir .

summary:           ## print row counts, model/test counts and key findings
	$(PY) scripts/summary.py

docs:
	$(DBT) docs generate --profiles-dir . && $(DBT) docs serve --profiles-dir .

clean:
	rm -rf target warehouse.duckdb data/sample
