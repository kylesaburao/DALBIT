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
  rebuilt"). Read `Workspace.README` (mirror `studio/Workspace.README.lua`) by section: the opening, sections 1 to 4, 17
  and the sections of the roots this turn rebuilds; never the whole file (CLAUDE.md).
- Confirm the brief says the director released this turn. Without that, stop.
- Pick MOONLIGHT by placeId from `list_roblox_studios`. Confirm it is in Edit mode, nobody else is writing, and
  Rojo has synced main (the modules in `ServerStorage.DalbitBuild`/`DalbitContext` match main's head for the
  files deployed).
- **Expected diff:** list every commit on main to `studio/build` and `studio/context` since this root's last live
  build (`git log <its last sums commit>..main -- studio/build studio/context`), other builders' included, and
  write down which models each should change. This is the only diff the swap may show.

- **Rojo:** stop only if a folder vanishes in the deploy's range (the folder check in `docs/ops/rojo.md` "Rojo
  quirks", printed as the rojo line of `tools/rs/bin/mturn expected`), until the builder confirms the director has
  handled the serve. File deletes and renames that leave their folder are safe.
- Never change `HttpService.HttpEnabled` or load code over HTTP.

**Writing** (the standing yes covers only this)
- Build in Edit mode from a fresh clone of the kit, into a sibling (`<Root>_Kit`) or an unparented folder, in
  chunks: one system, zone or props group per `execute_luau` call, with a `task.wait()` per step. Never rebuild
  the live root in place, and keep every call short. `Build5o.swap` (the context, the district) writes the new root's
  swap stamp (`SwapStamp`) itself, as its last step.
- **Seoul (`Workspace.DalbitSeoul`) uses the chunk route** (`docs/ops/build.md` "Seoul: swap only the chunks that
  differ"), a section per call; the district and the Sky Garden take the same route ("The district and the Sky
  Garden", no stamp) and the rest of the context stays a root-level swap. Seoul's expected list is
  `python3 studio/context/seoul_plan_diff.py <last-live-sha> <new> --chunks` plus every constructor, Kit or
  `SeoulProductionSound` commit. `SeoulGraft.plan`'s `paths` and the trial diff must both fit it. Then `SeoulGraft.apply`:
  `result.equal` must be true, or stop. Its gates run on the section, and old chunks (`SeoulGraft_<label>`) stay in
  ServerStorage until the gates pass (no save gate: the user, 2026-11-07, "Do not require me to save moonlight"). `plan.refused` or a section that is itself the unit goes to
  `SeoulBuild.swap`, and tag or Locked changes with no geometry go to `SeoulPatch`. `SeoulGraft.apply` (any section,
  the district and the Building included) and `SeoulBuild.swap` write the root's swap stamp (`SwapStamp`) themselves.
- **The Building may take the chunk route** (`docs/ops/build.md` "The Building"): a kit unparented and named `Building`,
  `cap = SeoulGraft.BUILDING_CAP`, no stamp; units holding a union always list, and `plan.refused` goes to the whole swap.
- Trial diff: capture `S.diffPages(live, kit, false)` once (pass the frame for the Building). Compare every numbered page with the expected diff line by line before moving anything. **Stop and report** on
  any change outside the expected diff, an unanchored part, a change outside `Workspace.Dalbit` (or the context
  root), a part-cap breach (the cap in `docs/ops/rules.md` "The part cap"), or a script error. Don't improvise a fix on the live
  place: leave the kit unparented where it is, and report.
- **Keep, resolve, resume** (the user, 2026-11-11: "Don't abort and revert if issue, keep and resolve then resume"): an issue during a MOONLIGHT turn pauses it; it never undoes what is already applied. Keep every applied section and its backups, leave a built but unapplied kit where it is, report the issue with the place's state, and wait. The builder (through the director when it needs a decision) resolves it, and the turn resumes from where it paused. No `SeoulGraft.revert`, no backup swapped back, unless the user asks for it.
- Swap, for a root-level swap: move the old root to ServerStorage as `<Root>_<turn name>` (the backup), then use the whole-swap recipe in `docs/ops/build.md` to publish and verify a fresh swap stamp on the replacement.
- Sky mask, last: after every other swap of the turn, from a fresh Build5o tree, run the instant stale check, then
  spawn the `skymask` kind, poll its status, and swap (`docs/ops/build.md` "Rebuild the sky mask last"); cancel it
  only to stop. On the mask's first turn only, before its first build, `SwapStamp.write` each root of
  `SkyMask.unstamped()` (one attribute each), and ONLY once turn B's stamp chain is live in MOONLIGHT (SwapStamp in the
  swap code and b5's SeoulFingerprint skip of `SwapStamp.Attr`), never before. Report its stats line and rows, and record them in `studio/snapshots/skymask.sums`. Stop on a warning, on `capped cells` above 0 or on `maxSliceMs` above
  twice the budget peak its stats line names.
- Gates, by route. A root-level swap of the Building or the context: the snapshot rows against `studio/snapshots/`
  (`building.sums`, `context.sums`), the locks and joints gates, anchoring, nothing stray in Workspace, and the console
  clean. A chunk-route section (Seoul, the district, the Sky Garden): the locks gate on the section,
  `Build5o.counts(section)` against the kit's counts, nothing stray and the console (`docs/ops/build.md` step 6); no
  snapshot rows, and joints run offline. Numbers only, never whole snapshot text.
- A Play smoke check, if the brief asks for one, goes to a new `playtest` subagent on MOONLIGHT, short.
- Delete your own backups only after the gates pass, and only if the brief says so. No turn waits on a save. Never
  delete anything else.
- Never change Palette, Finish or Lighting. Never save: the user saves.
- No captures or look-checks unless the brief says the user asked; the turn ends with the gates and the console.
- If Studio must restart, stop at a safe point and report `READY FOR STUDIO RESTART` with the live snapshot line;
  the director runs the restart (`docs/ops/place.md`).

**Records**
- Write the new sums file in the builder's worktree for the builder to commit; don't commit, merge or push
  yourself unless the brief says so.

**Report** (your final message): the expected diff against the trial diff (any difference named), the swap done
or not, each gate's numbers, the backups kept or deleted, and the console. Never ask the user to save.
