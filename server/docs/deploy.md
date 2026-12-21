# Running the job

The job runs on GitHub Actions: [`.github/workflows/predict.yml`](../../.github/workflows/predict.yml) runs it every day at 02:30 Kigali time, and on demand from the Actions tab (Predict > Run workflow, with an optional dry run). Predictions expire 25 hours after a run, so one late run does not empty the map.

## Setup

1. In Google Cloud IAM, create a service account with `roles/datastore.user` and `roles/firebaseauth.viewer` (Firebase Authentication Viewer, to tell deleted accounts apart) and make a JSON key for it.
2. In the GitHub repository, Settings > Secrets and variables > Actions:
   - secret `FIREBASE_SERVICE_ACCOUNT`: the whole JSON key file;
   - variable `FIRESTORE_PROJECT`: the Firebase project ID;
   - optional secret `OPENWEATHER_API_KEY`: forecasts for each prediction window.
3. Run the workflow once with "dry run" ticked and read the log. Then run it without, and open the app.

## What a run does

1. Installs `requirements-dev.txt`.
2. Fetches the map layers (`python -m scripts.fetch_road_features`, `python -m scripts.fetch_grid_layers`) the first time, and reuses the cached files until those scripts change. Without them the job still runs, with those features missing.
3. Runs `python -m safezones_server run` with the service account.
4. Runs `python -m safezones_server purge`, skipped on dry runs: it deletes, for good, the flags of deleted accounts that have been hidden for 30 days, and those accounts' `users` documents. A deleted account is one Firebase Authentication no longer has; if it cannot read Authentication, that step fails and deletes nothing, and the predictions stay published.
5. Writes the output of `python -m scripts.firestore_status` (user flags, predicted squares, the last run) to the run's summary page.

Scheduled workflows pause after 60 days without commits to the repository; re-enable them from the Actions tab.

## Trying it locally

Use `compose.yaml` and the Makefile (see the README): `make dry-run` reads the real flags and prints the predictions, with the key in `secrets/service-account.json`.
