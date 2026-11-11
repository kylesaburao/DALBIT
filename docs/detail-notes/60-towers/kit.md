# Brief 60: the shared tower kit (contract, b2)

Status: **the contract for the kit as built** (b2, 2026-11-10). Each module's docstring in
`studio/context/seoul_towerkit_*.py` is its exact contract; this file is the map: what each piece is for, who owns what,
and the Kit values. Code lives in b2's kit branch `b2-60-kit`.

Read first: `docs/prompts/60-tower-redesign.md` (the spec; items cited as "item N"; "Expedited" and "Corrections and
later answers" are the latest word), `docs/ops/massing.md`, `docs/ops/rules.md` "Code quality", README section 33.4
(`studio/Workspace.README.lua`), `docs/detail-notes/60-towers/deploy.md` (the parts table and the turns).

## The problem and the outcome

The three Hanmadang towers are built as monoliths in one language (brief 60). Three builders build them in parallel:
b1 GUST, b3 NEEDLE, b2 SKY GATE. Everything they share (the look of every repeated piece, the tower's form, and the one
query other sections read about a tower's face) has one owner, this kit, so the three towers can't drift apart and no
section reads a tower two ways.

Acceptance:
- every piece in "Pieces" exists once, under `studio/context/seoul_towerkit_*.py`, each with its offline suite
  `studio/context/tests/seoul_towerkit_<piece>_test.py`;
- every named size and colour comes from Kit (values below); no literal in a tower module repeats one;
- the generic city facade (`SeoulTowersFacade.luau`, the city's lit panels) is untouched.

Non-goals: the towers themselves (each builder's), the interiors (items 16 and 17), MOONLIGHT's move (item 18).

## What the kit sits on

- A section emits rows through `seoul_rows.RowWriter` (`ctx.rows()`); geometry helpers `seoul_towers_rows` (`member`,
  `triangle`, `right_triangle`, `HouseIds`). Plan studs, z above the street.
- `seoul_towers.py` runs `MODULES`; one Persistent model per tower (`Needle`, `Gust`, `SkyGate`); models at most
  `CHUNK_CAP` 1,000 parts; part sizes 0.01 to 2,048. A tower with a module file builds through `seoul_towers_kit.py`.
- Sizes for Seoul live in Python dims modules; Python reads Kit by text (`seoul_stadium_checks.kit_number(table,
  name)`). Colours are `K:<Table>.<entry>` (Kit[table].Finish[entry]).
- CityLights (`studio/sky/client/CityLights.client.luau`) switches parts named `Lit` (`context_plan.CITY.panel`) under
  `Workspace.DalbitSeoul.Towers`, grouped in floor lines by their bottom (within `key_step` 0.1); about 30% of lines
  stay lit all day, the rest come on from dusk, every line by blue hour. An unnamed Glow part stays lit always.
- The stadium has no light stone: its outer wall is Oak, P:Fin bronze and P:Charcoal. The towers' palette is the layered
  one in "Kit values".

## Ownership

| Owner | What |
|---|---|
| b2 (kit) | every `seoul_towerkit_*` module; `seoul_towers_kit.py` (the glue that runs a tower module and publishes its show lines); the tower core's use of the kit's form (MODULES, footprints, joint, placement); `face_at` |
| b1 | `seoul_tower_gust.py`: GUST's spec (data) and its `add`, composing kit calls |
| b3 | `seoul_tower_needle.py`; the forks' and tie's landing on `face_at`; the roof's seats and edges; the collars' meeting with the drum |
| b2 | `seoul_tower_skygate.py`; the site's roads and paths |

A tower module holds only its numbers (from brief 60's items 6 to 8, 10, 13, 15) and the order of its calls. A
change to how a piece looks is a kit change, sent to b2.

## Pieces (modules and API)

All Python 3 stdlib, `--strict`-equivalent discipline (typed signatures, no magic strings: roles and names are
constants in `seoul_towerkit_values`). Every function writes through a `Sink` and returns what later calls need.

1. `seoul_towerkit_values`: Kit values (below) read once by `kit(name)` / `kit_int(name)` (through
   `kit_number("SeoulTowerKit", NAME)`); the finish keys; the piece names `PIECE_*`; the lattice `PATTERNS` (`bitsal`,
   `ajasal`, `tteulsal`, `x`); the tower keys; the face-query kinds (`EDGE_STONE | EDGE_BAND | EDGE_FIN | EDGE_COLLAR |
   EDGE_RECESS`); the cut kinds (`CUT_STONE`, `CUT_OPEN`); the show roles (`eave_line`, `chamfer_line`);
   `accent_metal(tower_key)`, `grade_z(tower_key)`; the CityLights panel name.
2. `seoul_towerkit_form`: the form.
   - `chamfered(centre, w, d, chamfer, turn_deg) -> Shape`: a rectangle with each corner cut by a leg of
     `chamfer * min(w, d)`, 8 points, edges alternating `main` and `chamfer`; `CHAMFER_OCTAGON = 1 / (2 + sqrt(2))` makes
     a square a regular octagon. `shape(points, kinds=None) -> Shape`: a plain outline.
   - `Block(bottom, top, z0, z1)` (a frustum between two outlines of the same vertex count) and `Form(blocks)`:
     `outlines_at(z)` (a list, SKY GATE's legs are two), `faces`, `top`; `Face` carries its bottom and top edges, heights,
     outward normal and kind; `face_span` and `edge_span` turn a world rectangle into a span along a face.
   - `place(ctx, form, bearing_deg, meets) -> Point2`: the tower against the drum on its bearing, the least distance
     where the meeting outlines clear the drum's outer line by SET (`MEETS_SHAFT` or `MEETS_COLLAR`; the collar meets the
     drum on all three towers). `bearing(ctx, tower_key, radius)` is the slid pad's bearing; `place_on_pad(ctx,
     tower_key, build_form, meets) -> (centre, bearing_deg)` is what tower modules call.
   - `checks(form)`: counter-clockwise, rising, same vertex count and kinds top and bottom, sizes in the part limits.
3. `seoul_towerkit_sink`: `Sink(rows, ids, parent_model, prefix, stream)`: chunked models of at most CHUNK_CAP,
   `meta(role, component)`, `box`/`wedge`/`cyl`/`member`/`triangle`/`right_triangle`, and `counts()` (parts per piece,
   the estimates); a `piece` outside `PIECES` raises.
4. `seoul_towerkit_eave`: the one eave law: `eave_ring(shape, z, h, proj, lift, run, tip, segs) -> list[EaveSegment]`: a
   band round a Shape or Outline that lifts by `lift` over the last `run` before each corner and projects `tip` further
   at the vertex, in `segs` straight segments per side of a corner (a chamfer face is the corner; reflex vertices stay
   level). The lift raises the whole slab at constant thickness: the outer face stays `h` tall from z + the lift, and
   the soffit rises from the wall line (at z) to the face's bottom, so a lifted corner's tip is `h` thick with its
   soffit at z + `lift`. `stone(sink, piece, seg, *, skin, finish, underside, meta, component, gaps, flags, breaks)` is
   the one writer that turns segments into parts (the band's, the collar's, the roof stone's); `soffit(seg)` (the
   underside's plane triangles), `split`, `eave_ease`, `slab_polygon`.
5. `seoul_towerkit_band`: `band_eave(shape, z)` is the band's eave ring with its level top at z, the one place its
   preset is read (the band, the collar's eave and the face query use it).
   `band(sink, shape, z, *, accent) -> BandOut(corners, eave_line)`: z is the band's top; the fascia (BAND_H tall,
   BAND_PROUD proud, finish BAND, soffit underside), a recessed brass line (BAND_LINE), the edge in the tower's accent
   metal on the lifted top, the warm Glow line under the soffit's outer edge, following its slope (steady), and the
   cool-white eave line returned as show nodes. `edge` and `chain` are the shared line writers.
6. `seoul_towerkit_cap`: `cap(sink, outer, inner, z, *, soffit=False, finish) -> list[int]`: the horizontal stone where
   a block steps in, a tier steps, or an opening shows an underside or reveal (CAP_T thick; the outlines need not nest);
   `pieces(outer, inner)` and `triangles(poly)` are pure.
7. `seoul_towerkit_bracket`: `bracket(sink, at, normal, top_z, *, width=PIER_W)` and `brackets(sink, piers, top_z)`: a
   dark bronze gongpo cluster (no wood) under a band, one over each pier; `layout(width)` is pure.
8. `seoul_towerkit_lattice`: pure, `bars(pattern, w, h) -> list[Segment2]`: the bar centrelines of a slot's screen, clipped
   to a w by h panel, repeating every LATTICE_CELL and centred on the panel. Patterns: `bitsal` (GUST, crossing
   diagonals), `ajasal` (NEEDLE, the 亞 motif), `tteulsal` (SKY GATE, the open square grid) and `x` (one X per panel,
   corner to corner, whatever its size). A bar along an edge the frame covers, or a piece under MIN_SIZE, is dropped;
   an unknown pattern or a non-positive side raises ValueError. The skin builds the bars, with the one frame, bar
   section and glow every pattern shares (item 9).
9. `seoul_towerkit_skin`: `skin(sink, face, z0, z1, *, pattern, joint_pitch, graded=False, cuts=(), screens=(),
   pier_finish=STONE) -> SkinOut(piers, slots, chamfer_line)`: stone piers and slots on one span of a face. The slots
   and piers come from `seoul_towerkit_rhythm` (slots at SLOT_W, piers PIER_SLOTS times wider, centred on the face,
   the remainder in the end piers), the same rule `face.slots_at` reads. Each slot has its glass GLASS_SET back, the
   bronze screen frame SCREEN_SET behind it, the lattice, glow panels split every NIGHT_PANEL_H and named `Lit`
   (NIGHT_DARK_SHARE of slots built dark, seeded per tower), and a dark back; its own stone head and sill close the
   pocket. The piers are `pier_finish` courses with a recessed panel joint at each multiple of the caller's
   `joint_pitch`, and a reveal plate on each side facing a slot; `graded` makes the reveals BAND and changes nothing
   else. `screens`: `ScreenZone(z0, z1, pattern, role, glass_set=None, keep_every=1, opening=None)` swaps the
   slots' screen between its heights (pattern None is the frame alone; the glass sits `glass_set` back, a step plate
   closing the pocket where the depth changes) and, with `keep_every` above 1, keeps the piers
   `rhythm.kept_piers` names and leaves the others out over its opening, so the slots either side merge into one
   there. `cuts`: `spec.Cut` rectangles on the face. A `CUT_STONE` cut snaps outward to whole piers and stops every
   slot it overlaps with stone (collar, truss holes, shoes). A `CUT_OPEN` cut snaps outward to whole slots and
   piers and builds nothing inside; its stone reveals line the jambs, with a head over it and a sill under it
   unless its foot is the span's foot. A cut may not overlap a zone in z. `joint_count(face, z0, z1, pitch, *,
   cuts=(), screens=()) -> int` counts the joint strips `skin` would write, writing nothing. `Pier` and `Slot`
   describe what was built (a slot a cut or zone line crosses is two or more `Slot`s). A `chamfer` face is solid
   stone with the cool-white chamfer line as `chamfer_line` nodes (item 14).
10. `seoul_towerkit_face`: the one query other sections read:
    - `face_at(ctx, tower_key, z, *, cuts=True) -> FaceSection(outlines, edges)`: the outermost built stone at z (collar
      where it is, else piers, bands, fins), not necessarily convex; each edge `FaceEdge(a, b, normal, kind, depth)`,
      kind one of `EDGE_KINDS`, depth `GLASS_SET` for a slot's recess, `SLOT_RECESS` for an open cut's, 0 otherwise;
      valid from 0 to the top. `cuts=False` (placement) reads the tower's `base_spec`, so an exporter never re-enters
      `spec`.
    - `solid_distance(ctx, tower_key, p, *, cuts=True) -> float`: signed distance from `(x, y, z)` to the built stone
      (negative inside); `section_distance(section, p)` is the pure form.
    - `face_section(spec, z)`, `slots_at`, `cuts_on`, `span_at`, `open_span`, `load_spec`, `tower_spec`: the skin places
      its piers through `slots_at`, so the query and the build can't disagree.
11. `seoul_towerkit_seal` and `seoul_towerkit_glyphs`: `seal(sink, centre, normal, name_key, *, accent) -> list[int]`:
    the SEAL_SIZE red block, the name's square seal-script Hangul strokes (TowerSealStroke) proud of it, the frame in the
    tower's accent metal, steady, inside the display margin; glyph grids for 바람, 바늘, 하늘문 read left to right.
12. `seoul_towerkit_fin`: `fin(sink, face, z0, z1, thick, proj0, proj1) -> FinOut`: a stone buttress on a face's middle,
    tapering in projection (NEEDLE, item 7); `FinOut.proj_at(z)` and `footprint(z)`. `pilaster(sink, face, envelope, z0,
    z1) -> PilasterOut`: a plumb stone pilaster housing a rig column (PILASTER_COVER round it, capped by `cap`), and
    `pilaster_plan(...)`, the same outline, top and cut without writing parts, for a tower's spec.
13. `seoul_towerkit_roofstone`: `roof_stone(sink, shape, z, *, accent, wraps=(), proj=None) -> RoofStoneOut(parts, run,
    corners, eave_line)`: the pagoda roof stone (eave preset ROOF_*), wrapping fins' footprints.
14. `seoul_towerkit_crown`: `tier(sink, centre, w, z0, z1, *, accent, turn_deg=0.0) -> TierOut` (an octagon block with
    its roof stone) and `finial(sink, centre, d, z0, z1, ring_d, *, accent, turn_deg=0.0)` (bronze, with an accent ring,
    item 7); `octagon` is the prism.
15. `seoul_towerkit_collar`: `collar(sink, outline, z0, z1, *, accent, holes=(), openings=(), wraps=(), deck_holes=())
    -> CollarOut(parts, outline, eave_lines)`: COLLAR_PROUD stone ring from the street to the drum's top (67) with an
    eave of lifted corners, the X lattice on it, holes with surrounds for the rig, and openings (b3's quads, `Cut`s or
    rectangles); `outer_outline(outline, wraps)`.
16. `seoul_towerkit_junction`: MOONLIGHT's full storey inside GUST's block 4, one structural unit with it: its slabs
    and its slab-edge spandrels only, with block 4's skin built by the tower. `levels(z0) -> Levels(floor, main,
    ceiling)` gives MOONLIGHT's three slabs for a storey from z0; `opening(z0) -> (o0, o1)` is the floor deck's top to
    the ceiling deck's bottom; `zone(z0, z1, pattern, role, keep_every) -> ScreenZone` is the storey's screen zone
    for the skin, which keeps every `keep_every`-th pier through the storey and glazes the symmetric openings flush
    behind the spandrels. `junction(sink, outline, z0, z1, *, slots=()) -> JunctionOut(slab_line, levels, spandrels,
    parts)` builds the three slabs inset behind the skin and a SLAB_EDGE spandrel at each level across each slot
    opening passed (the skin's `SkinOut.slots` on block 4's faces); a clockwise outline or a storey that isn't
    MOONLIGHT's raises ValueError.
17. `seoul_towerkit_show`: `show(sink, runs, lines, outline)` and `show_line(sink, runs, role, polyline)` on
    `seoul_towers_lines`' Runs API through `ShowRuns`: the eave and chamfer lines as show runs of cold cyan (item 14),
    each one run with its own model, run ids `house.<TowerKey>.<role>.NNN`; `Node = (point, normal)`; `corner_trim`.
18. `seoul_towerkit_rhythm`: the one pier and slot rule the skin builds by and the face query reads: `PIER_W`, `PITCH`,
    `slots(face_len)`, `end_pier(face_len)`, `kept_piers(count, keep_every)` (which piers stand through a zone that keeps
    every n-th: 2,3,2 on 7 slots, 2,1,2 on 5).
19. `seoul_towerkit_spec`: what a tower module declares: `TowerSpec(key, form, bands, pattern, collar, proud, cuts=(),
    zones=())`, `Zone(z0, z1, keep_every)`, `Proud(kind, z0, z1, outlines)`, `Cut(a, b, z0, z1, kind=CUT_STONE)`. A tower
    module exposes `spec(ctx)` and may expose `base_spec(ctx)` (no exported cuts).
20. `seoul_towerkit_prism`: a convex plan prism cut by convex regions and written as level slabs: `Solid`, `Region`,
    `clip(solids, regions, only=None)`, `write(sink, piece, solid)`, `ccw`, `overlaps`, `width` (the collar's stone).
21. `seoul_towerkit_planter`: `planter(sink, outline, z, *, depth) -> list[int]`: a planted bed on a stone ledge (stone,
    lawn, shrubs), for SKY GATE's ledge and the terrace on a collar's top.
22. `seoul_towerkit_stair`: `stair(sink, foot, heading_deg, top_z, *, width, landing=None) -> StairOut`: the open
    stair, two equal flights about a stone spine and a mid landing, bronze stringers, a glass and brass guard;
    `layout(...)` is the same plan without parts, `risers_for(rise)`, `plan_size(rise, width)`.
23. `seoul_towerkit_sample`: scratch generators for look checks, run through `seoul_scratch.py` into a test place only
    (`seals(ctx, writer)`: the three seals side by side); no section or build reads it.
24. `seoul_towers_kit` (the glue, not a piece): `MODULES`, `is_kit`, `spec(ctx, key)`, `build(ctx, rows, ids, record,
    ts)` runs a tower module's `add(ctx, rows, ids, parent_model, stream) -> AddOut(counts, eave_lines, chamfer_lines)`
    and publishes its show lines; a tower module also exposes `RUN_COUNTS {eave_line, chamfer_line}`.

Composition, for a tower module: `form = Form([...])`; `centre = place_on_pad(...)`; per block `skin` each face between
its bands, `band` and `brackets` at each band, `cap` at each step; then the tower's own pieces (fins, pilasters, roof
stones, crown, legs, junction), the collar, the seal; the show lines from the returned polylines through `show`.

## Kit values (`Kit.SeoulTowerKit`, studs, flat; read only by the Python generators)

Each name is defined once in Kit (`studio/build/Kit.luau`) and read through `seoul_towerkit_values`.

| Name | Value | Meaning |
|---|---|---|
| GLASS_SET, SCREEN_SET | 8, 3 | the glass behind the pier face; the screen behind the glass |
| PIER_SLOTS, SLOT_W | 2, 14 | a pier is two slots wide; a slot's width |
| LATTICE_CELL, FRAME_W | 12, 1.5 | the pattern's repeat; the screen's frame |
| NIGHT_PANEL_H, NIGHT_DARK_SHARE | 40, 0.15 | glow panel height (floor lines); the share of slots built dark |
| BAND_H, BAND_PROUD | 30, 7 | the band's height and projection |
| BAND_LIFT, BAND_LIFT_RUN, BAND_TIP | 25, 120, 15 | a band corner's lift, its run, its extra projection at the vertex |
| EAVE_SEGS | 5 | segments per side of a corner |
| EDGE_BRONZE_H, EDGE_BRONZE_D | 2, 1 | the accent-metal edge on the lifted top |
| BAND_LINE_H, BAND_LINE_SET | 1, 0.5 | the band's recessed brass line: height, depth |
| CAP_T | 4 | a cap stone's thickness |
| BRACKET_TIERS, BRACKET_STEP, BRACKET_TIER_H | 3, 2, 6 | stepped arms per bracket set |
| SEAL_SIZE, SEAL_DEPTH, SEAL_RELIEF, SEAL_FRAME_W | 80, 4, 0.5, 2 | the seal block and its relief |
| ROOF_STONE_T, ROOF_STONE_PROJ | 30, 60 | item 7 |
| ROOF_LIFT, ROOF_LIFT_RUN, ROOF_TIP | 40, 150, 25 | item 7 |
| CROWN_ROOF_PROJ, FINIAL_RING_H | 40, 10 | a crown tier's roof projection; the finial ring's height |
| PILASTER_COVER | 2 | stone round a housed rig column (at least `Kit.Detail.COPLANAR_SET`) |
| COLLAR_PROUD | 25 | item 13 |
| SHRUBS, SHRUB_W, SHRUB_H | 3, 2, 3 | a planter's shrubs per row, side, height |
| SHOW_EAVE_ON, SHOW_CHAMFER_ON | 1, 1 | the cool line on every band and roof stone eave; up every chamfer face |
| JOINT_PITCH, JOINT_PITCH_WIDE, JOINT_CAP | 40, 80, 3000 | recessed panel joints every pitch; the wide pitch past the cap |
| JOINT_H, JOINT_D | 0.4, 0.3 | a panel joint's height and depth |
| GRADE_Z_GUST, GRADE_Z_NEEDLE, GRADE_Z_SKYGATE | 1988, 2250, 1700 | where each tower's top segment starts (height grading) |

Shared by meaning, read from their owners rather than restated: `LATTICE_BAR` (the stadium's louvre blade,
`seoul_stadium_wall_dims.LOUVRE_T`), the cool line's section (`seoul_stadium_wall_lines.LINE_W` / `LINE_T`), the warm
line (`seoul_roof_dims.EDGE_LIGHT_W` / `EDGE_LIGHT_T`), the planter's height (`Plan.BALUSTRADE_H`) and lawn inset.

Finishes (`Kit.SeoulTowers.Finish`; built-in materials; the layered palette):

| Entry | Material, colour | Where |
|---|---|---|
| TowerPlinth | Marble 196,190,178, Reflectance 0.05 | the base and collar, 0 to 67 |
| TowerStone | Granite 214,208,196 | the main piers |
| TowerFin | Limestone 226,220,208 | fins, pilasters, SKY GATE's legs and lintel faces |
| TowerBand | Metal 46,48,54 | bands, eaves, roof stones, crown roofs; the top segment's pier returns |
| TowerBronze | Metal 78,56,36 | brackets, lattice frames |
| TowerGlass | Glass 40,44,50, the house glass transparency | the slot glass |
| TowerSoffit | Concrete 170,168,162 | undersides, soffits, service faces |
| TowerJoint | SmoothPlastic 150,145,135 | the pier faces' panel joints |
| TowerAccentMetalGust, ...Needle, ...SkyGate | Metal 150,156,164 (titanium); 110,78,46 (dark bronze); 176,140,72 (brass) | each tower's eave lip, seal frame, finial ring |
| TowerGlow | `Kit.Palette.Glow` | the lit lattice screens, the warm line under a band |
| TowerSeal | Neon 255,40,50 | the seal block |
| TowerSealStroke | Neon 150,150,146 | the seal's strokes (soft, so the glow fills no gap) |
| TowerAccent | Neon 80,230,255 | the cold cyan show lines on eaves and chamfers |
| TowerWhite | Neon 236,244,255 | the towers' existing white |

The band's brass line is `P:Brass`; a dark slot's screen `P:Hood`; planter lawn and shrubs `P:Lawn` and `P:Foliage`.

## Settled

1. Tower stone: the layered palette above replaces the single stone (brief 60, "The layered material palette").
2. Band colour: `TowerBand`, the dark giwa metal, with a recessed brass line on the fascia.
3. Bronze: `TowerBronze` for brackets and frames; each tower's eave lip, seal frame and finial ring are its accent metal.
4. Seal red: `TowerSeal` Neon 255,40,50 (the user's swatch), strokes `TowerSealStroke`, steady.
5. Density: SLOT_W 14 and LATTICE_CELL 12 (the director's call).
6. Sample spacing: moot; the sample bay was dropped.
7. Collar top: 67, the drum's top (the user).
8. Show roles: `eave_line` and `chamfer_line`, added once for all three towers through `seoul_towers_kit.tower_runs`.
9. Meeting the drum: the collar meets the drum on all three towers (the director's call).
10. Core ownership: b2 owns the switch of the towers' core to the kit's form (`seoul_towers_kit.py`).

## Sample bay

Dropped (brief 60, "Expedite again"): the user chose the colours from a swatch and judges the whole towers from their
captures. `seoul_towerkit_sample` keeps a seal-only scratch generator for a test place.

## Budget

The parts per tower and per piece are in `docs/detail-notes/60-towers/deploy.md`'s parts table; a piece's count comes from
`Sink.counts()`.
