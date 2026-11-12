# The Rust tower facades: plan (brief 64 items 17 to 24)

b6's plan for `tools/rs/seoul-facades`, the Rust generator of the Towers section's built parts (GUST, NEEDLE, SKY GATE).
It is a planning document: it authorizes no change by itself. The director reviews it, brings section 13's questions to
the user, and only then does b6 brief implementers, one package at a time (section 14). Handoff workflow: not offered;
assessed unnecessary (each package is briefed fresh by b6 from this file, and b6's area file
`docs/builders/b6-rust-facades.md` is the continuation record).

Baseline: main 5edb17df0. The spec is the revised study `docs/detail-notes/64/facade-3d.html` at eeda0bd9d (sha256
9f20ee01b690bd9960dbb43ab03876ed846f279a8a53bf15f8f33836a5a491c4; brief 64 item 23), with item 24's ring route. Where
this plan's text and items 21 to 24 differ, the items govern. Line numbers below are to the earlier 34a610342; function
names are the durable reference.

## 0. Sources and authority

Read before a package:
- Brief 64 (`docs/prompts/64-tower-facades.md`), items 1 to 20. Items 18 to 20 govern: the study's geometry is the spec
  (18), palette 01 Moonlit Seoul (19), and **the study is the floor, not the ceiling** (20): every piece the study draws
  has a game counterpart at its place and size; detail the study only stands in for becomes real game objects; the
  ground level below the study's 130-stud collar is designed here; only each tower's site position and turn come from
  the plan; conflicts with the place go to the user.
- The spec file (above) and its `#export` (headless `--dump-dom` writes `<script type="application/json"
  id="export-gust|needle|gate">`): the oracle.
- `docs/detail-notes/64/colour-handoff.md` palette 01 (item 19).
- Brief 60 (`docs/prompts/60-tower-redesign.md`): the user's earlier answers on lobbies, lifts, seals, the collar and
  the drum, "NEEDLE through the stadium roof" (no tower part enters the stadium).
- `docs/ops/rules.md` "Building in the place", "Construction architecture", "Computed-result cache", "Tooling is Rust",
  "Code quality", "Materials and geometry", "Play and players" (the part cap).
- `docs/detail-notes/62/rust-roof.md` (the crate pattern, the keep-out table, the Roof's peer reads).
- Crates on main after b5's landing of `b5r-62-seoul` (5f8f044cb or later): `seoul-core`, `seoul-towers`,
  `seoul-towerkit`, `keepout`, `graph`, `checks`, `luaupage`, `kit`, `cache`, `spatial`, `geom`, `poly`.

Where the brief and the study disagree with today's place, the study wins (the user: "I am approving the artifact
design, not an adaptation of the design onto existing constraints"), except where it can't be built as drawn; each
such case is in section 13 for the user. Facts below marked *measured* came from b6's helpers' runs (the commands are
given); the rest are read from the files named.

## 1. Purpose and acceptance

- **Purpose:** replace today's Towers section (85,349 parts, 13 pages `studio/context/SeoulPlanTowers.luau` and
  `SeoulPlanTowers1..12.luau`) whole with the study's three towers, written by Rust, plus the game detail and ground
  level of sections 6 and 8.
- **Acceptance:**
  1. **Port parity:** stage 1 (section 3) reproduces each tower's export: per material key, the same box count, triangle
     count and blob count; every sampled record within 1e-4 (the export rounds to 4 decimals); each tower's seedStart and
     seedEnd match.
  2. **Total map:** stage 2's map report accounts for every study piece: lowered to rows, replaced by a named game object
     (section 6), cut by a named keep-out (section 9), or a listed conflict (section 13). None is dropped silently.
  3. **Zero blocking FAILs** in the Towers checks (section 9), including `towers.clear-stadium-envelope`.
  4. **Cold and warm `--check` byte-identical** (brief 62 rule 6) and the element diff report against the committed Python
     pages reviewed by the director.
  5. **The look:** captures from the study's named views beside the study's same views (rules.md "Building in the
     place"), every visible difference listed; in a test place the director arranges.
  6. The part count per tower (section 11) brought to the user before the build (call 6).

## 2. The study as written (copied facts)

- **Frame:** studs; three.js right-handed, +y up; each tower's axis at x = z = 0, street at y = 0; floor F = 14. Each
  export's `meta.front`: GUST's +z is the first block's 560 face, each block above turning a further 30 degrees; NEEDLE's
  +z is the arrival face, with the 2,600 fin and the seal; SKY GATE's opening runs along z, the legs at +-x, the Sky
  Garden deck (plan west) and the painting's top facing +z.
- **RNG:** `seed = (seed * 1664525 + 1013904223) >>> 0; rnd() = seed / 2^32`, start 20261111, one global sequence:
  the three lit-room textures draw first (296,956 draws), then generic (0), gate, gust, needle. Tower start seeds: gate
  649874963, gust 431611041, needle 2341860477; end 2221203173. Rust: `s = s.wrapping_mul(1664525).wrapping_add(1013904223);
  s as f64 / 4294967296.0`, exact.
- **Draw sites in order** (each must be kept, short-circuits included): `prism` on `'glass'` draws 4 per side face
  (lines 182-183: the texture pick, `uo`, `us`, `vo`), `loggia` 1 per floor, `plantTerrace` 2 per try plus 1 per tree,
  GUST's hanji (`rnd() < 0.7`), its blank or loggia bays (`r[1]-r[0] > 130 && rnd() < 0.38`, then `bwid`, then
  `rnd() < 0.5`), blade spacing (`floor(rnd()*4)`), NEEDLE's hanji and fine verticals (`fk in FD` memo:
  `rnd() < 0.22 ? [1,1.5][floor(rnd()*2)] : 0`), GATE's terrace trees, double frames (`... && rnd() < 0.17`), the
  infill choice (`!== (rnd() < 0.27)`), hanji `0.5`, blank `rnd() < s.blank`, loggia `rnd() < s.log`, and litTexture's
  row and cell draws.
- **Primitives:** boxes (a three r128 Matrix4, column-major, of a unit cube: `boxW` and `fbox`, which composes
  `T(u,y,d)·[Rx(pitch)]·[Rz(lean)]·[Ry(yaw)]·S(w,h,t)` on the face basis, a zero angle skipping its factor); triangles
  (`quad` pushes p0,p1,p2,p0,p2,p3 with one normal; `prism` sides and fan caps, caps being quads with a repeated
  vertex so one of each pair is zero-area; `ring` tubes of a 4-point profile along a polygon's edges with mitred ends and
  quadratic corner lifts); blobs (an icosahedron scaled by sx, sy, sz).
- **Float-sensitive spots:** `Math.hypot` is V8's algorithm (a naive sqrt differs in 37% of 200k random calls,
  *measured*), so it is ported exactly; JS `Math.round` rounds halves toward +inf; accumulating loops (`y += h`, `u += sp`,
  `c += step`) keep their operation order, since loop counts depend on them; sin, cos, tan, atan2 may differ from Rust
  by 1 ulp, which the 1e-4 tolerance absorbs (a draw-site branch that flips on 1 ulp would show as a count mismatch, the
  real risk).
- **Counts per tower** (*measured*: the export's `meta.counts`, and b6's helper's node harness, which reproduces the
  study's own `Tower.count`):

  | Tower | boxes | triangles (zero-area) | blobs | ring segments | prisms (solid / glass faces) |
  |---|---|---|---|---|---|
  | GUST | 5,772 | 26,704 (120) | 138 | 3,240 | 10 / 192 |
  | NEEDLE | 7,942 | 10,060 (342) | 48 | 1,032 | 65 (55 tapered fin courses) / 192, plus 70 loose fin-flank quads |
  | SKY GATE tower | 3,219 | 6,792 with the park (96) | 30 | 672 | 6 / 196 |
  | SKY GATE park | 875 | (above) | 731 | 88 | 2 (one tapered pyramid) / 0 |
  | Ceiling painting | 240 x 240 one-stud tiles (`ceiling.rows`, 13-colour palette) on one plane at 1.3 studs a tile | | | | |

- **Massing as drawn** (section 2 of the helper's survey, condensed):
  - GUST: chamfer 0.15, blocks 560x430 (0-680, turn 0), 530x410 (680-1340, 30), 495x385 (1340-2000, 60), 445x340
    (2092-3000, 90); bands at 650, 1310, 1970, 2970; plant floors under each band; junction storey 2,000-2,092 (one
    constant, MOONLIGHT's two floors) on block 2's outline inset 30, roofed by a giwa slab over block 2's outline (items
    12, 21 and 23); seal 80 at 2850.
  - NEEDLE: 20 courses of 150, continuous, side `550 - 120 y0/3000` and chamfer share `0.15 + 0.1429 y0/3000` at each
    course's foot (550 to 436); pagoda bands inside courses 4, 9, 14 at 720, 1470, 2220 (60 proud); fins 120 thick,
    projecting `140 (1 - y/top)`, tops 2600 (+z), 2200 (+x), 1800 (-z), 1400 (-x); crown octagons 470 (3000-3100), 400
    (3100-3200), 320 (3200-3290); bronze finial 140 to 3333 with a 170 ring; seal 80 at 2850 on +z.
  - SKY GATE: 565x395 (130-1000), 540x375 (1000-1700), legs 107.5x375 at x +-216.25 (1700-2560), the 325 opening
    through the full depth; lintel 2560-2637 stone, band, soffit to 2668; park ledge top 1701 (216 of the 220 depth
    drawn); six terraces 100 out on the opening's inner faces, staggered (-x leg 1850, 2065, 2280; +x leg 1955, 2170, 2385);
    seal 44 at 2400 on the +x leg's +z end.
  - All three: the collar 0-130 (glass 0-110 in block 0's outline, a stone ring 25 proud at 0-12 and 88-110, stone piers
    20 x 76 x 25 at y 50 every about 75, bronze and line X per bay, oak band 91-106, giwa eave at 110 lifting to 130 plus
    15 at corners).

## 3. Architecture: two stages, then the game

Construction architecture (rules.md) holds throughout: keep-outs first, fingerprinted elements with the cache, local
checks, two tiers, the expected diff from the elements, no fix-up loops.

1. **Stage 1, the port (`seoul-facades::study`).** The study's code ported as written into Rust, emitting
   `StudyPiece`s in the study's own frame and order: `Box{mat, m: [f64; 16]}`, `Tri{mat, p: [Vec3; 3], n: Vec3, uv:
   Option<[f64; 6]>}`, `Blob{mat, c: Vec3, s: Vec3}`, each tagged with its source (builder, helper, call index) and the
   structural context the lowering needs (the polygon edge, tier and face; the ring's sample row; the prism's role). Its
   only test is the oracle (section 5). Stage 1 knows nothing of Roblox, the plan or the place.
2. **Stage 2, the lowering (`seoul-facades::lower`).** A total map from pieces to game rows: every piece becomes rows
   (section 5's rules), a named game object (section 6), or is cut by a keep-out (section 9) with the cut recorded. The
   map report lists each piece family's outcome; an unmapped piece is an error, never a skip.
3. **The game layer (`seoul-facades::game`, `::ground`).** What the study stands in for or leaves out: lit rooms, trees,
   seats, lights, collision, streaming, the seals' Hangul, the park's walkable surfaces, lift lobbies, the ground level
   and the drum-side interface (sections 6 and 8).
4. **Placement:** each tower's site position and turn come from `seoul-towers` (`form_node(key)` gives `PlacedForm{centre,
   bearing_deg, ..}`); the study frame maps to plan by `plan = centre + R(turn) (x, -z)` and plan z = y (world
   `(x, Y0 + z, -y)` per `Kit.world`). Section 13 Q1 fixes the handedness and section 7 the turns.

The three stages share one element model: an element is one tower's (block or segment, face, tier) slice, or one named
assembly (a collar side, a band ring, a crown tier, a terrace, the park's zones, the ceiling's panels, a lobby). Its id
is `towers.<tower>.<kind>.<b>.<f>.<t>`; its fingerprint is the code hash of `seoul-facades` (and the crates it uses), the
tower's placed form, its RNG start seed and the inputs of its kind; the cache stores stage 2's rows per element. Because
the RNG is one sequence per tower, an element's start seed is a stage-1 output: stage 1 runs per tower (cheap: the
whole study builds in well under a second in node), and stage 2 runs per element from cache.

## 4. Crate, modules and dependencies

`tools/rs/seoul-facades` (b6), a library plus the `towers` binary target until the `seoul` bin's section registration
(rust-roof P19, b5) exists; then the binary folds into `seoul --only Towers`.

| Module | Holds | Depends on |
|---|---|---|
| `names` | material keys (the study's 30 keys), finish map keys, component and element-id patterns, model names, check ids, keep-out classes | - |
| `study::{rng, jsmath, mat4, poly}` | `Lcg`, `js_hypot` (V8's), `js_round`, three r128 `Matrix4` (compose, multiply, makeRotation*, scale), `rot2`, `chamfer_rect`, `rect`, `edges`, `offset`, `clip_x`, `inside_poly`, `fpt`, `stack` | geom |
| `study::{tower, prism, ring, quad, fbox}` | `Tower` (boxes and tris by material in first-use order, blobs, count), `box_w`, `blob`, `tree`, `fbox`, `quad`, `prism`, `ring` | study kernel |
| `study::pieces` | `eave_prof`, `lip_prof`, `rail_prof`, `band`, `bracket`, `hbar`, `vbar`, `vline`, `frame_bars`, `diag_bars`, `grid_bars`, `aja_cell`, `louvres`, `loggia`, `glass_slices`, `collar`, `seal`, `plant_terrace` | above |
| `study::{gust, needle, gate, park, ceiling, rooms}` | `build_gust`, `build_needle`, `build_gate`, `build_park`, `ceiling_art`, `lit_texture`; the PARK and CEIL data as committed data files cut from the spec | above |
| `lower` | the total map; `box -> PartSpec`; ring segment, prism and quad lowering; dedupe of coincident pieces; the finish map | seoul-core (`ElementWriter`, `PartSpec`), `names` |
| `game::{rooms, planting, seats, lights, seal, collide, stream, show, ceiling, park}` | section 6 | lower, seoul-core |
| `ground::{collar, lobby, entrances, interface, lifts, terrace}` | section 8 | lower, seoul-towers, keepout |
| `keep` | the keep-out table and its reservations (section 9) | keepout, seoul-towers, luaupage (peer pages) |
| `checks` | the Towers checks (section 9) | checks, spatial |
| `facts` | the facts other sections read (section 10) | seoul-core |
| `page` | the Towers section's tables (Parts, Meta, Models, PartNames, PartAttrs, Lights, Seats, Signs, Interiors, Facade, Lifts, Terraces, Show) and page assembly | seoul-core (`Assembly`, `compact`) |

**Prerequisites owned by others** (asked, not done, by b6):
- `ElementOut`, `element_node`, `Inputs`, `ids::link` and `solid_of` live in `seoul-roof`; section crates can't depend on
  each other, so they move to `seoul-core` (b5's call; message b5).
- `seoul-core`'s `compact::Spec` has no `Finishes.opaque` and finish keys are only syntax-checked (b5).
- Pages assemble per whole section: Towers is whole in Rust, so this fits, once Python stops writing Towers (section 10).
- The `seoul` bin is a stub (rust-roof P19, b5): hence the interim `towers` binary.
- b5's area file claims all `tools/rs/seoul-*` crates; brief 64 item 17 and the area file give `seoul-facades` to b6
  (the director confirms with b5).

## 5. The oracle and the lowering rules

**Oracle.** `tools/rs/seoul-facades/tests/fixtures/<tower>.json`: every Nth record per material key plus the last, the
per-material counts (boxes, triangles, blobs), seedStart and seedEnd, and the ceiling's rows whole (240 strings). Its
sampler is a Rust test helper (`#[ignore]`d, run by hand) that reads the full export, written from the spec by headless
Chrome `--dump-dom` of `facade-3d.html#export`; the fixture records the spec's sha1. The test runs each tower from its
seedStart and compares: counts exact, sampled records within 1e-4, zero-area triangles kept (stage 1 emits them; stage
2 drops them, logged in the map report). The lit-room textures need their own oracle: the three 256 x 256 cell grids
(on, tone, blind); b6 asks the Fable agent (via the director) to add them to `#export`.

**Lowering rules (stage 2), per piece family.** Each rule names its part cost, used in section 11.

| Family | Game rows | Parts |
|---|---|---|
| Box (`boxW`, `fbox`) | one Part at the matrix's translation, size = column norms, CFrame from the normalized columns (no shear exists; checked) | 1 |
| Coincident boxes (NEEDLE's two piers per course vertex, one per face) | one Part; the map report lists the merged pair | 1 per pair |
| Ring segment, eave profile (giwa, the oak tier eaves) | a flat segment's trapezoid section as a box plus a wedge; a lifted segment (both sloped sides) as a box and two wedges | 2 flat, 3 lifted |
| Ring segment, lip, rail and band profiles (line, rail, collar oak, NEEDLE's oak spandrel) | one box per segment | 1 |
| Solid prism of an 8-gon (stone, giwa, soffit, warm, oak, the finial) | a centre box, two side boxes and four corner wedges | 7 |
| Solid 6-gon (the legs' clipped outline) | box plus two wedges per chamfered end | 5 |
| Tapered 4-gon (NEEDLE's 55 fin courses) | a box and a wedge for the taper | 2 |
| Tapered pyramid (the pavilion roof) | eight corner-wedge faces | 8 |
| Glass shell slice (`prism` on glass, uncapped) | one glass panel per side face; the lit rooms behind (section 6) | 1 per face |
| Loose quad (NEEDLE's 70 fin-flank panels, trapezoids) | a wedge pair | 2 |
| Zero-area triangle | none (logged) | 0 |
| Blob | replaced (section 6: trees, rocks, canopies) | see section 6 |

The lowering's tests: every quad of every lowered prism, ring segment and loose quad is covered by its parts' faces
within 0.01 stud (a coverage test on sampled faces), no part thinner than the study's thinnest (0.135), no part over
2,048, and the map report's totals equal stage 1's counts.

## 6. Game additions and substitutions (item 20, each listed)

1. **Lit rooms** (the study's canvas textures). The port runs `litTexture` exactly (its draws precede the towers), and
   each glass face's `uo`, `us`, `vo` map texture cells onto the face: one cell is 28 x `us` studs by one floor. Each lit
   cell becomes one warm panel Part the size of the texture's lit rectangle (so the dark gaps between rooms, the floor
   lines, and a blind's unlit strip show as in the study, with no part of their own), its tone one of the study's 13,
   set 1 stud behind the glass. A dark backing panel (`P:Hood`, as today's) sits behind each glass face so unlit glass
   reads dark, not as an empty tower. The rooms show by day as the study draws them (Neon at the day value) and brighten
   at dusk; CityLights' floor switching does not turn them off by day. *Measured* (b6's helper ran the study's texture
   over every glass face of the export): 3,205 rooms on GUST, 3,494 on NEEDLE, 3,061 on SKY GATE; an upper bound, since
   rooms behind stone piers are dropped.
2. **Trees** (the study's icosahedra). `tree()` calls (GUST 138, NEEDLE 48, SKY GATE 24 on terraces) become trees of
   trunk, two limbs and five canopy Balls at the blob's place and size (8 parts each). The park's 731 blobs are the
   Sky Garden's own plants (pines, maples, bamboo, azaleas, rocks): each becomes the Sky Garden's construction at the
   study's position and scale (`studio/context/SkyGarden.luau`'s pieces, ported), costed per plant in section 11.
   Umbrella canopies become a 4-part umbrella.
3. **Seals:** the study's white grid stands in for strokes; the seal keeps the study's block, size and place (GUST and
   NEEDLE 80, SKY GATE 44) and carries the tower's name in seal Hangul read left to right (brief 60 item 10 and its
   "Left to right" answer), the glyph grid ported from the Python seal.
4. **Walkable surfaces:** the park, the six terraces, the lobbies and the ground level get collision and walk
   surfaces; the park's and terraces' glass balustrades and rails as drawn, guards at every edge players can reach.
   Benches, stools and seating walls are Seats.
5. **Collision:** the tower's envelope (piers, glass, bands and eaves, the collar, crowns) collides, so the updraft and
   the roof meet a solid tower; the fine detail behind the glass line or within a recess (lattice bars, mullions,
   louvres, brackets, rooms) is decor (`d`, no collide, no touch).
6. **Streaming and level of detail:** the tower container Model is Nonatomic; the envelope elements are Persistent so
   the silhouette never streams out; detail elements are Atomic with `LevelOfDetail = StreamingMesh`.
7. **Lights:** the park's 15 bollards and 4 uplights, the terraces' lights, the lobby lights and the lift door spots as
   Light rows; the junction storey's warm glow; the ceiling painting's night glow (its exception moves with it, item 14).
8. **Show lines:** the study's `line` lips on the band eaves and its chamfer `vline`s carry ShowDomain and ShowSample as
   today's eave and chamfer runs do (brief 60 item 14). This changes the Hanmadang show's fixtures, so it follows the
   saved movement-data update procedure (`docs/detail-notes/45-precomputed-shows/README.md`), owner to be named by the
   director.
9. **The ceiling painting:** the study's tiles (`ceiling.rows`, its 13 colours) as greedy rectangles of one colour, at
   1.3 studs a tile, under the lintel at the study's place, one element per 60 x 60 tiles; matte by day, Neon by night
   (the moved exception, README section 27). The study's seam lines are 46 overlay strips (black, darkening by the
   study's 9%) under the tiles, so the tiles aren't split at the 10-tile grid (the director, 2026-11-11).
10. **Lift lobbies and sky stops:** the study draws no cores; each lift stop gets a LiftLobby (section 8). SKY GATE's
    park lobby sits in a core shell open behind the study's glass front, its lift wall on plan x.
11. **The park's walk closures** (forced by the walk tests; the director, 2026-11-11): 12 guard-end pieces closing the
    study's guards to the legs' glass (they stop 2.5 short, leaving a route to the edge), 24 stair cheeks filling the
    slots beside each flight, and 6 treads evening each flight's top step to the riser.
12. **The park's forecourt bollards** (the director, 2026-11-11): the 10 are built as drawn, each with its `line` cap
    Neon at the house glow and no Light object; only item 7's 15 bollards and 4 uplights carry Lights.

## 7. Placement and turns

*Measured* by b6's clearance helper (b3's `depth_in` from 21c54a0e4 over main's roof shell, Production's rings and
fixtures and main's `rig_envelopes`; scripts in the session scratchpad `b6/clear/`, 1-stud sampling). The director's
call (item 22): the study's frame is Roblox's, as drawn.

| Tower | Yaw about Roblox Y | Study +z points to (plan) | Rule |
|---|---|---|---|
| GUST | 29.072 (bearing - 90) | -60.928 deg: the drum's long face of block 0 | the 560 face on today's long side; +z and the seal toward the arrival portal (dot +0.86) |
| NEEDLE | 270 | west (180 deg): the drum and the arrival axis | brief 60 item 7, the arrival's fin at 2,600 |
| SKY GATE | -209.037 (bearing - 90) | 60.963 deg: the opening's axis through the drum's centre, +z mouth toward the drum | the +x leg is today's arrival-side leg; the seal toward the portal (dot +0.85) |

The study's +x lands at plan angle `yaw` and +z at `yaw - 90`. For GUST and SKY GATE the other reading of "front"
(+z along the boulevard's axis, dot -0.49) gives yaw + 180; every clearance finding repeats under it (both measured), so
the portal reading stands unless the director rules otherwise. Placed, GUST's long sides run (mod 180) 29.07, 179.07,
149.07, 119.07 (today 29.07, 59.07, 89.07, 119.07: blocks 1 and 2 are 60 degrees off today's); GUST's seal is on block
3's +z short face; NEEDLE's fin tops run W 2,600, S 2,200, E 1,800, N 1,400 (today N 2,200 and S 1,400).

- **The study's frame is the Roblox local frame** (Q1's recommendation): three.js and Roblox are both right-handed with
  +y up, so taking study (x, y, z) as Roblox (X, Y, Z) about the tower's axis shows the user exactly what the study drew,
  with no mirror. The tower is then turned about Y by its turn and moved to its centre from `seoul-towers`' placed form
  (NEEDLE (2252.067, -200), GUST (1460.116, 231.491), SKY GATE (1468.864, -616.338), the Python oracle's values).
- **Each turn is fixed by the study's own `front`:** NEEDLE's +z (the arrival face, with the 2,600 fin and the seal) faces
  the arrival, which lies west, through the drum, so +z points from NEEDLE's centre toward the root (1700, -200); GUST's
  +z (block 0's 560 face) lies where today's block 0 has its long face, the same side as today's long face toward the
  arrival boulevard; SKY GATE's opening axis (z) runs through the drum's centre (brief 60 item 8), +z toward the side the
  study puts the Sky Garden's deck and the painting's top, and its seal faces the arrival.
- **What this changes against today's forms** (the study wins): GUST's blocks turn clockwise seen from above (today
  anticlockwise, `seoul_tower_gust.py:182`); NEEDLE's fin tops run 2,600 (drum side), then 1,400, 1,800 and 2,200 going
  clockwise from above (today 2,600, 2,200, 1,800, 1,400 clockwise, `seoul_tower_needle_spec.py:132` `FIN_TOPS`). The
  blade yaw and lean signs, the seal faces and SKY GATE's terrace stagger follow the study.

## 8. Ground level (b6's design, item 20)

Facts from main a68fe873f's pages (b6's helper decoded them): the drum is radius 250 about the root (1700, -200); its top
is 67; the concourse's clear height (the joint's head) 26.67. Today each tower has one lobby hall 0 to 37.6, one street
door 14 x 10.5 with a 30-wide canopy (NEEDLE east at y -100; GUST on block 0's NNW face; SKY GATE on its SSW face), a
two-car lift bank stopping at 0, at 67 (5층 테라스 TERRACE) and at a sky floor (NEEDLE 2660, GUST 2840, SKY GATE 2562),
the terrace ledge at 67 on the collar's top with its open stair, and the shared lobby with the concourse: a passage
through the collar from 0 to 27.67 under the joint block (27.67 to 67), the stadium exits 003/004, 007/008 and 011/012
opening into it. Below: each tower has a lobby stair and a service lift from L1 (-20) to the lobby at 0 and a raft slot.
No drop-off exists and no vehicle reaches the towers (no traffic loop east of x 965). No train or station exists
anywhere in `studio/` or `docs/`.

**The study's collar, read closely** (`collar()`): a solid stone plinth on the outline offset 25, 0 to 12; stone piers 20
wide, 25 deep, from 12 to 88, every about 75 on the main faces and at both ends of each chamfer; a bronze and a white X
in each main-face bay, in the plane 10 out from the glass; a solid stone slab on the offset outline from 88 to 110; a
giwa eave on it from 110 rising to 130 (and 15 more at the corners), reaching 30 in over the block's face and 10 out;
the glass on block 0's outline from 0 to 110. So the collar is a 25-deep colonnade order of closed pier alcoves on a 12-stud plinth round a
glass hall, and its top is a sloped eave (no walkable top).

The design, per element:
1. **The lobby:** a hall inside the glass, floor at 0 (level with the concourse and the street), ceiling under the
   collar's slab at 88: the plinth's solid prism is lowered as its outer 25-stud band only (the part inside the glass is
   the hall; from outside the plinth reads as drawn). The core and its LiftLobby keep today's place (the lifts are
   teleport rides; the core is the bank's hall). The reception desk, floating seating groups (off the walls), trees in
   planters, the bilingual name sign and the stadium sign's pylon are re-laid in the taller hall.
2. **Entrances:** a portal through the plinth band, 14 wide and 12 high, under the X's crossing of one main-face bay (the
   X's legs leave the bay's lower middle open: in a 75 bay the opening under the crossing is about 51 wide at the plinth
   and 36 high), so the street at 0 runs straight into the hall and no study piece but the plinth band's 14-stud cut
   changes. One per tower on today's street face, snapped to the nearest bay centre: NEEDLE east (y about -100), GUST
   NNW, SKY GATE SSW. The drum-side passage (4) is the second way in.
3. **The colonnade:** the study's piers fill the plinth's full 25-stud depth, so each pier bay is a closed alcove, built as
   drawn with no walk, stairs or guards on the plinth's top (the director, 2026-11-11: the revised study is the spec, item
   23; Q4's colonnade is the study's order, not a walk).
4. **The drum sector (the interface band):** where the collar meets the drum, the study's collar pieces stop at the
   stadium's envelope (section 9), and today's interface geometry stays, ported with row parity: the passage 0 to 27.67
   with its neck roof and glass end walls, the joint block 27.67 to 67, the roof's seat stone, bearer and shoe faces,
   the fork and tie shoes' stone (74 to 80), GUST's pilasters for rig columns 005 and 006 and SKY GATE's for 004 (their
   height follows the rig once its columns are lowered: b3's towerfix2 work). NEEDLE's roof spine end plate lands on the shaft
   face at plan (1978.487, -200), z 89.058 to 105.425 (centre 97.24; b3, the post-trim build), so NEEDLE's drum face
   keeps a seat stone patch there in place of the study's facade over the plate's width.
5. **The terrace stop:** the study has no ledge at 67 and the collar's top is a sloped eave, so the terrace ledge and
   its stair go. The TERRACE lift stop goes (section 13, Q4); the study's colonnade order (3) replaces the ledge, seen, not walked.
6. **Sky stops** (the `SkyFloor` key, its path unchanged): GUST at the junction storey 2,000 (MOONLIGHT's transfer point,
   storey 150 by the 4 m rule), NEEDLE in the crown's first glass tier (floor 3010, inside the 470 octagon's glass
   3010 to 3066, storey 226), SKY GATE in the park at 1701 (the moved Sky Garden's lift lobby on its core, storey 128).
   Each is a shell with its LiftLobby (brief 60 item 17's interiors brief furnishes them). SKY GATE's terraces: Q5.
7. **Below:** unchanged: the lobby stair and service lift (A NEEDLE, B SKY GATE, C GUST) land in the new hall at 0 by
   today's core, under the `Lobby` Model and its `M_HEADS` name (Below builds the landing door at that path); the raft
   slots stay.
8. **Streets, plaza and drop-offs:** the walks round each tower (12 wide) follow the footprint (the plinth band is 25
   proud of block 0, as today's collar; the eave reaches 10 more, overhead at 110 to 130). Each entrance gets a paved
   forecourt the canopy's width (30) with benches and planters, joined to the existing tower links (`tower_link1/2`,
   `promenade_needle`, `promenade_skygate`). No vehicle drop-off is added (Q6).
9. **The NE service stair** (b2's `seoul_site_test` NE_SERVICE_AT): the pin at (1840, 150) (`seoul_below_service.py:54`)
   is within SETBACK 30 of GUST's footprint (GUST's rows reach about 8 from it; the comment "59 clear of NEEDLE"
   predates the kit towers). The stair already stands where the site's search puts it, (1859..1890, 12.6..34.6); the pin
   becomes that search result on the study footprint, and b2 updates it when Site regenerates.
10. **The train:** none exists (brief 60's "train" is the merge train), so there is nothing to link; Q7.

## 9. Keep-outs and checks

Keep-outs are reserved before any tower element (call 2); stage 2 places or cuts each piece against them, and the
cut is recorded in the map report. A check that finds a clash is an assertion, never the search.

| Class | Reserved from | Solid | Clearance | What must clear it |
|---|---|---|---|---|
| `stadium-drum-wall` | the drum's outer line (`seoul-towers::drum_line`), street to the roof's top skin | prism on the line | `Kit.Detail.COPLANAR_SET` | every tower element but the interface band's named roof-seat classes |
| `stadium-roof-skin` | the Roof's committed page (the shell's inside, underside to S + skin_up), read as peers through `luaupage` | the skin's parts | COPLANAR_SET | as above |
| `stadium-rig-clearance` | Production's committed page: rig envelopes, Rig.Rings faceted, fixtures | each solid | `RING_CLEAR` from rings, `FIXTURE_CLEAR` from envelopes and fixtures (`seoul_roof_dims`) | as above; a housed column over its housed height is exempt (brief 60's housed-rig rule) |
| `interface-band` | G2's ported rows (passage, joint block, seat stone, shoes' stone, pilasters) | their solids | JOINT_TOL | the study's collar and facade pieces in the drum sector |
| `junction` | GUST's junction storey (2,000 to 2,092 on block 2's outline inset 30, item 21) and its roof | the storey's volume | 0 | nothing enters it but its own glazing, posts and floor (item 12) |
| `lift-core` | each stop's LiftLobby and the core in the hall | box | the house clearance standard (README section 4) | lobby fit-out, the sky stops' shells |
| `below-heads` | the lobby stair and service-lift landings (Below) | boxes | the clearance standard | the hall's fit-out |
| `walk` | the park's paths, the terraces' decks, the forecourts | headroom prisms | the clearance standard | every decor piece over a walk |

**Checks** (`tools/rs/checks/tables/seoul.tiers` rows, b4's table: b6 messages b4 with the rows). Each enforces a rule the
user answered or a process rule (rules.md "No invented checks"); blocking unless said:
- `towers.clear-stadium-envelope`: no tower row more than COPLANAR_SET into the drum, the roof or the rig clearance (b3's
  spec on `b3-needle-roof` 21c54a0e4; brief 60 "NEEDLE through the stadium roof"); the named roof-seat classes exempt.
- `towers.study-map`: every study piece is mapped (item 20: nothing simplified or dropped).
- `towers.interface-parity`: the interface band's rows equal today's Python rows of those classes (call 1).
- `towers.junction-roofed`: no point of the junction storey's footprint open to the sky (item 12).
- `towers.lift-paths`: every `Lifts` path names a model the pages build.
- `towers.walks` and `towers.guards`: the walks are continuous and every reachable edge over a drop has a guard (the
  clearance standard).
- `towers.coplanar`: no two parts' faces coplanar and overlapping (the "No z-fighting" process rule), local through the
  spatial index.
- `core.place_part_cap` (exists) with the new count.

## 10. The page interface (call 1)

Call 1 was written before "the study wins": the study's towers differ from the Python towers' forms, so some readers'
inputs change. Each reader is listed with what it reads and what happens.

**What Rust writes.** The Towers section's pages under their names today: `studio/context/SeoulPlanTowers.luau` (Models,
Meta, Strings, PartNames, PartAttrs, Lights, Signs, Interiors, Facade, Lifts, Terraces, Show) and its numbered Parts
pages, packed to the writer's module cap. A page an earlier run wrote and this run doesn't need is written as an empty
table, never deleted (Rojo: a file delete is safe, but the empty-page convention keeps the page set stable). It also
writes `tools/rs/seoul-facades/facts/towers.json` (committed, generated, outside every Rojo tree so it never becomes a
ModuleScript): each tower's grade footprint, Terraces, names, lift stops and paths, Show runs and ArchDomains, for the
Python readers below.

**Luau readers** (survey of main a9e9821f8; the build path is `SeoulBuild` -> `SeoulTowers.read` -> `SeoulRows`):

| Reader | Reads | After the switch |
|---|---|---|
| `SeoulTowers.read` (`readFacade`) | `Facade` with `detail` and `towers`, else an error | Rust writes `Facade{detail, towers}` with no facade rows (`FacadeCount` 0, as today) |
| `SeoulRows.build` | Models, Parts and the row tables | unchanged contract; call 3's Folders change the creators (b5's audit, below) |
| `LiftTowerRows`, `SeoulBanks`, `LiftBanks.towerLobbies` | `SeoulPlan.Towers.Lifts[tower][floor]`, paths `Workspace.DalbitSeoul.Towers.<Key>.<Lobby\|Terrace\|SkyFloor>.LiftLobby`; a missing path turns that bank off | the same keys and path shape; the stops move (section 8) |
| `LiftFields` | `Facade.towers` nameEn | unchanged |
| `CityLights` | parts named `Lit` and `Person`; the tower is the outermost `Model` under `DalbitSeoul.Towers` | the tower container stays a Model (so elements nest inside it, not as towers of their own); rooms are `Lit` |
| `SeoulRoom`, `StadiumStrips` (club clients) | `SeoulShowPlan.Towers.ArchDomains`; ShowDomain and ShowSample on run parts | the new show lines (section 6 item 8), through the movement-data procedure |
| `SeatPrompts` (`Kit.Seats.Roots`) | Seats under `DalbitSeoul` | the park's and terraces' Seats |

**Call 3's Folders** (b5's audit, b6's now, committed beside this plan as
`docs/detail-notes/64/luau-folder-audit.md`): `SeoulBuild` creates `DalbitSeoul` and its sections as Folders; the
Model-typed signatures in `SeoulParts`, `SeoulRows`, the section constructors and `SeoulBuild.swap` widen;
`Build5o.luau`'s `root:IsA("Model")` assert and its model counts change; element names derive from sourceIds and avoid
`/`, `|`, newlines and a leading `(`; the first deploy is a whole `SeoulBuild.swap` (SeoulGraft refuses a class
change). Tests to update: `seoul_core`, `seoul_build5o`, `seoul_graft`, `seoul_fingerprint`, `seoul_swap`,
`seoul_production_real`, `StadiumRenderKit`, `venuestage`, and the README mirror.

**Python readers** (none opens a committed page; each recomputes the Python towers in-process):
- *Tower functions* (joints, the drum line, stone specs and the face query, lofts, `tower_records`, `shoe_pairs`,
  housed ranges, lobby heads, footprints) stay Python's until their readers' sections switch (call 1). The Rust towers
  differ from them above the drum-side interface band, and at grade by the study's collar. So:
  - **the drum-side interface band keeps today's landing geometry** (section 8: the roof seat, the shoes' stone, the
    housed pilasters, the joint block and the passage, ported with parity to today's rows of those classes), so
    `stadium.forks_vs_towers`, `stadium.tie_vs_towers`, the tie shoe checks, `roof.clear-towers*` and
    `production.spines-outside-towers` stay true of the deployed towers there;
  - the Rust Towers checks (section 9) test the deployed towers against the Stadium, Roof and Production pages as
    peers, so nothing is checked only against the Python towers;
  - **footprints change** (the study's collar is 25 proud of block 0, its eave 20 more): `seoul_towers.footprints`
    reads `facts/towers.json`, and Site, Below, the landscape and `Root.landmarks` regenerate (b2, section 8).
- *`ctx.tables["Towers"]`* (Roof's clearance checks, the forks' and tie's, Below's street surface): Python still builds
  these rows in-process; unchanged until those sections switch.
- *Non-row keys:* `Towers.Terraces` (`roof.terrace-headroom`) and `Facade.towers` names (`below.tower-sign`) come
  from `facts/towers.json`; `WallLineDomains` is absent today and stays absent.
- *`seoul_plan.py`* writes every section, and `tests/seoul_plan_check.py` compares every committed page with a fresh
  run; both skip writing and comparing the Towers pages once Towers is Rust (a `RUST_SECTIONS` set), while still running
  the Towers section in-process for its readers. `version_of` (`Root.version`) hashes the committed Rust Towers pages'
  bytes with the rest. `SeoulShowPlan.Towers` (ArchDomains) is read from `facts/towers.json`. Owner: the Python
  `seoul_plan` owner, named by the director.

## 11. Part counts (call 6)

*Measured* except the rows marked estimate. The study rows come from the study's primitive counts with section 5's rules
and the user's ring route (brief 64 item 24, "Hybrid plates": eaves as face plates, lips, rails and closures one solid
each; L1's sweep over every ring the study draws: worst miss 0.1 stud, worst poke-out 0.77); the lit rooms and backings
from L3 on the revised spec; the comparison with today, class by class, was b6's helper's count report.

| Rows | GUST | NEEDLE | SKY GATE | Basis |
|---|---|---|---|---|
| Study boxes | 5,780 | 7,970 | 4,236 (tower and park) | exact (revised spec) |
| Study rings (the hybrid route) | 21,268 | 5,820 | 4,484 | measured (L1) |
| Study prisms and quads | 262 | 512 | 253 | exact |
| Ceiling painting | | | 5,795 | measured (L5b: 5,749 rectangles in 16 blocks, 46 seam strips) |
| Lit rooms and glass backings | 3,144 | 3,466 | 3,031 | measured (L3; NEEDLE's sky-stop tier now has none) |
| Trees and plants (blobs replaced) | 1,104 | 384 | 2,732 | measured (L4) |
| Ground level and the sky stop's shell | about 1,900 | about 1,900 | about 1,900 | estimate (today's equivalent 990, 770, 1,010) |
| Seals' Hangul strokes | about 100 | about 100 | about 100 | estimate (L6 measures) |
| **Total** | **about 33,550** | **about 20,150** | **about 22,540** | **about 76,200** |

Brief 64 item 24 records the user's choice at about 75,300; the rows above, with the measured rooms and planting (SKY
GATE's park planting measured 2,732, the director tells the user), come to about 76,200. Today's Towers section is
85,349 parts (NEEDLE 36,597, GUST 28,306, SKY GATE 20,446), so MOONLIGHT goes from 404,612 to about 395,500 of the
500,000 cap. Why the new towers, though more detailed, stay lighter: today's facade is
cut into short pieces (its lattice is 37,038 rows of 4 to 16 stud bars; the study draws about the same bar length as
7,205 bars of median 29). The Sky Garden at floor 181 stays (item 21).

## 12. Materials (call 4, palette 01)

Every study material key maps to one `Kit.SeoulTowers.Finish` entry. The colours are the study's at palette 01 (item 19;
the study's `PALS[0]` and `applyPalette`); surfaces 01 doesn't name keep the study's ORIGINAL colour. The Roblox
Material is the builder's (the study fixes none), recorded here. Today's tower entries `TowerStone` (the stadium reads
it), `TowerBand` (the Roof), `TowerWhite` (the Stadium and Production) and `TowerGlow` (`= Kit.Palette.Glow`, house-wide)
are shared, so the towers get new entries and those stay unchanged. Entries only the towers use change in place.

| Study key | Elements | 01 or ORIGINAL | Kit entry (new or changed) | Material |
|---|---|---|---|---|
| stone | piers, corner masses, blank panels, collar, crowns, lintel, fin wedges, planters, park core, pool rims | 01 A6A9AA | **new** `TowerConcrete` | Concrete (the stadium's concrete material) |
| oak | tier eaves, brackets, spandrel rings, sills, collar band, furniture, pergolas, park deck, pavilion | 01 96683A | **new** `TowerOak` | Wood |
| bronze, dark | blades, lattice (bitsal, tteulsal, ajasal), mullions, frames, louvres, loggia slabs, NEEDLE's flank ribs and shaft-junction strips (stay steel, item 19), legs, curbs | 01 343A41 | **new** `TowerSteel` | Metal |
| giwa | band eaves, junction roof, block 3's base, fin roof stones, pavilion roof, lobby cap, pool base | 01 292F36 | **new** `TowerGiwa` | Slate |
| glass0-2, glassBox, glass | tier glass, NEEDLE's fin insets and flank panels (stay black), the lintel's underside, doors | 01 171C23 | **changed** `TowerGlass` (40,44,50 to 23,28,35; house transparency kept) | Glass |
| line | lips, vlines, collar X lines, fin lines, the opening's outline, bollard caps, uplights | 01 F2F8FF | **new** `TowerLine` | Neon |
| hanji | lit screen backings, loggia blinds, crown and lintel screens, park doors | 01 F3C28B as drawn (rgb 234,187,134) | **new** `TowerHanji` | Neon |
| warm | GUST's junction storey glow | 01 emissive F3C28B on base 2A1C10 | **new** `TowerWarm` | Neon |
| seal | the seal blocks | 01 C92F23 | **changed** `TowerSeal` (255,40,50 to 201,47,35) | Neon |
| white | the seal's strokes | ORIGINAL FFF4E0 | **changed** `TowerSealStroke` (150,150,146 to 255,244,224) | Neon |
| sig (GUST) | loggia flank fins, the extra-bay loggia fin, junction posts, seal frame | 01 969CA4 titanium | `TowerAccentMetalGust` (unchanged, already 150,156,164) | Metal |
| sig (NEEDLE) | fin nose edges, finial, seal frame | 01 9C6E3E aged bronze | **changed** `TowerAccentMetalNeedle` (110,78,46 to 156,110,62) | Metal |
| sig (SKY GATE) | leg-frame quarter mullions, lintel tteulsal, terrace rail caps, park guard rail, seal frame | 01 B08C48 muted brass | `TowerAccentMetalSkyGate` (unchanged, already 176,140,72) | Metal |
| soffit | band, segment-top and terrace slabs | ORIGINAL 86888A | **changed** `TowerSoffit` (170,168,162 to 134,136,138) | Concrete |
| rail | band and terrace rails, loggia rails, park scopes | ORIGINAL B4BEC6 | **new** `TowerRail` | Metal |
| pave | terrace decks, park paving, stairs, stepping stones | ORIGINAL B2AEA3 | **new** `TowerPave` | Pavement |
| green, lawn, pine, maple, bamboo, azalea, trunk | planting | ORIGINAL 4A7340, 52703E, 2E5136, A23C28, 7DA04E, C0668A, 4A3A2C | **new** `TowerLeaf`, `TowerLawn`, `TowerPine`, `TowerMaple`, `TowerBamboo`, `TowerAzalea`, `TowerTrunk` | Grass for lawn, LeafyGrass for foliage, Wood for trunks |
| rock | stacked terraces, rocks | ORIGINAL 7B7D7E | **new** `TowerRock` | Rock |
| water | the pool | ORIGINAL 223E42 | **new** `TowerWater` at 34,62,66 (its own value: Kit can't read Context, and a shared entry would tie the towers to the garden) | Glass |
| bglass | balustrades, guards | ORIGINAL A9C4CC at 0.32 opacity | **new** `TowerGuardGlass` (Transparency 0.68) | Glass |
| canopy | umbrellas | ORIGINAL E6DAC0 | **new** `TowerCanopy` | Fabric |
| room tones | the lit rooms (litTexture's 13 tones) | as drawn: FFC27A, FFD49C, F0A85E, 9A6E40, E6C8A0, FFC884, FFDCAE, F2B26A, CFD6E2, FFD9A8, FFF0D8, 8A7458, E2E8F2 | **new** `TowerRoom1` to `TowerRoom13`, one entry per tone (a finish key has no index) | Neon at low value |
| ceiling palette | the painting's 13 colours | as drawn (`ceiling.palette`) | **new** `TowerCeiling1` to `TowerCeiling13`, one per colour, with `Kit.SkyArt`'s seam and night rules | SmoothPlastic by day, Neon by night |

The new and changed entries are Build-read Kit values, so they merge with the build at b6's MOONLIGHT turn
(rules.md "When studio/build merges"). The tower-only entries the Rust towers stop using (`TowerPlinth`, `TowerFin`,
`TowerBronze`, `TowerJoint`, `TowerAccent`) stay while the Python towers still build rows in-process (section 10) and go
with the Python Towers' retirement.

## 13. What changes in the place, and the questions

### 13a. What changes in the place to match the study (no question: the study wins)

- **GUST:** block 2 tops at 2,000 (today 1,988); the junction storey is 2,000 to 2,092 on block 2's outline inset 30, under
  a giwa roof slab over block 2's outline (today 1,988 to 2,080 flush with block 3); block 3 runs 2,092 to 3,000; bands at 650, 1,310, 1,970, 2,970 with plant floors under them; the turn sense (section 7); the seal at
  2,850 (today 2,925).
- **NEEDLE:** 20 continuous courses of 150 sized at each foot (550 to 436; today 15 of 144 and 5 of 150, mid-course sizes,
  with gaps at 720 to 750, 1,470 to 1,500 and 2,220 to 2,250); the pagoda bands sit inside courses 4, 9 and 14; four zones
  with their pier widths; fewer, larger elements (item 15); the fin order (section 7).
- **SKY GATE:** the lintel's top at 2,668 (today 2,666.667); the park on the ledge at 1,701 (216 of the 220 depth); six
  terraces 100 out; the seal 44 at 2,400 (brief 60's 80; the Fable agent's choice, kept as drawn).
- **All three:** the collar 0 to 130 with its colonnade (today 0 to 67); the facade systems of items 6 to 15; palette 01
  (section 12); the lobby, entrances, colonnade and stops of section 8; the Sky Garden's park and painting at SKY GATE.
- **Python readers:** footprints from `facts/towers.json`, and Site, Below and the landscape regenerate (b2); `seoul_plan`
  skips writing the Towers pages (section 10).

### 13b. Questions for the user (each with b6's recommendation)

*Answers* (brief 64 items 21 and 22, main d6816fdb2): Q1 as drawn; Q2 terminations, drawn into the study first; Q3
today's landing pieces stay on the drum side only; Q4 the TERRACE stop goes, the colonnade replaces it; Q5 walkable,
each with its own lift stop (b6 checks the lift system for more than three stops and extends it); Q6 pedestrian
forecourts; Q7 nothing to build; Q8 "Full 92": the junction 2,000 to 2,092, block 3 2,092 to 3,000, the tier stack
refitted in the revised study; Q9 greedy rectangles, lit at night; Q11 floor 181 kept until its runtime moves. Section
11's counts stay estimates until the port.

1. **Handedness.** The study's frame read as Roblox's (both right-handed, y up) shows exactly what the user saw, and
   reverses today's GUST turn sense and NEEDLE's fin order (section 7). *Recommended: build as drawn.*
2. **The stadium envelope** (answered, item 21: stop at the envelope with designed terminations, not plane cuts; the
   Fable agent draws them into the study). *Measured* entries at the real sites: GUST's collar eave 2.41 and oak band
   0.42 into the drum, its stone ring (88 to 110) 8.81, oak 6.61 and eave 6.12 into the roof (19 pieces); NEEDLE's
   drum-side fin, drawn from the street, 77.5 into the drum, 8.83 into the roof, touching light ring
   outer_annulus.002 (11 pieces within RING_CLEAR) and ring_laser.019 by 0.8, and its collar 3.15 into the drum and 8.83
   into the roof; SKY GATE's eave 2.52 and oak 0.42 into the drum, oak 8.83, stone ring 8.82 and eave 6.13 into the
   roof, and 13 collar pieces in exposed rig column 003 (deepest 5.21, blocking). All six portal columns stand in the
   collar's 25-stud band (tops 122.5 and 126.5, under the eave's 130). Nothing starting above 200.8 reaches the stadium,
   so the pagoda eaves and everything higher are clear.
3. **The drum-side interface.** The Python Roof, Stadium and Production land on today's tower faces between 67 and 153
   (the roof's seats and shoes, the fork and tie shoes at 74 to 80, the housed rig columns, NEEDLE's spine end plate on the shaft face
   at 89.058 to 105.425), where the study has its collar and course-0 facade. *Recommended: keep today's interface geometry
   in the drum sector (section 8 item 4), so those sections don't regenerate now.* The alternative is the owners
   (b2, b3) re-landing the Roof, Stadium and Production on the study's collar, a regeneration of all three.
4. **The TERRACE stop.** The study has no ledge at 67 and its collar's top is a sloped eave. *Recommended: the terrace
   ledge, its stair and the TERRACE lift stop go; the study's colonnade order on the plinth replaces
   them.* The alternative, a ledge on the collar's slab at 110, cuts the study's eave.
5. **SKY GATE's six terraces.** *Recommended: walkable, each reached by its own lift stop* (the tower lifts would need
   more than three stops; the lift system's support for that is to be checked). The alternative: furnished and seen from
   the park, reached later.
6. **Drop-offs.** No vehicle reaches the towers today. *Recommended: paved pedestrian forecourts at each entrance, no
   road change.* The alternative is a drop-off loop on Hanmadang-gil, a traffic change (b2's district).
7. **"Below and the train".** No train or station exists. *Recommended: read it as Below's links (the lobby stair and
   service lift into the new hall), with nothing more to build.*
8. **GUST's junction height** (answered, "Full 92", items 21 and 23): the junction storey runs 2,000 to 2,092, MOONLIGHT's
   two floors, under a roof slab over block 2's outline; block 3 runs 2,092 to 3,000, and the revised study refits the
   tier stack.
9. **The ceiling painting's form.** *Recommended: the study's tiles as greedy rectangles at 1.3 studs (5,749
   measured, plus 46 seam strips), lit by night under the moved exception.*
10. **The part count** (call 6): about 76,200 for the three towers against 85,349 today (section 11).
11. **The Sky Garden at floor 181.** Item 14 moves it, with its runtime in a follow-on brief. *Recommended: floor 181's
    garden and ceiling stay until that brief; this build adds SKY GATE's.* This is a placeholder for the director to
    number.

### 13c. Items for the director (not the user's)

- **The lock rule** (decided, item 22): everything under `DalbitSeoul` is locked, Seats and door leaves included.
- **The clearance helper's open points:** column 003 is exposed inside SKY GATE's collar; the study's collar has only
  glass and piers between 12 and 88, so how it houses the columns is part of the terminations; today's raft corners
  (not the study) put GUST's footprint 15.8 from the NE stair's pin (the study's collar and eave clear it by 5.8).
- **Ownership:** `seoul-facades` against b5's claim on all `seoul-*` crates; who changes `seoul_plan.py` and its check
  (section 10); who runs the movement-data procedure for the show lines (section 6 item 8).
- **The Fable agent:** the three lit-room grids added to `#export` (section 5).
- **b3:** the rig columns' lowering lands in towerfix2 and sets the pilasters' heights (NEEDLE's spine end plate is
  settled: section 8 item 4).
- **b2:** footprints read from `facts/towers.json`, Site's regeneration and the NE stair's pin (section 8 item 9).

## 14. Work packages

Every package: one module (disjoint files) in `tools/rs/seoul-facades`, `tools/rs/README.md`'s "Quality bar" (b6 copies
its points into each brief), typed APIs, no magic strings (names from
`names`), its tests, no section build and no gate run by the implementer. Each package's brief gives the scope,
worktree and branch, the files it owns and the contract below. Packages inside a wave run in parallel (at most eight
helpers at once); a wave is the order a module joins the end-to-end run, and fixtures let later work start early.

### Wave 0 (b6 lands it: the skeleton)
- The branch starts from `b5r-62-seoul-land` (7b3d2178e, which has `seoul-towers`' forms) and rebases onto main when b5's
  landing reaches it.
- The crate with `build.rs` code hash, `names`, the `StudyPiece` and `PieceTag` types, the `Tower` sink's signature, the
  lowering's `MapOutcome` enum (Rows, Replaced(GameObject), Cut(KeepOutClass), Conflict(QuestionId)), the element id type,
  stub modules returning a typed `Unported` error, the fixture sampler and the three fixtures, and the data files cut
  from the spec (`PARK`, `CEIL`; the extractor is a Rust test helper reading the html at a recorded sha1).
- Asked of b5 first: `ElementOut` and its node helpers moved to `seoul-core` (section 4).

### Wave 1 (the port; parallel; each proved against the oracle)

| Pkg | Files | Interface | Oracle |
|---|---|---|---|
| F1 kernel | `study/{rng,jsmath,mat4,poly}.rs` | `struct Lcg(u32) { fn next(&mut self) -> f64 }`; `fn js_hypot(&[f64]) -> f64`; `fn js_round(f64) -> f64`; `struct Mat4([f64; 16])` with three r128's `compose`, `multiply`, `make_rotation_{x,y,z}`, `scale`; `fn chamfer_rect(w, d, share, rot_deg) -> Poly`; `fn edges(&Poly) -> Vec<Edge>`; `fn offset(&Poly, Offset) -> Poly`; `fn clip_x(&Poly, x0, keep_less) -> Poly`; `fn stack(yb, yt, target, plant_mid) -> Stack` | unit tests against node-printed values (V8 hypot on 200k inputs, `geom.js`'s tiers and polygons), sequence of the first 1,000 draws |
| F2 emitters | `study/{tower,quad,prism,ring,fbox}.rs` | `struct Tower { boxes: IndexMap<Mat, Vec<Mat4>>, tris: IndexMap<Mat, TriBuf>, blobs: IndexMap<Mat, Vec<[f64; 6]>>, count: usize }`; `fn fbox(t, mat, f: &Edge, u, y, d, w, h, th, yaw, lean, pitch)`; `fn quad(..)`; `impl Tower { fn prism(&mut self, rng, mat, pb, pt, y0, y1, PrismOpt); fn ring(&mut self, mat, poly, y, prof: &dyn Fn(f64) -> [[f64; 2]; 4], lift_len) }` | sampled pieces of the collar (all three towers) and one band |
| F3 pieces | `study/pieces/*.rs` | one fn per study helper, same arguments | sampled pieces per helper (the fixture's tags) |
| F4 GUST | `study/gust.rs` | `fn build_gust(rng: &mut Lcg) -> Tower` | gust fixture: counts exact, samples, seedEnd |
| F5 NEEDLE | `study/needle.rs` | `fn build_needle(rng) -> Tower` | needle fixture |
| F6 SKY GATE | `study/gate.rs` | `fn build_gate(rng) -> Tower` (tower and terraces) | gate fixture, tower keys |
| F7 park, ceiling | `study/{park,ceiling}.rs`, `data/{park.json,ceil.rle}` | `fn build_park(t: &mut Tower)`; `fn ceiling_art() -> CeilingGrid` | gate fixture, park keys; ceiling rows whole |
| F8 rooms | `study/rooms.rs` | `fn lit_textures(rng) -> [RoomGrid; 3]`; `fn face_cells(face: &GlassFace, grid: &RoomGrid) -> Vec<RoomCell>` | the room grids' export (asked of the Fable agent), seedAfterLit 649874963 |

### Wave 2 (lowering and game; parallel)

| Pkg | Files | Interface | Tests |
|---|---|---|---|
| L1 lowering | `lower/{map,box,ring,prism,quad,dedupe,report}.rs` | `fn lower(t: &Tower, place: &Placement, keep: &KeepOuts) -> Lowered { rows: ElementRows by element, report: MapReport }` | section 5's coverage, thickness and totals tests; the map report equals stage 1's counts |
| L2 finishes | `lower/finish.rs`; `studio/build/Kit.luau` entries (at the turn) | `fn finish(mat: Mat, tower: TowerKey) -> FinishKey` | every key maps; every entry exists in the Kit (read by the `kit` crate) |
| L3 rooms | `game/rooms.rs` | `fn rooms(cells: &[RoomCell], place) -> ElementRows` | room counts per face equal the grid's lit cells; no room outside its glass face |
| L4 planting | `game/planting.rs` | `fn tree(blob: &Blob, kind: PlantKind) -> Vec<PartSpec>` | each blob replaced once; tree inside the blob's ellipsoid bounds |
| L5 park and ceiling | `game/{park,ceiling}.rs` | `fn park(..)`, `fn ceiling(grid: &CeilingGrid, place) -> ElementRows` | walk surfaces continuous (no gap over 0.5 on a path), guards at every reachable edge; ceiling rectangles cover every tile once |
| L6 seals | `game/seal.rs` | `fn seal(tower: TowerKey, block: &SealBlock) -> ElementRows` | glyph grid parity with the Python seal's strokes; strokes inside the block |
| L7 collision, streaming, element models | `game/{collide,stream}.rs`, `elements.rs` | `fn element_of(tag: &PieceTag) -> ElementId`; `fn flags(tag) -> Flags`; `fn stream(element) -> StreamMode` | every part in a Models row; envelope parts collide, detail parts `d`; names stable and sourceId-derived |
| L8 show lines | `game/show.rs` | `fn runs(t: &Lowered) -> Show` | run ids, domains and samples as `SeoulShow` expects (after the movement-data procedure's owner agrees the fixtures) |

### Wave 3 (ground level and interfaces)

| Pkg | Files | Interface | Tests |
|---|---|---|---|
| G1 keep-outs | `keep.rs` | `fn reserve(peers: &PagePeers, forms: &[PlacedForm]) -> KeepOuts` (section 9's table) | each class built before any tower element; a known stadium solid reports a clash |
| G2 interface band | `ground/interface.rs` | `fn interface(t: TowerKey, ..) -> ElementRows` (the roof seat, shoes' stone, housed pilasters, joint block, passage) | row parity with today's Python rows of those classes (the committed page at the switch sha) |
| G3 ground level | `ground/{collar,lobby,entrances,terrace,lifts}.rs` | section 8 | walkability of each lobby, entrance and stop; lift paths resolve |
| G4 facts | `facts.rs`; Python readers (b2 and the `seoul_plan` owner) | `fn facts(..) -> TowersFacts` written to `facts/towers.json` | the Python readers' tests pass on the file |
| G5 lift stops | `studio/lifts/LiftTowerRows.luau`, `Kit.Lifts.TowerFloors`, `studio/lifts/tests/liftfields.luau` (the lifts area's file, `docs/builders/README.md`: b6 changes it by item 21, telling that area's owner) | today one bank per tower, floor keys `Lobby`, optional `Terrace`, `SkyFloor`, every row on one plan-x lift wall (a differing wall refuses the bank). SKY GATE's core wall stands in the opening above 1,700, so its six terrace stops (on the legs' inner faces) need a bank per leg: `towers()` takes several banks per tower, each its own wall, and a list of stop keys (`Terrace1` to `Terrace6`, `Park`) with their roles | the liftfields tests for a tower with three banks; the TERRACE key's removal |

### Wave 4 (checks, run, deploy)

| Pkg | Files | Interface | Tests |
|---|---|---|---|
| C1 checks | `checks/*.rs`; tier rows in `tools/rs/checks/tables/seoul.tiers` (b4's table: message b4) | one `fn check_<id>(..) -> Vec<Outcome>` per id | a planted clash per blocking id fires |
| R1 run and pages | `page.rs`, `bin/towers.rs` | `towers --check \| --write [--only Towers] [--element <id>] [--diff <ref>]` | cold and warm byte-identical; the element diff against the Python pages |
| D1 deploy | Luau: the Folders and Models package (b5's audit list); the deploy driver and the generated expected diff from element fingerprints | `SeoulBuild` with Folders; `expected-diff` from changed elements | the Luau tests listed in section 10; a whole `SeoulBuild.swap` in the test place |

Then the order of the area file: the director's test place built from the Rust pages and the look (acceptance 5), the
expected diff and the hold, one MOONLIGHT turn by a `moonlight-writer`.
