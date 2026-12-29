# 0003. Archive staleness honors `min_idle`

Status: Accepted, 2026-10-09, MIN-100.

## Context

`checkArchive` in `internal/doctor/archive.go` warned whenever any live
session's mtime was newer than the sweep stamp. The session running `doctor`
is always one of those, since it wrote a line a second ago. So right after
`mindmeld mine archive` succeeded, `mindmeld doctor` reported the archive as
behind, and the repair it named couldn't clear it while the asking session
stayed open. A warning its own repair can't clear is a false positive, and it
teaches the reader to ignore the line on the day it's real.

The engine already defines "still live": `[mining].min_idle` (default 30m).
The miner skips sessions quieter than that, so doctor should hold them to the
same bar.

## Decision

A session newer than the stamp counts as missed only once it has been quiet for
at least `min_idle`. Newer-but-active sessions are expected, since the next
sweep (SessionStart, wrap, or `mine run`) takes them, and they ride the OK line
as a count instead of raising a warning. `min_idle = "0"` turns the grace off
and restores the old behavior exactly. The never-swept error case is untouched.

`checkArchive` takes `minIdle` and `now` as parameters, so the boundary is
unit-testable without sleeping. `min_idle` isn't re-parsed in doctor:
`cmd/mindmeld/doctor.go` reads it from `resolveMiningConfig` in
`cmd/mindmeld/mine.go`, the resolver `mine` already uses, and hands it to
`internal/doctor` through `doctor.Paths.MinIdle`. Doctor and mine can't
disagree about the default (30m) or what an invalid value falls back to.

## Consequences

- The warning fires only when a sweep genuinely missed something, and
  `mine archive` clears it.
- A session that goes idle with no following session start shows as missed
  after `min_idle`. That is honest: it isn't archived, and the repair works.
- The idle bar lives in one place; changing what "still live" means changes it
  for the miner and doctor together.
