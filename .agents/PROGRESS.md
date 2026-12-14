# Last Parcel: progress and handoff

Snapshot of where the project stands, for the next agent. The live tracker is
[issue #22](https://github.com/vientranquangminh/last-parcel/issues/22). Read it, its latest comments and the open
pull requests before you start. Architecture and file locations are in [CONTEXT.md](CONTEXT.md); conventions are in
[CLAUDE.md](../CLAUDE.md).

Last updated: 2026-12-14, with `main` at `319dcee` (PR #39).

## Owner's working rules

- The owner writes in Vietnamese; answer them in Vietnamese. GitHub issues, PRs, commits and docs stay in English.
- Branch names start with `feature/`, never `claude/` or `code/`.
- For each piece of work, open a PR into `main` and merge it yourself, then continue without waiting. Don't wait for CI
  builds to finish.
- Push to `staging` only when the owner asks. Use `git push origin origin/main:refs/heads/staging` after checking that
  it is a fast-forward. The push sends a build to Firebase App Distribution.
- Monetization: no skins for sale, no coin packs and no loot boxes. Vehicles, roads and rules are earned in play.
  Allowed: optional rewarded ads and the existing supporter cosmetics (depot and scooter).
- Commits follow Conventional Commits. PR bodies mirror the repository template.

## Environment notes

- Flutter 3.50.0 through fvm. Run `export PATH=/opt/sdk/bin:$PATH`, then `fvm flutter …` and `fvm dart …`.
- `lib/generated/` (l10n) and `*.gen.dart` (`lib/gen/`) are git-ignored. Regenerate them with `fvm flutter gen-l10n`
  and `fvm dart run build_runner build --delete-conflicting-outputs`.
- Godot 4.5.1 is at `/opt/sdk/Godot_v4.5.1-stable_linux.x86_64`.
  - Tests: `--headless --path prototypes/godot-city -s tests/campaign_map_test.gd` and `tests/delivery_test.gd`.
  - After any change in `prototypes/godot-city`, rebuild the pack with `--export-pack "Campaign Map"
    ../../android/app/src/main/assets/godot-map/map.pck`.
  - Screenshots work with `xvfb-run -a … --rendering-driver opengl3 -s <script>`.
- The environment has no Android SDK, so the `staging` workflow verifies Android builds.
- Firebase project `last-parcel-flutter` serves every flavor.
  - Firestore rules: `.github/workflows/deploy-firestore-rules.yml` deploys them on pushes to `main` that change
    `firestore.rules`.
  - Local rules check: `firebase emulators:exec --project demo-last-parcel --only auth,firestore 'node
    tool/check_firestore_rules.mjs demo-last-parcel'` (32 checks).
- Balance tools: `fvm dart run tool/simulate_economy.dart` (campaign) and `fvm dart run tool/simulate_rush.dart` (rush
  levels). Both exit non-zero when the balance breaks.

## Verification status

| Check | Last result |
| --- | --- |
| `flutter analyze` | No issues at `319dcee` |
| `flutter test` | 102 passed at `319dcee` |
| Godot `campaign_map_test.gd`, `delivery_test.gd` | 0 failures at `319dcee` |
| Economy and rush simulators | Pass at `319dcee` |
| Firestore rules emulator | 32 of 32 passed. Rules deployed by workflow run 49259078180 |
| Latest staging build | `c3e9305` (PR #36). Run 49269682819 succeeded. PRs #37–#39 are **not** on staging yet |
| Physical Android device | Not verified by an agent for anything since PR #21. The owner tests the staging builds |

## What is on `main`

| PR | Feature |
| --- | --- |
| #25 | Buildable greenway shortcut (city projects) |
| #26 | Second vehicle with an auto-dispatch rule |
| #27 | Shift stars and the "best route" comparison |
| #28 | Day events (rain, rush hour, market day) |
| #29 | Achievements that pay coins once |
| #30 | Daily challenge at `/daily` with streak and best score |
| #31 | Animated splash screen; tester answer button (💡) outside production |
| #32 | Daily leaderboard in Firestore `daily/{day}/scores/{uid}`, tied to the backup account |
| #33, #34 | Firestore rules deploy workflow using a gcloud access token |
| #35 | Opt-in daily reminder notifications at 18:00, and sharing a daily result |
| #36 | Map zoom, pan and rotate (Godot gestures and buttons; zoom on the drawn fallback map) |
| #37 | Moods change payouts: early +20% tip, on time pays the reward, late refunds a quarter. Every address has its own landmark building, tapping one shows its name, and customers react with a bubble on delivery |
| #38 | Rush shifts at `/rush`, the real-time mode (details below) |
| #39 | Seven rush levels across three cities: Home town (1–3), Harbor (4–5), Old town (6–7). Map layouts are stored as data in the graph JSON |

Checkpoint schema is 8. The district gates are unchanged: Commercial from day 6 with 8 on-time deliveries, Industrial
from day 16 with 30.

## Rush shifts

Rush shifts answer the owner's feedback that the planner-only game was dull. The owner chose this direction (option B:
real-time dispatch with several maps).

- Code:
  - simulation: `lib/features/delivery/data/model/rush_shift.dart`;
  - notifier: `lib/features/delivery/data/notifier/rush_notifier.dart`;
  - page: `lib/features/delivery/presentation/view/rush_page.dart`.
- Players open the mode from the "Game modes" button in the depot header, which also opens the daily challenge.
- How a shift plays:
  1. Orders appear and expire after 9 game minutes.
  2. Accepted parcels wait at the depot and load while the courier is parked there.
  3. The courier leaves when the player taps **Go** or the vehicle is full.
  4. Tapping a parcel sends it first; **Back to depot** turns the courier around.
  5. Road closures reroute the courier at the next junction.
  6. Parcels still owed at the end refund a quarter of their reward.
- Pacing: travel runs at `rushTravelScale = 0.4` of planner time, and the clock at 0.5 game minutes per real second.
- Records: best scores are kept locally in `rush_best_<id>`. A level opens after one star on the level before.
- Cities: the Harbor and Old town graphs are `assets/delivery/harbor_graph.json` and `old_town_graph.json`.
  - Each has a `layout`: world positions, islands and lots.
  - The node ids start with `h_` and `o_`. Their names and landmark kinds are in `deliveryStopName` and
    `deliveryLandmark` (`delivery_map.dart`).
  - `rush_maps_test.dart` checks that every landmark has a lot and that every lot fits on its island.

## Open work, roughly in priority order

1. **Owner playtest of PRs #37–#39.** Push `main` to `staging` when the owner asks, then collect feedback on the rush
   mode's pace, difficulty and controls on a real phone.
2. **Open question for the owner:** the 💡 answer button loads the route with the most stars in the campaign and the
   most profitable route in the daily challenge. Neither is the shortest route, and the owner expected the shortest.
   The agent offered to switch the campaign to the most profitable route and is waiting for an answer.
3. Rush mode follow-ups, all not started:
   - a first-time tutorial or hint overlay;
   - rewards that feed campaign coins (careful: checkpoint coin consistency);
   - cloud backup of rush best scores, and possibly a leaderboard;
   - the campaign map still uses only the Home town.
4. **Anti-cheat** for leaderboard scores through Cloud Functions. This needs the Firebase Blaze plan; the owner has not
   upgraded yet.
5. **Google sign-in** and **Analytics**. The owner postponed both ("làm sau").
6. Deleting an account does not yet remove its `daily/*/scores/{uid}` leaderboard entries.
7. Weekly events (postponed).
8. Release milestones M1–M4 in issue #22: device validation, saves and monetization QA, closed test. These are still
   open.
