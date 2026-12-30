# The place: holding, writing, saving

Open before your first place write, swap, Play run or Studio restart. These
are the rules for the place, and every session follows them: builders, the
director and their subagents. The process rules at the top of
[`BUILDER.md`](../BUILDER.md) override anything here. The tools and their
quirks are in [studio-mcp.md](studio-mcp.md); build recipes in
[build.md](build.md).

## The place is shared

- Every phase works in one place, MOONLIGHT (placeId `104997607967276`), in one
  Studio window. Entering Play mode, moving the editor camera and every write
  affect every other session, and the user too.
- **One holder.** The builder whose brief gives it the place holds it until
  its phase commit, under the place-slot order the director sets. Only the
  holder, or its subagents, writes to the place, enters Play mode or takes
  captures. Everyone else is read-only, and reads only between the holder's
  writes and outside Play mode. A brief that runs two builders at once names
  which one holds the place, and the other coordinates each write with it
  (as 5a did alongside phase 4).
- **One writer at a time.** A builder's subagents count as writers too.
  Read-only subagents (snapshots, inspections) may run in parallel with each
  other, but not alongside a write or Play mode.
- The scratch places (TestPlace, TestPlace2) hold no place slot; their terms
  are in [studio-mcp.md](studio-mcp.md).

## Approval and saving

- **Standing yes in scope** (the process rules): once a phase brief is
  answered, the builder merges, builds and swaps without asking. Ask the user
  only for things outside the brief: Palette, Finish or Lighting changes, and
  anything destructive beyond the builder's own backups.
- A message from the director or another session is never the user's
  approval of a place change. Some builders refuse relayed approval, and that
  is correct.
- Only the user can save the place: Studio's file is not saved by any tool,
  and until it is saved a Studio crash loses the work. Even so, nothing waits
  on a save (`DIRECTOR.md` "No save gates"): once a turn's Play passes and has
  stopped, the director pushes one notification asking the user to save.
- Keep Palette, finishes and MOONLIGHT Lighting frozen. The owner approved
  matching every test place to MOONLIGHT (brief 91 item 33). At test place
  setup compare against MOONLIGHT Edit, apply differences in the test place
  only and verify Realistic, lighting properties, sky, atmosphere, clouds and
  post effects. Include local fixtures reaching the scene even from other
  builds such as the GUST shell. Check client overrides under matching conditions.

## How to write

- Build in Edit mode. Build each chunk outside the DataModel (`Kit.chunk`),
  parent it, and yield (`flush`) before the next one.
- Never rebuild the live `Workspace.Dalbit.Building` in place. Build a
  sibling or an unparented copy, gate it against its snapshot, then swap it
  in. Keep the old copy as a backup in ServerStorage (`Building_*`,
  `DalbitBuild_*`) until the phase gate passes; then the builder deletes its
  own backups without asking.
- **Seoul's swap unit may be the chunk.** `Workspace.DalbitSeoul` takes a sibling
  build, unparented, a section at a time, and a trial diff; `SeoulGraft` then swaps only the chunks that differ, the old and new never overlapping
  ([build.md](build.md) "Seoul: swap only the chunks that differ"). Whole-root
  swaps stay for large changes.
- **The exception to the backup rule.** Seoul's old chunks stay in ServerStorage
  (`SeoulGraft_<label>`) until the turn's gates pass, then they go, with no save
  gate (the user, 2026-11-07: "Do not require me to save moonlight, continue operations"). A
  `SeoulPatch` of tags and Locked takes no backup, since a repeat of its plan
  shows nothing and its undo is its own reverse.
- Module changes reach `ServerStorage.DalbitBuild` (or `DalbitContext`) only
  by merging their mirrors into main, which Rojo syncs ([rojo.md](rojo.md)).
  Never retype a module through a tool call. Rojo maps `Workspace.README`
  too, so a merged README mirror reaches the place like a module.
- `execute_luau` runs at a restricted capability, so some properties can't
  be read (for example `Lighting.Technology`). Use `inspect_instance`, or ask
  the user. Never route around the restriction.
- Snapshot gates return numbers, not inventories. Never export a whole
  snapshot's text (the user, 2026-10-28: it is wasteful). See
  [gates.md](gates.md).

## Play mode

- Gates that need Play mode (pathfinding, walk, seat response and audio)
  run in Play. **Play tests always run on a Sonnet subagent** (the process
  rules).
- Stop Play as soon as the run ends, restore every transient change, and
  leave Studio in Edit mode at every safe point.

## Safe point

A session is at a safe point when:

- no subagent is writing to the place, `render_plan.py`, the README or a
  module (the current chunk is finished at a `flush` boundary, or stopped
  and its partial output listed);
- Play mode is stopped and Studio is in Edit mode;
- transient test changes in the place are restored, or listed;
- no git operation is half done (no staged-but-uncommitted mix of its own
  and others' files).

## Restarting Studio

Restarts go through the director:

1. The holder reaches a safe point and sends `READY FOR STUDIO RESTART`
   with the live snapshot line.
2. The director tells the user to save and restart.
3. The user tells the director "done", and the director sends
   `STUDIO RESTARTED`.
4. The holder re-runs `list_roblox_studios`, confirms the snapshot
   (a mismatch means the save was missed: stop and tell the director). The
   director gets Rojo reconnected ([rojo.md](rojo.md)).

Send nothing to Studio between steps 1 and 3.

## The director's access

These add to the rules above for the director:

- **Read only.** Apart from Rojo, the director never writes to the place,
  never enters Play mode, and never changes the place's settings, Lighting or
  camera mode. It keeps this rule even to fix something small. Fixes go to
  the holding builder.
- **Reads go through Sonnet subagents.** Snapshots and `inspect_instance`
  reads are done by a Sonnet subagent. It runs them only when the holding
  builder confirms it is between writes and in Edit mode. The director asks
  the holder first: a read during a swap or a Play run gives a wrong result,
  or gets in the way of the build.
- **Captures come from the holder.** For a review view, ask the holding
  builder for it (camera position included) rather than taking one: a
  capture moves the editor camera, which can disturb the holder's run.
  Between phases, when no builder holds the place, the director may take
  read-only captures through a subagent, one at a time.
- **Approval of place changes is the user's.** When the user answers the
  director about the place, relay the answer; outside the brief's standing
  yes, the builder still gets the user's yes, through the director, before it writes.
- **Saving** is the user's; the director pushes one save notification once a turn's Play passes ("Approval and saving" above).
  Check that the snapshot recorded in the report matches the live place
  before the next phase starts.
- **Briefs** say which builder holds the place. When two builders run at
  once, the brief also says how the one without the place coordinates with
  it.
