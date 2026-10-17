# internal/adapters

This leaf owns harness identities and selection validation. It imports no
configuration or host-write code, so config readers and ritual compatibility
rules can use the same vocabulary without depending on native filesystem writers.

## Identity and support

`AdapterClaudeCode` and `AdapterOhMyPi` name the shipped implementations.
`ResolveAdapter` applies the silent Claude default and reports support without
constructing an adapter. `SupportedAdapters` returns an owned, ordered copy of
the name table; callers cannot mutate the authoritative list.

The host constructor registry remains in `internal/host`. Its startup check
requires equal membership in both directions, and `NewAdapter` still rejects a
constructor that returns nil. Identity membership alone never grants a missing
native implementation permission to install.

## Selection provenance

`ResolveSelection` validates the default, managed set, and explicit target while
retaining which operator input failed. `SelectionError` carries that source
separately from its display reason; its `Repair` method supplies the shared
operator instruction, so doctor and init neither parse prose nor duplicate repairs.

An explicit target replaces the managed selection for that operation, not an
invalid configured default. Empty and repeated managed entries are errors;
they must not be interpreted as silent defaults. Callers validate selected native
layouts before init preflight or update's pull/config writes, then reuse the
prepared targets rather than resolving the environment again.
This target-set policy serves installation and doctor. An explicitly bound MCP
process resolves its serving identity independently, allowing recovery through a
valid binding even when the unrelated unbound default is invalid.

## Boundaries

This package does not choose models, perform installation, resolve native profile
roots, or write configuration. Host adapters own native layout/capability facts;
initrun owns immutable installation targets and adapter-specific install routines.
The ritual domain uses the historical Claude identity only for ownerless attempts
that predate multi-adapter support. Changing a machine's current default cannot
transfer that work or rewrite journal history.
