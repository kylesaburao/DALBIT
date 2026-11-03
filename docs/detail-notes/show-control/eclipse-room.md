## Every other ECLIPSE effect today: the characterisation (brief 41 item 20)

Read from the worktree `k-bbq-roblox-b1-41-fallback` at `4b074740`, and the brief (answers 14 to 16, items 19 and 20)
from main at `1ad7ee41`. Every line reference is to the fallback tree. It covers families 1 to 8. The beat consumers
(the shake, the DJs, the dancers and the NPCs) are b4's and are left out. Short paths: `ClubRig` =
`studio/build/Build/ClubRig.client.luau`, `RaveRig` = `studio/club/client/RaveRig.client.luau`, and the other client
modules are in `studio/club/client/`. `Club` = `studio/build/Build/Club.luau`, `init` = `studio/build/Build/init.luau`,
`Kit` = `studio/build/Kit.luau` and `Plan` = `studio/build/Plan.luau`. Nothing on screen changes.

### 0. Frame

- **One rule for every LED-like part.** A level g (0..1) shows as `Transparency = Dim * (1 - g)`, with `Dim = LED_DIM
  = 0.85` (Kit:1999). That covers the halo and corona Glow parts, the LED panels, the glass lines, the door leak, the VIP
  tiles, and the laser, strobe, par and head lenses. ClubRig never writes those parts' Color, except the head and par
  lenses (wash colours). So **one scalar-field contract** (a level per sample) covers families 2, 3 and 7.
- **The rig's own signals.** ClubRig's first handler computes every input that families 2 to 7 use today, from the
  per-client AudioAnalyzer (ClubRig:319-327, 400-415):
  - `lvl`, `move`, `ledLvl` and `swellLift`;
  - the drop and peak detector, `burst` (519) and `fan`/`open` (535-538);
  - `breath` (547) and `glow` (531).

  It publishes four of them on the rig: Swell, Beat, Burst and Drop (992-995). Its time is the drifting local `t`
  (393-397), not the music position. Only the cue reader (464-499) reads `music.TimePosition`.
- **Levels and scopes** (RaveLevel:24-49, as in eclipse.md part A §1):
  - Normal: a rig Cue other than Music, or reduce motion. No scope.
  - Club: scope `Loop`.
  - Rave and Event: scope `All`.

  ClubRig answers on `RaveYield` (ClubRig:434-442). The bus is used only when `looping and raveBus.active` (452).

### 1. Lasers

- **Parts** (`Club.laser`, Club:909-964; placed in init:3681-3686): Model `Lasers` holds `Laser_1` and `Laser_2` at
  `Plan.CLUB_LASERS` = {230,153} and {230,187} (Plan:113), on the speaker stacks, each aimed at the pit's centre
  (`Club.toward`). Each one has:
  - a `Lens` part, built ClubBlue;
  - an `Origin` Attachment;
  - `LASER_BEAMS = 7` (Kit:2005) Attachments named `Target`, with `Index` 1..7, spread evenly over `LASER_FAN = 50°`;
  - 7 `Beam`s, Origin→Target, built disabled, `LightColorBlue`, `LASER_WIDTH` and `LASER_T`.

  That's **2 units × 7 beams = 14 beams**. ClubRig takes the units in `GetChildren` order (ClubRig:222), RigCache in
  name order.
- **Properties and writers:**

| Property | Normal (no scope) | Club (`Loop`) | Rave/Event (`All`) |
|---|---|---|---|
| Target `Position` (raycast end) | ClubRig 921-926 | ClubRig | RaveRigLasers:249-250 |
| Beam `Enabled` | ClubRig 929 | ClubRig | RaveRigLasers:244 |
| Beam `Brightness` | ClubRig 930 (`HeadMin..1` on `glow`) | ClubRig | RaveRigLasers:252 (`LaserBrightness`) |
| Beam `Transparency` | ClubRig 931-933 (fan cosine, only on change: `fanT`) | ClubRig | RaveRigLasers:251 (stepped `seq`) |
| Beam `Width0/1` | built | built | RaveRigLasers:253; handBack 79 |
| Beam `Color` | built blue | RaveRigLasers.writeClub:186-198 (`ClubLaserColor = "Accent"`, Kit:6703, toned `ClubLaserTone` 0.6) | RaveRigLasers:237-242 (white or accent per group) |
| Lens `Transparency` | ClubRig 937 | ClubRig | RaveRigLasers:256 |
| Lens `Color` | built blue | RaveRigLasers:196 | RaveRigLasers:258-266 |

  ClubRig skips its whole laser block under `raving` and clears `fanT`, so its next frame rewrites the fade
  (ClubRig:898, 939). ClubRig never writes Color. RaveRigLasers is the only runtime Color writer, and handBackColours
  (92-105) restores the built colour when the Loop scope ends.
- **Time and inputs.**
  - ClubRig: `fan`, which rises over a flash gap on `burst` (or under any cue but Music) and falls over `LaserFade`
    (536). The yaw is `spread*(LaserFan*(k-1)/(n-1) - LaserFan/2) + LaserSweep*sin(2π t/LaserPeriod)`, and the pitch
    is `LaserRise..LaserTilt` on `t/LaserTiltPeriod` (905, 920-923). Both run on the drifting `t`, and `spread` follows
    the analyzer's `move` (578). Hold freezes the targets (919).
  - RaveRig: `ClubRave.lasers` (RaveLasers:105-163) on the beat grid `s.b` (RaveRigBeat; the tempo grid anchored on
    the cue map's first drop):
    - the look period is `LookBars` bars;
    - `RaveShared.partition` splits the 7 beams into groups (GroupMin..GroupMax);
    - each group's look comes from `L.Looks` (cross, alternate, scan, fan, stabs, chase; Kit:6806-6822), with the
      section rules (drop: `inDrop`; build: rising stabs; else `LowFireBeats`);
    - the share of lit groups is capped by `L.Cap`;
    - in `unison` (LASER SWEEP), every group follows group 1.

    The hashes are keyed on period, phrase and beat (RaveShared).
  - The projector relationship today: **unit 2 mirrors unit 1** (beam k = unit 1's beam n+1-k, yaw negated, the same
    lit level and accent; RaveLasers:165-172). ClubRig gives both units the same yaw formula in each unit's own frame,
    which is identical in local space.
  - The renderer rules both writers keep (DECISIONS 10b):
    - tilt only upward, between `LaserRise` and `LaserTilt`;
    - a raycast end, excluding characters and the Lasers model, at most `LaserMax`;
    - dark when the lens is under `LaserMinY`;
    - transparency in `BeamFadeSteps` steps.
- **Colours:**
  - built: `Kit.LightColorBlue`;
  - white: `White = Kit.LightColorLed`, with lens `F.ClubLens[2]`;
  - accents: violet = ClubRig's `WashA/LensA` (`LightColorUv`, `F.ClubUv[2]`) and red = `Rave.RedLight/RedLens`
    (`LightColorRed`, `Palette.LaserRed[2]`; Kit:6695-6696);
  - which accent is decided by RaveFrame `accent()` (RaveFrame:28-52).
- **FlashMaxRate:** there is no explicit cap. ClubRig's fan never flashes: it ramps over at least `1/FlashMaxRate`.
  RaveLasers' on/off changes at most once a beat (stabs, alternate), and the beat is held to at least 1/FlashMaxRate
  by `RaveClock.tempoBeat`'s half-time rule (RaveClock:23-29). That rule never triggers at today's tempos (120 to
  151 BPM).
- **Hazards for the core path.**
  - `RaveRigLasers.write` reads `state.L.*`, and at Club `L == nil` (RaveFrame:85-87, Club has no `Levels` entry).
    So the core can't drive lasers at Club through `ClubRave.lasers` as it stands.
  - At Club the scope is `Loop`, so ClubRig keeps the fan. With the laser flag on, RaveRig must ask `All` at Club too,
    or a new scope must be added (a ClubRig change).
- **Proposed intent (per frame):** per unit u (2) and beam k (7):
  - `lit` 0..1;
  - `yaw` −1..1 of the span, the span (`LaserFan/2 + LaserSweep*SweepScale`) being the adapter's;
  - `tilt` 0..1, mapped by the renderer to LaserRise..LaserTilt;
  - `role` (white or accent).

  Per frame it also emits `width` and `brightness` scales and the `accent` id. The renderer (RaveRigLasers) keeps the
  raycast, LaserMinY, step quantisation, ray exclusion and the lens-follows-beams rule. The core's projector
  relationships (identical, mirrored, counterphase, inverted, independent) become the per-unit transform the
  generator applies. Today's mirror is the default.
- **Bus/ClubRig:** none, since RaveRig already owns every laser property under `All`. With the flag on, RaveRig asks
  `All` whenever the level isn't Normal (or a `Lasers` scope is added). That needs no ClubRig change, but it also
  hands RaveRig the beat flashes (the `All` → `raving` path, ClubRig:443).

### 2. Halo glow lines and corona

- **Parts:**
  - Halo: Model `Halo` → `Ring_1` (outer, `Plan.HALO_OUTER`) and `Ring_2` (inner) (`Club.halo`, Club:399-476; init:3655-3660).
    Each ring is cut into `ovalPieces` (each within `HALO_SAG = 0.01`, Kit:1929), with one BasePart `Glow` per piece
    (Club:427).
  - Corona: Model `Corona` (`Club.corona`, Club:485-504, `Plan.CORONA` {195,170,19,36}). It has one `Glow` per oval
    piece, and 8 `Carrier` parts at `Plan.CORONA_LIGHTS` 0..315 step 45, each with a `Kit.light "Corona"`.
  - The piece counts come from the geometry, not Kit.
  - RigCache sorts the segments ring by ring in `HaloShow.RINGS` order {Outer, Inner, Corona}, each by its plan angle
    `u` (0..1) round the halo's centre, with an index `i`, `scale` (CoronaGlow for the corona, else 1) and its built
    Color (RigCache:198-249).
- **Properties and writers:**
  - Glow `Transparency`: ClubRig at Normal only (`if not looping`, ClubRig:945-959). The halo is `Dim*(1-breath)` and
    the corona is `Dim*(1-CoronaGlow*breath)`. At Club, Rave and Event it's RaveRigLoop:59 (`Dim*(1-g*scale)`).
  - Corona light `Brightness`: ClubRig 956-958 (`CoronaBrightness*CoronaGlow*breath`) at Normal; RaveRigLoop:67 otherwise.
  - Glow `Color` and corona light `Color`: RaveRigLoop only (60-63, 68-72; handBack 77-91). ClubRig never writes them.
- **Time and inputs.**
  - ClubRig: `breath = GlowMin + (1-GlowMin)*swellLift`, 1 under Hold and 0 under Off (547). It runs on the analyzer
    swell.
  - RaveRig: `HaloShow.glow(state, P, u, i, ring)` over the RaveFrame state (beat, phrase, section, buildProgress,
    drop and break ages, peak, beatsToDrop, allRed, swell from the rig's Swell; RaveRig:376-378). The patterns are one a
    phrase from the level's list: chase, counter, spiral, comet, ripple, scanner, barfill, halves, alternate, quarters,
    rings, sparkle and strobe (HaloShow:1-60, 86-100). Those include drop pumps and flashes, a build ramp, the break's
    ember, and the gap and blinder before a mapped drop. Club has its own HaloShow level (`Club`, half tempo).
- **Colours:** the built `F.ClubLine` (LedWhite), lerped toward the accent's lens colour (violet `F.ClubUv[2]` or red
  `Palette.LaserRed[2]`) by HaloShow's share, in `Rave.ColorSteps = 16` steps (Kit:6673). There's no accent where the
  level's fixtures lack `Halo`: Club's `ClubFixtures = "Wash"` (Kit:6700), and Rave and Event have
  `"Wash,Lasers,Halo"` (Kit:6836, 6862).
- **FlashMaxRate:** HaloShow's strobe, flash and blinder steps run on the beat ("never pass FLASH_MAX_RATE", by the
  same half-time beat). There's no explicit gate.
- **Proposed intent:** per segment (ring, i, u): `level` 0..1 and `accent` share 0..1, plus the frame's accent id.
  That's exactly HaloShow.glow's output shape. Per corona light (8), it's a `level` and a share at its `u`. The core's
  "sampled ring field" is the same thing: a sample per (ring, u).
- **Bus/ClubRig:** none needed. RaveRig already owns the family at every level but Normal. The brief puts "corona
  lights" under ClubRig's hook. That would only matter at Normal, which is ClubRig's by design (see §8), so it should
  go through RaveRigLoop, not the hook.

### 3. LED walls, the console's LED face, the north glass's lines, the door leak

- **Parts** (all ClubRig's alone):
  - `LedWall` (init:3672-3675; `Club.ledWall`, Club:854-882): `Panel` parts in a grid of `Cols`×`Rows` (model
    attributes), `LED_PANEL = 2` pitch over `Plan.CLUB_LED_WALL` {236,158,237,182}, from the DJ plinth to the stacks'
    top. Each panel carries `Col` and `Row`, and a `LedBacking` holds a `ClubLedWall` light.
  - `LedFace`: the console's face, a `LED_FACE_PANEL = 1` grid, with no light.
  - `GlassLines` (init:3688-3690; `Club.glassLines`, Club:1205-1212): `Line` parts with `Order` 1..lineCount, one
    run per mullion bay at `Plan.FIN_STEP = 6` along the north glass.
  - The door leak: `DoorLeak` (`Club.doorFace`, Club:1150-1159; ClubUv, `LEAK_H = 0.05`) with a `ClubDoorLeak` light,
    reached by ObjectValue `Door` (init:3759-3765). It streams in with HWA, so it may be missing.
- **Properties:**
  - panels: `Transparency = Dim*(1 - pattern*lift)` (ClubRig:890-893); the backing light's
    `Brightness = LedBrightness*ledGlow*lift` (894-896);
  - lines: `Transparency = Dim*(1 - glow*(1+cos(2π(t/GlassChase - Order/lineCount)))/2)` (941-944);
  - leak: `Transparency = Dim*(1-glow)` and light `Brightness = LeakBrightness*glow` (961-968).

  No Color is ever written; the parts keep their built ClubLens, ClubLine and ClubUv.
- **Time and inputs.** There are three patterns: level bars, a crossing wave, and a whole-wall breath
  (ClubRig:347-357). They switch every `LedMode = 8` s on `t` (886). `LedWave = 2` s.
  - `ledGlow` is the analyzer's `ledLvl` (over LedSmooth), 1 under Hold and Scan, 0 under Off (888).
  - `lift` is LedBase 0.15 → LedPeak 0.5 past LedKnee 0.6 (889).
  - The glass and the leak use `glow` (`lvl`, or the cue's 0 or 1).
  - All of it runs on the drifting `t`, not beats. RaveRig never touches this family.
- **Colours:** the built finishes only (F.ClubLens, F.ClubLine, F.ClubUv) and the Kit.Light kinds.
- **FlashMaxRate:** n/a. The level is smoothed and nothing flashes.
- **Proposed intent:**
  - per panel (wall, col, row): `level` 0..1, a sampled strip or grid field;
  - per wall: `light` 0..1;
  - per glass `Order`: `level` 0..1;
  - leak: `level` and `light` 0..1.
- **Bus fields (ClubRig hook, nil = ClubRig's own):** `ledPanels: {[BasePart]: number}?`, keyed by panel (or
  `led: {[wallName]: {[col*rows+row]: number}}?` to stay Instance-free), `ledLight: {[wallName]: number}?`,
  `glass: {[order]: number}?` and `leak: number?`.

### 4. Haze and mist

- **Parts** (four Instance sets):
  - The pit's wash `Haze` emitters: `washHaze` (init:3573-3604) → `Club.hazeBox` (Club:1012-1042). That's 1 column
    over the pit plus `HAZE_RINGS = 2` rings × 4 sides, so **9 `HazeWash` boxes**, each with emitter `Haze`, built off
    in `LightColorUv`, at rate `HAZE_WASH_DENSITY*fall^k*area`.
  - The white mist: **6 boxes** with emitter `Mist`, built on in `LightColorLed`.
  - The silhouette field: made at runtime by ClubRig (768-819). Its columns come from `RaveHaze.hazeField`
    (RaveHaze:15-38) over ClubLife's ClubMin..ClubMax less the vestibule, at Cell `2*HAZE_SIZE` and weight
    `exp(-d/Spread)`. On top of them sit `Patches = 3` `HazePatch` boxes (Kit:6968-6997), each a clone of the pit
    column's emitter, parented to `Wash`. The count is set at runtime by Cell.
  - The machines: `Haze_1` and `Haze_2` (`Plan.CLUB_HAZE_FLOOR` and `CLUB_HAZE`, init:3636-3649;
    `Club.hazeMachine`, Club:966-1004). Each has emitter `Haze` (rate `HAZE_RATE = 0.5`) on its `Nozzle`, streamed by
    part.
- **Writers by Instance (no property has two writers):**
  - ClubRig writes the pit Haze emitters' `Enabled`, `Brightness`, `Rate`, `Color`, `LightEmission` and `:Clear()`
    (726-731, 748-759), and the field and patch boxes' `CFrame` and their emitters' `Enabled`, `Brightness`, `Rate`,
    `Color`, `Size`, `Transparency` and `LightEmission` (837-859). It also creates and destroys those boxes. On the
    Mist emitters it writes `Rate`, `Brightness`, `LightEmission` and `Color`, only on a look change (735-744). On its
    first frame it fills the pit (300-307).
  - RaveRigHaze puffs on each new drop at Club, Rave and Event (RaveRig:382-384; RaveRigHaze:44-77). It uses **its
    own cloned `Puff` emitter** beside each nozzle (newPuff 36-43) and writes `Speed`, `Drag`, `SpreadAngle`, `Size`,
    `Color`, `Brightness`, `LightEmission` and `:Emit(Burst × PeakBurst on a peak)`.
  - ClubLightsRig (FOG BLAST) writes the machine's **original** `Haze` emitter's `Rate` and `Speed` for `FogSeconds`,
    then restores them (ClubLightsRig:84-105).

  The clone is why the puffs and FOG BLAST never collide.
- **Time and inputs.**
  - Pit and field: `breath` (swell), lifted by `1 + HazeBurst*open` on bursts (754-755, 830), and Off clears them.
  - Density: `RaveHaze_Density`, `Base`, `AccentShare`, `Glow`, `Emission` and `Tone`, read each frame from ClubLife.
  - The patches drift on a golden-ratio Lissajous path on `t` (856-857).
  - Puffs: drop events from RaveRig's sections (cue map or detector), not on a seek (`jumped`, RaveRig:353-359).
  - FOG BLAST: server `FogAt` (ClubLightsRules.fog).
- **Colours:** with no accent, the wash colour (WashA/WashB mix). With an accent, `White:Lerp(accent, Tone)`, and the
  patches take the full accent (720, 844). Mist is its built white, or the haze colour while there's an accent. Puffs
  use `c.white:Lerp(accent, Tone)` or the pit emitter's colour.
- **FlashMaxRate:** n/a.
- **Proposed intent:**
  - `density` per zone {pit, field, patches, mist}, as multiples of build rate;
  - `lift` 0..1 and the colour role (wash, accentToned, accent);
  - `patchPhase` (or let the renderer keep the Lissajous on song time);
  - puffs: discrete events `{id, time, count}` (EventCursor, recovery skip_on_seek).
- **Renderer:** the brief says "the haze through RaveHaze". Today RaveHaze is only the pure field cutter, and the
  writers are ClubRig (pit, field, mist) and RaveRigHaze (puffs). A single writer through RaveRig means ClubRig's haze
  block hands over under a new bus field (`haze: {pit: number, field: number, patch: number, mist: number,
  color: role}?`; nil = ClubRig's own), or RaveRig takes the field and patch boxes it doesn't make today. Either way
  it's a ClubRig change.

### 5. Strobes, the wash, the pars

- **Parts:**
  - **6 strobes**: `Strobe_1..6` at `HALO_OUTER_STROBES` {45,135,225,315} and `HALO_INNER_STROBES` {90,270}
    (Plan:231, 235; `Club.strobe`, Club:220-235). Each has a `Lens` (ClubLens) and a `ClubStrobe` light.
  - **4 pars**: `Par_1..4` at `Plan.WASH_PARS` {67.5,112.5,247.5,292.5} on the outer ring (`Club.washPar`,
    Club:240-252). Each has a `Lens` (ClubUv) and a `ClubPar` SpotLight.
  - "The wash" is a colour, not parts: it drives the heads' light and lens, the head beams, the haze and the pars.
- **Properties and writers (ClubRig only):**
  - strobes: light `Brightness` and lens `Transparency` (875-884);
  - pars: lens `Transparency` and `Color`, light `Brightness` and `Color` (863-874).

  The pars come from the bus while `cones`. RaveRigCones fills `bus.pars[lens] = coneG[k]` and `bus.parWhite[lens]`
  (RaveRigCones:189-190). The par places k come from ConePlaces (heads then pars).
- **Wash colour** (548-573):
  - `mix` washA↔washB: a cut on a drop's start, a crossfade over WashFade (2 bars) on a burst after PhraseMin, or after
    PhraseMax (16 bars). It's per client, starting at the join (`phraseAt = t`).
  - The accent attributes `RaveAccent` and `RaveAccentLens` override it (566). RaveRig sets them when the level's
    fixtures include Wash (RaveRig:230-236).
  - ClubRig then publishes the result as `ClubLife.WashColor` (`StickWashAttribute`, Kit:5553; ClubRig:567-570). Its
    consumers are StickColor (the glowsticks) and ClubBlasts (the confetti accent).
- **Strobes' time:** `down` = the Strobe cue, or Music within a drop (`dropUntil`, DropTime 2 s), or `RaveFlash` under
  `All` (520-523). The flashes are `flashing` (526-529): FlashOn 0.05 s, at most one per `flashGap`. The heads and the
  strobes **share `lastFlash`**, so they flash in lockstep under one cap. Strobes are boosted by `FlashBoost` on
  RaveRig's beat flashes (875). Under reduce motion they stay dark, except a steady `CalmFlash` glow under Strobe
  (877).
- **Pars' time:** `breath` (swell), or the bus's `coneG`. Colour: the wash or white.
- **Colours:**
  - WashA and WashB are `LightColorUv` and `LightColorBlue`, with lenses `F.ClubUv[2]` and `F.ClubBlue[2]`;
  - White is `LightColorLed`, with lens `F.ClubLens[2]` (init:3732-3734);
  - the accents are violet (= WashA) and red (`RedLight`, `RedLens`).
- **FlashMaxRate:** the strobes and heads share ClubRig's `lastFlash` gate (526).
- **Proposed intent:**
  - strobe: a flash **pulse** list (time, strength, boost) that has already passed the core's aggregate guard, per
    group or all 6;
  - wash: a colour **role** (washA, washB, accent:violet, accent:red, white) plus the mix 0..1, not RGB;
  - pars: per par a `level` and a role.

  ShowTypes.FixtureIntent.color is a linear Vec3. With the frozen palette, the adapter should own role → Kit colour.
  Flag this to b2 and b3.
- **Bus fields:** `strobe: {on: boolean, boost: number}?` for this frame's pulse (ClubRig still applies its
  `lastFlash` cap, which never raises it), `wash: {from: role, to: role, mix: number}?` (nil: ClubRig's own phrase
  logic), and the existing `pars` and `parWhite` (extend to a role). ClubRig must keep publishing `WashColor` from
  whatever it shows.

### 6. CO2 jets and confetti

- **Parts:** these aren't rig parts. `ClubBlasts.start` makes a client folder in Workspace (ClubBlasts:107-135):
  - **4 jet nozzles** across the console's pit face (`ClubBlastsLayout.nozzles` over `Plan.DJ_CLUB`; Config
    `Nozzles = 4`), each an invisible part with a ParticleEmitter;
  - one confetti box over the pit (`Layout.confetti` over `Plan.DANCE`), with two emitters, `ConfettiWhite` and
    `ConfettiAccent`.
- **Writer:** ClubBlasts only: emitter `Rate`, `Speed`, `Enabled` and the accent's `Color` (burst 77-98, paintAccent
  65-75, co2 175-187, confetti 189-200). It has two callers:
  - ClubBlastsWire (Heartbeat): `co2()` on each **peak drop** of the cue map (ClubPeaks over ClubCues; it never fires
    a cue it seeked past), plus `confetti()` a frame later on event nights (ClubBlastsWire:42-73);
  - ClubLightsRig: `confetti()` on a new `ConfettiAt` within `ConfettiWindow`.

  A call while a blast runs restarts it (cancel).
- **Time:** the cue map peaks against TimePosition. A track with no map gets no jets (the detector's peaks are
  ClubRig's).
- **Colours:** `Kit.LightColorLed` white, and the accent = ClubRig's `WashColor`, else `LightColorUv` with a warning.
- **Comfort:** rates and speed at `ReduceShare = 0.4` under reduce motion. There's no flash.
- **Proposed intent:** events `{id, time, kind = co2|confetti, strength}` as `ShowTypes.ShowEvent` with recovery
  `skip_on_seek` (the core's EventCursor). The renderer stays ClubBlasts, its caller becomes the adapter, and the staff
  CONFETTI stays an injected event. No bus is needed.

### 7. The VIP dance inlay

- **Parts:** `VipDance` (init:510, `Club.vipDanceFloor`, Club:1104-1119) holds **8 `DanceTile`s**
  (`VIP_DANCE_TILES` {4,2} at `VIP_DANCE_TILE = 4`, Plan:510-511), built at LED_DIM. ClubRig reaches it by
  ObjectValue `VipDance`, and it streams in with the lower floor.
- **Writer:** ClubRig's **second** RenderStepped handler (1011-1062): tile `Transparency = Dim*(1-danceGlow)`.
- **Time and inputs:**
  - it reads the rig attributes the first handler sets: Drop (a count), Burst, Swell and Beat;
  - a drop's start flashes the tiles at once, and a burst's start flashes them CueLead later;
  - each flash decays over `VipDanceDecay` (one beat at WASH_BPM);
  - between flashes the breath is `VipDanceBase + VipDanceSwell*Swell + VipDanceBeat*Beat` (Kit:6639-6647);
  - Off is 0, Hold is the top of the breath, and reduce motion holds `VipDanceStill`.
- **FlashMaxRate:** its **own** `danceLastFlash` gate at `flashGap` (1032), independent of the heads' and strobes'.
- **Proposed intent:** per tile (8, by grid i,j) a `level` 0..1, or one `level` for all 8 today.
- **Bus field:** `vipTiles: {[number]: number}?` or `vipLevel: number?`.

### 8. The staff LIGHTS cues and leases

- **Today.** ClubLights (server) publishes Kind, At and Until, plus ConfettiAt and FogAt. ClubLightsRig is the **only
  runtime writer of the rig's `Cue`**, with Build setting `"Music"` (init:3653). It writes only
  `ClubLightsNames.RigCue` = {Music, Strobe, Off} (ClubLightsNames:57; ClubLightsRig:126-131):
  - BLACKOUT DROP: Off until the next drop's lead less DropMargin, else until Until;
  - STROBE BURST: Strobe for 4 s;
  - LASER SWEEP: the player attribute `ClubLightsSweep` → RaveRig at Rave in unison, for 8 bars;
  - FOG BLAST: the machines' Rate and Speed;
  - CONFETTI: `ClubBlasts.confetti()`;
  - AUTO: clears the cue.

  **`Hold` and `Scan` exist in ClubNames and ClubRig (530-531, 575, 1048) but have no writer anywhere.**
- **Key fact.** Any rig Cue other than Music makes RaveLevel Normal (RaveLevel:24-33). RaveRig then asks for nothing
  and clears the bus, and every RaveRig family hands back to ClubRig's own code. **A staff cue today is a global
  takeover by ClubRig, not a scoped override.** Reduce motion takes the same path.
- **Leases.** With the family flags on, RaveLevel must stop mapping a cue (and reduce motion, which the comfort filter
  should own) to Normal. The cue becomes `ShowTypes.Layer`s ({id, priority, op, value}) over the core's output. The
  flag-off path keeps ClubLightsRig's Cue write as it is.

| Kind | Lease (scope, op) |
|---|---|
| BLACKOUT DROP | every intensity channel, `replace 0`, top priority, until the drop's lead; the drop's own looks then fire |
| STROBE BURST | strobes + heads, a pulse layer at FlashMaxRate under the aggregate guard (reduce motion: replace with steady CalmFlash) |
| Hold (no writer today) | aims frozen (sample and hold) + intensities `replace 1` |
| Scan (no writer today) | heads' speed and spread `replace 1`, pulses suppressed |
| LASER SWEEP | the lasers' generator forced to unison (a lease on the laser family only) |
| FOG BLAST | an atmosphere event on the machines (density `add` for FogSeconds) |
| CONFETTI | an injected event, as §6 |

### FlashMaxRate across the room today

There's **no aggregate guard.** Each family has its own gate or none:
- ClubRig's `lastFlash` covers the heads, the strobes and RaveFlash (526);
- the VIP inlay has `danceLastFlash` (1032);
- HaloShow's strobe, flash and blinder steps and RaveLasers' per-beat on/off rely only on the beat grid's half-time
  rule.

Out of phase, the room can exceed 3 flashes a second. Proposal: the core's aggregate guard (item 19) emits the pulses,
and ClubRig's and the inlay's gates stay as a final cap that never raises them.

### Two writers on one property today

1. **Lasers in "over" mode** (a ClubRig without the hook): at `All`, after `HookWait`, RaveRig writes the lasers and the
   loop with `task.defer` after ClubRig's write in the same frame (RaveRig:19-21, 394). The built ClubRig has the
   hook, so it's latent.
2. **The halo and corona** (Glow Transparency, corona Brightness) and **the lasers' motion properties**: ClubRig and
   RaveRig, kept exclusive by RaveOwn and RaveYield (ClubRig:945, 898). There's no same-frame overlap, because ClubRig
   stops in the frame it answers and RaveRig writes only once it reads the answer.
3. **RenderStepped order:** ClubRig and RaveRig run in no fixed order, so the bus (heads, pars) can be read a frame
   late. That's latency, not a clash.
4. **The rig `Cue`:** Build sets it (edit time) and ClubLightsRig writes it at runtime. They're sequential.
5. **The haze machines:** one Instance (the Nozzle) carries two emitters, FOG BLAST's original and RaveRigHaze's clone.
   No property is shared.
6. **ClubBlasts:** two callers (Wire, ClubLightsRig) through one writer module.

Every other property in families 1 to 8 has exactly one writer.

### The handshake's scopes

- **`Loop`** (Club): ClubRig leaves the halo's Glow and the corona (glow parts and lights) to RaveRig. RaveRig also
  writes the laser and lens Color (writeClub), the wash accent attributes and the bus (heads, pars).
- **`All`** (Rave, Event): Loop plus every laser property (ClubRig skips its laser block) and `RaveFlash` (the beat
  flashes, applied by ClubRig).
- The bus (heads and pars) needs only `looping` (Loop or All).
- The haze, strobes, LED walls, glass, leak and VIP tiles are ClubRig's under every scope.
- Not in any family: RaveRigDj writes the DJ front light (`DjLight` ObjectValue; Brightness and Color, RaveRigDj:29-51)
  whenever `on`. It's single-writer.
