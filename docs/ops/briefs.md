# Briefs and handoffs between sessions (the director)

Open when you write or amend a brief, start or release a builder, move a
phase between builders, or hold one. Work passes between sessions in fixed
forms, so nothing lives only in one session's context. Compaction is in
[`docs/COMPACTION.md`](../COMPACTION.md) and a pause in
[`docs/PAUSE.md`](../PAUSE.md).

## Writing a brief

- One prompt per phase, `docs/prompts/NN-<phase>.md`, inside a
  ```` ```text ```` fence, for a fresh session that has no context.
- Every brief points to `docs/BUILDER.md` (the builder's side of the rules,
  with the process rules at its top) and to
  [`docs/ops/rules.md`](rules.md) (the binding build rules), and restates the
  phase-specific ones. It carries a report format
  ([merge-and-record.md](merge-and-record.md), "The report").
- It says which builder holds the place. When two builders run at once, it
  also says how the one without the place coordinates with it.
- If a builder has to wait (another builder still owns the place or shared
  docs), the brief says what it may do meanwhile (read, design, unparented
  prototypes, build code against agreed names, gates) and what it may not
  (place writes, Play mode, captures, repo edits). The director releases it
  by message once the blocking commit lands.
- Every brief that builds characters repeats the clothing rule
  ([rules.md](rules.md)).
- Commit and push the brief before the builder starts, because each brief's
  precondition is a clean tree.
- **Placeholders get an owner when they're written** (the user, 2026-11-06, after brief 42 answer 63's tower lines
  stayed "steadily lit until the stadium's show runs" with no owner). Any "until X", "for now", "dormant", "stand-in" or
  deferred step that leaves a user's request undelivered gets, at once, a numbered brief item naming the delivery that
  ends it. A contract note, area file, README line or code comment doesn't count as tracking.
- **Narrowing scope is explicit.** A later answer or task that covers less than an earlier one lists what it leaves out,
  and that item gets its own owner or the user's yes to drop it.

## A phase starts (director to builder)

- The brief is a committed, pushed file. The message points to the file; it
  never carries scope the file doesn't.
- Send it to the named builder session with `SendMessage`. The message says:
  who sends it, that the user asked for it, the HEAD the precondition
  expects, corrections since the brief was written, and that director
  messages relay answers and findings, not the user's approval of place
  changes.
- Later scope changes (new user answers, corrections) go into the brief file
  first, as a numbered item that quotes the user and marks against-rec
  choices. Then a short message tells the builder which item to re-read. The
  builder never has to reconstruct scope from a chain of messages.
- When a builder sends `ROJO CONNECT NEEDED`, or a Studio restart is due, ask
  the user right away and relay the reply ([rojo.md](rojo.md),
  [place.md](place.md)). These block the builder's module pushes.

## A phase ends (builder to director)

The builder commits and pushes, then reports
([merge-and-record.md](merge-and-record.md)). The director reviews after the
push ([review.md](review.md)). Fixes land as follow-up commits.

**Answer check, before a brief closes** (the user, 2026-11-06). The director goes through every numbered item of the brief
and marks it in one table at the brief's end: live (with the sha and how it was seen), moved (to a named brief item), or
dropped (with the user's words). An item with none of the three keeps the brief open. "Live" means the behaviour was seen
or read working, not that its parts exist: an item that animates or reacts names what drives it. The Play list comes from
this table, not only from what changed. On a request for a status or an orientation on an area, the director also searches
the earlier briefs for that area's open items, so an old request isn't taken for a new bug.

## Between builders

- Only one builder owns the place, the plan crate (`tools/rs/plan`), the README, the modules
  and the shared docs at a time. Ownership moves only on a commit: the next
  builder's precondition is a clean tree at the director's commit that
  follows the last builder commit.
- Items one phase finds for another (for example a note on UMBRA's
  overlapping seats, a layout survey) go through the director. The director
  records them and puts them in the next brief. Builders don't hand work to
  each other directly.
- Each builder deletes its own Studio backups (`Building_*`, `DalbitBuild_*`)
  once its phase gate passes (the process rules).

## Pipelining

The user, 2026-10-30: "You are responsible for ensuring continuous work
pipelining". The director keeps every builder working at all times. It
subscribes to each builder's idle notice, and on each one checks what that
builder is waiting for. No builder waits on another builder's subagent or
commit: small shared changes (plan constants, export fixes) land on main
ahead of long builds, and a builder without the place always has its next
phase's offline work (interview, design, build code against agreed names,
gates). Each builder runs independent steps as parallel subagents; only place
writes are serial. When a builder will be free soon, the director has its
next brief ready.

## Holds and interruptions

- To pause a builder (history rewrite, the user's break, a collision risk),
  send a STOP message naming exactly what to hold (git writes, place writes)
  and wait for its one-line confirmation before acting. Release it with a
  message giving the new HEAD and anything that changed (hashes, author
  identity, scope).
- The builder confirms a STOP or hold in one line and holds exactly what it
  names until it is released.
- If the user answers a builder directly while a director hold is in flight,
  the user's answer stands. Record it and continue.
- A global pause follows [`docs/PAUSE.md`](../PAUSE.md).
