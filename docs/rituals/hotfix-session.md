# hotfix-session

The light path for a bug or a one-change fix. [spawn-session](spawn-session.md) asks
you to sign off on a plan before code exists, which is the right price for a feature
and too much for a fix whose plan would be longer than its diff. This ritual drops the
dossier, the chunk map, and the review gates, and keeps one thing: the bug is shown
failing before anything is changed.

## When you run it

Trigger: `/hotfix-session`, or in plain words, "hotfix X", "quick fix for X", "small bug
in X". Full invocation:

```
/hotfix-session <fix-name> [TICKET-HANDLE] [--draft] [--team <TEAM>] [--delegate]
```

- `<fix-name>` — required, kebab-case.
- `TICKET-HANDLE` — an existing ticket to fix against.
- `--draft` — creates a new ticket in the configured default project instead.
- `--team <TEAM>` — overrides the default project for a drafted ticket.
- `--delegate` — one sub-agent makes the fix. Without it the main thread does, and you
  aren't asked.

Use spawn-session when the work needs a design decision or splits into more than one
piece.

## How it runs

The engine owns the order and the gates, as it does for every ritual, and the run
resumes in a fresh session the same way.

1. **Open** — the isolated worktree is confirmed or created and checked against git,
   under the same rules as a spawn-session's open phase. When there's a ticket, the plan
   is one paragraph of progress on it.
2. **Pin** — a failing test or repro. The gate takes the command, its output, and
   `passed: false`; a pin that passes is refused, because it hasn't captured the bug.
3. **Fix** — one change, on the main thread or by one executor. The gate takes a summary
   and the files touched.
4. **Verify** — the pinned command, now passing, and the repository's own per-change
   gate, also passing. Both commands and both outputs are recorded.
5. **Integrate** — commit, push, draft PR. The evidence is the same as spawn-session's
   last phase, without its handoff document.

None of the gates waits for your approval. You're asked about the ticket when you
didn't name one, about moving the session on a host that can't move itself, and about
whatever your harness asks before a commit or a push.

The engine checks that the evidence says the pin failed and the verify passed. It
doesn't run the commands itself, or check that both phases name the same one; the skill
holds the agent to that, and both commands are on the run if you want to look.

## One branch, one kind of session

A branch carries a hotfix run or a spawn-session run, never both. Starting the second
kind is refused as `run_conflict`, naming the run already there. If a hotfix turns out
to be bigger than it looked, start a spawn-session under a new name.

## What it writes

| What | Where |
|---|---|
| Worktree and branch | the same places and names as [spawn-session](spawn-session.md#what-it-writes) |
| Run journal | `{dossier_dir}/{repo}/{TICKET}_{fix-name}/hotfix-session.journal.jsonl`, linked into the worktree as `_plan` |
| Ticket | one progress note, or a new ticket with `--draft` |
| Draft PR | opened at the end |

[wrap-session](wrap-session.md) closes it like any other session. Its harvest usually
finds nothing to promote, which is expected.

Config it reads: [`[kb]`](../config.md#kb), [`[defaults]`](../config.md#defaults)
(branch_prefix, base_branch, worktree_dir, dossier_dir), and
[`[project_management]`](../config.md#project_management).

## Related
- [spawn-session](spawn-session.md) — the full ritual, for work that needs a plan
- [wrap-session](wrap-session.md) — closes the session this ritual opens
- [kb-ticket](kb-ticket.md) — the ticket backend when `provider = "kb"`
