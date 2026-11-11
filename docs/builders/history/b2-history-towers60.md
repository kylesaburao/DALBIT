# b2 history: brief 60 (the towers), the roof, the DJ podium and ring LEDs, and b1's GUST (to 2026-11-11)

History, not live state: the live record is docs/builders/b2.md. Three files are kept here as they stood at the close-out of brief 60's MOONLIGHT turn (2026-11-11): b2.md (with its pause record), b2-towers.md and b1-gust.md.

---

## PAUSED 2026-11-11 (brief 60, b2-towers area): read this first

The brief 60 area file is docs/builders/b2-towers.md; this record supersedes its "In flight" and "Train" sections.

**Train:** origin/b2-60-train 5d45d9f3 (worktree k-bbq-roblox-b2-60fold). Folded: main 821e513d, kit cf60a2f8 (colours,
kit.md, eave4 slab lift, eave5 back plates), GUST f124edd8, SKY GATE skygate3 1c69255d (FIN piers, DL.offset fix),
terrace3, b3-60-cand 8113b817 (lobby, NEEDLE, courses), b3-60-planfix 7159a954 (Stadium), b3-60-roof c639781d, roads2
867ba200 (prism (870, -920), boulevard walks end about x 1290, Site forecourt carries on, links 1 and 2). FACES_FROM_KIT
on. Not regenerated since regen1 (the SeoulPlan pages on the train are stale).

**Not folded:**
- b2-60-towerfix 7517111c (WIP): SKY GATE kit face stone SET off rig steel, 003 exposed (approved); NEEDLE terrace walk
  and benches end at fins 019/034/047 (approved; probe expects 6 benches, BENCHES_MIN 4 must hold or stop and ask).
  seoul_towers_terrace_test has 1 unnamed FAIL; the other four suites pass. seoul_plan not run on it.
- b2-60-below (= train, no edits): Below's 2 FAILs, the perimeter footing break at "North-east service passage leg 3"
  leaving stadium.perimeter_column.006 off a segment, and 12 structure parts over the roof top near (1935, -275). Likely
  one cause: seoul_below_service._column_lines guards only the column's width while perimeter_footing breaks the whole
  angular hull; narrow the NE leg's break (see scratchpad b2/below notes, not kept).
- b3-60-roof c2a557f6 and b3-60-roofskin (b3's remaining 19 Roof FAILs: skin taper on plates, GUST curbs, fin/pilaster
  vs slot clearance, skin by the spine feet 1.957 off seats, return fill vs tip beam, rig and fixture clearances, J
  recount; "roof over the rig -42.9 at beam 002" needs a roof-side fix since 003 stays exposed).

**Remaining FAILs by section (last known):** Site and district clear on roads2. Below 2 (above). Stadium: b3's planfix
suites green, its --check pending. Towers: SKY GATE CLEAR and NEEDLE walk/seats fixed on towerfix (unverified in
seoul_plan). Roof: b3's 19.

**Second pass:** house column 003 with the roof landing; collar deck holes; remove seoul_towers_ring* (b3's lobby design
still imports them); GUST junction infill to MOONLIGHT's glass bays; NEEDLE's terrace segments past the fins
unreachable (with the fin openings); roof seat 18 FAILs, brace, spine kink, curb look, seoul_roof_edges split, placing
guard, roof_cuts name, plate bounds, rig_envelopes loop; NEEDLE's 6 lost spine-light stations; failing suites
facade_recess (old cases), crown, lines, sky_floor, raft, loft (ROAD_ROOM 7.52 vs 7.7).

**Resume steps:**
1. Fix the terrace test's one FAIL on towerfix (run seoul_towers_terrace_test alone to name it), then the Below fix,
   then fold towerfix, below and b3's last roof shas into the train.
2. One uncapped regeneration on the train (context_plan, seoul_plan, district_plan, numerics --plain and --check;
   never cap FAIL output), then seoul_plan --check, district checks, numerics --check and the code-quality gate once.
3. Update docs/detail-notes/60-towers/deploy.md: no rehearsal; one writer for every section; the one Play in MOONLIGHT
   after the last section; backups kept until it passes; the Site forecourt handover.
4. Merge the train to main; send the sha to the director, b1 (laser_aim_windows, Rig.Aims on top) and b3.
5. One moonlight-writer from docs/detail-notes/60-towers/writer-brief-draft.md (fold in writer-notes-stadium.md and
   writer-notes-production.md; call shapes in build5o-calls.md), then one fresh Sonnet playtest with deploy.md's checklist.

## b2: the stadium roof, site, outside fixes, DJ podium and the stadium's LED rings

b2's durable state (docs/builders/README.md), written 2026-11-09. b2 took over b3's area this session from
`docs/builders/b3.md`, which stays as history. The earlier b2 area (brief 51's laser engine, brief 48's show tools) is now
b1's, and its notes are in `docs/builders/history/b2-history-laser51.md`.

### The area
- **Test place:** TestPlace2 (placeId 72231162201649, Rojo 34873, checkout `~/Documents/MOONLIGHT/k-bbq-roblox-testplace2`).
  Rojo and checkout moves go through the director (f5 runs them).
- **Owns:**
  - the Seoul stadium roof (`studio/context/seoul_roof*.py`);
  - the towers' feet apron (`seoul_towers_lobby_design.apron`);
  - the Site's tower-face beds (`seoul_landscape*.py`);
  - the outside seat and feet tests;
  - the stadium stage and DJ podium: `seoul_stadium_stage.py`, `seoul_stadium_djsets.py`, `seoul_stadium_djgear.py`, and
    `seoul_stadium_dims.py`'s podium values;
  - the stadium DJ runtime in `studio/club`: DjRotation, DjSwaps, DjSwapRoute, VenueDjs, VenueStage's DJ part,
    VenueGeometry/VenueRun's Sets and Walk, StadiumDjLights, StadiumDjStands, DjScreenLevels' stadium map,
    StadiumBlastsPlan's Spots.Stage;
  - the stadium's ring LED patterns (brief 57): `StadiumLedPatterns`, `StadiumLedSeams`, and their wiring in StadiumStrips,
    RigStadium and RigStadiumSetup;
  - for brief 59 item 4 only (the director, 2026-11-10; s4's area has no builder this session): the towers' roof seat,
    `seoul_towers_roof_seat.py` and its checks, and the new `seoul_towers_roof_brace.py` (SKY GATE's tip beam and knee
    brace). They go back to the towers' owner once item 4 is live.
- **Not mine:**
  - the stadium walls (brief 56; b3 this session, from `docs/builders/w1.md`). The forks read `seoul_roof_edges.plan(...).mouths`
    and the meeting end's springer wedges;
  - the laser engine, FlashGuard, EnergyStep and the rig: b1.

### Live in MOONLIGHT
- **Brief 53, the Stadium and Production turn**, from main 5da6ddcd with plan 51a806c48940 (2026-11-09):
  - Stadium went from 9,154 to 8,477 parts through the SeoulGraft chunk route. Out: Counter01-10 and Reveal03-10. In:
    Set01 and Set02 (182 each). Floor01-06, Reveal01-02 (24 parts each) and Stage changed.
  - Production was fingerprint-equal (11,548 parts) and only took the stamp.
  - BuildVersion_Stadium and BuildVersion_Production are 51a806c48940. The place is at 382,434 parts.
  - Locks PASS. Joints are covered offline by seoul_plan ALL PASS and seoul_stadium_joints_test. There is no committed
    joints.luau harness for a Seoul section.
- **Through Rojo, on main:**
  - brief 53's runtime (the two-set rotation, the walk via Spots.Walk.Via);
  - the stadium mixer's `level_meter` and the laptop screens lit (d805edee);
  - brief 57's ring LED patterns (a398d62c);
  - the DjFront lights by stand (b1d16951).
- **Earlier, from b3:** the roof, the Site kerb beds and the brief 52 aprons (see b3.md).

### Brief 53 (DJ podium): done
- Items 1 to 17 are built. Two CDJ sets: Set01 at archive 270 on the entry axis, Set02 at archive 90.
  - Each set is 8 facets (48 degrees), with Kit-sized gear on the counter top along the arc.
  - The stand ring is at 26.96 studs. The walk runs on the 180 side, through plan `Spots.Walk.Via`, from
    `DJ_WALK_VIA_DEG`.
- 18 obsolete SharedFamilyScene numerics files were replaced through the 45-precomputed-shows step 3; the folder check
  was clean.
- **DjFront (items 3 and 14):** the playing stand plays as ECLIPSE's light does; the active set's other 3 stands are dark;
  the idle set sits steady at built Brightness x `Kit.ShowVenues.hanmadang.Djs.IdleFront`.
  - The server publishes `Kit.ShowVenueAttr.DjSet` and `DjStand` on the venue Configuration.
  - The lit stand moves at the track change that starts the walk.
  - With no DJs published, every light plays.
- **The deck lasers** (b1's item 84): built only once Kit's stadium laser Set Centre is `Live = true`, which b1 switches
  after its landing (the user said turn them on). That needs a plan and numerics regeneration and a Production turn.
- **Play in MOONLIGHT (director's playtest):**
  - PASS: DJs at Set01, the group walk and back, the green room, the screens.
  - The StadiumBlastsPlan nil ParapetR came from a stale sync, which f5 is healing; to be rechecked after the heal.
  - The deck lasers are not live yet (above).

### Brief 57 (ring LED patterns): on main a398d62c
- **The six patterns**, each run's own levels from its ring rank and sector:
  - chase (adjacent rings go opposite ways);
  - ripple;
  - alternating sectors;
  - sector sweep;
  - unison hold;
  - unison flash on drop hits.
- **They follow EnergyStep**, b1's one source shared with the lasers:
  - Calm: chase and ripple at LED_BASE, a step every 2 beats;
  - Groove: alternate, sweep and chase on the beat;
  - Build: the same plus ripple, doubling each build step up to the cap;
  - Drop: hold, then twice a beat.
- **Pattern changes** come every 2 bars on bar lines, deterministically.
- **The per-run limiter** is local in `StadiumLedSeams`, with b1's `FlashGuard.emitter` rules (a strict 0.1 s gap). When
  b1-55-flash lands, the switch is three calls in `RigStadiumSetup.ringLedsOf`.
- **The builder's five calls** are recorded in the brief.
- ClubRigLed, SeoulRoom and StadiumRings are untouched (ECLIPSE unchanged; no numerics input).

### Brief 55 items 6, 7 and 23: per-lamp flash limits (done, both venues)
Every laser and lamp flashes at most once per 0.1 s on its own key (`FlashGuard.emitter`/`emitterKey`, rate
`Kit.ClubLife.Show.Flash.MaxRate`). REDUCE MOTION still gives no flashes, through each path's own calm check.
- **Part A, runtime (main 8f96da80):**
  - Stadium: bar strobes, LED strips and heads, each keyed per lamp; STROBE BURST is limited per lamp where it's written.
    One EmitterState per session, shared with the ring LED runs, which are limited once.
  - ECLIPSE: ClubRigLook's strobes and heads are separate lamps (a head's flash no longer blocks a strobe's), and each
    inlay tile has its own key.
  - A held source (room strobe, cue) asks each frame and starts on the first frame the gap allows.
  - Proofs SAME. Golden DIFF only on the heads' flash writes.
- **Part B, compile (main 56e0639b, numerics regenerated):**
  - Keys: heads/<id> from the onset groups, architecture/<domain>, lasers/<projector>.
  - RoomLights.limit runs on FlashGuard.emitter with the compile's keys. RaveCones already meets the cap per cone (comment
    only), and CapMode "Rig" stays.
  - Proofs DIFF only in the per-emitter key rows; golden SAME.

### Brief 56 version 2: parked
- d2 has paused brief 56 v2 until the user asks for it. w1's StadiumStrips change requests (items 53 and 57) are in
  `docs/detail-notes/56-stadium-walls/stadiumstrips-requests.md`. They are mine to review when it resumes.
- Agreed for w1's fork show runs: the fork domains go after the towers' (option A). They carry a non-sector group, which
  StadiumLedPatterns skips silently. stadium_render_leds:48 compares with `#Production.ArchDomains`.
- Roof item 41 option A and rule 4 option A (one uplight housing per clear window) are settled with d2.

### Brief 59 item 4, the roof half: on main (9bd5a34b), MOONLIGHT turns with b3's writer run
The user's answers are in `docs/prompts/59-stadium-queue.md` "The roof interview" (drawings judged: b3's plan, then b2's
return and column options; captures 01 and 02 from TestPlace2 sent).
- **The arrival mouth** (GUST to SKY GATE) mirrors about the entry axis: R = rA + (mouth_r - rA) sin(pi s), rA GUST's end
  (262.31), crown 282.0 at 270; heights unchanged. GUST's half moved out by up to 4.7 studs.
- **The return** (RoofReturnSkyGate, `seoul_roof_edges_return.py`): a level 4 x 12 oak beam from the mouth's end E (r 262.31 on
  312.85) through a springer at E to J on SKY GATE's portal column 003's arrival face (r 276.83, archive 317.57), 26.51 long,
  its root end cut parallel to the face (37.5 degree skew) on a dark bronze shoe. J is placed so the shoe seats wholly on the
  face (`Shell._seated`). The warm line runs unbroken from the mouth onto the return.
- **SKY GATE's bearer** (`seoul_towers_roof_brace.py`): one bronze tip beam (3 x 8, BEARER_BEAM_ROLE, the shoe's contact rule
  against the return) square to the nose's facet under E, a 45 degree knee brace, plates with brass caps, a channel for the
  line. The strip between the return and the nose is open sky (the dry zone shrank).
- **Rules added:** an edge shoe reaches its face (GUST edge_l 7.24 to 7.98 deep); a shoe seats on any face of a member
  (FB_MEMBER_SIDES); the rib past_end rule, confined to the 12 ends standing over S (11 of them already on main).
- **Shell:** the outline window eases R off E and bridges J's beak (`seoul_roof_window.py`); creases E 0.067, J within the
  same column step's crease on main.
- **Splits:** `seoul_roof_lattice`, `seoul_roof_pieces`, `seoul_roof_window`, `seoul_roof_slot`, `seoul_roof_tower_rules`,
  `seoul_roof_skin_corner`.
- **Counts (pages):** Roof 56,534 to 55,685; SkyGate/RoofSeat 160 to 65 (the slot from 312.85 to J gone, the bearer's 15 in);
  Towers 70,791. Candidate 8be1a44d, in b3's train f99fd99e (167 suites, gate, numerics fresh).
- **Notes passed to the user (not faults):** from the plaza the mouth's warm line reads as dashes through the forks' top shoes
  (brief 56 item 41's channel); SKY GATE's white vertical line passes in front of the shoe at J.
- TestPlace2 holds this build (Stadium, Towers, Roof at plan cb4fe4cd156b; Production older).

### The towers as built, surveyed for brief 60 (2026-11-10, read-only)
Captures from TestPlace2 (Towers at plan cb4fe4cd156b), local and gitignored, in
`~/Documents/MOONLIGHT/k-bbq-roblox-b2-59/docs/59-captures/towers/`. What they show:
- 01b: wide view from the south-east, with all three towers whole and the stadium in front. It is hazy with the sun in frame,
  and the towers read SKY GATE, GUST, NEEDLE from left to right.
- 01: from the reference's west bearing. Skyline towers E and ESE-mid hide GUST and SKY GATE there. The three towers sit
  within about 2 degrees of bearing of each other from any distance, so no city-side frame matches the reference's
  arrangement.
- 03-*: a mid-height facade close-up of each tower.
- 04-*: the crowns, and SKY GATE's through-portal from the east.
- No dusk view: Edit mode has no running clock. A dusk view needs a Play run with the SkySync cue attribute.

Against the reference (`docs/detail-notes/seoul/towers-v2-reference.png`):
- Proportions: all three read as thin rods. Heights are SKY GATE 2,756, GUST 3,056 and NEEDLE 3,555 studs, on shafts about
  300 to 330 studs wide at the base and 190 to 260 at the top. The reference's masses are stout, and GUST and SKY GATE bulge.
- The lit lines are thin white neon drawn on flat or smooth glass across even floor bands. In the reference each line is a
  crease between glass facets, so the surface folds and twists.
- GUST is a tapered rounded-square prism. Its corner lines turn -86 degrees and its diagonals -145 to -173, over flat faces.
  Its crown is a flat top with a small box.
- NEEDLE is a smooth round drum. Its 4-ribbon double helix ends at a lit ring about two-thirds up, under a tiered spire; the
  reference runs crossing lit facets to a single point.
- SKY GATE is a round drum with two near-vertical lines on its north and west faces only. Its through-portal crown reads
  only from the east or west.

### Open items
1. Done (bb66ac75): the ring LED limiter uses `FlashGuard.emitter`/`emitterKey`.
2. Done: the deck lasers are live (Production 11,660 parts, main a75a61fd, plan 7c95cd095516).
3. Brief 50 item 38 (30 short roof stations), Skin21 rows 54984/54897 (a false joints reading), and Below's 7 stair corners:
   as in b3.md, with the director and the user.
4. VenueStage is at 954 lines (the split threshold is about 1,000).
5. The README's Spots lines for the podium (b3.md "Still to do") are not yet checked against the two-set wording.

### Worktrees and branches (pushed)
| Branch | Worktree | State |
|---|---|---|
| b2-53 | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-53` | merged (5da6ddcd) |
| b2-53-fix | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-53fix` | folded into b2-53 |
| b2-laptop | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-laptop` | merged (d805edee) |
| b2-57 | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-57` (now on b2-areafile) | merged (a398d62c) |
| b2-djfront | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-djfront` | merged (b1d16951) |
| b2-ledflat | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-ledflat` | merged (4c59322a) |
| b2-57i5 / b2-57i5-final | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-57i5`, `-b2-57i5f` | merged (bb66ac75) |
| b3-53, b3-53-run, b1-84 | b3's scratchpad worktrees | spent (in 5da6ddcd) |
| b2-59, b2-59-seat | `~/Documents/MOONLIGHT/k-bbq-roblox-b2-59`, `-b2-59-seat` | merged (8be1a44d, via f99fd99e) |

### Brief 57 follow-ups (on main)
- **4c59322a:** a flat room row (spread within `Kit.StadiumLedPatterns.FlatSpread` 0.02) gives the ring runs to the patterns. The
  room-or-patterns choice latches per bar.
- **bb66ac75 (item 5):**
  - A room row wins the rings only when the 30 runs' means differ by more than FlatSpread. Path fields paint every run alike,
    so they give way to the patterns.
  - The drop's unison hold plays only in a stretch's first 2 bars.
  - The ring flash limit goes through b1's `FlashGuard.emitter`/`emitterKey`.
  - Non-sector ArchDomains rows (w1's fork_line runs) are skipped silently.
  - Offline, StadiumBigRoomHouseD 30 to 56 s: all-equal frames went from 56.9% to 17.4%, all of them the drop's first 2 bars
    plus hit lifts. At most 5 flashes per run per second, against the cap of 10.
- The ring LED limiter switch (open item 1) is done.

### Roof reviews for brief 56 (w1, d2)
- I agreed to `seoul_roof_edges` splitting its checks into `seoul_roof_edges_checks.py`, and to the mouth rows being classed
  as beam (plates, springers, cores, oak) or lights (line, fills, uplights) by their Meta component.
- Non-shoe fork rows stay more than JOINT_TOL from every mouth row.
- Item 41 option A: the light line runs unbroken through a channel in each shoe. Each shoe row keeps LINE_REVEAL clear of the
  line rows in every direction and never sits in front of a Soffit light's face. The continuous-line spacing check applies,
  and the uplight housings slide clear of each shoe's full reach plus LINE_REVEAL.
- I review w1's revised diff before it merges and send the review straight to d2.

---

## b2-towers: brief 60's tower kit, SKY GATE, the Towers core, the site and roads, and the train

b2's durable state for brief 60 (docs/prompts/60-tower-redesign.md), written 2026-11-10 at the overlapped replacement
(~750k tokens). A new builder takes this area over cold from this file. The older b2 area (roof, DJ podium, ring LEDs)
is in docs/builders/b2.md and still applies; this file adds brief 60.

Peers (message by id, never by name): b1 (GUST) a1b81caae02d28765, b3 (NEEDLE, forks, tie, collar-drum, lobby, now the
roof re-landing) a66440fa0389fec1a; the director is `main`. m1 (the boutique) reaches you only through the director.

### The area
- **The shared tower kit** (`studio/context/seoul_towerkit_*.py`, contract `docs/detail-notes/60-towers/kit.md`): owner
  of its API, module layout and consistency; b1 owns skin, lattice and junction; b3 owns fin, roofstone and crown (incl.
  pilaster); b2 owns the rest (values, form, rhythm, sink, spec, face, eave, band, cap, bracket, seal, glyphs, collar,
  prism, show, planter, stair, sample). Every piece change is reviewed and merged by b2 onto `b2-60-kit`.
- **Kit values:** `Kit.SeoulTowerKit` (sizes, flat, read by `kit_number`) and `Kit.SeoulTowers.Finish` (the layered
  palette in the "Future Korean first" values: TowerPlinth, TowerStone, TowerFin, TowerBand, TowerBronze, TowerGlass,
  TowerSoffit, TowerJoint, TowerAccentMetal<Gust|Needle|SkyGate>, TowerGlow, TowerSeal, TowerSealStroke, TowerAccent).
  Placeholders still pending the user's values: TowerAccent (cyan, now P:LedWhite), TowerSeal (hot neon red, now
  P:SealRed), TowerGlow (hanji white, now P:Glow), TowerSealStroke (Neon 150,150,146, softened glow; value for the user's
  look). Restyle levers are single values: SLOT_W, PIER_SLOTS, SHOW_EAVE_ON, SHOW_CHAMFER_ON, JOINT_PITCH,
  GRADE_Z_<tower>, BAND_LIFT 25 / BAND_LIFT_RUN 120 (the massing K's corners).
- **SKY GATE** (`seoul_tower_skygate.py`): the tower module (spec, base_spec, add -> AddOut, RUN_COUNTS, terrace_site,
  site(ctx).door, sky_z).
- **The Towers core** (`seoul_towers.py`, `seoul_towers_kit.py`, `seoul_towers_joint.py`, loft's kit branch,
  footprints, raft at the collar line, sky floors as empty shells, the terrace on the collar top with its stair, the
  lifts' tower rows). Per-tower entries in shared modules belong to each tower's builder; module-level changes go
  through b2. The lobby design files (`seoul_towers_lobby_design*.py`) and `seoul_stadium_joints.py` are b3's.
- **The roof:** b2's area, but the brief 60 re-landing was moved to b3 by the director (b3-60-roof); b2 reviews and merges.
  b2's temporary ownership of `seoul_towers_roof_seat` and `seoul_towers_roof_brace` passed to b3 with it.
- **The site and roads** (seoul_site, seoul_landscape*, district_plan's Seoul parts, Below's NE service stair).
- **The train** `b2-60-train` (b2 owns it) and the deploy pack `docs/detail-notes/60-towers/deploy.md`.
- **TestPlace2** (placeId 72231162201649, Rojo 34873, checkout ~/Documents/MOONLIGHT/k-bbq-roblox-testplace2, moved by
  the director; last at b2-60-kit 1d5c014c). Scratch model ScratchSealCheck (the three seals) is built there, unsaved.

### Branches (pushed) and what each holds
| Branch | Head | State |
|---|---|---|
| b2-60-kit | 2e87804e | the kit (incl. b1's kept_piers in rhythm, JUNCTION_* removed); 21/21 suites |
| b2-60-train | d920b0ae | off main dde6c32e: kit 2e87804e, core 86d2ec97, boutique c8e30dce, deploy 5993d633, lifts 94672251, roads c586e740 |
| b2-60-core | 86d2ec97 | core switch + terrace-r merged + kit readers (in the train) |
| b2-60-skygate2 | 44ce4922 | SKY GATE round 3 (sky floor in the lintel); its suites were running (log scratchpad suites_r3.log) |
| b2-60-eave3 | not pushed yet | the eave law fix (implementer running) |
| b2-60-terrace2 | not pushed yet | terrace walks and tree spacing on b3's b77ab540 (implementer running) |
| b2-60-lifts | 94672251 | plan-square cores, loud refusal, bank_case; in the train |
| b2-60-roads | c586e740 | link2, east ground strip, NE stair bent passage at (1840,150), prism to (910,-880), head path to the plaza; in the train |
| b2-60-terrace-r | b3a2fadb | terrace on the collar top, the stair, empty sky shells (in core) |
| b2-60-deploy | 5993d633 | the deploy pack (in the train) |
| b2-60-face2 | 74014872 | face eave tips, zones, base_spec (in the kit) |
| b2-60-bay | 0c76218c | the dropped sample bay; spent |
Spent worktrees: b2-60kit/band/bracket/seal/face/skygate/roads/bay/core/place/show/terrace/lifts/eave3/deploy/terrace2/
train/handoff under ~/Documents/MOONLIGHT/k-bbq-roblox-b2-60*. Keep b2-60kit and b2-60train; others may be removed once
their branches merge.

### In flight at hand-off
- kit.md lines 117 and 138 still name JUNCTION_INSET; fix kit.md items 8, 9, 16 (junction is now floors behind skin).
- eave3 implementer (b2-60-eave3): constant-thickness eave lift (the soffit rises; outer face h thick), band_eave helper
  shared by band, collar, face; rebase on the kit. When pushed: merge into kit, send sha to b1 and b3 (they recheck),
  then train. The director called it high priority.
- SKY GATE implementer (b2-60-skygate2 44ce4922): suites running; then merge into the train. Pier finish stays STONE
  with a NOTE until skin's pier_finish is used (it is now on the kit via b1's inline-kit: switch SKY GATE's legs and
  lintel piers to V.FIN).
- terrace2 implementer: walks 12 wide from door 1 to each end, tree gaps 30 to 40. Send b3 the sha.
- Waiting on peers: b1's integrated GUST (gustbuild + doors + kit 8b9cc22b; replaces GUST in the train wholesale);
  b3's b3-60-train with my train merged and its lobby (b3 resolves the 9 terrace/lobby/sky conflicts by owner: terrace and
  sky files to b2's side, lobby and stadium joints to b3's), b3's roof (b3-60-roof, blocked on the forks' knuckles,
  b3-60-forksfin), b1's pylons 8acb2d58 and exposed 21b312a2 (merge into the train).

### The train: what's left before the regeneration
1. Merge: kit (keptpiers, eave3), SKY GATE, b1's GUST, b3-60-train (NEEDLE, collar, joint block and band, fromkit,
   shoes, forkcheck, lobby), b3's roof, b1's pylons and exposed, terrace2.
2. Flip seoul_stadium_wall_forks_faces.FACES_FROM_KIT to True once all three tower modules load (b3's seam).
3. Known failures to clear on the train: seoul_tower_gust_test and seoul_towers_terrace_test (old GUST; b1's rebuild);
   the plan check's crash in GUST's junction band call (same).
4. Then (the director's accepted order): one regeneration (seoul_plan.py all pages + SeoulShowPlan/SeoulNames;
   district_plan.py; ContextPlan from context_plan.py; numerics --plain and --check per the movement-data procedure),
   the full suite and the gate once, the rehearsal in TestPlace2 (full world; the director moves the checkout to the
   train sha), one Play on a fresh Sonnet playtest (checklist in deploy.md), then ask the director to release turns a to
   g back to back (deploy.md: District+context, Site, Below, Stadium (b3), Towers, Roof, Production (b1)). No Play in
   MOONLIGHT between turns; turn e may fall back to a whole-root swap folding turn g in.

### Peer agreements and rulings (binding until changed)
- Tower module contract (seoul_towers_kit.py header): base_spec(ctx) (no exported cuts) and spec(ctx) = base_spec +
  exported cuts (forks, tie, roof); add(ctx, rows, ids, parent_model, stream) -> AddOut(counts, eave_lines,
  chamfer_lines); RUN_COUNTS {eave_line, chamfer_line}; terrace_site(ctx) -> TerraceSite; site(ctx).door (a spec.Cut);
  sky_z(ctx) optional. face.tower_spec(cuts=False) uses base_spec (breaks spec -> exporters -> joints -> spec).
- Cuts are world rects spec.Cut(a, b, z0, z1, kind) with kind CUT_STONE (default) or CUT_OPEN (doors, joint passage);
  form.edge_span at the span's height is the one world-to-face rule; face.cuts_on(spec, bi, fi, z0, z1) assigns a cut to
  a face. face_at(cuts=False) for placement, cuts=True for checks.
- band(sink, shape, z, *, accent): z is the band's TOP. cap(sink, outer, inner, z, *, soffit, finish): on z / below z,
  outlines need not nest. Eave law: on a Shape the chamfer face is the corner; reflex vertices level; square convex
  corners build; stone(sink, piece, seg, *, skin, finish, underside, meta, component, gaps, flags, breaks).
- collar(sink, outline, z0, z1, *, accent, holes, openings (b3's Quad by fields, spec.Cut, rects), wraps, deck_holes);
  the drum-side opening is b3's JB.opening Quad, full height to DRUM_TOP; the collar's stone beyond the rays is the jamb.
- The collar meets the drum on all three towers, its top 67 (the drum's top); place_on_pad(ctx, key, build_form,
  MEETS_COLLAR) clears b3's joint_line (60-gon). The terrace ledge ends at the roof-headroom bearing (~±28.4), owned by
  seoul_towers_terrace_ledge; joint() gives J_TERRACE {T_Z} only for kit towers; the roof reads the Terraces row's ends.
- Roof (b3 writes): face_at for seats and edges; shoe depth 0 on stone (COPLANAR_SET off); no cut on fins or pilasters;
  edge shoe cuts run back to the face line at their angle and snap to whole piers; roof_cuts(ctx) exporter; the brace's
  facade-rule test dropped for kit towers. NEEDLE's spine springs from the fin's toe.
- Pilasters (fin.pilaster / pilaster_plan, PILASTER_COVER 2) are proud stone (Proud EDGE_FIN) in GUST's (005, 006) and
  SKY GATE's (004) specs. SKY GATE's 004: no collar deck hole (the pilaster covers it).
- SKY GATE: legs without bands on the opening's sides; one band ring round the lintel's outline (top 2,560 + BAND_H);
  sky floor in the lintel at LINTEL_FOOT + sky SLAB_T (2,562), the core stays at the centre (the director's (a)).
- Lifts: plan-square cores at each tower's centre; hall side from terrace_site.lift_side; stops Lobby 0, Terrace at 67
  (5층 테라스 TERRACE, storey 5) and the sky floor.
- Terrace stair: two equal flights of 34 at 67/68 with a mid landing, kit piece seoul_towerkit_stair, placed by foot and
  landing only (a lobby redesign may re-place it).
- Kept piers: one symmetric rule in rhythm (2,3,2 on 7; 2,1,2 on 5); spec.zones feed skin and face.
- No wood anywhere (bronze brackets and X). Material roles from values only.
- Roads: Bamboo Prism slot (910,-880) (the user's Option A); NE stair (1840,150) with the bent passage; ramp and yard
  re-placed by the dock search; ground plate east to ~2780.
- Boutique (m1, brief 61 item 53, mb2-boutique c8e30dce): merged into the train; the regeneration writes DistrictPlan;
  its Kit.Profile.Display.Spare and the RiserTop ObjectValues ride turn a (in deploy.md).
- DistrictPlan on main is stale (69d405ad moved the NE head after its last regeneration c464d0e8): in deploy.md turn a.

### Open items (not yet anyone's work)
1. The user's colour values for cyan (TowerAccent), the seal's hot neon red (TowerSeal), hanji glow (TowerGlow) and the
   seal stroke (TowerSealStroke): proposals were cyan Neon ~40,210,235 and seal red Neon ~200,24,32; the director asks
   the user. Placeholders build meanwhile.
2. kit.md is stale in places (items 8, 9, 16; JUNCTION_*; the negative-depth trim note; seal values).
3. README 33.4 (towers) needs the kit towers, the terrace and sky shells written in at the record step.
4. The second pass (after the towers are live): GUST's junction facade polish and kinetic fins, the three grand lobbies
   (brief 60 item 17 designs, parked), lifts at any heading, look fixes; deploy.md lists which roots each touches.
5. The towers' interiors (item 17) and MOONLIGHT's move into GUST (item 18): placeholders owned by the director.

### Addendum (after the hand-off)
- Train now origin/b2-60-train 91abac3a: b1's integrated GUST 1b491f59 (25,156 parts), pylons 8acb2d58 and exposed
  21b312a2 merged clean; GUST/kit/terrace suites rerun log scratchpad b2/train/t2.log. Collar deck holes dropped for GUST
  (columns 005/006 reach behind block 1's face; the kit refuses the rings): restoring them is second pass, a kit change.
- terrace2 (on b3's b77ab540) stopped early with no edits; its diagnosis, for the replacement to implement:
  1. Walks: the bands fit (1 guard + 4 planter + 13 walk + 6 bays + 1 clear = 25; walk clear 14.6). The 6 FAILs are in
     the check: _walk_points puts each end target 6 along the chain from the TRIM cut (the end planter's face), which the
     chain meets at an angle, so it lands under 6 from the planter. Fix: take the ends from
     TP.terrace_chain(led, TP.walk_mid(), TP.TRIM + CLEAR_PRIMARY/2 + DP.DESIGN_ROUTE_CELL), measured square to the cut.
  2. Trees: only GUST fails (a slot at 1395.9 dropped). Fix: one uniform step in 30..40 (TREE_STEP first), door 1
     midway between two trees, only end slots may drop; keep TREE_STEP (HALL_LIGHT_STEP and a negative test read it).
  3. Unassigned overlaps: NEEDLE's terrace_door vs terrace_floor; stair_guard vs stair_guard and vs stair_stringer on all
     three towers (the stair kit piece, mine). b3's: lobby floor/ceiling vs stair stringer. SKY GATE's z 40 rows and its
     ring roof vs the terrace door clear once the kit SKY GATE (b2-60-skygate2) is in.
- terrace2's tree cause (diag2): GUST's dropped slot at 1395.9 lands on a facet corner (1396.2) where the 4.8 pot can't
  fit in the bays band. Trees can't stand at facet corners (~0.5-1), door 1's lane (~16.5: NEEDLE 763.5-780.0, GUST
  1230.0-1246.5) or 10 at each end. Fix in seoul_towers_terrace_plan._trees: one even spacing in TREE_MIN..TREE_MAX
  (TREE_STEP first), door 1 midway between two trees, reject a spacing that puts an interior tree on a corner or in a
  lane; only end trees may drop. The walk fix is in seoul_towers_terrace_checks._walk_points (above).
- Train 91abac3a rerun (scratchpad b2/train/t2.log): seoul_towers_kit and GUST PASS; GUST builds in the section (25,156
  parts) and every tower's lift bank PASSes (bank_case: GUST 0/67/2840; NEEDLE and SKY GATE still on the old path at 40
  until their kit modules merge). FAIL: seoul_towers_terrace_test (14: the terrace2 items above plus the non-kit
  NEEDLE/SKY GATE ones) and seoul_tower_gust_interior_test ("rigging.portal_column.001 stands in GUST with no pilaster
  above the collar": on the train's placement, column 001 now falls inside GUST; b1's replacement or a pilaster for it,
  ask b1-gust.md's owner).
- eave3 (the whole-slab eave lift, high priority) is pushed as WIP: origin/b2-60-eave3 64d7c28a (on kit 8b9cc22b). Band,
  roof stone, face and collar suites pass; eave and crown were rerunning (scratchpad eave4.log, crown4.log). To finish:
  read those, rebase onto the current kit (03a9e918 or later), run_suites --only seoul_towerkit, merge into the kit, send
  the sha to b3 and b1's replacement. Law: an EaveSegment's `bottom` (outer face bottom) at z + lift, `bottom_inner` at z
  on the wall line, face h tall; new eave.soffit(seg); band.band_eave(shape, z) shared by band, collar and face. Part
  counts: band (560x430 Shape) 716 -> 788, roof stone (500 octagon) 440 -> 512. Open: should face_at follow the soffit's
  slope under a lifted corner (today it reads the full projection there)? kit.md items 4 and 5 need soffit() and band_eave.

---

## b1-gust: 바람 GUST and the kit's skin, lattice and junction pieces (brief 60)

This is the GUST area's durable state (`docs/builders/README.md`). b1 wrote it on 2026-11-10 at its overlapped-replacement wind-down. The earlier b1 area (lasers, crowd, STAFF) is in `docs/builders/b1.md`.

Read first: `docs/prompts/60-tower-redesign.md`, especially the recorded answers and the director's calls. Then read the kit's contract, `docs/detail-notes/60-towers/kit.md` on `origin/b2-60-kit`. Some of its items are stale: 8, 9 and 16, and lines 117 and 138, which still name JUNCTION_INSET. b2 owns that file.

### The area

**GUST.** The module is `studio/context/seoul_tower_gust.py`, with its suite `tests/seoul_tower_gust_test.py`.
- Blocks: four, sized 560x430, 530x410, 495x385 and 445x340, chamfered 0.15 of the shorter side, each turned +30 anticlockwise.
- Block 4 starts at 1,988, the junction foot from Plan, flush with block 3, and runs to 3,000.
- The junction zone runs from 1,988 to 2,080, MOONLIGHT's storey:
  - every second pier runs through, and the others stop as stubs below 2,000 and resume above 2,068;
  - openings are symmetric, 2,3,2 slots on long faces and 2,1,2 on short faces;
  - glass is flush, 0.64 behind the pier face, with bronze X screens (lattice "x") behind it;
  - SLAB_EDGE spandrels and MOONLIGHT's slabs sit behind.
- The collar runs from 0 to 67 and meets the drum. It has deck_holes for rig columns 005 and 006, and two openings: the street door and b3's joint passage.
- Pilasters: stone pilasters, b3's `fin.pilaster`, house columns 005 and 006 from 67 to 128.47. They are EDGE_FIN proud stone in the spec.
- Seal: at 2,925, hung as a plaque under the band, with no brackets under it.
- Grading starts at 1,988.
- Joints use `skin.joint_count`.
- Placement comes from the kit's `place`, with the collar meeting the drum: bearing about 119.07, r about 493.
- API, per b2's core contract:
  - `base_spec(ctx)`: the form, bands, proud stone and GUST's own cuts, with no exporters;
  - `spec(ctx)`: base_spec plus the forks', tie's and roof seat's `face_cuts`;
  - `add(ctx, rows, ids, parent_model, stream)`;
  - `RUN_COUNTS`, derived from the form;
  - `terrace_site(ctx)`;
  - `site(ctx).door`: the street door as a CUT_OPEN Cut, 14 by 10.5, read from NEEDLE's source;
  - `scratch(ctx, writer)`, which returns None.

**GUST's interior data.** The module is `studio/context/seoul_tower_gust_interior.py`, providing `interior(ctx)` with the lift, lobby, terrace door and side, and sky shell.
- The lift core is plan-square, at one x,y on every floor.
- Stops: Lobby 0, Terrace at the collar top 67 (storey 5, from Kit), SkyFloor 2,840 (storey 213).
- The sky floor is an empty shell until item 17.
- The terrace ledge, its rail and its ends belong to b2's terrace module.

**Kit pieces that b1 owns:**
- `seoul_towerkit_skin.py`:
  - slots and piers from rhythm and slots_at;
  - closed pockets;
  - the palette roles;
  - joints;
  - `graded`;
  - `pier_finish`;
  - `screens` (ScreenZone), with keep_every and glass_set;
  - `joint_count`;
  - the open cut (spec.Cut kind CUT_OPEN), with stone reveals, head and sill.
- `seoul_towerkit_lattice.py`: the patterns bitsal, ajasal, tteulsal and x.
- `seoul_towerkit_junction.py`: MOONLIGHT's slabs and spandrels only, with `zone()`, `levels()` and `opening()`.
- The symmetric `kept_piers` rule in `seoul_towerkit_rhythm.py`, which face.slots_at shares.

b2 owns the rest of the kit, the core (`seoul_towers_kit.py`), the terrace, the lifts and the site. b3 owns NEEDLE, the forks and tie, and the collars' meeting with the drum.

**The rig items, from b1's laser and rig area:**
- `seoul_production.py` moves compounds 3 and 4 whole by 5.6 outward, clear of NEEDLE's fin, through COMPOUND_FIN_SHIFT and the `_role` seam.
- `seoul_production_rigtable.EXPOSED` drops NEEDLE's two entries.

### Branches and shas (all pushed to origin)

| Branch | Sha | State |
|---|---|---|
| b1-60-pylons | 8acb2d58 | In b2's train for the single regeneration. Plan checks 3,460, 0 FAIL. Suites 33 of 34; the 1 is seoul_plan_check on stale exports. |
| b1-60-exposed | 21b312a2 | In the train, landing with b3's RIG_RULES. 4 of 4 suites pass. |
| b1-60-opencut | 3e413d5f | Merged into the kit (adaa3bb9). |
| b1-60-inline-kit | 74ad0cd3 | Merged into the kit (8b9cc22b). |
| b1-60-keptpiers | 2e87804e | Sent to b2 to merge; 21 of 21 kit suites pass. |
| b1-60-doors | 384f9094 | GUST's doors, base_spec and pilasters as proud stone. Being folded into gustbuild. |
| b1-60-gustbuild | 1b491f59 | GUST integrated: inline junction, doors, kit 8b9cc22b, zones from base_spec. GUST, interior and seoul_towers_kit suites pass. 25,156 parts (was 24,264; junction 81). Sent to b2's train. |
| b1-60-joints, -xbronze, -skin, -skin2, -skin3, -junction, -junction2 | 2c5886fc, 8e97506b, f893da31, c1ba059f, f5eca96e, 68ff54f2, 25ffd17d | Merged or superseded. |
| b1-60-gust, -gust2, -interior | d402007c, 96dcacac, 979f5ac8 | Superseded by gustbuild. |

Worktrees: `../k-bbq-roblox-b1-60` (this docs branch), `-60gust`, `-60junction` (b1-60-keptpiers), `-60skin` (b1-60-opencut), `-60build` (gustbuild, the integrator's), `-60doors`, `-60pylons` and `-60exposed`.

### At hand-over

- Nothing is in flight. GUST is at b1-60-gustbuild 1b491f59, sent to b2's train. It replaces the train's old GUST, which crashed on `band(accent=)`.
- Joint passage clear widths are measured against CLEAR_PRIMARY (12, from seoul_towers_layout): each column to the nearer side is 23.46, and the gap between the columns is 82.81. `check_passage_columns` asserts both.
- The collar has no `deck_holes`. Columns 005 and 006 reach behind block 1's face, so the kit refuses a ring there. The part of each column in front of the face lies inside the joint passage, which already clears the deck. Putting the rings back needs a kit change from b2: a deck hole that may sit against the shaft, or inside an opening.

### Live in TestPlace (135283198056591, unsaved)

- `Workspace.DalbitSeoul.Towers.ScratchGust` was built from 2ad41b08 with 24,264 parts, before the inline junction.
- The old Gust is set aside in `ServerStorage.B1_ScratchAside`.
- `Compare_Gust_Real` is the 1/10 copy. The director moved it east to about (20346, 19957), on CompareGustPlate.
- `Massing59_K` is intact.
- The scratch pages come from b3's harness: `python3 studio/context/seoul_scratch.py seoul_tower_gust:scratch --name Gust --out ~/Documents/MOONLIGHT/k-bbq-roblox-testplace`, then paste the snippet between SNIPPET_BEGIN and SNIPPET_END. TestPlace's checkout needs a director move to a sha that carries the kit's Kit values.
- Captures are local, under `../k-bbq-roblox-b1-60/docs/60-captures/` and not kept: the K1 and K2 A/B pairs and F1 to F3, all before the inline junction.

### Next steps (the replacement)

1. Land the integrator's GUST sha in b2's train. Rebase once more onto b2's eave3, where the corners lift as a constant-thickness upturned slab with no API change. Rebuild GUST once in TestPlace, then capture K1 massing and real, F3 close on the junction, and one view from the arrival. Send the paths to the director.
2. After the single regeneration, rerun `laser_aim_windows` and update `Kit.ShowVenues` hanmadang `Rig.Aims` if the windows moved (the pylon move).
3. In the second pass, build MOONLIGHT's facade language in GUST's junction openings: Facade.luau's glass bays with sill, head and mullions, and the kinetic fins.
   - Use the towers' palette: bronze frames and fins, smoked glass.
   - Size the bays to the openings. Keep everything flush.
   - The fins sit within the opening's depth, behind the pier-face plane, with the glass set back if needed (the director, from "blends seemlessly").
   - Keep the X screens only if they read with the bays.

### Open items

- b2 has the face query's `spec.zones` (landed in face2, keep_every through rhythm in 2e87804e) and kit.md's stale items.
- b3:
  - The tie's landing on GUST (re-aimed to the 74 to 79 band on b3's branch).
  - GUST's RIG_RULES entries: columns 005 and 006 housed over their full height.
  - The forks fix (b3-60-forksfin). Until it lands, `spec()` raises in the knuckle fit; `base_spec` is unaffected.
- Rig columns 005 and 006 stand inside the joint passage's opening and frame the way in. The integrator reports the clear widths.
- Copied rules to fold back:
  - `_collar_opening` copies NEEDLE's `collar_opening`;
  - `joint_bearing` copies `seoul_towers_joint._pad_gallery`.
  Import both once they're public in the kit or the joint.
- Previous capture verdicts: the eave lift was below the massing, now fixed in the kit at 25 over 120; the user keeps the ribbed face.
