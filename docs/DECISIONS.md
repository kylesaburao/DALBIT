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
| B4 | Signage | **DALBIT only** (the user's choice; the recommendation was DALBIT + HWA + ECLIPSE). Venue names appear only in the UI. Superseded for the zone names by 5c's subtle signage (ECLIPSE detail 9b). |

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
| F14 | ECLIPSE lighting | **Rave treatment** (user's own answer): parallel overhead LED strips running **north–south** across the room, **white only** with rave motion (strobes, chases, pulses), driven by the music. Supersedes B3's "corona" wording; the white-only, club-only, invisible-from-HWA/UMBRA limits stand. ECLIPSE amended in 5c1: a violet, then violet and blue, accent (6a, 17a); the strips retired, overhead the halo, the corona, the heads and the strobes (14g). |
| F15 | ECLIPSE room | **All black, strips only** (rec): matte black walls, ceiling and floor; pit floor black polished stone reflecting the strips. The room stays all black; "strips only" superseded in 5c1 (14g, 17). |
| F16 | VIP ledge + service bar | **Black with white edge light** (rec): a thin cool-white strip along the VIP rail and the service-bar edge. |
| F17 | UMBRA hidden doors | **Bookcase / shelf** (user's choice; rec was a walnut panel) that swings open, at both doors (bar lounge and ECLIPSE). |
| F18 | UMBRA mood | **Dark walnut + oxblood leather** (rec): walnut panelled walls, oxblood Fabric booths and armchairs, dark stone bar with brass edge, dim backlit back-bar. |
| F19 | Communal grill | **One long trench grill** (user's choice; rec was a grill per pair): a continuous ember trench down the counter's centreline under a long brass-edged grate, with **downdraft extraction only** (user's choice; rec was a long hood beam): nothing overhead, so the low ceiling stays clear. **plan** (drawing). Amended in 5c2 (5c2-4, item 21.1, against rec): a shallow duct over the trench carries its louvres and 7 downlights. |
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
| 2a | F19 communal grill drawing | **One trench (rec)**: `TRENCH_W` 2 on the counter's centreline, `TRENCH_INSET` 2 from each end, brass-edged grate, downdraft only; 16 stools a side at `STOOL_PITCH` 5. Superseded in 5c2 (5c2-1, item 18.1): 21 a side at `COMMUNAL_STOOL_PITCH` 4, the counter to x 128. |
| 2b | m4: VIP booth 2 overhangs the ledge by 2 | **Booths side by side at x 174 and 190 (rec)**; widening the ledge east to 208 passed the checks but stood the east rail 2.8 from C2. |
| 2c | North room 4's table, 3.2 to its west wall | **Keep (rec)**: the gap is at the unseated end; both seated sides are reached at 6.0 past the east end. |
| 2d | Bar depths and staff access | **Accepted (rec)**: `BAR_DEPTH` 3 and `BACK_BAR_D` 3 on all three bars, `BAR_END` 8 (glass-bar counter ends 7.2 clear of the side glass, 7 stools), width-6 targets behind each counter. |
| 2e | Round tables and stools against the form rule (README §8) | **Squares in the drawing and the build (rec)**; the grill stays round. |
| 2f | UMBRA booths 1 off the wall with 2-wide gaps | **Flush to the south wall, side by side at x 152 / 168 / 184 (rec).** |
| 2g | Private-room screens | **`SCREEN_DOOR` 8 walk-in gap centred on each table (rec)**, the rest screen. |
| 2h | ECLIPSE drawing | **Accepted (rec)**: the pit's "lit floor" checker removed (F15), the strips drawn, a width-6 "club DJ (front)" target. |
| 3 | ECLIPSE strips (F14) | **Strips plus a white-only motion script now (rec)**: chase, strobe and pulse on a loop; hooked to the music in phase 5b/6. Superseded in 5c1 (ECLIPSE detail 14g). |
| 4 | UMBRA bookcase doors (F17) | **A working swing now (rec)**: a ProximityPrompt swings the bookcase open and it closes behind you; the pathfinding gates run with both doors open, and the walk test goes through the prompts. |
| 5 | Values the plan and Kit lacked | **All accepted as listed (rec)**: `BAR_SEAT_Z` 2.2 (derived from `COUNTER_Z` and the seated table-to-seat offset), `FOOTREST_Z` 1.0, the communal counter at table height (top 2.6, walnut block stools at `SEAT_Z`), the trench and back-bar sections from existing details, `BOOTH_BACK_H` 4.5, `ARMCHAIR_ARM` 0.4, `COVE_DROP` 1, `COVE_D` 1.5, `SWING_TIME` 1, `AUTO_CLOSE` 4, the strip motion timings. |
| 6 | Palette / Finish | **All approved (rec)**, as starting values (a change after the capture loop goes back to the user with captures): `Kit.Palette` Oxblood (Fabric 92,32,34), LedWhite (Neon 222,228,236), PolishedBlack (Marble 24,24,26, Reflectance 0.25: 6c (a)); `Kit.Finish` UmbraWall → Walnut, PitFloor, BarSoju / BarBrown (opaque), Screen (the cabana Fabric); lower-floor chairs and seats Walnut. |
| 7a | Transparent bottles and panels vanish behind the glass bar's Glass | **Opaque bottles and recessed opaque Glow strips (rec).** |
| 7b | Private-room hoods (no raft, 16 ceiling) | **Hood on a rod from the ceiling (rec)**, with the seating response. |
| 7c | ECLIPSE strips visible from HWA down the open door axis | **The flush door gets the bookcases' prompt swing and closes behind you (rec)**; the gates run with it open. |
| 7d–7h | Screens as fixtures; swing sweeps; pit; ceiling; Seats on the walk route | Noted as proposed (rec). |
| 8a | Which face shows the bookcase | **The outside faces, HWA and ECLIPSE (rec)**; a walnut panel on the UMBRA side. Now: the UMBRA face is a clear door (the user, brief 08 item 29; 5c3-29). |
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
| U8 | Bookcase inside faces | **Lacquer (rec)**, matching UMBRA's new walls so the doors stay hidden from inside; the outside bookcase faces stay walnut (8b). Now: the lacquer leaf reads as a clear door from inside, cased, with a push plate, pull and light (the user, brief 08 item 29; 5c3-29). |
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
| C16 | Commits | My proposal: two commits, the 5a paths first, then this merge into the shared docs after phase 4 is committed | **Approved by the user**: 263a255 (the context kit, mirrors, snapshot, captures and notes), then this docs merge | Current |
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
| LS9 | Strips and the music | **Driven by the music, in 5b (rec)** / phase 6 | **5b**: a client StripMotion scales each lit strip and its light by the club set's level (an AudioAnalyzer off its AudioPlayer, before distance, so every player sees the same beat) | Superseded in 5c1: the strips retired (ECLIPSE detail 14g); ClubRig drives the rig from the same analyzer source |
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

## ECLIPSE detail (2026-10-28 to 2026-10-29, phase 5c1 builder sessions BA2 and b2)

Phase 5c1 was built by the builder session BA2 until the pause (2026-10-29T06:58Z) and finished by
b2, the name the user gave the same role at the resume on 2026-10-29. The director interviewed the
user on brief 08 §2 items 6–13 and 16–17 and wrote each answer into the brief
(`docs/prompts/08-detail-refinement.md`); items 14–15 and the rows marked **5c1-** were BA2's or
b2's questions, put to the user through the director or asked directly ("to b2 directly", "to BA2
directly"). "(rec)" marks the recommendation: the director's for items 6–13, the builder's
otherwise (the row says whose where it matters); **against rec** marks the user choosing
otherwise. Rows are numbered by brief item and letter. Items 7a–7j are the interview for all of
phase 5c, recorded here once; 5c2 and 5c3 build most of them. The working record is
`docs/detail-notes/5c1.md` (its final record lists every value), with the writers' reports
(`5c1-w2-report.md`, `5c1-w3-report.md`), their briefs (`5c1-briefs/`), the Rojo setup
(`rojo-setup.md`) and the test tools and data (`5c1-tools/`); the captures are in
`docs/detail-captures/`. Every place write was confirmed with the user in the builder's session.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5c-1 | How phase 5c runs (the user: "I expect phase 5c will grow quite large, treat it more like 3 phases") | Split by floor (rec) / split by area | **By area, three phases**, against rec: 5c1 ECLIPSE (BA2, then b2), 5c2 HWA lower and UMBRA (BA1, then b1, after phase 5s), 5c3 the main floor and everything else. The builders alternate (rec), and the user reviews the captures at the end of each phase (rec) | Current; replaces 7i's single review |
| 5c-2 | Part cap | 4× the building's parts / higher | The user: "Raise total part cap to 4x what it is now", then **"Raise cap to 80k"**: Dalbit plus the context at most 80,000, so Dalbit may grow to 71,070. And: "Skip walk test and frame rate budgets" (no frame-time gate, no avatar walk test in 5c) | Current |
| 6a | ECLIPSE light colour ("the club should have lights flashing down as well. The lights should also be on swivel mounts scanning across the club") | White only (rec) / deep blue (the second rec) / violet/UV | **White plus one accent, violet/UV**, against rec twice. Amends F14's white-only rule for the rig's fixtures. The value was approved in principle and chosen by BA2: Palette `UvViolet` { Neon, 118,64,232 } (laser lenses, the door leak) and `Kit.LightColorUv` 140,80,255 | Current: the door leak and the wash's violet (17a); the heads' alternating white/violet cycle retired by 17e |
| 6b | Scanning heads | **8 moving heads on swivel mounts in the rig above the pit (rec)** / fewer | **8 heads (rec)**, scanning the dance floor and the VIP ledge; mount and yoke built as detailed block fixtures with separate pan and tilt parts | Current; they hang from the halo (13a) |
| 6c | Beams | Visible Beam instances (rec) / pools only | **Pools only**, against rec: SpotLight pools that move across floor, walls and people; no beam geometry on the heads | Superseded by 17b and 17l: visible head beams in loud passages and on bursts; at rest the heads are a wide wash (17e) |
| 6d | Down-flashers | Strobes only (rec) / heads only / both | **Both**, against rec: strobe fixtures firing straight down over the pit, and the heads snap down and flash on drops | Current for the 6 strobes on the halo; the heads' snap-down retired by 17k (they flash in place) |
| 6e | What drives the motion | The music only (rec) / the music now, DJ and staff cues in phase 6 | **Music now, cues later**, against rec: one client script (ClubRig) on the club set's AudioAnalyzer; the Rig model's `Cue` attribute (Music, Scan, Strobe, Hold, Off) is phase 6's hook | Current |
| 6f | Flash safety | **At most 3 flashes per second (rec)** / none | **3 per second (rec)**, `Kit.Detail.FLASH_MAX_RATE`, strobes and head flashes together | Current; with the strips retired (14g) it covers every flash in the club |
| 6g | Shadows for the moving heads | None (rec) / on | **On**, against rec: the 8 heads cast shadows; the shadowed total goes into the user's published-client F9 check | Current |
| 6h | Snapshot of moving fixtures (the brief's rule) | — | The snapshot records the fixtures and lights at rest; motion is client-side only, and nothing it sets replicates | Current |
| 7a | Chair style (5c interview) | **Korean modern (rec)** | **Korean modern (rec)**: slim walnut frames, tapered legs with stretchers, upholstered seat and back with seams and piping, a curved back rail. 5c1 built the stool families with hooks for the armchair and side chair | Current; 5c2 and 5c3 build the family |
| 7b | Detail tier | Rich / **very rich (rec)** | **Very rich (rec)**: chairs about 30–50 parts, tables 40–80, booths 60+. Asked what gives if the list exceeds it, the user raised the cap (5c-2) rather than trim anything | Current |
| 7c | Main-floor layout | **Mixed 2-, 4- and 6-seat tables, staggered rows, booths and banquettes along the glass and partitions (rec)** | **As rec**, keeping every route width | Current; 5c3 |
| 7d | HWA lower density | **A busy restaurant (rec)** | **As rec**: 4- and 6-seat grill tables and booths at the minimum aisles and routes, more lounge chairs, sideboards and decor in the private rooms | Current; 5c2 |
| 7e | Upholstery | Oatmeal everywhere (rec) / per zone | **Per zone**, against rec: oatmeal linen on the main floor, charcoal wool in HWA lower, UMBRA keeps its own; new Palette entries approved in principle, values shown at each end review. ECLIPSE's leather is 10d | Current; 5c2 and 5c3 |
| 7f | Grill hoods | **Detailed, same size and lights (rec)** | **As rec**: telescoping duct, brass rim, baffle ring, filter grille | Current; 5c2 and 5c3 |
| 7g | Table settings | **A full banchan spread (rec)** | **As rec** | Current; 5c2 and 5c3 |
| 7h | Coverage | — | **Everything**: bars and stools, lounges, cabanas, UMBRA (its overlapping seats too), the terrace and portal, the host desk, DJ booth and kitchen | Current |
| 7i | Review | Approve a prototype of each family first (rec) / build it all, review at the end | **Build it all, review at the end**, against rec | Superseded by 5c-1: a review at the end of each phase |
| 7j | Order | Main dining first (rec) / the club rig first | **The club rig first**, against rec | Done: W1 built the rig first |
| 8a | ECLIPSE pit rim (additional furniture interview) | **High-tops with brass footrings on the pit's upper rim (rec)**, plus leaning ledges with a foot rail | **As rec, with the ledges** | Current: 6 high-tops with 14 counter stools, 3 standing tops (11a), pit ledges on the west and north rail runs, 2 wall ledges |
| 8b | Along the tinted glass | **Low black leather banquettes with cocktail tables, edge-lit white (rec)** | **As rec** | Current, as amended by 11a and 11f: three runs on the east glass and the west alcove; the north glass holds the sunken lounge |
| 8c | VIP ledge | **Bottle service (rec)**, a lit champagne wall, a raised rail table with stools | **All three** | Current |
| 8d | Vestibule, bar and sound | **A coat check (rec)**, a lit ECLIPSE wordmark photo wall, a bar-back display, visible speakers at the 7 sound positions | **All** | Current |
| 9a | ECLIPSE's flush door from the stair foot | **A white edge glow and a sign (rec)** | **As rec**: a thin cool-white LED frame round the black door, a small backlit ECLIPSE plaque, a violet light under the door pulsing with the music | Current |
| 9b | Signage | **Subtle (rec)**: small brass or backlit zone signs (HWA, ECLIPSE; nothing for UMBRA), restrooms, stair and floor numbers, Korean and English | **Subtle (rec)**. In 5c1: ECLIPSE's plaque by the flush door, and the photo wall's wordmark (8d). **Supersedes B4** for the zone names | Current; the rest in 5c3 |
| 10a | The detail catalogue's 5c1 picks (`docs/prompts/08b-detail-catalogue.md`) | — | **D2 DJ booth gear (rec), D3 truss grid, D6 LED wall, D8 lit pit nosings (rec), D9 acoustic panels, D4 haze machines (a very faint haze at most), D7 violet lasers (Beam lines from the DJ booth, the one place Beams are allowed), D11/D12 coat-check extras, a VIP host stand and a VIP restroom door**; not D5, D10 or C6; and the all-zone items in ECLIPSE's own zones | Current; D3 superseded by the halo (13a) |
| 10b | Lasers (the user's correction to BA2, 2026-10-28) | — | "lasers in clubs and events cannot shoot down because they hit the eyes of people. The laser should raycast all the way to the natural termination point rather than ending early, and they cannot project into eye level; either they project upwards or the project just above the head". Every beam stays at or above a head clearance derived from `Plan.AVATAR_H` plus a named Kit margin along its whole length, never aims down into the crowd, and runs to its raycast hit. **Binding for every laser in later phases** | Current; values under "Made while building"; it holds for the blue lasers and the head beams (17l) |
| 10c | The flash cap's scope (BA2's question) | The cap covers the strips too (rec) / the new strobes and heads only | **New strobes and heads only**, against rec: the strips kept `STRIP_STROBE` (about 8.3 flashes a second) | Superseded by 14g: the strips are retired |
| 10d | ECLIPSE seating (BA2's question) | **ClubLeather { Leather, 26,24,24 } (rec)** | **ClubLeather (rec)**, for ECLIPSE seating only | Current |
| 11a | ECLIPSE's north floor (north-end interview) | **A standing drink zone of high-tops (rec)** / a sunken sofa lounge / both; layout: **the lounge along the north glass facing the city, the high-tops between it and the pit's north rim nearest the bar (rec)** | **Both**, in the recommended layout | Current: 3 standing tops; `CLUB_LOUNGE` one riser down (−1) with two U groups of sofas round lit coffee tables |
| 11b | ECLIPSE's north glass | **Lit mullion frames: thin white LED on the mullions and sill that may pulse with the music (rec)** / mirror panels | **Both** | Current: the lines chase with the music; a mirror in every second lounge bay |
| 11c | The service bar | An L-return along the glass (rec) / keep its shape; a lit glass front, a mirror back-bar, a bottle tower | The user first chose the L-return, then: **"keep the bar in the current shape"**. None of the extras | Current |
| 11d | The NE corner and the columns | Something in the corner; mirror cladding with LED rings on the columns (rec) / drink-ledge rings | **Nothing in the corner** (the user: a concrete column stands there); **drink-ledge rings at standing height on ECLIPSE's columns**, against rec | Current: rings on C2 and C3 |
| 11e | The ceiling over the bar and the standing zone | **Music-driven strips extended over them (rec)** | **As rec**: 7 more strips (`CLUB_STRIPS_EXTRA`) at the same pitch | Superseded by 12a, then removed (14a, 14g) |
| 11f | ECLIPSE's west wall | Leave it as the bar's backdrop (rec) / a small lounge alcove with a banquette | **The alcove**, against rec, between the vestibule and the bar | Current: 2 seats (6 long) |
| 12a | The ceiling LED lines (the user: "I was thinking the same line, but an undulating on the vertical axis like a sine wave composed of rectangular segments") | **Same lines and pitch as chains of short tilted LedWhite bars; kinetic and music-driven, smooth; a phase-shifted ripple (all rec)** | **As rec** | Superseded by 14a: removed |
| 12b | The wave's depth | Deep, truss lowered (the user's first answer) / subtle | **Subtle**: "it's not supposed to be a huge obvious effect - subtle is better". Truss and rig unchanged, the trough above them. Built in W3: 16 lines, 875 bars, amplitude 0.15–0.5 | Superseded by 14a: removed |
| 13a | Mounting the club's fixtures (the user: "The metal truss is cliche - propose alternative mounting mechanisms") | Fixtures hung on thin cables (rec) / a floating halo / others | **A floating halo** over the dance pit, against rec: a designed centrepiece that echoes the moon (Dalbit, moonlight) | Current; supersedes D3's truss (the truss and its drop cables removed in W3) |
| 13b | The halo's form | A single oval (rec) / two nested rings | **Two nested rings**, against rec: an outer oval following the pit and a smaller inner ring, like a moon's halo, on fine cables | Current: `HALO_OUTER` 15 × 30, `HALO_INNER` radius 8, both on (195, 170); 12 cables |
| 13c | The halo's finish | **Dark bronze with a thin moonlight-white glow along the inner edge, breathing with the music (rec)** | **As rec**. The glow is a lit part (LedWhite), no light instances; BA2 reused the facade fins' bronze (`ClubHalo` = Fin), so no palette change | Current; the breathing runs in ClubRig (14a) |
| 13d | Fixtures on the halo | Heads round the rings; strobes on the rings; **the four line arrays on their own cables at the pit's corners (rec)** | **As listed (rec)**: outer oval 4 heads (N, S, E, W) and 4 strobes (diagonals); inner ring 4 heads (diagonals) and 2 strobes (N, S) | Current |
| 13e | The rings' smoothness (after the faceted Stage 1 capture) | — | The user: **"Smoother rings, then build"**: each straight band piece stays within `HALO_SAG` 0.01 of the true curve (outer 128 pieces, inner 68) | Current |
| 14a | The wave lines (the user, 2026-10-29, after W3: "the current visual look is too crowded") | Remove them (rec) | **Removed**: their bars, carriers and client motion, and the Plan and Kit values only they used. The halo stays; its glow breathes to the music on its own. To b2 directly: **"Yes, remove (Recommended)"**: a module push, a sibling build, the gate and the swap, with W3 kept as `Building_5c1Waves` until the review. Built: 13236 / 717942931 (12,915 parts, 218 lights, 179 shadowed) | Current; supersedes 12a, 12b and 11e |
| 14b | How to show the ceiling options | Temporary tests (rec) | To b2 directly: **"Yes, temporary tests (Recommended)"**: each option's test model over the pit, outside the Building, deleted after its capture | Done |
| 14c | ECLIPSE's ceiling after the waves (captures `5c1-ceiling-1a`…`4b`) | (1) bare: the halo the one centrepiece (b2's rec) / (2) the 9 straight 5b strips / (3) a 2-strip frame on the pit's long edges / (4) the corona (b2's second choice) | **(4), the corona, dimmed**, against rec: one thin LedWhite oval flush under the ceiling round the halo, tracing the pit's inscribed oval (19 × 36), with 8 lights on hidden carriers; built dimmer than the test capture so its bloom stays below the halo's glow, breathing with the halo's glow. A corona round the pit was the README's wording before F14 (R9) | Current |
| 14d | How to set the corona's level | **A temporary dim-level test, then the build (rec)** | To b2 directly: **"Yes, test then build (Recommended)"**: three levels captured (`5c1-corona-tune-k25`, `k40`, `k60`), then the build, with the removal build kept as `Building_5c1NoWaves`. `CORONA_GLOW` 0.4 of the halo's glow | Current |
| 14e | The corona's 8 lights | No shadows (b2's rec) / shadowed | To b2 directly: **"Shadowed"**, against rec. The shadowed total goes 179 → 187 | Current |
| 14f | The lasers (b2's options a–c) | **(c) peaks only (rec)** | **Peaks only (rec)**: dark at idle and in quiet passages; under the Music cue the fan fires on drops (the heads' and strobes' detector) and on peaks, and fades after, never a flash. A ClubRig change and Kit values, no part change; 7 beams per emitter. Scan, Hold and Strobe keep the lasers on, Off darkens them; 10b holds | Current in intent; the peak rule superseded by 14j (one club-wide burst signal) |
| 14g | The retired straight strips (the director's brief) | Remove the template, its Kit values and Plan's strip constants unless the corona reuses them | **Retired**: the StripMotion template, Kit `STRIP_*` and `Kit.Light.Strip`, Plan `ECLIPSE_STRIP_PITCH`, `ECLIPSE_STRIP_X`, `ECLIPSE_STRIP_Y` and `CLUB_STRIPS_EXTRA`. b2 re-owned the Plan values derived from the strip pitch (the line arrays' and VIP speakers' positions) under the rig grid `CLUB_RIG_GRID` with identical exported numbers, so nothing moved | Current; supersedes F14's white strips overhead in ECLIPSE (overhead now: the halo, the corona, the heads, the strobes and the lasers) and F15's "strips only" |
| 14h | The corona build (14c–14e) | — | `Plan.CORONA` (195, 170, 19, 36) and `CORONA_LIGHTS` (every 45°); `Club.corona` shares the halo's sag-limited cutter (148 pieces, worst sag 0.0093); 8 hidden carriers (CanQuery false) with `Kit.Light.Corona`, shadowed; `CORONA_GLOW` 0.4. Build 13400 / 263282296 (13,071 parts, 226 lights, 187 shadowed), commit dfbe97c | Current |
| 14i | The lasers never fired (the user, after the corona build); b2's Play check found the cause | — | The swell gate used the raw RmsLevel's range (`HALO_LEVEL_LO`/`HI` 0.07 / 0.38) on the twice-smoothed swell (max about 0.22), so it never opened; the knee test was true 89% of the time. A 10 Hz client log of one 227.9 s loop: the swell's p5 0.090, p25 0.131, p50 0.180, p75 0.192, p95 0.215, max 0.225; drops 1.88 a minute (`docs/detail-notes/5c1-tools/laser/`) | Finding |
| 14j | The laser burst rate (b2's table, below) | r 1.08, s 0.192: 3.8 a minute, 14% (b2's rec) / the others in the table | **r 1.05, s 0.180: about 5.1 a minute, on 23% of the time**, against rec. `HALO_LEVEL_LO`/`HI` 0.090 / 0.215 (the swell's p5..p95), so the halo and corona breathe over their full range; one club-wide burst signal: drops always, plus peaks (fast / slow ≥ `CLUB_BURST_RATIO` 1.05 while the swell's lift is over `CLUB_BURST_SWELL` 0.72, which is s 0.180 on that range), held `CLUB_BURST_HOLD` 2.5 s, then `CLUB_BURST_COOL` 4 s; used by the lasers and the head beams (17). Verified in Play: 5.5 bursts a minute, the signal on about 22%, beams visible about 40% with a 1.5 s fade (hence 17g); halo glow p5 0.41, median 0.85, p95 0.99 | Current |
| 14k | The VIP sweep (the director: restores item 13's requirement, no new decision) | — | `HEAD_VIP_HEADS` 2: the two heads nearest the VIP ledge in plan (Head_4, Head_7), each sweeping the part of the ledge within `HEAD_VIP_REACH` 0.9 of its Range (60, the SpotLight maximum): shares 0.687 and 0.207 (the north edge with the rail tables). 94% and 85% of their pools land on the ledge (W2: 77–83%) | Current |
| 15a | ECLIPSE's tables (the user: "Eclipse club tables should have a subtle dim table light - right now it's just pitch black") | — | Which tables (the user): **"bar tables, the couch tables on the north side"**, then **"yes include vip rail tables"**. Subtle and dim: a small pool on the top, the club kept dark | Amended by 15c |
| 15b | The fitting (b2's options, each with a test) | (A) a lit inlay line in the top (b2's rec) / (B) a cordless puck / (C) a light under the rim | **(B) the puck**, against rec: a small black puck with a violet band and a white diffuser, the light inside, replacing the unlit cordless lamps | Current |
| 15c | Shadows; scope | **No shadows (rec)**; the sunken lounge's tables only (rec) / all banquette tables | **No shadows (rec)**; **all banquette tables**, against rec: the high-tops and standing tops, the 2 coffee tables, the 2 VIP rail tables, every east-glass cocktail table and the alcove's | Current: 28 pucks (6 high-tops, 3 standing tops, 8 cocktail, 4 on the coffee tables, 7 on the VIP rail tables, one per stool: b2's call); 40 unshadowed lights |
| 15d | The puck's level (after captures `tablelight-B-1`, `-2`) | **Brighter, with a wider pool (rec)** | **As rec**: the whole top, glasses and hands, faces faintly, the floor dark. `PUCK_REACH` 7/8 of the light's height over the floor (an unshadowed light passes through the top); `TablePuck` PointLight 2.5 / 3.28; on low tables `TablePuckLow` 2.5 / 1.36 plus `TablePuckUp` (SpotLight up, 150°, Range 5.5, 1.5) | Current |
| 16 | Round forms in ECLIPSE (built in W2 with no recorded answer) | **Keep them round (rec)** / square them | **Kept round (rec)**: ECLIPSE's round high-tops, cocktail tables and stools echo the halo and corona ovals. **A second exception to README §8**, after UMBRA's (U1), for the club only; the rest of the building stays square | Current |
| 17a | ECLIPSE's room light (the user: "I want diffuse club lighting active with the music", two reference photos) | Cycling saturated colours incl. red and cyan (rec) / violet and deep blue only | **Violet and deep blue only**, against rec: one saturated colour fills the room at a time; the air glows, a few bright blooming sources, dancers as silhouettes | Current |
| 17b | Beams | **Beams on bursts (rec)** | **As rec**: the heads open into visible beams on bursts. Supersedes 6c for bursts | Amended by 17l |
| 17c | Haze | **Medium, local to ECLIPSE (rec)** | **As rec**; the Lighting service and its Atmosphere stay frozen | Amended by 17h, 17m–17o |
| 17d | Fixed white | **The halo, the corona and the table lights stay white (rec)** | **As rec**: a constant moon over a changing room | Current |
| 17e | The method (b2's design: no new lights; the 8 heads are the wash at rest, wide, short, dim, breathing, with two hot lenses walking the halo; on bursts they narrow and open visible Beams that fade above head height; one haze emitter over the pit) | **All as rec** | The blue approved: light rgb(24,64,255), lens Neon rgb(28,58,224) (`Kit.LightColorBlue`, `Palette.BlueLed`, `Finish.ClubBlue`); violet reuses the UV accent. The heads' sharp pools and the VIP sweep show only on bursts; every head takes the room's one colour, retiring 6a's alternating white/violet heads | Current |
| 17f | Colour changes | **Every 16 bars at most, a cut on each drop (rec)** | **As rec**: `WASH_PHRASE_MIN`/`MAX` 16 bars at `WASH_BPM` 120, a 2-bar crossfade, a cut on drops | Current |
| 17g | The lasers' fade | **0.75 s (rec)** | **As rec**: `LASER_FADE` = `MOTION_SMOOTH` / 2 = 0.75, so the beams show about 32% of the time instead of 40% at the same burst rate | Current |
| 17h | Haze extent (the user to b2 directly, watching the wash test: "The fog/mist is too high - it should encomapss the entire dance floor") | — | The haze fills the whole pit, from the pit floor to the halo's underside, rim to rim, the dancers inside it. Replaces "fades to near-black below head height" and the 10.5–13.5 band | Current, amended by 17n |
| 17i | The shafts' glow (the user to the director) | **Softened (rec)** | **As rec**: the outer glow fades, so the shafts read as soft cones with a brighter core; and (after f08) each shaft stops widening past `BEAM_CAP` 2 straight-down lengths and thins with length | Current |
| 17j | The lasers' colour (the user to the director) | **Follow the room's colour (rec)** | **As rec** | Superseded by 17p |
| 17k | The heads on a drop (the user to b2 directly: "When the head beams flash, they seem to immediately aim straight down like a bug") | A smooth sweep to the pit centre (b2's rec) / flash in place | **Flash in place**, against rec: the heads keep scanning and flash where they point; only the strobes flash straight down. Retires 6d's snap-down; under the Strobe cue the heads flash in place too | Current |
| 17l | How often the head beams show (the user to b2 directly: "Please make the headbeams fire more often - it looks like they don't for the majority of the time") | **On with the music (rec)** | **As rec**: soft shafts (`HEAD_BEAM_SOFT` 0.5) whenever the swell's lift is over `HEAD_BEAM_SWELL` 0.4 (72.7% of the loop), full on each burst, fading only in quiet stretches; the lasers stay burst-only. Amends "at rest: no beams" | Current |
| 17m | Haze strength (the user to the director) | **In between (rec)** | **As rec**: about 1.5 × the test's baseline (`HAZE_WASH_DENSITY` 0.0125, `HAZE_WASH_BRIGHTNESS` 2), plus 4 par SpotLights on the outer ring's cable points (`Plan.WASH_PARS`, `Kit.Light.ClubPar`, unshadowed), dimmer than the stronger test. CPU cost about +1.5 ms at most; GPU not measurable in Studio | Current |
| 17n | The haze's edge (the user: "Please make the haze diffuse more naturally past the dance floor, rather than seem to just stop") | — | Densest over the pit, thinning past the rim: `HAZE_RINGS` 2 rings `HAZE_SIZE` wide, each `HAZE_RING_FALL` 0.5 as dense and opaque | Current |
| 17o | Ambient mist (the user: "Add a subtle constant moving white haze/mist outside of the dance floor") | — | A thin white mist over the rest of ECLIPSE (not the pit, not the vestibule), steady, drifting, not following the music: `HAZE_MIST_DENSITY` 0.0015, `HAZE_MIST_T` 0.96, `HAZE_MIST_BRIGHTNESS` 0.5 | Current |
| 17p | The lasers' colours (the user: "Final club request: lasers should cycle between purple, white, blue", then "individual lasers can differ in color too", then after f09: "Sorry correction for laser: keep it as blue only") | — | **Blue only** (`Kit.LightColorBlue`, `ClubBlue` lenses) in every wash colour and every burst. Supersedes 17j, the cycle and the per-beam mix; 10b holds | Current |
| 17q | The burst's haze lift (after f03) | **Half (rec)** | **As rec**: `HAZE_WASH_BURST` 0.5 (×1.5 on a burst, not ×2), so the DJ's LED wall stays readable | Current |
| 17r | Approval (the user to the director: "Other than that, assume approved and build for deploy") | — | Every open 5c1 test item approved at its current values (the shaft cap and fade, `HAZE_WASH_BURST` 0.5, the haze edge, the mist, the retuned pucks, blue-only lasers); one sibling rebuild, the gate, the swap, the Play check, the zone captures, the record step, the commit. The last scope change for 5c1 | Done |
| 5c1-a | ECLIPSE plan (BA2's §5 list, verified by the director: columns 1611 / 0, drink rings 218 / 0, walkability 102 / 102 and 111 / 111) | — | **Accepted by the director**; the crops went to the user | Current |
| 5c1-b | The club door's finish (BA2's §5) | **ClubDoor = Black (rec)** | **Yes (rec)**: the user's yes for that Finish change | Current |
| 5c1-c | Commits (to BA2 directly) | Commit and push automatically | **"Yes confirmed"** | Current (the standing order, BUILDER.md) |
| 5c1-d | Module pushes (the user to the director, 2026-10-28: "install rojo") | — | Rojo 7.7.1 and its plugin installed; BA2 set up `default.project.json` after W2 (proved offline with `rojo build`), and the first connect ran with the user's yes. Modules are pushed by Rojo, never retyped | Current |
| 5c1-e | Snapshot gates (the user, 2026-10-28: a whole snapshot's text export is wasteful) | — | **Count and checksum computed in Studio**, any diff done in Studio; `studio/snapshots/building.txt` is not regenerated in 5c1 (phase 5s replaces the text files with per-model checksum tables) | Current |
| 5c1-f | W3's prototype | A transient model in Workspace | **Approved by the user**: `W3_Prototype` (one wave line and the rings) parented for the measurements and captures, then destroyed | Done |
| 5c1-g | The pause (the user: "Once the ring is in, we will stop and save.") | — | W3 swapped in, the record written, Rojo stopped, the WIP committed (d98d792) | Done |

Laser burst options (14j), from b2's simulation of the burst rule on the logged loop (drops always
fire; a peak holds 2.5 s, cooldown 4 s; r is the fast / slow ratio, s the swell gate):

| Rule | Bursts a minute | Lasers on |
|---|---|---|
| Drops only | 1.8 | 6% |
| r 1.10 | 3.0 | |
| r 1.08, s 0.192 (b2's rec) | 3.8 | 14% |
| r 1.08, s 0.180 | 4.1 | |
| r 1.05, s 0.192 | 4.6 | |
| **r 1.05, s 0.180 (the user's pick)** | **5.1** | **23%** |

### Made while building (phase 5c1, reported to the director)

- **Plan, while laying out** (BA2's plan writer): no leaning ledge on the pit's south rail (the
  6.8 aisle to the VIP gap can't lose the depth); the west pit ledges stop half a primary route
  past the vestibule's corners, so the routes round the inner door keep 12.5; no ledge on the
  vestibule's outer east wall (it would cut the inner door ↔ pit route to 10.8); the north band's
  3 tops are standing tops with no stools, registered as the top alone; the east banquette
  between the DJ and C3 stays at y 190–206, out of C3's ring clearance; the west alcove fits 6
  long (2 seats) and blocks the bartender's south entry (the north entry still reaches "service
  bar (behind)"); the VIP east rail table ends at x 205, 6 from C2's ring; the line arrays hang
  about 5.7 in from the pit-corner sound points, and no sound point moved; the lower walk check's
  perimeter boundary applies only west of `INT_X` (east of it the tinted glass is the edge); the
  flush door's parked leaf is registered (`CLUB_DOOR_LEAF`, `DOOR_LEAF_T` = Kit's `LEAF_T`).
  New checks: the drink rings against the columns (218 pairs) and, with the corona, its clearance
  from every halo cable and line-array point.
- **A Club module and a ClubRig script**: the rig's and the club's constructors live in
  `Build/Club.luau`; ClubRig is its own client Script template beside ClubMuffle, cloned into the
  Rig model, which streams whole (`ModelStreamingMode` Atomic).
- **Kit.Light for the rig**: `ClubHead` SpotLight 3 / 60 / 20° with shadows (Range 60 is the
  engine's cap, so a head on the halo reaches the pit floor at any tilt and the VIP ledge's
  middle from the halo's south half); `ClubStrobe` SurfaceLight 4 / 20 down, no shadows;
  `ClubLedWall` 1 / 24, no shadows; `ClubDoorLeak` violet 1 / 6 / 120°, no shadows; `ClubPhoto`
  1 / 8, no shadows. Every light W2 added has no shadows.
- **Finishes** (no palette change beyond 6a and 10d): `ClubRigging` (Hood; W3 renamed it from
  ClubTruss), `ClubFixture`, `ClubMetal`, `ClubCable`, `ClubCone`, `ClubLens`, `ClubLine`,
  `ClubUv`, `ClubPlaque`, `ClubHalo` (Fin), `ClubSeat` (ClubLeather), `ClubPiping` (Hood),
  `ClubTrim` (Brass), `ClubTop` (PolishedBlack), `ClubSteel`, `ClubIce`, `ClubAcoustic`,
  `ClubMirror` (Water: a smoked mirror; a true silver mirror needs a new palette entry, the
  user's call), `ClubLoungeFloor`, `ClubThrow` (the cream Fabric, opaque), the lists
  `ClubBottles` and `Coats`. The service bar's foot rail is brass, as the ledges' rails.
- **The deck under the sunken lounge**: `Structure/MegaDeckBelow`'s north strip splits round
  `BodyUnderLounge`, the one shell change outside ECLIPSE's zone, traced.
- **Laser values** (10b): `LASER_HEAD_CLEAR` 1; `LASER_MIN_Z` = `VIP_RISE` + `COUNTER_Z` +
  `AVATAR_H` + `LASER_HEAD_CLEAR` = 11.1, the design floor; the emitters' beam origin on the lens
  face at plan z 13.35; pitch from `LASER_RISE` (2.60°, derived so every beam reaches the ceiling
  before the west wall's climbable tops) to 6°, upward only; each beam raycast every frame
  (characters and the lasers excluded) to its hit, at most `LASER_MAX_REACH` (the club box's
  diagonal). The gate samples every stud of every beam against the highest standable surface
  below it: worst margin 3.52 after W2, 3.50 after W3, over the DJ console. At level pitch it
  had failed by −2.15 over the service back-bar.
- **The rig's jitter** (seen in Play after W1): speed and spread followed a 0.15 s level, so the
  scan moved on every beat. Now they follow `move`, smoothed over `MOTION_SMOOTH` 1.5 s; a local
  dt clock drifts toward the server's over `CLOCK_RESYNC` 10 s; heads ease over `HEAD_EASE`
  0.25 s under the speed cap; a head takes the nearer of its two equivalent pan and tilt pairs,
  so a target passing underneath never whips the yoke; the drop detector's averages are 0.6 s and
  4 s.
- **Play-check fixes after W2**: no drop fired in 92 s of the real track (peaks 1.344, 1.222,
  1.166 against 1.6), so `DROP_RATIO` is 1.2 (fires on the two strong build-ups; W3 offered 1.3,
  the strongest only); the LED wall and console face were the brightest thing in the club, so
  `LED_BASE` 0.15 and `LED_PEAK` 0.5, rising only past `LED_KNEE` 0.6.
- **Head reach** (W3): a pit scan target beyond a head's Range comes in along the floor toward the
  point under it, so every pool lands. W3's VIP rule (the first in-range head and every
  `HEAD_VIP_EVERY`-th) left only the south head in range; 14k replaced it.
- **The halo's derived heights**: `HEAD_HANG` 2.4094 from the head's parts; `HALO_Z` =
  `CLUB_RIG_MIN_Z` + `HEAD_HANG` + `HALO_LIFT` (0.1, so the heads' lowest swing gates at 11.10
  without a float slip) = 13.5094; the line arrays' cabinets derived so their bumpers top out
  level with the halo's underside; 12 cables, the outer ones midway between the outer fixtures.
- **Without the waves** (14a): `HALO_CEIL_CLEAR` 0.3 under the corona's plane (a diffuser's
  thickness under the ceiling) replaces the wave clearance (the halo's top has 1.51; the halo didn't move). The halo glow's breathing
  moved from StripMotion to ClubRig: the level smoothed twice over `HALO_SWELL_TAU`, mapped over
  `HALO_LEVEL_LO`..`HI` (re-measured in 14i–14j as the swell's own p5..p95, 0.090–0.215) from
  `HALO_GLOW_MIN` to full; Off darkens it and Hold holds it full. ClubRig's PeakFall and Quiet come from
  `CLUB_PEAK_FALL` and `CLUB_QUIET`; `LED_DIM` holds its own 0.85.
- **The corona** (14c–14e): `Plan.CORONA` is derived from `DANCE` (centre (195, 170), semi-axes
  19 × 36, round the halo's 15 × 30); `Club.corona` cuts its 148 pieces with the halo's
  sag-limited cutter (`HALO_SAG` 0.01; worst sag 0.0093), each GLOW_W wide and DIFFUSER_T thick; 8 hidden carriers (CanQuery false) at `Plan.CORONA_LIGHTS` (every 45°)
  carry `Kit.Light.Corona`, a SurfaceLight facing down, Range 16, shadowed; it sits in the Rig
  model and breathes with the halo's glow at `CORONA_GLOW` 0.4 of it (set by the 14d test, from
  the ceiling options' camera b).
- **The burst signal** (14j): `LASER_KNEE` and `LASER_SWELL` are gone; ClubRig keeps one
  club-wide `burst` (drops, plus peaks by `CLUB_BURST_*`) for the lasers and the head beams. The
  burst rule is ported to Python in `docs/detail-notes/5c1-tools/laser/sim_burst.py` (5.09 a minute,
  on 0.233 of the logged loop).
- **The VIP rail glass passes light**: it casts no shadow (CastShadow false, Transparency 0.75), so
  a ray test of the VIP pools must exclude it; a raw ray test read 50% and 11% on the ledge
  against 94% and 85% with it excluded (14k).
- **The heads' smoothness**, one written definition (per-frame steps at about 120 fps; a reversal
  is two consecutive steps over 0.5° with opposite signs within 0.25 s): at most 0.82 of the
  speed cap; 20 reversals in 60 s.
- **Pucks** (15): `Club.tablePuck` (a black foot, a violet line, an opaque LedWhite diffuser
  holding the lights, a black cap; 4 parts) stands beside each tea light, `PUCK_SET` away from
  the guests (`Club.puckBeside`); `PUCK_R` = 2 × `TEALIGHT_R`, `PUCK_H` = `PUCK_R`. The three
  standing tops' cordless lamps are gone, and with them `Props.cordlessLamp`; `Kit.Detail.CORDLESS_H`
  is left with no user (Club.lectern uses the other CORDLESS_* values), to remove later.
- **The wash's build** (17): the heads' burst state is `ClubHead`; at rest ClubRig opens them to
  `WASH_ANGLE` 100°, `WASH_LEVEL` 0.5 and `WASH_RANGE` (the rig's lowest point to the pit floor,
  13), lenses at `WASH_LENS` 0.3 with two hot cores going round the halo every `WASH_CORE_TURN`
  16 s. Each lens carries two Beams (Core and Glow, additive, self-lit, built dark), ending
  `BEAM_HEAD_CLEAR` (AVATAR_H + LASER_HEAD_CLEAR) over the floor they aim at, so no shaft reaches
  eye level. The first Play test's beams pointed up: their attachments now take the light's own
  Face. The haze is `Club.hazeBox` boxes in the Rig's Wash model: the pit column (from half a puff
  over the pit floor to `HALO_Z`), 2 rings of 4 boxes, and 6 mist boxes over the rest of the club
  outside the vestibule; each box's rate is its density times its plan area. `WASH_BPM` 120 is the
  set's nominal tempo, not read from the music (its drops fall on multiples of about 16 s).
- **Console errors** for `rbxassetid://203785492` ("Asset type does not match"): in no property of
  86,635 instances or in any of 345 scripts; they first appear as the plugins load, after Rojo's
  widgets. Recorded as not ours (Studio or a plugin).
- **Rojo project design** (`docs/detail-notes/rojo-setup.md`): one node per mirror file (Build
  keeps `Build.luau` beside `Build/`), `$ignoreUnknownInstances` on every node, so Rojo never
  deletes an instance it doesn't map; `emitLegacyScripts` false with each Script's `RunContext`
  and `Disabled` stated; `servePlaceIds` limited to DALBIT; Workspace, the README and the
  building are never mapped. With StripMotion's node gone it maps 22 scripts (DalbitBuild 19,
  DalbitContext 3).
- **Left as found**: `facingSide` exists twice (Build's local, strict on −90; Fitout's export,
  mod 360); the cocktail and coffee tables are about 20 and 13 parts, under the 40–80 table
  target.
- **Totals at the phase commit (the "5c1: phase commit" commit)**: Building 13551 / 766342801, 13,178 parts,
  270 lights, 187 casting shadows.

## ECLIPSE life (2026-10-29, phase 6e)

Brief: `docs/prompts/11-eclipse-life.md`. The user's design came from an interview on 2026-10-29; "(rec)" marks the recommended option, **against rec** the user choosing otherwise.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 6e-1 | Club NPCs: present when, and how they move | Always present (rec) / arrive and leave | **Always present, no arrival or departure.** 12 dancers plus Hina cycle: dance 2–4 min in the pit, walk to a free seat, sit 1–2 min, back; each time a new random duration. About 2/3 dance at any moment; they come and go one at a time | Current |
| 6e-2 | Dance and sit durations | Dance 2–4 min, sit 1–2 min (rec) | **Dance 2–4 min, sit 1–2 min** (rec) | Current |
| 6e-3 | Seats the NPCs use | Any Seat in ECLIPSE incl. the VIP ledge (rec) / pit-side only | **Any `Seat` in the ECLIPSE zone, the VIP ledge included** (rec); a seat a player occupies is skipped | Current |
| 6e-4 | Looks | Reuse the approved NPC set, no twins | The user: "use as many characters keeping them unique (no twins)"; men "mix and match clothing from the male character set, but replace the plad with other clothes like black shirt or sweaters". **8 women** (Seoyeon, Yui, Mei, Jiwoo, Aoi, Xinyi, Haeun, Jiayi) **and 4 men** (Minjun, Sota, Wei, Dohyun); **Jiwoo without her headphones** and **Dohyun without headphones** (rec; headphones are the DJ's mark); **Wei** in Knit Sweater - Black (9240757332); **Dohyun** in Basic T-Shirt - Black (9118511264); the men's plaid replaced; Haruto and Haoran unused. Changed looks (Jiwoo, Wei, Dohyun) judged by a Sonnet subagent against the catalogue pictures | Current |
| 6e-5 | Hina's role and loops | DJ only, 3 loops (rec) / loops plus crowd reactions | **Hina is the DJ only, unchanged, at the console from this phase** (rec): 3 loops rotated plus occasional crowd reactions (a point, a wave), against rec of 3 loops only; the hands-up also plays on the club's drop signal. Player DJ control and Hina yielding come later | Current |
| 6e-6 | Dances | 8, a club mix (rec) | **8 keyframed moves, a club mix** (rec): 3 easy, 3 energetic, 2 showy; one **shared set** for NPCs and the player picker (rec); each NPC favours a few easy ones | Current |
| 6e-7 | Dance tempo | Locked to the beat (rec) / free | **Free tempo**, against rec | Current |
| 6e-8 | Animation assets | Built-in only (rec) / uploaded animations | **Uploaded animations, an exception to the built-in-only rule**, against rec, for the dances and Hina's loops (13 in all). The user: "You construct the animations and provide them as assets for me to upload": Claude constructs one `.rbxmx` KeyframeSequence per animation; the user uploads them from the account or group that owns DALBIT and returns the ids for Kit | Current |
| 6e-9 | Player dancing | Anywhere / ECLIPSE only (rec was anywhere) | **ECLIPSE only**, against rec. A dance button in the HUD opens a picker of the 8 moves and a speed slider 0.5×–2× (default 1×, steps of 0.1); moving or jumping stops the dance | Current |
| 6e-10 | Camera shake | Club-only, strongest in the pit (rec) | **Inside ECLIPSE only, not the vestibule** (rec): gentle across the club, strongest in the pit; a small pulse on each bass beat swelling with the music's level, and a bigger jolt on each drop (rec); starts subtle and the user tunes it live in Play (rec); applies while seated. The on/off switch is in the HUD (rec) and moves to phase 6's settings later | Current |
| 6e-11 | NPC physics | Pass-through (rec) / solid | **Solid**, against rec, but they hold their ground (rec): players can't shove them, a walked-into dancer shuffles aside a little, a blocked walker picks another seat after a few seconds | Superseded by 6e-18: dancers drift and players can push them |
| 6e-12 | Name tags | None (rec) | **No name tags** (rec) | Current |
| 6e-13 | Walk, idle, sit animations | Roblox defaults after a load test (rec) | **Roblox's default animations after a load test in Studio** (rec); keyframed fallbacks only if they fail to load | Current |
| 6e-14 | Schedule | Right after 5s, code first slot in (rec) | **Right after 5s, alongside 5c2, code first and slot in** (rec): code, keyframes and looks in the worktree (branch `6e-eclipse-life`); the phase takes the place between holds. The user: "expedite… up to 5 concurrent subagents… Just focus on ship" ("No extreme long duration playtests"), then allowed 3 more subagents. This session holds the place (the user's yes, 2026-10-29); play checks are short | Current |
| 6e-15 | Architecture (integrator's decisions) |  | Runtime scripts are not building geometry: Rojo maps them into `ServerScriptService.DalbitClub` (`ClubLife` Script, `ClubLooks` ModuleScript) and `ReplicatedStorage.DalbitClub` (`ClubShake`, `DanceHud`: Scripts with RunContext Client), not built by `Build.building`, so the Building snapshot is unchanged. Values live in `Kit.ClubLife`, geometry from `Plan`. `ReplicatedStorage.ClubLife` publishes the client values. `ClubRig` owns the club signal (client-local Rig attributes `Swell`, `Beat`, `Burst`, `Drop`). NPC animation is played on the server, except Hina's drop hands-up, played client-side. NPCs live in `Workspace.DalbitCrowd`. Names provisional until the integrator finalises | Current (integrator's) |
| 6e-16 | HUD look (the user: "Please ensure the dance UI matches the visual design language of the place, and Eclipse in particular") | — | ECLIPSE's own UI language: near-black glass, LED-white hairlines, violet for the active state only, round forms (an eclipse disc button, pill chips), the plaque's GothamMedium, "춤" over "DANCE"; colours from `Kit.Palette` (docs/detail-notes/6e-hud-design.md) | Current |
| 6e-17 | NPC height (the user: "The NPCs look a bit short", "Just make the NPCs 30% taller", then "Make them 20% taller from baseline") | — | **Every NPC scaled 1.2× whole** (`Kit.ClubLife.NpcScale`) | Current |
| 6e-18 | Dancers on the floor (the user: "The NPCs should walk a bit across the dance floor as they are dancing - permit player collision to slightly push them") | — | **Dancers drift** to a free spot 4–8 studs away every 6–14 s, still dancing and facing the DJ; **unanchored and pushable**, `NpcHeft` 3× their material density so a push moves them a little (2× moved one 3.8 studs under a sustained walk-in, 6× not at all); pushed off their spot they ease back after 1.5 s. Supersedes 6e-11's "hold their ground" | Current; the user judges the push in Play |
| 6e-19 | Camera shake strength (the user: "Make the baseline camera shake 25% stronger") | — | **ShakeAngle 0.4375°, ShakeMove 0.05** (the beat pulse 25% stronger); ShakeDrop 2, so a drop's jolt stays 0.875° at full | Current |
| 6e-20 | Dancing while walking (the user: "Player dancing should still work while walking - walking should not clear it out") | — | **Walking keeps the dance playing**; Stop, a jump, leaving the club or respawning stops it | Current |
| 6e-21 | The middle dot (the user: "Please remove "·" from everywhere in the game, and document to not add it ever again") | — | **No "·" anywhere in the game**: the wordmark is "달빛 DALBIT" (code, README, the two live signs); the rule is in README §15 and HANDOFF | Current; binding |
| 6e-22 | Animation upload | — | The user uploaded the 13 animations (ids in `Kit.ClubLife.Anim`); all 13 load in DALBIT (group-owned, group 802018614) with their lengths | Current |
| 6e-23 | Shake strength and control (the user: "increase overall camera shake by 15%, and add a slider for camera shake strength multipler to replace ON OFF switch") | — | **ShakeAngle 0.503°, ShakeMove 0.0575** (the whole shake 15% stronger, drops included); the HUD's on/off switch is replaced by a **SHAKE slider, 0× to 2× in 0.1 steps, default 1×** (0× = off), on the player attribute `ClubShakeScale`. Supersedes 6e-19's values | Current |
| 6e-24 | Random dancing (the user: "Add a button "DANCE" which randomly cycles through") | — | A full-width **DANCE** chip above STOP plays a random uploaded move and switches to another every 8–20 s (the NPCs' `MoveChange`), at the speed slider's value; a picked move, STOP, DANCE again, a jump, leaving the club or respawning ends it | Current |
| 6e-25 | HUD spacing (the user: "Apply modern website margin/padding to the UI. It looks crampt, slider controls going past the edge, too much row spacing") | — | An 8-px grid (4-px fine steps): 20 padding inside the panel, 16 between sections, 8 between chips and rows; chips sized from the longest name plus 12 each side, one line, 14-px type; slider tracks inset by the knob's radius so the knob never overhangs; the panel's height follows its content (`Kit.ClubLife.Client` spacing keys) | Current |
| 6e-26 | Code review corrections (the user asked for a review, then "make corrections as needed") | — | The integrator's: the HUD reads the dance list (`Client.Dances`) and the house font (`Kit.Detail.SIGN_FONT`, now shared by the wordmark, the plaque and the photo wall) from Kit; the spectrum ceiling is `SpectrumTopHz`; DriftReach derives from SpotSpacing; derived numbers dropped from Kit comments; a blocked walker switches target sooner (BlockedTime 2.5, Replans 1); FaceJitter 20°; a player's dance stops when they sit. Recorded as built: `ClubMin`/`ClubMax` include the vestibule and `VestibuleMin`/`VestibuleMax` are subtracted (the brief said the box excludes it); `PitRadii` covers the pit's step; walkers step round players; the WalkTimeout reset is the last resort (superseded by 6a-27: no walk timeout or Replans; only a stuck walker is reset); `ServerStorage.DalbitAnims` holds the KeyframeSequences | Current |
| 6e-27 | The STOP chip (the user: "STOP button is redundant - remove it, as the other buttons are already toggle state buttons") | — | **No STOP chip**: every chip toggles (tapping the playing move, or DANCE in random mode, stops it). Supersedes the STOP in 6e-20 and 6e-24 | Current |
| 6e-28 | Dancing through jumps (the user: "Jumping should not clear dance. Player should continue to dance on the selected option even after jumping. No playtest required.") | — | **A jump keeps the dance playing**; sitting, leaving the club, respawning or tapping the playing chip stops it. Supersedes the jump stop in 6e-20 and 6e-27. Not playtested (the user's choice) | Current |

## Structural lock (2026-10-28 to 2026-10-30, phase 5s builder session b1)

Brief `docs/prompts/09-structural-lock.md`; record `docs/structural-lock-notes.md`.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5s-1 | The lock (the user, 2026-10-28: "build lock structural core components like buildings so they cannot be accidently moved") | — | All as recommended: **right after 5c1, before 5c2**; scope **the shell and the context** (furniture, props, lights and moving pieces stay selectable); **built in at build time** by the Kit, with a gate that fails on an unlocked or unanchored structural part | Current |
| 5s-2 | Snapshots (the user: "this process to snapshot literally the entire inventory during building is wasteful") | Checksums, diff in Studio (rec) | **Checksums per model computed in Studio, the diff done in Studio** (rec); the repo keeps `.sums` tables, not the text (`building.txt`, `context.txt`, `vertical-slice.txt` and `vertical-slice-gate-a.txt` removed: no gate used the last) | Current; replaces 5c1-e |
| 5s-3 | What is structural (item 1) | b1's proposal (rec) | **The fixed architecture people walk on, lean on or look through** (rec); not structural: anything that opens or moves, gives light or sound, or stands on the floor as furniture, fittings or props. Locked: balustrades and glass guards, the DJ plinth, the pit steps, PortalEndInvisibleWall, the fixed lift doors, the kitchen CounterWall and BackUpstand, the HWA coves, UMBRA's bulkhead, coffers and pilasters, the water channels. Unlocked: built-in bar counters and back-bars, the host desk, planters and trees, the private-room screens, the CoreWordmark. Per part: `Kit.structural(target)` sets the `Structural` attribute and `Locked`, and asserts `Anchored` | Current |
| 5s-4 | Item 1 follow-up (2026-10-29) | — | All as recommended: the FireDoor locked (cladding); the main-floor DJ Plinth locked, its console and speakers unlocked; each CoveGlow locked with its cove; the parked portal glass panels locked with the glass | Current |
| 5s-5 | Row granularity (item 8) | (a) Folder nesting, zone and Props separate (rec) / (b) zone and Props merged / (c) by ModelStreamingMode | **(a)** (rec): `Snapshot.rows(root, modelRows)`; Building `false` (a row per system, zone and Props folder), Context `true` (a row per tower, `OwnTower`, `Taxis`) | Current |
| 5s-6 | The ECLIPSE cases (2026-10-30) | — | Locked (rec): DancePit (steps, floor, rim risers, rim rail), SunkenLounge, VipLedge (its rail strips unlocked), the ECLIPSE DjPlatform Plinth only, the VipRestroomDoor whole (a door that never opens, like the FireDoor). **PitNosings and LoungeNosings locked with the steps**, against rec (unlocked as lit parts). Unlocked (rec): Mirrors, AcousticPanels, the leaning ledges and the column drink rings. No 6e cases: its runtime sits outside the Building | Current |
| 5s-7 | Who decides lock cases (the user: "Please stop also asking for roblox part lock, that's trivial") | — | **The builder classifies new lock cases by the 5s-3 rule** and records them here, without asking | Current |

## 5c2: HWA lower and UMBRA detail (2026-10-30, b1)

Brief `docs/prompts/08-detail-refinement.md` (items 18 to 21 and 24); design
`docs/detail-notes/5c2-layout/build-design.md` (with `layout.md` and `furniture-design.md` beside it). The user's
answers came through the director; "(rec)" marks b1's recommendation, **against rec** the user choosing otherwise.
Rows 5c2-1 to 5c2-7 record the user's answers that 5c2 built, 5c2-8 an agreement with b2, and the rest b1's calls
under the brief's standing yes. The commits are `326187a~3..40de017` on main.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5c2-1 | Item 18, the layout (the user, 2026-10-29) | b1's proposals on `5c2-layout` | The communal counter: stools 4 apart (`COMMUNAL_STOOL_PITCH`), the counter to x 128, 21 a side (rec). The bar lounge: 7 compact groups (`LOUNGE_GROUPS`) with the full reading nook by the UMBRA door (rec). North room 4: a second 4-top east of B3 with its own screen gap (rec). The west rooms: two 4-tops each, turned along the room (rec; see 5c2-8 for room 1 and 5c2-6 for room 2). Walkways: **point targets only**, against rec (no keep-clear lane check). The open floor: two 4-tops with hoods on rods at (102, 26) and (137, 150) (rec). UMBRA's sofa cluster: the armchairs at the sofa's ends, 0.10 clear, seats unchanged (rec) | Current |
| 5c2-2 | Item 19, round 3 (the user, all rec) | — | UMBRA's ceiling between the coffers **Lacquer with a Gold reveal line** (a Kit.Finish change, approved). A new **CognacLeather** Palette entry for the nook's armchairs and a new small, dim **ExitGreen** Neon entry for the exit signs, the one exception to README §7's no painted accents (both approved in principle, values b1's). **One shared client motion script** (fire flicker, fans, plant sway, stone-pot steam; values in Kit) that 5c3 extends; ClubRig stays separate. The director: Finish entries that only name existing Palette colours are reported, not asked; the louvres go in the duct over the trench; `Club.beerTower` stays in Club; lock cases are settled at the build under the 5s rule | Current |
| 5c2-3 | Item 20, UMBRA extras (the user, all rec) | — | UMBRA keeps its seats. The baby grand in the foyer inside the HWA bookcase door, outside its swing; the library wall with its rolling ladder on the west wall from the parked leaf to the partition, 1.5 deep, the spine kept at 12; the fireplace set into the library's middle with a raised hearth; the humidor on the partition by the back-bar, outside the speak door's swing. b1's placements (the card table on cluster 1, the gramophone, 4 wicker fans, the salon art, the HWA extras) stand | Current |
| 5c2-4 | Item 21.1, the communal duct | Keep F19's nothing overhead (rec) / a shallow duct | **A shallow duct over the trench**, against rec, with the louvres and all 7 trench downlights in its underside, as shallow as the design allows. It amends F19. Built: `HWA_DUCT` (x 46 to 126) with its underside at `Kit.Detail.HWA_DUCT_UNDER` (15.2, `Z_LOWER_CEIL - DUCT_HANG - DUCT_H`), `DUCT_H` 0.3 (a louvre's 0.25 plus a 0.05 skin), hangers standing on collars, 6 louvres (`HWA_LOUVRES`) | Current |
| 5c2-5 | Item 21.2, the onggi glaze | A Finish from existing colours (rec) | **As rec**: Finish `Onggi` = Walnut's colour in the Ceramic's SmoothPlastic | Current |
| 5c2-6 | Item 21.3 and 21.4, floor seating (A16) | Drop A16 (rec) / a platform | **A raised platform**, against rec, in west room 2 (`WEST_PLATFORM_ROOM` 1): one riser high on the back and far walls, a soban at `SOBAN_Z` 1.4 above it, 4 floor cushions; the room's first table stays. **The soban gets a grill** (rec): set into its top, with a hood on a rod from the ceiling, its hood and ember lights and the seating response. The whole soban group is one model, so sitting on a cushion lowers its hood | Current |
| 5c2-7 | Item 24, the HWA inlay (the user, 2026-10-30: "It should read in the direction for people coming down the staircase") | — | **The lettering turned to read upright to guests coming down the stair** and off its foot (the label's Rotation 90, aa090ac); `Lower/HwaExtras` rebuilt live with identical rows; a Play capture shows "화 HWA" upright from the stair. Any other floor zone-name inlay reads upright along the main direction people arrive from | Current; binding for 5c3's inlays |
| 5c2-8 | West room 1 and the 5c3 restroom pair (brief 08 item 23.1a, agreed with b2) | — | **West room 1 is left unfurnished for 5c3's lower restroom pair**: `WEST_RESTROOM_ROOM` = 0 (0-based into `WEST_ROOMS`), its `WEST_ROOM_TABLES` entry empty; its walk targets, ceiling services, coat rack, sideboard, byeongpung and art dropped, and its screen front not registered in the walk grid (a18d981). The build skips its screen front and leaf and all its furniture; the shell walls, the floor, its cove, the front line at x 36 and the A1 pocket's shelves stay: an empty room with an open front. `export_luau.py` exports empty tuples as `{}`, nested and top-level (75585aa) | Current; 5c3 (b2) builds the restrooms there |
| 5c2-9 | How the build ran | — | b1 split design steps 1 to 13 among worktree agents run in parallel (steps 1–2, 3–4, 5–6, 7–9, 10, 11, 12, 13), each on its own branch. A worktree agent can't run git on the main checkout, so **b1 merged their branches into main** (fast-forward) and Rojo synced each merge; b1 checked each merged step's rows and ran step 14, the swap and the gates | Current |
| 5c2-10 | Lock cases (the 5s-7 rule, b1's call) | — | **Locked:** the floor-seating platform's deck, risers, nosings and kick (raised floor, like the VIP ledge); the communal duct, its hangers and louvres (fixed ceiling services; item 21 confirms); the fireplace's hearth, surround, back panel and mantel (6 parts; built into the library wall, the hearth is floor); the E6 inlay (its chunk, 49 parts; floor); the room trims (panelling, skirting and crown in N1–N4 and W2–W4), the column cladding (A1, A2, A3, B1, B3, B2) and the thresholds, the UMBRA door's included (wall cladding, part of the column, floor); the I6 ceiling services (170 parts; fixed to the ceiling face); UMBRA's gold coffer reveals (112, in the Ceiling chunk; ceiling, like the coffers); the I10 sills (5) and blind pocket fascias (2) (glazing frame). **Unlocked:** the soban, cushions and the byeongpung on the platform; the fire's embers, logs and light; the downlights' rings and diffusers (130 parts); the glass-bar door pulls, exit signs and staff sign; the blinds, fans, library and ladder, humidor, piano, lamps, art, shelf glow and lever; every piece of furniture, fitting and prop. Building **4,200 structural**; Context 8,794, unchanged; the locks gate passes on both | Current |
| 5c2-11 | New Finish roles (reported, not asked: each names existing Palette entries) | — | HwaSeat (CharcoalWool), HwaPiping (Hood), HwaTrim (Brass), HwaJoinery (Oak), HwaTop (BlackStone), HwaThrow and UmbraThrow (the cream Fabric, opaque), HwaMirror and UmbraMirror (Water), SaltBrick (Pork), UmbraPiping (Gold), NookLeather (CognacLeather), ExitSign (ExitGreen), Onggi (5c2-5); and two the build added: **BarIce** (the Crystal colour, opaque: the glass bar's ice) and **UmbraWicker** (the Oak colour in Fabric: the fans' blades). **UmbraCeiling = Lacquer** (5c2-2's approval) | Current |
| 5c2-12 | New Palette entries (5c2-2, the user's item 7e for the wool) | Starting values (design §2.5) | **Kept at their starting values**: CharcoalWool Fabric 62,60,58; CognacLeather Leather 92,58,38; ExitGreen Neon 40,160,90. Step 14 ran on the live Building in Play captures after the swap instead of a test model, and nothing read wrong. The Kit.Light entries HwaDown, HwaWalkDown, PictureLight and Fireplace stay at the design's starting values too | Current; the user sees them at the end review |
| 5c2-13 | UMBRA's sconces | — | **Six of the nine sconces dropped** where the library and the humidor cover the wall (no sconce behind shelving); 3 stay. The card table keeps its fringe lamp only. UMBRA's lights 43 (37 shadowed) to 41 (33) | Current |
| 5c2-14 | Smaller calls (b1) | — | Back-bar mirrors in **one level** (`MIRROR_LEVELS` 1: three levels by five bays would be 75 parts on the glass bar). The duct's **joints midway between each louvre and the next downlight**, so no collar crosses a louvre (2c9b4bb). The **skirting stands proud of the panelling**: `SKIRTING_D` from `PANELLING_D + RECESS` (48c4644; `THRESHOLD_W` dropped, unread). The **bar-lounge wall stays unpanelled** (R9; ECLIPSE's door face is there). HWA's planter boxes stand their lip's recess in from the registered square, so lips meet flush and stay off the walls (2837fd5) | Current |

### Made while building (phase 5c2, reported to the director)

- **Rooms and the open floor** (steps 3–4): chair wear HwaPiping; the art canvases and byeongpung panels
  Upholstery (opaque cream), their frames ScreenFrame walnut; the north rooms' art on the west wall. The platform:
  an Oak deck, RoomWall risers, HwaTrim nosings, a HwaPiping kick; the soban walnut with a brass inlay and a
  stainless well; the cushions' tassels HwaTrim; the soban's hood hangs on a rod. New Kit.Detail `SIDEBOARD_H`,
  `ROOM_ART_W`, `ROOM_ART_H`, `ROOM_ART_Z`; `Fitout.sobanGeometry` and `Furniture.seatResponse` factored out.
  Rooms ran above the estimate (kumiko: N4's front 119 parts; byeongpung 30 against 15).
- **Communal and the glass bar** (steps 5–6): the communal stools without stretchers; the shared spread alternates
  banchan and sauces with an ssam basket per gap; the counter top split by `TOP_EDGE_IN` with a brass line along
  each long face; tasting flights of 4 ceramic cups (opaque); no glass washer (its tumblers would be transparent
  behind Glass). Communal ran +1,955 lines against about 1,950 estimated, the bar +602 against about 520 (under-bar
  props).
- **Bar lounge, nook and extras** (steps 7–9): the nook's rug a 12 x 22 rectangle over `NOOK_RUG`; its side table
  `NOOK_SIDE_HALF` 1.4; the cases 7 high; the shelving from the floor to `DOOR_H` with bare top boards; the bench's
  back `LOUNGE_SOFA_H`; leak lines at both jambs of the UMBRA door; the salt bricks in the zone, the cuts in Props;
  `HWA_TREE_H` derived to stay under the landing's soffit. The club lounge chair is 24 parts (the design said
  about 40).
- **HwaDetail** (step 10): panel fields continue above the pieces standing against them; the byeongpung keeps a
  trim gap of about 0.06 (it is freestanding); the skirting runs behind the legged sideboards; the flush door's
  threshold filled; the staff-only sign one plate; the exit signs read "비상구 EXIT" in cream.
  `Fitout.screenLeaves` and `Facade.parkedPanels` factored out, output unchanged.
- **UMBRA** (step 11): booths keep a plinth without an LED line (design); the art canvases cycle Upholstery,
  TealVelvet, Walnut and Lacquer; the humidor `DOOR_H` tall; menus on the booth tables only; the mantel's overhang
  overlaps the library's end uprights (no coplanar faces); the sofa to armchair gap built 0.21 (at least 0.10).
  The bookcase hint: a ShelfGlow and a Lever book (attribute `Opens` = `Bookcase_Hwa`) on the HWA leaf.
- **Ceiling** (step 13): 26 hidden downlights (16 HwaDown over the seating, the 7 over the trench flush in the
  duct's underside; 10 HwaWalkDown) and the I6 services: 300 parts, 26 lights, 16 shadowed. No overlaps near the
  ceiling; the tightest gap 1.06, to a cove lip. `Kit.Detail.SERVICE_RIM` = `DOWNLIGHT_RING`; `Fitout.ceilingService`
  new.
- **Motion** (step 12): `Build/Ambient.client.luau`, cloned by `Build.motion(root)` last in `Build.building`; its
  values are attributes on the script, read live, so they can be tuned in Play. The main floor's portal and lounge
  trees don't sway (`spec.sway` off): 5c3's call.
- **Plan**: extra exports `HWA_HOOD_RODS` and `HWA_CEILING_CLEAR` (the overhead check's only users); no
  `HWA_PANEL_D` (the panelling's depth is `Kit.Detail.PANELLING_D`). Constructor signatures that differ from the
  design: `louvre(m, r, z, f)` a horizontal panel; `duct` takes a ceiling height and `opts.holes`; `fireplace`
  `opts.depth` and `opts.hearth`; `piano` builds its bench; `vitrine` returns its inside layout; `soban` returns
  its table geometry.
- **The swap**: `Building_Kit` built from main 9c3c04e: 27,364 parts, 312 lights (212 shadowed), 0 unanchored,
  Ambient enabled. Its rows equal the live Building's in 27 rows (Main, EastWing, Portal, Structure, Core, Stair,
  Envelope, Lighting, Spawn, Lower/Eclipse and its Props, Lower/HwaCoves, Lower/GlassBar); `Lower` changed only in
  the CeilingUmbra skin (Charcoal Concrete to Lacquer SmoothPlastic), `Sound` by the two new lounge groups'
  emitters, and the 5c2 zones. The old Building went to `ServerStorage.Building_Pre5c2`. Live gates: locks
  4,200 of 4,200; Context 8,794; the context rows equal `context.sums`; the slice 487 / 393438148 equals its sums;
  the Building **27785 / 107815809** (`building.sums`, 40de017). Dalbit plus the context: 36,294 of 80,000 parts.
  After Play the rows and locks were unchanged; the backups `Building_Pre5c2` and `DalbitBuild_Pre5c2` are
  deleted.
- **Clearances gate** (`studio/gates/clearances.luau`, 100 lines): every line within 0.05 of plan or at a
  documented glass offset. Two probes updated (aa090ac): no screen door at the restroom room, and the UMBRA inside
  target's lane ends at the piano (plan 33 - 17.7 = 15.3, built 16.10). The lower ceiling probe meets a ceiling
  detector at 15.88 (the services hang below the ceiling).
- **Walkability in Play** (doors held open): 271 targets (102 main, 169 lower), 13 NoPath. 6 are the main floor's
  accepted G1-class navmesh limits. 2 are the ECLIPSE high-top stools' targets at (156, 113), which pass at radius
  2; ECLIPSE's rows are unchanged byte for byte, and 5c1 ran no walk test, so this is a first finding, not a 5c2
  change. 5 are west room 3's targets at radius 3, which pass at radius 2; an avatar walks into the room (world X 32.5,
  Z -150). It is the navmesh class of G4-2: the 8-wide gap between the room's tables, where room 4's
  identical gap passes. **For the director and the user to accept**, not accepted.
- **Seat response**: `GrillTable_39_220`'s hood 8.40, seated 7.60, back to 8.40. Its HoodLight equals pre-5c2's
  (Left face, Brightness 3, Range 16, Angle 60, shadows).
- **Bookcase_Hwa**: with `HoldOpen` off the leaf closes, and its Lever and ShelfGlow move with it (0.000 off their
  places relative to the leaf).
- **Ambient on the client only**: the fans turn, the UMBRA trees sway (0.55 degrees sampled), the fire flickers
  (1.20 to 0.98), steam runs on 10 of the 13 stone pots within its Range; in the server view nothing moves. The
  steam uses the default texture, for the user to judge.
- **Console**: only the known `rbxassetid://203785492` lines (Studio or a plugin, README §19).

### Open for the user (5c2)

- **The private rooms read very dark** in the Play captures (north room 1: its hood light only). The HoodLight
  equals pre-5c2's and the rooms have no downlights by design (item 5's downlights light the open floor), so more
  light there is a Lighting or `Kit.Light` change that needs the user's yes.
- **The steam's texture**: the dolsot steam uses the default ParticleEmitter texture.
- **The pale floor joints** (the deferred nit, `docs/patches/lower-floor-underlay.md`): the bright thin line on the
  lower floor in front of north room 1's screen front, seen in the 5c2 captures, is taken as one of them.
- **The walk results** above: west room 3 at radius 3 and the ECLIPSE high-top stools at radius 2.

## Joints and trim alignment (2026-10-30, phase 5j builder session b2)

Brief `docs/prompts/12-joints.md`; survey `docs/detail-notes/5j/survey.md` (its G, L and O numbers below). The user
set the rule; every other row is b2's call under the standing yes in scope (BUILDER.md "Process rules"). Built on
branches `5j` and `5j-shell` (88f3bef to dda3157), proved by the offline tests in `studio/gates/tests/`, merged into
main at 2ce932a and swapped into the place (46f6ec9, 5j-16). The gate's refinement and the remaining fixes run at
5c3's place hold (README §19).

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5j-1 | The rule (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again") | — | **Linear members that meet build through the Kit joint helper and pass `studio/gates/joints.luau`**, run with the snapshot gates (README §17 item 10, BUILDER.md) | Current; binding |
| 5j-2 | The helper (brief §2 A) | One helper for every family | **`Kit.Joint.plan`** (pure: corner points and a section in, plain piece specs out) **and `Kit.run`** (builds them). Each member sized point to point; a right angle butted by default (the through member to the other's outer face, the other stopping on its inner face) or filled with a corner block; any other turn mitred with two wedges; an open end free, extended, abutting a through member (a wedge fills an angled T) or a **plumb cut** (`abut = 0` across up: a pitched member ending on the vertical line through its point, dd2bc58). Pure, so `joints_test.luau` runs it with the luau CLI; `Kit.run`'s conversion was checked in Studio on unparented parts in b1's between-writes window (survey, "Studio checks") | Current |
| 5j-3 | The gate (brief §2 B) | — | **`joints.luau`**: every visible block, cylinder and wedge under each root as a plain record; `Kit.Joint.audit` takes linear members (`JOINT_ASPECT` 4: bars and upright panels), groups them in families (one Material and Color, one kind, sections within `JOINT_SECTION` 1/4), pairs each end with family members within `JOINT_REACH` (`INT_WALL`) as an end, lap, corner or tee joint, and flags any gap, out-of-plane or out-of-height offset over `JOINT_TOL` (`SEAM_W` / 10) that no other part fills. Accepted exceptions go in its `EXEMPT` list, each with a row here (none yet); it names the first 20 offenders, worst first | Current |
| 5j-4 | Short members (the ECLIPSE fixes, 288d4e3) | — | **A member shorter than `JOINT_REACH` pairs each end on its own**: its far end no longer joins its near end's joints, which gave false corner and lap offenders on ECLIPSE's 1-stud first glass bay. `joints_test` covers it | Current |
| 5j-5 | The tee rule (7f830f2) | Every run-on a corner / a run-on to another part a T | **A run-on is a tee only when its end runs on past the other member's outer face to another part** (a facade wing line's sill running on past its first mullion to the portal glass it ends on: designed). A run-on whose end is free stays a corner, and its poke flags it, so a stub in the air still fails | Current |
| 5j-6 | The flights' guards at the landing (G1; dda3157) | — | The sloped guards met the landing's guards 0.67 out of height, their square ends leaning. **Every sloped guard ends on plumb cuts; the outer guards meet the landing's band at `GUARD_JOINT_W` = `LANDING_Y` (62) and `GUARD_JOINT_E` = `LANDING_Y` + `STAIR_TREAD` (65)**, where each flight's nosing line reaches the landing, so the two share their top and bottom there; **the landing's band hangs one riser below the landing's underside**, as the flights' guards below their soffit. Headroom under it 8 against `AVATAR_H` 5.5. `render_plan.py` exports both points; both plan checks unchanged; the stair's offline offenders 2 to 0 | Current |
| 5j-7 | The east inner T (G1) | — | **Flush**: the east inner guard starts with a level piece of the landing's band, `EastFlightInnerLanding`, from its slot guard to `GUARD_JOINT_E`, its top level with the slot guard's | Current |
| 5j-8 | The west inner T (G1) | Flush / keep the step | **The 0.667 step is kept**: the west flight's nosing at `LANDING_N` stands above the landing, so a flush joint with the west slot guard would leave an unguarded pocket. README §19 | Current; accepted |
| 5j-9 | The void balustrade (G2, G4) | — | **One run through its corners**: shoe and glass on one centre line from `Stair.voidRailPoints` through `Facade.balustradeRun`; the west inner guard ends at the slab edge and a level piece of its band carries it on to the north glass, tops flush | Current |
| 5j-10 | The facade corners (G8) | — | **A square `MULLION_D` post at each plate corner, owned by the west or east line** (`postA0` / `postA1`); the meeting line leaves its corner mullion out and stops its glass, sill and head on the post (`Facade.bayRuns`, pure; `facadeBays` builds it) | Current |
| 5j-11 | The fins (G9) | — | **Each fin seated on its mullion's outer face as a member plus a wedge** (`Kit.run`, its start abutting the mullion). At `FIN_ANGLE` the root cut is 0.662 long on the 0.3 mullion, so it overhangs the mullion either side: no gap, no offender. The look is an end-review note (README §19) | Current; end review |
| 5j-12 | ECLIPSE's rails, strips and glass (G5–G7, L1, L2; 288d4e3) | — | The pit rim rails, the VIP rails and their LED strips build with `Kit.run` from `Club.pitRailLines` / `Club.vipRailLines` (butt corners, no corner pieces). **The glass bar's extents come from `Club.glassBarLines`** (`Kit.Joint.plan`): the north glass runs to the side glasses' outer faces, the sides stop on its inner face, the end mullions stand on the side lines' planes; `Facade.glassLine` still builds the three lines. `Club.glassLines` is one `Kit.run` per order on the north glass: each bay's sill line turns up its mullion and the next bay's butts against it | Current |
| 5j-13 | Who owns the balustrade specs (4e4caf3) | — | **`Facade.balustradeRun`** (with `balustradeRuns`, pure) is the one owner of the shoe and glass specs: the void balustrade and the pit and VIP rails build through it; `Club.balustradeRuns` folded in | Current |
| 5j-14 | Deferred to the place audit | — | The survey's smaller cases wait for the gate on the live Building, which decides each (fix in its constructor, or `EXEMPT` with a row here): the booths' `CapInlay` (O3), the HWA coves' glow at the corners and the south run's start at the bar glass (O7), UMBRA's two coffer spots (O5, a `render_plan.py` change if real), the deck edges' brass lines (O6), the ECLIPSE coffee tables' glow ring and brass band corners (L3), the sunken lounge sofas' back frames (O4: check the 5c1 intent first) | Open |
| 5j-15 | Proof offline | — | `joints_test` (the planner and the audit), `joints_shell_test` (the guards, the void balustrade and the facade bays: the survey's misfits before, 0 offenders after, footprints unchanged but at the joints, 89e9fc7) and `joints_club_test` (the ECLIPSE fixes, 0 after) | Current |
| 5j-16 | 5j in the place (46f6ec9) | — | The Building rebuilt from main with the joint fixes and swapped in: `building.sums` 27955 / 165926067, `vertical-slice.sums` 494 / 987864264 (the 7 fin wedges); locks pass, Building 4,370 of 4,370 structural, Context 8,794; headroom under the landing glass 8.00. **The joints gate on structural members: 496 to 483 offenders**, 5j's targets cleared. About 300 are raft slats 0.15 below their fascias, which 5c3's G2 rebuilds; the rest are false positives for the gate's refinement (scope by family, so the glass rails, dividers and LED strips are covered where they aren't structural; parallel members offset by more than their sections are no joint), `EXEMPT` candidates (door-leaf seams, the parked portal panels' frames, each to get a row here), `GlassNorth`'s head, mullion and sill at (144, 236) to look at, and 5j-14's cases | Open: the refinement and re-gate after 5c3's swap |
| 5j-17 | The gate's scope (5c3-gate, 6b382bb) | Structural only / every visible part | **`Kit.Joint.member`**: structural parts, every Glass and every Neon part (the glass rails, dividers and LED strips the user named, wherever built) and the trim families `Kit.Joint.TRIMS` names (BrassLine, CapRail, Nosing, FootRail, Skirting), never anything in a Props folder; every other part still fills gaps as a solid. Furniture has no marker of its own, so its glass and Neon stay in scope. On the full Building 6,309 offenders to about 640 | Current |
| 5j-18 | Members apart (6b382bb) | — | **Two members whose sections clear each other across the pair don't meet.** Parallel: two runs side by side (stacked panel rails, a duct's two sides, coffer reveals), never paired. Angled: the next course of a stack passing a corner (the deck bands either side of the brass line), skipped only when the end already meets a member in line, so an LED strip set off its partner past its own depth still fails. A 0.3 rail 0.3 or more out of line reads as two runs | Current |
| 5j-19 | Depth across (5c3-joints) | Exempt the raft slats by name / fix the raft / a rule | **An angled pair whose depths along their common normal differ by more than `JOINT_SECTION` is not one run turning: the shallower member dies into the deeper one's face.** The raft slats (0.7 deep) end on the fascia's inner face (1 tall) with their undersides flush at the raft's underside: the fascia rises 0.3 above them to hide the diffuser, and nothing steps where it shows; the gate had read their sorted sections as one family and the centre lines as 0.15 out (256). The same rule clears the duct collars against the louvre blades (0.05 against 0.25, 96; no `LouvreBlade` exempt needed), `GlassNorth`'s head and sill at (144, 236) against the portal line's pitch mullion 2.0 south (the head and sill end on the portal glass, another finish; 3) and ECLIPSE's champagne wall glow against its rail strip (1) | Current |
| 5j-20 | `EXEMPT`: door leaves (`%.%a*Door$`) | — | Lift, service-lift and fire-door leaves move, and a pair meets at a `SEAM_W` seam by design | Current |
| 5j-21 | `EXEMPT`: parked sliding panels' bottom rails (`%.Panel%u%d?FrameB$`) | The whole panel / its bottom rail | The panel stands `PANEL_OFFSET` off its glass line and its bottom rail passes the mullions' free feet. Only the bottom rail is exempt: the stiles, top rail and glass stay gated (5j-18 clears their crossings with the jambs and head) | Current |
| 5j-22 | `EXEMPT`: the LED walls' panels (`%.Led%a+%.Panel$`) | — | `Club.ledWall`'s screen is a grid of tiles `LED_GAP` apart, not a run | Current |
| 5j-23 | `EXEMPT`: floor tiles (`%.Tile$`, `%.Tile_<x>_<y>$`) | — | `Surfaces.tileField` sets each piece `JOINT` smaller than its cell (grout); a tile trimmed to a strip reads as a member | Current |
| 5j-24 | ECLIPSE coffee tables' under-glow (L3; 8) | — | **Fixed**: the four strips were each the base's side long, leaving every corner square open (0.10). `Fitout.loungeTable` builds the ring with `Kit.trimRect` round the base (S, E, N, W; the light on N): same four parts, corners closed | Current |
| 5j-25 | VIP booths' toe lines (4) | — | **Fixed**: a side seat's toe line stopped at its seat's end, 0.4 short of the back seat's line (its toe is `BASE_INSET` + `KICK_D` behind). `Fitout.booth` runs it on, under the back seat's frame, to end on the back seat's line (`BASE_INSET + KICK_D - CLUB_LINE`) | Current |
| 5j-26 | The decks' brass line corners (O6; 8) | — | **Fixed**: every edge's line ran its edge's full length, so the through edges' lines poked 0.1 past the butting lines in the groove. Each deck edge declares `corners` ("through" on south and north, "butt" on west and east, as its bands do); a through line stops on the other line's outer face (`RECESS - BRASS_LINE_D / 2` in), a butting line on the through line's inner face (`BRASS_LINE_D / 2` in). `Structure.megaDeck` (the slice) is unchanged | Current |
| 5j-27 | Accepted: ECLIPSE corona glow laps (14) | — | The corona's oval is chords in sag-limited pieces; neighbouring chords meet at the sag angle, which the gate reads as parallel laps 0.07 out. `ACCEPT` in `joints.luau` | Accepted |
| 5j-28 | Accepted: HWA west rooms' panel rails, gap 0.94 (20) | Merge narrow fields / accept | Each field's frame is one `Kit.trimFrame` (closed, joined by construction). A field between a sideboard's and a screen's tops too narrow for a slat stays bare (5c2 I2), so two frames stand 0.94 apart; the gate pairs their rails across it. `ACCEPT` | Accepted |
| 5j-29 | Accepted: the shade pockets against the corner mullions (8) | — | The pocket butts the north head's inner face; it touches the corner post only along an edge (sections apart by exactly their sum). `ACCEPT` | Accepted |
| 5j-30 | Accepted: facade glass against the portal and glass bar glass, height 0.10 (6) | — | The facade glass starts on the finished floor; the portal's and the glass bar's glass lines run down through the floor finish to the slab, 0.2 lower, so their centre lines differ by 0.1, all of it inside the floor. `ACCEPT` | Accepted |
| 5j-31 | Accepted: booths' cap rail laps (6) | Make the booth take its neighbours / accept | Booths set side by side each overhang their back's cap rail `CAP_OVER` over the shared line, so neighbours' rails overlap 0.16 along their length (also a coplanar overlap, 5j-39). A fix needs the booth to know its neighbours; left for UMBRA's and ECLIPSE's next pass. `ACCEPT` | Accepted; open |
| 5j-32 | Accepted: the communal duct's sides against its ends (4) | — | The end panel stands on the underside panel, the side runs past it to the bottom: 0.025 between centre lines, no gap (`DuctUnder` closes it). `ACCEPT` | Accepted |
| 5j-33 | Accepted: ECLIPSE lounge nosings against the glass lines' strips (4) | — | The lounge step's nosing and the glass line's strip 0.3 above it are two elements of one finish, not one run. `ACCEPT` | Accepted |
| 5j-34 | Accepted: UMBRA's coffer grid at its two spots (O5; 5) | — | 5j-14's O5: a `render_plan.py` change if it is to change; UMBRA's ceiling is the 5c3-27/28 session's area. `ACCEPT` | Accepted; open |
| 5j-35 | Accepted: UMBRA banquette panel glows (2) | — | Two backlit panels either side of the banquette's sections' gap (1.6), not one strip. `ACCEPT` | Accepted |
| 5j-36 | The coplanar check (the user's brief 08 item 26) | Every visible part / the joint scope | **`Kit.Joint.coplanar`**, reported by `joints.luau` as its own count and verdict: every visible block not `EXEMPT` (the user saw it on parts outside the joint scope: reveals, cladding, signs), each face against every other part's face with the same outward normal, in one plane within **`COPLANAR_TOL`** (= `JOINT_TOL`: a face nearer than the joints gate's largest step is one plane to the eye and the depth buffer) and overlapping by more than it both ways. A shared face buried in a solid (another part 1.5 `COPLANAR_TOL` out from it at the overlap's centre: past both faces and short of a part set `COPLANAR_SET` back, whose face a probe at 2 tol lands on exactly, where Studio's float32 decides it either way; found by the 5c3 place run, 61 such in Studio against 0 on the mock) can't flicker and is left out; one-finish overlaps are marked, as their flicker shows least. `ACCEPT_COPLANAR` takes accepted pairs. Faces either side of a working swing door's boundary are not compared (5j-41). Gridded, with long records and faces on a ladder of coarser grids (`levelGrid`, same comparisons and order): the whole gate about 2 s in the CLI on the Building and about 22 s on the 5o district (Studio has run about twice the CLI's speed). **On the mock: 3,343 open to 0**; 270 one-finish untextured pairs accepted by rule (5j-42) and 227 accepted by named rows (5j-44 to 5j-47) | Current |
| 5j-37 | The core door's pocket leaves (both floors; 18) | — | **Fixed**: the parked leaves' edges stood flush with the opening's reveals, brass flickering in the concrete. `Walls.door` "pocket" parks each leaf wholly in its pocket, its edge `SEAM_W` back from the reveal | Current |
| 5j-38 | Through-tenon wedges (900) | — | **Fixed**: each wedge was as tall as its tenon, so their tops and bottoms shared planes. The wedges (`Fitout`, `Furniture`'s three joinery sites) stand `COPLANAR_SET` inside the tenon's top and bottom | Current |
| 5j-39 | The coplanar overlaps left after 5j-37 and 5j-38 (3,343 on the mock) | Accept / fix | **Fixed or accepted by row, 0 open** (5j-40 to 5j-47); the core and both lobbies have none | Current |
| 5j-40 | One offset off a shared plane | One per piece / one source | **`COPLANAR_SET` = 2 `COPLANAR_TOL`**, the one offset: a decorative piece stands that far proud of or back from its host face, or one member of a meeting stops that far short. **`INLAY_STEP` is `COPLANAR_SET`** (it was 0.01, on the tolerance itself): every inlay, wear panel and table-top ring steps by it, which clears Seat\|Wear (284), the grill tops' TopBorder, TopField and TopInlay rings (384), CapInlay\|CapRail (31), the ledge and shelf inlays (12). `joints_test`'s base-Kit check lists `INLAY_STEP` as changed on purpose | Current |
| 5j-41 | Working swing doors (the UMBRA bookcase leaves) | Exempt by name / skip all door parts / the boundary | **No pairing and no face check across a working swing door's boundary**: one part inside a model (or a leaf part) carrying the DoorSwing attributes (`OpenYaw`), the other outside it. The door is built parked open, so pairings across its edge exist only in that state; pairs within one door are still judged, and door parts still fill gaps as solids. The gate gives each record its door; `joints_test` 8f | Current |
| 5j-42 | One-finish overlaps in untextured materials | Fix all / accept by rule | **Accepted by rule** for SmoothPlastic, Neon and Glass: drawn with no texture, two faces of one colour in one plane give the same pixel whichever wins. Textured materials map their texture per part, so one-finish faces there are fixed (5j-43) or accepted by row. 270 on the mock: the corona and halo glows, the champagne wall's dividers and shelves, the column rings' edges, the wall ledges' brackets, UMBRA's coffers, aprons, acoustic panels, welts and cap rails in SmoothPlastic | Current |
| 5j-43 | The coplanar fixes, by constructor | — | **Fixed with `COPLANAR_SET`**, no part added or removed: the Korean chair's crest pieces (every second one set inside its neighbours' top and bottom, 648) and its H stretcher ending on the side stretchers (432); `Furniture`'s cushion foot welt raised off the cushion's underside (Cushion\|Welt 231, BackPost\|Welt 192); the stools' back posts rising from inside the seat and their back welts thinned clear of the posts (BackPost with Cushion and BackWelt 384); ECLIPSE's halo bands (every second band set in, 122); `Furniture.wellTop`'s border and inlay standing back from the grill well under the field; the column rings' brass under the top (34); the grill tables' drawers under the cabinet top (24); the raft cut-outs' brass lines off the underside (40); the moving heads' and haze boxes' handle posts inside the handle (36) | Current |
| 5j-44 | Accepted: glazing members sharing their line's faces (82) | Move the facade / accept | The facade mullions through their sills (41) and heads (25), the lower facade's glass into its head, the glass bar's glass into its end mullion, the void balustrade's, pit rim rail's and VIP ledge rail's glass ending with their shoes: one finish of `Fin` metal or glass against metal, where moving either member moves the footprints `joints_shell_test` pins to 5j's proof (cc8efee). For the next facade pass. `ACCEPT_COPLANAR` | Accepted |
| 5j-45 | Accepted: undersides resting on the floor (24) | — | Seat toes, sabots and a lamp base with the rugs under them: down-facing faces on the floor, never seen. `ACCEPT_COPLANAR` | Accepted |
| 5j-46 | Accepted: room wall junctions (23) | — | The HWA west rooms' fronts over their side walls' ends (16) and HWA's ceiling edge on the perimeter walls' faces (7): walls from `render_plan.py`'s rooms; a fix changes the plan, so it waits for a plan pass. `ACCEPT_COPLANAR` | Accepted; open |
| 5j-47 | Accepted: furniture details (100) | — | Each a single-piece overlap of the design: trees' seeded foliage clumps (23), the living wall's seeded clumps (2), umbrella valances on their canopies (12), boosters' tenons and board against their chairs (13), booth corner welts (10), the champagne wall glow's end on a divider (8), hung coats (7), neighbouring sofas' welts against back frames (6) and arms (8), the speed rail's lip (3), the folding screens' frames (3), a monitor's foot, a VIP rail strip's end, a menu card prop, the platform nosing, a lamp collar (1 each). `ACCEPT_COPLANAR`, one named pair each | Accepted |
| 5j-48 | The 5c3 place run's coplanar overlaps (61 in Studio, 0 on the mock) | Accept / fix | **Fixed**: Studio's float32 positions put faces the mock reads as exactly 2 `COPLANAR_TOL` or exactly `COPLANAR_TOL` apart on either side of the test. The buried-face probe stands 1.5 tol out (5j-36: the stools' and sofas' welts, 54 and 8); `THRESHOLD_T` is `INLAY_STEP + COPLANAR_SET`, so the portal and wing thresholds' tops clear the inlay field's by `COPLANAR_SET` (4); the west flight's waist stands `COPLANAR_SET` in from its steps' sides, whose shared plane showed past the guard's corner wedge (1); the living wall's clumps accepted with the trees' (5j-47, 2). The gate's verdict in the place is the one that counts | Current |
| 5j-49 | Phase 5o's parts in the joints gate (b2's offline gate of b1's constructors, 2026-10-30) | Members / exempt | **Joints only, by name** (`EXEMPT` with `joints = true`; the coplanar check still compares their faces): the context towers' window figures (`Person`, Glass or Neon silhouettes, not runs) and the jeongja's roof tiles (`Giwa`, each course lapping the one below; b1: no giwa piece is a member). Accepted coplanar: seeded leaf clumps (`MapleLeaves`, `BambooLeaves`), as the trees' foliage (5j-47) | Current |
| 5j-50 | The district's markings and window heads in the joints gate (b2's offline District gate, 2026-10-30: 400 marking pairs, 1,504 head pairs) | Members / exempt / accept | **Road markings exempt from joint pairing only** (`Zebra`, `StopLine`, `LaneLine`, `CentreLine`: painted pieces, separate by design; the coplanar check still compares them; the deck's `EdgeBeam` stays gated). **Accepted: per-window heads in line over a pier** (`WindowHead` pairs; b1: the shophouses' punched windows each have their own head) | Current |

## Main-floor detail (2026-10-30, phase 5c3 builder session b2)

Brief `docs/prompts/08-detail-refinement.md` §2 items 7–10, 22 and 23 (23.1a for the restrooms); notes
`docs/detail-notes/5c3/` (`questions.md`, `dining.md`, `extras.md`, `restrooms.md`, `budget.md`, the variants and
crops, `checks-final-plan.txt`). The user's answers came through the director; "(rec)" marks b2's recommendation,
**against rec** the user choosing otherwise. Rows 5c3-1 to 5c3-10 are the user's answers (rounds 1 and 2), 5c3-11 the
split agreed with b1 for 5c2, 5c3-24 the user's item 25, and the rest b2's calls under the standing yes in scope, shown at the end review. b2
built it as five worktree agents (dining, hall, service, circulation, architecture), one module and one marked Kit
section each, merged into `5c3` with 5j; tested offline, its place run pending (README §18 gives the offline build's
counts, §19 the place run).

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5c3-1 | Restrooms (item 23.1) | Lift shafts as restrooms: a (rec), a2, c; b outside the core | **All rejected** (the user: "Your options make no sense. An elevator is not a washroom"): the lifts stay lifts, the service lift included | Superseded by 5c3-2 |
| 5c3-2 | Restrooms re-proposed outside the lifts (item 23.1a; `restrooms.md` §6) | Main: lounge-north (rec) / lounge-shift; lower: west room 1 (rec) / room 3 / room 4 | **Lounge-north and west room 1** (both rec). Main: a two-room block at x 3–20, y 75–106 on the south-west lounge's west glass, replacing its north sofa group (`LOUNGE_Y` one group); 6.0 to A2, the lane along the water 12.6. Lower: the pair in west room 1's footprint and front line. 3 stalls a room; every lift stays. Signs 남자 화장실 / MEN, 여자 화장실 / WOMEN, and 화장실 / RESTROOMS with an arrow on the core door's west reveal on both floors. Final plan: columns 2637/0, rings 342/0, main 141/141, lower 176/176 | Current |
| 5c3-3 | East wing (item 23.2) | c banquette plus window bar (rec) / b banquette plus booths / a as now | **c** (rec): eight 6-tops on a banquette on the portal glass, eight 2-tops down the middle, a window bar of 34 stools on the east glass. **Amends F9** | Current |
| 5c3-4 | The moon (item 23.3) | a round and backlit, in the shaft's cream (rec) / b stepped, orthogonal / c round, unlit Ceramic, one shadowed SpotLight | **a** (rec): a round disc 16 across on the core's south face, 24 to 40 above the main floor, `Kit.Finish.Moon`, backlit through a glass skin like the light shaft. **README §8's third recorded round exception**; the stair pendant is opal globes, so the hall has one moon | Current |
| 5c3-5 | Celadon (item 23.4) | a new entry (rec) / white Ceramic / Soju glass | **a** (rec): `Celadon = { SmoothPlastic, rgb(150, 178, 158), Reflectance = 0.15 }`, on the vases and small ceramics only; the user's yes to the palette change | Current |
| 5c3-6 | Exposed glow on the terrace (item 23.5) | a glow only, heaters as embers (rec) / b plus about 6 real lights / c none | **b**, against rec: the string lights' bulbs low Glow, plus **6 real lights**, one `StringLight` per string (a string over each terrace grill's row); **the heaters glow as Embers under a grille with one unshadowed `PatioHeater` each**, flickering. **A README §9 terrace-only exception** | Current |
| 5c3-7 | Floor signs (item 23.6) | 150층 / 151층 (rec) / SKY 1 / SKY 2 / none | **150층 / 151층** (rec): `FLOOR_NUMBER_LOWER` 150, the main floor one more | Current |
| 5c3-8 | ECLIPSE on the signs (item 23.7) | 이클립스 (rec) / 월식 / English only | **English only**, against rec | Current |
| 5c3-9 | C4/C5 taps and mirror on a floor with no bar (item 23.8) | at the C9 coffee bar (rec) / the north station / skip | **At the coffee bar** (rec): the two-tap tower with invented brands 한빛 HANBIT and 구름 GURUM, a brass-framed mirror, the reeded front and under-counter kit | Current |
| 5c3-10 | G5 pebbles (item 23.9) | skip (rec) / make the water lighter | b2's call: **skipped**. The water is opaque, so pebbles under it can't be seen; the seokdeung and lotus go in | Current |
| 5c3-11 | The lower pair against 5c2 (`restrooms.md` §7; DECISIONS 5c2-8) | — | Agreed by b1 and b2: **5c2 empties west room 1** (`WEST_RESTROOM_ROOM` = 0: no tables, targets, ceiling services, screen front or dressing; the shell walls, floor, cove, front line at x 36 and the A1 pocket's shelves stay); **5c3 builds the pair inside its shell walls**, no doubled walls: the structural front with two doors, the partition, stalls, vanities, ceilings and targets. `RR_LOWER_ROOM` reads `WEST_ROOMS[WEST_RESTROOM_ROOM]`; no tuple filter | Current |
| 5c3-12 | Dining layout (item 7c; `dining.md`) | per zone, a to c | **North c** (6-seat booths at both glass ends; row 1 a 2-top and five 6-tops; row 2 staggered, 2-tops either side of the raft joint and at its east end; it also removes the x 136 dead-end aisle), **south b** (three booths on the portal glass, the west 6-tops kept), **core-side: the floor-seating platform** (G4, A16, A17: two 6-seat sobans with grills and hoods, cushions, byeongpung; the north-glass alternative would have replaced F7's banquette), window ledges on the wing's east glass and either side of the DJ (no other glass run fits 3 stools clear of the columns), four walnut stations. 2-tops use the `seats = 2` geometry (a 4 x 5 top, `HOOD_R_SMALL`). 45 grill places (34 before) | Current |
| 5c3-13 | Setback off the glass (b43e726) | — | **`GLASS_FURNITURE_SET` 0.5**: built-in seating and stations stand that far off a glass line, clear of the mullions' inner half; the north-west booths take it too | Current |
| 5c3-14 | The waiting lounge (item 8; `extras.md` Q1) | A keep the south-west lounge / B in front of the wordmark (rec) / C on the core's west face | **B**: a sofa group in front of the wordmark, on the arrival line, mirroring the host desk; the meat fridge a stud east of the desk, against the core; the coffee bar round the corner on the core's west face; the hanji lantern over the lounge's front. The restrooms took the south-west lounge's north group, which made B the clearer choice | Current |
| 5c3-15 | The wine wall (G7; Q3) | a the core's east face (rec) / b a glass cellar in place of the lounge tree's plinth / c a high display on the core's south face | **The core's east face**, facing core-side dining; the route north past it kept 12.0 (to the floor-seating platform) | Current |
| 5c3-16 | The hall's greenery (item 8: planters "along the hall and between rafts") | — | **Between the rafts doesn't fit**: every spot breaks a 6 aisle or the 12.00 lanes beside the void. The hall gets **the two head planters, the living wall over the coffee bar and three celadon vase plinths**, with the seokdeung and lotus in the channels. **A hall amendment to README §10's "one quiet gesture per space"**, under the user's own pick | Current |
| 5c3-17 | The kitchen pantry (H3; Q7) | on the existing shelves (rec) / a floor rack | **On the existing east-wall shelves**, no plan change; a pot rack over the island. The full kitchen and H2–H6 fit today's footprints | Current |
| 5c3-18 | The restroom doors | — | **Working swing doors** (`Walls.swing`, `DoorSwing`), as the other doors, for privacy: each swings a quarter turn into its room to lie on the shared wall's lining. The pathfinding gate holds them open (`HoldOpen`) | Current |
| 5c3-19 | Shadows on the new lights | — | **Every light 5c3 adds casts no shadow** (the restroom downlights and stair globes too, 62d9d5f). The hood and ember lights of the main floor's 45 grill places keep their shared shadowed `Kit.Light` entries (item 4), so the shadowed count rises by the 11 new places' 22 less the lounge's removed lamp: offline 386 lights, 233 shadowed, against 5c2's 312 and 212 (with item 25's seven unshadowed RoomDown, 5c3-24) | Current |
| 5c3-20 | Upholstery and frames (item 7a, 7e) | — | **Main-floor chair frames walnut** (`DiningFrame`, item 7a's slim walnut frames; README §12 had said oak chairs), **the built-ins oak**; seats **OatmealLinen** 196,182,156 (b2's starting value, item 7e approved in principle; warm, darker than the cabana cream so the seats read against the pale oak), shown at the end review. The lounge's sofas take it through a finish option on `Fitout.sofa` (its default stays Upholstery). The portal keeps the cream (`LawnSeat` Upholstery, piped `MainSeat`) | Current; the user sees it at the end review |
| 5c3-21 | Finish roles (reported, not asked: each names existing Palette entries) | — | `MainSeat` OatmealLinen, `Vase` Celadon, `Moon` the shaft's cream core; **`TerraceThrow` CharcoalWool** (the blankets: a cream throw would vanish against the oatmeal seats, the cream cabanas and the pale paving); **`DiningWear` a composition**, OatmealLinen's Fabric in the Concrete colour (the A6 sit-zones, as ShaftCore and Onggi compose); **`DiningPiping` CognacLeather**; the rest in README §7 | Current |
| 5c3-22 | Lock cases (the 5s-7 rule, b2's call; each module's header or Kit section records them) | — | **Circulation**: locked the restroom blocks' shells, walls, linings, ceilings, thresholds and door casings, the main block's cap, the lift doors' architraves, the stair's cap rail and nosings; unlocked the door leaves, stalls, vanities, basins, taps, mirrors, downlights, WCs, accessories, lobby furniture, the pendant and the signs. **Architecture**: locked the panelling, skirting, crown, casings, cladding, ceiling services, thresholds, inlays, sills and shade pockets; unlocked the hardware on leaves, the blinds and the mats. **Hall**: locked the hanji field's grid and hanji (wall cladding); unlocked its lit sheets, the moon (art with a light), the living and wine walls (fittings with lights, as the back-bars), the coffee bar (5s-3: built-in bar counters stay unlocked), the planters and trees, the seokdeung. **Dining**: the floor-seating platform locked (`Fitout.platform`, as 5c2-10's); the rest is furniture. **Service**: nothing new locked (the kitchen's counter walls and back upstand stay locked; the ripple sheets move) | Current |
| 5c3-23 | Kit names defined twice (4192621) | — | The unswapped 5c3 candidate's diff showed ECLIPSE's lectern tablets resized: hall's Kit section redefined 5c1's, 5c2's and service's `TABLET_*`, `TIN_*`, `MEAT_CUTS` and `CUP_*`, a later section's value silently overriding an earlier one's. **Hall's renamed** (`HOST_TABLET_*`, `MEAT_TRAY_CUTS`, `TEA_TIN_*`, `BAR_CUP_*`; the meat fridge's trays back to 2 cuts each, where service's 8 had overridden them), and **`build_mock_test.py` now fails first on any `Kit.Detail`, `Kit.Light` or `Kit.Motion` name defined twice in Kit.luau** (README §17 item 10) | Current |
| 5c3-24 | Brief 08 item 25, 5c2's follow-ups (the user, 2026-10-30, both rec; 784cd09) | — | **One dim, warm hidden downlight per furnished HWA private room** (`ROOM_DOWNLIGHTS`, `Kit.Light.RoomDown`: half a `HwaDown`'s brightness, its range, a 90 deg cone, no shadows), the hoods unchanged; north room 4's east table, past B3, gets none of its own (one per room, as asked; an end-review note). **The stone pots' and stockpots' steam in the engine's smoke texture** (`Kit.Motion.SteamTexture`), fainter and slower; the grill smoke keeps the default texture. The rooms' trim faces named (`ROOM_FACE_*`) | Current |
| 5c3-25 | Brief 08 item 26 (the user, 2026-10-30, from a capture of the core door's reveal from the hall) | — | **No restroom sign and no menu at the lift portal**: the restroom blade on the core door's west reveal (both floors; its arrow pointed the wrong way) and the main lobby's L3 menu light box are removed, with their Kit sizes, Finish roles (`MenuFrame`, `MenuFace`) and texts. The menu box had first been made decor (231113e): solid, it stood out beside the 12-wide core door and closed every width-12 route from the lift in the Play walk gate (stair top, host desk, portal, east wing), which pass without it. The reveal's z-fighting and the gate's coplanar check: 5j rows | Current |
| 5c3-26 | The walk gate after the 5c3 swap (Play, the 7 swing doors held open) | — | **317 targets, 20 NoPath, accepted as G1-class navmesh limits (rec)**: each lane is built at or a little over its registered width and the pathfinder at that radius finds no way, one step down it does. 19 pass at radius less 0.5: the DJ front and the three standing-table lanes (12.00 built; accepted in phase 3's pathfinding row), the lounge lane by the restroom block (12.45 built, casing post to channel cube), both restrooms' aisle and vanity targets, two east-wing table pairs, the club high-top stool and the lower west rooms' tables and sideboard (failing before 5c3 too). The east-wing pair at (223.5, 82.5) passes at radius 2: a chair aisle 6.43 built between two tables' chair crests, registered 6. NPCs use radius 2 or less at the tables, as UMBRA's seats | Current |
| 5c3-27 | Brief 08 item 27, UMBRA's chairs and rugs in two colours (the user, 2026-10-30: "split between the existing green, and a dark royal blue"; "Same with the carpets") | — | **New Palette entry `RoyalVelvet` (Fabric, 30, 44, 112)**, the user's yes (the director's starting value, adjusted at the end review if it reads wrong under UMBRA's light), and **Finish role `UmbraSeatRoyal`** beside `UmbraSeat`. **By cluster, alternating from each cluster to its nearest neighbour**: cluster 1 (the card table) is teal; each later cluster in `UMBRA_CLUSTERS` order takes the other velvet from its nearest earlier cluster's (by table centre). That gives clusters 1, 3, 6 and 8 teal and 2, 4, 5, 7 and 9 royal blue (4 / 5). Only clusters 4 and 7 share a colour as neighbours: 3, 4 and 7 stand in a triangle, so no two-colour rule can make all three differ. A checkerboard on the coffer grid gave 3 / 6 with neighbours sharing a colour. **Each rug matches its cluster**: the field in the cluster's velvet, with the cream band and gold lines and lozenge kept. Of the 7 rugs, 3 are teal (clusters 1, 6, 8) and 4 royal blue (clusters 2, 5, 7, 9). Teal stays on the piano rug, the banquettes and their club chairs, the booths, the stools and the piano bench | Current; the user sees the blue at the end review |
| 5c3-28 | Brief 08 item 28, UMBRA bookcase lighting (the user, 2026-10-30: "subtle spotlights shining at the bookcases, or other subtle border lighting around the bookcases inside umbra") | — | **The library: one hidden spot per shelf bay** (8: four on each run either side of the fireplace). Each is `Kit.Light.BookcaseSpot`, a SpotLight at half PictureLight's brightness (0.5), Range 20 (HwaDown's), 90 deg, warm, no shadows. Its carrier is invisible and not queryable, under the bulkhead with its back on the shelves' front, and it grazes down the shelves to the floor. The library reaches the bulkhead, so it takes no border. **The bookcases inside UMBRA are the library** (the coordinator's narrower reading): the two bookcase doors' UMBRA faces stay plain lacquer so the doors stay hidden from inside (U8, 8a), and their shelves face HWA and ECLIPSE, so no fixed spot or LED border goes on them. Item 9's `ShelfGlow` stays as it was | Current |
| 5c3-29 | Brief 08 item 29, UMBRA's hidden doors from the inside (the user, 2026-10-30: "the interior side of the Umbra door should not look like a wall - it's impossible to find from the inside"; then "Clear door", rec) | — | **Each bookcase door's UMBRA face reads as a door**; the outside faces (HWA, ECLIPSE) stay hidden bookcases, unchanged. Amends U8 and 8a. Four parts to each door. (1) **A casing on the fixed wall**: `CASING_W` members, `CASING_PROUD` off the face, built as a `Kit.run` (structure) up the latch jamb and across the head over `DOOR_H`. There is no hinge-side jamb, because the leaf turns through there and parks flat on the wall. The leaf's far corner sweeps hypot(width, leaf depth) about the hinge, 0.21 past the latch jamb, so the jamb's inner edge stands at that radius, leaving a narrow reveal of wall between the casing and the opening. The wall's sconces and pilasters keep clear of the casing. (2) **A push plate with a pull bar over it**, on the leaf's UMBRA face inside the leaf model, so it swings with it. Both use the club door's sizes (`PUSH_PLATE_*`, `HARDWARE_T`, `DOOR_PULL_*`), `DOOR_PULL_IN` in from the latch edge at `COUNTER_Z`. The leaf opens into UMBRA, so it is pulled from there. Parked open, that face lies on the wall and the hardware sits in it, out of sight. (3) **A light on its shut face**: a `DoorFaceSpot` aimed at it (5c3-30). (4) **"Brass" is UMBRA's Gold** (`UmbraGold`): README §7 has UMBRA use its own Gold for all gold detailing. Gates: Lower/Umbra joints stay at 10, and coplanar overlaps stay at 0 when merged onto 5c3-joints | Current; the user sees it at the end review |
| 5c3-30 | Brief 08 item 30, UMBRA's shut doors from inside (the user, 2026-10-30, rec: b2's item 29 captures showed the casing and pull bar reading but the leaf face dim) | A brighter spot over the door / **a spot aimed at the face** | **A soft warm spot aimed at each shut door face** (`Kit.Light.DoorFaceSpot`, SpotLight 1 / 20 / 45 deg, no shadows), on a hidden carrier under the bulkhead `DOOR_H` out into UMBRA from the face, turned to the face's middle at half `DOOR_H`. A shut door reads as a lit panel among the dark shelves. It replaces the `BookcaseSpot` that hung over each opening; the library's eight `BookcaseSpot`s are unchanged, and the light count stays 395. Live from main c8fe7b1; seen shut from inside, each leaf carries a soft warm pool on its upper half among the dark shelves | Current |
| 5c3-31 | Brief 08 item 31, the lift lobby's floor sign (the user: "Flower covering elevator sign"; the console's bud vase stood under the 150 / 151 plate, its blooms over the plate's lower line from the lobby's eye line) | Move the vase / raise the plate | **The vase at the console's west end** on both floors, its blooms over the top and clear of the plate; `Circulation.lobby` asserts the blooms' reach stays clear of the plate's width. An offline scan of all 148 sign faces (a 7 by 7 grid of rays from each face, straight out and, for plates hung above eye height, to a `PLAQUE_Z` eye line, 8 studs out) flags both floor number plates before the move and neither after; what it still finds is no sign hidden: the main lobby's staff sign sees the facing wall's panelling 7.7 out, and the number plates of the main floor's tables at (113, 156) and (131, 156) see a folding screen 4.3 and 7.3 out, read from their own seats. b1's 5o relabels the lift plates and may own them later. Live from main c8fe7b1; both plates (main 151, lower 150) seen clear from the lobby | Current |
| 5c3-32a | Brief 08 item 32a, the I10 "built twice" open item (the user: remove the duplicate I10; the director's call on what was found) | Merge the two constructors / close the note | **Closed**: no bay gets I10 twice. Build/Architecture's `mullionDetail` builds the main floor's facade (Y 20 to 68), and Build.luau's `glazingDetail` builds UMBRA's tinted lower glass (Y 0 to 14). Each is called once, and an offline probe of every sill, pocket and blind part found none overlapping or coinciding. The two are separate designs (finishes, a square blind against a round roll with hanging fabric), so both stay; the README open item is removed | Current |
| 5c3-32b | Brief 08 item 32b, north room 4's east bay, past column B3, had no room light (the user, end review) | Over the east table's east end, as in the other rooms (fails the plan's overhead check: 1.2 from the room's east wall against `HWA_CEILING_CLEAR` 2) / over its column-side end | **One RoomDown per bay where a column splits a room**: `ROOM_DOWNLIGHTS` adds one per `NORTH_ROOM_EXTRA_TABLES` (only north room 4 has a split), at (134, 220), half a table length (`SEAT_PITCH`) west of its hood. The room's two lights sit over their tables' column-side ends, mirrored about B3 (106 and 134). Same kind and values, no shadows; 396 lights | Current |
| 5c3-32c | Brief 08 item 32c, one exit sign style (the user: unify the exit signs on the most common style) | The flush wall plate (4: the main floor's lobby, core door, portal and wing) / the hung box (3: HWA lower) | **The main floor's style for all 7, from one constructor (`Circulation.exitSign`)**: the ExitSign plate, decor, "비상구 EXIT" in ExitText (Ceramic) with SIGN_LEADING, self-lit. HWA lower's three keep their hung mount (two HwaTrim rods under the ceiling) through its `zHang` argument, since the arrival sign stands over the void with no wall. Their lettering goes from cream to Ceramic and their plates become decor. Positions unchanged; 0 parts, 0 lights | Current |
| 5c3-32d | Brief 08 item 32d, the facade fins' roots overhung their mullions by 0.181 each side (the user: trim them to their line) | Thin the fin to MULLION cos(FIN_ANGLE) / widen the facade mullion to FIN_T / cos(FIN_ANGLE) / narrow the root onto the face / keep | **A narrowed root**: Kit.Joint's abut end takes `seat = w`; the member stops square and two wedges narrow it onto the face, with the end fixed by Thales (no free length). Seated on MULLION at a mullion and MULLION_D at a corner post. All 160 fins: seat 0.282 (corner 0.465), overhang 0, poke 0, standoff 0; the blade is unchanged. +160 parts (one more wedge per fin), all structural. The other options stay the user's if it reads wrong in the place . Live from main 4a882e9; Studio gates joints 0, coplanar 0, locks 5,905 | Current |

### Made while building (phase 5c3, reported to the director)

- **Plan**: the answered layout on main's plan (49482cd: Plan.luau 496 constants, 317 targets); the plan states the
  chosen restrooms only (d606c91); the lower block no longer filters room 1's screen front, which 5c2's `lower_plan`
  skips (b324db1). Final checks: columns 2637/0, rings 342/0, corona 16/0, UMBRA spine 12.05, HWA overhead 88/0,
  main 141/141, lower 176/176.
- **Merge**: the branches went into `5c3` in the order 5j (with 5j-shell), dining, hall, service, circulation,
  architecture, dining first because service calls `Build.Dining`'s `CHAIR`, `TABLE`, `SETTING`, `placeCount` and
  `numberPlate`. Detail names prefixed where peers clashed (a later `Kit.Detail.X` would silently override an
  earlier one).
- **Integration**: `Systems.Main` no longer builds the slice's two tables (Main/Dining does, 0f264fd); the hall's
  `HALL_FIELD_Z` folded into one name, `WALL_DATUM` = `DOOR_H` + `BAND` (677b5ee); `Props.board`, `Props.knife` and
  the old kitchen shelf counts removed, nothing builds them since the kitchen's props rework (ab46822); the head
  planters keep their brass-lined rim, which 5j's short-member guard passes (2042106); the heater's core reads
  `Palette.Ember` (d4df607, found by the offline build).
- **The offline build** (`studio/gates/tests/build_mock_test.luau` and its driver `build_mock_test.py`, f8ff0c5):
  `Build.building` and `Build.slice` on a mock of the Roblox API. Building 50,410 parts, 395 lights (233 shadowed),
  after items 25 to 29 and the joints and coplanar fixes; with the context's 8,930, about 59,340 of the 80,000 cap. The slice 529 parts (G2's raft detail and 5j's corner
  posts and fin wedges), so `vertical-slice.sums` re-baselines at the place run with `building.sums`. The window
  ledges ran over their estimate (2,392 parts against 1,900; a stool is about 55), fine under the cap.
- **Ambient**: grill smoke shares one puff look with 5c2's steam (`Smoke` values, 11873b3); the terrace grills
  flicker without smoke, their vents taking it; the ripple is a new kind (`RippleTag`).

### Open for the place run (5j and 5c3)

- The joints gate re-run after the joints and item 26 swap, with the coplanar check: 0 offenders, or each class
  an EXEMPT entry or a 5j row.
- Ambient's effects in Play (the grill smoke with the default texture, the dolsot steam on the engine's smoke
  texture); the moon's glow; the L1 corner's "different depth" on ECLIPSE's north glass lines.
- Checked at the 5c3 swap: the kitchen door's parked leaf touches the pass at x 34.8 without overlap; the terrace
  vents clear the tallest piece under them (the grill rim) by 0.40.
- The place run of 5c3 with items 25 to 29, the joints and coplanar work and 5d (main e73f08f): 50,415 parts; joints
  0 offenders and coplanar 0 open in Studio (5j-48); locks 5,745 of 5,745 and the context 8,794; the walk gate 20 of
  317 short, the same G1-class list (5c3-26); `building.sums` 51347 / 904244168 and `vertical-slice.sums` 538 /
  371746808.

## Atmosphere (2026-10-30, phase 5d builder session b3)

Brief `docs/prompts/13-atmosphere-prep.md` (offline stage; the answers in its §5); notes `docs/detail-notes/5d/`
(`bugs.md`, `sound-design.md`, `time-of-day.md`, `audio-candidates.md`). Questions went through the director.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5d-1 | Where players hear from (bug 3: the music mutes with the camera on the floor) | (a) the character's head (rec) / (b) the camera, kept off the floor by a script / (c) the camera as today | **(a)** (rec): `SoundService.DefaultListenerLocation` Character, the user's yes to the SoundService write (made at the 5d swap). ClubMuffle reads the listener where SoundService puts it | Current |
| 5d-2 | The club on the main floor over it (bug 1: heard in the open-air portal) | (a) silent (rec) / (b) a faint low thump | **(a)** (rec): ClubMuffle's Above state, `Kit.Sound.Muffle.Above` volume 0, for a listener over the lower ceiling | Current (now MusicRooms' floor weight, 5d-35) |
| 5d-3 | ECLIPSE's SW corner (bug 2: no speaker near it) | (a) a west-wall speaker, the bar speaker's twin, and an 8th emitter (rec) / (b) a ceiling speaker / (c) both | **(a)** (rec): `Plan.CLUB_SW_SPEAKER` (146, 99), its sound point `CLUB_SW_SOUND` (156, 99), the acoustic panels broken round it (`CLUB_SW_SPEAKER_BAY`); b3 adds them in a marked 5d block of `render_plan.py` | Current |
| 5d-4 | Zone playlists | (a) one player per zone, a server shuffle, synced to the server clock, with skip and pick for a phase 6 DJ (rec) / (b) a fixed order / (c) by the time of day | **(a)** (rec): `Kit.Sound.Playlists`, `Kit.Sound.Sync`; `studio/sound/` (Playlists, Sound, MusicSync) | Current |
| 5d-5 | The city's lights through dusk | (a) 30% lit at golden hour, the rest floor by floor to blue hour; crowns, bridges and halls from 18.10 (rec) / (b) only crowns, bridges and halls / (c) none | **(a)** (rec) | Current |
| 5d-6 | How dark the night is | (a) Brightness 0.8 then 0.5, soft moon shadows, no stars (rec) / (b) 0.2 / (c) (a) plus about 400 stars | **(c)**, against the rec: moonlit, Brightness 0.8 at blue hour and 0.5 at night, plus about 400 stars | Current |
| 5d-7 | The cycle's length and the skip back (superseded by 5d-26) | (a) about 38 minutes, then a 20 s cloud bank through the junction (a brightness dip on the lower floor) (rec) / (b) an exposure blink / (c) 45 minutes | **(a)** (rec); the keyframes as proposed (`time-of-day.md` §2): Golden 17.65 (today's frozen Lighting), Sunset 18.05, Blue 18.45, Night 19.25, held to 19.50 | Current |
| 5d-8 | A transient Lighting test window before building the cycle | (a) yes, when b3 holds the place (rec) / (b) build from estimates | The director's call, no user question: **in scope under the standing yes**; b3 runs it when it holds the place | Current |
| 5d-9 | Footsteps (the licensed library has no human footsteps) | (a) Roblox's own footstep, varied by floor material, for players and tagged NPCs (rec) / (b) the library's robot steps / (c) Roblox's default unchanged | **(a)** (rec) | Current |
| 5d-10 | The playlists' tracks | (a) b3's lists, 4-5 a zone, auditioned by the user in Play after the build (rec) / (b) the user names tracks first | **(a)** (rec); ECLIPSE's light rig is rechecked on each new club track (its burst rate) | Current |
| 5d-11 | Grill sizzle and crowd walla | (a) a sizzle per grill table from three loops dealt in turn, louder while seated, and a murmur per zone rising with the seated count (rec) / (b) a fixed murmur / (c) today's per-zone sizzle and bar walla | **(a)** (rec); 6a drives the murmur through WallaLevel | Current |
| 5d-12 | ECLIPSE's bass downstairs; the city at the portal | (a) a quiet bass-only copy of the set in HWA and UMBRA, and far traffic, gusts and air-taxi hums at the portal (rec) / (b) the city only / (c) neither | **(a)** (rec) | Current for the city; the bass copy removed (5d-33) |
| 5d-13 | Process (the director, 2026-10-30) | — | b3 edits `context_plan.py` on 5d in a marked 5d block (the city lights and the cloud deck), re-exporting ContextPlan.luau with its checks passing; README §9 records the frozen ColorShift_Bottom 0,0,0 and ShadowSoftness 0.2 (values unchanged) | Current |
| 5d-14 | Clouds below the junction (Roblox's Clouds object has no altitude) | (a) a deep deck of particle banks (the engine's smoke texture) about 220-400 studs below the plate, under the taxis, tinted by the time (rec) / (b) higher, the taxis in it / (c) parts / (d) none | **(a)** (rec) | Current |
| 5d-15 | Rain on the glass | (a) evening showers, about one cycle in three, about 5 minutes, after sunset only: drops and streaks on the facade, rain past it and into the portal's ends, rain sounds (rec) / (b) glass only / (c) any time | **(a)** (rec); a staff cue starts or stops it | Current |
| 5d-16 | Who counts as staff for the sky and rain cues | (a) the place's owner plus a user-id list in Kit, by chat command; a group rank and phase 6's staff UI later (rec) / (b) a group rank / (c) the owner only | **(a)** (rec); not 6c's roleplay shift staff | Superseded by 5d-19 (the group's members) |
| 5d-17 | The small sounds | (a) all: door sounds (flush thud, bookcase creak, portal slide), the lift ding, chair scrape, kitchen bustle from single sounds, UMBRA's fire and record crackle, auditioned in Play (rec) / (b) drop some | **(a)** (rec) | Current |
| 5d-18 | Rain's effect on the light (not named in 5d-15) | (a) on the main floor and outside, the sky greys (Atmosphere Density +0.06, Haze +1.5, Brightness ×0.6, Glare off) under a Clouds overcast (Cover up to 0.85), fading with the rain (rec) / (b) the greying only / (c) neither | **(a)** (rec): `Kit.Atmosphere.Rain` Shift, Scale and Overcast; the club and lower floor untouched; judged in the transient test window | Current |
| 5d-19 | Who controls the sky (the user, 2026-10-30: "members of group https://www.roblox.com/communities/802018614 have an admin UI (closeable just like dance UI) which can control (time of day, weather)") | — | **An admin panel for the group's members**: the server checks `Player:IsInGroup` (the group id in `Kit.Atmosphere.Staff`); it toggles like the dance HUD in its look; time Golden, Sunset, Blue, Night, Hold, Resume; rain On, Off, Auto; the server validates every request. It replaces 5d-16's owner-plus-id-list: staff are the owner or a group member, and the chat commands stay as a backup for the same people | Current (supersedes 5d-16's list); Hold and Resume removed by 5d-31 |
| 5d-20 | The sound on sitting (the user, 2026-10-30: "remove the seat sitting sound - it sounds like something rude") | — | **No sound when anyone sits**, players or NPCs: the chair scrape, its Kit assets and its zone removed (b4 told for 6a). A grill's sizzle still rises while someone sits there (a continuous loop, not a sound on sitting) | Current (5d-17's chair scrape removed) |
| 5d-21 | The sunset key (the Lighting test: the sun sets at 18.00 down the corridor; at 18.05 it is 0.7° below) | (a) Sunset at 17.95, the sun 0.7° up in the gap, glare and rays showing (rec) / (b) keep 18.05 | **(a)** (rec) | Current |
| 5d-22 | The moon's light switching on at once at about 19.21 (none from 18.0 to 19.2) | (a) fade the light out just before the switch and back up after, so the moonlight rises softly (rec) / (b) end the night before 19.2 / (c) leave it | **(a)** (rec) | Current |
| 5d-23 | The sun's disc drawn below the horizon (a pale second moon in the west glass at blue hour) | (a) shrink it to nothing between sunset and blue hour, at runtime; the saved SunAngularSize stays 21 (rec) / (b) leave it | **(a)** (rec) | Current |
| 5d-24 | Night's look (400 stars show as a handful of dots; the lit windows read dull brown) | (a) about 2,000 stars and a warm night glow on the lit windows, 255,190,120, a new Context.Finish entry set on each client (rec) / (b) stars only / (c) leave both | **(a)** (rec), the user's yes to the Context.Finish entry | Current (5d-6's 400 stars raised) |
| 5d-25 | The cloud deck's puff life (the Lighting test: Roblox ends a particle by about 20 s) | — | b3's call, in scope: puffs live 15-20 s, the rate derived to keep about 45 alive per bank, checked in `context_plan.py` | Current |
| 5d-26 | The cycle (the user, 2026-10-30: "day night cycle should follow minecraft day/night cycle sped"; a full day in 20 minutes, rec) | — | **A full 24 h day looping in 20 real minutes**, no cloud-bank skip; keys added for noon and sunrise; the user's yes to retuning the Lighting for midday (the saved place keeps today's golden values); kept: the city by floor (dark again through sunrise), the moonrise fade, the hidden sun disc, 2,000 stars and the window glow, the panel (with Noon and Sunrise); the lower floor's values stay | Current (supersedes 5d-7's dusk-to-night cycle and skip) |
| 5d-27 | Noon's look | (a) a clear high noon: Brightness 3, neutral light, a thinner paler haze, a brighter sky fill, sun rays off, the main floor's exposure −0.5 (rec) / (b) a soft hazy noon / (c) overcast | **(a)** (rec) | Current |
| 5d-28 | Sunrise | (a) the sunset mirrored but cooler, the moon setting softly, the city going dark floor by floor (rec) / (b) a quick fade | **(a)** (rec) | Current; its colours tuned by 5d-32 |
| 5d-29 | The timing within 20 minutes; rain | timing (a) the user's 10 / 1.5 / 7 / 1.5 / (b) linger on golden hour: day 9, sunset 2.5, night 7, sunrise 1.5 minutes (rec); rain (a) at night only, about one night in three, about 5 of its 7 minutes (rec) / (b) any time | **(b)** timing and **(a)** rain (both rec) | Current (5d-15's "after sunset" is the night) |
| 5d-30 | Rain falls horizontally (brief 13 §5 item 14; the user, 2026-10-30: "the rain drops are falling horizontally") | — | **Rain long along its fall, near-vertical**: under Orientation VelocityParallel a positive Squash stretches a particle across its travel, so the streaks (portal included) take `Kit.Atmosphere.Rain.Streak.squash` −3 and the glass drops `Rain.Drop.squash` 0 to −0.6, the same magnitudes. The travel was already near-vertical and is unchanged: the streaks fly along their carrier's look vector, 10° (`Streak.lean`) off the vertical toward the wind (measured (0.17, −0.98, 0.03)), the portal's about 12°, the drops straight down the glass | Current |
| 5d-31 | The staff sky panel (brief 13 §5 item 15; the user, 2026-10-30, from a screenshot: "There is wasted empty space on the right side"; "It's not clear what the RESUME option does or CYCLE option does. There should just be a CYCLE option which I assume means follow the normal timing automatically") | — | **CYCLE only, three columns**: the Hold and Resume cues are gone (`Kit.Atmosphere.Cues` is Cycle alone; the chips, the server's valid cues and `/sky hold` and `/sky resume` with them). A time chip (`Kit.Atmosphere.Jumps`) jumps to that key and holds it (HoldAt); CYCLE returns to the automatic 20-minute day on the shared clock where it stands now (CycleStart is set once, at the server's start, and never rewritten). TIME's heading shows the held key's name or Cycle, and the chip in force is lit (CYCLE while cycling). Layout: TIME SUNRISE NOON GOLDEN / SUNSET BLUE NIGHT / CYCLE across the full row; RAIN ON OFF AUTO in one row; the panel as wide as the jumps' three chips and every row filling it in offset sizes, each row a horizontal list that never wraps (a grid layout whose cells exactly fill its width may put one fewer on a row, a likely cause of the empty space) (`Kit.Atmosphere.Panel.KeyColumns` 3; Cycle and the rain cues one row each). Server validation otherwise unchanged; SkySync's attributes unchanged | Current |
| 5d-32 | Sunrise reads as flat grey fog (Play-test 3's sunrise capture; the user's 5d-28: "the sunset mirrored cooler, pink and gold in the east") | — | The director's call, in scope: **Sunset's saturation, hues turned cooler**. `Kit.Atmosphere.Keys.Sunrise`: Atmosphere Color 236,176,170 → 250,128,148 (rose), Decay 240,170,96 → 255,200,90 (gold), ColorShift_Top 255,196,160 → 255,204,128 (gold light), OutdoorAmbient 108,96,98 → 112,90,100 (rose fill); ContextPlan.CLOUDS Sunrise 250,206,200 → 250,172,188. Density 0.36, Haze 2.6 and Glare 0.9 stay Sunset's, at which Sunset reads warm: the grey came from the low-saturation colours, not the haze. Dawn unchanged. The saved Lighting (Golden) is untouched. Judged in Play-test 4 by a capture facing east (bearing 104°) from world (228, 27, −130) | Current |
| 5d-33 | The club outside ECLIPSE (brief 13 §5 item 12, the user: "outside ECLIPSE, no club sound at all"; Play-test 3: the club −7 to −20 dB in HWA's lounge and UMBRA with the doors shut, louder there than their own music) | — | **The bass-only copy removed** (BassFader, BassFilter, the 17 `Bass_<i>` carriers, `Kit.Sound.Muffle.Bass` and the per-state bass); **doors shut, nothing of the club outside it** (Closed is volume 0); **an open door spills a little**: in the room it opens onto, the set at Open's 0.8 and 2500 Hz at the opening's centre (from Plan, at ear height: the leaf moves as it swings and may not be streamed in), fading evenly to nothing 24 studs off (`Kit.Sound.Muffle.Open.reach`: HWA's nearest seats to the flush door, 21 off, hear it faintly, the bar lounge not at all); Inside unchanged; the main floor silent (5d-35's floor weight). b3's subagent, offline | Current (5d-12's bass copy removed; 5d-2's Above now the floor weight) |
| 5d-34 | HWA's music (brief 13 §5 item 12, the user: "The audio/ambiance downstairs in HWA should be audiable throughout the HWA zone"; Play-test 3: −11 dB at the lounge groups, −40 or silence at the ends and west of x 78) | — | **Even across all of HWA at about the dining level**: 32 points, 22 spread about 32 apart over the open floor (Build `hwaPoints`: cells of HWA's floor, each at its open part's centre, the core, stair, centre column, columns and west rooms being holes; the glass bar, the communal grill, the bar lounge, the pockets and the walks covered) and one at each private room's table; Linear near 16, far 40; the four tracks at 0.08 (`HWA_MUSIC`); BarWalla at 3/7 of it on the same points (its 5b balance). Modelled (`docs/detail-notes/5d/tools/hwa_field.py`, fitted on Play-test 3): the summed gain within about 6 dB over the open floor and the rooms, median −29 to −33 dB against the dining rooms' −26 to −35. b3's subagent, offline | Current |
| 5d-35 | One music zone at each spot (brief 13 §5 item 13: the hall DJ heard over the dining music; item 16, the user: "We should not be able to hear main level dj music, downstairs") | — | **MusicRooms** (replacing ClubMuffle) owns every music zone's fader on each client. Floor: the head's height from the lower ceiling to the main floor's level weighs the main floor's music against the lower floor's, so neither is heard on the other floor and the stair's upper flight crossfades (the sky's lower bound, LowerTop; its upper, MainEye, is above a standing head, so the sound's top is the floor itself). Room: Dining in north dining (from its rafts' south edge), south dining (east of the hall's east channel, south of the way to the portal door) and the east wing; the DJ elsewhere on the main floor (the hall, the lobby, the kitchen, core-side dining with no Dining emitter, and the portal, which opens off the hall and where the DJ is the louder source today); ECLIPSE in the club box, UMBRA in its room, HWA elsewhere downstairs; a crossing fades over 1 s. The DJ's roll-off stays: far 180 already ends at the hall's north corners. b3's subagent, offline | Current |
| 5d-36 | The playlists' silent gap (Play-test 3: the club silent over a minute at a track change: the next track was loaded only once the current had ended) | — | **The next track loads ahead**: `Kit.Sound.Sync.lead` (20 s, two loadTimeouts: room for one failure and the next) before the end, on the server (a failure dropped and the next drawn) and, from the player's `NextAsset`, on each client (MusicSync); the swap is at the end on the server clock, clients still seeking to TrackStart; past the lead the next starts as soon as one loads; none left loads, the built track loops. A client restarts a stopped zone player inside its track window (TrackStart to TrackStart + length on the server clock, MusicSync), as its copy can stop at the old track's end before the new TrackStart arrives. b3's subagent, offline | Current |

### Made while building (phase 5d)

- **ECLIPSE's cue maps** (brief 13 item 25; b3's reader, b4's cue lists): each club track's drops, bursts and breaks are a list in `Kit.ClubLife.Cues` (`docs/detail-notes/eclipse-cues/cues.md`'s high-confidence strings, verbatim), read by `ReplicatedStorage.DalbitClub.ClubCues` in ClubRig against the playing track's TimePosition. A drop's lasers rise `CueLead` early and its flashes, heads and wash cut land on its time; a burst starts the peak; a break ends both. On a mapped track the loudness detector's drops are held off, and its peaks only within `CuePeakWindow` of a burst cue; an unmapped track runs on the detector alone, and the cues test (release check §0) warns on it (`docs/ops/adding-music.md`). Measured in Play: drops 7 to 32 ms after their time. **The user's ear check (2026-10-30): on the kick on every track, no retimes.** Closed.
- **One club box** (b3's call, confirmed by the director): `Kit.clubBox()`, from the dance pit's floor to the lower ceiling inside the club's walls, is ClubMuffle's Inside box and ClubLife's `ClubMin..ClubMax`. ClubMuffle's own box had run from the lower floor's level (Y 0) to the main floor's (Y 20), so a camera on the pit floor (Y −2) read as outside the club (bug 3's dance-floor case).
- **UMBRA's bookcase door into ECLIPSE** joins the flush door in ClubMuffle (b3's call, confirmed): each door serves the listeners beyond the club-box face its hinge is in, so UMBRA hears the set Open while that bookcase is open.
- **NPC sound with 6a (b4):** 5d owns the walla beds, kitchen bustle, grill sizzle and footsteps (NPC footsteps by the tag `DalbitNpc`); 6a sets a `WallaLevel` attribute (0..1) on each walla zone's `Sound_<zone>` from its seated count, and owns its NPCs' one-shots (host greeting, kitchen calls). Pending the user's round 3.

## 5o: ground city, lifts and Sky Garden (2026-10-30, b1)

Brief `docs/prompts/15-outdoors.md` (the user's answers in its §1 and §1a to §1e); the lift design
`docs/detail-notes/5o/lifts.md`; the place runbook `docs/detail-notes/5o/place-runbook.md`. The user's answers came
through the director; "(rec)" marks b1's (or the director's) recommendation, **against rec** the user choosing
otherwise. Rows 5o-1 to 5o-17 record the user's answers and the director's calls, the rest b1's calls under the
brief's standing yes, with the step agents' and the other builders' work named. The commits are `378dbea..` on `5o`.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5o-1 | Budget (§1 item 1) | — | **Raise the part cap and stream** (rec): one place, the cap from 80,000 to about **250,000**; the district and JunctionAbove stream near the player, the skyline stays loaded. No performance gates | Current |
| 5o-2 | The ride (§1 item 2) | — | **Short and seamless** (rec): the doors close, the car hums about 8 to 10 s while the counter runs, the doors open at the destination with everyone moved with the car | Current |
| 5o-3 | Ground area, traffic, JunctionAbove (§1 items 3 to 5) | — | **The base district** round Dalbit's base plaza and the near towers' bases (rec); **detailed cars and R15 pedestrian NPCs** reusing 6a's system and the clothing look-check (rec); **a sky garden and observatory** at JunctionAbove (rec) | Current |
| 5o-4 | Tower detail (§1 item 6) | Near and own only (rec) / all | **All 11 towers and the own tower at full detail top to bottom**, against rec, with street-level lobbies and shopfronts where they meet the district | Current |
| 5o-5 | Cars, lifts, floors, HUD, sharing, timing (§1 items 7 to 12) | — | **Original 2100 EVs** from blocks, no brands; **all 6 passenger lifts** with a display per car and one call button per bank, the service lift kitchen-only, 6a's parties riding them; **floors G, 150, 151, 181** (§1a item 4 corrected the director's 251); **a black-and-brass HUD** shown only inside; **shared cars with real dispatch**; **prep now, build after 6a** (all rec) | Current |
| 5o-6 | Round 1 (§1a) | — | **The full ring**, about 1,300 x 1,400 (rec); **dense and busy**, against rec (quiet future Seoul): more signage, layered street levels, pedestrian bridges between the tower bases; **open-air** Sky Garden (rec); the floor label **181** (rec); **about 40 cars and 24 pedestrians** (rec) | Current |
| 5o-7 | Round 2 (§1b) | — | Signs **mostly unlit** (rec): brass letters, painted panels, fabric banners, about one shop in four a backlit box at Kit.Glow's warm white, no neon, colour or motion. Lift names **place names** (rec): G 거리 STREET, 150 아래층 LOWER, 151 달빛 DALBIT, 181 하늘정원 SKY GARDEN. **The grand G lobby** (rec). **About 6 enterable small interiors**, against rec (not enterable): convenience store, tea shop, noodle bar, flower shop, bookshop, phone repair, about 300 parts each | Current |
| 5o-8 | Round 3 (§1c, all rec) | — | **Keep the full district draft**, about 79k (place about 160k). **The natural Sky Garden plan** (the lobby onto a stone axis walk, the pool and jeongja south, three terraces east and north, the observation deck along the west edge with 6 telescopes, a perimeter walk behind low glass guards, dusk lights). **A Korean garden** with **MapleRed** in Context.Finish (the user's yes). **Five muted car bodies**: TaxiBody and the new CarGraphite, CarSilver, CarChampagne, CarMidnight (the user's yes) | Current |
| 5o-9 | The pedestrians (§1d, the director's calls extending the user's 6a answers) | — | **A street look pool of its own**, about 24 outdoor looks apart from the house's, each judged by the Sonnet look-check; **walkers always on the server as positions**, an R15 body only within StreamingTargetRadius plus a margin of a player. Built by b4 on `5o-peds` (merged at the place run) | Current |
| 5o-10 | Round 4 (§1e) | Reuse Kimchi, Gold, ExitGreen (rec) / new | **New signal colours**, against rec: SignalRed, SignalAmber, SignalGreen in Context.Finish at standard signal hues, lit as Neon on the active phase only | Current |
| 5o-11 | N1: the fall height | — | b1's call (§1a): **Workspace.FallenPartsDestroyHeight = ContextPlan.FALL_Z = GROUND_Z - FALL_MARGIN = -2040**, two floor modules under the ground, under the district's lowest part (the sunken market's slab, z -16); district_plan.py check F. Set by Build5o.settings at the place run | Current; DALBIT's value is -2040 (5o-32) |
| 5o-12 | N3: ride times | — | b1's call (§1a): **RideFar 9 s**, **RideNear 4 s** between 150 and 151 (NearFloors 1); Dwell 5, SlideTime 1, ReopenLimit 3 (Kit.Lifts) | Current |
| 5o-13 | N4: how the towers carry full detail | — | b1's call, sent to the director: **one TIER (the near values) for every tower**; the haze cutoffs go (per-tier detail ranges, OWN.detail, coarse banding, the -FADE_GONE bounds); a tower's ring stays for the sketch, the checks and the city lights; the far slabs get floor lines and mullions; Dragon Garden's gardens down to the ground (7367482, 1a1b1dd) | Built; the director's reply TBD |
| 5o-14 | N5: streaming | — | b1's call, sent to the director: **each tower one Persistent model**; the district one Atomic model per block, edge side, street, node, deck span and stair (the ground plates Default, the own tower's podium Persistent); the Sky Garden's sub-models Atomic | Built; the director's reply TBD |
| 5o-15 | The ride's mechanics | The car travels / the car stays | **The stationary ride**: 2,700 studs in 9 s (about 300 studs/s) is too fast for riders on a moving platform, so the car stays put with its doors shut while the hum and counter run and the server streams the destination in (RequestStreamAroundAsync); then the car and everyone in its Cab move by PivotTo and the doors open (378dbea, 3991ae6) | Current |
| 5o-16 | Doors and cars | — | **Clients slide the leaves** from the cars' attributes on the server clock; the server only switches their CanCollide; the leaves' CFrames never change on the server, so the Building's snapshot is unchanged. **Core's lift leaves are no longer structural** (they open). The cars are built at server start into **Workspace.DalbitLifts**, outside the Building, Atomic, nothing structural. **Kit.Lifts is a superset of 6a's keys**; G counts as floor 0 (GroundN) | Current |
| 5o-17 | The 6a interface (agreed with b4) | — | `Lifts.arrive(floor, n, timeout, from?)` and `Lifts.depart(floor, n, timeout, to?)` give tickets (spots, open/done, close/landed/out), every wait with a timeout; b4's 5o-lifts-npc adds the street parties' rides (arrive's from, depart's to, a reserved car on its own calls) and 5o-lifts-npc2 holds the street doors until the cab is empty (merged 3ab34f8, bf57359). 6a's LiftStub, its project node and its attributes go | Current |
| 5o-18 | The district's levels and streets (b1's calls standing under §1c) | — | **The deck at +24** (a bus 11, 6 clear, a 3-stud sign band, 4 of structure); the sunken market at -14; **a 30-stud maeul bus**; **every corner signalled**; no green waves; no tunnel portals; **E's lobby on its west face**; lanes 11, curb fillets 24, sidewalks at least 8, decks, bridges and stairs 12 | Current |
| 5o-19 | Signals and traffic | — | One 60 s cycle per node: phases A and B for cars and **a scramble P for walkers** (walk 12, the green walker flashing 6 as Seoul's, all-red). 40 cars on 10 loops, platoons spread by whole cycles, laps of 2, 3, 4, 6 or 8 cycles, **one schedule of 1440 s**; every leader meets its lap-end line on red. **CarModel owns the phase schedule** (b3's proposal, b1's yes; c596ff8), CarMotion lights the lamps by it | Current |
| 5o-20 | The G hall and the own tower's base | — | **The G hall's height from one source**: context_plan.py OWN.lobby_floors (2), read by district_plan.py's LOBBY_H and Context's Base, which starts on the podium Shophouse builds round the hall (034cbd0, 3d9c25c) | Current |
| 5o-21 | The reach band | All decor / collide in reach | **Tower parts within the players' reach collide**: every part whose lowest point is under GROUND_Z + DistrictPlan.REACH (the deck, a body AVATAR_H and a jump of 7.2) gets CanCollide; **the bare JunctionAbove's decks and columns collide** and cast shadows (034cbd0); street-level poles, trunks and cabinets collide (d82fc7b) | Current |
| 5o-22 | District heights | — | Every District height is GROUND_Z + z through street-relative wrappers of Kit's helpers (Kit.Y0 untouched); the offline harness fails a part outside GROUND_Z - 20 .. GROUND_Z + 100 (4938d30). Measured in Studio: world Y -2015 to -1871 | Current |
| 5o-23 | Sound and the day (b3, `5o-atmos`, merged 091a1d7) | — | The lift's hum **LiftHum** and the chime **LiftDing** as Kit.Sound.Assets keys built with Kit.Audio (b1's request); DistrictSound and SkyGardenSound, called pcall-guarded at the end of District.build and SkyGarden.build (48b6c68); the outdoor lights tagged for the day (Kit.dayNight: street lamps, shelter and stalls on at blue hour, the garden's at sunset; shops, signs and lobbies lit all day) | Current |
| 5o-24 | Lock cases (the 5s rule, b1's call) | — | **Locked**: every tower and the own tower (the reach band changes only collision); the district's walkable and fixed chunks (ground, slabs, curbs, markings, decks, bridges, stairs, escalators, the market, the pool's structure, the shelter's frame), the buildings' masses, facades, glass, slabs, awnings and unlit signs, the lobbies' and the G hall's shells, the shops' interior shells; the Sky Garden's lobby and core walls, paving, beds and fill, stonework, stairs, guards, the deck, the pool, stepping stones and the jeongja's structure. **Unlocked**: the lift door leaves on every floor, the cars and their landings' panels and displays, the taxis, the ground cars, the signal lamps and lenses, street furniture, light boxes, glow panels, open door leaves, shop fittings, goods and furniture, the garden's telescopes, plates, benches, lanterns, cushions, the tea table, lights, plants and rocks. Measured (TestPlace2, locks gate PASS): District 58,817 structural and 12,817 not; Context with the garden 22,634 and 4,343; Building 5,721 and 44,630 (24 fewer than before: the lift leaves) | Current |
| 5o-25 | The coplanar step and the joints | — | **Context's coplanar step is Kit.Detail.COPLANAR_SET** (twice COPLANAR_TOL, the joints tolerance; 1918cfe). Step F (b2's offenders, b1's fixes): the context towers pass the joints and coplanar gate, Person figures aside (896407c); the Sky Garden's jeongja rails, hips, beds, core bands, stones and maples (9431f9b). The gate's EXEMPT keeps Person and Giwa out of joint pairing only (b2, main e0135d6, 5j-49) | Current |
| 5o-26 | Props after main's ab46822 | — | **Props.board and Props.knife and their Kit.Detail values restored** (the district's noodle bar builds them; 1918cfe) | Current |
| 5o-27 | The place build (step G) | — | **Build5o** (`studio/context/Build5o.luau`, a ModuleScript beside Context, never run at server start): the context, the district and the garden built unparented from fresh clones of DalbitContext, as spawned jobs with a status; the swap a chunk per write, the live root to ServerStorage as `<root>_Pre5o`; every loop yields (the user's rule: no long non-yielding run in Studio). The Building is rebuilt for the unlocked leaves, its structural count 24 lower | Current; its gates superseded by 5o-29 |
| 5o-28 | b1's test build (TestPlace2, 2026-10-30, from the 5o worktree) | — | Building 50,423, Context with the garden 27,088, District 69,763 (world Y -2015 to -1871): **147,274** against the 250,000 cap. Rides in Play: 151 to 181 lands flush (the player at 696 on the 692.2 floor); 181 to G about 9 s, the player at -1996, doors open; the HUD only inside the car. **The jeongja's roof was built at y 13**: fixed (3bcd866) | Current |
| 5o-29 | The lean place gate (the user, 2026-10-30, brief 15 §5: "I think the exterior work test gates are overcomplicated", then a further cut the same day) | The full gates (snapshot rows and `.sums` for the district, the Sky Garden and the context, joints and coplanar on every root, the 12-pair ride matrix, the per-item Studio look list, the two-player rides) / a lean set | **The lean set**: every build runs with no errors; the locks gate on the Building, the context and the district; the Building's joints and coplanar gate offline (not the district, the towers or the Sky Garden); one short Play run on a Sonnet subagent (ride G, 181, 150, 151 with the HUD and the lift camera rumble, walk the street and the garden, the console); three captures (the street, the Sky Garden, the HUD); the part counts per root against the cap. The Building is still rebuilt, because 5o unlocks its 24 LiftDoor leaves. No snapshot rows, `.sums`, row diffs or spot checks. Time box 30 to 45 minutes in DALBIT, debugging over 15 minutes goes to the director. The dropped checks move to the release check (`docs/ops/release-check.md` section 5). Supersedes the gates in 5o-27 | Current |
| 5o-30 | The Sky Garden pool's water (the user, 2026-10-30, brief 15 §1f item 15) | Palette.Water (opaque dark reflective glass, read as a black void at night in DALBIT's Play run) | **`Context.Finish.GardenWater`**: Glass, rgb(34, 62, 66), Transparency 0.4, Reflectance 0.2, so the slate basin shows below; used only by the Sky Garden pool | Current |
| 5o-31 | Dalbit's G lobby entrance (the user, 2026-10-30: a stray frame post in the middle of the walkway) | Two door bays split by a centre mullion on the lobby axis | **One clear opening across `LOBBY_DOORS`** (24 studs between the jamb mullions); the hall's leaves (`leaves` = 2 a side) stack open beyond both jambs | Current |
| 5o-32 | The place run (DALBIT, 2026-10-30, main 5820ad6; b1's place agent and a Sonnet Play agent) | — | **5o is live in DALBIT.** Building (rebuilt for the lift leaves) 50,588 parts, 396 lights, 5,881 structural (all locked), 0 unanchored, 650 seats; the 24 lift leaves unlocked and not structural. Context without the garden 20,015 parts, 0 lights, 19,879 structural; with the Sky Garden 27,088 (its locks: 22,745 structural, all locked; 4,343 not structural, none locked). Sky Garden 7,073 parts, 30 lights, 16 seats, 2,866 structural. District 69,914 parts, 422 lights, 56,859 structural (all locked), 13,055 not structural (none locked), 78 seats, 2 scripts, 63 audio players. **Total 147,590 of the 250,000 cap.** Locks gate PASS on the Building, DalbitContext and DalbitDistrict; the Building's joints and coplanar gate offline (b2's gate_mock.py, e80e83f) PASS, 0 offenders, 0 overlaps. FallenPartsDestroyHeight -2040, written by Build5o.settings. `LiftStub` already absent. Play, one player: 151 to G, G to 181, 181 to 150 and 150 to 151 land flush (root Y the floor plus 3.8); the ride 9.0 s far and 4.0 s for the 150 to 151 hop, the doors opening each time; the HUD only in a car, reading 거리 STREET, 아래층 LOWER, 달빛 DALBIT and 하늘정원 SKY GARDEN; the rumble's roll at most 0.14 degrees, mid-ride 0.072 on far rides against 0.032 on the hop, 0 at the doors, stopped on death; no falls on the street, deck, bridge and Sky Garden walks. **The walkers' radius is `Kit.Streets.StreamRadius` = 1024**, mirroring DALBIT's StreamingTargetRadius as the user read it. Captures in `docs/context-captures/5o/`: `5o-G-entrance-inside.jpg`, `5o-street-E-pavilion.jpg`, `5o-skygarden-181.jpg`, `hud_dalbit.jpg`. 5o-28's TestPlace2 row stays as its own record | Current |
| 5o-33 | The lift doors and calls (the user, 2026-10-30, brief 15 item 17: "You can still peak outside from inside through the door gap - ensure it actually gets closed shut. Disable the call elevator button from the lobby, while inside an elevator"; then item 18: "The lift doors z-fight with the lift body"). Done by b4 on b1's behalf (b1 paused) | The car leaves from `Walls.door` with a `JOINT` (0.1) between them, aligned with the landing leaves' joint (a straight sightline out of a shut cab); the leaves sliding exactly their own width, so an open leaf's leading edge lay in its jamb's face (12 coplanar overlaps in the cars' open pose, 0.4 by 10 studs each); the landing call prompts live for a rider | **The car leaves butt at the door's middle** (`Lifts.shaft`'s `leaves`, built by LiftBuild), so the shut cab is light-tight whatever the landing's joint; the Building's LiftDoor leaves are unchanged (no rebuild). **Every lift leaf slides its width plus `COPLANAR_SET`** (`LiftBuild.slide`, car and landing leaves), parking its leading edge inside the jamb; the coplanar gate with the door leaves not exempt (b2's gate_mock harness, the car model shut, half open and open) finds 0 overlaps, against 12 open on main before. **No calls from inside a car**: the call panels are tagged `Kit.Lifts.CallTag`; a client turns their prompts off while its player's `PlayerAttribute` names a car (the Scan's root-in-Cab rule) and back on after; the server ignores a call panel triggered by such a player. NPC tickets call through `Dispatch`, not the prompts, so they are untouched | Current |
| 5o-34 | The lift buttons (the user, 2026-10-30: "Increase the detail of the elevator buttons."). Done by b4 | Each bank's call panel a brass plate with one square brass lamp; each car's operating plate plain brass with no buttons | **Black glass panels with flush round buttons**, built by LiftBuild: a faceplate of `Kit.Finish.LiftButtonPlate` (= `Palette.Water`, the house's smoked-mirror black glass, already every mirror's finish) in a brass bezel (`Kit.trimFrame`), and per button a cap (`LiftButton` = `LiftScreen`: `Kit.Display.Glass` in Hood's plain material) with its LED mark in a self-lit SurfaceGui (a floor key in `Kit.Display.Font`, or `Kit.Display.Arrow`, `DoorOpen` or `DoorClose` drawn in dots; dimmed by `LedDim` until lit) inside a thin ring, `Kit.Display.Ring` at its `RingTransparency` at rest and `LiftButtonLit` (`Kit.Display.RingLit`, cool white) while lit; ring and cap `COPLANAR_SET` steps proud of the glass. **The call panels** (same footprint as before) carry an up over a down button, the up one left off the top live floor and the down one off the bottom; the bank's one directionless hall call lights both rings. **The car panel** (a new decorative mirror of the HUD, which still works the lift; no prompt, as the HUD already shows whenever a player is in a car) carries a button per live floor marked with its key, highest at the top, over door open and door close (the HUD's `OpenText` and `CloseText`, open on the rider's left), on the jamb beside the door, clear of the leaves inside the front wall; its floor rings light while those floors are the car's calls, open while the doors open and close while they close. Lit on the server by finish, as the call lamp was. Sizes in `Kit.Lifts.Button`, `Bezel`, `CarPanel`. The Building's own per-door call plates on main and lower (`Circulation.lobby`'s `LiftHardware`: Hood plates with two always-lit Glow squares) are unchanged: restyling or removing them needs a Building rebuild | Current |
| 5o-35 | The lift displays (the user, 2026-10-30: "The elevator signs should read as digital displays, not gold text on stone."; the settled answers through the director). Done by b4 | LiftBuild's display over each landing door: dark stone, brass type (arrow, number, Korean and English names), unlit, static | **LED floor displays**: a black glass faceplate as wide as the door in a brass bezel, a black screen inset in it, and self-lit cool white digits (`Kit.Display.Led`, Palette.LedWhite's colour; the user approved the one cool-white lit look for these displays) in the house kit's dot-matrix face (`Kit.Display.Font`, Press Start 2P) with the floor's Korean and English names smaller below (`LabelFont`); the arrow is `Kit.Display.Arrow` drawn in dots, and while the car rides it marches its way one dot row at a time through its box on the server clock (`ArrowPeriod`, `ArrowTravel`), every arrow in step. Over every landing door on every live floor and one inside each car over its doors, all driven by the same car state as before (LiftClient's `shown` and `arrowOf`). **The lit-sign exception, for these displays only**: the house's rules keep signs subtle and unlit (README section 1's "no neon", S4's muted recessed Glow, 5o-7's "mostly unlit ... no neon, colour or motion", README's brass sign plates); the lift displays are lit, cool white and moving. The landing display now stops a `gap` under the Building's floor indicator over the same door on main and lower (it overlapped it by 0.25 before). The look is read from `Kit.Display` (b3's house UI kit, ec8792f) on the server and from ReplicatedStorage.DalbitDisplay on the clients. The Building's static floor indicators (`Circulation.lobby`'s `FloorIndicator`: Hood plates with Glow digits, main and lower only) are unchanged: replacing them needs a Building rebuild | Current |
| 5o-36 | The lobby's old lift hardware (the user: the gold-on-stone signs were to be replaced, not doubled) | `Circulation.lobby` built a matte black call plate with two Glow squares and a static floor indicator at every lift door, main and lower floors | **`Circulation.lobby`'s LiftHardware chunk removed**, with the `CALL_PANEL_*`, `CALL_BUTTON`, `INDICATOR_*` Kit.Detail values and the `CallPanel`, `CallButton` and `LiftIndicator` finishes only it read; LiftBuild's black-glass call panels and LED displays replace it. The architraves, benches, console, floor number and the rest of the lobby are unchanged | Current |
| 5o-37 | The car panel's layout (the user, 2026-10-30: "elevator buttons in the cab should be in columns of 2"). Done by b4 | One column of floor buttons, highest at the top, over the door open and door close pair | **A grid of `Kit.Lifts.CarPanel.columns` (2)**, filled as the HUD's `FloorColumns` grid is: the highest floor first, row by row from the rider's left, a part row at the bottom from the left; door open and door close a row below, in the first and last columns. The faceplate's width and height follow from the grid (a `Button.pitch` a column and a row, `pad` round the outer centres), centred as before at `CarPanel.z` on the jamb: with the four live floors 1.2 wide and 1.7 tall, 3.65 to 5.35 over the cab floor, the same width and footprint along the wall as before, clear of the leaves and under the car display. Same buttons, so no part change; Lifts lights them by floor key, not position | Current |
| 5o-38 | The lift doors' height (the user, 2026-10-30: "Make the elevator doors at 0.85x height, move the LED panel down as well."). Done by b4 | Every lift door, landing and car, DOOR_H (10) high like the house's other doors | **`Plan.LIFT_DOOR_H` = 8.5** (render_plan.py, exported), its own value: `DOOR_H` stays 10 for every other door. Read by Core.floor (the LiftDoor leaves, through Walls.door's new `h` option; the lobby wall's lift openings stay DOOR_H so its levels still meet the back wall's at the corners, and a `LobbyWall` part per door fills LIFT_DOOR_H to DOOR_H through the wall's thickness, flush both faces), Circulation.lobby's LiftFrame, LiftBuild (the CarHead panel, the car leaves, the doorway zone, the car display) and Kit (the landing display's foot, `LiftHall.DOOR_SET`, so each door spot stands as far out as the ceiling stands over the new head). Every hall (G, 150, 151, 181) is Core.floor, so all take it. Sills stay; the cab's ceiling stays at `Kit.Lifts.CarH` (12, midway between DOOR_H and LOBBY_H), its head panel filling down to 8.5. The displays keep their size (`Display.h` 1.7) and stand `gap` over the head (car, 8.65 to 10.35 over the floor) or the architrave (landing, 8.95 to 10.65). Clearance: a 1.2x NPC at the tallest look (height 1.04) stands about 6.9, 1.6 under the head; a default player (AVATAR_H 5.5) 3.0 | Current |
| 5o-39 | The lift displays' arrived look (the user, 2026-10-30: "the elevator LED panel for an arrived elevator awaiting passengers should invert to white background, black text"). Done by b4, on b3's led-ui rendering (merged) | Black glass with cool white LED in every state | **The inverted look while the doors open or stand open** (`Kit.Lifts.InvertStates` = Opening, Open): the landing display over the door where the car stands (its screen now carries `LiftFloor`) and the car's own display fade over `Kit.Display.InvertFade` (0.25 s) to a solid `InvertField` (= `Led`, cool white) field with `InvertInk` (= `Palette.Black`) digits, arrow and names, and back as the doors start to close. The field is a `Field` frame behind the screen's SurfaceGui (LiftBuild), clear at rest; LiftClient tweens it and the ink. The car's display takes it too: from inside it reads as the same arrived cue the landing shows, nothing odd. The look's keys are Kit.Display's (the house UI kit, b3's, agreed), named for the look | Current |
| 5o-40 | The lift doors' colour (the user, 2026-10-30: "the elevator doors should be dark grey stainless steel"; the hooks agreed with b3 through the director). Done by b4 | Brass landing leaves (`Finish.LiftDoor`), stainless car leaves (`LiftCarDoor`), brass architraves (`LiftFrame`) | **`Kit.Finish.LiftDoorDark`**: Metal (brushed), graphite rgb(62, 64, 67), a new colour the user approved, on the landing leaves (Core.floor) and the car leaves (`LiftCarDoor` points at it). A leaf is one part, so the car's leaves are graphite on both faces: from the cab the doors read as a dark pair set in the light stainless front wall. `LiftFrame` = LiftDoorDark (b3: the architrave's jambs and head as one dark metal portal). Hooks for b3's hall look, at their current finishes: `LiftJamb` (= LiftCarWall, the car's CarJamb) and `LiftHeadInfill` (= LobbyWall, 5o-38's wall over each landing door's head). `LiftDoor` stays the lifts' brass (sills, handrails, diffuser rings, bezels). The cab's interior stays `LiftCarWall` | Current |
| 5o-41 | The held doors' warning strip (the user, 2026-10-30, through the director: an amber LED outline round the lift doors, pulsing while the doors are held). Done by b4 | No signal while a car's doors are held | **An LED strip round every lift door, landing and car** (`Kit.Lifts.HeldStrip`, w 0.08, t 0.04): a `Kit.trimRun` of 3 members up each jamb from the floor and across the head, built by LiftBuild (with the landings and cars, so every floor). On a framed floor (`Kit.Lifts.Floors[key].framed`: 150 and 151, whose doors have Circulation.lobby's architraves) it runs along the middle of the architrave's face; at G and 181 and inside each car it runs tight round the opening on the wall's face. `Kit.Finish.LiftHeldOff` (black Neon, so dark) at rest; LiftClient lerps it on a cosine to `LiftHeldLit` (Neon amber rgb(255, 150, 30), a new colour the user approved) every `HeldPulse` (1.2 s) while the car's `HeldAttribute` ("DoorHeld", bool, on its Cars state) is set: the car's own strip, and a landing's while the car stands at that floor. The lift-board branch sets DoorHeld from its boarding hold and reopen states; until it lands nothing sets it and the strips stay dark. Tagged `HeldTag` (LiftHeldStrip) with LiftCar and LiftFloor. Gates: lifts 0 coplanar and 0 joints at poses 0, 0.5, 1, also with Circulation.lobby's frames built beside them; 6 parts a door pair (3 a strip): 90 parts at the four live floors | Current |
| 5o-42 | The lift doors' seam (the user, 2026-10-30: "There should be a rendered seam in the middle of the elevator door, rather than merging to a single mass."). Done by b4 | The car leaves butted at the door's middle with no gap (5o-33's light-tight cab); the landing leaves (Walls.door's closed pair) stood `JOINT` apart with nothing in the gap, and what showed through it (the graphite car leaf, or the dark shaft) matched the leaves, so each shut pair read as one slab | **`Kit.Lifts.Seam`** (`name` LiftSeam, `w` = `Detail.SEAM_W` 0.1, `d` = `Detail.RECESS` 0.15, `finish` = **`Kit.Finish.LiftDoorSeam`** = `Palette.Hood`, matte black: an existing entry, darker than the graphite leaves): every lift pair, landing and car, has its first leaf stop `w` short of the door's middle and a LiftSeam strip filling that gap, door high, `d` back from both of the leaves' faces (0.1 thick in the 0.4 leaf): from either side a 0.1 wide, 0.15 deep dark reveal between two leaves, and the strip, not a butt joint, closes the sightline, so the shut cab and now the landing too are light-tight. The car's seam stands behind the landing's. Landing: `Walls.door`'s new `seam` option (Core.floor passes it for the LiftDoor pairs; the strips come back with the leaves, so they stay unlocked); car: LiftBuild. The strip is decor (no collision) and slides with its leaf: tagged LiftLeaf with the leaf's LiftCar and LiftShut or LiftFloor, and Lifts tags the landing strips by `Seam.name`. **`LiftBuild.slide` takes the leaf's span** (half the door) instead of reading the part's width, so a leaf and its strip slide alike and the strip parks `COPLANAR_SET` inside the jamb; the landing's first leaf now slides the full half door, its trailing edge 0.02 into the core's south wall at each bank's first door when open (hidden, as the car leaves' 0.02 past the car's side). Gates: b2's gate5o lifts with the leaves not exempt at poses 0, 0.5 and 1, 0 coplanar and 0 joint offenders; the garden at its baseline (PASS; not exempt, the one existing ServiceLiftDoor end gap), and with the landing leaves and strips posed at 0, 0.5 and 1 no coplanar overlap; build_mock_test, circulation_build_test and the lifts' three tests pass. Parts: +1 a pair, 30 in the place (6 cars, 6 doors on each of G, 150, 151 and 181); the Building's landing strips need a Building rebuild (and the G and 181 lobbies theirs) to show | Current |
| 5o-43 | Lift text in one face (the user, 2026-10-30: "Elevator sign font is inconsistent, just use 1 modern font in all the elevator text rather than switch the number to be a unique digital font"). Done by b4 | Floor numbers and key labels in the pixel face (`Kit.Display.Font`), names in the label face | **Every lift text reads `Kit.Display.LabelFont` and `LabelFontWeight`** (GothamSSm Medium): the displays' numbers and names, the directory boards' keys, names and venues, the car panel's floor keys, the car HUD's floor and button labels. The dot-drawn arrow and door symbols stay dots, the LED colours and the inversion are unchanged. Still TextScaled in the same boxes; `Kit.Display.Font` and `FontWeight` are b3's to remove once nothing reads them | Current |

### Open for the place run (5o)

- The Sky Garden pool's look at night, for the user to judge (the basin is BlackStone under 5o-30's water).
- The two-player rides and the dropped checks, in the release check (5o-29).
- The Studio-only looks the step agents listed are in the release check.
- The director's replies to N4 and N5 (5o-13, 5o-14).

## NPCs (2026-10-30, phase 6a builder session b4, offline stage)

Brief: `docs/prompts/14-npcs-prep.md`; the user's answers came through the director in four rounds (brief 14 §5). "(rec)" marks the recommended option, **against rec** the user choosing otherwise. Record: `docs/detail-notes/6a/README.md`.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 6a-1 | Customers as parties or individuals | Parties of 1–6 (rec) / individuals | **Parties of 1–6**, seated together at one table, eating, paying and leaving together; some go on to UMBRA or ECLIPSE (the brand's evening) (rec) | Current |
| 6a-2 | How the NPC count gives way to players | Seat reserve (rec) / 36 less 2 per player | **Seat reserve** (rec): every zone keeps `FreeTablesFloor` tables free; customers at most `Cap` and the seats less `SeatsPerPlayer` per player; parties over it finish early, pay and walk out; nobody vanishes in view | Current |
| 6a-3 | The host | Greet only (rec) / escort | **Greet only** (rec): the host bows to each party at the desk; the party walks itself to its table | Current |
| 6a-4 | Eating, chatting, staff animations | ~10 through the 6e pipeline (rec) / built-in only | **11 keyframed animations** (rec), upper body only, uploaded by the user under the group: Eat, Drink, Chat, Laugh, Toast, Grill, Bow, Cook, Pour, CarryTray, Tablet (ids in `Kit.Npc.Anim`) | Current |
| 6a-5 | Arriving and leaving by lift | Doors open (rec) / appear by the doors | **The doors open** (rec): parties arrive on their first venue's floor, use the stair between venues, leave by lift from the floor they are on. Built as a stub behind b1's lift interface (6a-20) | Current |
| 6a-6 | Staff roster | About 17 (rec) / about 9 / other | **About 17** (rec): host; 4 main-floor servers; 2 lower HWA servers fetching from the service lift; 2 cooks and the pass; bartenders at the glass bar, UMBRA and ECLIPSE's service bar; a hall DJ (Hina stays in ECLIPSE); coat check, security and the VIP host | Current; counts by 6a-30 |
| 6a-7 | Uniforms | By venue (rec) / all black / other | **By venue** (rec): HWA front of house black with a long charcoal apron, the host in a black suit; the kitchen in white chef coats; UMBRA's bartender a black waistcoat over a white shirt; ECLIPSE all black, security in a black suit; no logos | Current |
| 6a-8 | Customer looks | Curated pool of ~40 (rec) / random generator | **A curated pool of 40** (rec), smart-casual evening wear, each used by one NPC at a time, each judged once from captures; all NPCs 1.2× (6e-17) | Current; counts by 6a-30 |
| 6a-9 | The house thins as players arrive | One per player, at least 12 (rec) / two per player, at least 8 / none | **36 less one per player, never under 12** (rec), on top of the seat reserve | Current; counts by 6a-30 |
| 6a-10 | Grill hoods at NPC tables | Keep (rec) / players only | **Hoods drop at NPC tables too** (rec) | Current |
| 6a-11 | NPC speech | Gestures plus the host's line (rec) / customer bubbles / none | **Gestures, plus the host's bubble** "어서 오세요" over "Welcome to DALBIT" (rec) | Current |
| 6a-12 | Staff and players before 6b | Host only (rec) / servers visit too / ignore | **Servers also visit seated players with the tablet**, a look only, no menu, **against rec** (host only); the host greets players too | Current |
| 6a-13 | Which catalogue items count | Any Roblox-made item (rec) / free on sale only | **Any Roblox-made item**, priced, free or off sale (rec); no uploads, nothing third-party | Current |
| 6a-14 | Pieces Roblox doesn't make (apron, chef coat, waistcoat) | Build from Parts (rec) / catalogue only / other | **Built from Parts, welded to the torso** (rec): the apron, the chef coat's front with its apron, the waistcoat (`Garments`); the rest from the catalogue | Current |
| 6a-15 | Shoes | Add a shoe slot (rec) / none | **A shoe slot** (rec): dress shoes for staff and smarter customers, flats and sneakers for the rest; the club's looks unchanged | Current |
| 6a-16 | Scope (the user) | — | 6a ends at built, gated NPCs; no 6b. Place order 5c2, 5j, 5c3, 5d, then 6a | Current |

### Made while building (6a, the integrator's, reported to the director)

- **Shared NPC modules** (6a-17): 6e's body, walking, looks and pit-spot code moved out of ClubLife unchanged into `ServerScriptService.DalbitNpcs` (NpcBody, NpcWalk, NpcLooks, ClubSpots), and one `Claims` registry for every NPC script's seats and pit spots, so house guests dance and sit beside the club's dancers; ClubLife's behaviour is re-gated in Play. The one ClubLife change: its floor rays also ignore `Workspace.DalbitHouse`.
- **Pure logic, offline tests** (6a-18): the party machine, service queue, seating, population, staff and the runtime's rules are pure Luau with tests (run 27, seatgroups 18, life 22, looks 12), including a simulated three-hour evening.
- **Agent radius per route** (6a-19): 2 on the aisles (6e), 1.5 into and out of UMBRA (U10), the stair at either (G1's ceiling is 5).
- **Lift interface with 5o** (6a-20, agreed with b1, the director's call on the stub): 6a calls `ServerScriptService.DalbitLifts.Lifts` (`arrive`, `depart`, tickets with open, done and close); values in `Kit.Lifts`. The stub slides the existing doors client-side (LiftStub), since 6a may ship before 5o; 5o replaces the stub and deletes LiftStub. In the stub, departing guests vanish in the lobby once the doors shut.
- **Swing doors** (6a-21): a walk into or out of UMBRA or ECLIPSE holds the three swing doors open (`HoldOpen`, as the pathfinding gate does), so the bookcases swing for NPCs and the club leaks while they pass. Reported to the user for a view.
- **UMBRA service** (6a-22): the two lower servers also serve UMBRA's tables (the roster has no UMBRA server; its bartender keeps the bar).
- **Seats NPCs don't use** (6a-23): `Kit.Npc.Zones` is an allow-list: the dining zones, terrace, east wing, lower HWA, UMBRA and ECLIPSE. The hall lounge, the garden, the lobbies, 5c2's Nook and HwaExtras are left to players. Player visits only where a server works (not ECLIPSE).
- **Arrival floor** (6a-24): HWA parties arrive on the main floor and are greeted there, so a party seated in the lower private rooms walks the stair down; UMBRA and ECLIPSE parties arrive on the lower floor.
- **Sound with 5d** (6a-25, agreed with b3): 6a sets `WallaLevel` on Sound_Dining, Sound_Hwa and Sound_Umbra from each zone's seated count; NPCs carry the tag `DalbitNpc` for 5d's footsteps.
- **Review** (6a-26): an independent read-only review of the runtime found nine defects, all fixed: repeat evictions, evictions by passers-by, stragglers left standing, ClubLife's rays hitting house guests, a club seat claim released from a party-mate, a server stuck on an unreachable job (`JobCooldown`), a party stuck in Arrive (`ArriveLimit`), a failed rescan never retried, Visits where no server works.
- **Walk back, teleport only when stuck** (6a-27, brief 14 §5 item 5, the user: "NPCs in club should not teleport back to the dance floor if they're not stuck, they should walk back"): `NpcWalk.walkTo` gives up only when truly stuck, with no path or no progress for `StuckTime` (one clock across its re-plans), and returns the reason; the walk timeout and the re-plan count are gone (6e-26's "WalkTimeout reset is the last resort" no longer holds), so a walker making progress is never reset. Callers reset onto a goal only after a walk gave up, the reason warned. A dancer (ClubLife's and the house's) pushed off its spot shuffles back while dancing; pushed off the floor's reach (`WalkBackReach`, past any drift's start) or not back by `DriftTimeout`, it stops dancing and walks back on the navmesh as a plain walk (`NpcWalk.walkBack`), set onto its spot only when stuck. A leaving party gathers in its floor's lift lobby first (`HouseRules.lobbySpot`), each guest walking under the stuck rule, and calls a lift only once everyone is there, so the doors never shut on a missing guest and no far walker is ever set onto anything; the one deadline is on the short step from the gathered party to the door, `Kit.Npc.BoardPatience` (15 s) after the lift came (brief 14 §5 item 6, the director's call). An arriving party not out by `ArriveLimit` (`LiftWait` + `WalkPatience`) is failed, as before. Re-gated in Play with ClubLife (Play checklist item 19).
- **Riding the real lifts** (6a-28, the director's calls, agreed with b1 on 5o's lifts): where the lifts have a street floor (`Kit.Lifts.STREET`, passed as `Kit.Npc.StreetFloor`), an arriving party's car is summoned at the street and rides up shut (`Lifts.arrive`'s `from`), and a leaving party rides down in its car (`Lifts.depart`'s `to`). Once the car opens at the street (`ticket.landed`), Life hands each guest's body to the street (`ServerScriptService.DalbitStreets.StreetGuests`, b4's 5o pedestrians), which walks it out of the hall and along the plaza route and removes it once no player is near, so nobody despawns in view. With no street, or no room there (`Kit.Streets.GuestMax`), the party is removed in the shut car and the car opens empty at the street. A handed-over guest's look is free upstairs at once: the street is about 2,000 studs below, so the two are never seen together. With 6a's own stub (no street floor), nothing changes.
- **The men's body** (6a-29; found in TestPlace, the director's yes for the club): on Roblox's default blocky R15 body, layered tops balloon into boxes wider than the shoulders and the hands show as flat slabs (TestPlace captures of every look at 1.2x, the same unscaled). Every male look, the house's customers and staff, the street's pedestrians and shopkeepers and ECLIPSE's four male dancers (ClubLooks), wears Roblox's Man body (Man Torso, arms and legs: Roblox-made, off sale, checked live), the counterpart of the Woman body the female looks wear; the tops then wrap as they should. Supersedes 6e's "the men keep the default body".
- **NPC counts x1.3** (6a-30, brief 14 §5 item 8, the user: "Increase NPC count in DALBIT by 1.3x", everything including staff): `Kit.Npc.Cap` 47 and `ThinFloor` 16; `Kit.ClubLife.Dancers` 16; the street's walkers 32 (`district_plan.py` `WALKERS_PER_ROUTE` 4 on its 8 routes, the nearest whole number to 31); the staff 22: `ServerDining` and `ServerEastWing` at the pass station, `ServerLowerC` at the service lift, `GlassBartenderB` and `ClubBartenderB` beside the existing bartenders, all in their venue's uniform. Kit and scripts only, no Build change. The lower servers' station runs from the service door to half an aisle short of the fire stair's lower door (Life's `ServiceLift` post), so three stand 4.75 apart rather than 1.5. Seats don't bind: the house's customer seats (`Kit.Npc.Zones` and `Strays`, counted on the mock build) are 585, so the reserve (585 less 6 a player) stays above the floor of 16 to 94 players, and above 5q's Busy floor of 22 (Busy's 66 less one a player) to 93; every zone keeps its two free tables. `Players.MaxPlayers` is the place's, not in the repo. Looks repeat past their pools (customers 40 for 47, dancers 12 for 16, walkers 24 for 32, HWA front of house 7 for 11, ECLIPSE staff 3 for 4), no looks added (5q's nightlife looks will come): a guest takes the least-worn look, one not worn in its party's first venue when it can (`HouseRules.takeLook`); staff wear their uniform's looks in roster order, the extras one worn on the other floor or at another post (`HouseRules.staffLooks`); the dancers keep the looks' two women to each man (11 and 5, `HouseRules.roster`); the k-th walker wears the k-th look, so a twin is always on another route.

## 5q: quality of life (2026-10-30)

Brief `docs/prompts/18-qol.md` (the user's interview of 2026-10-30; "(rec)" marks the builder's recommendation). Each builder adds its own entries.

### Crowd level and club event (b4, made while building, reported to the director)

- **5q-b4-1 crowd level and club event hook** (brief 18 §1 item 3 and §5 item 3; the interface agreed with b3). The crowd level is `ReplicatedStorage.DalbitNpcs.Crowd`'s `Level` attribute ("Low", "Normal" or "Busy"; made by Life with "Normal" when missing; servers write it; an unknown value reads as Normal). It scales `Kit.Npc.Cap` and `ThinFloor` by `Kit.Npc.CrowdScale` (Low 0.5, Normal 1, Busy 1.4, multiplying the Kit values, so a retune of Cap carries through); the seat reserve and the thinning per player are unscaled, so players keep their seats at every level. A rise brings arrivals at the usual gap; a drop only stops arrivals until the house has thinned (`Population.settle` holds the early leavers' ceiling at the old level till then), so nobody is sent home or removed for it. ClubLife's dancers are a fixed named cast with no way in or out, so they are not scaled; the club's share of a level is the house's ECLIPSE parties. The club event is `ServerStorage.DalbitClub`'s `Event` (b3's event mode sets it) and `EventDancers` (written by Life). While `Event` is true every club NPC dances and none sits, ClubLife's dancers and the house's club guests alike (Hina stays at the decks), and `Kit.ClubLife.EventDancers` (set equal to `Dancers`) event-only dancers arrive `EventGap` (3 to 6 s) apart. **Deviation from the brief's "(ClubLife)":** the extras are Life's event parties, not ClubLife NPCs, because ClubLife has no arrival (its dancers are placed at server start); the existing path in through the vestibule, unseen, is the house's: by lift from the street, through the club's flush door and vestibule to claimed pit spots. They are outside the customer ceiling and the early leavers, stay till `Event` turns false, then leave as any club party does (regroup inside the club's door, the lift lobby, a lift down) and are removed out of sight. They wear `EventLooks` (`studio/club/EventLooks.luau`, `ServerScriptService.DalbitClub.EventLooks`), four placeholder copies of club dancer looks until the rave and clubbing picks and their Studio look-check. Offline tests: `run.luau` (the level's factor and unknown names, the scaled ceiling under the reserve, the hold on a drop, the event's arrivals and count) and `kit.luau` (the new keys, the event keys shared between `Kit.Npc` and `Kit.ClubLife`).

### Sit on any seat (b4)

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5q-b4-2 | Sit on any seat (brief 18 §1 item 4, the user's answer) | — | **A "Sit" ProximityPrompt in every Seat** of `Dalbit.Building`, `DalbitDistrict` and `DalbitContext.SkyGarden` (`Kit.Seats.Roots`), added at runtime by `ServerScriptService.DalbitNpcs.SeatPrompts` (no snapshot change). Shown only while the seat has no Occupant, is not Disabled and is free in the shared `Claims` (any owner: a party's table, a dancer's seat), updated by event (Occupant, Disabled, the seat's ancestry, `Claims.watch`), with a `Kit.Seats.Tick` pass only for a root swap; the pure rules are `SeatPrompt` (offline tests `studio/npc/tests/seatprompts.luau`). **The prompt needs line of sight** (`Kit.Seats.LineOfSight`, a seat through a wall a few studs off showed its prompt and a press sat the player through it): it sits on an Attachment `PromptHeight` (AVATAR_H / 4) above the seat's top, and a press raycasts from the player's root to that point, leaving out the bodies and the seat's own furniture (its topmost Model, `SeatPrompt.furniture`). A press is re-checked on the server (free, within `Distance + Reach`) and sits the player with `Seat:Sit`, never taking a seated player's spot; a seated player moves seat. A booth seat closed by the glass (`SeatGroups.bench`) is sat at its open end and slid in with the NPCs' `NpcWalk.slide` when every seat on the way is empty and unreserved, else sat directly; `NpcWalk.slide` now stops, without the hand-off, when the sitter leaves its seat mid-slide (a player jumping off). A player sitting is not a claim (Life sees them by `Occupant`: visits, evictions), but a bench slide claims its target and path seats, with the humanoid as owner, until it ends; a player's presses closer than `Kit.Seats.Tick` are ignored. No seat is marked staff-only or decorative, so every Seat takes one (6a-23: the seats NPCs don't use are the players'). **The default prompt look** (b4's reading of `docs/ops/rules.md` "Screen UI", which names HUDs, panels, menus, banners and the loading screen; the doors' and the lift call's prompts are default too): a Kit.Display custom prompt for every prompt in the place is a question for the director | Current |
| 5q-b4-7 | Two seat-prompt bugs from b1's TestPlace3 Play | — | **The bench slide's cfg**: a press on `DalbitDistrict...CoreG.LobbyFittings.Lobby_bench1` warned `NpcWalk:166: attempt to perform arithmetic (div) on nil and number`, the `cfg.AgentHeight / 2` in `NpcWalk`'s wall check (`sees`, under `floorBy` and `approaches`, from `SeatGroups.bench`): `AgentHeight` missing from the cloned `Kit.Npc`, fixed in `Kit` by b332c51 (in 5q-looks; b1's build ran a Kit without it). SeatPrompts now builds its cfg with `SeatPrompt.benchCfg(Kit.Npc)`, and `studio/npc/tests/kit.luau` checks that cfg has every field the bench path reads; a seat whose bench lookup throws is warned about once and sat on directly from then on. **A lift call always wins its key**: in the G lift hall E sat the player on the bench under the call panel instead of calling the lift. A seat whose prompt point is within `Kit.Seats.CallClear` of a lift call prompt (a panel tagged `Kit.Lifts.CallTag`, at its prompt's Attachment) gets no sit prompt, and the server refuses a press on it (`SeatPrompt.nearCall`, `offered`). `CallClear` is `Kit.Lifts.CallDistance`, the call prompt's `MaxActivationDistance` (set by LiftBuild from Kit, the ProximityPrompt default): a seat within the call's own reach is never offered; one further off keeps its prompt, the nearer prompt taking E where the reaches overlap, so the G hall's benches on the second pier (11.6 from the call prompts, main 8770cd6) stay seats. The wider Distance plus CallDistance would have taken those benches' prompts too. Panels are tracked by the tag's added and removed signals, so ones built after the seats count | Current |

### Emote wheel (b4, offline stage)

The user's answer on the emote wheel (§1, item 4): "a radial menu of the 6a and 6e custom animations suitable for players (cheers, toast, the dance moves), plus the default emotes; stops on movement."

- **5q-b4-3 emote wheel**, built offline, with a Play check still to run. `studio/player/client/EmoteWheel.client.luau` draws it, in the screen-UI rule's look (`Kit.Display`, read from `ReplicatedStorage.DalbitDisplay`: black glass and edge, `LabelFont` in `Led` with `LedDim` unlit, the hovered or playing slice ringed in `RingLit`); `studio/player/client/Wheel.luau` is the pure slice geometry (angle to slice index, tested offline in `studio/player/tests/wheel.luau`); `ServerScriptService.DalbitPlayer.Emotes` publishes `Kit.Emotes` (the `List` and `Groups` as JSON, each `anim` key resolved to its id from `Kit.Npc.Anim`) on `ReplicatedStorage.DalbitPlayer.Emotes`.
  - **Opening:** a small glass disc "Emote" on the right edge, its position in `Kit.Display.EdgeButtons` ("Staff,Emote,Settings", b3's) among the discs the player has, that many button steps above the dance disc's spot (2 for staff, 1 for everyone else; the staff state is the Player attribute `Kit.Atmosphere.Staff.attribute` the sky panel reads, and the button re-places when it changes; `Wheel.slot`), and the key `Kit.Emotes.Key` (B). Tap or click the disc, then tap a slice; no gamepad binding beyond Roblox's GUI selection on the buttons.
  - **Slices:** 17 in three pages the hub steps through, because a phone fits eight chips a thumb wide (`MaxSlices`). Gestures: Toast, Bow, then the default wave, point, cheer, laugh. Dances: the eight 6e moves (Bounce, TwoStep, ArmSway, FistPump, Shuffle, Jump, Spin, HandsUpWave). Classic: the default dance, dance2, dance3. Left out: the work animations (Cook, Pour, CarryTray, Tablet, Grill), the seated guests' Eat, Drink and Chat, and the 6a Laugh (the default laugh stands for it).
  - **Picking:** a press or tap anywhere in a slice's wedge plays it (the angle picks the slice, so a thumb needn't land on the chip); a press outside closes; the playing slice again stops it.
  - **Playing:** on the local character's Animator at Action priority, so it replicates as the player's own and needs no server. Custom emotes are loaded once per character and looped as `Kit.Emotes.List` says (matching `Kit.Npc.Once`; a Kit test checks it). Default emotes play the same way: `PlayEmote` only knows the HumanoidDescription's emotes, so the Animation under the character's Animate script's StringValue of that name (one picked if several; skipped if none) is loaded as a track, looped as the List's `loop` says, so one stop path serves all. It ends when the flat root speed passes `StopSpeed` (1 stud/s), on Jumping, Freefall, Seated or Dead, on finishing, and at respawn. One emote at a time.
  - **Not done on purpose:** ECLIPSE's dance HUD keeps its own playback (looped, kept while walking, speed slider); the wheel does not stop or replace it, so a player who starts one over the other sees the later Action track win. Raised for the director.
  - **Kit:** `Kit.Emotes`; its button spacing and scaling are `Kit.ClubLife.Client`'s by reference (one source with the dance HUD). The Kit test in `studio/npc/tests/kit.luau` checks every anim key against `Kit.Npc.Anim`, the work animations, the page sizes, the geometry shares and `Once`.

### Directory boards (b4)

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5q-b4-4 | Directory boards in every lift hall (the user: "Directory boards in every lift hall (G, 150, 151 and 181), lit in the lift displays' style, listing each floor's venues in Korean and English"). Done by b4, offline, no Studio | Built into the Building's lobbies (a rebuild slot, and none at G and 181, whose halls are the district's and the Sky Garden's) / **built by LiftBuild with the landings** (rec) | **LiftBuild builds them** (rec), in each `Landing_<floor>` at server start, so the change is script-only and reaches all four halls through the one code path (`Lifts.doors` and `Kit.Lifts.Floors` are all it reads; every hall is `Core.floor`'s lobby on the same plan). **Wall:** the west bank's wall (`Kit.Lifts.Directory.Bank` 1) between its middle and north doors (`Between` 2): plan y 136 to 141.5 on the lobby's west face x 58, the board centred at y 138.75, 4.6 studs wide (the 5.5-stud wall less each door's architrave, `LIFT_FRAME_W` 0.3, and `Margin` 0.15), its centre `z` 5 above the floor (eye height, as `PLAQUE_Z`), as tall as its title and rows (about 4.2 studs with four live floors). It is the one wall face in the hall clear of the doors, the displays (over the doors only), the call panels and the benches (both on the wall between the south and middle doors) and the console and floor number (the back wall); the east wall has the same free span. **Look:** the displays' build (`faceplate`: black glass `Finish.LiftButtonPlate` in a brass bezel through `Kit.trimFrame`, a `Finish.LiftScreen` screen `COPLANAR_SET` proud with a self-lit SurfaceGui at the displays' resolution): the title 달빛 DALBIT, then a row per live floor, the highest first: the key in `Kit.Display.Font`, the floor's Korean and English names and its venues in `LabelFont`, all in `Led`; the hall's own floor's row lit (`RingLit`: a backing at `HereTint` and a bar), the other rows at `Rest` transparency. **Venues:** the new `Kit.Venues` (Title, Gap, Floors, `name`, `line`) holds the 150 and 151 venues that were local strings in `Circulation.luau` (150: 화 HWA, ECLIPSE; 151: 화 HWA), and `Circulation`'s directory and stair plates now read it with their text unchanged (so the Building's snapshot is unchanged); G and 181 have no entry, so their rows show the floor's own names (거리 STREET, 하늘정원 SKY GARDEN). Sizes in `Kit.Lifts.Directory`; 6 parts a board (glass, 4 bezel members, screen), 24 with four halls; `COPLANAR_SET` kept off every wall face. The lobbies' static Directory plates (150 and 151, on the south wall west of the core door, x 58 to 62 at y 118) stay: a different wall, no overlap | Current (gates pass offline; Play glance pending) |

### VIP dancing floor (b4, made while building, reported to the director)

- **5q-b4-5 the VIP dancing floor** (the user, through the director). ECLIPSE's VIP ledge's open floor, between the booths and the rail stools, is a small dancing platform: `Kit.ClubLife.VipDancers` (5, the user's 4 to 6) ClubLife dancers dance there all the time and never sit, and the club event adds `VipEventDancers` (3) event-only dancers, filled before the pit's, by lift with the rest. They are ClubLife's dancers' kind: claimed spots (`Vip:` keys in Claims), pushable, drifting between the floor's spots and walking back when displaced, the same gait; each dancer keeps to its own area, the pit or the VIP floor. Looks: `EventLooks` (placeholders until the rave and clubbing picks). The dancers use b3's VIP dance inlay (vip-1 below): `Kit.ClubLife.VipFloor` is `Plan.CLUB_VIP_DANCE`, and the spots (`ClubSpots.vipSpots`) are exactly its eight tile centres, `Plan.CLUB_VIP_DANCE_SPOTS`, keyed in Plan's order. The always-on dancers take a free one of `VipPreferred` first (b3's six: indices 1, 2, 3, 6, 7 and 8, the south row's three western tiles and the north row's three eastern ones), any free tile otherwise; drifts and the walk back after a push are unchanged, among the eight. The event's three take whatever tiles are free, so 5 + 3 fills all eight while the event is on (a Kit test checks `VipDancers + VipEventDancers` fits the spots). The aisles round the inlay (7.0 to the booths, 6.9 to the stools) carry the walk, so there is no lane through the floor, and no run-time filter against the VIP seats' approaches: a seat's approach stands `ApproachGap` past its edge, and every tile centre is more than `ApproachGap` plus half a `SpotSpacing` from the booths' open fronts and the stools (a Kit test).
- **5q-b4-6 screen UI in English only** (the user, 2026-10-30: "remove all korean text from the HUD UI, english only"). The emote wheel (button "Emote", chips and hub one centred English line: `Kit.Emotes.ButtonLabel`, `LabelShare`, `name` in `Groups` and `List`, the `ko` fields and `ButtonKo`, `LabelKoShare`, `LabelEnShare` and `HubTop` removed) and the dance HUD (disc and row "DANCE", `Kit.ClubLife.Client.ToggleTextSize` removed) show English only; the lift HUD is b3's. The host's 3D speech bubble, the directory boards and the lift displays stay bilingual.

### Staff tools (b3, offline; brief 18 §1 item 3 and §5 items 1, 3 and 5)

Branch `qol-staff` from `gate-5q-all`. Script and Kit only, no Build change except one guard in `ClubRig` (a template: it reaches the Rig at the next rebuild, with the 5q ClubRig changes already waiting for one). The loading screen (§1 item 4) went to another session.

- **5q-b3-1 music controls**: the hall DJ, HWA and ECLIPSE (`Kit.Sound.Staff`, the director's call), skip, pause and resume, pick a track, server-wide. `Playlists` gains `pause`, `resume`, `setList`, `paused` and `list`; its verbs drop quietly for a zone not yet started. **Pause** is an attribute on the playlist player, `PausedAt` (the seconds reached, set before the server's `Stop`, so a client that sees the stop already holds); the server's token is bumped so the next track's preload and start are called off. **Resume** re-enters `play` with that offset: `TrackStart` is set `PausedAt` before now, `PausedAt` cleared last, the next track scheduled from the new start (`Transport.loadAt`). Every track start clears `PausedAt`, so a skip or pick while paused plays. The arithmetic and the client's rule are the pure `ReplicatedStorage.DalbitSound.Transport` (offline tests `studio/sound/tests/transport.luau`); `MusicSync` holds a paused copy stopped at `PausedAt`, seeking only past tolerance as it does while playing. **Cue maps**: `ClubRig` doesn't step `ClubCues` while the player carries `PausedAt`, so no cue fires in a pause and the reader carries on from the same place on the resume (a seek there re-indexes it as any seek); two cues tests cover both. On an unmapped ECLIPSE track the loudness detector sees the resume as it sees a track start. For the panel (the players stream), `SoundSync` carries `Track_<zone>`, `Paused_<zone>` and `List_<zone>`. Pick chips are labelled by `Kit.trackTitle(key)`, the asset's library name without its credit (all English).
- **5q-b3-2 crowd row**: `("Crowd", Low|Normal|Busy)` and `/crowd` write `ReplicatedStorage.DalbitNpcs.Crowd`'s `Level` (b4's, 5q-b4-1); the staff server never makes it, and a request with it absent only warns. The panel's order is `Kit.Atmosphere.Panel.CrowdLevels`, asserted to be exactly `Kit.Npc.CrowdScale`'s keys.
- **5q-b3-3 announcement banner**: the panel's text box and SEND (or Enter), and `/banner <text>`. The server folds the text onto one line, at most `Kit.Atmosphere.Banner.Max` (100) characters, filters it with `TextService:FilterStringAsync` then `GetNonChatStringForBroadcastAsync` (a failure, or an empty result, refuses it with a server warning and nothing shown), and sets SkySync's `BannerText` and `BannerAt` rather than firing an event, so a player joining while it is up sees it. `ReplicatedStorage.DalbitSky.Banner` (every client) shows it at the top centre: black glass, a lit ring, `LabelFont` in `Led` (the one-font rule), wrapping past `MaxWidth` 0.8 of the screen, fading in and out over `Fade` 1 s round `Hold` 8 s, scaled by the viewport's height as the panel.
- **5q-b3-4 event mode**: one chip (lit while on, SkySync's `Event`) and `/event [on|off]` ("/event" alone flips it). The pure `StaffRules.event` keeps a copy of what is in force (the sky cue, the `Kit.Sound.Party` zones' lists, the crowd level, `ServerStorage.DalbitClub`'s `Event`) and returns the event's state: sky `Night`, the party lists, crowd `Busy`, the club's `Event` true (`Kit.Atmosphere.Event`); off returns the copy. `Playlists.setList` keeps the playing track when it is on the new list (so ECLIPSE playing a party track isn't cut, nor its cue map) and draws its successor again from the new list (a switch inside the last `Sync.lead` seconds can leave a gap of a load at that track's end), else starts the next at once. The club's `Event` is written as a boolean always, so a restore never clears b4's attribute. **Party lists** (`Kit.Sound.Party`): ECLIPSE `EclipseDarkTechno`, `EclipseDarkHouse`, `EclipseTechnoPulse` (the user's, each with its cue map); the hall the same set until the user's audition of upbeat house tracks fills its own list. A track off a zone's own `Kit.Sound.Playlists` list plays at the zone's built track's volume (the hall's 0.5, not ECLIPSE's 0.8), so a borrowed list keeps the room's level.
- **5q-b3-5 ECLIPSE hard techno** (brief 18 §5 item 9; the user accepted all five audition candidates, docs/ops/audio-audition.md): `Kit.Sound.Party.Eclipse` is the hard set (Industrial Heartbeat, Gravity Pulse Through Endless Darkness, DARK MATTER Hard Techno, Acid Wasteland, Hardstyle by Kosinus), the one list both modes use. Normal nights play `Kit.Sound.Rotation.Eclipse` (the club set, then the hard set) with the hard set at `Kit.Sound.PartyShare.Eclipse` 0.3 **of plays** (b3's call: the draw sets it directly and it holds whatever the tracks' lengths), never two hard tracks running; the pure `DalbitSound.Shuffle` draws it (a hard track after a club one at share / (1 - share), so the long-run share is the Kit value), tested by `studio/sound/tests/shuffle.luau` and on Kit's values in `studio/sky/tests/staff.luau`. Event mode plays the hard set alone; off restores the mix. Staff can pick any hard track (it is on the list in force). Cue maps pending (b4 logs, b3 picks); until then each runs ClubRig on its loudness detector, and the cues gate warns rather than fails.
- **The request** (`Sky.server`): every target is now an `ok` reader of the value (the old cue lists through `StaffRules.cue`), a `chat` reader of a command's words after its alias and a `set`, so `/music hall pick dark techno` and `/banner` with spaces go through the one `request` (strings, staff, `Staff.gap`). Pure rules in `ServerScriptService.DalbitSky.StaffRules`, offline tests `studio/sky/tests/staff.luau` (with Kit's published values: the zones, the party lists and their cue maps, English titles, the crowd order).
### Upscale Nightlife looks (b4, offline; the Studio look-check still to run)

- **5q-b4-6 the looks lean to nightlife** (brief 18 §5 items 3 and 7, the user: "Upscale Nightlife"). ECLIPSE draws an upscale club set only: sleek black, tailored cuts, statement jackets (white collared leather, a red trench, pinstripe), a few harnesses; no hoodies, bucket hats, cargo, sneakers, brands or logos. **Data:** ECLIPSE's looks move into `studio/club/ClubLookData.luau` (pure data, as HouseLookData), which `ClubLooks` and `EventLooks` now only wear, so the offline tests load them. The pit has 16 looks (11 women, 5 men; it had 12): Yeonwoo, Sayaka and Lan, Kaito added, and Jiwoo, Aoi, Jiayi, Minjun, Sota and Dohyun re-dressed out of their hoodies, grey tees and white-shoe jeans with their faces, hair, skin and builds kept; Hina keeps her approved look. `EventLooks` holds 12 real event looks (8 women, 4 men: Nara, Haerin, Sena, Yuki, Hyewon, Soomin, Ayaka, Lina, Ren, Jihoon, Haruto, Jun) in place of the four placeholders. The house's customers are 56 (were 40): 16 going-out looks (Seoa, Jihye, Yewon, Sohee, Gaeun, Lea, Hyein, Sofia, Yoojin, Jaewon, Minseok, Hyunjin, Chanwoo, Theo, Rafael, Sungho), and the 16 looks in sneakers, canvas shoes or work boots re-shod in flats, dress shoes or combat boots (Bora also re-dressed out of the raglan tee). The street's pool is 32 (was 24): 8 night-out looks appended (Seorin, Dayeon, Hyosun, Bella, Kangmin, Felix, Yongjun, Andre). **New catalogue items** (each checked on the economy details endpoint: creator Roblox, the asset type of its slot): Military Boots - Black (bundle 930: 9614836327, 9614841343; 5o's street looks already wore them), Dress Shoes - B&W (bundle 913: 8044838872, 8044840214), Trench Coat - Red 7192535654, Collared Leather Jacket - White 7192546798, Pants-StraightLeg-Red 7192675256, Wetsuit Pants - Black 9120251003. **Harness:** no Roblox-made harness exists (the catalogue's are parachute and camera harnesses), so it is a new Part garment, `Garments`' `Harness` (a band round the waist, two straps up the chest, over the top of each shoulder on the trapezius, clear of the neck, and down the back, a chest strap and a ring, on UpperTorso; 12 parts), in `Kit.Npc.Garments.Harness` (Palette Hood, matte black), `HarnessRing` (Palette Stainless) and `HarnessFit` (its fit fractions; the band narrower and shallower than the chest so it hugs the waist); `ClubLooks.build` now dresses garments as `HouseLooks.build` does; it is never worn under a jacket. No mesh top, sheer top, thin chain or black blazer turned up in the keyword and subcategory searches; the user accepts them missing, the Business Coats standing in for the blazer. **Tests:** `studio/npc/tests/lookrules.luau` holds the shared deny-lists (logos; daytime pieces; daytime colours kept out of ECLIPSE only); `looks.luau` checks ECLIPSE's counts, its 2:1 with one head per presentation (HouseRules.roster's kinds), that the pit and event looks wear nothing daytime, off-colour or with a logo and the customers nothing daytime or with a logo, and every twin rule across the house, the club and the event; `kit.luau` checks the pools cover `Kit.Npc.Cap`, `Kit.ClubLife.Dancers` and `VipDancers`. **The house's parties at ECLIPSE** draw the customer pool, now all evening wear (the user's answer). **Twins:** customers none at Normal (47 of 56), 10 at Busy (66); the pit none; the VIP floor none outside the event; in the event its 5 and the 19 extras (24 wearers) share the 12 event looks, about two each but unevenly, since ClubLife's VIP roster and Life's extras keep separate wear counts (the extras alone: 12 once, 7 twice); the street none. 
  - **After the Studio look-check** (brief 18 item 11, the user): Chunky Boots (bundle 1022, assets "Karlie Kloss Boot", 12851649932 and 12851653223) carry a white bracketed "K" tag on the back cuff, so the user chose to swap them: their 14 wearers wear Military Boots - Black, and both ids are on the logo deny-list. The harness's shoulder straps rose to the chin and its band stood off as a box: they now cross the shoulders' tops at `HarnessFit.Shoulder` and `StrapX`, and the band hugs the waist. Yuna, Yerin, Gaeun, Donghyun, Oliver and Camille read as daywear (a pale floral skirt, white ruffle skirts, green trousers, cream knit, tan flats and cognac shoes) and are restyled darker, keeping face, hair, skin and build; Hana's green trousers go black with them. The deny-list gains light and printed skirts and green trousers (DAYTIME), so the tests catch them.

### ECLIPSE B2B DJs and the cue signal (b4, offline; the Play check and the look-check still to run)

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5q-b4-8 | ECLIPSE B2B DJs (brief 18 item 14, the user: "during events in eclipse, there are 3 DJs (they are doing DJ B2B). Have them constantly swap "primary" dj, where the other DJs either hype up or jump, and occasionally contribute to the DJ set"). Done by b4, offline | — | **The booth fits three, unchanged** (checked first, from Plan and Kit, asserted in `Kit.ClubLife.B2B`): the DJs stand on the line x 232 (Hina's spot, midway between the console's back x 227 and the platform's east edge) between the speaker stacks' inner faces y 156 and 184; a body is 4.8 by 1.2 at `NpcScale` (R15's shoulder span 4 and depth 1 at width scale 1, every DJ look narrower); the deck y 170, stint spots y 165.2 and 174.8 (shoulder to shoulder with the primary, at the players or the FX laptop), hype spots y 160.4 and 179.6; a handover's walkers pass on lanes x 229.6 (outgoing) and 234.4 (incoming); clearances 2.0 to each speaker stack, 0.64 to the console's monitors, 0.70 to the LED wall. **The schedule** (`studio/club/B2B.luau`, pure, offline tests `studio/club/tests/b2b.luau`): a phrase is `PhraseBeats` 32 beats (8 bars of 4/4) at the track's tempo; with a cue map the tempo is its median drop spacing folded into `TempoRange` 100-200 BPM (the mapped tracks read 120 to 127) and every drop is a phrase boundary, the grid running a phrase at a time between drops (a point under half a phrase before a drop gives way to it) and back from the first drop; breaks, bursts and builds leave the grid alone. **The tempo**, in order: the track's published BPM (`Tempo_<key>` beside `CueMap_<key>` on `ReplicatedStorage.ClubLife`, `Kit.ClubLife.TempoAttribute`; b3's, pending the user), else its map's drop spacing, else `NominalBpm` 140 from the track's start: **no beat grid reaches the server** (ClubRig's Beat and Drop are client-local attributes). The track changes are the drop signal's clock's (`CueClock`). The primary hands over every `HandoverPhrases` 2 phrases or at a track change, whichever comes first (the count restarts each track; one with under a phrase left is left to the change); **round-robin** Hina, Yena, Riku, so nobody is primary twice running (alone, a DJ stays). The others dance the club's `Dances` with the DJ reacts and play `DropMove` (Jump) on each drop; a stint (`StintChance` 0.5 every `StintGap` 20-40 s, `StintTime` 8-16 s) walks one to the stint spot on its side to play `StintMove` (DjDecks). **Event hook:** ClubLife's own listener on `DalbitClub`'s `Event`. **The way in and out (the user's answer, brief 18 item 14: the service lift)**: the lower service lift's door is a fixed closed door (`Core.luau`'s `ServiceLiftDoor`, `Walls.door` kind "closed", no car behind it), so Yena and Riku appear in front of it, at Life's `ServiceLift` pickup (`HouseRules.post` on the door's north face, `Kit.Npc.AisleGap` out), only while no player's head has a clear line to that spot (a raycast past the characters and NPCs). They walk on the navmesh (`NpcWalk.walkTo`, set onto a goal only when truly stuck) through Plan's walk targets: the club's flush door (outside), the vestibule, the DJ's front, and the booth's end on their side (between the console's end and the speaker stack); **there is no south aisle** in the plan, so the navmesh picks the way across the club from the vestibule east to the DJ's front, past or through the pit. The booth is closed to guests (no path reaches it), so the last two legs, onto the plinth at the hype spot's x and along to the hype spot, are scripted on the anchored root. When `Event` turns false any stint ends, Hina takes the deck back, and they walk the same legs back out and are removed in front of the service lift once no player sees it; an event that changes while they walk turns them round at the next route point (`B2B.route`, `B2B.leg`, tested in `b2b.luau`). **Play check:** the scripted step through the booth's end crosses a 2-stud gap (console end to speaker stack) holding a haze machine, narrower than a body (4.8): it will clip; a clean walk needs a Building change there (rec: drop that end's haze machine and open the gap), not made. **Looks** (`ClubLookData.B2B_LOOKS`, role DJ, black headphones as Hina's; ids already in ClubLookData, each checked live on economy.roblox.com: creator id 1, Roblox, the asset type of its slot): Yena, a charcoal pinstripe blazer (8516648620) over a black tank (11625093004) and black leggings (9120251003), Military Boots (9614836327, 9614841343), Black Headphones (10467314620), Wavy Middle Part - Black (9244111257), Classic Female - Face (4018627046), honey skin; Riku, a black leather jacket (7192549218) over a black knit (9240757332) and slim black trousers (8721962419), Dress Shoes - Black (8044843668, 8044852814), Black Headphones and Thick Rimmed Glasses 3.0 (62690529), Short and Sleek - Brown (6993758617), Man Face (86487700), tan skin. Sonnet look-check in Studio pending | Current (offline; Play check pending) |
| 5q-b4-9 | The club's server-side cue signal (the contract agreed with b1 through the director) | — | **`ServerStorage.DalbitClub.Drop`** (`Kit.ClubLife.DropSignal`), a BindableEvent made by ClubLife when missing and fired by it alone, **once per cue entry** of the playing ECLIPSE track's map (`Kit.ClubLife.Cues`) as its time passes, with one table `{ track = <Kit.Sound.Assets key>, kind = "drop" \| "break" \| "build" \| "burst", time = <cue seconds>, peak = <bool> }`. **Peaks** are a flag on a drop, not a kind: the entry `76.10 drop peak` (`ClubCues.PEAK`; `ClubCues.parse` reads it, any other trailing word or a peak on another kind is skipped with its usual warning; `cues.luau` tests it); no map carries one yet, so `peak` is false. **Timing on the server**: the position is `Transport.at(TrackStart, PausedAt, GetServerTimeNow())` of the ECLIPSE player; the pure `CueClock` (`studio/club/CueClock.luau`, tests `studio/club/tests/cueclock.luau`) takes the cues in the window (last position, position], so a cue exactly on a tick fires once; a new key or the same key restarted is a track change and opens the window at the track's start when within `SeekJump` of it; joining mid-track or a seek skips what passed; paused, nothing fires. **No detector fallback**: a track with an empty map fires nothing (today the event's party list has no maps, so nothing fires during the event until they are added). The B2B's track changes use the same clock; the hype DJs' drop move listens for `kind == "drop"`; the primary's hands-up stays ClubShake's on each client, now by `DjRole` | Current |
| 5q-b4-10 | Early DJs (brief 18 item 24, the user: "Occasionally, a DJ should already have entered earlier and is just lounging in the club waiting for the event to start"; the director's details) | — | **Before an auto event night** each B2B DJ comes in early with `Kit.ClubLife.B2B.EarlyChance` 0.4, at a lead drawn once a night uniformly inside `EarlyHours` 1 to 3 in-game hours before its dusk (`EarlyWindow`: the hours times a cycle of `Kit.Atmosphere.Segments` over 24). **The scheduler is pure**: `studio/club/EarlyDjs.luau` takes the seconds of running sky to the next event night's dusk (b2's `NightCount.untilEvent`), whether the dark event night is cancelled, a seeded rng and the Kit values, and returns per DJ whether it should be in the club now; the draw is made on entering the window and forgotten outside it (each night draws afresh); a server starting inside the window, or a sky jump past the lead, brings a drawn DJ at once; a jump back out sends it away; a held sky freezes it; tests `studio/club/tests/early.luau` (8). **The glue** (`ClubLife`'s `nightClock`) requires `ReplicatedStorage.DalbitSky.NightCount` (b2's, `origin/auto-event` da9c6f1, not on main), reads SkySync's `NightCount` (`EventNights.CountAttribute`), `HoldAt` and `CycleStart` and takes the period, dusk and dawn from `Kit.Atmosphere.Segments` and `Kit.Atmosphere.Night` as the sky server does; anything missing (main today) and early arrivals are off, every event a walk-in. **Auto or staff**: an event with SkySync's `EventLocked` false is a staff event, unforeseen, so both DJs walk in; a dark event night whose auto event isn't running (staff ended it) is cancelled and sends an early DJ home. **The lounge**: the VIP floor's dance inlay tiles (`Plan.CLUB_VIP_DANCE_SPOTS`, the VIP dancers' spots), any free one claimed in `Claims` as the dancers do and clear of players (`freeSpot`): standing spots no player sits on. An early DJ comes by the service-lift route to the vestibule, then to the tile, faces the pit and plays `LoungeMoves` (Drink, Toast from `Kit.Npc.Anim`) every `LoungeGap` 8 to 20 s; with every tile taken it waits in the vestibule. At the event's start it walks from the tile to the DJ's front and on into the booth | Current (offline; Play check pending, and NightCount reaching main) |
| 5q-b3-6 | Peak flags and tempos for every ECLIPSE track (brief 18 item 16, the director's go, for b1's dance set; b3, offline) | Peaks: by contrast (jump) / **by post-drop level** | **Peaks:** each map flags its 1 or 2 biggest drops `"t drop peak"` (`Kit.ClubLife.CuePeaks` 2): the drops with the highest post-drop level, the mean rms over 0.6 to 2.6 s after the drop (pick.py's window), a second only within **2%** of the first (no map has a third inside it), then a musical check (not the kick's first entry after the intro). Tool `tools/peaks.py`. Peaks: Modern Techno 96.05; Dark Techno 330.50; Dark House 63.10; Techno Pulse 45.70 and 152.05; Minimal 30.25 and 90.60; Industrial Heartbeat 155.30 and 241.90; Gravity Pulse 79.40; Dark Matter 230.65; Acid Wasteland 131.80 (13.80 is higher but the kick's entry after the intro); Hardstyle 92.60 (9.90 is within 2% but the first drop, 10 s in). **Tempo:** `Kit.ClubLife.Tempo[key]`, one BPM a track (both lists, asserted in Kit inside `B2B.TempoRange`), its main section's (the top peak drop to the next break or drop of cues.md's All string), measured as Acid Wasteland's placed-burst beat (the rms autocorrelation on a 5 ms grid summed at 32 beat multiples) with a fold drift check; tool `tools/tempo.py`: 120.00, 122.00, 122.00, 126.17, 127.21 (club set), 133.02, 144.18, 150.00, 138.90, 151.00 (party set, in Kit's order). Techno Pulse and Minimal speed up through the track (126.05 to 127.56, 127.21 to 128.34), Gravity Pulse's early sections run faster (to 145.99), Acid Wasteland's first section 137.44; the rest hold to 0.05 BPM. **Published** by ClubLife with the other client values: Kit puts each in `Kit.ClubLife.Client[TempoAttribute .. key]` (`Tempo_<key>`) beside `CueMap_<key>`, and ClubLife sets every Client entry on `ReplicatedStorage.ClubLife` at start (no server change). cues.md carries the flags in both strings, a "peak:" note with the numbers, and a Tempo line a section; `cues.luau` checks 1 to CuePeaks peaks a map, each a drop, and every track's Tempo (two decimals, in range, equal to cues.md's line) | Current (offline; the ear check of the peaks with the cue maps') |

## VIP dance inlay (2026-10-30, b3, brief 18 §5 item 8)

The user's choice: a lit floor inlay in the VIP ledge's middle standing area for 4 to 6 of b4's ClubLife dancers,
pulsing on the cue map. Branch `vip-floor`, offline; it waits for a rebuild slot.

- **Extent** (vip-1): `CLUB_VIP_DANCE` (178, 105, 194, 113), 16 x 8, on the ledge's centre line (between the VIP
  speaker pair) and halfway from the booth fronts (y 98) to the rail stools (y 119.9), on whole studs; the ledge is
  one EclipseFloor sheet with no tile joints, so whole studs are its grid. Four by two 4-stud tiles
  (`VIP_DANCE_TILE`, asserted at least ClubLife's `SpotSpacing`), a dancer's spot on each tile's centre
  (`CLUB_VIP_DANCE_SPOTS`, eight, so a crowd of 4 to 6 has free spots to drift to; during the club event the
  event's three dancers fill the rest, 5q-b4-5). Registered as an item (its dancers block the way), so the walk
  check proves the aisles round it: 7.0 to the booths, 6.9 to the stools, 12 to each side rail (the restroom
  door's way).
- **Build** (vip-2): the ledge's top is cut round the hole (`Surfaces.minus`, four Ledge pieces); the `VipDance`
  model fills it with a well floor (EclipseFloor) up to `VIP_DANCE_T` (CLUB_LINE) under the top and eight ClubLine
  `DanceTile`s flush with it, `VIP_DANCE_JOINT` (LED_GAP) apart, built at LED_DIM, collidable, no lights. Locks:
  structural (a floor people walk on, as the pit's nosings with their steps); ClubRig still sets their
  Transparency. No joint-gate exemption: tiles are level plates, not members.
- **Pulse** (vip-3): a self-contained block at the end of ClubRig reading the club signal it already publishes
  (Drop, Burst, Swell, Beat), so the cue map and the detector fallback both drive it; values in
  `Kit.ClubLife.Client` (`VipDance*`), tunable without a rebuild. Reduce motion reads the player attribute that
  `ClubLife`'s `ReduceMotion` names (Kit.Settings), as the rest of the rig does, and holds a steady
  `VipDanceStill` glow.

## 5g, item 1: the Sky Garden's lit ceiling art (2026-10-30, b2)

Brief `docs/prompts/16-sky-garden-ceiling-art.md` (the user's answers in its §1, §1a and the v3 previews' answers); research `docs/detail-notes/5g/ink-research.md`; README §27. The user's answers came through the director; "(rec)" marks b2's recommendation, **against rec** the user choosing otherwise. Rows 5g-a and 5g-i to 5g-l record the user's answers, 5g-m b2's Play calibration (the addition to 5g-f), and 5g-b to 5g-h are b2's calls under the brief's standing yes. Offline in the `5g-ceiling` worktree; the build is not yet in DALBIT (the place run follows the publish, Build5o.garden then the swap). Gates: `studio/gates/tests/skyceiling_test.py` ALL PASS (7,685 tiles, 72 seams, 8 collars, 9 spill lights, every tile's top at CEIL and 0.1 thick, none over a cut-out, 14 Atomic sub-models), `skyceiling_plan.py` checks PASS, and the garden's joints and coplanar gate (b2's gate5o harness) 0 offenders, 0 overlaps.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5g-a | The exception (the user, brief 16 §1) | Keep README §1's no-neon and §9's one-warm-colour rules / an exception for this ceiling | **An exception for the Sky Garden's lit ceiling art only**: tiles in many colours, **Neon at night only**, SmoothPlastic by day (5g-m). Lighting and Palette stay frozen: the exception is this ceiling's, its colours live in `Kit.SkyArt` and no Palette or Lighting value changes. Recorded in README §1, §9 and §27 | Current |
| 5g-b | Seams: gaps or strips | Gaps between the panels / strips under the tile edges | **Strips**: `Kit.Detail.SEAM_W` wide along the 10-stud panel lines, the paper darkened by `Kit.SkyArt.Seam`, centred on the tile edges they cover, under the tiles. Gaps would show the bare slab and leave end gaps the joints gate flags. The strips along plan x are `COPLANAR_SET` deep and those along plan y twice that, so their visible faces lie in two planes and the two sets are two joint families: they never pair at a crossing | Current |
| 5g-c | The brass frame and the columns (brief 16 §1a item 11) | A flat brass line / a line plus a collar on each column | **A `Kit.trimRect` frame, `BRASS_LINE` wide and `BRASS_LINE_D` deep, round the plate and round the core**, under the tiles and over the seams' ends; its outer faces `COPLANAR_SET` past the plate's edge and its inner faces `COPLANAR_SET` inside the core's outer faces, so no face lies on a tile's edge or a core wall's. **A brass collar disc on each of the 8 junction columns**, out to its cut cells' farthest corner (`SkyCeilingPlan.COLLARS`) plus `BRASS_LINE`, covering the tiles' stepped notch round the column and the seams' ends there | Current |
| 5g-d | Locks (the 5s rule) | Everything structural / the lights editable | **The tiles, seams, frame and collars are structural** (a fixed finish on the soffit, none touched in play); **the spill's carriers and lights stay unlocked**, as the garden's lights | Current |
| 5g-e | The spill (brief 16 §1a item 7) | A few wide lights / many small ones; the carriers at the soffit / below it | **9 `Kit.Light.SkySpill` SpotLights** (Bottom face, Brightness 0.8, Range 60, Angle 120, no shadows) on a 3 x 3 grid over the plate (`SkyCeilingPlan.SPILL`), on hidden, fully transparent carriers. A light's Range stops at the engine's 60 studs, short of the soffit's 67.8 over the floor, so **the carriers hang at `Kit.Detail.SKY_SPILL_REACH` (0.75) of the Range over the floor, 22.8 studs below the soffit**; `SkyCeiling.spill` asserts the Range reaches the floor and the deck's boards and the carriers stay under the tiles. Built off; the client lights them | Current; whether 0.8 reads as a soft wash is a Play look |
| 5g-f | The night glow (brief 16 §1a items 8 to 10) | Server-driven / client-side | **Client-side: `SkyCeilingGlow`** (RunContext Client, cloned into the SkyCeiling model, the `Kit.SkyArt` values the model's attributes), so nothing replicates. It reads ClockTime, wakes at `Kit.SkyArt.WakeAt` (the garden lanterns' hour, DayNight's) and sleeps at its dawn mirror, ramping over `RampS` (120) seconds, eased; a staff time jump ramps too. **The paper drifts on the clock**: Dusk at the night's start, Deep at its middle, Predawn at its end, each key times `NightGain` 1.25 (each channel clamped at 255: red clamps at dusk and predawn, so the tone runs a touch cooler than a pure 25 % gain); the inks are K over the paper at their coverages, the indigo keeps its day ratio, the ochre and pavilion hold, the moon and seal take `MoonNight` and `SealNight`, the halo and seams follow the paper. **Night rain** (RainLevel) dims the glow and the spill by `RainDim` (0.35) and draws each colour `RainSoft` (0.3) toward the paper. **Throttled**: a role recolours only when a channel moves `Recolour` (2 of 255) or its material changes, at most `Batch` (300) tiles a frame. The materials and the Neon calibration are 5g-m | Current; the script's arrival under streaming (it sits in a non-Atomic model) and the glow in Play are the place run's looks |
| 5g-g | Tiles, names and the plan export | One name per tile / a name per role | **Each tile is named by its `Kit.SkyArt` role** (Paper, Ink1 to Ink6, Indigo, Ochre, Moon, Halo, Seal, Pavilion; Seam for the strips) **and tagged `Kit.SkyArt.Tag`** ("SkyCeiling"); the client finds tiles by the tag as they stream in and recolours them by name. **The plan export (`SkyCeilingPlan`, generated by `skyceiling_plan.py`) holds the rectangles as role indices, 10 rows to a line**, because the one-name-per-line form was over Studio's 200,000-character Source limit. The client template is `SkyCeilingGlow`, not `SkyCeiling.client`, which would sync as a second instance beside the module and let SkyGarden's optional require pick up the Script | Current |
| 5g-h | A weakness in the coplanar gate (b2's finding) | Fix `Kit.Joint.coplanar` now / record it | **Recorded, not fixed here**: `Joint.coplanar` marks a pair as seen at its first overlap, so where that overlap is hidden (a strip's top buried under a tile) the same pair's visible overlap is never examined. With both seam sets put at one depth as a test, the joints audit caught it (32 tee offenders) and the coplanar pass still read 0. So the seams' freedom from z-fighting rests on their two depths (5g-b), not on the gate. A candidate fix: don't set `seen` when the overlap is hidden | Open (Kit change for the director) |
| 5g-i | Placement, imagery, behaviour, method and research (the user, brief 16 §1 items 1 to 5) | Placement: the soffit (rec) / a canopy; imagery: painted maple branches (rec) / a Korean ink landscape; behaviour: glow at night with a slow drift (rec); method: a parts mosaic (rec) / uploads | **The soffit over the Sky Garden** (the junction deck's underside at `SkyGardenPlan.CEIL`, 67.8 over the garden floor); **a Korean ink landscape (sansuhwa)**, against rec; **glow at night with a slow drift**, waking with the city lights; **a parts mosaic**, no uploads. And research first: five Sonnet strands with online search (Jeong Seon, An Gyeon and the Joseon masters, technique, palette, contemporary light art), synthesized in `docs/detail-notes/5g/ink-research.md` (its §6 is what we chose) | Current |
| 5g-j | The lighting (the user, brief 16 §1a items 6 to 12, all as rec) | — | **A bold glow** like the reference photo, softer than the club; **soft colour spill** on the deck, pool and guards in the art's tones; **a drift** from the shared sky clock; **an unlit ink painting on pale paper by day**, waking with the city lights at dusk, **dimmer and softer in rain**; **an even, lit-silk glow with thin dark seams**; **a thin brass frame** round the art, the core and the columns; and the garden's own lights dimmed a touch at night so the ceiling leads. Item 8's cool silver-blue night is superseded by 5g-l | Current; the garden-lights dimming (item 12) is `Kit.SkyArt.GardenDim`, applied by SkyCeilingGlow |
| 5g-k | The image (the user, after the v3 previews, brief 16's answers 2 and 5) | v3 pre-stretched along the deck's view line (answer 2, rec) / v4 not stretched | **v4: Jeong Seon's Geumgang jeondo as a medallion painted straight onto the soffit**, not anamorphically pre-stretched: pale granite pillars on the south half, Inwang's dark peak, Mi-dotted earth hills and pines on the north half, a valley and stream, a mist ring, 여백 corners, the moon over the north peak, the pavilion and pines in a mist clearing, a red seal; 42.9 % bare paper. **The deck pre-stretch was tried and rejected**: from its single eye point the lift core hides half the frame, from anywhere else it smears, and from below it reads as a wedge. `skyceiling_plan.py`'s `ANAMORPHIC` stays False | Current |
| 5g-l | Tile size, seams and the night look (the user, answers 1, 3, 4 and 6) | 2-stud or 1-stud tiles; the seams as drawn or fainter; a cool near-white night or a warm one; the dimmed preview's brightness or about 25 % more | **1-stud tiles** (7,685 after the 10-stud seam grid split the 5,929 greedy rectangles, 7,782 parts with the seams, frame, collars and spill carriers); **fainter seams** (the paper darkened 9 %, close to the paper tone); a warmer, softer lantern-cream night (superseded by 5g-n), **then about 25 % brighter**: `NightGain` 1.25 | Current; the night's colour is 5g-n |
| 5g-m | The ceiling's materials (found in Play; the addition to 5g-f) | Neon all day and night at the full colour / SmoothPlastic by day and Neon at night, calibrated | **Neon at full colour blows out to white by day and by night.** So **by day every tile and seam is SmoothPlastic** (`DayMaterial`), an unlit ink painting; **at night the `NightNeon` roles (Paper, Ink4 to Ink6, Seam, Indigo, Halo, Moon, Seal, Ochre, Pavilion) turn Neon at their colour times `NightScale` 0.5** (0.35 was too dim, 0.7 too hot; 0.5 reads as warm cream-gold silk with clear strokes), **Ink1 to Ink3 stay matte**, near-black, for contrast. **The moon is times `MoonScale`** and its halo times `HaloScale` (5g-n), so the disc stands out of its ring; **MoonNight is the brightest tile at every drift key** after NightGain. A Neon role ramps from its day colour times its scale, never from the full day colour, which would flash white; material and colour change in one pass | Current |
| 5g-n | The night's colour and the halo (the user on the TestPlace2 captures, brief 16 answer 7: "Reduce the creaminess to more white/bluish. Add slightly stronger halo. This is supposed to be a digital art installation.") | The warm lantern-cream night (5g-l) / a cool white panel | **A luminous panel of ink art, not lantern paper**: the night keys (Dusk, Deep, Predawn in `Kit.SkyArt`) a cool white a touch bluer than `Kit.Display.Led`, each key's brightest channel at or under 255 / `NightGain` so the gain never clips the tint (a skyceiling_plan.py check); `MoonNight` a white with the faintest warmth, still the brightest tile at every key; **the halo stronger**, `Halo` 0.55; by day the unlit panel's `Paper` a cool pale white and the far peaks' `Indigo` a clearer blue, so it keeps its tint on the cool paper (b2's call). The brightness and NightScale hold. On the cool panel the ring at NightScale sat at the paper's brightness and the moon at 0.8 bloomed flat white (b2's Play look), so **the halo takes its own `HaloScale` 0.6**, a band between the paper and the disc, and **`MoonScale` is 0.7** | Current |

### Open for the place run (5g ceiling)

- The glow in DALBIT's Play: TestPlace2's Play run covered noon and 21:00 (the user's OK, 5g-n); dusk's ramp, midnight's drift and night rain are not yet looked at, nor the collars against the own tower's columns and rings at the soffit (no offline harness gates across roots).
- The coplanar gate's hidden-first-overlap weakness (5g-h).

## 5g: ground-level polish (2026-10-30, b1)

Brief `docs/prompts/17-ground-polish.md` (the user's answers in its §1 and §5); b1's survey
`docs/detail-notes/5g-ground/survey.md` (the gap list A to H); the phase record `docs/detail-notes/5g-ground/notes.md`.
The user's answers came through the director; "(rec)" marks b1's recommendation, **against rec** the user choosing
otherwise. Rows 5g-1 to 5g-4 record the user's answers, the rest b1's calls under the brief's standing yes and its
agents' work (STREET on `5g-street`, SHOPS on `5g-shops`, PLACES on `5g-places`, the integration on `5g-ground`),
with the other builders' parts named. The commits are `0c90221..` on `5g-ground`.

| # | Question | Options | Decision | Status |
|---|---|---|---|---|
| 5g-1 | Round 1 (brief 17 §1 items 1 to 4, all rec) | Main routes first / everything | **Everything**: A street furniture and sidewalks, B the 439 shopfronts, C the six shop interiors, D the tower bases and pavilions, E the G lobby hall, F the plaza, G the sunken market, H the decks and bridges, about +32k. **The house tree along the streets, Korean maples (MapleRed) as accents** on the plaza, at the G hall and along the boulevard. Shop windows: **a dark ceiling with one recessed warm strip**, no new lights. Street life **busy**: café sets, bikes, crates, menu boards, delivery carts, about +2.5k, built-in parts, no colour or motion. b1's defaults stand: deck soffit glow strips, the G hall's water channels, paving joints in place of the sett bands, the defects fixed without asking | Current |
| 5g-2 | Round 2 (brief 17 §1 items 5 to 8) | The arrival lounge alone (rec) / a busy concourse | The G lobby hall **a busy concourse**, against rec: the arrival lounge in HWA's language plus **a coffee counter with stools and a newsstand**. The plaza: **the moon ring in the pool** (rec). The market: **a pojangmacha street-food alley** (rec), its strings of bulbs its one visible light. Street lamps: **slim bronze poles with a hidden-light head, seokdeung lanterns as accents** on the plaza, the G forecourt and the boulevard (rec). b1's calls stand: the hall's runner in dark stone with brass edges, brass rings on the deck columns, a stone plinth course on the tower bases, a bench, planters and a directory in each pavilion, brass-on-dark-stone wayfinding in the deck sign bands | Current |
| 5g-3 | The plaza pool (brief 17 §5 item 1) | Move it onto the boulevard-to-doors axis (rec) / keep it | **The pool stays where it is**, against rec: `POOL` x -10 to 30, y -124 to -56. The moon ring stands in it **on the pool's own north-south centre line** (x 10, y -80, 18 across), facing the boulevard; the axis to the doors (`LOBBY_AXIS`) stays a clear straight walk. PLACES' move was reverted with a new commit; b4's route unchanged | Current |
| 5g-4 | Two moons at G (the user via the director) | (a) G's lift hall without its moon (rec) / (b) both / (c) drop the concourse's | **(a)**: the concourse's backlit hanji moon on the lift core's south face is G's one moon; b3's per-floor switch **`Kit.LiftHall.MoonFloors` = 150, 151, 181** leaves it out of G's lift hall | Pending b3's hall-zone on main |
| 5g-5 | The moon's reflection (PLACES) | A real reflection / faked | **Faked**: a mirrored ring and plinth built under the water in a BlackStone basin (its floor 1 under the mirrored ring's lowest point), seen through **`Context.Finish.GardenWater`**, its second use after the Sky Garden pool (5o-30). The water slab collides, so people walk on it as on glass | Current |
| 5g-6 | The walkers' clearance (PLACES, b4's routes) | — | b4's walkers MoveTo straight along `WALK.routes`' legs (no pathfinding), so **every solid footprint keeps `WALK_CLEAR` off every leg on its level and off the G hall door's exit line**. `WALK_CLEAR` is read from `Kit.ClubLife.AgentRadius` (2); `check_walk_clear(footprints, label)` and `walk_legs()` in `district_plan.py` are the one check, called for the places' pieces, the street pieces and **every deck column (114)** | Current |
| 5g-7 | The route points moved for the deck columns (the integration; b4's yes) | — | Three legs ran within `WALK_CLEAR` of deck columns. **Ok alley** y -72 to **-68** (`jm + SPAN / 4`, between the Jade deck's columns and its edge): (341, -72) and (585, -72) to (341, -68) and (585, -68). **Haneul-ro's west walk** x 283 to **283.5** past a Jade column, clear of S-H1's escalator: (283, -154) and (283, 402) to x 283.5. **Byeolbit-ro's south walk** keeps y 402 and **jogs round BR-north's column (253, 400)** through (237, 402), (253, 404), (269, 402), so its seven trees, bench and racks stay (b1's pick) (d144b2f, 39716d3) | Current |
| 5g-8 | The street pieces' owner (STREET) | — | **`StreetKit.luau`** is the one constructor of every street piece in the district: the bronze lamp, the seokdeung lantern on its pedestal, bench, bin, bollard, planter, tree grate, street tree, maple and its trough, and the street life (café set, bike rack with bikes, A-frame board, crates, potted plant, delivery cart). Sizes from `DistrictPlan.GROUND.street` (`STREET` in `district_plan.py`); the plan places them, with street life only where a walker's width (twice `WALK_CLEAR`) stays beside it. `DETAIL_GROUND` keeps only where pieces stand (b31eac4) | Current |
| 5g-9 | One maple (STREET) | — | **`maple_plan.py`** generates the house's Korean maple for both the Sky Garden and the district (each plan loads it with runpy) and **`Context.maple`** draws it; the Sky Garden builds byte-identical through them | Current |
| 5g-10 | One stone lantern (SHOPS, the integration) | — | **`Hall.seokdeung(m, c, zFloor, side, zBed)`**, exported by SHOPS, is the house's one seokdeung: the main hall's, the G hall's channels, the moon pool's two and the street's lantern heads (21) call it | Current |
| 5g-11 | Build modules' optional parameters (SHOPS; b1's yes) | — | **`Circulation.lobby(f, level, at)`** builds a lobby on another floor (G: `at.zF`, the floor plate's text, `at.hardware = false`), `Circulation.runs(level, zF)` takes the floor; **`Hall.hanji(zFloor, zTop, zMoon)`** and **`Hall.moonField`** take the floor, the field's top and the moon's foot; **`Fitout.cove(..., opts)`** takes `opts.light = false` (the strip without its Cove light) and returns its glow strip. Every default is the old call's, so **the Building builds byte-identical** on the mock (50,588 parts then, every field dumped and sorted); the joints tests pass (3429856, 73635c0, c12d2a5, bf31c5a) | Current |
| 5g-12 | The café fronts (STREET and SHOPS) | — | **The plan owns the list**: `district_plan.py` picks the fronts with room for café sets in front (27, `DistrictPlan.GROUND.street.cafes`, BUILDINGS indices); STREET places the sets, SHOPS gives those fronts a tables interior and a café or food name from `DETAIL_POLISH.front.cafe_names` | Current |
| 5g-13 | The blade signs (the integration) | — | **A blade sign's arms clear every storey's string course by `MW`** whatever the draw: where the top arm would reach a course, the blade shortens so it hangs `MW` under it (d7787d4) | Current |
| 5g-14 | The shop windows (SHOPS, 5g-1) | — | Each front room: **a Charcoal ceiling plate with one recessed warm strip** (0.6 wide, twice the house's glow strip, so it reads through the glass at street range; README §7's hidden glow, no Light), a dark-stone sill, a bronze shade pocket, thresholds and pulls; six front-room kinds in turn (shelves, counter, tables, café, salon, tailor), the market's fronts tables and café; the blank end walls closing a walkway's axis (48 vista faces) get a glass band, sill and mullions per upper storey | Current |
| 5g-15 | The noodle bar's hood (SHOPS) | Metal (read as sky: a large Metal face mirrors the sky indoors) | **Matte black `Palette.Hood`**, with a ceramic splashback up to it | Current; its look at golden hour still to see in Studio |
| 5g-16 | The 5o gate defects (SHOPS, PLACES) | — | b1's offline baseline on the district: **16 offenders, 4 joints and 12 coplanar**. PLACES: the deck cross beams beside a parallel edge beam's end run on its line (H1 and JADE; 26bc8ef). SHOPS: the fronts built against a neighbour (buildings 10 and 93 now back buildings), the canopies over escalators (the JADEW canopy), the Lobby_SW cheek corners, the tea shop's tassels (bc39a71). The integrated district gates **0 joints, 0 coplanar** offline (93,404 parts gated); the Sky Garden 0, 0 | Current |
| 5g-17 | G's lift lobby (SHOPS) | — | **G's lift lobby gets Circulation.lobby's fittings** like 150 and 151, through `at` (5g-11), under `Block_DALBIT.CoreG.LobbyFittings`; main's lobby body is kept with its `Kit.LiftHall` spots, so G gets them too (+4 lights). The concourse keeps a clear aisle from the lift lobby to the doors (the runner and a stride either side) for b4's guests | Current |
| 5g-18 | Fresh-tree builds (the director's ask; main 63411f6) | — | **`BuildRoot.luau`** names the `DalbitBuild` beside the constructors' `DalbitContext` (in a folder holding clones of both, the clone), else `ServerStorage.DalbitBuild`; every context constructor, `StreetKit` and `District` included, requires the kit through it. A build runs from a temp Folder holding clones of `DalbitBuild` and `DalbitContext` (`docs/ops/build.md`) | Current |
| 5g-19 | `joints_shell_test`'s "stair footprints" (b1, the director's routing) | — | It failed on main too: the test was stale after 5j-48 moved the Stair's west waist `COPLANAR_SET` in. **The test now expects it** from `Kit.Detail` (main 55c5f7b, merged into `5g-ground`); all 10 gate suites pass | Current |
| 5g-20 | Lights and parts (offline mock, the integration) | Budget about 32k | **District 70,087 to 94,258 (+24,171)**; the Context **+2,057** (the near towers' base course in `Context.stack`); the Building and the Sky Garden byte-identical to main. Projected live about **173,818** of the 250,000 cap (DALBIT's 147,590 at 5o plus both), before b2's ceiling art. District lights **428 to 472 (+44)**: the market's strings +27, the moon pool's seokdeung +2, the stall lamps -4, the six shop coves +6 (the hall's coves unlit), the hall +9, G's LiftHall spots +4; the street lamps keep their slots (361 StreetLamp and 21 seokdeung heads, 382) | Mock; DALBIT's in 5g-21 |
| 5g-21 | The place run | — | **TestPlace3** (5g-ground dcb6b5f, all four roots from a fresh tree): Building 51,072, Context 38,210 (the garden 16,138), District 102,208; locks PASS; one Sonnet Play walk PASS (lifts G to 181 to G and 151, the HUD only in a car, the shut leaves two with a dark seam; the walk from G's lift hall through the concourse, plaza, pool, crosswalk, market pit and deck with nothing in the way). **DALBIT** (main 2c2773c; the context, the district and the garden rebuilt from a fresh tree, the Building b3's): Building 51,072, DalbitContext 38,210 (22,072 and the Sky Garden 16,138, SkyCeiling 7,782), DalbitDistrict 103,260 (484 lights, 570 seats, 63 audio players, 0 unanchored); **192,542** of the 250,000 cap; locks PASS on all three roots (structural 6,252, 32,755 and 65,201, all locked; none else locked). Captures: `docs/context-captures/5g-ground/` | Done |
| 5g-22 | Trees with crowns (the TestPlace captures: the street tree a flat cube, the maples cube clumps; b1's TREES agent, `5g-trees`) | — | **`StreetKit.tree` builds its own zelkova**: a trunk forking at `AVATAR_H` + 3.5, 4 to 6 limbs in two lengths with twigs, 25 to 30 leaf masses (balls and turned blocks) over a dome, seeded per tree, its crown held to the plan's 11; only the trunk collides. **The maple** (`maple_plan.py`, shared with the Sky Garden): three spreading tiers, 4 to 6 limbs with twigs to each pad, 6 to 8 tilted leaf plates per pad. The G hall's planters take the street tree and the lounge pair maples, both at 0.7, each its own chunk, their crowns kept inside the hall (`hall_crowns`, checked). The street life's draws re-rolled once (`st_maple` has its own generator). District +7,943, Sky Garden +1,078 | Current |
| 5g-23 | The market and the G hall (the captures: flat tents, a half-empty pit, a black runner, the channels unseen; b1's FIX agent, `5g-fix`) | — | **Pojangmacha tents**: eave and side rails, a ridge cap, lapped roof panels in two of the stall's cloths, a scalloped valance, one side flap rolled, one bulb under the ridge (on at dusk), stools, crates and menu tags behind the counter; the south row faces north into the pit (`PLACES.market.faces`). **The pit** packs table groups a walker's clearance apart (19 to 37). **The runner**: slate in the Charcoal walls' colour inside a BlackStone border, brass edges kept. **The channels**: a pale stone coping (locked) at `SEAT_Z`, the water `CHANNEL_DROP` under it. District +656, lights +8 | Current |
| 5g-24 | The other builders' work folded into 5g (the director's order) | — | b3's Korean modern lift halls (hall-zone; G without its moon, 5g-4) with 5q, b4's door seams and held strips (door-seam 852930c), b2's moon jar (`Build/Moon`, moon 105edaa: G's concourse moon through `Hall.moonField`) and b3's bench move (main 8770cd6), all merged into `5g-ground` before the apply; the trial gate found 6 coplanar overlaps in the G lift hall's planters, bamboo and Directory, fixed on hall-zone by b3 | Current |
| 5g-25 | The street walkers (the Play walk: 14 "set onto its way" warnings in 529 s from about 50 walkers) | — | **No 5g piece blocks or pinches a walker leg** (offline: every collidable part within 4 of each leg at the 14 spots, 5g against pre-5g; the narrowest width 10.7). Two bodies were relanded far off (one inside tower E's shaft), which is b4's relanding, being fixed there; b4 asked that Block_E's lamp feet (0.8 from the curb) and Block_SW's stone lantern stay until that fix says otherwise | b4's relanding open |

### Open for the place run (5g)

- Seen in the captures (5g-21): the plaza's ring and pool, the trees and maples, the G hall's runner, channels and moon, the market's tents and pit, the decks, the lift halls; people stand on the pool's water (the Play walk).
- Still to see in Studio: the noodle hood at golden hour, the vista bands, the pavilion directory lettering, the lamp head's orientation, the seokdeung pedestal's proportion, the A-frame board's text face, the bikes, the joints at y -146, the glows dark by day, the inlay upright walking north, the totem legible, the signs facing out, the base course at the pavilions (the SW cheeks), the strings over S-grand, the tents' roof laps and rolls in motion.

## Lift hall benches and moons (2026-10-30, b3)

| # | Decision | Options | Chosen | Status |
|---|---|---|---|---|
| bm-1 | The lift lobby benches leave the call panel's pier (the director's call: pressing E at a call panel sat the player on the bench, whose SitPrompt was nearer, and walking past auto-sat them) | Keep them on the first pier (between the south and middle doors, where LiftBuild centres each bank's call panel) / **move them to the bank's last pier, between the middle and north doors** | **The last pier** (`render_plan._lobby_pieces`, `Circulation.lobbyPieces`: derived from `LIFT_PITCH`, `LIFT_SIZE`, `LIFT_DOOR`, `LIFTS_PER_BANK`; the same length rule, the pier less half a stud each side): plan y 126-130.5 becomes 136.5-141 on both side walls, on every hall fitted from `lobbyPieces` (150, 151, and G on the lower layout; 181 has no fittings, `Kit.LiftHall.Console`). The seat to the nearest call prompt is 11.6 studs (its SitPrompt point 11.1; was 4.9 and 3.5), past `Kit.Seats.Distance` 8. On the west wall the bench stands under b4's directory board (`Kit.Lifts.Directory` Bank 1, Between 2, the same pier): the board's foot is about 1.7 over the seat with four live floors, its glass 0.13 off the cladding, so no geometry overlaps; the board has no prompt. Checks pass (16.8 between the benches, need 12; 0 unreachable) | Current (offline) |
| bm-2 | The lift halls' moon uses b2's moon jar (the director's call) | Keep the one-part LiftHallMoon disc / **Build/Moon's moon jar** | **`Moon.build(..., Kit.Moon.LiftHall)`** in Core's `moonDisc` (64 cells: 433 tiles and 2 bases, 435 parts a moon, against the disc's 1), in the same place: its back at the hanji pane's front, its tiles' faces `COPLANAR_SET` proud of the panel's front, the hanji panel and its Panel light kept (the walnut ring that stood round it is replaced by the bezel, mb-1). **The Moon light** moves onto the jar's upper base disc's front (Right) face, as `Hall.moonField` carries the main hall's: the hall keeps its moon light under the same `Kit.light` name, and the build's light count is unchanged (425; Moon 3). The jar's parts are decor, unlocked, as the disc was. Building 52,124 to 52,992 parts (+868: the 150 and 151 halls); 181's hall (the Sky Garden's) adds 434 more. `Kit.Finish.LiftHallMoon` is removed (the user, brief 18 item 17) | Current (offline) |

## The moons' bezel (2026-10-30, b2, brief 15 item 35)

| # | Decision | Options | Chosen | Status |
|---|---|---|---|---|
| mb-1 | A grey mounting ring round every moon (the user: "Apply a grey mounting ring around the moon"; rec: slim dark brushed stainless matching the lift doors, replacing the lift halls' walnut ring) | One stainless disc of the outer radius behind the jar / a ring of segments / **a disc round each of the jar's two halves** | **In `Moon.build`, so the main hall's, G's and the three lift halls' moons all have it: two `MoonBezel` Kit.tubes, each concentric with its half's base disc and `Kit.Moon.BezelW` wider**, so the ring's width is even round the lopsided outline (one disc of the outer radius would vary by about 3% of the radius round it). `Kit.Finish.MoonBezel` = `LiftFrame` (the lift architraves' `LiftDoorDark` graphite Metal, 62, 64, 67; no new Palette colour). `BezelW` = half `LIFT_FRAME_W` (0.15): the architrave's full 0.3 read heavy on the lift halls' small moons in the previews. The ring's face sits `Kit.Moon.BezelD` (2 `COPLANAR_SET`) behind the upper base's face and its back as far in front of the back; the lower disc steps `COPLANAR_SET` further in at both ends, so no two of the four discs share a face plane. Decor, unlocked, casting shadow as the walnut ring did. `Kit.Moon.reach(R)` and `Kit.Moon.radius(extent)` size a moon so its bezel reaches a given extent. **The hall's moon (and G's) is now `Kit.Detail.MOON_R`, about 7.47** (was 8), so its bezel stops `MOON_CLEAR` (a grid member's width) inside the bay's oak members; `MOON_D` stays the bay's square. **The lift halls' `Kit.LiftHall.moon` sizes R by `Kit.Moon.radius`** in place of subtracting `MOON_RING` (about 2.30, was 2.125, with `MOON_GAP` kept); Core's walnut `MoonRing` and `LH.MOON_RING` are removed, `F.LiftHallWalnut` stays (slats, frames, benches, console, planters). Parts: +2 a moon, -1 a lift hall's ring: the Building 52,992 to 52,996 (the hall +2, 150 and 151 +1 each), G's concourse +2 and 181's hall +1 outside it. Offline: moon_test, build_mock_test, hall_joints_test, joints_test and the circulation tests ALL PASS; the mock joints gate 0 offenders, 0 coplanar. TestPlace gate (Building rebuilt from 3b2b028): 52,996 parts; the snapshot diff is moon parts only (Core and Main/Hall); `building.sums` 54003 / 101920988; locks 6,252/6,252; joints 0 offenders, coplanar 0 | Current (TestPlace) |
