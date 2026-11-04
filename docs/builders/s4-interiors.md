# s4-interiors: Seoul 2100 (한마당 CONVERGENCE): the towers' interiors and feet

The durable state of the tower interiors area (docs/builders/README.md). Split off from s4 (the towers) by the user on
2026-11-03 ("Tower interiors") and started as b4 by the main director for brief 42 (`docs/prompts/42-seoul-2100.md`,
answers to 116; the towers' iteration 2 is answers 69 to 113, reference `docs/detail-notes/seoul/towers-v2-reference.png`).
b3 keeps the towers' shells and owns `docs/builders/s4.md`; this file holds only the interior strand.

## The area
The inside and feet of 바늘 NEEDLE, 바람 GUST and 하늘문 SKY GATE in iteration 2:
- the v2 joint lobbies and the foot rings' interiors (answers 87-91, 96-100, 113's lobby side);
- the sky floors: NEEDLE's crown room, GUST at 850 m, SKY GATE's pod at 700 m (answers 52, 67, 79, 82, 84);
- the terrace step (answers 96-98, 104-107): stair and glass door, rail with planter strip through the joint helper,
  layout 1/4/12/6/1, planting, trees, 4-6 benches as Seats, bollards, the terrace lift hall with the Lifts row Terrace
  (3층 테라스 TERRACE), the steel collar plates where s3's rig passes the drum-side facade (answer 90);
- the lobby floor over s5's Below heads (answer 100): open the floor over each Below.Heads entry with owner "s4" and
  land the stair tops and LOBBY stops flush on the lobby floor.

## Files (studio/context)
- Mine: seoul_towers_lobby*.py (the design lobby plan, build and checks, and iteration 1's lobby), seoul_towers_sky*.py,
  seoul_towers_lift.py (core_centre, DESIGN_CORE_OFFSET, lift_layout), seoul_towers_collar.py (new), their tests.
- b3's (agreed 2026-11-03): seoul_towers.py (merge_module, section, footprints, checks), loft, joint, drum_line, lines,
  crown* (the pod's far-face door cut is written on my pod branch and b3 reviews it at fold), frame*. A hook I need in
  seoul_towers.py goes as a flagged one-line add. b3 cuts the raft slot (answer 100) out of the raft geometry from
  SeoulPlan.Below.RaftSlots.

## Contracts
- Others read from me:
  - design_plan(ctx, tower)["lobby"] (hall plus neck, one CCW polygon): b1 cuts the concourse slab by it (answer 113
    item 4). Keep the key stable; tell b1 and b2 before any change.
  - design_plan(ctx, tower)["z"]["floor_top"] = ctx.z(dims.SLAB_TOP), the same for all three towers: the single source
    of the lobby floor's top. b2's Below LOBBY landings and stair tops read it.
  - The Arrivals table (per tower: plan rect, z, stairW, liftW, depth) for s5's corridors.
- I read from b3: footprints(ctx), reach(ctx), joint(ctx, name) (opening fixed on the drum's gallery axis, 147.03 wide,
  exit to exit; face, crescent, seam, ring, terrace, arch_spring follow the slid tower), the loft (design_centre, PADS,
  PAD_SLIDE), crown_gate.core_offset.
- The below-street heads (answer 100; agreed by b4 and b2, approved by the main director 2026-11-03, builder-level):
  s4 publishes, per tower, the lobby stair's cut, the service lift shaft (with its door side) and the landing from a
  pure function, seoul_towers_lobby_design_plan.below_heads(ctx, tower), reading only the archive and
  footprints()/joint(), inside the lobby's arrival zone and clear of s2's portal jambs and the CLEAR_PRIMARY routes;
  the records also go in a Towers table. Below fits its switchback and lift under them and fails if it can't; its
  well and shaft walls stop at floor_bottom. s4 builds the floor holes, the stair guards (every open side but the
  arrival), the shaft enclosure and landing door above the LOBBY stop (the house lift-lobby door, on the door side
  that b3-lifts' LiftFields reads through Below's lift record), and check_heads. b2's seoul_below.raft_slots(ctx)
  derives the raft slot from these rects grown by Below's wall thickness, and b3 cuts the raft by it. Why: b2's
  first heads overlapped s2's portal jambs and narrowed the street-to-opening route below CLEAR_PRIMARY, and Towers
  is generated before Below.
- design_lobby(ctx, name) -> {lobby, z} (s4-heads 993b8960) is b1's one entry for the concourse slab cut.

## Branches and shas
- s4-lobby b55e47ed: the v2 lobby (`--only seoul --only lifts` 42/0, `seoul_plan.py --check` ALL PASS).
- s4-sky 437bb616: the sky floors for NEEDLE and GUST (46/0, --check ALL PASS).
- In flight from b3's implementers, mine once b3 sends each sha:
  - s4-pod (worktree ../k-bbq-roblox-seoul-s4-pod, from 437bb616): SKY GATE's pod (s4.md item 2: the core-offset
    recursion, the door from the lift hall to the pod through the crown's far face) and its fit-out.
  - s4-terrace (../k-bbq-roblox-seoul-s4-terrace, from b55e47ed): the terrace step plus the ring foot band fix (SET
    short of each end run, symmetric, with a check; b1 measured 0.018 at NEEDLE's enter end).
  - s4-collar (../k-bbq-roblox-seoul-s4-collar, from b55e47ed): collars(ctx), the steel collar plates.
- b3's integration: s4-v2int (trial 3 58ec4dce + s4-lobby + s4-sky, then the slide d3d1949a, the frame split, README
  33.4). bda9275e is merges only, not settled; b3 sends the settled sha and new interior branches base on it.

## Places
- TestPlace4 (132261704591630, Rojo 34876): checkout ../k-bbq-roblox-testplace4 detached at 32861523 (s3's old trial
  line, Stadium and Production). A candidate descends from 32861523 (a real merge), DR-empty, no project.json change;
  the director checks and moves it. Built from a fresh clone with Build5o.settings(), towers and what the interiors
  need only, nothing saved.

## Open items
1. Settle the pod, terrace and collar branches; rerun the lobby checks (rig clearances, neck end walls, foot band) on
   the settled v2int, since the slid towers move the lobbies.
2. Split seoul_towers_sky.py (919 lines) after the pod lands.
3. Open the lobby floor over Below.Heads (owner s4) once b2's final values land.
4. A TestPlace4 candidate with the interiors for one Sonnet playtest: each lobby, the terrace stairs, the sky floors'
   seats.
5. Send each branch to b3 to fold into the integration and the seoul merge.
