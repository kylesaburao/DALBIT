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

## Live
- MOONLIGHT from main aebe847b (b5's one delivery with the roof, answer 141); towers 64,563 parts. The interiors in it
  come through s4-towers 9a2cd074 (docs/builders/s4.md "The final line").

## Branches and shas (all pushed)
- s4-lobbyfix fecc0541: the slid placement's lobby fixes: column_holes() cut round every rig column envelope and
  foot (COLUMN_GAP, Kit JOINT) in each lobby slab, the ring layer split at the end line's bisectors (outside_pieces),
  site_obstacles standalone, check_rig.
- s4-heads 993b8960: tests pinning the lobby floor's single source; design_lobby(ctx, name) for b1's slab cut.
- s4-heads2 7f1da1e3: the below-street heads (answer 100): below_heads/below_heads_named, the BelowHeads table, the
  floor holes, the stair guards (open on the arrival edge, where the floor meets the top nosing), the service shaft
  enclosure floor_top to ZC with leaves named from Kit.Lifts.Service.DoorName (8 x 10) in Towers.<Key>.Lobby.Heads,
  the landing keep-clear, check_heads. The Arrivals rect is now the rect round the heads.
- s4-skysplit 77715280: seoul_towers_sky.py as a facade over values, geom, pod, floor, shell, bar, lounge
  (byte-identical output).
- s4-pod 8af74f19: SKY GATE's pod: the core offset derived from the crown (32.1 north at every level), the far-face
  door (CLEAR_PRIMARY x DOOR_H), the pod's sky floor (599 parts, 20 Seats: 8 stools, 8 sofa, 4 bench; 9 telescopes;
  2 sofa groups and 2 benches, the director's call).
- s4-terrace aba6c9bd: the terrace step (answers 96-98, 104-107, 117): bands 1/4/12/6/1 (walk split accepted by the
  director: planter 3 behind a 1-stud margin, clear walk 13.6), trees every 35, 6 benches (12 Seats), bollards, beds,
  the two-flight stair, the terrace hall with the Lifts row Terrace (3층 테라스 TERRACE), the Terraces row's door and
  holes, seoul_towers_terrace_plan.door(ctx, tower) for the facade's cut, the ring foot band fix, rig keep-outs.
- s4i-fold 895d5b99: s4-pod + s4-heads2. All of the above are in s4-towers 9a2cd074.
- Unused: s4-heads3 (7f1da1e3, the cancelled shaft move), s4i-tp4 da213637 (the dropped TestPlace4 candidate),
  s4-collar (superseded by the roof).

## Places
- TestPlace4 (132261704591630, Rojo 34876): checkout detached at da213637 (bda9275e + 32861523); nothing built, not
  saved. The interiors' Play run went into b5's combined playtest (delivery mode).

## Open items (pass two)
1. seoul_towers_lobby_test: "NEEDLE's slot doesn't meet its raft" (b2's fitted raft slots against the heads).
2. GUST's facade against GLASS_CLEAR at z 40-60 on the terrace storey is unmeasured.
3. Below's call panel at the service lift's LOBBY stop: none built; b2 says if the lifts runtime needs one.
4. The rest of the towers' pass-two list is in docs/builders/s4.md "Pass two".
