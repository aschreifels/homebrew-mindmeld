# 0002. The adapter authors the executor-class suggestion

Status: Accepted, 2026-10-09, MIN-100.

## Context

`checkExecutorClasses` in `internal/doctor/executor.go` warned on an unmapped
`[execution.classes]` entry with no repair at all. On a harness that runs
delegated work per child class, unmapped isn't free: the class runs on the
session's own model, so every mechanical chunk is billed at the orchestrator's
tier. The warning earned its place but wasn't actionable, even though the
adapter's `notes.md` already carries a worked mapping.

Shared doctor code can't name harness models. `[execution.classes]` values are
opaque to the engine by design. The precedent for this tension is
`host.Adapter.RegistrationHint`: the adapter authors the sentence, the step
relays it.

## Decision

`host.Adapter` gains a pure `SuggestedExecutors() map[string]string`
(`internal/host/registration.go`). The Claude Code adapter returns its
`notes.md` mapping (`internal/host/claudecode.go`); `MemAdapter` and test fakes
return nil. `checkExecutorClasses` takes the adapter (nil is fine) and gives
every unmapped line one shared repair built by `executorClassesRepair`, so
three unmapped classes collapse to one tail line.

A suggestion is used only when it isn't already taken, either by a mapped class
or by an earlier suggestion in the same repair, because adding it would
collapse two classes onto one executor. Classes with no usable suggestion are
pointed at the adapter's `notes.md`; mixed cases print the usable pairs first,
then the pointer.

`tests/unit/host/claudecode_test.go` pins the adapter's map against the toml
block in `adapters/claude-code/notes.md`, so neither can lead the other, the
same posture as config no-drift.

## Consequences

- One actionable tail line instead of three silent warnings.
- A second adapter declares its own roster, or nil and gets the notes pointer.
  No harness name appears in doctor.
- Doctor never writes `mindmeld.toml`; it stays a human-owned, machine-local file.
