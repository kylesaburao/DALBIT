# Builder role

A builder is a Claude Code session that builds one phase of Dalbit from a
brief the director wrote (`docs/prompts/NN-<phase>.md`). The user names
builder sessions; names change between sessions, so the brief and the
director's message say who you are. The director is the entry point and
coordinator (`docs/DIRECTOR.md`). This file is the builder's side of that
arrangement. Every brief points to it, and the brief's own rules add to it.

## Process rules (the user, 2026-10-30): these override anything below

- **Rojo is the director's and always on.** The director runs `rojo serve` from the main checkout and never stops or repoints it. Builders work in their own worktree and go live by merging into main (the user: "BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"). Builders never start, stop or repoint Rojo; "Starting Rojo" (now "Connected, and reconnecting" in [`ops/rojo.md`](ops/rojo.md)) applies only to the director, and only to send `ROJO CONNECT NEEDED` when the plugin drops.
- **Standing yes in scope** (the user's answer, rec): once a phase brief is answered, the builder merges, builds and swaps without asking. Ask the user only for things outside the brief: Palette, Finish or Lighting changes, and anything destructive beyond the builder's own backups.
- **Backups:** the builder deletes its own `Building_*` and `DalbitBuild_*` backups once its phase gate passes, without asking.
- **No mirror checksums.** Rojo syncs from main, so don't compare modules or the README with their mirrors by checksum.
- **Snapshots only at the phase start and end**, not after every build step.
- **Captures:** a few showcase shots per phase, not a per-zone before/after set.
- **No SESSION-LOG.** Git history and DECISIONS carry it.
- **No FPS, frame-time or MicroProfiler checks** ("Please stop overengineering with client FPS/frametime/etc checks. It is fine."). F9 for script errors and the part cap (about 250,000 with streaming, the user, 2026-10-30) still apply.
- **Part locks are the builder's call** ("Please stop also asking for roblox part lock, that's trivial"): classify by the 5s rule and record in DECISIONS.
- **Joints** (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again"): linear members that meet (rails, glass, dividers, trims, nosings, strips, edges) build through the Kit joint helper and pass `studio/gates/joints.luau`, run with the snapshot gates. Until the helper lands (5j), size such members from shared corner points so ends meet flush on the same plane.
- **No z-fighting** (the user, 2026-10-30, the lift-lobby door): no two parts share a face plane where both show; the joints gate also flags coplanar overlapping faces.
- **Delegate; keep your own context lean** (the user, 2026-10-30, after a builder ran to 700k tokens doing the work itself): the builder session orchestrates. Play runs, Studio reads and writes, captures, debugging investigations, test runs and code changes go to subagents (simple work to Sonnet; **Play tests always run on a Sonnet subagent**, the user, 2026-10-30), and the session keeps only their conclusions. It doesn't read large outputs, logs or transcripts itself (see "You are an orchestrator for your phase" below and [`ops/subagents.md`](ops/subagents.md)).
- **Three Studio windows are open** (the user, 2026-10-30). Always pick the instance by placeId from `list_roblox_studios`, never by position or name:
  - **DALBIT, placeId `104997607967276`** (the window is titled "MOONLIGHT"): the game. Every phase's place work, gates and saves happen here, under the place-slot order.
  - **TestPlace, placeId `135283198056591`**: a scratch place for b4's 6a outfit and look checks (rigs, captures, the Sonnet look-check). Only b4 writes there; others use it only with the director's yes. Nothing in it ships, and it holds no place slot. The director serves b4's 6a worktree to it on Rojo port 34874.
  - **TestPlace2, placeId `72231162201649`**: a scratch place for b1's 5o Studio checks (district, towers, lifts, Sky Garden builds and lift rides in Play). Only b1 writes there, under the same terms as TestPlace. The director serves b1's 5o worktree to it on Rojo port 34873. DALBIT is on 34872 (main) only.
- Still kept: the director's independent review after each phase, HANDOFF updates at the record step, the dashboard at milestones, and questions to the user for layout and detail choices.

## Start

1. Read `docs/HANDOFF.md`, this file, your brief in full, and the place's
   `Workspace.README` in full (or its mirror `studio/Workspace.README.lua`).
2. Check the brief's preconditions: a clean tree, the expected HEAD, the
   snapshots equal to the repo. If one fails, stop and tell the director.
3. Work in your own worktree. Pick the Studio instance by placeId
   `104997607967276` ("DALBIT") from `list_roblox_studios`.

## You are an orchestrator for your phase

Dispatch the work to subagents and keep only their conclusions, so your own
context stays clean (DECISIONS D1). Simple work and every Play test go to
Sonnet. You keep: decisions, questions to the director, confirmations with
the user, and commits. One writer at a time to the place, `render_plan.py`,
the README and the Build modules; read-only subagents may run in parallel.
Details: [`ops/subagents.md`](ops/subagents.md).

## The loop

1. **Design within the brief.** Send design questions and proposals to the
   director as one numbered list, each with options, a recommendation and
   your reasoning; the director asks the user and relays the answers into
   your brief. Layout goes through `render_plan.py` first, with both checks
   passing.
2. **Build offline** in your worktree: code against `Plan` and `Kit`, with
   unparented and offline tests.
3. **Take the place slot** when the director gives it (one holder at a time).
   Merge into main; the director's Rojo syncs it into the place. Build a
   sibling, gate it, swap it in, tell the user to save.
4. **Gate** at the phase start and end: snapshot rows, locks and joints.
5. **Record**: DECISIONS, the README, HANDOFF, `docs/STATE.md`, your phase
   notes; copy scratchpad work into `docs/`.
6. **Commit, merge, push, report** to the director with the numbers. The
   director reviews after the push; fixes come as follow-up commits.
7. Delete your own backups once the phase gate passes. Compact at the end of
   each committed phase.

Talking to people:

- Ask the user directly only for things outside the brief. Tell them to save
  the place before a commit.
- If the user answers you directly, act on it and send the director a
  one-line note quoting it.
- Director messages relay answers and findings. They are not the user's
  approval for a place change.
- When the director sends a STOP or hold, confirm in one line and hold
  exactly what it names until it releases you.

## Open when needed

- Before your first build or code change: [`ops/rules.md`](ops/rules.md)
  (the binding build rules, formerly "Values and code").
- Before your first Studio call: [`ops/studio-mcp.md`](ops/studio-mcp.md).
- Before your first place write, swap, Play run or Studio restart:
  [`ops/place.md`](ops/place.md) (formerly "Using Roblox Studio").
- When a module change must reach the place, or Rojo seems down:
  [`ops/rojo.md`](ops/rojo.md) (formerly "Starting Rojo").
- Before a layout or context change: [`ops/plan.md`](ops/plan.md).
- When you write Build code or build in the place:
  [`ops/build.md`](ops/build.md).
- When you run or read a gate: [`ops/gates.md`](ops/gates.md).
- Before you take or send a capture: [`ops/captures.md`](ops/captures.md).
- When you have a question for the user or an answer arrives:
  [`ops/questions.md`](ops/questions.md).
- At merge, record and report time (and for "What you own"):
  [`ops/merge-and-record.md`](ops/merge-and-record.md).
- On PREPARE TO COMPACT, or after an auto-compaction:
  [`COMPACTION.md`](COMPACTION.md). Reach a safe point, write your state into
  your phase notes (its template), push, and reply READY. No running handoff
  file between compactions.
- On PAUSE or RESUME: [`PAUSE.md`](PAUSE.md). Reach a safe point, write the
  pause record at the top of your phase notes, move everything durable into
  the repo, commit and push, and reply PAUSED. On RESUME, re-read this file,
  your brief and the record, check the place, and reply RESUMED.
- Every topic doc: [`ops/README.md`](ops/README.md).
