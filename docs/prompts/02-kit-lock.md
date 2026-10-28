# Prompt 02: kit lock (phase 1)

Written by the director session for the phase 1 builder session. Run it as a
fresh Claude Code session started in `/Users/kyle/Desktop/k-bbq-roblox`.

````text
This session does phase 1 of docs/ROADMAP.md, kit lock, and nothing more. The vertical slice is built and committed. Your job is to turn its pieces into a data-driven kit: one builder that places everything from the plan data, plus a snapshot tool that proves it.

## 0. Preconditions
- `git status` is clean, and `git log` shows the vertical-slice commit (7c3eea3) followed by the Dalbit rename commit. If not, stop and tell me.
- The place is one push behind the repo. studio/Workspace.README.lua (brand, UMBRA door, ECLIPSE light rule) and studio/build/Plan.luau (new UMBRA_DOOR constant) changed after the slice. Ask me, then push both into Workspace.README and ServerStorage.KBBQBuild.Plan and confirm the checksums match. Read docs/BRAND.md and DECISIONS "Brand".
- The project is now named **Dalbit** (달빛); see DECISIONS "Name". Pick the Studio instance by placeId 104997607967276, not by its name.
- This phase also renames the internal identifiers. `Workspace.KBBQ` becomes `Workspace.Dalbit`, and `ServerStorage.KBBQBuild` becomes `ServerStorage.DalbitBuild`. Change them in the Kit/Build code, the place, Workspace.README and current-state docs (CLAUDE.md, HANDOFF, TOOLING, ROADMAP). Do not change them in dated logs. The repo folder `k-bbq-roblox` and the placeId stay. Do the rename after Gate A, because the snapshot does not depend on names. Ask me before renaming in the place.

## 1. Orient (read in full before changing anything)
1. docs/HANDOFF.md, docs/ROADMAP.md (phase 1 and the review loop).
2. The place's Workspace.README in full via the Roblox_Studio MCP (call list_roblox_studios first). Confirm it matches studio/Workspace.README.lua with the checksum recipe in docs/TOOLING.md.
3. docs/DECISIONS.md "Vertical slice" (S1–S7 and the notes after them), docs/SESSION-LOG.md §13. It lists every slice-only value, which builder used it, the template candidates and the review notes.
4. docs/TOOLING.md "Build kit", plans/render_plan.py, plans/export_luau.py, studio/build/Plan.luau and Kit.luau.
5. Run `cd plans && python3 render_plan.py sky-junction-c3.svg`. Both checks must pass: 0 of 792 below 6; main 54/54, lower 31/31.

Important: the slice was built with ad hoc execute_luau code that is NOT in the repo. The only complete record of the slice is the place itself. Treat Workspace.KBBQ.VerticalSlice as the reference and don't delete it until Gate A passes.

## 2. Snapshot tool (build this first)
Write a ModuleScript `ServerStorage.KBBQBuild.Snapshot`, mirrored byte-identically as studio/build/Snapshot.luau. `Snapshot.take(root)` returns text with one line per BasePart and per Light under root:
- part: ClassName, Material, BrickColor/Color3 (RGB ints), Transparency, Anchored, CanCollide, Position, Size, Orientation. Numbers are rounded to 0.001; -0 is written as 0.
- light: ClassName, Color, Brightness, Range, Angle, Face, Shadows, and the parent part's Position.
- lines are sorted by the full line text. Names are left out, because repeated names like `GrateBar` and `Mullion` make name paths unstable.
- the last line is `count <n> checksum <sum*31 recipe over the text above>`.
Add the recipe and its usage to docs/TOOLING.md so the director can run it independently. Save the reference snapshot of the current slice to studio/snapshots/vertical-slice.txt.

## 3. Propose, then stop for my answers (AskUserQuestion, recommendation first)
Settle the following, each with a recommended value and the reasoning behind it:
1. **Table top and seat heights for a seated R15.** Use the measurements in SESSION-LOG §13 (seated feet 0.9 above the floor, hip 23.35, head 25.31, top 23.8, seat +2.0). Give candidate TABLE_TOP_Z and seat-height values, and say what each does to the hood height and the lower-floor 8×5 tables.
2. **Grill rim finish.** It is currently Metal "Oyster", which reads cream. Options: brass from the palette, or dark steel.
3. **Wood colour.** The review note says Oak reads orange and heavily grained, not pale oak. Propose a Color3, or say it should stay as it is.
4. **Hood size.** At Ø5.6 it reads large next to a seated avatar. Keep it or reduce it.
5. **Façade/portal mullion depth (0.5 vs 0.6) and light-carrier thickness (0.05 vs 0.1).** Pick one value for each.
6. **North-end balustrade of the portal.** Build it now as part of the kit, or wait for phase 2.
7. **Planter.** Propose a design that follows the rule that curves are only for the column and the hoods, or defer it.
Also propose the module layout from §4 and where each value will live (§5).

## 4. Build the kit: parametric constructors, not cloned Models
- Write `ServerStorage.KBBQBuild.Build`, mirrored as studio/build/Build.luau. It may be split into submodules under it if that reads better; mirror each one. Each constructor takes plan rects/points plus options, returns a Model, and uses Kit.box/boxAt/cylinder/light and Kit.chunk/flush. Sizes are parameters, so one constructor covers the 12×6 and the 8×5 table, any raft rectangle, and a glass line with any list of openings.
- Constructors to cover, from the template candidates in SESSION-LOG §13: grill table + HoodAssembly (+ the SeatResponse script), terrace grill + VentAssembly, chair, façade bay, glass line with sliding openings and parked panels, oak raft with light carriers, mega-column, deck edge band, tile/paving field, cabana, portal-end balustrade + invisible wall, stone floor, slice bounds and spawn.
- Write `Build.slice(root)`, which builds the whole vertical slice from `Plan` + `Kit` alone.

## 5. Where values live (one place each, never duplicated)
- Anything the plan checks could see, or that defines layout (positions, footprints, table and seat heights, fin angle and direction, door sizes) goes in a render_plan.py constant, gets exported to Plan.luau, and is read by Build. Plan.luau is generated only, never edited by hand.
- Finish details (mullion depth, carrier thickness, slat sizes, light brightness and range, pleats, tile tone and seeds) go in Kit.Detail or Kit.Palette, one entry each.
- Build.luau contains no numeric literal except 0, 1, 2, a half, and explicit unit conversions. Every other value comes from Plan or Kit. List any exceptions in your report with the reason.

## 6. Gate A: reproduction (no design changes yet)
Build `Build.slice` into a sibling folder `Workspace.KBBQ.VerticalSlice_Kit` at the same coordinates. Its snapshot must equal studio/snapshots/vertical-slice.txt line for line. Where it doesn't, fix the builder, not the reference. Report the matching count and checksum.
Only once Gate A passes, and after asking me, delete the old `VerticalSlice` and rename `VerticalSlice_Kit` to `VerticalSlice`.

## 7. Apply the approved changes, then Gate B
1. Plan-level changes go first, in render_plan.py: the heights I approve, and the fins drawn as built (turned 25° west; DECISIONS "Vertical slice", "Fins turned toward the sun", accepted by the user). Re-run render_plan.py. Both checks must pass, and the only SVG difference should be the ones you intended. Re-render the PNG with the command in docs/TOOLING.md. Re-export Plan.luau.
2. Then apply the Kit changes I approved.
3. Rebuild. Take a new snapshot and diff it against the Gate A reference. Every changed line must trace to a changed constant. List them grouped by constant. Anything else is a bug.
4. Update studio/snapshots/vertical-slice.txt to the new snapshot.
5. Freeze: mark Kit.Palette and the Lighting values as frozen in README §7/§9. From now on, changing them requires asking me.

## 8. Verify
- Seat an R15 at a main table and at the terrace grill, and capture both. The table top should sit at about the seated avatar's lap or lower chest, not at the chin.
- Repeat captures 01, 02, 06 and 07 (docs/slice-captures/) from the same camera positions into docs/kit-lock-captures/.
- Check that every slice part is still anchored and that nothing outside the Workspace.KBBQ folder changed.

## 9. Record, then ask before committing
- Workspace.README: the kit section (modules, constructors, where values live, how to rebuild), the frozen palette and lighting, the new heights, and the open items you closed (§19). Re-export it to studio/Workspace.README.lua and confirm the checksums match.
- Mirror every module (Plan, Kit, Build*, Snapshot) and give a checksum for each, both place and repo.
- docs/DECISIONS.md (new decisions), docs/SESSION-LOG.md (new section, with who built what if you use subagents), docs/TOOLING.md, docs/HANDOFF.md ("Current state", "Next steps").
- Report to the director session ("director") with the 8-point structure the slice used, plus: the Gate A count and checksum; the Gate B diff grouped by constant; module checksums; and the remaining literals in Build with their reasons.
- Ask me before committing. Ask me before any change to the place, including the delete and rename in §6.

Work with me in steps: orient → snapshot → propose (stop for my answers) → build → Gate A → changes → Gate B → verify → record.
````
