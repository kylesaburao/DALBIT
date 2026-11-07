# Seoul 2100: production, rig and show data (s3)

s3's contract for `SeoulPlan.Production` (written by `studio/context/seoul_production.py`), its constructor
`studio/context/SeoulProduction.luau` and the venue's manifest builder `SeoulManifest.luau`. Brief 42 (answers 7, 22,
24, 29, 32, 36, 39) is the spec; the archive (`archive/geometry/chunks/production.ndjson`, `rigging.ndjson`,
`experience.ndjson`) is authoritative for construction. The venue id is `hanmadang` (d2, 2026-11-02).

## Conventions

- Every position is plan studs `{ x, y, z }`, z above the street (s1's `ctx.xy`, `ctx.z`); every yaw is a plan yaw in
  degrees (`ctx.yaw`, Kit.yaw's convention); every size is studs. Luau maps plan to world only through s1's
  `SeoulPlan.Root` helpers; no world coordinate is written in the section.
- A **beam** is `{ Id, A, B, W, H }`: its two ends' centre-line points and its section (width across, height up). A
  **box** is `{ Id, C, S, Yaw }`: centre, size `{ x, y, z }` in the box's own axes (x along Yaw), yaw. `Id` is the
  archive's object id (the built part's `SourceObjectId`); a member s3 adds has an id `s3.<role>.<NNN>`.
- Every archive object in the roles below appears exactly once (answer 22: one for one). House detail (bolts, collars,
  lit edges, fixture sub-parts) is added by the constructor from the section's `Detail` table and carries its parent
  member's `SourceObjectId`.
- Finishes are named by keys into Kit.Palette / Context.Finish only (answer 20), in the section's `Finish` table
  (archive material -> finish key).

## Tables

`Production = { Compounds, Rig, Fixtures, Sensors, Monitors, SoundPoints, Spots, Detail, Finish }`, plus `client()` below.

### Compounds (8, archive tower_index order 1..8)

Each: `{ Index, Id (the plinth's), Centre, Yaw, Azimuth (archive azimuth_deg),`
- `Pad` box (independent_foundation, founded below the street; d2: built one for one, boxes passed to s5),
- `Plinth` box,
- `Fences` beams (5: the archive's panels, W thickness, H height; base on the plinth),
- `Gate` `{ Id, Hinge (plan point at the gap's hinge post, plinth top), Width, Height, ClosedYaw, OpenYaw }`: the
  archive's 1.6 m gap in the fence line, a working swing gate (answer 7; the house's Walls.swing / DoorSwing, reached
  through BuildRoot). Any player opens it.
- `Cabinets` boxes with `Kind` (Distribution, Network, Haze),
- `Riser` box: the service riser well (the archive shaft's 1.7 x 1.9 m, the 1.9 along the route) notched into the
  pad face whose outward normal is nearest its basement.buried_cable_route's direction (T01, T08 toward (41.57, -24) m,
  T02 to T04 toward (0, 48) m, T05 to T07 toward (-41.57, -24) m) (s5's option a; s5 builds
  the well walls and its ladder through s3's ladder helper and reads this box; s3 builds the pad round it, the plinth
  opening and a hatch inside the fence),
- `Pylon` `{ Columns (4 beams), Horizontals (44), Diagonals (20), Cap (box), Ladder { Stiles (2), Rungs (57) },
  Platforms (2 boxes), Guards (2 beams), Tray (box), Array { Hanger, Suspension (beams), Modules (8 boxes, with
  Index and Aim yaw) } } }`.
Ladders are climbable as built: a part per rung at the archive's pitch; no TrussPart (README has none). Platforms are
walkable and collide.

### Rig (the overhead rig)

`{ Footings (6 boxes), Columns (6 boxes, each with its built top Top), Beams (1 collecting beam), Trusses (3, trimmed
to their seats: { Azimuth, Chords (2), Verticals (10), Diagonals (9) }; none while the roof's spine curves stand for
them), Hangers (9 ring hangers: a ring per spine), Rings (3: { Id, Role, Centre, InnerR, OuterR, ZMin, ZMax, Segments
}), CrossMembers (36), Pa (10 hangs: { Carrier, Hanger (beams), Modules (6 boxes) }) }`

The Rig table is built by `seoul_production_rigtable.py` (the archive read through ctx, the portal's decisions below
and the spines); seoul_production.py's `_rig`, `rig_envelopes` and `spine_lines` call it.

The PA rams (`seoul_production_rams.py`, brief 46 item 81) have no row in the Rig table: each is derived from its Pa row's
Carrier and its ring, and written as four parts in Frame's `PaSteel` chunk under Meta with the carrier's id and a
ComponentType per part (`seoul_production_rig.py`'s `RAM_*`): a fixed bracket flat on the bar's side at its still end, a
sleeve (matte black, the `technical` finish) pivoted there, a rod (stainless, `steel_light`) sliding in it, and a ring
bracket on the band's outer face above the LED strip, on the side of the bar away from any joint collar too near. Part
attributes `PaRamSpan` (sleeve, rod: the pins' rest distance) and `PaRamRing` (sleeve, rod, ring bracket: the ring's id)
are what StadiumRings reads. Lengths come from the ring's travel, `Kit.ShowVenues.hanmadang.Ripple.Travel`, so the rod
stays `ROD_OVERLAP` inside the sleeve at the greatest reach and `ROD_STOP` off the fixed pin at the least.

The portal against the towers (seoul_production_rigtable.py, by archive id):
- `DROPPED_BEAMS`: NEEDLE's and GUST's collecting beams (`rigging.portal_collecting_beam.001` and `.003`) are not
  built (answer 137: the spines end at the towers' shoes, so they hold nothing). The six columns stay; the one-for-one
  check expects the two beams built nowhere.
- A column's `Top` is its built top (`seoul_production_rig.column_top`): its shaft's top, or, where the kept beam's end
  stands on it (SKY GATE's columns 003 and 004 carry beam 002), the beam's top flange's top. There a head block in the
  column's own section carries the shaft up from its archive top, the cap plate sits on it and the Tower white corner
  strips run up to it, so the beam frames into the columns' faces. The other four columns keep their cap plate on
  their own top.
- `EXPOSED`: the members that stand in front of a tower's glass, which steps behind them, each id -> that tower's key
  (s4's keys, `seoul_towers_values.TOWERS`): SKY GATE's columns 003 and 004 and beam 002 -> `SkyGate` (answers 117,
  137), NEEDLE's columns 001 and 002 -> `Needle` (answer 118). `rig_envelopes` marks their envelopes (below).

A ring's `Segments` is its count of straight pieces (the section picks the smallest count whose chord sag stays within
`Detail.RingSag`). Megacolumns stand founded at grade (archive r 81.6 m column face; answer 39 item 4 says about 12
studs outside the drum, the archive gives about 23: built to the archive, d2's correction to answer 39 item 4).

### Fixtures (one flat list, the show's data)

Each: `{ Id, SourceObjectId?, Family, Group, Sector, Station?, Pylon?, Position, Yaw, Tilt, Size, Mount }`
- `Id`: stable for the venue's life: the archive id for an archive fixture; `s3.drum_wash.NNN` (by azimuth) and
  `s3.platform_reveal.NN` (by station) for s3's.
- `Family`: one of SeoulNames.Production.Family (Head, Laser, LedBar, Haze, Speaker, Wash, Reveal). The manifest
  emits only the families the show contract has (`moving_head`); `SeoulRoom` carries the room families.
- `Group`: `ring`, `pylon`, `drum` or `platform`. `Sector` 1..6: the ring's 60 degree sectors bounded by the three
  radial trusses and their mid-lines, numbered clockwise in plan from the grand entrance side (d2, 2026-11-02); every fixture
  gets the sector its azimuth falls in. `Pylon` 1..8 for pylon fixtures, `Station` 1..10 for platform fixtures.
- `Position`: the fixture's aim origin (a head's tilt axis, a laser's lens, a bar's centre, a haze nozzle, a speaker
  module's face centre). `Yaw`/`Tilt`: its rest aim (heads hang straight down, tilt -90; washes aim in and down at the
  outer floor; lasers level and outward-up, never below `Detail.LaserMinZ` along the beam).
- `Mount`: the `Id` of the member it hangs from (a ring, a pylon column, a PA hang, the drum face for washes).

Counts (checked): 72 heads (24 pylon, 48 ring), 72 lasers (48 pylon, 24 ring), 24 LED bars, 8 haze outputs (the
haze cabinets' nozzles), 124 speaker modules (64 pylon, 60 ring PA), 24 drum washes (d2: mount radius and height from s2), 10 platform reveal
segments (d2: the archive's lighting_reveal only, built by s2 as 10 segments; ids s3's, group `platform`).

### Sensors and Monitors

`Sensors`: the 12 rig_sensor points (small units on the rig). `Monitors`: the 24 perimeter_monitor points (small units
on short floor masts). Not show fixtures: built one for one, tagged non-show (d2).

Each `Monitors` row is `{ Id, Position, Archive, Moved }` (seoul_production_monitors.place):
- `Id`: the archive id (`experience.perimeter_monitor.NNN`), kept when the monitor moves.
- `Archive`: the archive's point, (x, y, z) plan studs.
- `Moved`: true when the mast's clear square at the archive point lies within the keep-out of one of s2's stair wells
  (the well head's reach plus one walking lane, `seoul_production_monitors.keep`); false otherwise.
- `Position`: where the mast is built. It equals `Archive` when `Moved` is false. When `Moved` is true, the monitor
  slides along its own ring (same radius and height) to the nearest clear angle, counter-clockwise on a tie.
  `seoul_production_checks` checks every mast against the wells.

### SoundPoints (the stadium zone's emitter points)

`SoundPoints`: 18 `{ Name, Position, Yaw }`, one per hang, named by the hang (`Pylon01`..`Pylon08`, `Pa01`..`Pa10`), at
the hang's centre, facing its aim. `SeoulProductionSound` builds one AudioPlayer (named after
Kit.Sound.Placed.Hanmadang.sounds[1]) wired to an emitter at each point, the player tagged Kit.Sound.PlacedTag after its
Kit.Sound.PlacedZoneAttribute is set; the roll-off comes from the Placed row (b3's). The lists are b3's.

### Spots (for b4's crowd and DJ consumers; b4's shape, 2026-11-02)

- `Sets` (2, brief 53; the main set first): `{ Id, Set, Facing, Stands }`: s2's DJ sets (`house.stage.dj_set.00n`,
  Set 1 and 2), Facing the plan yaw its DJs face (outward), Stands its four stand points on the deck, left to right as
  the DJs face (seoul_stadium_djsets). They stand for the archive's ten experience.dj_location points.
- `Approach` (one per stand): `{ Set, Stand, Points }`: from the spiral stair's step-off, out along its step-off lane,
  to the DJs' stand ring, then along it round the archive 180-degree side to the stand (s2's djApproach).
- `Walk`: `{ R0, R1 }`: the DJs' walk band round the deck (the stand ring +/- CLEAR_AISLE / 2).
- `Stage`: `{ ParapetR, ParapetTop }`: the parapet's centreline radius and its top, where the stage jets stand.
- `Floor`: `{ Centre, InnerR, OuterR, Z, Exclusions }`: an annulus, InnerR the podium's edge (s2's stageR), OuterR
  about 223 (the drum's inside face less a margin), Z the floor's level; `Exclusions` the eight compounds' fenced boxes
  and the monitor masts. Dancers face Centre.
- `Entrances` (s2's 4 grand-entrance keys) and `Exits` (s2's 12 exit keys), separate lists of references, never copies
  (read from the Stadium section's entrance records). Spawn and despawn happen there, out of sight.
- `Zone`: `{ Min, Max }`: the "in the venue" box (the shake, glowsticks, the DANCE HUD tab).
- The behaviour values (crowd counts, StartDancing, Shake, the DJs' cast and rotation, Beat) are the venue's Kit
  entry's, not plan data.

### Client data (`SeoulShowPlan`)

`client(ctx, tables) -> dict`, written by s1's generator into
`studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau` as `Production` beside s1's `Root = { x, y, z
(GROUND_Z), mPerStud, version }`. World from plan: X = plan x, Y = Root.z + plan z, Z = -plan y. Shape:

- `Names = { Venue = "hanmadang", Family = { Head, Laser, LedBar, Haze, Speaker, Wash, Reveal }, Group = { Ring, Pylon,
  Drum, Platform }, Zone = { Floor, Ring, SectorPrefix, PylonPrefix } }`: each value's string, written once in
  seoul_production.py; Luau readers compare against these, never their own literals.
- `Fixtures`: rows `{ Id, Family, Group, Sector, Station (or nil), Pylon (or nil), Position {x,y,z}, Yaw, Tilt,
  Azimuth, Mount, BindingKey, Zone }`. Position plan studs (z above the street); Yaw and Tilt degrees (Tilt -90 =
  straight down); Azimuth the plan angle about the stadium centre in degrees [0, 360); Zone the fixture's zone id.
- `Zones`: rows `{ Id, Topology, Center {x,y,z}, HalfExtents {x,y,z}, FocusHeight (or nil), ParentId (or nil) }`
  (ShowNames.Topology values): `floor` (surface: the audience floor's box, half height 0), `ring` (ring: the
  production annulus at the ring heads' tilt height; the ring heads' zone, with ringPhase = Azimuth / 360),
  `sector.<n>` (surface: the floor under ring sector n, parent `floor`), `pylon.<n>` (volume: the floor in front of
  pylon n that its heads light; pylon n's heads' zone).
- `HeadLimits`: `{ PanMin, PanMax, TiltMin, TiltMax, PanVelocity, TiltVelocity, PanAcceleration, TiltAcceleration }`
  in radians, rad/s and rad/s^2 (ShowTypes.Limits), one set for every stadium head; `HeadRest = { Pan, Tilt }`.
- `Spots`: as above.

### Show and ArchDomains (answer 63; b1's venue contract v1.3)

- `Show = { Venue, Rig, Runs }`: the venue id, the show rig's Models index, and `Runs = { { Model, Run } }`, each LED
  strip run's Models index and its stable run id. SeoulProduction.luau applies VenueNames' Tag.Rig and Attr.Venue to the
  rig and Tag.Fixture, Attr.Run and Attr.Venue to each run (SeoulShow's row form); the plan carries no show names.
- LED white strips (built steadily lit, driven by the stadium's show through StadiumStrips): one strip per ring piece on
  each of the five rings' outer faces (0.6 deep, 1.2 tall, on the band's mid height), one run for a ring's pieces in one sector (`seoul_production_strips.runs`), run id = fixture id `house.rigging.led_strip.NNN` (family
  LedStrip, by ring then sector), each run a model `LedStripNNN` under the Rig's `led` group; each strip part carries
  ShowDomain (the run id) and ShowSample (1..n clockwise). Where a PA carrier crosses a strip (the secondary ring) the strip is cut round it, STRIP_BREAK_CLEAR each side; a piece cut in two keeps one ShowSample on both parts, so samples and runs are one per piece.
- `ArchDomains`: one row per run `{ id, group ("sector.<n>"), topology "path", sampleCount, origin 0, direction 1, radius (ring
  mid radius over the production ring's) }`, shaped for RoomTypes.ArchDomain; also in SeoulShowPlan.Production. A
  client maps samples through the ShowDomain/ShowSample attributes (Parts indices are not stable across regenerations).
- Tower white strips (always lit, architecture): the megacolumns' four corners and a line under each ring piece, broken
  round hung mounts, finish `K:SeoulTowers.TowerWhite` (s4's Kit.SeoulTowers.Finish).

The venue's run contract is one module, `studio/context/seoul_show_runs.py` (pure Python, loaded with runpy or
imported), which both sections code against:
- Run ids: the rig's `house.rigging.led_strip.NNN` (`RIG_RUN_ID`; seoul_production.py's `LED_ID` is this one) and the
  towers' `house.<TowerKey>.<role>.NNN` (`TOWER_RUN_ID`), NNN from 001 within its tower and role.
- Domain rows: `{ id, group, topology, sampleCount, origin 0, direction 1, radius }`. The rig's group is `sector.<n>`,
  its topology `path` and its radius in (0, 1]; a tower's group is its tower key and its radius 1. sampleCount is at
  least 1.
- `TOWER_RUNS`, the towers' 17 runs (agreed by s4 and s3 through d2), tower -> role -> (topology, count): Needle ribbon
  (path, 4); Gust corner_line (path, 4), diagonal_line (path, 4), outline (ring, 1); SkyGate frame_edge (ring, 2:
  .001 the boulevard mouth, .002 the stadium mouth; answer 110), curve_line (path, 2). Not runs: the foot rings,
  NEEDLE's glass band, the node plates (sampled on a ribbon run), the tip lamp and SKY GATE's warm ribs.
  `tower_run_ids()` lists the 17 ids.
- `validate(runs, domains, expected=None)` checks the id formats, ids unique across the runs and across the domains,
  runs and domains one to one, every row's fields complete and in range, sampleCount at least 1, and, given
  `expected` (TOWER_RUNS' shape), the tower runs exactly that table's ids and topologies. Production's checks run it on
  its runs.
- `venue_checks(ctx)` validates every venue section that has run (Production's Show.Runs, the Towers' ShowLines runs)
  together, with the towers' set against TOWER_RUNS. Production runs before Towers, so the towers' checks call it:
  `out += SHOW_RUNS.venue_checks(ctx)`.

### Rig envelopes (answers 90, 117, 118, 120)

The megacolumns rise in or in front of each tower's base (GUST's inside it; NEEDLE's and SKY GATE's exposed in front of
the glass) and the trusses end at the towers' shoes (Spines).
`rig_envelopes(ctx)` (seoul_production.py, from ctx and the archive only; the boxes are
`seoul_production_rig.envelopes`) gives the clearance boxes s4 keeps its towers out of, `{ Id, Role, C, S, Yaw }` in
plan studs, z above the street: each footing as built (`footing`); each column grown by the most its detail stands
proud (splice bands with their bolts, the Tower white corner strips, the cap overhang) from its foot to the cap plate's
top (`column`); each column's foot, the base plate's reach past the faces and the plate plus stiffeners' height
(`column_foot`, the column's Id); each collecting beam grown by its flanges (`collecting_beam`); and each radial truss
as one box round its chords, verticals, diagonals and gussets, from its outer face at its seat to its inner end,
between the lower chord's underside and the upper chord's top (`radial_truss`, Id `house.rigging.radial_truss.NNN`).
Every margin is the rig module's detail constants. The suites check that every footing, column, beam and truss part
lies inside one of its member's envelopes. Every envelope of an `EXPOSED` member (a column's shaft and its foot, which
stands at the street below any glass, and SKY GATE's beam) carries `Exposed`, the tower's key (`Needle`, `SkyGate`);
no other envelope has the field. The column envelope reaches its built top's cap plate. `EXPOSED`, `DROPPED_BEAMS`
and the tower keys are `seoul_production_rigtable.py`'s.

### Spines (answers 120, 123, 127, 131, 137, 139, 142)

The roof closes over the stage and carries the rings: the three radial trusses are the roof's three main spines, each
ending at a bronze shoe on a tower's drum-side face at about z 120, so nothing of the rig enters a tower; the rings stay
at the archive's heights and hang from the spines; the PA hangs (the speaker arrays) stay where they are. The pure
logic is `seoul_production_spines.py` (its suite `tests/seoul_production_spines_test.py`).

- `spine_lines(ctx)` (seoul_production.py): one spine per truss, `{ Azimuth, Source, Seat, Line, Hang, W, H }` in plan
  studs: `Seat` the seat point, `Line` the centre line from the seat inward, `Hang` the line the ring hangers attach to,
  `W` and `H` the section. For the roof to clad. The roof's functions and the towers' lofts this reads must not call
  `spine_lines`, `rig_envelopes` or the section, which read them. Nothing `spine_lines` or `rig_envelopes` calls
  imports or calls the towers' roof seat (`seoul_towers_roof_seat`), whose `face_band` reads `rig_envelopes`.
- The seat: the roof's spring (`seoul_roof.roof_springs(ctx)`, the springs whose role is `seoul_roof.ROLE_SPINE`, each
  truss taking the spring nearest its axis; Source `roof`). The rig has no other seat: it raises if the roof isn't there.
- The trim re-panels each truss along its plan axis so its outer face (its envelope's: the end vertical's half width
  past the chords) lies on the seat: every member's distance out from the inner end is scaled, its offset and z kept,
  every archive id and the counts kept. The inner end, where the production ring hangs, doesn't move.
- When the roof also exposes its spine curves (`seoul_roof.spine_curves(ctx)`: `{ points (from the seat inward),
  section (w, h) }`), the curves are the spines (each truss taking the curve whose seat lies nearest its axis), hung
  from the curve itself, and no truss part is built or boxed in `rig_envelopes`: the roof's spines are the trusses
  (answer 123), so no seat or trim is computed and `rig_envelopes` calls nothing of the roof. The one-for-one checks
  then take the trusses' archive members as carried by the roof.
- The roof's contract as read here is one table, `seoul_production_spines.ROOF` (`roof_springs`, `ROLE_SPINE`,
  `spine_curves`, a spring's `role` and `point`, a curve's `points` and `section`); the towers' lofts' is
  `seoul_production_spines.LOFT`.
- Ring hangers (`ring_hangers`): a hanger from every spine to every ring, in the structural finish (P:Fin, answer
  139's bronze). Plumb where the spine's `Hang` passes over the ring's band (from the `Hang` point nearest the band's
  mid radius); where it doesn't (a level truss ends over the production ring's outer edge, short of the inner rings),
  raking from the `Hang`'s inner end down to the band's mid radius under that end's bearing. Each ends inside its ring
  by the archive primary hanger's own reach into the production ring, in that hanger's section. The production ring's
  three keep the archive primary hangers' ids and reproduce them exactly under today's level trusses; the others are
  `house.rigging.ring_hanger.NNN`. The 36 cross members between the secondary and production rings stay.
- Checks: the seats' source; every truss's outer face at its seat within `SEAT_TOL` (or every curve starting at its
  seat); no beam or truss envelope inside a tower's loft outline but the exposed members' and the trusses seated on an
  exposed beam (the columns, their feet and footings are the towers' to host by answer 90 or exposed); the rings at the archive's heights; every hanger's top on a spine's `Hang` and its foot in its
  ring's band; every ring hung from every spine.

## Built tree (`Workspace.DalbitSeoul.Production`)

- `Compound01`..`Compound08`: one Atomic model per compound, holding Ground, Fence, Cabinets, Pylon, Ladder and Gate.
- `Frame`: the rig's structure in Atomic chunks (footings and columns, trusses, rings, PA steel).
- `Rig`: the show rig model, attribute `ShowVenue` = the venue id and tag `ShowRig` (names from VenueNames), holding every fixture model in folders by Group. Each fixture model's Name
  is its binding key (a family prefix and its index in family order) and carries `FixtureId`, `FixtureFamily`,
  `FixtureGroup`, `SourceObjectId`. Lights and beams are built dark; the client's RigStadium drives them.
- Every part carries `SourceObjectId`, `SemanticGroup`, `ComponentType`, `PlacementGroup` and `BuildVersion` (s1's
  SeoulNames). Structure is locked (the 5s rule); fixtures, gates and lights stay unlocked.

## The manifest builder

`studio/club/client/SeoulManifest.luau` (s3's file; b1 owns the contract, venues.md):
`SeoulManifest.build(plan, kit) -> ShowTypes.Manifest`, where `plan` is `SeoulShowPlan` (the runner passes the module
the venue entry's `Plan` field names, in place of the house Plan). Pure, from the data, never loaded Instances. It
emits only the 72 moving heads (`family = moving_head`); every other family stays as ids in the data (room
families reach the core through the venue's `Room` module, `SeoulRoom`; speakers are not show fixtures). Per head:
`bindingKey` the fixture model's Name, `zoneId` its ring sector or pylon zone, `coordinate.ringPhase` its azimuth in
cycles for ring heads, `rest` straight down, `limits` from the venue's Kit values, rotation from Yaw (mount -Z the
inward normal for ring heads, as EclipseManifest). Zones: one per ring sector, one per pylon, the floor.

## The venue's Kit entry (`Kit.ShowVenues.hanmadang`)

The entry is the source of its values: Id, Zone, Lists, Manifest = "SeoulManifest", Room = "SeoulRoom", Plan =
"SeoulShowPlan", Beams, Show and Rave (ECLIPSE's tables by reference), Beat (every value `Kit.ClubLife.ShowBeat`'s, its
switches on), Crowd, Djs, Names, Geometry and Haze. Each field's meaning and reason are in Kit's comments and `venues.md`
section 1.
