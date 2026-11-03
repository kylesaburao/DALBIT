# Seoul 2100: production, rig and show data (s3)

s3's contract for `SeoulPlan.Production` (written by `studio/context/seoul_production.py`), its constructor
`studio/context/SeoulProduction.luau` and the venue's manifest builder `SeoulManifest.luau`. Brief 42 (answers 7, 22,
24, 29, 32, 36, 39) is the spec; the archive (`archive/geometry/chunks/production.ndjson`, `rigging.ndjson`,
`experience.ndjson`) is authoritative for construction. Questions still open with b1, b3 and b4 (through d2) are marked OPEN; until answered, the data follows s3's rec. The venue id is `hanmadang` (d2, 2026-11-02).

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

`Production = { Compounds, Rig, Fixtures, Sensors, Monitors, Sound, Spots, Detail, Finish }`

### Compounds (8, archive tower_index order 1..8)

Each: `{ Index, Id (the plinth's), Centre, Yaw, Azimuth (archive azimuth_deg),`
- `Pad` box (independent_foundation, founded below the street; d2: built one for one, boxes passed to s5),
- `Plinth` box,
- `Fences` beams (5: the archive's panels, W thickness, H height; base on the plinth),
- `Gate` `{ Id, Hinge (plan point at the gap's hinge post, plinth top), Width, Height, ClosedYaw, OpenYaw }`: the
  archive's 1.6 m gap in the fence line, a working swing gate (answer 7; the house's Walls.swing / DoorSwing, reached
  through BuildRoot). Any player opens it.
- `Cabinets` boxes with `Kind` (Distribution, Network, Haze),
- `Pylon` `{ Columns (4 beams), Horizontals (44), Diagonals (20), Cap (box), Ladder { Stiles (2), Rungs (57) },
  Platforms (2 boxes), Guards (2 beams), Tray (box), Array { Hanger, Suspension (beams), Modules (8 boxes, with
  Index and Aim yaw) } } }`.
Ladders are climbable as built: a part per rung at the archive's pitch; no TrussPart (README has none). Platforms are
walkable and collide.

### Rig (the overhead rig)

`{ Footings (6 boxes), Columns (6 boxes), Beams (3 collecting beams), Trusses (3: { Azimuth, Chords (2), Verticals
(10), Diagonals (9) }), Hangers (3), Rings (3: { Id, Role, Centre, InnerR, OuterR, ZMin, ZMax, Segments }),
CrossMembers (36), Pa (10 hangs: { Carrier, Hanger (beams), Modules (6 boxes) }) }`

A ring's `Segments` is its count of straight pieces (the section picks the smallest count whose chord sag stays within
`Detail.RingSag`). Megacolumns stand founded at grade (archive r 81.6 m column face; answer 39 item 4 says about 12
studs outside the drum, the archive gives about 23: built to the archive, d2's correction to answer 39 item 4).

### Fixtures (one flat list, the show's data)

Each: `{ Id, SourceObjectId?, Family, Group, Sector, Station?, Pylon?, Position, Yaw, Tilt, Size, Mount }`
- `Id`: stable for the venue's life: the archive id for an archive fixture; `s3.drum_wash.NNN` (by azimuth) and
  `s3.platform_reveal.NN` (by station) for s3's.
- `Family`: one of SeoulNames.Production.Family (Head, Laser, LedBar, Haze, Speaker, Wash, Reveal). The manifest
  emits only the families the show contract has (today `moving_head`, OPEN 1).
- `Group`: `ring`, `pylon`, `drum` or `platform`. `Sector` 1..6: the ring's 60 degree sectors bounded by the three
  radial trusses and their mid-lines, numbered clockwise in plan from the grand entrance side (d2, 2026-11-02); every fixture
  gets the sector its azimuth falls in. `Pylon` 1..8 for pylon fixtures, `Station` 1..10 for platform fixtures.
- `Position`: the fixture's aim origin (a head's tilt axis, a laser's lens, a bar's centre, a haze nozzle, a speaker
  module's face centre). `Yaw`/`Tilt`: its rest aim (heads hang straight down, tilt -90; washes aim in and down at the
  outer floor; lasers level and outward-up, never below `Detail.LaserMinZ` along the beam).
- `Mount`: the `Id` of the member it hangs from (a ring, a pylon column, a PA hang, the drum face for washes).

Counts (checked): 72 heads (24 pylon, 48 ring), 28 lasers (16 pylon, 12 ring), 24 LED bars, 8 haze outputs (the
haze cabinets' nozzles), 124 speaker modules (64 pylon, 60 ring PA), 24 drum washes (d2: mount radius and height from s2), 10 platform reveal
segments (d2: the archive's lighting_reveal only, built by s2 as 10 segments; ids s3's, group `platform`).

### Sensors and Monitors

`Sensors`: the 12 rig_sensor points (small units on the rig). `Monitors`: the 24 perimeter_monitor points (small units
on short floor masts). Not show fixtures: built one for one, tagged non-show (d2).

### Sound (the stadium zone's emitter points)

`Sound.Emitters`: 18 `{ Id, Position, Yaw }`, one per hang (8 pylon arrays, 10 central PA hangs), at the hang's
centre, facing its aim. The Kit.Sound.Zones row is drafted with the Kit entry (OPEN 11); the lists are b3's.

### Spots (for b4's crowd and DJ consumers; field names are placeholders until b3/b4 confirm)

- `Counters` (10): `{ Station, Stand, Facing }` from experience.dj_location (position, azimuth_deg) and
  stage.dj_counter (facing_azimuth_deg): the stand point on the deck behind each counter, facing out.
- `Floor`: `{ Centre, InnerR, OuterR, Exclusions }`: the audience floor's ring from the stage's edge plus a margin to
  the drum's inside face less a margin; `Exclusions` the eight compounds' fenced boxes and the monitor masts.
- `Entrances`: references to s2's Stadium entrance keys (four grand entrances, twelve exits), never copies.
- Crowd sizes (answers 32, 36: 60 day, 90 night, 120 events) are values in the venue's Kit entry, not plan data.

## Built tree (`Workspace.DalbitSeoul.Production`)

- `Compounds`: one Atomic model per compound (plinth, fence, gate, cabinets, pylon structure).
- `Frame`: the rig's structure in Atomic chunks (footings and columns, trusses, rings, PA steel).
- `Rig`: the show rig model, attribute `ShowVenue` = the venue id and tag `ShowRig` (names from VenueNames once on
  main; until then SeoulNames.Production), holding every fixture model in folders by Group. Each fixture model's Name
  is its binding key (a family prefix and its index in family order) and carries `FixtureId`, `FixtureFamily`,
  `FixtureGroup`, `SourceObjectId`. Lights and beams are built dark; the show runs them later.
- Every part carries `SourceObjectId`, `SemanticGroup`, `ComponentType`, `PlacementGroup` and `BuildVersion` (s1's
  SeoulNames). Structure is locked (the 5s rule); fixtures, gates and lights stay unlocked.

## The manifest builder

`SeoulManifest.build(data, kit) -> ShowTypes.Manifest`: pure, from the Fixtures list (never loaded Instances). Heads:
`family = moving_head`, `bindingKey` the fixture model's Name, `zoneId` its group/sector zone, `coordinate.ringPhase`
its azimuth in cycles for ring heads, `rest` straight down, `limits` from the venue's Kit values, rotation from Yaw
(mount -Z the inward normal for ring heads, as EclipseManifest). Zones: one per ring sector, one per pylon, the floor.
Where it lives and which data module it reads: OPEN 2.
