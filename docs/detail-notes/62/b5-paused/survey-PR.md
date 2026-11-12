# Survey PR: Production (`studio/context/seoul_production*.py`, 24 modules, 8,207 lines)

Pinned ref: `ref-ps` (main ac3f6854b), paths `studio/context/` there. `file:line` refs are to that tree unless marked
`b1537fc32` or `d33ad47a9` (b3's lowered rig, branch `b3-rig-lower` at d33ad47a9, also in `b3-needle-roof(3)` with
only a comment commit, e8315647d, after it; not on main). Read-only survey; nothing was run.

## Summary (10 lines)

1. Production is not one layer: risers and the portal envelopes are archive-only (they feed Stadium, Below, Roof and Towers); hangers need the Roof's spine curves; spots, washes, reveals and lasers need Stadium `interfaces`, the built stage and Below's wells; the client page needs Stadium and Towers tables.
2. The binding show data is `SeoulShowPlan.Production` (`seoul_production_client.py:207`), a hashed numerics input as one file. The built-rig contract (BindingKey models, Fixture* attrs, Pivot, Origin/End/Target<n>, ShowDomain/ShowSample, PaRam*, `Production.Show`) is also binding. Floats are written `round(v, 3)` (`seoul_plan_luau.py:108`).
3. Lowered columns are NOT in the pinned ref. b1537fc32 adds `portal_top`, `_lowered_column`, `_lowered_beam` and `_floor`, all shell-free (DRUM_TOP, archive chords, roof dims); d33ad47a9 adds `Cap` (column 003 rises to the return's skin top with no cap plate). No client table reads `Rig.Columns` or `Rig.Beams` directly. Beam 002's drop may still reach `RingGaps` through the roof's spine cut; that is unverified.
4. Rust `seoul-production` covers only the un-lowered portal envelopes: 13 member nodes plus `rig_envelopes.all` (`nodes.rs:1-3`). Its `portal.rs`/`envelope.rs` must take `portal_top` and `Cap`. The oracle for that must come from d33ad47a9, not the pin.
5. `stadium-rig-clearance` = the lowered envelopes, the 5 faceted rings (242 band pieces) and the fixtures. Intent 8 names two clearances (RING_CLEAR 20 for rings, FIXTURE_CLEAR 10 for envelopes and fixtures), but a class carries one: the director's call.
6. Six iterative routines feed show bytes: the monitors' step-and-bisect search, `lowest_on_grid`, `_segments`, `wall_offset`, `_hang`'s floor and `_over_band`'s 60-step bisection. They port operation for operation as placement rules; none is a fix-up loop by itself.
7. True give-ups: PA_ACCEPTED_CLEAR 2.6 (the user's "Grow down, accept 2.6"); no rule replaces it without moving a ring or the PA. COMPOUND_FIN_SHIFT 5.6 is a decided move of compounds 3 and 4 off NEEDLE's fin: a datum, but the dependency runs backwards against keep-outs-first.
8. Post-hoc breaks become keep-outs: the ring underside lines read every fixture part (LIT_CLEAR); the LED strips read the PA carriers (STRIP_BREAK_CLEAR); the riser fit reads the plinth's house detail. Under the roof, the rig top is a datum ceiling (rig_top).
9. 88 production check ids in `seoul.tiers`: 25 blocking, 38 warning, 25 retired. `production.spines-outside-towers` (blocking) reads the Towers loft and is vacuous now, so it belongs with the Towers checks.
10. Visible-change flags: `Anchors.RingGaps` follows the hangers, which follow the Rust Roof's spine curves (no byte parity) and so would change the show hash. Lowering shortens Tower white strips, splice bands and pilaster housings. Monitors and Edge posts follow the Stadium and Below wells.

## 0. Sources read

- All 24 modules in full or by function. Lowered-rig delta: `git show b1537fc32` (rigtable, roof_dims, the new test
  `tests/seoul_production_portal_test.py`).
- Rust today: `tools/rs/seoul-production/src/{lib,detail,portal,envelope,nodes}.rs`, `seoul-core/src/facts/rig.rs`,
  `seoul-core/src/consts/{production,roof_dims}.rs`, `kit/src/lib.rs` (Kit's static evaluator replaces every Kit.luau
  regex below).
- Readers: `seoul_stadium.py:414` (risers), `seoul_below_base.py:388,556` (Compounds, Rig.Footings, risers),
  `seoul_roof.py:317`, `seoul_roof_fit.py:318,435`, `seoul_roof_checks.py:183`, `seoul_roof_spines.py:928`,
  `seoul_tower_gust.py:311`, `seoul_tower_skygate.py:442`, `seoul_towers_facade_recess.py:176`,
  `seoul_towers_lobby_design_plan.py:619`, `studio/club/client/*` (grep by field), `SeoulProduction.luau` (Show),
  `docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json` (lists `SeoulShowPlan.luau` as an input).

## 1. Modules

Shared names (all modules load `seoul_production.py` by `runpy`): plan studs, `_r` = `round(v, 3)` (PRECISION 3), `_v`
per coordinate, `_box` `{Id, C, S, Yaw}`, `_beam` `{Id, A, B, W, H}`, `_pt` archive metres to plan.

**seoul_production.py (726).** It holds the section's names: Role (`:50`), FAMILY, GROUP, ZONE, NAMES (`:121-126`), the
sentinels NO_* (`:131-136`), the id formats (`:140-144`), FINISH (`:170-190`) and the detail rules (`:193-197`). It also
holds the shared adapters, the compound shift and the Stadium seams.
- `_role(ctx, role)` (`:436`): every PRODUCTION_ROLES object is copied and moved by `COMPOUND_SHIFT_Y` (`:204`;
  compounds 3 and 4 by -5.6 and +5.6 plan y). The move goes through `_archive_step`, the inverse of ctx.xy's linear
  part. Each object is assigned to its compound by the nearest archive plinth. `_by_compound` (`:456`) re-runs that
  assignment on every call.
- Stadium seams:
  - `_stadium` (`:257`) is `ctx.tables["Stadium"]`.
  - `_stadium_value` (`:268`) reads `interfaces[key]`, else STADIUM_PLACEHOLDER_M (`:215`) converted to studs.
  - `_entrance_keys` (`:277`) reads the entrance records' keys by kind.
  - `_podium` (`:647`) uses `interfaces` when they hold `djSets`, else `seoul_stadium.interfaces(ctx)`, which has no
    `djApproach`.
- `sector_of` (`:403`): azimuth rounded to 3 places, `ceil(u/60 - ANGLE_TOL)`.
- `_gate` (`:483`): the gap is found from the fence's two free ends (POST_TOL). It sets Hinge/latch, Width = gap less
  2 GATE_CLEARANCE, Height, ClosedYaw, and OpenYaw at ±90 outward.
- `_compounds` (`:560`) writes the Compounds rows `{Index, Id, Centre, Yaw, Azimuth, Pad, Plinth, Fences, Gate,
  Cabinets(+Kind), Riser, Pylon{Columns, Horizontals, Diagonals, Cap, Ladder{Stiles, Rungs}, Platforms, Guards, Tray,
  Array{Hanger, Suspension, Modules(+Index, Aim)}}}`.
- `_pa_hangs` (`:588`): 10 hangs in plan-azimuth order, each with its carrier (the nearest end) and 6 modules, top
  first, with `Aim`.
- `_fixture` (`:613`) writes the shared fixture row `{Id, SourceObjectId, Family, Group, Sector, Station, Pylon,
  Position{x,y,z}, Yaw, Tilt, Size{x,y,z}, Mount, Aim, Fan, Rise, Reach, AimSpeaker}`.
- `_hang` (`:631`): `Position.z = floor((ring.ZMin - hang_reach) * 1000) / 1000`.
- `fascia` (`:679`) returns `{Id house.stadium.inner_fascia.001, Centre, R = washR*cos(1.5°), Facet 3}`.
- `section` (`:687`) assembles the table: Names, Compounds, Rig, Fixtures, Sensors, Monitors, SoundPoints, Spots,
  Detail, Finish, ArchDomains, plus the parts tables and Show.
- Exports to other sections: `riser_boxes`, `rig_envelopes`, `spine_lines`, `dropped_ring_heads`, `fascia`.
- Kit reads: `LASER_HEAD_CLEAR` (`:252`), Plan `AVATAR_H` (`:251`).

**seoul_production_risers.py (133).** `riser_boxes(ctx)` (`:118`) gives 8 boxes `{Index, Id
house.production.service_riser.NNN, SourceObjectId (basement.production_shaft), C, S, Yaw}`. The algorithm:
- Pick the plinth face whose normal is nearest the buried cable route's direction (`:92`).
- Place the box at the fence's inner face.
- Slide it across to the offset nearest 0 that is clear of the cabinet spans, including CAB_BASE's reveal
  (`_riser_across` `:33`; candidates are 0 and every span end).
- Push it out of the column base plates (`_plate_floor` `:65`, `BASE_PLATE[0]` times the column width).
- Raise if any step fails (`:102`, `:106`, `:109`).
- z runs from the street (stage `z_min`) to `L1_FLOOR_M` -6 m.

Inputs: archive roles only. It reads compounds' BASE_PLATE and CAB_BASE through `seoul_production_rows` (`:46`).
Readers: Stadium's slab (`seoul_stadium.py:414`) and Below (`seoul_below_base.py:556`).

**seoul_production_rigtable.py (211; +96 at b1537fc32).** `rig(ctx)` (`:191`) builds the Rig table:
- Footings and Columns, each with `Top` (`column_top`, `:177`).
- Beams, the archive's less DROPPED_BEAMS (001, 003; `:42`).
- Trusses: `[]` while the roof has spine curves (`spines` `:147`).
- Hangers (`spines.ring_hangers`, ids are the archive primaries' on the production ring, else
  `house.rigging.ring_hanger.%03d`).
- Rings (`_rings` `:79`): the 3 archive rings thickened, then 2 house rings, with `Segments` = the least n with
  sag ≤ `_sag_limit` (`_segments` `:61`, n from 3 upward).
- CrossMembers trimmed to the ring faces (`:102`).
- Pa.

`envelopes(ctx)` (`:202`) is the portal's `rig.envelopes` plus `Exposed`; EXPOSED is column 003 and beam 002 → SkyGate
(`:50`). At b1537fc32:
- `portal_top(ctx)` gives `(rig_top, return_top)`:
  - `rig_top = roof_dims.rig_top(DRUM_TOP_z, truss bands)`, the lowest underside less FIXTURE_CLEAR;
  - `return_top = deck_z(nearest truss to column 003) + skin_up()`.
- `_portal` lowers each column to `_floor(rig_top - CAP_T)`, except RETURN_COLUMN = portal_column.003, which goes to
  `_floor(return_top - CAP_T)`. Each beam's top flange goes to the same built top (`_lowered_beam`).
- The commit message's figures (not verified here): rig_top 79.058, shafts 78.258, return 106.725.
- d33ad47a9 (the director's call): Columns rows gain `Cap` (False on RETURN_COLUMN alone). Column 003 is lowered to
  `_floor(return_top)` with no cap plate, and its envelope top drops CAP_T (`rig._column_envelopes(box, top, cap)`,
  `column_parts(..., cap)`).

**seoul_production_rig.py (863).** The frame's part rows, with Meta `(sourceId, group, role|component, "Frame")` and
chunk models under `Frame`: Footings, Columns, Beams, Trusses, Hangers, Rings, CrossMembers, PaSteel, RingLines,
LaserPosts (`_2`... past CHUNK_MAX 1000; `:214-228`).
- Columns (`column_parts` `:405`): shaft, head block to the built top, then the base:
  - base plate, 8 anchor bolts and nuts, 8 wedge stiffeners;
  - splice bands every SPLICE_PITCH up to `top - SPLICE_TOP_CLEAR`, each with 16 bolts;
  - cap plate;
  - 4 Tower white corner strips, flagged `dn` (`_column_shaft` `:372`).
- Beams (`beam_parts` `:415`): the member, 2 flanges, and web stiffener pairs in an even count.
- Rings (`ring_piece_parts` `:482`): Segments band pieces stopping short at the mitre, a collar per corner, and round
  chords when the depth ≥ 3.
- `underside_rows` (`:845`): Tower white lines under each ring piece, broken round every part in `clear` within LIT_CLEAR
  (`free_runs` `:523`, LIT_MIN_RUN).
- `post_rows` (`:822`): laser posts.
- `envelopes` (`:637`), `column_top` (`:343`), `_built_top` (`:356`), `truss_envelope` (`:612`; dead while no
  trusses), `carrier_corners`, `collar_reach`.

Flags: steel `s`, Tower white `dn`. Finishes by the Finish table (`rows` `:792-814`):
- footings `concrete` (`P:Concrete`);
- columns and PA hangers `steel_light` (`P:Stainless`);
- beams, trusses, ring hangers, saddles, cross members, PA carriers and laser posts `structural` (`P:Fin`);
- rings their archive material;
- Tower white `tower_white` (`K:SeoulTowers.TowerWhite`).

At d33ad47a9 the cap plate is written only when the row's `Cap` holds.

**seoul_production_spines.py (403).** Live paths:
- `curves` (`:392`) maps each truss azimuth to the roof curve whose seat lies nearest its axis, giving
  `curve_spine{Azimuth, Source "roof", Seat, Line, Hang = Line - h/2, W, H}`.
- `ring_hangers` (`:248`): one hanger per ring and spine.
  - Plumb from the Hang point over the band nearest its mid radius (`_over_band` `:208`: a 60-step bisection per
    segment).
  - Otherwise raked from the Hang tip.
  - The foot sits `engage` under ZMax.
  - Under a sloped Hang it gets a Saddle wedge `house.rigging.hanger_saddle.%03d` (`_saddle` `:290`, angles from
    `seoul_roof_ribs_layout.angles`).
- `inside`, `on_line`, `box_polygon` for checks; `tower_outlines` (`:351`, the Towers loft) for a check.

Dead while the roof exposes curves: `seats`, `trim`, `level_spine`, `reach`, `depth`.

**seoul_production_rings.py (173).** Pure rules:
- THICKEN = 3 × 0.6 = 1.8 (`:53-55`). `thickened` keeps the top and the inner face (production) or the outer face
  (`:66`).
- `new_mids` and `new_section`: 2 house rings `house.rigging.outer_annulus.%03d`.
- `head_angles`, `head_numbers` (from 73), `keeps_head` (every 3rd), `trimmed` (cross members to the band faces).
- `least_gap`, used by a check: AABB prefilter, then `seoul_roof_geom.prism_distance`.

**seoul_production_rams.py (383).** PA carrier rams:
- `carrier_ring` and `layout` (`:146`): try SIDES (+1, -1) in order for a ring bracket RING_COLLAR_CLEAR off the
  collars; set the sleeve and rod lengths from the travel; raise if none fits.
- `rows` (`:236`): 4 parts per carrier in chunk PaSteel with components `pa_ram_fixed_bracket`, `pa_ram_sleeve`,
  `pa_ram_rod`, `pa_ram_ring_bracket` and attrs `PaRamSpan` and `PaRamRing`, which the client reads.
- `sweep` (`:352`): the check, sampled over the travel.
- `kit_travel` reads `Ripple.Travel`.
- Finishes: `technical` (sleeve, brackets), `steel_light` (rod); flags `s`.

**seoul_production_fixturelist.py (269).** `fixture_rows` (`:202`) concatenates these sources, sorts by (FAMILY_ORDER,
has BindingKey, Id), numbers BindingKeys per family, then drops the dropped ring heads:
- pylon heads, lasers, haze and line arrays;
- ring heads, LED bars (lowered by the depth gained), ring lasers and house heads, all `_hang`ed;
- PA modules;
- 24 drum washes (`_drum_washes` `:153`: washR, washZ0, washZ1, compound radius);
- 2 reveals (`_reveals` `:179`: podium `djSets`, `stageR`; BindingKey `Reveal%02d`);
- LED run rows;
- `laserrows.rows` and `rig_rows`.

Also `led_runs` (`:224`; runs from `strips.runs`, ids `house.rigging.led_strip.NNN`), `led_fixtures` and
`arch_domains` (`:257`).

**seoul_production_lasers.py (208).** The 44 added lasers. Per pylon:
- 2 inner columns × (a wall lens and a speaker lens) (`pylon_layout` `:178`).
- `wall_offset` picks the free bearing sector nearest WALL_OFF 35° clear of the other pylons' landings (WALL_MARGIN).
- Reach = `drum_reach + BEHIND_DRUM`, with radius GLAZING_R (Stadium dims).
- The speaker lens aims at module SPEAKER_RANK on pylons n+3 and n+5.

Plus 12 `RING_DOWN` lasers on outer_annulus.002. Ids and keys come from NUMBERS (`:74`).

**seoul_production_laserrows.py (289).** The added lasers' rows (`rows` `:130`) and brief 51's sets (`layout` `:226`)
from Kit `ShowVenues.hanmadang.Rig`:
- Centre/Deck (`_deck_ring` `:140`): free slots off the DJ sets' spans, on the ring halfway between Walk.R1 and
  parapetR, posts from `deckTop`, lens = ParapetTop + `standing_rise`, Low from `lowest_on_grid`.
- Edge/Rim (`_rim_ring` `:184`): on the masts' ring (the monitors' `Archive` points), grid phase plus MastShare, lens
  `max(floor+LensMin, LaserMinZ)`, each tilt from `_clearance_low` and then `lowest_on_grid`.
- Posts are `house.production.laser_post.%03d`.
- `live` (`:259`) gives the live posts and StageSets; `rig_rows` (`:271`) adds `Set` and `Cluster`.

Today 8 Centre and 12 Edge are live, which is 92 Laser keys in total.

**seoul_production_emitters.py (306).** Pure geometry:
- `ring`, `at_azimuths`, `free_slots`, `side`, `lowest_tilt`;
- `lowest_on_grid` (`:135`, walking the grid up then down);
- `grid_phase`, `group_key` `%s.%d`, `ring_gaps` (`:225`; windows between bands, cut at cross-member and hanger
  footprints), `sector_overlaps` (exact), `segment_gap`, `stage_z`, `stands`.

Uses `seoul_stadium_geom` (`clip_convex`, `polygon_area`, `inside_convex`, `rect`, the EPS values).

**seoul_production_kitrig.py (227).** Parses Kit.luau's `STADIUM_RIG` local and `Kit.LaserRigNames` from text. In
Rust it becomes `kit::Kit` lookups (no port).

**seoul_production_spots.py (134).**
- `sound_points` (`:48`): 8 Pylon plus 10 Pa, at the mean of the modules.
- `spots` (`:84`): Sets, Approach (`djApproach`), Walk, Stage, Floor (`_floor` `:69`: Centre, InnerR = stageR,
  OuterR = washR - 2, Z, Exclusions = fence boxes plus monitor masts MONITOR_CLEAR), Entrances, Exits, Zone.
- `detail` (`:108`): RingSag, ClimbPitch, LaserMinZ = counter top + AVATAR_H + LASER_HEAD_CLEAR, GateClearance,
  Fixture sizes.
- `point_rows`, `monitors`.

**seoul_production_monitors.py (162).** 24 masts; any whose clear square is within `keep` (= `floor.head_reach +
LANE_W`) of a stair well (`seoul_stadium.peer_openings` OPEN_WELLS and OPEN_ARRIVAL) moves along its ring:
- Search steps of half the side, then bisect to `10^-3` resolution, with `keep + resolution` (`place` `:128`); a tie
  goes counter-clockwise.
- Rows `{Id, Position, Archive, Moved}`. 4 move today.

**seoul_production_strips.py (197).**
- `runs`: one ring's pieces within one sector, clockwise.
- `strip_runs`: broken round PA carrier parts by STRIP_BREAK_CLEAR.
- `rows` (`:174`): model `Rig/led/<BindingKey>`, parts `Strip` with ShowDomain = run Id and ShowSample = place, finish
  `led_strip`, flags `dn`.

**seoul_production_fixtures.py (742) with fixheads (114), fixlaser (177), fixgeom (115).** One model per fixture,
`Rig/<group>/<BindingKey>`, attrs `FixtureId`, `FixtureFamily`, `FixtureGroup`, `FixtureSector`. Meta is (source,
family, part name, group); parts per `PART` (`:107`). By family:
- Head: Pan and Tilt models with `Pivot`, lens `kit:ClubHead`, beams Core and Glow between `Origin` and `End`.
- Laser: Origin and `Target<n>` × 5, clipped at LaserMinZ (`laser_rays`); the bar unit for a Set row.
- LedBar, Haze, Speaker, Wash (bracket to the fascia facet).
- Sensors and monitors under `Sensors`, tagged `SeoulNonShow`.

`hang_reach` (`:463`) and `standing_rise` feed the data side. Every fixture meets its Mount (`MOUNT_PART`, `:203`;
`mount_surfaces` in rows). Finishes are the four roles `fixture_body` (`P:Hood`), `fixture_metal` (`P:Grate`), `lens`
(`P:LedWhite`) and `cable` (`P:Stainless`). Lenses are flagged `d`; lights, beams and emitters are built disabled.

**seoul_production_rows.py (101).** `build` (`:85`) is the write order: compounds → rig frame → rams → laser posts →
`mount_surfaces` (from the decoded rows) → fixtures → ring underside lines (cut against every fixture part) →
`structural_all` under Frame → strips. Show = `{Venue "hanmadang", Rig, Runs[{Model, Run}]}`.

**seoul_production_compounds.py (963).** Eight `Compound%02d` Atomic models with subs Ground, Fence, Gate (leaf
model), Cabinets, Pylon and Ladder. PlacementGroup `compound.%02d`. Meta component `<role>` or `<role>.<detail>`.
- House ids `house.<group>.<role>.<nnn>` are numbered through the section by a serial shared across compounds
  (`:331`, `:962`).
- Ground: the pad and plinth are split round the riser well (`_split`), with brass edge lines, a propped hatch
  (`house.production.riser_hatch.%03d`) and well guards (`house.production.riser_guard.%03d`, `_free_spans` against
  `_floor_items`).
- Fence: posts, rails and bars. Gate: one Gates row (sound `Flush`).
- Pylon: column base plates, bolts and collars; cap brass; tray clamps; landings cut round the climbing line; guards.
- Ladder: house rungs to the cap top and stile extensions LADDER_HANDHOLD above it.
- Raises on a model over CHUNK_LIMIT.
- Finishes by `MAT` (`:155`): concrete, structural, steel_light, fence, technical, bronze (brass lines).
- Flags: `s` when the component is in STRUCTURAL_COMPONENTS (`:165`); brass and edge lines `d`, except kick plates.

**seoul_production_client.py (226).** `client` (`:207`) builds SeoulShowPlan.Production (section 1a). It reads
`ctx.tables["Towers"]` (`_towers` `:93`) and Stadium's tables for ArchDomains, plus Kit `PanHalfTurns`,
`MomentPanSpeed`, `MomentTiltSpeed` and `MomentAccel`.

**seoul_production_checks.py (896), seoul_production_rigchecks.py (189).** Checks (section 4). `rigchecks` also gives
`stage_exempt` and `live_lasers`.

### 1a. Show data that must stay byte-identical (writer → reader)

`SeoulShowPlan.luau` is one hashed input of the numerics package (`numerics_manifest.json`). Any byte change forces
`generate_numerics.py` regeneration (`45-precomputed-shows/README.md`). Every float is written `round(v, 3)`, with -0
as 0 and integral floats as ints (`seoul_plan_luau.py:98-109`). So parity means equal values after Python-style
rounding to 3 places, which `seoul_core::pyround` gives.

| `SeoulShowPlan.Production` field | Writer | Runtime readers (studio/club/client) |
|---|---|---|
| Names | `seoul_production.py:125` | all |
| Fixtures (376 rows: Head 72, Laser 92, LedBar 24, Haze 8, Speaker 124, Wash 24, Reveal 2, LedStrip 30; `+Set, Cluster` on 20) | `client.py:63` over `fixturelist.fixture_rows`, `laserrows.rig_rows`, `led_fixtures` | RigRows, RigStadium(Setup), SeoulManifest, SeoulRoom, StadiumRings, StadiumLaserStops, StadiumBlastsPlan, LaserVenueInput, RaveRigVenue, ClubRigState |
| Zones (floor, sector.1-6, pylon.1-8) | `client.py:99` | SeoulManifest |
| HeadLimits, HeadRest (radians, written round(3): `PanMax = 9.425`) | `client.py:217` | SeoulManifest |
| SoundPoints (18) | `spots.py:48` | no club-client reader found by grep (a server or sound reader not checked) |
| Spots (Sets, Approach, Walk, Stage, Floor + Exclusions (monitor masts), Entrances, Exits, Zone) | `spots.py:84`, `client.py:151` | VenueAt, StadiumDjStands, StadiumDjLights, StadiumHazePlan, StadiumLaserStops, StadiumBlastsPlan, LaserField(Timing), RigStadiumSetup |
| ArchDomains (Production's 30 runs + Stadium's + Towers' wall domains) | `fixturelist.arch_domains`, `seoul_show_runs.client_domains:361` | SeoulRoom, StadiumLedPatterns, RigStadiumSetup |
| LaserBeams (5); LaserWall {R, Z} | `client.py:224-225` | SeoulRoom; LaserScan |
| Rings (5 bands) | `client.py:133` | BeamLimit, RingRipple, StadiumRings, StadiumLaserStops, RigStadium |
| Pylons (compound pylon column tops) | `client.py:139` | LaserScan |
| Anchors (Stage, FloorCentre, Halo, Ceiling, RingGaps, Stands) | `client.py:175` (`emitters.ring_gaps` over Rig.Rings, CrossMembers and **Hangers**) | RigRows, RigTypes, Laser* modules |

The built-rig contract is the server pages that `SeoulProduction.luau` builds (README procedure step 5, "bindings, pivot
transforms"):
- `Production.Show` (`rows.py:101`);
- fixture models named by BindingKey, with `FixtureId`, `FixtureFamily`, `FixtureGroup` and `FixtureSector`;
- `Pivot` on Pan and Tilt;
- the attachments `Origin`, `End` and `Target<n>`;
- strip `ShowDomain`/`ShowSample`;
- ram `PaRamSpan`/`PaRamRing`;
- Meta SourceObjectId on ring parts (StadiumRings reads it, per the check-review corrections).

The Production server table (`Fixtures`, `Rig`, `Spots`, `Detail`) is also read by Roof (`seoul_roof_fit.py:318,435`) and
Below (`seoul_below_base.py:388`). Lowering the portal changes `Rig.Columns` and `Rig.Beams`, which no client table
carries (as far as these greps found).

## 2. Named constants

Detail (studs unless said):

| Name | Value | file:line |
|---|---|---|
| PRECISION | 3 | seoul_production.py:44 |
| COMPOUND_COUNT, SECTOR_COUNT, WASH_COUNT | 8, 6, 24 | :146-148 |
| ARRIVAL_AZIMUTH, QUARTER_TURN, LEVEL | 270, 90, 0 | :152-154 |
| RING_SAG_SHARE, CLIMB_PITCH_SHARE | 0.1, 1/3 | :193-194 |
| GATE_CLEARANCE, FLOOR_EDGE_MARGIN, MONITOR_CLEAR | 0.1, 2, 2 | :195-197 |
| COMPOUND_FIN_SHIFT (compounds 3: -y, 4: +y) | 5.6 | :203-204 |
| STADIUM_PLACEHOLDER_M washR, washZ0, washZ1, drumTop, finR, deckOpeningR (m) | 67, 8, 9, 20.1, 75.6, 7 | :215-222 |
| FASCIA_FACET_DEG | 3 | :231 |
| L1_FLOOR_M | -6.0 | :240 |
| WASH_ID, REVEAL_ID, GATE_ID, RISER_ID | house.rigging.drum_wash.%03d, house.stage.platform_reveal.%02d, house.production.compound_gate.%03d, house.production.service_riser.%03d | :140-144 |
| DROPPED_BEAMS | portal_collecting_beam.001, .003 | rigtable.py:42 |
| EXPOSED | portal_column.003, portal_collecting_beam.002 → SkyGate | rigtable.py:50 |
| HANGER_ID, INNER_FACE_KEPT | house.rigging.ring_hanger.%03d; production_annulus | rigtable.py:54,57 |
| RETURN_COLUMN | portal_column.003 | rigtable b1537fc32 |
| CHUNK_MAX | 1000 | rig.py:164 |
| BASE_PLATE_MARGIN, BASE_PLATE_T, ANCHOR_D, ANCHOR_PROUD, ANCHOR_NUT_D, ANCHOR_NUT_H | 2.4, 0.6, 0.5, 1.0, 0.9, 0.4 | rig.py:167-172 |
| STIFF_T, STIFF_OUT, STIFF_H, STIFF_SPREAD | 0.4, 2.0, 4.5, 0.5 | rig.py:173-176 |
| SPLICE_PITCH, SPLICE_H, SPLICE_T, SPLICE_TOP_CLEAR, SPLICE_BOLT_D, SPLICE_BOLT_L, SPLICE_BOLT_ALONG, SPLICE_BOLT_UP | 30, 3, 0.4, 12, 0.35, 0.3, 0.5, 0.25 | rig.py:177-184 |
| CAP_OVERHANG, CAP_T | 0.6, 0.8 | rig.py:185-186 |
| LIT_W, RING_LINE_W, LIT_CLEAR, LIT_MIN_RUN | 0.3, 0.9, 0.2, 0.6 | rig.py:188-191 |
| FLANGE_OUT, FLANGE_T, WEB_STIFF_PITCH, WEB_STIFF_T, WEB_STIFF_END_CLEAR | 0.6, 0.5, 12, 0.4, 8 | rig.py:193-197 |
| GUSSET_L, GUSSET_T, GUSSET_REACH (dead: no trusses) | 2.4, 0.2, 1.6 | rig.py:199-201 |
| RING_PHASE, RING_COLLAR_L, RING_COLLAR_T, RING_COLLAR_COVER, RING_CHORD_MIN_DEPTH, RING_CHORD_D | 0, 1.2, 0.4, 0.2, 3.0, 0.6 | rig.py:203-208 |
| COLUMN_PROUD, FOOT_REACH, FOOT_H (derived) | max(0.7, 0.15, 0.6) = 0.7; 2.4; 5.1 | rig.py:556-560 |
| BRIEF43_THICKEN, THIN, NEW_RINGS, NEW_HEAD_FIRST, RING_HEAD_KEEP_EVERY | 3, 0.6, 2, 73, 3 | rings.py:53-62 |
| WALL_OFF, WALL_TILT, WALL_FAN, WALL_MARGIN, WALL_SECTOR_MAX | 35, -0.5, 15, 1, 90 (deg) | lasers.py:48-53 |
| RING_TILT, RING_DOWN_COUNT, RING_DOWN_FIRST, RING_DOWN_OUT | -20°, 12, 273.75°, 5 | lasers.py:54-60 |
| DRUM_MARGIN, BEHIND_DRUM, SPEAKER_STEPS, SPEAKER_RANK, PER_PYLON | 2, 50, (3, 5), 1, 4 | lasers.py:61-73 |
| NUMBERS | PylonKey 29, PylonId 17, RingKey 61, RingId 13 | lasers.py:74 |
| SET_GROUP, POST_ID | 1, house.production.laser_post.%03d | laserrows.py:75,79 |
| LASER (BEAMS, FAN, RISE, MAX_REACH) and HEAD/LEDBAR/HAZE/SPEAKER/WASH/BRACKET/SENSOR/MONITOR proportions | 5, 40, 10, 300; dicts | fixtures.py:153-211 |
| MODEL_PART_CAP | 1000 | fixtures.py:142 |
| STRIP_T, STRIP_H, STRIP_END_GAP, STRIP_BREAK_CLEAR, STRIP_MIN_RUN | 0.6, 1.2, 0.2, 0.2, = LIT_MIN_RUN | strips.py:56-60 |
| Ram SLEEVE_D ... SLEEVE_END_CLEAR, SIDES | (see file) ; (1, -1) | rams.py:64-80 |
| SADDLE_SET | 0.01 | spines.py:102 |
| Compounds detail (FENCE_*, GATE_*, PLINTH_BRASS, HATCH_*, CAB_*, BASE_PLATE, BOLT, COLLAR, CAP_BRASS, TRAY_CLAMP, SHACKLE_D, GRATING, KICK, GUARD_POST, GUARD_MID_AT, LADDER_RUNG_D, LADDER_CLEAR, CLIMB_ROOM_SHARE 0.5, LADDER_HANDHOLD_SHARE 0.65, ACCESS_SIDE -1, CHUNK_LIMIT 1000) | see file | compounds.py:69-139 |
| HEAD_TILT_MAX_DEG, PYLON_ZONE_SPREAD, FOCUS_AT_CENTRE | 30, 1, 0 | client.py:39-41 |
| FIXTURE_COUNTS, GROUP_COUNTS, PYLON_COUNTS, PA_MODULES, GATE_COUNT, SOUND_POINT_COUNT, COLUMN_STRIPS (check counts) | see file | checks.py:51-68 |
| PA_ACCEPTED_CLEAR (accepted), PA_ACCEPTED_DECIMALS | 2.6, 1 | checks.py:40-41 |
| RAM_SWEEP_STEP | 0.25 | checks.py:62 |
| FIXTURE_CLEAR (roof dims, read) | 10.0 | seoul_roof_dims.py:109 |

Kit and Plan reads (Rust: `kit` lookups):
- `LASER_HEAD_CLEAR`, `PanHalfTurns`, `MomentPanSpeed`, `MomentTiltSpeed`, `MomentAccel`;
- `Kit.Detail` BEAM_CORE_W, BEAM_GLOW_W, BEAM_T, BEAM_GLOW_T, LASER_WIDTH, LASER_T, LASER_UNIT_*, LASER_LENS,
  LASER_STAND, HEAD_YOKE_T;
- `Kit.Light` ClubHead, ClubPar, ClubStrobe;
- `ShowVenues.hanmadang.Rig` (STADIUM_RIG), `LaserRigNames`, `Ripple.Travel`;
- Plan `AVATAR_H`, `BALUSTRADE_H`.

Stadium dims read directly: `GLAZING_R` 74.6 m (laserrows.py:69), `DRUM_TOP` (b1537fc32).

**Tolerances:**

| Name | Value | file:line |
|---|---|---|
| POST_TOL (m) | 1e-3 | seoul_production.py:45 |
| FIT_TOL | 1e-3 | :46; spines.py:97 |
| ANGLE_TOL (deg) | 1e-6 | :47; emitters.py:76 |
| HEAD_TOL | 1e-3 | rig.py:187 |
| RING_JOIN_TOL | 1e-6 | rig.py:209 |
| HANG_TOL | 1e-3 | spines.py:104 |
| SADDLE_SLOPE_MIN | 1e-6 | spines.py:101 |
| EPS, ALIGN_TOL | 1e-6, 1e-2 | compounds.py:149-150 |
| AXIS_EPS, AT_REST_TOL | 1e-12, 1e-6 | fixtures.py:147-148 |
| SEAT_TOL (rams), FACE_TOL | 0.01, 0.01 | rams.py:86-87 |
| MOUNT_TOL, ROUNDED_TOL, SEAT_TOL (checks) | 0.01, 1e-3, 2e-3 | checks.py:61-69 |
| STEP_SHARE (search step, a placement parameter) | 0.5 | monitors.py:54 |
| TOP_TOL (test only) | 2e-3 | tests/seoul_production_portal_test.py, b1537fc32 |

## 3. Iterative routines, give-ups and accepted figures

Show-bound routines (their outputs reach `SeoulShowPlan` bytes) keep their rule and port **operation for operation**.
Each is a placement rule, not a fix-up loop: nothing is placed and then moved until a check passes.

| Routine | What it decides | Rounds | Rule it stands for (Rust) |
|---|---|---|---|
| `_segments` rigtable.py:61 | ring Segments | n=3 upward | least n with chord sag ≤ RingSag. Closed form `ceil(pi/acos(1 - sag/r))` plus a ±1 check; Segments → piece count → LED runs' `sampleCount` (show) |
| `_over_band` spines.py:208 | hanger top on the Hang | 60 bisections per segment | the point of mid radius on a Hang segment. A quadratic solve is exact, but values feed Rig.Hangers → RingGaps (show): keep the bisection unless both agree after `round(3)` |
| `_hang` seoul_production.py:631 | ring unit z | 1 (floor) | ZMin less hang_reach, floored to 1e-3 (show) |
| `lowest_on_grid` emitters.py:135 | Centre Low, Edge Tilt | grid walk up then down | least grid tilt whose ray meets the plane (show) |
| monitors `_first_clear` and `place` monitors.py:92,128 | moved masts | ceil(180/step) steps, then bisection to 1e-3, keep + 1e-3 | nearest clear angle on the ring. Exact alternative: the angle intervals where the axis-aligned square's Minkowski sum with the well grown by keep meets the circle (`poly` offset + circle cut). Output → Spots.Floor.Exclusions (show) and Edge posts' checks; a method change may move a mast by 1e-3 |
| `wall_offset` lasers.py:136 | wall laser Yaw | none (free-sector rule) | keep |
| rams `layout` SIDES rams.py:152 | ram side | ≤2 candidates | candidate rule, kept |
| risers `_riser_across`, `_plate_floor` risers.py:33,65 | riser box | candidates 0 and the span ends; one push | candidate rule against reserved floor items (`BASE_PLATE`, `CAB_BASE` reveal). In Rust the compounds' floor items are a `compound-floor` keep-out the riser node reads, so the riser fit no longer reaches into the compounds module (`risers.py:46`) |
| `_lowered_column`, `_lowered_beam`, `_floor` (b1537fc32; `Cap` d33ad47a9) | portal tops | 1 | by construction: rig_top is a datum ceiling (roof dims, shell-free) every portal element is placed under. Intent 9's "rig is a keep-out below the envelope" |
| `underside_rows` rig.py:845 (post-hoc: reads every part written after `before`, rows.py:98) | Tower white lines | 1 | becomes a keep-out: each fixture element reserves `ring-mount` (its part boxes), LIT_CLEAR; the line nodes cut free runs against tiles. Same output if the solids are the same corners |
| `strip_runs` strips.py:158 | LED strip parts | 1 | PA carrier nodes reserve `pa-carrier` (STRIP_BREAK_CLEAR); strip nodes read it |
| fixtures `_room`, `_wall_bracket`, the LaserMinZ raise | fit | 0 (raise) | C assertions in the fixture node |
| ladder extension raise compounds.py:932, model cap raises | - | 0 | C assertions |

Give-ups and accepted figures:
- **PA_ACCEPTED_CLEAR 2.6** (`checks.py:40`; the user, 2026-11-04 "Grow down, accept 2.6"). The secondary ring, grown
  downward, comes within 2.6 of the PA hangers and modules, against FIXTURE_CLEAR 10. No placement rule removes it
  without moving the ring or the PA hangs (visible, and a show-data change). In Rust it stays a named exemption on the
  `production.ring-vs-pa-compounds` local check, not a keep-out.
- **COMPOUND_FIN_SHIFT 5.6** (`seoul_production.py:203`; brief 60, "the director's limit"). Compounds 3 and 4 move away
  from NEEDLE's drum-side fin. It is a single decided move, so not a loop. But it is Production yielding to a tower
  element, which runs against keep-outs-first (stadium-side elements reserve first and towers clear them). Carry it as
  a datum and flag it (section 8). The alternative is a compound keep-out that the fin respects.
- **DROPPED_BEAMS, dropped ring heads (RING_HEAD_KEEP_EVERY), no trusses (answer 123)**: decisions, not give-ups.
  Dead code to drop in Rust: `seats`, `trim`, `level_spine`, `truss_envelope`, `gusset_parts`, the truss chunk.
- I found no other ACCEPT_* constant in Production.

## 4. Checks

Tiers are from `tools/rs/checks/tables/seoul.tiers` (main). Only the ids that `check-review-corrections.md` lists
carry a review `file:line`. Every other id-to-function mapping below is my match of the tier text against the log
message and the function, so treat it as inferred; the line numbers are where I found the message. Forms:
- C: an assertion in the producing node;
- L: a local check over contacts or keep-outs;
- W: a whole-section check;
- P: page assembly.

| Id | Tier | Python | Form |
|---|---|---|---|
| spine-over-drum | block | `_check_rig` checks.py:232 | C in `production.hangers` (spines) vs the Stadium drumTop fact |
| megacolumn-vs-fins | block | checks.py:236 | C in `rig_envelope.<column>` vs finR |
| spines-outside-towers | block | `_check_outside` checks.py:306 (reads the Towers loft; vacuous now, no beam or truss envelopes outside the exposed ones) | belongs to Towers' `clear-stadium-envelope` (L over `stadium-rig-clearance`); retire here or keep as a Towers-side L |
| monitor-mast-vs-wells | block | `_check_monitors` checks.py:465 | C in `production.monitors.main` |
| edge-vs-stair-wells | block | rigchecks `_check_rim` :135 | C in `production.laser_sets.main` |
| ring-fixture-vs-avatar | block | `_check_ring_clearance` :621 | C per ring fixture node (lowest part vs floor + AVATAR_H) |
| centre-vs-walk-band, centre-vs-approaches | block | rigchecks `_check_deck` :105,113 | C in laser_sets |
| riser-access-faces-centre | block | `_check_risers` :405 (*inferred*) | C in `production.riser.<n>` |
| ring-window-per-band, ring-window-bands | block | rigchecks `_check_gaps` :151 | C in `production.anchors.main` |
| built-id-once | block | `_check_one_for_one` :131 | P (duplicate sourceIds over the section's elements) |
| fixture-sector, fixture-mount-exists, added-laser-speaker | block | `_check_fixtures` :152,157; `_check_added_lasers` :179 | C in `production.fixture_rows.main` |
| spot-dj-sets, spot-walk-band | block | `_check_spots` :448,454 | C in `production.spots.main` |
| archive-ids-in-meta, fixture-model-names, finish-known | block | `_check_parts` :549; `_fixture_models` :581; checks.py:891 | P |
| led-domain-ids, led-strip-attrs, show-run-ids, show-run-domain-rows, show-run-samples | block | `_check_strip_runs` :642, `_check_strip_parts` :686, `seoul_show_runs.validate` | C in each `production.strips.<run>`, plus P for cross-run uniqueness |
| laser-lens-min-z | warn | checks.py:163 | C in fixture rows |
| ring-vs-pa-compounds | warn | `_check_ring_neighbours` :804 (`rings.least_gap`) | L (ring nodes vs the PA and compound tiles), with the 2.6 exemption |
| pa-rams-travel | warn | `_check_rams` :832 (`rams.sweep`, 0.25 steps) | L per ram over its neighbours, sampled as stated |
| centre-vs-deck-opening, centre-vs-parapet, centre-beam-height, centre-vs-counters | warn | rigchecks `_check_deck` | C in laser_sets (counters: the Stadium djgear fact) |
| edge-lens-height, edge-vs-exclusions, edge-rim-band | warn | rigchecks `_check_rim` | C in laser_sets |
| riser-in-plinth, riser-in-fence, riser-clear-of-cabinets, cabinets-in-fence, fence-on-plinth, riser-square | warn | `_check_risers` :405 | C in `production.riser.<n>` and `production.compound.<n>` |
| led-vs-carrier | warn | `_check_strips_carriers` :673 | L (strip vs `pa-carrier`); true by construction |
| strips-vs-fixtures | warn | `_check_strips_clear` :753 | L (lines and strips vs `ring-mount`); true by construction |
| ring-window-clear | warn | rigchecks `_check_gaps` | C in anchors (exact `sector_overlaps`) |
| ring-hung-from-every-spine, hanger-on-spine | warn | `_check_hangers` :323 | C in `production.hangers.main` |
| tower-white-columns, tower-white-rings | warn | `_check_tower_white` :725 | C in the portal column and ring-line nodes |
| ring-sag, gate-fit, ladder-pitch | warn | `_check_structure` :190 | C in ring and compound nodes |
| spines-on-sector-bounds, spine-seats, ring-heights | warn | `_check_rig` :238, `_seat_ends` :254, `_check_spines` :360 | C in hangers and rings |
| monitor-on-ring | warn | `_check_monitors` | C in monitors |
| fixture-mount-gap, led-strip-on-ring | warn | `_check_mounts` :588, `_check_strip_parts` :722 | C in each fixture and strip node (against its mount surface fact) |
| spot-approaches | warn | `_check_spots` :452 | C in spots |
| model-part-cap | warn | `_check_parts` :543 | P |
| lights-dark, one-for-one, fixture-ids-unique, fixture-ref-built | warn | `_check_dark` :569, :122, :151, :159 | P (lights-dark per element C) |
| retired (25): led-strip-run-count, centre-low-derived, fixture-family-count, fixture-group-count, pylon-part-counts, dropped-beams, dropped-ring-heads, added-laser-unique, no-radial-trusses, truss-member-counts, spine-seat-source, pa-modules, sound-point-count, monitor-moved-set, monitor-archive-rows, monitor-exclusions, no-dropped-id-parts, part-total, frame-locked, gate-count, tower-white-total, set-emitter-count, centre-stage-exempt, material-finish, stadium-placeholders | retired | - | none |

New with b1537fc32: `tests/seoul_production_portal_test.py`, an offline test with no tier id. It checks every column
(except 003) and beam 002 at or under rig_top, and column 003 at or under return_top and at or over deck + SHOE_MARGIN.
In Rust these are C in `rig_envelope.<id>`. They would need a tier id from the director (No invented checks: they
enforce the user's "Lower the rig columns").

## 5. Proposed Rust elements

Node ids `seoul.production.<kind>.<key>`. Keep-out producers come first, fills after.

Keep-out classes Production reserves:

| Class | Reserved by | Solid | Clearance | Must clear it |
|---|---|---|---|---|
| `stadium-rig-clearance` | `rig_envelope.<id>` (lowered), `ring.<id>`, `fixture.<key>` | envelope boxes; ring band pieces (convex, Segments per ring); fixture part boxes | **open**: FIXTURE_CLEAR 10 (envelopes, fixtures) vs RING_CLEAR 20 (rings), intent 8. Two classes, or one class with per-solid clearance (`rust-roof.md` section 4: "A keep-out carries one clearance"; I did not read the keepout crate): director | every Towers element (`towers.clear-stadium-envelope`) |
| `ring-mount` | `fixture.<key>` (ring-hung units) | part boxes near the ring underside | LIT_CLEAR 0.2 | `ring_lines.<ring>` |
| `pa-carrier` | `pa.<n>` | carrier member box | STRIP_BREAK_CLEAR 0.2 | `strips.<run>` |
| `compound-floor` | `compound_floor.<n>` (data only, before risers) | cabinets + CAB_BASE reveal, column base plates (BASE_PLATE), tray foot, fence post feet | 0 | `riser.<n>`, the well guard in `compound.<n>` |

Consumed, not owned:
- rig_top (roof dims, shell-free) for the portal;
- the stair wells grown by `keep` (Stadium/Below heads) for monitors and Edge posts;
- Floor.Exclusions (fences, masts) for Edge posts (as check input).

| Layer | Node id | Inputs | Outputs | Count |
|---|---|---|---|---|
| 0 datum | - | Python lines (section 2), Kit, archive | consts | - |
| 1 index | `compound_index.main` | archive plinths, COMPOUND_SHIFT_Y | each PRODUCTION_ROLES object → compound, shifted geometry (replaces `_role`/`_by_compound` re-scans) | 1 |
| 1 | `compound_floor.<n>` | compound_index | floor-item boxes | 8 |
| 1 interface | `riser.<n>`, `risers.all` | compound_index, archive shaft and route, compound_floor | RiserBox → Stadium slab, Below | 8 + 1 |
| 1 interface (exists) | `rig_envelope.<archive id>`, `rig_envelopes.all` | frames, archive portal objects; **add** the truss bands (archive chords; or `roof.trusses.main` if its (z, h) equal `truss_band`'s), DRUM_TOP and roof dims for `portal_top` | RigEnvelope (lowered) + `stadium-rig-clearance` | 13 + 1 (nodes.rs) |
| 1 | `portal.<archive id>` | the same inputs as its envelope node | rows: footing, `column_parts` (Top lowered), `beam_parts`; chunk models Footings, Columns, Beams | 13 |
| 1 keep-out | `ring.<id>` | archive rings, THICKEN, sag limit | RigRing (InnerR, OuterR, ZMin, ZMax, Segments), rows (pieces, collars, chords), `stadium-rig-clearance` | 5 |
| 1 | `cross.main`, `pa.<n>` (+ ram) | rings; archive PA objects; Kit Ripple.Travel | rows CrossMembers and PaSteel (+4 ram parts each, attrs); `pa-carrier` | 1 + 10 |
| 2 | `hangers.main` | `roof.spine_curve.<T>` (3), rings, archive primary hangers | Rig.Hangers (+Saddles) rows; spines facts | 1 |
| 2 | `spots.main`, `detail.main`, `monitors.main`, `sound.main` | Stadium `interfaces` (+djApproach from the built stage), entrances, wells and head_reach (Stadium/Below), archive | Spots, Detail, Monitors, SoundPoints | 4 |
| 2 | `laser_sets.main` | Kit Rig, spots, monitors, detail, interfaces | emitters, posts, Deck | 1 |
| 2 | `fixture_rows.main` | compounds data, rings, pa, spots, detail, laser_sets, interfaces (wash, reveal), hang_reach | Fixtures (sorted, BindingKeys), LED runs, ArchDomains | 1 |
| 3 | `compound.<n>` | compound data, riser, compound_floor, house-id offset per compound (prefix sum of each compound's house-id counts, so the shared serial survives per-compound nodes) | rows `Compound%02d` | 8 |
| 3 keep-out | `fixture.<BindingKey>` | its row, its mount surface (ring, column box, post, fascia, cabinet) | fixture model rows; `ring-mount`; `stadium-rig-clearance` | 344 (+36 sensors and monitors as `sensor.<id>`) |
| 3 | `laser_post.<n>` | laser_sets (live) | LaserPosts rows | 20 |
| 4 fill | `ring_lines.<ring>` | ring, `ring-mount` tiles | RingLines rows | 5 |
| 4 fill | `strips.<run>` | ring, `pa-carrier` tiles | `led/<BindingKey>` rows | 30 |
| 5 | `anchors.main` | rings, cross, hangers, spots, Kit, interfaces | Anchors | 1 |
| P | page `Production` + `SeoulShowPlan.Production` | all; Stadium's and Towers' ArchDomains (client_domains) | pages, Show | - |

Order constraints against the other surveys:
- SA must export Stadium `interfaces` as exact f64s, with `djApproach` after the stage. It must also export entrance
  records, `peer_openings` wells (Below's heads), `floor.head_reach`, `LANE_W`, `djgear.set_geoms` (checks) and the
  `seoul_stadium_geom` kernels.
- Stadium's floor reads `risers.all` (Production layer 1 comes before the Stadium floor).
- SB/SC: `stadium.rig_megacolumn_clear` reads the rig envelopes and columns. Stadium's ArchDomains (fork and line runs)
  feed the client page.
- Roof: `roof.spine_curve.<T>` comes before `hangers.main`. Roof reads `rig_envelopes.all` (the exposed beam 002 cut),
  Rig.Rings and Fixtures; `roof.peers.Production` can switch from page peers to these facts.
- Towers: every `stadium-rig-clearance` producer (envelopes, rings, fixtures) comes before any tower element. Towers'
  wall domains go to the client page.

## 6. Proposed packages (disjoint file sets)

| Pkg | Python files | Interface | Depends on | Oracle |
|---|---|---|---|---|
| PR-0 (b5) | names and consts of all 24 | `seoul-production::names`, consts datums, fact types (CompoundRow, RiserBox, RigRing, Hanger, FixtureRow, LedRun, Spots, Detail, MonitorRow, Anchors) | - | compiles; datum line fingerprints |
| PR-1 | seoul_production.py adapters :300-577, risers.py | `compound_index`, `compounds_data(index) -> Vec<CompoundRow>`, `riser(n) -> RiserBox` | PR-0 | `python3 -I` dump of `section()["Compounds"]` and `riser_boxes(ctx)`, 1e-9, ids exact |
| PR-2 | rigtable `_portal`/`envelopes` + the b1537fc32 and d33ad47a9 delta, rig.py columns, beams, footings, envelopes | extend `portal.rs`/`envelope.rs` with `portal_top` and `Cap`; `portal_rows(member)` | PR-0, roof dims | dump at **d33ad47a9** (a worktree of `b3-rig-lower`), not the pin: Rig.Footings, Columns (Top, Cap), Beams, rig_envelopes, Frame rows |
| PR-3 | rigtable `_rings`, `_cross_members`, `_pa_hangs`; rings.py; spines.py live parts; rig.py rings, hangers, cross, PA; rams.py | `ring(id)`, `cross()`, `pa(n)`, `hangers(curves, rings)` | PR-0, roof spine curves | dump of Rig.Rings, CrossMembers, Pa, Hangers + rows; rams `layout` |
| PR-4a | spots.py, monitors.py | `spots`, `detail`, `monitors`, `sound_points` | SA interfaces and wells | dump of Spots, Detail, Monitors, SoundPoints; **byte-equal after round(3)** |
| PR-4b | fixturelist.py, lasers.py, laserrows.py, emitters.py | `fixture_rows`, `laser_sets`, `led_runs`, `arch_domains` | PR-1, 3, 4a; kit | dump of Fixtures, ArchDomains; byte-equal |
| PR-5 | fixtures.py, fixheads.py, fixlaser.py, fixgeom.py | `fixture_model(row, surface) -> rows`, `hang_reach`, `standing_rise`, `bar_size` | PR-0 | per-BindingKey model rows, Pivot, attachments and attrs exact; numbers 1e-9 |
| PR-6 | compounds.py | `compound_rows(n)` | PR-1 | `Compound%02d` rows per compound, ids exact |
| PR-7 | rig.py `underside_rows`, `free_runs`, `post_rows`; strips.py | `ring_lines(ring, tiles)`, `strips(run, tiles)`, `laser_post(n)` | PR-3, 5 | RingLines, `led`, LaserPosts rows |
| PR-8 | client.py, rows.py (Show), emitters anchors | page assembly for `SeoulShowPlan.Production` | all; SA/SB/SC/Towers ArchDomains | **`SeoulShowPlan.luau` Production block byte-identical** |
| PR-9 | checks.py, rigchecks.py | C/L/P per section 4 | all | each check's PASS lines on the pin; negative cases |

## 7. Algorithmic improvements

- `_role`/`_by_compound` re-scan every object against 8 plinths on every call, and are called dozens of times per
  section. One `compound_index` node fixes it. `_part` re-runs `runpy` per call, which is moot in Rust.
- `ctx.role(PA_MODULE)` searched linearly per module (`fixturelist.py:142`) and `_nearest` scans: index by id.
- `underside_rows`: 242 ring pieces × every fixture part (prefiltered only per ring by z) → a `spatial` index over
  `ring-mount` tiles.
- `rings.least_gap` (check): already AABB-prefiltered, then `prism_distance`; use `spatial` for the near set.
- `_segments`: closed form. `_over_band`: a quadratic (only where the rounded output is provably equal; section 3).
- Monitors: exact blocked-arc intervals (`poly` offset of each well by keep, Minkowski with the square, cut by the
  circle) instead of the 0.5-side sampled search. That is exact and also removes the case "a clear stretch narrower
  than the step is passed over" (`monitors.py:54`). It is show-bound (section 8).
- `rams.sweep` (check) samples the travel at 0.25. The ram is one degree of freedom, so the per-pair gap is a smooth
  function of d; an exact minimum over [0, travel] is possible, but the tier text says "sampled every 0.25". Keep the
  sampling unless the director wants exact.
- `lowest_on_grid`: keep (a few steps; the result defines show bytes).

## 8. Visible-joint and visible-change risks (for the director)

1. **Anchors.RingGaps follows the Rust Roof.** Hangers hang from `roof.spine_curve` (`spines.py:248`), and RingGaps are
   cut at the hangers' footprints (`client.py:190`). The Rust Roof has no byte parity, so a spine moving by ≥ 0.0005
   moves a RingGap `From`/`To` and changes `SeoulShowPlan.luau`'s hash, which forces a numerics regeneration. Decide
   one of: accept a regeneration at the Roof cutover; pin the hangers to the Python roof's curves until then; or hold
   hanger positions as data.
2. **Lowered portal (b1537fc32), visible by design:**
   - columns 001, 002, 004, 005 and 006 shortened (cap plate, splice-band count, Tower white strips shorter);
   - beam 002 lower;
   - column 003 extended to the return's skin top;
   - envelopes shrink, so NEEDLE's fin housing and GUST's and SKY GATE's pilasters must stop at the same envelope
     (intent 8).
   
   Column 003 also loses its cap plate (d33ad47a9). Not in the pin: the Rust oracle must be the branch's dump.
   The Roof cuts SKY GATE's spine within FIXTURE_CLEAR of beam 002 (`seoul_roof.py:828-833`), so lowering the beam may
   move that spine's end. A moved end would move its hangers and then `Anchors.RingGaps` (item 1). b1537fc32
   regenerated no page, so this is unverified either way.
3. **Stadium-sourced show values:** washes, reveals, Spots, Centre and Edge sets and LaserWall come from Stadium
   `interfaces` and the built stage; masts and Edge posts come from Below's wells. Any Rust Stadium or Below difference
   is a show-byte change. SA's interfaces need value parity, not just geometry parity.
4. **Monitor search method:** an exact method may differ from the bisection by up to 1e-3 per moved mast (4 masts), so
   Spots.Floor.Exclusions bytes may change.
5. **COMPOUND_FIN_SHIFT 5.6:** compounds 3 and 4 stay moved. Inverting it (the fin keeps out of the compounds) would
   move the compounds back 5.6 studs: visible, and it moves fixtures (pylon heads, lasers, speakers), so show data.
   Keep it as a datum unless the director rules.
6. **The keep-out's clearance choice (section 5):** making the rings FIXTURE_CLEAR instead of RING_CLEAR 20 changes
   what Towers may approach. This does not touch production's own geometry.
7. **Per-element chunking:** Python fills shared chunks (`Footings`, `Columns`, ... `_2`) in write order. Per-element
   models in Rust would rename Models (no show reader names them; the Frame chunks are not show data). The fixture
   models `Rig/<group>/<BindingKey>` and `led/<BindingKey>` must keep their names and hierarchy.
