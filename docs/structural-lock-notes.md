# Phase 5s notes: structural lock and lean snapshots

Brief: `docs/prompts/09-structural-lock.md`. Builder: BA1 (the session name at the time).

## Pause record (2026-10-28, form: pause)
- Phase / step: 5s not started. Item 1 (classify) is answered; waiting for the director's 5c1 review and release before the precondition checks.
- HEAD: this file's commit, on top of ff5d437 (pushed). Uncommitted on purpose: none of BA1's. Everything else in `git status` belongs to BA2's 5c1 work.
- Place: not held by BA1. BA2 holds it for 5c1; its snapshot is in `docs/detail-notes/5c1.md`. Rojo: BA1 never started or connected it (BA2 runs it as place holder).
- Transient changes left in the place: none by BA1. BA1 made no Studio reads or writes for 5s.
- Done this phase: item 1 classification proposed (quoted below) and accepted by the user, all as recommended (brief 09, "Item 1 answered").
- Half done: nothing.
- Waiting on: the director's release after the 5c1 review.
- Resume: (1) after the release, read the committed 5c1 code and re-check the new ECLIPSE pieces against the rule below; send the director only the new borderline cases; (2) run the brief's §1 preconditions (clean tree, mirrors and snapshots), then start Rojo per BUILDER.md "Starting Rojo" (the user presses Connect); (3) do part B (lean snapshot gates, items 8–12) before part A's build.

## Item 1: the proposal as sent

BA1 sent this to the director on 2026-10-28, from the HEAD mirrors at the time (before 5c1 was committed). The text is quoted word for word.

```text
BA1: here is my 5s item 1 proposal, which parts count as structural, for your answer. I read it from the HEAD mirrors only: no Studio, no edits, and BA2's uncommitted 5c1 files untouched. I'll re-check the new ECLIPSE pieces once 5c1 is committed.

The rule I propose: structural means the fixed architecture people walk on, lean on or look through, that is floors and their surfaces, slabs, decks, columns, walls, ceilings, façades, stairs, guards and balustrades, and the core. Not structural means anything that opens or moves, gives light or sound, or stands on the floor as furniture, fittings or props.

LOCKED (structural)
- Systems.Structure: all of it (decks, slab and ledges, mega columns, the cruciform column).
- Systems.Core: the outer walls and the lift lobby (walls, floor and ceiling).
- Systems.Stair: steps, waist, landings, glass guards and the void balustrade. Also the LightShaft's Skin and Core: it's an architectural shaft, and its lights stay attached to the Core part.
- Systems.Envelope: all glass, mullions and fins. The fins are static (the KineticFins name is decorative).
- Systems.Main: StoneFloor, StoneFloorInterior, the OakRaft_South raft, and the kitchen wall itself.
- Systems.Portal: the two glass lines, paving, LawnBed with its kerbs, the two portal ends (including PortalEndInvisibleWall) and the Soffit.
- Systems.EastWing: the floor.
- Systems.Lower:
  - floors: HwaFloor, UmbraFloor, EclipseFloor
  - the DancePit (steps, floor, rim risers and rim rails)
  - the VipLedge and its rails
  - every perimeter, interior, partition, vestibule and private-room wall
  - the GlassBar glass
  - the Ceilings skins
- Raft.raft: every model, i.e. the fascias, slats, diffuser, top panel, hangers and cut-out brass. That includes the zone rafts in Main/Dining and EastWing/Dining.
- Context: every part of every Skyline tower and of OwnTower, their _Detail models included.

UNLOCKED (not structural)
- Furniture, props and table settings, plus the slice's tables, the cabana and the terrace grill inside Systems.Main and Systems.Portal.
- Lights:
  - Systems.Lighting, raftLights and soffitLights, with their invisible carriers
  - the ECLIPSE Strips and VipRailStrips
  - lamps, sconces, chandeliers and wash carriers
- Systems.Sound, including the invisible emitter carriers.
- Systems.Spawn: the LobbySpawn.
- Every door leaf that opens: FlushDoorLeaf, InnerDoorLeaf, the kitchen DoorLeaf, the UMBRA bookcase leaves and the CoreDoorLeaf pocket leaves.
- Context: the Taxis model.

BORDERLINE, each with my recommendation
1. Balustrades and glass guards (stair, void, pit rim, VIP rails): LOCK. They're guarding and they sit on the slab edges; dragging one leaves a hole.
2. Built-in bar counters and back-bars (HWA bars, communal counter with its ember trench, the ECLIPSE service bar, coat check, security podium, the main-floor host desk): UNLOCK. They're joinery the 5c phases still refine, and the user wants fittings editable. The alternative is to lock them as built-ins.
3. DJ plinth (the ECLIPSE DjPlatform Plinth): LOCK the plinth, because it's a raised floor like the VIP ledge. UNLOCK the console and speakers on the same chunk. Also UNLOCK the main-floor DjBooth console.
4. Sunken pit steps: LOCK (item 1 above, as floor).
5. Invisible walls: LOCK PortalEndInvisibleWall, since it's the portal end's barrier. The slice's SliceBounds only exist in the unparented slice, which isn't in Workspace, so the gate doesn't see them; they lock or not by the same rule with no effect. UNLOCK the invisible light and sound carriers (fixtures).
6. Fixed core lift and service-lift doors (ServiceLiftDoor, the lobby's brass lift doors): LOCK. They never open and act as cladding on the core walls. The alternative is to unlock every door leaf, for one simple rule.
7. Kitchen CounterWall and BackUpstand: LOCK, because they're full-height walls (to zWall). The counters, island, pass, appliances, trough hood, butcher display and wall shelves stay UNLOCKED.
8. Ceiling detail: LOCK the HwaCoves coves, the UMBRA ceiling bulkhead (Fitout.soffit with its coffers) and the UMBRA pilasters, since they're architecture. UNLOCK the UMBRA sconces in the same WallDetail chunk, and the backlit banquette panels.
9. Main-floor water channels (WaterChannel_*): LOCK the basin and water, as they sit in the slab recess. My recommendation is to LOCK the cubes too, as part of the channel; the alternative is to unlock them as props.
10. Garden planters (troughs with trees) and UMBRA potted trees: UNLOCK, as landscape fit-out.
11. Private-room sliding screens (Fitout.screenFront): UNLOCK, as fit-out.
12. CoreWordmark on the core wall: UNLOCK, as signage the user may nudge.

How this maps to the Kit, for item 2: most structural pieces are whole chunks, but a few chunks mix structural and movable parts: Core.floor (Walls vs Doors), Systems.Lower's Walls chunk (walls vs the two door leaves), KitchenWall (wall vs DoorLeaf), DjPlatform (plinth vs console and speakers) and UMBRA WallDetail (pilasters vs sconces). So I'd make the rule per part, not per model: Kit.structural(target) sets a Structural attribute and Locked on target's BaseParts and asserts Anchored. It's called once per structural chunk, or on just the structural parts of a mixed chunk. Nothing is locked by default, and the gate reads the attribute. The Snapshot line format doesn't change.
```

## Item 1: the user's answers

Recorded in brief 09 under item 1 (commit 01b7fe5). The user, 2026-10-28, accepted everything as recommended:
- Locked: balustrades and glass guards; the DJ plinth (its console and speakers unlocked); the pit steps; PortalEndInvisibleWall; the fixed lift doors (ServiceLiftDoor, the lobby's brass lift doors); the kitchen CounterWall and BackUpstand; the HWA coves, and UMBRA's bulkhead, coffers and pilasters; the water channels with their basin, water and cubes.
- Unlocked: built-in bar counters and back-bars (the HWA bars, the communal counter, the ECLIPSE service bar, the coat check, the security podium, the host desk); planters and potted trees; the private-room screens; the CoreWordmark.
- Mechanism: per part. Kit.structural(target) sets a Structural attribute and Locked, and asserts Anchored; the gate reads the attribute.
- Still to do: re-check the new 5c1 ECLIPSE pieces by the same rule, and send the director only the new borderline cases.
