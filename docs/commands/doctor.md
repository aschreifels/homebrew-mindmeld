# mindmeld doctor

"Does this path exist" is the wrong question for a symlink-based install: a stale copy
some other sync tool wrote passes that check exactly as well as a healthy link into the
checkout. `doctor` classifies instead of merely checking, so drift is a reported state
you can act on rather than a silent gap you find later.

## Usage

```bash
mindmeld doctor [--adapter NAME]
```

`--adapter NAME` targets one supported harness without changing the default.
Omission checks all `[install].adapters`, or the default when that list is absent.
On a real terminal (no `--plain`, `NO_COLOR` unset) `doctor` runs as an interactive
TUI; anywhere else — a pipe, CI, `--plain` — it prints plain text, one line per check.

## What it does

Shared config, KB, dependency, QMD collection, guide, archive, and served-MCP
checks run once as `✓`/`−`/`✗ [doctor] message`. Each selected harness then gets
its own instruction layout, skill/hook ownership, native pulse wiring, stamped
notes/manifest, executor mapping, and adapter-bound native MCP registration checks.
Every harness-local line uses `[doctor/<name>]`, for example `[doctor/oh-my-pi]`.
Build identity, checkout freshness, and Obsidian presence remain shared information.
No harness switch is required to inspect both.

### Which command a repair names

A repair is the command that clears the line, and which command that is depends on
whether this machine already has an instance. `doctor` counts an instance as initialized
when the config loads and the KB root validates — not when a `mindmeld.toml` file exists,
since a legacy `spawn.toml` or a `MINDMELD_KB` override is an initialized instance too.

| Instance | Repair for anything `update` performs |
|---|---|
| initialized | `run 'mindmeld update'` |
| not yet | `run 'mindmeld init'` |

"Anything `update` performs" is most of the walk: the instruction-file shim, the skills
and pulse wiring (Claude settings or OMP extension/config), the qmd collections, the guide, the adapter
notes and manifest, the seed-tracked templates, and the MCP registration. Harness-local
repairs for a targeted adapter outside `[install].adapters` name
`mindmeld update --adapter <name>`; add that adapter to `[install].adapters` to include
it in ordinary updates. What stays outside the reinstall rule is spelled out where
it applies below: a skill or hook installed as a real path, a hook the config says
not to wire, an unsupported adapter, a pre-split `CLAUDE.md`, and a missing config or
KB root, which only `init` can create.

If any selected harness has an invalid layout, an ordinary update cannot reinstall
any of them. The repair lists **every** broken harness in selection order and reuses
each layout's own repair: a config-key error names that key, while an invalid native
profile names the environment variables that select it. For example:
`repair the selected adapter layouts (oh-my-pi: fix PI_CONFIG_DIR, PI_CODING_AGENT_DIR, OMP_PROFILE, or PI_PROFILE to select a valid Oh My Pi agent directory), then run 'mindmeld update'; alternatively, run 'mindmeld update --adapter claude-code'`.
The targeted alternative is offered only for a healthy target and a valid selection.
An unhealthy target instead names its own prerequisite along with every other blocker.
Targeting a healthy adapter does not silently repair or re-enable a broken one.

When legacy executor mappings require migration, the repair uses
`mindmeld update --config`; before the first installation, it then names
`mindmeld init`. Targeted repairs retain `--adapter <name>` on both commands.

### Config

`✓ [doctor] config parses (<path>)` is the usual line. A machine that runs with no
`mindmeld.toml` at all but names its KB through `MINDMELD_KB` is a valid, initialized
instance — `update` works there, and `init` would only write a file — so it reads as
information rather than an error:

```text
✓ [doctor] no mindmeld.toml — running on MINDMELD_KB (<root>)
```

With neither a file nor `MINDMELD_KB`, or a file that doesn't parse, the line is the error
`config missing or does not parse (<path>)`, repaired by `mindmeld init`.

Moved config keys are warning-level drift with a hand-edit or
`mindmeld update --config` repair. The retired `[install].skills_dir` key names
its destination under `[adapters.<default>.install].skills_dir`; until migration,
it applies only to the resolved default adapter, not every managed harness.
An explicit destination wins. Unrecognized keys under `[execution.classes]`
are retained and warned about for manual review; they are not guessed into an
executor mapping or an adapter and do not block installation.

### Adapter and instruction-file layout

Two lines, both deferring to the same predicates `init` uses rather than re-deriving
either — a hand-kept second copy of "which adapters exist" is how this repo already lost
a skill from the health check once.

Each selected adapter is checked independently: `claude-code` and `oh-my-pi` are
supported; the unbound default is `claude-code` unless explicitly configured.
Unsupported configured or targeted names are errors, not autodetection requests.
Selection failures identify `[install].adapter`, `[install].adapters`, or
`--adapter`, with the unsupported name appearing once in the diagnostic. They
remain shared `[doctor]` errors because no valid harness target was selected;
the remaining shared checks still run.

The instruction-file layout is classified for each checked harness. OMP
reports `AGENTS.md present (native instructions and @includes)` and does not
require or warn about a missing `CLAUDE.md` shim. A legacy Claude-only KB needs
the migration below before OMP can read its neutral instructions.
The following shim states apply specifically to Claude Code:

| Line | Meaning | Repair |
|---|---|---|
| `✓ [doctor/claude-code] AGENTS.md present, CLAUDE.md shim materialized` | the healthy state — the shim's body is exactly `@AGENTS.md` | — |
| `− [doctor/claude-code] AGENTS.md present, CLAUDE.md shim missing — run 'mindmeld update'` | the neutral file exists but the adapter hasn't generated the shim on this machine yet | `mindmeld update` |
| `− [doctor/claude-code] CLAUDE.md is not the generated shim — left alone` | `CLAUDE.md` exists with a body that isn't the generated shim — either you replaced it on purpose, or it couldn't be read; either way there's nothing to repair | none |
| `− [doctor/claude-code] legacy CLAUDE.md at the KB root, no AGENTS.md — follow 'Migrating a pre-split KB' in <kb>/docs/mindmeld/troubleshooting.md` | a KB scaffolded before the neutral file existed — it still works under this harness, it's just lost portability | the written migration, a few manual edits — see [Troubleshooting](../troubleshooting.md#migrating-a-pre-split-kb) |
| `✗ [doctor/claude-code] no instruction file at the KB root — run 'mindmeld update'` | neither file exists | `mindmeld update` |

The legacy line names the stamped copy of the troubleshooting page by absolute path when
it's on disk; a KB that predates the guide stamp gets `in the troubleshooting guide`
instead, since a path the reader can't open helps nobody. Unsupported selection
repairs name the actual source: set `[install].adapter` to a supported harness,
set `[install].adapters` to supported distinct names, or pass a supported
`--adapter`. Reinstalling cannot repair an invalid selection. Invalid selected
native layouts report their own key or environment repair rather than falling back
to another harness's paths. Relative skills directories, HOME itself and directories above it are rejected;
their repair names `[adapters.<name>.install].skills_dir`, allows an absolute path
or a path beginning with `~/`, and explicitly excludes HOME and the directories above it.

Full symptom/cause/fix writeup, including the migration: [Troubleshooting](../troubleshooting.md).

### Skill and hook ownership

Each adapter skill (`spawn-session`, `wrap-session`, `kb-ticket`, `voice-distill`,
`pr-review`, `mine-review`, `hotfix-session`, `ideation-session`) and the pulse hook get one of four states:

| State | Meaning | Severity |
|---|---|---|
| linked to checkout | a symlink resolving to `<repo>/skills/<name>` | OK |
| linked elsewhere | a symlink, but to a different target — another sync system got there first | warn, repair: `mindmeld update` |
| installed as a real path | a real file or directory, not a symlink. `--copy`'s normal shape | OK as `… installed as a current copy` when its content matches the checkout; otherwise warn, repair: `mindmeld update` (or `mindmeld update --copy` for a copy install) |
| missing or dangling | nothing there, or a symlink whose target is gone | error, repair: `mindmeld update` |

The real-path repair carries the `--copy` alternative because a plain `update` re-links a
copy install into a symlink one — the repair for a foreign writer, not for a posture you
chose. The line reads `… installed as a real path, not linked to the checkout — run
'mindmeld update' (or 'mindmeld update --copy' for a copy install)`. Targeted
and migration commands retain their `--adapter` and `--config` flags in the
copy alternative, including targeted commands offered to avoid layout blockers.
Before the first install the same alternative uses `mindmeld init --copy`.

### Pulse wiring

For `oh-my-pi`, doctor checks `extensions/mindmeld/index.ts` and its sibling
`mindmeld.json` under the active native agent directory. Healthy lines read
`Oh My Pi pulse extension linked to checkout` and `Oh My Pi pulse config current`.
Missing/dangling extension or missing/stale config is an error in `auto`, a warning
in `print`, and an OK line ending `— hooks off (per config)` in `off`; print-mode repairs are manual instructions from `mindmeld update`.
Neither opt-out mode removes previously installed wiring.

For `claude-code`, the `SessionStart` entry in `~/.claude/settings.json` follows
`[install].hooks`, because config decides whether mindmeld was meant to write it:

| `[install].hooks` | Line | Severity | Repair |
|---|---|---|---|
| `auto` (or unset) | `✗ [doctor/claude-code] settings.json SessionStart hook not wired — run 'mindmeld update'` | error | `mindmeld update` |
| `print` | `− [doctor/claude-code] settings.json SessionStart hook not wired — wire the SessionStart hook by hand — 'mindmeld update' prints the snippet in print mode` | warn | paste the snippet |
| `off` | `✓ [doctor/claude-code] settings.json SessionStart hook not wired — hooks off (per config)` | OK | none, this is the configured state |

The same split as the MCP registration below: an opt-out you configured must not turn the
machine red.

Under `print` the snippet comes from `update` once the instance is initialized, and from
`init` before the first install, so the line reads `… 'mindmeld init' prints the snippet in
print mode` on a machine with no instance yet.

### Owner identity

`[kb] owner` gets a matching classification, not a bare stat of `people/{owner}/`: an
ambiguous KB (more than one identity home) warns and names all of them; an unset owner
sitting next to exactly one identity home warns and carries the edit that adopts it; a
configured owner that disagrees with the KB's real identity home warns and carries the
edit that points it at the right one; a missing identity home warns, informational only.
The two repairs are hand edits, because `mindmeld.toml` is yours and `init` won't reassign
an owner once stamped:

```text
− [doctor] owner unset — this KB's identity home is "<home>" — set [kb] owner = "<home>" in mindmeld.toml
− [doctor] configured owner "<slug>" is not this KB's identity home "<home>" — voice captures fork here — set [kb] owner = "<home>" in mindmeld.toml
```

### qmd collections

The KB-root collection is required — missing it is an error. Two more collections are
classified only once the KB-root one resolves: `candidates` and `patterns`, the mining
lane's scoped-recall targets. Each is one of registered-and-excluded (OK),
registered-but-not-excluded-from-default-queries (warn — every promoted article comes
back twice), or not-registered (error). Every one of these takes `mindmeld update` as its
repair: `update` registers the missing collections and excludes the scoped pair, and it
never embeds. A collection it just registered is reported as `qmd collection <name>
registered — run 'mindmeld reindex' to embed it`, because an empty collection answers
nothing until `reindex` fills it. Before the first install the repair is `mindmeld init`.

### Session archive

Reads the sweep stamp against the live session store's newest activity, never the
archive's own contents (reclamation can legitimately drain it to empty). Four states
(the third and fourth split on the grace described below): no
live sessions and no stamp (OK, nothing to archive); live sessions and no stamp (error —
this machine has never swept, real data loss in progress); stamp at or after the newest
live session (OK, swept, with totals); a stamp that exists but is unreadable, records no
sweep time, or is dated more than a minute in the future (warn, `session archive stamp
… — last sweep time unknown`, repaired by `mindmeld mine archive`); stamp behind the newest live session (warn, N
sessions newer). A spool configured outside `$HOME` is a separate error — the mining
ledger can't record a path it can't express `~`-relative. Any unreadable spooled entry
adds its own warn line.

A session newer than the stamp counts as missed only once it has been quiet for
`[mining].min_idle` (default `30m`). One still inside that window is presumed live — the
miner reads it the same way — and the next sweep takes it, so `mindmeld mine archive`
couldn't clear it anyway. Those ride the OK line as a suffix instead of a warning:

```text
✓ [doctor] session archive swept 2h ago (4 archived, 1 reclaimed) — 1 active session(s) since, taken by the next sweep
− [doctor] session archive last swept 2h ago, 3 sessions newer — run 'mindmeld mine archive'
```

The warn counts missed sessions only. `min_idle = "0"` turns the grace off: every newer
session is missed, as before the grace existed. See [config.md#mining](../config.md#mining).

### Scheduled mining

One line on [`mine schedule`](mine.md#mine-schedule). Off is fine and says so. Once
installed, it is an error when mining isn't happening: the scheduler dropped the job, the
installed command is gone, `local_model` was unset, no run for three days, a run that
mined nothing with sessions waiting, or `dry_alarm` mined sessions in a row with no
finding. It is a warning when runs are paused on a full review queue, or when the
installed command or interval no longer matches the current one.

```text
✓ [doctor] scheduled mining off (opt in with 'mindmeld mine schedule install')
✗ [doctor] scheduled mining mined nothing 12m ago with 4 session(s) waiting: local model unreachable at http://localhost:11434
```

### Guide freshness

`doctor` compares the guide copy stamped into your KB (`{kb.root}/docs/mindmeld/`)
against the shipped catalog the same way it treats a skill — by classifying, not by
testing that files exist. It runs right after the qmd collection checks and only once
the KB root resolves. Lines it can print:

| Line | Meaning | Repair |
|---|---|---|
| `✓ [doctor] docs current in <kb>/docs/mindmeld (N pages, <version>)` | every page carries the marker and matches this build byte-for-byte | — |
| `− [doctor] docs missing from <kb>/docs/mindmeld (N of M) — run 'mindmeld update'` | pages were never stamped (a KB that predates the guide) | `mindmeld update` |
| `− [doctor] docs stale in <kb>/docs/mindmeld (N page(s) stamped <old>, running <new>) — run 'mindmeld update'` | the stamped marker names an older version than the binary you're running | `mindmeld update` |
| `− [doctor] docs locally modified: N page(s) in <kb>/docs/mindmeld are not mindmeld-managed — delete the edited guide pages in <kb>/docs/mindmeld, then run 'mindmeld update'` | a page lost its `mindmeld_managed` marker. It's yours now, and the engine won't overwrite it | delete the file, then `mindmeld update` |
| `− [doctor] docs orphaned: N page(s) in <kb>/docs/mindmeld are no longer shipped — run 'mindmeld update'` | a marked page whose topic no longer exists upstream; `update` prunes it | `mindmeld update` |
| `− [doctor] <kb>/.mindmeld/schema.toml does not exclude "docs" from [scope].exclude_dirs — mindmeld lint will gate the guide pages — add "docs" to [scope].exclude_dirs in <kb>/.mindmeld/schema.toml` | your KB forked its lint schema before the shipped one excluded `docs` | one-line edit to your fork |
| `− [doctor] <kb>/docs/mindmeld is not gitignored — mindmeld sync refuses a dirty tree — add "docs/mindmeld/" to <kb>/.gitignore` | your KB's `.gitignore` predates the guide being made machine-local, so the stamped copy lands untracked and `mindmeld sync` refuses the dirty tree | add `docs/mindmeld/` to `<kb>/.gitignore` |
| `− [doctor] docs not shipped with this install (ring: <root>) — upgrade mindmeld` | a checkout or package that predates the guide — informational, never a failure | upgrade |

One more line covers the rest of the KB's `.gitignore`, on a KB that is in git. `init`
and `update` stamp that file only when it's absent, so a pattern a later release ships
never reaches an older KB:

`− [doctor] <kb>/.gitignore is missing N shipped line(s): <patterns> — add them to that file
and commit it; to decline one, add it commented out`

A pattern your own rules already cover isn't listed. If the file is absent altogether, the
line says so and the repair is `mindmeld update`, which stamps it.

Before the first install the three `run 'mindmeld update'` repairs say `run 'mindmeld init'`.
Several can print in the same run (stale pages plus one orphan, say); missing is
reported on its own only when nothing is stale or modified. See
[mindmeld docs](docs.md) for the install step these lines describe.

### Config drift

Right after the config line, `doctor` reads `mindmeld.toml` against a small table of keys
releases have moved, removed or introduced. It never edits the file. A clean config
prints nothing, and so does one that is absent, unreadable or doesn't parse —
`config parses` already owns reporting those.

| Line | Meaning | Repair |
|---|---|---|
| `− [doctor] [mining.recurrence] reindex_timeout has moved to [reindex] timeout — the value here is ignored — edit mindmeld.toml by hand, or run 'mindmeld update --config'` | the file still sets a key at its old path; the release reads the new one, so the old value does nothing | edit the file, or `mindmeld update --config` |
| `− [doctor] [mining.recurrence] reindex_timeout has moved to [reindex] timeout — the value here is ignored ([reindex] timeout already set — old key is ignored) — edit mindmeld.toml by hand, or run 'mindmeld update --config'` | the same, with the new key already set too — the old line is dead weight | the same |
| `− [doctor] <key> is no longer read — remove it — edit mindmeld.toml by hand, or run 'mindmeld update --config'` | the file sets a key no release reads any more | the same |
| `− [doctor] [mining.recurrence] reindex_timeout has moved to [reindex] timeout — the value here is ignored — edit mindmeld.toml by hand` | the same move, written in a shape `update --config` declines to rewrite (anything but a single-line `key = value` under its own `[table]` header) | edit the file — the `--config` clause is dropped rather than promise a rewrite that would refuse |
| `✓ [doctor] config: 5 newer key(s) unset, defaults in force — [reindex] timeout (10m), [install] mcp (auto), [execution] record_executor (true), [defaults] dossier_archive_dir (<dossier_dir>-archive), [recall] pattern_limit (10)` | informational, never a warning: keys added since v0.4.0 that the file doesn't set, each with the default in force | none — set one only to change it |

The repair names the file actually loaded, so a legacy `spawn.toml` reads `edit spawn.toml
by hand`. A `MINDMELD_KB` instance with no config file has nothing to read, so this check
prints nothing there.

The unset line lists only the keys the file really leaves out, so it shrinks as you set
them and disappears once none are left. `mindmeld update` reports the same moved and
removed keys, `mindmeld mine` and `mindmeld reindex` print the moved-key sentence when
they hit one, and `update --config` is the opt-in rewrite — see
[mindmeld update](update.md#config-drift).

### Dossier archive root

Right before the MCP lines below, `doctor` classifies the root `ritual.archive` (the
mcp plane) moves a wrapped dossier to — the same overlap precondition that verb itself
refuses on, checked here so a misconfiguration surfaces before a real wrap ever reaches
it. Read-only, like every other classification in this walk: it never creates the
archive root, resolving as much of the path as already exists on disk and leaving the
rest lexical. Nothing prints at all when `defaults.dossier_dir` isn't configured —
`ritual.archive` itself is unreachable without one.

| Line | Meaning | Repair |
|---|---|---|
| `✓ [doctor] dossier archive root: default sibling in use (<path>)` | `defaults.dossier_archive_dir` is unset; the engine's own default (a `<basename>-archive` sibling of `dossier_dir`) resolves cleanly | — |
| `✓ [doctor] dossier archive root: explicitly configured and valid (<path>)` | `defaults.dossier_archive_dir` is set and disjoint from `dossier_dir` | — |
| `✗ [doctor] dossier archive root <path> overlaps dossier_dir <path> — ritual.archive refuses to run until they're disjoint` | the configured or defaulted archive root is nested under (or nests) `dossier_dir`, symlinks resolved before the comparison | move `dossier_archive_dir` outside `dossier_dir` |

### Adapter manifest and host diagnostics

Each configured adapter ships a machine-readable capability manifest beside its notes —
`adapters/<adapter>/manifest.json`, stamped into `{kb.root}/adapters/<adapter>/` the
same marker-guarded way notes.md is (current, stale, missing, or locally modified —
the same four states [Adapter and instruction-file layout](#adapter-and-instruction-file-layout)
describes for notes.md, reported here for the manifest instead; a missing or stale one
takes the reinstall repair, `run 'mindmeld update'`). Once that file
classifies as readable, `doctor` goes further than presence: it parses the manifest and
diagnoses what it says about this host, before a session ever declares a chunk graph.

A Claude Code manifest that claims `follow: self` is also held to it. With
`[defaults] worktree_dir` inside `permissions.additionalDirectories` the line is
`✓ [doctor/claude-code] worktree_dir allowed in <settings> — sessions follow their own
worktree`; without it, a warning that the manifest claims `follow: self` but the
settings file does not allow `worktree_dir`, repaired by `mindmeld update`.

Three diagnostics, each reading the resolved KB routing policy
(`policy/chunk-routing.md`, or the engine defaults when nothing is configured) and
`[adapters.<name>.execution.classes]` alongside that adapter's manifest:

- **Policy class coverage.** For every class a routing rule targets (`class:`) or
  floors (`min:`), one line naming whether the manifest's own `classes` list actually
  offers it. A gap warns — never errors — but never predicts the alternative either:
  this check runs before any chunk is declared, so it cannot see what a given chunk's
  own `fallback` will actually offer once one is. That could be main-thread (an unset
  `fallback` defaults to `[main-thread]`, and `Manifest.Validate` requires main-thread
  true on every valid manifest, so it's always legal), another delegable class the
  manifest DOES list (a `class`+`min` range can name a delegated alternative just as
  legally), or — an explicit `fallback`, or a reroute's `class`-only and `class`+`min`
  shapes, which replace `fallback` outright, may leave both out — nothing at all, in
  which case the gap is refused outright at claim time rather than absorbed by
  anything this check could have named in advance. The line says only what it actually
  knows: `not offered by the adapter — this host cannot fill it; a chunk routed there
  needs an alternative in its own offer`. A rule naming `main-thread` itself is never
  reported on — that target is unconditionally available on every valid manifest.
- **The no-per-child collapse.** When the manifest declares `per_child_class: false`,
  every delegated chunk actually runs as the one class its `classes` list names,
  whatever class its own request preferred — `Manifest.Validate` requires exactly one
  class in this state, so there is no ambiguity about which. One line, naming that
  class: OK when `[adapters.<name>.execution.classes]` maps it, since that is a cost decision
  and not a fault; a warning with the table edit as its repair when it doesn't. Silent
  when the manifest can't delegate at all (`children: false`), or when it CAN select a
  class per child — there is nothing to collapse in either case.
- **What this cannot tell you.** No line, by design: a chunk's own required
  capabilities (`required_capabilities`) are declared per chunk at `chunk.declare` —
  nothing outside a chunk, not the routing policy's defaults and not an adapter's own
  notes, declares one as required in advance, so there is nothing for a pre-session
  check to compare against. A line saying so would report no state, so it is stated
  here instead; a quiet result above is not a clean bill of health on capabilities.

An absent or invalid manifest degrades rather than crashing: a manifest that isn't
shipped or installed yet reports nothing beyond the freshness line above (there is
nothing to diagnose); one that reads but fails to parse or validate as a capability
manifest — a stale stamp from a schema that has since changed, most likely — gets one
line naming the parse failure (the parse is strict, and it's the same one
`chunk.declare` uses, so a stamp `doctor` flags is exactly one a declare would refuse),
and every diagnostic above it is skipped rather than reasoning over a manifest known to
be wrong.

### Executor class mapping

One line per portable class (`mechanical`, `balanced`, `deep`) per checked adapter
classifies `[adapters.<name>.execution.classes]`, not merely its presence. Different
harnesses may map the same portable class to entirely different native executors.

| State | Meaning | Severity |
|---|---|---|
| mapped | a distinct entry in that adapter's class table | OK |
| collapsed | multiple classes share the executor; a cost decision, not a fault | OK, naming the classes that share it |
| unmapped | delegated execution uses the host default, recording a blank executor ID | warn; add entries to that adapter's table |

A fresh install with no class mappings reports unmapped classes, never an error.
Legacy `[execution.classes]` entries with nonempty strings or non-string values
instead produce a migration error and skip misleading unmapped-default reporting.
Fresh chunk claims and declarations are blocked, but MCP initialization, unrelated
tools, and existing-work recovery remain available under their normal gates.
`mindmeld update --config` migrates supported shapes, preserving existing destination
values, including explicit empty ones. Restart each harness's Mindmeld MCP server
after migration; its configuration is a startup snapshot. All-empty legacy string
entries do not block work or ordinary init/update; they remain config drift that
`mindmeld update --config` removes. Unsafe source shapes or ambiguous/unsupported
adapter defaults require manual repair. See the
[MCP admission boundary](mcp.md#executor-mapping-migration).

Repairs name the exact adapter table. Claude suggestions are `haiku`, `sonnet`,
and `opus` when they do not collapse existing mappings. OMP has no manufactured
class defaults: map native agent-definition names and configure their models via
agent frontmatter or `task.agentModelOverrides`, not provider/model IDs in
Mindmeld. For OMP, doctor also warns when a mapped name is neither a bundled
agent nor defined in the agent directory's `agents/` or this directory's
`.omp/agents/`. An extension package can supply agents doctor does not see. `[execution].record_executor` stays global. See the worked setups in
[Adapters](../adapters.md) and [Configuration](../config.md#execution).

This check alone cannot tell you whether the checked adapter can actually
*fill* a mapped class — that's a question about the adapter's own declared
capabilities, not about `mindmeld.toml`'s opaque string table, so a mapped or collapsed
line here is silent on it. [Adapter manifest and host diagnostics](#adapter-manifest-and-host-diagnostics)
answers the part of that question the adapter's shipped manifest can answer BEFORE a
session starts: whether a class the routing policy targets or floors is one the
manifest's `classes` list actually offers. It still can't tell you whether a specific,
not-yet-declared chunk will be satisfiable — that remains a per-session fact only
`chunk.declare`'s real manifest and spec set can resolve.

### MCP surface and registration

The walk covers two independent facts about the control plane.

The shared check, before the harness-local blocks, names the served `mindmeld mcp`
surface from pure data — no server started, no network:

```text
✓ [doctor] mcp: 21 tools, 12 resources, spawn-session v1 (deprecated, resume-only) + spawn-session v2 (deprecated, resume-only) + spawn-session v3 + wrap-session v1 (deprecated, resume-only) + wrap-session v2 (deprecated, resume-only) + wrap-session v3 + hotfix-session v1, protocol 2026-07-28…2024-11-05
```

Tool count, resource count (resources plus resource templates), every embedded ritual
`(kind, version)` pair, and the protocol versions the SDK negotiates against. v1 has no
warn or error branch here — there's nothing installed yet to classify a served surface
against, so this is always OK; that comparison lands once the thin MCP-adapter skills
ship, and this line is the seam it hangs off.

Each harness-local block checks registration: whether that adapter's harness actually
points at this plane, classified the same way skill ownership is — not just "does a
file exist" but "does what's there match what `init` would have written." `doctor`
computes the same `want` the install step does (`host.MCPRegistrationFor`, shared code,
not two hand-kept derivations) and reads the harness's registration surface
(`~/.claude.json` for `claude-code`, `{agentDir}/mcp.json` for `oh-my-pi`)
to classify its state:

| State | Meaning | Severity under `auto` |
|---|---|---|
| current | the registered entry matches `want` exactly and the harness enables it | OK |
| stale | an entry exists under our name, but transport/command/args do not match — a moved checkout, different transport, or missing adapter binding | warn, repair: `mindmeld update` (by hand under `print`) |
| missing | nothing registered under our name | **error**, repair: `mindmeld update` (`mindmeld init` before the first install; by hand under `print`) |
| unreadable | the surface exists but can't be parsed as JSON, or its shape is wrong | **error**, repair: by hand — an unparseable harness config is never ours to overwrite |
| disabled | native harness policy explicitly disables Mindmeld, even if its registration is missing or stale | warn; re-enable it through the harness if desired |

The severity column above is the `auto` column; `[install].mcp` moves it, and the whole
matrix is:

| `[install].mcp` | current | stale | missing | unreadable | disabled | exit |
|---|---|---|---|---|---|---|
| `auto` | OK | warn | **error** | **error** | warn | nonzero on either error |
| `print` | OK | warn | warn | warn | warn | 0 |
| `off` | OK | warn | OK | warn | OK (`explicitly disabled`) | 0 |

Missing and unreadable are the two errors under `auto`, not warns, and either flips
`doctor`'s exit code the same way an unsupported adapter or a missing skill does.
`mindmeld mcp` is the declared integration edge — the plane every skill and ritual
ultimately reaches through — so a harness that isn't pointed at it is a harness that
can't use mindmeld at all, the same reasoning the adapter-supported check above already
applies to a typo'd `[install].adapter`. The repair is `mindmeld update`, not
`mindmeld init`, because registration is derived fresh from the checkout root on every
run rather than remembered — the same property that lets `update` re-point a moved
checkout without a destructive remove-then-add.

An explicit OMP disablement is a user choice, not drift to repair. Doctor warns
that Mindmeld MCP tools are unavailable in `oh-my-pi`; `init` and `update` leave
the registration byte-identical rather than re-enabling or re-pointing it.
Re-enable Mindmeld in OMP's native configuration to use those tools, then run
`mindmeld update --adapter oh-my-pi` if its command or binding needs repair.

Doctor also reads `.omp/mcp.json` and `.omp/.mcp.json` in the directory it runs
in. OMP ranks a `mindmeld` entry there above the user registration, so one with a
different command or binding is a warning naming the file.
Neither `mcp = "auto"` nor a targeted update overrides the disablement. Claude's
registration is independent.

An unreadable surface is its own outcome, distinct from a missing one. If the
registration file can't be parsed — a second JSON document after the first, a trailing
tail of anything but whitespace, a top-level value that isn't an object, or an
`mcpServers` of the wrong shape — this check reports `could not read the mcp
registration at <surface>` with the parse cause, and the repair is by hand. It is never
`mindmeld update`: writing over a document mindmeld just failed to understand would
destroy whatever a reader put there, so the engine refuses the write rather than
rewriting a file it can only partly parse.

Two things degrade this table rather than replacing it. `[install].mcp = "off"` reports
one line carrying both the policy and what is actually on disk —
`mcp registration: off (per config) — not registered`, or `— registered with <adapter>`,
or the unreadable line above — and never fails the run, because an opt-out the adopter
configured must not turn their machine red. Only an entry pointing somewhere unexpected, a
surface that can't be read, or the ticketing case below warns. When nothing is registered
and `[project_management].provider` is `kb` (the default), the line adds that
spawn-session, wrap-session and kb-ticket have no ticket verbs in that harness, and how to
get them back. Reporting the observed state alongside the
policy is the point, because "off and registered by hand" and "off and absent" are
different situations and a line that only echoed the policy couldn't tell them apart.
`[install].mcp = "print"` runs the same classification but degrades BOTH errors to warns:
mindmeld never promised to write the registration under `print`, so neither its absence
nor a surface it can't parse is a failed install. For the same reason the repair on a
stale or missing entry isn't `mindmeld update` — update never writes the entry under
`print`, so re-running it can't clear the line — but the hand edit, with the command to
copy coming from update's output:
`register by hand — 'mindmeld update' prints the command in print mode`. The unreadable
line keeps its own by-hand repair under `print`; only its severity moves. When
adapter selection is invalid, registration checking emits nothing: the shared
selection error already names the source and repair, so a second line would add
noise rather than information.

## Output

Ends in a summary block:

```text
== doctor: all required organs present ==
== doctor: all required organs present, N warnings ==
   <repair>
== doctor: N check failed — repair: <repair> ==
== doctor: N checks failed, N repairs ==
   <repair>
   <repair>
```

One distinct repair follows `repair:`; more than one lists every distinct fix a
failing or warning line named, deduplicated. Quitting the TUI with ctrl+c/`q` before the
walk finishes exits 130 and prints nothing — the walk never completed, so there's
nothing to summarize.

## Config it reads

`[kb]` (root, owner), `[install]` (adapter, adapters, hooks, mcp and legacy skills_dir),
`[adapters.<name>.install]` (skills_dir, hooks, mcp),
`[adapters.<name>.execution.classes]` and legacy `[execution.classes]`,
`[mining].archive_dir`, `[mining].min_idle` (the archive check's active-session grace),
`[mining].local_model`, `[mining.schedule]` (the scheduled-mining check),
`[mining.recurrence]` (the scoped-collection names) — see
[config.md#kb](../config.md#kb), [config.md#install](../config.md#install),
[config.md#execution](../config.md#execution),
[config.md#mining](../config.md#mining). Full writeup:
[doctor: ownership, not mere existence](../config.md#doctor-ownership-not-mere-existence).

## Related
- [mindmeld update](update.md) — the repair for most `doctor` findings on an initialized
  instance, and for a stale checkout
- [mindmeld init](init.md) — the first install, and the repair before an instance exists
- [Configuration](../config.md) — the full ownership-classification reference
- [Adapters](../adapters.md) — what each configured adapter owns
- [Troubleshooting](../troubleshooting.md) — every line above, by symptom
