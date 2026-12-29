# internal/ritual

## What it is

`internal/ritual` is the domain organ behind the ritual protocol: spawn-session,
wrap-session, hotfix-session, and ideation-session modeled as event-sourced runs rather than choreography trapped in skill
prose. A run's state is a pure fold (`Fold`) over an append-only event log; mutating
it is a pure, deterministic `Apply` that refuses an invalid or out-of-order command
with a typed error, never a panic and never a partial write. Everything I/O-shaped —
persistence, subprocesses, output — lives outside this package: it declares the
`Journal` interface it needs (`MemoryJournal`, the shared test fake, and
`FileJournal`, the file-backed implementation `internal/mcp` runs in production) and
otherwise touches nothing but memory. `internal/mcp` is this package's only caller —
it resolves a version, drives `Apply` and `Next`, and translates the result onto the
wire — so this package carries no harness, model, or vendor vocabulary anywhere, not
even in a comment describing behavior.

## Design

### Versions are law, and a run finishes under the one it started with

`Definitions` returns every version this build ships, across every kind; `DefinitionFor` looks one up by kind and version. Phase order within a
`Definition` is total — no toggling, no reordering — so any structural change (a new
gate, a changed evidence schema, a different required/optional artifact split) bumps
`Definition.Version` and lands as a NEW value rather than an edit to an old one. Prior
versions are never dropped from `Definitions`' return, which is what
`Definition.Deprecated` actually buys: a deprecated version keeps resuming and
advancing exactly as it always did — an in-flight run's own version resolution treats
it the same as any current one — but a fresh `ritual.start` that names or resolves to
it is refused as `unsupported_definition`. Resumable, not startable: an in-flight run
finishes under the rules it actually started with, while a fresh run always lands on
the current shape.

Three versions have shipped for spawn-session and for wrap-session. v1 is the bare rule: any non-empty, non-null
evidence body satisfies a gate regardless of shape, and no artifact is required — a v1
run has to keep behaving exactly as it always did, since resuming it is the entire
point of keeping it around. v2 replaced that with real, typed evidence schemas and a
required/optional split on each phase's artifacts, closing the hole where a bare
string `"done"` satisfied even the destructive teardown phase. v3 is where the two
kinds part ways.

wrap-session's v3 changed only finalize's evidence schema again, adding
`EvidenceField.RequiredWhen` — see below — so `{"handle": "", "status": "done"}` can no
longer clear a gate whose entire job is confirming a ticket was finalized, while still
giving a legitimately ticketless wrap a real door through rather than a stricter wall
with no ticketless path at all.

spawn-session's v3 is current, with the same phase ids, titles, gates and order as v2.
Two phases changed. The open phase's evidence went from `branch-state/v1` (a branch, an
optional ticket and worktree, all on the driver's word) to `branch-state/v2`, which
requires the worktree and the directory the host session is working from, and is checked
against git — see "Open-phase isolation" below. That closes a run on the main checkout
declaring `isolated-workspace`, submitting any string and advancing, and the sharper
case where the worktree existed on the right branch while the live session was still
bound to main. The dossier's approval gate gained evidence (`adr-coverage/v1`), so a
plan with no ADRs has to say why it has none — see "Approval evidence" below.

v2 is deprecated, resumable and no longer startable, and it differs from v1 in one way
that matters: it keeps chunk state. `Definition.KeepsChunkState` is that property.
`checkChunkStateSupported` used to read "chunk state is a feature of the current
version" off `Definition.Deprecated`, which was true while v2 was current; deprecating v2 as it
stood would have refused `chunk.declare` on every v2 run in flight, and v2's execute
gate already enforces a declared chunk graph. So chunk support is a property of the
definition, set on spawn-session v2 only, and the check refuses a definition that is
`Definition.Deprecated` without `Definition.KeepsChunkState`. The zero value keeps the old meaning for every other definition (v1
still refuses the chunk verbs). A fresh start lands on v3; an explicit `def_version: 2`
is `unsupported_definition`, the same as v1.

### Ideation-session: gates that protect a conversation

Ideation-session is the first kind with no worktree, no diff, and no dossier, so its
definition (`definitions_ideation.go`) is where the protocol's assumptions about coding
sessions would have shown up. None did: it needed a phase table and one capability row.
Its v1 starts with real evidence schemas, because the legacy "any body" rule only ever
existed for runs that predate them.

- **Recall is its own phase, ahead of probe.** The gate is what makes the session
  KB-backed: probing cannot begin until the run records what was searched. Its
  `outcome` separates `nothing-relevant` from `degraded`, so an unreliable search can't
  pass for a silent KB.
- **Probe's evidence is the scope, and scope only approves it.** An approval gate takes
  no evidence, so whatever the person signs off has to be on the run already. A change
  they ask for at that gate is a blocker with a question whose answer carries the new
  wording, which keeps the amendment in the journal too.
- **Nothing is required to be written before the approval.** The first artifact any
  phase requires is emit's.
- **Emit requires an `adr` on both outcomes and a `ticket` on neither.** The reasoning
  is the part that is lost if nobody writes it, including when the answer is not to
  build. A ticket can't be required because one held in an external tracker has no ref
  this server resolves; the evidence's `tickets` list is required instead.
- **No phase admits chunk work**, so a run of this kind cannot schedule implementation.

One run emits several tickets, which is why `ticket` is a plural artifact kind: each is
a separate thing, not a revision of the one before.

### The coordinate: kind lives in the filename, not a path segment

A run's journal lives at `{root}/{project}/{branch}/{kind}.journal.jsonl` — kind is
part of the leaf's own name, never an inserted path segment, so a spawn-session run
and a wrap-session run can coexist at the same `(project, branch)` as two files in one
directory instead of contending for one `journal.jsonl` (which a run written before
this scheme still uses, its kind recovered from the payload rather than the name).

That placement is load-bearing, not cosmetic. Two functions — `projectBranchFromPath`
in this package and `dossierRoot` in `internal/mcp` — derive `(project, branch)` by
walking a fixed number of directory levels up from a journal path, never by reading
the leaf's own name. Inserting kind as its own path segment would silently break
both: `projectBranchFromPath` would start reporting kind itself as the branch, and
`dossierRoot` would resolve a run's dossier one level too deep — and neither failure
is a compile error, since both are just `filepath.Dir` walks over a string. Keeping
kind in the filename instead means the directory depth never changes between the
legacy bare shape and the current kind-qualified one, so neither function ever has
to.

Sharing a branch is the default for two kinds, with one exception. `ExclusiveKinds`
names spawn-session and hotfix-session as unable to hold a run at the same
`(project, branch)`, because both open the work on it: two runs would each claim the
one worktree and the one `_plan` link, and wrap-session would have two openers to
inherit from. `Create` enforces it under the same coordinate lock as the same-kind
check, so two racing starts can't both win, and reports the occupant through
`ErrRunExists`, which `internal/mcp` already turns into `run_conflict` with `kind`
among the mismatched fields. A wrapped run still occupies the branch until it's
archived, the same as a same-kind one.

### hotfix-session: the same machinery, fewer phases

hotfix-session was the first kind added after the plane was built, and it needed no new
gate: five `GateEvidence` phases, two of them reusing spawn-session's evidence schemas.
Sharing `branch-state/v2` is what gives its open phase the isolation check and the bound
workspace posture, since `ServesWorkspace` keys on the schema rather than the kind.

The pin phase is `EvidenceField.MustBe` pointed the other way: `red-run/v1` requires
`passed` to be `false`, so a test that already passes can't stand in for a captured bug.
No phase sets `PhaseDef.AdmitsChunkWork`, which refuses every chunk verb: a hotfix is one
change, and one that needs a graph is a spawn-session. No phase requires an artifact,
because the ticket is the record.

What the plane doesn't hold is that verify reran the command pin recorded. An equality
check would strand a run whose fix legitimately renamed the test, since phases never
rewind. Both commands stay on the evidence ledger for a reader to compare.

### The reference implementation must not go blind to what the real one catches

`FileJournal.Create` derives a run's journal location from `(kind, project, branch)`,
with kind part of the filename (see above), so its occupancy check has to key on all
three — two different kinds at one `(project, branch)` are distinct, independent
occupants, not a collision. `MemoryJournal.Create`, the session's shared test fake,
has to key its own collision check on the identical `(Project, Branch, Kind)` triple
for the same reason: most tests run against `MemoryJournal`, not the filesystem, and
a fake that goes blind to a defect the real implementation catches makes every test
built on it a false positive. `MemoryJournal.Create` used to key collision on
`head.ID` alone — two distinct, organ-generated run IDs could land at the same
`(project, branch)` undetected in the reference implementation, so `ritual.start`'s
`ErrRunExists` idempotent-restart agreement was only ever exercised against the real
`FileJournal` in tests, never against the fake most tests actually use.

### The evidence model, and RequiredWhen's conditional presence

An `EvidenceSpec` is a phase's schema: a schema name plus a list of `EvidenceField`
entries, each with a `FieldKind` (string, bool, string-list, commit-sha, or url) and,
depending on kind, a length floor or an exact-match constraint. `EvidenceSpec.IsZero`
is the legacy v1 rule: any non-empty, non-null body, any shape.

`EvidenceField.RequiredWhen` makes a field's optional flag conditional instead of
fixed: it names a sibling field (`FieldCondition.Field`) and the values
(`FieldCondition.OneOf`) that make the condition fire. When it fires, the field is
mandatory regardless of its own optional flag; when the sibling is absent or holds a
value outside that set, the field falls back to its own flag as if RequiredWhen
weren't set. This is resolved exactly once, inside `EvidenceSpec.Validate`, before
`EvidenceField.validate` ever runs — presence is `Validate`'s decision, and a
conditional presence rule belongs at the level that decides presence, not the level
that already assumes it.

`wrapSessionV3`'s finalize phase is the concrete case this exists for: its schema
carries a required `outcome` of `finalized`, `no-ticket`, or `dropped`, and
RequiredWhen makes `handle` mandatory when `outcome` is `finalized` OR `dropped`,
`status` mandatory only when `outcome` is `finalized`, and `reason` mandatory when
`outcome` is `no-ticket` OR `dropped` — one gate, three legitimate shapes, instead of
either demanding fields a ticketless (or already-dropped) wrap can never honestly
supply, or accepting a value that isn't actually evidence of anything. `dropped` is a
third *outcome*, not a fourth `status` value: a ticket a human moved to `dropped` was
never finalized by this run — the engine itself refuses to write a status over a
human's drop — so there is no finalize result for `status` to carry back; `outcome`
says so directly instead of folding it into a field that would otherwise imply a real
finalize call happened.

### Open-phase isolation: the edge observes, the gate decides

The v3 open phase has to prove two things, and only one of them is observable by the
engine. *Isolation* — the named path is a linked worktree of this run's repository, on
this run's branch — the engine can check with read-only git. *Binding* — the host
session's own working tree is that worktree — only the driver can observe, because only
it can see its own session.

So `ritual.submit` splits the work at the seam. After the load, replay and revision
checks and before `Apply`, the MCP edge runs read-only git against the submitted
`worktree` through an injected `GitReader`, and attaches what it saw to the command as
`WorkspaceFacts`. `checkWorkspaceIsolated`, the pure gate, compares the evidence to
those facts and decides: first failure wins, each names one evidence field, and each
comes back `workspace_not_isolated` with that field in `fields`. The gate never touches
the filesystem or runs a process. A replayed submission, a malformed body, and a stale
revision all return before git runs.

The relational facts (is this path the toplevel, is it the main worktree, is the
session's toplevel the same directory, is `_plan` linked to this run's dossier) are
computed at the edge with `os.SameFile`, not by comparing strings. A string compare
refuses a correct submission on a symlinked temp directory (`/var` is `/private/var` on
macOS) and on a case-insensitive volume; `os.SameFile` asks the filesystem whether two
names are the same directory. "Bound to this run" is the same idea: the worktree must
belong to the repository whose main checkout is named for the run's project, sit on a
branch whose slug is the run's, and have this run's dossier as its `_plan`, so another
session's worktree fails.

Trust boundary: the server runs git against a driver-supplied path. The server is a
stdio child of the same user's agent, which already has a shell, so no privilege
boundary is crossed, but the read is still confined. Absolute paths only, an existing
directory only, hooks and `fsmonitor` disabled, the git environment variables that
redirect a repository scrubbed, read-only subcommands, a timeout, and messages scrubbed
of absolute paths. That's a recorded design decision, not a deferral. Failures that
aren't the driver's fault (git missing, a timeout, an ownership refusal, git too old
for `--path-format`) come back `internal`, so the driver doesn't loop on a host
problem; "not a git repository" is the driver's, and is `workspace_not_isolated`.

Binding stays driver-reported, and we say so plainly: a driver can lie about
`session_toplevel`. The field exists so an honest driver on a host that can't move its
own session has to stop and get the move done before it can clear open, instead of
carrying on from main. "Confirm, don't duplicate" is the same kind of guarantee. With
`lease: driver` the engine can't tell a leased worktree from one the driver just
created, so a second worktree beside a leased one still passes the gate; the probe in
the workspace recipe is the guard.

Where the answer to "how does this host get an isolated workspace" comes from is the
adapter's stamped manifest, under its `workspace` key (`lease`: the host always leases,
or the driver confirms-or-creates; `follow`: the driver can move its own session, or
the user has to). `ritual.start` snapshots it onto the run (`Run.Workspace`, folded from
seq 1) and `Next` serves the snapshot on the open action. A run is an open commitment,
and the manifest and `mindmeld.toml` are editable underneath it; re-stamping mid-run
changes nothing for a run already open. A stamp without the key refuses the start
(`manifest_unavailable`) rather than guessing a posture.

`Next` types the open action from the snapshot too. On a `follow: user` run it is
served as `await-user-move`: the same id and the same evidence gate as `run-gate`, but a
person has to be present to run the host's move, so it `requires` `human-approval` and
publishes no fallbacks. That is the second place, after `wrap-run`, where the action
type isn't derived from `Gate.Kind`.

### Approval evidence, and a field that states an absence

An approval gate used to take no evidence: `ritual.approve` carried a gate id and an
approver. The v3 dossier gate needs "at least one ADR, or a stated reason there are
none," and that isn't a sibling-field condition `EvidenceField.RequiredWhen` can express. It's a
ledger condition: required when no `adr` was recorded in this phase, refused when one
was.

So an approval-gated phase may now declare an `EvidenceSpec`. When it does,
`ritual.approve` takes an optional `evidence` object, validated against the spec at
approval time and journaled in the approval's payload. When it doesn't (every v1 and v2
approval gate), evidence on approve is refused, so those phases behave as they always
did, and an evidence-less approval fingerprints byte-identically to before
(`omitempty`), so existing replays keep replaying.

`EvidenceField.StatesAbsenceOf` carries the ledger condition. The field is required
when no live artifact of that kind was recorded since the phase was entered (the same
`Run.PhaseEnteredSeq` cut the served resources use), and refused when one was. It's generic,
not keyed on a schema name, and it's projected onto the wire as `states_absence_of`
from the very field the validator reads, so the served spec can't drift from what's
enforced. "Set" means a string whose trimmed content is non-empty; blank, `null` and
absent are all unset, and `EvidenceField.MinLen` applies to a set value by byte length.

The v3 dossier phase uses it once: schema `adr-coverage/v1`, one field `no_adrs`
(`EvidenceField.MinLen` 16, states the absence of `adr`). `PhaseDef.Produces` keeps `adr` as not required,
because the requirement is "an ADR or a reason" and the evidence field is where that
lives. The human approving the plan is also the one stating why it has no ADRs. Phase
ids, gates and order are untouched.

The refusal is `gate_unsatisfied` with `fields: ["no_adrs"]`. `ErrGateUnsatisfied`
grew a field list (`ErrGateUnsatisfied.Fields`) that `refusalOut` copies to the wire;
it's additive on every evidence refusal, v2's included, and no existing message
changed.

### Recall records and strict mode

`[ritual.spawn] adr_on_recall_hit` makes the plain rule stricter: once
`recall.pattern` returned an applicable hit during the run, `no_adrs` is refused and the
ADR has to be recorded. It's a key because two reasonable repos answer it differently.
It's snapshotted at start (`RunStartedPayload.ADROnRecallHit`, only for a definition
that serves ADR coverage) for the same reason the workspace posture is: flipping the
key mid-run mustn't hand an in-flight dossier a gate it didn't start under, or let a
run loosen its own gate after a hit.

For the engine to know a hit happened, `recall.pattern` takes an optional `run_id`.
With one, after a successful recall, the engine journals a `recall-recorded` event: the
query, the URIs of every hit that wasn't counter-signaled (the recall layer's own
relevance filter; there is no score floor), and whether recall ran degraded. Recording
is observation, not a transition. It's legal on any non-wrapped run, in any phase, with
blockers open or not, and takes no `expected_revision`: the engine appends at the
current revision and retries once on a race. A bad or wrapped `run_id` fails the
recording, never the recall; the hits come back with `recorded: false` and a reason.

Recording bumps the revision, because `recall-recorded` is a journaled event. That's why
`recall.pattern` hands back the post-record `revision`: a driver that keeps using the
one it read before recalling gets an ordinary `revision_conflict`, and re-reads.

Only v3-and-later runs record, and only until the run passes its ADR-coverage gate. An
older run gets `recorded: false` with `unsupported_definition`, and a run past the gate
gets `gate_passed`; neither journal is touched. Recording stops at the dossier gate
because a recall after it can't change a gate, and the revision bump would only cost
in-flight chunk verbs a conflict. Only `recall.pattern`
records; `recall.query` is general KB recall, not the pattern library. The strict check
counts distinct hit URIs across every record in any phase, so degraded records with no
hits contribute nothing. Enforcement depends on the driver passing `run_id`; one that
skips recall is still held to ADR-or-reason, just not to strictness, and that's the
limit of what the plane can observe. A journal holding `recall-recorded` won't fold
under a binary that predates the event, same as every new event type.

### `Create`'s lock covers check-through-publish, and only that

`FileJournal.Create` used to check for a legacy `journal.jsonl` at a coordinate and
then publish the kind-prefixed journal as two separate, unlocked steps — a real
window in which another writer could publish a same-kind legacy journal in between,
leaving both names occupying the same `(project, branch)` at once. `lockRunDir`
already existed, guarding only the zero-byte-reclaim retry further down; it's now
held from before the legacy check through the end of `Create`'s own publish
attempt(s), so the whole check-then-publish sequence is one atomic unit against
every other writer that goes through this same `Create`.

What that proves is narrower than "two same-kind journals can never coexist": a lock
only synchronizes a writer that takes it. A mixed-version writer that never heard of
the kind-prefixed name isn't coordinated by any lock on this side — it can still
publish a legacy `journal.jsonl` unlocked, exactly as before.

### The one-active-run-per-kind guarantee has a quiescent upgrade boundary

The lock proven above serializes writers that take it — it says nothing about a
writer that doesn't. A pre-existing Mindmeld MCP process running an older build never
heard of the kind-qualified journal name and never takes this lock, so the
one-active-run-per-kind guarantee cannot be enforced across that boundary: two
independent reviews reproduced a legacy and a current journal landing concurrently for
one kind, exactly the gap the paragraph above already concedes.

> Before using the kind-qualified journal format, stop or restart every older
> Mindmeld MCP process with access to the same active dossier root. The
> one-active-run-per-kind guarantee applies only after that cutover; old and new
> writers are not coordinated across it.

That is a stated boundary, not an enforced invariant — the code makes no attempt to
detect a live legacy writer and refuses nothing on its account. The operator-facing
procedure lives where upgrades are documented, in
[`mindmeld update`](../commands/update.md#upgrading-across-the-journal-format-change). An overstated
guarantee is worse than a named limitation, which is why this is written down here
rather than left to be discovered. The sibling archive root (see
`skills/wrap-session/references/teardown.md`'s "Dossier archival" section) keeps this
wording simple on the other side of a run's life: an archived journal has left
`dossier_dir` entirely, so it never re-enters this lock's domain and never needs a
boundary statement of its own — occupancy, and the guarantee above, apply only to
what's still live.

### Archive receipts live in the active dossier root, not the archive root

This organ's runs live under three distinct roots: the active dossier root
(`dossier_dir` — every live journal `Runs()` discovers), the archive root
(`dossier_archive_dir`, or its default sibling — where `ritual.archive` relocates a
wrapped run's ENTIRE coordinate directory, journal and dossier content alike), and
the KB root (a separate concern this package never touches directly). A run's
archive receipt — `ritual.ArchiveReceipt`, the durable record `RitualEngine.Archive`
writes so a lost response or a crash mid-move is recoverable — lives in a fourth
place that belongs to neither: a flat, hidden directory directly under the ACTIVE
dossier root, `{dossier_dir}/.archived/{run_id}.json`, never inside the archive root
and never inside the coordinate directory that just got moved out from under it.

That placement is deliberate, not incidental, and it is the one exception to
"archives never come back into discovery" this package makes: a receipt is an
operational record ABOUT a run, not the run itself, so the ONE structure that still
needs to answer "what happened to this run" — the plane serving `ritual.archive`
retries and every other verb's `run_unknown` refusal — has to keep looking in the
place it already discovers everything else, the active root, rather than reaching
into the archive root on every lookup. Reaching into the archive root would also put
this package back in the business of walking archived content to answer a live
question, exactly the coupling the sibling-root split exists to avoid — see
`skills/wrap-session/references/teardown.md`'s own "Archived material is not gone,
only off the plane" paragraph for why an archive reader, if one is ever built, reads
the archive root directly rather than asking `dossier_dir`'s discovery walk to widen
back into scanning it.

Putting receipts under the active root does NOT put archived runs back into
discovery. `.archived` is a name `Runs()`'s own walk (`journal_walk.go`,
`isJournalName`) never matches — it filters by basename shape
(`{kind}.journal.jsonl` or the legacy bare `journal.jsonl`), and a receipt's
`{run_id}.json` matches neither — so an archived run is exactly as unreachable
through `Runs()`, `ritual.status`, or `ritual.resume` as it always was; the receipt
only ever surfaces through the specific, narrow paths built for it
(`Journal.ArchiveReceipt`/`ArchiveReceipts`, consulted by `RitualEngine.Archive`
itself and by every other verb's own `run_unknown` construction). `.archived` sits at
the SAME directory depth as every `{project}` directory `Runs()` walks, as a
sibling, never inside one — so relocating a `(project, branch)` coordinate to the
archive root never carries a receipt away with it, and archiving a second run at a
reused slug never collides with the first run's own still-active receipt.

### Directory creation goes through the confined primitive, not a raw `os.MkdirAll`

The coordinate's directory has to exist before `lockRunDir` can open (and, on a
first writer, create) its own lock file inside it. That step goes through
`kbpath.EnsureDir` — the same segment-by-segment confine-then-create walk
`internal/store/fs`'s own writer uses — never a raw `os.MkdirAll`. A raw
`os.MkdirAll` traverses a symlinked intermediate segment (a project directory
planted as a symlink escaping the dossier root, say) exactly like a real directory,
and creates everything "under" it outside `root` — reopening the confinement hole
an existing escape-refusal test already pins, since this step runs before
`store.Create`'s own confined path-writing chain ever gets a chance to refuse.

### Drafted-run provenance is journaled at start

`RunStartedPayload.DraftedRun` (mirrored onto `Run.DraftedRun` by the fold) is set
at `ritual.start` and folded from seq 1 the same way `RunStartedPayload.DefVersion`,
`RunStartedPayload.Scope`, and `RunStartedPayload.Ticket` are. It records whether
THIS run's own `ticket.create` minted the ticket it's pointed at, as opposed to an
already-existing ticket the run was merely pointed at. `ticket.finalize`'s own
drafted-run argument picks between rewriting a ticket's description
(drafted-this-run) and appending an `## Outcome` section (pre-existing) —
journaling the answer durably, rather than leaving it to be inferred later or
carried only in chat context, means a host resuming a run with no prior
conversation doesn't have to guess at that destructive-if-wrong choice.

### Served resources answer "what has this phase's gate recorded"

`Action.Resources` (built by `resourcesFor`, threaded unchanged onto every fallback
rung) lists what the current phase's gate already covers. For each kind the phase
produces it serves the ledger entries recorded since the phase was entered — the same
`Seq >= PhaseEnteredSeq` cut `HasArtifactSince` makes for the gate — minus anything
superseded, deduped by artifact ID and then by URI within the kind (the last recording
wins, and sits at its later `Artifact.Seq`). The URI pass matters because the engine mints
a fresh ID per `ritual.submit`: a driver reads the list as the set of things the gate
covers, and a file recorded twice is one thing. Order is the phase's `PhaseDef.Produces` order, then `Artifact.Seq` within a kind. Nothing
recorded yet is `nil`, never a slice of empty refs.

How many of a kind survive is declared per kind, not inferred from `supersedes`:

| Kind | Cardinality | Why |
|---|---|---|
| `manifest`, `plan`, `review-findings`, `handoff` | singular — latest only | each new one revises the one before |
| `adr`, `contract`, `chunk-brief`, `chunk-report`, `spec` | plural — every entry | each is a distinct seam, decision, chunk, or spec |

`ArtifactKind.Plural` is a closed switch; every other kind, including any string
`ritual.submit` let through, is singular, so the conservative answer never fans out.
It's declared because a plural kind's entries don't point at each other — two contracts
for two seams never supersede anything — so `supersedes` alone can't tell "revision" from
"sibling." Plural kinds are uncapped: in `execute` that's a brief and a report per
recorded chunk, and a revision attempt's report that should replace an earlier one is
the driver's to mark with `supersedes`.

`ritual.submit` refuses an artifact whose `supersedes` names its own ID or an ID the run
hasn't recorded (`gate_unsatisfied`). Either edge would hide a live entry from this list
while the gate still counted it. Updating an entry in place means recording the same ID
again with no `supersedes`.

Supersession is still ledger-wide and cross-kind, as `Run.LatestArtifact` computes it.
If it would hide every in-phase entry of a kind (a cycle), that kind is served with
supersession ignored — a kind the phase holds is never reported empty.

This replaced one-ref-per-kind via `LatestArtifact`, which was run-wide rather than
phase-scoped and right only for singular kinds. It collapsed a dossier's several
contracts and `execute`'s several briefs and reports to one each, and it leaked a
dossier's contract into `contracts-landing` while that phase's gate still refused for
lack of a landing one. The behavior change to expect: **`contracts-landing` serves
nothing until a landing contract is recorded.** The dossier's contracts stay reachable
through the run's artifacts resource, which is still the whole ledger.

## Invariants

- Phase order is total within a `Definition`; a structural change of any kind bumps
  `Definition.Version` rather than editing a shipped one, and every version
  `Definitions` has ever returned stays in that return forever.
- A `Definition.Deprecated` version resumes and advances exactly like any other; only
  a fresh `ritual.start` naming or resolving to it is refused, as
  `unsupported_definition`.
- `EvidenceField.RequiredWhen` is resolved exactly once, in `EvidenceSpec.Validate`,
  before `EvidenceField.validate` assumes the field is present.
- A journal's kind lives in its filename (`{kind}.journal.jsonl`), never an added path
  segment — `projectBranchFromPath` and `internal/mcp`'s `dossierRoot` both assume a
  fixed directory depth above the leaf, and neither recompiles nor fails loudly if
  that depth changes.
- `Journal.Create`'s collision key is a run's `(Project, Branch, Kind)`, never its ID
  alone, in both `MemoryJournal` and `FileJournal` — an ID collision alone must never
  silently clobber a different run's history.
- `FileJournal.Create` holds `lockRunDir`'s lock across its entire legacy-check +
  publish sequence, never as two separate, unlocked steps — proving only that a
  writer taking the lock is coordinated with every other writer that also takes it.
- `LockCoordinate` waits at most `coordinateLockWait` (10 seconds) for another holder, then
  returns `ErrCoordinateBusy`, served as `coordinate_busy`. The bound covers the wait, not
  the hold: an archive copying across devices may hold the lock for longer, and is never
  cut off.
- Directory creation ahead of that lock goes through `kbpath.EnsureDir`, never a raw
  `os.MkdirAll` — the confined, symlink-safe primitive `internal/store/fs` already
  uses, so a symlinked intermediate segment can't route a create outside the
  dossier root.
- A run start or an event is acknowledged only once the directory entries leading to
  its journal are proven durable. A `FileJournal.Append` that can't prove them refuses
  before it writes; a `Create` that can't may leave the journal behind, and a retry
  proves it before reporting it as an existing run.
- A journal, and every file read from a run's dossier, is opened from the journal's
  frozen root without following a symlink at any segment, and the type check and the
  read use that one open file. Why the KB's own reads don't work this way is in
  `docs/decisions/0005-store-strictness-is-chosen-per-caller.md`.
- `RunStartedPayload.DraftedRun` is journaled at `ritual.start`, never inferred
  later — a resumed host must be able to answer "did this run mint its own ticket"
  without guessing at `ticket.finalize`'s rewrite-vs-append choice.
- `Run.LatestArtifact` never reports "not found" for an `ArtifactKind` the ledger
  actually holds: a genuine `Artifact.Supersedes` cycle falls back to the
  last-recorded entry of that kind rather than filtering every entry away.
- `Action.Resources` never lists an artifact recorded before `Run.PhaseEnteredSeq` — the
  gate's own cut — and a singular kind serves at most one ref while a plural kind
  (`ArtifactKind.Plural`) serves every surviving entry; fallback rungs carry the
  identical slice.
- Evidence bodies live in `Run.Evidence` in full; what a caller renders from them (for
  example, omitting bodies from a polled status view) is that caller's own wire-shape
  choice, not a rule this package enforces.
- An `ArchiveReceipt` lives under the ACTIVE dossier root (`{dossier_dir}/.archived/`),
  never the archive root and never inside a coordinate directory — see "Archive
  receipts live in the active dossier root, not the archive root" above.
- `RitualEngine.Archive` writes a receipt twice — `ArchivePending` before the move,
  `ArchiveComplete` after the move AND `Journal.Forget` have both succeeded — never
  once; a crash between those two writes is exactly what a retry's own
  destination-existence check (never a guess) resolves.
- The move carries the whole coordinate directory, so one archive writes one receipt per
  journal it carries, each in its own `{run_id}.json` with that run's own kind,
  definition version, ticket, and revision. `subject_run_id` is the run whose archive
  call caused the move (equal to `run_id` on the subject's receipt) and names the
  destination, `{project}/{branch}/{subject_run_id}`; `Validate` pins `destination` to
  exactly that, with the subject held to the same single-segment floor as every other
  path component. The field is required: a receipt without it is invalid, never an
  implied "this run is its own subject".
- A retry resumes the first attempt's destination, whichever run's id it comes in
  through. When a pending receipt exists, `RitualEngine.Archive` takes the move's
  destination name (and so its `.tmp-<subject>` staging name) from the receipt's
  subject, which is what lets a retry through a sibling clear the same stale staging
  copy a crashed cross-device attempt left behind.
- Sibling recovery is per receipt, not per archive. Recovery for any one receipt reads
  that run's own journal (`{kind}.journal.jsonl`) inside the destination and validates
  it against that receipt alone (`ValidateArchivedJournal`); no recovery path completes
  a receipt on the strength of a journal chosen by directory listing or of another
  receipt's say-so, which keeps the trust surface to what the receipt itself names.
  Completes
  are written siblings first and the subject last, stopping at the first failure, so a
  crash leaves the subject's receipt, whose driver holds the retry, as the last pending
  one.
- A destination that exists is a refusal unless a pending receipt of the run being
  archived names it. That is the authority to finish a cross-device move that promoted
  its copy and died before removing the source (the finish-promoted repair in
  `internal/dossiermove`), and it still
  has to prove itself first: a pending, agreeing receipt for every run at the
  coordinate, every destination journal validating against its receipt, and the
  destination a faithful copy of the source. Failing any of those is the same refusal,
  with nothing removed.
