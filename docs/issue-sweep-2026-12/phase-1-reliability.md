# Phase 1: Orbit operating standard (#1)

Meow has no SDK and no auth: plain URLSession with the anon key (`Network/MeowAPI.swift`).

## Criteria
- AC1 Queries bounded: `fetchRivalry` returns correct head-to-head counts without downloading an unbounded
  `meow_results` (server-side exact counts); `fetchPlayers` has a limit.
- AC2 No progress loss: `PlayerProfile.sync` never pushes when the fetch failed (transport, non-2xx, or decode);
  no row yet still pushes. `pushProgress` throws on non-2xx. Verify with a harness or injected failure.
- AC3 Single-flight sync: overlapping launch/foreground/identity calls do not run duplicate fetch+push, and a
  result for a previous player is never merged after the identity changes.
- AC4 Failures are visible: every write in `MeowAPI` throws on non-2xx; rematch offer/accept failures and a
  player-list load failure (Settings, race lobby) show a message with retry. A failed win/loss claim is retried
  and, if still failing, says the server could not be reached; it must not claim the opponent solved it.
- AC5 Requests per cold launch and per foreground counted before and after (with and without a chosen player).

## Not applicable
Session validation (no session). GRANT (no migration in this phase).

## Constraints
Do not touch puzzle generation (race determinism).

## AC5 request counts
REST requests, counted from the code (not measured at runtime). Cold launch assumes the app-level
`scenePhase` `onChange` fires once on launch; it is the only launch trigger. Game Center not counted.

| Event | Player chosen | Before | After |
| :-- | :-- | :-- | :-- |
| Cold launch | no | 0 | 0 |
| Cold launch | yes | 2 (GET + POST `meow_progress`) | 2 |
| Foreground | no | 0 | 0 |
| Foreground | yes | 2 | 2 |

After the change overlapping syncs share one pair; one extra POST only if progress changes while a push
is out. Outside launch, the rivalry refresh after a race went from 1 GET to 2 HEAD (`count=exact`).

## Harness
`sh docs/issue-sweep-2026-12/harness/run.sh` (macOS, needs `swiftc`; expects `failures: 0`). It covers
the API and sync logic; `RaceStore` and view wiring are not covered.
