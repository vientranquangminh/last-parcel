# Flutter Template

## Usage

Clone the repository

`git clone git@github.com:TeeEndVN/template_flutter.git`

## Prerequisite

- Flutter 3.50.0 (pinned in `.fvmrc`)
- Flutter version manager (recommend): [fvm](https://fvm.app/)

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

- Run the app with the desire app flavor:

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
