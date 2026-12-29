# Configuration

mindmeld's repo is laid out as one top-level directory per engine organ —
`bin/`, `skills/`, `hooks/`, `templates/`, `bases/`, `kb-scaffold/`, `docs/` —
so the tree itself documents what the engine ships. This doc is the schema
authority for the one piece of that layout every organ reads before it does
anything else: `mindmeld.toml`. If a key exists in `mindmeld.toml.example`,
it's documented here; if it's documented here, it exists in the example.
Neither file is allowed to drift ahead of the other.

## Resolution order

mindmeld resolves configuration in this order, highest precedence first:

1. **Environment variables**, set per-key by the consumer reading them (for
   example `MINDMELD_KB`, the override for `[kb].root`).
2. **`mindmeld.toml`**, found at `$XDG_CONFIG_HOME/ai/mindmeld.toml`, falling
   back to `~/.config/ai/mindmeld.toml` when `$XDG_CONFIG_HOME` is unset.
3. **Legacy `spawn.toml`**, read from the same directory when no
   `mindmeld.toml` exists yet — the pre-rename config file name.
4. **Nothing.** There is no hardcoded fallback path. A key nobody set
   degrades silently: the consumer that needed it declines gracefully rather
   than guessing a location.

`~` expansion is the *consumer's* job, not the file's — `mindmeld.toml`
stores tildes verbatim, and whatever reads a path expands it at the point of
use.

## Config vs KB — the delineation

mindmeld splits state across two places, and one question decides which one
any given piece of state belongs in — **would this be true on your other
machine?** If yes, it's KB. If no, it's config.

| | `mindmeld.toml` | the KB (`{kb.root}`) |
| --- | --- | --- |
| **Holds** | where things are and how this box behaves | what you think and how you work |
| **Scope** | one machine | one person, every machine |
| **Synced** | no — deliberately machine-local | yes — git-committed with the mind |
| **Shape** | scalars and paths | markdown and structure |
| **Examples** | `kb.root`, `install.adapter`, `adapters.claude-code.install.skills_dir`, `install.hooks`, `review.command`, `defaults.worktree_dir` | `templates/`, `skills/<skill>/overlays/`, tickets, patterns, voice |
| **Reader** | the Go organs (`internal/config`) | the skills, at resolution time |

Three corollaries settle the cases people actually hit:

1. **`[kb] root` is the bridge, and the only one.** Config says *where* the
   mind lives; everything downstream of that path is the KB's business. A
   second config key pointing into the KB (`instance_dir`, `overlays_dir`, …)
   would reopen the same fork this rule closes — don't add one.
2. **A path is config; a policy is KB.** `worktree_dir` is config — this
   box's disk layout. "In these repos, migrations need a rollback note" is
   KB — true wherever you work.
3. **The portability test.** If a machine can't be recreated from
   `dotfile-manager apply` + `git clone <kb>` + `mindmeld init`, something is
   in the wrong place. That triple is why the instance ring (below) can't
   live beside the config: config is the one thing not synced.

Per-*repo* policy is deliberately not the instance ring's job — a repo's own
`AGENTS.md` already carries it, and a person-owned overlay's `applies_when:`
frontmatter is how it targets a repo. There's no third ring for repos.

**Worked example: the code-docs policy.** `placement` and `verbosity` — where an
agent's reasoning goes and how much of it gets written — answer "how should code get
documented," which is true on every machine a person works from, so they live at
`{kb.root}/policy/code-docs.md`, not a `[docs]` table in `mindmeld.toml`. The gate that
*enforces* something else entirely — `roots`, `max_comment_lines`, `enforce` — stayed
in the repo, at `docs/internals/_index.md`'s frontmatter, because a contributor who
clones mindmeld with no KB still has to be able to run `make lint`. Neither half added
a `mindmeld.toml` key. And `{kb.root}/policy/` isn't a second bridge into the KB — it's
derived from `[kb] root` the same way `wiki/_hot.md` and `skills/` already are, so
corollary 1 holds without an exception.

## `[kb]`

The knowledge base itself — the one thing every other table exists to serve.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `root` | path | **required** | none | every skill, hook, and script that touches the KB (spawn-session, wrap-session, kb-ticket, voice-distill, the pulse hook, qmd) |
| `owner` | string | **required** | none | anything resolving the identity home, `{kb.root}/people/{owner}/` — voice.md and the voice/ corpus |
| `remote_url` | string (git URL) | optional | none — unset means "not configured" | `init`, read on the ACQUIRE path only: clones from it when `root` is absent, falling back to `git init` exactly as today when unset. mindmeld never pushes to it — pushing is `mindmeld sync`'s job, against whatever `[sync].remote` resolves to |

`root` is the vault/store root: `tickets/`, `templates/`, and everything else
in "The KB instance" below live under it. It's the one value with its own
environment override (`MINDMELD_KB`) per the resolution order above.

`owner` is different in kind from every other key in this file — it isn't a
fact about the machine, it's a pointer into shared KB content. It has to
resolve to the same `people/{owner}/` directory on every machine that clones
this KB, or the identity splits: voice captures land in two places,
`voice.md` stops resolving from the one a session actually reads, and
nothing errors, because a directory existing was never the question.

`init` resolves it in this order: the config value, then the KB's own
identity home, then the OS username. A machine cloning a KB that already has
an identity adopts that identity rather than scaffolding a second one under
whatever this machine's username happens to be. An identity home is a
*non-empty* directory under `people/` — an empty one is exactly what a
mis-slugged `init` run leaves behind, so it doesn't count as an identity,
and a later run can still adopt the real one instead of reporting a
collision it caused itself.

`remote_url` is deliberately not named `remote`: `[sync].remote` one table
away is a remote *name* defaulting to `"origin"`, and two identically spelled
keys meaning different kinds of thing — a URL here, a name there — is a
footgun. `remote_url` is only ever read, never written: `init` clones from it
when `root` doesn't exist yet, and nothing in mindmeld pushes to it.

## `[defaults]`

Shared conventions for session-opening tooling (spawn-session and friends).

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `branch_prefix` | string | **required** | none | spawn-session, for every branch name it cuts |
| `base_branch` | string | optional | `"main"` | spawn-session (branch point), wrap-session (merge-back check) |
| `worktree_dir` | path | optional | none | spawn-session, when creating a new worktree; `init`/`update` also allow it in Claude Code's settings, see below |
| `dossier_dir` | path | optional | none | spawn-session, when creating a session's plan dossier |
| `dossier_archive_dir` | path | optional | `<dossier_dir>-archive`, a sibling of the resolved dossier root | `ritual.archive` (the mcp plane), as the root a wrapped dossier is moved to |
| `projects_dir` | path | optional | none | spawn-session, to target the durable main checkout (e.g. editor-open links in dossier docs) |

With the `claude-code` adapter, `init` and `update` add `worktree_dir` to
`permissions.additionalDirectories` in `~/.claude/settings.json`, so a session can
`cd` into a worktree it just created. That also lets Claude Code read the files under
it without prompting. The write follows `[install].hooks` (`print` shows the line to
add, `off` writes nothing), backs the file up first and never removes an entry. A
relative path, `/`, HOME, or a directory containing HOME is never allowed. Where the
entry can't be there, the adapter manifest is stamped `follow: user` and you move the
session yourself.

`worktree_dir`, `dossier_dir`, and `projects_dir` have no engine-level fallback
— when omitted, the skill that needs one applies its own built-in convention
rather than assuming a path. `dossier_archive_dir` is the one exception: since
archival moved from a skill's shell recipe into the `ritual.archive` plane verb
(`internal/mcp`), the engine itself now applies the fallback — a sibling of
`dossier_dir`'s RESOLVED root directory (`~/dossiers-archive` alongside
`~/dossiers`), never of the configured spelling — rather than leaving it to
prose. A `dossier_dir` that is itself a symlink alias gets its default archive
sibling next to where runs actually live, not next to the alias. The sibling
relationship is deliberate, not incidental: a
wrapped dossier has to land somewhere the engine's journal discovery —
confined to `dossier_dir` alone — structurally cannot see, so a subdirectory of
`dossier_dir` was never an option, and `ritual.archive` refuses outright
(`archive_root_overlap`) rather than accept a configured or defaulted archive
root that overlaps `dossier_dir` in either direction. See
`docs/internals/ritual.md` for why that separation is what makes archival
release a run's (project, branch) coordinate for reuse, and
`docs/commands/mcp.md`'s `ritual.archive` entry for the verb itself.

Keep `dossier_dir` on a local disk. A ritual step is reported as saved only once
its directory is proven written, so a network mount that can't sync directories
makes every ritual fail with a sync error. Symlinks inside `dossier_dir` aren't
followed; `dossier_dir` itself can be one.

## `[project_management]`

Which ticket backend a session's spawn/wrap ritual talks to.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `provider` | enum: `kb` \| `linear` \| `notion` \| `jira` \| `none` | optional | `"kb"` | spawn-session and wrap-session, to pick the ticket backend; the `kb` default needs no external tracker connector, but does need mindmeld's own MCP plane — see [`[install] mcp`](#install) |
| `default_project` | string | optional | `""` | spawn-session's `--draft` flow, only when `provider` is an MCP provider (`linear`/`notion`/`jira`) |

Every key in this table is optional — an omitted `[project_management]`
table means `provider` defaults to `"kb"`, the zero-config, batteries-included
path: KB-native tickets, no external tracker connector required — mindmeld's
own MCP plane still has to be reachable, per `[install] mcp` above.

### `[project_management.prompts]`

An optional sub-table overriding the skills' default ritual prompts. Omit any
key (or the whole table) to use the skill's built-in prompt.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `fetch` | string (template) | optional | the skill's built-in prompt | spawn-session, how it reads a passed ticket |
| `create` | string (template) | optional | the skill's built-in prompt | spawn-session, how it drafts a `--draft` ticket |
| `finalize` | string (template) | optional | the skill's built-in prompt | wrap-session, how it closes the ticket out |

## `[review]`

Optional review hand-off during the pause ritual — how spawn-session offers
to open the plan or dossier for a human look before execution starts, and
renders code-ref links in the right flavor while planning.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `command` | string (template) | optional | `""` | spawn-session, e.g. `open 'obsidian://open?path={plan}'` or `zed {dossier}` |
| `flavor` | enum: `"obsidian"` \| unset | optional | `""` | spawn-session, to pick which template variables `command` can use |
| `vault` | string | optional | `""` | spawn-session, when `flavor = "obsidian"` |
| `editor` | string | optional | `""` | spawn-session, as the editor-open command template (e.g. `zed {file}:{line}`) used to make dossier code-refs clickable into the main checkout — mirrored as an Obsidian Shell Commands command whose generated id goes in `editor_open_command_id` |
| `editor_open_command_id` | string | optional | `""` | spawn-session, to drive code-ref links during planning |

Every key in this table is optional — an empty `[review]` table (or the
whole section omitted) just means spawn-session skips the hand-off step.

## `[install]`

The adapter seam: which host tooling `mindmeld init`, `mindmeld update`, and
`mindmeld doctor` manage, and the default for an unbound command. Supported
names are `claude-code` and `oh-my-pi`; an empty default selects `claude-code`,
never autodetection. A targeted `--adapter` action does not change that default.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `adapter` | string | optional | `"claude-code"` | default harness for unbound CLI commands and MCP processes |
| `adapters` | array of strings | optional | configured `adapter` (or `"claude-code"`) | `init`/`update`/`doctor`; managed install set, e.g. `["claude-code", "oh-my-pi"]`. Names must be supported and unique; an omitted or empty list uses the default harness |
| `hooks` | enum: `auto` \| `print` \| `off` | optional | `"auto"` | shared install default; `auto` wires the native pulse hook/extension with backups; `print` emits manual instructions only; `off` skips wiring |
| `mcp` | enum: `auto` \| `print` \| `off` | optional | `"auto"` | shared install default; `auto` registers an explicitly harness-bound stdio control plane (asking first when a human is present); `print` emits manual registration instructions only; `off` skips registration |

Hooks and MCP have shared defaults; each harness may override them below.
An omitted override inherits the shared value; an explicitly empty override
requests `auto`. `print` and `off` do not remove previous wiring.
Skills paths are always harness-specific: an omitted or empty `skills_dir`
selects that harness's native directory, never another harness's path.
`skills_dir` affects only skills, not hook, extension, or MCP configuration
paths. Both harnesses share the same KB, journals, portable routing policy,
and qmd semantic recall.
For setup, see [Adapters](adapters.md).

Per-adapter `skills_dir` overrides accept an absolute path or a leading `~/`,
expanded against HOME only when the layout is used. The config file keeps the
original portable value; init/update never write the expanded path back.
Relative paths, including unexpanded shell-style `$HOME/...` strings, and
paths resolving to HOME itself (including `~` and `~/`) or to a directory above
it are rejected, symlinks and other aliases included, before
writes with a repair naming the per-adapter config key.

The obsolete shared `install.skills_dir` remains usable only by the resolved
configured default adapter until migration; adding a second managed adapter
does not make it inherit that path. Doctor and update warn without requiring
migration. Only `mindmeld update --config` moves the value to
`adapters.<resolved install.adapter>.install.skills_dir`, after a backup.
An omitted or empty `install.adapter` resolves to `claude-code`; the managed
list and targeted `--adapter` flag never decide the destination. An explicit
per-adapter value wins, including an empty value selecting the native default.
The move preserves the value's inline comment and neighboring comments,
leaves other adapters untouched, and is a no-op on subsequent runs.
`--config --dry-run` previews the migration without writing config or backups.

### `[adapters.claude-code.install]`

Claude Code's skills location and optional overrides of shared hooks/MCP defaults.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `skills_dir` | path | optional | native Claude Code skills directory | Claude Code installer; empty selects its native skills location |
| `hooks` | enum: `auto` \| `print` \| `off` | optional | inherit `install.hooks` | Claude Code installer; empty resolves to `auto` |
| `mcp` | enum: `auto` \| `print` \| `off` | optional | inherit `install.mcp` | Claude Code installer; registers `mindmeld mcp --adapter claude-code` |

### `[adapters.oh-my-pi.install]`

Oh My Pi's skills location and optional overrides of shared hooks/MCP defaults.
Defining this table does not add OMP to the managed set; set `install.adapters`
to manage both harnesses.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `skills_dir` | path | optional | native Oh My Pi skills directory | Oh My Pi installer; empty selects its native skills location |
| `hooks` | enum: `auto` \| `print` \| `off` | optional | inherit `install.hooks` | Oh My Pi installer; empty resolves to `auto` |
| `mcp` | enum: `auto` \| `print` \| `off` | optional | inherit `install.mcp` | Oh My Pi installer; registers `mindmeld mcp --adapter oh-my-pi` |

OMP's native MCP enablement remains authoritative. An effective
`mcpServers.mindmeld.enabled = false` or `disabledServers` opt-out is preserved
by `init` and `update`, even with `mcp = "auto"`; doctor warns that Mindmeld MCP
tools are unavailable in that harness rather than failing the instance. Re-enable
the server through OMP before asking Mindmeld to repair a stale registration.
This does not change Claude's registration or remove existing pulse wiring.

## `[mining]`
Transcript mining currently supports Claude Code only. Selecting `oh-my-pi` does
not enable OMP session archive or transcript ingestion; these mining settings
still describe the Claude archive/mining lane.


Tuning knobs for the session-mining organ (`mindmeld mine`) — which sessions
are worth mining, how strict the specificity bar is, and which extractor
turns a session into candidate drafts.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `min_turns` | int | optional | `12` | `mine run`/`status`, to skip sessions shorter than this |
| `min_idle` | duration string | optional | `"30m"` | `mine run`/`status`, how long a session's last message must have sat untouched before the session is eligible — parsed with `time.ParseDuration`, `"0"` disables the floor. Bypassed by `mine run --force` and by `mine run --session`, which is an explicit pin; `mine status` has no `--force` and always applies the floor, reporting each held-back session on its own line. `doctor`'s session-archive check reads it too — see below |
| `min_anchors` | int | optional | `4` | the gate, the specificity bar a draft must clear before it lands |
| `skip_projects` | array of strings | optional | `[]` | `mine run`/`status`, project basenames never mined — an empty list mines everything |
| `extractor` | enum: `auto` \| `local` \| `agent` | optional | `"auto"` | `mine run`, which extractor turns a bundle into candidate drafts, unless `--extractor` overrides it for one call |
| `local_model` | string | optional | `""` | the local extractor, e.g. `"gemma3:4b"` — unset is the switch, not a placeholder: it means the local extractor is never used and the binary makes no outbound HTTP call |
| `local_endpoint` | string | optional | `"http://localhost:11434"` | the local extractor, the Ollama-compatible endpoint it calls when `local_model` is set |
| `local_num_ctx` | int | optional | `32768` | the local extractor, the context window (tokens) declared to Ollama as `options.num_ctx`; `0` means "server decides" and skips both the declaration and the pre-flight size check |
| `archive_dir` | path | optional | `${XDG_DATA_HOME:-~/.local/share}/mindmeld/archive` | the archiver, where swept sessions are spooled before mining and reclamation |
| `archive_subagents` | bool | optional | `true` | the archiver, whether sub-agent transcripts are captured alongside their parent session — and, because a session is mined as parent **plus** sub-agents, whether they are mined at all. Turning it off means mining less, not merely storing less, and degrades extraction quality |
| `archive_keep_mined` | bool | optional | `false` | the pruner, `true` disables reclamation entirely and the spool becomes a permanent vault |
| `recurrence.enabled` | bool | optional | `true` | `mine run`'s recurrence lane switch — `false` disables the qmd subprocess and hands the candidates-tree duplicate-title check back to the gate |
| `recurrence.threshold` | float | optional | `0.70` | the qmd similarity adapter, the score (0..1) a match must clear to count as the same finding |
| `recurrence.collection` | string | optional | `""` | the qmd similarity adapter, the qmd collection to search for candidates/ sightings — `""` resolves to `{kb-basename}-candidates`. `init` registers whichever name resolves here, so an override is registered too |
| `recurrence.patterns_collection` | string | optional | `""` | the qmd similarity adapter, the qmd collection to search for sightings of an already-PROMOTED pattern — `""` resolves to `{kb-basename}-patterns`. Without this second collection a promoted pattern is searchable but never searched: its recurrence count would restart at 1 the moment it left `candidates/`. `init` registers it alongside the candidates one, honoring an override the same way |
| `recurrence.refresh` | bool | optional | `true` | the qmd similarity adapter, whether to reindex once per invocation before that invocation's first search (`mine run`, `mine land`, and `sweep land` alike) — note `qmd update` is global, so this touches every registered collection, not only the candidates one |
| `recurrence.timeout` | duration string | optional | `"60s"` | the qmd similarity adapter, the ceiling for one `qmd query` — the wait for the shared lock included, capped at a quarter of the budget so a contended wait still leaves time to run the query, parsed with `time.ParseDuration` |
| `schedule.interval` | duration string | optional | `"1h"` | `mine schedule install`, how often the system scheduler starts a run; minimum `5m`. It is written into the scheduler at install, so reinstall after changing it — `doctor` says so when the two differ |
| `schedule.max_sessions` | int | optional | `5` | `mine schedule run`, the most sessions one run mines. A session refused as too large for the model doesn't count |
| `schedule.budget` | duration string | optional | `"20m"` | `mine schedule run`, how long a run keeps starting sessions; minimum `1m`. The session in flight may finish, and the whole run is cut off at twice this |
| `schedule.queue_ceiling` | int | optional | `20` | `mine schedule run`, mines nothing while this many candidates await review. Counts what `mine review` lists, so swept patterns below `review_min` are left out |
| `schedule.dry_alarm` | int | optional | `10` | `doctor`, `mine schedule status` and the pulse, how many mined sessions in a row may yield no finding before it is reported as a failure |

The `schedule.*` keys tune scheduled mining and never turn it on: only
`mindmeld mine schedule install` does, and it refuses without a `local_model`.
Scheduled runs always use the local extractor, whatever `extractor` says. See
[mindmeld mine](commands/mine.md#mine-schedule).

`doctor`'s session-archive check uses the same `min_idle` as its grace: a session newer
than the last sweep counts as missed only once it has been quiet this long. A newer
session still inside the window is presumed live — the next sweep takes it — and shows on
the OK line as `— N active session(s) since, taken by the next sweep` instead of as a
warning. `"0"` turns the grace off there too, so every newer session is missed.

`min_idle` exists because a session store has no "session closed" record. A
session's `ended` is only the timestamp of its last message at read time, so
an idle session and a finished one are the same bytes — mine one mid-flight
and the verdict retires every turn it writes afterward. The floor is a churn
control, not a guarantee: it stops the pipeline chasing a session that is
plainly still running, and it cannot tell a long pause from an ending.

What makes a wrong guess recoverable is that a verdict settles only the
material it was rendered on. Every terminal ledger row records the session's
extent at capture time (`captured`), and selection re-opens a session whose
source has since grown past it. Reclamation refuses material newer than its
own authorizing verdict for the same reason, and against the same mark: a
terminal row records the source file's mtime alongside the turn count and the
last-message timestamp, and the capture sweep stamps that same source mtime
onto every spooled file it writes. So `mine prune` compares mtime to mtime —
one clock on both sides, no skew and no tolerance. A row written before this
record existed carries no extent; absence reads as no evidence, so those
sessions stay settled and `mine run --force` is how you re-open one by hand.

Re-opening re-mines the **whole** session, not just the tail, so the extractor
re-produces findings that already landed. Recurrence is what absorbs that: a
repeat finding is recorded as another sighting rather than a second article,
and a re-mine that turns up nothing new closes the session out with a
`reconfirmed` ledger row carrying the new extent. Two gaps are worth knowing
about — a re-extraction phrased differently enough to fall under
`recurrence.threshold`, and a prior candidate promoted somewhere neither
`recurrence.collection` nor `recurrence.patterns_collection` covers — either
of which lands a near-duplicate under a fresh slug for the review queue to
catch.

`extractor = "auto"` probes `local_endpoint` only when `local_model` is set —
an unconfigured install never dials out. With nothing configured, or the
local endpoint unreachable, `auto` (and an explicit `local`) fall back to the
agent extractor: sessions still get bundled, and the review ritual finishes
extraction out of process.

Ollama applies its own default context length regardless of what the model
itself reports it can handle — a server can load `gemma3:4b` at 32768 despite
the model's own `gemma3.context_length` reporting 131072 — and it truncates
an over-long prompt to fit that window silently: no error, no signal
anywhere in the response. That is why `local_num_ctx` is declared here rather
than inherited from the server, and why a session the local extractor
estimates above it is deferred to the agent extractor instead of being mined
against a fraction of itself. Raising this key costs memory on the serving
machine, so it is a per-machine value, not one to copy blindly between
machines with different specs.

`archive_dir` should resolve to a path under `$HOME`. The mining ledger at
`state/mining.jsonl` is committed and synced across machines, and it stores
every session and archive path `~`-relative so a row written on one machine
still means something on another; a path outside `$HOME` can't be expressed
that way, so `FileLedger.Append` refuses it. A spool configured outside
`$HOME` therefore breaks two things at once: every archive/reclaim row for
it is silently refused, and `mine prune` refuses to reclaim anything from it
at all.

That is enforced at the two verbs that write to the spool, not at config
load. `mine archive` fails loudly before it sweeps, naming the key, the
value, and why — a value like `/var/spool/mindmeld` is legal-looking but not
legal — and `mine prune` reports the same condition as a check line and
reclaims nothing. Everything else keeps working: `status`, `review`,
`ledger`, `promote`, `reject`, and `land` never touch the spool, and
`doctor`'s job is to *report* a broken config rather than die on it. The
default is derived from `XDG_DATA_HOME`, which an adopter may have pointed
outside `$HOME` for reasons that have nothing to do with mining, so a
refusal at resolution time would brick the whole organ over a value nobody
set.
A second sighting of the same finding is recorded on the already-landed
candidate instead of being refused — `mine review` sorts the queue by
recurrence count, strongest corroboration first.
`recurrence.enabled = false` restores pre-recurrence behavior exactly: no qmd
subprocess runs, and the gate takes the candidates-tree duplicate-title check
back over from the miner. The semantic tier degrades to a no-op when `qmd` isn't on `PATH` or
the candidates collection isn't registered — a run still lands candidates,
it just stops noticing duplicates, never fails one. `recurrence.threshold`
is a starting point, not a tuned constant: every `recurred` ledger row
carries the observed similarity score, so tuning it is a query over the
ledger rather than a guess.

`recurrence.refresh` exists because nothing else reindexes a landed
candidate — `init` embeds once and never again, so without it the search
cannot see anything mined since installation. The cost is that `qmd update`
has no per-collection scope: it re-indexes every collection registered on
the machine. Turn it off if something else already keeps the index fresh on
a schedule; recurrence then still catches same-day duplicates through the
slug path, which needs no index at all.

Leaving it on is safe under parallel landings, and that took work: qmd's
index is one sqlite file per machine, and *every* qmd invocation opens it as
a writer — `query` included, because qmd's store initializer runs DDL before
it reads a row. Two concurrent `qmd update` processes therefore kill each
other on a primary-key conflict, and a query that starts while one holds the
write lock dies on `SQLITE_BUSY`. Since the mine-review ritual mandates one
sub-agent per bundle in parallel, each running its own `mine land`, that was
the documented path — and the damage was invisible, because a failed
similarity check is non-fatal by design: candidates still landed, just
without recurrence weighting or duplicate detection.

mindmeld serializes it with an advisory lock at
`${XDG_CACHE_HOME:-~/.cache}/mindmeld/qmd.lock` — beside qmd's own index,
because the index is machine-global and a lock narrower than the thing it
protects is not a lock. Exclusive while reindexing, shared while querying,
so landings still query concurrently and only a reindex excludes everyone.
A reindex that cannot take the lock, or that fails once it has, is skipped
rather than forced, and reports a `[mine]` warn line instead of degrading
silently.

The claim used to be scoped to **mindmeld-issued** qmd invocations, because
mindmeld shipped others that fell outside the lock: the session-start pulse
hook ran a bare `qmd update`, the landing pass in `mine-review`,
`wrap-session`, `voice-distill`, and `kb-ticket` told the agent to run
`qmd update` from its own shell, and `init` shelled `qmd embed` directly.
All of those now go through the lock, by two different routes: the hook
calls `mindmeld reindex --no-wait --no-embed` and the four rituals' landing
passes name the same verb, while `init` and the MCP ticket landing pass
take the lock themselves around the work they already did — every one of
those a writer, taking the exclusive side around work that changes the
index. `recall` is routed too, on the other side: it takes the shared side
briefly around each `qmd query` and proceeds unlocked — marking its answer
degraded — rather than waiting out a held exclusive lock. What's left
outside it is exactly three things:

1. `doctor`'s `qmd collection show` calls — a deliberate choice, not an
   oversight. `doctor` is a read-only diagnostic pass and must never hang
   behind the lock held by the thing it is diagnosing, so it distinguishes
   a busy index from a missing collection instead of gating on the lock.
2. A person typing `qmd` by hand.
3. An agent that ignores its skill's landing pass.

Any of the three can still collide with a reindex in flight — a
`SQLITE_BUSY` from one of them is not evidence the lock is broken.

## `[reindex]`

Config for `mindmeld reindex` (`internal/reindex`) — the locked "qmd
update, then qmd embed" sequence, exposed as a verb so every reindexing
caller can run through one implementation instead of keeping its own copy.
What actually routes through it today is stated in the `[mining]` section's
lock note above; this section documents the verb's own knobs.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `timeout` | duration string | optional | `"10m"` | `mindmeld reindex`, the ceiling for the whole reindex — the wait for the index's own serialization and the work it protects (`qmd update` plus every `qmd embed`) share this one budget — an empty or unparseable value falls back to the default rather than refusing to run; `--no-wait` replaces waiting for the lock with a single non-blocking attempt instead |

## `[recall]`

Config for the MCP verb `recall.pattern` (`internal/recall`): how much of the
pattern library one answer carries.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `pattern_limit` | int | optional | `10` | `recall.pattern`, the most patterns returned when the caller passes no `limit` of its own — a negative value means no limit |
| `pattern_min_score` | float | optional | `0` | `recall.pattern`, the score a pattern must exceed when the call carries a query — a pattern that shares a requested context tag is kept whatever its score |

A score is qmd's own, from 0 to 1. Zero means qmd did not rank the pattern
for that query at all: it reranks a fixed number of candidates, and anything
it considered scores above zero. So the default leaves out only the unranked.
Raise `pattern_min_score` with care, because qmd blends a hit's position into
its score. Scores compare within one answer, not between two, and the best hit
scores high even when nothing in the library fits.

Both keys are defaults, not walls. A caller widens one call with `limit` and
`include_unranked`, and every answer counts what it left out. See
[mindmeld mcp](commands/mcp.md#the-tool-surface).

## Moved and removed keys

A release now and then moves a key to a different table or stops reading it.
`mindmeld doctor` and `mindmeld update` name each old key and its exact edit.
`[mining.recurrence] reindex_timeout` now lives at `[reindex] timeout` and its
old value is ignored. The shared `install.skills_dir` moves to the configured
default harness's install table, while old `[execution.classes]` entries move
to that harness's executor map; see the migration rules in those sections.

`mindmeld update --config` makes the edit for you: it backs `mindmeld.toml` up beside
itself as `mindmeld.toml.pre-mindmeld-<timestamp>`, rewrites only the moved or removed
lines, and keeps comments except those inside a fully retired legacy executor
table. It never adds a key you didn't set — a newer key's
default stays in force, and `doctor` lists the ones your file leaves out as an
informational line. A key written in a shape it can't safely rewrite, or a `mindmeld.toml`
that isn't writable, is left for you to edit: `doctor` drops the `--config` clause from
that repair where it knows the rewrite would decline, and `update --config` says
`edit by hand` and why. See [mindmeld update](commands/update.md#config-drift).

## `[sync]`

Config for `mindmeld sync` (`internal/sync`) — the pull → merge →
regenerate → commit → push organ that replaces four copies of the same git
sequence in prose across spawn-session, wrap-session, voice-distill, and
mine-review.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `enabled` | bool | optional | `true` | `mindmeld sync`, whether the organ runs at all — `false` is a preflight-level refusal, no git command runs |
| `remote` | string | optional | `"origin"` | `mindmeld sync`, the remote every pull/push invocation targets |
| `branch` | string | optional | `"main"` | `mindmeld sync`, the branch HEAD must already be on — a mismatch refuses rather than switching branches for you |
| `timeout` | string (duration) | optional | `"15s"` | `mindmeld sync`, the whole-sequence deadline every `git` call runs under — an empty or unparseable value falls back to the default rather than refusing to sync |

## `[machine]`

Per-machine identity — deliberately outside the KB, per the Config vs KB
delineation above: a machine's own identity is not true of the person on
their other machine.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `id` | string | optional | the slugified hostname | `Config.HostID()` — durable, user-controlled, and survives a hostname rename; when unset, `HostID()` falls back to a slugified `os.Hostname()`, then to `"unknown"` if that fails |

## `[sweep]`

Tuning for `mindmeld sweep` — the diff filter it hands to the pattern-sweep
agent, and the two-tier threshold that governs auto-promotion.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `max_diff_bytes` | int | optional | `262144` | `sweep bundle`, the context-budget cap on the (post-filter) diff text — 256 KB is roughly 65k tokens, past which a sweep agent skims a diff rather than reading it |
| `ignore` | array of strings | optional | `[]` | `sweep bundle`, extra glob patterns matched against changed file paths and EXTENDING — never replacing — the built-in ignore list below |
| `promotion.enabled` | bool | optional | `true` | auto-promotion, `false` disables it entirely — the review queue stays human-only, nothing is ever promoted unattended |
| `promotion.review_min` | int | optional | `3` | `mine review`, the recurrence count a swept (`type: pattern`) candidate needs before it's surfaced by default — `mine review --all` shows everything regardless |
| `promotion.auto_min` | int | optional | `5` | auto-promotion, the recurrence count that promotes a swept pattern unattended — must be `>= promotion.review_min`, and config load refuses the inversion |

The built-in ignore list — lockfiles (churn, never a pattern), generated
code (the generator's pattern, not the author's), vendored code (someone
else's), build output, and test fixtures/goldens:

```
**/go.sum **/package-lock.json **/pnpm-lock.yaml **/yarn.lock **/Cargo.lock **/poetry.lock
**/*.pb.go **/*_generated.go **/*.gen.ts **/generated/** **/__generated__/**
**/vendor/** **/node_modules/**
**/dist/** **/build/** **/*.min.js **/*.map
**/__snapshots__/** **/*.golden
```

`**/testdata/**` is deliberately NOT in that list. In *this* repo
`tests/integration/testdata/*.txtar` holds the behavioral specs and is among
the most pattern-dense material in the tree — filtering it would blind the
sweep to exactly what the project cares about. A repo where testdata really
is inert fixtures adds `"**/testdata/**"` to `ignore` locally; that's exactly
what makes it a config key rather than a constant baked into the binary.

`ignore` is additive, not a replacement, on purpose: a config that could
silently drop the built-in lockfile/vendor/generated-code protections would
be a footgun every adopter re-discovers the hard way. There is no key that
replaces the built-in list outright — extend it, or ignore nothing beyond
it.

`promotion.review_min` and `promotion.auto_min` encode a volume argument:
under agentic coding a sweep can run every session, so the
candidate population is larger than a bar tuned for a handful of sessions a
week. `review_min` gates *surfacing*, never *landing* — a pattern below it
still lands in `candidates/` with full provenance and still accumulates
recurrence, it's simply left out of `mine review`'s default listing (and
`mine status` reports the held-back count, so "invisible" never becomes
"lost"). The inversion `review_min > auto_min` is refused at config
resolution: a machine promoting something a human was never offered for
review is the one ordering this feature must never produce.

## `[mindmeld]`

mindmeld's own identity, distinct from the KB it manages — today this table
holds exactly one key.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `checkout` | path | optional | none — unset means "not configured" | `assets.Resolve`, as a DECLARED candidate for the content-ring root (`skills/`, `templates/`, `bases/`, `kb-scaffold/`, `mindmeld.toml.example`) |

A Homebrew install never sets this key: the formula does `bin.install` and
`libexec.install` and writes no config at all, so a brew install finds its
ring through the probed `libexec` candidate, never through `checkout`. This
key exists for two real cases instead — an owner whose checkout lives
somewhere the executable-relative probe won't find (running a built binary
from outside the checkout entirely, say), and an explicit override for when
the probed chain would otherwise guess wrong.

Being a declared candidate rather than a probed one, a value here that fails
the marker test is a loud, run-global error naming the key — never a silent
fall-through to guessing.

## `[execution]`

Shared provenance policy for chunk routing. Portable routing policy — what
caliber of worker a kind of chunk deserves — lives in the KB and is served at
`mindmeld://policy/chunk-routing`. Machine-local executor mappings instead
live under each harness's own `adapters.<name>.execution.classes` table.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `record_executor` | bool | optional | `true` | the chunk-execution organ, whether it records the concrete executor id on every attempt — the semantic class and outcome are retained either way, so this key governs only the opaque vendor id |

### `[adapters.claude-code.execution.classes]`

Claude Code's machine-local executor map. An MCP process bound to Claude Code
reads only this table, never the OMP table.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `mechanical` | string | optional | `""` | bound Claude Code chunk execution; executor for `mechanical` work |
| `balanced` | string | optional | `""` | bound Claude Code chunk execution; executor for `balanced` work |
| `deep` | string | optional | `""` | bound Claude Code chunk execution; executor for `deep` work |

### `[adapters.oh-my-pi.execution.classes]`

Oh My Pi's machine-local executor map. Values are native agent-definition
names, not provider/model IDs; configure models in OMP agent frontmatter or
`task.agentModelOverrides`. An OMP-bound process never reads Claude's map.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `mechanical` | string | optional | `""` | bound Oh My Pi chunk execution; native agent for `mechanical` work |
| `balanced` | string | optional | `""` | bound Oh My Pi chunk execution; native agent for `balanced` work |
| `deep` | string | optional | `""` | bound Oh My Pi chunk execution; native agent for `deep` work |

Every executor value is OPAQUE to the engine: stored and passed along verbatim,
never parsed or translated. Empty means this harness has no mapping for that
class; the host's default executor can still run delegated work at its
advertised class, recording a blank executor id. No unmapped class borrows
another class's executor, and no harness borrows another harness's map.
See `{kb.root}/adapters/<adapter>/notes.md` for that harness's vocabulary.
`mindmeld doctor` suggests entries only when the adapter has an unambiguous
answer and otherwise points at its notes.

**Migrating old global mappings:** `[execution.classes]` is obsolete and is
not a compatibility read path. Nonempty strings or non-string legacy values block
fresh chunk claims and declarations, not MCP startup or unrelated tools. Empty
legacy strings remain ordinary removable drift. See the
[MCP admission boundary](commands/mcp.md#executor-mapping-migration).
`mindmeld update --config` moves each old key through the centralized,
comment-preserving drift rewrite to the table for the legacy `install.adapter`:
`oh-my-pi` stays OMP, `claude-code` stays Claude, and an omitted/empty selector
resolves to Claude. The managed install list does not decide who owns old
executors. Existing destination keys win, including explicitly empty values;
opaque source strings are otherwise preserved exactly. The file is backed up
before a real rewrite, and installation uses the reloaded config in the same
invocation. `--config --dry-run` previews that migrated config without writing.
When the last obsolete class key is removed, its empty `[execution.classes]`
table and comments inside it are removed too. Comments before that header,
separated comment blocks introducing the next table, and unrelated execution
settings are preserved. Unrecognized legacy keys such as `fast` are reported
in sorted order and retained, with their table and comments, for manual review;
they are never silently discarded or mapped to a guessed class. Repeated
migrations leave those retained bytes and diagnostics unchanged.
Unsupported or ambiguous adapter names, and source shapes the line-level
rewriter cannot safely edit, are refused with a concrete manual repair; no
executor is guessed or silently dropped. To repair manually, move each old
key into `[adapters.<owning-harness>.execution.classes]` and remove its old
global key, then rerun update. Restart each harness's Mindmeld MCP server after
migration; existing processes retain their startup configuration. See
[mindmeld doctor](commands/doctor.md#executor-class-mapping).

Not read from this table, but resolved alongside it whenever `doctor` diagnoses a
host: the adapter's own declared capabilities, stamped into your KB at
`{kb.root}/adapters/<adapter>/manifest.json` the same marker-guarded way notes.md is
(`internal/initrun`, the adapter-notes step). `chunk.declare` reads the stamped copy
as the default manifest and the ceiling an explicit one may only narrow;
`mindmeld doctor` reads it too, to report — before a session ever declares a chunk
graph — which of the resolved KB routing policy's class targets and floors
(`mindmeld://policy/chunk-routing`, this
section's own sibling table) the manifest's own `classes` list actually offers. See
[mindmeld doctor](commands/doctor.md#adapter-manifest-and-host-diagnostics) for the
full set of lines this produces.

## `[mcp]`

`mindmeld mcp`'s config table — reserved for v1. The tool surface (nine
ritual verbs, `ticket.*`, `recall.*`) and the ritual kinds/versions it
negotiates are fixed by `internal/mcp.Surface()` and the embedded ritual
definitions, not by config; there is nothing this table needs to say to run
the server today.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `rituals_enabled` | array of strings | optional | unset — every embedded ritual kind is enabled | reserved; not read yet. A candidate key for the day ritual definitions externalize (MIN-3), so a KB can narrow which kinds `ritual.start` accepts |

An omitted `[mcp]` table is the common case and changes nothing:
`mindmeld mcp` always serves the full tool surface `Surface()` reports, regardless of
whether this table is present.

## `[ritual.spawn]`

spawn-session's policy knobs. The one key today makes the dossier's ADR
coverage statement stricter: a plan with no ADRs normally states why in
`no_adrs`, and with this on that statement is refused once a `recall.pattern`
call during the run returned an applicable hit — the hit is a reason to record
an ADR, not to explain one away.

| key | type | required | default | who reads it |
| --- | --- | --- | --- | --- |
| `adr_on_recall_hit` | bool | optional | `false` | `ritual.start` (spawn-session), snapshotted onto the run; the dossier approval refuses `no_adrs` once `recall.pattern` returned an applicable hit during the run |

## The KB instance

`mindmeld init` stamps a minimal viable KB at `{kb.root}` — the directory
`[kb].root` points at. This is the spec every KB-reading organ (skills, the
pulse hook, qmd, Bases) can assume without checking:

```
{kb.root}/
  AGENTS.md            # from kb-scaffold/AGENTS.md — short orientation plus two includes,
                       # copy-if-absent, never re-clobbered
  OWNER.md             # from kb-scaffold/OWNER.md, with the owner-context slot filled —
                       # copy-if-absent, never re-clobbered
  docs/mindmeld/kb-schema.md   # the paradigm schema — engine-owned, re-stamped by
                               # `mindmeld update`, not scaffolded by kb-scaffold
  .gitignore           # from kb-scaffold/gitignore (output/, conflict artifacts)
  raw/  wiki/  projects/  research/  solutions/  tools/  decisions/
  patterns/  ideas/  people/{owner}/  sessions/  tickets/  output/
  candidates/          # the review queue — empty until mining lands a draft,
                       # scaffolded anyway because init registers it as a qmd collection
  wiki/_hot.md         # derived-local: gitignored, regenerated, never committed
  templates/           # seed-tracked against the engine's templates/ — see
                       # docs/commands/update.md's "Sync templates" step
    ticket.md  pattern.md  decision.md
    dossier/{MANIFEST,plan,adr,contract,chunk-brief,chunk-report,spec-brief,wrap}.md
  skills/              # the instance ring — see below
    README.md          # from kb-scaffold/skills-README.md, copy-if-absent
    <skill-name>/overlays/*.md    # owner-authored, init never touches these
  *.base               # the six faces, copied from the engine's bases/
```

### The instance ring — `{kb.root}/skills/`

The sanctioned home for the things a shipped skill can't hold — an overlay
that names a specific employer or repo is the proving case, and per the
delineation above it's KB-shaped (true of the person, not the machine), so it
lives here rather than in the checkout.

Every skill that resolves an overridable asset checks two places, in order:

1. `{kb}/skills/<skill-name>/<asset>` — the instance ring. Owner-owned, never
   clobbered by `init` or an engine update.
2. `<shipped-skill-dir>/<asset>` — the engine's own copy.

Both sets load; the instance ring wins on conflict. A miss at step 1 is not
an error — an empty or absent instance ring is the adopter's normal state,
not a gap to fix. `init` scaffolds `{kb}/skills/` and stamps a `README.md`
into it, copy-if-absent (unlike `templates/`, which is seed-tracked instead —
see above); it never creates per-skill subdirectories — those appear only
when the owner (or a synced KB) adds one. `doctor` reports the ring's
presence and an override count as an informational check, never a failure
(see "What init touches" below).

### The pulse cache (`wiki/_hot.md`)

`mindmeld hot` regenerates this file — open work, recent activity, and the code-docs
policy directive, rendered as a compact block. The
SessionStart hook (`hooks/kb-pulse.sh`) reads it verbatim into every new session and
then triggers a background refresh, so the file a session sees trails reality by one
session at most. `init` offers to seed it right after scaffolding the KB, so a fresh
install has a pulse before the first session rather than after it; declining the offer
just means the first session's hook run generates it instead. Being derived-local, it's
absent on a fresh clone of an existing KB until something regenerates it — that absence
is expected, not an error.

The policy section renders `placement` and `verbosity` resolved from
`{kb.root}/policy/code-docs.md`, but only when that resolves to something other than
the harness's own default (`inline` placement, `verbose` prose) — a harness-native
policy would just be asking the agent for what it was already going to do, so it stays
silent instead. Every render of the section names its own source file, so a reader who
wants to change the policy always knows exactly which file to edit.

After the files land, `init` runs `git init` plus an initial commit (in a folder
that already held files it asks first, and commits only its own; see
[mindmeld init](commands/init.md#pointing-it-at-an-existing-notes-folder)), then
`qmd collection add` and `qmd embed` — but only when `qmd` is present on the
machine; its absence degrades to "note printed, everything else lands."

A few things hold regardless of instance:

- **The paradigm schema is a guide page, not a stamped copy.** The seven
  entity types, their required fields, ticket type-specifics, and status
  enums (`backlog | active | in-review | done | dropped`, etc.) live at
  `{kb.root}/docs/mindmeld/kb-schema.md` — engine-owned, marker-guarded, and
  re-stamped by `mindmeld update` on every upgrade. Splitting it out of
  `AGENTS.md` this way is why it stops going stale: a stamped copy of the
  paradigm contract starts drifting from the moment it lands, because
  nothing ever re-stamps a file the instance owns. `AGENTS.md` itself
  carries no schema content at all — it's a short orientation paragraph plus
  two includes, `@OWNER.md` and `@docs/mindmeld/kb-schema.md`, both resolved
  relative to `{kb.root}`.
- **Bases are copied as-is.** They filter on schema fields only, never on any
  particular owner's values, so they work identically across instances.
- **Templates are seed-tracked, the same as bases.** A template you never touch
  stays current across `mindmeld update`; one you edit is never overwritten in
  place — only replaced or merged once the seed proves your copy hasn't
  diverged from what was last stamped. See
  [Your KB, directory by directory](kb-layout.md#the-seed-how-ownership-is-tracked-and-handed-off)
  for the full mechanism and how to hand a file's ownership over entirely.
- **Scaffolding is additive-idempotent.** Existing directories and files are
  left untouched; only what's missing gets filled in. Re-running `init`
  against an already-scaffolded KB is a no-op walk.

## What init touches (oh-my-pi adapter)

`agentDir` is the native OMP agent directory resolved from the environment/profile
described in [Adapters](adapters.md#oh-my-pi), defaulting to `~/.omp/agent`.
Besides the shared config and KB scaffold, the adapter writes:

```
{agentDir}/skills/{spawn-session,wrap-session,kb-ticket,voice-distill,pr-review,mine-review,hotfix-session,ideation-session}
{agentDir}/hooks/kb-pulse.sh
{agentDir}/extensions/mindmeld/index.ts
{agentDir}/extensions/mindmeld/mindmeld.json
{agentDir}/mcp.json
{agentDir}/mindmeld-backups/<surface>/
```

Skills, the shared pulse script, and the extension are linked to the engine (or
copied with `--copy`). Native extension discovery loads `index.ts`; generated
`mindmeld.json` supplies `hookPath`, `kbRoot`, and `mindmeldCommand`. The extension
runs the shared script on session start/switch. `hooks = "auto"` installs this
wiring; `print` supplies manual instructions and `off` skips wiring. Neither
removes previous wiring. The pulse script is installed in all modes.

`mcp = "auto"` additively merges `mcpServers.mindmeld` in global `mcp.json`,
preserving other keys. Existing files are backed up with their own permissions;
invalid JSON is refused rather than partially rewritten. `print` supplies manual
registration instructions without changing the file; `off` skips it. Backups
live under `mindmeld-backups`, outside discovery roots, and are not automatically
deleted. `skills_dir` changes only the skills destination.

OMP natively reads `AGENTS.md` and its `@path` includes: no `CLAUDE.md` shim is
generated or required. `doctor` checks native instructions, skills, pulse script,
extension/config, and MCP registration, not Claude's settings.

## What init touches (claude-code adapter)

This is the complete set of host paths `mindmeld init` may write under the
`claude-code` adapter — nothing outside this list, ever:

```
~/.config/ai/mindmeld.toml            # stamped; confirms before overwriting an existing file
~/.claude/skills/{spawn-session,wrap-session,kb-ticket,voice-distill,pr-review,mine-review,hotfix-session,ideation-session}
                                       # symlinks → the repo (falls back to --copy if needed)
~/.claude/hooks/kb-pulse.sh            # symlink → the repo
~/.claude/settings.json                # SessionStart hook entry, merged in
~/.claude.json                         # mcpServers.mindmeld entry, merged in — see below
~/.claude/mindmeld-backups/<surface>/  # anything init displaced lands here — see below
{kb.root}/**                           # per "The KB instance" above
{kb.root}/CLAUDE.md                    # written by the adapter, not kb-scaffold — see below
```

`~/.claude.json` is a different kind of write than everything else on this list, and it's
worth being precise about the posture: this is the harness's own runtime state file —
oauth account, machine id, caches, per-project history — and mindmeld does not own it the
way it owns `settings.json`. `init` (and `update`) merge exactly one key into it,
`mcpServers.mindmeld`, and preserve every other key verbatim, including number literals
that would lose precision under a naive JSON round-trip (`json.Decoder.UseNumber()`, not a
`map[string]any` decode). A write always backs up the file first, and that backup carries
the *source file's own mode* rather than the `0644` this package otherwise defaults to —
`~/.claude.json` is `0600` because it holds an oauth account, and a backup that widens
permissions on a credentialed file would be a security regression wearing a safety
costume. And unlike every other surface here, mindmeld refuses outright rather than
writing when the file won't parse: a `~/.claude.json` it cannot decode is one it would
destroy by rewriting.

`{kb.root}/CLAUDE.md` is the one KB-root file the adapter writes rather than
kb-scaffold: this harness hard-codes that filename and can't be pointed at
`AGENTS.md` directly, so the adapter generates a two-line shim whose body is
`@AGENTS.md`. It's written only when `{kb.root}/AGENTS.md` already exists —
a shim pointing at nothing would classify as a legacy KB, and repairing that
would wrongly promote a generated pointer into the KB's own schema. An
existing `CLAUDE.md` is never overwritten, generated or hand-authored alike;
`mindmeld doctor` reports whether the shim is present, missing, or diverged
from what it would generate (see [Troubleshooting](troubleshooting.md)).

The `settings.json` merge is a small, specific operation:

1. Back up first: `settings.json` → `~/.claude/mindmeld-backups/settings/settings.json.pre-mindmeld-{YYYYMMDD-HHMMSS}`.
2. Append `{type: "command", command: "~/.claude/hooks/kb-pulse.sh"}` to
   `hooks.SessionStart[0].hooks`, creating that chain if it doesn't exist.
3. Skip the write entirely (idempotent) when any existing `SessionStart`
   command already ends in `/kb-pulse.sh`.
4. With `--no-hook`, print the JSON snippet instead of writing it.

### Where backups go

A collision — something already sitting at a path `init` needs — is never
overwritten in place. It's moved to
`~/.claude/mindmeld-backups/<surface>/<name>.pre-mindmeld-<YYYYMMDD-HHMMSS>`,
`<surface>` one of `skills`, `hooks`, `settings`, `mcp`, and *that* root is never
a sibling of the thing it displaced.

The reason is `~/.claude/skills/` specifically: it's a discovery root — the
harness treats anything sitting in it as an installed skill. An in-place
backup (the old behavior) becomes a stale, discovered twin of the skill it
was supposed to replace, with a near-identical description competing for
routing against the real one. Ejecting backups to a dedicated root outside
every discovery surface — not just skills, so there's one answer to "where
did my old copy go" rather than a per-surface rule — closes that off
entirely.

A machine that already ran an older `init` and picked up in-place backups
isn't stuck: the next `init` sweeps any `*.pre-mindmeld-*` entry it finds
inside a managed surface into the new root before it links anything, and
reports each one it moved. When something is actually displaced — a fresh
collision or a swept stray — `init`'s closing block names it and where it
went; a clean install stays quiet.

Nothing under `~/.claude/mindmeld-backups/` is ever deleted or pruned
automatically. That's the user's call, same posture as the dossier
`_archive/` — an install tool that deletes data on a schedule is a
different and worse tool.

Invariants that hold across the whole surface:

- **Additive only.** `init` never removes or rewrites an existing settings
  key, skill, or hook — collisions get backed up to
  `~/.claude/mindmeld-backups/<surface>/`, never deleted.
- Every write is preceded by an existence check, so re-running `init` is a
  no-op walk when nothing's missing.
- No `sudo`, and no writes outside the six host paths above plus
  `{kb.root}`.
- **`doctor` is read-only against this same surface.** It reports on drift or
  missing pieces; it never repairs anything itself — repair means
  `mindmeld update` (below) on an initialized instance, and `init` only before
  one exists.

## `doctor`: ownership, not mere existence

`doctor` classifies each installed skill rather than just testing that
something is there. Per skill, it reports one of four states:

- **linked to checkout** — a symlink resolving to `<repo>/skills/<name>`. The
  healthy state.
- **linked elsewhere** — a symlink, but to a different target (another sync
  system got there first). Warn — run `mindmeld update`.
- **installed as a real path** — a real file or directory, not a symlink.
  This is `--copy`'s normal shape (a supported install posture), so it's a
  warn, not a failure — but it's also what a foreign writer clobbering the
  link looks like, so the repair offers both: `mindmeld update`, or
  `mindmeld update --copy` to keep a copy install a copy.
- **missing or dangling** — nothing there, or a symlink whose target is gone.
  The one state that's an actual error.

`[kb] owner` gets the same treatment. `doctor` doesn't just stat
`people/{owner}/` and stop — it separately checks whether that directory is
the KB's own identity home, and warns when the KB carries more than one
identity home, an ambiguity it won't guess through. An unset owner next to exactly one
identity home, and a configured owner that disagrees with it, each carry the hand edit
that fixes them (`set [kb] owner = "<home>" in mindmeld.toml`). "The configured owner's
home exists" and "the configured owner matches the KB's identity home" are
different questions; only the second one catches a machine that quietly
scaffolded a sibling identity instead of adopting the one already there.

`doctor` also reports, informationally: whether `{kb}/skills/` (the instance
ring) is present and how many skill overrides it holds, and how many commits
the checkout is behind its upstream — read from refs already on disk, never
a `git fetch`. A doctor that touches the network is a doctor that hangs on a
plane.

## `mindmeld update`

`mindmeld update [--dry-run] [--copy] [--config]` brings the mind current:
fast-forward the checkout (`git pull --ff-only`, skipped with a warning if
there's no upstream or the tree has local changes — it never stashes, forces,
or rebases over a stranded edit), then re-run the same adapter install `init`
uses, which repairs any skill that drifted back to a real path or a foreign
symlink. It goes on to converge the rest of an existing instance — the guide,
the copy-if-absent KB scaffold, the hot cache, the qmd collections (registered
and excluded, never embedded), the boards and templates — which is why it's the
repair `doctor` names once an instance exists. A configured `[kb].root` that doesn't
exist skips all of those KB steps with one warning pointing at `mindmeld init`; the pull,
the adapter install and the config check still run. If the checkout was originally installed with `init --copy`, pass
`--copy` to `update` too — otherwise it re-links a copy install into a
symlink one, which isn't drift, it's a different posture than the one you
chose.

`update` is deliberately scoped to what mindmeld owns — the checkout and the
organs it installs. It does not wrap or invoke a dotfile manager: the
machine's own config is a separate system with no opinion about mindmeld's
organs post-install, and the closing line says so explicitly rather than
pretending otherwise.
