# ideation-session

[spawn-session](spawn-session.md) assumes the work is already known. This is the ritual
for before that: you have an idea, and you want to find out what it really is, whether
it's worth building, and what the first piece would be. It ends in tickets, not a diff,
and it never writes production code.

## What it accomplishes

- Searches your KB before asking you anything, and brings what it finds into the
  conversation: "per this decision, you chose X because Y. Still true?"
- Draws out the real problem, who has it, what it touches, what it leaves out, and the
  smallest slice worth shipping.
- Pushes back. It objects once to a scope it thinks is wrong, then records your call.
- Stops at an explicit bar: someone who wasn't there could start from the tickets.
- Creates nothing until you approve the scope.
- Writes a decision article with the options you discarded and why, even when the answer
  is "don't build this". That article is what makes the next conversation shorter.

## When you run it

Run `/ideation-session`, or say "I have an idea", "help me think through X", "let's
scope X", or "is X worth building?".

| argument | effect |
|---|---|
| `[idea]` | the idea in your own words; you're asked if it's missing |
| `--project <PROJECT>` | where the tickets land; defaults to the repo you're in |
| `--resume` | pick up an unfinished run |

## What it writes

| path | when |
|---|---|
| `{kb.root}/decisions/<slug>.md` | after you approve the scope |
| `{kb.root}/tickets/<project>/<HANDLE>_<slug>.md` | after you approve, one per ticket, under the `kb` provider |
| `{dossier_dir}/<project>/idea-<slug>/` | the run's journal, from the first phase; moved to the dossier archive at the end |

With `linear`, `notion`, or `jira` as the provider, the tickets go to that tracker
instead. With `none`, you get the ticket text in the conversation.

## How it runs

The five phases of an ideation run are below. Only the scope gate waits for your approval.

```mermaid
flowchart LR
    A[frame] --> B[recall]
    B --> C[probe]
    C --> D{scope: you approve}
    D --> E[emit]
    E --> F[wrap]
```

| Phase | What happens | What the engine requires to leave it |
|---|---|---|
| **frame** | Your idea, in your words, plus how much it's worth to you if you said | `idea` |
| **recall** | A KB search and a pattern search | both sets of `queries`, and an `outcome`: `found` with `citations`, `nothing-relevant`, or `degraded` with a `reason` |
| **probe** | The conversation | `problem`, `users`, `blast_radius`, `non_goals`, `smallest_slice`, `discarded`, and a `recommendation`; `build` also needs `proposed_tickets` |
| **scope** | You read the whole scope and say whether it's ready | your approval |
| **emit** | The decision, then the tickets | the decision recorded on the run, and an `outcome`: `ticketed` with `tickets`, or `no-ticket` with a `reason` |

The run is durable like any other: close the laptop halfway, and a fresh session resumes
it with the scope and your answers intact. Interrupting it while it creates tickets under
the `kb` provider doesn't duplicate any, because each one is keyed to the run.

Tickets are flat. When one depends on another, its body says which comes first.

## Where to go next

- [spawn-session](spawn-session.md) — opens the first ticket. You're offered it at the end.
- [kb-ticket](kb-ticket.md) — how the tickets themselves work.
- [What the articles look like](../walkthroughs/example-articles.md) — a decision article, annotated.
