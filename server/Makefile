# Shortcuts for the Docker setup in compose.yaml. Run them from server/.
RUN = docker compose run --rm server

.PHONY: help build test synthetic evaluate demo roads layers crash-times dry-run predict report shell

help:  ## list the commands
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'

build:  ## build the image (first time, and after changing requirements)
	docker compose build

test:  ## lint and run the tests
	$(RUN) sh -c "ruff check . && pytest -q"

synthetic:  ## regenerate data/synthetic_danger_data.csv
	$(RUN) python scripts/make_synthetic_data.py

evaluate:  ## backtest on the synthetic data: results/metrics.json and docs/figures/
	$(RUN) python scripts/evaluate.py

demo:  ## predictions from the synthetic data, printed only
	$(RUN) python -m safezones_server run --dry-run --from-csv data/synthetic_danger_data.csv --now latest

roads:  ## download road features and places from OpenStreetMap into geodata/
	$(RUN) python scripts/fetch_road_features.py

layers:  ## download population and terrain into geodata/
	$(RUN) python scripts/fetch_grid_layers.py

crash-times:  ## check crash_times.py against the police CSV in data/
	$(RUN) python scripts/crash_time_shares.py data/hotspot_epi_rwanda_data_cleaned.csv

dry-run:  ## read real flags from Firestore and print predictions (needs the key in secrets/)
	$(RUN) python -m safezones_server run --dry-run

predict:  ## write predictions to Firestore (needs the key in secrets/)
	$(RUN) python -m safezones_server run

report:  ## how the published predictions did on real flags (last 14 days)
	$(RUN) python -m safezones_server report

shell:  ## open a shell inside the container
	$(RUN) bash