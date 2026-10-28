# Prompt 03: full shell (phase 2)

Written by the director session for the phase 2 builder session ("b1").

````text
This session does phase 2 of docs/ROADMAP.md, the full shell of Dalbit, and nothing more. Kit lock is done: the vertical slice is rebuilt from data by ServerStorage.DalbitBuild.Build, reading only Plan (generated from plans/render_plan.py) and Kit. Your job is to extend that kit to the whole building's physical shell, on both floors, and to prove it is walkable as the plan says.

The user wants physical construction first. Gameplay is out of scope, and so is fit-out (phases 3–4). If you're unsure whether something is shell or fit-out, ask.

## 0. Preconditions
- `git status` is clean, and `git log -1` is the director's commit that adds this prompt, which follows 5ae63cc "Lock the build kit". If not, stop and tell me.
- Pick the Studio instance by placeId 104997607967276 (it lists as "DALBIT"). Confirm the place's README and every DalbitBuild module match the repo mirrors by checksum (recipe and module list in docs/TOOLING.md), and that Snapshot.take(Workspace.Dalbit.VerticalSlice) equals studio/snapshots/vertical-slice.txt.
- A director-run independent plan review (Fable) may arrive while you work. If it changes geometry, I'll send the change before you build that area.

## 1. Orient (read in full first)
docs/HANDOFF.md; docs/ROADMAP.md; the place README in full; docs/DECISIONS.md (everything, including "Brand", "Kit lock" and the made-while-building notes); docs/BRAND.md; docs/SESSION-LOG.md §13–15; docs/TOOLING.md; plans/render_plan.py; studio/build/*. Run `cd plans && python3 render_plan.py sky-junction-c3.svg`: 0 of 792 below 6; main 54/54; lower 33/33.

## 2. Scope: what "shell" means here
Build everything that is structure, envelope, level change or fixed partition on the whole 240 × 240 plate, on both floors:
- Structure: all eight ring mega-columns, the cruciform centre column, the mega-deck above and below (edge bands with the brass line on every façade), the main slab with its openings, the core (walls, lift lobby, lift doors, service lift, fire stair enclosure), the stair void, the monolithic U-stair (flights, +10 landing, 1-stud risers, walkable underside), and the light shaft.
- Envelope: façade glass and kinetic fins on all four sides of both floors (the lower floor's walls are solid, with no views); the portal glass lines at x 144 and x 200 with their 14-wide sliding openings; both portal ends (glass balustrade + invisible wall, the north end included; the constructor exists); the east-wing envelope; the soffit over the portal.
- Lower-floor partitions and level changes: the solid perimeter walls; the glass-bar enclosure with its door; the private-room walls with their sliding-screen openings; the bar-lounge wall at x 144 with the ECLIPSE flush door and the UMBRA hidden door (UMBRA_DOOR); the ECLIPSE vestibule (2-stage door); the ECLIPSE/UMBRA partition with its hidden door; the kitchen walls and door; the sunken dance pit (−2, two 1-stud risers) and the VIP ledge (+1, one riser at the rail gap), with their rails.
- Doors: openings at their plan widths and DOOR_H. Door leaves are static parts for now; hidden doors read as wall panels.
- Floors: finish surfaces for every zone (stone, paving, lawn, and the dark lower-floor and club finishes from the palette). Watch part count, as §4 explains.
- Not in this phase: tables, chairs, hoods, rafts beyond the slice's, the counter, bars, booths, the DJ, cabanas beyond the slice's, water channels, planters, any lighting beyond what the slice has, sound, and gameplay. Keep the slice's existing furniture, raft and lights as they are. They're built by the same builder from the plan, so the slice bay stays the visual reference.
- Remove the slice-only temporary items (SliceBounds, SliceSpawn) once the real envelope and spawn exist. The real spawn is in the core lift lobby, as the plan has it. Ask before removing.

## 3. Values and code rules (same as kit lock, binding)
- Layout and anything the plan checks see goes in render_plan.py, then export_luau.py, then Plan.luau, which is generated only. Finishes go in Kit (Palette and Finish are frozen: ask me before changing them; add new entries only for new materials, and ask). Build code holds no numeric literals except the ones kit lock allowed.
- Where the plan doesn't define something you need (stair tread depth, rail heights, wall thicknesses, the pit rail, door-leaf details), propose the value. It goes into render_plan.py if it's layout, or Kit.Detail if it's a finish. Every new plan constant needs a reason, and both checks must still pass.
- New constructors go in the Build submodules, are parametric, and are mirrored in studio/build/. Constructors that don't exist yet are generalised, not copied (deck band along y, soffit slats along x, cabana drapes N/S were flagged as not yet parametric).
- `Build.building(root)` builds the whole shell plus the slice's existing interior. `Build.slice(root)` must keep working.

## 4. Propose, then stop for my answers (AskUserQuestion, recommendation first)
1. Part budget. Estimate the part count by system (floors and tiles especially: the slice used 65 tiles for one bay) and propose how to keep it sane. For example: larger tiles off the main routes, one slab part with the joints as inset lines, or the tile field only where the camera is close. Recommend a target total.
2. The values the plan lacks (§3), as one list with recommendations.
3. Folder layout under Workspace.Dalbit, for example Structure / Envelope / Main / Lower / Portal / EastWing, and how the slice folder folds into it.
4. The build order and chunking, and how you will snapshot it (studio/snapshots/building.txt).
5. Anything in the plan that doesn't work in 3D: headroom under the stair, the light shaft meeting the landing, door heights against the lower ceiling, and so on.

## 5. Build
Chunked, as TOOLING describes (Kit.chunk/flush, build from a fresh clone of the modules). Build per system, take a snapshot after each system, and keep going only while everything is anchored and nothing outside Workspace.Dalbit changes.

## 6. Gates
- **Regression:** on an unparented build, Build.slice still reproduces studio/snapshots/vertical-slice.txt exactly.
- **Plan:** both checks pass, and the SVG diff is only what you intended.
- **Walkability in 3D:** extend export_luau.py so the plan's walkability TARGETS (level, name, points, width) and the arrival points are exported as data, generated and never edited by hand. In Play mode, use PathfindingService with the agent radius set from each target's width (12 → primary, 6 → aisle), from the arrival point on each floor (main: spawn in the lift lobby; lower: the stair foot) to every target. Report each failure with its position. Every target must be reachable, plus the cross-floor route spawn → hall → stair → lower floor.
- **Walk test with an avatar** (character_navigation, with captures) along the key routes: spawn → hall → down the stair → under the landing → glass bar door; stair foot → ECLIPSE flush door → vestibule → pit (both risers); stair foot → UMBRA hidden door; ECLIPSE → UMBRA hidden door; VIP riser; hall → portal opening → terrace → portal north end; portal → east wing. Push into both portal ends and the plate edges: no gap, no fall.
- **Built clearances:** measure in the built geometry the key widths that clearance_report lists, plus every door's clear width and the stair's clear width and headroom. Report them as built against the plan.

## 7. Verify and record
- Captures: hall from spawn, hall looking south, the stair from the hall, under the landing, the lower floor from the stair foot, the ECLIPSE vestibule, the pit, UMBRA, the portal north end, the east wing. Put them in docs/shell-captures/ and record each camera position in SESSION-LOG.
- README (the shell section, the new constants, what exists in the place, open items) and its mirror, with checksums; every module mirrored, with checksums; DECISIONS; SESSION-LOG (new section, who built what); TOOLING; HANDOFF; ROADMAP if the scope moved.
- Report to the director session ("director"): outcome and decisions; part count by system; the gate results (regression, plan, pathfinding table, walk test, clearances); captures; checksums; the tree; deviations and the literals left in Build.
- Ask the user before every change to the place, and before committing. Tell them to save the place before the commit.

Work with me in steps: orient → propose (stop for my answers) → build by system → gates → verify → record.
````
