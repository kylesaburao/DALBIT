# Phase 5c1 W3 report: the kinetic wave lines and the halo (to BA2)

Written by W3, BA2's writer for brief 08 items 12 (waves) and 13 (halo). In Stage 1, I built a prototype
in Workspace, measured it and removed it again; the user had approved that transient parenting. In Stage 2,
every build and test ran unparented, from fresh clones of `ServerStorage.DalbitBuild`. The live Building is
untouched: it still snapshots to 13286 / 591439003. Nothing is committed and nothing is pushed by hand.
Rojo synced every mirror save into `ServerStorage.DalbitBuild`, and I checked each module's length and
checksum in Studio before every test.

## Mirrors as tested

The place's `DalbitBuild` equals these. The final full build ran after the last edit.

| Module | Length | Checksum |
|---|---|---|
| Plan | 37587 | 798305793 |
| Kit | 79087 | 338533650 |
| Build | 113558 | 959791640 |
| Build/Club | 62372 | 927698039 |
| Build/ClubRig | 16639 | 605883556 |
| Build/StripMotion | 6124 | 993618791 |

The other modules are unchanged from W2's.

Other files:
- `plans/render_plan.py`: both checks pass (column clearance 1611 pairs, 0 below; drink rings 218 pairs,
  0 below; walk main 102/102 and lower 111/111 reached).
- `plans/sky-junction-c3.svg` and `.png`: re-rendered.
- `studio/build/Plan.luau`: re-exported, 346 constants and 213 targets.
- The plan crop of the halo: `docs/detail-captures/plan/05-halo-w3.png`.

## Gates (unparented, from a fresh clone)

- **Building: 14143 / 649372306**, against the live 13286 / 591439003. I diffed the two in Studio as line
  multisets, grouped by system and zone.
  - Only **Lower/Eclipse** changed: +1861 −1004. Every other zone is identical.
  - The changes within ECLIPSE:

| Area | Change | Lights |
|---|---|---|
| Strips | +891 −16: 875 wave bars + 16 carriers replace the 16 flat strips | unchanged: each carrier sits where its strip was |
| Rig/Truss | −574: removed | |
| Rig/Halo | +528: new | none |
| Rig/Heads | +264 −256: moved onto the rings; a ring clamp is one part more than the truss bracket | the 8 SpotLights moved |
| Rig/Strobes | +78 −66: moved; the 2 inner strobes also carry a cable | the 6 lights moved |
| Rig/Array_1–4 | +25 −23 each: a pair of cables with ceiling plates replaces the chains; the cabinets resized | |

- **Slice: 487 / 393438148**, exact.
- **Unanchored: 0.**
- **Parts:** 12949 → 13806 (+857).
- **Lights:** 234, of which 195 shadowed. The total, the shadowed count and ECLIPSE's own 51 lights (24 of
  them shadowed) are all unchanged.
- **Parts against the truss's 574:**
  - the rig is now 556: halo 528 + 8 on the heads + 12 on the strobes + 8 on the arrays, so −18;
  - the waves add 875 bars, on 80,000 total.
- **Literal grep** of every new or changed code line in Club (halo, waves, heads, strobes, line arrays),
  StripMotion, ClubRig and the Eclipse and clubRig blocks of Build:
  - no numeric literals beyond 0, ±1, halving and doubling, and array indices;
  - the chord rule's `2 * sqrt(2 * …)` is doubling.

## Item 13, the halo

### Plan (`render_plan.py`)

Removed: `CLUB_TRUSS`, `CLUB_TRUSS_D`, `CLUB_TRUSS_DROP`, `CLUB_TRUSS_Z`, `CLUB_HEADS`, `CLUB_STROBES`.

Added:
- `HALO_OUTER = (195, 170, 15, 30)`: the oval, centred on the pit, its long axis along the pit's.
- `HALO_INNER = (195, 170, 8, 8)`.
- Fixtures, at parametric angles in degrees (0 = plan +x, counter-clockwise round each oval):
  - `HALO_OUTER_HEADS (0, 90, 180, 270)` (E, N, W, S) and `HALO_OUTER_STROBES (45, 135, 225, 315)`;
  - `HALO_INNER_HEADS (45, 135, 225, 315)` and `HALO_INNER_STROBES (90, 270)`.
- Cables:
  - `HALO_OUTER_CABLES` are derived midway between the outer fixtures: 22.5 + 45k. On the fixture
    clamps, the E point (x = 210) would rise through a strip line's wave.
  - `HALO_INNER_CABLES (0, 90, 180, 270)`, with N and S on the strobes' clamps.
- `CLUB_ARRAYS` keeps its 4 corner coordinates; the helper values it uses no longer mention a truss.
- The rings, heads, strobes and cable points are drawn on the sheet, which is labelled "halo overhead · 8
  heads · 6 strobes".

### Kit

**Finish**
- `ClubHalo = Fin`: the bands, collars and ring clamps; no palette change.
- `ClubTruss` is renamed `ClubRigging` (Hood). It covers the speakers' and arrays' ceiling and wall plates.

**Detail, with their reasons in Kit**
- Band: `HALO_W 1.2`, `HALO_D 0.8`, `HALO_LIFT 0.1`, `HALO_COLLAR 0.15`.
- Pieces: `HALO_SEG 3`, `HALO_SAG 0.01`, `HALO_ARC_STEPS 16`.
- Glow and cups: `HALO_GLOW_MIN 0.4`, `HALO_CUP_R 0.15`, `HALO_CUP_H 0.2`.
- `TRUSS_CABLE_R` is renamed `RIG_CABLE_R` (0.03).
- Removed: `TRUSS_CHORD_R`, `TRUSS_LACE_R`, `TRUSS_PLATE_T`, `TRUSS_HANG_STEP`, `HANG_BAR_W`, `TRUSS_BAY`,
  `ARRAY_CHAIN`, `CHAIN_R`.

**Derived**
- `HEAD_SWING = 0.7794`: the farthest point from the tilt axis, the bezel's rim.
- `HEAD_HANG = 2.4094`: clamp plate + bolt + base + bearing + yoke + arm to the axis + swing.
- `HALO_Z = CLUB_RIG_MIN_Z + HEAD_HANG + HALO_LIFT = 13.5094`.
- `HALO_TOP = 14.3894`.
- `WAVE_TROUGH = 14.85`.
- An **assert** that `WAVE_TROUGH − HALO_TOP ≥ WAVE_HALO_CLEAR`.
- `ARRAY_CAB_H` is now derived from `HALO_Z`: an array's bumper tops out level with the rings' underside.
  The result is 0.4922.

### Smoother rings (the user: "Smoother rings, then build")

- The band is cut into short straight pieces by a derived rule, not a typed count.
  - A chord c on a curve of radius R strays c²/(8R) from it.
  - Each piece stays within **`HALO_SAG` 0.01** of the true curve. That is under a pixel at 10 studs: a
    70° view over 1080 lines is about 0.013 studs a pixel there.
  - The oval is first cut into equal segments within `HALO_SEG` 3, each marked by a joint collar.
  - Each segment is then cut into as many equal pieces as its tightest curvature needs, so the oval's
    flatter flanks take fewer pieces.
  - The pieces are mitred so their outer edges meet.
- **Measured on the built rings:**
  - outer: 128 pieces (49 before), max chord-to-curve 0.0093, largest turn between pieces 5.65°;
  - inner: 68 pieces (17 before), max chord-to-curve 0.0086, largest turn 5.30°.
- **Parts:** the rings go from 268 to **528 (+260)**: bands and glows 66 → 196 each; collars (66), clamps
  and cables unchanged.

### Constructors (Build/Club)

- **`Club.halo(rig, rings, zUnder, zCeil)`.** Each ring is `{oval, heads, strobes, cables}`. It builds:
  - Rig/Halo, with a Ring_i chunk per ring: band pieces, a LedWhite Glow line on the inner face's lower
    `GLOW_W`, collars, and ring clamps with their cables;
  - Rig/Heads and Rig/Strobes, so clubRig no longer makes those chunks.
- **Ring clamp:** 4 bronze plates. A fixture's clamp adds a hang bolt; a cable clamp adds a grip, a fine
  Stainless cable and a ceiling cup.
- **`movingHead(name, x, y, zUnder, yaw, mount)` and `strobe(...)`** now take a required `mount` (`ringMount`).
- **`lineArray(name, x, y, zTop, zCeil, ax, ay)`:** a pair of cables from ceiling plates down to the bumper.
- **Removed:** `Club.truss`, `trussGrid`, `runYaw` and the hang bracket.

### Checks on the full build

- **Heads:** I swept every head's Tilt through ±`HEAD_TILT_MAX`, measuring cylinders by axis and radius.
  - The lowest point is **11.1000** (Head_7's Bezel at −30°), exactly `HALO_Z − HEAD_HANG`, so it is ≥ 11
    with `HALO_LIFT`.
  - Strobes' lowest point: 12.78. Arrays' lowest point: 11.0487.
- **Ring top against the wave:**
  - the highest rig part under any of the 16 lines is 14.3894 (Head_1's ring clamp under x = 210);
  - the trough's lowest bar corner is 14.8490 (at max amplitude);
  - so **`WAVE_HALO_CLEAR` is 0.4596** (required ≥ 0.3).
- **Cables:** cables, grips, cups and ceiling plates (halo and arrays) are at least **0.379** horizontally
  from any line's edge. The closest is the cup near x = 190.
- **Head reach (Range 60):**
  - farthest pit-floor corner: E/W heads 47.4, inner heads 46.4, N/S heads 66.5;
  - VIP ledge middle: 38.7 from the S head (Head_4), 61–97 from the others.
  - I changed two things in ClubRig. Both are generic and **need your OK**:
    1. **Range clamp:** a scan target beyond a head's Range now comes in along the floor toward the point
       under the head, so every pool lands. In a 40 s fake run, the beam-to-floor maximum was 59.3 and no
       sample fell beyond Range + 1.
    2. **VIP sweep:** of the heads within Range of the VIP ledge's middle, the first and every
       `HEAD_VIP_EVERY`-th after it take the turn. The old rule (every second) picked none, because only
       Head_4 is in range. Head_4's VIP pools land on the ledge's half within 60 of it.
- **Lasers:** I ran a laser gate over AABBs on a 2-stud grid.
  - 2 emitters × pitch 2.60° and 6° × ±45° (fan plus sweep) every 2°, marched every 0.5 stud to the
    first part.
  - Clearance is measured above the highest collidable surface below with `AVATAR_H` of headroom.
  - **Worst margin above a standing head: 3.50**, over the DJ console (required ≥ `LASER_HEAD_CLEAR` 1).
    **PASS.**
  - Beam ends: 118 on the ceiling, 44 on wave bars, 22 on halo bands. None end on a truss.

## Item 12, the waves

### Kit

**Detail**
- `WAVE_BAR 2`, `WAVE_LENGTH 16`, `WAVE_PHASE_STEP 45` (degrees per strip pitch).
- `WAVE_AMP_IDLE 0.15`, `WAVE_AMP_MAX 0.5`.
- `WAVE_LEVEL_LO 0.07` and `WAVE_LEVEL_HI 0.38`: the real track's RmsLevel range from Play.
- `WAVE_SWELL_TAU 1.5`, `WAVE_ROLL 3`, `WAVE_HALO_CLEAR 0.3`.

**Derived**
- `WAVE_MID = 15.4`: the crest at the strip plane.

### Construction (`Club.waveLine`)

- n = round(length / `WAVE_BAR`) bars sit on the chords between evenly spaced joints.
- Bar length = s·√(1 + (AMP_MAX·2π/λ)²), about 2.047, so neighbouring bars always meet.
- Bars are GLOW_W × DIFFUSER_T, LedWhite, with no collision and no shadow.
- Each line's Strip SurfaceLight sits on an invisible Carrier at the old strip box, so the light count and
  the light snapshot lines are unchanged.
- Bar counts: 77 per pit line and 26 per extra line, **875 in all**. The 891 in the notes assumed lines
  without the mullion trim.
- The build writes the rest pose (idle amplitude, no roll), with phase = `WAVE_PHASE_STEP` × (x − 178) / 4.

### Motion (StripMotion, extended; no new file)

- **Lines:** a line is a chain of bars. Chase, strobe and pulse run per line over the whole chain and its
  light, and `STRIP_STROBE` is unchanged.
- **Roll:** the roll phase is integrated over dt.
- **Swell:** the swell is the level smoothed **twice**, each pass over `WAVE_SWELL_TAU`/2, starting from
  LevelLo.
  - A single low-pass put a velocity kink in the bars on every beat. The fake run measured 11.7 studs/s²
    against 0.69 for a pure roll.
  - The double pass removes it.
- **Moves:** one BulkMoveTo per frame moves all the bars.
- **Glow:** the halo's glow breathes with the same swell, from `HALO_GLOW_MIN` to full, through the
  ObjectValue Halo. Build sets it after the rig is built.
- **Old builds:** plain strips and builds without the wave attributes still run.

### Fake-client test

The real StripMotion source ran on the full unparented build, all 16 lines and 875 bars, with mocked
services and analyzer.
- Dt was random, 0.011–0.025 s, for 45 s: 5 s of silence, then a 40 s swell 0.07 → 0.38 → 0.07 with 2 Hz
  beats and noise.
- **Heights:**
  - lowest bar corner 14.8839 (bound `WAVE_TROUGH` 14.85);
  - highest 15.9161 (ceiling 16).
  - At steady max (Stage 1, one line, 10 s): 14.8490 to 15.9510.
- **Per frame:**
  - change ≤ 0.0126 studs (at 40 fps);
  - vertical speed ≤ 0.506 studs/s (pure roll at full amplitude: 0.589);
  - tilt rate ≤ 12.0°/s.
- **No jitter:** the maximum vertical acceleration is 1.01 studs/s², consistent with a pure roll's 0.69
  under the random dt. Stage 1 at 60 Hz gave ≤ 0.0091 studs/frame and ≤ 0.215°/frame.
- **Ends:** they always overlap, by 0.011–0.038, never a gap.
- **Glow:** transparency 0.051–0.510, changing at most 0.058/s; all 196 glow pieces are equal.

## The Play-check fixes

- **`DROP_RATIO` 1.6 → 1.2** (reason in Kit). The track's peaks were 1.344, 1.222 and 1.166, so 1.2 fires
  on the two strong build-ups but not the weak one. The brief said "about 1.3", which would fire only on
  the strongest peak, about once in 92 s; say if you want 1.3.
  - **Fake run:** 20 s of the set, 8 s of breakdown, then the drop.
  - No flash before the drop; the drop was detected at 28.07 s.
  - 6 strobe flashes in `DROP_TIME`, within the 3/s cap.
- **LED wall and console face:**
  - **`LED_BASE` 0.35 → 0.15**;
  - **new `LED_PEAK` 0.5**: the walls rise to it on peaks, never to full, and steady cues hold it.
  - Panel transparency over the fake run was 0.425–0.850.

## Captures (Stage 1, the prototype; both sent to the director)

- `/Users/kyle/Desktop/k-bbq-roblox/docs/detail-captures/5c1-w3-proto-01-wave.jpg`
- `/Users/kyle/Desktop/k-bbq-roblox/docs/detail-captures/5c1-w3-proto-02-wave.jpg` (half a wavelength later)
- Camera for both: world (212, 1, −158) → (194, 15.4, −176), from the pit floor at max amplitude.
- The live truss and flat strips are in frame, because the live building was unchanged.
- The rings in these captures are the faceted Stage 1 version (17 and 49 segments).

## For BA2

- **The swap:** the live ECLIPSE still has the truss and flat strips. A build from the current
  `DalbitBuild` gives 14143 / 649372306.
- **Docs:** the README, DECISIONS, the snapshot table and the plan notes still describe the truss, CLUB_*
  rig constants and the old part counts. I didn't edit docs.
- **For your OK:** the two ClubRig changes (the Range clamp and the VIP sweep rule) and the DROP_RATIO value.
- **Carriers:** each line's invisible Carrier is queryable (CanQuery true), so a laser that reaches the strip
  plane ends 0.1 under the ceiling, where the flat strip used to stop it.
