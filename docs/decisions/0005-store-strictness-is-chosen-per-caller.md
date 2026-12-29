# 0005. Store strictness is chosen per caller

Status: Accepted, 2026-12-29, MIN-91, MIN-92, MIN-93, MIN-121.

## Context

`internal/store/fs` is one filesystem adapter behind two kinds of content. Run
journals, dossiers and receipts live under `dossier_dir` and are written only by
the engine. The KB is a person's own tree, usually a git repo they also edit by
hand.

Two of its defaults were wrong for the first kind. A failed directory fsync
after a publish was swallowed, so a journal could be reported as saved and then
vanish in a power loss. And a read resolved symlinks before opening, so a link
that stayed inside the root was followed, even one swapped in after a caller had
checked the file's type.

Two readers in `internal/mcp` also skipped the store altogether, and dossier
reads built their confinement root by resolving the run's directory again, which
adopts whatever that path points at by then.

## Decision

The defaults stay as they are. Two options tighten them, and each caller states
which it uses at the point where it constructs its store:

| Caller | `Strict()` | `NoFollow()` | Why |
|---|---|---|---|
| Run journal (`internal/ritual/journal_file.go`) | yes | yes | It's the record of the run. An acknowledged event has to survive, and a journal is never legitimately a link |
| Archive receipts (`internal/ritual/archive_receipt.go`) | yes | reads by descriptor | A receipt authorizes a move. Its reads already refuse links and also check the inode |
| Dossier reads and archive's sibling scan (`internal/mcp/ritual_engine.go`) | read-only | yes | Rooted at the journal's frozen root, with the run's directory as a key prefix |
| Tickets (`internal/ticket/service.go`) | no | no | The bytes are fsynced either way. Failing after the file is published would report an existing ticket as missing and invite a duplicate |
| KB articles, the chunk-routing policy (`internal/mcp`), recall (`internal/recall/service.go`) | read-only | no | A link to another file inside the KB is the owner's to make. One that leaves the KB is refused, as always |

`Strict()` proves every directory from the object up to the store's root, since a
create may have just made some of them. An append proves them before it writes, so
a refusal leaves the journal untouched. A create that finds its key occupied
proves the occupant first, so retrying a failed create can't report the unproven
journal as an existing run.

`internal/mcp` reads the KB and the dossier tree only through the store or
through `internal/dossierroot` descriptors. `TestMCPReadsGoThroughTheStore`
enforces it.

`internal/mining/similar/qmd` still calls qmd directly instead of going through
the index port. That is the index side, not the store side, and it stays a
separate change.

## Consequences

- On a filesystem that can't fsync a directory, which some network mounts can't,
  starting or advancing a ritual now fails instead of quietly losing the
  guarantee. `dossier_dir` belongs on a local disk.
- Each journal event costs three directory fsyncs on top of the file's own.
- A symlink inside a run's dossier directory no longer resolves, including one
  that points at another file in the same dossier.
- A `policy/chunk-routing.md` symlinked to a file outside the KB is refused with
  an error rather than read.
- A new store caller has to pick. The default suits a person's own files, and
  the options suit files only the engine writes.
