# NEEDLE's sky deck: the build briefs (needle-sky, brief 64 items 32 and 36)

The implementer briefs for the build of `plan.md` (the spec) and `footprints.md` (the layout's record), written while
the build waits on b6's `Fitout` skeleton. Each implementer reads the common part, then its own section. Sections
marked **[skeleton]** are filled in from b6's skeleton when its sha lands; nobody codes against a guessed signature.

## The common part (every brief)

**Model and roles.** Implementers run on Opus. Fine physical design (a piece's exact layout inside its footprint, how
pieces meet) comes from the Fable design notes in `detail/` beside this file when they exist; where a note is missing,
the implementer follows the plan's section 4 and the restaurant constructor it names, and lists what it chose in its
report so the builder can have it judged.

**Read first:** `docs/ops/rules.md` "Code quality", "Construction architecture", "Tooling is Rust", "No invented
checks", "Materials and geometry"; `studio/Workspace.README.lua` sections 4 (clearance) and the restaurant sections
the piece's constructor lives in (5, 6, 11, 12, 18); `plan.md` sections 2 to 4, 6, 7, 9 and 13; the header (the
contract) of every crate module you call.

**Where.** Crate `tools/rs/seoul-facades`, package `src/game/fitout/needle_sky.rs` and `src/game/fitout/needle_sky/`,
test `tests/fitout_needle_sky.rs`. Each brief owns only the files it names; a change you need elsewhere (b6's skeleton,
`pieces`, b5's crates) is reported to the builder, never made. Work in the worktree and branch the brief names, with
the worktree's own cargo target (`CARGO_TARGET_DIR` unset). Cargo builds through the pool (`mjob`, `mwait`), each as a
`run_in_background` job with a log ending `DONE exit N`.

**The contract with b6** (agreed by message, 2026-11-12):
- Element ids `seoul.towers.facade.towers.Needle.fitout.1.<zone>.<n>`: stop 1 = SkyFloor; zones 0 floor, 1 court,
  2 avenues, 3 bar, 4 tea, 5 gallery, 6 garden, 7 promenade; n = 0, or the face 0 to 7 (E, NE, N, NW, W, SW, S, SE) for
  the promenade. No row joins an existing element.
- One Model per element, flat in the tower's container, named by the skeleton's naming function
  (`Fitout-SkyFloor-<zone>-<n>`). Code, tests and reports take the name from that function, never a literal.
- Pieces take plan coordinates (x, y, z height) and a yaw in plan degrees counter-clockwise from plan +x (the tower
  yaws' sense, `docs/builders/b6-rust-facades.md` section 7); a piece turns once by the yaw passed. `footprints.md` is
  already in plan x, y; its yaw column is in the same sense.
- The shared library `src/game/fitout/pieces` (b6's) holds the atomic pieces and the compositions two or more packages
  use; `pieces.rs`'s header table says which. A composition only this package uses is ours (in `own.rs`).
- Crate rules for rows: shapes Box, Wedge, Cyl, Ball; nothing thinner than `lower/limits.rs` `MIN_THICKNESS`;
  different finishes never coplanar (`Kit.Detail.COPLANAR_SET`); finishes `P:<entry>` (the house's, allowed for the
  interior and furniture: the user, item 36.3) or `K:SeoulTowers.<entry>`; lights through `GameLight` with an existing
  `Kit.Light` kind (`kit:<kind>`), no new Kit value; flags collide, seat, shadow; signs through the skeleton's signs
  list.
- **[skeleton]** the sha, the `Fitout` kind's entry point and its inputs, the naming function, `pieces.rs`'s
  signatures and its table, the signs list's row type.

**Rules that bind every brief.**
- Keep-outs first: a piece is placed against `layout.rs`'s reserved volumes (the `keepout` crate's `Registry` and
  `place`), never moved after a check fails. No fix-up loops.
- Players may stand on anything: no anti-climb pieces. Seating floats in the room, off the glass and the shell. No
  middle dot in any text. Palette, Finish and Lighting unchanged; no meshes or uploads.
- No invented checks: assert only the user's numbers (README section 4's 12, 6 and 6; the 49,000 budget, item 36.1).
  The plan's estimates (about 476 Seats, about 240 lights, the per-zone part figures) are reported, never pinned.
- Gate tampering is forbidden (CLAUDE.md, `docs/ops/rules.md` "No working around the gate"): if a count can't be met,
  stop and report.
- Never touch Studio, Rojo, the main checkout or a place; never change `HttpService.HttpEnabled`.
- Before hand-back: `cargo test` for the crate's fit-out tests you touch, `tools/rs/check.sh`'s clippy and fmt for the
  crate, then `tools/rs/bin/code_quality --check-new` once as a background job waited on with `mwait` (its last three
  lines in the report). No full suite, no land.sh: the builder lands.
- Report in ten lines at most, in `<scratchpad>/needle-sky/<brief>.md`: files, commit sha, tests, the zone's parts,
  Seats and lights, anything chosen without a design note, anything blocked.

## The order and the branches

1. **L, layout** (alone, first): creates the module, the zone stubs and the test file. Branch `needle-sky-64-build`.
2. **P, own pieces** (after L): the compositions more than one zone uses. Same branch, after L.
3. **Zones in parallel** (after P), each in its own worktree branched from P's commit: F floor, C court, A avenues,
   V1 bar, V2 tea, V3 gallery, V4 garden, R promenade. Each touches only its own file.
4. **S, signs** (when b6 and b5's text field on rows lands): `signs.rs`.
5. The builder merges the zone branches onto `needle-sky-64-build` (separate files, clean merges), runs the crate's
   fit-out test once, and lands with one land.sh run as its own range. Then one `moonlight-writer` turn through b6's
   expected diff and one Play, both cleared with the director.

## Coverage: every row of the plan's sections 4 and 6, once

| Plan row (section 4 or 6) | Brief | Element (zone.n) |
|---|---|---|
| Floor tiles, joints, wedge cuts, brass border strips, the mouth's bevelled threshold | F | 0.0 |
| Soffit beams (30 pitch both ways, perimeter beam, ends stopped at the shell's keep-out) | F | 0.0 |
| Court rafts (4, 22 x 22) | C | 1.0 |
| Shell cladding (walnut slats, skirting, crown; mouth face and the lift wall's bay clear) | C | 1.0 |
| Concierge desk, console, moon jar; city model (hero); court vitrines and benches; bamboo grove with benches; court rugs | C | 1.0 |
| Avenue rafts (16), avenue floor glow strips (Neon only) | A | 2.0 |
| Island bar; bar stools (40); lounge clusters (bar's 10, eight with a brass lamp); horseshoe booths (4); standing groups (4); bar rafts (6); bar pendants (12); back-bar strips; bar cells' planters, slat screens, sideboard or station | V1 | 3.0 |
| Tea counter with 8 stools; kumiko tea rooms (10, pendant each); tea tables (6); bench booths (4); tea rafts (6); tea cells' planters, screens, station | V2 | 4.0 |
| Art screen (hero); display-wall pairs (6) with scrolls and picture lights; vitrine groups (9, case glow); library alcoves (2, lamps); gallery lounge clusters (4); gallery rafts (8); gallery cells' planters and screens | V3 | 5.0 |
| Reflecting pool; planted beds (10, lanterns); oak tea decks (2); garden lounge clusters (6); pergolas (8); garden uplights (24, recessed, `GardenUplight`); garden path glow strips; moss | V4 | 6.0 |
| Glass line (skirting shoe, head trim, pier base and head lines); brass lean rail; promenade canopies (3 per face, hanji fill `Panel` on the bay's); hanji-bay long bench and two bamboo planters; view bays' benches and telescopes; west face's viewing steps (face 4 only) | R | 7.face |
| Downlights (184 in all, one in five with a `HwaWalkDown` light): each zone places its own under its rafts' gaps and routes; the brief reports its count | each zone | its zone |
| Sign plates (24, plan section 13): each plate goes in the element of the zone it stands in (court 1.0, avenues 2.0, venues 3.0 to 6.0, the west steps' pair 7.4) | S | as listed |

Compositions in `own.rs` (P): lounge cluster (bar, gallery, garden), planter with potted tree and planter with bamboo
if `pieces` has no such composition (bar, tea, gallery, court, promenade), the bench with back rail in its three lengths
(court, gallery, promenade, garden beds) if `pieces` has none, the raft and canopy hung at a height with its glow
diffuser and `RaftDown` carrier (court, avenues, venues, promenade), the downlight with or without its light, and the
sign plate (brass frame, black plate, washer light) for S. Anything else stays in its zone's file.

## L: layout (files `needle_sky.rs`, `needle_sky/layout.rs`, `tests/fitout_needle_sky.rs`)

- Transcribe `footprints.md` mechanically into `layout.rs` as data (every row: key, zone, kind, plan x, y, w, d, yaw),
  with a test that the row count equals the table's and that the zone counts match it. Kinds are a constant table, not
  strings at use sites.
- Reserve the keep-outs first, in one named place each (`keepout` crate): b6's lobby and shell, floor to soffit,
  **provisional** at plan x 2236 to 2264, y -219 to -181, held as one constant block so item 30's size swaps in and the
  checks simply rerun; the 12-wide clear mouth east of x 2263.817; the primary routes (the court ring 12 wide round the
  shell, the four avenues 16 wide on the axes, the promenade apothem 197 to 211); the 32 piers and the glass, grown by
  6. Frame values (tower axis plan (2252.067, -200), inner glass apothem 226.5, floor 3,010, clear height 56) come from
  the crate's NEEDLE tables, never retyped; any not found there is reported.
- The four README section 4 checks as the test, reusing the crate's flood (`src/checks/grid.rs` `Area`, `Walk`,
  `Surface`, obstacles; `src/checks/walks.rs`), never a new flood: 12-wide routes reach the 40 targets of plan section 3
  from the mouth; every footprint reached by a 6-wide aisle; least gap between groups at least 6 (a promenade bay's set
  counts as one group, plan section 3); every piece at least 6 from the glass and the piers.
- The module root: the zone list, one stub per zone returning no rows, the merge into the skeleton's `Fitout` entry
  **[skeleton]**, and the cross-zone tests in the test file: every row at or above `MIN_THICKNESS`, every finish key
  resolving, the part count within 49,000, and the Seat and light counts printed (not asserted).

## P: own pieces (file `needle_sky/own.rs`)

The compositions listed under Coverage, each a pure function of (plan origin, yaw, sizes, finish set) returning rows
and lights, built from `pieces` **[skeleton]**. Parts per unit from plan section 4 (lounge cluster 224, raft 67 to 70,
avenue raft 40, canopy 70, bench 14, planter 41 or 32, downlight 5, sign plate 6) are the guide; the report gives each
composition's real count. A unit test per composition checks its own rows' bounds stay inside the footprint it is
given.

## F: floor and soffit (file `needle_sky/floor.rs`, element 0.0)

Plan section 4's floor and soffit beam rows. Tiles 16 x 16 in the court, avenues and promenade, 8 x 8 in the venues,
joints at `MIN_THICKNESS`, wedge half-tiles at the octagon's diagonal faces, brass border strips between fields; the
floor's top 3,010.2 over the stone course, ramping down to the lobby's 3,010 at the mouth line with no lip (a bevelled
threshold 1 deep), stopping at b6's floor and the shell's keep-out. Tiles stop `COPLANAR_SET` short of the glass line's
shoe (R) and the piers. Soffit beams oak 2 x 3 on the venues' 30 pitch both ways under the head stone at 3,066, a
perimeter beam inside the glass head, lines crossing the shell stopped at its keep-out. About 2,250 parts.

## C: court (file `needle_sky/court.rs`, element 1.0)

The four corner footprints (`court.model`, `court.concierge`, `court.vitrines`, `court.bamboo`), the court's four rafts
(22 x 22 at 3,034), the shell cladding on its three blind outer faces (to the door-head datum, `COPLANAR_SET` off b6's
walls; the mouth face and the lift wall's bay clear; parametric on L's shell keep-out), court rugs, and the court's
downlights. The city model is the floor's hero (plan section 2): the stadium and the three towers on a plinth, 340
parts; its detail comes from the Fable design note. Lights: `LiftVaseSpot`, `LiftPlanterSpot`, `CaseGlow`, `RaftDown`.
About 1,300 parts plus the cladding's 260.

## A: avenues (file `needle_sky/avenues.rs`, element 2.0)

Four rafts per avenue (12 x 24 at 3,034, 16 in all, `RaftDown` each), the recessed Neon floor glow strips along each
avenue's edges (no light, housing and lens, flush with F's tiles and set `COPLANAR_SET` apart from them), and the
avenues' downlights. Nothing stands in the 16-wide avenue. About 1,000 parts.

## V1 to V4: the venues (files `bar.rs`, `tea.rs`, `gallery.rs`, `garden.rs`; elements 3.0 to 6.0)

Each venue builds its footprints from `layout.rs` (one function per cell kind, called per footprint), its rafts or
pergolas over pairs of cells (30 x 54 at 3,034), its cells' planters, slat screens and service pieces inside the
footprints (plan section 3 "What a footprint holds"), its pendants, lamps, picture lights and case glows (plan section
6), and its downlights. Piece construction and parts per unit from plan section 4.

- **V1 bar** (about 10,000): the island bar (a ring of four counters with under-bars, an 8-wide staff aisle inside
  entered by a 6-wide gap at the south-east corner, back-bars on a central block with bottles, `BackBar` strips, 40
  stools outside), 10 lounge clusters, 4 horseshoe booths, 4 standing groups, 12 `Lantern` pendants, 8 `Lamp`s.
- **V2 tea** (about 9,100): the tea counter (counter, back-bar, 8 stools), 10 kumiko tea rooms (screens on three sides,
  the fourth open its full 24 to the aisle, a low table, four floor seats, a byeongpung, a tea setting, a `Lantern`
  pendant), 6 tables for four, 4 bench booths.
- **V3 gallery** (about 8,700): the art screen (hero, 243 parts), 6 display-wall pairs in an L (each wall 20 long and
  14 high, banded, skirting, crown, 2 scrolls with `PictureLight`s; benches 6 off the walls), 9 vitrine groups of six
  plinths with a bench and rug (`CaseGlow`; `P:Glass` only on the cases), 2 library alcoves (shelves with books, wing
  chairs, table, rug, `Lamp`), 4 lounge clusters.
- **V4 garden** (about 8,700): the reflecting pool (coursed coping, opaque `P:Water`, stepping stones, rocks, four
  lanterns, edge planting), 10 planted beds (coursed stone edge, five 60-part trees, bamboo, azaleas, rocks, ground
  cover, a stepping path, two `Seokdeung` lanterns, a bench), 2 oak tea decks, 6 lounge clusters, 8 pergolas, 24
  recessed `GardenUplight`s flush in the beds, path glow strips, moss. The uplights go through the same light path as
  `src/game/park/lights.rs` (the carrier and its tag), so `Sky.DayNight`, which finds lights by its CollectionService
  tag and the light's kind name anywhere in the place, switches them at dusk; the Sky Garden's ceiling dimming
  (`SkyCeilingGlow`) reaches only the Sky Garden and doesn't apply here.

## R: promenade (file `needle_sky/promenade.rs`, elements 7.0 to 7.7)

Per face (the `prom.<face>.*` footprints): the glass line (skirting shoe and head trim per bay between piers, brass
base and head lines on each pier's inside face, all stopped `COPLANAR_SET` short of the glass and piers, which stay
b7's and the lowering's), the brass lean rail on posts between piers, three slat canopies at 3,040 (58 x 20 over the
hanji bay with its `Panel` fill, 46 x 20 over each view bay, apothem 200.5 to 220.5, the end ones stopping 82 from the
face's middle), the hanji bay's long bench between two bamboo planters, each clear third's two viewing benches and a
telescope (24 parts, brass and steel), and on the west face (4) the two oak viewing steps (two 1-stud risers) in place
of the benches. Nothing in the 12-wide circuit (apothem 197 to 211). About 3,800 parts.

## S: signs (file `needle_sky/signs.rs`)

The 24 plates of plan section 13, texts exactly as listed (Korean then English, one row, no middle dot; the SKY DECK
text read from `Kit.Lifts.TowerFloors.SkyFloor`, CONVERGENCE from the stadium's Kit name, never retyped), each a P sign
plate whose text goes in the skeleton's signs list **[skeleton]**, sized by `Kit.Display`'s world-display spacing
(margin and padding, nothing touching an edge). Waits on b6 and b5's text field on rows.
