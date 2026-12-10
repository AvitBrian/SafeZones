# Deploying the job

Check each step with `--dry-run` first.

Run the job once a day, early morning Kigali time. Predictions expire 25 hours after a run, so one late run does not empty the map.

## Docker

`docker build` makes the job image, the Dockerfile's last stage. For development (tests, scripts) use `compose.yaml` and the Makefile instead; see the README.

```bash
cd server
docker build -t safezones-server .
docker run --rm -e FIRESTORE_PROJECT=<id> -e GOOGLE_APPLICATION_CREDENTIALS=/secrets/key.json \
  -v /path/to/service-account.json:/secrets/key.json:ro safezones-server run --dry-run
docker run --rm -v "$PWD/data:/data:ro" safezones-server run --dry-run --from-csv /data/synthetic_danger_data.csv --now latest
```

The image runs as an unprivileged user, executes `python -m safezones_server run` and exits.

## Cloud Run Jobs and Cloud Scheduler

The job uses its own service account, so no key file is needed.

```bash
gcloud builds submit --tag <region>-docker.pkg.dev/<project>/safezones/server:0.1.0 server/
gcloud iam service-accounts create safezones-predictor
gcloud projects add-iam-policy-binding <project> \
  --member serviceAccount:safezones-predictor@<project>.iam.gserviceaccount.com --role roles/datastore.user
gcloud run jobs create safezones-predict --region <region> \
  --image <region>-docker.pkg.dev/<project>/safezones/server:0.1.0 \
  --service-account safezones-predictor@<project>.iam.gserviceaccount.com \
  --set-env-vars FIRESTORE_PROJECT=<project>
gcloud scheduler jobs create http safezones-daily --location <region> \
  --schedule "30 2 * * *" --time-zone "Africa/Kigali" --http-method POST \
  --uri "https://run.googleapis.com/v2/projects/<project>/locations/<region>/jobs/safezones-predict:run" \
  --oauth-service-account-email <scheduler-sa>@<project>.iam.gserviceaccount.com
```

The scheduler's service account needs `roles/run.invoker` on the job.

## GitHub Actions

[`.github/workflows/predict.yml`](../../.github/workflows/predict.yml) runs the job every day at 02:30 Kigali time, and on demand from the Actions tab (Run workflow, with an optional dry run). Each run's summary page shows the output of `scripts/firestore_status.py`: user flags, predicted squares and the last run.

1. In the Firebase console, Project settings > Service accounts > Generate new private key. Better: in Google Cloud IAM, create a service account with only `roles/datastore.user` and make a JSON key for it.
2. In the GitHub repository, Settings > Secrets and variables > Actions:
   - secret `FIREBASE_SERVICE_ACCOUNT`: the whole JSON key file;
   - variable `FIRESTORE_PROJECT`: the Firebase project ID;
   - optional secret `OPENWEATHER_API_KEY`: forecasts for each prediction window.
3. Actions > Predict > Run workflow with "dry run" ticked, and check the log. Then run it once without, and open the app.

The first run fetches the map layers (road features, population, terrain) and caches them; later runs reuse them. Scheduled workflows pause after 60 days without commits to the repository; re-enable them from the Actions tab.
