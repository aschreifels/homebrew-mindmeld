# Troubleshooting

`mindmeld doctor` is the diagnostic entry point — every row below is a line it can print,
paired with what caused it and the command that clears it. Run `mindmeld doctor --plain`,
find the line, jump to the row.

Repairs read `mindmeld update` throughout because that's what `doctor` names once an
instance exists (a config that loads and a KB root that validates). Before then the same
lines say `mindmeld init` — the one command that can create the instance in the first place.

## Symptom → cause → fix

| Symptom | Cause | Fix |
| --- | --- | --- |
| `✗ [doctor] config missing or does not parse (<path>) — run 'mindmeld init'` | No `mindmeld.toml` (or legacy `spawn.toml`) at `$XDG_CONFIG_HOME/ai` or `~/.config/ai`, or the file fails to parse | `mindmeld init` |
| `✓ [doctor] no mindmeld.toml — running on MINDMELD_KB (<root>)` | Not a problem: no config file, but `MINDMELD_KB` names the KB root, which is a valid way to run. `update` works on it; only `init` would write a `mindmeld.toml` | none — informational |
| `✗ [doctor] kb root missing or unset — run 'mindmeld init'` | `[kb].root` is unset, or the directory it points at doesn't exist. `mindmeld update` reports the same condition as `− [update] kb root <path> does not exist — skipped the KB steps; run 'mindmeld init'` and skips every KB step, so it never stands up a fresh KB that `init` would then refuse to clone over | `mindmeld init` |
| `✗ [doctor] qmd missing — <command>`, or `✗ [doctor] qmd collection check skipped (qmd missing)` | `qmd` isn't on `PATH`. `init`'s index step fails outright without it, and `update` warns and skips collection registration. `<command>` is the install the machine can run: `npm install -g @tobilu/qmd`, `bun install -g @tobilu/qmd && bun pm -g trust --all`, both of those joined with `or`, or `needs Node first (qmd runs under node) — install it however you manage Node, then: npm install -g @tobilu/qmd or bun install -g @tobilu/qmd && bun pm -g trust --all` when no npm or bun works | Run the command the line prints, then `mindmeld update` (`mindmeld init` on a machine with no instance yet). For a Node-first line, install Node through your version manager first — mindmeld never installs it |
| `− [doctor] skill <name> linked outside the checkout (<target>) — run 'mindmeld update'` | Another sync system owns the skill at the checked adapter's skills path | `mindmeld update` |
| `− [doctor] skill <name> installed as a real path, not linked to the checkout — run 'mindmeld update' (or 'mindmeld update --copy' for a copy install)` | A copy whose content differs from the checkout: a stale `--copy` install, or a foreign writer. A current copy reports OK | `mindmeld update` — or `mindmeld update --copy` if you installed with `--copy` originally, see [mindmeld update](commands/update.md) |
| `✗ [doctor] skill <name> missing or dangling — run 'mindmeld update'` | Nothing installed at that path, or the symlink's target is gone | `mindmeld update` |
| `− [doctor] hook kb-pulse.sh linked outside the checkout (<target>) — run 'mindmeld update'`, `− [doctor] hook kb-pulse.sh installed as a real path, not linked to the checkout — run 'mindmeld update' (or 'mindmeld update --copy' for a copy install)`, or `✗ [doctor] hook kb-pulse.sh missing or dangling — run 'mindmeld update'` | Same ownership drift as a skill, but for the SessionStart hook script | `mindmeld update` (or `update --copy`, as for a skill) |
| `✗ [doctor] settings.json SessionStart hook not wired — run 'mindmeld update'` | The hook entry is missing from `~/.claude/settings.json`, and `[install].hooks` is `auto` (or unset), so mindmeld was meant to write it | `mindmeld update` |
| `− [doctor] settings.json SessionStart hook not wired — wire the SessionStart hook by hand — 'mindmeld update' prints the snippet in print mode` | `[install].hooks = "print"`: mindmeld never writes `settings.json` in this mode, so the warn is the configured state until you paste the snippet (see [Configuration](config.md#install)) | Run `mindmeld update` (`mindmeld init` before the first install, and the line says so), copy the snippet it prints into `~/.claude/settings.json` |
| `✓ [doctor] settings.json SessionStart hook not wired — hooks off (per config)` | `[install].hooks = "off"`: you opted out of the write | none, or set `[install].hooks = "auto"` and run `mindmeld update` |
| Unsupported adapter selection | A configured or targeted name is neither `claude-code` nor `oh-my-pi` | Correct `[install].adapter`, `[install].adapters`, or `--adapter`, then run `mindmeld update` |
| `− [doctor] AGENTS.md present, CLAUDE.md shim missing — run 'mindmeld update'` | Claude Code's instruction bridge is absent; this check does not apply to OMP, which reads `AGENTS.md` natively | `mindmeld update` |
| `− [doctor] CLAUDE.md is not the generated shim — left alone` | `CLAUDE.md` exists but its body isn't the two-line `@AGENTS.md` shim the adapter would generate — either you replaced it with real content, or it couldn't be read. No repair, on purpose: an adopter who takes over a generated file is exercising a right, not causing drift | none — informational only |
| `− [doctor] legacy CLAUDE.md at the KB root, no AGENTS.md — follow 'Migrating a pre-split KB'` | Legacy instructions still live in `CLAUDE.md`; Claude can read them, but OMP requires the native neutral file. Installation leaves your instruction content alone | Follow the manual migration below |
| `✗ [doctor] no instruction file at the KB root — run 'mindmeld update'` | No instruction file usable by the checked adapter: OMP requires `AGENTS.md`, whereas Claude also recognizes legacy `CLAUDE.md` | `mindmeld update`; migrate legacy Claude-only content manually |
| `Oh My Pi pulse extension missing or dangling` or `Oh My Pi pulse config missing or stale` | The native extension/config under `{agentDir}/extensions/mindmeld/` is missing or behind this instance; `auto` errors, `print` warns, `off` reports it on an OK line | `auto`: `mindmeld update`; `print`: follow its manual instructions; `off`: no automatic wiring |
| OMP `/mcp` does not show `mindmeld`, or skills are absent | Wrong profile/environment, stale `skills_dir`, or the running session has not reloaded installed wiring | Match the install environment/profile, inspect `skills_dir`, run `mindmeld update`, restart/reload OMP, and inspect `/mcp` and `/skill:spawn-session` |
| Pulse cache looks stale, or a new session opens with no context | `wiki/_hot.md` is derived-local — absent on a fresh clone, or stale because nothing has regenerated it since the last close | `mindmeld hot` |
| `− [doctor] <kb>/.mindmeld/schema.toml does not exclude "docs" from [scope].exclude_dirs — mindmeld lint will gate the guide pages — add "docs" to [scope].exclude_dirs in <kb>/.mindmeld/schema.toml` | Your KB forked its schema (`{kb}/.mindmeld/schema.toml` exists) before the shipped schema excluded `docs` | Add `"docs"` to `[scope].exclude_dirs` in `{kb}/.mindmeld/schema.toml` |
| `− [doctor] docs missing from <dir> (N of M) — run 'mindmeld update'` | Catalog pages were never stamped into `{kb}/docs/mindmeld/` | `mindmeld update` (or `mindmeld docs install` — same step) |
| `− [doctor] docs stale in <dir> (N page(s) stamped <old>, running <new>) — run 'mindmeld update'` | Stamped pages carry an older `mindmeld_version` marker than the build you're running | `mindmeld update` (or `mindmeld docs install` — same step) |
| `− [doctor] docs locally modified: N page(s) in <dir> are not mindmeld-managed — delete the edited guide pages in <dir>, then run 'mindmeld update'` | You (or something else) edited a stamped page and removed its `mindmeld_managed` marker | Delete the file — the next `docs install` or `update` writes the shipped page back |
| `− [doctor] docs orphaned: N page(s) in <dir> are no longer shipped — run 'mindmeld update'` | A page you have locally was removed from the catalog upstream | `mindmeld update` |
| `− [doctor] <kb>/docs/mindmeld is not gitignored — mindmeld sync refuses a dirty tree — add "docs/mindmeld/" to <kb>/.gitignore` | The guide copy is machine-local (each machine's `update` stamps its own); a `.gitignore` written before that lands the copy untracked, which `mindmeld sync`'s dirty-tree preflight then refuses | Add `docs/mindmeld/` to `<kb>/.gitignore` |
| `− [doctor] <kb>/.gitignore is missing N shipped line(s): <patterns> — add them to that file and commit it; to decline one, add it commented out` | The KB was scaffolded before a release added those patterns, and nothing rewrites a `.gitignore` you own | Add the lines and commit, or add one as a comment (`# .obsidian/`) to decline it |
| `− [kb-scaffold] <kb> already held files and is not a git repository — git init skipped, nothing committed — …` | The KB root is an existing folder outside git, so mindmeld left it that way rather than committing your files | Nothing, if something else syncs the folder. Otherwise run `git init` there, then `mindmeld update`. See [mindmeld init](commands/init.md#pointing-it-at-an-existing-notes-folder) |
| `− [doctor/<harness>] mcp registration: off (per config) — not registered; [project_management] provider is "kb", …` | `mcp = "off"` with KB ticketing on: the ticket verbs only exist on the plane, so ticketing refuses in every ritual | Set `mcp = "auto"` for that harness and run `mindmeld update`, or register `mindmeld mcp --adapter <harness>` by hand |
| `− [doctor] docs not shipped with this install (ring: <root>) — upgrade mindmeld` | A managed install, or a checkout, that predates the docs organ — the guide isn't in this build at all | `brew upgrade mindmeld` then `mindmeld update` |
| `✗ [doctor] qmd collection not registered — run 'mindmeld update'`, or `✗ [doctor] qmd <candidates\|patterns> collection '<name>' not registered — run 'mindmeld update'` | The KB-root collection, or one of the two scoped collections the mining lane searches, was never registered with qmd (or was removed) | `mindmeld update` registers it, then `mindmeld reindex` to fill it — `update` never embeds, and says so: `qmd collection <name> registered — run 'mindmeld reindex' to embed it` |
| `− [doctor] qmd <candidates\|patterns> collection '<name>' registered but not excluded from default queries — run 'mindmeld update'` | The scoped collection exists but still answers default queries, so every promoted article comes back twice | `mindmeld update` excludes it |
| `− [doctor] adapter notes\|manifest missing: <path> — run 'mindmeld update'`, `… stale in <path> — run 'mindmeld update'`, or `− [doctor] templates stale in <dir> (N of M) — a shipped correction hasn't reached this KB — run 'mindmeld update'` | The engine-stamped adapter files, or the seed-tracked templates, are behind this build | `mindmeld update` |
| Executor class unmapped for an adapter | No `[adapters.<name>.execution.classes]` entry for that class. Suggestions are adapter-specific: Claude model nicknames must not become OMP mappings; OMP needs native agent names with native model configuration. | Add entries to that adapter's table, or leave unmapped to use the host default with blank recorded executor. `mindmeld update --config` migrates legacy global classes while preserving existing destination values; unsafe source shapes or ambiguous/unsupported defaults require manual repair. |
| `✗ [doctor] session archive never run, N live sessions at risk — run 'mindmeld mine archive'`, or `− [doctor] session archive last swept <age>, N sessions newer — run 'mindmeld mine archive'` | This machine has never swept, or the sweep is behind by N sessions that have been quiet for at least `[mining].min_idle`. Sessions newer than that window are still live, and show on the OK line as `— N active session(s) since, taken by the next sweep` | `mindmeld mine archive` |
| `− [doctor] session archive stamp is unreadable — last sweep time unknown, N live session(s) unchecked — run 'mindmeld mine archive'` (or `records no sweep time`, `is dated in the future`) | The sweep stamp exists but its time can't be used: a damaged file, or a clock that moved | `mindmeld mine archive` rewrites it |
| `− [doctor] owner unset — this KB's identity home is "<home>" — set [kb] owner = "<home>" in mindmeld.toml` | `[kb].owner` isn't set, and the KB already carries exactly one identity home at `people/<home>/` | Add `owner = "<home>"` under `[kb]` in `mindmeld.toml`, so this machine adopts the KB's identity instead of scaffolding a second one |
| `− [doctor] configured owner "<slug>" is not this KB's identity home "<home>" — voice captures fork here — set [kb] owner = "<home>" in mindmeld.toml` | `[kb].owner` names a different person than the KB's identity home, so voice captures land in two places | Set `[kb].owner` to the identity home. `init` won't reassign an owner once stamped |
| `− [doctor] [<table>] <key> has moved to [<table>] <key> — the value here is ignored — edit mindmeld.toml by hand, or run 'mindmeld update --config'` (or `<key> is no longer read — remove it`; the line ends at `by hand` when `update --config` would decline that shape) | `mindmeld.toml` still sets a key a release moved or removed, so the value does nothing. The `✓ [doctor] config: N newer key(s) unset, defaults in force — …` line beside it is informational | Edit the file, or `mindmeld update --config` — it backs the file up, rewrites only those lines, and keeps your comments. It refuses a read-only file (`— edit by hand: mindmeld.toml is read-only`). See [Config drift](commands/update.md#config-drift) |
| MCP registration stale or missing | The active surface (`~/.claude.json` for Claude; `{agentDir}/mcp.json` for OMP) lacks `mcpServers.mindmeld` or points at an old command | `auto`: `mindmeld update`; `print`: follow its manual registration instructions; `off`: registration is deliberately skipped |
| `✗ [doctor] could not read the mcp registration at <surface>: <cause> — fix the registration surface by hand` | Invalid JSON or malformed `mcpServers`; mindmeld refuses to rewrite a partially understood file | Fix the named surface's JSON by hand, then run `mindmeld doctor`; `off` reports the problem without failing |

## qmd installed but not usable

These lines come from `init`'s qmd step, not from `doctor`. They appear after an install
step finished, so the fix is about the machine, not about the package.

- **`✗ qmd installed via <npm|bun> but not on PATH — add <name>'s global bin directory to PATH`**
  The package installed, but `qmd` isn't on `PATH` in this shell. Add the global bin
  directory for that manager: `$(npm prefix -g)/bin` for npm, or `~/.bun/bin` for bun.
  Then open a new shell and run `init` again.
- **`✗ qmd installed via <npm|bun> but not ready — run: qmd doctor`** The binary is on
  `PATH`, but its launcher fails: Node or bun is missing from the environment, or a native
  library won't load. Run `qmd doctor` and fix what it reports. For bun, check that
  `bun pm -g trust --all` ran.
- **`✗ bun pm -g trust --all failed`** The trust step failed, so qmd's native dependencies
  aren't built. Run the command by hand and read its output.

A version-manager shim is the usual cause of a runtime that looks installed but isn't
usable. The shim is on `PATH` while no version is selected, so `bun` is found but
`bun --version` fails. Select a version in your version manager, then run `init` again.

## Migrating a pre-split KB

`mindmeld doctor` reports `legacy CLAUDE.md at the KB root, no AGENTS.md`, and `init` and
`update` leave the KB untouched rather than stamping anything beside it. This is a KB that predates the
harness-neutral `AGENTS.md`/`OWNER.md` split — its schema and owner context still live
inline in a single, harness-branded `CLAUDE.md`. `init` won't move that content for
you: a second instruction file this harness never reads would sit there inert, and an
`OWNER.md` stamped alongside it would be a divergent copy of context `CLAUDE.md`
already carries. The migration is a few manual edits, done once:

1. `git mv CLAUDE.md AGENTS.md`
2. In that file, replace the schema sections — Directory Structure, Frontmatter
   Conventions, Operations, Customizing the boards, Core Rules — with the two include
   lines `@OWNER.md` and `@docs/mindmeld/kb-schema.md`. Keep the orientation intro.
   This is the step that matters: the schema was inline because nothing else owned it,
   which means it never received an engine update. `docs/mindmeld/kb-schema.md` is
   re-stamped by `mindmeld update` on every upgrade — leaving the sections inline
   instead of switching to the include re-creates the exact staleness the split was
   built to end.
3. Move the `## Owner Context` section's body into `OWNER.md`.
4. Run `mindmeld update` — it stamps `OWNER.md` if still absent (fill in its owner
   context). Claude Code generates the `CLAUDE.md` shim (`@AGENTS.md`); Oh My Pi
   reads `AGENTS.md` and its includes directly, without a shim.

## Still stuck

Run `mindmeld doctor --plain` and share the output — every check it runs, in order, with
the exact symbol and message this table matches against.

## Related
- [mindmeld doctor](commands/doctor.md) — what each check does, and the order it runs in
- [Configuration](config.md) — every key referenced above, including `[install].hooks`
- [Adapters](adapters.md) — supported harnesses, migration, and native instruction handling
- [mindmeld docs](commands/docs.md) — `docs install`'s per-file states in full
