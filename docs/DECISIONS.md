# Decision log

Every design decision made on 2026-10-27, in the order it was made. The
interview used `AskUserQuestion`; "(rec)" marks the option I recommended.
**Status** shows whether a later decision superseded it. The current,
consolidated result is `studio/Workspace.README.lua`.

## Interview rounds

### Round 1: root decisions
| # | Question | Options offered | Answer | Status |
|---|---|---|---|---|
| Q1 | Core experience | Hangout + light RP (rec) / Restaurant roleplay / Tycoon / Showcase | **"Hangout + light RP + functional k-bbq tables with ordering"** (user's own answer) | Current |
| Q2 | Target devices | PC-first, mobile OK (rec) / Mobile-first / PC-only fidelity | **"PC fidelity, no custom meshes"** (user's own answer) | Current |
| Q3 | Overall mood | Zoned bright→dark (rec) / Bright / Dark / Day–night shift | **Zoned bright → dark.** User: "There are sections in the restaurant which carry open modern concept with clear light, and there are more dimly lit sections in basement (accessed by modern staircase feature) for a more intimate feel" | Current (the "basement" became the lower floor of the junction) |
| Q4 | How Korean is the architecture | Subtle, abstracted (rec) / Hanok reinterpreted / Neutral | **Subtle, abstracted** | Current |

### Round 2: building, site, materials, scale
| # | Question | Answer | Status |
|---|---|---|---|
| Q5 | What is above ground besides the bright floor | User: "The place is in a section of a modern Seoul super tall highrise. The spawn area is in a elevator corridor. The entrance leads into a grand entrance hall that has direct view of the outside through the exterior facade wall. The restaurant is partitioned with an interior section, and an exterior section similar to this Singapore hotel (Pan Pacific Orchard)" + photo | Current |
| Q6 | Site / exterior | **Inside a larger tower** | Current |
| Q7 | Custom textures / MaterialVariants allowed? | **Built-in materials only** (rec was MaterialVariants allowed) | Current |
| Q8 | Scale convention | **Avatar-adjusted** (rec) | Current |

### Round 3
| # | Question | Answer | Status |
|---|---|---|---|
| Q9 | How the dim section relates to the bright floor | **Floor below, via feature stair** (rec) | Current |
| Q10 | What happens on the sky terrace | **Mixed**: grill tables near the interior, garden lounge further out | Current |
| Q11 | Time of day | **Fixed golden hour / dusk** (rec) | Current |
| Q12 | Skyline representation | **Modelled block towers** (rec) | Current |

### Round 4
| # | Question | Answer | Status |
|---|---|---|---|
| Q13 | Entrance hall centrepiece | **Water channel axis** (rec) | Current, modified: channels now split around the stair and end at its top edge |
| Q14 | Feature staircase form | **Monolithic concrete** (rec) | Current |
| Q15 | Main-floor material family | **Warm stone + oak** (rec) | Current |
| Q16 | Grill table design | **Stone top + black cylindrical hood**, hood doubles as pendant light (rec) | Current; main-floor tables later enlarged to seat 6 |

### Round 5
| # | Question | Answer | Status |
|---|---|---|---|
| Q17 | Lower floor character | **Dark stone + walnut** (rec) | Current |
| Q18 | Greenery | **Lush outside, sparse inside** (rec) | Current |
| Q19 | Terrace grill tables | User's own design: **"Freestanding horizontal vent along table axis. It animates to raise up by a tiny bit when someone sits at the table"** | Current |
| Q20 | Accent colour | **Brass / copper metal accent** (rec was "only fire, food and green") | Current: brass/copper accent; otherwise colour only from fire, food, plants |

### Round 6
| # | Question | Answer | Status |
|---|---|---|---|
| Q21 | Indoor hood vs terrace vent | **Two variants with shared details** (black finish, brass trim, both respond to seating: indoor hood lowers slightly and warms) (rec) | Current |
| Q22 | Terrace soffit (no real mirrors possible) | **Oak slats + linear lights** (rec) | Current |
| Q23 | Façade language | **Glass + vertical fins** (rec) | Current (fins became kinetic in Q43) |
| Q24 | UI style | **Minimal editorial** (rec) | Current |

### Round 7
| # | Question | Answer | Status |
|---|---|---|---|
| Q25 | Which spaces exist (multi-select) | **All four**: open kitchen + butcher counter, bar, private rooms (lower floor), lounge waiting area | Current |
| Q26 | Form language | **Orthogonal + rare curves** (rec) | Current |
| Q27 | Visible light sources | **Hidden + hood pendants**, one warm colour temperature (rec) | Current |
| Q28 | Elevator corridor (spawn) character | **Tower lobby, dark + brass** (rec) | Current |

### Round 8 (user interrupted to ask for plan options)
| # | Question | Answer | Status |
|---|---|---|---|
| Q29 | Main floor plan arrangement | Not answered; user asked for multiple floor plans rendered in chat (see PLAN-EVOLUTION.md) → chose option **C, ring around the core**, then reworked it | Superseded by C2 → C3 |
| Q30 | Where the bar lives | **Lower floor** (rec) | Current (glass-enclosed bar) |
| Q31 | Lower floor composition | **Open communal grill** + private rooms | Current |
| Q32 | Key heights | **Taller: hall 48 / main 24 / lower 16** | Modified by Q38: whole main floor is one 48 volume; lower floor 16 kept |

### Structural reframe (user, between rounds)
- "Expand on option C, but make the core smaller. … imagine that the tower was
  designed to have a vast BBQ section … Instead of many smaller columns,
  imagine that the restaurant base and ceiling are vast transfer slabs with
  the columns massively sized" + construction photo.
- "This is one of Seoul's largest towers. Place it more in future engineering
  assuming the year is 2100."

### Round 9
| # | Question | Answer | Status |
|---|---|---|---|
| Q33 | How 2100 shows | **Quiet future** (rec) | Current |
| Q34 | Altitude | **~600 m, peers at eye level** (rec) | Current |
| Q35 | Primary structure | **8 ring mega-columns** (rec was 4 corner super-columns) | Current, plus a cruciform centre column added later |
| Q36 | Terrace concept | **Wind portal** (rec) | Current |

### Round 10
| # | Question | Answer | Status |
|---|---|---|---|
| Q37 | East wing beyond the portal | **Glass dining pavilion** (rec) | Current |
| Q38 | Main floor ceiling | **Full 48 + floating oak rafts at 24 above the floor** (rec) | Current (rafts at +44 on the single datum) |
| Q39 | Mega-column finish | **Raw board-formed** (rec was seamless pale monolith) | Current |
| Q40 | Visible tuned mass damper | Answered "Yes, in the stair void", then user: **"No dampener"** | Removed |

### Round 11
| # | Question | Answer | Status |
|---|---|---|---|
| Q41 | Dimension standard | **Set B: 240 plate** (rec): core 48, columns Ø16 inset 20, portal 56, east wing 40, mega-decks 12, doors 10 × 6, 4-stud grid | Current (door widths later refined) |
| Q42 | Mega-deck edge | **Board-formed band** with recessed brass line (rec) | Current |
| Q43 | Kinetic fins | **Slow living motion** (rec) | Current |
| Q44 | Skyline life | **Sparse, slow air traffic** (rec) | Current |

### Round 12
| # | Question | Answer | Status |
|---|---|---|---|
| Q45 | What anchors the stair void (no damper) | **Light shaft** (rec was water cascade) | Current |
| Q46 | Lower floor footprint | **Under the interior only** (rec) | Superseded: the area under portal + wing became the night club + speakeasy |
| Q47 | Brand expression | **Discreet brass mark** (rec) | Current |
| Q48 | Sound | **Zoned soundscape** (rec) | Current, extended with the hall DJ and the club |

### Round 13 (final)
| # | Question | Answer | Status |
|---|---|---|---|
| Q49 | Furniture vocabulary per zone | **As proposed** (rec) | Current |
| Q50 | Portal cabanas | **Oak frame + fabric** that sways (rec) | Current |
| Q51 | First construction milestone | **Vertical slice** (rec) | Current: the next step |
| Q52 | Where the design language is recorded | **Workspace.README only** | Extended: on 2026-10-27 the user asked for everything to be documented in this git repo too |

## Corrections after the interview (in order)

1. **Staircase closer to the centre** ("it is a major piece"): stair moved onto
   the entry axis directly in front of the core door; water channel split
   around it.
2. Asked for a **high-fidelity structural plan image** → `plans/render_plan.py`
   + sheet. While drawing, I (Claude) made two geometry calls the user was
   told about: the entry axis sits between grid A and B rather than on the
   plate centre (so the grid-B column doesn't block the view), and the east
   ring columns fall inside the east wing.
3. **Cruciform centre column**, "+ shape, similarly thick" → arms 16 thick at
   grid B2. Span first 40, reduced to 32 in correction 10.
4. **DJ in the entrance hall**, between the water channels, back against the
   façade.
5. **Main-floor BBQ tables seat 6** (12 × 6 top, one grill + hood).
6. **Lower-floor bar lounge has seats on all sides** of each table.
7. **Fix collision** between the communal counter and a west private room.
8. **Replace the mechanical zone** (under portal + east wing) with a **dimly
   lit night club**; then "It is behind a wall".
9. **Glass-enclose the lower-floor bar.**
10. Lower private rooms **stay at 4 seats**; columns A3/B3 **stay as features
    inside rooms with sufficient margin**; **review the plan for
    margin/spacing issues** (the centre column was blocking the core-side
    walkway). Result: a clearance standard (12 / 6 / 6), cross span 40 → 32,
    core/stair/axis group shifted 4 studs west (axis x = 68), water channels
    moved out to give 12-wide lanes beside the stair, kitchen pulled clear of
    core and column A2, north private rooms re-divided around A3/B3.
11. **Club partition**: top ⅔ night club ("fill the space more"), bottom ⅓
    speakeasy.
12. **Water feature pulled back** to end at the stair's top edge.
    **Speakeasy only accessible from the club.** **Club behind a 2-stage
    door** (flush door, then inner door, like an entry zone). **Dance floor and
    DJ toward the façade wall.** Club organised like the concentric club
    reference but with square geometry.
13. **Dance floor steps down, not up.** "The club is not much of a club: focus
    more on the dance space. This is not a bar, it is a club." → a large
    sunken pit is the room; bar reduced to a small service bar.
14. **Glass bar had no space to walk** → bar glass pulled back to leave 12
    between the stair and the bar; 12.9 clear inside.
15. **Fable review** requested → verdict NOT READY; user: "Fix the issues" →
    all 12 findings fixed (see the review file), plus a walkability
    flood-fill check added to the script.
16. **Write the complete design language to the Roblox workspace** →
    `Workspace.README` created (disabled Script).
17. **Initialise git and document everything** → this repo's docs.

## Decisions made by Claude while drawing (shown to the user, not objected to)

- Entry axis on the core centreline at x = 68, between grid A and B.
- Core at x 44–92, y 116–164; stair void x 48–88, y 52–92; light shaft x 62–74.
- Wind portal x 144–200 through the east third; east wing x 200–240.
- Kitchen west of the core; service lift opens west (main) / north (lower).
- Host desk against the core, east of the lift-lobby door; wordmark west of it.
- Night club entry axis y = 170; vestibule with coat check + security;
  12-wide lane to the pit; DJ platform against the east façade wall.
- Sliding openings: 14 wide, interior → portal at y 90–104, portal → wing at
  y 104–118.
- Single height datum = lower finished floor ±0.

## Vertical slice (2026-10-27, building session)

Asked with `AskUserQuestion` before any geometry was placed; "(rec)" marks my
recommendation.

| # | Question | Options offered | Answer | Status |
|---|---|---|---|---|
| S1 | World placement (plan x → +X, plan y → −Z, z → +Y, plate SW corner at (0, Y0, 0)): which Y0? | **Y0 = 0 (rec)** / Y0 = 2000 (~600 m) / Y0 = 20 | **Y0 = 0**: world Y equals plan z | Current |
| S2 | Slice bay. The brief's y 0–80 left out the sliding opening (y 90–104) and cut the south raft (y 34–94) | **y 0–104, 2 tables (rec)** / y 0–104, all 6 tables / y 0–80 as written | **x 104–200 × y 0–104, portal strip to y 112**; tables at (118, 44) and (136, 44); terrace grill (162, 64); cabana (181, 66); x 200 glass. No planters, loungers or bench | Current (supersedes the brief's y 0–80) |
| S3 | Template Baseplate + SpawnLocation | Park in ServerStorage (rec) / hide / leave | User: **"Delete everything and start this game from scratch"** → follow-up S3b | Current |
| S3b | What "everything" covers | **Template + Lighting children (rec)** / Baseplate + SpawnLocation only / literally everything | **Deleted** Baseplate, SpawnLocation, Sky, SunRays, Atmosphere, Bloom, DepthOfField; recreated Sky, Atmosphere, Bloom, SunRays + new ColorCorrection. README kept. New invisible spawn at plan (124, 97) facing south | Current |
| S4 | Glow under "no neon look" | **Muted Neon, recessed (rec)** / lights only | **Muted recessed Neon**; illumination from SurfaceLight / SpotLight / PointLight | Current |
| S5 | Sun + palette | Lat 60 + palette (rec) / **Lat 37.5 (Seoul) + palette** | **GeographicLatitude 37.5**: dusk sun 14° south of west, grazing the south glass. Palette approved as proposed | Current; tuned (S7) |
| S6 | Lighting.Technology (not readable from scripts) | Future / ShadowMap / none | **Future** (read by the user in Properties) | Current |

### Made while building (reported to the user)
- **S7, tuning after the first captures.** (1) The approved Glow Neon
  205,175,140 rendered as bright neon stripes, so it is now **128,106,82**.
  The approved Ember 150,60,24 rendered saturated red, so it is now
  **110,52,28**. (2) ClockTime 17.5 still read as afternoon blue sky, so it is
  now **17.65** (sun ~5° up). Atmosphere is warmer: Color 226,180,136, Decay
  150,120,110, Haze 2.6, Glare 0.6. Sky StarCount 0. These replace the
  previewed values in S5.
- **Fins turned toward the sun.** The plan draws the fins 25° toward the east;
  in the slice they turn 25° toward the **west**, where the dusk sun is.
- **Column B1 brass rings** sit at the column's two ends, z 0 and z 68.
- **The portal glass lines run down to the plate edge** (y 0) at x 144 and
  x 200, closing the ledge outside the façade glass. **Temporary invisible
  bounds** close the slice's cut edges and the east-wing opening
  (`SliceBounds`).
- **Round grill** kept, as the plan draws it. **Terrace vent** stands on two
  posts on the table centreline.
- **Plan literals lifted to constants** in `render_plan.py` (no layout change;
  SVG byte-identical). Plan data reaches Studio through
  `plans/export_luau.py` → `ServerStorage.KBBQBuild.Plan`; the palette and
  slice-only details live in `ServerStorage.KBBQBuild.Kit`.
- **Optional seating response** built on `GrillTable_118_44`: while any seat
  is occupied the hood drops 0.8 and its light tweens to 255,176,112 over
  2.5 s; the rod keeps its top on the raft.

## Name

- The user renamed the project Dalbit (달빛, "moonlight") on 2026-10-27.
  The wordmark reads "달빛 · DALBIT" in brushed brass (README §15). The
  brand's venues and their effects are under "Brand" below.
- `Workspace.KBBQ` and `ServerStorage.KBBQBuild` were renamed `Workspace.Dalbit` and
  `ServerStorage.DalbitBuild` in kit lock (2026-10-27). The
  folder `k-bbq-roblox` and the placeId stay.
- The user renamed the Studio place: on 2026-10-27 the instance lists as
  "DALBIT (placeId: 104997607967276)".

## Brand

The user supplied the brand identity (`docs/BRAND.md`): DALBIT, a house of
three venues: HWA (fire, Korean BBQ), UMBRA (shadow, speakeasy) and ECLIPSE
(darkness, night club). Decided with the user on 2026-10-27 (all four were the
director's recommendation, except signage):

| # | Question | Decision |
|---|---|---|
| B1 | How guests reach UMBRA | **Own hidden entry**: a second hidden 6-wide door in the bar-lounge wall (x 144, y 27-33, `UMBRA_DOOR` in `render_plan.py`) so UMBRA can be visited alone and the walk can run HWA → UMBRA → ECLIPSE. The hidden door from ECLIPSE stays. Supersedes "speakeasy only via the club". Checks: 0/792 below 6; main 54/54, lower 33/33. |
| B2 | Venue of the rest of the lower floor | **HWA**: glass bar, communal grill, bar lounge and private rooms belong to HWA. |
| B3 | ECLIPSE lighting vs the one-warm-colour rule | **Club-only exception**: cool moonlight-white and controlled, music-driven light inside ECLIPSE only, invisible from HWA and UMBRA (README §9). |
| B4 | Signage | **DALBIT only** (the user's choice; the recommendation was DALBIT + HWA + ECLIPSE). Venue names appear only in the UI. |

## Kit lock (2026-10-27, phase 1 builder session)

Asked with `AskUserQuestion` after the reference snapshot was saved; the user
took every recommendation. Heights were measured on a seated R15 at table
118 in Play mode. Relative to the seat top: thighs and knees reach +0.75, the
UpperTorso spans +0.46 to +2.87, the chin is at +2.73 and the feet bottom at
−1.24, and the knees reach 0.45 under the table edge.

| # | Question | Decision |
|---|---|---|
| K1 | Table top and seat heights for a seated R15 | **Seat top +1.2, table top +2.6, 0.5 slab**: feet on the floor; top at seat +1.4 (lower chest); underside +2.1 clears the knees by 0.15. Chair backs stay level with the top. Hood lowered 0.8 to +8.2..+12.2 (same gap over the seated head as before); terrace vent underside to +4.3 (still 1.7 above the top). Shared by the 12 × 6 and 8 × 5 tables. Supersedes TABLE_TOP_Z 3 / TABLE_TOP_T 0.8 / seat +2.0. |
| K2 | Grill rim finish (was Stainless, reads cream) | **Brass** (Palette Brass): brass is the ring/trim accent (README §7) and the communal grill has brass rings (§6). |
| K3 | Oak colour (read orange, heavily grained) | **Wood 212,188,152**: less saturated (0.44 → 0.28) and a little lighter. |
| K4 | Hood size (Ø5.6 read large) | **Ø4.8**: HOOD_R 2.4, HOOD_R_SMALL 2.0; the grill follows through GRILL_R. Height unchanged. |
| K5 | Mullion depth 0.5 (façade) vs 0.6 (portal); carrier 0.05 (raft) vs 0.1 (soffit) | **Mullion depth 2 × GLASS_T (0.6); carrier 0.1** everywhere. |
| K6 | Portal north-end balustrade | **Constructor in the kit now** (used for the south end in Gate A); **placed in phase 2** with the full portal floor. |
| K7 | Planter with trees | **Deferred to phase 3** (portal fit-out), designed with a capture loop under the curves rule. |
| K8 | Kit layout | **Build split by system**: Build (entry, `Build.slice`) with Structure, Facade, Surfaces, Raft, Furniture submodules and a SeatResponse script template. Layout values in `render_plan.py` → Plan; finish values in Kit.Detail / Kit.Palette, one entry each. |

### Made while building (kit lock, reported to the user)
- **Snapshot fields** are a superset of the brief's: Shape (a cylinder must
  never match a block), Reflectance, CanTouch, CastShadow and UsePartColor
  were added. Names, hierarchy, union geometry and scripts are checked
  separately (TOOLING "Snapshot").
- **FIN_ANGLE is signed**: the plan yaw of every fin off its façade's outward
  normal, counter-clockwise positive. −25 leans the south fins west as
  built; fins on opposite façades stay parallel. The plan used to lean every
  fin east or north; only the fin strokes in the SVG changed.
- **New plan constants** promoted from the slice: `DOOR_H` 10, `SEAT_Z`,
  `SLICE_SPAWN` (124, 97) and `SLICE_SPAWN_YAW` 180. No layout change.
- **Gate A carried two values** where the slice used two (mullion depth 0.5 /
  0.6, carrier 0.05 / 0.1), so the rebuild was exact; Gate B merged each pair
  into the approved single value (`Kit.Detail.MULLION_D = 2 × GLASS_T`,
  `CARRIER_T` 0.1).
- **`Kit.Finish`** names which palette entry a piece uses where that is a
  finish decision (`GrillRim`), so K2 changed one entry, not the palette.
- **Fabric transparency** (0.15) moved into `Kit.Palette.Fabric`, like Glass.
- **The SeatResponse script** reads `HOOD_DROP` and `TWEEN_TIME` from
  `Kit.Detail`; it is a template (`Build.SeatResponse`) cloned onto the
  first south table, as before.
- **Ember, pan and grate hang from the table top** (ember surface
  `EMBER_PIT` below the top). With the 0.5 slab the grill pan now sits 0.3
  below the slab's underside, at the table centre, clear of the knees.
- **Tile tones** reproduce the slice's order exactly: one draw per grid cell,
  stone rows-first, paving columns-first including cells under the lawn
  (`Build.Surfaces.tileField` takes the order as a parameter).
- **Literals left in Build** (README §17 rule): right-angle yaws (90, −90,
  180: the plan's axis directions) and the seat counts 6 / 3 that pick the
  12 × 6 or 8 × 5 table, as `render_plan.py` does.
- **The Gate A reference** is kept as
  `studio/snapshots/vertical-slice-gate-a.txt`; `vertical-slice.txt` holds
  the current slice.

## Fit-out design (phases 3–4)

Interview by the director with the user on 2026-10-27, held while the full
shell was being built (phase 2). "(rec)" means the user took the director's
recommendation. Items marked **plan** change layout. The phase 3/4 builder
adds them to `render_plan.py` first and re-runs both checks.

### Main floor (phase 3)

| # | Topic | Decision |
|---|---|---|
| F1 | Terrace vent | **Low, below the chin** (rec): underside +3.0, 0.4 above the table top, its top below a seated chin (+3.9). Still rises slightly when someone sits. **plan** (`VENT_Z`). |
| F2 | Hall water channels | **Still black water** (rec): flush stone edges, surface 0.3 below the floor as a dark, highly reflective Glass part; black stone cubes every 8. |
| F3 | Hall DJ | **Stone monolith** (rec): dark stone console with a brass edge line on a 1-stud plinth, two tall slim dark speaker slabs. |
| F4 | Open kitchen | **Open, with a glass butcher case** (rec): pass fully open to north dining, a lit glass butcher display facing the hall, stainless counter wall 4 high elsewhere. |
| F5 | Host desk | **Stone block, brass top line** (rec): 6 × 2.5, 3.6 high, against the core east of the core door. |
| F6 | Lounge anchor | **One bare sculptural tree** (rec) on a raw stone plinth between the two sofa groups, built from angular parts. |
| F7 | North banquettes | **Built-in oak bench + cream cushion** (rec) along the north glass, low oak back rail; chairs only on the room side. |
| F8 | Portal planters | **Board-formed concrete troughs** (rec), 3 high with a brass top line, low grass, one multi-stem angular tree per trough. |
| F9 | East wing | **Tables along the axis under one long raft** (rec); the raft is continuous and **wraps columns C1–C3** with a square cut-out, a 2-stud reveal and a brass edge. **plan** (raft outline). |
| F10 | Portal-end loungers | **Oak loungers with cream cushions + long dark-stone benches** (rec), facing out to the open ends. |
| F11 | Prop detail level | **Rich props** (user's choice; rec was "architectural, few props"): detailed kitchen equipment, bottles, plates and utensils. Phase 3/4 must budget parts (phase 2 sets the budget method). |
| F12 | Hall floor between the channels | **A few standing tables** (user's choice; rec was open floor): three or four tall dark-stone standing tables. **plan**: register them and keep the 12-wide routes. |

### Lower floor (phase 4)

| # | Topic | Decision |
|---|---|---|
| F13 | Glass-bar back-bar | **Glowing walnut shelves with rich bottles** (rec): hidden warm light behind translucent panels. |
| F14 | ECLIPSE lighting | **Rave treatment** (user's own answer): parallel overhead LED strips running **north–south** across the room, **white only** with rave motion (strobes, chases, pulses), driven by the music. Supersedes B3's "corona" wording; the white-only, club-only, invisible-from-HWA/UMBRA limits stand. |
| F15 | ECLIPSE room | **All black, strips only** (rec): matte black walls, ceiling and floor; pit floor black polished stone reflecting the strips. |
| F16 | VIP ledge + service bar | **Black with white edge light** (rec): a thin cool-white strip along the VIP rail and the service-bar edge. |
| F17 | UMBRA hidden doors | **Bookcase / shelf** (user's choice; rec was a walnut panel) that swings open, at both doors (bar lounge and ECLIPSE). |
| F18 | UMBRA mood | **Dark walnut + oxblood leather** (rec): walnut panelled walls, oxblood Fabric booths and armchairs, dark stone bar with brass edge, dim backlit back-bar. |
| F19 | Communal grill | **One long trench grill** (user's choice; rec was a grill per pair): a continuous ember trench down the counter's centreline under a long brass-edged grate, with **downdraft extraction only** (user's choice; rec was a long hood beam): nothing overhead, so the low ceiling stays clear. **plan** (drawing). |
| F20 | Private-room screens | **Translucent cream fabric in thin walnut frames** (rec), lit from inside, glowing when occupied. |
| F21 | HWA lower-floor finishes | **Dark slate tile floor, board-formed concrete walls, dark sprayed-concrete ceiling** (rec), lit by hidden coves. |

## Full shell (2026-10-27, phase 2 builder session)

I (b1) proposed these. The director put them to the user with
`AskUserQuestion` and relayed the answers verbatim, because the user asked to
be questioned by the director directly. "(rec)" marks my recommendation.
Place changes were confirmed with the user in this session.

| # | Question | Decision |
|---|---|---|
| P1 | Part budget | **Mixed tiles (rec)**: 8 × 8 on the main floor, portal and east wing; 16 × 16 BlackStone on the lower HWA floor (`LOWER_TILE`); ECLIPSE one Black sheet; UMBRA Walnut boards 4 wide. Shell target ≤ 2,800 parts (built: 2,705 and 10 lights). |
| P2 | Values the plan lacked | **All accepted (rec)**: `Z_LANDING` 10, `STAIR_RISER` 1, `STAIR_TREAD` 3 (lowest tread flush with the landing); west flight on a sloped waist (`LANDING_SLAB`) so headroom is 9 at the landing and rises; east flight solid; glass guards outside the 12-wide flights; light shaft skin + core, no lights until phase 5; wall thicknesses lifted from the plan's literals (`CORE_WALL` 2, `LOWER_WALL` 3–5, `INT_WALL` 2, `PARTITION_T` 2, `VESTIBULE_WALL` 2, `ROOM_WALL` 0.8); lower walls floor to ceiling; doors `DOOR_H` with a head panel; `LOBBY_H` 14; core doors (core 12, lifts 5, service 8, fire 8 at `FIRE_DOOR_MAIN` x 67–75 / `FIRE_DOOR_LOWER` x 78–86); `LOBBY_SPAWN` (68, 138) facing south; pit risers at the rim and `DANCE_STEP` in, deck recessed; `ARRIVAL_MAIN/LOWER` and exported `TARGETS`; one corner mullion, both corner fins; deck top `FINISH_T` under the datum where tiles lie. |
| P3 | Door leaves vs the walk test | **Parked open (rec)**: core leaves slid into the wall, glass-bar leaves parked inside, swing leaves open (built flat against the wall, 180°, so they stay out of the routes); both UMBRA hidden doors are panels that read as wall with CanCollide off; lift and fire-stair leaves closed. |
| P4 | Lower-floor finishes | **Two new palette entries** (user; rec was one): **Charcoal** (Concrete 86,82,78) for the lower HWA walls and ceiling, **Black** (SmoothPlastic 18,18,18, matte) for ECLIPSE walls, ceiling and floor (F15). UMBRA walls Charcoal until its walnut fit-out (F18). |
| P5 | Lower-floor core | **Lower lift lobby** (user; rec was sealed): the lobby repeats below with its 12-wide door south onto the stair foot; target "lower lift lobby" added. |
| P6 | Kitchen walls | **East wall only (rec)**: `ROOM_WALL` thick, `KITCHEN_WALL_H` 12, with the 8-wide door; the rest is counters (phase 3). |
| P7 | VIP ledge | **Close the edges (rec)**: rails outside the north, west and east edges; the one opening is `VIP_GAP` x 186–192. |
| P8 | Lights | **Full soffit lines now** (user; rec was slice extent): the three portal soffit light lines run the full length. |
| P9 | Folders | **One `Workspace.Dalbit.Building` (rec)**, a folder per system; `VerticalSlice` deleted with the user's approval; `Build.slice` still regenerates it unparented. |
| P10 | Core finish | **Board-formed bands (rec)**. |
| P11 | Build order | **As proposed (rec)**: Structure → Core → Stair → Envelope → Main → Portal → EastWing → Lower → Lighting → Spawn, a snapshot per system. |
| P12 | Façade | **One continuous façade (rec)**: the lower plan now draws the façade at `GLASS_IN` with `FIN_STEP` (an intended SVG change). |
| S1 | Stair landing depth at the turn (10 between the flights) | **Landing runs to the shaft face (rec)**: `LANDING_N` = `SHAFT[1]` (64), 12 deep. |
| S2 | VIP booth 2 overhangs the ledge by 2 | Noted for phase 4 (no shell change). |
| G1 | Cross-floor pathfinding at radius 6 fails at the stair turn (built 12.00 wide / 12.00 deep; navmesh voxels are 4) | **Accepted as is (rec)**: no geometry change; NPCs that cross floors use radius ≤ 5, and gameplay (6b) handles staff routes. README §19. |
| R9 | README §9 ECLIPSE line still described a corona around the pit | **Updated to F14 (rec)**: white-only overhead LED strips running north–south with music-driven rave motion; club-only, invisible from HWA and UMBRA. Text only; no Lighting value changed. |
| L1 | Light shaft (a 12 × 26 × 68 Neon volume read as a flat orange slab) | **Cream lantern (rec)**: `Kit.Finish.ShaftCore` = the palette's cream Fabric inside the Glass skin; lights in phase 5. The approved exception to the frozen `Kit.Finish`; the palette is unchanged. |

### Fable plan re-review (applied in phase 2)

The director relayed the user's answers to the re-review findings
(`docs/reviews/2026-10-27-fable-plan-rereview.md`, resolution table filled in):
exact walkability check (yes); north private rooms 2 and 3 widened to 22
(yes); glass-bar door moved under the west flight, `BAR_DOOR` x 48–60 (yes);
garden-lounge benches shortened to `BENCH_X` x 156–184 (yes). The director
decided m2 (bar-lounge group to y 156), m3 (section draws the flights with
`LANDING_SLAB`), m5 (rails take `BALUSTRADE_H`), m6 (no invisible wall over
the void balustrade), m8 (UMBRA door targets at `CLEAR_PRIMARY`) and m12
(shaft label on the shaft); M1 (stair guards) is built as Q2c plus the slots
beside the shaft.

### Made while building (phase 2, reported to the user and the director)
- **Table targets per seated side.** The plan's table targets accepted either
  chair side; README §4 requires every seat reachable, so each side is now
  its own target (main 90, lower 42). With the old geometry the exact check
  then fails exactly where Fable said (both garden lounges, the far side of
  north rooms 2 and 3) and passes after the fixes.
- **m8 only in part:** the UMBRA door's *outside* target is at 12; the inside
  target stays at 6 because the door is 6 wide.
- **North room tables:** room 1's table moved x 40 → 39 (7.0 to A3, 6.2 to
  the new wall). Room 4's table stays at x 102 (6.0 to B3) with 3.2 to its
  new west wall; its north side is reached past the east end (6.0).
- **Service-bar target** moved to the stools' edge plus half an aisle; the
  exact check showed the old point 2.9 from the stools.
- **Lobby arrival:** the main walkability start is the lobby spawn; the core
  is registered as walls around a walkable lobby on both floors.
- **Pit rail:** the plan has no rail on the pit's east side (facing the DJ);
  built as planned.
- **Light shaft core opaque:** Roblox does not draw a transparent part behind
  Glass, so the cream core (Fabric T 0.15) vanished inside its glass skin;
  `ShaftCore` uses the Fabric colour and material without the transparency.
- **Swing leaves parked flat** against the wall beyond the hinge jamb (open
  180°): a leaf at 90° on the inner door lay in the 12-wide lane to the pit
  and narrowed it to 9.6.
- **Lower perimeter walls** stand behind the façade mullions (outer face
  `GLASS_IN` + `MULLION_D`/2); their inner face stays at 5.
- **Walls in halves** where two zones meet (bar-lounge wall, partition), so
  each face carries its zone's finish; ceiling skins per zone under the slab.
- **New `Kit.Detail`:** `LEAF_T` 0.4, `LOBBY_CEILING_T` 0.5, `SHAFT_INSET` 1,
  `PLANK` 4, seeds `INTERIOR_SEED`, `WING_SEED`, `PAVING_N_SEED`,
  `LOBBY_SEED`, `LOWER_LOBBY_SEED`, `HWA_SEED`.
- **Literals left in Build:** the right-angle yaws and seat counts kit lock
  allowed; the ±1 sides and outward signs of lines, doors and edges; the
  0/`PLATE` plate edges; and halving (`/ 2`) for centres.
- **Walls' float tolerance** is one named constant (`EPS` in `Walls.luau`,
  with its reason), after the director's review found it bare.
- **Gate scripts** are kept in `studio/gates/` (`pathfinding.luau`,
  `clearances.luau`), with probes derived from Plan.

## Director process (2026-10-28)

| # | Topic | Decision |
|---|---|---|
| D1 | Builder context | **Builders use subagents wherever possible** (user's instruction, 2026-10-28) to keep their own context lean: surveys, crop inspection, gate runs, measurements, walk tests and captures are delegated; the builder keeps decisions, questions, user confirmations and commits. One writer at a time to the place, `render_plan.py`, the README and the Build modules. Every brief repeats it (`docs/DIRECTOR.md`, binding rules). |
| D2 | Builder rotation | **Builders BA1 and BA2 alternate by phase** (user's instruction, 2026-10-28): BA1 phase 3, BA2 phase 4, then alternating. Phases run one after another, so one session owns `render_plan.py` at a time. |
| D3 | Subagent model | **Trivial mechanical tasks go to Sonnet subagents** (user's instruction, 2026-10-28): checksums, mirror comparisons, re-runs and `cmp`, snapshot diffs, mirror copies, literal greps, captures at given positions. Judgment work stays on the default model. Applies to builders and the director; every brief repeats it. |
