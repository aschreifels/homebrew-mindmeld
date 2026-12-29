# Adapters

The content ring — `skills/`, `templates/`, `bases/`, `kb-scaffold/` — is not allowed to
say the name of the harness you run it in. That's what makes a skill portable: it states
a rule that holds everywhere, not one welded to a specific tool's paths and lifecycle
events. But something still has to speak the harness's actual language — install skills
where it looks for them, wire whatever hook mechanism it has, bridge its instruction-file
conventions if it hard-codes one. That's the adapter ring's job, and it's the one place
naming a harness is correct instead of a leak.

## What an adapter owns

`adapters/<adapter-name>/` is a real, shipped, versioned directory — not a declaration in
a doc, a directory the engine ships and the release tarball stages. Inside it:

- **`notes.md`** — harness facts a skill needs but must not carry itself. A skill states a
  rule that has to hold under any harness; where the *reason* for that rule is true of
  exactly one harness, the reason lives here instead, pointed to from the skill rather
  than welded into it. Each fact in the file is followed by the question it poses to
  whoever writes the next adapter — the file is a template as much as a record. A skill
  points at it by a KB path, not a checkout-relative one: `init`/`update` stamp the
  configured adapters' `notes.md` to `{kb.root}/adapters/<adapter>/notes.md` (marker-guarded,
  the same posture as the guide — see [Your KB, directory by
  directory](kb-layout.md#root-files)), so a driver reading the skill can
  actually open the file the pointer names instead of reaching into a checkout it may not
  have.
- **`manifest.json`** — the host's declared chunk-execution capabilities, a plain
  `chunk.Manifest`: whether it has children, runs them in parallel, at what
  `max_concurrency`, whether it can pick a class per child, what `classes` it can fill,
  whether it can steer a live child or keep one durable, and what context and tools it
  provides. It also carries a `workspace` posture — `lease` (`host` or `driver`: does the
  host always lease an isolated workspace, or does spawn-session confirm or create one) and
  `follow` (`self` or `user`: can a running session move itself into a created worktree, or
  does the user have to run the host's move action). `ritual.start` reads it for a
  spawn-session run and refuses `manifest_unavailable` when the stamp lacks it.
  `chunk.declare` reads the stamped copy as both the default manifest and its
  ceiling, and `mindmeld doctor` reads the same file to diagnose the host against the
  resolved KB routing policy before a session starts. It is a fact about the harness, so
  it ships with the adapter rather than being composed by hand from `notes.md` prose.
- **Executor guidance in `notes.md`.** The engine treats
  `mechanical`/`balanced`/`deep` values in `mindmeld.toml` as opaque strings.
  Notes explain selector semantics and give a mapping where meaningful;
  OMP agent/model configuration is explicitly machine-local.
  The table itself is machine-local config, not adapter content; see
  [Configuration](config.md#execution).
- **`slash-command.md`** (or whatever install-time content the harness needs) — instructions
  for wiring a harness-specific affordance, like installing a slash command at that
  harness's own commands path. This is adapter content, not skill content: a skill
  describes what to do, an adapter describes where this particular harness expects to
  find it.
- **The install step** — the actual code in `internal/initrun` and `internal/host` that
  places skills, wires hooks, and bridges instruction files for that harness. See
  [Configuration](config.md#install) for the exact host-path
  surfaces each shipped adapter writes to.
- **Layout and capabilities** — `host.Adapter.Layout` resolves native paths,
  pulse kind, instruction style, transcript support, and any environment error
  from the adapter's captured root. Installer targets retain these facts without
  mutating dependencies; doctor uses the same facts instead of guessing from a name.

- **Registration** — pointing the harness at the `mindmeld mcp` control plane,
  expressed through `host.Adapter`: `Name`, `RegistrationSurface`,
  `RegistrationHint`, `ReadRegistration`, and `WriteRegistration`.
  `internal/host` states what registration *is*
  (the same command, `{command} mcp --adapter <name>`, addressable as a stdio server under every harness);
  the adapter states *where and how* one harness stores it. `initrun` and `doctor` both
  derive `want` through the one shared `host.MCPRegistrationFor`, so a doctor computing it
  differently from the installer — and reporting drift that isn't real — can't happen by
  construction. See [Configuration](config.md#install) for both registration
  surfaces and each configured adapter's stamped `notes.md` for native details.

**The KB stamp.** `init` and `update` retain `notes.md` and `manifest.json` for
managed adapters, the resolved default, the explicit target, and adapters with an
installed native registration. Existing disabled registrations count; a denylist
without an entry does not. Every retained engine-managed copy is refreshed while
its marker survives, even when that adapter's native wiring is not selected.
Marker-stripped user copies are left alone. Uncertain native registration presence
warns and preserves existing stamps rather than guessing they are unused. A marked
copy with no retention criterion is pruned. Targeting one harness scopes native
installation, not the shared KB stamp convergence.
`manifest.json` carries top-level `mindmeld_managed`, `mindmeld_version`, and
`mindmeld_source` members, since JSON has no frontmatter. Skills and `doctor` read
the stamped copies, never the checkout.

The gate that keeps harness names out of the content ring never scans `adapters/` — by
construction, naming a harness there is the job, not a defect.

## Supported adapters

Mindmeld ships `claude-code` and `oh-my-pi`. `[install].adapter` is the default for
unbound CLI calls; omitting it selects `claude-code`, never autodetection.
`[install].adapters` lists the managed installations; omitting that list manages
only the default. Both can remain installed, with independent native registrations
bound to `mindmeld mcp --adapter claude-code` and `mindmeld mcp --adapter oh-my-pi`.
The binding selects executor mappings and capability checks, not the caller's
`actor.harness` label. Rituals, tickets, recall, and chunk routing remain shared
engine mechanics, not competing harness implementations.

### Oh My Pi

Oh My Pi reads `AGENTS.md` and expands its native `@path` includes, including
`@OWNER.md` and `@docs/mindmeld/kb-schema.md`. It needs no generated `CLAUDE.md`
shim. The adapter's extension bridges session start/switch to the existing
`hooks/kb-pulse.sh`, rather than duplicating pulse generation.

The global agent directory defaults to `~/.omp/agent`. `PI_CONFIG_DIR` changes
the config root; `PI_CODING_AGENT_DIR` is an absolute agent-directory override.
A named `OMP_PROFILE` (or fallback `PI_PROFILE`) selects
`~/.omp/profiles/<name>/agent` and takes precedence over the explicit agent-directory
override. Run installation and Oh My Pi with the same environment/profile.
`[adapters.oh-my-pi.install].skills_dir` changes only the skills destination, not MCP or extension
configuration. See [Configuration](config.md#what-init-touches-oh-my-pi-adapter).

Oh My Pi supports concurrent task delegation, executor classes, and live worker
messages; its manifest does not declare durable workers. `[adapters.oh-my-pi.execution.classes]`
values must be native **agent-definition names**, not provider/model IDs. Configure
their models in agent frontmatter or OMP's `task.agentModelOverrides`; Mindmeld
does not guess models or rewrite Claude mappings. See the stamped adapter notes at
`{kb.root}/adapters/oh-my-pi/notes.md` for the class-to-agent mapping.

A session does not start in a worktree. Spawn-session creates one, then asks you
to type `/move <path>` at an idle prompt. OMP also shows Mindmeld's verbs as one
`mcp-mindmeld` command rather than separate tools. The notes cover both, and
`adapters/oh-my-pi/proof/` reruns a whole session through a real OMP with a
scripted model.

**Transcript mining is still Claude-only, not recall.** `mindmeld mine` archives
and ingests Claude Code transcripts; OMP sessions are not mining input. Both
harnesses can still search the same semantic KB through Mindmeld MCP.

## Keeping both harnesses installed

For a new instance, preseed your config before `mindmeld init`. For an existing
instance, keep your default and add the managed list and separate class tables:

```toml
[install]
adapter = "claude-code"
adapters = ["claude-code", "oh-my-pi"]

[adapters.claude-code.execution.classes]
mechanical = "haiku"
balanced = "sonnet"
deep = "opus"

[adapters.oh-my-pi.execution.classes]
mechanical = "sonic"
balanced = "task"
deep = "mindmeld-deep"
```

The OMP example requires a user-owned `mindmeld-deep` agent and deliberate native
model configuration; see its stamped notes. It is not a provider/model ID.
Shared `[install]` `hooks` and `mcp` values remain defaults. Optional
`[adapters.claude-code.install]` and `[adapters.oh-my-pi.install]` tables override
them independently and own each harness's `skills_dir`. A legacy
`[install].skills_dir` applies only to the configured default until
`mindmeld update --config` migrates it; explicit per-adapter values win.
`[execution].record_executor` remains global. KB routing policy selects portable
classes, never harness model IDs.

Legacy `[execution.classes]` is no longer read. Run `mindmeld update --config` to
migrate it into the current/default adapter's class table. Existing destination
values, including explicit empty values, take precedence; unsafe source shapes
or an ambiguous/unsupported default require manual repair. Configure the other
adapter separately, then restart each harness's Mindmeld MCP server. Pending
migration blocks fresh chunk claims and declarations, not the rest of MCP;
see [the admission boundary](commands/mcp.md#executor-mapping-migration) and
[Configuration](config.md#execution).

Run `mindmeld update --dry-run`, then `mindmeld update`: omission installs every
configured adapter. `mindmeld init --adapter oh-my-pi` or
`mindmeld update --adapter oh-my-pi` targets just OMP without changing the default.
Other configured stamps and native installations remain intact. Restart/reload
OMP, inspect `/mcp` for `mindmeld`, and invoke `/skill:spawn-session` or
`/skill:wrap-session`. `mindmeld doctor` checks the configured installations;
`mindmeld doctor --adapter oh-my-pi` targets one. Removing a harness's native
wiring is an explicit user action, not a side effect of refreshing another.

An OMP MCP server explicitly disabled through its native controls stays disabled
across `init`, `update`, and dry-runs, including under `mcp = "auto"`. Mindmeld
leaves its registration byte-identical and warns that MCP tools are unavailable
in that harness. Re-enable it through OMP when desired; a subsequent update can
repair command or binding drift. Claude's registration remains independent.

### Safe chunk handoff

Both harnesses share the engine's ownership and capability-handoff rules. See
[Cross-harness chunk handoff](commands/mcp.md#cross-harness-chunk-handoff) for the
canonical procedure and historical-versus-current capability boundary.

## Semantic recall and QMD

OMP needs only the Mindmeld MCP registration for supported KB recall:
`recall.query` and `recall.pattern` delegate to QMD's semantic hybrid `qmd query`,
not merely text grep. The KB, collections, and routing policy are shared across
harnesses. QMD also has its own separate native MCP server and bundled `qmd` skill
(`qmd skills list` lists it); neither is automatically installed by this adapter
or required as a second OMP registration. Install those only if you independently
want QMD's direct surface.

Some shared skills still contain direct QMD prose. That is not a requirement to
install another MCP server or replace Mindmeld's supported recall tools. Keep KB
index mutations on `mindmeld reindex`, which owns the engine's shared index lock.
The missing OMP transcript-ingestion source does not disable semantic KB recall.

## Adding another adapter

Add a versioned `adapters/<name>/` directory with factual `notes.md` and a truthful
`manifest.json`, add its leaf identity and host constructor, and register its
installer in the adapter-specific initrun implementation. Supply native layout
and capability facts for the shared installer and doctor, rather than inheriting
another harness's assumptions. The constructor/name tables are checked together
at startup; a missing installer or invalid selected layout fails before init writes.


## Related

- [Concepts](concepts.md#harness-adapters) — where the adapter ring sits among the
  others, and why the install is the source of truth.
- [Configuration](config.md#install) — the `[install]` table an adapter reads, and the
  full host-path surfaces the shipped adapters write to.
- [Troubleshooting](troubleshooting.md) — the doctor lines that report adapter and
  instruction-file drift.
