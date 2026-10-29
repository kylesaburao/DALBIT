# Phase 5c1 writer brief W2 (from BA2): the ECLIPSE furniture families and dressing

You write Kit and Build code for BA2, the phase 5c1 builder (ECLIPSE detail) of Dalbit. The repo is /Users/kyle/Desktop/k-bbq-roblox. W1 has finished the rig (read its report section in this brief's appendix, if present, and its code: Build/Club.luau and Build/ClubRig.client.luau, plus the Kit entries it added). You are now the only writer of studio/build/Kit.luau and studio/build/Build*.luau. Don't touch render_plan.py or Plan.luau: the plan constants are final (read studio/build/Plan.luau).

## Rules (binding): the same as W1's
Read /private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox/837e7afd-e3d5-4aec-8566-ca77fcd1d430/scratchpad/5c/w1-rig-brief.md, sections "Rules" and "Read first". In short:
- unparented tests from a cloned kit only;
- Plan/Kit values only, no new literals;
- constructors parametric and extended through opts;
- every existing caller outside ECLIPSE byte-identical (the slice exact);
- no commits.

## Why this matters beyond ECLIPSE
These constructors are the furniture families that 5c2 (HWA lower, UMBRA; BA1) and 5c3 (the main floor; BA2) will reuse. Build them as families:
- one parametric constructor per piece type;
- variants and zone finishes through arguments;
- detail on by option, so other zones switch on later with one argument change and nothing re-written.
Document each constructor's opts in a header comment.

## The user's answers that bind this work (brief 08 §2 items 7, 8, 10; catalogue 08b §A, §C, §D)
- "Very rich" detail: chairs and stools about 30–50 parts, tables 40–80, booths 60+. Don't economise.
- A4 brass sabots (foot caps) on chair, stool and table legs. A3 visible joinery (through-tenons and wedges in a contrasting wood) where there is wood. A5 cushion construction: a separate top panel, a welt or piping band, a button-tufting grid on lounge pieces. A2 chair variants: armchair, side chair, bar-height stool, counter stool, child booster seat. Build the STOOL variants now (bar, counter), plus the booster as a separate small constructor. The armchair and side chair belong to the Korean modern chair family, which is 5c2's (BA1): leave hooks only, don't build them.
- A7 table tops with an edge profile: a chamfer or bullnose band, a thin brass inlay line, a darker border. A11 booths: tufted backs, a capped back rail, a plinth with a toe recess, a hidden LED under the plinth. A12 banquettes: a separate back cushion per seat, a thin shelf ledge on top. A15 stools: a footrest ring, a swivel base plate, an optional backrest. C8: ECLIPSE bar stools are BACKLESS.
- ECLIPSE seating upholstery is ClubLeather (approved; W1 added it to the Palette). The club's furniture frames are black, with brass trim where the club uses it today. Read Kit.Finish ClubFurniture and the existing ECLIPSE pieces.
- C2 at the service bar: a fluted/reeded front, a brass kick plate, a padded leather bumper rail. C3 under-bar kit: speed rails with bottles, an ice well, a glass washer, a garnish tray, bar mats, shakers, jiggers (on the staff side, under the counter top).

## Build in ECLIPSE (positions from Plan; read each new constant's comment in plans/render_plan.py)
1. **Stools** (Furniture.stool): new detailed kinds "bar" and "counter" with opts:
   - back (bool);
   - footring;
   - a cushion with piping;
   - a swivel plate;
   - a turned or tapered post with collars;
   - a base disc with a brass rim and sabots.
   The existing "post" and "block" kinds stay byte-identical. Use the detailed kind at:
   - the service bar (SERVICE_STOOLS);
   - the high-tops;
   - the VIP rail table.
   Seat parts at BAR_SEAT_Z above their floor (VIP: the ledge floor).
2. **High-tops** (a new Furniture.highTop): round, counter height, with an edge band, a brass inlay ring, a pedestal with collars, a footring, a base, sabots, and a small candle or lamp prop. Stools around each per the plan's stool count and positions, facing the table.
3. **Leaning ledges** (a new Fitout.ledge): a top with an edge band, brackets or uprights, a brass foot rail on standoffs with end caps. Used on the pit rim rails (the ledge on top of each PIT_RAILS segment; the rail itself stays as it is built, or is replaced by the ledge assembly if they overlap: your call, say which) and on the wall ledges from Plan.
4. **Lounge banquettes along the glass** (Fitout.banquette extended, or a new Fitout.loungeBanquette if the existing one can't take it cleanly):
   - low, ClubLeather;
   - a per-seat back cushion with welt;
   - a per-seat seat cushion with a top panel and piping;
   - a plinth with a toe recess and a white edge light (a LedWhite Neon line along the toe; one SurfaceLight per segment at most, no shadows);
   - a shelf ledge on top of the back;
   - the glass-side face inset by MULLION_D/2 like the booths.
   Seat parts at SEAT_Z, one per seat, at the plan's pitch. Cocktail tables (Fitout.roundTable extended): a low round top with an edge band and inlay, a pedestal and base, and a tea-light prop.
5. **VIP booths** (Fitout.booth extended with A11, applied to the 2 VIP booths only):
   - a tufted back (a button grid);
   - a capped back rail;
   - a plinth with a toe recess and a hidden LedWhite line;
   - the table upgraded with A7.
   Bottle service on each booth table: an ice bucket with bottles, sparkler bottles (a bottle with a small Neon tip), a glass set, a presenter tray.
6. **The VIP rail table** with its stools; the **VIP host stand** (a lectern with a brass lamp and a tablet); the **VIP restroom door** (a leaf, frame, brass pull, and a small backlit "VIP" sign as SurfaceGui text; decor only, no prompt); the **champagne wall** on the partition above the booths (a lit grid of shelves with bottles, a LedWhite back glow, and one SurfaceLight with no shadows).
7. **The vestibule:**
   - the coat check upgraded: a counter with a top, a front panel and a brass trim; behind it a hanging rail with hangers and some coats (blocks), ticket stubs, a tip jar and a card reader on the counter;
   - the security podium detailed;
   - the photo wall: a black panel with a backlit ECLIPSE wordmark (SurfaceGui text, a built-in font; one SurfaceLight with no shadows) and a floor mark.
8. **The service bar** (lowerBar, extended through opts for the service bar only):
   - C2 front and C3 under-bar;
   - the back-bar display: a lit bottle wall (shelves with LedWhite under-glow and bottles in mixed glass), glass racks, a beer tower with taps (generic handles), an ice well;
   - the detailed stools.
10. **The north end** (the user's later answers; positions from Plan):
   - a SUNKEN SOFA LOUNGE one step down along the north glass: build the sunken floor (a cut in EclipseFloor plus a PolishedBlack or Black sunken floor, and a step with a lit LedWhite nosing like the pit's), and sofas around a lit coffee table. The sofas are ClubLeather with A5 cushion detail (tufting grid, piping, throw cushions), and the coffee table has an edge profile and a hidden LedWhite under-glow (one SurfaceLight, no shadows);
   - a drink-ledge RING around columns C2 and C3 at standing height: a segmented ring of blocks approximating a circle around the column (a derived count of segments at derived yaws), with a brass edge and brackets;
   - MIRROR PANELS between the north glass bays: use an existing reflective palette entry, or say what you need;
   - the west-wall LOUNGE ALCOVE banquette (Plan), with the same family as the glass banquettes.
11. Check the ledges around the columns and the sunken step against the walk targets in Plan (BA2 reruns the gates later).
9. **Acoustic panels** on the CLUB_ACOUSTIC_RUNS: a pattern of black fabric-wrapped blocks at two depths. Use a matte black Finish mapped to an existing palette entry (Hood or Black), and say which.

## Test (unparented): the same as W1
- full building diff: only ECLIPSE lines changed (give counts by area);
- the slice exact;
- 0 unanchored;
- every Seat at its plan height (list them);
- the literal grep;
- parts per constructor and per zone;
- new lights (all no-shadow);
- total ECLIPSE parts.

## Report to BA2 ("main")
Report the same items as W1's, plus each constructor's opts so 5c2 and 5c3 can reuse them.

## Appendix: the final plan constants (the plan writer's report; read their comments in plans/render_plan.py)
- Door: DOOR_LEAF_T, CLUB_DOOR_LEAF, CLUB_PLAQUE_W/GAP, CLUB_DOOR_PLAQUE (W1 builds the door face).
- Ledges: LEDGE_D 1, LEDGE_FOOT_SET 0.7, PIT_LEDGES (west and north rail runs only; no ledge on the south run), CLUB_WALL_LEDGES ((146,88,146,156,270), (147,156,164,156,180)), CLUB_COL_RINGS ((220,120), (220,220)), CLUB_COL_RING_R 9.
- High-tops:
  - CLUB_HIGHTOP_R 1.5, CLUB_HIGHTOP_STOOL_OFF 2.9, CLUB_HIGHTOP_REACH;
  - CLUB_HIGHTOPS (x, y, stools, yaw of the first stool) and CLUB_HIGHTOP_STOOLS (x, y, yaw faced) for each stool;
  - CLUB_STANDING_TOPS ((176,214.5), (185,214.5), (203.5,214.5)): standing tops without stools; same table, no stools.
- Banquettes:
  - CLUB_BANQUETTE_SEAT 2.5, CLUB_BANQUETTE_BACK 1, CLUB_BANQUETTE_D 3.5, CLUB_COCKTAIL_R 1.2, CLUB_BANQUETTE_PITCH 8;
  - CLUB_BANQUETTES (x0,y0,x1,y1,face): 3 east-glass runs plus the west alcove (146,184,149.5,190,270);
  - CLUB_BANQUETTE_TABLES, CLUB_BANQUETTE_SEATS (7,5,4,2).
- Sunken lounge:
  - CLUB_LOUNGE_DROP 1, CLUB_LOUNGE (169,222,205,237);
  - CLUB_COFFEE_HALF (3,1.5), CLUB_SOFA_D 3.5, CLUB_SOFA_GROUPS ((176.5,228), (197.5,228));
  - CLUB_SOFAS (6 sofas, x0,y0,x1,y1,face; U-groups open north to the glass, a 6-wide step opening at x 184–190), CLUB_SOFA_SEATS (2,1,1,2,1,1).
  - North-glass mullions sit at x = 3 + 6k (171…201 face the lounge): mirror panels go between them.
- VIP: VIP_RAIL_TABLE_D 2, VIP_RAIL_TABLE ((166,124,186,126), (196,124,205,126)), VIP_RAIL_STOOL_Y 121, VIP_RAIL_STOOLS ((168..184), (198.5, 202.5)) at SERVICE_STOOL_PITCH, VIP_HOST_STAND (192,123,196,126), VIP_RESTROOM_DOOR (167,173), VIP_CHAMPAGNE_WALL (174,206).
- Vestibule: PHOTO_WALL (154,162,0).
- Acoustic: CLUB_ACOUSTIC_RUNS (6 runs: the west wall and the partition's north face).
- FACE_N 0, FACE_E 270 (alongside FACE_W, FACE_S).
