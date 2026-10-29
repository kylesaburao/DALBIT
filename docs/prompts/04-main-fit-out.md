# Prompt 04: main-floor fit-out (phase 3)

Written by the director session for the phase 3 builder session ("BA1").

````text
This session does phase 3 of docs/ROADMAP.md, the main-floor fit-out of Dalbit, and nothing more. The full shell is built (phase 2): Workspace.Dalbit.Building, made by ServerStorage.DalbitBuild.Build.building from Plan (generated from plans/render_plan.py) and Kit. Your job is to furnish the main floor, the portal and the east wing from the fit-out decisions, through the same kit, and to prove it is still walkable as the plan says.

The user wants physical construction first. Gameplay (ordering, cooking, seat logic beyond the existing SeatResponse) is out of scope, and so is the lower floor (phase 4, a separate builder) and lighting (phase 5). If you're unsure whether something belongs to this phase, ask.

## 0. Preconditions
- `git status` is clean, and `git log -1` is the director's commit that adds this prompt, which follows 3d481c7 "Update the director handoff after the phase 2 review". If not, stop and tell me.
- Pick the Studio instance by placeId 104997607967276 (it lists as "DALBIT"). Confirm the place's README and every DalbitBuild module match the repo mirrors by checksum (recipe and module list in docs/TOOLING.md), and that Snapshot.take(Workspace.Dalbit.Building) equals studio/snapshots/building.txt (2715 lines / 770339054).
- Only you edit render_plan.py, the README and the Build modules during this phase. Phase 4 starts after you.

## Working with subagents (the user's rule)
Use subagents wherever you can, to keep your own context lean. Delegate self-contained work and keep only the conclusions: surveys of long files and docs, plan-crop inspection, gate runs (pathfinding, clearances, snapshots, checksums), measurements, avatar walk tests and captures. Brief each subagent with files and the exact question, not your conclusion, and treat its result as a claim to check. You keep the decisions, the questions to the director, every confirmation with the user, and the commits. Only one agent writes to the place, render_plan.py, the README or the Build modules at a time; run read-only subagents in parallel freely. Give trivial mechanical tasks to Sonnet subagents (`model: "sonnet"`): checksums and mirror comparisons, re-running render_plan.py/export_luau.py and `cmp`, snapshot takes and diffs, copying modules to their mirrors, literal greps, captures at given camera positions. Work that needs judgment (design, crop inspection, reviewing captures, deciding fixes) stays on the default model.

## 1. Orient (read in full first)
docs/HANDOFF.md; docs/ROADMAP.md; the place README in full; docs/DECISIONS.md (everything, especially "Fit-out design" F1–F12 and "Full shell" P1–P12, G1, L1 and the made-while-building notes); docs/BRAND.md; docs/SESSION-LOG.md §15–16; docs/TOOLING.md; docs/reviews/2026-10-27-fable-plan-rereview.md (m9, m10, m11); plans/render_plan.py; studio/build/*; studio/gates/*. Look at docs/shell-captures/ and reference-images/. Run `cd plans && python3 render_plan.py sky-junction-c3.svg`: 0 of 774 column pairs below 6; main 90/90; lower 42/42.

## 2. Scope
Fit out everything on the main floor (+20), the portal and the east wing, per ROADMAP row 3 and DECISIONS F1–F12:
- Hall: the host desk (F5), the DJ monolith (F3), the still black water channels with stone cubes (F2), three or four standing tables (F12, a plan change: register them and keep every 12-wide route).
- Lounge: the sofa groups and the sculptural tree on its plinth (F6).
- Dining: the rafts beyond the slice's south raft, every grill table and its chairs, hoods/vents, the north banquettes (F7).
- Open kitchen (F4): the open pass to north dining, the lit glass butcher display facing the hall, the 4-high stainless counter wall, and the kitchen equipment.
- Portal: terrace grills (F1), the lawn, the cabanas beyond the slice's, the garden lounge, the concrete planters with trees (F8), the portal-end loungers and benches (F10).
- East wing (F9, a plan change): tables along the axis under one continuous raft that wraps columns C1–C3 with a square cut-out, a 2-stud reveal and a brass edge.
- Props (F11, the user's choice: "rich props"): detailed kitchen equipment, bottles, plates and utensils. This needs a part budget per zone (§4.1).
- Light fixtures only: build fixtures (pendants, cove housings, raft light carriers) as parts. Phase 5 places and tunes every light, so add no new Light instances. The user has been told this.
- The re-review leftovers deferred to fit-out: m9 (cabana east face to the planters, 4.0), m10 (the butcher display reached through exactly 6.0 between A2 and the kitchen wall), m11 (the plan registers the channels as solid but draws them 1 deep, `Z_MAIN - 1`, so avatars can step through; F2 puts the water surface 0.3 below the floor. Decide with F2 whether they are barriers, and make the plan and the build agree).
- Not in this phase: the lower floor, any Light instance, sound, gameplay, Kit.Palette / Kit.Finish / Lighting changes without the user's approval.

## 3. Values and code rules (binding)
- Layout and anything the plan checks see goes in render_plan.py first. Both checks must pass (column clearance ≥ 6, exact walkability), then re-render, then export_luau.py, then build. Plan.luau is generated only; never hand-edit it.
- Clearance: primary routes ≥ 12, aisles ≥ 6, furniture to any column ≥ 6, every seat (per seated side), room, door and zone reachable. Add walkability targets for every new seat group, the standing tables and the host desk.
- Finishes go in Kit. Kit.Palette, Kit.Finish and Lighting are frozen; any new entry or change needs the user's approval (ask through me). Prop dimensions that are finish detail go in Kit.Detail, each with a reason.
- Build code holds no numeric literals beyond the ones kit lock and phase 2 allowed (see DECISIONS "Made while building (phase 2)"). New constructors are parametric, live in the Build submodules, and are mirrored in studio/build/. Generalise existing constructors (tables, raft, cabana, vent) rather than copying them.
- F1 changes VENT_Z (plan 4.3 → an underside at +3.0 above the floor, 0.4 above the table top). The terrace grill is part of the slice, so Build.slice's output changes. Do it like kit lock's gate B: show that the diff between the old and new vertical-slice snapshots contains only lines traceable to VENT_Z, and re-baseline studio/snapshots/vertical-slice.txt only after I've reviewed that diff. Check the slice's SeatResponse vent rise still works and stays below a seated chin (+3.9).
- Build in chunks (Kit.chunk/flush) from a fresh clone of the modules. Build.building(root) builds shell plus fit-out; Build.slice(root) keeps working.

## 4. Propose, then stop for answers
Send your proposals and design questions to the director session (its address is in my handoff message) as one numbered list. Give each one options, a recommendation and your reasoning. I ask the user and relay the answers verbatim, saying where the user went against the recommendation. You may confirm place changes and commits with the user yourself.
1. Part budget (F11). The shell is 2,705 parts. Propose a budget per zone (hall, lounge, dining, kitchen, portal, east wing, props) and a phase 3 total. Say how you keep rich props affordable: shared prop templates, props only where the camera is close, unions, and so on. Recommend a target.
2. The plan changes: F12 standing tables, F9 east-wing raft outline, F1 VENT_Z, m9/m10/m11. Show each in a crop of the re-rendered plan with its check results.
3. The values the plan and Kit lack (furniture sizes, counter and banquette heights, cushion and back-rail sections, planter and tree geometry, fixture sizes), as one list with recommendations.
4. The folder layout (fit-out inside the existing system folders, or a Fitout folder per zone), the build order and chunking, and how you will snapshot it (studio/snapshots/building.txt gets a new baseline; the shell's lines must not change except where the plan intends it).
5. Anything that doesn't work in 3D: seated headroom under the rafts, vents against faces, chairs against the channels, props colliding with routes.

## 5. Build
By zone, a snapshot after each, keeping going only while everything is anchored and nothing outside Workspace.Dalbit changes. Props that players would trip over have CanCollide off unless they are furniture.

## 6. Gates
- Regression: an unparented Build.slice reproduces vertical-slice.txt (after the reviewed VENT_Z re-baseline only). Shell lines in the new building.txt equal the old ones except intended changes; list every changed shell line.
- Plan: both checks pass; the SVG diff is only what you intended.
- Pathfinding (studio/gates/pathfinding.luau, extended to the new targets): every main-floor target reachable at its radius from the lobby spawn, plus the spawn → hall → stair → lower floor route at radius ≤ 5 (G1).
- Walk test with an avatar (character_navigation, with captures): spawn → host desk → hall between the channels and the standing tables → lounge → north dining banquette → kitchen pass and butcher display → portal opening → terrace grill seat → garden lounge → portal north end → east wing under the raft past C1–C3. Sit at a terrace seat and confirm the vent rise.
- Built clearances (studio/gates/clearances.luau, extended): measure in the built geometry the hall routes either side of the standing tables, every new aisle, furniture to column, and m10's approach. Report as built against the plan.

## 7. Verify and record
- Captures per zone (hall from spawn, hall looking south, lounge, north dining, kitchen and butcher display, south dining raft, terrace, garden lounge, portal north end, east wing). Put them in docs/fitout-main-captures/ and record each camera position in SESSION-LOG.
- README (fit-out section, new constants, what exists in the place, §19 open items) and its mirror, with checksums; every module mirrored, with checksums; DECISIONS (phase 3 section, rec marked); SESSION-LOG (new section, who did what); TOOLING; HANDOFF; ROADMAP if the scope moved.
- Report to the director: outcome and decisions; part count by zone against the budget; gate results with numbers (regression, plan, pathfinding table, walk test, clearances); captures with camera positions; checksums; the instance tree; deviations and any literals left in Build.
- Ask the user before every change to the place and before committing. Tell them to save the place in Studio before the commit.

Work in steps: orient → propose (stop for answers) → build by zone → gates → verify → record.
````
