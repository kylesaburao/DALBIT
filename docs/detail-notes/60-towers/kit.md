# Brief 60: the shared tower kit (contract draft, b2)

Status: **draft for agreement** (b2, 2026-11-10). It becomes the contract once the director has answered the
questions at the end. It is a planning record: it authorizes no code by itself. Code starts on the director's go,
in b2's worktree `k-bbq-roblox-b2-60kit` (branch `b2-60-kit`).

Read first: `docs/prompts/60-tower-redesign.md` (the spec; items cited as "item N"), `docs/ops/massing.md`,
`docs/ops/rules.md` "Code quality", README section 33.4 (`studio/Workspace.README.lua`).

Handoff workflow: not offered; assessed unnecessary (the builder's area file `docs/builders/b2.md` is this project's
required continuation record for the kit).

## The problem and the outcome

The three Hanmadang towers are rebuilt as stone monoliths in one language (brief 60). Three builders build them in
parallel: b1 GUST, b3 NEEDLE, b2 SKY GATE. Everything they share (the look of every repeated piece, the tower's
form, and the one query other sections read about a tower's face) has one owner, this kit, so the three towers
can't drift apart and no section reads a tower two ways.

Acceptance:
- every piece in "Pieces" exists once, under `studio/context/seoul_towerkit_*.py`, each with its offline suite
  `studio/context/tests/seoul_towerkit_<piece>_test.py`;
- every named size and colour comes from Kit (values below); no literal in a tower module repeats one;
- the sample bay, built in TestPlace2 from the kit, is captured and accepted by the user (brief 60, "The order" 1);
- the generic city facade (`SeoulTowersFacade.luau`, the city's lit panels) is untouched.

Non-goals: the towers themselves (each builder's), the interiors (items 16 and 17), MOONLIGHT's move (item 18).

## What exists today (main 34bdb05f; read-only survey, b2 and b3)

- A section emits rows through `seoul_rows.RowWriter` (`ctx.rows()`); geometry helpers `seoul_towers_rows`
  (`member`, `triangle`, `right_triangle`, `HouseIds`). Plan studs, z above the street; archive metres x 1 / 0.3.
- `seoul_towers.py` runs `MODULES` (each with `add` and `checks`); one Persistent model per tower (`Needle`, `Gust`,
  `SkyGate`); models at most `CHUNK_CAP` 1,000 parts; part sizes 0.01 to 2,048.
- The form today is `seoul_towers_loft` (convex rings, at most 5 degrees of twist a section, `design_centre`'s search
  stops at the pad's archive spot). It can't express GUST's 30 degree block turns, NEEDLE's fins or SKY GATE's two
  legs.
- Other sections read a tower's face through `seoul_towers_roof_seat.face_band` (`outline_at`, `edges_at`), which
  refuses z under LOBBY_TOP 40; the tie also runs `seoul_towers_facade_recess` on a scratch writer.
- Sizes for Seoul live in Python dims modules; Python reads Kit by text (`seoul_stadium_checks.kit_number(table,
  name)`, precedent `seoul_below_kit`). Colours are `K:<Table>.<entry>` (Kit[table].Finish[entry]).
- CityLights (`studio/sky/client/CityLights.client.luau`) switches parts named `Lit` (`context_plan.CITY.panel`) under
  `Workspace.DalbitSeoul.Towers`, grouped in floor lines by their bottom (within `key_step` 0.1); about 30% of lines
  stay lit all day, the rest come on from dusk, every line by blue hour. An unnamed Glow part stays lit always.
- The stadium as built has no light stone: its outer wall is Oak, P:Fin bronze and P:Charcoal, its band a 3-stud white
  show strip on a Charcoal carrier. The drum's top is 67 studs (ring beam 55 to 67); 129.5 is the roof's mouth crown.

## Ownership

| Owner | What |
|---|---|
| b2 (kit) | every `seoul_towerkit_*` module; the switch of `seoul_towers.py`'s core (MODULES, footprints, joint, placement, the loft checks) from the loft to the kit's form, done once; `face_band` retired in favour of `face_at` |
| b1 | `seoul_tower_gust.py`: GUST's spec (data) and its `add`, composing kit calls |
| b3 | `seoul_tower_needle.py`; the forks' and tie's re-landing on `face_at`; the collars' meeting with the drum |
| b2 | `seoul_tower_skygate.py`; the roof seat and tower edges on `face_at`; the site's roads and paths |

A tower module holds only its numbers (from brief 60's items 6 to 8, 10, 13, 15) and the order of its calls. A
change to how a piece looks is a kit change, sent to b2.

## Pieces (modules and API)

All Python 3 stdlib, `--strict`-equivalent discipline (typed signatures, no magic strings: roles and names are
constants in `seoul_towerkit_values`). Every function writes through a `Sink` and returns what later calls need.

1. `seoul_towerkit_values`: Kit values (below) read once by `kit_number("SeoulTowerKit", NAME)`; finish keys; role
   names; the CityLights panel name from `context_plan.CITY["panel"]`.
2. `seoul_towerkit_form`: the form.
   - `chamfered(centre, w, d, chamfer, turn_deg) -> Outline` (CCW plan points; `chamfer` is the cut's leg as a share
     of the shorter side, so 0.293 makes a square a regular octagon; to be confirmed against the massing, below).
   - `Block(bottom: Outline, top: Outline, z0, z1)`: a frustum, same vertex count; a prism when equal.
   - `Form(blocks)`: `outlines_at(z) -> list[Outline]` (a list: SKY GATE's legs are two), `faces(block) ->
     list[Face]` (`Face`: bottom a, b; top a, b; z0, z1; outward normal; kind `main` or `chamfer`), `top`.
   - `place(ctx, form, bearing) -> centre`: the tower against the drum on its bearing (replaces `design_centre` for the
     three towers; whether the shaft or the collar meets the drum is question 9).
   - `checks(form)`: closed, CCW, blocks rising and touching, sizes in the part limits.
3. `seoul_towerkit_sink`: `Sink(rows, ids, parent_model, prefix)`: chunked models of at most CHUNK_CAP, `meta(role)`,
   and a part count per piece (the estimates).
4. `seoul_towerkit_eave`: the one eave law: `eave_ring(outline, z, h, proj, lift, run, tip, segs) -> list[Segment]`:
   a band round an outline that lifts by `lift` over the last `run` before each corner and projects `tip` further at
   the vertex, in `segs` short straight segments per side of a corner (the director's call: a real curve, not a
   facet). The band and the roof stone are two presets of it.
5. `seoul_towerkit_band`: `band(sink, outline, z) -> BandOut(corners, eave_line)`: the fascia (BAND_H tall,
   BAND_PROUD proud, the band colour), the bronze edge on the lifted top, the warm Glow line under it (steady), and the
   cool-white eave line as a polyline for the show (item 14).
6. `seoul_towerkit_cap`: `cap(sink, outer: Outline, inner: Outline | None, z, *, soffit=False)`: the horizontal stone
   where a block steps in (GUST's turns, SKY GATE's setback), a tier steps (NEEDLE), or an opening shows an underside
   or reveal (SKY GATE's lintel and legs).
7. `seoul_towerkit_bracket`: `bracket(sink, at, normal, top_z)` and `brackets(sink, piers, top_z)`: an oak and bronze
   gongpo cluster under a band, one over each pier (item 9).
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
10. `seoul_towerkit_face`: the one query other sections read (b3's signature):
    - `face_at(ctx, tower_key, z) -> FaceSection(outlines, edges)`: the outermost built stone at z (collar where it is,
      else piers, bands, fins), not necessarily convex; each edge `(a, b, normal, kind, depth)`, kind `stone | band |
      fin | collar | recess`, depth 0 for stone, how far the glass or lattice lies behind for a recess, negative for a
      proud trim; valid from 0 to the top.
    - `solid_distance(ctx, tower_key, p) -> float`: signed distance from a point to the built stone (negative inside).
    - The skin places its piers through the same function, so the query and the build can't disagree.
11. `seoul_towerkit_seal` and `seoul_towerkit_glyphs`: `seal(sink, centre, normal, name_key)`: the SEAL_SIZE red block,
    the name's square seal-script Hangul strokes as white bars inset in it (the director's call), steady, inside the
    display margin (rules.md "Screen UI" spacing); glyph grids for 바람, 바늘, 하늘문.
12. `seoul_towerkit_fin`: `fin(sink, face, z0, z1, thick, proj0, proj1)`: a stone buttress on a face's middle,
    tapering in projection (NEEDLE, item 7).
13. `seoul_towerkit_roofstone`: `roof_stone(sink, outline, z, *, wraps=())`: the pagoda roof stone (eave preset), wrapping
    fins' footprints (item 7).
14. `seoul_towerkit_crown`: `tier(sink, centre, w, z0, z1)` (octagon block with its roof stone) and `finial(sink,
    centre, d, z0, z1, ring_d)` (bronze, item 7).
15. `seoul_towerkit_collar`: `collar(sink, outline, z0, z1, *, holes=()) -> CollarOut`: COLLAR_PROUD stone ring with eave
    corners, the X-lattice inside it, holes with steel collars for the rig's trusses (item 13).
16. `seoul_towerkit_junction`: MOONLIGHT's full storey inside GUST's block 4, one structural unit with it: its slabs
    and its slab-edge spandrels only, with block 4's skin built by the tower. `levels(z0) -> Levels(floor, main,
    ceiling)` gives MOONLIGHT's three slabs for a storey from z0; `opening(z0) -> (o0, o1)` is the floor deck's top to
    the ceiling deck's bottom; `zone(z0, z1, pattern, role, keep_every) -> ScreenZone` is the storey's screen zone
    for the skin, which keeps every `keep_every`-th pier through the storey and glazes the symmetric openings flush
    behind the spandrels. `junction(sink, outline, z0, z1, *, slots=()) -> JunctionOut(slab_line, levels, spandrels,
    parts)` builds the three slabs inset behind the skin and a SLAB_EDGE spandrel at each level across each slot
    opening passed (the skin's `SkinOut.slots` on block 4's faces); a clockwise outline or a storey that isn't
    MOONLIGHT's raises ValueError.
17. `seoul_towerkit_show`: `show_line(sink, runs, role, polyline)` on `seoul_towers_lines`' Runs API: the eave and
    chamfer lines as show runs (item 14; question 8).

Composition, for a tower module: `form = Form([...])`; `centre = place(...)`; per block `skin` each face between its
bands, `band` and `brackets` at each band, `cap` at each step; then the tower's own pieces (fins, roof stones, crown,
legs, junction), the collar, the seal; the show lines from the returned polylines.

## Kit values (`Kit.SeoulTowerKit`, studs, flat; read only by the Python generators, so they merge with the kit)

From the user (brief 60) or the accepted massing:

| Name | Value | Source |
|---|---|---|
| GLASS_SET | 8 | item 11 |
| PIER_SLOTS | 2 | item 11 (piers twice the slots) |
| SEAL_SIZE | 80 | item 10 |
| COLLAR_PROUD | 25 | item 13 |
| ROOF_STONE_T, ROOF_STONE_PROJ | 30, 60 | item 7 |
| ROOF_LIFT, ROOF_LIFT_RUN, ROOF_TIP | 40, 150, 25 | item 7 |
| CROWN_ROOF_PROJ | 40 | item 7 |
| BAND_H, BAND_PROUD | 30, 7 | the accepted massing (`docs/ops/massing.md`) |

Proposed by b2 (question 5 for the densities):

| Name | Value | Why |
|---|---|---|
| SLOT_W | 14 | pier 28, pitch 42: slots read as slots from the plaza at a third glass; see the budget |
| LATTICE_CELL | 12 | the pattern's repeat; fewer, bolder bars read from afar |
| LATTICE_BAR | 1.2 | the stadium's louvre thickness (`seoul_stadium_wall_dims.LOUVRE_T`), read from there, not restated |
| SCREEN_SET | 3 | the screen behind the glass line (the director's call) |
| FRAME_W | 1.5 | the screen's bronze frame |
| NIGHT_PANEL_H | 40 | three 4 m storeys: the screens light by the city's floor lines in this step |
| NIGHT_DARK_SHARE | 0.15 | "most slots warm, a few dark" (item 11) |
| BAND_LIFT, BAND_LIFT_RUN, BAND_TIP | 25, 120, 15 | the accepted massing K's band corners |
| EAVE_SEGS | 5 | segments per side of a corner |
| EDGE_BRONZE_H, EDGE_BRONZE_D | 2, 1 | the bronze edge on the lifted top |
| BRACKET_TIERS, BRACKET_STEP, BRACKET_TIER_H | 3, 2, 6 | three stepped arms reaching the band's proud face |
| SEAL_DEPTH, SEAL_RELIEF, SEAL_FRAME_W | 4, 0.5, 2 | the block proud of the stone; the strokes and frame proud of the red; the frame's width (the stroke width follows each name's glyph grid) |

Shared by meaning, read from their owners rather than restated: the cool-white line section (the stadium wall's
`LINE_W` / `LINE_T`), the warm line (`seoul_roof_dims.EDGE_LIGHT`), the collar's X member (the forks' oak branch
section) and its spacing (the drum's 26-stud pier rhythm).

Finishes: question 1 to 4.

## Sample bay (TestPlace2)

A Model under `Workspace.DalbitSeoul.Towers` (so CityLights switches its screens), on clear ground away from the towers,
built by `SeoulRows.build` from a scratch run of the kit (no section change, nothing in SeoulPlan). Content: one corner of
GUST's block 1 (the 15% chamfer, about 4 pitches of each face either side), two bands high at the spacing question 6
settles, brackets under both bands, the eave curve at the corner, three adjacent slots in each of the three patterns, a
seal on one face, a cap where the upper band steps. Captures (`docs/60-captures/`, local): the arrival's eye level,
close up, and one dusk view (one Play run with the SkySync cue). Then per-piece part counts from the Sink, scaled to
each tower.

## Budget (rough, from brief 60's numbers; the sample bay measures it)

Headroom: the place cap of about 500,000 less the live 396,402, plus whatever today's tower shells free (their
lobbies, rings, lifts and sky floors stay). The skins dominate. Skin parts (lattice, glow panels, glass, frames, piers) for
all three towers:

| SLOT_W (pitch) | LATTICE_CELL 8 | 12 | 16 |
|---|---|---|---|
| 10 (30) | 84,000 | 60,000 | 48,000 |
| 14 (42) | 60,000 | 43,000 | 34,000 |
| 18 (54) | 46,000 | 33,000 | 26,000 |

At 14 and 12: GUST about 19,000, NEEDLE 8,000, SKY GATE 15,000, plus bands, brackets, caps, collars and crowns.

## Questions for the director (each with b2's recommendation)

1. **Tower stone.** The stadium has no light stone to go "one shade deeper" from; the accepted massing used
   214,196,164. Recommend a new `Kit.SeoulTowers.Finish.Stone` = Limestone 196,178,148 (the massing's stone one shade
   deeper). Alternative: `P:Stone@-18` (196,186,168, greyer), no new entry.
2. **Band colour** ("the stadium's band colour"). As built the stadium's band is a white strip on a P:Charcoal carrier;
   the massing's band was 110,90,68. Options: (a) P:Charcoal, as built, with the white eave line; (b) the massing's
   brown, which is a third new colour (nearest existing P:Walnut 104,74,52, a wood). Recommend (a): it is the
   stadium's real band and adds no colour.
3. **Bronze.** Recommend P:Fin (92,84,74), the stadium's dark bronze, over the massing's warmer 90,61,34 (a new colour).
4. **Seal red.** Recommend `Kit.SeoulTowers.Finish.Seal` = Neon 150,30,18: a low-value Neon (as P:Glow) that reads as a
   lit deep vermilion without blooming; strokes in `K:SeoulTowers.TowerWhite`, steady (not a show run). P:SealRed
   (178,40,30, the scrolls') stays theirs.
5. **Density.** Recommend SLOT_W 14 and LATTICE_CELL 12 (about 43,000 skin parts for the three).
6. **Sample spacing.** Recommend true spacing (bands at 680 and 1,340, GUST's blocks 1 and 2, without the turn), so
   the user judges the real slot proportion; the alternative, bands 150 apart, makes squat slots that no tower has.
7. **Collar top.** Brief 60 says "up to the drum's top band (about 130)"; the drum's top is 67 and 129.5 is the roof's
   mouth crown. To be checked (b3 has asked).
8. **Show roles.** The eave and chamfer lines are new roles in `seoul_show_runs.TOWER_RUNS` (s3's contract, validated
   exactly; the movement-data procedure applies). Recommend the kit adds them once for all three towers.
9. **Meeting the drum.** b3 found no room for a 25-proud collar on the drum side (the faces sit 0.02 off the drum's
   outer line). Whether the shaft or the collar meets the drum decides `place`; b3 has asked.
10. **Core ownership.** Recommend b2 does the switch of `seoul_towers.py`'s core to the kit's form once (above), so b1
    and b3 never edit it at the same time.
