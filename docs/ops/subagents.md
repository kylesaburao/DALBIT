# Subagents and delegation

Open before you hand work to a subagent, or when your own context grows.

## The rule

**Delegate; keep your own context lean** (the user, 2026-10-30, after a
builder ran to 700k tokens doing the work itself). Every builder session is
an orchestrator for its phase (DECISIONS D1, the user, 2026-10-28): it
dispatches the work to subagents and keeps only their conclusions.

- Play runs, Studio reads and writes, captures, debugging investigations,
  test runs and code changes go to subagents; so do surveys, crop
  inspection, building and gate runs, measurements and walk tests.
- The session doesn't read large outputs, logs or transcripts itself.
- **Small steps stay in-house** (the user, 2026-10-29: "You do it yourself", after a subagent was spawned to sync
  the README into the place, and "over-engineering", to a Play agent with too deep a measurement plan). A step of a
  few tool calls is done directly, even by an orchestrator; delegate only parallel or bulky work, and keep checks
  proportionate to the change.
- It keeps: decisions, questions to the director, confirmations with the
  user, and commits.
- Brief each subagent with files and the exact question, not your
  conclusion, and treat its result as a claim to check.
- One writer at a time to the place, `render_plan.py`, `context_plan.py`,
  the README and the Build and Context modules. Read-only subagents may run
  in parallel. Independent steps run as parallel subagents; only place
  writes are serial.

## Which model

- **Sonnet** (`model: "sonnet"`, DECISIONS D3) for trivial, mechanical or
  other simple work: re-running `render_plan.py`/`export_luau.py` and `cmp`,
  snapshot takes and diffs, literal greps, captures at given cameras,
  dashboard updates. This is a standing order for the director too: its
  regenerations, greps, snapshot checks, Studio reads, capture runs and other
  simple work go to Sonnet subagents.
- **Play tests always run on a Sonnet subagent** (the user, 2026-10-30).
- **UI work goes to Sonnet agents** (the user, 2026-11-13): HUD, panel and screen
  work, its implementers included (`.claude/agents/builder.md`).
- **Character looks**: a Sonnet subagent judges every NPC or uniform outfit
  against its intended look ([rules.md](rules.md)).
- Work that needs judgment (design, crop inspection, reviewing captures,
  deciding fixes, building chunks) stays on the default model.
- An independent reviewer (e.g. a Fable subagent) gives a second read of a
  plan or phase, briefed with files, not conclusions ([review.md](review.md)).
- Reuse a named agent while the session lasts rather than spawning a new one.

## Who does what

The who-does-what table tops [`DIRECTOR.md`](../DIRECTOR.md).

## Worktree agents

A builder may run agents in their own worktrees, one per independent step
group, each on its own branch. Worktree agents can't run git on the main
checkout, so the builder merges their branches into main itself
(fast-forward) ([merge-and-record.md](merge-and-record.md)).

## Past delegations (record)

- A general-purpose subagent on the **Fable** model reviewed the plan sheet
  (see `docs/reviews/`). Its scratch files (crops and a measuring script)
  were in the session scratchpad and are not preserved; the report is.
- Kit lock (2026-10-27): general-purpose subagents "Snapshot Scribe" (paged
  snapshots out of Studio into `studio/snapshots/`, verifying each page's
  checksum) and "Tone Detective" (recovered the tile-tone RNG order from the
  place: one `NextInteger` per grid cell, stone rows-first, paving
  columns-first including cells under the lawn).
- Full shell (2026-10-27): a general-purpose "Snapshot Scribe" subagent paged
  `studio/snapshots/building.txt` (2,715 lines) out of Studio, read-only.
- Main-floor fit-out (2026-10-28): BA1 used subagents for the surveys, the
  plan draft, each zone's constructors, the place writes (one writer at a
  time), the gate runs, the walk test and the captures; Sonnet subagents for
  the mechanical work (traces, checksums, snapshot re-derivations, the
  clearances run). Who did what is in SESSION-LOG §17.
- Lower-floor fit-out (2026-10-28): BA2 used a writer subagent (Kit and Build
  code, unparented tests), Sonnet push-and-build agents, gates agents
  (clearances, pathfinding, walk tests, captures), a tint-test agent (Play
  only) and survey agents. Who did what is in SESSION-LOG §18.
- Context (2026-10-28, phase 5a): BA1 used an implementer subagent for the
  signature-tower code (unparented builds and elevations) and a Sonnet
  subagent to export `studio/snapshots/context.txt`, each reviewed by BA1.
  Who did what is in SESSION-LOG §19.
- ECLIPSE detail (2026-10-28 to 2026-10-29, phase 5c1): BA2, then b2, used a
  plan writer (`render_plan.py`), writers W1 (the rig), W2 (furniture and
  dressing) and W3 (waves and halo) for the Kit and Build code and its
  unparented tests, a tooling agent (the Rojo project and its offline proof),
  Play-check, test and capture agents (the laser log, the puck and wash
  tests; their tools in `docs/detail-notes/5c1-tools/`), and Sonnet agents
  for checksums, snapshots and mirror checks; each report reviewed by the
  builder. Briefs in `docs/detail-notes/5c1-briefs/`; who did what is in
  SESSION-LOG §21.
- HWA lower and UMBRA detail (2026-10-30, phase 5c2): b1 ran worktree agents
  in parallel, one per design step group (steps 1–2, 3–4, 5–6, 7–9, 10, 11,
  12, 13), each on its own branch, and merged their branches into main; b1
  ran the values check, the swap and the gates, with a Sonnet agent for the
  clearances run. DECISIONS "5c2: HWA lower and UMBRA detail".
