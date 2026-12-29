# internal/schedule

## What it is

`internal/schedule` puts `mindmeld mine schedule run` on the machine's own
scheduler, removes it, and judges whether it is working. The mining lives in
`internal/mining`, which knows nothing about platforms.

## Design

### One interface, two schedulers

`Backend` is the platform seam: a launchd agent on macOS and a systemd user
timer on Linux, both per-user and unprivileged. The platform is an argument to
`NewBackend`, so either one is tested on any host. A `Backend` that fails to
install removes what it wrote.

`Manager` owns the machine-local directory beside it: the installed `Job`, the
last run's state, the log and the lock. Keeping the `Job` as its own file lets
checks compare it with the current config without parsing a plist or unit file.

### One judgment

`Assess` is a pure function from an `Input` to a `Finding`. It checks in order
of what makes the later checks meaningless: installed, loaded, able to run,
running lately, then what the last run said. `Finding.Pulse` marks the ones
worth showing in every session.

## Invariants

- `Assess` is the only code that decides whether a schedule is healthy.
- `Manager.Uninstall` removes every file `Manager.Install` or a run created, and
  works when the config doesn't load.
- `Manager.Status` runs no subprocess unless asked to probe, because the pulse
  calls it.
