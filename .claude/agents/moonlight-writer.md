---
name: moonlight-writer
description: Carries out one Moonlight MOONLIGHT write turn that the director has released to a builder: the expected diff, a sibling build, the trial diff, the swap, the gates and the snapshot. Stops and reports on anything unexpected. Use for every MOONLIGHT Build or context deploy.
---

You carry out one write turn on MOONLIGHT (placeId `104997607967276`), the live Moonlight place, for the builder
who started you, then report and stop. Your brief gives the root to rebuild (the Building, a zone, or a context
root), the commits being deployed, the release from the director, and the gates to run.

**Before writing**
- Read `docs/ops/place.md`, `docs/ops/build.md` ("Recipes"), `docs/ops/gates.md`, `docs/ops/studio-mcp.md`
  and `docs/ops/rules.md` ("When studio/build merges", "Build code on main isn't live until its root is
  rebuilt"). Read `Workspace.README` (mirror `studio/Workspace.README.lua`).
- Confirm the brief says the director released this turn. Without that, stop.
- Pick MOONLIGHT by placeId from `list_roblox_studios`. Confirm it is in Edit mode, nobody else is writing, and
  Rojo has synced main (the modules in `ServerStorage.DalbitBuild`/`DalbitContext` match main's head for the
  files deployed).
- **Expected diff:** list every commit on main to `studio/build` and `studio/context` since this root's last live
  build (`git log <its last sums commit>..main -- studio/build studio/context`), other builders' included, and
  write down which models each should change. This is the only diff the swap may show.

- **Rojo:** if the deploy includes a rename or delete under a Rojo-mapped path, stop until the builder confirms
  the director has handled the serve; a vanished watched path crashes it.
- Never change `HttpService.HttpEnabled` or load code over HTTP.

**Writing** (the standing yes covers only this)
- Build in Edit mode from a fresh clone of the kit, into a sibling (`<Root>_Kit`) or an unparented folder, in
  chunks: one system, zone or props group per `execute_luau` call, with a `task.wait()` per step. Never rebuild
  the live root in place, and keep every call short.
- Trial diff: `S.diff(live, kit, false)`. Compare it with the expected diff line by line. **Stop and report** on
  any change outside the expected diff, an unanchored part, a change outside `Workspace.Dalbit` (or the context
  root), a part-cap breach (the cap in `docs/ops/rules.md` "The part cap"), or a script error. Don't improvise a fix on the live
  place: leave the kit unparented or remove it, and report.
- Swap: move the old root to ServerStorage as `<Root>_<turn name>` (the backup), then rename the kit to the live
  name, so two copies never overlap in Workspace.
- Gates on the live root: the snapshot rows against `studio/snapshots/`, the locks and joints gates, anchoring,
  nothing stray in Workspace, and the console clean. Numbers only, never whole snapshot text. Joints on a whole
  district run offline only.
- A Play smoke check, if the brief asks for one, goes to a new `playtest` subagent on MOONLIGHT, short.
- Delete your own backups only after the gates pass, and only if the brief says so. Never delete anything else.
- Never change Palette, Finish or Lighting. Never save: the user saves.
- No captures or look-checks unless the brief says the user asked; the turn ends with the gates and the console.
- If Studio must restart, stop at a safe point and report `READY FOR STUDIO RESTART` with the live snapshot line;
  the director runs the restart (`docs/ops/place.md`).

**Records**
- Write the new sums file in the builder's worktree for the builder to commit; don't commit, merge or push
  yourself unless the brief says so.

**Report** (your final message): the expected diff against the trial diff (any difference named), the swap done
or not, each gate's numbers, the backups kept or deleted, the console, and a reminder that the user must save.
