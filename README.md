<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/images/logo_dark.png">
  <img src="assets/images/logo_light.png" alt="SafeZones" height="56">
</picture>

# SafeZones

A Flutter app for Android, iOS and the web that warns you about dangerous places around you in Kigali, Rwanda. People flag spots on the map, nearby flags become danger zones, a model predicts others, and the app alerts you when you get close.

<!-- <p>
  <img src="docs/screenshots/signup.png" alt="Sign-up screen" width="200"/>
  <img src="docs/screenshots/ai.png" alt="Map with a predicted danger zone and the alert carousel" width="200"/>
  <img src="docs/screenshots/flag.png" alt="Flagging a place on the map" width="200"/>
</p> -->

<p>
  <img src="docs/screenshots/ios-alerts.png" alt="iPhone: map with flags and a busy bus park alert" width="200"/>
  <img src="docs/screenshots/ios-safe-places.png" alt="iPhone: nearby hospitals and police stations" width="200"/>
  <img src="docs/screenshots/ios-walk-there.png" alt="iPhone: a police station with a walking route button" width="200"/>
  <img src="docs/screenshots/ios-sos.png" alt="iPhone: SOS options to call a contact, share location on WhatsApp or call 112" width="200"/>
</p>

Demo: [video of the prototype](https://drive.google.com/file/d/148bTnqBxP98kSioGt8Jdu51pBKAqMkOi/view?usp=drive_link) · [Android APK](https://drive.google.com/file/d/1kMU1M_m9CPdgExdhUHl5rOtPZJGmRFV4/view?usp=drive_link) · [Website](https://avitbrian.github.io/SafeZones/)

## Features

- Flag a place with the + button or a long press on the map.
- Get an alert when you come near a flagged or predicted danger zone.
- See possible hazards and the nearest police stations and hospitals.
- Search for places in Rwanda.
- SOS calls or messages your emergency contact, or calls 112.

The predictions are a research prototype, not a safety guarantee.

## Run it

Needs Flutter 3.29 or newer and a Firebase project with Authentication (email and Google) and Firestore.

```bash
git clone https://github.com/AvitBrian/SafeZones.git
cd SafeZones
flutter pub get
cp config/keys.example.json config/keys.json   # add your keys
flutterfire configure
firebase deploy --only firestore:rules
flutter run --dart-define-from-file=config/keys.json
```

The keys in `config/keys.json` are optional:

- `OPENWEATHER_API_KEY`: weather saved with each flag.
- `GEOAPIFY_API_KEY`: place search.
- `GOOGLE_MAPS_API_KEY`, `GOOGLE_PLACES_API_KEY`: Google Maps (*Settings → Map provider*), nearby police and hospitals, and backup place search.

On iOS, copy `ios/Flutter/Keys.xcconfig.example` to `ios/Flutter/Keys.xcconfig` and set `REVERSED_CLIENT_ID` from `GoogleService-Info.plist`. On an emulator, set the location to Kigali (`-1.9441, 30.0619`) to see zones.

Run the tests with `flutter test`. The prediction service is in [server/](server/README.md).

## Website

The same app runs in the browser at [avitbrian.github.io/SafeZones](https://avitbrian.github.io/SafeZones/), with the same Firebase sign-in and data; flags from it are saved with `platform: "web"`. It uses OpenStreetMap for the map, places and walking routes, the map stays north-up (browsers have no compass), and the emergency contact is typed in. GitHub Actions builds and publishes it on every push to `main` ([website.yml](.github/workflows/website.yml)).

To set it up once:

1. In Firebase, add a Web app (*Project settings → Your apps*), and add `avitbrian.github.io` under *Authentication → Settings → Authorized domains*.
2. In the repo's *Settings → Secrets and variables → Actions → Variables*, add `FIREBASE_WEB_API_KEY`, `FIREBASE_WEB_APP_ID` and `FIREBASE_MESSAGING_SENDER_ID` from that web app (`FIRESTORE_PROJECT` is already there).
3. In *Settings → Pages*, set the source to *GitHub Actions*.
4. Deploy the updated rules: `firebase deploy --only firestore:rules`.
5. For Google Maps (optional): enable billing and the Maps JavaScript API, then add a browser key limited to `https://avitbrian.github.io/*` as `GOOGLE_MAPS_WEB_KEY`, and a JavaScript vector map ID as `GOOGLE_MAPS_MAP_ID` for 3D buildings. Choose it in *Settings → Map provider*.

To run it locally: `flutter run -d chrome --dart-define-from-file=config/keys.json`, with the same three values in `config/keys.json`.

## Credits

Built by Avit Brian Mugisha. All rights reserved.
Map data © OpenStreetMap contributors. Weather from OpenWeatherMap, elevation from [Open-Meteo](https://open-meteo.com/).
