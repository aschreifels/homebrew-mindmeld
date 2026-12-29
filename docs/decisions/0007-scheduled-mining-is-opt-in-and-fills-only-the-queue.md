# 0007. Scheduled mining is opt-in and fills only the review queue

Status: Accepted, 2026-12-29, MIN-26.

## Context

mindmeld dropped scheduled KB maintenance early on: every KB change would be a
foreground action, because the scheduled job it replaced could reach curated
content with no person involved, and had reported ok for weeks while extracting
nothing. Since then mining has gained a quarantine. It writes drafts to
`candidates/`, behind a gate, and only a person promotes them. Draining a
backlog still means remembering to run a command.

## Decision

`mindmeld mine schedule install` puts a bounded run on the machine's own
scheduler. Foreground stays the default.

- **Local model only.** `RunScheduled` in `internal/mining/miner_schedule.go`
  never falls back to the agent extractor, and `install` refuses without
  `[mining].local_model`.
- **Mining nothing while sessions wait is a failure.** A session counts as mined
  only once the ledger holds the row that settles it. A long run of sessions
  with no finding is a failure too, since a model that answers "nothing" every
  time looks healthy by every other number.
- **A full review queue stops mining.** A reviewer who stops looking is worse
  than no mining.
- **A timer, not a session-close hook.** Sessions that end without a formal
  close are the ones mining exists to catch, and a timer works for any harness.
- **launchd and systemd, not cron.** Both skip a run that would overlap the
  last, and neither needs a shared crontab edited. They live in
  `internal/schedule`; `internal/mining` knows nothing about platforms.
- **The run commits its own files, locally.** An uncommitted ledger makes
  `mindmeld sync` refuse the next merge that touches it.

## Consequences

- `doctor`, `mine schedule status` and the session-start pulse render one
  judgment, `Assess` in `internal/schedule/health.go`.
- Two machines need no coordination: session stores are machine-local, the
  ledger is append-only, and a colliding slug is refused, not overwritten.
- A recurrence on an already promoted article updates its sighting count in
  frontmatter. That is the one write outside the quarantine and the ledger, and
  it never touches the text.
- If the quarantine ever weakens, this decision goes with it.
