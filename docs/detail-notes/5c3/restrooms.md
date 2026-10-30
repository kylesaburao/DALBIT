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

**Superseded.** The user rejected every lift-shaft option (a, a2, c): "Your options make no sense. An elevator is not a washroom". The lifts stay lifts, the service lift included. The re-proposal is in section 6. This section stays as the record of what was measured.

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

**Recommendation (rejected by the user; see section 6): a.**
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

Answered (via b2): floor numbers 150층 (lower) and 151층 (main); ECLIPSE signs in English only. The texts below use these answers. The options as they were put:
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
| S1 | Restroom door signs | south room: "남자 화장실" / "MEN"; north room: "여자 화장실" / "WOMEN" | on each restroom block's front (the door wall), beside each door on its vanity side, centred at `PLAQUE_Z` (5) (section 6) | 4 (2 a floor) |
| S2 | Restroom wayfinding | "화장실" / "RESTROOMS" with an arrow | main floor: on the core door's west reveal, pointing west toward the lounge; lower floor: on the core door's west reveal, pointing west toward the west rooms (section 6) | 2 |
| S3 | Floor number | "151층" / "FLOOR 151"; lower: "150층" / "FLOOR 150" | lobby back wall: main above the console, lower centred above its console | 2 |
| S4 | Lift floor indicators | "151" / "150" (digits) | over each lift door | 8 |
| S5 | Directory | "달빛 DALBIT", then "151층  화 HWA", then "150층  화 HWA  ECLIPSE" (each on its own line) | inside face of the south wall, west of the core door, both lobbies | 2 |
| S6 | L3 menu light box | "메뉴" / "MENU", then for example "한우 HANWOO", "숙성 삼겹살 AGED PORK BELLY", "양념 갈비 MARINATED SHORT RIB", "된장찌개 DOENJANG JJIGAE", "냉면 NAENGMYEON" (no prices) | main lobby, inside the south wall east of the core door (agreed with extras) | 1 |
| S7 | HWA zone sign, main floor | "화" / "HWA" | a small brass plate on the host desk's front beside the wordmark plate (extras chose this; their meat fridge at x 83-91 rules out the core face east of the desk) | 1 |
| S8 | Stair top | "아래층" / "DOWN", then "150층  화 HWA  ECLIPSE" | a brass plate on the void balustrade's end at the open top of the west flight (x 48, y 92) | 1 |
| S9 | Stair foot | "위층" / "UP", then "151층  화 HWA" | on the east flight's east side face near its foot | 1 |
| S10 | Fire stair door | "비상계단" / "FIRE STAIR" | main floor: on the fire door (lobby back wall, x 67-75). Lower floor: on the core's north face (5c2's face; flag) | 1 (+1) |
| S11 | Exit sign (I7, `ExitGreen`) | "비상구" / "EXIT" | over the main fire door on the lobby side. The lower one over x 78-86 is 5c2's `HWA_EXIT_SIGNS` | 1 |
| S12 | Staff-only (L4) | "직원 전용" / "STAFF ONLY" | main floor: the service lift door on the core's west face and the kitchen door (both facing the passage). The lower service door is 5c2's | 2 |
| S13 | Table numbers (L2) | digits only, "1" to N | a brass stand on every numbered grill place: tables, booths, sobans and the terrace grills. Dining suggests numbering by zone in walking order from the host desk (south, core-side, north, terrace, east wing), with a smaller stand on the 4 x 5 two-tops. b2 fixes the numbers after the user's answers | 40 as now (34 indoor plus 6 terrace); 51 with dining's recommended set (45 indoor) |

Not a sign, but worth noting: the worktree branch (from 5c2-r1) still has the wordmark with a middle dot between 달빛 and DALBIT in `Fitout.luau`, the README and a Kit comment. origin/main has already fixed all three, so the rebase clears it. `render_plan.py`'s sheet labels (not game text) still carry 39 middle dots on both branches.

## Part estimates (sent to budget)

Option a's restrooms: about 78 parts and 2 lights per room, about 310 parts for 4 rooms (a2 about 360, c about 500, b about 410, and b also removes about 350-450 from 5c2's room 3). Lobbies: about 175 parts for both. Stair: about 135. Signs: about 36. Budget's grill-table estimate already includes a 3-part number stand, so L2 adds nothing unless the stand grows (+2 a table at 5 parts). My scope with option a comes to about 656 parts and 11 lights (budget.md carries these figures).

## 6. Re-proposal outside the lifts

The user rejected every lift-shaft option ("Your options make no sense. An elevator is not a washroom"). The lifts stay lifts, the service lift (`SVC_LIFT`) included, and nothing here uses a shaft. The lift lobby keeps its six brass doors; the lobby (J2) and stair (J3) design in section 4 stands unchanged (its pieces are in these diffs too).

**Base.** All measurements are against the settled layout: 5c3-layout 0fae432 plus `dining-base`, `dining-{north-c,south-b,platform-core,wing-c,ledge-wing,ledge-hall,stations}` and `extras-recommended`, applied in that order. The base checks: columns 2475/0, rings 320/0, corona 16/0, spine 12.05, main 134/134, lower 174/174.

**Files.**
- Diffs, each applying on top of that stack: `variants/restrooms2-lounge-north-room1.diff` (rec), `restrooms2-lounge-shift-room1.diff`, `restrooms2-lounge-north-room3.diff`, `restrooms2-lounge-north-room4.diff`. Each is one marked block before `if __name__`. It wraps `main_plan`, `lower_plan` and `clearance_report`, and rebinds `LOUNGE_Y` and the west-room tuples. `RESTROOM_MAIN` and `RESTROOM_LOWER` pick the option.
- Crops (magenta = measured): `crops/restrooms2-lounge-north-main.png`, `restrooms2-lounge-shift-main.png`, `restrooms2-room1-lower.png`, `restrooms2-room3-lower.png`, `restrooms2-room4-lower.png`.
- Check output: `checks-restrooms2.txt`.

**The pair's design (every option).** Each pair is one block of two rooms (south and north), split by a shared wall.
- Doors are 6 wide, on the block's east face, by the shared wall, on whole studs, so the walk grid has a point on each door's axis.
- In each room:
  - stalls (5 deep, at least 4.5 wide, at most 3) stand along the west wall, facing east;
  - a 6-plus aisle runs in front of them;
  - the stone vanity and its backlit mirror are on the door wall beside the door.
- The walls are `ROOM_WALL` (0.8). On the main floor the block is a stone box `LOBBY_H` (14) high with its own ceiling: the lobby's compression height, low against the 48-tall hall.
- Each room has two width-6 targets, its aisle and its vanity front.
- Stall interiors are enterable but not checked (3-wide doors), and swing sweeps aren't checked.

### Main floor

| Option | Block | Rooms | Costs | Checks |
|---|---|---|---|---|
| **lounge-north (rec)** | x 3-20, y 75-106: against the west glass, from an aisle north of the lounge tree's plinth to column A2's 6 | two 15.4 x 14.3 rooms; 3 stalls 5 x 4.77, a vanity 8.2 long (2 basins), aisle 8.4, doors at y 84-90 and 91-97 | the lounge's north sofa group (2 sofas, table, lamp; one target); 31 of the lounge's west glass is behind the block | columns 2565/0, rings 328/0, corona 16/0, spine 12.05, main 141/141, lower 176/176 |
| lounge-shift | x 3-20, y 78-106 | two 15.4 x 12.8 rooms; 2 stalls 5 x 6.4, a vanity 6.2 long (2 basins), aisle 8.4 | both sofa groups kept but moved south (y 42 and 64), the south one exactly `CLEAR_COLUMN` 6.0 off A1, 6.0 apart; the lounge's tree (a README feature) goes | columns 2565/0, rings 328/0, corona 16/0, spine 12.05, main 142/142, lower 176/176 |

Measured clearances for both:
- the block's east face keeps the lane along the water at 12.6 to the cube row (a new width-12 target "lounge lane (restroom block)");
- 6.0 to column A2;
- 6.0 to the nearest lounge piece (the tree's plinth in lounge-north, the north sofa group in lounge-shift).

The doors face the lane, which guests reach from the hall at the channel's head, between extras' head planters and A2.

Places measured and found not to fit (a pair needs a 6 aisle plus 5-deep stalls, 11 or more clear, plus walls):
- **The kitchen's south end:** the butcher display's face (y 134) is 6.0 from column A2 (y 128), and that strip is the butcher counter's approach target.
- **The kitchen's north end:** the pass (y 168) is 8.2 from north c's nearest table (y 176.2), and dining's west booth starts at y 168.
- **The service passage (x 36-44):** 8 wide, and it is the only way from the service lift to the kitchen door.
- **North of the core:** dining's service station (y 164-166) leaves 10.2 to the tables at 176.2.
- **The core's south and west faces:** extras' host-B lounge, wordmark, host desk, meat fridge, coffee bar and living wall.
- **The east wing, the portal, south dining and core-side dining:** all full in the settled sets.
- **The south end of the lounge, around column A1:** too shallow for two rooms with the tree kept (20 deep where 24.4 is needed).

**Rec: lounge-north.** It is the only real floor space on the main floor that holds a pair without cutting a route or a dining seat. It sits beside the waiting lounge, off the entrance hall but out of its sight lines. Its doors face the 12.6 lane along the water. It keeps the tree, and its rooms are the roomier ones (3 stalls). It costs one waiting group of two sofas, and extras' host-B lounge in front of the wordmark now gives the hall its main waiting seats. lounge-shift keeps all four sofas but loses the tree, and pins the south group to exactly 6.0 from A1.

### Lower floor

Each option replaces one of 5c2's west private rooms with the pair, keeping the room's footprint (x 5-36), its front line (x 36) and its walls. The rooms are 30.2 wide, more than a pair needs: the spare floor takes a powder bench or stays open. A smaller pair would strand floor behind it, because a restroom's door has to be on the front.

| Option | Room | Doors face | Checks |
|---|---|---|---|
| **room1 (rec)** | west room 1, y 40-72: two 30.2 x 14.8 rooms, 3 stalls 5 x 4.93, vanity 8.2 (2 basins) | the open floor west of the stair: 12.0 to the west flight's line, the walk-under lane 18 east, near the glass bar's door; the staff route's south leg (x 40) passes it | lower 176/176 (with any main option) |
| room4 | west room 4, y 166-196: two 30.2 x 13.8 rooms, 3 stalls 5 x 4.6, vanity 7.2 | the communal counter's west end (8.0 to its stools), 3.3 north of the staff route's corner, where every plate from the service lift turns | lower 176/176 |
| room3 | west room 3, y 136-166 | the 8.0 staff lane between the room fronts and the core's west face (the kimchi fridge across it), the only way to the room | lower 176/176 |

Rooms 1, 3 and 4 each hold two 4-tops. Room 2 holds the floor-seating platform (A16, the user's choice) and is not offered.

**Rec: room1.** It is the closest to the glass bar and the stair foot, where guests drink. Its frontage is open floor (12 to the flight, the walk-under lane beside it), not the walled staff lane (room 3). It isn't at the corner where the service route turns (room 4). The staff route only passes it on its way to the bar door.

**What any lower option costs 5c2 (flag to the director):**
- 8 seats: the room's two 4-top grill tables with 8 Korean chairs, 2 detailed hoods, 2 full settings, the A9 drawers and A10 benches, and their B5 call buttons.
- 4 lights: 2 HoodLight and 2 EmberLight.
- The room's sideboard (`ROOM_SIDEBOARDS`), its 2 byeongpung (`BYEONGPUNG`), its translucent screen front with the kumiko leaf (F20, E3), its wall art piece, and its future coat rack (`ROOM_COAT_RACKS`, 5c2 step 1). The front becomes a solid wall with two doors.
- 5c2 rows that change: `Lower/Rooms` (+Props), `Lower/HwaExtras` (sideboard), `Lower/HwaDetail` (the back-wall panelling I2, the coat rack).
- `Lower/HwaCoves` (a locked row) can stay unchanged if the restroom front keeps the room front's line (x 35.2-36) and the cove above it, as the diffs do.
- 5c2's I6 ceiling-services grid over the room is replaced by the restrooms' own ceilings and downlights.
- With room1: the A1 pocket's shelves on room 1's south wall (outer face, `HWA_SHELVES`) stay.
- With room3: the soju fridge on room 3's south wall stays on the restroom's outer wall.
- With room4: north room 1 and the communal counter are unaffected.
- Nothing touches the core, the staff route's targets, the downlights, the inlay or the nook.

### Parts and lights (my estimates; the old option a was 310 parts and 8 lights)

| Option | Adds | Removes | Net |
|---|---|---|---|
| lounge-north | about 178: shell 30 (walls, ceilings, floor, linings, top cap); per room 74 (door 7, 3 stalls 34, vanity 15, mirror 5, downlight 2, accessories 10); 4 lights (mirror and downlight per room) | the north sofa group, about 25 | about +150 parts, +4 lights |
| lounge-shift | about 156 (2 stalls a room); 4 lights | the tree and its plinth, about 25 | about +130, +4 |
| room1 / room3 / room4 | about 175; 4 lights | about 785 from 5c2's room (2 tables 108, 8 chairs 368, 2 hoods 38, 2 settings 170, sideboard 25, 2 byeongpung 30, screen front and kumiko 40, art 5); 4 lights | about -610, 0 lights |

Rec (lounge-north and room1) together: about 353 added and 810 removed, net about -457 parts, +4 lights. Budget carries it in budget.md as -432 (+178, +175, -785) and +4 lights, because its §4.2 already counts the lounge group as replaced (its message to me). The old -8 lift-door credit is gone.

### Lock split (the 5s rule)

- **Structural, `Kit.structural`:** each block's walls (the lower block's new front wall too, replacing the unlocked screen front), wall linings and wainscot, ceilings, floor finish, door frames, and the main block's top cap. This is fixed architecture people lean on and walk on.
- **Unlocked:** door leaves, stall partitions and stall doors (the private-room screens precedent), the vanity (a built-in counter, like the back-bars), basins, taps, the backlit mirror and the downlights (they give light), WCs, accessories and signs.
- **Rows:** each pair in a new zone row (`Main/Restrooms`, `Lower/Restrooms`, each with Props). The `Core` row doesn't change.

### Signs (section 5 with the answers folded in)

Floor numbers are 150층 (lower) and 151층 (main). ECLIPSE signs are English only.
- S1, the restroom door signs, move to each block's front, beside each door on its vanity side: "남자 화장실" / "MEN" on the south room and "여자 화장실" / "WOMEN" on the north.
- S2, the "화장실" / "RESTROOMS" wayfinding plate, goes on the core door's west reveal on each floor, with an arrow pointing west: to the lounge on the main floor, to the west rooms on the lower floor.
- The directory and the stair-top plate read "150층  화 HWA  ECLIPSE".

### From extras (their check, their message)

extras applied each `restrooms2-lounge-*` diff with `extras-recommended`. Their checks: columns 2367/0, main 119/119 (lounge-shift 120/120), lower 176/176, every extras pair unchanged, no physical clash. Their counts are lower than mine (columns 2565/0, main 141/141 or 142/142) only because they applied the diff with `extras-recommended` alone, without the dining stack.
- Their nearest piece is the west head planter on the cube line (x 32.6-35.4, y 92-94), so the lane stays 12.6.
- Their L5 hanji lantern hangs over the host-B waiting lounge at about (51, 103), not in this lounge.
- Their consequences:
  - lounge-shift removes the tree plinth, so their wine-wall option Q3b (a glass cellar in place of the plinth) goes with it;
  - either option weakens their host option A (the south-west lounge kept as the waiting area), which makes host-B the clearer rec;
  - the living wall on the core's west face still works.

### What b2 needs if the rec is chosen

- Constants `RR_BLOCK_MAIN`, `RR_LOWER_ROOM`/`RR_BLOCK_LOWER`, `RR_*` and `LOBBY_*` through `export_luau.py`.
- The lounge's `LOUNGE_Y` becomes one group.
- The final plan should express the removed west room directly, not by filtering tuples, so the exported `WEST_ROOMS` and its derived tuples stay consistent with the Luau builders (`Tables.westRooms` reads `WEST_ROOM_TABLES`).
- README §5 (lounge, restrooms) and §6 (west rooms: three, with the restroom pair) change, plus a DECISIONS entry.
- The sheet's "LOUNGE" label overlaps the block and moves at the build.

## 7. Answered, and the plan split with 5c2 (2026-10-30)

The user chose lounge-north on the main floor and west room 1 on the lower floor (brief 08 item 23.1a). b2 and b1 agreed the lower split directly, and the director has a copy.

- **5c2 (b1) owns emptying the room.**
  - It adds `WEST_RESTROOM_ROOM = 0` beside `WEST_PLATFORM_ROOM`. `WEST_ROOMS` and `WEST_SCREEN_DOORS` keep 4 entries.
  - The room gets `WEST_ROOM_TABLES` `()`, with no targets and no I6 services.
  - The build skips its screen front and kumiko leaf, tables and dressing.
  - The room keeps its shell walls, floor, HwaCoves cove, front line at x 36 and the A1 pocket shelves.
  - `export_luau.py` writes empty tuples as `{}`.
- **5c3 builds the restroom block.** It goes in `WEST_ROOMS[WEST_RESTROOM_ROOM]`, inside 5c2's shell walls, with no doubled walls. That covers the structural front wall with two 6-wide doors, the partition, stalls, vanities, ceilings and targets.
- **The tuple filter at the end of `variants/restrooms2-*.diff` is dropped** (the `_keep` rebinding of `WEST_ROOMS`, `WEST_SCREEN_DOORS`, `WEST_ROOM_TABLES`, `ROOM_SIDEBOARDS` and `BYEONGPUNG`). `RR_LOWER_ROOM` reads `WEST_ROOMS[WEST_RESTROOM_ROOM]`.
- **Until b1's plan change is on main,** 5c3 doesn't edit `WEST_*`, `ROOM_COAT_RACKS`, `ROOM_SIDEBOARDS` or `export_luau.py`.
