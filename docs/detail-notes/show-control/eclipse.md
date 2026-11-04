# ECLIPSE's moving heads today: the characterisation (brief 41 item 10)

b1's record of what writes each moving-head channel and of the heads' geometry, motion and golden cases, read from
the code at main 11fc8b0b (branch b1-41 at b358abf3). Nothing on screen changes. Part A lists the writers per
channel, level and state, plus the clock. Part B covers the aim maths, the motion limits, the mounts and the golden
cases. The golden numbers come from `tools/heads_golden.luau`, which copies ClubRig's formulas with a line cite on
each. Run it with plain `luau` (in doubles: compare with about 1e-5 rad, since Roblox is float32); its output is
`tools/heads_golden.out`.

## What writes each moving-head channel today (brief 41 item 10, part A)

Read from the worktree `k-bbq-roblox-b1-41` at `b358abf3`. Every line reference is to that tree. Paths are short:
`ClubRig` = `studio/build/Build/ClubRig.client.luau`, `RaveRig` = `studio/club/client/RaveRig.client.luau`, and the
other `Rave*` and `ClubCues` modules are in `studio/club/client/`. Kit = `studio/build/Kit.luau`.

### 0. The one fact that frames the rest

**ClubRig is the only script that writes any head part property.** That covers the pan and tilt CFrames
(`BulkMoveTo`, ClubRig:661), the SpotLight's Brightness, Angle, Range and Color (647-654), the lens's Transparency
and Color (655-658), and the Core and Glow beams (667-699). RaveRig never touches a head part. It writes only
`ClubRave.bus` (the RaveBus table, RaveRig:255-335) and three rig attributes, all on the local client:
- `RaveOwn`: the scope it asks for;
- `RaveFlash`: the FlashBoost of a beat flash;
- `RaveAccent` and `RaveAccentLens`: the wash's accent colours.

ClubRig reads them through the names that ClubLife publishes (`Rave_Own`, `Rave_Yield`, `Rave_Flash`,
`Rave_AccentAttr`, `Rave_AccentLensAttr`, ClubRig:434-448).

### 1. Channels × levels × states

**Levels** come from `RaveLevel.level` (RaveLevel:24-40):
- **Normal**: the rig's `Cue` is not "Music", or the player's reduce motion is on.
- **Event**: SkySync's event flag is on.
- **Rave**: the track is in `Rave_Hard`, or LASER SWEEP forces it.
- **Club**: anything else.

The scope (RaveLevel:42-49) follows the level:
- Normal asks for nothing.
- Club asks for `Loop`.
- Rave and Event ask for `All`.

**Handshake (RaveOwn/RaveYield).**
- RaveRig sets rig attr `RaveOwn` (Kit `Rave.Own`) to the scope or false when the scope changes (RaveRig:712-715).
- ClubRig reads it every frame. `owns` is the attribute's value (ClubRig:436). Then:
  - `raving = owns == Rave_OwnAll`;
  - `looping = raving or owns == Rave_OwnLoop`;
  - it answers `owns` (or false) on `RaveYield` (437-442).
- RaveRig's `drive` (RaveLevel:52-61) returns:
  - **own** when the answer equals the scope;
  - **wait** before `HookWait` (1 s);
  - **over** after it, for `All` only (a ClubRig without the hook), else **none**.
- **The bus is filled only in mode own** (`cones(mode == OWN)`, RaveRig:875) and only while `Cones.Enabled`
  (RaveRig:370). In every other frame `busOff()` clears it, setting `active = false` and clearing the head and par
  tables, accel and blend (RaveRig:255-263, 372-373, 858-860).
- ClubRig uses the bus only if `looping and raveBus.active` (ClubRig:452: `local cones = looping and raveBus and
  raveBus.active and raveBus or nil`).
- **Effect: the bus drives the heads only at Club, Rave and Event. At Normal (a staff cue, reduce motion) ClubRig
  ignores it.**

**When ClubRig reads which bus field** (all inside its one RenderStepped handler, while `cones ~= nil`):

| Field | Line | Use |
|---|---|---|
| `active` | 452 | gate |
| `open` | 584, 652 | the light's Angle (and Range later restored) |
| `headWhite[idx]` | 587, 670 | white vs room colour, light/lens and beams |
| `aim[idx]`, `blend` | 594 | target = own scan target `:Lerp(aim, blend or 1)`; vip=false; floorY pit |
| `speed` | 612 | replaces the speed share for the caps (`panSpeed*speed*dt`) |
| `accel`, `speed` | 617-621 | switches to `ClubRave.slew` (rate cap `panSpeed*speed`, accel limit) |
| `heads[idx]` | 641, 645 | light level `on` and lens `lit` (skipped while strobing) |
| `openRange` | 650 | the light's Range |
| (any) | 665 | beams forced Enabled whenever the bus is in use |
| `heads[idx]*shaft` | 686 | beam level |
| `parWhite[lens]`, `pars[lens]` | 866-867 | pars (keyed by BasePart) |

Both scripts run on `RenderStepped` (ClubRig:392, RaveRig:885) in no fixed order, so ClubRig may read the
previous frame's bus.

#### Per channel

The columns are the states:
- **Own show**: ClubRig with no bus, at Normal with the Music cue.
- **Club/Rave/Event, `Cones.Aim=false`**: ordinary looks. This is today's Kit setting (Kit:6741).
- **Special moment**: the moment and its ease.
- **`Cones.Enabled` off**.
- **Reduce motion**.
- **Staff cue ≠ Music**.

| Channel | Own show | Club/Rave/Event, `Cones.Aim=false` | Special moment | `Cones.Enabled` off | Reduce motion | Staff cue ≠ Music |
|---|---|---|---|---|---|---|
| **Pan/tilt target** | ClubRig: `scan()` Lissajous over the pit on the synced clock `t`, phase `TURN*(i-1)/#heads` (i = sorted rank, not head number), spread `spreadMin+(1-spreadMin)*move`; VIP heads sweep the ledge for half of each VipPeriod; a pit target past Range is pulled in; the nearer of the two equivalent pan/tilt pairs (ClubRig:585-610) | **ClubRig's own scan.** RaveRig sets `bus.aim[idx]=nil` (RaveRig:282-283, because `not C.Aim`; `ledge` is false since `VipJoin=true`, :308) | RaveRig: `bus.aim` = `momentAim` point in the pit, at Air of the head's height, for every head incl. VIP and floods (RaveRig:271-281); `bus.blend` 1 through the moment, cosine 1→0 over MomentEaseBeats (RaveMoments:170-173). ClubRig lerps own→bus by blend (:594) | ClubRig own (bus never active) | Level Normal → no bus; ClubRig own scan | Normal → own. Hold: no update at all (`if not hold`, :588). Scan: spread 1. Off: still moves (spread at spreadMin), dark |
| **Pan/tilt motion (ease, speed cap)** | ClubRig: proportional ease `1-exp(-dt/HeadEase)` clamped by `PanSpeed*speed*dt`, `TiltSpeed*speed*dt`; `speed = speedMin+(1-speedMin)*move` (:577-579, 611, 615-616) | ClubRig own: `bus.speed=nil` with Aim off (RaveRig:323-327) | `bus.speed = MomentSpeed` (360/120 = 3, Kit:7082), so the cap is 3× PanSpeed | ClubRig own | ClubRig own, then `min` with `RaveCone_CalmSpeed` (0.25) of the caps (:458, 613): applies to ClubRig's own scan, bus or not | Scan/Hold: speed 1. Strobe/Off: move-based |
| **Acceleration** | None (ease only); ClubRig tracks `panVel/tiltVel` every frame (:622-624) | None | `bus.accel = rad(MomentAccel)` (1800°/s², RaveRig:330) → ClubRig `raveSlew` (:617-621, RaveMoments:226-237) | None | None (moments never at Normal) | None |
| **Light level (Brightness, lens Transparency)** | ClubRig: `on = rest+(full-rest)*open` (`rest = WashLevel*breath`, `full = HeadMin+(1-HeadMin)*lvl`), lens `lit` from the hot cores (:638-645) | RaveRig → bus: `bus.heads[idx] = state.coneG[k]` (RaveRig:311; RaveCones.cones fills coneG). ClubRig uses it for `on` and `lit` unless strobing (:641, 645) | `coneG` = 0 in the lead (black), then MomentBase pulsing to conePeak (RaveMoments:174-186); same bus path | ClubRig own | ClubRig own; no flashes (`strobing = down and not calm`, :525) | ClubRig: Off 0; Hold and Scan glow 1; Strobe flashes |
| **Flash** (strobing overrides the bus) | ClubRig: a drop (`dropUntil`) under Music: `headFlash` while `flashing`, gated by FlashMaxRate via `lastFlash` (:520-529) | Club: none from RaveRig. Rave/Event: RaveRig sets `RaveFlash`=FlashBoost for FlashOn s on each `state.flashKey` beat (RaveRig:816-826; RaveFrame:94-96: every FlashEvery beats through FlashBeats from a drop). ClubRig ORs it into `down` (:522), still capped (:526) and boosted (:523, 582) | As left | Drops only (own) | None | Strobe cue: continuous at FlashMaxRate |
| **Cone opening (Angle)** | ClubRig: `WashAngle+(BurstAngle-WashAngle)*open`, `open` = the cosine of the lasers' fan (burst) (:536-538, 649) | ClubRig own: `bus.open=nil` (RaveRig:326) | Same as left (moment sets no open) | Own | Own; fan rises over LaserFade | Own; fan on under every cue but Music and Off |
| **Range** | ClubRig: `WashRange+(HeadRange-WashRange)*open` (:651) | Own (`openRange=nil`) | Own | Own | Own | Own |
| **Visible shaft (Core/Glow beams)** | ClubRig: `Enabled = shaft>0 and not off`; level `shaft` = cosine of `beamLvl` (1 with the fan, BeamSoft when swell>BeamSwell); length to `floorY`, width by **BurstAngle (fixed)** and BeamCapLength (:539-545, 664-698) | ClubRig: forced Enabled (:665); level `bus.heads[idx]*bus.shaft` (Shaft 2.5, RaveRig:320; ClubRig:686) | Same; 0 in the black lead | Own | Own | Own |
| **White vs room colour** | ClubRig: washA↔washB `mix` from its own phrase/drop/burst logic (:548-565); flash → White/LensWhite | ClubRig, with RaveRig choosing: room colour = accent (`RaveAccent` attrs set by RaveRig `write()` when `fixtures.Wash`, RaveRig:585-591; ClubRig:566); per head white when `bus.headWhite[idx]` (= not (Wash and coneAccent[k]), RaveRig:312) | Same | Own violet/blue | Own | Own |

`Cones.Enabled` off also makes ClubRig drop the four floods at start: `floods = not RaveCone_Enabled and
RaveCone_Floods or 0`. It pops the last that many heads (by sorted number) and leaves them dark and still
(ClubRig:186-195). This is read **once at script start**.

### 2. Which heads exist and how they're identified

All 12 are made by `Club.halo` (`studio/build/Build/Club.luau:443-475`), named `"Head_" .. nHead`, with the number
assigned in build order:
- **Head_1..4**: the outer ring, `Plan.HALO_OUTER_HEADS = {0, 90, 180, 270}` (`Plan.luau:234`).
- **Head_5..8**: the inner ring, `Plan.HALO_INNER_HEADS = {45, 135, 225, 315}` (`Plan.luau:230`).
- **Head_9..12**: the floods, `Kit.Detail.HALO_FLOODS = {22.5, 157.5, 202.5, 337.5}` (Kit:1875). They're on the
  outer ring entry (`Build/init.luau:3656-3657`) but numbered after every ring's heads (Club.luau:463-473). The
  count `RaveCone_Floods = #HALO_FLOODS` (Kit:7102) is what ClubRig uses to find them ("the last N by number").

The rings are listed in `Build/init.luau:3655-3660`.

**VIP heads:** `HEAD_VIP_HEADS = 2` (Kit:1876). They're the two non-flood heads nearest the VIP ledge's middle in plan,
ties broken to the lower angle. They're numbered by the same ring order (`Build/init.luau:3702-3722`) and marked by
the `VipLo` and `VipHi` attributes on the head model. Which two they are is computed from Plan geometry at Build
time, not named in Kit. RigCache marks them `vip = VipLo ~= nil` (RigCache:294).

**Pars:** `Par_1..4` at `Plan.WASH_PARS = {67.5, 112.5, 247.5, 292.5}` (`Plan.luau:531`).

**The bus key** is the head number parsed from the Instance name:
- ClubRig: `tonumber(h.Name:match("%d+")) or #heads + 1` (ClubRig:158; the fallback is unstable);
- RigCache: the same digits, and a head with none is left out with a warning (RigCache:291-298).

The number is stable as long as the Plan and Kit lists keep their order and length. It's derived from build order,
not from a Kit key, so adding a ring head renumbers the floods. **Par entries on the bus are keyed by the lens
BasePart** (`bus.pars[e.lens]`, RaveRig:317), not an ID.

**Places:** the cone index `k` (into `coneG` and the other cone arrays) isn't the head number. It's
`ConePlaces.places` over 16 points (12 heads, then 4 pars), sorted by the bearing round their mean (`own`), or by
`pair` with Mirror on (ConePlaces:40-88; RigCache:310-335). Today Mirror is false, so `own` is used. The rig model
streams Atomic (`init.luau:3652`).

### 3. Time

**Music position.**
- The server is authoritative through `TrackStart` (a server time) and `PausedAt` on the AudioPlayer.
- `Transport.at` gives the position: `PausedAt` while paused, else `now - start` (`studio/sound/client/Transport.luau:31-33`).
- MusicSync seeks a client's copy to that position only when it is more than `Kit.Sound.Sync.tolerance = 0.5` s
  off (Kit:910; MusicSync header and :37-63).
- **Both ClubRig's cue reader (ClubRig:466) and RaveRig's beat grid and sections (RaveRig:841) read
  `music.TimePosition`, not `Transport.at`.** So clients can differ by up to about 0.5 s, which is a whole beat at
  120 BPM. `SeekJump` is tolerance/2 (Kit:5822).
- ClubRig's AudioAnalyzer (ClubRig:319-327) drives the per-client values:
  - `lvl` and `move` (brightness, scan speed and spread);
  - the swell;
  - the loudness detector's drops and peaks;
  - Beat.

**ClubRig's clocks.**
- `clock` accumulates `dt` (local).
- `t = clock + offset`, where `offset` drifts toward `GetServerTimeNow() - clock` with time constant `ClockResync`
  (`CLOCK_RESYNC = 10` s, Kit:1892; ClubRig:393-397).
- `t` drives the scan, the VIP alternation (`t % vipPeriod`), the hot cores, the LED patterns and the wash's phrase
  timer.
- The drop and peak detector and the flash gating use the local `clock`.

**RaveRig's beat grid** (RaveRig:742-764):
- Every ECLIPSE track has a `Tempo_<key>` (Kit:6307-6330, asserted), so today it always takes the tempo branch:
  `b = (TimePosition - anchor) / beatLen`.
- The anchor is the cue map's first drop, or 0 (RaveClock:31-38).
- `beatLen = RaveClock.tempoBeat(bpm, 1/fastest)`: 60/bpm, doubled while it's under 1/FlashMaxRate (RaveClock:23-29).
  With FlashMaxRate 3 (Kit:1883) that threshold is 1/3 s (above 180 BPM). Today's tempos are 120-151 BPM
  (Kit:6307-6318), so **the half-time rule never triggers at today's tempos**.
- The fallback onset clock (no tempo, RaveClock:40-73) is accumulated per client.

**Phrase.**
- The phrase is `Rave_PhraseBeats = 32` (Kit:6674); `s.phrase = phraseBase + floor((b - base) / 32)` (RaveFrame:79).
- The literal 32 is duplicated: `Kit.ClubLife.PhraseBeats = 32` (Kit:5512) is published separately as Client
  `PhraseBeats` (Kit:6300).
- The bar is `BarBeats = WASH_BEATS = 4`.

**Cue maps.**
- The source is `Kit.ClubLife.Cues[key]`, published as `CueMap_<key>` for every ECLIPSE track ("" when unmapped,
  Kit:5806-5811).
- ClubRig parses and steps them with `ClubCues.step` against TimePosition: early by `CueLead`, due on time,
  re-indexed on a jump (ClubRig:464-499).
- RaveRig uses `ClubCues.parse` for its sections, moments and anchor (RaveRig:725-738, 768-772, 791-812).

**Determinism hazards for late joiners.**
- **Analyzer-accumulated state (ClubRig).** `peak`, `lvl`, `move`, `fast`/`slow`, the swell and the Beat envelope all
  start at the join. `move` sets the scan's spread and speed, so even the ordinary aim isn't identical across
  clients. The detector also needs `clock > DropSlow` before its first drop.
- **The wash colour (ClubRig).** `washFrom`/`washTo`/`phraseAt` start at join time (:366, 550). Which of violet or
  blue a client shows at Normal is per-client. At Club, Rave and Event the accent overrides it with values that are
  deterministic from `s.phrase` (RaveFrame:29-51).
- **Head pose.** `e.phi`/`e.theta` start at 0 and converge by easing, so they're converging rather than keyed.
- **The flash phase.** `lastFlash` is local, so a flash gap's phase differs per client.
- **The `t` offset** converges only over about 10 s after joining.
- **The floods.** They're decided once at ClubRig's start.
- **RaveRig's deterministic parts.** The hashes are keyed on period, phrase, beat and `Seed` (RaveShared:27-35;
  RaveCones:126, 144, 174, 329), and the moments are keyed on the drop time (RaveMoments:91-94). These are
  deterministic given the same TimePosition, up to the 0.5 s tolerance above.
- **RaveRig's non-deterministic parts.**
  - `MomentForce` is a local player attribute.
  - The onset fallback is accumulated.
  - With no map, the detector sections come from ClubRig's per-client Drop and Burst.
  - The VIP ledge test uses raw `GetServerTimeNow()` (RaveRig:308) while ClubRig uses the drifting `t`. That matters
    only with VipJoin false.

### 4. Publishing Kit.ClubLife.Rave and .Cones

**It's a generic loop.** `publish(prefix, t)` in Kit:7022-7034:
- every non-table value at the top of `t` becomes `C[prefix .. name]`;
- every value of `t.Levels.<level>` becomes `C[prefix .. level .. "_" .. name]`. This part has no table check, and it
  needs `t.Levels` to exist.

The prefixes and calls:
- `publish("Rave_", R)`, `publish("RaveHalo_", R.Halo)`, `publish("RaveCone_", R.Cones)` (Kit:7035-7036).
- The extra keys are set by hand: `RaveCone_MomentSpeed`, `RaveCone_DjBrightness`, `RaveCone_Floods`, `Rave_Hard`,
  `Rave_RedLight`, `Rave_RedLens` and `Rave_AccentLit` (Kit:7083, 7100-7108).
- `RaveHaze_*` gets its own loop (Kit:7110-7114).
- `C` is `Kit.ClubLife.Client`. The server's `ClubLifeSetup.publish` copies every Client entry generically onto
  `ReplicatedStorage.ClubLife` (`studio/club/ClubLifeSetup.luau:63-65`), setting the attributes before parenting.

So **a new plain key like `Kit.ClubLife.Rave.Cones.ShowCore = true` is published automatically** as
`RaveCone_ShowCore`. The consumers, though, read **explicit key lists**: `RaveParams.params` reads only
`SHARED_KEYS`, `LEVEL_KEYS`, `CONE_SHARED` and `CONE_LEVEL` (RaveNames:22-80; RaveParams:32-41, 102-127), and it
returns nil if any listed key is missing. A new flag has to be read by name (as ClubRig reads `RaveCone_Enabled`)
or added to a list.

A nested table other than `Levels` isn't published. A table inside `Levels` would fail at SetAttribute.

**Build constructors:** none read `Kit.ClubLife.Rave` or `Kit.ClubLife.Client`. In `studio/build/Build/` the only
`Rave` mentions are comments (`Club.luau:900, 907`, `init.luau:3756, 3980`). ClubRig is a Build template, but it reads
those values only at runtime, from ClubLife attributes. So a new Kit flag under Rave needs no Build turn, though any
ClubRig change does.

### 5. What makes "core drives the heads through the bus, today's look unchanged" hard

1. **The ordinary aim isn't on the bus.** With `Aim=false` the bus carries `aim=nil`, `speed=nil` and `open=nil`. The
   heads' scan, VIP sweep, range pull-in, pan flip, ease and speed all come from ClubRig. Its spread and speed follow
   the per-client analyzer `move`. A core that emits aims would have to reproduce that or leave `aim` nil. Leaving it
   nil is the only exact BASELINE.
2. **The bus aim is a world point, not pan/tilt.** ClubRig still applies the range pull-in (only when `vip` is false;
   the bus forces vip=false), the nearer-pair choice, HeadEase and the caps. Accel (slew) is used only while
   `bus.accel` is set. Speed, open, openRange, shaft, accel and blend are global scalars; there's no per-head speed
   or opening, and no jerk.
3. **ClubRig keeps the flashes.** Its strobing overrides `bus.heads` (:641, 645), and flash colour is always white.
   The FlashMaxRate cap lives in ClubRig (:526), and the Rave and Event beat flashes come through the `RaveFlash`
   attribute, not the bus.
4. **The bus is ignored at Normal.** That covers reduce motion and any staff cue. Reduce motion and the cues are
   handled only by ClubRig's own code, so a comfort filter can't act through the bus.
5. **RaveRig owns the bus today.** It rewrites it every frame in own mode and clears it in every other frame (busOff),
   so a second writer would be clobbered. The core's output has to enter through RaveRig, or RaveRig's head writes
   have to stand down behind the flag.
6. **Frame order.** Both scripts are RenderStepped handlers in no fixed order, so the bus can be read with a frame of
   latency.
7. **The time base.** RaveRig and ClubRig's cues use TimePosition (±0.5 s across clients). ClubRig's motion uses a
   drifting local `t`, and RaveRig's VIP test uses raw server time. A "one shared clock" core would differ slightly
   from both.
8. **The beams are forced on.** Whenever the bus is in use, the beams stay Enabled with level `heads*Shaft` (:665,
   686); their width is fixed by BurstAngle.
9. **Identity.** Head numbers come from build order. Pars are keyed by BasePart. Cone places are a geometric sort
   (ConePlaces), not IDs. The scan phase uses the sorted rank `i` over the present heads, which shifts if the floods
   are removed. Flood removal can't be toggled live.
10. **The Rig change needs a build turn.** Any change to ClubRig's hook (for example the per-head speed, or bus
    access at Normal) is a `studio/build` change.

## The heads' geometry, motion limits and golden cases (brief 41 item 10, part B)

Source checkout: `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b1-41` (read only). Line numbers are from that checkout.
Golden numbers come from a scratch script that copies ClubRig's formulas line for line (each copy cites its line):
`docs/detail-notes/show-control/tools/heads_golden.luau`
(run with `luau heads_golden.luau`; its output is `heads_golden.out` beside it). The script runs in doubles. Roblox
Vector3 and CFrame are float32, so a fixture should compare with a tolerance of about 1e-5 rad and 1e-4 stud.

### 1. The aim maths as ClubRig composes it

**Frames at build time.** `Club.movingHead` (studio/build/Build/Club.luau 159-215) builds each head in
`cf = CFrame.new(Kit.world(x, y, zUnder)) * Kit.yaw(yaw)` (Club.luau 46-48). `Kit.world(x, y, z) = (x, Y0 + z, -y)` and
`Kit.yaw(deg) = CFrame.Angles(0, rad(deg), 0)` (Kit.luau 19-27). `at(cf, a, b, z) = cf * CFrame.new(a, z, -b)`
(Club.luau 50-52), so the head's local +X is the base's run (plan yaw), local −Z is plan yaw + 90°, and +Y is up.
- `Pan.Pivot = at(cf, 0, 0, zY)`, the pan axis at the yoke's top (Club.luau 183).
- `Tilt.Pivot = at(cf, 0, 0, zAxis)`, the tilt axis, "its X along the axis" (Club.luau 195).

Both pivots share `cf`'s rotation (pure yaw) and differ only by a vertical translation, `zY − zAxis = 0.9`. So
ClubRig's `tiltOff = panRest:ToObjectSpace(tiltRest)` (ClubRig 159) is a pure translation `(0, −0.9, 0)`.

**Lens and beam.** The lens is `post(...)`, which is `at(..) * DOWN` with `DOWN = CFrame.Angles(0, 0, −TURN/4)`
(Club.luau 33, 87-89, 207). It carries the `ClubHead` SpotLight with `Face = Right` (Kit.luau 488). ClubRig's beam
axis is `e.aim = Vector3.FromNormalId(light.Face)` in the lens frame (ClubRig 172). Rz(−90°) maps the lens's +X to
−Y, so **the zero pose (pan 0, tilt 0) beams straight down** (−Y) for every head, whatever its mount yaw. The lens sits
on the tilt axis's line, so the beam line passes through the tilt axis.

**Pose chain** (ClubRig 626-627):
```
panCF  = panRest * CFrame.Angles(0, phi, 0)
tiltCF = panCF * tiltOff * CFrame.Angles(theta, 0, 0)
```
The beam in the pan pivot's rest frame is `Ry(phi) Rx(theta) (0,-1,0) = (−sinθ sinφ, −cosθ, −sinθ cosφ)`, then
rotated to world by the mount yaw.

**Axes and signs.** The brief's "Pan about the pivot's Y, Tilt about X" is confirmed. The signs come from numeric
probes (script "sign probes"):
- **Pan +φ** is a right-handed turn about the pivot's +Y: counter-clockwise in plan, the same sense as a positive plan
  yaw. Head_1 (yaw 90): φ = θ = 0.1 gives a beam of (−0.099335, −0.995004, +0.009967), turned +0.1 rad CCW in plan
  from φ = 0.
- **Tilt +θ** is a right-handed turn about the pivot's +X (the base's run). At φ = 0 it swings the beam from down
  toward the head's local −Z, which is plan yaw + 90°. For a ring head that is the ring's inward normal: the oval's
  tangent runs CCW (Club.luau 291-293), so its left side is inward. Head_1 at plan (210,170): θ = 0.1 gives
  (−0.099833, −0.995004, 0), toward the halo's middle. Head_3 (yaw −90) gives +X. Head_5 (yaw 135) gives
  (−0.0706, *, +0.0706), also inward.

**Limits.**
- **Pan has no limit.** It wraps to [−π, π) by `wrap(x) = (x + π) % 2π − π` (ClubRig 330-332), and Kit says "pan turns
  either way without a stop" (Kit.luau 1863).
- **Tilt:**
  - The raw tilt `atan2(√(dx²+dz²), −dy)` lies in [0, π]. It is clamped from above by `tiltMax = rad(HEAD_TILT_MAX = 85)`
    before the mirror test (ClubRig 605), so the effective range is **[−85°, +85°]**.
  - Negative tilt is reached only through the mirror.
  - A target more than 85° from straight down is clamped silently: the beam then misses the target (case F).

**Inverse (target → φ, θ)** (ClubRig 597-610), for head `e` with `e.origin = tiltRest.Position` (ClubRig 159):
1. **HeadRange floor approach** (597-602), only when `not vip`:
   - `reach = target − origin` and `reachFlat = √max(HeadRange² − reach.Y², 0)`.
   - If the plan length of `reach` is over `reachFlat`, the target is moved along its own plan direction, at the same Y,
     to `origin + (0, reach.Y, 0) + flat.Unit * reachFlat`.
   - The result sits exactly HeadRange from the origin, with the same pan. This runs in world axes.
   - `HeadRange = Kit.Light.ClubHead.Range = 60` (init.luau 3746), even while the light's live Range is the wash's
     WashRange (ClubRig 651).
   - The rave hook's `cones.aim` branch forces `vip = false` (ClubRig 594), so moment and cone aims are range-clamped too.
2. `d = panRest:VectorToObjectSpace(target − origin)`, `φ = atan2(−d.X, −d.Z)`,
   `θ = min(atan2(√(d.X²+d.Z²), −d.Y), tiltMax)` (603-605).
3. **Two-solution choice** (607-610):
   - The second solution is `φ2 = wrap(φ + π)` with `−θ`.
   - It is taken when `|wrap(φ2 − e.phi)| + |−θ − e.theta| < |wrap(φ − e.phi)| + |θ − e.theta|`. The test is strict,
     so a tie keeps the primary.
   - The metric is an unweighted L1 sum in radians against the head's **current** pose, not its previous target.
     The pan and tilt speed caps don't weight it.
4. The origin is the **tilt axis**, not the lens. The lens face is 0.675 below the axis
   (`HEAD_BODY_H/2 + HEAD_SNOUT_H + HEAD_LENS_T/2`). Because the beam passes through the axis, the inverse is exact.
   A new core must use the tilt axis as its origin to match today's output (a parity decision).

**Singularity (directly below).** With d.X = d.Z = 0, φ = atan2(−0, −0) depends on signed zeros and on float32 noise in
the yaw rotation. In doubles the raw φ for Head_1 comes out −π, and the mirror then picks φ = 0 from the current pose 0.
In Roblox it may come out 0, ±π/2 or ±π. Only θ = 0 and the down beam are defined. Today's continuity comes from the
mirror test: a target that passes under a head keeps the pan and drives the tilt through zero to negative (cases D1
and D2). Contrast with the proposal (`geometry.py` `inverse_aim`), which keeps the previous pan explicitly at the
singularity.

**Against the proposal's convention** (`archive/reference/psc/geometry.py` 36-77):
- The proposal's `direction(pan, tilt) = (sin p cos t, sin t, −cos p cos t)`: its zero beam is −Z and its tilt is an
  elevation.
- If ClubRig's pan rest frame is taken as the proposal's optical frame, the two map as `pan_psc = −φ` and
  `tilt_psc = |θ| − 90°`. A θ < 0 pose is the proposal's (p + π, π − t) branch. Checked on case A: −φ = 0 and
  47.222° − 90° = −42.778°.
- Two further differences:
  - the proposal never clamps silently, while ClubRig clamps both the tilt (tiltMax) and the reach (HeadRange);
  - the proposal picks the nearest pose by squared L2 distance, ClubRig by L1.

### 2. The motion limits

| Name (script attribute ← Kit) | Value | Use |
|---|---|---|
| PanSpeed ← Kit.Detail.HEAD_PAN_SPEED (Kit.luau 1863) | 120 °/s | pan cap at `speed` 1 |
| TiltSpeed ← HEAD_TILT_SPEED (1864) | 90 °/s | tilt cap at `speed` 1 |
| SpeedMin ← HEAD_SPEED_MIN (1865) | 0.3 | `speed` at the quietest |
| TiltMax ← HEAD_TILT_MAX (1866) | 85° from down | tilt clamp |
| HeadEase ← HEAD_EASE (1891) | 0.25 s | ease time constant |
| HeadRange ← Kit.Light.ClubHead.Range (488) | 60 studs | floor approach |
| VipPeriod ← HEAD_VIP_PERIOD (1870) | 16 s | VIP sweep for half of it |
| RaveCone_CalmSpeed ← Kit.ClubLife.Rave.Cones.CalmSpeed (6753) | 0.25 | reduce-motion cap share |
| MomentPanSpeed / MomentTiltSpeed (6783-6784) | 360 / 270 °/s | moment caps |
| MomentSpeed = MomentPanSpeed / HEAD_PAN_SPEED (7082) | 3 | share of the head caps in a moment |
| MomentAccel (6786) | 1800 °/s² | moment acceleration limit |
| Levels' cone Speed (6797, 6801, 6805) | Club 0.5, Rave 0.8, Event 1 | `cones.speed` while Aim is on |

The ClubRig attributes are written at init.luau 3723-3750.

**Everyday rule** (ClubRig 577-579, 611-616):
```
speed = steady and 1 or speedMin + (1 − speedMin) * move       -- move: the beat smoothed over MotionSmooth (404)
ease  = 1 − exp(−dt / headEase)
vp, vt = panSpeed*speed*dt, tiltSpeed*speed*dt                  -- cones.speed replaces speed; calmCap mins it (612-613)
phi   = wrap(phi + clamp(wrap(phiT − phi)*ease, −vp, vp))
theta = theta + clamp((thetaT − theta)*ease, −vt, vt)
```
- Today's motion is **continuous easing**, not rest-to-rest: an exponential first-order lag toward a target that is
  always moving. The scan is a sinusoidal Lissajous over the pit (`scan`, 340-344), with ScanPeriod 7 s and ScanRatio
  1.5.
- The step is clamped to a per-frame rate cap. There is **no acceleration limit**: the speed can jump within a frame.
- Pan and tilt are capped independently, so the path is not straight in (φ, θ).
- The cap depends on the music (through `move`).
- The tilt error is not wrapped; the pan error is.

**Moments** (ClubRave.slew = RaveMoments.slew, RaveMoments.luau 229-240; ClubRig 617-623). While RaveRig sets
`bus.accel` (RaveRig 330: `speed = C.MomentSpeed`, `accel = rad(C.MomentAccel)`, only during a moment's lead, body and
ease):
- Each axis does `dp, vel = slew(wrap(phiT − phi0), vel, panSpeed*cones.speed, accel, dt)`. The pan's maxRate is
  rad(360) = 6.283185 rad/s, the tilt's rad(270) = 4.712389 rad/s, and accel is rad(1800) = 31.415927 rad/s² for both.
- The eased step just computed is **overwritten** (it is dead in this branch). The slew starts from φ0 and θ0, the pose
  before the ease.
- slew's rule:
  - It aims for `want = sign(err) * min(maxRate, √(2*accel*|err|), |err|/dt)`, the speed that can still stop on target.
  - It moves `vel` toward `want` by at most `accel*dt` and takes `step = vel*dt`.
  - A step that reaches or passes the target lands on it exactly.
  - The result is a trapezoid-like bang-bang with a stopping profile: it is rate- and acceleration-limited, with no jerk
    limit and no quintic.
- Outside moments `panVel` and `tiltVel` are still recorded as `Δ/dt` (622-623), so a moment starts from the head's own
  speed.
- `calmCap` is not applied in the slew branch. This is moot because moments never run at Normal, which reduce motion
  forces (RaveMoments.luau 26; ClubRave.level).

### 3. The mounts, offline

**Builder and order.**
- `Build/init.luau` `clubRig` (3606-) calls `Club.halo(rig, rings, D.HALO_Z, zC)` (3661) with two rings (3656-3660):
  - outer: `Plan.HALO_OUTER` {195,170,15,30} with heads `Plan.HALO_OUTER_HEADS` {0,90,180,270} and floods
    `Kit.Detail.HALO_FLOODS` {22.5,157.5,202.5,337.5};
  - inner: `Plan.HALO_INNER` {195,170,8,8} with heads `HALO_INNER_HEADS` {45,135,225,315}.
- `Club.halo` (Club.luau 401-476) numbers `Head_N` through the rings' heads in order, then every ring's floods.
  That gives **12 heads**: Head_1-4 outer, Head_5-8 inner, Head_9-12 floods.
- Each head is placed with `x, y, yaw = Club.oval(o, rad(deg))`: `x = cx + rx cos`, `y = cy + ry sin`, and yaw the
  tangent's plan yaw (Club.luau 291-293).
- The mount is `ringMount` (275-286).

**IDs.**
- ClubRig identifies a head by the digits in its model name (ClubRig 158) and sorts by them. They are positional: a
  reorder of a Plan or Kit angle list renumbers the heads, so a stable ID needs the ring and angle (for example
  `outer:0`, `flood:22.5`) or a frozen table.
- The floods leave ClubRig's list while `RaveCone_Enabled` is off (ClubRig 188-195; `RaveCone_Floods =
  #HALO_FLOODS`, Kit.luau 7102). That changes `#heads`, and with it each head's scan phase `TURN*(i−1)/#heads`
  (ClubRig 590).

**VIP heads.** The 2 (HEAD_VIP_HEADS) ring heads nearest the VIP ledge's middle, never floods (init.luau 3699-3722).
They are **Head_4** (outer 270°) and **Head_7** (inner 225°). Their `VipLo` and `VipHi` come from `vipReach` with range
60*0.9 = 54 (init.luau 3528-3551).

**Heights.**
- `HALO_Z = CLUB_RIG_MIN_Z + HEAD_HANG + HALO_LIFT = 13.509358711` (Kit.luau 2333-2346).
- `zY = −(CLAMP_T + HANG_BOLT_L + HEAD_BASE_H + HEAD_BEARING_H) = −0.73`.
- `zAxis = zY − HEAD_YOKE_T − HEAD_ARM_H + HEAD_ARM_W/2 = −1.63`.
- So the pan pivot is at Y = 12.779358711 and the tilt axis at Y = 11.879358711. The second equals
  `CLUB_RIG_MIN_Z + HALO_LIFT + HEAD_SWING` exactly, with HEAD_SWING = 0.779358711.

**Boxes.**
- `pitMin` = (179, −2, −203) and `pitMax` = (211, −2, −137): `Plan.DANCE` inset by `DANCE_STEP`, at
  `Z_LOWER − PIT_DEPTH`.
- `vipMin` = (166, 1, −126) and `vipMax` = (206, 1, −82): `Plan.VIP_LEDGE` at `Z_LOWER + VIP_RISE`.
- See init.luau 3691-3697.

Every rotation is pure yaw, so a manifest row can carry (position, yaw°) for each pivot instead of a CFrame:

| ID | ring, deg | plan (x, y) | yaw° | pan pivot (world) | tilt axis = aim origin (world) | VipLo .. VipHi |
|---|---|---|---|---|---|---|
| Head_1 | outer 0 | 210, 170 | 90 | (210, 12.779359, −170) | (210, 11.879359, −170) | |
| Head_2 | outer 90 | 195, 200 | 180 | (195, 12.779359, −200) | (195, 11.879359, −200) | |
| Head_3 | outer 180 | 180, 170 | −90 | (180, 12.779359, −170) | (180, 11.879359, −170) | |
| Head_4 | outer 270 | 195, 140 | 0 (−3.7e−16) | (195, 12.779359, −140) | (195, 11.879359, −140) | (166, 1, −126) .. (206, 1, −95.766081) |
| Head_5 | inner 45 | 200.656854, 175.656854 | 135 | (200.656854, 12.779359, −175.656854) | (…, 11.879359, …) | |
| Head_6 | inner 135 | 189.343146, 175.656854 | −135 | (189.343146, 12.779359, −175.656854) | (…, 11.879359, …) | |
| Head_7 | inner 225 | 189.343146, 164.343146 | −45 | (189.343146, 12.779359, −164.343146) | (…, 11.879359, …) | (166, 1, −126) .. (206, 1, −116.880138) |
| Head_8 | inner 315 | 200.656854, 164.343146 | 45 | (200.656854, 12.779359, −164.343146) | (…, 11.879359, …) | |
| Head_9 | flood 22.5 | 208.858193, 181.480503 | 101.700920 | (208.858193, 12.779359, −181.480503) | (…, 11.879359, …) | |
| Head_10 | flood 157.5 | 181.141807, 181.480503 | −101.700920 | (181.141807, 12.779359, −181.480503) | (…, 11.879359, …) | |
| Head_11 | flood 202.5 | 181.141807, 158.519497 | −78.299080 | (181.141807, 12.779359, −158.519497) | (…, 11.879359, …) | |
| Head_12 | flood 337.5 | 208.858193, 158.519497 | 78.299080 | (208.858193, 12.779359, −158.519497) | (…, 11.879359, …) | |

(The tilt-axis world point is (plan x, 11.879359, −plan y).)

**Offline from Plan and Kit alone: yes.**
- `Plan.luau` is pure data: it contains no Vector3, CFrame or Enum.
- Kit loads offline through `studio/gates/kit_source.py` (`kit_chunk`) under the Roblox stand-ins the tests already
  use (`studio/club/tests/rave.sh` and `rave.luau` 2038).
- The manifest needs only plain numbers and the formulas above: `Kit.world`, `Kit.yaw`, `Club.oval`, the hang stack
  and `vipReach`. `vipReach` uses only Vector3 arithmetic, so the manifest should port it or call it, not copy its
  output.

The values needed:
- **Plan:**
  - HALO_OUTER, HALO_OUTER_HEADS, HALO_INNER, HALO_INNER_HEADS;
  - CLUB_RIG_MIN_Z;
  - DANCE, DANCE_STEP, PIT_DEPTH, Z_LOWER;
  - VIP_LEDGE, VIP_RISE.
- **Kit:**
  - Kit.Y0;
  - Detail: HALO_FLOODS, CLAMP_T, HANG_BOLT_L, HEAD_BASE_H, HEAD_BEARING_H, HEAD_YOKE_T, HEAD_ARM_H, HEAD_ARM_W, and
    HEAD_SWING and HALO_LIFT (or HALO_Z directly);
  - Detail: HEAD_TILT_MAX, HEAD_PAN_SPEED, HEAD_TILT_SPEED, HEAD_SPEED_MIN, HEAD_EASE, HEAD_VIP_HEADS, HEAD_VIP_REACH;
  - Light.ClubHead.Range;
  - ClubLife.Rave.Cones: MomentPanSpeed, MomentTiltSpeed, MomentAccel, CalmSpeed.
- **For the beam and lens offset, if wanted:** HEAD_BODY_H, HEAD_SNOUT_H, HEAD_LENS_T and BEAM_HEAD_CLEAR.

### 4. Golden cases

The inverse is computed as ClubRig computes it: range clamp, then `VectorToObjectSpace`, `atan2`, the tiltMax clamp
and the mirror. The forward check is the pose chain applied to the lens's +X. Angles are in radians, with degrees in
brackets.

| # | head | target (world) | vip | current (φ, θ) | → φ | → θ | mirror | clamp | forward beam (world) | ‖beam − unit(target' − origin)‖ |
|---|---|---|---|---|---|---|---|---|---|---|
| A | Head_1 | (195, −2, −170) pit centre | no | (0, 0) | 0 | 0.824182935 (47.222204°) | no | none | (−0.733993, −0.679157, 0) | 6e−17 |
| B | Head_1 | same | no | (π, 0) | −3.141592654 (−180°) | −0.824182935 | yes | none | (−0.733993, −0.679157, 0) | 1e−16 |
| C | Head_1 | (210, −2, −170) directly below | no | (0, 0) | 0 in doubles (raw −π, mirrored); **unconstrained** | 0 | yes | none | (0, −1, 0) | 6e−17 |
| D1 | Head_1 | (208, −2, −170), 2 studs −X of below | no | (0, 0) | 0 | 0.143113742 (8.199813°) | no | none | (−0.142626, −0.989777, 0) | 1e−16 |
| D2 | Head_1 | (212, −2, −170), 2 studs +X | no | D1's (0, 0.143113742) | 0 | −0.143113742 | yes | none | (0.142626, −0.989777, 0) | 1e−16 |
| E | Head_1 | (280, −2, −170), past HeadRange | no | (0, 0) | 0 (±1e−16) | −1.337359344 (−76.625046°) | yes | **range**: target' = (268.372625, −2, −170) | (0.972877, −0.231323, 0) | 6e−17 (to target') |
| F | Head_4 | (215, 11.879359, −140), level, 20 studs +X | no | (0, 0) | −1.570796327 (−90°) | 1.483529864 (85°) | no | **tiltMax** (raw 90°) | (0.996195, −0.087156, 0) | 8.724e−02 (= 2 sin 2.5°: misses) |
| G | Head_4 | (186, 1, −110.883041), its VIP box middle | yes | (0, 0) | −0.299782734 (−17.176285°) | −1.227917605 (−70.354496°) | yes | none | (−0.278123, −0.336200, 0.899788) | 8e−16 |
| H | Head_5 (yaw 135) | (179, −2, −203), pit corner pitMin | no | (0, 0) | 1.455266321 (83.380618°) | −1.192094007 (−68.301955°) | yes | none | (−0.576890, −0.369715, −0.728360) | 4e−16 |

Origins are the tilt axes from the manifest; Head_1's is (210, 11.879359, −170) and Head_4's (195, 11.879359, −140).

Notes on the cases:
- For C, assert only θ = 0 and the down beam.
- D1 → D2 is the "never whips the yoke" behaviour: the pan holds and the tilt passes through zero. D2 from (0, 0)
  gives the same result here.
- E's reachFlat is √(60² − 13.879359²) = 58.372625.

**Speed-cap step** (ClubRig 579, 611, 615-616), towards case A's (0, 0.824182935) from (0, 0):

| dt | speed | ease | vp | vt | → (φ, θ) | limited by |
|---|---|---|---|---|---|---|
| 1/60 | 1 | 0.064493015 | 0.034906585 | 0.026179939 | (0, 0.026179939) | tilt cap |
| 1/60 | 0.3 (SpeedMin) | 0.064493015 | 0.010471976 | 0.007853982 | (0, 0.007853982) | tilt cap |
| 0.5 | 1 | 0.864664717 | 1.047197551 | 0.785398163 | (0, 0.712641904) | ease |

Across the wrap, from (3.0, 0.2) towards (−3.0, 0.25) with dt 1/60 and speed 1, the step goes to
(3.018263474, 0.203224651): the pan goes +0.283 rad the short way through π.

**ClubRave.slew step** (RaveMoments.luau 229-240), with accel = 31.415926536 rad/s² and dt = 1/60:

| err | vel | maxRate | → step | → vel | branch |
|---|---|---|---|---|---|
| 1.0 | 0 | 6.283185307 (pan) | 0.008726646 | 0.523598776 | accel-limited start |
| 1.0 | 3.0 | 6.283185307 | 0.058726646 | 3.523598776 | accelerating |
| 0.01 | 1.0 | 6.283185307 | 0.010000000 | 0.600000000 | lands exactly (`|step| ≥ |err|`) |
| −0.5 | 0 | 4.712388980 (tilt) | −0.008726646 | −0.523598776 | accel-limited, negative |

## Item 13: the heads through the show core (brief 41 item 13)

- **The flag.** `Kit.ClubLife.Show.Heads`, read once when RaveRig starts. Off, the heads run today's code. On,
  RaveRig's cones part (`studio/club/client/RaveRigCones.luau`) builds the show core for the heads.
- **RaveShow** (`studio/club/client/RaveShow.luau`) is RaveRig's EclipseShow adapter. On each frame outside a special
  moment and its ease, it fills the heads' aims, levels and speed share on the bus from the core's BASELINE. The
  BASELINE light is the levels and white RaveRig has just put on the bus. At start, every Show/TrackData track's show
  compiles, one a frame, off the frame handler. The pars, the shaft, the cone opening, the lasers, the halo, the
  flashes, the DJ front light, the rave's levels and the handshake with ClubRig stay RaveRig's.
- **RaveHeadCues** (`studio/club/client/RaveHeadCues.luau`) is the heads' own State, run on the logged track's cue
  list (`RaveShow.cuesOf`). It gives the heads their sections, levels and moments. A track with no list keeps the
  Kit cue map, and so does every other fixture.
- **The fallback rule.** RaveRig keeps its own cone maths for any frame where the core returns a reason, or where the
  club set has no track. It warns once per reason and track.
- **Moments stay today's.** A special moment and its ease (its aim, speed, acceleration and blend) are still
  RaveRig's own. The core's intents take over again once the ease ends.
- **The shadow run** (`EclipseShadow.client.luau`) stands down while the flag is on: the heads then run on the core
  itself.

## Item 14: ORBIT and HAMMER on the heads (brief 41 item 14)

- **The scenes.** `Kit.ClubLife.Show.Scenes` lists all 17 of the catalogue's scenes, Baseline first: Baseline, Rest,
  Nocturne, Orbit, Tidal, Hypnosis, Machine, Hammer, Fracture, Convergence, Void, Bloom, Ignition, Supernova,
  Afterglow, Counterpoint and Finale. The core's planner (Show/ScenePlan) picks one per 32-beat phrase of each track's
  logged analysis, fixed per track (I05). Every scene but Baseline plays its `Kit.ClubLife.Show.Specs` row (the
  catalogue's heads row with ECLIPSE's knobs and the family's extras), and each cue boundary blends over
  `TransitionBeats` (half a bar). `EclipseShow` maps any `ShowNames.SceneId` field name, so a new scene plugs in with
  its Kit values alone.
- **The values** (`Kit.ClubLife.Show`), against docs/12:
  - ORBIT: one circle every 32 beats (`Orbit.PeriodBeats`), 0.6 of the pit's half size, breathing 0.3 to 0.5 over 16
    beats. As docs/12.
  - HAMMER: an 8-beat hold (`Hammer.HoldBeats`), a fan 0.8 of the pit's half size, paired pulses every beat, 0.22 of
    a beat wide, 0.12 to 0.95, mirror pairs across the pit's middle line along its length. As docs/12.
  - Both use white and the room's own colour as BASELINE does (an ORBIT or HAMMER intent has no colour, so each head
    keeps the white or accent RaveRig gives it). No colour changes.
  - Fits: every scene's Energy and Fluidity are the catalogue's feature centres and Rare its rarity, as
    `studio/club/tests/show/scenerules.luau`'s `FITS` table has them (answer 25): Orbit 0.4 and 0.95, Hammer 0.9 and
    0.12, Bloom 0.92 and 0.85, Supernova the one rare scene; Baseline sits mid on both (0.5). Drop phrases are
    rescaled per track onto the drop set's Energy range (Show/SceneRules, answer 24), so each track's hardest
    remaining drops take HAMMER on a hard-set track (`Kit.Sound.Party.Eclipse`) and BLOOM on a club-set one, whatever
    the track's own level. Breaks and the other phrases read the phrase's absolute energy (answer 25): most breaks go
    to NOCTURNE, and REST or VOID play only in the quietest, so REST stays rare. `Planner.PresetRevision` is 3. The
    planner's MaxRepeat 2 and RepetitionPenalty 0.15 stay the archive's.
  - A track with no logged analysis (the interim one) plays BASELINE alone: its energy isn't measured (I08).
- **The flash cap.** HAMMER's pulse subdivision is slowed by `Comfort.subdivision` so the pair never flashes faster
  than the policy's `flashMaxRate` (RaveRig passes the rig's own fastest rate; `FLASH_MAX_RATE` is 3/s). Under reduce
  motion HAMMER holds at its floor and every head moves at `CalmShare` of the caps at most.
- **Moments stay today's.** A special moment and its ease are RaveRig's own; the core takes over again after.
- **The bus.** In any phrase but BASELINE, with a speed and with reduce motion off, RaveShow sets `bus.accel` to
  `rad(Kit.ClubLife.Rave.Cones.MomentAccel)`, so ClubRig slews with an acceleration limit as in a moment, at
  `bus.speed = intent speed * MomentSpeed`. Under reduce motion `bus.accel` stays nil: ClubRig's slew branch skips its
  calm cap, so only its ease branch keeps today's reduce-motion cap.
- **The aim point.** RaveShow writes the point where each beam meets its target floor: the pit's floor, or for a VIP
  head under BASELINE the pit's floor blended to its ledge zone's floor by the scan's alternate weight (its ledge
  floor through its ledge half). That is the core's own target, within Range of the head, so ClubRig's HeadRange floor
  approach never moves it. A beam that meets no floor within Throw keeps the Throw point, counted
  (`show.fallbacks()`) and warned once per head; the tests see none on any track.
- **The forced scene** (item 16, for the look round): the player attribute `Kit.ClubLife.Show.ForceScene`
  ("ShowScene") set to a SceneId runs that scene alone on every track, within the limits and the comfort filter. The
  adapter compiles one Show per (track, scene) with that scene as its only scene (no plan), on its first forced frame.
  RaveShow reads it through `deps.forced`, a reader RaveRigCones' `startHeads` passes (the LocalPlayer's attribute);
  until it does, the attribute has no effect.
- **Known edges.** A track's last phrase is clipped at its last beat, often to a second or two at energy near 0, and
  the planner gives it ORBIT on most tracks: a short ORBIT at a track's end. EclipseDarkMatter and EclipseHardstyle
  have no full ORBIT phrase (no phrase near the breaks' energy; their quietest full phrases are 0.37 and 0.41). Answer
  12's section-and-set rule (b2's ScenePlan) replaces this energy fit.

### The plan per track

`python3 docs/detail-notes/show-control/tools/scene_plan.py` prints, for every ECLIPSE track, each score cue as
`start s - end s  phrase n  scene  energy e` from the ShowConfig the game builds (Kit and Show/TrackData), then each
scene's count. Its output on this commit:

```
MusicEclipse (227.84 s, 16 cues)
     0.05 s -    2.05 s  phrase lead  baseline  energy 0.48
     2.05 s -   18.05 s  phrase 1     baseline  energy 0.45
    18.05 s -   34.05 s  phrase 2     baseline  energy 0.43
    34.05 s -   50.05 s  phrase 3     hammer    energy 0.53
    50.05 s -   66.05 s  phrase 4     baseline  energy 0.50
    66.05 s -   82.05 s  phrase 5     hammer    energy 0.53
    82.05 s -   98.05 s  phrase 6     baseline  energy 0.45
    98.05 s -  114.05 s  phrase 7     hammer    energy 0.53
   114.05 s -  130.05 s  phrase 8     baseline  energy 0.43
   130.05 s -  146.05 s  phrase 9     orbit     energy 0.23
   146.05 s -  162.05 s  phrase 10    baseline  energy 0.24
   162.05 s -  178.05 s  phrase 11    hammer    energy 0.53
   178.05 s -  194.05 s  phrase 12    baseline  energy 0.48
   194.05 s -  210.05 s  phrase 13    hammer    energy 0.51
   210.05 s -  226.05 s  phrase 14    baseline  energy 0.43
   226.05 s -  227.55 s  phrase 15    orbit     energy 0.00
  count: baseline 9, orbit 2, hammer 5
EclipseDarkTechno (367.64 s, 25 cues)
     0.49 s -    1.96 s  phrase lead  baseline  energy 0.48
     1.96 s -   17.70 s  phrase 1     baseline  energy 0.44
    17.70 s -   33.44 s  phrase 2     hammer    energy 0.45
    33.44 s -   49.18 s  phrase 3     baseline  energy 0.41
    49.18 s -   64.92 s  phrase 4     hammer    energy 0.51
    64.92 s -   80.66 s  phrase 5     baseline  energy 0.44
    80.66 s -   96.40 s  phrase 6     hammer    energy 0.50
    96.40 s -  112.14 s  phrase 7     baseline  energy 0.42
   112.14 s -  127.88 s  phrase 8     hammer    energy 0.50
   127.88 s -  143.62 s  phrase 9     baseline  energy 0.32
   143.62 s -  159.36 s  phrase 10    hammer    energy 0.49
   159.36 s -  175.09 s  phrase 11    baseline  energy 0.35
   175.09 s -  190.83 s  phrase 12    orbit     energy 0.31
   190.83 s -  206.57 s  phrase 13    baseline  energy 0.25
   206.57 s -  222.31 s  phrase 14    orbit     energy 0.23
   222.31 s -  238.05 s  phrase 15    baseline  energy 0.25
   238.05 s -  253.79 s  phrase 16    hammer    energy 0.54
   253.79 s -  269.53 s  phrase 17    baseline  energy 0.47
   269.53 s -  285.27 s  phrase 18    hammer    energy 0.53
   285.27 s -  301.01 s  phrase 19    baseline  energy 0.42
   301.01 s -  316.75 s  phrase 20    hammer    energy 0.53
   316.75 s -  332.49 s  phrase 21    baseline  energy 0.43
   332.49 s -  348.23 s  phrase 22    hammer    energy 0.55
   348.23 s -  363.97 s  phrase 23    baseline  energy 0.45
   363.97 s -  367.41 s  phrase 24    orbit     energy 0.00
  count: baseline 13, orbit 3, hammer 9
EclipseDarkHouse (304.39 s, 21 cues)
     0.10 s -    4.04 s  phrase lead  baseline  energy 0.23
     4.04 s -   19.78 s  phrase 1     orbit     energy 0.29
    19.78 s -   35.52 s  phrase 2     baseline  energy 0.37
    35.52 s -   51.26 s  phrase 3     hammer    energy 0.55
    51.26 s -   67.00 s  phrase 4     baseline  energy 0.43
    67.00 s -   82.74 s  phrase 5     hammer    energy 0.53
    82.74 s -   98.49 s  phrase 6     baseline  energy 0.45
    98.49 s -  114.23 s  phrase 7     hammer    energy 0.51
   114.23 s -  129.97 s  phrase 8     baseline  energy 0.39
   129.97 s -  145.71 s  phrase 9     hammer    energy 0.51
   145.71 s -  161.45 s  phrase 10    baseline  energy 0.33
   161.45 s -  177.19 s  phrase 11    orbit     energy 0.24
   177.19 s -  192.93 s  phrase 12    baseline  energy 0.24
   192.93 s -  208.67 s  phrase 13    hammer    energy 0.46
   208.67 s -  224.41 s  phrase 14    baseline  energy 0.37
   224.41 s -  240.15 s  phrase 15    hammer    energy 0.49
   240.15 s -  255.89 s  phrase 16    baseline  energy 0.38
   255.89 s -  271.63 s  phrase 17    hammer    energy 0.50
   271.63 s -  287.37 s  phrase 18    baseline  energy 0.37
   287.37 s -  303.12 s  phrase 19    baseline  energy 0.39
   303.12 s -  304.10 s  phrase 20    orbit     energy 0.00
  count: baseline 11, orbit 3, hammer 7
EclipseTechnoPulse (300.32 s, 21 cues)
     0.02 s -   11.45 s  phrase lead  baseline  energy 0.44
    11.45 s -   26.69 s  phrase 1     baseline  energy 0.41
    26.69 s -   41.91 s  phrase 2     hammer    energy 0.48
    41.91 s -   57.11 s  phrase 3     baseline  energy 0.40
    57.11 s -   72.30 s  phrase 4     baseline  energy 0.44
    72.30 s -   87.49 s  phrase 5     orbit     energy 0.17
    87.49 s -  102.68 s  phrase 6     baseline  energy 0.39
   102.68 s -  117.87 s  phrase 7     hammer    energy 0.50
   117.87 s -  133.06 s  phrase 8     baseline  energy 0.48
   133.06 s -  148.23 s  phrase 9     orbit     energy 0.26
   148.23 s -  163.38 s  phrase 10    baseline  energy 0.42
   163.38 s -  178.52 s  phrase 11    hammer    energy 0.49
   178.52 s -  193.65 s  phrase 12    baseline  energy 0.49
   193.65 s -  208.75 s  phrase 13    hammer    energy 0.48
   208.75 s -  223.85 s  phrase 14    baseline  energy 0.51
   223.85 s -  238.90 s  phrase 15    orbit     energy 0.32
   238.90 s -  253.96 s  phrase 16    baseline  energy 0.45
   253.96 s -  269.02 s  phrase 17    baseline  energy 0.50
   269.02 s -  284.08 s  phrase 18    hammer    energy 0.51
   284.08 s -  299.13 s  phrase 19    baseline  energy 0.44
   299.13 s -  300.07 s  phrase 20    orbit     energy 0.00
  count: baseline 12, orbit 4, hammer 5
EclipseMinimalTechno (219.87 s, 16 cues)
     0.01 s -    7.56 s  phrase lead  baseline  energy 0.41
     7.56 s -   22.68 s  phrase 1     baseline  energy 0.41
    22.68 s -   37.79 s  phrase 2     baseline  energy 0.42
    37.79 s -   52.88 s  phrase 3     hammer    energy 0.56
    52.88 s -   67.96 s  phrase 4     baseline  energy 0.45
    67.96 s -   83.02 s  phrase 5     hammer    energy 0.51
    83.02 s -   98.08 s  phrase 6     baseline  energy 0.36
    98.08 s -  113.13 s  phrase 7     hammer    energy 0.45
   113.13 s -  128.17 s  phrase 8     baseline  energy 0.48
   128.17 s -  143.19 s  phrase 9     orbit     energy 0.28
   143.19 s -  158.19 s  phrase 10    baseline  energy 0.35
   158.19 s -  173.18 s  phrase 11    hammer    energy 0.44
   173.18 s -  188.16 s  phrase 12    baseline  energy 0.41
   188.16 s -  203.14 s  phrase 13    hammer    energy 0.42
   203.14 s -  218.11 s  phrase 14    baseline  energy 0.40
   218.11 s -  219.51 s  phrase 15    orbit     energy 0.00
  count: baseline 9, orbit 2, hammer 5
EclipseIndustrialHeartbeat (303.12 s, 22 cues)
     0.10 s -   10.93 s  phrase lead  baseline  energy 0.20
    10.93 s -   25.36 s  phrase 1     baseline  energy 0.40
    25.36 s -   39.80 s  phrase 2     hammer    energy 0.46
    39.80 s -   54.23 s  phrase 3     baseline  energy 0.45
    54.23 s -   68.67 s  phrase 4     hammer    energy 0.44
    68.67 s -   83.10 s  phrase 5     baseline  energy 0.29
    83.10 s -   97.54 s  phrase 6     orbit     energy 0.30
    97.54 s -  111.97 s  phrase 7     baseline  energy 0.37
   111.97 s -  126.41 s  phrase 8     orbit     energy 0.36
   126.41 s -  140.85 s  phrase 9     baseline  energy 0.45
   140.85 s -  155.28 s  phrase 10    orbit     energy 0.35
   155.28 s -  169.72 s  phrase 11    baseline  energy 0.45
   169.72 s -  184.15 s  phrase 12    hammer    energy 0.45
   184.15 s -  198.59 s  phrase 13    baseline  energy 0.47
   198.59 s -  213.02 s  phrase 14    orbit     energy 0.30
   213.02 s -  227.46 s  phrase 15    baseline  energy 0.31
   227.46 s -  241.89 s  phrase 16    orbit     energy 0.27
   241.89 s -  256.33 s  phrase 17    baseline  energy 0.49
   256.33 s -  270.76 s  phrase 18    baseline  energy 0.48
   270.76 s -  285.20 s  phrase 19    hammer    energy 0.50
   285.20 s -  299.63 s  phrase 20    baseline  energy 0.50
   299.63 s -  302.79 s  phrase 21    orbit     energy 0.01
  count: baseline 12, orbit 6, hammer 4
EclipseGravityPulse (173.72 s, 14 cues)
     0.06 s -   13.22 s  phrase 1     orbit     energy 0.32
    13.22 s -   26.37 s  phrase 2     baseline  energy 0.40
    26.37 s -   39.51 s  phrase 3     hammer    energy 0.55
    39.51 s -   52.76 s  phrase 4     baseline  energy 0.39
    52.76 s -   66.06 s  phrase 5     hammer    energy 0.55
    66.06 s -   79.36 s  phrase 6     baseline  energy 0.53
    79.36 s -   92.68 s  phrase 7     hammer    energy 0.54
    92.68 s -  105.99 s  phrase 8     baseline  energy 0.55
   105.99 s -  119.30 s  phrase 9     hammer    energy 0.57
   119.30 s -  132.63 s  phrase 10    baseline  energy 0.45
   132.63 s -  145.98 s  phrase 11    hammer    energy 0.56
   145.98 s -  159.33 s  phrase 12    baseline  energy 0.54
   159.33 s -  172.68 s  phrase 13    hammer    energy 0.55
   172.68 s -  173.51 s  phrase 14    orbit     energy 0.15
  count: baseline 6, orbit 2, hammer 6
EclipseDarkMatter (250.00 s, 21 cues)
     0.28 s -    5.09 s  phrase lead  baseline  energy 0.12
     5.09 s -   17.89 s  phrase 1     baseline  energy 0.37
    17.89 s -   30.69 s  phrase 2     hammer    energy 0.46
    30.69 s -   43.48 s  phrase 3     baseline  energy 0.59
    43.48 s -   56.29 s  phrase 4     hammer    energy 0.56
    56.29 s -   69.09 s  phrase 5     baseline  energy 0.68
    69.09 s -   81.89 s  phrase 6     hammer    energy 0.59
    81.89 s -   94.69 s  phrase 7     baseline  energy 0.68
    94.69 s -  107.48 s  phrase 8     hammer    energy 0.52
   107.48 s -  120.29 s  phrase 9     baseline  energy 0.54
   120.29 s -  133.09 s  phrase 10    hammer    energy 0.68
   133.09 s -  145.89 s  phrase 11    baseline  energy 0.62
   145.89 s -  158.69 s  phrase 12    hammer    energy 0.63
   158.69 s -  171.49 s  phrase 13    baseline  energy 0.55
   171.49 s -  184.29 s  phrase 14    hammer    energy 0.64
   184.29 s -  197.09 s  phrase 15    baseline  energy 0.69
   197.09 s -  209.89 s  phrase 16    hammer    energy 0.66
   209.89 s -  222.69 s  phrase 17    baseline  energy 0.67
   222.69 s -  235.49 s  phrase 18    hammer    energy 0.62
   235.49 s -  248.29 s  phrase 19    baseline  energy 0.65
   248.29 s -  249.89 s  phrase 20    orbit     energy 0.08
  count: baseline 11, orbit 1, hammer 9
EclipseAcidWasteland (193.95 s, 15 cues)
     0.26 s -    3.32 s  phrase lead  baseline  energy 0.24
     3.32 s -   17.29 s  phrase 1     baseline  energy 0.26
    17.29 s -   31.27 s  phrase 2     orbit     energy 0.37
    31.27 s -   45.24 s  phrase 3     baseline  energy 0.40
    45.24 s -   59.20 s  phrase 4     orbit     energy 0.39
    59.20 s -   73.16 s  phrase 5     baseline  energy 0.40
    73.16 s -   87.12 s  phrase 6     hammer    energy 0.43
    87.12 s -  101.00 s  phrase 7     baseline  energy 0.45
   101.00 s -  114.71 s  phrase 8     orbit     energy 0.13
   114.71 s -  128.41 s  phrase 9     baseline  energy 0.29
   128.41 s -  142.17 s  phrase 10    orbit     energy 0.35
   142.17 s -  155.99 s  phrase 11    baseline  energy 0.42
   155.99 s -  169.83 s  phrase 12    baseline  energy 0.41
   169.83 s -  183.66 s  phrase 13    hammer    energy 0.45
   183.66 s -  193.60 s  phrase 14    baseline  energy 0.36
  count: baseline 9, orbit 4, hammer 2
EclipseHardstyle (127.52 s, 11 cues)
     0.38 s -    5.15 s  phrase lead  baseline  energy 0.40
     5.15 s -   17.86 s  phrase 1     baseline  energy 0.57
    17.86 s -   30.58 s  phrase 2     hammer    energy 0.58
    30.58 s -   43.30 s  phrase 3     baseline  energy 0.66
    43.30 s -   56.01 s  phrase 4     hammer    energy 0.41
    56.01 s -   68.73 s  phrase 5     baseline  energy 0.68
    68.73 s -   81.45 s  phrase 6     hammer    energy 0.67
    81.45 s -   94.16 s  phrase 7     baseline  energy 0.58
    94.16 s -  106.88 s  phrase 8     hammer    energy 0.68
   106.88 s -  119.60 s  phrase 9     baseline  energy 0.61
   119.60 s -  127.15 s  phrase 10    orbit     energy 0.00
  count: baseline 6, orbit 1, hammer 4
```

## Item 20: staff cues as leases (brief 41 item 20)

- **The rule** (RaveLevel's header, `studio/club/client/RaveLevel.luau`). With every show family switch off, a staff
  cue other than Music sends the rave to Normal, ClubRig's own show, as it always has. With any switch on, the cues
  Off and Strobe no longer do: the level stays Club, Rave or Event by the track, the event mode and the LASER SWEEP,
  and the cue is handed on as a lease (`RaveLevel.lease`). Reduce motion is Normal under every cue, switch or not.
- **The switches.** `RaveNames.SHOW_SWITCHES` lists the family switches by their field names in `Kit.ClubLife.Show`
  (Heads today). RaveRig reads them once at start (`RaveLevel.showOn`). A family that adds a switch adds its name
  there.
- **The table** (cue, reduce motion, switch → level, lease, what RaveRig asks):

  | Cue | Reduce motion | Any switch on | Level | Lease | Asks |
  |---|---|---|---|---|---|
  | none or Music | off | either | by track | none | the loop (Club), all (Rave, Event) |
  | Off | off | no | Normal | none | nothing |
  | Off | off | yes | by track | Off | the loop alone, at every level |
  | Strobe | off | no | Normal | none | nothing |
  | Strobe | off | yes | by track | Strobe | the loop (Club), all (Rave, Event) |
  | Hold or Scan | off | either | Normal | none | nothing |
  | any | on | either | Normal | none | nothing |

- **Off.** RaveRig asks the loop alone, so ClubRig keeps the lasers, dark under Off, with no beat flashes. RaveRig
  writes the halo and the corona dark in their built colours (`RaveRigLoop.dark`), puts every head's and par's level at
  0 on the bus while the core's aims go on, puffs no haze and hands the DJ front light back.
- **Strobe.** The scope follows the level. ClubRig flashes the heads and the strobes at FlashMaxRate as its own
  Strobe cue does: it reads the cue, and its flashes win over the bus's levels.
- **Hold and Scan** have no writer today, so they keep Normal, unchanged.

## Beat consumers (b4, item 20)

The club's consumers take their timing from the show's shared beat (Show/Beat over Show/TrackData) and its semantic
events (Show/Semantic) through `studio/club/client/ClubBeat.luau`: one Source per venue, on the server through
ClubLifeDeps and on each client through `ClubBeatPlace.luau`. The switches are `Kit.ClubLife.ShowBeat` (also
`Kit.ShowVenues.eclipse.Beat`), published as ReplicatedStorage.ClubLife's `ShowBeat*` attributes and read at each
use. With a switch on but no Track for the playing key, its consumer warns once per track and runs the off path.
Contract: `b4-consumers-contract.md`.

- **Camera shake** (ClubShake, ShakeMath; `ShowBeatShake`). On: the pulse is `ShakeMath.gridBeat` over the seconds
  since the last grid beat with BeatDecay's shape, the swell is the semantic stream's energy (`ClubBeat.state`), and
  the jolt and the primary DJ's drop hands-up come on each peak event the follower crosses. Off: the Rig's Beat,
  Swell and Drop from ClubRig.
- **DJs** (DjGear and DjPlan over DjPlanGrid on the clients, ClubLifeMusic's djStart and djSteer on the server;
  `ShowBeatDjs`). On: the idle chain and the crate dig take their bars from the track's beat map (`DjPlan.idleOn`,
  `digOn`), and the loops play and steer on its beats (`DanceTempo.positionAt`, `steerAt`); the mix and the drop
  actions stay on NextStart and the cue map. Off: Tempo_<key> from the cue map's first downbeat.
- **Dancers** (ClubDance and DanceCrowd for the crowd and the hype DJs' dances, DanceBounce, the players' DancePlay;
  `ShowBeatDancers`). On: DanceTempo's grid is the shared beat's downbeats (`positionAt`, `steerAt`, `dipAt` at the
  Track's bpm); a client's grid is the cue map's until its spawned setup is ready. Off: Tempo_<key> from the cue
  map's first cue.
- **Club NPCs** (ClubLifeMusic's drop signal and B2B phrases; `ShowBeatNpcs`). On: the drop signal fires once per
  peak event the server's follower crosses (`kind` drop, `peak` = `ClubBeat.isMajor`), and the B2B swaps and
  handovers fall on the analysis's phrase starts (`ClubBeat.phrases`, `B2B.swapOn`, `trackHandoversOn`). Off:
  CueClock over the cue map, and phrases of PhraseBeats from the drops and the track's tempo (`B2B.swapAt`,
  `trackHandovers`). The track changes (DjOnAir, DjMixEnd) are CueClock's either way.

**The follower's no-replay rule** (`ClubBeat.follow`, `follower:step`). Each event fires at most once, and only while
no later than its MaxLate (`ShowBeat.MaxLate`). A first step, or a new track (another key, or the same key back by
more than SeekJump), within SeekJump of the track's start fires the events from 0 to there, as CueClock fires a
start's cues. Joined further in, a seek (more than SeekJump off where the last step and the server time since put
it), or a nil track resets the follower and fires nothing, so nothing replays. Paused, nothing fires.
