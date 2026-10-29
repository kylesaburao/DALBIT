# Prompt 05: lower-floor fit-out (phase 4)

Written by the director session for the phase 4 builder session ("BA2").

````text
This session does phase 4 of docs/ROADMAP.md, the lower-floor fit-out of Dalbit, and nothing more. The shell (phase 2) and the main-floor fit-out (phase 3) are built: Workspace.Dalbit.Building, made by ServerStorage.DalbitBuild.Build.building from Plan (generated from plans/render_plan.py) and Kit, with the fit-out in zone folders (Build.ZONES, Build.zone, Build.PROPS). Your job is to furnish the lower floor (±0) through the same kit, from the fit-out decisions, and to prove it is still walkable as the plan says.

The user wants physical construction first. Gameplay (ordering, music, door interaction, the rave motion's music sync) is out of scope, and so is lighting (phase 5). If you're unsure whether something belongs to this phase, ask.

## 0. Preconditions
- `git status` is clean, and `git log -1` is the director's commit that adds this prompt, which follows 6b6954f "Fit out the main floor (phase 3)". If not, stop and tell me.
- Pick the Studio instance by placeId 104997607967276 (it lists as "DALBIT"). Confirm the place's README and every DalbitBuild module match the repo mirrors by checksum (recipe and module list in docs/TOOLING.md), and that Snapshot.take(Workspace.Dalbit.Building) equals studio/snapshots/building.txt (5552 / 164796100). ServerStorage holds only DalbitBuild.
- Only you edit render_plan.py, the README and the Build modules during this phase.
- Correction to the README before anything else: §18 and §19 still mention ServerStorage.Building_PreFitout. It was deleted with the user's approval after phase 3. Remove both mentions in your first README edit.

## Working with subagents (the user's rules)
Use subagents wherever you can, to keep your own context lean. Delegate self-contained work and keep only the conclusions: surveys of long files and docs, plan-crop inspection, gate runs (pathfinding, clearances, snapshots, checksums), measurements, avatar walk tests and captures. Brief each subagent with files and the exact question, not your conclusion, and treat its result as a claim to check. You keep the decisions, the questions to the director, every confirmation with the user, and the commits. Only one agent writes to the place, render_plan.py, the README or the Build modules at a time; run read-only subagents in parallel freely. Give trivial mechanical tasks to Sonnet subagents (`model: "sonnet"`): checksums and mirror comparisons, re-running render_plan.py/export_luau.py and `cmp`, snapshot takes and diffs, copying modules to their mirrors, literal greps, captures at given camera positions. Work that needs judgment (design, crop inspection, reviewing captures, deciding fixes) stays on the default model.

## Keep it fun (the user's rule, binding: README §17 item 6)
"This is a game, keep it fun. Preventing standing on tables is restrictive." Players may climb and stand on furniture, counters, bars and tables. Build no anti-climb or anti-jump measures. Barriers go only where the plan needs them: the envelope, edges and rails the plan draws, and access to rooms and back-of-house. If you think another restriction is needed, ask me before building it.

## 1. Orient (read in full first)
docs/HANDOFF.md; docs/ROADMAP.md; the place README in full; docs/DECISIONS.md (everything, especially "Fit-out design" F13–F21, "Full shell" P1–P12 and S2, and the whole phase 3 section with its made-while-building notes); docs/BRAND.md (HWA, UMBRA, ECLIPSE); docs/SESSION-LOG.md §16–17; docs/TOOLING.md; docs/reviews/2026-10-27-fable-plan-rereview.md (m4); plans/render_plan.py; studio/build/* (Build/Fitout.luau and Build/Props.luau hold phase 3's generic constructors: reuse them); studio/gates/*. Look at docs/shell-captures/, docs/fitout-main-captures/ and reference-images/. Run `cd plans && python3 render_plan.py sky-junction-c3.svg`: 0 of 873 column pairs below 6; main 102/102; lower 42/42.

## 2. Scope
Fit out the lower floor, per ROADMAP row 4 and DECISIONS F13–F21:
- HWA lower: the glass bar with its glowing walnut back-bar and rich bottles (F13); the communal counter with one long trench grill under a brass-edged grate and downdraft extraction only, nothing overhead (F19, a plan change: the drawing); the bar lounge; the private rooms' tables and chairs with translucent cream fabric screens in thin walnut frames (F20); HWA finishes, i.e. dark slate tile floor, board-formed concrete walls, dark sprayed-concrete ceiling with cove housings (F21; check against what the shell already built, P1/P4).
- ECLIPSE: all black, the pit floor black polished stone (F15); the parallel overhead LED strips running north–south (F14) as fixtures; the DJ platform; the VIP ledge and service bar with a thin cool-white edge strip (F16); the VIP booths. m4: the second VIP booth (x 192–208) overhangs the ledge (x 166–206) by 2, so move the booth or widen the ledge (a plan change).
- UMBRA: dark walnut panelling, oxblood Fabric booths and armchairs, dark stone bar with brass edge, dim backlit back-bar (F18); the two bookcase hidden doors (F17), at the bar-lounge wall and at the ECLIPSE partition.
- North private room 4 (README §19): its table has 3.2 to the room's west wall. Propose whether to fix it.
- Props (F11, "rich props", as in phase 3): bottles, glassware, table settings, bar tools. Reuse Props.luau.
- Light fixtures only: fixtures, strips and cove housings as parts, with the `lights` flag off on tables and rafts. Add no new Light instances; phase 5 lights the whole building. Glow/Neon strips are fixtures, but their brightness is judged in phase 5.
- Not in this phase: the main floor (closed, except for any shell line a lower-floor change must touch, listed and traced); Light instances; sound; gameplay; the rave motion's music sync; Kit.Palette / Kit.Finish / Lighting changes without the user's approval.

## 3. Values and code rules (binding)
- Layout and anything the plan checks see goes in render_plan.py first. Both checks must pass (column clearance ≥ 6, exact walkability), then re-render, then export_luau.py, then build. Plan.luau is generated only; never hand-edit it.
- Clearance: primary routes ≥ 12, aisles ≥ 6, furniture to any column ≥ 6, every seat (per seated side), room, door and zone reachable, including the pit (both risers) and the VIP ledge riser. Add walkability targets for every new seat group.
- Finishes go in Kit. Kit.Palette, Kit.Finish and Lighting are frozen; any new entry needs the user's approval (ask through me). Prop and finish dimensions go in Kit.Detail, each with a reason; derive values from existing ones rather than copying them.
- Build code holds no numeric literals beyond the allowed kinds: 0, ±1, halving and doubling, right-angle yaws, seat counts, and phase 3's TURN and UDim2.fromScale(1, 1). New constructors are parametric, live in the Build submodules (extend Fitout/Props before adding modules), and are mirrored in studio/build/.
- New lower-floor zones go in Build.ZONES and Build.PROPS, inside the Lower system folder, like phase 3's zones.
- Build.slice keeps reproducing studio/snapshots/vertical-slice.txt (489 / 546628619). The phase 3 zones' snapshots must not change. List and trace any changed shell line, as phase 3 did.
- Lessons from phase 3: test every constructor unparented against expected per-zone checksums before touching the place; Roblox doesn't draw a transparent part behind Glass, so no transparent bottles behind glass; R15's step-up reaches about 3 studs (that's allowed); character_navigation seats the avatar in any Seat it brushes.

## 4. Propose, then stop for answers
Send your proposals and design questions to the director session (its address is in my handoff message) as one numbered list. Give each one options, a recommendation and your reasoning. I ask the user and relay the answers verbatim, saying where the user went against the recommendation. You may confirm place changes and commits with the user yourself. Include at least:
1. Part budget per zone (HWA bar, communal grill, bar lounge, private rooms, ECLIPSE, UMBRA, props) and a phase 4 total. The building is 5,552 lines now.
2. The plan changes (F19 drawing, m4, room 4, any others), each with a crop and the check results.
3. ECLIPSE strips (F14): build the strips only as fixtures now and leave motion to phase 5/6, or also build a motion script now (white only, strobes/chases/pulses, not yet music-driven). Recommend one.
4. UMBRA bookcase doors (F17): static open/closed parts now, or a working swing (ProximityPrompt or touch) now. Say how either keeps the walkability targets behind them reachable.
5. The values the plan and Kit lack (bar heights and depths, back-bar shelving, trench and grate sections, booth and armchair sections, screen frames, strip spacing and section, VIP rail strip), as one list with recommendations.
6. Palette or Finish entries you can't avoid (for example oxblood leather, walnut panel, slate), with values.
7. Anything that doesn't work in 3D: the low ceiling against the screens and strips, booths against the VIP rails, the pit risers against furniture, the bookcase doors' swing against routes.

## 5. Build
Into a sibling Workspace.Dalbit.Building_Kit from a fresh clone, systems → zones → props, with a snapshot after each against the unparented expectations. Stop on any mismatch, any unanchored part, or any change outside Workspace.Dalbit. Before the gates, move the old Building to ServerStorage as a backup, so only one building is live; rename Building_Kit to Building. Deleting the backup needs my review and a separate yes from the user.

## 6. Gates
- Regression: Build.slice equals vertical-slice.txt; the phase 3 zone checksums are unchanged; the shell lines of the new building.txt equal the old ones except for intended, traced changes.
- Plan: both checks pass; the SVG diff is only what you intended.
- Pathfinding (studio/gates/pathfinding.luau): every lower-floor target reachable at its radius from the lower arrival point, plus the cross-floor route at radius ≤ 5 (G1). Report any navmesh-limit failure with a physical width measurement and an avatar walk, as phase 3 did, for the user to decide.
- Walk test with an avatar (character_navigation, with captures): stair foot → glass bar door → bar stools → communal grill both sides → bar lounge → each private room; stair foot → ECLIPSE flush door → vestibule → pit (both risers) → DJ front → VIP riser → each VIP booth → service bar; ECLIPSE → UMBRA bookcase door → UMBRA booths and bar → UMBRA bookcase door to the bar lounge.
- Built clearances (studio/gates/clearances.luau, extended): every new aisle, furniture to column, the pit and VIP edges against furniture, and each door's clear width, against the plan.

## 7. Verify and record
- Captures, sent to the director as each is taken (absolute path, zone, camera position; the user is watching): the lower floor from the stair foot, the glass bar and back-bar, the communal trench grill, the bar lounge, a private room with its screen, the ECLIPSE vestibule, the pit and strips, the DJ, the VIP ledge and booths, the service bar, UMBRA from the bookcase door, UMBRA's bar and booths. Save them in docs/fitout-lower-captures/ and record each camera position in SESSION-LOG. The lower floor is unlit until phase 5, so expect dark captures; say what can't be judged yet.
- README (fit-out section, new constants, what exists in the place, §19 open items) and its mirror, with checksums; every module mirrored, with checksums; DECISIONS (phase 4 section, rec marked, against-rec flagged); SESSION-LOG (new section, who did what); TOOLING; HANDOFF; ROADMAP.
- Report to the director: outcome and decisions; part count by zone against the budget; the gate results with numbers (regression, plan, pathfinding table, walk test, clearances); captures with camera positions; checksums; the instance tree; deviations and any literals left in Build.
- Ask the user before every change to the place and before committing. Tell them to save the place in Studio before the commit.

Work in steps: orient → propose (stop for answers) → build by zone → gates → verify → record.
````
