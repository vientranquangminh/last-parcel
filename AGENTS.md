# Last Parcel

## Start with the progress tracker

Read the [Last Parcel progress tracker](https://github.com/vientranquangminh/last-parcel/issues/22), open pull requests, and the latest user direction before picking up work. The issue holds product decisions, active priorities, acceptance checks, and the most recent verified staging build.

[.agents/PROGRESS.md](.agents/PROGRESS.md) is a snapshot of the same state in the repository: the shipped features, the last verified checks and staging build, the owner's working rules, and the open work. Update it together with the tracker when you hand off.

Record the work item you are taking, a way to identify your session, and its branch or PR in the tracker so another agent can see your scope. Keep parallel work in distinct areas and coordinate shared files or behavior before editing. At handoff, record what changed, the PR, the tests actually run, and anything still awaiting device verification.

## Work in the existing app

See [CLAUDE.md](CLAUDE.md), [.agents/INSTRUCTIONS.md](.agents/INSTRUCTIONS.md), and [.agents/CONTEXT.md](.agents/CONTEXT.md) for repository conventions.

Flutter owns the campaign state, route planning, saves, store, and rewarded ads. Godot renders the map within the same Android app. Changes to the campaign scene or its shared art require regenerating the packaged map using the [Godot export instructions](prototypes/godot-city/README.md).

Use descriptive branches and PRs targeting `main`. Use the repository owner's configured commit identity and keep merged branches for the owner. After each game update merges, fast-forward `staging` to `main`, verify the Firebase App Distribution build and record its tester link. A handoff that only records a completed release does not need another Android build.
