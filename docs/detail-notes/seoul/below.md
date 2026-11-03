# s5 fit-out contract (brief 42, the technical levels below the stadium)

The fit-out contract of the technical levels (s5, brief 42): record shapes, the kit API and the conventions every seoul_below module follows. Extensions since (ratify or fold in): see docs/builders/s5.md "Open items".
before changing anything here.

## The area
Two technical levels under the Seoul 2100 stadium (한마당 CONVERGENCE), built from Parts and built-in materials only:
L1 (finished floor ctx.z(-6.0) = -20 studs above the street) and L2 (ctx.z(-12.0) = -40). Brief:
docs/prompts/42-seoul-2100.md answers 5, 8, 11, 23, 39, 43 to 48, 59 to 61. Every space is a fully fitted
back-of-house in the house's language (studio/Workspace.README.lua sections 6, 7, 9; the lower floor's HWA
vocabulary: board-formed bands, Charcoal ceilings, BlackStone tiles and skirting, brass lines, hidden light,
ceiling services on a grid: sprinklers, detectors, speaker grilles, diffusers).

## Files (all Python; studio/context/ is Rojo-mapped but .py files are ignored by Rojo)
- `studio/context/seoul_below.py`: the section entry (s5's step A: layout, checks, exports). Calls each fit-out module.
- `studio/context/seoul_below_kit.py`: shared helpers (frames, shells, walls with openings, doors, signs, ceiling
  services, light strips, interior zones, house constants, finish roles). Every other module uses it; none
  re-implements a helper it has.
- Fit-out modules, one per area, each `build(ctx, layout, w, kit) -> None` (emits rows into the writer `w`):
  `seoul_below_corridor.py` (galleries A-D, branches, arcs, riser vestibules and wells),
  `seoul_below_stair.py` (every stair: the stage pit's square spiral and its 60-gon pit wall, switchbacks,
  straight stairs), `seoul_below_lifts.py` (the five lift models), `seoul_below_crew.py` (show control, green
  rooms, staff rooms), `seoul_below_stores.py` (stores, workshop, dock hall, bays, truck ramp),
  `seoul_below_plant.py` (the L2 plant rooms).
- Offline tests: `studio/context/tests/seoul_below_<area>_test.py` (python3, stdlib only): build the module's rows
  from synthetic records (and later from the real layout), assert counts, finishes, flags, no overlaps of solid
  parts, nothing outside its record's envelope, and print a part and light count. Each test runs alone in seconds.

## The row writer
s1's `studio/context/seoul_rows.py` (class RowWriter, reached as `ctx.rows()`), landing on the `seoul` branch soon.
Until it lands, tests load the stand-in at
(a scratch stand-in, now replaced by s1's seoul_rows.py)
(s2's copy, same names and signatures; never commit a copy). Methods:
`model(name, parent=0, stream="atomic", attrs=None, tags=None, pivot_attr="", pivot=None) -> index`,
`meta(source_id, group, component, placement) -> index`,
`box / wedge / cyl / ball(cx, cy, cz, sx, sy, sz, yaw=0, pitch=0, roll=0, *, finish, meta=0, flags="", model) -> index`
(plan studs, cz the part's CENTRE height above the street; sx along the part's own x, sy its own y, sz vertical;
yaw degrees CCW from plan +x, then pitch about local plan-y, then roll about local x; a cyl's axis is its local x),
`name(part, name)`, `tag(part, tag)`, `light(part, cls, face, rng, angle, brightness, colour, shadows, enabled)`
(cls may be "kit:<Kit.Light kind>"), `sign(part, face, text, font, colour, style="plate"|"exit")`, `attach(...)`,
and in s1's version also `attr(part, name, value)`, `gate(...)` (a Walls.swing door), `interior(part, entry)`,
`tablet_place`, `tablet_seat`, `tables()`. Flags: "d" decor (no collide or touch), "s" structural (locked), "n" no
shadow, "S" a Seat. Finish: "P:<Kit.Palette entry>" or "F:<Context.Finish entry>" only (answer 20). Valid Palette
entries: Stone Paving Oak Walnut Concrete BlackStone Brass Stainless Glass Fin Hood Lawn Fabric Glow Ember Grate
Charcoal Black Water Bark Foliage Ceramic LedWhite PolishedBlack Lacquer Crystal SmokedBronze ClubLeather
CharcoalWool CognacLeather ExitGreen OatmealLinen Celadon PlateBlack (never UvViolet, BlueLed, LaserRed, Gold,
TealVelvet, RoyalVelvet: those are another venue's only; no food tones). Light kinds: use existing Kit.Light kinds
(HwaDown, HwaWalkDown, Cove, Panel, Led, LobbyCeiling, CaseGlow); no new Kit or Palette values.
Ids: every part gets a Meta: archive objects keep their id; house-added parts
`house.basement.<role>.<nnn>`, group "basement", component the piece, placement the record's name.
Models: one per space (corridor segment, room, stair, lift), stream "atomic", each at most about 1,000 parts
(split a big space into several models); its interior zone part through `interior(part, "LiftHall")` (answer 48).

## Layout records (from step A's tables; plan studs, z above the street, yaw degrees CCW from plan +x)
A record's local frame: origin (cx, cy), local u along yaw, local v 90 deg to its left, z its finished floor.
- Room: `{name, kind, level "L1"|"L2", cx, cy, yaw, w (along u), d (along v), z, h (finished floor to ceiling
  lining), doors: [{side "u-"|"u+"|"v-"|"v+", s (offset along that wall from its centre), width, to}],
  omit: [sides whose wall another element builds]}`.
- Corridor: `{name, class "primary"|"aisle", level, a [x,y], b [x,y], width (clear), z, h, openings: [{side "L"|"R"
  (seen walking a to b) or "A"|"B" (the ends), s (distance from a along the axis), width, height, to}]}`; an arc is a
  list of straight Corridor chords whose ends meet.
- Stair: `{name, kind "spiral"|"switchback"|"straight", flights: [{a [x,y], b [x,y] (walking-line start and end of
  the run, rising a to b), width, z0, z1, risers}], landings: [{cx, cy, yaw, w, d, z}], well: {cx, cy, yaw, w, d,
  z0, z1} or None, core: {cx, cy, yaw, w, d} or None}`.
- Lift: `{id, shaft {cx, cy, yaw, w, d}, car {w, d, h}, door_yaw, stops: [{key, ko, en, z, lobby: Room or None,
  head: bool}]}`.
- Pit: `{cx, cy, r (wall centreline), t, z0, z1, sides 60, vertex_yaw (plan yaw of one vertex), openings: [{yaw,
  width, height}]}`.
- Riser: `{compound, well {cx, cy, yaw, w, d, z0, z1}, vestibule: Room}`.
- Dock: `{hall: Room, platform {cx, cy, yaw, w, d, z0, z1}, bays [{cx, cy, yaw, width}], ramp {a [x,y], b [x,y],
  width, z_top, z_bottom}}`.

## House constants (read from studio/build/Plan.luau and Kit.luau text through the kit; never retype)
DOOR_H, DOOR_LEAF_T, STAIR_RISER, STAIR_TREAD, LIFT_DOOR, LIFT_DOOR_H, FINISH_T, AVATAR_H, and the Kit.Detail values
the house uses for these pieces (skirting, sills, glow strips, joints): find each in Kit.luau.

## Rules
Parts and built-in materials only. Every size and position in Python from the record or a named constant with a
`why=` comment; Luau gets only rows. Seating floats off the walls (groups with space behind; shelves, cabinets,
counters, ledges on walls). Players may climb; no anti-climb pieces. Signs bilingual (Korean over English), one row a
line, Kit.Display spacing (the builder applies it), never the middle dot. No two visible faces coplanar and
overlapping (no z-fighting): a decorative piece stands off its host face. Linear members meet flush at corners.
Every door: DOOR_H high; widths 8 (single BOH) or 12 (double: docks, stores, plant). Work only in your own worktree;
commit there; never push, never touch main or another worktree, no git stash, no heavy runs (full suite, the
code-quality gate). Report: sha, files, test output, part and light counts, anything in this contract you needed
changed.

## seoul_below_kit.py API (the kit implementer writes exactly these; the others call them)
- `house() -> dict`: the house constants above (DOOR_H, DOOR_LEAF_T, STAIR_RISER, STAIR_TREAD, LIFT_DOOR,
  LIFT_DOOR_H, FINISH_T, AVATAR_H, plus SKIRTING_H, SKIRTING_D, GLOW_T and others the kit itself uses), read once from
  Plan.luau / Kit.luau text.
- `FIN`: frozen dict of finish roles -> "P:<entry>": wall (Concrete, board-formed), wall_dark (Charcoal), floor
  (BlackStone), floor_plant (Concrete), ceiling (Charcoal), skirting (BlackStone), trim (Brass), glow (Glow), steel
  (Stainless), grate (Grate), hood (Hood), glass (Glass), wood (Walnut), oak (Oak), seat (CharcoalWool), leather
  (CognacLeather), exit (ExitGreen), sign_plate (Brass), sign_text (BlackStone), led (LedWhite), black (Black).
- `Frame(cx, cy, z, yaw)`: `.pt(u, v) -> (x, y)`, `.yaw(a=0) -> plan yaw`, `.box(w, u, v, z0, su, sv, sz, *,
  finish, model, flags="", meta=0, yaw=0) -> part` (z0 the bottom; a box turned by yaw within the frame);
  `.wedge(...)`, `.cyl(...)` alike; `Frame.of(record)` from any record with cx, cy, yaw, z.
- `hid(role, n) -> str`: "house.basement.<role>.<nnn>"; `meta(w, role, n, component, placement) -> index`.
- `wall(w, f, u0, v0, u1, v1, z0, h, t, *, finish, model, openings=(), meta=0) -> list[part]`: a straight wall from
  (u0, v0) to (u1, v1), thickness t centred on that line, with openings [(s from the start, width, height)], a
  lintel over each; board-formed bands (alternate shades are the Palette's +/-5, as README section 7) optional
  through `bands=True`.
- `door(w, f, u, v, z, width, wall_yaw, *, model, double=False, swing=True) -> list[part]`: a house back-of-house
  door in an opening (frame, leaves, pulls, threshold, a kick plate), working through `w.gate(...)` when swing.
- `room_shell(w, room, *, finishes=None, model, ceiling_services=True, lights="HwaDown") -> dict`: floor slab and
  finish (tile joints), walls with the room's doors (skipping `omit`), skirting, ceiling slab, ceiling lining with a
  services grid and light strips, the interior zone part; returns the inside rect and the wall faces for fit-out.
- `ceiling_services(w, f, u0, v0, u1, v1, z, *, model, spacing)`: sprinklers, detectors, speaker grilles,
  diffusers on a grid (the HWA ceiling's vocabulary).
- `glow_line(w, f, u0, v0, u1, v1, z, *, model, light_kind=None, every=None)`: a recessed Glow strip with optional
  kit lights along it.
- `sign(w, f, u, v, z, face_yaw, ko, en, *, model, style="plate")`: a bilingual plate (Brass plate, BlackStone text)
  or the exit sign (style "exit").
- `cable_tray(w, f, u0, v0, u1, v1, z, *, model)`, `pipe_run(w, f, u0, v0, u1, v1, z, r, *, model, finish)`,
  `drain_channel(w, f, u0, v0, u1, v1, z, width, *, model)` (a grated trench), `column(w, f, u, v, z0, z1, size, *,
  model)` (concrete with a brass ring at base and capital, as the house's).
- `interior_zone(w, f, u0, v0, u1, v1, z0, z1, *, model) -> part`: an invisible decor box with
  `w.interior(part, "LiftHall")` (if the writer lacks `interior` yet, `w.tag(part, "DalbitInterior")` and note it).
- `overlaps(rows) -> list`: pairs of solid parts that intersect (oriented boxes, by the writer's corners()); used by
  every test.

## The kit as built (seoul-s5-kit 6be0e624, also on seoul-s5)
- Every height a kit helper or Frame method takes (z, z0, z1) is RELATIVE TO THE FRAME'S FLOOR (frame z): 0 is the
  finished floor, h the ceiling lining's underside. For absolute heights use Frame(cx, cy, 0, yaw). Yaws passed to
  helpers (wall_yaw, face_yaw, a box's yaw) are relative to the frame's u.
- Room record reading: w and d are the CLEAR size between wall faces; "u-" is the wall at u = -w/2; a door's s runs
  from the wall's centre, along +v on the u walls and +u on the v walls. The v walls run full length, the u walls fit
  between them; an omitted side leaves a corner notch for whoever builds that side.
- Solid vs decor: structure "s" (walls, slabs, tiles, ceiling lining, columns, ceiling services); trim that only
  dresses a face "d" (casings, skirting, rings, glow lines, plates, trays, pipes, grate bars). overlaps() checks solids.
- Added keyword args (defaults keep the contract calls working): wall(inset, face, a 4th opening value = sill),
  door(wall_t, meta), room_shell(floor_cuts, meta) returning dict(frame, inside, z, h, faces{side: a, b, inward, off,
  doors}, zone, parts), cable_tray/pipe_run(ceiling=), sign(width, off); Frame.vcyl, .run, .along, sub_frame.
- Board-formed bands: alternate courses stand proud (RECESS) rather than a tone shift (a row has no tone column).
- s1's RowWriter.tables() is becoming all-numeric (strings via a Strings list); the writer API is unchanged; read rows
  through w.part(i) / corners, never tables() cells.
- Coming (s1): a finish may end in "@<signed step>" ("P:Concrete@5", "P:Concrete@-5"), a tone through Kit.tone, as
  the house's board-formed bands. The kit's wall(bands=True) will switch to flush bands with alternating steps; call
  kit.wall(bands=True) rather than making bands yourself.
