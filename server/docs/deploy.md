# Running the job

The job runs on GitHub Actions: [`.github/workflows/predict.yml`](../../.github/workflows/predict.yml) runs it every day at 02:30 Kigali time, and on demand from the Actions tab (Predict > Run workflow, with an optional dry run). Predictions expire 25 hours after a run, so one late run does not empty the map.

## Setup

1. In Google Cloud IAM, create a service account with `roles/datastore.user` and `roles/firebaseauth.viewer` (Firebase Authentication Viewer, to tell deleted accounts apart) and make a JSON key for it.
2. In the GitHub repository, Settings > Secrets and variables > Actions:
   - secret `FIREBASE_SERVICE_ACCOUNT`: the whole JSON key file;
   - variable `FIRESTORE_PROJECT`: the Firebase project ID;
   - optional secret `OPENWEATHER_API_KEY`: forecasts for each prediction window;
   - secret `APPROVAL_EMAIL`: where the nightly email about accounts and reported warnings goes (a secret, so public logs hide it);
   - secrets `GMAIL_ADDRESS` and `GMAIL_APP_PASSWORD`: the Gmail account that sends it, and an [app password](https://myaccount.google.com/apppasswords) for it (needs 2-Step Verification).
3. Run the workflow once with "dry run" ticked and read the log. Then run it without, and open the app.

## What a run does

1. Installs `requirements-dev.txt`.
2. Fetches the map layers (`python -m scripts.fetch_road_features`, `python -m scripts.fetch_grid_layers`) the first time, and reuses the cached files until those scripts change. Without them the job still runs, with those features missing.
3. Runs `python -m safezones_server run` with the service account.
4. Runs `python -m safezones_server notify-owner`, skipped on dry runs. It hides the map-made warnings that 3 different people reported, then sends one email to `APPROVAL_EMAIL` with the accounts that confirmed their email and are not approved yet, and the warnings with new reports. Each account and report is emailed once (`approvalRequested` on the `users` document, `emailed` on the `hazardReports` document), and nothing is sent when there is nothing new.
5. Runs `python -m safezones_server purge`, skipped on dry runs: it deletes, for good, the flags of deleted accounts that have been hidden for 30 days, those accounts' `users` documents, and their warning reports 30 days after the account was first found deleted. A deleted account is one Firebase Authentication no longer has; if it cannot read Authentication, that step fails and deletes nothing, and the predictions stay published.
6. Writes the output of `python -m scripts.firestore_status` (user flags, predicted squares, the last run) to the run's summary page.

Scheduled workflows pause after 60 days without commits to the repository; re-enable them from the Actions tab.

## Approving accounts

An account can use the map once it has confirmed its email and you have approved it. Open the link in the email (Actions > Approve > Run workflow) and enter the account's uid from the email: [`.github/workflows/approve.yml`](../../.github/workflows/approve.yml) runs `python -m safezones_server approve UID`, which sets `approved` on its `users` document. It fails when no account has that uid. The workflow takes the uid, not the email, because the repository's Actions logs are public.

When the Firestore rules that check `approved` first go live:

1. Every existing account, yours included, is locked out until it is approved.
2. Right after deploying them, approve your own uid (Firebase console > Authentication lists it) with the Approve workflow.
3. The next nightly email lists the other existing accounts with a confirmed email; approve the ones you want to keep.

## Reported warnings

People can report a map-made warning (a forest, crash spot or bus park worked out from map data) as wrong; the app hides it for everyone while `hiddenHazards/{id}` has `hidden: true`. The nightly run hides a warning once 3 different people report it. To decide yourself, run Actions > Hide warning ([`hide-warning.yml`](../../.github/workflows/hide-warning.yml)) or Restore warning ([`restore-warning.yml`](../../.github/workflows/restore-warning.yml)) with the id from the email. A restored warning keeps its `hiddenHazards` document, so reports never hide it again.

## Trying it locally

Use `compose.yaml` and the Makefile (see the README): `make dry-run` reads the real flags and prints the predictions, with the key in `secrets/service-account.json`.
