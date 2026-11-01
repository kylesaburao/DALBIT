# Brief 33: code architecture proposal (d3)

Owner: the session d3, briefed by the director (session k-bbq-roblox-51) on 2026-10-31 at the user's word: "act as a
code architecture improver. It will scan a sufficient codebase version and propose how to better structure the
scripts around a better design."

## The user's answers (2026-10-31)

1. **Goals** (all four): easy for agents to work in (small modules, contracts in headers, predictable locations and
   names); testable offline (logic in pure modules, thin Roblox wiring); clear ownership (one owner per state,
   remote, attribute and Instance tree, others go through it); fewer cross-area tangles (narrow typed interfaces
   between food, NPCs, club, player and the rest).
2. **Priority when goals conflict:** clear ownership first, then fewer cross-area tangles, then offline
   testability, then agent ease ("Clear ownership first").
3. **Depth:** a proposal and a migration plan, no code changes ("Proposal and migration plan"): the target
   structure, the patterns every system follows, and a step-by-step plan per area that the builders can carry
   out later.
4. **Code version:** today's main, re-checked against main before delivery, because the code-quality migrations
   are moving files ("Main now, refreshed later"). Note the sha read and the sha re-checked.
5. **House patterns:** yes, a short pattern guide ("Yes, a short pattern guide"): one page, a worked example per
   pattern (a system's server script, pure rules, client and names table; how remotes are declared; how a system
   hands state to another), written so it can go into `docs/ops/rules.md` once the user approves it.
6. **File moves and renames:** allowed in the proposal, batched ("Yes, batched"): group every move or rename into
   as few batches as possible. Each batch is one planned restart of every Rojo serve and one reconnect, done
   only with the user's yes, by the director.

## Deliverables

- `docs/reviews/architecture-proposal.md`:
  - the current structure and its problems, ranked by the priority above, each with evidence (file:line);
  - the target structure;
  - the pattern guide;
  - the migration plan per builder area (b1 to b6, `docs/builders/README.md`), with the move/rename batches listed.
- Questions for the user go through d3's own AskUserQuestion: plain words, recommended option first. Answers are
  recorded in the proposal.

## Limits

d3 reads only. It edits no code, Kit or tests, writes to no Studio place, runs no Play, starts no builders, runs or
restarts no Rojo serve, and moves no checkout. It commits only its proposal file (rebase first). The builders' current
work (code-quality migrations, 6b3 on branch `6b3-b2`) is in flight: the proposal builds on it rather than
contradicting it, and flags any conflict to the director. It respects the existing rules: `docs/ops/rules.md`
"Code quality" and "Types" (no `:: any` to quiet the checker), the gate-tampering rules in CLAUDE.md, and no
performance or FPS work.

## Outcome

The user approved d3's final proposal (f01898f2) on 2026-10-31 ("Approve"): its pattern guide is now
`docs/ops/rules.md` "Architecture patterns"; the restructuring hold in `docs/BUILDER.md` is lifted; each builder takes
its migration steps (section 4) after its current work and brief 34. Open: D1, one beat grid for the club, for a later
club brief.
