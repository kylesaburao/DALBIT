# 5c2 build design: HWA lower and UMBRA

The executable plan for phase 5c2, written by b1's design subagent for b1 (or a fresh builder session).
**This document is a plan.** It was authored as a planning-only deliverable: nothing here has been built,
and its existence authorizes nothing. Building needs the director's release, and the user's yes for each
place change (BUILDER.md, "Approval and saving").

Baseline when written (2026-10-29): `5c2-layout` at 7ff4506 (based on df8ef69), origin/main b338a28 (5c1's
record step not yet committed), branch `5s` at f3b7bf2 (not yet rebased or built). Re-check every
assumption marked **(reconfirm)** after the rebase.

## Read first

Repo root is the main checkout `/Users/kyle/Desktop/k-bbq-roblox` once this branch is merged (see §3).

| File | What it supplies |
|---|---|
| `docs/HANDOFF.md`, `docs/BUILDER.md` (all), `docs/PAUSE.md` | the role, "Using Roblox Studio", "Starting Rojo", commit rules, pause |
| `docs/prompts/08-detail-refinement.md` §0, §2 items 3–5, 7–10, 16, 18–20, §3, §5, §6 | the 5c2 scope, the user's answers, the binding code rules and gates |
| `docs/prompts/09-structural-lock.md` §2 A (item 1 answered) and B | the lock rule and the rows/diff gates |
| `docs/structural-lock-notes.md` (from 5s) | the lock classification as sent and answered |
| `docs/TOOLING.md`: "Build kit in the place", "Structural lock", "Snapshot: prove two builds are the same", "Tracing a snapshot diff to constants", "Built clearances", "Walkability gate in Play mode", "Seat-response test in Play mode", "Captures", "Plan generator" | every recipe this plan calls |
| `studio/Workspace.README.lua` §§6, 7, 8, 9, 10, 11, 12, 13, 17, 18, 19 | the place's rules this phase amends |
| `docs/detail-notes/5c2-layout/furniture-design.md` | each piece's construction, part estimates (§3, §4), reuse map (§2), finishes (§5), lights (§6) |
| `docs/detail-notes/5c2-layout/layout.md` | the answered layout, the downlights and their proposed Kit.Light values, the extras' positions and checks |
| `docs/detail-notes/5c1.md` (b2's final record) | the measured baseline: parts, lights, shadowed lights |
| `plans/render_plan.py` | every position named below |

## 1. Scope and non-goals

**5c2 builds**, in HWA lower: the private rooms (12 grill tables: north 5, west 7; and west room 2's
floor-seating platform with its soban and 4 cushions, A16), the two open-floor grill
tables (new zone `Lower/HwaOpen`), the communal grill (42 stools, trench detail, the E5 duct with the E7
louvres), the glass bar (C2–C5, C8 stools), the bar lounge (7 groups), the UMBRA-door nook (new `Lower/Nook`)
with the bookcase hint (item 9), the HWA extras (new `Lower/HwaExtras`), the all-zone I-items (new
`Lower/HwaDetail`), the hidden downlights and ceiling services (new `Lower/HwaCeiling`), the Korean modern
chair family and the charcoal upholstery; and all of UMBRA (`Lower/Umbra`): the sofa-cluster fix, A13 lounge
chairs, the card table, booths, banquettes, bar, fringe lamps, the piano foyer, the library wall with the
fireplace, the humidor, gramophone, salon art, fans, the ceiling finish, the mullion detail. Plus the one
shared client motion script (item 19.4).

**Not 5c2:** ECLIPSE (5c1, done; `Lower/Eclipse` and `Lower/Eclipse/Props` rows stay identical); the main
floor, terrace, east wing, kitchen, lobbies, restrooms, signage and K1 flicker of the main floor (5c3);
staff areas (phase 6); the F8 lever's click (phase 6); Lighting service values, sound assets, the context.

**Invariant:** every shared constructor gains kinds and opts only. With no new option given, its output is
byte-identical, so `vertical-slice.sums` and every main-floor, terrace, wing, ECLIPSE and context row stay
exact. 5c3 switches the options on for its zones.

## 2. Decisions in force

### 2.1 The user's answers that bind 5c2 (brief 08; rec / against rec)

From item 18 (layout, 2026-10-29), all in `render_plan.py` already:
1. Communal: stools at pitch 4, counter to x 128, 42 seats (rec). ECLIPSE's flush door unchanged.
2. Bar lounge: 7 compact groups, 28 seats, with the full nook (rec).
3. North room 4: a second 4-top east of B3 with its own screen gap (rec).
4. West rooms: two 4-tops each, turned along the room, 32 seats (rec).
5. Walkways: point targets only (**against rec**; no keep-clear lane check).
6. Open floor: two 4-tops with rod hoods at (102, 26) and (137, 150) (rec).
7. UMBRA sofa cluster: armchairs at the sofa's ends, 0.10 clear, seats unchanged (rec).

From item 19 (round 3, all rec):
1. UMBRA ceiling between the coffers: Lacquer with a Gold reveal line like the bulkhead's (a Kit.Finish change, approved).
2. Nook armchairs: a new warm cognac leather Palette entry (approved in principle; b1 picks the value).
3. Exit signs: a new small, dim `ExitGreen` Neon entry, the one exception to README §7 (approved).
4. Motion: 5c2 writes the one shared client motion script (fireplace flicker, fans, plant sway, stone-pot
   steam; values in Kit); 5c3 extends it. ClubRig stays separate.

From item 20 (round 4, all rec): UMBRA keeps 72 seats; the piano in the foyer inside the HWA bookcase door,
outside its swing; the library wall on the west wall from the parked leaf to the partition, 1.5 deep, spine
kept at 12; the fireplace set into the library's middle with a raised hearth; the humidor on the partition by
the back-bar, outside the speak door's swing. b1's own placements (card table on cluster 1, gramophone, 4
fans, salon art, all HWA extras) stand as in layout.md "Extras".

From item 21 (round 5, 2026-10-29; layout.md "Item 21"):
1. The shallow duct over the communal trench stays, with the E7 louvres and all 7 trench downlights in its
   underside, as prototyped, and as shallow as possible (**against rec**: b1 had recommended against it). F19
   ("nothing overhead") is amended: b1 files that in DECISIONS at the record step (§6.5).
2. Onggi glaze: Finish `Onggi` (new), a dark brown glaze composed of existing Palette colours (rec; step 9).
3. Floor seating (A16): one west room's second table becomes a raised platform (bangseok, ondol style) with a
   low soban and 4 floor cushions (**against rec**, which was to drop A16). b1's layout subagent chose west
   room 2 (`WEST_PLATFORM_ROOM` = 1, Luau room 2); its first table stays. HWA lower: 126 grill-table seats and
   4 floor seats, 130 in all, as before.
4. The soban gets a grill (rec; the user, 2026-10-29, item 21): a grill set into the soban, with a hood on a
   rod from the ceiling, its hood and ember lights and the seating response, like every other HWA table. About
   2 more lights. The platform needs no downlight.

Earlier 5c answers that bind here (item 7 unless noted):
- Korean modern chair (rec); very rich tier: chairs 30–50 parts, tables 40–80, booths 60+ (rec); cap
  80,000 total, nothing dropped for budget.
- HWA lower density: a busy restaurant (rec).
- Upholstery per zone, charcoal wool in HWA, UMBRA keeps its fabrics (**against rec**; b1 picks values).
- Hoods detailed, same size and lights (rec). Full banchan spread (rec).
- Coverage: everything, including UMBRA's overlap. Review: build it all, the user reviews at the end
  (**against rec**). No walk test, no frame budget (the user).
- Item 4: lights that move with tables follow them, with their Kit.Light values. Item 5: hidden HWA
  downlights, positions in render_plan, values in Kit.Light, measured against README §9.
- Item 8: HWA aging cabinet (rec), soju fridge, slatted screens and planters, wall shelving; UMBRA piano
  corner (rec), library wall with ladder, humidor and whisky display, bar detail.
- Item 9: the bookcase lamp hint (rec); the reading nook (rec), display with plants, waiting bench.
- Item 10, 5c2 list: A8 (rec), A9, A10, B5; A17 where it fits; C4/C5; E2/E7 (rec), E3, E4/E8, E5/E6; F3
  (rec), F2/F4, F5/F6, F7/F8. All-zones list for HWA lower and UMBRA: A2–A6, A13–A15, A11/A12 (rec), B4, B6–B9,
  C2/C3 (rec), I2, I3/I4 (rec), I5, I6, I7 (rec), I9, I10, K3–K5, L2, L4.
- Item 16: round forms are ECLIPSE's (and UMBRA's tables, U1) only: HWA lower stays square.
- Keep it fun: no anti-climb (README §17 item 6).
- 5s (brief 09): the lock classification (all rec) and rows option (a) (rec).

### 2.2 The director's answers (item 19)

Finish entries that only name existing Palette colours are reported, not asked. E7's louvres go in the duct
over the trench. `Club.beerTower` stays in Club and is called from there. The lock cases for 5c2's new pieces
are settled at the build under the 5s rule (§5.2: send them before step 2). Downlight Kit.Light values and
shadows are b1's, measured in Studio. F19 reading confirmed: the 7 trench downlights stay.

### 2.3 b1's own calls (both docs)

- The trench downlights sit in the duct's underside between the louvre panels (layout.md "Extras").
- Opt-in everywhere: Korean chair, detailed grill table and hood, full setting are on in HWA only.
- HWA stools square (`counter` kind); UMBRA's stools square, tables round.
- §8 "no thin spindly legs" is amended for the slim tapered legs (item 7): record in README §8 and DECISIONS.
- Seat heights: `SEAT_Z` for chairs, lounge chairs and communal stools; `BAR_SEAT_Z` for bar stools; chair
  backs stop at the table top (README §11).
- Card table: cluster 1's table becomes square, 4 seats kept, TealVelvet baize (no new colour).
- Glass drawing: opaque contents inside or behind any Glass (bottles BarSoju/BarBrown, decanters BarBrown,
  mirrors `HwaMirror`/`UmbraMirror` = Water).
- Trench ledge form, throw fabric (Upholstery), sit-zone tone (`Kit.tone` of the seat, or Hood if a toned
  fabric is judged a non-Palette colour) are b1's.
- The F8 lever: one book on the HWA bookcase door's outside shelf, named `Lever`, with an attribute.
- New Finish role names (report, don't ask): HwaSeat, HwaPiping, HwaTrim, HwaJoinery, HwaTop, HwaThrow,
  HwaMirror, SaltBrick, UmbraPiping, UmbraThrow, UmbraMirror, NookLeather, ExitSign (all new).
- `Fitout.screenFront` gets a gap list through a wrapper (§4 step 2). Hoods keep `Rod`, `Post_*` and
  `HoodAssembly` names.

### 2.4 Still open (ask through the director before the step named)

None. Q7 (onggi glaze) and Q8 (A16 floor seating) were answered in item 21 (§2.1): the onggi Finish is set at
step 2 and used at step 9; the platform is built at step 3.

### 2.5 Open values b1 sets in Studio (shown at the end review)

| Value | Starting proposal | Set by |
|---|---|---|
| `Kit.Palette.CharcoalWool` (new) | `{ Fabric, rgb(62, 60, 58) }` (furniture-design §5) | step 14 test under the downlights |
| `Kit.Palette.CognacLeather` (new) | `{ Leather, rgb(92, 58, 38) }` | step 14 test |
| `Kit.Palette.ExitGreen` (new) | `{ Neon, rgb(40, 160, 90) }`, small and dim | step 14 test |
| `Kit.Light.HwaDown` (new) | SurfaceLight Bottom, Brightness 1, Range 20, Angle 60, shadows on (layout.md) | step 14 test, then step 16 |
| `Kit.Light.HwaWalkDown` (new) | as HwaDown at Brightness 0.5, `Shadows = false` | same |
| `Kit.Light.PictureLight`, `Fireplace` (new) | SpotLight down Range ~4 Angle ~60, no shadows; PointLight Range ~10, shadows on | step 14 |

## 3. Preconditions

1. 5c1 committed and reviewed; 5p (preview publish) done; **5s committed on main** with
   `studio/snapshots/building.sums`, `context.sums`, `vertical-slice.sums`, `Snapshot.rows`/`diff`,
   `Kit.structural` and `studio/gates/locks.luau` (all on branch `5s` today; the `.sums` are new at the 5s
   commit). The director's release message names b1 the holder. `git status` is clean in the main checkout.
2. Rebase `5c2-layout` onto main's HEAD (in the worktree). Conflicts expected only in `plans/render_plan.py`
   (5c1 replaced the strip constants with `CLUB_RIG_GRID`, `CORONA`, `CORONA_LIGHTS`) and the sheet (§6 R1).
   Re-render the sheet, run the checks and save the output as `docs/detail-notes/5c2-layout/checks-rebased.txt`.
   Expected **(reconfirm)**: columns 2079/0, drink rings 320/0, UMBRA spine 12.05, walkability main 102/102,
   lower 174/174.
3. Re-export: `cd plans && python3 export_luau.py ../studio/build/Plan.luau`. Compared with main's Plan,
   exactly these existing constants change: `COMMUNAL`, `COMMUNAL_STOOLS`, `LOUNGE_GROUPS`, `LOUNGE_SEAT_OFF`,
   `UMBRA_CLUSTERS`; 70 are new; nothing else (measured against df8ef69's export, which equals main's apart
   from 5c1's ECLIPSE constants; **(reconfirm)** after the rebase, since 5c1's record commit may touch
   render_plan). Commit on the branch, push it, then fast-forward main to it and push (b1,
   after the release). From here on all work is in the main checkout, which Rojo serves; the worktree never
   runs Rojo.
4. Place checks (read-only): live `Snapshot.rows(workspace.Dalbit.Building, false)` equals `building.sums`;
   context rows equal `context.sums`; the slice rows equal `vertical-slice.sums`; locks gate PASS; record the
   BasePart count, light count and shadowed count (baseline; compare with 5c1.md). Every mapped script except
   `Plan` equals its mirror.
5. With the user's yes: clone `ServerStorage.DalbitBuild` to `ServerStorage.DalbitBuild_Pre5c2` (new; 5p removed
   the older backups; this one is the slice-diff reference and the step 1 reference).
6. Rojo per BUILDER "Starting Rojo". The one expected mismatch at its step 2 is `Plan` (the new export); connecting
   pushes it (the user's yes covers it). Verify, record "Rojo connected" in the phase notes
   `docs/detail-notes/5c2.md` (new).

## 4. Gates used at every step

Every step is proved **unparented** first: from a fresh `DalbitBuild:Clone()`, `Build.building(Instance.new("Folder"))`.
- **G-rows:** `Snapshot.rows(root, false)`. Rows not in the step's "may change" set equal the previous
  accepted rows byte for byte (step 0's reference is `building.sums`). Save each step's accepted rows in the
  phase notes. For each intended row, `Snapshot.diff(<live folder>, <new folder>, false)` against the live
  Building (the backup reference until the swap): its header's `removed` count covers only the pieces the
  step replaces. An unexpected row: the same diff on that folder, traced by TOOLING "Tracing a snapshot diff
  to constants".
- **G-slice:** `Snapshot.rows(<unparented Build.slice>, false)` equals `vertical-slice.sums`; on a mismatch
  `Snapshot.diff(<slice from DalbitBuild_Pre5c2's clone>, <slice from the current clone>, false)` (call
  `diff` from the current clone).
- **G-locks:** `_G.gateRoots = { root }`, then `locks.luau`: PASS (every structural part Locked and Anchored,
  0 non-structural Locked).
- **G-plan** (when render_plan changes): both checks, the UMBRA spine, re-render, re-export.
- **G-lit:** the literal grep of every module (Context included); only README §17's allowed kinds.
- **G-count:** BasePart, light and shadowed counts of `root` against the step's estimate (Snapshot `count` is
  lines, not parts).

Rows a step may change are listed per step. Never in the set: every `Main*`, `EastWing*`, `Portal*`,
`Structure`, `Core`, `Stair`, `Envelope`, `Lighting`, `Spawn`, `Lower/Eclipse*`, `Lower/HwaCoves` row. `Lower`
changes only at step 11 (the ceiling finish); `Sound` only at step 1 (+2 HWA emitters).

## 5. Steps (dependency order)

Each module change is pushed by Rojo with the user's yes (ask per push, or ask once for module pushes during
steps 1–13: they change only `ServerStorage.DalbitBuild`, not the Building). Builds stay unparented until step 15.
Part deltas are estimates (furniture-design §3, §4, §9, with the corrected counts); confirm per family.

### 5.1 The steps

**Step 1. Trace the Plan change.** No code. Build unparented with the old Build code and the new Plan.
- May change: `Lower/Communal`, `Lower/Communal/Props`, `Lower/BarLounge`, `Lower/BarLounge/Props`,
  `Lower/Umbra`, `Sound`. Everything else equals `building.sums`. `Lower/Umbra/Props` is expected not to change
  (the cluster centres are unchanged; only the sofa cluster's seats move): if it does, trace it.
- Delta: about +10 stools' and settings' parts at Communal, +2 lounge groups (+2 Lamp), +2 Sound emitters.
- Also add the plan constants still missing (new): `ROOM_COAT_RACKS` (floor, registered, clear of each screen
  gap's target), `HWA_EXIT_SIGNS` and `HWA_CEILING_SERVICES` (overhead, drawn, not registered; clear of the
  downlights, hood rods and the duct), and `HWA_PANEL_D` if I2 panelling stands proud of walls with registered
  pieces against them (§6 R9). G-plan, then re-export and re-run this step.
- Accept these rows as the reference R1.

**Step 2. Kit and the shared-constructor options, with no call-site change.**
- Files: `studio/build/Kit.luau`, `Build/Furniture.luau`, `Build/Fitout.luau`, `Build/Props.luau`.
- Kit: Palette `CharcoalWool`, `CognacLeather`, `ExitGreen`; the Finish roles in §2.3; Finish `Onggi` =
  `{ Kit.Palette.Ceramic[1], Kit.Palette.Walnut[2] }` (Walnut's colour in the glazed tableware's SmoothPlastic,
  as `ShaftCore` composes; item 21); `Finish.UmbraCeiling`
  stays Charcoal until step 11; Kit.Detail entries for every new dimension with its reason (chair, lounge
  chair, A8 grill, hood, setting, vitrine, piano, fireplace, fan, duct, louvre, downlight trim, sideboard,
  shelves, slat screen, planter, byeongpung, platform nosing and boards, soban, inlay, panelling, mouldings,
  cladding, services, signs); Kit.Light
  `HwaDown`, `HwaWalkDown`, `PictureLight`, `Fireplace`; `Kit.Motion` (new, step 12's values).
- New options, each off by default: `Furniture.chair(…, finish, kind, f)` kinds `"korean"`, `"korean_arm"`;
  `Furniture.stool` opts `stretchers`, `wear`; `Furniture.grillTable` opts `detail`, `chairKind`,
  `hood = "detailed"` (the local `hood()`; duct sections inside `HoodAssembly`); `Props.tableSetting(m, g, opts)`
  `spread`; `Fitout.loungeTable` `legs`; `Fitout.loungeBanquette` `spans`, `liftSeat`; `Fitout.counterTable`
  `low`; `Fitout.backBar` `mirrors`; `Fitout.barCounter` `edge = "brass"` (no `f.led` needed);
  `Fitout.lamp(m, cx, cy, z, finish, opts)` `kind = "brass" | "fringe"`; `Fitout.screen` `kumiko`;
  `Fitout.emberTrench(…, opts)` `liner`, `hooks`, `ledge`. `Fitout.screenFrontGaps(m, axis, o0, o1, gaps, c,
  side, i0, i1, z0, z1)` (new) with `Fitout.screenFront` as a wrapper passing `{ { g0, g1 } }`.
- New constructors (all new): `Fitout.loungeChair`, `sideboard`, `vitrine`, `wallShelves`, `slatScreen`,
  `planter`, `floorLamp`, `pictureLight`, `fireplace`, `piano`, `ceilingFan`, `duct`, `louvre`, `downlight`,
  `byeongpung`, `coatRack`, `platform`, `soban`, `floorCushion`; Props `spoon`, `chopstickRest`, `riceBowl`, `waterCup`, `ssam`, `sauceTrio`,
  `meatPlatter`, `scissors`, `callButton`, `napkinBox`, `utensilBox`, `menuCard`, `tableNumber`, `onggi`,
  `decanter`, `cigarBox`, `cards`, `chips`, `gramophone`, `frame`, `dolsot`. `Fitout.loungeChair` requires
  Furniture lazily inside the function, as Fitout already does, to reuse `Furniture.cushion`, `footring`,
  `turnedPost`, `discBase`.
- Gate: G-rows equal R1 exactly (no row may change); G-slice; G-locks; G-lit. Then one unparented build of each
  new family (one piece each) with its part count against furniture-design §3–4 (chair about 46, grill table
  about 54, hood about 19, setting about 85, lounge chair about 40–45).

**Step 3. `Lower/Rooms` + Props.** `Tables.westRooms` reads `WEST_ROOM_TABLES` (each room's list: two tables,
one in room `WEST_PLATFORM_ROOM + 1`; `rot` true);
`Tables.northRooms` appends `NORTH_ROOM_EXTRA_TABLES` (its first field is a 0-based room index: Luau room
`i + 1`); screens via `screenFrontGaps` with the N4 gap from `NORTH_EXTRA_SCREEN_DOORS` (its leaf parked clear
of both gaps); grill tables `detail`, `chairKind = "korean"`, `hood = "detailed"`, chair f HWA_CHAIR; kumiko;
sideboards (`ROOM_SIDEBOARDS`), the 8 byeongpung (`BYEONGPUNG`, in the rooms they stand in; furniture-design
§8 had them in HwaExtras; the one behind the soban stands on the platform, `WEST_PLATFORM_RISE` up), coat racks
(`ROOM_COAT_RACKS`), wall art; full settings with a dolsot.
- The floor seating (A16, item 21) in west room 2:
  - `Fitout.platform(m, WEST_PLATFORM, z, WEST_PLATFORM_RISE, f)` (new): a deck of boards flush on the back and
    far walls, riser faces with a nosing on its two open edges (the step edge facing the first table, and the
    edge facing the floor strip inside the screen), a kick shadow line. About 15 parts.
  - `Fitout.soban` (new) at `WEST_SOBAN`, top underside `SOBAN_Z` above the platform: top, apron, 4 short
    carved legs, stretchers; about 15. Its setting as a table's (`Props.tableSetting`).
  - `Fitout.floorCushion` (new; requires Furniture lazily, as `loungeChair`) at each of `WEST_PLATFORM_CUSHIONS`, `FLOOR_CUSHION` square and
    `FLOOR_CUSHION_H` high, facing the soban: `Furniture.cushion` (A5: body, top panel as the Seat, 2 welts)
    plus 4 corner tassels; about 8 each, 32 for the 4.
  - Open for b1: whether the soban carries a grill (and so a hood on a rod and its lights). Drawn without; no
    downlight covers the platform today.
- May change: `Lower/Rooms`, `Lower/Rooms/Props`. Delta about +4,300 parts (12 tables, 48 chairs, the platform,
  soban and 4 cushions about 62, E3, settings, less 473 replaced); lights +4 HoodLight, +4 EmberLight (all
  shadowed).
- Lock: the platform (deck, risers, nosings) structural: it is raised floor, like the VIP ledge. Call
  `Kit.structural` on its parts in their own chunk, before the unlocked pieces. The soban, the cushions and the
  byeongpung on it stay unlocked (§5.2).

**Step 4. `Lower/HwaOpen` + Props (new zone and Build.PROPS entry).** `HWA_OPEN_TABLES`, long axis x, rod hoods
(`zRaft = Plan.Z_LOWER_CEIL`), `seatResponse`, same options as step 3.
- May change: new rows `Lower/HwaOpen`, `Lower/HwaOpen/Props`. Delta about +690; lights +2 HoodLight, +2 EmberLight.

**Step 5. `Lower/Communal` + Props.** Stools `counter`, `SEAT_Z`, `{ back, stretchers = false, joinery }`,
f HwaSeat; counter edge band and brass line; trench `{ liner, hooks, ledge }`; the duct over `HWA_DUCT` with
`HWA_LOUVRES` in its underside, as shallow as possible (item 21: the user kept it, against b1's rec; the least
Kit.Detail depth that houses the louvres and the downlights' trim; it is what step 13's trench downlights read);
per-stool settings and the shared spread.
- May change: `Lower/Communal`, `Lower/Communal/Props`. Delta about +1,950 against R1. Lights: TrenchEmber
  kept, none added.
- Lock: the duct body, hangers and louvres structural (§5.2); call `Kit.structural` on the duct's parts only.

**Step 6. `Lower/Bar` + Props.** `lowerBars().Bar.detail` (C2/C3, body Walnut, top BlackStone, bumper HwaSeat,
kick Brass, `edge = "brass"`); `Club.beerTower` called from Club; `backBar { mirrors }` (HwaMirror); 7 stools
`counter` at `BAR_SEAT_Z` `{ back, joinery, swivel }`; tasting boards; bar props.
- May change: `Lower/Bar`, `Lower/Bar/Props`. Delta about +520. Lights none.

**Step 7. `Lower/BarLounge` + Props.** Per `LOUNGE_GROUPS` group: 4 `Fitout.loungeChair` shape `club`
(f HwaSeat), `loungeTable { top, trim, legs }`, `lamp { kind = "brass" }`, drinks, candles, menus.
- May change: `Lower/BarLounge`, `Lower/BarLounge/Props`. Delta about +1,450 against R1. Lights: Lamp count as R1 (7).

**Step 8. `Lower/Nook` + Props (new zone).** Two `loungeChair` shape `wing` in NookLeather at `NOOK_READING`,
side table, `floorLamp`, rug (`NOOK_RUG`, walkable), `vitrine` at `NOOK_DISPLAYS[1]`, plant group at
`NOOK_DISPLAYS[2]`, the bench at `NOOK_BENCH` (`loungeBanquette { backH, lo, hi, liftSeat }`), the picture
light over the UMBRA door's HWA face, the fixed jamb leak line (warm Glow, low value, no light).
- May change: new rows `Lower/Nook`, `Lower/Nook/Props`. Delta about +340. Lights +1 Lamp (shadowed),
  +1 PictureLight, +1 CaseGlow (both unshadowed).

**Step 9. `Lower/HwaExtras` + Props (new zone).** `AGING_CABINET` (vitrine with rails, salt bricks, cuts),
`SOJU_FRIDGE`, `KIMCHI_FRIDGE`, `HWA_SCREENS` (4 `slatScreen`), `HWA_PLANTERS` (5), `HWA_SHELVES` (3, with
onggi in Finish `Onggi`, ceramics, books), `HWA_INLAY` (E6, flush, brass "화 HWA" SurfaceGui plate).
- May change: new rows `Lower/HwaExtras`, `Lower/HwaExtras/Props`. Delta about +690. Lights +3 CaseGlow.
- Lock: the inlay structural.

**Step 10. `Lower/HwaDetail` (new zone).** I2 panelling (the private rooms' back walls; the bar-lounge wall
only if the bookcase door still reads flush and §6 R9 is settled), I3 skirting and crown, I5 column cladding
(A1, A2, A3, B1, B3 bands and bases; B2 bases only) inside `COL_R` (§6 R8), I9 thresholds, I4 door hardware
on the parked glass-bar leaves, I7 exit signs (`HWA_EXIT_SIGNS`, ExitSign), L4 staff-only signs. A separate
zone keeps the `Lower` and `Structure` system rows identical.
- May change: new row `Lower/HwaDetail`. Delta about +750. Lights none.
- Lock: panelling, mouldings, cladding, thresholds structural; signs and hardware not.

**Step 11. `Lower/Umbra` + Props.** The sofa cluster reads the fixed `UMBRA_CLUSTERS` (Python index 5 =
Luau 6); `clubSeat` builds `Fitout.loungeChair` (club, UMBRA finishes `F.UmbraSeat`/`UmbraFrame`/`UmbraGold`,
arms 0.8 as `SOFA_ARM_W`, seatD `CLUB_SEAT_D`, the sofa `n = 2`) inside `2 * CLUB_CHAIR_HALF`; round tables
A7; the card table at `UMBRA_CARD_TABLE`; booths with `UMBRA_BOOTH` options; banquettes `{ spans, shelf,
tuft, throws }`; `lowerBars().Umbra.detail`, `backBar { mirrors }`, beerTower, 7 stools; fringe lamps (replace
the 18 lamps); candles, drinks, menus; the piano, rug and lamp at `UMBRA_PIANO`; `wallShelves` with books and
a parked ladder along `UMBRA_LIBRARY`, the fireplace in `UMBRA_FIREPLACE` (hearth `UMBRA_HEARTH_D`); the
humidor at `UMBRA_HUMIDOR`; the gramophone at `UMBRA_GRAMOPHONE`; art along `UMBRA_ART`; fans at `UMBRA_FANS`;
the Gold reveal lines round the coffer bays (`UMBRA_COFFER_FIELD`); I10 mullion detail on the tinted runs;
the shelf glow on the `Bookcase_Hwa` leaf (built in the leaf's chunk or under its `Carry` value) and the
`Lever` book. Then set `Finish.UmbraCeiling = Kit.Palette.Lacquer`.
- May change: `Lower/Umbra`, `Lower/Umbra/Props`, and `Lower` (only the `CeilingUmbra` skin's lines: material
  and colour, same count). Delta about +4,300 against R1. Lights: +1 CaseGlow, +2 Lamp (piano, card table),
  +1 Fireplace, +1 BackBar shelf glow; the fringe lamps keep the 18 Lamp lights.
- Lock: the Gold reveals, mullion sill and shade pocket, fireplace surround, hearth and mantel structural.
- Extra checks: sofa-to-armchair gap ≥ 0.10 measured on the built boxes; the leaf with its glow and lever
  parks and swings (DoorSwing, Play, with the user's yes at step 16).

**Step 12. The shared client motion script.** `studio/build/Build/Ambient.client.luau` (new; name is b1's)
and its `default.project.json` entry (new: RunContext Client, Disabled true). `Build.motion(root)` (new),
called last by `Build.building` and by the sibling-build recipe in TOOLING, clones it once into the root, sets
`Kit.Motion` values as attributes and enables it, as the ClubRig install does. Constructors tag their moving pieces with CollectionService tags (fire light and embers, fan
`Blades` models with their Pivot attribute, tree canopies, dolsot steam ParticleEmitters); the script
handles pieces streaming in and out (`GetInstanceAddedSignal`/`RemovedSignal`), never assumes a parent model,
and moves only on the client. Steam emitters use the default texture.
- May change: no row (scripts, tags and ParticleEmitters are not Snapshot lines; lights stay at rest values).
  Gate: G-rows identical to step 11; a short Play check (user's yes) that fans turn, fire flickers, plants
  sway, steam rises, nothing replicates and the console is clean.

**Step 13. `Lower/HwaCeiling` (new zone): the lights.** 26 `Fitout.downlight`: 16 `HwaDown` at
`HWA_DOWN_SEATING` (the 7 over the trench at the duct's underside, between the louvres), 10 `HwaWalkDown` at
`HWA_DOWN_WALK`; I6 services at `HWA_CEILING_SERVICES`.
- May change: new row `Lower/HwaCeiling`. Delta about +290 parts; +26 lights (16 shadowed at the proposal).
- Lock: the services structural; the downlight ring and diffuser not (§5.2).

**Step 14. Values test in the place (temporary, with the user's yes; 5c1's test-model precedent).** On the
empty nook floor and over one lounge group, a test model outside the Building: one Korean chair, one HWA
lounge chair, one cognac armchair, one exit sign, two downlights. Captures at fixed cameras; set CharcoalWool,
CognacLeather, ExitGreen, HwaDown, HwaWalkDown in Kit; delete the test model. Re-run step 13's gate.

**Step 15. The sibling build and swap (the user's yes).** Build `Workspace.Dalbit.Building_Kit` per TOOLING
(systems, `Build.ZONES`, `Build.PROPS`), rows after each step against the unparented build; G-locks on it;
then move `Building` to `ServerStorage.Building_Pre5c2` (new), rename, tell the user to save.
New `Build.ZONES`: `…, { "Lower", "Bar" }, { "Lower", "Communal" }, { "Lower", "BarLounge" }, { "Lower", "Rooms" },
{ "Lower", "HwaOpen" }, { "Lower", "Nook" }, { "Lower", "HwaExtras" }, { "Lower", "HwaDetail" },
{ "Lower", "HwaCoves" }, { "Lower", "HwaCeiling" }, { "Lower", "Eclipse" }, { "Lower", "Umbra" }`. `Build.PROPS`
adds HwaOpen, Nook and HwaExtras.

### 5.2 New pieces under the 5s lock rule (send to the director before step 2)

The rule: structural is fixed architecture people walk on, lean on or look through, or that is fixed to a
floor, wall or ceiling face (precedents: coves and their hidden CoveGlow, pilasters, bulkhead and coffers,
fixed lift doors). Not structural: anything that stands on the floor as furniture or fittings, opens, moves,
or gives light or sound (precedents: back-bars, bookcase leaves, planters, screens, sconces).

| Piece | Proposal | Reason |
|---|---|---|
| E6 floor inlay | lock | it is the floor |
| I5 column cladding | lock | part of the column |
| I2 panelling, I3 skirting and crown | lock | wall cladding, like pilasters |
| I9 threshold strips | lock | floor |
| UMBRA Gold ceiling reveals | lock | ceiling, like the coffers |
| I10 mullion sill and shade pocket | lock | glazing frame (parked panels precedent) |
| **E5 duct body, hangers, E7 louvres** | lock (borderline) | ceiling services fixed overhead, like the coves |
| **Fireplace surround, raised hearth, mantel** | lock (borderline) | built into the library wall; the hearth is floor |
| **Floor-seating platform** (A16: deck, risers, nosings) | lock | raised floor people walk on, like the VIP ledge |
| Soban, floor cushions | unlock | furniture standing on the platform |
| Fireplace embers, logs, fire light | unlock | gives light, flickers |
| **I6 ceiling services** (sprinklers, detectors, speaker grilles, diffusers) | lock (borderline) | fixed to the ceiling face; no real sound |
| **Downlight ring and diffuser** | unlock (borderline) | a light fixture; the CoveGlow precedent argues lock, but these are visible fittings, not hidden in a locked ledge |
| **Library shelving and ladder** | unlock (borderline) | built-in joinery, like back-bars and the bookcases; the ladder moves |
| **Rolled blinds (I10)** | unlock (borderline) | soft furnishing |
| **Jamb leak line (item 9)** | unlock (borderline) | a light effect on the door's jamb |
| Vitrines, salt-brick back, humidor, sideboards, wall shelves, slat screens, byeongpung, planters, rugs, piano, gramophone, fans, lamps, picture light, exit and staff signs, door hardware, chairs, tables, props | unlock | furniture, fittings, lights, signs, moving pieces |

`Locked` and the attribute are not Snapshot lines, so these choices move no row. In a mixed chunk call
`Kit.structural` on the structural parts before the unlocked ones are added (5s notes, "Order matters").

## 6. Verification and the end review

1. After the swap, on the live Building: G-rows against step 13's accepted rows; G-slice; context rows equal
   `context.sums`; G-locks on both roots; `studio/gates/clearances.luau` (it reads `COMMUNAL`,
   `LOUNGE_GROUPS`, `UMBRA_CLUSTERS`: extend its probes to the new tables, nook and extras where it measures
   seat clearances); the walkability gate in Play (lower targets, now 174); the seat-response test on one room
   table and one open-floor table (the detailed hood and its duct sections move with `HoodAssembly`); DoorSwing
   on `Bookcase_Hwa` with its glow and lever. Each Play run with the user's yes.
2. Light tuning in place if step 14 left doubt: transient edits on the live lights, then Kit and a rebuild of
   `Lower/HwaCeiling` only (destroy the folder, `Build.zone`).
3. Captures, one at a time, at the same cameras as `docs/fitout-lower-captures/` (phase 4) and
   `docs/lighting-captures/build/final/lower-01–05` (5b), into `docs/detail-captures/5c2-*`, each sent to the
   director with its path and camera. Through the glass bar and each vitrine: opaque contents show.
4. Totals for the director: lights and shadowed lights (baseline from precondition 4; the design adds about
   +53 lights, +36 shadowed); the F9 check on the published client is the user's. Parts: Dalbit plus context
   against 80,000 (estimate about +15,500: Dalbit about 28,500 if 5c1 ends near 13,040; take 5c1's final count).
5. Record (b1's paths): README §6 (lower floor), §7 (Palette entries, ExitGreen exception, the Finish roles,
   UmbraCeiling Lacquer), §8 (slim tapered legs), §9 (downlights, fringe and floor lamps, picture light,
   fireplace, fans as visible fixtures; light totals), the §6 communal line and DECISIONS F19 amended for the
   duct, louvres and trench downlights over the trench (F19 said "nothing overhead"; item 21 keeps the duct,
   against b1's rec), §6 and §11 the floor-seating platform in west room 2 (A16, item 21, against rec), §10 (planters and the nook group), §13 (the motion
   script), §17 item 4 (zones, constructors, Ambient), §18 counts, §19 open items; the mirror with its
   checksum; DECISIONS (5c2 section, every answer in §2 with rec and against-rec marks); SESSION-LOG; TOOLING
   (Ambient, new constructors in the module list); HANDOFF; the `.sums` files rewritten from the live rows;
   the phase notes.
6. The user saves; commit own paths to main, push; report to the director: outcome, gate numbers, the new
   `.sums` totals, counts, captures, deviations, the backups kept (`Building_Pre5c2`, `DalbitBuild_Pre5c2`;
   deleted only after review and the user's yes), and the hash. The published place gets this as an update
   when the director and user say so.

## 7. Risks and unknowns

- **R1. Rebase conflicts.** `render_plan.py`: keep main's ECLIPSE block (corona constants) and 5c2's HWA and
  UMBRA blocks; take neither sheet file, regenerate both. Prove it by the export comparison in precondition 3
  and the check numbers. If 5c1's Kit changes collide later, they are on main before step 2; add 5c2's entries
  after them.
- **R2. `screenFront` takes one gap.** The wrapper keeps the old signature and output; step 2's identical
  `Lower/Rooms` row proves it before step 3 uses the list.
- **R3. UMBRA's sofa fix.** The plan checks don't see seat-on-seat overlap. The new lounge chair must keep the
  `2 * CLUB_CHAIR_HALF` box (arms included) or the 0.10 gaps close; measure in the unparented build at step 11.
- **R4. Transparent behind Glass is not drawn.** The glass bar (three Glass sides), every vitrine, the humidor:
  opaque contents only (§2.3); the captures in §6.3 confirm.
- **R5. Row granularity.** Each zone and its Props folder are separate rows, so every zone rebuild shows as its
  own rows, new zones add rows, and a piece moved between zones shows as `-` in one row and `+` in another.
  `Sound` (step 1) and `Lower` (step 11) are the only system rows that change; anything else is a finding.
- **R6. Rojo serves the main checkout.** Editing in the worktree after the merge syncs nothing; the worktree
  must never run Rojo.
- **R7. Duct and trench downlights share one Kit.Detail depth** (steps 5 and 13); a change to one moves both.
  Keep it the least that houses the louvres and the downlight trim (item 21: as shallow as possible).
- **R8. Column cladding and clearances.** The tightest pairs are 6.0 (N4 table and open table 1 to B1/B3, the
  nook screen to B1), measured to `COL_R`. Precedent: `Structure.megaColumn` already builds its base and capital
  `BrassRing_*` proud by `D.RECESS`, as decor (no collision), and the plan check ignores them. Build the I5
  bands and stone bases the same way: decor, no further out than `COL_R + D.RECESS`. Anything larger must be
  registered in render_plan, where it fails the 6.0 pairs: for B1 and B3 skip it, or send that intrusion to the
  director as a judgment item (column clearance is a hard check, unlike the point-target lanes).
- **R9. Panelling depth.** Sideboards, byeongpung and the nook pieces stand against panelled walls; panelling
  proud of the wall must be registered (`HWA_PANEL_D`, new) with G-plan, or stop where the pieces stand.
- **R10. Seat response.** The detailed hood's duct sections must sit inside `HoodAssembly`, with only `Rod`
  stretching; the Play test in §6.1 proves it.
- **R11. Light load.** About +36 shadowed lights. If the user's F9 check finds it heavy, `HwaDown` shadows off
  (the walkway class already has none).
- **R12. Index bases.** Python tuples are 0-based in values: `NORTH_ROOM_EXTRA_TABLES` holds room index 3 for
  room 4, and `WEST_PLATFORM_ROOM` 1 is west room 2; `UMBRA_CLUSTERS[5]` in layout.md is Luau `[6]`.
- **R14. Sitting on the floor.** A Seat at `FLOOR_CUSHION_H` puts the R15 sit pose's legs forward into the
  platform and under the soban. Check the pose on one cushion in the unparented build (and in the §6.1
  seat-response test): the soban's `SOBAN_Z` clears the knees as a table does a chair's; if the shins sink through the deck,
  that is a visual clip, not a collision (the Seat welds the avatar).
- **R13. Baseline drift.** The part and light numbers in furniture-design §1 are W3 estimates. Use 5c1.md's
  final record and precondition 4's counts.

## 8. Plan record

Handoff workflow: not offered; assessed unnecessary (one phase run by one builder; pausing and resuming follow docs/PAUSE.md and the phase notes).
