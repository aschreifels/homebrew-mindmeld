# 0006. An existing folder keeps its files out of mindmeld's commits

Status: Accepted, 2026-12-29, MIN-105 (with MIN-42).

## Context

`kbScaffold` in `internal/initrun/scaffold.go` ran `git init`, `git add -A` and
a commit in any KB root that wasn't a git work tree. That is right for a folder
`init` just created. For an existing notes folder, or a mistyped root, it put
every file the person had into a commit they never asked for, and `update` could
reach the same path. Such a folder is often outside git on purpose, because
iCloud, Dropbox or Obsidian Sync handles it, and a `.git` directory inside a
synced folder tends to corrupt.

## Decision

Git is not a requirement of a KB. When the root holds files before the scaffold
runs and is not in a work tree:

- interactive `init` asks before running `git init`, defaulting to no
- `init --defaults` and `update` skip git with a warning, and never ask
- a yes commits only the files this run stamped; everything already there stays
  untracked for its owner to commit

An absent or empty root (a lone `.DS_Store` counts as empty) is initialized and
committed as before.

The same boundary settles `.gitignore` drift. `doctor` names the shipped
patterns a KB never received, and the owner adds them. `update` doesn't append
them: order matters in an ignore file, a deleted line looks the same as one never
received, and writing a tracked file would dirty the tree `mindmeld sync` refuses
to touch.

## Consequences

- No command commits a file mindmeld didn't write as part of setup.
- A KB without git works, minus history and sync. `mindmeld sync` skips it, and a
  ticket write no longer warns that it couldn't commit.
- `update` repeats its warning on a folder left without git. Running `git init`
  there clears it.
- After a yes, `mindmeld sync` waits until the owner has committed their own
  files, since it refuses a dirty tree.
- A declined `.gitignore` pattern stays quiet once it is present commented out.
