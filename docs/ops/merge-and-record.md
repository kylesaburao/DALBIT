# Merging, recording and reporting

Open when you merge into main, at a phase's record step, and before you
report. The process rules at the top of [`BUILDER.md`](../BUILDER.md) and
[`DIRECTOR.md`](../DIRECTOR.md) override anything here.

## Worktrees and main

- Builders work in their own worktree and go live by merging into main (the
  user: "BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN").
  The director's Rojo serves main, and its auto-pull loop brings each push
  into the place in about 20 s ([rojo.md](rojo.md)).
- **Standing yes in scope**: once a phase brief is answered, the builder
  merges, builds and swaps without asking.
- A builder that runs agents in their own worktrees merges their branches
  into main itself (fast-forward); worktree agents can't run git on the main
  checkout.
- Small shared changes (plan constants, export fixes) land on main ahead of
  long builds, so no builder waits on another's commit.

## Commits and pushes

- Standing order (the user, 2026-10-28): commit and push automatically, and
  keep GitHub (`origin`, github.com/kylesaburao/DALBIT) up to date after
  every commit, builders' included. The user: "Do not ask me for trivial
  asks such as committing or pushing." Never force-push without asking.
- Tell the user to save the place in Studio before a commit.
- Commit only your own paths (`git add <paths>`), with the author
  `git -c user.name="Kyle Saburao" -c user.email="170990857+kylesaburao@users.noreply.github.com"`
  (the noreply address keeps the user's email private on GitHub) and no
  attribution lines.
- Push to `origin main` right away. A builder's phase commit is pushed before
  the director's review; fixes come as follow-up commits.
- Whenever a commit hash changes (rewrite) or a phase is renumbered, update
  every reference in the current docs in the same push.

## Who owns which file

- **The builder**, from its phase's start until its commit: the place,
  `render_plan.py`, the README and its mirror, the modules and their mirrors,
  the snapshots, DECISIONS, TOOLING and the `docs/ops/` topic docs its phase
  changes, HANDOFF and its phase's notes in `docs/`.
- **The director**: `docs/ROADMAP.md`, `docs/DIRECTOR*.md` and the briefs.
  Builders report their phase's status to the director instead of editing
  the roadmap.
- Only one session edits a file at a time. One writer at a time to the place,
  `render_plan.py`, `context_plan.py`, the README and the Build and Context
  modules; read-only subagents may run in parallel.

| File | Owner | Holds | Updated |
|---|---|---|---|
| `docs/ROADMAP.md` | the director | the phase plan and each phase's status | when a phase is planned, starts, finishes or passes review |
| `docs/HANDOFF.md` | the builder of the current phase | the project's current state for any new session, with pointers | at each phase's record step |
| `docs/STATE.md` | the builder of the current phase | what is built, phase by phase, with its numbers | at each phase's record step |
| `docs/DIRECTOR-HANDOFF.md` | the director | the live coordination state: phase states, who holds what, the user's open items, peer addresses, next actions | at a stop or compaction |
| `docs/prompts/NN-*.md` | the director | one phase's scope and rules, amended in place as answers arrive | before the phase and whenever its scope changes |
| phase notes in `docs/` (e.g. `lighting-sound-notes.md`, `detail-notes/`) | the phase's builder | working records, surveys and crops that the next phase needs | during the phase, committed with it |

## The record step (builder, before the report)

- Put everything the next phase needs in the repo: copy notes, surveys and
  crops out of scratchpads (scratchpads don't survive a session) into
  `docs/`.
- Update the README and its mirror (one file: `studio/Workspace.README.lua`),
  the modules' mirrors, DECISIONS, TOOLING or the `docs/ops/` docs where the
  phase changed a procedure, `docs/STATE.md` and HANDOFF.
- Record the user's answers in DECISIONS (rec and against-rec marked), from
  your brief. The director puts answers into the brief at once; the builder
  files them in DECISIONS at its record step, so DECISIONS has one writer per
  phase.
- **No SESSION-LOG.** Git history and DECISIONS carry it (the process rules).

## The report (builder to director)

Commit your own paths and push, then report: outcome and decisions, gate
results with numbers, snapshot rows, part and light counts, the instance tree
where it changed, captures with absolute paths and cameras (each was already
sent as it was taken), deviations and any remaining literals, open items, and
the commit hash.

After the push the director reviews ([review.md](review.md)). Fixes land as
follow-up commits.
