# Delivery Trials design and monetization research

Reviewed the official storefront descriptions, expansion listings, and gameplay screenshots available on 2026-12-14. These are design references and sales models. Retention, conversion, and revenue for Last Parcel remain unmeasured.

## What the references do

| Game | Design and interface | Storefront model |
| --- | --- | --- |
| Overcooked! 2 and All You Can Eat | Gameplay screenshots show the live order tickets grouped along one edge, with score and time kept in opposite corners. The kitchen stays visible when platforms move or new routes open. The remaster offers scalable UI, practice, and an assist mode with longer deadlines. | The paid base game has separate expansions and a season pass. Carnival of Chaos adds combo orders and a new kitchen mechanic. [Overcooked! 2](https://store.steampowered.com/app/728880/Overcooked_2/) · [All You Can Eat](https://store.steampowered.com/app/1243830/Overcooked_All_You_Can_Eat/) · [Carnival of Chaos](https://store.steampowered.com/app/1138400/Overcooked_2__Carnival_of_Chaos/) · [Season Pass](https://store.steampowered.com/app/1067770/Overcooked_2__Season_Pass/) |
| Moving Out and Moving Out 2 | Moving Out 2 shows a compact item counter and clock in the same corner. The room, obstacles and truck take the rest of the frame. Physics makes the consequence of a shortcut visible. Jobs vary the layout and constraints, and an assist mode is available. | The original is a paid base game. Movers in Paradise adds 24 tropical and arcade levels. The sequel also sells optional characters. [Moving Out](https://store.steampowered.com/app/996770/Moving_Out/) · [Moving Out 2](https://store.steampowered.com/app/1641700/Moving_Out_2/) · [Movers in Paradise](https://store.steampowered.com/app/1464740/Moving_Out__Movers_in_Paradise/) · [Character add-on](https://store.steampowered.com/app/2410580/Moving_Out_2__FARTastic_Four_DLC/) |
| Unrailed! | Short objectives sit at the edge of the playfield. The moving train gives the team a visible clock and terrain creates a bottleneck players can anticipate. Keeping a single train moving also provides one clear test of the team's plan. | Paid base game. [Unrailed!](https://store.steampowered.com/app/1016920/Unrailed/) |
| Good Pizza, Great Pizza | A readable order leads to a small task, a customer response, and a shop upgrade. A mobile session gives players a reason to use their earnings on the next task. | Free download with in-app purchases. The US App Store lists virtual currency and decoration bundles. [App Store](https://apps.apple.com/us/app/good-pizza-great-pizza/id911121200) |

## Market Closing playtest brief

Build one original test level called **Market Closing**, using the existing van, map, 2D plan, and star result. Give the player a normal order and a fragile order to plan around. Show an upcoming express pickup on the order edge several seconds before it opens. While the van is on the road, let the player queue that pickup for the next depot visit or keep the current route. The new choice is whether the detour and return are worth the express window. A short gate schedule makes the choice visible on the map. The exact jobs, timer, and gold thresholds should be tuned on an Android phone, with slack for reading and tapping.

Keep the map as the largest visual element. Place the clock and progress together in the header, emphasize at most the two jobs that require the next decision, and give an upcoming job a quieter preview. Use signs anchored to buildings and consistent colors for the map, next job, and completion result. The route line, warning gate, and vehicle should remain visible during feedback. Keep the recent delivery result directly below the live queue with a distinct badge, and retain access to the full delivery history.

Compare one clear route, one timed express route, and one poor but understandable route. Check the three tactics with the same seed. In unprompted phone sessions, observe whether players can identify the next action, explain the risk before tapping, explain a missed star, and voluntarily retry. Use repeat attempts and return sessions to judge replayability before extending the mode.

## Monetization hypotheses

- A themed level pack is the first purchase candidate after repeat play has been demonstrated. Selling more distinct delivery situations follows the model of the paid Moving Out and Overcooked expansions. A pack can introduce a new route constraint and several playable stages. Evaluate it separately from the difficulty or results of the free Trials.
- Use the existing opt-in rewarded offer at a natural stopping point, such as a completed campaign shift, with the reward and consequence made explicit. Keep Trials retry and star scores tied to the player's route decisions. Preserve the existing supporter purchase and keep gameplay equipment earnable.
- Validate replayability with the free build first. Evaluate offer uptake, return sessions and the next voluntary retry as separate measures. The current staging release implements navigation and delivery feedback.

## Campaign difficulty and rewarded hints

The campaign keeps nine authored lessons and adds three chapters of twelve seeded levels. A seed is tied to the level number, so retrying or returning after reinstalling the same app version produces the same map. Map generation varies street lengths, side links, stop placement, and district art. Each chapter cycles through receiving windows, express pickups and cargo pairing.

| Chapter | Deliveries per level | New pressure |
| --- | --- | --- |
| Training | One to five | Authored lessons introduce the rules |
| City Routes | Four | Use the correct first trip and allow time to reload |
| Timed Streets | Five | Plan around a timed closure and tighter deadlines |
| Expert Dispatch | Six | Combine capacity, road conditions and longer closures with less spare time |

Difficulty increases by adding decisions and shrinking deadline slack relative to the demonstrated route. Each generated level must pass a rehearsal with four seconds to reload at the depot. The generator rejects layouts in which earliest-deadline pairs clear with either the safe or rough route choice. This is a constrained generate-and-test approach. A validated route proves solvability; only playtests establish whether its timing is fair for a player reading the interface on a phone. [Procedural Content Generation in Games, chapter 2](https://www.pcgbook.com/chapter02.pdf) · [Flow in Games](https://www.jenovachen.com/flowingames/p31-chen.pdf)

### Offer placement

- The first missed run shows its delivery outcomes and an immediate retry. After two consecutive misses, the result adds a free strategy cue and a button for the first trip. Training reveals that trip for free.
- In generated levels, show the clearly labeled one-ad option only when a rewarded video is ready. When video is unavailable, offer the same first-trip hint for free. Save a revealed trip across replays and restarts. The earned-reward callback is the only path that credits a watched video.
- The timer and the map remain clean during dispatch. A hint explains the first choice, and every stage remains solvable with its ordinary rules. AdMob requires clear disclosure, affirmative opt-in, and normal use after skipping or declining. Staging uses Google's Android test unit. Production requires `REWARDED_ADS=true`, a valid Android app ID, and a dedicated `ADMOB_TRIAL_HINT_UNIT`. [AdMob rewarded policies](https://support.google.com/admob/answer/7313578) · [Flutter rewarded ads](https://developers.google.com/admob/flutter/rewarded)

### What to measure

The two-miss threshold is a playtest hypothesis. Use the existing opted-in diagnostics to compare attempts to clear, immediate retry rate, success after receiving a hint, and departure from each stage. Review those alongside rewarded completion. When a stage shows a drop in retries, first check the map cues and replay timing with a player before making the stage harder or moving the ad earlier.
