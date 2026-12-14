# Compile Errors: The Registry

A fourteen-day records desk for iPhone and iPad. Native SwiftUI, no dependencies,
no network.

Each day a batch of broken compile records lands on the bench. Every record has
exactly three ways out:

- **ARCHIVE** — pays the full bounty, takes one shelf slot, stays visible to auditors.
- **SEAL** — pays the bounty plus one, takes no shelf space, but leaks back in two
  days at a higher severity.
- **ERASE** — pays nothing, frees the shelf, adds pollution that never comes off.

Budget pays payroll every night. Clerks cap how many records you can close in a
day; leftovers rot the archive. Hire a clerk or extend the shelf, then file the
day and live with the result. Fourteen days, then the final audit.

- Daily ledger seeded by the date (same intake for everyone that day)
- Desk run with a random seed for everything else
- Best audit score, run count and certified count kept on device

## Structure

```
Sources/Core   record model, dispositions, seeded generator, run engine, progress
Sources/UI     desk screen, record rows, meters, day report, ending overlay
Resources      app icon and asset catalog
docs           GitHub Pages landing, privacy, support
```

## Build

```
brew install xcodegen
xcodegen generate
xcodebuild -project Registry.xcodeproj -scheme Registry -sdk iphonesimulator build
```

CI: `.github/workflows/build.yml` compiles simulator and device targets;
`.github/workflows/shots.yml` captures store screenshots from the simulator.

Launch arguments used by the screenshot job: `--screen=home|desk|filed|report|audit`.
