---
trigger: always_on
description: Repository context for agentic AI
globs: 
---

# Repository Context

## Overview

This document describes the architectural patterns, folder structure, and coding standards for the Flutter application. Use this context when adding new features to ensure consistency.

## High-Level Architecture

The application follows a **Feature-First Architecture** combined with separated layers for State Management, UI, and Repositories.

- **State Management**: Uses **Riverpod** with `Notifier` and `NotifierProvider`. State classes are managed with `Equatable`.
- **Dependency Injection**: Uses **GetIt** and **Injectable** for Repositories and Services.
- **Routing**: Uses **GoRouter** with Riverpod providers.
- **Networking**: Uses **Dio** and **Retrofit** for API calls. API responses are wrapped in a generic `Result` (`Success`/`Failed`).
- **Data Models**: Employs `Equatable` for models and states.
- **UI**: Flutter 3.50 with Material and Cupertino from the `material_ui` and `cupertino_ui` packages. Screens use the shared `AppPlatform*` widgets in `lib/common/widgets`, which pick the Material or the Cupertino widget from `context.isCupertino`.
- **Adaptive layout**: `AppScreenUtilScope` scales with the window (landscape design, at most 1.2× on large screens), `OrientationPolicy` locks phones to portrait and lets tablets and unfolded foldables turn, and `DisplayFeatureSubScreen` keeps the app off a hinge; all three wrap the routed page in `MyApp._buildRoot`. Pages pick layouts from `context.windowSizeClass` and keep content in `AppContentWidth`.
- **Keyboard and mouse**: `AppKeyboardShortcuts` (in `_buildRoot`) handles Escape and Ctrl/Cmd+F (`AppSearchShortcut`); `AppInteractionTheme` draws focus rings and hover fills; `AppTapTarget` makes custom widgets focusable and clickable.
- **Styling**: Colours come from `assets/color/values/colors.xml` (generated into `ColorName`, also an Android resource) and the `ColorScheme` in `AppTheme`; text styles from `PlatFormThemeDataExtension`; shared sizes from `AppParams`; sizes are scaled with `flutter_screenutil`.

## Project Structure

```
lib/
├── common/             # Reusable widgets, enums, extensions, utils, exceptions
│   ├── extensions/     # BuildContext, platform (isCupertino, isAndroid) and text style extensions
│   ├── resources/      # AppTheme, AppInteractionTheme, AppParams, Dimens, AppConfiguration,
│   │                   # window_size (WindowSizeClass, AppLayout), AppScreenUtil
│   └── widgets/        # Shared AppPlatform* widgets, AppContentWidth, AppListDetailLayout,
│                       # AppScreenUtilScope, OrientationPolicy, AppKeyboardShortcuts, AppTapTarget
├── core/               # Core configuration, Dependency Injection, Networking, Storage
│   ├── api/            # Retrofit Clients, API Models (Request Body, Responses)
│   ├── data/           # Base data models (e.g., Result wrapper)
│   ├── di/             # GetIt & Injectable setup
│   ├── dio/            # Dio interceptors and configurations
│   └── storage/        # Local storage (Shared Preferences, Secure Storage)
├── features/           # Feature folders
│   └── [FeatureName]/
│       ├── data/
│       │   ├── model/      # Local feature domain models
│       │   ├── notifier/   # Riverpod Notifiers
│       │   ├── repository/ # Data repositories (API calls wrapped in Result)
│       │   └── state/      # Riverpod State classes (using Equatable)
│       └── presentation/
│           ├── view/       # Flutter Pages / Screens
│           └── widget/     # Flutter Widgets used by views
├── gen/                # Auto-generated code (e.g., localization, assets)
├── generated/          # gen-l10n output (AppLocalizations), git-ignored
├── l10n/               # Localization ARB files (intl_en.arb is the template)
├── navigation/         # GoRouter configurations and route constants (route_const.dart)
└── main*.dart          # Entry points for different environments
```

## Delivery prototype

The landscape splash opens the Trials campaign at `/trials`. The in-level Home action opens the level list.
The first delivery guide uses a demonstration overlay in `TrialRouteTouch`. Later briefings and the planner's
rulebook use `trial_lessons.dart` to explain the actual level's time windows, road conditions, cargo and fees.
The map accepts a nearby grip on the endpoint and can round a short connected junction if a touch event skips it.

Trials settings link to warehouse mode, and the warehouse title links back to Trials.
`DeliveryTrial` defines nine authored lessons.
`TrialCampaign` adds generated deterministic levels whose solutions are checked in `TrialRun`. `TrialRun` uses the existing `RoadGraph.shortestPath` at each junction, advances in
seconds, carries up to two orders, and awards stars from on-time deliveries in a single attempt. Graphs specify only
horizontal and vertical links. A timed closure swaps to a graph without the closed link. A fragile load stops at a
diverging junction if the quickest path uses a rough road and a safe path exists. The player chooses between the two
estimated durations while the clock runs. A route choice is committed until delivery or retargeting. Travel time follows street length and surface. Loaded trips and depot returns use the same clock rate. The Android `GodotCityView` bridge sends the active
street for vehicle motion, two route traces at a fork, and outcome events for the delivery and rough-road animations.
Trials author building positions separately from the road graph. Both renderers put destination signs over those
buildings, and the courier still stops at a connected curb. The optional 2D planning view stays in the same run and
shows rough and blocked links. Best stars, best full-clear times (`trial_best_<n>`), consecutive misses and revealed
trip hints live in SharedPreferences separately from warehouse checkpoints. `TrialCampaign.parSeconds` replays the
validated plan of each level (authored plans live in `_authoredPlans`) to set its speed-medal time. A medal is a best
full clear at or under that time; the order panel shows the target and the level list a bolt. Both renderers fade the
route dashes behind the van with `trailFade` (Dart) and `trail_fade` (Godot). The scene's `van` value names the
vehicle model (`trialVehicleScene`: rented, scooter, van, truck); `city_art.gd` `courier()` builds it with an
"Exhaust" `CPUParticles3D` that `campaign_map.gd` emits while it moves, and the 2D painter draws matching puffs. The
clear popup is the standalone `TrialsResultDialog`, a raised slab with ribbon, painted 3D stars, confetti and
`ChunkyButton`s; other Trials dialogs use `TrialsDialog`, opened by `showTrialsDialog` with a short fade and rise.

### John's career (story mode)

The design is in `docs/story-design.md`. `TrialCampaign` has 180 story levels over five stages (`stageEnds`
30/65/105/140/180) and endless levels beyond. `Career` (`data/model/career.dart`, saved as JSON under `career_v1`)
holds savings, debt, vans, defenses, insurance, life goals, the disasters faced (`faced`) and spared (`spared`), the
chosen vehicle (`vehicle`), story lines seen and the daily rewarded-video count. `Career.settle` pays a cleared level
(`CareerPayout`) and `Career.strike` applies a disaster (`CareerLoss`) or records a false alarm.
`Career.disasterOn(n)` lists the fixed disaster levels with their chance and kind odds; `Career.strikeOf` rolls both
from the save seed and `Career.hintAfter` gives the disaster to rumour. `Career.levelFor(n)` returns
the level with its hazard (`TrialHazard`: rain soaks parcels carried too long, flood/storm/quake close streets through
`DeliveryTrial.closures` and `blockedAt`, heat shortens fresh-goods deadlines), protected when a defense is built.
`TrialCampaign.withHazard` builds and validates those variants. The level is driven by `Career.vehicle`
(`TrialVehicle` in `delivery_trial.dart`: speed and capacity; `Career.garage` lists the owned ones) and
`TrialCampaign.forVehicle` re-rates its goals for that vehicle. `tool/simulate_career.dart`
(`fvm dart run tool/simulate_career.dart`) plays the story with four strategies and fails if a balance target breaks.

The UI is in `presentation/widget/career_widgets.dart`: `CareerHeader` (John's portrait, stage, savings, next goal,
rumour, cast and garage buttons), `CareerGoalsDialog` (the life timeline), `CareerPrepareDialog`,
`CareerAftermathDialog`, `CareerPayoutPanel` (the `extra` of `TrialsResultDialog`) and `showStory` dialogue cards.
`presentation/widget/career_story.dart` holds the full-screen `showPrologue`, `CastCard` and `CareerCastDialog`,
`CareerGarageDialog`, `CareerAlarmDialog` (strike or false alarm when a disaster level opens) and the speaker, rumour
and vehicle names. `career_road.dart` draws the level select (`CareerRoad`: one winding road per stage, `RoadStop`
records, keys `trial-level-<n>`), and `career_briefing.dart` holds `CareerBriefingDialog`, shown by the page's
`_start` before every level. `TipBubble`, `TipTotal` and `SpeedButton` in `career_motion.dart` drive the tips and
fast-forward that `_tickTips` and `_speed` run in the page. `DeliveryTrialsPage` wires them: the prologue and rumour stories via `_tellStory`, the reveal via
`_announce`, payout and disaster in `_save`, rewarded videos through the `careerBoost` placement
(`ADMOB_CAREER_UNIT`). The shared 3D and motion pieces (`Raised`, `ChunkyTile`, `ChunkyRoundButton`, `ChunkyBar`,
`PopIn`, `CountUp`, `Stamp`, `Shake`, `HazardStripes`) are in `presentation/widget/career_motion.dart`; use them for
every player-facing screen (see "Look and feel" in the design doc).

The guest route at `/` opens `lib/features/delivery/presentation/view/delivery_page.dart`. The feature uses Riverpod for the day state and keeps pathfinding, timing and settlement calculations in pure Dart models. Its bundled graph and artwork are in `assets/delivery/`. The template login placeholder is at `/onboarding`.

City projects (`data/model/city_project.dart`) are roads the player builds with coins from the garage sheet. `DeliveryDayState.roadsFor` adds built projects to the day's graph for planning, dispatch and the map; generated offers and their deadlines still use the unimproved roads. Checkpoint schema 5 stores the built projects, and the Godot map draws a project road as a greenway.

A dispatch rule (`data/model/dispatch_rule.dart`, set in the garage's `DispatchRulePanel`) sends a second owned vehicle when the player dispatches. `planAutoDispatch` picks the most profitable on-time route of up to three orders that the manual route has not reserved and that match the rule's order type, cargo limit and return time. The state keeps it as `helperPlan`; settlement and district progress count both routes. Checkpoint schema 6 stores the rule and the auto route's order ids. The Godot map draws the second vehicle, its teal route and `A1`-style stop markers from the `helper` scene key.

The shift result (`presentation/widget/shift_result.dart`) animates the attempt's stamps and compares the selected vehicle's profit with `benchmarkRoutes` (`data/model/route_coach.dart`). The search keeps the best profit for each combination of stamps. The campaign result spells out the remaining goals and can start a replay with the route earning the most stamps beyond those already banked. Helper orders are reassigned when the replay dispatches.

From day 4, `DayEvent.forDay` can make a day Rain (every road slower, fragile pays more), Rush hour (main roads jam, an extra express order that pays more) or Market day (an extra order, double pair bonus). `generateDay` applies the event to the day's roads but sets deadlines from the roads before the event. `DayEvent.isJammed` keeps the event's city-wide slowdown out of the local congestion alerts. Checkpoint schema 7 stores the event; the Godot map darkens and rains on rainy days, adds stalls on market days, and marks closed, rough and congested roads. Once another district opens, the first offer rotates across districts on successive days and its saved destination determines which island the 3D map highlights.

Achievements (`data/model/achievement.dart`) pay coins once when first reached. `achievementsForShift` checks a settled shift and `achievementsForProgress` checks a new day; the notifier adds the reward to both `coins` and `openingCoins`, so replays and the checkpoint coin check stay consistent. `DeliveryDayState.fresh` holds the ones the last action unlocked for the result and planner banners, and the settings sheet opens `AchievementList`. Checkpoint schema 8 stores unlocked achievements.

The daily challenge is a route at `/daily` (`presentation/view/daily_challenge_page.dart`), opened from the delivery header. `DailyChallenge` (`data/model/daily_challenge.dart`) generates the same all-districts puzzle for every player from the UTC date, played with the scooter. `dailyChallengeProvider` keeps the selection outside the campaign checkpoint and stores the day's best score and the play streak in SharedPreferences; `challengeClockProvider` lets tests fix the date. The result reuses `RouteCoachCard` to compare with the best route.

The daily leaderboard lives in Firestore at `daily/{yyyy-mm-dd}/scores/{uid}` (`score`, `name`, `updatedAt`), behind `DailyLeaderboardRepository` (`data/repository/daily_leaderboard_repository.dart`; null without Firebase, so tests override it). Entries belong to the verified backup account, and `name` is the account's display name, set from `DailyLeaderboardCard`. Signed-out players can read the board, and the card offers `BackupAccountSheet`. A new local best is sent on dispatch, and `dailyLeaderboardProvider` sends the day's local best once the player signs in. `firestore.rules` allows public reads and owner writes on the day itself or the day before, and only lets a score go up; `tool/check_firestore_rules.mjs` covers it.

Outside the production flavor (`FlavorConfig.isProduction`), a lightbulb button beside Dispatch shows the answer for testers. In the campaign it loads a route for the most remaining stars when available (`DeliveryDayNotifier.showAnswer`). In the daily challenge it loads the most profitable route (`DailyChallengeNotifier.showAnswer`).

The daily reminder (`data/notifier/daily_reminder.dart`) is opt-in from the depot menu or the challenge result. `planReminders` (`data/model/daily_reminder_plan.dart`) plans the next three 18:00 local reminders, mentioning the streak on the first. `LocalDailyReminderScheduler` shows them with flutter_local_notifications as inexact alarms in the device time zone (`ic_notification` drawable, kept by `res/raw/keep.xml`). They are rescheduled when the depot opens and after each daily dispatch; tests override `dailyReminderSchedulerProvider`. The challenge result shares a spoiler-free text (`dailyShareText`: score, percent of the best, 🟩/🟥 per stop, streak) through `appShareProvider` (`lib/common/utils/app_share.dart`, share_plus).

The map can be zoomed, dragged and turned. In the Godot map (`campaign_map.gd`), one finger drags, two fingers pinch to zoom around the fingers and twist to turn, and a mouse wheel zooms on the web. The fitted view is zoom 1 and the closest is `MAX_ZOOM` 4. A drag or pinch never counts as a marker tap. `MapCameraControls` (zoom in, zoom out, turn 45°, reset) sends `camera` through the platform channel to `GodotMapView.kt`, then `window.lastParcel.setCamera` in `bridge.js`, then `camera_command`. The `AndroidView` takes every touch with an `EagerGestureRecognizer`. Off Android, the drawn `DeliveryMap` sits in an `InteractiveViewer` with the same buttons, without turning.

Each named address has a landmark (`deliveryLandmark` in `delivery_map.dart`: café, plaza, park, bakery, warehouse, mansion, factory, market, florist). `campaign_map.dart` sends it with the localized name in each scene node; `campaign_map.gd` gives each landmark the nearest free lot of an open island (`_place_landmarks`) and `city_art.gd` `landmark()` builds it facing its street. A tap that is not a drag shows the landmark's name in a chip (`show_name_at`). Each planned order also carries `arrive`, `mood` and `earned` (and `helper` for auto stops); when the journey reaches a stop, `reaction_bubble.gd` pops a happy, satisfied or angry face with the coins over it, once per journey. The drawn `DeliveryMap` shows `CustomerReaction` faces instead.

Payouts follow `DeliveryStop.mood`: within 60% of the deadline the customer is happy and tips a fifth of the reward, on time pays the reward, late refunds a quarter of it, so a late stop loses money.

Rush shifts are the real-time mode at `/rush` (`presentation/view/rush_page.dart`), opened from the depot header's game modes sheet next to the daily challenge. `RushShift` (`data/model/rush_shift.dart`) is a pure, immutable simulation advanced by `advance(minutes)`: `scheduleRush` decides each `RushLevel`'s orders and road closures from its seed (closures never cut off an address); offers expire after `RushParcel.offerMinutes`; accepted parcels wait at the depot, load when the courier is parked there, and leave when the player taps Go (`dispatch`) or the vehicle is full. The courier re-plans at every junction toward `target` (the first loaded parcel, or the depot), so `prioritize`, `returnToDepot` and closures reroute it live, and it drops any loaded parcel it passes. Travel runs at `rushTravelScale` of planner time. Moods and tips are timed from when the order appeared; parcels still owed at the end refund a quarter. `rushProvider` (`data/notifier/rush_notifier.dart`) runs the clock from the page's ticker at `RushState.minutesPerSecond`, pauses, and keeps each level's best score in SharedPreferences (`rush_best_<id>`); a level opens after a star on the one before. The map reuses `CampaignMap`: `DeliveryMap.parkedNodeId` places the idle courier (`parked` in the scene), and `DeliveryMap.reactions` sends finished deliveries as `done` orders that show a reaction without a marker. `tool/simulate_rush.dart` plays each level with bots and fails when the star goals don't fit.

Each `RushLevel` names its city (`RushMap`). `RushLevel.tour` alternates Home town, Harbor (`assets/delivery/harbor_graph.json`) and Old town (`old_town_graph.json`) without changing save IDs. The result opens the next city directly after a win. A one-time migration preserves the unlocked levels from the previous layout. `rushGraphProvider` loads a city's graph. A graph file may carry a `layout` (`MapLayout` on `RoadGraph`): world positions per node and islands with a centre, size, building theme, grass colour index and lot centres. `CampaignMap` sends it as the scene's `layout`, `campaign_map.gd` `_read_layout` uses it in place of the home town's `POSITIONS` and `ISLANDS`, and the drawn `DeliveryMap` leaves out the home-town artwork for such maps. Node ids of the new cities start with `h_` and `o_`; their names and landmark kinds (including pier, lighthouse, school and clinic) live in `deliveryStopName` and `deliveryLandmark`. Keep a lot for every landmark and every lot inside its island (`rush_maps_test.dart` checks both). `RoadGraph.withEdges` keeps the layout when roads change.

The app opens on `/splash` (`features/splash/presentation/view/splash_page.dart`). It centers the parcel and
wordmark on the campaign's ink background, then opens `/trials` after `AppParams.splashDuration`. A tap skips the hold.
Android's launch theme and the iOS storyboard use the same parcel artwork and ink color. Android 12 and newer
use the system splash icon, and older Android versions use a centered bitmap. The boot activity and Trials request
landscape on phones.

`ShiftChallenge` derives clearance, cargo and sprint goals from the saved day's roads and offers. The notifier banks stamps across attempts and checks clearance before advancing. Checkpoint schema 4 preserves the stamp record and whether the current shift uses the new clearance rules.

## Key Patterns
- **Riverpod State Management**: Each feature has `Notifier` classes extending `Notifier<T>` to manage `State` classes which extend `Equatable`.
- **Result Wrapper**: Repositories catch exceptions and return `Result<T>` with either `Result.success(data)` or `Result.failed(error)`.
- **Dependency Injection**: Repositories and Services use `@Singleton` or `@Injectable` from the `injectable` package.

## Scripts & Generation
- Localizations use Flutter's gen-l10n (`l10n.yaml`): edit `lib/l10n/*.arb`, then run `flutter gen-l10n` (`flutter pub get` also runs it). Read strings with `context.localization.<key>`.
- Use `build_runner` for generating Retrofit clients, Injectable DI files, and Riverpod lints.
- Example: `dart run build_runner build --delete-conflicting-outputs`

## CI/CD
- `.github/workflows/distribute-staging.yml`: on a push to `staging`, analyze, test, build the signed `staging` APK and send it to Firebase App Distribution. `main` runs nothing. Setup in `docs/ci-cd.md`.
- `.github/workflows/deploy-firestore-rules.yml`: when `main` changes `firestore.rules` (or by hand), test the rules in the emulator and release them through the Firebase Rules API with `FIREBASE_SERVICE_ACCOUNT`.
- `azure-pipelines.yml` with `ci/templates/flutter-setup.yml`: kept from the template, not connected.
- Firebase: one project `last-parcel-flutter` for every flavor. `flutterfire-config.sh` writes `lib/firebase_options_<flavor>.dart` (each `main*.dart` initializes Firebase with its flavor's file), `google-services.json`, `GoogleService-Info.plist` and `firebase.json`.

## Tests
- `test/flutter_test_config.dart` runs every test on a 390×844 phone screen; `test/helpers/screen_util.dart` gives `MaterialApp(builder:)` the app's ScreenUtil setup.
- `test/common/` covers the window classes, orientation policy, keyboard shortcuts and the Material and Cupertino builds of the shared widgets.

## When you change X, also update Y

| Change | Also update |
|---|---|
| A user-visible string | Every `lib/l10n/*.arb`, then `fvm flutter gen-l10n` |
| `assets/color/values/colors.xml`, an asset or an `@injectable` class | `fvm dart run build_runner build --delete-conflicting-outputs` |
| The app id or name | The flavors in `android/app/build.gradle`, `ios/Runner.xcodeproj/project.pbxproj`, `flutterfire-config.sh` and `.ps1`, `azure-pipelines.yml`, `.github/workflows/distribute-staging.yml` and `docs/ci-cd.md` |
| A build-time key | `.env.sample`, `lib/env.dart`, the "Create .env.staging" step in `.github/workflows/distribute-staging.yml`, the table in `docs/ci-cd.md`, the `env.production` secure file and the "Check production env keys" step |
| A Firestore collection or field | `firestore.rules`, `tool/check_firestore_rules.mjs`, the deploy workflow releases them on merge to `main` |
| A shared widget or `AppParams` value | The tables in `CLAUDE.md` and this file |

Account profile deletion uses a password reauthentication and a local marker to suspend cloud uploads during retries. App Check startup is opt-in in production and staging.

The delivery cosmetic shop uses RevenueCat to read localized prices, serialize purchases with Firebase account changes, and provide map cosmetics, courier appearances and banner removal.

Rewarded video support uses the Android AdMob SDK and UMP. Day reward flags are persisted in delivery checkpoint schema 2. Game diagnostics are player opt-in.

The delivery tutorial provides planning hints on the first three days and keeps a profile-level skip preference. How to play reopens the full guide.

Android closed-test assets and release notes live in `docs/release/`. The launcher uses the Last Parcel icon and keeps the dev and staging suffixes in the display name.

The Shop is the landscape `/shop` route, available directly from the level-select career header and from the warehouse
menu. `CosmeticShopPage` uses the Trials colour palette and displays the product groups as cards. Catalog artwork under
`assets/delivery/shop_*.webp` comes from the Godot vehicle models. The Shop shows previews offline and enables purchase
actions only with a matching RevenueCat catalog and account. Android debug builds can use Google sample rewarded ads
for testing.
