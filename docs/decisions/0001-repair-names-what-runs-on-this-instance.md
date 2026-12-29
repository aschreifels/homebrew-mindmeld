# 0001. A repair names what to run on this instance

Status: Accepted, 2026-10-09, MIN-100.

Symbol names below track later renames in the code; the decision is unchanged.

## Context

Every doctor check declares its own repair, so the vocabulary lives in
`internal/doctor/repair.go` rather than in the renderer. The trouble was which
command each check picked. The adapter-install checks (skills, the pulse hook,
the settings hook, the CLAUDE.md shim) said `init`, but `update` runs the exact
same step (`AdapterPlan.Reinstall` in `internal/initrun/adapterselection.go`).
The stamped-content checks (guide, adapter notes, manifest, MCP) said `update`,
and some typed it inline without quotes, so the exact-string dedup in
`report.Recorder.Summary()` couldn't collapse them. On an initialized instance
the tail listed `init` and `update` side by side and left the reader to work out
that one implies the other.

## Decision

A fix that both commands perform resolves against instance state when doctor
runs: initialized means `update`, otherwise `init`. "Initialized" is the two
preconditions `update` itself can't run without: the config loads and the KB
root validates. It is deliberately not a stat of `mindmeld.toml`, so a
`MINDMELD_KB`-only or legacy `spawn.toml` instance counts.

`repairAdapterReinstall` in `internal/doctor/repair.go` returns the string,
and `Run` in `internal/doctor/doctor.go` computes it once per walk (and once
per selected adapter) so every line in that scope quotes the same string.
Fixes only `init` performs (config, KB root, scaffold, qmd index, owner) keep
`repairInit`: `update` skips the index step on purpose, so pointing at it there
would send the reader to a command that can't fix the problem. Every repair
string routes through a constant or function in `repair.go`, never an inline
literal.

## Consequences

- The tail on an initialized instance with only reinstall-class drift collapses
  to one line, `run 'mindmeld update'`.
- `init` still appears next to `update` when a genuinely init-only fix is also
  in play (a missing qmd collection). Two commands doing two things is honest.
- A skill or hook installed as a real path gets `realPathRepair`
  (`internal/doctor/skills.go`), which mentions `--copy` so a copy install
  stays a copy.
- A future check that `update` can't perform declares `repairInit` explicitly.
