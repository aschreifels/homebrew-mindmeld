# Decision records

Why the engine is shaped the way it is, written for people working on mindmeld
itself. Each record is immutable once accepted: if a decision changes, a new
record supersedes it and says so, and the old one stays as history. These pages
are not part of the user guide — like `docs/internals/`, the guide catalog
doesn't load them, so `init` and `update` never stamp them into a KB.

Records follow one shape: Status, Context, Decision, Consequences. Code is
referenced by repo-relative path.

| Record | Decision |
|---|---|
| [0001](0001-repair-names-what-runs-on-this-instance.md) | A doctor repair names the command that fixes this instance: `update` once initialized, `init` before |
| [0002](0002-adapter-authors-the-executor-suggestion.md) | The adapter authors the `[execution.classes]` suggestion; doctor relays it |
| [0003](0003-archive-staleness-honors-min-idle.md) | Archive staleness honors `[mining].min_idle`, so a warning's own repair can clear it |
| [0004](0004-config-drift-is-a-table-update-applies-at-their-behest.md) | Config drift is one table; `update --config` applies it only when asked |
| [0005](0005-store-strictness-is-chosen-per-caller.md) | The content store stays best-effort and link-following by default; the run journal and dossier reads opt into strict durability and no-follow |
| [0006](0006-existing-folders-keep-their-files-out-of-git.md) | An existing non-git folder is never swept into a commit; `init` asks before `git init`, `update` skips it |
| [0007](0007-scheduled-mining-is-opt-in-and-fills-only-the-queue.md) | Scheduled mining is opt-in, local-model only, and fills only the review queue |
