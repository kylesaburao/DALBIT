# needle-lobby: NEEDLE's ground hall fit-out (brief 64 items 32 and 36, step 2 plan: the denser hall)

Builder: needle-lobby. Brief: `docs/detail-notes/64/fitout-brief.md`. Render: `lobby-plan.png` (source `lobby-plan.svg`)
in this folder. No code exists yet; the build starts once b6's `Fitout` skeleton is on main.

## 1. The floor

NEEDLE has one lift stop at street level: `Lobby` (z 0), bank `Core`, 2 cars (`studio/context/SeoulPlanTowers.luau`
`Lifts.Needle.Lobby`). Its other stop, `SkyFloor` (z 3,010), is needle-sky's. Below's service lift also lands in the
hall (`ServiceLiftA_LOBBY`, z 0, `studio/context/SeoulPlanBelow.luau`); its landing is kept clear.

Every number is in the plan frame (plan x east, plan y north, z above the street; world = (x, z - 2000, -y)). Sources:
the crate `tools/rs/seoul-facades` and the committed pages at main ec34c6f22, a read-only look at MOONLIGHT, and the
accepted study `docs/detail-notes/64/facade-3d.html` as on main at eeda0bd9d.

| Thing | Plan x | Plan y | z | Owner |
|---|---|---|---|---|
| Hall: block 0, a 550 octagon with 82.5 chamfers, centre (2252.067, -200) | 1977.067 to 2527.067 | -475 to 75 | floor 0, slab foot 88 | b6 |
| Hall glass, one pane per face | on the outline | | 0 to 110 | b6, b7 |
| Street portal, 14 wide, 12 high, east face; the band and the hall glass are both cut there (`ground/band.rs` `GLASS_OPENING`) | 2527.067 | -130 to -116 | 0 to 12 | b6; frame, threshold and lit head b7 (T1) |
| LiftLobby box (mouth open to the east, 26 wide) | 2240.317 to 2263.817 | -215 to -185 | to 14.5 | b6 |
| Lift mouth | 2263.817 | -213 to -187 | 0 to 14 | b6 |
| Junction bay glass (drum side, set back 18) | 1995.067 | -315.5 to -84.5 | 0 to 110 | b6 |
| Three stadium doors in the bay glass (item 34), centres | 1995.07 | -264.36, -200, -135.64 | | b6 |
| Below stair opening; arrival edge on its east side | 1995.507 to 2024.507 | -186 to -168 | 0 | b6 |
| Service lift shaft, moved 14.06 east (item 34.5, b5), 12 behind the north door's glass; landing east of it | shaft 2007.567 to 2027.567, landing to 2039.567 | -153.5 to -138.5 | 0 | b5, Below |

The shaft's row is today's shaft (1993.507 to 2013.507, landing to 2025.507) moved 14.06 east, as the director
reported b5's move; it is checked against b5's regenerated page before any implementer places the heads walk.

**As built today** (MOONLIGHT, read-only): the `Lobby` element holds 73 parts (23 floor slabs, the 39-part LiftLobby,
11 Heads parts), 2 Lights and no Seat. The hall is one 88-high room with the lift box standing free in the middle.

**What b6's item 30 changes here:** 30.3 puts a core of house core walls behind and round the LiftLobby from the floor
to the 88 slab (drawn as the LiftLobby box plus 4, a provisional b6 called fair). 30.1 (accepted, item 34) puts a
stone seat, a passage and the three framed glass doors in the junction bay; the centre door is the wide one, the
outer two are about 7.5 to 13 clear between the housed columns' casings. 30.2 (ground gaps) is outside the hall.

## 2. Programme

A megatall's ground hall in 2100 Seoul: a dark, warm room in the house's language (README sections 1, 7, 8, 9), read
as a town of low oak pavilions (roofs at 24) under a tall coffered stone ceiling, the way the restaurant's main floor
is rafts at +24 under a 48 soffit (README section 3). The user's answer on density is "Denser" (brief 64 item 36.1:
"narrower walks, zones running to the glass"), so the walks are at the standard's widths, the bays stand 6 apart
(the standard's aisle) and run to 8 from the glass.

Local frame used in the render: u = plan x - 2252.067, v = plan y + 200. The tables give plan coordinates.

**Clear walks** (README section 4: primary routes at least 12). They are reserved first as keep-outs; no zone or
post stands in one. The one exception is the portal vestibule's canopy and two screens, which stand at the avenue's
mouth and leave 16 clear between the screens.

| Walk | Plan x | Plan y | Width |
|---|---|---|---|
| Avenue | 2280.1 to 2527.1 | -131.0 to -115.0 | 16 |
| Spine | 2276.1 to 2292.1 | -440.0 to 40.0 | 16 |
| Core ring N | 2218.1 to 2292.1 | -181.0 to -163.0 | 18 |
| Core ring S | 2218.1 to 2292.1 | -237.0 to -219.0 | 18 |
| Core ring W | 2218.1 to 2236.1 | -237.0 to -163.0 | 18 |
| Stadium walk | 1995.1 to 2218.1 | -207.0 to -193.0 | 14 |
| East axis | 2292.1 to 2527.1 | -206.0 to -194.0 | 12 |
| Heads walk | 2024.5 to 2056.1 | -193.0 to -153.5 | 32 |
| Landing walk | 2039.6 to 2056.1 | -153.5 to -138.0 | 16 |
| West concourse | 1995.1 to 2011.1 | -272.0 to -193.0 | 16 |
| North door walk | 1995.1 to 2056.1 | -138.0 to -122.0 | 16 |

- **Registered routes.** b6 agreed (2026-11-12) to register each hall's routes as waypoints with the `Fitout`
  skeleton. NEEDLE's (plan x, y), each leg inside a walk above:
  - street to lift, 12 wide: (2558, -123), (2284.1, -123), (2284.1, -200), the mouth stand (about 2270, -200);
  - centre stadium door to lift, 12 wide: (1995.1, -200), (2227.1, -200), (2227.1, -172), (2284.1, -172),
    (2284.1, -200), the mouth stand;
  - south door, 6 wide (an outer door is 7.5 to 13 clear): (1995.1, -264.4), (2003.1, -264.4), (2003.1, -200),
    then the centre door's route;
  - north door, 6 wide: (1995.1, -135.6), (2001.1, -131), (2048.1, -131), (2048.1, -200), then the centre door's
    route. It passes north of the moved shaft (whose north face is plan y -138.5).
- The core ring assumes b6's core is no larger than plan x 2236.1 to 2263.8, y -219 to -181; if 30.3's core is
  larger the ring moves out by the difference and the bays beside it shift with it.
- Lift forecourt: the ring's east side. A console with a moon jar and a bamboo planter stand each side of the
  mouth in the two 6 by 6 pockets against the core's east face (plan x 2263.8 to 2269.8, y -187 to -181 and -219
  to -213), never in front of the 26-wide mouth; 22 of walk stays clear in front of them.
- Heads: the heads walk gives 31 of clear floor east of the Below stair's arrival edge (plan x 2024.5, y -176 to
  -168); the landing walk gives 16 east of the service lift's landing. Nothing of mine stands on a landing. The
  stadium walk runs beside the stair's guard wall; a wall edging a walk is no obstruction.

**Zones** (keys as in the render; aisles between zones are 6 or more, checked for every pair; every zone is 6 or
more from the core, the Below heads and the vestibule, 2 or more from every walk, and 8 or more from the glass):

- Z2 Reception: 2 pavilion, 4 desk module with props, 4 slat screen, 1 backlit hanji field, 2 console with moon jar, 4 bench, 4 vase plinth, 2 planter with tree, 2 sideboard or shelf unit
- Z4 Lobby bar: 2 pavilion, 2 bar or info counter, 28 bar stool, 2 bottle wall, 8 standing table, 8 nook bench, 12 pendant, 4 foot or lean rail, 8 round side table, 8 club seat
- Z5 Library: 2 pavilion, 16 sideboard or shelf unit, 10 wing chair, 4 inlaid low table, 4 round side table, 4 floor lamp, 3 rug, 6 table props set, 2 planter with tree
- Z6 Winter bed: 260 coursed stone kerb block, 5 maple, 90 moss mound or rock, 2 stone lantern, 3 garden step light, 4 bench, 30 stepping stone
- Z7 Garden court: 2600 coursed stone kerb block, 1800 garden paving tile, 160 stepping stone, 15 maple, 10 bamboo planter, 420 moss mound or rock, 1 pool (basin and water), 6 stone lantern, 8 bench, 4 garden step light
- Z8 Work lounge: 2 pavilion, 12 club seat, 4 inlaid low table, 4 round side table, 2 rug, 4 floor lamp, 4 slat screen, 4 table props set, 4 sideboard or shelf unit
- Z9 Stadium info: 1 pavilion, 1 bar or info counter, 4 foot or lean rail, 6 standing table, 4 bench
- Z10 Coat and luggage: 1 pavilion, 2 desk module with props, 10 coat rack, 6 sideboard or shelf unit, 4 bench, 2 slat screen
- Z11 Gallery: 2 pavilion, 12 vitrine, 16 ink scroll with picture light, 8 display wall (panel, base, cap, 2 returns), 4 folding screen, 12 vase plinth, 10 bench, 2 rug
- Z12 Gallery annex: 1 pavilion, 3 folding screen, 6 club seat, 1 rug, 3 round side table, 2 floor lamp, 6 vitrine, 2 table props set, 4 ink scroll with picture light, 2 display wall (panel, base, cap, 2 returns)
- Z13 Stadium benches: 12 bench, 4 stone lantern, 4 planter with tree, 6 standing table
- B001 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B002 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B003 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B004 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B005 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B006 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B007 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B008 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B009 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B010 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B011 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B012 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B013 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B014 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B015 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B016 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B017 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B018 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B019 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B020 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B021 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B022 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B023 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B024 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B025 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B026 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B027 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B028 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B029 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B030 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B031 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B032 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B033 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B034 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B035 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B036 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B037 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B038 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B039 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B040 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B041 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B042 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B043 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B044 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B045 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B046 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B047 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B048 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B049 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B050 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B051 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B052 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B053 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B054 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B055 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B056 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B057 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B058 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B059 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B060 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B061 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B062 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B063 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B064 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B065 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B066 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B067 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B068 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B069 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B070 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B071 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B072 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B073 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B074 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B075 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B076 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B077 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 4 ink scroll with picture light, 4 vitrine, 4 bench, 4 vase plinth, 1 folding screen
- B078 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B079 Reading bay: 1 pavilion, 5 sideboard or shelf unit, 4 wing chair, 2 round side table, 1 inlaid low table, 2 floor lamp, 1 rug, 3 table props set, 1 planter with tree
- B080 Game bay: 1 pavilion, 4 game table, 8 club seat, 1 rug, 2 brass table lamp, 2 slat screen, 2 table props set, 1 planter with tree
- B081 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B082 Lounge B: 1 pavilion, 6 club seat, 1 rug, 1 inlaid low table, 3 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
- B083 Tea room: 1 pavilion, 3 kumiko screen, 2 inlaid low table, 8 floor seat, 2 brass table lamp, 2 vase plinth, 2 table props set, 1 bamboo planter
- B084 Lounge A: 1 pavilion, 2 sofa, 2 armchair, 1 rug, 1 inlaid low table, 2 round side table, 1 floor lamp, 2 table props set, 2 slat screen, 2 vase plinth, 2 planter with tree, 2 bench
Bay types (84 bays, 32 square): Lounge A (two sofas and armchairs), Lounge B (six club seats), Tea room (kumiko
screens, low tables, floor seats, bamboo), Gallery bay (display walls carrying scrolls, vitrines, a folding
screen), Reading bay (shelves, wing chairs), Game bay (four inlaid game tables, club seats). Scrolls hang on the
display walls, two a side.

**Inside a bay** (README section 4: aisles between furniture groups at least 6; every seat reachable). A bay is 32
square with a 6-wide aisle on every side. Its pieces form one furniture group, or groups parted by a 6-wide
passage through the bay; no passage inside a bay is narrower than 6, and every seat faces an aisle, a passage or
its own table as the restaurant's waiting lounge does. Footprints (house sizes: sofa 10 by 3, armchair and club
seat 3 by 3, low and game table 10 by 5, round table 2 across, shelf unit 6 by 2, screen 8 by 0.5, planter 2.5
square, bench 4.5 by 0.85):
- Lounge A: the two sofas face across the low table with an armchair at each end, a group 16 by 14 on the rug at
  the centre; screens, plinths and planters at the four corners; the two benches on opposite edges facing out.
  9 or more clear all round the group inside the posts.
- Lounge B: six club seats round the low table, a group 16 by 16; the rest as Lounge A.
- Tea room: two halves, each a low table with four floor seats (10 by 11), parted by a 6-wide passage east to west;
  kumiko screens on three edges, the bamboo at a corner.
- Gallery bay: display walls and vitrines along the north and south edges (each band 4 deep), benches down the
  centre line, 9 clear each side of them.
- Reading bay: shelf units along two edges (2 deep), four wing chairs round the low table at the centre (14 by 14).
- Game bay: four sets of a game table with two club seats (each 11 by 5), one per quarter, parted by a 6-wide cross
  passage.
The layout module carries these footprints and the passage rectangles as keep-outs, so a piece that does not fit
fails at generation, not in the place.

Hall-wide:
- Ceiling: a hung ceiling in the 3 under b6's slab (85 to 88; the slab is not cut): downstand ribs on the pier lines
  (6 each way, 77 apart, the outer bays 82.5), 45 square coffers and the 4 corner bays halved by the chamfers, each
  with 4 reveals, a slat field, 4 recessed downlight rings round one hidden fill light, and 4 ceiling services
  (sprinkler, detector, speaker, diffuser). The centre bay's coffer is cut round the core, and the three west bays
  in the junction bay stop at its set-back glass and round the service shaft; they are priced as whole coffers.
- Floor: joint lines at the house's 8 pitch over b6's slab (69 each way, clipped at the slab's holes: the Below
  stair opening, the service shaft and the LiftLobby), and brass inlay fields where the walks cross; flush, with
  no lip at any door (b6's condition; the hall floors' treatment is being settled once for the lobby packages).
- Core cladding on b6's core: stone wainscot, walnut slats to 24, stone panels with reveals from 24 to 85.
- Hero moon (accepted, item 36.2) on the core's east face over the lift mouth, on the east axis.
- Walk kerbs: 48 low stone kerb blocks with a hidden wash strip along the avenue, the spine and the stadium walk.
- Portal vestibule, inside the portal: an oak canopy at 12 (plan x 2507.1 to 2525.1, y -130 to -116), two slat
  screens flanking it (at plan y -132 and -114), two sliding glass leaves parked open against the inside of the
  glass beside the cut (accepted, item 36.2), and a maple in a planter and a stone lantern each side.
- Glass foot: a stone skirting run with a brass line on the inside of each glass face (16 runs: the east face in
  two at the portal, north, south, four chamfers, the west face's two returns, the junction bay's two jambs and its
  set-back glass in four between the three doors), and twelve window ledges, each 12 long with a foot rail and
  three counter stools, at the glass between bays (the brown bars in the render).
- Pavilion sizes: a bay's pavilion is 32 square. In the named zones: Z2 two of 24 by 32; Z4, Z5 and Z11 two of 32
  square each; Z8 two of 24 by 32; Z12 one of 32 square; Z10 one of 32 by 24; Z9 one of 24 square over the
  counter. The smaller ones are priced at the 32-square pavilion's 90 parts.

## 3. What gets built, by kind

Parts per piece are the restaurant's, counted from an offline build of `studio/build/Build` at main (a helper's
harness over the gates' mock build; 54,914 parts in all). Composed pieces (the pavilion, the coffer, the garden's
stone, the display wall) are estimates built from the named restaurant pieces; the pavilion stands on its own four
posts. The furniture pieces come from b6's shared `src/game/fitout/pieces`; this table and section 4's are two
views of one list.

| Kind | Restaurant counterpart | Parts each | Count | Parts | Lights | Seats |
|---|---|---|---|---|---|---|
| pavilion | composed: 4 posts each with shoe and cap (12), 4 beams, 4 fascia, 16 roof slats each with 2 end caps as `Raft.luau raft` (48), a roof backing, 4 `Fitout.luau downlight` rings (20), 1 hidden fill carrier | 90 | 97 | 8730 | 97 | 0 |
| sofa | `Fitout.luau loungeChair` 2-seat sofa | 35 | 44 | 1540 | 0 | 88 |
| armchair | `Fitout.luau loungeChair` armchair | 22 | 44 | 968 | 0 | 44 |
| club seat | `Fitout.luau loungeChair` club seat | 26 | 232 | 6032 | 0 | 232 |
| wing chair | `Fitout.luau loungeChair` wing chair | 31 | 50 | 1550 | 0 | 50 |
| rug | `Fitout.luau rug` | 24 | 71 | 1704 | 0 | 0 |
| inlaid low table | `Fitout.luau loungeTable` | 36 | 83 | 2988 | 0 | 0 |
| round side table | `Fitout.luau roundTable` | 12 | 146 | 1752 | 0 | 0 |
| floor lamp | `Fitout.luau floorLamp` | 6 | 73 | 438 | 73 | 0 |
| table props set | `Hall.luau deskProps`, `Props.luau` (books, vase, tea lights, menus) | 30 | 170 | 5100 | 0 | 0 |
| slat screen | `Fitout.luau slatScreen` | 17 | 118 | 2006 | 0 | 0 |
| kumiko screen | `Fitout.luau screen` | 75 | 33 | 2475 | 0 | 0 |
| folding screen | `Fitout.luau byeongpung` | 30 | 17 | 510 | 0 | 0 |
| vase plinth | `Hall.luau vasePlinths` (plinth 3, vase 6) | 9 | 164 | 1476 | 0 | 0 |
| desk module with props | `Hall.luau Hall.desk` (5) and `deskProps` (20) | 25 | 6 | 150 | 6 | 0 |
| backlit hanji field | `Hall.luau moonField` | 22 | 1 | 22 | 1 | 0 |
| bar or info counter | `Hall.luau` coffee bar (45), `Hall.desk` | 60 | 3 | 180 | 6 | 0 |
| bar stool | `Furniture.luau barStool` | 38 | 28 | 1064 | 0 | 28 |
| bottle wall | `Hall.luau wineWall` (53 and 252 bottles) | 305 | 2 | 610 | 6 | 0 |
| standing table | `Fitout.luau standingTable` | 3 | 20 | 60 | 0 | 0 |
| nook bench | `Fitout.luau banquette` nook bench | 37 | 8 | 296 | 0 | 24 |
| pendant | `Circulation.luau stair` pendant | 11 | 12 | 132 | 12 | 0 |
| foot or lean rail | `Fitout.luau footRail`, `ledge` | 9 | 8 | 72 | 0 | 0 |
| floor seat | `Fitout.luau bench` scaled to one seat | 8 | 88 | 704 | 0 | 88 |
| brass table lamp | `Fitout.luau detailedLamp` | 6 | 42 | 252 | 42 | 0 |
| bench | `Circulation.luau hallBench` | 9 | 172 | 1548 | 0 | 172 |
| vitrine | `Circulation.luau hallVitrine` | 18 | 58 | 1044 | 58 | 0 |
| ink scroll with picture light | the ink scroll (52 to 65, `Ink.luau`) | 60 | 60 | 3600 | 60 | 0 |
| sideboard or shelf unit | `Fitout.luau sideboard` | 27 | 78 | 2106 | 0 | 0 |
| coat rack | `Fitout.luau coatRack` | 9 | 10 | 90 | 0 | 0 |
| console with moon jar | `Circulation.luau hallConsole`, `moonJar` | 20 | 4 | 80 | 4 | 0 |
| bamboo planter | `Circulation.luau bamboo` | 32 | 23 | 736 | 23 | 0 |
| planter with tree | `Fitout.luau planter`, `tree` | 25 | 116 | 2900 | 0 | 0 |
| stone lantern | `Hall.luau seokdeung` (its `Kit.Light.Seokdeung` light) | 11 | 14 | 154 | 14 | 0 |
| display wall (panel, base, cap, 2 returns) | `Architecture.luau panelled`, the wine wall's frame | 5 | 30 | 150 | 0 | 0 |
| window ledge with 3 counter stools and foot rail | the window ledge (`Fitout.luau ledge` 9, `footRail` 9, `Furniture.luau counterStool` 55 x3) | 183 | 12 | 2196 | 0 | 36 |
| glass-foot skirting run and brass line | `Architecture.luau walls` skirting | 2 | 16 | 32 | 0 | 0 |
| sliding glass leaf with track | `Walls.luau door` (the 14-wide sliding openings) | 2 | 2 | 4 | 0 | 0 |
| game table | `Fitout.luau loungeTable` with an inlaid board | 36 | 40 | 1440 | 0 | 0 |
| floor inlay field | `Architecture.luau inlays` | 37 | 9 | 333 | 0 | 0 |
| oak canopy | `Raft.luau raft` (small) | 40 | 1 | 40 | 2 | 0 |
| kerb wash block | `Hall.luau` kerb strips, `Fitout.luau cove` (3) | 3 | 48 | 144 | 48 | 0 |
| coursed stone kerb block | floor 181's garden stone (729 coursed blocks) | 1 | 2860 | 2860 | 0 | 0 |
| garden paving tile | floor 181's garden paving (about 815 tiles) | 1 | 1800 | 1800 | 0 | 0 |
| stepping stone | the Sky Garden's stepping stones | 1 | 190 | 190 | 0 | 0 |
| maple | `Fitout.luau tree` | 16 | 20 | 320 | 0 | 0 |
| moss mound or rock | `Hall.luau planters` ferns, garden rocks | 1 | 510 | 510 | 0 | 0 |
| pool (basin and water) | `Main.Water`, the hall's water channel | 14 | 1 | 14 | 2 | 0 |
| garden step light | `Fitout.luau sconce` (2) | 2 | 7 | 14 | 7 | 0 |
| hero moon | `Moon.luau Moon.build`, 96-cell plan | 1060 | 1 | 1060 | 1 | 0 |
| ceiling rib | `Fitout.luau soffit` reveals | 1 | 12 | 12 | 0 | 0 |
| ceiling service (sprinkler, detector, speaker or diffuser) | `Fitout.luau ceilingService` | 2 | 196 | 392 | 0 | 0 |
| coffer (4 reveals, 38 slats, 4 downlight rings of 5, 1 fill) | `Core.luau slatCeiling`, `Fitout.luau soffit`, `downlight` | 63 | 45 | 2835 | 45 | 0 |
| corner half coffer | the same, clipped on the chamfer | 45 | 4 | 180 | 4 | 0 |
| floor joint line | `Surfaces.luau tileField` joints | 1 | 162 | 162 | 0 | 0 |
| core wainscot run | `Core.luau cladWall` Wainscot | 1 | 12 | 12 | 0 | 0 |
| core slat (to 24) | `Core.luau cladWall` Slat | 1 | 170 | 170 | 0 | 0 |
| core slat backing | `Core.luau cladWall` SlatBacking | 1 | 3 | 3 | 0 | 0 |
| core stone panel (24 to 85) | `Architecture.luau panelled` | 1 | 110 | 110 | 0 | 0 |
| **Total** | | | | **68052** | **511** | **762** |

Restaurant kinds and where they are here: walls with skirting and trims (the core cladding; the glass-foot
skirting); ceilings (ribs, coffers and services; pavilion roofs); floor finishes and joints (lines, inlays, rugs,
garden paving); doors and frames (the portal's sliding leaves; its frame is b7's T1; the stadium doors and lift
doors are b6's); counters (reception, bar, info, coat desk, window ledges); seating; tables; planters; lights and
fittings; signage (below); rails (foot and lean rails; the stair guard is b6's); screens (slat, kumiko, folding).

**Signs, built when the rows' text field lands** (b6 and b5 add it for all the packages; the director,
2026-11-12), not in the totals: 2 name plates at the reception and the stadium info counter (`Fitout.luau
wordmark`, 2 parts each), 14 sign plates (directory, floor number, stair and lift plates, wayfinding to the
stadium and the street; `Circulation.luau sign`, `directory`, 1 part each) and 4 exit signs (`Circulation.luau
exitSign`, 3 parts each) at the portal, the stadium doors, the Below stair and the service lift: 30 parts.

Not built by me: call panels, directory plates on the lift wall, car doors and staff teleports (studio/lifts builds
them at run time); the LiftLobby, the core, the passage and its doors, the floor slab, the portal cut (b6); glazing,
the portal's frame and pier chamfers (b7); the shared furniture kit (b6).

## 4. Part estimate

| Zone | Plan x | Plan y | Area | Parts | Lights | Seats | Parts per 100 sq |
|---|---|---|---|---|---|---|---|
| Z2 Reception | 2372.1 to 2420.1 | -184.0 to -148.0 | 1728 | 586 | 9 | 4 | 34 |
| Z4 Lobby bar | 2348.1 to 2428.1 | -88.0 to -32.0 | 4480 | 2766 | 24 | 60 | 62 |
| Z5 Library | 2316.1 to 2396.1 | -400.0 to -352.0 | 3840 | 1440 | 6 | 10 | 38 |
| Z6 Winter bed | 2436.1 to 2484.1 | -384.0 to -352.0 | 1536 | 524 | 5 | 4 | 34 |
| Z7 Garden court | 2052.1 to 2180.1 | -416.0 to -288.0 | 16384 | 5700 | 22 | 8 | 35 |
| Z8 Work lounge | 2196.1 to 2244.1 | -400.0 to -336.0 | 3072 | 1052 | 6 | 12 | 34 |
| Z9 Stadium info | 2036.1 to 2076.1 | -248.0 to -224.0 | 960 | 240 | 3 | 4 | 25 |
| Z10 Coat and luggage | 2084.1 to 2132.1 | -176.0 to -144.0 | 1536 | 462 | 3 | 4 | 30 |
| Z11 Gallery | 2052.1 to 2148.1 | -96.0 to -32.0 | 6144 | 1762 | 30 | 10 | 29 |
| Z12 Gallery annex | 2196.1 to 2244.1 | -80.0 to -32.0 | 2304 | 826 | 13 | 6 | 36 |
| Z13 Stadium benches | 2148.1 to 2204.1 | -184.0 to -160.0 | 1344 | 270 | 4 | 12 | 20 |
| B001 Lounge A | 2064.1 to 2096.1 | 34.0 to 66.0 | 1024 | 474 | 2 | 8 | 46 |
| B002 Lounge B | 2102.1 to 2134.1 | 34.0 to 66.0 | 1024 | 528 | 2 | 8 | 52 |
| B003 Tea room | 2140.1 to 2172.1 | 34.0 to 66.0 | 1024 | 573 | 4 | 8 | 56 |
| B004 Lounge A | 2178.1 to 2210.1 | 34.0 to 66.0 | 1024 | 474 | 2 | 8 | 46 |
| B005 Gallery bay | 2216.1 to 2248.1 | 34.0 to 66.0 | 1024 | 514 | 9 | 4 | 50 |
| B006 Lounge B | 2294.1 to 2326.1 | 34.0 to 66.0 | 1024 | 528 | 2 | 8 | 52 |
| B007 Reading bay | 2332.1 to 2364.1 | 34.0 to 66.0 | 1024 | 560 | 3 | 4 | 55 |
| B008 Game bay | 2370.1 to 2402.1 | 34.0 to 66.0 | 1024 | 597 | 3 | 8 | 58 |
| B009 Lounge A | 2408.1 to 2440.1 | 34.0 to 66.0 | 1024 | 474 | 2 | 8 | 46 |
| B010 Lounge B | 2026.1 to 2058.1 | -4.0 to 28.0 | 1024 | 528 | 2 | 8 | 52 |
| B011 Tea room | 2064.1 to 2096.1 | -4.0 to 28.0 | 1024 | 573 | 4 | 8 | 56 |
| B012 Lounge A | 2102.1 to 2134.1 | -4.0 to 28.0 | 1024 | 474 | 2 | 8 | 46 |
| B013 Gallery bay | 2140.1 to 2172.1 | -4.0 to 28.0 | 1024 | 514 | 9 | 4 | 50 |
| B014 Lounge B | 2178.1 to 2210.1 | -4.0 to 28.0 | 1024 | 528 | 2 | 8 | 52 |
| B015 Reading bay | 2216.1 to 2248.1 | -4.0 to 28.0 | 1024 | 560 | 3 | 4 | 55 |
| B016 Game bay | 2294.1 to 2326.1 | -4.0 to 28.0 | 1024 | 597 | 3 | 8 | 58 |
| B017 Lounge A | 2332.1 to 2364.1 | -4.0 to 28.0 | 1024 | 474 | 2 | 8 | 46 |
| B018 Lounge B | 2370.1 to 2402.1 | -4.0 to 28.0 | 1024 | 528 | 2 | 8 | 52 |
| B019 Tea room | 2408.1 to 2440.1 | -4.0 to 28.0 | 1024 | 573 | 4 | 8 | 56 |
| B020 Lounge A | 2446.1 to 2478.1 | -4.0 to 28.0 | 1024 | 474 | 2 | 8 | 46 |
| B021 Gallery bay | 1988.1 to 2020.1 | -42.0 to -10.0 | 1024 | 514 | 9 | 4 | 50 |
| B022 Lounge B | 2154.1 to 2186.1 | -42.0 to -10.0 | 1024 | 528 | 2 | 8 | 52 |
| B023 Reading bay | 2294.1 to 2326.1 | -42.0 to -10.0 | 1024 | 560 | 3 | 4 | 55 |
| B024 Game bay | 2434.1 to 2466.1 | -42.0 to -10.0 | 1024 | 597 | 3 | 8 | 58 |
| B025 Lounge A | 2472.1 to 2504.1 | -42.0 to -10.0 | 1024 | 474 | 2 | 8 | 46 |
| B026 Lounge B | 2004.1 to 2036.1 | -80.0 to -48.0 | 1024 | 528 | 2 | 8 | 52 |
| B027 Tea room | 2154.1 to 2186.1 | -80.0 to -48.0 | 1024 | 573 | 4 | 8 | 56 |
| B028 Lounge A | 2294.1 to 2326.1 | -80.0 to -48.0 | 1024 | 474 | 2 | 8 | 46 |
| B029 Gallery bay | 2434.1 to 2466.1 | -80.0 to -48.0 | 1024 | 514 | 9 | 4 | 50 |
| B030 Lounge B | 2472.1 to 2504.1 | -80.0 to -48.0 | 1024 | 528 | 2 | 8 | 52 |
| B031 Reading bay | 2004.1 to 2036.1 | -118.0 to -86.0 | 1024 | 560 | 3 | 4 | 55 |
| B032 Game bay | 2154.1 to 2186.1 | -118.0 to -86.0 | 1024 | 597 | 3 | 8 | 58 |
| B033 Lounge A | 2192.1 to 2224.1 | -118.0 to -86.0 | 1024 | 474 | 2 | 8 | 46 |
| B034 Lounge B | 2230.1 to 2262.1 | -118.0 to -86.0 | 1024 | 528 | 2 | 8 | 52 |
| B035 Tea room | 2058.1 to 2090.1 | -134.0 to -102.0 | 1024 | 573 | 4 | 8 | 56 |
| B036 Lounge A | 2096.1 to 2128.1 | -134.0 to -102.0 | 1024 | 474 | 2 | 8 | 46 |
| B037 Gallery bay | 2210.1 to 2242.1 | -156.0 to -124.0 | 1024 | 514 | 9 | 4 | 50 |
| B038 Lounge B | 2294.1 to 2326.1 | -166.0 to -134.0 | 1024 | 528 | 2 | 8 | 52 |
| B039 Reading bay | 2332.1 to 2364.1 | -166.0 to -134.0 | 1024 | 560 | 3 | 4 | 55 |
| B040 Game bay | 2426.1 to 2458.1 | -166.0 to -134.0 | 1024 | 597 | 3 | 8 | 58 |
| B041 Lounge A | 2464.1 to 2496.1 | -180.0 to -148.0 | 1024 | 474 | 2 | 8 | 46 |
| B042 Lounge B | 2294.1 to 2326.1 | -240.0 to -208.0 | 1024 | 528 | 2 | 8 | 52 |
| B043 Tea room | 2332.1 to 2364.1 | -240.0 to -208.0 | 1024 | 573 | 4 | 8 | 56 |
| B044 Lounge A | 2370.1 to 2402.1 | -240.0 to -208.0 | 1024 | 474 | 2 | 8 | 46 |
| B045 Gallery bay | 2408.1 to 2440.1 | -240.0 to -208.0 | 1024 | 514 | 9 | 4 | 50 |
| B046 Lounge B | 2446.1 to 2478.1 | -240.0 to -208.0 | 1024 | 528 | 2 | 8 | 52 |
| B047 Reading bay | 2484.1 to 2516.1 | -240.0 to -208.0 | 1024 | 560 | 3 | 4 | 55 |
| B048 Game bay | 2082.1 to 2114.1 | -242.0 to -210.0 | 1024 | 597 | 3 | 8 | 58 |
| B049 Lounge A | 2120.1 to 2152.1 | -242.0 to -210.0 | 1024 | 474 | 2 | 8 | 46 |
| B050 Lounge B | 2158.1 to 2190.1 | -242.0 to -210.0 | 1024 | 528 | 2 | 8 | 52 |
| B051 Tea room | 2196.1 to 2228.1 | -272.0 to -240.0 | 1024 | 573 | 4 | 8 | 56 |
| B052 Lounge A | 2234.1 to 2266.1 | -272.0 to -240.0 | 1024 | 474 | 2 | 8 | 46 |
| B053 Gallery bay | 2294.1 to 2326.1 | -278.0 to -246.0 | 1024 | 514 | 9 | 4 | 50 |
| B054 Lounge B | 2332.1 to 2364.1 | -278.0 to -246.0 | 1024 | 528 | 2 | 8 | 52 |
| B055 Reading bay | 2370.1 to 2402.1 | -278.0 to -246.0 | 1024 | 560 | 3 | 4 | 55 |
| B056 Game bay | 2408.1 to 2440.1 | -278.0 to -246.0 | 1024 | 597 | 3 | 8 | 58 |
| B057 Lounge A | 2446.1 to 2478.1 | -278.0 to -246.0 | 1024 | 474 | 2 | 8 | 46 |
| B058 Lounge B | 2484.1 to 2516.1 | -278.0 to -246.0 | 1024 | 528 | 2 | 8 | 52 |
| B059 Tea room | 2082.1 to 2114.1 | -280.0 to -248.0 | 1024 | 573 | 4 | 8 | 56 |
| B060 Lounge A | 2120.1 to 2152.1 | -280.0 to -248.0 | 1024 | 474 | 2 | 8 | 46 |
| B061 Gallery bay | 2158.1 to 2190.1 | -280.0 to -248.0 | 1024 | 514 | 9 | 4 | 50 |
| B062 Lounge B | 2014.1 to 2046.1 | -286.0 to -254.0 | 1024 | 528 | 2 | 8 | 52 |
| B063 Reading bay | 2196.1 to 2228.1 | -310.0 to -278.0 | 1024 | 560 | 3 | 4 | 55 |
| B064 Game bay | 2234.1 to 2266.1 | -310.0 to -278.0 | 1024 | 597 | 3 | 8 | 58 |
| B065 Lounge A | 2294.1 to 2326.1 | -316.0 to -284.0 | 1024 | 474 | 2 | 8 | 46 |
| B066 Lounge B | 2332.1 to 2364.1 | -316.0 to -284.0 | 1024 | 528 | 2 | 8 | 52 |
| B067 Tea room | 2370.1 to 2402.1 | -316.0 to -284.0 | 1024 | 573 | 4 | 8 | 56 |
| B068 Lounge A | 2408.1 to 2440.1 | -316.0 to -284.0 | 1024 | 474 | 2 | 8 | 46 |
| B069 Gallery bay | 2446.1 to 2478.1 | -316.0 to -284.0 | 1024 | 514 | 9 | 4 | 50 |
| B070 Lounge B | 2484.1 to 2516.1 | -316.0 to -284.0 | 1024 | 528 | 2 | 8 | 52 |
| B071 Reading bay | 2004.1 to 2036.1 | -324.0 to -292.0 | 1024 | 560 | 3 | 4 | 55 |
| B072 Game bay | 1986.1 to 2018.1 | -362.0 to -330.0 | 1024 | 597 | 3 | 8 | 58 |
| B073 Lounge A | 1998.1 to 2030.1 | -400.0 to -368.0 | 1024 | 474 | 2 | 8 | 46 |
| B074 Lounge B | 2402.1 to 2434.1 | -422.0 to -390.0 | 1024 | 528 | 2 | 8 | 52 |
| B075 Tea room | 2440.1 to 2472.1 | -422.0 to -390.0 | 1024 | 573 | 4 | 8 | 56 |
| B076 Lounge A | 2186.1 to 2218.1 | -438.0 to -406.0 | 1024 | 474 | 2 | 8 | 46 |
| B077 Gallery bay | 2224.1 to 2256.1 | -438.0 to -406.0 | 1024 | 514 | 9 | 4 | 50 |
| B078 Lounge B | 2294.1 to 2326.1 | -438.0 to -406.0 | 1024 | 528 | 2 | 8 | 52 |
| B079 Reading bay | 2332.1 to 2364.1 | -438.0 to -406.0 | 1024 | 560 | 3 | 4 | 55 |
| B080 Game bay | 2052.1 to 2084.1 | -454.0 to -422.0 | 1024 | 597 | 3 | 8 | 58 |
| B081 Lounge A | 2090.1 to 2122.1 | -454.0 to -422.0 | 1024 | 474 | 2 | 8 | 46 |
| B082 Lounge B | 2128.1 to 2160.1 | -454.0 to -422.0 | 1024 | 528 | 2 | 8 | 52 |
| B083 Tea room | 2370.1 to 2402.1 | -460.0 to -428.0 | 1024 | 573 | 4 | 8 | 56 |
| B084 Lounge A | 2408.1 to 2440.1 | -460.0 to -428.0 | 1024 | 474 | 2 | 8 | 46 |
| Ceiling at 85 to 88 (hung under b6's slab) | hall-wide | | | 3419 | 49 | 0 | |
| Floor lines and inlays | hall-wide | | | 421 | 0 | 0 | |
| Core cladding | hall-wide | | | 295 | 0 | 0 | |
| Hero moon | hall-wide | | | 1060 | 1 | 0 | |
| Lift forecourt | hall-wide | | | 141 | 4 | 0 | |
| Walk kerb wash blocks | hall-wide | | | 144 | 48 | 0 | |
| Portal vestibule (inside the portal) | hall-wide | | | 187 | 4 | 0 | |
| Glass foot: skirting on 16 runs, 12 window ledges | hall-wide | | | 2228 | 0 | 36 | |
| **Total** | | | zones 129344 | **68052** | **511** | **762** | |
**How it was got.** Each zone is a list of pieces (section 2) at the parts per piece in section 3.

**Against the restaurant** (parts per 100 square studs). Measured in MOONLIGHT, every part inside a floor box: the
host area of the main floor's hall 13.0, the whole arrival hall 25.5 (2,863 on 11,232), a dining box 71. From the
offline build: the main lift lobby 52 without its moon, the main floor west of the portal 45. This plan: 68,052
parts on 288,900 square studs, 23.6 over the whole hall (the order the director named: the arrival hall's rate,
about 74,000); 60,157 of them on the zones' 129,344 square studs, 46.5; a bay 46 to 58.

**The share.** 68,052 parts, 511 Lights and 762 Seats, of the about 290,000 the user accepted across the five
fit-out floors (item 36.1).

## 5. Lights

511 Light instances (section 3's Lights column), each built with Shadows off (README section 9: accent lights
cast none; `Kit.light` defaults Shadows on, so the rows set it): 49 coffer fills, one hidden fill per pavilion (97),
48 kerb washes, the stone lanterns' own, and the fixtures' own (lamps, picture lights, cases, counters, pendants,
the moon). Downlight rings are Neon only, lit by the one hidden fill beside them (the director's call,
2026-11-12). Visible lamps (floor lamps, picture lights, table lamps, pendants, stone lanterns) are accepted
(item 36.2). For scale: the restaurant's main floor holds 111 Lights on 54,662 square studs, 0.20 per 100; this
hall holds 0.18 per 100.

## 6. Answers on record

The study draws nothing inside the hall; every piece here is an addition beside the study's pieces, and none is
moved or resized. The user's answers (brief 64 item 36) and the director's calls:
1. Density: "Denser"; this revision.
2. "Accept all": the lit hall seen through the collar glass, the hero moon, greenery beyond the one-gesture rule,
   the lobby bar, floor lamps and picture lights, the portal's sliding doors parked open.
3. Finishes: "Allow them": the house's finishes for interiors and furniture, the towers' own entries for the
   building, the tower hanji glow only as framed paper (the backlit hanji field and the kumiko screens are framed).
4. Downlights: one hidden fill each (the director).
5. Signs: built when the rows' text field lands (the director).
6. The north stadium door stays at its record centre; the shaft moved (item 34.5).

Nothing in this revision departs further from the study or from those answers.

## 7. Boundaries and open items

1. **b6, registration:** b6 lands one `Fitout` element kind, a stub per package, the shared `pieces` kit and the
   waypoint walks; mine is `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` with its folder and tests.
   Element ids `seoul.towers.facade.towers.Needle.fitout.Lobby.<zone>.<n>`; Models flat in the tower's container,
   `Needle.Fitout-Lobby-<zone>` (b6, 2026-11-12), named by the skeleton's function, never a literal.
   No new row joins an existing element. No implementer starts before the skeleton is on main.
2. **b6, the core and the doors:** the cladding and the moon stand proud of the core's outer faces in my own
   elements and need its size from 30.3; the west concourse, the north door walk, Z9 and the bays beside them
   take the doors' built positions from 30.1.
3. **b6, the slab:** the floor slab and the 88 slab stay b6's and are not cut. Different-finish faces are never
   coplanar (item 28's rule).
4. **Below's heads (b5):** the stair, its guard, the moved service lift and its landing are kept as built and
   clear; the shaft's numbers are checked against b5's page first.
5. **b7** (agreed 2026-11-12): T1 (the portal's frame, threshold and lit head) is b7's, within 1 of the cut's faces
   and outside the glass line; everything inside the hall glass is mine, starting 2 inside the glass line. T1 waits
   for b6's item 30, so the cut's position is taken from b6's code after it.
6. **needle-sky:** no shared floor; both packages call b6's shared kit.
7. **The bar:** a 6-wide staff aisle between each counter and its bottle wall, inside Z4's rectangle.
8. **To be checked before building:** which street the east face fronts (for the wayfinding plates).

## 8. Files I'd add

- `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` and `needle_lobby/`: `layout.rs` (the zones, bays, walks
  and keep-outs as data), `shell.rs` (ceiling, floor lines, core cladding, glass foot, kerbs), `bays.rs` (the six
  bay types from the shared kit), `zones.rs` (reception, bar, library, gallery, stadium side), `garden.rs`,
  `moon.rs`, `lights.rs`, and tests beside each.
- Keep-outs reserved first (rules.md "Construction architecture"): the walks, the lift mouth, the Below heads'
  landings, the three stadium doors and the portal; every zone is placed against them, and one element per zone or
  bay carries its fingerprint.
- `docs/builders/needle-lobby.md` (the area file) and this folder.

## 9. Judge rounds

- Round 1: 13 issues (1 blocker, 6 visible, 6 minor), all fixed: Z10 moved off the Below heads and a heads walk
  added; the density options priced; greenery, the moon's size and visible lamps listed in section 6; b7's T1 and
  the vestibule added; both part tables generated from one list; the ceiling hung under the slab with the corner
  bays; perimeter modules recounted (19) and set 16 in; walks tabled; the bar's staff aisle stated; render labels
  fixed.
- Round 2: 9 issues (4 visible, 5 minor) and one note, all fixed: the open stretches filled with 48 pavilion bays
  and the density question restated with the restaurant's measured rates first; `WALK_CORE` raised with b6; the
  glass-foot skirting and window ledges taken as mine; sliding leaves at the portal put to the user; the threshold
  pieces placed and the 12-from-glass claim corrected; the moon's sight line corrected; stone lanterns carry their
  Light; scrolls hang on display walls; exit signs added; signs moved out of the totals as pending, for the
  director.
- Round 3: 8 issues (2 visible, 6 minor), all fixed: the bays kept 24 from the junction bay's set-back glass (44
  bays); joint lines clipped at the slab's holes; the vestibule named as the walks' one exception; the skirting runs
  recounted (13); the density figures recomputed; the pavilion's make-up and posts stated; a Seats column added;
  the as-drawn coverage stated in section 6 item 1.
- Round 4: 5 issues (1 blocker, 4 minor): fixed: the three stadium doors of brief 64 item 34 (landed on main during
  the loop) with a west concourse, a north door walk and their routes, the skirting recounted (16 runs); the coffer
  counted at 63; pavilion sizes stated per zone; the ledges, vestibule screens and forecourt pieces drawn and given
  coordinates (the two forecourt benches dropped: they had no place outside the ring). Recorded as not applicable:
  "the stadium walk passes 4 from the stair's guard wall" (README section 4 sets route widths and distances to
  columns; a wall edging a 16-wide walk narrows nothing).
- Round 5 (the last): 7 issues (2 visible, 5 minor), fixed after it and not judged again: the downlight rings'
  Lights put to the user (section 6 item 8) and Shadows stated; name plates moved to pending; the coffers' cuts at
  the core, the shaft and the bay glass stated; a bay moved to keep 24 from the bay glass's corner; the west
  concourse and north door walk tabled; ceiling services added (392 parts); the door centres taken from b6's
  answer and the outer doors' legs set at the aisle width. The round 4 "not applicable" item was upheld.
- After the loop (the director, 2026-11-12): the north stadium door drawn at its record centre (item 34.5, the
  shaft moves instead) and the north door walk set to it; the shared furniture kit named as b6's.
- Step 2 (2026-11-12): revised to the denser hall after the user's answers (item 36): walks at 12 to 18, 84 bays
  6 apart running to 8 from the glass, fuller bays and zones, the perimeter modules folded into the bays, the
  moved shaft and the three doors as built.
- Step 2's judge round: 4 issues (1 visible, 3 minor), all fixed: the rule and footprints for the inside of a bay;
  bays kept 8 from the junction bay's set-back glass; two render labels. Not judged again.
