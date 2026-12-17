# CI/CD: staging builds to Firebase App Distribution

The app has one environment: every flavor uses the Firebase project
`last-parcel-flutter`. Work lands on two branches:

- `main`: no build runs. `.github/workflows/deploy-firestore-rules.yml` tests and deploys
  `firestore.rules` when a push to `main` changes it (or by hand from Actions → Deploy
  Firestore rules → Run workflow). It uses the same `FIREBASE_SERVICE_ACCOUNT`, which then
  also needs the role **Firebase Rules Admin**.
- `staging`: `.github/workflows/distribute-staging.yml` runs on every push (and by hand from
  Actions → Build & Distribute Android (staging) → Run workflow). It analyzes, tests,
  builds the `staging` flavor as a signed release APK (`com.lastparcel.app.staging`, build
  number = run number) and sends it to the `testers` group in App Distribution with the
  commit message as release notes. The Firebase app id is read from `firebase.json`.

To ship a build to testers, merge or push into `staging`:

```bash
git checkout staging
git merge main
git push
```

Until any of the secrets below exist, the workflow skips the build and reports a notice
instead of failing. Once some are set, it fails within seconds if the rest are missing.

## 1. Release keystore

The keystore is `android/app/key-release.jks` (alias `upload`), its passwords are in
`android/signing.properties`, and `android/app/key-release.jks.b64` is its base64 copy for
the CI secret. All three are git-ignored. Keep a backup of the keystore and
`signing.properties` outside the repo: every build must be signed with the same key, or
testers cannot update over the previous install.

To create a new one:

```bash
keytool -genkeypair -v -keystore android/app/key-release.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
base64 -i android/app/key-release.jks -o android/app/key-release.jks.b64
```

Then write `android/signing.properties` with `KEYSTORE_PASSWORD`, `KEY_ALIAS` and
`KEY_PASSWORD`, and add the new SHA-1 and SHA-256 to the Android apps in Firebase:

```bash
keytool -list -v -keystore android/app/key-release.jks -alias upload
firebase apps:android:sha:create <app id> <sha without colons> --project last-parcel-flutter
```

## 2. Firebase

`./flutterfire-config.sh dev|staging|prod` registers the flavor's Android and iOS apps in
`last-parcel-flutter` and writes `lib/firebase_options_<flavor>.dart`, the flavor's
`google-services.json`, its `GoogleService-Info.plist` and `firebase.json`. It needs the
FlutterFire CLI (`fvm dart pub global activate flutterfire_cli`), the Flutter SDK's
`dart` on `PATH`, and a Ruby with the `xcodeproj` gem.

App Distribution has the group `testers` (Testers & Groups in the console):

```bash
firebase appdistribution:testers:add <email> --group-alias testers --project last-parcel-flutter
```

The workflow signs in with a service account key:

1. Google Cloud console → IAM & Admin → Service Accounts, project `last-parcel-flutter`
   → Create service account (e.g. `github-app-distribution`).
2. Grant it the roles **Firebase App Distribution Admin** and **Firebase Rules Admin**
   (the second deploys `firestore.rules`).
3. Open it → Keys → Add key → Create new key → JSON. Download the file.

## 3. GitHub (Settings → Secrets and variables → Actions)

| Kind | Name | Value |
|---|---|---|
| Secret | `FIREBASE_SERVICE_ACCOUNT` | Full content of the service account JSON file |
| Secret | `ANDROID_KEYSTORE_BASE64` | Content of `android/app/key-release.jks.b64` |
| Secret | `ANDROID_KEYSTORE_PASSWORD` | `KEYSTORE_PASSWORD` from `android/signing.properties` |
| Secret | `ANDROID_KEY_ALIAS` | `upload` |
| Secret | `ANDROID_KEY_PASSWORD` | `KEY_PASSWORD` from `android/signing.properties` |
| Variable | `FIREBASE_DISTRIBUTION_GROUPS` | `testers` |
| Variable | `REST_API_ENDPOINT` | API endpoint baked into the build (optional, the build warns without it) |

With the GitHub CLI, from the repo root:

```bash
gh secret set FIREBASE_SERVICE_ACCOUNT < path/to/service-account.json
gh secret set ANDROID_KEYSTORE_BASE64 < android/app/key-release.jks.b64
gh secret set ANDROID_KEYSTORE_PASSWORD --body "$(sed -n 's/^KEYSTORE_PASSWORD=//p' android/signing.properties)"
gh secret set ANDROID_KEY_ALIAS --body "$(sed -n 's/^KEY_ALIAS=//p' android/signing.properties)"
gh secret set ANDROID_KEY_PASSWORD --body "$(sed -n 's/^KEY_PASSWORD=//p' android/signing.properties)"
gh variable set FIREBASE_DISTRIBUTION_GROUPS --body testers
```

When you add a key to `.env.sample`, add it to the "Create .env.staging" step and to this
table.

### Optional store and rewarded-ad variables

Staging can read `REVENUECAT_GOOGLE_KEY`, `REWARDED_ADS`, `ADMOB_ANDROID_APP_ID`, `ADMOB_DOUBLE_PROFIT_UNIT`, `ADMOB_VIP_UNIT`, `ADMOB_CAREER_UNIT` (the career payout and disaster refund videos; staging uses Google's test unit) and `GAME_DIAGNOSTICS` from GitHub Actions variables. Use AdMob test units during development, and supply the live app and placement IDs only when releasing live ads. Enable rewarded ads and diagnostics using `true` where intended.

The staging career uses Google's test rewarded and banner placements. For an Android production release, configure
`ADMOB_TRIAL_HINT_UNIT` for hints, `ADMOB_CAREER_UNIT` for payout and recovery, and `ADMOB_CAREER_BANNER_UNIT`
for the banner. Configure these permanent products in the store and the active RevenueCat offering:

| Store product | RevenueCat entitlement |
| --- | --- |
| `lp_remove_ads` | `lp_ad_free` |
| `lp_carrot_vehicle` | `lp_carrot_style` |
| `lp_frog_vehicle` | `lp_frog_style` |
| `lp_toaster_vehicle` | `lp_toaster_style` |

Use a Play test track and a licensed tester for end-to-end billing and restore verification. The Firebase APK can
preview the original, carrot, frog, and toaster looks from **Vehicle appearances** in career Settings.
