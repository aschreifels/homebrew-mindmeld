# mindmeld init

A first-time install needs six different things wired together before anything works —
config, a KB scaffold, a search index, host skills — and doing that by hand is exactly
the friction that makes an idea not worth adopting. `init` is that whole ritual in one
pass, and every step is additive-idempotent: re-running it against an already-set-up
machine is a no-op walk, never a second copy of anything.

`init` is the first-install command. Once an instance exists — a config that loads and a
KB root that validates — [`mindmeld update`](update.md) is how it stays current, and it's
what [`doctor`](doctor.md) names as the repair for everything `update` performs. `init`
is still the command `doctor` points at before any instance exists: a missing config, a
missing KB root. Re-running it on an existing machine is safe, but it asks the first-run
questions again; `update` doesn't.

## Usage

```bash
mindmeld init [--adapter NAME] [--defaults] [--copy] [--no-hook] [--no-mcp] [--dry-run] [--kb PATH] [--kb-remote URL]
```

- `--adapter NAME` — install one harness without changing `[install].adapter`;
  omitted installs every `[install].adapters` entry (or the default when unset)
- `--defaults` — accept every default without prompting
- `--copy` — copy instead of symlink
- `--no-hook` — skip wiring the SessionStart hook
- `--no-mcp` — skip registering the mcp control plane; mirrors `--no-hook`, and forces
  `[install].mcp` to `print` for this run regardless of what's configured
- `--dry-run` — report what would happen without writing
- `--kb PATH` — override the KB root for this run
- `--kb-remote URL` — clone the KB from this git URL if the KB root is empty (flag beats
  `[kb] remote_url`)

## What it does

Nine steps, in order, each reported as its own `✓`/`−`/`✗ [step] message` lines:

Before preflight, init resolves every selected adapter implementation, effective
install settings, and native layout. Unsupported selections, invalid OMP profile
environments, relative skills overrides or ones at or above HOME, and required executor migration emit
actionable `[install]` failures before configuration, KB, dependency-install, or
native-harness writes. Already-reported failures do not print a second error box.
A custom skills path cannot bypass native profile validation.
Skills overrides belong in `[adapters.<name>.install].skills_dir`; use an absolute
path or one beginning with `~/`, but never HOME itself (`~` or `~/`) or a
directory above it, however the path is spelled. Legacy
`[install].skills_dir` applies only to the configured default adapter until
`mindmeld update --config` moves it to that adapter's table.

| Step | What it writes | Idempotent how |
|---|---|---|
| preflight | nothing on its own — offers to install missing `git`/`rg`/`yq`/Obsidian via brew, and `qmd` via npm or bun (see [Installing qmd](#installing-qmd)) | re-checks presence; already-installed deps just report OK |
| identity | nothing directly — resolves KB root, owner, branch prefix, base branch for the steps below | existing config always outranks the built-in default |
| config | `~/.config/ai/mindmeld.toml` | no-op if the stamp already matches; previews a diff and asks before overwriting one that differs |
| kb-fetch | clones the KB when the root is empty and a remote is known | an existing git work tree is left alone — only its origin is checked |
| kb-scaffold | `{kb.root}/**` — see [The KB instance](../config.md#the-kb-instance) | existing files and directories are left untouched; only what's missing is filled in |
| docs | `{kb.root}/docs/mindmeld/*.md` — the guide, stamped into your KB | re-stamps only pages that changed; a page you edited (no marker) is never touched — see [mindmeld docs](docs.md) |
| hot | `{kb.root}/wiki/_hot.md` | regenerates in place; declining the prompt just defers to the first session's hook run |
| index | registers the KB-root qmd collection plus the `candidates`/`patterns` scoped collections | `qmd collection add` treats "already exists" as OK, not an error |
| install | installs the six shared skills and pulse script for each selected adapter, wires its native pulse lifecycle, allows `[defaults] worktree_dir` in Claude Code's settings, and registers `mindmeld mcp --adapter <name>`. Claude alone generates a `CLAUDE.md` shim when `AGENTS.md` exists; OMP reads `AGENTS.md` and its includes natively | collisions are backed up; native configuration is merged; instruction ownership is preserved and retained KB stamps converge under the shared policy |

Registering the control plane may rewrite a selected harness's registration file (`~/.claude.json`
or OMP's `{agentDir}/mcp.json`), which `init` does not own — so
under `[install].mcp = "auto"` (the default) it asks first, whenever a human is at the
keyboard: `--defaults` never constructs a prompter at all, the same as every other
prompt this command asks, so a scripted `init --defaults` registers without a pause.
`--no-mcp` and `[install].mcp = "print"` skip the prompt entirely and print the command
to run by hand instead; `[install].mcp = "off"` skips registration altogether.
An explicitly disabled OMP registration is left byte-identical with a warning,
even under `auto` or `print`; re-enable it through OMP when desired.

Full host-path surfaces: [Claude Code](../config.md#what-init-touches-claude-code-adapter)
and [Oh My Pi](../config.md#what-init-touches-oh-my-pi-adapter). The unbound CLI
default is `claude-code` unless `[install].adapter` says otherwise. Configure
`[install].adapters` to keep both installed; see [Adapters](../adapters.md).

### Installing qmd

qmd is the one dependency preflight installs through a package manager of its
own, npm or bun. It needs Node either way: qmd's launcher runs under `node`, and a
bun install hands off to `bun` at runtime. mindmeld never installs Node. Install it
however you manage Node (asdf, mise, nvm, brew…), then run `init`.

A package manager counts as usable only when its `--version` runs, so a version-manager
shim with no version selected doesn't count.

- **One usable:** `init` confirms the command — `npm install -g @tobilu/qmd`, or
  `bun install -g @tobilu/qmd` — and runs it on a yes.
- **Both usable:** `init` asks which one to use. Nothing is preselected.
- **Neither usable:** `init` stops, names the Node requirement and both commands, and
  installs nothing.
- **bun:** bun blocks the build scripts qmd's native dependencies need, so after the
  install `init` asks to run `bun pm -g trust --all`. That trusts every blocked script in
  bun's global packages, not only qmd's. Decline and `init` stops, with qmd not fully
  built.

Every install ends with `qmd doctor` as a readiness check. `--defaults` and
`--dry-run` never install anything. `--defaults` doesn't prompt either: it prints the
exact command for the usable runtime, or the no-runtime line, and stops there. `--dry-run`
prints the same line and carries on, as it does for every missing dependency. See
[Troubleshooting](../troubleshooting.md) for the `installed but not on PATH` and
`installed but not ready` lines.

### Pointing it at an existing notes folder

`init` never overwrites your files, and it never commits them either. If the KB root
already holds files and isn't in a git repository, `init` asks before running `git init`
there. Say no if iCloud, Dropbox or Obsidian Sync handles the folder: a `.git` directory
inside a synced folder tends to corrupt. On a yes, only the files mindmeld just stamped
are committed. Yours stay untracked until you commit them, and `mindmeld sync` waits for
that, because it refuses a dirty tree.

`--defaults` takes the no: the scaffold lands, git is skipped, and a warning says so.
A KB without git works, minus history and `mindmeld sync`. To add git later, run
`git init` in the folder yourself, then `mindmeld update`.

## Output

A collision — something already sitting at a path `init` needs — is never overwritten in
place. It's relocated to that harness's `mindmeld-backups/<surface>/` and reported as a `−`
line; when anything was actually displaced, the closing block names it and where it went,
and a clean install stays quiet instead.

The closing summary line is one of:

```text
== init complete: N landed, N degraded/skipped, N failed ==
== dry-run complete: N previewed, N degraded/skipped, N would-fail — zero writes made ==
```

`--dry-run` previews the whole plan even past a point a real run would stop at (required
deps missing), so one pass shows you everything that would happen. The closing block also
names two next steps: `mindmeld doctor`, then `mindmeld docs getting-started`.

## Config it reads

`[kb]` (root, owner, remote_url), `[defaults]` (branch_prefix, base_branch), `[install]`
(adapter, adapters, hooks, mcp), `[adapters.<name>.install]` (skills_dir, hooks, mcp),
and `[mining.recurrence]` (the scoped-collection names) — see
[config.md#kb](../config.md#kb), [config.md#defaults](../config.md#defaults),
[config.md#install](../config.md#install), [config.md#mining](../config.md#mining).

## Related
- [mindmeld doctor](doctor.md) — run this next; checks everything `init` just wired
- [mindmeld update](update.md) — where an existing instance goes from here: the same
  adapter, scaffold, guide and index steps, converged without prompting
- [mindmeld docs](docs.md) — the guide `init`'s docs step stamps into your KB
- [Configuration](../config.md) — the full host-path and KB-instance reference
- [Adapters](../adapters.md) — what the install step's adapter half actually owns
