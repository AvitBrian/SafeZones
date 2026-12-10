# SafeZones prediction service

Reads the flags from Firestore and writes predicted danger zones back for the app, one set for each time of day (morning, afternoon, evening, night). It is meant to run once a day.

Each map cell is scored by its recent flags, with newer flags counting more, and a classifier picks the most likely type of danger. See [docs/model.md](docs/model.md).

The numbers in `results/` come from synthetic flags. They show the code works, not how accurate it is in Kigali.

## Run it

Needs Docker. Put a Firebase service-account key in `secrets/service-account.json`.

```bash
cd server
make build
make test
make dry-run    # print predictions from the real flags
make predict    # write them to Firestore
```

`make help` lists the other commands. To run it every day, see [docs/deploy.md](docs/deploy.md).
