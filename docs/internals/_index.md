# Module docs

This is the map `internal/codedocs`'s D1/D3 checks read: every module under
`internal/` and `cmd/` is either documented here (with its own page, or rolled up
into a covering one) or declared exempt, with a reason. A module in neither table
is what D1 exists to catch.

The frontmatter above is this repo's own gate configuration, not a person's
writing preference — `internal/codedocs`'s `Run` reads `roots`, `placement`, and
`verbosity` from here directly, never from a KB, so a contributor with no KB
checked out still gets the gate their maintainer configured. `placement: inline`
and `verbosity: verbose` describe this repo's actual, current state: reasoning
lives at the symbol, and D5 is off under both conditions independently
(inline placement, and verbose verbosity) — restating both is deliberate, not
redundant, since either one can change without the other.

Under `placement: inline` a module needs a page only when its design outgrows its own
comments; the modules under Exempt explain themselves at the symbol.

`enforce: true` makes a finding fail `make lint`. A source comment may cite a page
here or in `docs/decisions/` by path, never a session's planning document, which
isn't in the repository; `tests/unit/codedocs/citations_test.go` holds that line.

## Documented

| Module | Doc | Also covers |
|---|---|---|
| `internal/adapters` | `adapters.md` | |
| `internal/chunk` | `chunk.md` | |
| `internal/codedocs` | `codedocs.md` | |
| `internal/hot` | `hot.md` | |
| `internal/ritual` | `ritual.md` | |
| `internal/schedule` | `schedule.md` | |

## Exempt

| Module | Why |
|---|---|
| `cmd/mindmeld` | documented at the symbol |
| `internal/assets` | documented at the symbol |
| `internal/buildinfo` | documented at the symbol |
| `internal/config` | documented at the symbol |
| `internal/docs` | documented at the symbol |
| `internal/doctor` | documented at the symbol |
| `internal/dossiermove` | documented at the symbol |
| `internal/dossierroot` | documented at the symbol |
| `internal/flock` | documented at the symbol |
| `internal/frontmatter` | documented at the symbol |
| `internal/host` | documented at the symbol |
| `internal/index` | documented at the symbol |
| `internal/index/qmd` | documented at the symbol |
| `internal/initrun` | documented at the symbol |
| `internal/kbpath` | documented at the symbol |
| `internal/lint` | documented at the symbol |
| `internal/mcp` | documented at the symbol |
| `internal/mining` | documented at the symbol |
| `internal/mining/extract/agent` | documented at the symbol |
| `internal/mining/extract/local` | documented at the symbol |
| `internal/mining/similar/qmd` | documented at the symbol |
| `internal/mining/source/archive` | documented at the symbol |
| `internal/mining/source/claudecode` | documented at the symbol |
| `internal/mining/sweep` | documented at the symbol |
| `internal/qmdlock` | documented at the symbol |
| `internal/recall` | documented at the symbol |
| `internal/reindex` | documented at the symbol |
| `internal/report` | documented at the symbol |
| `internal/store` | documented at the symbol |
| `internal/store/fs` | documented at the symbol |
| `internal/sync` | documented at the symbol |
| `internal/ticket` | documented at the symbol |
| `internal/tui` | documented at the symbol |
| `internal/uninstall` | documented at the symbol |
| `internal/update` | documented at the symbol |
