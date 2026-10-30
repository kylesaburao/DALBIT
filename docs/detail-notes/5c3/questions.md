# 5c3 questions for the user (brief 08 §5, item 22)

The user's answers to rounds one and two are recorded in brief 08 item 23. The user rejected every Q1 option, since all of them used lift shafts. The re-proposal outside the lifts is in `restrooms.md` §6.

Written by b2, the 5c3 builder, for the director. The survey ran offline on `5c3-layout`, which is 5c2's answered plan; there were no Studio calls. Four subagents produced the notes beside this file:
- dining: `dining.md`
- extras: `extras.md`
- restrooms: `restrooms.md`
- budget: `budget.md`

I applied every recommended diff together and re-ran the checks, then checked the crops.

§2 item 7 already answers chair style, the detail tier (very rich), the layout family (mixed 2-, 4- and 6-seat tables, staggered, booths and banquettes along the glass) and review at the end. So this list asks only what can't be decided inside those answers. Those are:
- departures from a recorded decision;
- palette and finish entries;
- rule exceptions;
- user-facing wording.

Everything else is decided below and shown at the end review.

## The recommended set, checked together

Applied in one scratch tree, each a marked `# --- 5c3: … ---` block:
- dining: north c, south b, the core-side platform, wing c, the wing and hall ledges, the stations;
- extras: recommended;
- restrooms: a.

| Check | Baseline (5c2's plan) | Recommended set |
|---|---|---|
| Column clearance (min 6) | 2079 pairs, 0 below | 2628 pairs, 0 below (tightest main: butcher ↔ A2 6.0, wing banquette table ↔ C1 6.2) |
| Drink rings (min 6) | 320, 0 below | 338, 0 below |
| Corona (min 2) | 16, 0 below | 16, 0 below |
| UMBRA spine (min 12) | 12.05 | 12.05 |
| Walkability main | 102/102 | 141/141 |
| Walkability lower | 174/174 | 181/181 |

- Full output: `checks-combined.txt`.
- Overview crop: `crops/rec-combined-main.png`. The before crop is `crops/dining-before-main.png`.
- Per-option outputs: `checks-dining.txt`, `checks-extras.txt`, `checks-restrooms.txt`.

## Part budget against the 80,000 cap

| | Parts |
|---|---|
| Dalbit after 5c2 (projected) | about 28,530 |
| Context | 8,930 |
| **Total before 5c3** | **about 37,460** |
| 5c3 at very rich on the recommended set (furniture net + extras and all-zone items + restrooms, lobbies, stair, signs) | about 24,650 |
| **Total after 5c3** | **about 62,100** |
| Left under the cap | about 17,900 (about 14,200 if 5c2 lands at its high end) |

- No option below moves the total by more than about 300 parts.
- Lights: 5c3 adds about 58. That includes +22 hood and ember lights for the 45 grill places, up from 34. None is shadowed.
- Details: `budget.md` §4 (tiers), §5 (extras), §6 (marginal costs) and §8 (dining's layout re-total).

---

## Round one: blocks the plan

### Q1. Restrooms, one pair per floor by the core (J1)

The rooms go inside the core, behind the lift lobby. The core is the same on both floors, so each option lands on both floors at once.

- **a. Each bank's north lift shaft becomes a restroom (rec).**
  - Two 11 × 11 rooms per floor, at x 46–57 and 79–90, y 139–150.
  - Each room: 2 stalls, a 2-basin stone vanity under a backlit mirror, a 6-wide door off the lobby.
  - The lobby keeps 4 lift doors of 6.
  - Nothing outside the core changes on either floor.
  - Checks: main 109/109 and lower 181/181 on their own, plus everything in the combined set. About 310 parts and 8 lights.
- a2. The two north shafts per bank: 3 stalls a room, 2 lift doors left. About 360 parts.
- c. The whole bank behind its doors: 5 stalls a room. The lift doors stay as cladding, but there are no shafts behind them for later lift-cab interiors. About 500 parts.
- b. Outside the core, not recommended.
  - On the main floor it puts a stone block on the hall's north-west corner, which is where the coffee bar and living wall go.
  - On the lower floor it takes 5c2's west private room 3 (−8 seats).
- **Why a:**
  - The rooms are on the arrival line, out of every dining zone.
  - Nothing that is built or planned moves.
  - Two stalls a room suits a restaurant this size.
- Crops:
  - `crops/restrooms-a-main.png`, `-a-lower.png`
  - `crops/restrooms-a2-main.png`
  - `crops/restrooms-c-main.png`
  - `crops/restrooms-b-main.png`, `-b-lower.png`

### Q2. The east wing's glass: window bar or booths (against F9, "tables along the axis")

The wing is the main floor's longest city view. Two of the user's picks compete for its east glass: the window bar ledges (G1) and booths along the glass (item 7). Options b and c both replace F9's centred tables. Both keep the continuous raft round C1–C3.

- **c. Banquette plus window bar (rec).**
  - A banquette on the portal glass: eight turned 6-tops.
  - Eight 2-tops down the middle.
  - A window bar ledge on the east glass with 34 bar stools.
  - 64 seats plus 34 stools; aisles 7.2, 6.9 and 6.4.
  - Main 112/112 with the ledge.
- b. Banquette plus booths: the same banquette, with ten 4-seat booths on the east glass instead of the ledge. 88 grill seats; spine 14.7; main 114/114.
- a. As now: centred 6-tops on the axis, 48 seats. The ledge can still go on the east glass, 6.4 from the table ends.
- **Why c:** it delivers the window bar and the booths-and-banquettes layout on the same run, on the best view. Take b if grill seats matter more than the window bar.
- The parts are within a few hundred either way.
- Crops:
  - `crops/dining-wing-a.png`
  - `crops/dining-wing-b.png`
  - `crops/dining-wing-c-ledge.png`
  - `crops/dining-ledge-wing.png`

### Q3. The moon in the hall (item 8 art): form and finish

The moon is a disc relief high on the core's south face, on the entry axis, about 16 across and about +24 to +40 up. It's the hall's one moon: the stair pendant becomes opal globes.

- **a. A round disc that glows from behind, in the light shaft's cream Fabric (rec).**
  - A third recorded exception to README §8's square rule (after UMBRA's and ECLIPSE's round forms).
  - It reads as a glowing panel, which §9 allows; no new palette entry.
- b. A stepped, orthogonal disc built from horizontal slabs, glowing the same way. It stays inside §8.
- c. A round unlit disc in Ceramic, grazed by one hidden SpotLight (the one shadowed light in 5c3).
- **Why a:**
  - The moon is the brand (달빛, moonlight).
  - A true circle over the entrance is the one place a curve earns it.
  - The cream glow matches the light shaft beneath it.
- Crop: `crops/extras-hall.png`. Details: `extras.md` Q4.

### Q4. Celadon, a new palette accent (the celadon vases, item 8)

- **a. A new `Celadon = { SmoothPlastic, rgb(150, 178, 158) }` with Reflectance 0.15 (rec).** It's tilted slightly cool so it still reads as celadon under the 2800 K light. It's a §7 accent, used only on the vases and small ceramics.
- b. White porcelain from the existing Ceramic: no new entry.
- c. The existing Soju glass: too saturated for celadon.
- **Why a:** the vases are the user's pick by name, and celadon is the one colour the existing palette can't make.

---

## Round two: wording, rules and smaller picks

### Q5. Exposed glow on the terrace (J4 string lights, item 8 heaters), against README §9

§9 hides all architectural light and allows Neon only when recessed.

- **a. A terrace-only exception (rec).**
  - String-light bulbs as low Glow Neon, with no lights of their own.
  - The heaters glow as Embers under a grille, with one unshadowed fire-coloured light per heater.
- b. As a, plus about 6 lights along the strings.
- c. No string lights.

### Q6. Sign wording (subtle, bilingual)

- Floor numbers in the lift lobbies:
  - **150층 / 151층 (rec)**
  - SKY 1 / SKY 2
  - none
- ECLIPSE in Korean on the directory:
  - **이클립스 (rec)**, the bilingual pair as for 달빛 DALBIT
  - 월식, the eclipse in Korean
  - English only

There are 13 sign types in all, listed in `restrooms.md` §5. No game text uses a middle dot.

### Q7. C4/C5 taps and a back-bar mirror on a floor with no bar

- **a. Fold them into the C9 coffee and tea bar on the core's west face (rec).**
  - A reeded front with a kick plate and bumper, and the under-counter kit.
  - A two-tap tower with invented brands: 한빛 HANBIT, 구름 GURUM.
  - A brass-framed mirror.
  - About +40 parts.
- b. Taps and a mirror at the north service station.
- c. Skip: the lower floor's three bars already carry them.

### Q8. G5 pebbles under the water channels

The channel water is opaque, so pebbles under it can't be seen. README §19 records that "the channel water reads dark".

- **a. Skip the pebbles (rec).** The lanterns and lotus pads go in either way.
- b. Make the water lighter or transparent so pebbles show. That's a palette change.

---

## Decided inside the user's answers (shown at the end review)

### Layout (item 7: mixed, staggered, booths and banquettes along the glass)

**North (c).**
- 6-seat booths at both glass ends.
- Row 1 has 6-tops; row 2 is staggered half a pitch, with 2-tops either side of the raft joint.
- 110 seats.
- It also fixes README §19's x 136 dead-end pocket.
- Crop: `crops/dining-north-c.png`.

**South (b).** Three 6-seat booths on the portal glass and the west 6-tops kept: 36 seats. Crop: `crops/dining-south-b.png`.

**Core-side.**
- The G4 floor-seating platform at x 106–143.5, y 146–166.
- Two 6-seat sobans with grills and hoods, 12 cushions, and byeongpung screens (A17) behind.
- It gives the sparsest zone a purpose and undoes no recorded decision. The north-glass alternative would replace the built-in banquette (F7).
- Crop: `crops/dining-platform-core.png`.

**Window bar ledges.**
- The wing's east glass (Q2).
- The hall's south glass beside the DJ: 6 stools.
- No other glass run fits 3 stools clear of the columns.
- Crops: `crops/dining-ledge-*.png`.

**Service stations.** Four walnut stations:
- north, on the core's blank face;
- core-side;
- south;
- the wing's north end.

Crop: `crops/dining-stations.png`.

**2-tops.** They use the existing `seats = 2` geometry, a 4 × 5 top, with a grill and a small hood (HOOD_R_SMALL).

**Seats.** Indoor grill seats go from 204 to 222, plus 40 bar stools. There are 45 grill places, up from 34.

### Host side (extras)

**Waiting lounge (B).**
- A sofa group in front of the wordmark, on the arrival line, mirroring the host desk.
- The G3 meat fridge stands flush beside the desk.
- The C9 coffee bar is round the corner on the core's west face.
- Crop: `crops/extras-host-B.png`.

**Wine wall (G7).**
- On the core's east face facing core-side dining.
- 13.0 is kept for the route north (12 needed).
- Crop: `crops/extras-wine-east.png`.

**Hall greenery.**
- The user picked planters "along the hall and between rafts".
- Between the rafts doesn't fit: every spot breaks a 6 aisle or the 12.00 void lanes.
- So the hall gets:
  - two head planters at the channel heads;
  - the G6 living wall above the coffee bar;
  - three celadon vase plinths on the void's north rail;
  - four seokdeung lanterns in the channels.
- README §10's "one quiet gesture per space" gets a hall amendment under the user's own pick.
- Crop: `crops/extras-hall.png`.

**L5 hanji lantern wordmark.** Hung over the waiting lounge, facing the top of the west flight.

### Kitchen and portal (extras)

**Kitchen.** The full kitchen and H2–H6 fit inside today's footprints, with no plan change:
- the line;
- the butcher's block and meat rail (H5);
- the dish pit (H4);
- the pass with heat lamps and a ticket rail (H2);
- the pantry on the existing shelves, with a pot rack (H3);
- stockpot steam (H6).

**Portal.**
- Six heaters.
- The lawn game table with four cushions.
- Lean rails, four telescopes, pines and a herb box.
- Umbrellas, string lights (Q5) and blankets.
- Dressed cabanas, each with a K5 fan.
- Crop: `crops/extras-portal.png`.

### Effects and structure

**Effects.** These extend 5c2's one shared Ambient script:
- plant sway;
- one water-ripple sheet per channel (K2);
- dolsot and kitchen steam;
- grill smoke and ember flicker on the 45 grills;
- fire flicker on the heaters, lanterns and seokdeung;
- the cabana fans.

**Part locks** (my call under BUILDER.md):
- The restroom shell builds in `Core.floor` and is locked with `Kit.structural`.
- Stalls, doors, vanity, fixtures and signs go in new unlocked `Main/Restrooms` and `Lower/Restrooms` rows.

**Joints.** Every 5c3 run that turns a corner is built through phase 5j's Kit joint helper and passes `joints.luau`. That covers ledges, rails, bench runs and panelling.

**Palette and finish.**
- Celadon (Q4) is the only new entry.
- The main floor's oatmeal upholstery is already approved in principle (item 7). I pick its value and show it at the end review.
- Everything else reuses existing entries (`extras.md`, Palette).

## The lower-floor restrooms against 5c2

Restrooms option a sits inside the core and touches none of 5c2's lower-floor plan. Four things need ordering with 5c2:
1. The Core row is rebuilt after 5c2's swap lands.
2. 5c2 keeps the exit and staff-only signs on the core's outer faces. 5c3's signs stay inside the lobby and on the restroom doors.
3. The lower ServiceLiftDoor geometry stays unchanged.
4. 5c2's HWA ceiling services skip the CORE footprint, so nothing builds inside the new rooms' ceilings.

There is no overlap with 5c2's tables, rooms or targets. Lower walkability goes from 174 to 181 targets, all reached.

## What doesn't work yet, or needs care in the build (§5 item 6)

1. **Empty tuples drop out of `Plan.luau`.** `export_luau.py`'s `numeric()` skips zero-length tuples, so any unused booths, benches, ledges or stations group goes missing. I'll make the exporter write `{}` for an empty tuple, a one-line change.
2. **Build.luau's Tables read the old one-size constants.** The build moves to loops over the new `DINING_*` tuples (cx, cy, seats, rot, sides):
   - booths and benches through `Fitout.banquetteSeat`;
   - ledges as counter-height tops with bar stools;
   - the platform through 5c2's soban and cushion pieces;
   - a new walnut station piece.
3. **The vertical slice.** South b turns the slice's table at (136, 44) into a booth. The slice keeps reading `SOUTH_TABLE_X`, which stays in Plan, so the regression gate is unchanged.
4. **Section A-A** still draws the old south and wing table positions. It's re-drawn from the new tuples.
5. **Seat heights:**
   - booth benches at SEAT_Z;
   - ledge stools at BAR_SEAT_Z under a COUNTER_Z top;
   - cushions at FLOOR_CUSHION_H;
   - sobans at SOBAN_Z.

   The platform's soban hoods take the same height above the top as b1's west room 2.
6. **Hood margins.**
   - North c's two 2-tops at the raft joint clear it by 0.5. Everything else clears by 1.0 or more.
   - No raft changes.
7. **Rebase.** `render_plan.py` on main differs from 5c2-r1 by 437+/30−. After 5c2 lands I rebase `5c3-layout` onto main and re-run the combined checks before rendering. Every 5c3 edit is a marked block, so the rebase stays mechanical.
8. **Not possible:**
   - a north west-glass ledge (it fails walkability);
   - ledges on the north glass outside the banquette (no run of 3 clear of A3/B3);
   - planters between the rafts;
   - a wing station by C2.
