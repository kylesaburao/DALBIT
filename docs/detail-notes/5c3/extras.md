# 5c3 extras: placements and questions (survey for b2)

Written by "extras", a read-only survey subagent for b2, the 5c3 builder, on 2026-10-30. It worked offline in
the `5c3-layout` worktree and made no Studio calls. `plans/render_plan.py` is unchanged. Every plan variant
below is a unified diff in `variants/extras-*.diff`, and the checks are in `checks-extras.txt`.

**Sources:**
- brief 08 §2 items 1, 7–10, §3 and §5 (origin/main), and the catalogue 08b;
- README §5, §7–§13, §18 and §19 (origin/main);
- `plans/render_plan.py` on `5c3-layout`;
- the earlier surveys: `layout-survey/layout.md` and `surveys/furniture-catalogue.md`;
- 5c2's `furniture-design.md` and `build-design.md` (step 12, the shared motion script);
- the peers' messages: dining, restrooms and budget.

## 0. Summary

- **Plan-impact items** (§1): the host side (waiting lounge, coffee bar, meat fridge), the wine wall, the hall
  dressing (head planters, vase plinths, channel lanterns), an optional kitchen pantry rack, and the portal
  pieces (heaters, lawn game table, telescopes, lean rails). Each has a diff. Every variant passes both checks
  alone, and the combined recommended set passes too.
- **The kitchen needs no plan change.** The full kitchen and H2–H6 fit inside today's counter footprints and
  keep the 6.0 / 7.2 / 7.0 aisles (§3).
- **The main floor has no bar.** My rec is to fold C2–C5 into the coffee and tea bar (Q2).
- **Palette:** one real new entry (celadon, Q9). Q4 covers the moon's finish and a §8 curve exception. Q8 covers
  exposed glow for string lights and heaters (§9). Everything else reuses existing entries (§6).
- **"Planters between rafts" does not fit** without breaking a 6 aisle (Q5). The user's greenery picks for the
  hall amend README §10.
- **Parts:** about +2,270 and about 20–25 lights, almost none shadowed (§7). This is small against 5c3's
  headroom of about 42,500.

### Checks (both run on every variant; baseline in brackets)

| Variant | Columns | Rings | Corona | Spine | Main walk | Lower walk |
|---|---|---|---|---|---|---|
| baseline | 2079/0 | 320/0 | 16/0 | 12.05 | 102/102 | 174/174 |
| host-A | 2097/0 | 320/0 | 16/0 | 12.05 | 103/103 | 174/174 |
| host-B (rec) | 2106/0 | 320/0 | 16/0 | 12.05 | 104/104 | 174/174 |
| host-C | 2106/0 | 320/0 | 16/0 | 12.05 | 104/104 | 174/174 |
| wine-east (rec) | 2097/0 | 320/0 | 16/0 | 12.05 | 103/103 | 174/174 |
| hall (rec) | 2133/0 | 320/0 | 16/0 | 12.05 | 102/102 | 174/174 |
| kitchen-pantry | 2097/0 | 320/0 | 16/0 | 12.05 | 102/102 | 174/174 |
| portal (rec) | 2205/0 | 320/0 | 16/0 | 12.05 | 109/109 | 174/174 |
| **recommended** (host-B + wine-east + hall + portal) | **2277/0** | 320/0 | 16/0 | 12.05 | **112/112** | 174/174 |

How the variants are built:
- **Diffs.** Each diff stands alone against `5c3-layout`'s `render_plan.py` and applies cleanly
  (`git apply --check`).
- **Block structure (b2's rule).** All constants and two functions sit in one `# --- 5c3: extras ---` …
  `# --- end 5c3 ---` block after `LAWN_RISE`. The functions are `extras_main(v)`, which draws, registers and
  sets targets, and `extras_report()`, which prints the measured clearances. Two 1-line hooks, each wrapped in
  the same markers, call them: one in `main_plan` just before `out += columns(v)`, and one in `__main__` after
  `clearance_report()`. No existing line changes.
- **Output.** The sheet SVG changes only by the new pieces. The other check lines are identical to the
  baseline apart from the pair counts. `export_luau.py` runs on the recommended set (439 constants, 286
  targets).
- **Clearance report.** `extras_report()` adds what the script lacks: each piece's nearest free-standing
  neighbour, and the named pairs below (printed as "ok X (need Y)").
- **Crops.** The magenta lines in the crops are those pairs, drawn on the scratch SVG only.

## 1. Questions (options, rec, reasoning, checks, crops, diffs)

Before placing anything, these are the hall's fixed limits:
- the 12-wide targets: stair top (54, 100), host desk (79, 107.5), DJ front, the three standing-table lanes,
  portal (152, 97) and east wing (206, 111);
- the void lanes, built at exactly 12.00 (x 36–48 and 88–100);
- the lounge lane, 12.6 (x 20–32);
- the route along the core's east face, exactly 12.0 against the cross at y 112–128;
- columns A1, A2 and B1, each needing 6.

Floor-standing pieces fit only on the core's south face (shallow, west of the door and east of the desk), the
core's west face south of the kitchen (y 116–134, outside A2's ring at x 28), and the core's east face north of
the cross (y 136–164).

### Q1. Waiting lounge by the host desk (item 8): where?

All three options also place the **G3 meat display fridge** flush beside the host desk:
- `MEAT_FRIDGE` (83, 113.5, 91, 116), as deep as the desk and as long as HWA's aging cabinet.
- The host-desk target keeps **7.2** (it needs 6).

The existing south-west lounge stays as it is in every option.

- **A. No new lounge.** The south-west lounge stays the waiting area (README §5 already calls it that). The C9
  coffee bar goes under the wordmark, west of the door: `COFFEE_BAR` (48, 113.5, 60, 116). The stair-top target
  keeps 13.5.
  - Crop `crops/extras-host-A.png`, diff `variants/extras-host-A.diff`.
  - Cons: the waiting lounge is about 70 studs from the desk, out of sight across the water. It doesn't answer
    "by the host desk".
- **B. In front of the wordmark (rec).** `WAIT_LOUNGE` (41, 106.5, 60, 116):
  - a sofa against the core face under the wordmark;
  - the hall lounge's low table turned east-west in front of it;
  - an armchair at each end facing across the table.

  The coffee bar goes round the corner on the core's west face: `COFFEE_BAR` (41.5, 117, 44, 129), with its
  back panel for the C5 mirror. Measurements:
  - stair-top target to the lounge: **6.5** (needs 6);
  - core door jamb: 2.0 clear;
  - coffee bar to column A2: 13.5.

  Crop `crops/extras-host-B.png`, diff `variants/extras-host-B.diff`.
  - Why: it mirrors the host desk across the door (wordmark and waiting on the west, desk and meat fridge on the
    east). It is the first thing seen leaving the lift lobby and the last thing coming up the west flight. Guests
    who wait sit next to the coffee bar.
- **C. On the core's west face, facing A2.** `WAIT_LOUNGE` (34.5, 109, 44, 128). The coffee bar goes under the
  wordmark, as in A. Measurements:
  - lounge to column A2: **6.5**;
  - lounge to the kitchen's south edge: **6.0** (keeps the service passage's south mouth at 6);
  - stair-top target to the coffee bar: 13.5.

  Crop `crops/extras-host-C.png`, diff `variants/extras-host-C.diff`.
  - Cons: it is round the core's corner, out of the desk's sight, and it fills the space a living wall would use
    (Q5).

### Q2. C2–C5 (bar fronts, under-bar kit, beer taps, back-bar mirror) on the main floor: where?

The main floor has no bar, so these picks have no natural site.

- **a. Fold them into the C9 coffee and tea bar (rec).** The coffee bar becomes the main floor's one counter:
  - a reeded oak front with a brass kick plate and a padded bumper (C2);
  - under-counter kit: a speed rail with soju and brown bottles, an ice well, a glass washer and bar mats (C3);
  - a two-tap beer tower with invented brands, for example "한빛 HANBIT" lager and "구름 GURUM" pale (C4);
  - a bevelled, brass-framed mirror panel on the core face behind it (C5).

  This adds about +40 parts on the coffee bar and has no plan impact beyond Q1's coffee bar. In host-A/C the
  coffee bar stands under the stone wordmark, so the mirror must stop below the plate (or go). That's one more
  reason for B.
- **b. A separate drinks counter**, for example on the terrace by the portal opening. It needs new floor that
  the terrace's glass strip doesn't have (11.7 between the glass and the grill chairs). Not tested; not
  recommended.
- **c. Taps and a mirror at one of dining's service stations** (north dining's station on the core's north face).
  There would be no bar front, because a station is a walnut sideboard. Dining agreed to host it only if this is
  picked.
- **d. Skip on the main floor.** The lower floor's three bars already carry C2–C5 (5c1, 5c2).

Why a: it is the one place guests stand at a counter on the main floor. It keeps the drinks by the waiting
lounge and costs little.

### Q3. G7 lit wine wall: where?

- **a. On the core's east face, facing core-side dining (rec).** `WINE_WALL` (92, 136, 94, 162): 2 deep (as
  HWA's glass case), running from the cross's north end to the core's wall line. Measurements:
  - the route north to the core-side tables: **13.0** (needs 12);
  - the cross: 18.0;
  - the 12.0 stretch beside the cross (y 112–128) is untouched.

  Crop `crops/extras-wine-east.png`, diff `variants/extras-wine-east.diff`. Dining is told to keep core-side
  furniture at x ≥ 106 for y 136–162.
  - Why: diners see it, it lines the route to north dining, and it uses a blank 26-long face.
- **b. A freestanding double-sided glass cellar in place of the hall lounge's tree plinth** (6 square, same
  footprint, so no plan change). It loses the lounge's tree.
- **c. Skip a floor piece.** Bottles go in a high display on the core's south face. It would compete with Q4's
  moon.

### Q4. The moon sculpture: form, place, finish (art, item 8)

- **Place (rec):** a disc relief high on the core's south face, on the entry axis (x 68), about 16 across, from
  about +24 to +40 above the floor. It is flush on the face over the hanji panels below.
  - It is seen leaving the lift lobby when you turn back, all the way up the west flight, and from south dining
    across the void.
  - Restrooms agreed to "one moon in the hall": their J3 stair pendant over the landing becomes a cluster of opal
    globes, not a disc.
  - No plan impact.
- **Form.** README §8 allows curves only for the columns, the hoods and the two venue exceptions, so a round
  moon is a third exception:
  - a. A true round disc, a Cylinder part (**rec**: the moon is the brand's signature, as the halo is the
    club's).
  - b. A stepped, orthogonal "pixel" disc of horizontal slabs, about 20 parts, which stays within §8.
  - c. A square moon panel.
- **Finish:**
  - a. A glowing disc in the light shaft's cream Fabric (the existing shaft-core finish), lit from behind by a
    hidden SurfaceLight like the shaft. No new entry. It reads as a glowing panel, which §9 allows (**rec**).
  - b. An unlit disc in Ceramic (236, 232, 224), grazed by a hidden SpotLight.
  - c. A Limestone relief.
- **Rejected alternatives:** a suspended sphere over the standing tables (the light shaft hides it from the core
  door) and a moon jar on a plinth (it duplicates the vases).

### Q5. Hall greenery: the user's picks against README §10 ("indoors, one quiet gesture per space at most")

The picks put planters with trees and ferns, a living wall (G6) and the existing lounge tree in the one hall.
"Along the hall and between rafts" breaks the 6 aisles:
- the east channel kerb strip (x 104–108) would leave 4.5 to the south tables' unseated ends;
- the north-raft joint gap is 4;
- the cross lanes between table ends are 8.

The checks don't see furniture-to-furniture gaps. Dining agreed to drop both spots.

- **a. Amend §10 for the hall (rec):**
  - **head planters** at each channel's head, `HALL_PLANTERS` (32.6, 92, 35.4, 94) and (100.6, 92, 103.4, 94):
    stone boxes with a small tree and ferns, the width of the cube row, like a last stepping stone that grows a
    tree at the water's source;
  - the **living wall** on the core's west face above the coffee bar, from the bar's back panel up to about the
    raft line (+24), with a 1-deep trough at its foot, facing the hall lounge.

  The planters have the cube rows' width because the void lanes are 12.00 built: the cubes to the balustrade's
  shoe, `Kit.Detail.SHOE_D` 0.6 outside the void line. A planter wider than the cube row would cut the lanes'
  mouths below 12 built (the channel's full 4 width gives 11.4 built). Each planter keeps **12.6** to the void
  in plan, the same as the cube rows, so the lanes are unchanged. The east planter keeps **13.2** to the
  cross's south arm (needs 12). Any wider or deeper and it pinches the hall's 12-wide way to the portal lane:
  tested, the channel width at 2 deep passes, but shifted 0.6 east or at 3 deep, portal and east-wing reach fail.
  - Crop `crops/extras-hall.png`, diff `variants/extras-hall.diff`. The same diff also holds the vase plinths and
    the channel lanterns (below).
- **b. Living wall only, no planters.** One gesture, §10 kept in spirit.
- **c. Planters only, no living wall.**

Also in the hall diff, with no question needed:
- **Celadon vases on plinths:** three plinths along the void's north rail over the east flight, facing the core
  door, `VASE_PLINTHS` x 77–87, y 94–96 (a plinth's side off the void's edge, 1.4 clear of the balustrade shoe).
  The host-desk target keeps 11.5.
- **G5 seokdeung:** four stone lanterns standing in the channels between the end pairs of cubes (y 14 and 86),
  inside the cube rows' line, so no lane changes.

### Q6. L5 hanji paper-lantern wordmark: where?

- **a. Hung on fine cables over the waiting lounge's front (rec).** About (51, 103), bottom at DOOR_H + 2
  above the floor, about 4 × 4 × 10. It reads "달빛" vertically over "DALBIT", and is lit inside (1 small
  light). It faces the top of the west flight, so arriving guests see it ahead of them. No plan impact
  (above head height).
- **b. On the core's south face under the moon.** It would duplicate the stone wordmark on the same face.
- **c. Skip.** The stone wordmark stays the only one.

It stays out of the stair void (restrooms' pendant). The hanji wall panels (no question) go on the core's south
face upper field around the moon:
- oak-framed cream panels in a grid, from DOOR_H + 2 to about +44;
- softly backlit by a hidden cove (2–3 SurfaceLights, no shadows).

### Q7. Kitchen pantry (H3): floor rack or not?

- **a. No plan change (rec).** The two existing wall shelves above head height become the pantry wall: jars of
  gochujang and doenjang, tins and bottles. A hanging pot rack goes over the island. Rice sacks go on the
  island's under-shelf.
- **b. A floor rack on the east wall.** `PANTRY_RACK` (34, 138, 35.2, 144): 1.2 deep (what the east aisle has
  beyond 6), from the south counter wall to the parked door leaf. The east aisle there drops to **6.0** (needs
  6). The walk-in dummy door then moves north of the kitchen door (y 160.5–163.5).
  - Crop `crops/extras-kitchen-pantry.png`, diff `variants/extras-kitchen-pantry.diff`.

### Q8. Exposed glow: string lights (J4) and patio heaters (item 8) against README §9

§9 hides all architectural light and allows Neon only recessed.

- **a. (rec)**
  - **String-light bulbs:** small Glow (Neon 128, 106, 82) beads at a low value with no light instances, a
    deliberate visible exception for the terrace only.
  - **Heater glow:** the Embers Neon under a dark grille in the burner head (recessed, as on the grills), with one
    fire-colour PointLight per heater (Range ~8, no shadows) that flickers like the embers.
- **b.** As a, plus about 6 unshadowed PointLights along the strings.
- **c.** Skip the string lights; heaters as in a.

### Q9. Celadon (art: celadon vases): a new Palette entry?

- **a.** A new `Celadon = { SmoothPlastic, rgb(150, 178, 158) }` at Reflectance 0.15. It is a muted grey-green,
  tilted slightly cool so it still reads as celadon under the 2800 K light. It's a glaze colour, so it is a §7
  accent and needs the user's yes (**rec**, since the user picked celadon by name).
- **b.** White porcelain (baekja) from the existing Ceramic. No new entry, but not celadon.
- **c.** Soju glass, opaque (90, 150, 100). Too saturated.

### Q10 (small). G5 river pebbles under the water

The channel water is opaque reflective Glass (README §7, §19), so pebbles under it are invisible.

- **a.** Skip the pebbles (**rec**).
- **b.** A pebble strip on the channel floor at the south ends only, by the facade (still under water, so still
  hidden).
- **c.** Lighter or partly transparent water. That's a palette change, and it ties into §19's "the channel water
  still reads dark".

Lotus pads (Greens, with a few flowers in the Pork tone, a food colour) float in both channels, walkable and
decor only.

### Second positions for the single-position pieces (untested levers if the user dislikes the first)

- **Patio heaters:** on the lawn's west edge (x 170–174) opposite each grill, instead of at the table ends.
- **Vase plinths:** flanking the waiting lounge's front (x about 39 and 62, y about 104), instead of the void
  rail.
- **Seokdeung:** on the kerbs at the channels' south ends, instead of in the water.
- **Telescopes:** at the open ends' west corners (x about 146), if the loungers shift east.
- **Lean rails:** shorter runs only in front of the benches (x 156–184).
- **Lawn game table:** no second pocket fits (§4).

## 2. Placements with no plan impact (position and approach)

- **G8 host desk:** on the desk top:
  - a reservation tablet (black glass slab on a brass stand);
  - a pen pot with pens;
  - a stone bowl of mints;
  - a brass call bell;
  - an oak menu holder with 4 menus.

  Restrooms puts a small brass "화 HWA" plate on the desk's front beside the wordmark plate (agreed). Their L3
  menu light box goes inside the lift lobby, not on the outer face.
- **Meat fridge (G3) detail:** a Fitout.vitrine with shelves of Beef/Pork marbled cuts on trays and a CaseGlow
  light. It matches the butcher case's stainless and glass.
- **Coffee bar (C9) kit:**
  - an espresso machine (Stainless, Brass);
  - a grinder;
  - a kettle;
  - cup and saucer stacks (Ceramic);
  - tea tins;
  - plus Q2's drinks kit if chosen.
- **Living wall (G6):** core's west face, x 43–44 trough, y 117–133. The foliage field above the coffee bar's
  back panel uses Foliage, Greens and Lawn tones in clumps; some clumps are tagged for sway.
- **Hanji wall panels and the moon:** the core's south face upper field (Q4, Q6).
- **L5:** hung at about (51, 103) (Q6a).
- **Portal pieces without footprints:**
  - **Umbrellas:** two per lounger row in the gaps between loungers (x 153.5 and 174.5, y 14 and 226), inside the
    registered lounger blocks.
  - **String lights:** about 5 strings across the terrace strip from the x 144 glass mullions to the trough trees'
    line, at hood height or above (bottom ≥ DOOR_H + 2).
  - **Blankets:** folded throws over the backs of about half the terrace chairs.
- **Cabanas (J6), inside the solid footprint:**
  - the W/E drapes tied back to the posts in gathered bunches with a tie band (they replace the 20 pleats);
  - floor or daybed cushions;
  - a small lantern;
  - a low table with soju, glasses and a teapot;
  - a small ceiling fan in the top band (K5; the portal's soffit is +48 up, so fans go in the cabanas).
- **Pines and herb box (J4):** in the portal diff as bay indices:
  - `PINE_BAYS` (4, 5) are the two trough bays flanking the openings' break; they get pines instead of the
    angular trees;
  - `HERB_BAY` 3 is the bay south of them; its grass becomes herb rows behind an oak edge.

  No new footprint.

## 3. Kitchen (x 6–36, y 134–168): the full kitchen plus H2–H6, no plan change

Everything sits inside today's registered counters.

- **West counter (x 6–10, y 134–168), under the trough hood:** from south to north, fridge doors, griddle,
  6-burner range, a second range with stockpots (H6 steam), griddle, fridge doors.
- **Island (x 16–28, y 145–157):**
  - the south half is the **H5 butcher's block**: an end-grain oak top, cleavers in a block, and a steel;
  - the north half is the **H4 dish pit**: today's sink, a hood-type conveyor dishwasher running east-west along
    the north edge, and stacked racks at its ends;
  - rice sacks go on the island's under-shelf.
- **H5 meat rail:** behind the butcher case over the aisle y 138–145, with hooks and about 8 hanging cuts. The
  cuts' bottoms sit at AVATAR_H plus the wall shelves' clearance, so it is above head height.
- **Pass (y 164–168):**
  - a heat-lamp gantry over the pass top, with 6 lamp heads (glow only, or 6 small unshadowed lights);
  - the **H2 ticket rail** with tickets on the kitchen side of the gantry, and a printer at its east end;
  - plate racks on the pass's kitchen-side under-shelf, and plate stacks on the island.
- **East wall (inside face):**
  - the existing two high shelves become the **H3 pantry wall** (Q7a);
  - a hanging pot rack over the island;
  - a wall-hung hand sink, 0.8 deep, at y 161–163 (the aisle stays 6.4 there);
  - the **walk-in door**, a flush stainless dummy leaf with a big handle, at y 139–143, south of the parked leaf.
    Say plainly that the cooler it implies would sit where the service passage is: it's decor, and staff areas
    are phase 6.
- **Reachability:** the four aisle targets and the two butcher-counter targets are unchanged. Optional, for phase
  6: add Plan targets for the dish pit and the walk-in door.

## 4. Portal, terrace and cabanas (diff `variants/extras-portal.diff`, crop `crops/extras-portal.png`)

- **Patio heaters:** `HEATERS`, one per terrace grill on the row's axis at the tables' unseated ends (y 54, 74,
  134, 154, 174, 194), a pedestal square each. The nearest table end is 3.2 away, which is an unseated end, not
  an aisle.
- **Lawn game table (a baduk board on a low soban) with 4 floor cushions:** `GAME_TABLE` (181, 147), midway
  between the two northern cabanas, with N, S and W targets. Measurements:
  - cabanas: **15.8**;
  - the lawn lane to the terrace chairs: **8.0**;
  - planters east: 4.8.

  It is the only pocket that fits the 10.4 square. The south pocket (y 46–60) leaves 1.8 to cabana 1, and the
  y 72–90 pocket sits on the door-to-door crossing.
- **Lean rails:** `LEAN_RAILS`, a 0.8 oak ledge on the inside of both portal-end balustrades. The loungers keep
  8.4.
- **Telescopes:** `TELESCOPES`, two at each open end east of the loungers on the loungers' pitch (x 185 and
  192), against the lean rail. The loungers keep 8.2, and each telescope has a width-6 target.
- Nothing restricts players: everything is climbable, and nothing blocks the ends (README §17 item 6).

## 5. Effects in my zones: what 5c3 adds to 5c2's shared client motion script

5c2's step 12 writes `Ambient.client.luau` (b1's name), which drives tagged pieces. 5c3 adds tags, not a second
script:

- **Plant sway (K3), the existing tag:**
  - the hall head planters' trees and ferns;
  - a subset of the living wall's clumps;
  - the two portal pines and the herb rows;
  - the 11 portal trough trees, if they aren't already swaying.
- **Water ripple (K2), one new kind:** one thin, nearly transparent sheet over each channel's water (the cubes
  pierce it), moved by a slow, tiny CFrame offset. +2 parts, and a `Kit.Motion` amplitude and period.
- **Steam (K4/H6):** kitchen stockpots and any stone pots on main-floor tables reuse 5c2's dolsot steam
  emitters and tag. The emitters are server-side ParticleEmitters with the default texture.
- **Grill smoke and ember flicker:** the 40 main-floor grill tables get the same options as HWA's through the
  shared `grillTable` (A8). The portal grills' smoke rises into their vents.
- **Fire-light flicker tag:** the patio heaters' lights, the cabana lanterns and the seokdeung glow, if lit.
- **Fans (K5):** the 3 cabana fans use 5c2's `Blades` kind with its Pivot attribute.
- Cabana fabric already sways (README §13). The tied-back drapes keep it.

## 6. Palette and Finish

- **New entry, needs a yes:** Celadon (Q9).
- **Finish choices that need the user:** the moon (Q4) and exposed glow (Q8).
- **Reuse, to be reported only:**
  - living wall: Foliage, Greens and Lawn;
  - planters: board-formed Concrete (as the portal's troughs) with a Brass line; Black stone for the head
    planters if they should match the kerbs;
  - umbrellas: the cabana fabric, with Oak poles and Brass fittings;
  - blankets: CharcoalWool (5c2's entry), or the opaque cream Upholstery if CharcoalWool isn't approved;
  - telescopes and lean-rail brackets: Brass;
  - heaters: Hood, Grate, Embers;
  - meat fridge: Stainless, Glass, Beef, Pork;
  - wine wall: Glass, Oak racks, and BarBrown/BarSoju bottles;
  - mirror: Water (smoked), as HWA's;
  - hanji: the opaque cream Fabric;
  - seokdeung: Concrete;
  - lotus: Greens and Pork.

## 7. Parts (sent to budget)

| Group | Parts | Lights |
|---|---|---|
| Hall and host side (fridge 70, desk 20, lounge 185, coffee bar 100 with Q2a, wine wall 370 or a lighter 200, planters 60, vases 27, seokdeung 28, lotus 16, moon 25, hanji panels 90, L5 20, living wall 120) | about 1,135 | about 10 |
| Kitchen additions (on today's 259) | about 550 | 0–6 |
| Portal (heaters 42, blankets 36, telescopes 36, lean rails 30, game table 30, umbrellas 48, pines +20, herbs +25, string lights 165, cabanas +135, fans 21) | about 590 | about 9 |
| Effects (ripple sheets) | 2 | 0 |
| **Total** | **about 2,270** | **about 20–25**, shadowed only the moon's light if Q4b |

## 8. Agreements with the peers

- **Dining:**
  - every dining table stays inside its raft;
  - nothing of dining's goes on x 104–108 or the core's south or east faces;
  - dining keeps core-side furniture at x ≥ 106 for y 136–162 in every option (confirmed; its rec floor-seating
    platform starts at x 106 = the wine wall + 12, and can move back to 104 if Q3a isn't chosen);
  - the DJ-side window ledges (x 36–53 and 83–100, y 3–9) don't clash with mine;
  - a drinks counter at a station only if Q2c is picked;
  - dining's diffs replace main_plan's dining loops with one marked 5c3 call. My hooks sit just before
    `out += columns(v)` and in `__main__`, not near "# dining:" or "# east wing tables", so the two sets of
    diffs don't overlap textually. A combined run passes (end of checks-extras.txt): dining-base, platform-core,
    north-c, south-b, wing-c, stations and ledge-hall, then extras-recommended and restrooms-a, applied in
    that order. Results: columns 2610/0, rings 338/0, spine 12.05, main 139/139, lower 181/181. The wine
    wall keeps exactly 12.0 to dining's floor-seating platform (x0 106). `extras_report` measures the wine
    wall to whatever piece stands east of it in its band (raised floors included), so it works with any
    core-side layout. The first version crashed when the core-side tables were gone; dining found that.
- **Restrooms:**
  - their recommended option stays inside the core (no clash);
  - their option B-main (a block at x 34–44, y 98–134) would collide with the coffee bar, the living wall and host
    option C; if it's picked, those move (the coffee bar goes under the wordmark, as in host-A);
  - L3 sits in the lobby;
  - the HWA plate goes on the host desk;
  - J3 is opal globes, so the hall has one moon.
- **Budget:** the estimates above were sent. Budget's "Extras and all-zone items" column (6,745 at the
  base tier, budget.md §5) is wider than my 2,270. It also holds the all-zone items and other peers' extras
  (service stations, window ledges, signage, panelling and so on). My pieces sit in it at the figures above.

## 9. Reproducing

The variants come from a scratch generator, `gen.py`, in the session scratchpad (not in the repo). It writes
each variant's `render_plan.py`, runs it, writes its diff, and draws the magenta clearances on a copy of the SVG.
To check any diff by hand:
1. Apply it to a copy of `plans/render_plan.py`.
2. Run `PYTHONDONTWRITEBYTECODE=1 python3 rp.py out.svg`.
3. Read the "extras:" lines after the clearance report.

## 10. Update: restrooms move into the south-west lounge

The user rejected the lift-shaft restrooms. Restrooms' new main-floor pair is a stone block against the west
glass, with two layouts:
- **lounge-north (rec):** x 3–20, y 75–106. It replaces the lounge's north sofa group.
- **lounge-shift:** y 78–106. The sofa groups move south and the tree goes.

I applied each `restrooms2-lounge-*` diff together with extras-recommended:
- columns 2367/0;
- main 119/119 (lounge-shift 120/120);
- lower 176/176;
- every extras pair unchanged.

None of my pieces is in the south-west lounge. Two effects on my questions:
- **Q3b goes with lounge-shift.** That option puts a glass cellar in place of the tree plinth, and lounge-shift
  removes the tree.
- **Host-A weakens under either layout,** because it keeps the south-west lounge as the waiting area. That
  makes host-B the clearer rec.
