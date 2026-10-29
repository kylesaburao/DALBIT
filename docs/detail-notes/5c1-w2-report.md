# Phase 5c1 W2 report: ECLIPSE furniture families and dressing (to BA2)

Written by W2, BA2's Kit and Build writer. All tests ran unparented from a clone of
`ServerStorage.DalbitBuild`; the place itself is unchanged. Nothing is committed.

The mirrors as tested (length and checksum); the clone's Sources matched these, and no repo edit
followed the last test:

| Module | Length | Checksum |
|---|---|---|
| Kit | 74456 | 170592420 |
| Build | 113142 | 459372593 |
| Build/Fitout | 85095 | 220814693 |
| Build/Furniture | 27467 | 610603827 |
| Build/Club | 56760 | 921716340 |
| Build/Props | 15501 | 786021771 |
| Build/ClubRig | 16012 | 426250725 |

The place's DalbitBuild is still W1's (Kit 58003 / 411120158, Build 95122 / 147935841). A push of
these mirrors should rebuild the building to 13286 / 591439003. The test clone and its `_G` helpers
are destroyed.

## Files changed (mirrors only)
- `studio/build/Kit.luau`: Finish entries, `Finish.ClubBottles` and `Finish.Coats`, the
  `Kit.Light.ClubPhoto` light, Detail values, and the `Kit.tube` helper.
- `studio/build/Build.luau`:
  - the deck drop under the lounge, and the lounge floor;
  - the service bar's detail through `lowerBars().Service`;
  - `CLUB_BOOTH` A11;
  - the new `clubFurniture(f)` in the Eclipse zone, and `PropZones.Lower.Eclipse` rewritten;
  - the rig's new attributes.
- `studio/build/Build/Furniture.luau`:
  - new stool kinds `bar` and `counter`;
  - new constructors `Furniture.booster` and `Furniture.highTop`;
  - exported helpers `Furniture.cushion`, `footring`, `turnedPost` and `discBase`.
- `studio/build/Build/Fitout.luau`:
  - extended through opts: `booth` (A11), `roundTable` (opts), `loungeTable` (opts), `backBar` (opts);
  - new: `tufts`, `cushionRow`, `pedestal`, `tableTop`, `ledge`, `ledgeRing`, `loungeBanquette`,
    `counterTable`, `barWorkZ`, `barCounter`, `underBarLayout`, `underBar`;
  - exported: `facingSide`, `OPPOSITE`, `FACING`.
- `studio/build/Build/Club.luau`:
  - `laser` changed: emitters raised if below LASER_MIN_Z, Origin on the lens face, rest pose tilted
    up and ending at a wall or the ceiling;
  - the haze `Texture` set;
  - the plaque factored into a helper, with `doorFace`'s output unchanged;
  - new: `faceAxis`, `lectern`, `decorDoor`, `bottleWallSpots`, `bottleWall`, `coatCheck`,
    `photoWall`, `acousticPanels`, `mirrorPanels`, `rimLines`, `beerTower`.
- `studio/build/Build/Props.luau`: `flute`, `champagne`, `sparkler`, `spirit`, `iceBucket`,
  `presenter`, `bottleService`, `teaLight`, `cordlessLamp`, `jigger`.
- `studio/build/Build/ClubRig.client.luau`: the jitter fix, the VIP sweep by range, the laser
  raycasts with upward-only tilt, and the LED wall's base and knee.

## Gates (unparented, from the clone)
- **Building:** 13286 / 591439003, against W1's live 9276 / 750619669. The net is +4010 lines,
  grouped by area:
  - Lower/Eclipse: +4121 −122;
  - Lower/EclipseFloor: +3 −1 (the cut for the lounge);
  - Lower/SunkenLounge: +5 (new: the floor and 4 risers);
  - Structure/MegaDeckBelow: +5 −1. This is the one non-ECLIPSE line, accepted and traced: the
    deck's north strip (y 206–239.85, full width) splits round BodyUnderLounge (top −1.2).
  - Nothing else changed.
- **Slice:** 487 / 393438148, exact.
- **Unanchored parts:** 0. The building has 12949 parts.
- **Eclipse zone parts:** 1491 → 5480 (+3989).
- **Lights:** the building goes from 224 to 234. Shadowed lights stay at 195: every new light has
  no shadows. The 10 new lights:
  - Led +8: 2 booth toes, 4 banquette toes, 2 coffee-table under-glows;
  - BackBarLed +1: the champagne wall;
  - ClubPhoto +1: the photo wall.
- **Seats** (Seat top in plan z; all at plan height):

  | Where | Seat top | Count | Height above its floor |
  |---|---|---|---|
  | Banquettes | 1.2 | 18 (7, 5, 4, 2) | SEAT_Z |
  | Sofas | 0.2 | 8 | lounge floor −1 + SEAT_Z |
  | High-top stools | 2.2 | 14 | BAR_SEAT_Z |
  | Service bar stools | 2.2 | 7 | BAR_SEAT_Z |
  | VIP rail stools | 3.2 | 7 | ledge +1 + BAR_SEAT_Z |
  | VIP booth seats | 2.2 | 18 | ledge +1 + SEAT_Z |

- **Literal grep** of every new or changed code line in Build, Fitout, Furniture, Club, Props and
  ClubRig: no numeric literals beyond 0, ±1, halving and doubling (the inscribed square's √(2·r²)),
  and array indices. The mirror bay count is Kit.Detail.MIRROR_EVERY. 360 is `math.deg(TURN)`. The shape and item cycles
  use `#list`.
- **Walk targets** (item 11): no lower-floor target lies within a ring's radius plus its width. The
  three lounge targets are inside the lounge, reached through the 6-wide opening by the 1-stud step.
  Gates to be rerun by BA2.

## Constructors and their opts (for 5c2 and 5c3)
Every option is off unless given.

**`Furniture.stool(parent, name, cx, cy, yaw, zFloor, zSeat, kind, finishes, opts)`**
- Kinds "post" and "block" are unchanged.
- `bar` (finishes {seat, piping, frame, trim}), **40 parts**: a round A5 cushion (body, top panel,
  two welts) whose Seat is an invisible inscribed square, a pan, a swivel plate on a brass bearing,
  a three-section turned post with collars, a 16-tube footring on spokes at zSeat − SEAT_Z, and a disc
  base with a rim on 4 sabots.
- `counter`, **33 parts**: a square cushion whose top panel is the Seat, four splayed tapered legs on
  sabots, aprons, corner blocks, and stretchers at footrest height (the front one brass).
- opts:
  - `back` (C8 leaves it off in ECLIPSE);
  - `footring` (bar; default on);
  - `swivel` (bar default on, counter default off);
  - `joinery` = the finish of through-tenon ends and wedges (A3, wood frames).
- Armchair and side chair (the Korean modern family, 5c2): hooks only. 5c2 can reuse
  `Furniture.cushion`, `turnedPost`, `discBase`, `footring` and the joinery pattern.

**`Furniture.booster(parent, name, cx, cy, yaw, zBase, f {frame, seat, piping}, opts {joinery})`**
- A child booster on a chair seat: 12 parts, 16 with joinery (measured; the header comment says about 13).
- Built and kept for later; not placed in ECLIPSE.

**`Furniture.highTop(parent, name, cx, cy, r, zFloor, zTop, f {field, border, inlay, frame, trim}, opts {stools = {{x, y, yaw}}, stool = {kind, finishes, opts, zSeat}})`**
- The table is **41 parts**: the A7 top, a spider with 4 arms, a turned pedestal with collars, a disc
  base with sabots, and a footring at FOOTREST_Z.

**`Fitout.roundTable(..., rim, opts)`**
- opts: `top` {field, border, inlay}, `collar`, `spider`, `base` {r, trim}, `footring` {z, finish}.
- Without opts the output is identical, so UMBRA is unchanged.

**`Fitout.tableTop(m, cx, cy, size, zU, zTop, f)`**
- The A7 profile, round (`size` = r) or rect (`size` = {sx, sy}): an edge band, a darker border, a
  brass inlay line and the field, each INLAY_STEP apart.

**`Fitout.pedestal(m, cx, cy, zFloor, zTop, finish, collar, baseR, trim, at)`**

**`Fitout.loungeTable(m, r, zFloor, zTop, finish, opts {top, glow {line, light}, trim})`**

**`Fitout.counterTable(m, r, zFloor, zTop, f {top, frame, trim}, opts {foot = side})`**
- Legs every TABLE_LEG_STEP with sabots, collars and cross stretchers, aprons, and a brass foot
  rail with end caps on standoffs.
- 59 parts for the 20-long VIP table, 35 for the 9-long one.

**`Fitout.ledge(m, x0, y0, x1, y1, face, zFloor, f {top, frame, trim}, opts {posts})`**
- A board with an edge band and an inlay, supports every LEDGE_STEP (posts on a rail line, brackets
  on a wall), and a brass foot rail at LEDGE_FOOT_SET with end caps.
- About 20 parts per 16 studs.

**`Fitout.ledgeRing(m, cx, cy, rIn, rOut, zFloor, f)`**
- The segment count is derived: n = ⌈TURN·rOut / RING_SEG⌉ = 29 for C2 and C3, each at its own
  derived yaw.
- Brass edge, RING_BRACKETS brackets, and a ring foot rail: **148 parts** each.

**`Fitout.loungeBanquette(m, r, face, zFloor, n, f {seat, piping, frame, top, trim, throw}, opts)`**
- opts:
  - `backD` (the back's whole depth);
  - `backH` (default LOUNGE_BACK_H);
  - `tuft`;
  - `throws`;
  - `shelf`;
  - `toe` {line, light}: the toe-recess line with one light per run, shadows off;
  - `lo` and `hi` ends: "arm", or a number for a U corner that long with no Seat.
- About 14 parts a seat.

**`Fitout.booth(m, r, back, zFloor, f)`**
- New A11 keys in f: `pad` and `tuft`, `rail` {finish, inlay}, `plinth` {line, light}, `welt`,
  `top` with `trim`.
- **184 parts** per VIP booth with its table. UMBRA's booths are unchanged.

**`Fitout.barCounter(m, name, r, front, zFloor, zTop, f {body, top, bumper, kick, led}, opts {underBar, ledLight})`** (C2)
- Returns zWork.
- Pairs with `Fitout.underBar(m, r, staff, zWork, stations, f {steel, mat, ice})` and
  `underBarLayout` (C3). Station kinds: "mat", "well", "garnish", "washer".
- `lowerBars()` entries take an optional `detail` {counter, underBar, stations, tower}, plus
  `stoolKind`, `stoolFinishes` and `backOpts`. Bar and Umbra are unchanged.

**`Fitout.backBar(..., opts {underGlow})`**

**Club constructors** (all build into m):
- `lectern(m, r, host, zFloor, f {body, top, trim, screen}, opts {lamp})`: 17 parts, used for the VIP
  host stand and the podium;
- `decorDoor(m, axis, a0, a1, c, out, zFloor, zHead, f {casing, leaf, trim}, text)`: 11 parts;
- `bottleWall(...)` and `bottleWallSpots(...)`;
- `coatCheck(m, r, front, zFloor, wallC, f {body, top, trim, coats})`: 44 parts;
- `photoWall(..., f {panel, halo, mark, markInner}, light)`;
- `acousticPanels`, `mirrorPanels(..., every, finish)`, `rimLines(m, r, zRim, sides, covers)`;
- `beerTower(m, x, y, z, yaw, f {steel, mat, handles})`.

**Props:**
- `bottleService(m, x, y, z, f {tray, rim, bucket, ice, glass, foil, tip, flute})`: 39 parts. It
  holds a presenter tray, an ice bucket with 2 bottles, 2 sparkler bottles and 4 flutes.
- `teaLight`, `cordlessLamp`, `champagne`, `spirit`, `sparkler`, `flute`, `iceBucket`,
  `presenter`, `jigger`.

**The hooks no ECLIPSE piece uses, exercised unparented** (pcall, every option on; all ran clean):

| Constructor and options | Parts | Seats |
|---|---|---|
| stool `bar`, back + footring + swivel | 44 | 1 |
| stool `bar`, no footring, no swivel | 17 | 1 |
| stool `counter`, back + swivel + joinery | 54 | 1 |
| stool `counter` at SEAT_Z | 33 | 1 |
| booster | 12 | 1 |
| booster + joinery | 16 | 1 |
| loungeBanquette facing S, arms both ends, throws, tuft, shelf, backH | 54 | 3 |
| counterTable, foot E, along y | 43 | 0 |
| wall ledge facing W | 22 | 0 |
| barCounter front N, no under-bar | 55 | 0 |
| roundTable with a top profile only | 7 | 0 |

At a low seat (SEAT_Z) the counter stool's stretchers fall to the floor, because the footrest sits
at zSeat − SEAT_Z. A low stool doesn't need them.

## ECLIPSE parts per piece and per chunk

| Chunk | Parts | What's in it |
|---|---|---|
| HighTop ×6 | 708 | tables with 14 counter stools |
| StandingTop ×3 | 123 | |
| ServiceBarStools | 280 | 7 bar stools |
| ServiceBarCounter | 113 | reeded front, kick plate, bumper, LED line, under-bar fixtures, beer tower |
| UnderBar props | 82 | |
| ServiceBackBar props | 87 | mixed bottles, 2 glass racks, an ice trough |
| VipRailTable ×2 | 374 | with 7 stools |
| VipBooth ×2 | 368 | |
| BottleService ×2 | 78 | |
| ChampagneWall | 31 | |
| Champagne | 320 | 80 bottles |
| VipHostStand | 17 | |
| VipRestroomDoor | 11 | |
| Banquette ×4 | 396 | 150, 106, 94 and 46 parts with their cocktail tables |
| Sofa ×6 | 174 | the south sofa 51, a side sofa 18 |
| CoffeeTable ×2 | 26 | |
| LoungeNosings | 3 | |
| Mirrors | 3 | |
| ColumnRing ×2 | 296 | |
| PitLedge ×4 | 78 | |
| WallLedge ×2 | 104 | |
| CoatCheck | 44 | plus 9 props |
| SecurityPodium | 12 | |
| PhotoWall | 5 | |
| AcousticPanels | 284 | |
| TableLamps | 36 | |
| TeaLights | 57 | |

W1's Rig (1147) and the other W1 chunks are unchanged.

## Choices made
- **Pit ledges:** the rails stay as built. The ledges stand outside the rail line, on posts at it,
  with no overlap with the shoe.
- **Kit.Finish:**
  - new: ClubSeat = ClubLeather, ClubPiping = Hood, ClubTrim = Brass, ClubTop = PolishedBlack,
    ClubSteel = Stainless, ClubIce = Crystal, ClubAcoustic = Hood, ClubMirror = Water (a smoked
    mirror; a true silver mirror would need a new palette entry, the user's call),
    ClubLoungeFloor = PolishedBlack, ClubThrow = opaque cream Fabric;
  - lists: Finish.ClubBottles (Soju, Brown, Crystal) and Finish.Coats.
- **Mirrors:** bays 171–177, 183–189 and 195–201 (MIRROR_EVERY = 2), so each sofa group keeps one
  clear bay.
- **Service bar foot rail:** now brass (ClubTrim), to match the ledges' rails.
- **Haze:** `Texture = D.HAZE_TEXTURE`, the built-in `rbxasset://textures/particles/smoke_main.dds`.
  It isn't in the snapshot.

## Lasers (the user's rule)
- **Values:**
  - LASER_HEAD_CLEAR = 1 (the gate's margin);
  - LASER_MIN_Z = VIP_RISE + COUNTER_Z + AVATAR_H + LASER_HEAD_CLEAR = **11.1**, the design floor;
  - the emitters' beam origin is at plan z **13.35** on the lens's front face (Attachment0 moved
    there); no stand is needed;
  - LASER_MAX_REACH = the club box's diagonal, 180.4.
- **Pitch range: 2.60° to 6°**, upward only.
  - LASER_RISE is derived as atan((ceiling − stack top) / (laser x − vestibule east wall)), so every
    beam reaches the ceiling before the west wall's 10-high climbable tops.
  - At level pitch the gate failed with −2.15 over the service back-bar's top (10 high, headroom 6)
    and +0.44 over the vestibule's parked inner door.
- **Client:**
  - each beam is raycast every frame; the raycast excludes the Lasers model and the characters, and
    is capped at LASER_MAX_REACH;
  - the end Attachment goes to the hit point (the ceiling, the truss, the walls);
  - an emitter below LaserMinY stays dark.
- **Rest pose:** tilted LASER_RISE, ending where the beam meets a wall or the ceiling.
- **Gate:** run unparented, on AABBs on a 2-stud grid. It samples every stud at sweep ±20 and pitch
  2.60 and 6, and measures to the highest standable collidable surface below each point.
  - All 14 beams PASS. **The worst margin is 3.52**, over the DJ console (top 4.6), near the
    emitters. The others are 3.52–8.17.
  - Beams end on the ceiling (26 to 59 studs), the truss chords and lacing, and a strip.
  - Exempt (headroom under AVATAR_H): the speaker cabinets (tops 7, 10 and 13), the truss (13.7 to
    14.6) and the heads' parts (11.3 to 13.3).

## ClubRig (the jitter and the Play-check items)
**Causes and fixes:**
- **Speed and spread:** they followed `lvl`, a 0.15 s level, so the scan targets and the laser fan
  moved on every beat. They now follow `move`, smoothed over MOTION_SMOOTH = 1.5 s. Brightness still
  follows `lvl`.
- **Clock:** a local dt clock now drifts toward GetServerTimeNow over CLOCK_RESYNC = 10 s, so a
  clock re-sync no longer makes it jump.
- **Easing:** heads ease toward their target (HEAD_EASE = 0.25 s) under the speed cap.
- **Nadir flip:** when a target passed under a head, the pan whipped round. The head now takes the
  nearer of the two equivalent (pan, tilt) pairs.
- **Drop detector:** DROP_FAST went from 0.1 to 0.6 s and DROP_SLOW from 2 to 4 s; at 0.1 every
  loud beat counted as a drop. Both averages now start at the first level heard.
- **Please confirm in Play that drops still fire on the real track.** A jump straight from the set's
  mean to its peak (0.19 to 0.38, ×2) no longer fires: the fake run with that jump alone gave no
  snap. A quiet passage followed by the jump (the usual breakdown, then the drop) does fire. If the
  real track never fires, the strobes and the head flashes never happen. In that case lower
  DROP_RATIO (1.6) or DROP_FAST.
- **VIP sweep (generic):** a head joins it only if the VIP ledge's centre is within its light's
  Range from its actual position, and then every HEAD_VIP_EVERY-th such head. Today that gives
  south-row heads.
- **LED wall:** it sits at LED_BASE = 0.35 of full and rises to full only past LED_KNEE = 0.6 (a
  peak), smoothed over LED_SMOOTH = 0.4 s. In the fake run its panel transparency was 0.25–0.85 with
  a mean of 0.51.
- **Head brightness:** unchanged, as BA2 asked.

**Fake-rig test:** the real ClubRig source ran on the unparented rig with mocked services, at
60 Hz, with levels 0.07–0.38 (beats at 2 Hz plus noise) and a 0.05 s server-clock step every 5 s.
- **No drop (60 s):**
  - the heads' max change was 1.50–2.02°/frame, under the 120°/s pan and 90°/s tilt caps;
  - jerk was at most 1.9;
  - axis reversals: 0 for the pit heads, 7–9 for the two VIP heads (their 8 s pit and VIP target
    swaps), with no frame-to-frame shake;
  - the lasers' max change was 0.50°/frame, at pitch 2.60–6.00°.
- **Breakdown (×0.35 for 8 s), then a drop:**
  - detected 0.2 s in;
  - 6 flashes in DROP_TIME, with a minimum gap of 0.350 s (the cap is 0.333);
  - the snap ran at 10°/frame (600°/s);
  - the return was ≤ 1.62°/frame, with at most 1 reversal (snap, then back).

## Notes
- The VIP sweep's range test measures to the ledge's centre. At full spread, a south-row head can
  still aim at a ledge corner about 80 away, beyond Range 60. This was there before; I left it.
- `facingSide` now exists twice: Build.luau's local, which is strict on −90, and Fitout's export,
  which works mod 360. Build's could call Fitout's with identical output for UMBRA's 90 and 180. I
  left it, to keep Build's lines as they were.
- ServerStorage also holds `Building_Phase5b`, BA2's backup. I didn't touch it.

## Not done, or below target
- The banquettes' cocktail tables are about 20 parts each and the lit coffee tables 13, under the
  40–80 table target (they are small, low pieces). Say if you want more on them.
- `luau-analyze` reports Fitout as "too complex to typecheck" (a type-inference limit, not a syntax
  error). It builds and runs.
