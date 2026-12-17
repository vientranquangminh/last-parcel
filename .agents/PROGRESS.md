# Last Parcel: progress and handoff

Snapshot of where the project stands, for the next agent. **Product direction:** [docs/story-design.md](../docs/story-design.md)
(John's career story with disasters). The [roadmap](#roadmap) below is the one tracker every agent and developer uses. The live tracker is
[issue #22](https://github.com/vientranquangminh/last-parcel/issues/22). Read it, its latest comments and the open
pull requests before you start. Architecture and file locations are in [CONTEXT.md](CONTEXT.md); conventions are in
[CLAUDE.md](../CLAUDE.md).

Last updated 2026-12-17 after the interactive onboarding update (#93) reached staging build 39.

## Start here

- Install staging build 39 at `a97f8de` from [Firebase App Distribution](https://appdistribution.firebase.google.com/testerapps/1:257870871135:android:5ae5165fa4910d3d0079ea/releases/2pc3nr4vli418)
  ([run 50114026380](https://github.com/vientranquangminh/last-parcel/actions/runs/50114026380) passed analysis, tests, signed APK build and distribution).
  Open **How to play** in Settings from the level-select road to replay the walkthrough on an existing save.
- What a new player sees, in order: the prologue and cast (`career_story.dart`), the level-select road
  (`career_road.dart`), the briefing before each level (`career_briefing.dart`), the level itself
  (`delivery_trials_page.dart` with `trial_map.dart` and the Godot map), and the result, payout and aftermath popups.
- Read [docs/story-design.md](../docs/story-design.md) for the rules and numbers, then the owner's notes below, then the
  [roadmap](#roadmap) for the next item.
- The model lives in [career.dart](../lib/features/delivery/data/model/career.dart),
  [trial_campaign.dart](../lib/features/delivery/data/model/trial_campaign.dart) and
  [delivery_trial.dart](../lib/features/delivery/data/model/delivery_trial.dart) (`TrialRun`, `TrialVehicle`).

## Direction (agreed 2026-12-15)

The game is a story: John, a 24-year-old courier, saves for life goals and grows from a rented scooter to a delivery
company through five life stages (about 180 levels). Disasters are only rumoured by the cast and may never come, so
insurance and defenses are a bet. Trials levels are the gameplay; the vehicle John drives sets speed and capacity;
money comes from playing well (plus tips tapped while driving). Optional video rewards, a removable banner and
cosmetic purchases follow the latest owner direction. Read
[docs/story-design.md](../docs/story-design.md) before starting any feature.

### Owner's product notes so far

Apply these to every new screen and feature; they come from the owner's playtests.

- **UI and UX come first.** Screens must look cute, airy and 3D (Overcooked, Moving Out), never cramped grids or flat
  lists. Check every screen in a screenshot at the owner's phone size (1280×606 landscape) and a narrow portrait size.
- **Motion is calm.** Lots of animation, but no big bounces; popups fade and rise.
- **Tell the story.** New players must know who everyone is (prologue, cast cards, speaker roles on story cards).
- **Keep the story consistent with play.** What John drives in the story is what drives on the map, and it changes
  speed and capacity.
- **Keep surprises.** Don't announce disasters; drop vague hints. Show only the next goal in the header and future
  stages as "???".
- **No dead time.** Waiting for the vehicle must not be boring: fast-forward, tips to tap, reactions to watch.
- **Make important actions easy to find.** Insurance lives in the briefing before every level, not only behind an
  icon.

Working together:

- Pick the next open roadmap item, mark it **in progress** with your branch name in the same PR that starts it (or a
  tiny docs PR first), and mark it **done** with the PR number when it merges.
- Don't start work that is not on the roadmap. Add it to the roadmap first, in line with the direction doc.
- If you change the design, update `docs/story-design.md` in the same PR. Keep issue #22 pointing here instead of
  copying the roadmap into it.

## Owner's working rules

- The owner writes in Vietnamese; answer them in Vietnamese. GitHub issues, PRs, commits and docs stay in English.
- Branch names start with `feature/`, never `claude/` or `code/`.
- For each piece of work, open a PR into `main` and merge it yourself, then continue without waiting. Don't wait for CI
  builds to finish.
- After each game update merges, push to `staging` and verify Firebase App Distribution without waiting for a
  separate request. Fetch `main` and `staging` before checking that `git push origin origin/main:refs/heads/staging`
  is a fast-forward. Record the verified tester link in this snapshot and issue #22. A handoff that only records the
  release does not need another Android build.
- Monetization: optional rewarded videos have a shared daily cap of three. The shop offers permanent banner
  removal and cosmetic vehicles. Vehicle rules stay tied to the selected career vehicle. Coin packs are planned
  after verified consumable grants and wallet recovery; keep story gates and setbacks playable with earned coins.
- Commits follow Conventional Commits. PR bodies mirror the repository template.
- **UI is a priority.** Every player-facing screen looks chunky and 3D in the spirit of Overcooked and Moving Out, with
  plenty of animation. Plain flat screens are not acceptable. Follow "Look and feel" in
  [docs/story-design.md](../docs/story-design.md#look-and-feel) and use the shared pieces in `career_motion.dart`.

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
- Balance tools: `fvm dart run tool/simulate_career.dart` (the story: four strategies, run it after any change to
  pay, disasters, defenses or vehicles), `fvm dart run tool/simulate_economy.dart` (warehouse campaign) and
  `fvm dart run tool/simulate_rush.dart` (rush levels). All exit non-zero when the balance breaks.
- Screenshots of Flutter screens: a throwaway widget test with `matchesGoldenFile` and `--update-goldens`, loading the
  Nunito fonts from `prototypes/godot-city/fonts`; don't commit it or its images.

## Verification status

| Check | Last result |
| --- | --- |
| `flutter analyze` | No issues on `a97f8de` (#93) |
| `flutter test` | 177 passed, including the first-route demo, exact bridge times in the briefing, touch access through the guide and short-turn recovery without crossing blocks |
| Godot `campaign_map_test.gd`, `delivery_test.gd` | Both passed on Godot 4.5.1, including the cargo label, depot cue, frog motion, toast pop and reduced motion |
| Exported 3D renderer | Rendered the Carrot Courier at 2/2 and 0/2 and previewed the frog and toaster on the exported map. Separate audits checked 904 exact-stroke schedules and 908 landmark locations |
| Career, economy and rush simulators | All four career strategies retired with five breakdowns in each. Balanced: 330 plays without videos, 292 with videos. Economy and Rush passed in the earlier staging 9 follow-up |
| Firestore rules emulator | 32 of 32 passed. Rules deployed by workflow run 49259078180 |
| Flutter screen render | Vietnamese first-stroke, bridge and rough-road lessons inspected at 854×404 logical pixels. Splash and career shop inspected in builds 38 and 37 |
| Native launch resources | Android resources compiled and linked with AAPT2. iOS storyboard centre constraints and three image scales checked |
| Latest staging build | 39 at `a97f8de` (#93). [Firebase APK](https://appdistribution.firebase.google.com/testerapps/1:257870871135:android:5ae5165fa4910d3d0079ea/releases/2pc3nr4vli418) · [Workflow](https://github.com/vientranquangminh/last-parcel/actions/runs/50114026380) |
| Physical Android device | Pending: watch a first-time player draw, release and re-grab on a phone, then use the bridge and fragile cargo examples. Live Play billing remains pending |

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
| #41 | Missing-star replay routes, labeled parcel statistics, overpass and bridge geometry, daily featured districts, and a Rush tour with a city change after each shift |
| #43–#45 | Landscape Trials, reload windows, faster travel, shortcut versus detour and the sixth level |
| #46, #48 | Building-anchored signs, 2D planning, grouped delivery results, timed gates and reaction animations |
| #47 | Competitive gameplay and monetization research and the Market Closing proposal |
| #50 | Street-length timing, rough-road slowdown, and Harbor curb and sign adjustments |
| #51, #53 | Receiving windows, express pickup, and cargo-pairing playtest levels |
| #52 | Stable 3D pinch focus and rebuilt Android map pack |
| #55 | Primary 45-level Trials campaign, route motion and optional rewarded hints |
| #57 | Trials Home and settings, warehouse return, landscape splash, and generated lot clearance |
| #59 | Trials-styled settings, aligned toolbar, and animated level-clear dialog |
| #61 | 3D level-clear popup, route that fades behind the van, and speed medals with personal best times |
| #63 | John's career story: stages, life goals, disasters, defenses, vans, debt and the 3D career UI |
| #65 | Road map level select, level briefing with insurance, drive fast-forward and tips |
| #64 | Story polish from the first playtest: prologue and cast, hidden disasters, vehicles, calmer motion, timeline |
| #67 | Three stars require every parcel on time and intact; recalibrated deadlines and verified routes by vehicle and disaster |
| #69 | Interactive first delivery, looping music, two-slot cargo, early timing pressure, and name-only destinations |
| #71 | Route forecasts, depot reordering, timing-based clears, and interaction sounds |
| #73 | Route drawing pilot in levels 3 and 6, with snapped road gestures and matching execution |
| #75 | Stable map view, forgiving road gestures, optional route connections, and a visible depot clock pause |
| #77 | Hold-to-draw full routes, automatic depot reloads, and visible wait reasons |
| #79 | Exact hand-drawn route geometry for both maps and restored automatic routing |
| #81 | Manual routing in levels 3–11, 3D playback with tips, and two new route challenges |
| #83 | Visible trip capacity and depot reloads, with manual results revealed in playback |
| #85 | Draw-only Career, larger generated layouts, cargo animation, clear curbs, rewarded hints, fleet setbacks and the Carrot Courier |
| #86 | Lower van and truck repair costs; career simulation now covers breakdowns and recovery videos |
| #87 | Animated carrot, frog, and toaster appearances with saved selection and unchanged vehicle performance |
| #89 | Aligned career header, visible level-select Shop entry, landscape catalog, and in-bounds current level marker |
| #91 | Centered splash with shared parcel artwork and ink background in Flutter and native launch screens |
| #93 | On-map first-stroke demo, replayable briefing rules based on level data, and more forgiving touch drawing |

Checkpoint schema is 8. The district gates are unchanged: Commercial from day 6 with 8 on-time deliveries, Industrial
from day 16 with 30.

## Staging 9 playtest follow-up

- Campaign results explain each missing star and can preload a replay route for the best attainable total. Stars earned
  on different attempts count together. The profit comparison is for the selected vehicle.
- Parcel cards put words next to the load, payout and due minute. New days rotate a featured offer among unlocked
  districts. The depot, built roads and unlocked areas stay in the same campaign town.
- The Godot map shows the park greenway as an overpass, trims bridge rails to the water, and draws stalls on market days
  and a barrier on closed roads. Courier motion and route paint follow the overpass.
- Rush starts in Home town, then goes to Harbor and Old town before revisiting cities. A winning shift can open the
  next city from the result and a failed shift shows how many points are needed. Existing best scores and unlocked
  levels are preserved.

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
- Records: best scores are kept locally in `rush_best_<id>`. A level opens after one star on the previous shift in the tour. Pre-tour unlocks are preserved locally.
- Cities: the Harbor and Old town graphs are `assets/delivery/harbor_graph.json` and `old_town_graph.json`.
  - Each has a `layout`: world positions, islands and lots.
  - The node ids start with `h_` and `o_`. Their names and landmark kinds are in `deliveryStopName` and
    `deliveryLandmark` (`delivery_map.dart`).
  - `rush_maps_test.dart` checks that every landmark has a lot and that every lot fits on its island.

## Delivery Trials

- The app opens `/trials` from the splash screen. A fresh install starts the first lesson directly. Returning players
  see the level list and their local best stars. The warehouse button returns to the existing campaign. On a phone,
  Trials requests landscape while active and restores portrait on exit. The layout also works in a tall window.
- The first six authored levels teach one delivery, choosing a load of two, a timed drawbridge, fragile cargo, a harbor run and
  Rush Hour. Rush Hour has five parcels, two urgent stops and a timed road closure. Travel time follows street length,
  with lower speed on rough streets. The clock runs at the same rate when carrying cargo or returning to the depot.
  It starts at first dispatch and keeps running while reloading.
- The HUD shows the number of on-time deliveries needed for each star. A star opens the next level and each replay
  starts with the same deadlines. Best stars are stored in `trial_stars_<level>`; campaign checkpoints are separate.
- The rough-road checkbox is replaced by a choice at the actual junction. The map previews the shortcut and paved
  detour, and the player sees the estimated time and fragile cargo risk. The gold-route tests leave four seconds per
  reload. The drawbridge still has a two-star route if the near order is served first.
- Trial streets remain orthogonal with a lower 3D camera, deeper terrain shading and visible rough-road detail. Parcel
  letters and short destination names remain on the map after delivery. The map layout is tested at 740 × 350.
- The 2D planning view shows road conditions and uses the same building positions as 3D. Each building has a compact
  sign and a walkway that follows the curb-to-entrance direction. The order panel groups pending and delivered
  parcels. Early, on-time, late and damaged deliveries use separate feedback. Rough streets shake the van, and a timed
  closure animates the road gate.

## Trials playtest levels

Levels 7–9 complete the training chapter and require every parcel on time. Best stars keep their existing keys. A player with an older clear can open the level after their highest recorded clear.

- **The Dock Window.** The pier accepts deliveries from 15s to 18s. Select both stops to compare handoff estimates, visit the market first, and check the recorded wait on the result.
- **Market Closing.** An express parcel becomes available at the depot at 8s. Queue it while the van is out, then pass through the depot to load it. Check that queueing still leaves the return decision with the player.
- **Split the Load.** The factory requires the rough shortcut to meet its deadline. Carry the clinic parcel on that trip and collect the fragile flowers on a paved trip. Try the shortcut and detour with flowers on board to see each cost.

## Generated campaign

- Levels 10–45 unlock sequentially across City Routes, Timed Streets and Expert Dispatch. The maps are derived from
  their level numbers, so a retry has the same roads, orders and time windows.
- The generator validates a three-star rehearsal with four seconds at the depot per reload. It also checks that
  deadline-first pairing fails with either junction choice. Higher chapters add parcels, closures and less spare time.
- The pre-dispatch preview draws both selected stops in order using an animated trace in Godot and the 2D view.
  Reduced motion shows the full route immediately.
- The results show a strategy cue after two consecutive misses. In generated stages, an Android rewarded test video
  can reveal the first trip in staging. A free reveal is available when video is unavailable. Hint claims and attempts
  persist locally.

## Trials home, settings and lot clearance

- The in-level Home button opens the Trials level list. Settings opens from the list or an active level.
  It includes language, the warehouse account backup, daily challenge reminders, and available privacy options.
- Warehouse mode opens from Trials settings. Its home control is available in the header and in loading or recovery views.
- The Android launch activity and the Flutter splash start in landscape. Trials keeps the same orientation across the
  splash transition. The warehouse requests portrait on phones.
- Generated building and depot lots sit clear of their roads. The truck stops at the connected curb.
  Open level 10 in 3D to check the market, pier and depot.

## Trials settings and clear results

- Settings shares the Trials palette, with grouped controls and a visible language selection. The gear sits with the
  right-aligned map and pause controls. The dialog is accessible during a run and pauses its clock.
- Earning a star opens the clear dialog once for that run. Stars enter in order with individual bursts, followed by the
  elapsed time and on-time count. The dialog supports replay, the next level, or closing to inspect the delivered orders.
- Reduced motion shows the final score immediately. Missed runs keep the inline outcome and hint flow.

## 3D clear popup, fading route and speed medals (#61)

- The clear popup is a raised slab with a gold ribbon title, a level pill and three painted 3D stars. Stars spin in on
  the same schedule as before, the middle one larger, with a rotating sunburst and a short confetti fall. Stats sit on
  embossed tiles and Retry and Next are chunky buttons with a ledge that sinks when pressed. It fits 760 × 350.
- The gold route trace fades out just behind the van as it drives the current street, in 3D and in the 2D view,
  instead of the whole street vanishing at the next junction.
- Each level has a speed-medal time from its validated plan (7s on level 1, 36–80s in the generated chapters). Delivering
  every parcel on time within it earns a bolt on the level card. The order panel shows the target and dims it once it is
  lost, and the popup shows the medal or the goal plus a "New best" badge when the full-clear time improves.
- Playtest: check that medal times feel reachable with shortcuts and quick reloads, and that the popup fits the phone.

## John's career story (#63)

Roadmap items S1 to S4 shipped together on `feature/career-story`:

- The career model, five stages, 15 life goals, disasters with forecasts, defenses, insurance, vans, debt and the
  capped rewarded videos (`careerBoost`). The numbers are in [the design doc](../docs/story-design.md).
- 180 story levels (171 generated) and endless Company levels; each disaster level has validated hazard variants.
- The career UI in the chunky 3D style: header, goals, prepare shop, story cards with typed-out dialogue, payout panel
  with count-up and stamps, aftermath with shaking portrait and stamped total, 3D level tiles, stage chips and dialogs.

Verified: `fvm flutter analyze` clean, 141 Flutter tests pass (career model, career flow, campaign validation of all
generated levels and hazard variants), `fvm dart run tool/simulate_career.dart` passes every balance target (balanced
finishes in about 300 plays, growth-only and defense-only later, videos at most 15% ahead). Screenshots of the list,
goals, prepare, story and aftermath were checked at 760×350. Not yet checked on a phone: play through the first
disaster (level 14 rain) on staging.

## Story polish from the first career playtest (#64)

The owner's notes on staging `52bd8ba` and what changed on `feature/story-polish`:

| Note | Change |
| --- | --- |
| The story before play is thin; nobody knows who John and Mai are | Eight-page prologue over drawn scenes, cast cards (John, Mai, Tuan, Harbor FM; Lan later), speaker roles on every story card, a cast button in the header |
| Popups bounce too much | `PopIn` and `Stamp` overshoot cut down; dialogs open with a fade, rise and slight scale instead of a spring |
| Disasters should not be announced | Only a vague rumour from a cast member three levels before; each disaster comes with a 60–80% chance; a popup reveals a strike or a false alarm when the level opens |
| The next goal shows one step at a time | By design in the header; the ❤ dialog is now a full life timeline with later stages as "???" |
| Exhaust puffs behind the vehicle | Puffs in the Godot map (`CPUParticles3D` "Exhaust") and on the 2D board |
| The story says scooter but the game shows a truck | `TrialVehicle`: rented scooter, own scooter, van, truck with their own speed and capacity, a garage dialog, matching 3D and 2D models |

Verified: analyze clean, 147 Flutter tests, both Godot suites, `tool/simulate_career.dart` passes (balanced 292 plays).
Screenshots checked at 760×350 and 390×800: prologue pages, cast, garage, goals timeline, prepare, strike and false
alarm. Not yet checked on a phone.

## Level select and waiting time (#65)

Owner's notes on staging `0f19246`: the level list looked cramped and not cute, insurance before a level was hard to
find (it was only in the shield dialog), and waiting while the vehicle drives was boring. Changes:

- `CareerRoad` replaces the grid: a winding road per stage with themed scenery, 3D stops, star pills, a "you are
  here" marker with John and his vehicle, a stage sign and a finish flag; horizontal in landscape, vertical in portrait.
- `CareerBriefingDialog` opens before every level (from the road, Play and Next): facts, star goals, vehicle with a
  garage shortcut, rumour, an insurance toggle and the prepare shop.
- A ×1/×2/×3 speed button on the map while driving (resets at forks) and tap-to-collect tip bubbles.

Verified: analyze clean, 148 Flutter tests, screenshots at 1280×606 and 390×800 (courier and carrier roads, briefing,
drive with a tip). Not yet checked on a phone.

## Map pinch verification

Pinches keep the map point under the midpoint of the two fingers. The remaining finger starts a fresh drag threshold
when the other finger lifts. Both Godot suites passed on 4.5.1 and the Android pack was re-exported in
[run 49434037822](https://github.com/vientranquangminh/last-parcel/actions/runs/49434037822). Verify the pinch and
release on a phone in Trials 3D.

## Roadmap

Status values: planned, in progress (branch), done (PR).

| # | Item | Status |
| --- | --- | --- |
| S0 | Direction doc, shared roadmap and tracker rules | done (#62) |
| S1 | Career model: stages, life goals, pay, business income, debt, saves, `tool/simulate_career.dart` | done (#63) |
| S2 | Disasters in levels: rain, flood, storm, earthquake, heat; forecast, defenses, insurance, aftermath | done (#63) |
| S3 | Career UI: John's timeline header, goals, dialogue cards, prepare shop, payout with rewarded video | done (#63) |
| S4 | 180 story levels and endless Company mode after retirement | done (#63) |
| S5 | Staging playtest of the full story and balance tuning from the owner's notes | in progress: feedback addressed in #64, #65, #67, #69 and #71; awaiting the next device test |
| S6 | Weekly events in Company mode | planned |
| S7 | 3D look pass on the remaining screens. Next and most visible: the in-level HUD and order panel (still flat Material), the route-fork prompt and pause overlay; then settings, warehouse mode, Rush shifts | planned (next) |
| S8 | Godot disaster visuals: darker rain lighting, flood water, fallen trees, cracked bridges | planned |
| S9 | Story polish: prologue and cast, hidden disasters with rumours, vehicles with speed and capacity, calmer motion, life timeline, exhaust | done (#64) |
| S10 | Level select road map, pre-level briefing with insurance, fast-forward and tap-to-collect tips | done (#65) |
| S11 | More to do while driving: tips and customer moments drawn in the Godot scene at the vehicle, small events (a dog crossing, a shortcut sign) | planned |
| S12 | Header polish: labels or a first-time tooltip tour for the cast, garage, goals and prepare buttons; lighter locked stops on the road | planned |
| S13 | First-delivery walkthrough, background music, name-only destination signs and harder route decisions | done (#69) |
| S14 | Interaction sounds, route forecasts, and delivery contracts that require route planning | done (#71) |
| S15 | Draw-to-route pilot in levels 3 and 6, with touch snapping and shared route forecasts | done (#73) |
| S16 | Make the route planner easier to touch, keep the map view stable, and show when the depot clock is stopped | done (#75) |
| S17 | Plan full levels with a held stroke, reload at drawn depot visits, and show when a stopped courier will resume | done (#77) |
| S18 | Restore automatic routing and drive the exact hand-drawn street path in both map views | done (#79) |
| S19 | Make hand drawing the core in levels 3–11, move playback and tips to 3D after dispatch, and add verified toll and roadworks challenges | done (#81) |
| S20 | Extend hand drawing to later chapters with a verified schedule, wider maps, and dedicated drop-off lanes | done (#85) |
| S21 | Show trip capacity, depot reloads and load groups, and reveal manual delivery outcomes during playback | done (#83) |
| S22 | Draw-only Campaign, video hints, animated cargo and reloads, surprise fleet and weather setbacks, banner removal and Carrot Courier | done (#85–#87) |
| S23 | Add account-verified coin packs with idempotent grants, wallet recovery, and economy testing | planned |
| S24 | Expand Company maps with more intersections, new one-way or timed roads, and additional cargo while validating free three-star routes | planned |
| S25 | Add saved vehicle appearances, expressive novelty animations and staging previews with reduced-motion support | done (#87) |
| S26 | Align the responsive career header, surface the Shop on level select, and make the Shop a landscape screen in the Trials style | done (#89) |
| S27 | Center and simplify the landscape splash, using shared parcel artwork and the career palette on native and Flutter launches | done (#91) |
| S28 | Teach the first hand-drawn route with an on-map example, explain active conditions before departure, and make stroke recovery easier | done (#93) |

Scoring and solvability follow-up is done in #67. The fix comes from the level 6 device report. The rented scooter used to lower all three thresholds to
one on-time parcel. Three stars now require all parcels on time and intact. The current campaign has a tested perfect
rehearsal for every story level and vehicle, including all story disaster outcomes with and without defenses.
Analysis and 151 Flutter tests passed. An additional sweep played 4,744 Company configurations across levels 181–1000. The
level 96 and 150 heat-wave schedules previously asked for a bakery delivery in five seconds with a drive longer than
six seconds. In build 25, replay level 6 with the rented scooter and check the briefing and result
at one and five on-time deliveries. Existing saves retain best stars and unlocked levels.

Build 26 adds the first-delivery guide and music. The guide stops the game clock at the first real coin and
shows the collected tip total before resuming. Level 2 now rewards using the Market receiving window. Oversized
orders take two slots and appear in 39 generated story levels as well as authored levels 2 and 8. The full Career
route checks passed, along with the sample of 4,744 playable Company configurations from levels 181–1000.

Build 27 adds projected delivery times, warnings, and the ability to reorder the load before dispatch.
Deadline-first replays failed levels 2–6 with every vehicle and all 171 generated story contracts with each scooter.
The vehicle and disaster solution checks and the 4,744 Company replays through level 1000 still passed.
The sound-effects switch is independent of background music. The four sound files were verified in the Android asset
bundle. Test actual playback and the revised early levels on the target phone.

Build 28 starts levels 3 and 6 in Draw route mode. Load the cargo, then drag along connected roads or tap
the highlighted points. Undo and Clear are available. The clock pauses while planning, and the Auto button
restores automatic routing. Forecasts and driving use the same rules for closures and rough roads. The existing
renderer shows the driven route in 3D once dispatched.

Build 29 keeps the selected map view and board size steady between planning and driving. At the depot, the clock
shows its paused state in both routing modes. Players can now tap lit road segments, trace them with a drag, or use
**Connect to** for the next loaded destination. The suggestion extends the current draft. The dispatch forecast and
the actual drive still follow the selected roads.

Build 30 replaces the route-assist controls in levels 3 and 6 with a held stroke. Draw the whole level and pass
through the depot as necessary to reload, then dispatch once. The courier resumes automatically after a closure or
receiving wait. The four vehicles each have a tested three-star medal route in both levels. The florist in level 6
has until second 53 in the drawing pilot.

Build 31 keeps the drawn coordinates in levels 3 and 6. The vehicle follows the stroke through deliberate
bends and reversals and continues to the last point after the final delivery. The player can switch to automatic
routing before dispatch. Both views use the same geometry, and leaving the road keeps the draft at its last
valid point.

Build 32 promotes 2D hand drawing to the default in levels 3–11, with optional 3D preview and automatic 3D playback
at dispatch. Road-edge clipping keeps the valid stroke, curb dots mark drop-offs, and the plan shows road schedules.
Canal Pass offers a four-coin pass for the upper bridge and a free lower crossing. Hillside Works combines two timed
closures with bulky and fragile cargo. All four vehicles earned three stars on a free route in each manual level.

Build 33 shows used slots on the current drawn trip and highlights the depot when remaining orders cannot fit.
Visiting the depot on the drawn line starts the next load. The planner groups the drawn stops by trip; playback
shows which parcels are on board. Manual planning retains deadlines, restrictions and fees. Actual waits and
delivery results appear as the run plays.

Builds 34–36 extend manual route drawing to all 180 story levels and generated Company play. Level 2 is a short
check for a whole drawn run with a depot reload. The live counter follows the courier and the map highlights the depot
when the last parcel in the current load is delivered. Choose the stock vehicle, Carrot Courier, Pond Hopper, or Toast Express under
**Settings → Vehicle appearances** in staging. The selection changes the model and animation only. Watch a
test video after two missed clears to reveal the first trip. Chapter 1 introduces an owned-vehicle breakdown after
the first clear of level 12. The new recovery prices are in [the design document](../docs/story-design.md#money). All 50 sampled balanced
career seeds reached retirement without videos. Seven seeds exceeded the 15% video-advantage target, so
the economy still needs device data and wider sampling before adding coin packs.

Build 37 puts **Shop** beside the level-select career controls. Phones stay in landscape as the player opens the
shop from the career. The catalog separates vehicle appearances and extras into raised cards, using renders of the
in-game models. The current stop's name, portrait and vehicle badge stay inside the road viewport.

Build 38 uses the in-game parcel and cream wordmark over the campaign ink background. The lockup stays centered
with landscape system insets, and the Flutter hold lasts 800 ms. The native Android and iOS launch screens use
the same parcel and ink color.

Build 39 shows a finger demonstration on level 1. Players can replay it with **How to play** from Settings.
Level briefings include **Watch examples** and the planner has a rulebook button. Try level 2 for vehicle capacity
and timed receivers, level 3 for the bridge, and level 4 for fragile cargo. The current level determines what the
client shows for closures, release times, capacity, fees and weather. On a phone, check that lifting and grabbing
the end dot again continues the same plan, and that a tight turn can stay inside its connected roads.

Other open work, not part of the story roadmap yet:

1. Measure campaign pacing and hints. Follow the [test notes](../docs/delivery-trials-research.md#what-to-measure).
2. **Anti-cheat** for leaderboard scores through Cloud Functions. This needs the Firebase Blaze plan; the owner has not
   upgraded yet.
3. **Google sign-in** and **Analytics**. The owner postponed both ("làm sau").
4. Deleting an account does not yet remove its `daily/*/scores/{uid}` leaderboard entries.
5. Release milestones M1–M4 in issue #22: device validation, saves and monetization QA, closed test.
