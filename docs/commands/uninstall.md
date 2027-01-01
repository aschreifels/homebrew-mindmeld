# mindmeld uninstall

Takes back what [`init`](init.md) and [`update`](update.md) put on this machine, so
agent sessions behave as if mindmeld had never been there. Your knowledge base is not
touched.

## Usage

```bash
mindmeld uninstall [--dry-run] [--purge] [--yes]
```

- `--dry-run` — list what would be removed, and remove nothing
- `--purge` — also remove `mindmeld.toml` (and a legacy `spawn.toml`), mindmeld's cache
  directory, and the qmd collections over your KB
- `--yes` — remove without asking

Without `--yes` it lists what it found and asks first. With no terminal to ask at, it
lists and exits 1 without removing anything.

Close other agent sessions before you run it. A running harness can write its
registration file back over the change, and keeps its mindmeld server until it restarts.

## What it removes

| What | Where |
|---|---|
| scheduled mining | the launchd agent or systemd timer, and its state |
| skills | the shipped skills in each harness's skills directory |
| session-start pulse | `kb-pulse.sh`, its `SessionStart` entry, and the Oh My Pi extension |
| control plane | the `mindmeld` MCP server in `~/.claude.json` and each `mcp.json`, plus `mcp__mindmeld` permission rules |

It covers Claude Code and Oh My Pi, every Oh My Pi profile included, whichever your
config selects now. Every JSON file it edits is backed up first.

It removes only what an install placed: a link into a mindmeld content ring, or a copy
(`init --copy`) that still matches the shipped file. Anything else under the same name
is left and named in the report. A stale or edited copy of `kb-pulse.sh` is moved into
the backup directory instead.

## What it keeps

Each of these is named in the report when present:

- your knowledge base and dossiers
- session copies mining has not consumed — nothing can rebuild them
- the backup directories, which include files you had before mindmeld. Restore anything
  you want back from there; `uninstall` does not do that for you
- the worktree directory in Claude Code's `permissions.additionalDirectories`
- the program itself. Remove it with `brew uninstall mindmeld`, or for a checkout
  delete `bin/mindmeld-go`
- qmd, its models, and any collection or MCP server you set up yourself

## What still points at your knowledge base

The report ends with a `[mention]` line for each file that names qmd, mindmeld or your
knowledge base, with the line numbers or JSON keys. It edits none of them and never
prints their contents. It reads:

- `CLAUDE.md` and `AGENTS.md` in your home directory
- Claude Code's global instructions, agents, commands, skills, hooks, settings and MCP
  servers, and the desktop app's MCP config
- the same for every Oh My Pi profile

The knowledge base is matched by its folder name, or by its full path when the name is
three letters or fewer. It needs the KB root from your config, so read the report
before or during a `--purge`, not on a later run.

It does not look inside project repositories, shell startup files or hosted accounts.
Search those yourself.

## Coming back

Run [`mindmeld init`](init.md). After `--purge` it asks the first-install questions
again.
