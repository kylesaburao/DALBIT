# needle-lobby: NEEDLE's ground hall fit-out (brief 64 item 32, step 1 plan)

Builder: needle-lobby. Brief: `docs/detail-notes/64/fitout-brief.md`. Render: `lobby-plan.png` (source `lobby-plan.svg`)
in this folder. No code exists yet; nothing is built until the director releases it.

## 1. The floors

NEEDLE has one lift stop at street level: `Lobby` (z 0), bank `Core`, 2 cars (`studio/context/SeoulPlanTowers.luau`
`Lifts.Needle.Lobby`). Its other stop, `SkyFloor` (z 3,010), is needle-sky's. Below's service lift also lands in the
hall (`ServiceLiftA_LOBBY`, z 0, at the `Lobby.Heads` path, `studio/context/SeoulPlanBelow.luau`); its landing strip is
inside my floor and is kept clear (section 7, item 4).

Every number is in the plan frame (plan x east, plan y north, z above the street; world = (x, z - 2000, -y)). Sources:
the crate `tools/rs/seoul-facades` and the committed pages at main ec34c6f22, and a read-only look at MOONLIGHT.

| Thing | Plan x | Plan y | z | Owner |
|---|---|---|---|---|
| Hall: block 0, a 550 octagon with 82.5 chamfers, centre (2252.067, -200) | 1977.067 to 2527.067 | -475 to 75 | floor 0, slab foot 88 | b6 |
| Hall glass, one pane per face | on the outline | | 0 to 110 | b6, b7 |
| Street portal, 14 wide, 12 high, east face | 2527.067 | -130 to -116 | 0 to 12 | b6 |
| LiftLobby box (mouth open to the east, 26 wide) | 2240.317 to 2263.817 | -215 to -185 | to 14.5 | b6 |
| Lift mouth | 2263.817 | -213 to -187 | 0 to 14 | b6 |
| Junction bay glass (drum side) | 1995.067 | -315.5 to -84.5 | 0 to 110 | b6 |
| Below stair opening; arrival edge on its east side | 1995.507 to 2024.507 | -186 to -168 | 0 | b6 |
| Service lift shaft and landing strip | 1993.507 to 2025.507 | -153.5 to -138.5 | 0 | b6, Below |

**As built today** (MOONLIGHT, read-only): the `Lobby` element holds 73 parts (23 floor slabs, the 39-part LiftLobby,
11 Heads parts), 2 Lights and no Seat. There is no reception, seating, sign or planting, and no ceiling finish: the
hall is one 88-high room with the lift box standing free in the middle.

**What b6's item 30 changes here** (b6's message to the six builders, 2026-11-12; nothing committed yet):
- 30.3: a core of house core walls goes behind and round the LiftLobby from the floor to the 88 slab. NEEDLE's lobby
  keeps its frame (270) and its mouth. The core's outer size is to come from b6.
- 30.1 (waiting on the user): a stone infill, a passage floor from the drum seam and a framed glass door at least
  12 wide in the junction bay glass, in the joint around plan (1938..1979, -286..-114). The door's plan y is to be
  checked; the render assumes y -200, on the tower's axis.
- 30.2 (ground gaps) is outside the hall and is b5's Site.

## 2. Programme

A megatall's ground hall in 2100 Seoul: a quiet, dark, warm room in the house's language (README sections 1, 7, 8, 9),
read as low oak pavilions standing free in a tall stone hall, the way the restaurant's main floor is rafts at +24
under a 48 soffit (README section 3). Light is hidden and warm; plants are one gesture per space (section 10).

Local frame used below and in the render: u = plan x - 2252.067, v = plan y + 200.

**Clear walks** (README section 4: primary routes at least 12; all are wider):
- Avenue, 24 wide: from the street portal west to the spine (plan y -135 to -111, x 2276.1 to 2527.1).
- Spine, 24 wide, north to south past the lift mouth (plan x 2276.1 to 2300.1).
- Core ring, 21 to 36 wide, round the core; the lift mouth's forecourt is its east side (36 deep, 80 long).
- Stadium walk, 16 wide, from b6's stadium door to the core ring (plan y -208 to -192).
- East axis, 16 wide, from the lift mouth to the east glass.
The Below stair's arrival edge and the service lift's landing strip open onto 30 or more of clear floor.

**Zones** (keys as in the render; every seating group stands free of the walls):
- Z1 Threshold: the portal's inside: planters with maples and stone lanterns flanking, an inlaid mat field.
- Z2 Reception: a concierge desk facing the avenue, a slat screen with the name plate and a backlit hanji field behind.
- L1 to L9 Lounges: nine pavilions, 32 square, alternating a sofa group (A) and a club-seat group (B).
- Z4 Lobby bar (an 18+ game): a 40-long bar, 14 stools, a back bar of bottles, standing tables, four nook benches.
- T1 to T3 Tea rooms: three screened pavilions with a low table and floor seats.
- Z5 Library and Z8 Work lounge: shelving, wing chairs and club seats, reading tables and lamps.
- Z6 Winter bed and Z7 Garden court: an indoor stone and maple garden with a pool, stepping stones, bamboo and benches.
- Z9 Stadium info, Z13 Stadium benches, Z10 Coat and luggage: the stadium side's counter, queue rails, benches, racks.
- Z11 Gallery and Z12 annex: vitrines, ink scrolls under picture lights, folding screens, vase plinths, benches.
- Lift forecourt: consoles with moon jars, bamboo planters and benches beside the mouth; a hero moon on the core's
  east face over the mouth, seen from the portal down the avenue.
- Perimeter: twenty planter and bench modules, 8 in from the glass at the pier-bay centres.

## 3. What gets built, by kind

Parts per piece are the restaurant's, counted from an offline build of `studio/build/Build` at main (a helper's
harness over the gates' mock build; 54,914 parts in all).

| Kind | Restaurant counterpart (constructor) | Parts each | Count here | Parts |
|---|---|---|---|---|
| Wall cladding on the core: stone wainscot, walnut slats on backing to 24, stone panels with reveals above | `Core.luau cladWall` (145 per lift hall) | | 1 core | 301 |
| Ceiling at 88: downstand ribs on the pier lines (77 pitch), 45 coffers each with 4 reveals, a 38-slat field and 4 recessed downlights | `Core.luau slatCeiling`, `Fitout.luau soffit` and `downlight` (5) | 62 per coffer | 12 ribs, 45 coffers | 2,802 |
| Floor: joint lines at 16 pitch, brass inlay fields at the walks' crossings | `Surfaces.luau tileField`, `Architecture.luau inlays` (37) | | 78 lines, 7 fields | 337 |
| Perimeter sill and brass line at the glass foot | `Architecture.luau walls` skirting | 2 per face | 8 faces | 16 |
| Pavilion: 4 posts with shoes and caps, beams, fascia, 34 roof slats, 4 downlights | `Raft.luau raft` (70 to 190) | 90 | 23 | 2,070 |
| Reception desk, three modules with props | `Hall.luau Hall.desk` (5) and `deskProps` (20) | 25 | 3 | 75 |
| Name plate | `Fitout.luau wordmark` | 2 | 1 | 2 |
| Slat screen; backlit hanji field | `Fitout.luau slatScreen` (17); `Hall.luau moonField` (22) | | 3; 1 | 73 |
| Sofa group: sofa, 2 armchairs, rug, inlaid table, side table, lamp, 2 planters, props | `Hall.luau waitingLounge` (139), `Fitout.luau loungeChair`, `rug`, `loungeTable`, `roundTable`, `floorLamp`, `planter` | 237 | 5 | 1,185 |
| Club group: 4 club seats, rug, 2 round tables, lamp, 2 planters, props | the same family (club seat 26) | 238 | 5 | 1,190 |
| Bar: counter, 14 bar stools, bottle wall, standing tables, nook benches, pendants, foot rail | `Furniture.luau barStool` (38), `Hall.luau wineWall` (305), `Fitout.luau standingTable` (3), `banquette` (37), `footRail` (9), stair pendant (11) | | 1 | 1,152 |
| Tea room: 2 kumiko screens, low table, 4 floor seats, lantern, planter | `Fitout.luau screen` (75), `loungeTable` (36), `Hall.luau lantern` (21) | 264 | 3 | 792 |
| Library and work lounge: sideboards, wing chairs, club seats, tables, lamps, rugs | `Fitout.luau sideboard` (27), `loungeChair` wing (31) | | 2 | 978 |
| Garden court and winter bed: coursed stone kerbs, stepping stones, pool, maples, bamboo, moss, stone lanterns, benches | `Hall.luau livingWall`, `planters`, `seokdeung` (11), `Circulation.luau bamboo` (32); floor 181's garden for the stone (729 coursed blocks) | | 2 | 3,830 |
| Gallery: vitrines, ink scrolls with picture lights, folding screens, vase plinths, benches | `Circulation.luau hallVitrine` (18), the ink scroll (52 to 65), `Fitout.luau byeongpung` (30), `Hall.luau vasePlinths` (9), `hallBench` (9) | | 2 | 1,334 |
| Stadium side: info counter, lean rails, benches, standing tables, coat racks, luggage shelves | `Hall.desk`, `Fitout.luau ledge` (9), `hallBench` (9), `coatRack` (9), `sideboard` | | 3 | 426 |
| Lift forecourt: 2 consoles with jars, 2 bamboo planters, 2 benches, inlay | `Circulation.luau hallConsole` (20), `bamboo` (32), `hallBench` (9) | | 1 | 159 |
| Hero moon | `Moon.luau Moon.build`, 96-cell plan | 1,060 | 1 | 1,060 |
| Hanji lanterns along the avenue | `Hall.luau lantern` | 21 | 12 | 252 |
| Perimeter module: planter with tree, 2 benches, uplight | `Fitout.luau planter` (25), `hallBench` (9) | 45 | 20 | 900 |
| Threshold: 2 planters, 2 stone lanterns, plinths, inlaid mat | as above | | 1 | 115 |
| Sign plates (directory, floor number, stair and lift plates, wayfinding to the stadium and street) | `Circulation.luau sign`, `directory` | 1 | 14 | 14 |

The split by kind sums to 19,063; the per-zone table in section 4 (19,167) governs, the difference being props
counted per zone.

Not built by me: call panels, directory plates on the lift wall, car doors and staff teleports (studio/lifts builds
them at run time); the LiftLobby, the core, the passage and its door, the floor slab, the portal (b6); glazing, trim
and pier chamfers (b7).

## 4. Part estimate

Per zone (areas are the zones' rectangles):

| Zone | Plan x | Plan y | Area | Parts | Lights | Seats | Parts per 100 sq |
|---|---|---|---|---|---|---|---|
| Z1a Threshold N | 2495.1 to 2519.1 | -111.0 to -103.0 | 192 | 39 | 2 | 0 | 20 |
| Z1b Threshold S | 2495.1 to 2519.1 | -143.0 to -135.0 | 192 | 76 | 2 | 0 | 40 |
| Z2 Reception | 2372.1 to 2420.1 | -184.0 to -148.0 | 1728 | 402 | 8 | 2 | 23 |
| L1 Lounge A | 2316.1 to 2348.1 | -180.0 to -148.0 | 1024 | 327 | 2 | 4 | 32 |
| L2 Lounge B | 2444.1 to 2476.1 | -180.0 to -148.0 | 1024 | 328 | 2 | 4 | 32 |
| L3 Lounge A | 2316.1 to 2348.1 | -256.0 to -224.0 | 1024 | 327 | 2 | 4 | 32 |
| L4 Lounge B | 2380.1 to 2412.1 | -256.0 to -224.0 | 1024 | 328 | 2 | 4 | 32 |
| L5 Lounge A | 2444.1 to 2476.1 | -256.0 to -224.0 | 1024 | 327 | 2 | 4 | 32 |
| L6 Lounge B | 2316.1 to 2348.1 | -320.0 to -288.0 | 1024 | 328 | 2 | 4 | 32 |
| L7 Lounge A | 2380.1 to 2412.1 | -320.0 to -288.0 | 1024 | 327 | 2 | 4 | 32 |
| L8 Lounge B | 2444.1 to 2476.1 | -320.0 to -288.0 | 1024 | 328 | 2 | 4 | 32 |
| L9 Lounge A | 2448.1 to 2480.1 | -84.0 to -52.0 | 1024 | 327 | 2 | 4 | 32 |
| Z4 Lobby bar | 2348.1 to 2428.1 | -88.0 to -32.0 | 4480 | 1332 | 14 | 26 | 30 |
| T1 Tea room | 2316.1 to 2348.1 | -12.0 to 20.0 | 1024 | 354 | 2 | 4 | 35 |
| T2 Tea room | 2364.1 to 2396.1 | -12.0 to 20.0 | 1024 | 354 | 2 | 4 | 35 |
| T3 Tea room | 2412.1 to 2444.1 | -12.0 to 20.0 | 1024 | 354 | 2 | 4 | 35 |
| Z5 Library | 2316.1 to 2412.1 | -400.0 to -352.0 | 4608 | 780 | 6 | 6 | 17 |
| Z6 Winter bed | 2436.1 to 2484.1 | -384.0 to -352.0 | 1536 | 230 | 3 | 0 | 15 |
| Z7 Garden court | 2052.1 to 2180.1 | -416.0 to -288.0 | 16384 | 3600 | 12 | 8 | 22 |
| Z8 Work lounge | 2196.1 to 2260.1 | -400.0 to -336.0 | 4096 | 558 | 4 | 8 | 14 |
| Z9 Stadium info | 2036.1 to 2076.1 | -248.0 to -224.0 | 960 | 272 | 6 | 4 | 28 |
| Z10 Coat and luggage | 2036.1 to 2084.1 | -176.0 to -144.0 | 1536 | 230 | 4 | 2 | 15 |
| Z11 Gallery | 2052.1 to 2180.1 | -96.0 to 0.0 | 12288 | 1270 | 16 | 8 | 10 |
| Z12 Gallery annex | 2196.1 to 2260.1 | -80.0 to 0.0 | 5120 | 424 | 4 | 4 | 8 |
| Z13 Stadium benches | 2092.1 to 2180.1 | -184.0 to -160.0 | 2112 | 104 | 0 | 6 | 5 |
| Floor joint grid and inlays (TowerJoint strips 16 pitch, brass inlay fields) | hall-wide | | | 337 | 0 | 0 | |
| Ceiling at 88: 12 ribs, 45 coffers (4 reveals, 38 slats, 4 downlights x5) | hall-wide | | | 2802 | 45 | 0 | |
| Core cladding (wainscot, slats to 24, stone panels above, on b6's core) | hall-wide | | | 301 | 0 | 0 | |
| Hero moon on the core's east face (96-cell plan) | hall-wide | | | 1060 | 1 | 0 | |
| Lift forecourt: 2 consoles with jars, 2 bamboo planters, 2 benches, inlay | hall-wide | | | 159 | 6 | 2 | |
| Avenue lanterns, 12 hanji lanterns | hall-wide | | | 252 | 12 | 0 | |
| Perimeter modules x20 (planter with tree, 2 benches, uplight) | hall-wide | | | 900 | 20 | 40 | |
| Perimeter sill and brass line, 8 faces | hall-wide | | | 16 | 0 | 0 | |
| Sign plates (text pending the rows change) | hall-wide | | | 14 | 0 | 0 | |
| **Total** | | | zones 67520 | **19167** | **189** | **164** | |

**How it was got.** Each zone is a list of the restaurant's pieces at the restaurant's parts per piece (section 3);
the pavilion, the coffer and the garden are composed from the restaurant's raft, slat ceiling and planting pieces.
The restaurant's measured densities, for comparison: the main lift lobby 52 parts per 100 square studs without its
moon (331 parts on 640), the waiting lounge 81 (147 on 180.5), the main floor west of the portal 45 (15,720 on
34,560), the east wing's dining 69.

**The share.** The place is at 397,491 of 750,000; b7's pass is about 17,900, which leaves about 334,600 for the six
fit-out builders. This plan asks for **about 19,200 parts** (5.7% of that), 189 Lights and 164 Seats.

**Why not the restaurant's density over the whole floor.** The hall is about 288,900 square studs, five times the
restaurant's main floor. At the main floor's 45 per 100 it would take about 130,000 parts, and three ground halls at
that rate would pass the cap alone. So the furnished zones (67,520 square studs) are built from the restaurant's own
pieces at its fineness, and the walks between carry the construction detail (joints, inlays, the coffered ceiling,
the clad core, the perimeter). This is question 1 in section 6.

## 5. Lights

189 Light instances, none casting shadows (README section 9: accent lights cast none): 45 coffer fills, 105 in the
pavilions and zones, 20 perimeter uplights, 12 avenue lanterns, 6 at the lift forecourt, 1 behind the moon, and the
rest zone accents as in the table. Everything else that glows is Neon at low value in a recess (downlight discs,
slots), as in the restaurant. For scale: the restaurant holds 459 Lights, 111 of them on its main floor. No rule
gives a cap on Lights; the count is this plan's, for the user to see with the budget.

## 6. Departures from the accepted study, and questions for the user

The study (`docs/detail-notes/64/facade-3d.html`, `collar()`) draws the hall's glass, plinth, slab, piers and eave and
nothing inside the hall, so every piece here is an addition beside the study's pieces; none is moved or resized.
What a player could see differently from the study's views:

1. **The hall's density.** Proposed answer: zoned, as planned (about 19,200 parts), not the restaurant's density
   over all 288,900 square studs (about 130,000).
2. **Light behind the collar glass.** The study's collar glass is dark and b6's record says the collar glass gets
   no lit rooms. A furnished hall with 189 warm Lights will glow dimly through the dark glass at night. Proposed
   answer: accept it; the glass stays as drawn and no lit-room panel is added.
3. **A hero moon on the core** (the house's moon, 96-cell plan, about 12 in radius, centred about z 48). The
   restaurant's lift halls each carry one. Proposed answer: yes, one, over the lift mouth.
4. **A lobby bar** in the hall (an 18+ game). Proposed answer: yes.

## 7. Boundaries and open items

1. **b6, registration:** b6 lands one `Fitout` element kind and a stub per package; mine is
   `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` with its folder and tests. Element ids
   `seoul.towers.facade.towers.Needle.fitout.Lobby.<zone>.0`, Models at `Needle.Lobby.Fitout.<zone>`. No new row
   joins an existing element.
2. **b6, the core:** the cladding and the moon stand on the core's outer faces and need its size from 30.3. The
   stadium door's plan y and the passage's width come from 30.1; the stadium walk and Z9 move with it.
3. **b6, the floor:** the slab stays b6's. The joint lines and inlays are my rows, set into the top by an
   invisible amount with different-finish faces never coplanar (item 28's rule).
4. **Below's heads:** the stair, its guard, the service lift and its landing strip are kept as built and kept clear;
   I add nothing on them. To be agreed with b6: whether any plate or sill there is mine.
5. **b7:** b7 keeps the glass, its trim and the street-level pier chamfers. The perimeter sill at the glass foot is
   proposed as mine; to be agreed with b7 before any implementer starts.
6. **Signs:** rows can't carry a SurfaceGui or text today (b6). The 14 plates are counted, but their text needs a
   rows change in b5's `seoul-core` and the Luau reader, once for all six builders. Open item for the director.
7. **Finishes:** only existing entries: `Kit.SeoulTowers` finishes and the house palette keys the lift lobby already
   uses (BlackStone, Walnut, Concrete, Stainless, Glow, Hood). Oak, hanji, upholstery, leaf and brass need the house's
   entries to be readable from tower rows; any entry not yet readable is listed to b6 and the director, and no value
   changes.
8. **To be checked before building:** whether the hall glass pane across the portal is cut (the pages show one
   uncut pane on the east face; a review reported the portal open); which street the east face fronts.
9. **needle-sky:** no shared floor; the two packages share pieces' builders (the pavilion, seats, planters) in one
   module agreed between us, so the same chair is one function.

## 8. Files I'd add

- `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` and `needle_lobby/`: `layout.rs` (the zones, walks and
  keep-outs as data), `shell.rs` (ceiling, floor lines, core cladding, sill), `pavilion.rs`, `seating.rs`,
  `counters.rs` (reception, bar, info), `garden.rs`, `gallery.rs`, `moon.rs`, `lights.rs`, and tests beside each.
- Keep-outs reserved first (rules.md "Construction architecture"): the walks, the lift mouth, the Below heads'
  landings, the stadium door and the portal; every zone is placed against them, and one element per zone carries its
  fingerprint.
- `docs/builders/needle-lobby.md` (the area file) and this folder.
