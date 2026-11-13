# Brief 68: the sky car's two bay sites and the flight rule check (sky-car-survey, for sky-car)

**Status:** a read-only survey for the builder sky-car (brief 68, `docs/prompts/68-sky-car.md`). Nothing here is
built or accepted. Sky-car-survey read the repository on main b95adbaf4 and the turn-B candidate
`skygate-sky-67-turnB-cand` at bc183c853. It made no Studio calls. The arithmetic is throwaway Luau in the session
scratchpad `sky-car/survey/` (`geo.luau`, `site.luau`, `b3e.luau`, `openmap.luau`, `below.luau`, `route.luau`,
`corners.luau`).

**Number rules.**
- Every number names its source.
- "(to be checked)" marks an inferred number; section 4 lists them all.
- Every section 2 number, and every section 3 number on the Sky Garden side, comes from the turn-B candidate. Section 2 tags
  each one (bc183c853). Rechecked at turn B (live at 3920cadbd): every cited park source (tools/rs/seoul-facades,
  studio/context, the updraft, sound and NPC park code) is unchanged between bc183c853 and main, so they stand.

## 0. Frames

| Frame | Definition | Source |
|---|---|---|
| J | x = plate x - 68 (east), z = 134 - plate y (south), y = studs above the street; origin on GUST's axis | `docs/detail-notes/66/hall-park.md:54-58` |
| J to world | plan x = 1460.116 + c x + s z, plan y = 231.491 + s x - c z, with c, s = cos, sin(-30.928); world X = plan x, Z = -plan y, Y = J y - 2,000 | `studio/build/Kit.luau:34-41` (`Kit.Building`), `studio/build/BuildingFrame.luau` header |
| Datum check | the street is world Y -2,000, the lower floor world 12 (J 2,012), the main floor world 32 (J 2,032) | `studio/Workspace.README.lua` section 2 |
| SKY GATE study | plan = (1468.864, -616.338) + (x c + z s, x s - z c), with c, s = cos, sin(-209.037); y = studs above the street | `docs/detail-notes/64/fitout/gust-lobby/plan.md:33` (the formula); `SkyGateParkPlan.luau:38-45` FRAME (bc183c853) |
| Park-local | (x, y, z) = (study x, -study z, study y - 1,701) | `docs/builders/skygate-sky.md:85` |

Sky-car-survey checked the J frame against `docs/detail-notes/66/move-plan.md:64-65`: the plate's four corners come
out at the plan points it gives. It also checked the SKY GATE frame: the SkyFloor teleport comes back to plan
(1512.4, -576.7).

**Which sides face each other** (`site.luau`):
- GUST's axis to SKY GATE's centre is 847.9 in plan.
- SKY GATE lies 31.52 degrees east of J's south normal, so J's south face, the bay's face, is the nearer.
- GUST lies 29.63 degrees from SKY GATE's study +z toward +x.
- So the GUST-facing park edge is the guard at study z = +108.2, which is park-local y = -108.2: `EDGES[1]`
  (`ParkEdge1`) and `HUM[1]`.

## 1. MOONLIGHT's bay site (answers 5, 9, 31 to 33, 41)

All in J unless marked. The balcony being replaced: x 121.10 to 136.82, from J's south glass at z 162.5 out 12 to
z 174.5, floor 2,032.6, under the roof slab at 2,092 (`hall-park.md:212-213`, `:488-489`). All verified.

**1.1 The bridge and the doorway.**

| Item | Value | Source |
|---|---|---|
| South bridge | Deck x 118.7 to 131.5, clear 119.1 to 131.1 (12; `Kit.Room.GateClear` = `Plan.CLEAR_PRIMARY`), axis x 125.1; deck top 2,032.0 from z 136 to the head | `hall-park.md:167-170`, `Kit.luau:17946-17947` |
| The head | Its last 9.2 is the head, 0.6 up to 2,032.6 (z about 153.3 to 162.5, to be checked), x 114.04 to 136.82 | `hall-park.md:201-205` |
| Doorway | The middle two panes of mullion bay x 112.84 to 145.08. Jambs are sub-mullions centred on x 121.30 and 136.62, so it is 14.52 clear | `hall-park.md:188-191` |
| Sill and head | Sill is the transom top at 2,032.6 (transom 2,031.4 to 2,032.6). Head is the ring transom at 2,045 (2,045 to 2,048) | `facade-detail.md` section 3 rows `transom`, `ringtransom` |
| Door centre | x 128.96 (world (1487.2, 32.6, -25.8)) | computed |

The door's centre is 3.86 east of the bridge's axis.

**1.2 The facade behind the lobby.**

| Piece | Depth from J's face, and levels | Source |
|---|---|---|
| Glass | -0.6 to -0.2 | `facade-detail.md:84` |
| Mullions | -1.1 to +2.3 | `:77` |
| Mid ring | 0 to +3.6, at 2,045 to 2,048 (verified) | `:78`; `study/gust/junction.rs:42-44` |
| Mid ring's light line | +3.6 to +4.2, at 2,046.1 to 2,046.9 | `:79` |
| X brace bars | +0.2 to +2.6; pins to +2.9; the X-crossing gusset 12 by 8 about (88.66, 2,046.5) | `:80`, section 3 |

The east bay's bars run from (5.0, 2,003) to (172.3, 2,090) and back, each 188.59 long, crossing at x 88.66
(`facade-detail.html` study rows, class 3). Inside a lobby at 2,032.6 to about 2,080:
- bar A crosses x 61.9 to 152.9;
- bar B crosses x 24.2 to 115.4, which within the footprint is x 65.45 to 115.4.

So the braces and the mid ring are inside the lobby, on its back wall.

**1.3 The lobby's footprint.**
- Clear in depth from the proudest facade piece (the ring line at z 166.7) to the post shoes' near face (z 185.3):
  18.6. It is 25 to the posts' line, with the posts engaged in the front wall.
- Along the face: between the shoes of the posts at x 63.25 and 186.75 (x 65.45 to 184.55). J's main south face
  ends at x 177.32, where the SE chamfer starts (`facade-detail.html` outline J).
- So the most it can be is x 65.45 to 177.32 by z 166.7 to 185.3.
- In world: (1430.6, 32.6, -54.9), (1526.5, 32.6, 2.6), (1517.0, 32.6, 18.6), (1421.0, 32.6, -38.9).
- **Height:** to stay under the roof slab's underside at 2,092, a lobby about as tall as the main floor (48,
  README section 3) tops out near 2,080.6. The roof eave's inner end is at 2,090, 2 inside block 2's line
  (`facade-detail.md:251`).

**1.4 The roof posts.**

| Item | Value | Source |
|---|---|---|
| Posts | 3 by 3, 2,001 to 2,091, on z 187.5: 5 inside block 2's line, 25 outside J's face. South face posts at x -186.75, -126.5, -63.25, 0, 63.25, 126.5, 186.75; chamfer post (188.34, 186.84) | `study/gust/junction.rs:32-39`; `facade-detail.html` study rows, class 5 |
| Shoes | 4.4 square. The x 126.5 shoe sits on block 2's band at about 2,003.1 to 2,004.6 | `facade-detail.md:142`; the table's rpshoe row (126.5, 2,003.85, h 1.52) |
| Caps | 2,090.6 to 2,092 | `facade-detail.md:143` |

**The post at x 126.5 stands in the doorway's line:**
- it spans x 125.0 to 128.0, and its shoe 124.3 to 128.7;
- the doorway is x 121.7 to 136.2, the bridge's axis x 125.1;
- so the lobby's way out to the deck must pass it, east (x ≥ 128.7) or west (x ≤ 124.3), or on both sides with the
  post as a pier.

Post x 126.5 is at world (1472.3, 32.6, -5.6).

**1.5 Overhead: the roof is not the only thing over the deck.**

| Piece | Where | Source |
|---|---|---|
| Roof slab | Block 2's outline, 2,092 to 2,100. Its edge on the south face is z 192.5, 30 past J's face (verified) | `junction.rs:21`; `blocks.rs:105`; `hall-park.md:28` |
| Roof eave and lip | A ring at 2,090. Its out-reach is 14 + 10 f, plus the lip's 0.7 (f is the corner lift: 0 for x ≤ 109.75, 0.065 at x 128.96, 0.40 at x 160, 1 at x 189.75). Lip face z 207.2 (x ≤ 109.75), 207.85 (x 128.96), 211.2 (x 160), 217.2 (x 189.75). The underside rises from 2,090 at z 190.5 to 2,094.5 + 12 f at the edge, and the top is 2,102.6 + 12 f | `junction.rs:24-29`, `study/pieces/profiles.rs:12-30`, `study/ring.rs:25-43`; `site.luau` |
| Rafter ends | Hang 2 below the eave's underside, under the back of the lip | `game/trim/rafters.rs:21-29` |
| Show element | The roof lip is the one show-played line on GUST's junction. Keep `SHOW_CLEAR` 0.5 from it | `facade-detail.md:250-251` |
| **GUST's block 3 (finding)** | 445 by 340, turned 30 degrees in J, from 2,092 (giwa top slab 2,092 to 2,098, then tiers, each with an eave of 14 + 8 f). Its outline reaches z 215.1 at x 130, 223.2 at x 100 and 232.97 at its corner (63.52, 232.97). It hangs 60 over the deck floor | `blocks.rs:84-90, 114`; `tier.rs:31-35`; `b3.luau` |

**The open-sky line.** This is the least z at which a car column of radius 12 (to be checked) clears block 3's eaves
and the roof lip with unlimited height (`b3e.luau`, `openmap.luau`):

| x | 100 | 110 | 120 | 130 | 140 | 150 | 160 | 170 | 180 | 190 |
|---|---|---|---|---|---|---|---|---|---|---|
| Block 3's eaves | 261.2 | 259.0 | 255.5 | 252.0 | 248.4 | 244.5 | 236.1 | 212.8 | 189.5 | 169.4 |
| Roof lip | 219.3 | 219.3 | 219.5 | 220.0 | 220.7 | 221.8 | 223.2 | 225.0 | 227.0 | 229.2 |

- On the door's axis, true open sky starts about z 252, 64 past the posts' line.
- Between the roof lip's line and block 3's line, a car can sit with only a capped Climb. It flies under block 3's
  top slab at 2,092, and the vertical leg then ends below it.
- Answers 9 and 41 ("into open sky", "come in from above") assume the first case.

**1.6 The deck's support (answer 33).**
- The mid ring (2,045 to 2,048, 0 to +3.6, verified) is 12.4 above the deck floor at 2,032.6: it is the door's head.
- Brackets "at the mid ring" would therefore stand over the deck, as hangers or knee braces, not under it.
- The facade member at deck level is the transom, 2,031.4 to 2,032.6, at -2.0 to 0.0 (inside the glass line).
- The roof posts on z 187.5 run to 2,091 on block 2's band and could carry the deck's inner edge.
- The designer chooses (to be checked).

**1.7 Below the lobby and the deck.**

| Below | What is there | Source |
|---|---|---|
| Lobby | The ring: block 2's top. The soffit is at 2,001, J's face to z 192.5. Two study trees are near: (152.79, 176.16), crown top about 2,014.5, and (90.99, 176.02), about 2,012.8. Both are 18 or more below 2,032.6. The game's planting (b6's trees, b7's soil rings and shrubs) is to be checked | `facade-detail.html` DATA trees; `hall-park.md:410` (the balcony was 11.6 over the nearest crown) |
| Deck, near the face | Block 2's band: eave edge z 215.2 to 225.2 for x 63 to 145, top 2,002.6 to 2,012.6; its rail at z 208.8 to 219.5, top 2,005 to 2,014 | `study/gust/block.rs:40-45`; `site.luau` |
| Deck, further out (approximate, to be checked) | For x ≤ about 120: block 0's top (680). About x 129: block 0's band (650 to 712). x 159 at z 226: block 2's band. x 159 to 176 at z 246: the street | `below.luau` |

- The court (J's hall-park at 2,001) is inside the glass, not below the bay.
- **Falls.** On main no updraft edge is live outside J. With `Kit.Room.Built`, the portal edges catch only inside J's
  court (README section 32; `UpdraftRules.luau:21-24`). A fall from the deck's guard lands as the table above says.
  The deck's guard is a new fall edge with no updraft (section 3.5).

**1.8 Keep-outs the bay respects.**
- The accepted facade and ceiling: the checks' fixed set, so a cut needs the user's word. Answer 9 covers the
  balcony's place.
- The bridges, their heads and headroom: x 114.04 to 136.82, 2,030.8 to 2,042.
- The `Junction` keep-out: the plate, 2,000 to 2,092.
- `hall-park.md:345-358` (section 9) lists all three.
- The roof lip (show-played, `SHOW_CLEAR` 0.5).
- The rafter ends' lane under the eave from about +6 outside block 2's line (`facade-detail.md:251`).
- The ring's planting.
- sky-rain's list "open to sky" is empty today (`hall-park.md:488`). The deck past the lip is open to the sky, and the
  lobby gets its own roof.

**1.9 Pad centres (three: M1 and M2 home, M3 arrival; deck top 2,032.6).**

Pads 30 apart; car about 12 by 20 (to be checked).

| Set | M1 | M2 | M3 | Deck reach | Trade-off |
|---|---|---|---|---|---|
| **A, open sky on the door's side (recommended)** | (129, 256) w (1439.2, 32.6, 54.4) | (159, 250) w (1468.0, 32.6, 64.7) | (189, 244) w (1496.8, 32.6, 75.0) | to about z 272: about 110 past J's face, 85 past the posts | Meets answers 9 and 41; any Climb clears. A deep cantilever. The pads sit on the 12-radius line; move them about 4 further out for margin |
| B, open sky to the east | (170, 232) w (1486.7, 32.6, 54.9) | (200, 232) w (1512.4, 32.6, 70.3) | (230, 232) w (1538.2, 32.6, 85.7) | to about z 248, x 246 | Shallower, but wraps past J's SE chamfer (x 177.32) and block 2's corner (x 189.75), 40 to 100 east of the door |
| U, under the overhang | (99, 226) w (1428.9, 32.6, 13.3) | (129, 226) w (1454.6, 32.6, 28.7) | (159, 226) w (1480.4, 32.6, 44.1) | to about z 246: 83.5 past J's face | The smallest deck, but cars come in under block 3, 60 overhead. Climb capped (section 3); needs the user's word |

`w` is world (X, Y, Z). The arrival pad M3 is on the SKY GATE side (east), so a visiting car's descent ends nearest
its approach. Pad LookVector (J's south normal) is world (-0.5140, 0, 0.8578).

## 1b. Options to draw

Points are given as J (x, z), then world (X, Y, Z). The deck at MOONLIGHT is at 2,032.6 and the Sky Garden at 1,701.

Two rules apply to every deck below:

- **Deck edges:** each deck reaches 20 past the pad centres (a 12 pad ring plus the guard and a walk), to be checked.
- **Inner edges:** the MOONLIGHT decks start on the roof-post line, z 187.5 (section 1.4), where the lobby's front
  stands.

| Item | Corners or line | Depth past J's face / past the post line | Source |
|---|---|---|---|
| Lobby box (every MOONLIGHT option) | (65.45, 166.7) (1430.6, 32.6, -54.9); (177.32, 166.7) (1526.5, 32.6, 2.6); (177.32, 185.3) (1517.0, 32.6, 18.6); (65.45, 185.3) (1421.0, 32.6, -38.9). Floor 2,032.6; top about 2,080.6 (to be checked) | 4.2 to 22.8 / inside it | section 1.3 |
| Set A deck (pads (129, 256), (159, 250), (189, 244)) | (109, 187.5) (1457.3, 32.6, -14.6); (209, 187.5) (1543.0, 32.6, 36.8); (209, 276) (1497.5, 32.6, 112.7); (109, 276) (1411.8, 32.6, 61.3) | 113.5 / 88.5 | section 1.9; edge rule to be checked |
| Set U deck (pads (99, 226), (129, 226), (159, 226)) | (79, 187.5) (1431.5, 32.6, -30.0); (179, 187.5) (1517.3, 32.6, 21.3); (179, 246) (1487.2, 32.6, 71.5); (79, 246) (1401.4, 32.6, 20.1) | 83.5 / 58.5 | section 1.9; edge rule to be checked |
| Set B deck (pads (170, 232), (200, 232), (230, 232)) | (150, 187.5) (1492.4, 32.6, 6.4); (250, 187.5) (1578.2, 32.6, 57.8); (250, 252) (1545.1, 32.6, 113.2); (150, 252) (1459.3, 32.6, 61.8) | 89.5 / 64.5 for x ≤ 177.32; past x 189.75 the inner edge stands off J's SE chamfer and block 2's corner (to be checked) | section 1.9; edge rule to be checked |
| Bracket line on the mid ring (every MOONLIGHT option) | The ring's front face at z 166.1, levels 2,045 to 2,048, across the lobby's width: (65.45, 166.1) (1430.9, 45.0, -55.4) to (177.32, 166.1) (1526.9, 45.0, 2.1). It is 12.4 over the deck floor and 21.4 inside the deck's inner edge, so how it carries the deck is the designer's call (to be checked) | — | `facade-detail.md:78`; section 1.6 |
| Roof post at x 126.5 | Section 3 by 3: (125, 186) (1471.7, 32.6, -7.7); (128, 186) (1474.3, 32.6, -6.2); (128, 189) (1472.8, 32.6, -3.6); (125, 189) (1470.2, 32.6, -5.1). Runs 2,001 to 2,091. Shoe 4.4 square (x 124.3 to 128.7, z 185.3 to 189.7) at 2,003.1 to 2,004.6. Cap 2,090.6 to 2,092 | — | section 1.4 |

Where the post at x 126.5 lands in each option:

- **A:** at the lobby front, on the deck's inner edge near its west end.
- **U:** at the lobby front, at the deck's inner edge, 47.5 from its west end.
- **B:** at the lobby front only. The deck starts at x 150.

Every option has a post at x 186.75: (1523.9, 32.6, 25.3). It stands on the inner edge of decks A and B and just east
of deck U's inner edge.

### The Sky Garden decks

Points are given in study coordinates (x, z), then world.

| Item | Corners or line | Depth past the guard / past Bp's face | Source |
|---|---|---|---|
| Ledge deck (pads (20, 160), (50, 160), (80, 160)) | (0, 108.65) (1521.6, -299.0, 521.3); (100, 108.65) (1434.2, -299.0, 472.8); (100, 187.5) (1472.4, -299.0, 403.9); (0, 187.5) (1559.9, -299.0, 452.4). Gate (74, 108.2) (1456.7, -299.0, 485.8) to (86, 108.2) (1446.2, -299.0, 480.0) | 79.3 / none (it stops at the face) | section 2.3; deck thickness to be checked |
| Past-the-face bracket deck (pads (20, 228), (50, 228), (80, 228)) | (0, 187.5) (1559.9, -299.0, 452.4); (100, 187.5) (1472.4, -299.0, 403.9); (100, 248) (1501.8, -299.0, 351.0); (0, 248) (1589.2, -299.0, 399.5) | 139.8 / 60.5 (43.5 past the band's rail) | section 2.3. The bracket line on Bp's face is under the band, below 1,670 (to be checked) |

## 2. The Sky Garden bay site (answers 8, 20, 35): turn B (bc183c853, unchanged on main at 3920cadbd)

**2.1 The GUST-facing edge (bc183c853).**

| Item | Value | Source |
|---|---|---|
| Guard | Study z +108.2 (park-local y -108.2), x -161.5 to 161.5, 323 long. Glass 1,701.2 to 1,705.2, rail top 1,705.5, kerb 0.9 deep; page `GUARD.top` 4.5 and `shoe` 0.9. Closers run from the guard's ends to the legs' glass | `study/park/planting.rs:52-60`; `game/park/guards.rs` header; `SkyGateParkPlan.luau:46-55` |
| Floor | The park's datum (the ledge's top) is 1,701, world -299 | `study/park.rs:28` |
| Opening | Between the legs' inner faces at x ±162.5 (1,700 to 2,560); the lintel's glass is at 2,558.5 | `study/gate/segs.rs:19-20, 97, 111`; `gate/lintel.rs:19-22` |
| Ledge beyond the guard | z 108.65 to 187.5 (79 deep) at 1,701: Bp's soffit, 1,699 to 1,701 over the whole outline. guards.rs says it is reachable through the gaps the closers fill (to be checked: nothing else built on it) | `gate/segment.rs` (soffit), `game/park/guards.rs:1-6` |
| Past the face | Bp's band. Eave top 1,700 (1 below the ledge) from z 172.5 to 210.2. Rail z 203.8 to 204.5, from 1,700 to 1,705. Lip z 206.5 to 210.2, 1,699 to 1,702.6. These hold for \|x\| ≤ 93.75; past that the corner lift raises them (at x 150: rail top 1,710, lip face z 215.8) | `gate/segment.rs:18-31`; `profiles.rs`; `site.luau` |
| Overhead on the ledge | The lintel at 2,558.5, 857 up. Its band's lip reaches z 210.2 at 2,637 and up | `gate/lintel.rs` |
| Leg terraces | 100 deep into the opening (x ±62.5 to ±162.5), over z -132.5 to 132.5. West tops at 1,850, 2,065, 2,280; east at 1,955, 2,170, 2,385. Each has a 4 slab, brackets 11 under, trees and furniture about 20 over | `gate/terrace.rs:25-28`, `segs.rs:106, 120` |

The terraces overhang the ledge only for z ≤ 132.5 with |x| ≥ 62.5.

**2.2 What stands near the edge** (study coordinates; `data/park.json` through gX and gZ, `study/park.rs:156-163`,
bc183c853):
- **Observation deck** (oak, rise 0.9): x -107.1 to 107.1, z 73.8 to 107.1. It runs along the guard (page `DECK`,
  `SkyGateParkPlan.luau:56-64`).
- **Telescopes:** on z 104.4 at x ±22.5, ±45 and ±67.5.
- **Benches:** on z 95.2 to 97.4 at x ±(29.25 to 38.25) and ±(51.75 to 60.75).
- **The +x forecourt:** x 108 to 162 (paving), bollards on x 112 at z 0, ±44 and ±88.
- **The nearest pine:** trunk at (55.8, 69.3), top about 1,731.
- **The core lift lobby:** x -39.6 to 3.6, z 25.2 to 68.4. Its glass front is on x 3.6, z 40.5 to 53.1.
- **The jeongja:** (57.6, -14.4), on the far half.
- **The hum point** `HUM[1]`: (0, z 108.2), 5 up, on the guard.
- **Free gaps along the guard** (no telescope or bench): x -20.5 to 20.5, and x 68 to 107.1. The forecourt continues
  to x 161.5.

**2.3 Sites and pads (S1 and S2 home, S3 arrival; S3 is the most +x, toward GUST).**

| Option | S1 | S2 | S3 | Changes it needs |
|---|---|---|---|---|
| **Ledge (recommended)**: a raised stone deck on the existing ledge, pads at 1,701 | (20, 160) w (1529.0, -299.0, 466.7) | (50, 160) w (1502.8, -299.0, 452.2) | (80, 160) w (1476.6, -299.0, 437.6) | A gate in the guard (12 wide at x 74 to 86 suits S3, or x -6 to 6, which is HUM[1]'s spot). Nothing in SKY GATE's study is cut. Bp's band rail (5 high) stays as the ledge's outer edge: does it qualify as a guard (`Plan.BALUSTRADE_H` 3.5)? Cars arrive at T_B through the mouth, under the lintel |
| Past the face: "matching deck on brackets", open sky (answer 35) | (20, 228) w (1562.0, -299.0, 407.3) | (50, 228) w (1535.8, -299.0, 392.7) | (80, 228) w (1509.6, -299.0, 378.2) | A deck from the face, z 187.5, to about z 246 on brackets off Bp. At 1,701 it cuts Bp's band rail and lip (b6's locked study rows, a proposal); or it sits at 1,705.6 or higher, with steps. Pads from z 222.2 are clear of the lintel band's lip |

- The waiting bench and the SKY CAR sign go on the ledge beside the gate, at z 134 or more (outside the updraft band,
  2.4), for example x 90 to 106, z 138 to 140 (world about (1440, -299, 470)).
- Gate (80, 108.2) to S3 is 51.8.
- Pad LookVector (study +z) is world (0.4854, 0, -0.8743).
- Ledge corners in world: (1662.4, -299.0, 599.5), (1380.8, -299.0, 443.2), (1419.1, -299.0, 374.3),
  (1700.6, -299.0, 530.6).

**2.4 The runtime near the edge (bc183c853): proposals to the director before any code.**

*Tea attendant* (`SkyGateParkPlan.luau:188-337`, `:362-375`; `JeongjaRoute.luau` header; staff site
`Kit.Npc.ParkSite` = "SkyGatePark", `Kit.luau:11839-11840`, `:12142-12151`):
- Post: study (149.2, -46.5), facing -x. Pickup: (150.55, -54.5).
- Walked legs: (150.55, -54.5), (119, -54.5), (119, 80) on the forecourt spine; then (28.8, 80) along the deck walk;
  then (28.8, 46.8), (37.8, 46.8) at the pool landing.
- Scripted hops: the 11 stones to the tea table at (54.8, -11.6).
- The route never comes nearer the GUST-facing guard than z 80, 28.2 inside it. Its deck walk runs x 28.8 to 119
  across the gate options' line.

*Sound* (`SkyGateParkSound.luau:1-20, 64-75`):
- Wind carriers are spread along each guard line at `Kit.Sound.Outdoor.Wind.far` 60 (`Kit.luau:11041`), at
  `SOUND_Z` 5 (`Kit.luau:2149`).
- The weather hum points are `HUM`.
- They are hidden carriers. Only `HUM[1]` sits on a gate option (x 0); the gate at x 80 avoids it.

*Updraft* (`UpdraftRules.luau:233-273` parkEdges, `:540-600` zoneOf; `Kit.Updraft` BodyHalf 1, BandSide 4,
BandOut 24, NetDepth 10, NetOut 200, `Kit.luau:17616-17623`):
- ParkEdge1, the GUST-facing edge, has a band from z 109.65 to 132.2, along x ±165.5, from 1,691 to 1,768.8
  (`BOX.z1` 67.8).
- Its net covers z ≤ 308.2, x ±361.5, below 1,691.
- `spared` is empty.
- **Any bay outside the guard is reached through the band, so a walking player is carried back over the guard.** It
  needs a director-approved change: a gap in ParkEdge1's span at the gate, or a spared box, with the bay's own outer
  guard as a new park edge.
- Pads at z ≥ 142.2 keep a seated rider's root (within 10 of the pad) out of the band.

*SKY GARDEN stops* (`Kit.luau:10241-10252`; doors from `study/park/ground.rs:19`):
- LegPark1 (-x leg) and LegPark2 (+x leg): forecourt doors at x ∓161.4 and ±161.4, z -20 to 20.
- The core's SkyFloor (role SkyGarden), teleport at study (-18.8, 55.8), world (1512.4, -299.0, 576.7).
- From the x 80 gate: about 98 to the core's glass front, about 135 to LegPark2's door.

*NPC parties* (the director's constraint: the park's staff sites, never across the attendant's route):
- The staff site's box is the page's `BOX`: x ±162, park-local y ±108.65, z -0.2 to 67.8 (`SkyGateParkPlan.luau:354-361`).
  `LifeGeo.floorAt` reads a site only inside its box, so a bay outside the guard is outside it.
- Car parties therefore need either a bay site of their own (a key and box on the bay, outside `BOX`), or `BOX` grown
  to take the bay. Growing it also moves the SkyGarden visit area and the park edges' ceiling input.
- Parties that stay on the bay never cross the route.
- If parties ever walk to a lift stop, the walk must stay west of x 28.8 to the core, or east of x 119 to LegPark2.
  Through the x 80 gate, that walk would cross the deck walk at z 80.

## 3. The flight rule check (answers 10, 15, 41; item 45)

**3.1 The rule, as checked.**
- A pad has touchdown P, out facing F (its LookVector) and Climb h.
- Climb vertically to T = P + h.
- Glide on the cubic Bezier T_A, T_A + kF_A, T_B + kF_B, T_B, with k = 0.35 |T_B - T_A|.
- Descend vertically to P_B.
- The empty return is the same curve reversed: the same points, so the same clearances.
- Samples every 2 studs of arc. Clearance is from the car's centre; "beyond R" subtracts R = 12 (to be checked).
- Legs are checked from P + R to T.
- `route.luau`.

**3.2 Envelopes.**
- GUST:
  - Blocks 0 to 2: the bodies with a uniform 25.3 for the tier eaves (conservative).
  - Each band: the eave, lip and rail with the corner lift, inner reach rec + 1.
  - Terrace planting: 30 over each block's top.
  - J and its ring at offset -25.6.
  - The roof posts as a continuous ring at -2.8.
  - The roof slab, and the roof eave and lip.
  - Block 3: its slab at 2,092 to 2,098, its body with the tier eaves.
- SKY GATE:
  - A and Bp with 1 for frames (to be checked).
  - The Bp and A bands.
  - Both legs.
  - The lintel and its band.
  - Six terrace boxes from ty - 11 to ty + 25 (to be checked).
  - The park: guards and planting as a box to 1,740.
- NEEDLE: a 300 disc about (2252.067, -200) (to be checked).
- The stadium, roof and rig: a cap at 250 over the street (design S 220, `studio/context/seoul_roof_dims.py:20`; to be
  checked).
- Context towers: `ContextPlan.luau:548-644` boxes, any height (to be checked).
- Air taxis: `ContextPlan.luau:645-660` waypoints as straight segments, less 12 (taxi 24 long, 7 across, `:424-433`;
  to be checked).
- "Megaframes" resolved to the towers' lit edge lines and J's frame (README sections 1 and 7). Both lie inside the
  envelopes above (to be checked: no separate megaframe object near the line).

**3.3 Results, Climb 30 at both ends, F = each pad's normal, k 0.35.** The rule clears every pair:

| Pair (home and arrival, each way) | Glide length | Horizontal, drop | Steepest pitch (chord) | Glide min clearance (beyond R), where | Legs |
|---|---|---|---|---|---|
| U-M1 / U-M2 to ledge S3 | 577.6 / 561.6 | 427.0 / 409.5, 331.6 | 48.2 / 50.4 (37.8 / 39.0) | 26.4 / 26.5 (14.4 / 14.5): over Bp's band rail at the Sky Garden mouth, world (1481.9, -268.6, 427.3) | A 29.5 / 31.1 under block 3's slab (17.5 / 19.1). B 14.8 is a model artefact (the band's inner end lies under the ledge), so the real limit is the floor |
| ledge S1 / S2 to U-M3 | 576.4 / 561.0 | 425.4 / 408.7, 331.6 | 48.3 / 50.5 (37.9 / 39.1) | 26.4 (14.4), the same rail: world (1533.9, -268.7, 457.5) / (1507.9, -268.6, 442.4) | A 27.0 to block 2's band (15.0) |
| U pads to face pads (the same four pairs) | 522.7 to 540.4 | 353.0 to 373.7, 331.6 | 50.7 to 53.5 (41.6 to 43.2) | 29.5 (17.5) at T_A under block 3's slab (M1 to S3), world (1428.9, 62.6, 13.3); M2 31.1, M3 31.2 (the roof eave) | B 19.5 to the band at the landing (7.5) |
| Set A or B to the ledge | 526.0 to 550.0 | 368.2 to 393.1, 331.6 | 51.3 to 56.2 | 26.5 (14.5): over the same rail at the mouth | |
| Set A or B to the face | 486.0 to 513.6 | 307.0 to 338.7, 331.6 | 54.1 to 60.6 | 31.5 (19.5): at the landing | |

Other obstacles, least clearance over every pair above:

| Element | Clearance |
|---|---|
| SKY GATE's east leg | 77.9 or more |
| GUST's block 2 band | 52.3 or more |
| Air-taxi routes | 349 or more |
| NEEDLE | 386 or more |
| Context towers | 485 or more |
| Stadium cap | 1,481 or more |
| The cloud deck | 6.6 to 92 from its box's east edge (plan x 1,470, 1,600 to 1,780 over the street); visual emitters only (`studio/sky/SkyCarriers.luau:119-138`) |

**Cruise.**
- About 19.5 to 23 studs/s gives a 25 s glide: 21 to 23 for the ledge pairs, 19.5 to 21.5 for the face pairs.
- About 2.4 studs/s more if the 25 s includes both 30-stud legs.
- The horizontal run is 307 to 427 and the drop is 331.6. Answer 10's estimate was 544 by 332; the run is shorter.

**Sweeps** (M2 to S2 face, set U; `route.luau -a sweep`, `-a open`, `-a k`):
- **Climb at MOONLIGHT under the overhang (set U):** 20, 30, 40 and 45 leave glide minima of 36.3, 31.1, 21.9 and
  17.7, that is 24.3, 19.1, 9.9 and 5.7 beyond R. T_A + R must stay under 2,092, so the hard limit is a Climb of
  about 47. The default of 30 holds. A higher Climb makes it worse.
- **Climb at the Sky Garden:** 20 leaves 23.9 over Bp's band (11.9 beyond R); 30 or more leaves 31.5.
- **Open sets A and B:** Climb 30, 60 and 100 all clear. With the conservative tier-eave envelope, Climb 60 to 100
  leaves 13.9 to 19.5 beside block 3 (1.9 to 7.5 beyond R). That is why the pads should go about 4 further out than
  the line.
- **Facing:** F toward the other bay instead of the normal does not change the minima (they are at the ends). It
  shortens the glide by about 15.
- **k:** 0.25, 0.35 and 0.45 give steepest pitches of 47.1, 50.4 and 53.3 degrees (ledge) and 50.8, 53.4 and 55.3
  degrees (face). Clearances do not change.

**3.4 Verdict.**
- Today's pair needs no attribute beyond Climb.
- Under the overhang (set U), Climb carries the MOONLIGHT cap; the default 30 suits every pad here.
- No via point is needed.
- The rule guarantees nothing for a future pad pair whose curve crosses a tower. Such a pair would need a per-pad via
  point carried by the pad (never a central list); none here does.
- **Design point (not a clearance):** the glide pitches 48 to 61 degrees at its steepest at Climb 30 (chord 38 to 47; up to 66 at Climb 100). That reads
  as a dive more than answer 10's "smooth curve down ... banking gently", whose figures assumed a 544 run. The
  plan-view turn is gentle: about 31 degrees at each end.

**3.5 The updraft.**
- **MOONLIGHT end (main):** with `Kit.Room.Built` the portal edges catch only inside J's court, and the bay is outside
  J, so no zone is met. The deck's guard is a new fall edge with no updraft. Answer 7's future band edges on GUST's
  band (not designed) would lie under the deck; their zones may reach the legs (to be checked when designed).
- **Sky Garden end (bc183c853):**
  - Neither the glide nor either leg enters ParkEdge1's band or net. The glide never goes below T_B (≥ 1,731), so it
    is above the net's 1,691. Every pad is outside the band (z ≥ 160).
  - The ledge and the deck themselves need the edge change in 2.4.
- **Seated riders:**
  - The client skips a seated body (`Updraft.client.luau:241` on main, `:247` on bc183c853).
  - The server's scan does not. It calls `zoneOf` and sets down a body left in the net or court with no seat test:
    main `studio/player/Updraft.server.luau:294, 311`; bc183c853 `:313, 330`.
  - Today's routes meet no zone, so this does not bite. Any future pad path or deck edge whose zone meets a car would
    need a seated skip on the server (a proposal).

## 3b. Flattening the glide (sky-car's follow-up)

These runs use the recommended pads (set A and the ledge pads), Climb 30, F the pads' normals and the four
home-to-arrival pairs. They come from `route.luau -a k2`, `-a hb`, `-a face` and `-a lin`.

**Turn rate:** the turn-rate column assumes the glide takes 18 s, at its length divided by 18.

| k | Glide length | Mean descent | Steepest | Largest turn rate (at speed) | Least clearance (beyond R), where |
|---|---|---|---|---|---|
| 0.35 | 533 to 550 | 38.6 to 40.3 | 51.3 to 53.9 | 11.7 deg/s (about 30 studs/s) | 26.5 (14.5), over Bp's band rail at SKY GATE's mouth, world (1481.4, -268.6, 428.4) |
| 0.6 | 580 to 600 | 36.1 to 37.9 | 56.0 to 59.6 | 19.7 deg/s (about 33) | 26.2 (14.2), the same rail |
| 0.8 | 632 to 654 | 33.0 to 34.7 | 56.6 to 60.3 | 36.5 deg/s (about 36) | 26.1 (14.1), the same rail |
| 1.0 | 697 to 721 | 29.6 to 31.1 | 56.9 to 60.7 | 64.3 deg/s (about 39) | 26.1 (14.1), the same rail |
| 1.3 | 814 to 842 | 24.7 to 25.8 | 57.5 to 61.3 | 124.9 deg/s (about 46) | 26.0 (14.0), the same rail |

**Why a larger k does not flatten the glide.** In the rule, height is a Bezier of (T_A, T_A, T_B, T_B), so it falls
along t as a smoothstep, whatever k is. A larger k swings the plan curve out at the ends, so more of its length
lies there. That leaves less horizontal ground under the middle of t, where the height falls fastest. The mean
descent drops, but the steepest pitch rises and the turn at the ends sharpens.

**No k brings the steepest descent under 30 degrees.** The k = 1.0 sweep also shows these other fixes do not help:

- **Changing a pad's out-facing:** turning the MOONLIGHT pads' F by -90 to +90 degrees gives a steepest of 51.1 to
  65.4 degrees at k 0.35, and 60.7 to 88.3 at k 1.0. At k 1.0 with F at -90, the least clearance is -9.9: a hit.
- **More Climb at MOONLIGHT:** this adds to the drop. Set A at Climb 60 gives 56.7 degrees, and at Climb 100 gives
  60.0. It also brings the car beside block 3's eaves: 2.9 and 1.9 beyond R.
- **A rule that holds the pitch constant:** with height linear in horizontal distance, the pitch is still 40.8
  degrees at k 0.35 and 35.6 at k 1.0. The drop of 331.6 over a run of 384 to 427 sets the chord, at 38 to 43
  degrees.

**What does work: a higher Climb on the Sky Garden pads, which cuts the drop.** These are steepest descents at k 0.35
for each Sky Garden Climb:

| Sky Garden Climb | Steepest descent |
|---|---|
| 150 | 39.5 |
| 200 | 31.7 |
| 205 | 30.8 |
| 210 | 30.0 |
| 215 | 29.1 |
| 220 | 28.2 |
| 250 | 22.7 |

- At Climb 210 the glide reaches about 30 degrees.
- At Climb 215 or more it is under 30. The least clearance is then 35.5 (23.5 beyond R), at block 2's band beside M3.
  The largest turn rate is 21.7 deg/s.
- The car then descends about 215 vertically inside SKY GATE's opening, from 1,916 to the ledge.
- That descent stays clear of the leg terraces: the west one is 1,839 to 1,875 at x ≤ -62 and the east one 1,944 to 1,980 at x ≥ 62, both at z ≤ 132.5, and the pads are at z 160.
- The descent clears everything at 27.5 or more. The nearest is the east terrace at 1,955, from S3 at Climb 250.
- This is per-pad data on the Sky Garden pads, which the brief wanted unchanged. It is the smallest change found.
  The other option is a rule change in which the glide runs level and the car descends at the low end.

## 3c. Height by arc length (sky-car's rule variant)

**The rule.** The plan (xz) path is still the Bezier. Height now follows the plan arc length s: y(s) = y_A + (y_B -
y_A) × ease(s / L). The ease is linear in the middle, with a smoothstep over the first and last 15 % of L; its
largest slope is 1 / 0.85 times the mean. The car is held to 18 s, at its length divided by 18. Set A to the ledge
pads, Climb 30 (`route.luau -a ease`):

| k | Glide length (plan) | Mean descent | Steepest | Largest turn rate (speed) | Least clearance (beyond R), where |
|---|---|---|---|---|---|
| 0.6 | 550 to 573 (427 to 455) | 36.1 to 37.9 | 40.6 to 42.4 | 21.7 deg/s (about 31 studs/s) | 26.3 (14.3), over SKY GATE's Bp band rail at the mouth, world (1481.4, -268.8, 428.7) |
| 0.8 | 591 to 618 (478 to 510) | 33.0 to 34.7 | 37.4 to 39.2 | 49.1 deg/s (about 33 to 34) | 26.2 (14.2), the same rail, world (1481.9, -268.8, 427.8) |

- This ease takes 12 to 19 degrees off the t-driven rule's steepest at the same k (section 3b: 56 to 60). It still
  holds 37 to 42 degrees.
- The steepest pitch is set by the drop of 331.6 over the plan length, times 1.18.
- Under 30 degrees, the plan length must reach about 680. That would need a still larger k, with turn rates above
  about 50 deg/s.
- Alternatively, a higher Climb at the Sky Garden end, as in section 3b, cuts the drop.

## 4. Open items: every "to be checked" (21)

1. The car's envelope radius R 12 and its size, about 12 by 20 (the car is not accepted).
2. The south bridge head's span, z about 153.3 to 162.5 (from "the last 9.2").
3. The game planting on the ring near the bay (b6's trees, b7's soil rings and shrubs), against the study trees used
   here.
4. Block 3 over the bay, in the built Towers rows: its top slab 2,092 to 2,098 as the underside; the first tier eave's
   level; the real tier-eave reach (the route used a uniform 25.3).
5. The deck's support: brackets "at the mid ring" stand 12.4 over the deck floor (designer's call: hangers or knee
   braces, the 2,031.4 to 2,032.6 transom, or the roof posts).
6. What lies below the deck (1.7's far row): block 0 and 1 eaves and the collar are left out.
7. The lobby's roof under the slab (2,092) and the eave's inner end (2,090): about 48 tall tops out near 2,080.6.
8. The open-sky line's margin for sets A and B (the pads sit on the 12 line), and set B's deck past J's SE chamfer.
9. SKY GATE's ledge, guard to face: walkable, with nothing else built on it (built rows).
10. Bp's band rail (5 high, z 203.8 to 204.5) as the ledge's outer guard, and the 1-stud step from the ledge (1,701)
    to the eave top (1,700).
11. SKY GATE faces' frames and plant louvres: how far proud (1 used).
12. SKY GATE terrace furniture and trees: their tops (ty + 25 used).
13. NEEDLE's fins' reach (a 300 disc used).
14. The stadium, roof and rig's greatest height (a 250 cap used).
15. The context towers' top datum (heights unused).
16. The air taxis' run-time path, against the waypoint segments, and whether ContextPlan's routes still hold after the
    move.
17. The cloud deck's centre after the move (`SkyCarriers.clouds` uses `Kit.world` about the plate's centre).
18. Megaframes: confirm no separate object near the line.
19. Answer 7's band updraft edges on GUST's band, once designed: whether their zones reach the MOONLIGHT legs or deck.
20. The decks reach 20 past the pad centres, and the deck thicknesses (section 1b).
21. The bracket lines: the MOONLIGHT mid ring 12.4 over the deck, and Bp's face under its band (section 1b).

**Proposals for the director (not open checks).** Brief 67's owners hold the files for the first two.
- **ParkEdge1:** a gate gap or a spared box, and the bay's outer guard as a park edge.
- **Car parties at the Sky Garden:** a bay site key and box (or `BOX` grown).
- **The past-the-face option:** cutting SKY GATE's Bp band rail and lip.
- **The MOONLIGHT deck's guard:** a fall edge.
- **The server updraft scan:** a seated skip.
- **Moving HUM[1],** if the gate goes at x 0.
- **The glide's pitch** against answer 10, for sky-car to take to the user.

**The Sky Garden side:** every section 2 figure, and the section 3 figures at that end, are bc183c853; they stand on main at turn B (3920cadbd), whose park sources are unchanged.
