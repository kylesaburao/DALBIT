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
| S6 | Lighting.Technology (not readable from scripts) | Future / ShadowMap / none | **Future** (read by the user in Properties) | Corrected by S6c |
| S6c | Correction (phase 5b, BA1): what the place actually rendered | — | The place loaded as **ShadowMap** (place attribute `RBX_OriginalTechnologyOnFileLoad` 3; Technology Voxel 1, ShadowMap 3, Future 4) with `LightingStyle` Soft: only the sun cast shadows and local lights were voxel-lit, so no hood pool or local shadow ever rendered. Phase 5b (LS1) moved it to `LightingStyle` Realistic, today's Future | Current |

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

## Main-floor fit-out (2026-10-28, phase 3 builder session BA1)

I (BA1) proposed these as one numbered list (§4 of `docs/prompts/04-main-fit-out.md`).
The director put them to the user with `AskUserQuestion` and relayed the
answers verbatim. "(rec)" marks my recommendation. Where the user went
**against** it, the row says so. Place changes were confirmed with the user in
this session.

| # | Question | Decision |
|---|---|---|
| 1 | Terrace vent rise (F1): SeatResponse only dropped the hood, and only on `GrillTable_118_44` | **Build the rise now (rec)**: `Kit.Detail.VENT_RISE` 0.3; `VENT_T` 0.8 → 0.5 (plan) so the risen top (+3.8) stays below the seated chin (+3.9); every grill table gets SeatResponse; the gate stays as written. |
| 2 | `grillTable` and `raftLights` always created lights | **`lights` flag, default on (rec)**: the slice's tables, the terrace grill's ember and the south raft keep their lights; new tables and rafts are built as fixtures and invisible carriers without lights (phase 5); SeatResponse finds `HoodLight` with `FindFirstChild`. |
| 3 | Palette / Finish additions | **All 11 approved (rec)**, as starting values; a change after the capture loop goes back to the user with captures. `Kit.Finish.Upholstery` (Fabric 232,224,208, opaque); `Kit.Palette` Water, Bark, Foliage, Ceramic, Beef, Pork, Greens, Kimchi, SojuGlass, BrownGlass (values in README §7). |
| 4 | Part budget (F11) | **Full prop tier (rec)**, about 775 prop parts: kitchen equipment and tools, butcher-case meat, DJ gear, a setting on every table. Phase 3 target ≤ 2,800 parts, raised to ≤ 2,900 by the budget question below. Props are plain blocks and cylinders, decor, no shadows, no CSG. |
| 5 | Standing tables (F12) | **Four in a 2 × 2 (rec)** about the axis, centres x 52 / 84, y 24 / 36 (moved from my first 26 / 40, which left 8 to the void and lost the DJ front at 12); 4 × 4 dark-stone tops, registered with 2 of standing reach; width-12 lane targets on both sides and on the axis. |
| 6 | Host desk (F5) and wordmark | **Desk** 6 × 2.5 dark-stone block flush on the core at x 76–82 (the plan drew a 10 × 3 oak bar 1 off the core); target at (79, 107.5). **Wordmark (rec)**: a plate with a SurfaceGui TextLabel "달빛 · DALBIT" in brass. The plate's finish was asked again (below). |
| 7 | Raft cut-outs (F9 and the north rafts, which contained A3 / B3) | **General cut-outs (rec)**: `raft_cutouts()` cuts any raft round every ring column inside it, `RAFT_REVEAL` 2 clear of the face, exported as `RAFT_CUTOUTS`; one wing raft (204, 4, 236, 236) round C1–C3; the north-west raft's x0 8 → 4. |
| 8 | North banquette (F7), drawn 6.5 off the glass | **Against the glass (rec)**: `BANQUETTE` y 233–237, its four tables at cy 229. |
| 9 | m9: cabana east face 4.0 to the planters | **Accepted (rec).** |
| 10 | m10: butcher case reached through exactly 6.0 by A2 | **Keep the 6.0 (rec)** and add a width-6 target at the case's open east end (31, 131). |
| 11 | m11 + F2: are the water channels barriers? | **Walkable**, the user's choice and **against my recommendation** (barriers with invisible walls). The channels are unregistered; the water is a collidable surface 0.3 below the floor; the stone cubes are registered solid, and the 12-wide lanes are measured to the cube rows (12.6). |
| 12 | Kitchen (F4); portal planters (F8) | **Kitchen as drafted (rec)**, each counter its own item (aisles 6.0 / 7.2 / 7.0 / 7.0), four staff targets reached only through the kitchen door, plus an oak raft and a black trough hood over the cooking line. **Planters in bays (rec)** of ≤ `PLANTER_BAY` 16 with `PLANTER_GAP` 2 paved gaps and a tree each: **11 bays** from the 5 runs. |
| 13 | Values the plan and Kit lacked | **All accepted as listed (rec)** (`COUNTER_Z` 3.6, `KITCHEN_COUNTER_H` 4, `DJ_PLINTH` 1, `SPEAKER_H` 12, `STAND_TOP` 4, `STAND_REACH` 2, `CHANNEL_DROP` 0.3, `CHANNEL_CUBE_STEP` 8, `RAFT_REVEAL` 2, `VENT_Z` 3.0, `VENT_T` 0.5, and the `Kit.Detail` sizes). |
| 14 | Folders, build order, snapshots | **As described (rec)**: fit-out inside the system folders in zone folders (Main/Hall, Lounge, Dining, Kitchen; Portal/Terrace, Lawn, Garden; EastWing/Dining), props in a Props folder in each zone; `Build.zone` builds one zone; a snapshot per zone. |
| 15 | 3D issues found (dark new tables, no vent rise, Fabric transparency, columns in the north rafts, tiles over the channels, headroom, chairs by the channels, props on routes, bottles behind glass, seats on the walk route) | Information; each was handled by the items above. |
| 16 | TOOLING's expected check output | Information: updated at record time. |

Later questions, in order:

| Topic | Question | Decision |
|---|---|---|
| Channel cubes (after 11) | Cube spacing once the water is walkable | **A cube every 8 (rec)**, F2's spacing, gaps 4.8, cubes solid. |
| VENT_BRASS | The vent body is `VENT_T` minus the shared 0.3 `BRASS_LINE`, so at 0.5 it read mostly brass | **(a) (rec)**: `Kit.Detail.VENT_BRASS` = `BRASS_LINE_D` (0.1), derived, not copied: 0.4 of matte black over a 0.1 brass line; underside still +3.0. |
| Wordmark contrast | Brass text on a brass plate has almost no contrast | **Dark BlackStone plate with brass text**, on the desk and the core: the user's choice (b), **against my recommendation** (a), which was no plate, the text straight on the stone. |
| North rafts (Q1) | The plan's north rafts left a 4-wide gap at x 74–78 with the x 76 table column under it, so two hood rods ended in mid-air | **Keep two rafts, joint moved to x 84–88** (`NORTH_RAFTS` (4, 172, 84, 236), (88, 172, 141, 236)): the user's choice (b), **against my recommendation** (a), one continuous north raft. Every rod lands on raft. |
| Part budget (Q2) | The wing raft's cut-outs split its slats, diffuser and carriers; projection about 2,845 | **Target raised to ≤ 2,900 (rec)**, full prop tier kept. Built (expected after the final update): 2,826 parts over the shell. |
| Pathfinding (after the gates) | 6 of 144 targets NoPath (README §19) | **Accepted as G1-class navmesh limits (rec)**, with avatar walk tests as proof: the four hall width-12 targets (DJ front and the three standing-table lanes) fail only at radius 6, because the lanes beside the void are 12.00 built; the north-dining dead-end aisle at x 136 fails at radius ≥ 3 (passes 2.5). The avatar walks both. |
| Gate Q1 | The channel cubes can be stepped on (an R15 steps up 2.8) | **Stepping stones (rec)**, as built. |
| Gate Q2 | The wordmarks render black at `LightInfluence` 1 in the unlit hall (captures 04, 05) | **Keep `LightInfluence` 1; phase 5 lights both wordmarks**: the user's choice (b), **against my recommendation** (a), `LightInfluence` 0 now. Illegible until phase 5 (README §19). Evidence that the text renders: `docs/fitout-main-captures/05b-wordmark-core-lightinfluence0-diagnostic.jpg`, the core wordmark with `LightInfluence` 0 set on the client in Play only, shows "달빛 · DALBIT" crisp, Hangul included. |
| Gate Q3 | A 2.85-wide strip between the west glass (x 3) and the kitchen counters (x 6) let an avatar walk behind the west counter into the kitchen | **Close it (rec)**: `KITCHEN_BACK` (`GLASS_IN`, 134, 6, 168), a stainless upstand `KITCHEN_COUNTER_H` high between the west glass and the counters. The strip behind the lounge sofas dead-ends at it (avatar stopped at y 133.37). Checks 873 / 0, 102 / 102, 42 / 42. |
| Climbing | Avatars climbed the counters, the island, the butcher case, the standing tables and the DJ console; I proposed invisible collidable fillers to make each face flush | **No anti-climb measures**: the user's override of my proposal (below). |

### Players may climb (binding for all later phases)

The user, through the director, overriding the invisible anti-climb colliders I
proposed: **"Please don't over engineer anti jump. Let players stand on
tables."** and then **"This is a game, keep it fun. Preventing standing on
tables is restrictive."**

- Players may climb and stand on furniture, counters and tables. Build no
  anti-climb or anti-jump measures.
- Barriers go only where the plan needs them: the envelope, the edges, and
  access to rooms and back-of-house (such as the kitchen's west strip,
  `KITCHEN_BACK`).
- Any other restriction is asked of the director first.
- The fillers were removed before anything reached the place, the climb pushes
  were dropped from the gates, and the door-panel decor change was reverted
  (counter code as before). README §17 carries this as a binding note.

### Regression

- **VENT trace and slice re-baseline**, reviewed and passed by the director,
  who diffed the candidate against the repo's file. Net against the old
  `vertical-slice.txt`, only the four vent lines of the slice terrace grill
  change: VentBrass 23.0–23.1, Vent 23.1–23.5, both posts 22.6–23.0. Posts and
  the brass's position depend on `VENT_Z`; the vent body on `VENT_Z`, `VENT_T`
  and `VENT_BRASS`; the brass's height on `VENT_BRASS`. New slice 489 /
  546628619.

### Made while building (phase 3, reported to the user and the director)
- **Lounger form** (within F10, accepted by the director). The first build
  had a 2.4-high oak back rail over a low cushion, which read as a bare
  L-bracket in capture 12. Each lounger is now an oak base set back on every
  side, an oak frame with its top at `LOUNGER_Z`, a full-length cream cushion
  that is the Seat (top +1.5, facing away from the back), and an upholstered
  back block `LOUNGER_BACK_D` 2 long up to `LOUNGER_BACK_H` 2.4. My first
  report said the cushion ran along x; it ran along y, and the fix is a change
  of form, not a restored cushion.
- **`LOUNGER_Z` is the oak frame's top** (1.0), with the 0.5 cushion and its
  Seat on it. A subagent read 1.0 as the cushion top, which left the base 0.1
  high (accepted by the director).
- **`LawnBed`**: the shell's lawn chunk in the Portal system was named "Lawn",
  like the new Portal/Lawn zone folder, and the zone build nested the cabanas
  inside it. The shell chunk is renamed `LawnBed` (names are not in the
  snapshot), and **`Kit.folder` asserts** that an existing child of that name
  is a Folder.
- **`KITCHEN_RAFT` x0 8 → 4** (my call, accepted by the director): the trough
  hood centred at x 8 over the west counter sat on the raft's west edge. It
  mirrors the north-west raft's approved 8 → 4. Drawing only.
- **`KITCHEN_BACK` starts at x 3.3**, not 3: the shell's west glass is centred
  on `GLASS_IN` and its sill and mullions reach 3.3, so the upstand stands
  inside them (`GLASS_IN` + `MULLION_D` / 2), like the banquette, whose glass
  side is at 236.7.
- **Planter bays rounded to whole studs** (my call, accepted by the director):
  each run splits into n near-equal bays `PLANTER_GAP` apart, n the fewest
  bays of ≤ `PLANTER_BAY`; 11 bays, each registered solid.
- **`Build.zone(root, system, name)`**: two zones are named Dining (Main and
  EastWing), so a zone is addressed by its system too.
- **Banquette Seats inside the table models**: the banquette's three bench
  Seats per table are built into that table's model, so its seating response
  sees them; `Furniture.grillTable`'s `sides` takes a seat-builder function
  for this. The cushion runs between them.
- **`raftLights` leaves the cut-outs out** of its carriers, so no carrier
  passes through a column; with no cut-outs its output is unchanged.
- **The shell's kitchen door leaf** (parked open flat at x 34.8–35.2, y
  160–168) runs into the pass's footprint, so the pass stops at x 34.8, and
  north of the island the east aisle is 6.8 to the leaf (accepted by the
  director; built 6.80).
- **Slab recess, not a through-cut** (the director's condition on the walkable
  channels). The water at +19.7 lies inside the main slab (16.2–19.8), so the
  three `MainSlab` pieces the channels cross became eight full-depth pieces
  plus two `Slab_ChannelRecess` bodies under the channels (16.2–18.7): 2.5 of
  slab stays under the water, and nothing below the slab changed (the lower
  ceiling under the west channel is intact at 16.00, capture 15). The 24
  `StoneFloorInterior` tiles the channels cross became 28 trimmed pieces, with
  their tones unchanged (one draw per cell).
- **SeatResponse on all three slice tables** in `Build.building` (a script,
  outside the snapshot); `Build.slice` is untouched.
- **Hall choices**: `KICK_H` 0.4 set back `KICK_D` 0.3; wordmark plate 4.4 ×
  0.8 × 0.1, text 0.44 high at 50 pixels per stud (TextSize 22, a whole
  number), centred 2.2 above the floor on the desk front and 6.5 on the core;
  `BASIN_D` 1 and `WATER_T` 0.2 (water 19.5–19.7); cubes alternate low first;
  standing-table base 2.4 × 0.3; sofa cushion 0.5, back 0.8, arms 0.8 × 1.8,
  four Seats per sofa; lamp a brass base and an opaque Upholstery shade, no
  light (Neon stays recessed); lounge tree seed 1366, 15 segments, plinth
  1.2, segments starting below head height collide and the rest are decor.
- **Kitchen choices**: the cooking line griddle–range–griddle (`LINE_UNIT` 4)
  at y 145–157 on Grate plates; `FRONT_SET` = `DOOR_T` + `HANDLE_D`; panel
  seams and cut-outs by `Kit.subtract` (5 CSG); the sink basin a darker
  stainless (`Kit.tone`, `SINK_TONE`); the trough hood's underside
  `TROUGH_CLEAR` 10 above the work top (z 33.6) on hangers to the raft; two
  wall shelves on the east wall south of its door, undersides 6.5 and 8.5
  above the floor.
- **Props choices**: a 15-part setting on each of the 40 grill tables (6
  plates, 6 chopstick pairs, 3 banchan), each ≥ 0.20 from the table edge and
  the grill rim and under the terrace vent; bottles only on the kitchen wall
  shelves, never in or behind a Glass case; the butcher case holds trays of
  beef and pork; 778 prop parts.
- **Portal**: `PLANTER_H` 3 lifted from the section literal; planter trees 15
  parts each, seed `PLANTER_TREE_SEED` + bay index. Built: terrace chairs ↔
  portal glass 11.9 (plan 11.7), grills ↔ lawn 6.2, cabana ↔ planters 4.0
  (3.9 counting decor), loungers 3.8 apart, loungers ↔ benches 8.0, benches ↔
  planters 6.9.
- **Pathfinding NoPath cases accepted as G1-class navmesh limits** (the user's
  answer above), with the evidence: the hall lanes beside the void measure
  12.00 built (cube face 35.40 ↔ balustrade shoe 47.40, both sides; the plan's
  12.6 runs to the void edge and the phase 2 shoe stands 0.6 outside it), and
  all four hall targets pass at radius 5 down to 1; the x 136 aisle is a 6.4
  pocket between chair backs (187.8 / 194.2), closed at x 144 by the portal
  glass, passing at radius 2.5, while the same aisle at x 116, open at both
  ends, passes at 3. The avatar reached the DJ front, all three lanes and the
  pocket (135.19, 191.00). A cube-gap control (west lane → lounge lane at
  radius 3) did not fail: the path crossed a 4.8 gap at y 62 that the navmesh
  rounds open. No route depends on it; recorded, not changed.
- **Capture 05b** is the evidence that the wordmark text renders (see Gate Q2).
- **Capture 09**: the "doubled" plate stacks are two 5-plate stacks at y 135
  and 137 on the lower wall shelf, seen one behind the other from the camera;
  0 duplicate or overlapping parts. No change.
- **Capture 02**: the dark base strip that stops partway is the north void
  balustrade's Metal shoe (x 60–88.6), which stops at x 60 by design, at the
  open top of the west flight (README §5); the lighter edge beyond is the
  stair's concrete top. Phase 2 shell, no change.
- **In-place build into a sibling folder** (the director's sequence): the
  modules pushed, the fit-out built into `Workspace.Dalbit.Building_Kit` with
  a snapshot per step, the old Building moved to
  `ServerStorage.Building_PreFitout` before any gate, then renamed. The
  backup is deleted only after the director's review and the user's yes.
- **Literals left in Build** (README §17 rule): the kinds kit lock and phase 2
  allowed (right-angle yaws, the seat counts 6 / 3, ±1 sides and signs, the
  0 / `PLATE` edges, halving), plus `TURN = 2 * math.pi` (a full turn, which
  spreads a tree's stems) and `UDim2.fromScale(1, 1)` (the wordmark label
  filling its SurfaceGui), both accepted by the director as definitional.

## Lower-floor fit-out (2026-10-28, phase 4 builder session BA2)

I (BA2) proposed these as one numbered list (§4 of `docs/prompts/05-lower-fit-out.md`;
the text is kept in `docs/fitout-lower-captures/plan/s4-proposals.md`, with
plan crops 00–04 beside it). The director put them to the user and relayed
the answers verbatim. "(rec)" marks my recommendation; the one answer
**against** it is flagged. Place changes are confirmed with the user in this
session.

| # | Question | Decision |
|---|---|---|
| 1 | Part budget | **Full prop tier (rec)**, about 1,325 parts (851 fit-out, 473 props), target ≤ 1,450. |
| 2a | F19 communal grill drawing | **One trench (rec)**: `TRENCH_W` 2 on the counter's centreline, `TRENCH_INSET` 2 from each end, brass-edged grate, downdraft only; 16 stools a side at `STOOL_PITCH` 5. |
| 2b | m4: VIP booth 2 overhangs the ledge by 2 | **Booths side by side at x 174 and 190 (rec)**; widening the ledge east to 208 passed the checks but stood the east rail 2.8 from C2. |
| 2c | North room 4's table, 3.2 to its west wall | **Keep (rec)**: the gap is at the unseated end; both seated sides are reached at 6.0 past the east end. |
| 2d | Bar depths and staff access | **Accepted (rec)**: `BAR_DEPTH` 3 and `BACK_BAR_D` 3 on all three bars, `BAR_END` 8 (glass-bar counter ends 7.2 clear of the side glass, 7 stools), width-6 targets behind each counter. |
| 2e | Round tables and stools against the form rule (README §8) | **Squares in the drawing and the build (rec)**; the grill stays round. |
| 2f | UMBRA booths 1 off the wall with 2-wide gaps | **Flush to the south wall, side by side at x 152 / 168 / 184 (rec).** |
| 2g | Private-room screens | **`SCREEN_DOOR` 8 walk-in gap centred on each table (rec)**, the rest screen. |
| 2h | ECLIPSE drawing | **Accepted (rec)**: the pit's "lit floor" checker removed (F15), the strips drawn, a width-6 "club DJ (front)" target. |
| 3 | ECLIPSE strips (F14) | **Strips plus a white-only motion script now (rec)**: chase, strobe and pulse on a loop; hooked to the music in phase 5b/6. |
| 4 | UMBRA bookcase doors (F17) | **A working swing now (rec)**: a ProximityPrompt swings the bookcase open and it closes behind you; the pathfinding gates run with both doors open, and the walk test goes through the prompts. |
| 5 | Values the plan and Kit lacked | **All accepted as listed (rec)**: `BAR_SEAT_Z` 2.2 (derived from `COUNTER_Z` and the seated table-to-seat offset), `FOOTREST_Z` 1.0, the communal counter at table height (top 2.6, walnut block stools at `SEAT_Z`), the trench and back-bar sections from existing details, `BOOTH_BACK_H` 4.5, `ARMCHAIR_ARM` 0.4, `COVE_DROP` 1, `COVE_D` 1.5, `SWING_TIME` 1, `AUTO_CLOSE` 4, the strip motion timings. |
| 6 | Palette / Finish | **All approved (rec)**, as starting values (a change after the capture loop goes back to the user with captures): `Kit.Palette` Oxblood (Fabric 92,32,34), LedWhite (Neon 222,228,236), PolishedBlack (Marble 24,24,26, Reflectance 0.25: 6c (a)); `Kit.Finish` UmbraWall → Walnut, PitFloor, BarSoju / BarBrown (opaque), Screen (the cabana Fabric); lower-floor chairs and seats Walnut. |
| 7a | Transparent bottles and panels vanish behind the glass bar's Glass | **Opaque bottles and recessed opaque Glow strips (rec).** |
| 7b | Private-room hoods (no raft, 16 ceiling) | **Hood on a rod from the ceiling (rec)**, with the seating response. |
| 7c | ECLIPSE strips visible from HWA down the open door axis | **The flush door gets the bookcases' prompt swing and closes behind you (rec)**; the gates run with it open. |
| 7d–7h | Screens as fixtures; swing sweeps; pit; ceiling; Seats on the walk route | Noted as proposed (rec). |
| 8a | Which face shows the bookcase | **The outside faces, HWA and ECLIPSE (rec)**; a walnut panel on the UMBRA side. |
| 8b | The ECLIPSE-side bookcase in the black club | **Walnut, like the HWA one**: the user's choice, **against my recommendation** (black shelving). |
| 8c | Mechanism | **As proposed (rec)**: a prompt on each face, the leaf tweens to 180° open flat against UMBRA's face (`UMBRA_DOOR_LEAF`, `SPEAK_DOOR_LEAF`, registered in the plan), auto-closes after `AUTO_CLOSE` with nobody in the doorway. |
| 9 | Zones, folders, order, traced shell changes | **As proposed (rec)**: Lower zones Bar, Communal, BarLounge, Rooms, HwaCoves, Eclipse, Umbra, props per zone; the shell lines that change (pit floor finish, UmbraWall finish, the two hidden-door panels) are traced. |
| 10 | Private-room tables | **As proposed (rec)**: SeatResponse on all eight, `lights` false. |
| 7c-2 | The flush door's 180° swing inside the vestibule passed through the coat check (4.5 from the hinge) | **Hinge on the HWA face and swing out into the bar lounge (rec)**, parked flat on the HWA wall (x 143.6–144, y 174–182): a club door opens in the direction of exit travel, the vestibule and coat check stay clear, the leaf takes 0.4 of a 19.2 lane and keeps 6.9 to the outside target. One shell line (the parked leaf), traced. Options were (a) 90° into the vestibule, (b) a shorter coat check, (d) accept the clip. |

| G4-1 | Pathfinding after the build: "north private rooms (front)" (74, 198), width 12, NoPath at radius 6 and 5.5 (passes at 5 down to 1, the avatar walks it); the built stools made that lane 12.4 | **Communal counter 6 deep (rec)**: `COMMUNAL` (44, 181, 124, 181 + `TABLE_DEPTH`), as deep as a grill table, so both stool lanes are 13.4 (the south lane at 13.4 passed at radius 6). The option was to accept it as a G1-class navmesh limit. |
| G4-2 | After the 6-deep counter, "north private rooms (front)" (74, 198) still NoPath at radius 6 and 5.5 (passes at 5; the north lane is 13.40 built, stool seat 190.60 to the room front 204.00; the avatar walks it) | **Accepted as a G1-class navmesh limit (rec)**, NPCs at radius ≤ 5. The option was to shorten the counter at its west end. README §19. |
| G4-3 | Seated R15's hands and forearms sink into the 0.8 lounge-chair arms (hands at ±1.42 against inner faces at ±1.20) | **Keep the fat 0.8 arms**: the user's choice, **against my recommendation** (0.4 arms, clear of the hands). Phase 6 seat animations could rest the hands on the arm tops (README §19). |
| G4-4 | Pale joints: every 0.1 joint of UMBRA's boards and the lower HWA tiles showed the pale deck (a crack of light in capture 21) | **Dark underlays (my fix, approved)**: one sheet under each field, its top `UNDERLAY_T` 0.05 above the deck, Lacquer under UMBRA, Charcoal under HWA (`Kit.Finish` UmbraUnderlay, HwaUnderlay). The main floor keeps its pale grout joints (the approved look). |



UMBRA redesign, after the first gates. The user, through the director: "Umbra interior
is way too sparse. Follow actual dense speakeasy design." The reference is
`reference-images/umbra-dense-speakeasy.jpg`. The user answered these directly, ahead of my
proposals; "(rec)" marks the director's recommendation.

| # | Topic | Decision |
|---|---|---|
| U1 | Tables | **Round tables in UMBRA (rec)**: an exception to README §8 (curves only for columns and hoods), for the speakeasy only; the rest of the building stays square. |
| U2 | Ceiling | **A lowered coffered ceiling with chandeliers (rec)**, the chandeliers built from parts (drops in a brass frame) over the seating clusters: an exception to README §9's visible-fixture rule, UMBRA only. No Light instances (phase 5). |
| U3 | Floor | **Patterned rugs (rec)**: a large inlaid geometric rug under each seating cluster, a few dozen parts each, walnut boards between. |
| U4 | Colour | **Teal + gold, the full reference palette**: the user's choice, **against the recommendation** (keep walnut + oxblood), and on scope again **against it** (teal seating with walnut walls). Teal velvet seating (armchairs, banquettes, booths), dark lacquered walls, gold detailing throughout. **Supersedes F18**; oxblood leaves UMBRA. The palette values go to the user for approval. |
| U5 | Density | **As dense as the reference (rec)**, to the clearance standard: aisles ≥ 6, every seat reachable, furniture ≥ 6 to columns, both bookcase swings and the staff aisle clear. |
| U6 | UMBRA palette | **TealVelvet** (Fabric 24,78,82), **Lacquer** (SmoothPlastic 22,24,30, Reflectance 0.12), **Crystal** (Glass 240,232,214, Transparency 0.35) approved (rec), plus an UMBRA-only **Gold** (Foil 205,168,92): the user's choice, **against my recommendation** to reuse Brass. Gold for all of UMBRA's gold detailing, its bar edge and foot rail included (my call, so UMBRA reads as one gold set); the house Brass everywhere else. Starting values; changes after the capture loop go back to the user with captures. Oxblood stays in the palette, unused (README §7). |
| U7 | Part budget | **Phase 4 target ≤ 2,150 (rec)**, the full dense design (UMBRA about 990 parts with props, up from 370). |
| U8 | Bookcase inside faces | **Lacquer (rec)**, matching UMBRA's new walls so the doors stay hidden from inside; the outside bookcase faces stay walnut (8b). |
| U10 | Density, again (v3; its grid superseded by U16) ("The layout is still too sparse") | **UMBRA aisles 3**: the user's choice, **against the director's recommendation** of 4; an UMBRA-only exception to README §4's ≥ 6 between seat groups (`UMBRA_AISLE` 3). The 12-wide spine between the bookcase doors, both swing sweeps and the bar's 10-wide staff aisle stay; every seat is reached at width 3; NPCs do not fit between groups (Play pathfinding for UMBRA's seats at radius ≤ 1.5), accepted. Columns keep ≥ 6. |
| U11 | Fill | **Two-tops mixed in, continuous banquettes on every free wall, the band in front of the bar stools filled (rec)**; back-to-back booths not picked. |
| U12 | ECLIPSE facade (the user's change: "open up the facade wall in eclipse ... use a deep dark black tint") | ECLIPSE's two facade wall runs removed; **EclipseGlass** (Glass 12,12,14, Reflectance 0.25, **Transparency 0.5**): the user's T2, **against my recommendation** of T3 (0.65). Supersedes "solid perimeter walls, no views" (README §3, §6) for ECLIPSE. Daylight through the tint does not lighten the club (Play test, `docs/fitout-lower-captures/tint/`). The DJ platform and speakers run to the glass. |
| U13 | UMBRA's east facade | **Tinted too**: the user's choice, **against my recommendation** (keep it solid). Its wall run removed; the whole lower east glass is EclipseGlass; the east banquette has a low lacquer back against the glass. |
| U14 | Part budget, again | **Phase 4 target ≤ 2,400 (rec)**, the full dense design. |
| U15 | UMBRA's south facade | **Tinted too**: the user's choice, **against my recommendation** (keep it solid). `PerimeterSouth_Umbra` removed; the lower south glass split at `INT_X` (HWA keeps the house Glass, HWA's south wall stays solid); the booths back on the glass (`UMBRA_BOOTH_Y` = `GLASS_IN`) with low lacquer backs and a gold top line, their backlit panels dropped. UMBRA is glazed on its east and south and solid only at the bar-lounge wall and the partition. |
| U16 | "The speakeasy layout should not be a hard grid. Add some natural organic variation in seating and layout." | **Organic clusters (my layout, from the director's list of ideas)**: 14 authored clusters (`UMBRA_CLUSTERS`: 7 four-chair, 1 three-chair, 1 sofa with two armchairs, 5 two-tops), staggered off any shared row or column, turned by `UMBRA_TILT_S/M/L` 12 / 20 / 25 degrees, some chairs pushed 0.3 (`UMBRA_CHAIR_PUSH`) or turned 10 toward a neighbour (`UMBRA_CHAIR_TWIST`): the non-right-angle yaws live only in plan data. Turned seats register their axis-aligned bounding boxes (conservative). Chandeliers (`UMBRA_CHANDELIERS`) over every cluster of 3+ seats and every booth table; the coffer grid stays regular (`UMBRA_COFFERS`, pitch 12), each beam broken within 3 of a chandelier and stopped at column faces. About 91 seats. Checks 1413 / 0, 102 / 102, 94 / 94. |
| U17 | "Still too far apart. Make each of the lounge chairs larger." | **Big lounge armchairs (my sizing)**: `CLUB_CHAIR_HALF` 2 (4 × 4: arms 0.8 each, a 2.4 seat, a back to 3.6, below a seated chin), `CLUB_TABLE_HALF` 1.8; **9 clusters re-authored about 3 apart** with the stagger and turns kept (two-tops turned north-south fill the south row). About 72 seats (29 in clusters, 18 at the banquettes, now 3 + 3 tables, 18 in the booths, 7 stools). Checks 1224 / 0, 102 / 102, 77 / 77. |
| U9 | Layout v2 (my proposal, checked by the director; superseded by U10–U11) | Seven club groups (round `CLUB_TABLE_HALF` 1.4 tables, four `CLUB_CHAIR_HALF` 1.4 club armchairs each) in two rows `UMBRA_AISLE` 6.4 apart, an east-wall banquette (`UMBRA_BANQUETTE`, five small tables at `UMBRA_BANQUETTE_PITCH` 8), the three booths, the bar; the 12-wide `UMBRA_SPINE` along the west wall between the two bookcase doors kept clear. The 7.7 band in front of the bar stools takes no more seating at the standard (a two-top row needs 15.6). Checks 945 / 0, 102 / 102, 55 / 55. |

### Made while building (phase 4, reported to the user and the director)
- **No-op promotion first.** The lower-plan literals phase 4 touches became
  named constants before any change; the SVG stayed byte-identical and the
  checks identical. Positions the plan computes are exported as tuples
  (`BAR_STOOLS`, `COMMUNAL_STOOLS`, `UMBRA_STOOLS`, `SERVICE_STOOLS`,
  `NORTH_SCREEN_DOORS`, `WEST_SCREEN_DOORS`, `ECLIPSE_STRIP_X/Y`), so Build
  reads them rather than re-deriving them.
- **`FOOTREST_Z`** is written as `COUNTER_Z − (TABLE_TOP_Z + TABLE_TOP_T)`,
  equal to `BAR_SEAT_Z − SEAT_Z`, so the export reads 1.0 without float noise.
- **VIP booths' backs on the partition** (`VIP_BOOTH_Y` = the ledge's south
  edge, 82; they stood 2 off it), for the same no-slot reason as 2b and 2f;
  their targets follow (y 101). The booth table is centred in the booth's
  inner space (y0 + 9.5).
- **New plan names for the club's drawn pieces**: `DJ_CLUB_SPEAKERS`
  (`DJ_CLUB_SPEAKER_D` 6, `DJ_CLUB_SPEAKER_GAP` 2), `COAT_CHECK`,
  `SECURITY_PODIUM`; drawing unchanged.
- **Bi-parting screen leaves in north rooms 2 and 3**: their fixed screen runs
  beside the walk-in gap are 3 long, so one `SCREEN_DOOR` leaf parked behind
  either would pass through the room's side wall; those two rooms park two
  half-width leaves, one behind each run (N2 53–57 and 65–69, N3 75–79 and
  87–91), inside the room on the room side. Every other room parks one leaf
  behind its longer run.
- **One prompt per swing door** (my call, accepted by the director): each
  door first had a ProximityPrompt on each face with `RequiresLineOfSight`
  on. Line of sight runs from the camera, so in the vestibule the follow
  camera behind the wall hid the flush door's prompt (a player could not see
  how to leave), and the two prompts flickered in doorways. Each door now has
  one prompt at the closed leaf's middle with `RequiresLineOfSight` off; the
  mechanism is otherwise as approved.
- **The bookcase pathfinding control is both doors closed**: UMBRA has two
  entrances, so closing one bookcase leaves a route; with both closed the
  UMBRA targets fail, as they must.
- **README §18/§19**: the two mentions of `ServerStorage.Building_PreFitout`
  (deleted after phase 3) are removed (the brief's correction).

## Context (2026-10-28, phase 5a builder session BA1)

I (BA1) proposed these as one numbered list (§5 of `docs/prompts/06-context.md`;
the working record is `docs/context-notes.md`, with the plan sketch
`docs/context-captures/plan/context-plan-v1.png`). The director put them to
the user and relayed the answers verbatim. "(rec)" marks my recommendation,
or the director's where the row says so; the user's own answers are quoted.
Place writes were confirmed with the user in this session and each cleared
with BA2, who ran phase 4 in the same place at the same time.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| C1 | Phase 5's order (the director's interview, before the brief) | **Split: 5a context now, in its own lane; 5b lighting and sound after phase 4 (the director's rec)** | **Split.** 5a builds in its own folders (`ServerStorage.DalbitContext`, `Workspace.DalbitContext`, `studio/context/`, `docs/context-notes.md`) and never touches BA2's files; its notes merge into the shared docs after phase 4 is committed. The brief's scope, also the director's rec: a ring of about 10 megatalls, Dalbit's own tower above and below the junction, 6–8 air taxis on 3 routes | Current: 5a done, 5b next |
| C2 | Transient test write before the answers | The brief allowed unparented prototypes only; unparented parts don't render, so a tower's read in the haze can't be judged without a write | **Transient write**: the user's choice (relayed by the director; I confirmed it with the user). A test tower at plan (420, −470) and two parked taxis in `Workspace.DalbitContext`, destroyed afterwards; `Workspace.Dalbit.Building` unchanged (5552 / 164796100). The same method served the second test and the in-place signature test | Current (method) |
| C3 | Detail, during the first test | — | The user: **"Please add more detail. This is too low poly."** The 49-part low-poly test tower (captures 01–03) became a detailed one of 499 parts (04–07): bronze fins every 16, a slab edge per floor, Kit.Glow window panels behind the fins on about 22% of floors, junction floors with columns, lawn and trees, a setback, an open crown and a mast | Current direction; supersedes the brief's "cheap in parts, large simple parts" |
| C4 | §5.1 Scale and layout | **(a) 11 towers (rec)**: six near (NW, the NE-a/NE-b twins with sky bridges, E, SE, SW), three mid (ESE, WNW, WSW), two far ghosts centred on the portal axes (N, S) / fewer, bigger near towers / everything at mid and far | **(a)**, the ring in `context-plan-v1`, with the sun corridor at bearing 256° (5° up) kept clear. Scale inferred at 1 stud ≈ 0.3 m, so the ground is at z −2000; the ring sits about 300–1,000 from the façade, inside the measured haze | Slots, tiers and sun corridor current; the one-kit block massing superseded by C11 |
| C5 | §5.2 Massing kit and part budget | **About 500 parts per near tower, 200 per mid, 60 per far, about 4,900 in all; budget ≤ 5,000, LOD in phase 7 as the fallback (rec)** / half the detail on the near tier (about 2,500) | The user's own answer: **"Add even more detail to the latest."** No cap; a second test first, with before/after captures, part counts and a performance note | Detail direction current; the per-tower figures superseded by C6 |
| C6 | Budget after the second test (4,898 parts built transiently: SE 1,018, NE-a 986, NE-b 866, ESE-mid 391, bridges 90, own tower 1,513, a taxi 17) | **About 8,850 parts for the full ring, LOD-ready (rec)**: the fine-detail families (mullions, spandrels, lit panels, people) in `_Detail` models for a phase 7 client LOD switch | **About 8,850, LOD-ready (rec)**, with a limit: at most 10% over, or BA1 stops. Built 8,882, of which 4,126 in `_Detail` | `_Detail` structure current; the 8,850 figure superseded by C14 |
| C7 | §5.3 Dalbit's own tower | **(a) (rec)**: the plate's 240 × 240 continues above the deck top and below the deck bottom, faces set back `GLASS_IN` so the deck bands read as transfer slabs, a slab edge every floor, fins at the junction's `FIN_STEP`, lit panels, detail to ±1,400; option: the next sky junctions about 600 above and below / floor bands only / fins only | **(a) plus the repeating junctions** about 600 above and below, with the same detail direction (`OWN.junction_gap`) | Current |
| C8 | §5.4 Air taxis | **(a) (rec)**: 8 craft (24 × 7 capsules) on 3 closed routes (north 3 at 55 studs/s, east 3 at 45, south 2 at 50 below the datum), one Script with RunContext Client placing each craft on a Catmull-Rom loop by `GetServerTimeNow()`, server parts at rest / a server Script with TweenService (jitter, and the snapshot breaks) | **(a)**. The Play-mode capture and the streaming check need BA2's clearance | Current; supersedes the brief's "simple tweened motion" |
| C9 | §5.5 Finishes | **Context.Finish TowerGlass (Glass 74,76,78, Reflectance 0.15, opaque), SlabEdge (Concrete 176,170,160), TaxiBody (SmoothPlastic 222,216,206) (rec)**; Kit.Glow reused for windows and running lights; no Light instances | **Approved (rec)** | Current |
| C10 | §5.6 How it reads | Junction trees too small at 450+: bigger canopies (rec); the default skybox's moon shows large and low in the ESE | **Bigger canopies (rec)**; the moon is a **phase 5b input** (Lighting is frozen) | Current |
| C11 | Signature towers | — | The user: **"more architectural variation for each of the exterior towers. Imagine each is the magnus opus for a given developer. Keep the same futuristic time scale but keep asian influence. Take influences from Parc One, Lotte World, and others."** My proposal (the table in `docs/context-notes.md`): 10 original designs in the 11 slots, the twins sharing one; the slots, sun corridor, taxi clearances, haze tiers, `_Detail` grouping, lit floors at Kit.Glow, the own tower and the taxis kept; parts only, built-in materials, "quiet future"; about 9,350 parts | Current, as amended by C12; supersedes the one-kit ring of C4 |
| C12 | Replicas | — | The user: **"Please ensure they are not direct replicas."** Each design takes a cue and departs from it clearly: Hanji Lantern folds at three creases with a square lantern crown; the Dancheong twins' frame steps in at each belt, with gongpo brackets and a red ring beam with an eave lip; the Jade Pagoda has 6 diminishing tiers turned 0°/45° in turn; the Dragon Garden twists +60° to a mid-height knot and back; the Lotus Star is one tower whose octagram becomes 16 points, petals round a low cap, no spire; the Bamboo Prism has node rings and culm-cut tops, no bracing, no masts; the Ink Stone's piers lean and end at different heights; the Garden Breaks' breaks turn round the faces; the Sky Park is two slabs joined by a rice-terrace bridge, no boat, no third slab; the Horizon Conservatory is three towers round a square ring | Current |
| C13 | New finishes for the signature towers | **SilverGlass (Glass 150,158,160, Reflectance 0.25), JadeGlass (Glass 64,92,84, Reflectance 0.2), FrameRed (Metal 128,46,36), each with a fallback (TowerGlass, TowerGlass, Kit Fin bronze) (rec)**. README §7's "no painted accent colours" governs Dalbit itself, so FrameRed needed the user's yes for a neighbour | **Approved as starting values (rec)**, to be judged in the in-place captures. `ContextPlan.SIGNATURE_FINISHES` switches each to its fallback. In place: SilverGlass and JadeGlass read well; FrameRed reads as a haze-dulled oxide red | Current |
| C14 | Polish after my lineup review (built unparented: 8,590 parts; the far towers read as bare sticks, Sky Park's terrace bridge as a staircase, the Bamboo Prism as a plain stepped block) | **(a) about +500 parts to about 9,100 (rec)**: far crowns and setbacks, planted rice terraces, a larger lit conservatory ring, stronger bamboo nodes, more lean and contrast on the Ink Stone | **(a)**. Built 8,911 (skyline 7,262) | Current; supersedes C6's 8,850 |
| C15 | Far features in the haze (the in-place test: the Sky Park terraces at about z 1,650 and the conservatory ring at about z 1,440 vanished at slant ranges of 1,700–2,300) | **(a) lower them to about z 300–500 (rec)** / (b) keep them as ghosts and trim / (c) move the far towers closer | **(a)**: the terraces top out at z 500 (about 451–500 with the soffit), the ring at z 360–436 (`DESIGNS`); parts unchanged at 8,911 | Current |
| C16 | Commits | My proposal: two commits, the 5a paths first, then this merge into the shared docs after phase 4 is committed | **Approved by the user**: ef3c0b4 (the context kit, mirrors, snapshot, captures and notes), then this docs merge | Current |
| C17 | The old ring's backup (`ServerStorage.DalbitContext_Prev`, the 8,882-part ring moved there model by model before the rebuild) | My proposal: delete it after the director's review | **Deleted**, after the director's review passed, with the user's approval | Current |

### Made while building (phase 5a, reported to the user and the director)
- **Bridges inside NE-a's model**: the twins' sky bridges are built by NE-a's
  recipe (`TOWERS` entry `bridge`), so the skyline has one model per slot.
- **Air-taxi data on the instances**: the routes (world waypoints, speed,
  craft count) and `ContextPlan.TAXI`'s bank and bob values are attributes on
  the Taxis model, so TaxiMotion on the client reads them without the
  server's modules; each craft carries `Route` and `Slot`. The server's craft
  are parked at their waypoints, nose toward the next.
- **TaxiMotion captured at load**: Context holds its TaxiMotion template from
  the moment the module loads, because `script.Parent` read inside a
  function of a module required from an unparented clone came back nil
  (TOOLING).
- **One chunk per write**: each tower Model is parented before its chunks
  are flushed, so each write into the DataModel is one chunk.
- **Every context part is decor**: anchored, no collision, no touch, no
  shadow.
- **Signature code**: shared primitives in Context (`stack`, `garden`,
  `plate`, `prism` with WedgeParts, `line`/`beam`, `ring`, `louvres`, `ribs`,
  `chamfered`, `bands`, `mast`, a general `bridge`, and `slabTower` for the
  far towers), one recipe per design in `Context.designs`, design data in
  `DESIGNS`; the checks use each design's real plan extents. WedgePart
  orientation was confirmed in place (the eave corners point up).
- **The old ring kept for the review**: before the signature rebuild, the
  8,882-part ring moved model by model to `ServerStorage.DalbitContext_Prev`
  (deleted under C17).

## Lighting and sound (2026-10-28, phase 5b builder session BA1)

I (BA1) proposed these as numbered lists (§5 of `docs/prompts/07-lighting-sound.md`,
then after each test window); the director relayed the user's answers and
I confirmed every place write with the user in this session. The working
record, with every measurement, is `docs/lighting-sound-notes.md`; the
captures are in `docs/lighting-captures/` (`test/` window 1, `w2/` window 2,
`build/` the build, `build/final/` the per-zone set). "(rec)" marks my
recommendation; **against rec** marks the user choosing otherwise.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| LS0 | Mood and budget (interview, before the brief) | Keep README §9 (rec) / more contrast; shadows on sun and hoods only (rec) / maximum fidelity | **More contrast** and **maximum fidelity**, both against rec: darker overall, stronger pools at tables and bars, shadows wherever they look better | Current |
| LS1 | Lighting style (found in window 1: the place was ShadowMap/Soft, S6c) | **Realistic, after a second test window (rec)** / stay Soft | **Realistic**, after window 2 showed every zone | Current |
| LS2 | Darker Lighting | **Ambient 62,56,54 → 37,34,32, Exposure 0 → −0.3 (rec, set C)** / keep | **Set C** | Current |
| LS3 | The moon (default skybox, large and low in the ESE) | Hide it, MoonAngularSize 0 (rec) / keep | **Keep**, against rec | Current |
| LS4 | Haze (grey-teal, from the haze over the default sky through Palette.Glass) | **warm2: Atmosphere Color 250,180,120, Decay 230,140,80 (rec)** / warm1 (olive) / keep | **warm2** | Current |
| LS5 | Ember light (with shadows off it lit the floor through the table top) | (a) shadows on / **(b) shadows off, range clamped (rec)** / (c) an up-facing spot | **(a) shadows on**, against rec: PointLight 1.2 / 8 | Current |
| LS6 | Raft uplights | **Off, downlight only (rec)** / dim | **Off**: the uplight and its carrier are gone; the downlight 0.3 / 25 casts shadows so it doesn't light the floor below | Current |
| LS7 | Audio API | **New Audio API (rec)** / legacy Sound | **New**: AudioPlayer → (AudioFader → AudioFilter) → AudioEmitter; acoustic simulation works only on it | Current |
| LS8 | The club heard outside its doors | (i) thicker, heavier door leaves / **(ii) a client low-pass and volume drop keyed to the zone and the flush door's state (rec)** / (iii) both | The user chose **(i)**, against rec; a transient test showed no effect (flush leaf 0.4, 1 and 2 studs: −1 to −3 dB just outside, inside round-to-round noise; the inner door is open by design, and the docs give occlusion only as AudioCanCollide on/off, no thickness). The user then chose **(ii)**: ClubMuffle, 400 Hz / 0.35 with the door closed (the muffle alone −9.2 dB, measured with the first single club emitter), 2500 Hz / 0.8 open; door leaves unchanged. With LS15's speakers the set just outside the closed door is about 33 dB under the dance floor | Current |
| LS9 | Strips and the music | **Driven by the music, in 5b (rec)** / phase 6 | **5b**: a client StripMotion scales each lit strip and its light by the club set's level (an AudioAnalyzer off its AudioPlayer, before distance, so every player sees the same beat) | Current |
| LS10 | Music | **BA1 picks one per zone, the user reviews in Play (rec)** | Picked by length, library and title (no track can be heard from a script): Deep Hotel Lobby (hall DJ), Mellowment (dining), Moonlight Lounge (lower HWA), Modern Techno Instrumental Mix (ECLIPSE), Blue Hour Jazz (UMBRA); Kit.Sound records each with its reason | Current; the user may swap any |
| LS11 | Audio in the gate | **Extend Snapshot with audio lines (the director's call, rec)** / a separate manifest | **Snapshot**: one line per AudioPlayer, AudioEmitter, AudioFader, AudioFilter and Wire; unchanged for a build without audio | Current |
| LS12 | Private-room screens "glowing when occupied" | **Static glow now, occupancy in phase 6 (the director's call, rec)** | The rooms' hood and ember lights glow through the translucent screens; occupancy is phase 6 gameplay | Current |
| LS13 | A dimmer glow for the context's junction ceilings | New Context.Finish entry / **no change (rec, after window 2)** | **No change**: dimming Kit.Glow turned the windows to brown paint, and the ceilings don't stand out under set C | Current |
| LS14 | The lower floor's HWA read near black between its fixtures (final captures) | **Brighten existing fixtures, no new geometry (rec)** / hidden ceiling downlights / keep | **Brighten**: Cove 3 → 5, BackBar 1 → 2, TrenchEmber 1.2 / 8 → 2 / 10, Lamp 0.8 → 1.2 | Current |
| LS15 | The user, during the build: "The club should have speakers throughout the club area - it should sound relatively equal throughout the club" (relayed by a capture subagent; confirmed with the user) | **Seven emitters on one player (rec)** / one at the DJ | **Seven**: the DJ platform, the four dance-floor corners, the VIP ledge, the service bar; roll-off 35 / 80, measured within about 4 dB across the club (15 / 60 spread 7.4 dB, 50 / 100 6.2 dB) | Current |
| LS16 | The user, during the build: "main floor music DJ speakers should be somewhat audible in the interior section containing it - it should not fall off sharply" | — | Per-zone roll-off mode in Kit.Sound.Zones; the DJ **Linear 20–180**: 1.19 at the booth, 0.90 mid-hall, 0.72 at the south raft, 0.43 at the hall's north end, 0 in north dining (listener/source) | Current |

### Made while building (phase 5b, reported to the user and the director)

- **Kit.Light**: one entry per fixture type (class, brightness, range, angle,
  face, shadows), colours from Kit.LightColor*; `Kit.light(part, kind,
  face)` builds a light named by its type (SeatResponse still finds
  HoodLight). The flat Kit.Detail light constants are gone; the refactor
  reproduced the slice and the building exactly before any value changed.
- **No light flags**: every grill table and raft builds its lights.
- **Kit.LightColorLed** = Palette.LedWhite's colour: ECLIPSE's lights are
  white, the one exception to the warm colour (F14).
- **Shadows**: 180 of 201 lights. Small accent lights (back-bars, case glow,
  LED edges, rail strips, wordmark washers, banquette panels behind fabric)
  cast none: none would show.
- **A light inside a part**: lamp shades and chandelier cores cast no shadow
  (traced part changes), or they box their own light in.
- **Coves**: their strip is 0.7 under the ceiling, so a 90° SurfaceLight lit
  a band about 1.4 wide; Angle 180 at 3 / 20 washes the ceiling.
- **Bar lounge**: near black with the coves at 3, so a brass lamp on each of
  its five low tables (README §9 allows a few small brass lamps), LAMP_INSET
  in from the north-east corner, clear of the bottle and tumblers.
- **Lift lobby**: the ceiling is 14 up, so its downlight is 1.5 / 24.
- **Wordmark washers**: a hidden PointLight WORDMARK_WASH_D out from each
  plate; the SurfaceGui keeps LightInfluence 1.
- **Sound zones and points from Plan**: lobby centre on both floors, channel
  centres, DJ_SPOT, the dining raft centres, the portal's two halves, the
  lounge groups, the DJ platform, the UMBRA chandeliers; one player per
  sound wired to every emitter of its zone keeps them in step.
- **Streaming**: StreamingEnabled is on, so the Strips model streams whole
  (Atomic) and ClubMuffle reads its door reference on every check.
- **The capture tool lights from the editor camera** (TOOLING): every lit
  capture in 5b was taken with the editor camera moved to the view first;
  earlier phases' lit captures are suspect.
- **The director's context corrections** (after the 5b review, the user's
  yes): NE-a's `greens` 522 → 520, so its green junction is built (a green
  must sit on a junction floor; no check guarded it); Context's remaining
  geometry literals moved into `context_plan.py` (DESIGNS and a DETAIL
  table), each value unchanged, traced in place.
