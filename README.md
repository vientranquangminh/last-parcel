# Last Parcel

## Usage

Clone the repository

`git clone https://github.com/vientranquangminh/last-parcel.git`

## Delivery prototype

The app opens directly to a residential delivery campaign. Select orders on the map or in the list, move an order earlier to compare delivery times, and dispatch to see the result. Each new shift shows a clearance target and optional Cargo and Sprint stamps. Clear the shift to open the next day. Each third shift offers a solo sprint, while road events start on day four. Stamps can be earned on separate attempts. Replay keeps the stamps and restores the opening balance of the current day. Next day carries the current balance forward and generates fresh offers. Guest progress is checkpointed locally. Reopening during delivery replays the route animation. Summary saves already include the payout. A damaged checkpoint can fall back to the preceding save.

## Prerequisite

- Flutter 3.50.0 (pinned in `.fvmrc`)
- Flutter version manager (recommended): [FVM](https://fvm.app/)
- For Android development, install JDK 21 and the Android SDK platform required by `compileSdk` in `android/app/build.gradle`. Run `fvm flutter doctor` to check the local toolchain.

## Migrating from the old template

Projects created from the old template (Flutter 3.47, `flutter_platform_widgets`) can follow [docs/migrating-from-old-template.md](docs/migrating-from-old-template.md).

## Getting Started

### Setup

- Create these `.env` files in the root directory according to the flavors and add the required
  environment variables into them. The example environment variable is in `.env.sample`.

    - Dev: `.env.dev`

    - Staging: `.env.staging`

    - Production: `.env`

- Get packages (this also generates the localizations from `lib/l10n/*.arb` into `lib/generated/`; run `$ fvm flutter gen-l10n` after editing an ARB file):

    - `$ fvm flutter pub get`

- Run code generator:

    - `$ fvm dart run build_runner build --delete-conflicting-outputs`

### Run

The delivery prototype can run with no REST endpoint. After running the setup generators, use:

```sh
fvm flutter run --flavor dev --target lib/main_dev.dart
```

To pass local configuration for a specific flavor:

    - Dev: `$ fvm flutter run --flavor dev --target lib/main_dev.dart --dart-define-from-file=.env.dev`

    - Staging: `$ fvm flutter run --flavor staging --target lib/main_staging.dart --dart-define-from-file=.env.staging`

    - Production: `$ fvm flutter run --flavor production --target lib/main.dart --dart-define-from-file=.env`

## Firebase

- Install the FlutterFire CLI: `$ dart pub global activate flutterfire_cli`
- Set the Firebase project ids and bundle ids in `flutterfire-config.sh` (or `flutterfire-config.ps1` on Windows), then run it once per flavor:

    - `$ ./flutterfire-config.sh dev|staging|prod`

## CI/CD (GitHub Actions)

Pushes to `staging` build the signed `staging` APK (`com.lastparcel.app.staging`) and send it to the testers through Firebase App Distribution; pushes to `main` run nothing. Setup, secrets and variables: [docs/ci-cd.md](docs/ci-cd.md).

`azure-pipelines.yml` is kept from the template (production app bundle to the Google Play internal track) and is not connected to Azure DevOps.

## Economy simulation

Run `fvm dart run tool/simulate_economy.dart 1000` after dependency setup. Each strategy plays 1,000 seeded 30-day campaigns, buying vehicles as soon as affordable, skipping optional upgrades and dropping any order that would lower the day's profit. A bicycle is available as a fallback. The report includes median daily profit, on-time percentage, failed days and median purchase days among buyers.

Run `fvm dart run tool/simulate_rush.dart` to check the rush shifts. Three bots play each level: one that never accepts, one that accepts everything, and one that keeps three parcels at most and delivers the nearest first. The tool exits with an error when the careful bot falls outside the level's one-to-three-star range or the idle bot earns a star.

At 250 coins for the scooter and 1,200 for the van, the simulated median purchases were day 4 and days 12–13. The previous 700-coin van was affordable around days 9–10. These figures are playtest targets.

## Account backup

Guest checkpoints are written on this device. Signing in with a verified email opens a separate local profile for that Firebase account. The first setup reads Firestore from the server and lets the player choose which save to use. Signed-in players can keep playing offline once that profile has a local checkpoint.

Changes are saved locally before dispatch and after settlement. Automatic cloud writes are at least 15 minutes apart and group pending changes. **Back up now** sends a manual backup and restarts the automatic interval. If another device has a newer revision, the player chooses a snapshot in **Backup account**. The app archives the version that is set aside on the device.

For local development, start Auth and Firestore emulators using the Firebase project configured for the dev flavor:

```sh
firebase emulators:start --project last-parcel-flutter --only auth,firestore
fvm flutter run --flavor dev --target lib/main_dev.dart --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2
```

The emulator flag applies to dev debug builds. These Android builds allow local HTTP when an emulator host is supplied. Use `127.0.0.1` for an iOS simulator or the development machine's LAN address for a physical test device. To test the rules using a demo project, run:

```sh
firebase emulators:exec --project demo-last-parcel --only auth,firestore 'node tool/check_firestore_rules.mjs demo-last-parcel'
```

A live rollout requires the Firebase Email/Password provider and a Firestore database. Deploy the updated `firestore.rules` before distributing an app build that writes schema 4 for shift stamps. Players on older builds need an update to open newer cloud checkpoints.

Players can delete a backup account from **Backup account** using their password. The app removes its Firestore save before deleting the Firebase Auth identity. If deletion is interrupted, the device suspends backups for that account and lets the player retry.

For an App Check rollout, register the release apps with Play Integrity and DeviceCheck in the Firebase console and build with `--dart-define=FIREBASE_APP_CHECK=true`. Review metrics from signed device builds before turning on enforcement in Firebase.

## Cosmetic purchases

Use the RevenueCat public SDK keys in `.env.sample`. On Android use the store-specific Google key for a release and a RevenueCat Test Store key for local testing. On iOS use the Apple key when building that flavor. Set `REVENUECAT_GOOGLE_KEY` as a GitHub Actions variable for staging App Distribution.

The current offering must contain the non-consumables `lp_vehicle_skin_pack` and `lp_supporter_pack`, attached to `lp_vehicle_skins` and `lp_supporter` respectively. Configure RevenueCat restore behavior to transfer purchases to the new App User ID after checking shared store account behavior. The skin appears on the scooter in transit. The supporter depot appears on the map. Both purchases are cosmetic.

## Optional rewarded videos and diagnostics

The Shop opens from the delivery screen and shows previews even while pricing is unavailable. Buying and restoring require the configured RevenueCat SDK key and store offerings.

For a local Android debug build using only Google's sample ads, run:

```sh
fvm flutter build apk --debug --flavor dev --target lib/main_dev.dart \
  --dart-define=REWARDED_ADS=true --dart-define=REWARDED_TEST_MODE=true
```

The sample-only mode requires a debug build and an empty `ADMOB_ANDROID_APP_ID`. It uses Google's sample rewarded unit for both placements. Configured app IDs and release builds use UMP.

Set `REWARDED_ADS=true` to test Android rewarded videos. The default AdMob app ID and placement are Google's test IDs. Supply the live Android App ID and the two independent ad unit IDs before enabling live ads. The game requests UMP consent, offers ad privacy options where required, and credits the reward only after the earned-reward callback. If an ad is unavailable, the delivery loop remains playable.

Set `GAME_DIAGNOSTICS=true` to show the diagnostics opt-in. Players choose whether to share gameplay events and crash reports. Event payloads include gameplay measurements and outcome categories.

Rewarded deliveries use checkpoint schema 2. Paired orders use schema 3 to persist the contract and reconstruct its payout. Shift stamps and clearance tracking use schema 4. The app still reads earlier checkpoints, and an existing shift continues under its previous clearance rules.

For Android listing assets and the closed-test matrix, see [Android closed test](docs/release/android.md).
