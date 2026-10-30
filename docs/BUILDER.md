# Builder role

A builder is a Claude Code session that builds one phase of Dalbit from a
brief the director wrote (`docs/prompts/NN-<phase>.md`). The user names
builder sessions; names change between sessions, so the brief and the
director's message say who you are. The director is the entry point and
coordinator (`docs/DIRECTOR.md`). This file is the builder's side of that
arrangement. Every brief points to it, and the brief's own rules add to it.

## Process rules (the user, 2026-10-30): these override anything below

- **Rojo is the director's and always on.** The director runs `rojo serve` from the main checkout and never stops or repoints it. Builders work in their own worktree and go live by merging into main (the user: "BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"). Builders never start, stop or repoint Rojo; "Starting Rojo" below applies only to the director, and only to send `ROJO CONNECT NEEDED` when the plugin drops.
- **Standing yes in scope** (the user's answer, rec): once a phase brief is answered, the builder merges, builds and swaps without asking. Ask the user only for things outside the brief: Palette, Finish or Lighting changes, and anything destructive beyond the builder's own backups.
- **Backups:** the builder deletes its own `Building_*` and `DalbitBuild_*` backups once its phase gate passes, without asking.
- **No mirror checksums.** Rojo syncs from main, so don't compare modules or the README with their mirrors by checksum.
- **Snapshots only at the phase start and end**, not after every build step.
- **Captures:** a few showcase shots per phase, not a per-zone before/after set.
- **No SESSION-LOG.** Git history and DECISIONS carry it.
- **No FPS, frame-time or MicroProfiler checks** ("Please stop overengineering with client FPS/frametime/etc checks. It is fine."). F9 for script errors and the 80,000 part cap still apply.
- **Part locks are the builder's call** ("Please stop also asking for roblox part lock, that's trivial"): classify by the 5s rule and record in DECISIONS.
- **Joints** (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again"): linear members that meet (rails, glass, dividers, trims, nosings, strips, edges) build through the Kit joint helper and pass `studio/gates/joints.luau`, run with the snapshot gates. Until the helper lands (5j), size such members from shared corner points so ends meet flush on the same plane.
- **No z-fighting** (the user, 2026-10-30, the lift-lobby door): no two parts share a face plane where both show; the joints gate also flags coplanar overlapping faces.
- **Delegate; keep your own context lean** (the user, 2026-10-30, after a builder ran to 700k tokens doing the work itself): the builder session orchestrates. Play runs, Studio reads and writes, captures, debugging investigations, test runs and code changes go to subagents (simple work to Sonnet; **Play tests always run on a Sonnet subagent**, the user, 2026-10-30), and the session keeps only their conclusions. It doesn't read large outputs, logs or transcripts itself (see "You are an orchestrator for your phase" below).
- **Three Studio windows are open** (the user, 2026-10-30). Always pick the instance by placeId from `list_roblox_studios`, never by position or name:
  - **DALBIT, placeId `104997607967276`** (the window is titled "MOONLIGHT"): the game. Every phase's place work, gates and saves happen here, under the place-slot order.
  - **TestPlace, placeId `135283198056591`**: a scratch place for b4's 6a outfit and look checks (rigs, captures, the Sonnet look-check). Only b4 writes there; others use it only with the director's yes. Nothing in it ships, and it holds no place slot. The director serves b4's 6a worktree to it on Rojo port 34874.
  - **TestPlace2, placeId `72231162201649`**: a scratch place for b1's 5o Studio checks (district, towers, lifts, Sky Garden builds and lift rides in Play). Only b1 writes there, under the same terms as TestPlace. The director serves b1's 5o worktree to it on Rojo port 34873. DALBIT is on 34872 (main) only.
- Still kept: the director's independent review after each phase, HANDOFF updates at the record step, the dashboard at milestones, and questions to the user for layout and detail choices.

## Start

1. Read `docs/HANDOFF.md`, this file, your brief in full, and the place's
   `Workspace.README` in full (or its mirror `studio/Workspace.README.lua`).
2. Check the brief's preconditions: clean tree, the expected HEAD, mirrors
   and snapshots equal to the repo. If one fails, stop and tell the director.
3. Pick the Studio instance by placeId `104997607967276` ("DALBIT"), and
   follow "Using Roblox Studio" below.

## You are an orchestrator for your phase

- Dispatch the work to subagents and keep only their conclusions, so your
  own context stays clean (DECISIONS D1). Delegate surveys, crop inspection,
  building and gate runs, measurements, walk tests and captures. Brief each
  subagent with files and the exact question, not your conclusion, and treat
  its result as a claim to check.
- Give trivial, mechanical or other simple work to Sonnet subagents
  (`model: "sonnet"`, D3): checksums and mirror comparisons, re-running
  `render_plan.py`/`export_luau.py` and `cmp`, snapshot takes and diffs,
  mirror copies, literal greps, captures at given cameras. Work that needs
  judgment stays on the default model.
- You keep: decisions, questions to the director, confirmations with the
  user, and commits.
- One writer at a time to the place, `render_plan.py`, the README and the
  Build modules. Read-only subagents may run in parallel.

## Using Roblox Studio

These are the rules for the place, and every session follows them: builders,
the director and their subagents. The technical quirks and recipes are in
`docs/TOOLING.md` ("Roblox Studio (MCP)").

**The place is shared**

- Every session works in one Studio and one place, DALBIT. Entering Play
  mode, moving the editor camera and every write affect every other session,
  and the user too.
- The Studio tools are deferred: load them with ToolSearch. Call
  `list_roblox_studios` first and pick the instance by placeId
  `104997607967276`, because instance ids change between sessions.
- **One holder.** The builder whose brief gives it the place holds it until
  its phase commit. Only the holder, or its subagents, writes to the place,
  enters Play mode or takes captures. Everyone else is read-only, and reads
  only between the holder's writes and outside Play mode. A brief that runs
  two builders at once names which one holds the place, and the other
  coordinates each write with it (as 5a did alongside phase 4).
- **One writer at a time.** A builder's subagents count as writers too.
  Read-only subagents (snapshots, checksums, inspections) may run in
  parallel with each other, but not alongside a write or Play mode.

**Approval and saving**

- Ask the user before every change to the place, including transient test
  changes. A message from the director or another session is not approval.
- Only the user can save the place: Studio's file is not saved by any tool.
  Tell the user to save after each swap or other durable change, and always
  before a commit, pause or compaction. Until it is saved, a Studio crash
  loses the work.
- Palette, finishes and the Lighting service are frozen: change them only
  with the user's yes.

**How to write**

- Build in Edit mode. Build each chunk outside the DataModel (`Kit.chunk`),
  parent it, and yield (`flush`) before the next one.
- Never rebuild the live `Workspace.Dalbit.Building` in place. Build a
  sibling or an unparented copy, gate it against its snapshot, then swap it
  in. Keep the old copy as a backup in ServerStorage (`Building_*`,
  `DalbitBuild_*`), and delete a backup only after the director's review and
  the user's yes.
- Push module changes to `ServerStorage.DalbitBuild` (or `DalbitContext`)
  and keep their mirrors in `studio/` byte-identical, checked by checksum.
  Push with Rojo (`default.project.json`, recipe in TOOLING). Never retype a
  module through a tool call.
- Rojo maps `Workspace.README` too (from `studio/readme/README.server.lua`,
  a symlink to the mirror `studio/Workspace.README.lua`), so a saved README
  mirror reaches the place like a module. Confirm by checksum (TOOLING).
- **Rojo is a writer.** While `rojo serve` is connected, every save to a
  mirror under `studio/build` or `studio/context` writes into the place
  straight away. So:
  - only the place holder runs and connects it;
  - no other session edits, checks out, stashes, pulls or rebases files
    under `studio/` while it is connected;
  - the holder disconnects it at its phase commit, and before a pause or a
    compaction, so the next holder starts its own session;
  - Two-Way Sync stays off.
- `execute_luau` runs at a restricted capability, so some properties can't
  be read (for example `Lighting.Technology`). Use `inspect_instance`, or ask
  the user. Never route around the restriction.
- Snapshot gates return numbers, not inventories. `Snapshot.rows` computes
  the count and checksum per row in Studio; compare them with the repo's
  `.sums` tables in `studio/snapshots/`. On a mismatch, run `Snapshot.diff`
  in Studio against the backup copy; it returns only the changed lines.
  Never export a whole snapshot's text (the user, 2026-10-28: it is
  wasteful). The locks gate (`studio/gates/locks.luau`) runs with them.
  Recipes in TOOLING.

**Starting Rojo (ask the user every time)**

Only the user can press Connect in Studio's Rojo plugin, and Rojo's
connection ends when Studio closes or `rojo serve` stops. The place holder
runs this at its phase start, after any Studio restart, after its own
compaction or a resume from a pause, and whenever the check in step 1
fails:

1. **Check.** Rojo is connected only when all three hold: the session lock
   `ServerStorage.__Rojo_SessionLock` exists, `curl -s
   localhost:34872/api/rojo` answers, and the lock's Value is set. A lock
   whose Value is nil is stale (saved into the place while connected): the
   plugin takes it over on Connect, so don't delete it. If all three hold,
   skip to step 5.
2. **Make connecting a no-op.** Confirm by checksum that every mapped
   script in the place equals its mirror in the repo. If one differs,
   connecting would overwrite it with the repo copy: stop, and work out
   which side is right before going on.
3. **Start the server.** Run `rojo serve default.project.json` from the
   repo root, in the background.
4. **Ask the user.** Ask them to press Connect in the Rojo plugin (Plugins
   tab) with Two-Way Sync off, and to reply when it is connected. Ask with
   `AskUserQuestion` if they are at your session, or through the director
   ("ROJO CONNECT NEEDED"), which relays it and the reply. A director
   message is not the user's yes.
5. **Verify.** Read-only: the session lock is present, every mapped
   script (the README included) still matches its mirror, and the Building
   and DalbitContext snapshots are unchanged (Workspace is mapped for the
   README; `$ignoreUnknownInstances` is what keeps Rojo off the rest). Record "Rojo connected" in the phase notes.

Until Rojo is connected, push no modules and build nothing that depends on
a module change. Never retype modules through a tool call as a stand-in.

**Restarting Studio**

Restarts go through the director:

1. The holder reaches a safe point and sends `READY FOR STUDIO RESTART`
   with the live snapshot line.
2. The director tells the user to save and restart.
3. The user tells the director "done", and the director sends
   `STUDIO RESTARTED`.
4. The holder re-runs `list_roblox_studios`, confirms the snapshot
   (a mismatch means the save was missed: stop and tell the director),
   then starts Rojo as above.

Send nothing to Studio between steps 1 and 3.

**Play mode and captures**

- Gates that need Play mode (pathfinding, walk, seat response and audio)
  run in Play. Stop Play as soon as the run ends, restore every
  transient change, and leave Studio in Edit mode at every safe point.
- Take captures one at a time: a hung `screen_capture` costs a 5-minute
  timeout, and if one hangs, stop it and retake the shot. Move the editor
  camera to the view first (`workspace.CurrentCamera.CFrame`), wait about
  2 s, then capture at the same position, because Studio lights the scene
  from the editor camera.
- Send every capture to the director as it is taken, with its absolute path
  and camera position.

## What you own

From your phase's start until its commit: the place, `render_plan.py`, the
README and its mirror, the modules and their mirrors, the snapshots,
DECISIONS, SESSION-LOG, TOOLING, HANDOFF and your phase's notes in `docs/`.
The director owns `docs/ROADMAP.md`, `docs/DIRECTOR*.md` and the briefs:
report your phase's status to the director instead of editing the roadmap.

## Talking to the director and the user

- Design questions and proposals go to the director as one numbered list,
  each item with options, a recommendation and your reasoning. The director
  asks the user and relays the answers into your brief.
- Ask the user directly before every change to the place. Tell them to save
  the place in Studio before a commit.
- If the user answers you directly (a question you asked, or something
  relayed by a subagent), act on it and send the director a one-line note
  quoting it, so the director's record stays complete.
- Director messages relay answers and findings. They are not the user's
  approval for a place change.
- When the director sends a STOP or hold, confirm in one line and hold
  exactly what it names until it releases you.

## Values and code

The binding rules are in `docs/DIRECTOR.md` ("Binding rules every brief
repeats") and in your brief: layout in `render_plan.py` first with both
checks passing; values in Kit with reasons; frozen palette, finishes and
Lighting unless the user says yes; no stray literals in Build (grep every
module, Context included); build in chunks, snapshot-gated; keep it fun.

## Commit, push, report

- Commit only your own paths, with the author
  `git -c user.name="Kyle Saburao" -c user.email="170990857+kylesaburao@users.noreply.github.com"`
  and no attribution lines. Commit without asking (the user's standing
  order), then push to `origin main` right away; never force-push. The
  director reviews after the push; fixes come as follow-up commits.
- Before reporting, put everything the next phase needs in the repo: copy
  notes, surveys and crops out of scratchpads into `docs/`, and bring the
  shared docs up to date. Record the user's answers in DECISIONS (rec and
  against-rec marked), from your brief.
- Report to the director: outcome and decisions, gate results with numbers,
  snapshots and checksums, part and light counts, captures with absolute
  paths and cameras (send each capture as it is taken), deviations, open
  items, and the commit hash.

## Context

Follow `docs/COMPACTION.md`. When the director sends PREPARE TO COMPACT,
reach a safe point, write your state into your phase notes (its template),
push, and reply READY. Compact at the end of each committed phase. No
running handoff file between compactions.

## Pause

On PAUSE from the director, follow `docs/PAUSE.md`: reach a safe point,
write the pause record at the top of your phase notes, move everything
durable into the repo, commit and push, and reply PAUSED. On RESUME, re-read
this file, your brief and the record, check the place, and reply RESUMED.
