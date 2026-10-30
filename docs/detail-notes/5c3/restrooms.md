# 5c3 survey: restrooms, lift lobbies, stair and signage

Written by the "restrooms" survey subagent for b2 (5c3 builder). Offline: no Studio calls. Base: `5c3-layout` at 1017f84 (5c2's answered plan).

Files:
- Variant diffs of `plans/render_plan.py`: `variants/restrooms-{a,a2,c,b}.diff`. Each is one marked block (`# --- 5c3: restrooms ---` to `# --- end 5c3 ---`) placed just before `if __name__ == "__main__":`. The block rebinds `core`, `reg_core` and `clearance_report` and adds constants, so no line elsewhere in the file changes. The diffs differ only in `RESTROOM_VARIANT`. `LOBBY_PIECES = True` draws and checks the lobby pieces (question 4) in every variant.
- Check output: `checks-restrooms.txt` (the baseline, then each variant).
- Crops, with measured clearances in magenta: `crops/restrooms-a-main.png`, `restrooms-a-lower.png`, `restrooms-a2-main.png`, `restrooms-c-main.png`, `restrooms-b-main.png`, `restrooms-b-lower.png`. On both floors a2 and c match their main-floor crops, because the core repeats.

## What the core holds today (facts the options rest on)

- Core x 44-92, y 116-164. Lift lobby x 58-78, y 118-150. Lift shafts are 11 x 10 (x 46-57 and 79-90), at y 118, 128.5 and 139 (pitch 10.5), with 5-wide brass doors centred on each shaft.
- The service lift is x 46-62, y 151-162. Its door is on the west face on the main floor (y 152-160) and on the north face on the lower floor (x 48-56).
- The fire stair is x 64-90, y 151-162. Its door is in the lobby back wall on the main floor (x 67-75) and on the core's north face on the lower floor (x 78-86).
- `Core.floor` builds the outer walls, the lobby's walls, doors, floor and ceiling, and nothing behind the lift doors. The shafts are empty space enclosed by the core walls, so every in-core option needs its own floor finish, walls, ceiling and light.
- One constructor builds both floors from the same Plan constants (`Systems.Core`: CoreLower and CoreMain). An in-core change therefore lands identically on both floors.
- `Build.slice` does not build the core, so the slice is unaffected by every option here.

## 1. Restrooms (brief 08 item 9)

The sizes follow README §2 and §4: doors 10 high; restroom doors 6 wide (an aisle's width, as the bookcase doors, so each room is reached at width 6); every room aisle at least 6. Each restroom has two walkability targets at width 6: its aisle and its vanity front. Stall interiors are not targets: stalls can be entered in Play, but their 3-wide doors are below the walk width, so they are not checked. Stalls are 5 deep (a WC and an inward-swinging door with an R15, `AVATAR_H` 5.5, standing inside) and at least 4.5 wide.

| Option | Where | Room (each) | Fits | Lobby after | Checks |
|---|---|---|---|---|---|
| **a. North shaft of each bank (rec)** | inside the core, both floors: x 46-57 and 79-90, y 139-150 | 11 x 11 | 2 stalls 4.5 x 5 on the north wall; a 6-long stone vanity with 2 basins and a backlit mirror on the core's outer wall; aisle 6.0 deep (9.0 from the door to the vanity) | 4 lift doors (2 a side); 2 restroom doors at the lobby's back half | columns 2232/0, rings 338/0, corona 16/0, spine 12.05, main 109/109, lower 181/181 |
| a2. North two shafts of each bank | inside the core: y 128.5-150 | 11 x 21.5 | 3 stalls 5 x 5.17 on the outer wall, a 6-long vanity (2 basins) at the north end, a 6.0 north-south aisle | 2 lift doors (1 a side) | same as a |
| c. The whole bank behind its doors | inside the core: y 118-150 | 11 x 32 | 5 stalls 5 x 4.6 on the outer wall, a 9-long vanity (3 basins), a 6.0 aisle | looks the same as a from the lobby: the 2 south lift doors per side stay as closed cladding, lined on the restroom side, with no shaft behind them | same as a |
| b. Outside the core | main floor: a stone block on the core's west face, x 34-44, y 98-134; lower floor: west room 3 (x 5-36, y 136-166) | main 9.2 x 16.8; lower 30.2 x 13.8 | main: 2 stalls and a long vanity, aisle 7.2; lower: 3 stalls, 3 basins, aisle 6.0 | the lobby is unchanged | columns 2178/0, rings 328/0, corona 16/0, spine 12.05, main 109/109, lower 176/176 |

Baseline: columns 2079/0, rings 320/0, corona 16/0, spine 12.05, main 102/102, lower 174/174. The column and ring pair counts rise because every new registered piece is checked against every column; none falls below 6. With a, a2 and c the targets grow by 7 per floor: 4 restroom targets, 2 benches and the console. With b the lower floor also loses room 3's four seat-side targets and its sideboard target.

**Option a in detail.**
- **Entrance and door.** Each room is entered from the lobby through a 6-wide door in the lobby's side wall, at y 139-145, in place of the north lift's 5-wide door. The door is aligned with the aisle, so it sits 2 south of the old lift door's centre. A door centred on the shaft fails the width-6 check: it would meet the stall row's corner.
- **Inside.** On entering you face the vanity and the backlit mirror on the core's outer wall. The two stalls are on your right, doors facing the aisle.
- **Pocket.** A 2 x 5 pocket behind the vanity's north end (x 46-48 or 88-90, y 145-150) takes a towel cabinet or a tall planter.
- **Ceiling.** The room's ceiling is at `LOBBY_H` (14), as the lobby's.
- **Core walls.** The restroom gets a south wall in the 0.5 strip between shafts (`RR_SHAFT_WALL`) and a north wall on the lobby back wall's line (y 150-151). The north lift's door opening becomes the restroom door. The core's outer walls and all of its outer doors are unchanged.

**Option b in detail (not recommended).**
- **Main floor.** The block sits `CLEAR_COLUMN` 6.0 off column A2, 6.0 north of the west water channel's end, and runs up to the kitchen's south front. Extras plans head planters at the channel heads (x 32-36, y 92-94), which would leave only 4.0 to the block. The plan here doesn't include them, so the crop shows 6.0.
  - It takes the hall's north-west corner, about 360 square studs, and stands in the 48-tall hall as a kiosk.
  - It closes the south end of the kitchen passage (x 36-44), which is then reachable only from the north.
  - It leaves the butcher counter's east-end target at exactly 3.0, the half width.
  - It collides with extras' wine or living wall candidate on the core's west face (I told extras).
- **Lower floor.** The pair replaces west room 3: its two 4-tops (8 seats), its sideboard, its 2 byeongpung, its screen front and its cove run.
  - Guests reach the restrooms along the staff route (the 8-wide lane at x 36-44), where every plate from the service lift passes.
  - The soju fridge stays on the south room's outer wall.
- **Doors.** Both floors' doors had to be on whole studs: a 6-wide door off the 0.5 walk grid fails at width 6.

**Asymmetric variant, measured but not proposed.** The east room could also take the fire stair's band (x 79-90, y 151-162, another 11 x 11) if:
- the fire stair shrinks to x 64-77; and
- the lower floor's fire door (x 78-86, on 5c2's frontage facing the communal lane) moves west.

The west room can't grow the same way, because the service lift pins it. The result would be an uneven pair and a door moved on 5c2's frontage.

**Recommendation: a.**
- It changes nothing outside the core on either floor. It can't collide with the kitchen, the host side, the hall, the staff lane or anything in 5c2's plan, and every check outside the core is unchanged.
- The lobby still reads as a lift lobby: four brass doors, two a side, around the spawn.
- The restroom doors sit at the lobby's quiet back half, behind the spawn's facing direction, next to the fire door.
- The two remaining shafts per side stay real, so one lift could later be shown parked open with a cab interior (item 9 lists "lift cab interiors" under stair and lifts). Option c gives that up.
- The rooms are small: 2 stalls and a double vanity each. If the user wants roomier restrooms, c gives 5 stalls and 3 basins with the same lobby look, at the cost of lift doors with no shafts behind them and no cab interior. a2 gives 3 stalls but leaves the lobby with only two lifts.

**Sub-questions inside question 1 (recs):**
- **Lift count.** README §3 says "six lifts in two banks of three". With a it becomes four lifts in two banks of two, with a restroom at the north end of each bank. This changes the README and needs a DECISIONS entry.
- **Door widths.** README §2's door list gains "6 (restrooms)".
- **The pair.** Men's (west) and women's (east), both with 2 stalls (rec). The other choice is men's with 1 stall and 2 urinals.
- **Entrance door.** Options:
  - (i) a DoorSwing leaf opening out into the lobby, with one ProximityPrompt and auto-close: the UMBRA and ECLIPSE mechanism. Rec, for privacy. The lobby is 20 wide, and at rest the leaf is closed and flush.
  - (ii) an open doorway, no leaf.
  - (iii) a leaf parked open.
- **What the checks don't cover.** Neither check models swing sweeps. Option (i)'s leaf, hinged on the lobby wall, sweeps a 6-radius quarter-disc into the 20-wide lobby. It isn't checked; it is clear of the benches and the console, and at rest it is closed. Stall interiors aren't checked either (above).
- **Stall doors.** Parked half open and static (rec), so stalls stay enterable with no extra prompts. The other choice is a DoorSwing per stall: 4 per floor with a, 10 with c.

## 2. The lower pair against 5c2 (plan and build design)

Footprint: with a, a2 or c, nothing outside the core changes. The `KIMCHI_FRIDGE` on the core's west face (42-44, 118-122), the staff lane (8.0 between walls), the core ↔ centre column lane (12.0), the walk downlights at (98, 120) and (98, 150), the stair-foot inlay and the service and fire doors are all as they were. See `restrooms-a-lower.png`.

Build-design flags, beyond footprints:
1. **The Core snapshot row.** 5c2's build design lists `Core` among the rows it never changes. The restroom change rebuilds `Core`: one system row holding both CoreLower and CoreMain. So it has to land after 5c2's swap, and the CoreLower interior (lobby, restrooms) is 5c3's. This is sequencing, not a clash, but the director should state it.
2. **`HWA_EXIT_SIGNS` (5c2 step 1, not in the plan yet)** will most likely sit on the core's lower outer faces (over the fire door at x 78-86) and possibly at the lower lobby door. Rec:
   - 5c2 owns the exit and staff-only signs on the lower core's outer faces, as its build design says.
   - 5c3 owns everything inside the core on both floors, the restroom wayfinding, and the main floor.
   - One sign family: 5c3 reuses 5c2's sign constructor and `ExitGreen`, not a second one.
3. **L4 staff-only sign and I4 hardware on the lower service door (core north face, 5c2).** The `ServiceLiftDoor` leaf is built inside `Core.floor`. 5c3's Core change must leave that leaf's geometry unchanged, or 5c2's hardware would float. Option a doesn't touch it.
4. **`HWA_CEILING_SERVICES` (I6 grid, about 16 apart).** The grid has to skip the `CORE` footprint. The lobby and the restrooms have their own ceiling at `LOBBY_H` (14) under the lower ceiling (16), so services generated over the core would hang hidden in the gap and waste parts.
5. **I3 skirting and crown (5c2).** If these run along the core's lower outer faces, they're unaffected: the outer faces don't change.
6. **Lift-lobby pieces.** None in 5c2's plan or build design: grep found no lobby items. The lower lobby's benches, console, planters, directory and call panels are 5c3's and sit inside CoreLower.
7. **Sound.** The `Kit.Sound` Lobby emitters at each lobby's centre stay where they are. The restrooms add no sound in this proposal.
8. **Option b only, lower floor.** It directly undoes part of 5c2's answered build:
   - west room 3's two 4-tops, sideboard, byeongpung, screen, cove run and hood lights;
   - the room's frontage on the staff route;
   - 8 of 5c2's seats.
   Strongly against.

## 3. The structural lock (brief 09, phase 5s): question for the director

The question: **5c3's restroom change rebuilds the `Core` model on both floors after 5c2's swap. It removes the locked north `LiftDoor` of each bank by rebuild (never by a hand edit), changes the lobby's side walls, and adds restroom walls. Where do the restroom pieces live, and which are locked?**

Rec:
- **(a) Shell in `Core`, locked.** The restroom shell goes inside `Core.floor` and is locked with `Kit.structural`: the partition and north walls, wall linings, floor finish, ceiling and the door frame. In option c the lining behind the remaining lift doors is locked too. The fixtures go in new unlocked zone rows (for example `Main/Restrooms` and `Lower/Restrooms`, each with Props), so the `Core` row changes once and the fixtures can iterate without touching it.
- **Unlocked, by the 5s rule** ("opens or moves, gives light or sound, or stands on the floor as furniture, fittings or props", with 5c2's precedents): stall partitions (fittings standing on the floor, like the private-room screens), stall doors and the entrance leaf (they open), the vanity (a built-in counter, like the back-bars), the backlit mirror (gives light), WCs, basins, taps, accessories and every sign.
- **Borderline: stall partitions.** People lean on them, which argues lock. Floor-standing fittings argues unlock. Rec: unlock, by the screens precedent.
- **Lift lobby (J2).** The brass lift-door frames are architraves, like the I3 mouldings: lock. Call panels and floor indicators are hardware and signs: unlock. Benches, console and planters: unlock.
- **Gates.** The `Core` row's count and checksum change; the per-model diff in Studio should show only the CoreLower and CoreMain lobby lines. The locks gate covers the new structural parts.
- **Code.**
  - `Core.floor`'s lift-door loop runs `LIFTS_PER_BANK` uniformly. It needs a per-bank list of the shafts that stay lifts and the shaft that becomes the restroom, from Plan.
  - The new Plan constants (`RR_*`, `LOBBY_BENCH_D`, `LOBBY_CONSOLE_D`, `LOBBY_PLANTER`) go through `export_luau.py`.

## 4. Lift lobbies (J2) and stair (J3)

The lobby pieces are in every variant's diff (`LOBBY_PIECES`). The lobby keeps its width-12 target on both floors, and the main floor's spawn (68, 138) is clear.

| Piece | Where (option a) | Clearance | Plan constant |
|---|---|---|---|
| Benches, 2 per lobby | one on each side wall between the south and middle lift doors, y 126-130.5, 1.6 deep, 4.5 long | 16.8 between them (need 12); seat targets at 6 | `LOBBY_BENCH_D` |
| Console table with flowers | back wall: main floor x 59-66 (west of the fire door); lower floor centred, x 64-72; 1.5 deep | 30.5 of lobby before it; target at 6 | `LOBBY_CONSOLE_D` |
| Planters, 2 x 2 | main floor: the NE back corner (76-78, 148-150); lower floor: both back corners | clear of every door | `LOBBY_PLANTER` |
| Brass lift-door frames | an architrave round each of the 4 remaining lift doors per floor, about 0.3 proud | lobby clear width 19.4 or more | none (Kit.Detail) |
| Call-button panels | a flush brass plate beside each lift door, on the core-door side, about 4 up | wall-mounted | none |
| Floor indicators | over each lift door, in the band between the door head (`DOOR_H`) and the ceiling (`LOBBY_H`) | overhead | none |
| Directory (Dalbit, HWA, ECLIPSE) | inside face of the core's south wall, west of the core door (x 58-62), facing the spawn | wall-mounted | none |
| L3 menu light box | the matching segment east of the door (x 74-78), main floor only (extras agreed: their host desk carries menus in a holder, no light box) | wall-mounted | none |

Stair (J3):
- **Brass handrail with brackets.** Rec: a brass cap rail on top of every flight and landing guard, held by glass clamps (the brackets) about every tread. It sits within the guard's top edge, so the flights stay 12 clear (README §5). The alternative is a rail on brackets on the guards' inner faces, projecting about 0.6 into each flight (10.8 between rails, as real codes allow). That needs a README note that the 12 is measured to the glass. The main floor's void balustrade can take the same cap rail for consistency.
- **Lit tread nosings.** A thin warm Glow strip flush in each tread's front edge: 10 treads per flight, plus the landing edge. No lights, after the ECLIPSE pit nosings. No plan constant.
- **Feature pendant.** A plan constant `STAIR_PENDANT` (x, y, bottom z). It hangs from the soffit into the void over the landing turn (about x 68, y 57), south of the light shaft (which starts at y 64), with rods at least 2 off the shaft. Its bottom is a door's height over the main floor (`Z_MAIN + DOOR_H`, so +30): 20 above the landing, seen from the hall, the landing and the lower floor. It isn't registered (overhead). Extras keeps the hall's one moon, a disc relief flush on the core's south face on the axis (x 68, about +24 to +40), and leaves the void to the stair. So the pendant is a cluster of opal globes on fine brass rods, not a disc (agreed with extras).

## 5. Signage (item 9, L2, L3, L4, I7)

Rules: subtle, brass or backlit plates with SurfaceGui text in a built-in font (the `Club` plaque pattern), Korean and English, no middle dot (U+00B7). Words are separated by a space, and the Korean and English sit on separate lines unless shown on one line here. Nothing names UMBRA.

Two questions decide the texts:
- **Floor numbers.** Nothing in the repo names them. Options:
  - (a) tower floor numbers, like a real sky-lobby restaurant: for example, lower floor 150층 / 150F and main floor 151층 / 151F, from about 600 m at about 4 m a floor (rec);
  - (b) junction-relative names such as "SKY 1" / "SKY 2";
  - (c) no numbers, only 위층 MAIN / 아래층 LOWER.
  The examples below use (a) with 150 and 151 as placeholders.
- **ECLIPSE in Korean.** BRAND.md gives HWA as 화 but gives ECLIPSE no Korean form, and the 5c1 plaque is English only. Options:
  - (a) 이클립스, the Hangul transliteration, as Seoul directories write English venue names (rec);
  - (b) 월식 (lunar eclipse, a nod to 달빛);
  - (c) English only.
  The built plaque stays as it is.

| # | Sign | Korean / English text | Position | Count |
|---|---|---|---|---|
| S1 | Restroom door signs | west: "남자 화장실" / "MEN"; east: "여자 화장실" / "WOMEN" | on the lobby side wall's segment just north of each restroom door (y 145-150), centred at `PLAQUE_Z` (5) | 4 (2 a floor) |
| S2 | Restroom wayfinding | "화장실" / "RESTROOMS" | on the core door's east reveal (the 2-deep jamb face), eye height, both floors | 2 |
| S3 | Floor number | "151층" / "FLOOR 151"; lower: "150층" / "FLOOR 150" | lobby back wall: main above the console, lower centred above its console | 2 |
| S4 | Lift floor indicators | "151" / "150" (digits) | over each lift door | 8 |
| S5 | Directory | "달빛 DALBIT", then "151층  화 HWA", then "150층  화 HWA  이클립스 ECLIPSE" (each on its own line) | inside face of the south wall, west of the core door, both lobbies | 2 |
| S6 | L3 menu light box | "메뉴" / "MENU", then for example "한우 HANWOO", "숙성 삼겹살 AGED PORK BELLY", "양념 갈비 MARINATED SHORT RIB", "된장찌개 DOENJANG JJIGAE", "냉면 NAENGMYEON" (no prices) | main lobby, inside the south wall east of the core door (agreed with extras) | 1 |
| S7 | HWA zone sign, main floor | "화" / "HWA" | a small brass plate on the host desk's front beside the wordmark plate (extras chose this; their meat fridge at x 83-91 rules out the core face east of the desk) | 1 |
| S8 | Stair top | "아래층" / "DOWN", then "150층  화 HWA  이클립스 ECLIPSE" | a brass plate on the void balustrade's end at the open top of the west flight (x 48, y 92) | 1 |
| S9 | Stair foot | "위층" / "UP", then "151층  화 HWA" | on the east flight's east side face near its foot | 1 |
| S10 | Fire stair door | "비상계단" / "FIRE STAIR" | main floor: on the fire door (lobby back wall, x 67-75). Lower floor: on the core's north face (5c2's face; flag) | 1 (+1) |
| S11 | Exit sign (I7, `ExitGreen`) | "비상구" / "EXIT" | over the main fire door on the lobby side. The lower one over x 78-86 is 5c2's `HWA_EXIT_SIGNS` | 1 |
| S12 | Staff-only (L4) | "직원 전용" / "STAFF ONLY" | main floor: the service lift door on the core's west face and the kitchen door (both facing the passage). The lower service door is 5c2's | 2 |
| S13 | Table numbers (L2) | digits only, "1" to N | a brass stand on every numbered grill place: tables, booths, sobans and the terrace grills. Dining suggests numbering by zone in walking order from the host desk (south, core-side, north, terrace, east wing), with a smaller stand on the 4 x 5 two-tops. b2 fixes the numbers after the user's answers | 40 as now (34 indoor plus 6 terrace); 51 with dining's recommended set (45 indoor) |

Not a sign, but worth noting: the worktree branch (from 5c2-r1) still has the wordmark with a middle dot between 달빛 and DALBIT in `Fitout.luau`, the README and a Kit comment. origin/main has already fixed all three, so the rebase clears it. `render_plan.py`'s sheet labels (not game text) still carry 39 middle dots on both branches.

## Part estimates (sent to budget)

Option a's restrooms: about 78 parts and 2 lights per room, about 310 parts for 4 rooms (a2 about 360, c about 500, b about 410, and b also removes about 350-450 from 5c2's room 3). Lobbies: about 175 parts for both. Stair: about 135. Signs: about 36. Budget's grill-table estimate already includes a 3-part number stand, so L2 adds nothing unless the stand grows (+2 a table at 5 parts). My scope with option a comes to about 656 parts and 11 lights (budget.md carries these figures).
