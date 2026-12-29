# 0004. Config drift is a table; `update` applies it at the user's request

Status: Accepted, 2026-10-09, MIN-100.

## Context

When a config key moves, nothing told the user except the one verb that read
it. `[mining.recurrence] reindex_timeout` became `[reindex] timeout`, and the
only warning was hand-written in two verbs (`mine` and `reindex`). Doctor said
nothing and so did `update`. The config seam in `internal/config` is
read-only by construction, and `update`'s closing line disowns machine config.
Both hold for a reason: a config managed by a dotfile tool goes quietly stale
if something else rewrites it behind its back.

## Decision

One table in `internal/config/drift.go` declares every moved key, removed key,
and introduced key (path, default, since). `DetectDrift` is a pure function
over the file's bytes, and the config package still never writes to disk.

- **Doctor** (`internal/doctor/configdrift.go`) warns on moved and removed
  keys, naming the exact edit, with the repair `edit mindmeld.toml by hand, or
  run 'mindmeld update --config'`. The `update --config` clause is dropped when
  the rewriter would refuse that drift. Unset introduced keys get one
  informational OK line with their defaults, not a warning: an unset optional
  key with a sane default isn't a fault.
- **`update`** (`internal/update/configdrift.go`) always prints the same alerts.
  `update --config` applies moved and removed edits as a line-level rewrite
  that keeps comments and ordering. It writes a `*.pre-mindmeld-<ts>` backup
  first, honors `--dry-run`, checks the rewrite re-parses and no longer trips
  the drift it fixed, then replaces the file atomically at its symlink target.
  The closing line claims `mindmeld.toml` only when something was written.
- **Introduced keys are never written.** A written default pins today's value,
  so a later improved default would never reach the user.
- **Refusals are per drift, never guessed.** `ApplyDrift` handles the simple
  shape (a `[table]` header plus a `key = value` line); anything it can't prove
  safe, and any config the owner can't write (mode without the owner write
  bit), keeps its alert with "edit by hand".
- `mine` and `reindex` route their moved-key warning through the same table
  (`config.MoveMessage`), message strings unchanged.

## Consequences

- A future key move is one table row, and doctor, update, mine and reindex all
  alert on it.
- Rows must stay in step with the docs: every `To` and introduced path is
  documented in `docs/config.md`, and no moved or removed path appears in
  `mindmeld.toml.example`.
- `update` now converges the instance instead of only reinstalling: its order
  is scaffold, adapter install, guide and adapter notes, hot cache, qmd
  collection registration (never an embed, so a new collection prints
  `run 'mindmeld reindex'`), bases and templates, then config drift. Unlike
  `init`, `update` doesn't fall back to an unserialized index when the qmd lock
  identity won't resolve: registration is a refresh, so it is skipped out loud
  rather than racing a concurrent reindex. A KB root that doesn't exist skips
  the KB steps with a pointer to `init`; the adapter install and the drift
  check still run.
- Writing new defaults could arrive later behind its own flag.
