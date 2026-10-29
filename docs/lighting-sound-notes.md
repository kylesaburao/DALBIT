# Lighting and sound notes (phase 5b, BA1)

Working notes for phase 5b; merged into README, DECISIONS, SESSION-LOG,
TOOLING, HANDOFF and ROADMAP at the end of the phase.

## Preconditions (2026-10-28)

- HEAD efffa4c (5a docs merge), after the brief 352f734. The only tree
  change is docs/DIRECTOR-HANDOFF.md (the director's).
- A Sonnet subagent checked the README, the 17 DalbitBuild scripts and the 3
  DalbitContext scripts: all equal their mirrors.
- Building snapshot 7613 / 600961001; context 8911 / 510345112.
- Lights today: Workspace.Dalbit has 10 (PointLight 3, SpotLight 2,
  SurfaceLight 5), 6 of them with shadows. Workspace.DalbitContext has none.

## Audio candidates (library survey, read-only, 2026-10-28)

Verified with MarketplaceService:GetProductInfo (Audio, publicly listed).
Durations and loop tags come from the store descriptions.

- (A) Partner libraries: Pro Sound Effects (PSE), APM. Preferred.
- (B) DistroKid partner music: undescribed. Each needs a listen first.

| Zone | Use | Id | Name | Source | Length |
|---|---|---|---|---|---|
| Lift lobby | hum | 9125446564 | Command Room Tone Deep Air Conditioning Hum 2 | PSE | 34.6 s |
| Hall | water | 9119647236 | Stream Small River 1 | PSE | 27.0 s |
| Hall | DJ | 125586394550795 | Deep Hotel Lobby | DistroKid | ? |
| Hall | DJ (alt) | 76317451904114 | Lofi Jazz House | DistroKid | ? |
| Dining | sizzle | 9114542867 | Fry Or Sizzle 1 | PSE | 39.8 s |
| Dining | sizzle (alt) | 9114542880 | Fry Or Sizzle 2 | PSE | 32.3 s |
| Dining | music | 1842340224 | Are You Hip? (bossa piano trio) | APM | 69 s |
| Dining | music (alt) | 1842214884 | Mellowment | APM | 92 s |
| Portal | wind | 9114057128 | Desert Wind Whistley Light Gusts 2 | PSE | 92.0 s |
| Portal | leaves | 9116248034 | Leaf Movement 3 (no birds) | PSE | 21.6 s |
| Lower HWA | music | 127155481513585 | Late Night Groove II (Deep House) | DistroKid | ? |
| Lower HWA | music (alt) | 110831173378858 | Moonlight Lounge | DistroKid | ? |
| Lower HWA | bar | 9112746607 | Bar Walla Los Angeles 1 (loop; English talk, keep low) | PSE | 36.0 s |
| Lower HWA | bar one-shot | 9125580800 | Glass Of Ice Pour | PSE | 8.4 s |
| ECLIPSE | set | 1840697773 | Club Techno | APM | ? |
| ECLIPSE | set (alt) | 132406979286759 | Modern Techno Instrumental Mix | DistroKid | ? |
| UMBRA | music | 135265275902947 | Empty Jazz Bar | DistroKid | ? |
| UMBRA | music (alt) | 92315202227466 | Blue Hour Jazz | DistroKid | ? |
| UMBRA | room tone | 9125446543 | Deep AC Hum 1, very low | PSE | 18.0 s |

- Permission: Creator Store partner audio needs no grant to the experience.
  Asset Privacy covers images, decals and meshes only.
- Load check: no read-only check works. PreloadAsync and an unparented Sound
  are unreliable. Smoke-test in the build: parent the Sound, check IsLoaded
  and TimeLength > 0, and watch Output for permission errors.
- PlaybackLoudness reads 0 on the server; the ECLIPSE strip driver must sample
  it on the client playing the sound.

## Inventory (read-only subagent, 2026-10-28; file:line in its report)

- **Light values today**: flat Kit.Detail entries (RAFT_DOWN 1.2/25, RAFT_UP
  0.5/24, SOFFIT 0.6/52, HOOD 1.5/16/100°, EMBER 0.8/7); no Kit.Light table.
  Kit.light defaults Shadows = true.
- **`lights` flag off** in Build: zoneRaft (Build.luau:716), diningTable
  (:723), the terrace grills 2–6 (:907), the lower rooms (:1312). Lit today:
  the slice's 2 tables, raft South, terrace grill 1, and the 3 soffit lines
  (10 lights, 6 with shadows).
- **Fixtures with a Glow part or carrier but no light**:
  - 34 hood GlowDiffusers plus Embers (main 26 + wing 8), 8 lower-room hoods;
  - 21 raft carrier pairs (only South is lit);
  - terrace Embers 2–6;
  - butcher display Glow;
  - glass-bar back-bar (3 Glow);
  - 5 HWA cove runs (CoveGlow facing up at z 15.25);
  - UMBRA: 10 chandelier Core Glow, 9 sconce shades, 3 banquette PanelGlow,
    back-bar (3 Glow), 18 table lamps (no glow), and the ceiling bulkhead
    with 16 coffers (no glow);
  - ECLIPSE: 9 Strips, 4 RailStrips, the DJ ConsoleLed, the service-bar LEDs
    (18 LedWhite);
  - the communal Ember trench;
  - the light shaft: Core is opaque cream Fabric inside the Glass skin.
- **No fixture at all**: the lift lobbies (a solid ceiling), the wordmarks
  (SurfaceGui LightInfluence 1), the DJ, the water channels, the standing
  tables, the lounge lamps (decor), the private-room screens (Fabric T 0.15,
  no glow behind), the cabanas, planters, loungers. Any new fixture position
  goes into render_plan.py first.
- **SeatResponse** warms a HoodLight only inside its own table model. Screens
  glowing when occupied would need a hook into another model.
- **StripMotion**: a server Script cycling chase, strobe and pulse (8 s each)
  on Transparency only; no music. PlaybackLoudness reads 0 on the server, so
  driving the strips by music needs a client Script (TaxiMotion pattern).
- **DoorSwing** (flush door, 2 bookcases): no published state. Door-dependent
  sound leak needs the state exposed (an attribute).
- **Context**: Glow uses P.Glow directly (RoomCeiling ×6 on NE-a/NE-b/own
  tower, BridgeCeiling, LanternCore, MastGlow, FinialGlow, HallCeiling, lit
  panels, taxi lights). A dimmer context glow needs a new Context.Finish
  entry (the user's yes).
- **Context literals**: dancheong_frame :747 out 2, :748 inset 14 and r 8,
  room_in 26. Many more sit in the shared helpers (junction :211–252, crown,
  mast, bridge, garden, taxi, floorLine people sizes) and LIT_MIN.
- **Greens bug**: context_plan.py:58 `greens=[522]` → `[520]`; it adds lawn,
  trees and benches on NE-a's 520 junction (traced in context.txt).

## 5b IN PROGRESS: state at hold (2026-10-28, before compaction)

**Status:**
- Orientation is done; the §5 list has NOT been sent to the director.
- No place writes, no commits in 5b so far. Tree: only docs/DIRECTOR-HANDOFF.md
  (the director's) and this file (untracked) changed. HEAD efffa4c.
- The brief is docs/prompts/07-lighting-sound.md. I (BA1) am the only builder
  and own the place, render_plan.py, the README and all modules until 5b is
  committed.
- The director's corrections to the brief:
  1. Move dancheong_frame's literals (out 2, columns inset 14, r 8,
     room_in 26) into DESIGNS, grep all of Context for literals and report.
  2. Fix the NE-a greens (522 → 520), traced in the context snapshot diff.
  3. Remeasure memory and primitives on the 8,911 ring in the Play baseline
     before any lights.
- Running at the hold: a read-only research subagent on Future-lighting light
  and shadow limits, light through Glass, PlaybackLoudness vs distance and the
  new Audio API (AudioAnalyzer), muffling and occlusion practice, and the Sky
  moon and Atmosphere colour properties. Its report arrives as a message; put
  the findings here.

**Plan, revised after an advisor review (to write into the §5 list):**
1. **Kit.Light refactor first.**
   - A Kit.Light table per fixture type (class, brightness, range, angle,
     face, shadows; colours derived from Kit.LightColor*), replacing the flat
     Kit.Detail light entries. Keep every existing light byte-identical:
     Build.slice still gives vertical-slice.txt (489 / 546628619), and an
     unparented Build.building equals building.txt except for added light
     lines.
   - Only then change values. The value changes alter the slice's 2 tables,
     terrace grill 1 and raft South, so the slice re-baselines; that is
     intended and must be traced.
   - Keep the light names (SeatResponse finds HoodLight by name).
2. **Lights into the place: a rebuild.** Use the TOOLING recipe: a fresh clone
   builds Building_Kit, the old Building moves to a ServerStorage backup, then
   swap. (The alternative is per-zone Build.zone rebuilds.) Gate: the new
   building.txt minus the old is light lines plus traced fixture changes only.
3. **Sound gate.** Extend Snapshot with a sound line (asset id, volume,
   rolloff, group, parent position) as an intended addition, or keep a
   separate sound manifest check. Decide in §5.4.
4. **The transient window** (one user confirmation, captures ONE AT A TIME,
   each saved as soon as it's taken):
   a. Play baseline before any light: memory, primitives, and RenderCPU per
      zone on the 8,911 ring (correction 3).
   b. North dining lit two ways at the phase 3 capture-07 camera: world
      (70, 30, −165) → (70, 22, −215) (SESSION-LOG line ~735).
      - A, README §9 as is: the current Kit.Detail values on the rafts and
        hoods (RAFT_DOWN 1.2/25, RAFT_UP 0.5/24, HOOD 1.5/16/100°).
      - B, contrast: raft down at a fraction or off, raft up off, the hood
        spot brighter with a tighter angle, ambient unchanged.
      - Write both value sets here before the test.
   c. Lighting before/after: haze warmth (Atmosphere Color/Decay), the moon
      (Sky MoonAngularSize or CelestialBodiesShown), and Exposure/Ambient for
      "darker overall". Record the exact before values first (inspect_instance
      on Lighting, Atmosphere and Sky; execute_luau can't read Technology),
      then restore them. This needs its own user permission: transient, not
      keeping any change.
   d. Audio smoke test: parent each candidate Sound, check IsLoaded and
      TimeLength > 0, watch Output, destroy.
   e. Optional: one channel with a grazing light and one wordmark washer.
   f. Verify in Play whether a positional club Sound's client PlaybackLoudness
      falls with distance. If it does, the strip driver needs a
      non-positional reference (or AudioAnalyzer).
5. **Music zones (DJ, lower HWA, UMBRA).** The candidates are undescribed
   DistroKid tracks, so give the user 2–3 ids each to audition in Studio;
   don't pick blind. Use PSE/APM wherever they fit (above).
6. **Shadow budget.** About 300 lights, about 90 casting shadows (hoods 42,
   raft downs 21, soffit 3, chandeliers 10, and others), to verify against
   the research. Measure RenderCPU per zone with shadows on and off as the
   lever.
7. **One context rebuild**, delegated as in 5a, with one traced snapshot diff:
   - the greens fix;
   - dancheong_frame's literals into DESIGNS;
   - a DETAIL data table in context_plan.py for the shared-helper literals
     (junction, crown, mast, bridge, garden, taxi, people sizes, LIT_MIN);
   - a dimmer context glow (a new Context.Finish entry, the user's yes)
     for RoomCeiling and the others.
8. **Rough lighting plan per zone** (to refine):
   - hood spots and embers on all 42 tables (main 26, wing 8, lower rooms 8);
   - all 21 raft pairs and terrace embers 2–6;
   - kitchen: the trough-hood underside and the butcher Glow;
   - HWA: the 5 cove runs, the back-bar, the communal trench embers;
   - UMBRA: chandeliers, sconces, panels, back-bar, table lamps;
   - ECLIPSE: white strips driven by music through a client StripMotion;
   - new fixtures (positions into render_plan.py first): lift-lobby coves,
     wordmark washers, a DJ spot, a channel grazing light, private-room
     screen glow (optionally occupancy via SeatResponse), and the light
     shaft's lantern lights;
   - DoorSwing to publish its door state as an attribute for the ECLIPSE
     sound leak (a client script muffles club audio by the listener's zone
     and the door state).

**Next steps after the resume:**
- Read the research report.
- Fill in the value sets A and B.
- Ask the user for the transient window (items 4a–4f).
- Run it, capturing one at a time.
- Then send the §5 list to the director and stop for answers.

## Resumed after compaction (2026-10-28)

**Lighting service, recorded before any test** (execute_luau, Edit):
- Lighting: Ambient (62,56,54), OutdoorAmbient (120,106,98), Brightness 2.2,
  ExposureCompensation 0, EnvironmentDiffuseScale 1, EnvironmentSpecularScale
  0.6, GlobalShadows true, ShadowSoftness 0.2, ClockTime 17.65, latitude 37.5,
  ColorShift_Top (255,206,160), ColorShift_Bottom (0,0,0), Fog 0..100000.
- Atmosphere: Density 0.35, Offset 0.2, Color (226,180,136), Decay
  (150,120,110), Glare 0.6, Haze 2.6. The haze colour is already warm, so the
  grey-teal reading comes from the default skybox (sky512 textures) behind it.
- Sky: default sky512 textures, CelestialBodiesShown true, MoonAngularSize 11,
  SunAngularSize 21, StarCount 0, SkyboxOrientation (0,0,0).
- Bloom: on, 0.5 / 24 / threshold 1.8. SunRays: on, 0.05 / 0.5.
  ColorCorrection: on, Brightness 0, Contrast 0.05, Saturation −0.1, Tint
  (255,248,240).

**North-dining test (item 4b).** Targets: Main.Dining GrillTable_{16..116}_{182,200}
(12) and GrillTable_{40..100}_229 (4), RaftLights_North1/North2 (3 carrier
pairs each). The test adds transient lights to those carriers and hood bodies
by the same faces as Furniture.hood, Furniture ember and Raft.raftLights:
- **A (README §9, the Kit values today):** raft down SurfaceLight 1.2 / 25,
  shadows; raft up 0.5 / 24, no shadows; HoodLight SpotLight 1.5 / 16 / 100°,
  shadows; EmberLight 0.8 / 7, no shadows.
- **B (contrast):** raft down 0.3 / 25, shadows; raft up off; HoodLight 3.0 /
  16 / 60°, shadows; EmberLight 1.2 / 8. Ambient unchanged.
- **C (contrast plus darker Lighting, item 4c):** B, with Lighting Ambient
  scaled to 0.6 (37,34,32) and ExposureCompensation −0.3; restored after.
- Moon candidate: Sky.MoonAngularSize 11 → 0 hides only the moon (documented;
  CelestialBodiesShown false would also hide the sun). Haze: none needed for colour; the skybox is the
  teal source (a later proposal, not tested now).

## Research findings (read-only subagent, 2026-10-28; raw docs in the session scratchpad)

Sources: create.roblox.com/docs (D), Roblox staff DevForum posts (Staff).
- **Lighting style:** Lighting.Technology is deprecated in favour of
  LightingStyle (Realistic/Soft) and PrioritizeLightingQuality (D).
- **Light caps:** no documented count. Per-pixel and shadowed lights are
  limited per frame; shadowed lights cost far more (Staff, FIB3). Range is
  capped at 60 (Staff, not in D). Cost: narrow SpotLight (<120°) <
  SurfaceLight << PointLight; surface-light shadows are limited by light size
  (Staff).
- **Quality:** the engine lowers shadow quality with the client's graphics
  level and turns shadows off below level 4 (D). So "maximum fidelity" is a
  ceiling that low-end clients won't reach.
- **Advice (D):** Shadows off where not needed; limit range and angle; disable
  lights room by room; profiler scopes computeLightingPerform, LightGridCPU,
  ShadowMapSystem.
- **Streaming:** a light under a streamed-out part doesn't exist on that client
  (D), so the context and far zones cost nothing when streamed out.
- **Glass:** parts at Transparency ≥ 0.75 stop casting shadows and pass all
  light; below 0.75 they cast a full shadow (Staff, 2024). The workaround is
  CastShadow = false on glass. To check in the build: every Glass part's
  Transparency and CastShadow (windows, the light-shaft skin, the glass bar).
- **Neon/Glow:** looks lit and blooms but lights nothing; a Light is needed (D).
- **Loudness:** Sound.PlaybackLoudness is 0 on the server; whether it includes
  roll-off is undocumented (the 4f test answers it). The new Audio API is out
  of beta (2024-09) and legacy Sound/SoundGroup are "discouraged" (D).
  AudioAnalyzer (SpectrumEnabled false) wired off an AudioPlayer reads the
  signal before distance attenuation, the same for every player; client only.
  AudioPlayer Play/Stop replicates server → client.
- **Muffling:** SoundService.AcousticSimulationEnabled (out of beta 2026-09-22)
  simulates occlusion, diffraction and reverb, new Audio API only; walls muffle
  by thickness and density; BasePart.AudioCanCollide false lets audio through.
  It can lower accuracy or switch off to hold frame rate. The manual
  alternative is AudioFilter/AudioEqualizer (new API) or a SoundGroup with an
  EqualizerSoundEffect (legacy), switched by a client script by zone and door
  state.
- **Sky:** MoonAngularSize 0 hides only the moon (D). Atmosphere.Color sets the
  haze hue; Decay only adds a gradient away from the sun when Glare > 0.

**Consequences for the plan:**
- Sound uses the new Audio API (AudioPlayer → AudioEmitter, AudioListener on
  the camera or character), not legacy Sound. The audio smoke test (4d) loads
  AudioPlayers (IsReady, TimeLength).
- The ECLIPSE leak can be real acoustic occlusion through its walls and doors
  (a closed door blocks), with no door-state script; test it in 4f. The
  fallback is a client AudioFilter switched by zone plus a DoorSwing attribute.
- The strips read an AudioAnalyzer on the club's AudioPlayer in a client
  script, which makes 4f's PlaybackLoudness-vs-distance question moot.

## Transient test window (the user's yes, 2026-10-28)

**4a. Play baseline, before any lights** (client, Scriptable camera set inside
the measuring call; Stats.RenderCPUFrameTime averaged over 2 s after 1.5 s
settle). The client has all 8,911 context parts and 7,603 Dalbit parts
(+10 lights = the snapshot's 7,613). Stats.PrimitivesCount 16,539 at every
view; Stats total memory about 4,990 MB (the Studio process, so only deltas
mean anything).

| Zone | Camera → look-at (world) | RenderCPU ms |
|---|---|---|
| hall | (68,30,−112) → (68,24,0) | 6.54 |
| north dining | (70,30,−165) → (70,22,−215) | 6.76 |
| portal north | (172,27,−196) → (172,22,−240) | 6.91 |
| lower HWA | (82,6,−100) → (84,3,−184) | 6.94 |
| ECLIPSE pit | (168,10,−210) → (196,−1,−150) | 7.16 |
| UMBRA | (160,12,−58) → (195,2,−30) | 6.57 |

Tooling: the MCP resets a Scriptable camera to Custom after every
execute_luau call ("The execute_luau changed camera type. Resetting..."), so
camera moves and measurements must happen in the same call.

**4d. Audio smoke test** (Play server, AudioPlayer per id, destroyed after):
all 19 candidates load (IsReady), no permission errors in Output. Lengths:
DJ 125586394550795 134.0 s, 76317451904114 254.7 s; dining APM 1842340224
69.5 s, 1842214884 97.6 s; lower HWA 127155481513585 216.7 s,
110831173378858 210.0 s; ECLIPSE APM 1840697773 83.1 s, DK
132406979286759 227.9 s; UMBRA 135265275902947 197.0 s, 92315202227466
204.0 s; the PSE effects as listed above.

**4f. ECLIPSE leak with acoustic simulation** (Play; emitter at the DJ
(225,8,−170), Club Techno 1840697773 looping; client AudioListener on the
camera wired to an AudioAnalyzer; a second analyzer wired straight off the
AudioPlayer normalises the track's own level; 3 s means, two rounds each,
SoundService.AcousticSimulationEnabled toggled on the client):

| Listener | off (listener/source) | on | on vs off |
|---|---|---|---|
| club floor (195,6,−170) | 0.127 | 0.21–0.26 | +5 dB (reverb) |
| vestibule (154,6,−170) | 0.053 | 0.06–0.09 | ≈ +2 dB |
| HWA outside flush door (130,6,−170) | 0.041 | 0.038 | ≈ 0 dB |
| HWA bar lounge (100,7,−119) | 0.029 | 0.008 | −11 dB |
| UMBRA (190,6,−45) | 0.029 | 0.024 | −2 dB |
| north dining (70,26,−190) | 0.025 | 0.007 | −11 dB |

- The simulation works on the client with the new Audio API and gives real
  occlusion through the floor and the HWA walls, but the closed flush door
  (Walls.FlushDoorLeaf, Concrete 0.4 thick) and the inner door
  (InnerDoorLeaf, SmoothPlastic 0.4) barely muffle: just outside the door is
  as loud as with no simulation. UMBRA is muffled only −2 dB.
- Distance alone (simulation off) drops the club to the main floor by
  −14 dB.
- So "muffled through closed doors" needs either thicker or denser door
  leaves for the simulation (a geometry change: ask) or a client AudioFilter
  (low-pass) on the club's player when the listener is outside ECLIPSE, keyed
  by zone and the door state. To decide in §5.4; a first read on the cost
  is that it ran with no visible hitch.
- Without simulation, the first runs' raw RMS (not normalised) swung with the
  track's quiet and loud passages and the reset camera; only the normalised
  table above counts.

**4b/4c. North dining, lit (Edit, transient; all removed and restored)**
Captures in docs/lighting-captures/test/, camera (70,30,−165) → (70,22,−215)
unless noted. Test lights: 18 HoodLight SpotLights on the Hood unions, 18
EmberLights, 8 raft carrier pairs (RaftLights_North1/2), the Kit faces and
values of set A/B; the user approved a transient LightingStyle Realistic test.
- **Finding 1, the lighting style.** Lighting.LightingStyle is Soft with
  PrioritizeLightingQuality true, and the place's attribute
  RBX_OriginalTechnologyOnFileLoad is 3 = ShadowMap (Technology enum: Voxel 1,
  ShadowMap 3, Future 4). Soft + PrioritizeLightingQuality = shadow maps for
  the sun, voxel lighting for local lights. DECISIONS S6 records "Future"
  (read by the user in Properties) — the place now loads as ShadowMap. Under
  Soft the hood spots make no pool at all (nd-SA, nd-SB). Under Realistic
  (= Future) the same Hood-union HoodLights throw warm pools on each grill
  (nd-RB-realistic-contrast). Realistic needs the user's yes (Lighting is
  frozen).
- **Finding 2, the capture tool.** screen_capture moves the camera only for
  the shot; the renderer keeps the local lights chosen for the editor
  camera's real position (it sat at (330,8,−120), outside), so lit captures
  showed a random subset of pools or none (tool-1 vs tool-2, same light, same
  view). Fix: set workspace.CurrentCamera.CFrame to the capture view in an
  execute_luau call, wait ~2 s, then capture. The unreliable first captures
  are kept in capture-cam-artifact/ for the record. Earlier phases' lit
  captures (slice tables, raft South) may have the same artifact.
- **Finding 3, ember leak.** EmberLight with Shadows false lights the floor
  through the table top (nd-RB: warm patches at the seat bases). With
  Shadows true (nd-RC) the light stays on the grill, the plates and the seat
  backs. Ember lights need shadows.
- **Finding 4, contrast.** nd-RB (Realistic, B) has pools but the room stays
  bright from daylight. nd-RC (Realistic, B + Ambient ×0.6 (37,34,32) +
  ExposureCompensation −0.3 + ember shadows) is the "more contrast" look:
  dark room, warm pools on grills, plates and seat backs lit.
- **Moon** (Lighting:GetMoonDirection() (0.97,−0.09,0.24): ESE, just under
  the horizon): moon-before shows a faint pale disc behind the haze;
  moon-after (MoonAngularSize 0) removes it. Camera (226,27,−60) →
  (1196,−63,180).
- **Teal:** Atmosphere.Color is warm (226,180,136); the teal comes from the
  default skybox and the facade glass (Kit.Palette.Glass (196,210,214),
  Transparency 0.75, a cool tint over every outward view). Not tested.
- **Glass and light:** Kit.Palette.Glass is at Transparency 0.75, exactly the
  documented cut-off (passes light, casts no shadow). EclipseGlass (0.5)
  casts full shadow, so no daylight through the tinted lower facade.
- **After the window:** all 18 carriers and 52 test lights destroyed;
  Dalbit lights back to 10; LightingStyle Soft, Ambient (62,56,54), Exposure
  0, MoonAngularSize 11; Play-only test folders gone with Play. Snapshots:
  building 7613 / 600961001, context 8911 / 510345112 (unchanged). The
  editor camera is left at the north-dining view (70,30,−165) (the moon
  captures used camera_position only); the place was not saved.

## §5 list as sent to the director (2026-10-28)

BA1 phase 5b §5 list: proposals, with one finding that changes decisions 1 and 4. I've stopped for answers.

Captures are in /Users/kyle/Desktop/k-bbq-roblox/docs/lighting-captures/test/. Unless noted, the camera is phase 3 capture-07: (70,30,−165) → (70,22,−215). All test writes were transient and are verified restored. Snapshots are unchanged: building 7613 / 600961001, context 8911 / 510345112. Dalbit is back to 10 lights, Lighting is back as recorded, and the place was not saved. Full record: docs/lighting-sound-notes.md.

0. THE FINDING: the place lights as ShadowMap, not Future.
- Lighting.LightingStyle is Soft with PrioritizeLightingQuality on, and the place attribute RBX_OriginalTechnologyOnFileLoad is 3. In the Technology enum, 3 is ShadowMap (Future is 4). DECISIONS S6 records "Future".
- Under Soft only the sun gets shadow maps. Local lights are voxel-lit and cast no shadows, so the 6 "shadowed" lights today cast none.
- The hood spots give no pool at all under Soft: nd-SA-soft-current.jpg, nd-SB-soft-contrast.jpg.
- Under LightingStyle Realistic (today's Future, tested transiently with the user's yes), the same Hood-union HoodLights throw warm pools on every grill: nd-RB-realistic-contrast.jpg, nd-RC-realistic-darker.jpg.
- So "more contrast" (decision 1) and "shadows wherever they look better" (decision 4) are only real choices under Realistic. That makes item 2a the first decision.

1. LIGHTING PLAN PER ZONE. This assumes Realistic. Values go in a Kit.Light table per fixture type, with colours from Kit.LightColor*; light names are kept (SeatResponse finds HoodLight).
- Grill hoods, 42 (main 26, wing 8, lower rooms 8): the HoodLight SpotLight on the Hood union, 3.0 / range 16 / 60°, shadows. It works as built under Realistic.
- Embers, 48 (the 42 tables plus terrace 1–6). With Shadows off and range 7–8 the ember lights the floor through the 0.5-stud top (warm patches at the seat bases in nd-RB). Options:
  (a) PointLight 1.2 / 8 with shadows on, as in nd-RC. This is the max-fidelity option, but it adds 48 shadowed point lights, the costliest class.
  (b) Shadows off, with Range clamped so the light can't reach the floor.
  (c) A small up-facing SpotLight with no shadows.
  Rec (b), checked by capture: the ember only needs to glow on the grill, the plates and the faces. Pick (a) if fidelity beats cost.
- Oak rafts, 21 pairs:
  - downlight 0.3 / 25 with shadows (it must cast shadows so it doesn't pass through the slab);
  - uplight off, or 0.2 to keep the slat glow.
  Rec: off.
- Portal soffit lines, 3: kept at 0.6 / 52 with shadows.
- Kitchen: a SurfaceLight under the trough hood and one in the butcher case, no shadows.
- HWA (lower):
  - 5 cove SurfaceLights facing up;
  - a 3-light glass-bar back-bar;
  - communal trench embers (2 spots, shadows).
- UMBRA:
  - 10 chandelier PointLights (shadows);
  - 9 sconce SpotLights;
  - 3 banquette panel SurfaceLights;
  - a 3-light back-bar;
  - 18 table lamps (small PointLights, shadows).
- ECLIPSE: 13 white strip SurfaceLights driven by music (4e), a DJ spot (shadows), and the service-bar LEDs.
- New fixtures, with positions going into render_plan.py first:
  - lift-lobby cove ×2;
  - wordmark washers ×2;
  - channel grazers (item 5);
  - private-room screen glow ×8 (a SurfaceLight behind each fabric screen);
  - light-shaft lantern ×2.
- Brightness zoning per README §9: the main floor is brightest (hoods 3.0), the lower floor about 0.7×, UMBRA and ECLIPSE dimmest. Final values are set per zone against captures.
- Private-room screens "glowing when occupied": options are a static glow now with occupancy in phase 6, or a SeatResponse hook now. Rec static now, because occupancy is gameplay.

2. LIGHTING SERVICE CHANGES. Each needs the user's yes. All have before/after captures except 2d.
a. LightingStyle Soft → Realistic. Before: nd-SA / nd-SB. After: nd-RB. Rec YES; decisions 1 and 4 depend on it. But I've only seen north dining under Realistic: the floor shifts grey to cream, and the sun shadows get crisp. So I propose window 2 (below), to show the hall, the portal and the lower floor under Realistic before the user decides.
b. Darker: Ambient (62,56,54) → (37,34,32), i.e. ×0.6, and ExposureCompensation 0 → −0.3. Compare nd-RB (before) with nd-RC (after). Rec YES: this is the "more contrast" look, with a dark room and warm pools on the grills.
c. Moon: Sky.MoonAngularSize 11 → 0. That hides only the moon; the sun and stars stay. It sits ESE, just under the horizon. Captures moon-before.jpg (a faint disc behind the haze) and moon-after-hidden.jpg, camera (226,27,−60) → (1196,−63,180). Rec YES.
d. The teal haze. Atmosphere.Color is already warm (226,180,136). The teal comes from the default skybox plus the facade glass tint: Kit.Palette.Glass (196,210,214) at Transparency 0.75 covers every outward view. Options:
  (i) leave it;
  (ii) a warmer Atmosphere (Color, Decay, Glare);
  (iii) a warmer Glass tint (the palette is frozen).
  Rec: test (ii) in window 2 before deciding. Untested so far.

3. COUNTS AND FRAME TIME
- Lights: about 225. Shadow-casting: about 97 with ember option (b) (hoods 42, raft downs 21, soffit 3, trench 2, chandeliers 10, lamps 18, DJ 1), or about 145 with option (a). Today: 10 lights, none casting under Soft.
- Correction 3 is done. The Play baseline (Soft, no new lights, all 8,911 context parts on the client) measured RenderCPU in ms (2 s means) of:

  | View | ms |
  |---|---|
  | hall | 6.54 |
  | north dining | 6.76 |
  | portal north | 6.91 |
  | lower HWA | 6.94 |
  | ECLIPSE pit | 7.16 |
  | UMBRA | 6.57 |

  Primitives were 16,539. Cameras are in the notes.
- Plan:
  - Take a Realistic baseline with no new lights on the same 6 views (window 2), so the style change and the added lights are measured apart.
  - Then measure per zone after each zone is lit.
  - The lever is turning shadows off by class: embers, then lamps, then raft downs.
- Caveat: RenderGPUFrameTime reads 0 in Studio, and shadowed-light cost is mostly GPU, so Studio understates it. The true measure is a published-client check (MicroProfiler / F9) by the user after the commit. Clients below quality level 4 drop shadows automatically.

4. SOUND
a. API.
  - New Audio API: AudioPlayer → AudioEmitter, with an AudioFader per category in place of SoundGroups. SoundService.DefaultListenerLocation is already Camera.
  - Legacy: Sound/SoundGroup, the brief's and README §14's wording.
  Rec NEW. The docs discourage legacy, acoustic simulation works only on the new API, and the analyzer read for the strips is stable.
b. Assets. All 19 candidates load (Play, AudioPlayer IsReady, no permission errors). They go in a Kit.Sound table with library names and reasons.
  - Ambience (PSE):
    - lobby hum 9125446564;
    - hall water 9119647236;
    - dining sizzle 9114542867 / 9114542880;
    - portal wind 9114057128 and leaves 9116248034;
    - bar walla 9112746607 (low), glass pour 9125580800;
    - UMBRA room tone 9125446543.
  - Music, to audition in Studio (DistroKid tracks are undescribed):
    - DJ: 125586394550795 "Deep Hotel Lobby" (134 s), 76317451904114 "Lofi Jazz House" (255 s);
    - dining: APM 1842340224 "Are You Hip?" (69 s), APM 1842214884 "Mellowment" (98 s);
    - lower HWA: 127155481513585 "Late Night Groove II" (217 s), 110831173378858 "Moonlight Lounge" (210 s);
    - ECLIPSE: APM 1840697773 "Club Techno" (83 s), 132406979286759 "Modern Techno Instrumental Mix" (228 s);
    - UMBRA: 135265275902947 "Empty Jazz Bar" (197 s), 92315202227466 "Blue Hour Jazz" (204 s).
c. Zoning: an emitter per zone with a distance-attenuation curve, and SoundService.AcousticSimulationEnabled on. Measured with the club playing (listener/source, normalised), the simulation adds on top of distance:
  - north dining −11 dB;
  - HWA bar lounge −11 dB;
  - UMBRA −2 dB;
  - inside the club +5 dB (reverb).
  Distance alone gives the club → main floor −14 dB.
d. The ECLIPSE door leak. Just outside the closed flush door the simulation gives ≈ 0 dB: the door leaves are 0.4 thick (Concrete / SmoothPlastic). Options:
  (i) thicker or denser door leaves (a geometry change, so the user decides);
  (ii) a client AudioFilter (low-pass) and volume drop on the club player while the listener is outside ECLIPSE, keyed by zone and a new DoorSwing "Open" attribute;
  (iii) both.
  Rec (ii), with the simulation still on for walls and floors. It doesn't depend on the simulation, whose cost is unmeasured and which can switch itself off.
e. The strips and the music. A client Script (the TaxiMotion pattern) reads an AudioAnalyzer wired off the club's AudioPlayer. That reads before distance attenuation, so every player sees the same level. It drives the strips' Transparency and their SurfaceLight brightness, with chase, strobe and pulse modulated by the level, and replaces the server StripMotion. Rec: in 5b, since it's lighting.
f. The gate. Snapshot doesn't see audio. Options:
  - extend Snapshot with audio lines (AudioPlayer asset, volume, looping; the emitter's position) as an intended, traced addition;
  - a separate manifest check.
  Rec: extend Snapshot, so there is one gate.

5. WORDMARKS, CHANNEL WATER, CONTEXT GLOW
- Wordmarks: the SurfaceGui keeps LightInfluence 1, and a hidden SpotLight washer above each plate lights it. Checked at captures 04/05.
- Channel water: the Water finish is opaque reflective dark Glass, so a light only adds a highlight. Options:
  - grazing SurfaceLights under the channel lip, lighting the channel walls and the water's reflection;
  - and/or a lighter Water colour (the palette is frozen).
  Rec: grazers first, judged by capture.
- Columns C1/C3 pale in the fog: re-check after 2a/2b. The darker exposure should take most of it.
- Context glow. A new Context.Finish entry (a dimmer glow, the user's yes) for RoomCeiling, BridgeCeiling and the others, done in ONE delegated context rebuild with one traced snapshot diff. The rebuild also covers:
  - correction 2: NE-a greens, context_plan.py:58 `greens=[522]` → `[520]`;
  - correction 1: dancheong_frame's out 2, inset 14, r 8 and room_in 26 into DESIGNS;
  - a DETAIL table in context_plan.py for the other Context literals the grep found: junction :211–252, crown, mast, bridge, garden, taxi, people sizes, and LIT_MIN :41.

6. WHAT DOESN'T WORK, AND CAVEATS
- Soft can't do pools or local shadows (item 0).
- The capture tool: screen_capture keeps the local lights chosen for the editor camera's real position. Fix: set workspace.CurrentCamera.CFrame to the view, wait about 2 s, then capture (tool-1-capture-cam-only.jpg vs tool-2-editor-cam-moved.jpg: same light, same view). Every lit capture from phases 3–4 (slice tables, raft South) is suspect, so before/after comparisons need their "before" retaken. This goes into TOOLING.
- Glass:
  - Palette.Glass is at T 0.75, exactly the documented cut-off. It passes light and casts no shadow, so sun through the facade is fine.
  - EclipseGlass (T 0.5) casts full shadow, so no daylight comes through the tinted lower facade (dark, as intended).
  - Roblox doesn't draw transparent parts behind Glass (known: the shaft core is opaque).
- Leaks: ember PointLights pass through table tops unless they cast shadows or have a short range. Raft downlights must cast shadows so they don't reach the lower floor.
- Light limits per frame aren't documented. Range is capped at 60.
- Acoustic simulation: the doors barely muffle, and it can switch itself off to hold frame rate.

WINDOW 2, proposed (transient, needs the user's yes; not run):
(a) a Realistic Play baseline with no new lights, on the 6 views;
(b) Realistic A/B/C at capture-07, captured correctly (the only Realistic A so far has the capture artifact);
(c) the hall, portal north, lower HWA and ECLIPSE under Realistic with no new lights;
(d) a warmer-haze before/after (2d);
(e) the ember range-clamp capture (1b).

DECISIONS NEEDED: 2a (Realistic, or window 2 first), 2b, 2c, 2d; ember option (a/b/c); raft uplights; screen occupancy now or phase 6; 4a API; 4d leak (i/ii/iii); 4e strips in 5b; 4f gate; the Context.Finish dim glow; the music picks after audition. My rec: run window 2, then decide 2a–2d together.

## Answers to the §5 list (relayed by the director, 2026-10-28)

1. 2a Realistic: run window 2 first; bring 2a, 2b (darker ambient/exposure) and 2d (haze) back together with window 2's captures of every zone. The user read RC as "more contrast".
2. 2c moon: KEEP it (against the rec). No Sky change.
3. Embers: shadows ON, option (a) (against the rec of (b)): PointLight 1.2 / 8 with shadows, about 145 shadow casters in all. Measure in window 2's frame-time plan and the per-zone frame times.
4. Raft uplights: off, downlight only (rec).
5. 4a: the new Audio API (rec).
6. 4d club leak: THICKER DOORS (i) (against the rec of the client filter). Heavier, thicker flush and inner door leaves so the acoustic simulation muffles the club; thickness in render_plan.py or Kit.Detail, swing and parking re-checked, clearances and walkability re-run, shell lines traced. Report the dB just outside the closed door after the change; if the simulation still can't muffle it enough, tell the director before adding anything else.
7. 4e: strips driven by the music, in 5b (rec).
8. Music: one pick per zone after audition (rec); the user reviews in Play and may swap. Picks in Kit.Sound with names and reasons.

Director's calls: 4f extend Snapshot with audio lines (one gate, traced); private-room screens a static glow now, occupancy in phase 6; the Context dim glow value proposed with before/after captures in window 2 (a new Context.Finish entry, asked then); the capture-camera fix goes in TOOLING, and "before" views are retaken where compared.

## Window 2 (approved by the user 2026-10-28; transient, restored, not saved)

(a) Play baseline under Realistic, no new lights (10 existing enabled), same 6 views and method as 4a; two rounds, RenderCPU ms:

| Zone | Soft (4a) | Realistic r1 | Realistic r2 |
|---|---|---|---|
| hall | 6.54 | 7.26 | 7.46 |
| north dining | 6.76 | 7.29 | 7.32 |
| portal north | 6.91 | 7.42 | 7.42 |
| lower HWA | 6.94 | 7.37 | 7.31 |
| ECLIPSE pit | 7.16 | 7.62 | 7.74 |
| UMBRA | 6.57 | 7.34 | 7.24 |

PrimitivesCount 16,539 (unchanged); memory about 5,210–5,225 MB. Realistic costs about +0.5–0.8 ms before any new light.

(b, c) Captures in docs/lighting-captures/w2/, editor camera moved to each view first (2–2.5 s settle). Before = today's place under Soft (10 existing lights): c-*-soft.jpg. After = Realistic, set C (Ambient (37,34,32), Exposure −0.3) with the full transient set below: c-*-RC.jpg. North dining under set B and C: b-07-north-dining-RB.jpg, b-07-north-dining-RC.jpg.
- Views (world camera → look-at): 02 hall (68,30,−112)→(68,24,0); 10 south raft (106,25.5,−100)→(127,23,−60); 13 portal north (172,27,−196)→(172,22,−240); L01 stair foot (82,6,−100)→(84,3,−184), soft only; L04 bar lounge (100,7,−104)→(119,1,−71); L05b private room (55,6,−225)→(65,4,−205); L07 ECLIPSE pit (168,10,−210)→(196,−1,−150); L20 UMBRA (160,12,−58)→(195,2,−30); 07 north dining (70,30,−165)→(70,22,−215).
- Full transient set (all named _Test5b, all shadows on), 147 lights: hood SpotLight Face Left 3.0/16/60° ×42; ember PointLight (255,156,84) 1.2/8 ×49; raft downlight SurfaceLight Bottom 0.3/25 ×21; UMBRA lamp-shade PointLight 0.8/8 ×20; chandelier PointLight 1/16 ×10 (attachment at the bottom of the bounding box); communal trench PointLight 1.2/8 ×2; plus the 3 existing portal soffits. The 7 other existing lights disabled. No hall coves/washers, bar back-bars, sconces, ECLIPSE fixtures or wordmark washers in this set.
- Reading: north dining, the south raft, the private room and UMBRA read as "more contrast" under C: dark rooms, warm pools on grills and tables, chandeliers and lamps glowing. The hall, the bar lounge and the ECLIPSE pit go near-black under C because their own fixtures (coves, washers, back-bars) aren't in this set; Realistic removes the voxel fill Soft gave them, so every zone needs its own lights in the build. The portal is daylit and changes little. Warm spill on the floor at seat fronts in north dining is the hood cone (60°) reaching past the table edge.

(e) Play frame time, Realistic C with the 147 shadowed lights, RenderCPU ms (two rounds):

| Zone | Soft, no new lights (4a) | Realistic, no new lights (a) | Realistic C, 147 shadowed r1 | r2 |
|---|---|---|---|---|
| hall | 6.54 | 7.26–7.46 | 7.73 | 7.85 |
| north dining | 6.76 | 7.29–7.32 | 8.10 | 7.38 |
| portal north | 6.91 | 7.42 | 7.81 | 7.56 |
| lower HWA | 6.94 | 7.31–7.37 | 8.24 | 8.41 |
| ECLIPSE pit | 7.16 | 7.62–7.74 | 8.50 | 8.67 |
| UMBRA | 6.57 | 7.24–7.34 | 8.22 | 8.58 |
| south raft | — | — | 8.33 | 8.69 |

Primitives 16,539; memory about 5,290–5,298 MB (+70–80 MB). Worst case 8.7 ms CPU, inside a 16.7 ms frame. Ember shadows alone (client toggle, same session, two rounds): on 8.26/8.32, 8.77/9.78, 8.31/8.39 vs off 8.19/8.12, 8.61/8.31, 8.24/8.15 ms (north dining, south raft, private room), about +0.1–0.2 ms CPU with one noisy 9.78. RenderGPUFrameTime reads 0 in Studio, so the GPU cost of shadow maps is unmeasured here; it needs a published-client check.

(d) Haze, under Realistic C. Atmosphere Color / Decay: today (226,180,136) / (150,120,110); warm1 (240,190,140) / (200,140,96); warm2 (250,180,120) / (230,140,80).
- 14 portal north out (172,25,−234)→(172,70,−1100): d-haze-14-portal-north-before.jpg (grey-teal), -warm1.jpg (olive), -warm2.jpg (amber gold; reads dusty).
- 16 west glass sun (14,27,−112)→(−890,80,108): d-haze-16-west-sun-before.jpg, -warm2.jpg (golden around the sun).
- The teal is the warm haze over the default sky seen through Palette.Glass (196,210,214); a warmer Decay is what moves it. Restored to today's values.

(f) Context glow, under Realistic C. All 847 context Neon parts at Kit.Glow (128,106,82): Lit 800, PodGlow 16, Light 16, RoomCeiling 6, HallCeiling 4, BridgeCeiling 2, MastGlow, LanternCore, FinialGlow.
- Capture 15's camera (228,27,−130)→(1000,110,−60) now frames the Jade Pagoda, not a junction room (f-glow-15-east-wing-before.jpg vs context-captures/15-east-wing.jpg); the junction ceilings no longer stand out in it.
- New view (172,25,−234)→(560,0,−600) toward NE-a/NE-b: f-glow-NE-before.jpg; f-glow-NE-dim-88-72-56.jpg (all 847 dimmed: the window panels lose their glow and read as brown paint); f-glow-NE-mid-108-90-70.jpg (barely different from today).
- RoomCeiling ×6 / BridgeCeiling ×2 positions: NE-a (490,−8/572,−600), NE-a bridges (640,−22/558,−600), NE-b (790,−8/572,−600), JunctionAbove (120,760,−120), JunctionBelow (120,−624,−120).
- Restored; context snapshot 8911 / 510345112.

(g) ECLIPSE door leak. Emitter as 4f (1840697773 at the DJ (225,8,−170)); listener/source RMS ratio, sim off / on, two rounds each.
- Geometry found: the inner door is open by design (README: "inner door (open flat against the vestibule wall)"). A ray scan of the x 161→167 plane shows an 8-wide open doorway at z −174..−166 beside the parked leaf (z −182..−174). Only the flush door (x 143.8, z −182..−174, Concrete 0.4) ever closes; its plane is fully blocked.
- Fresh Play, leaves set during Play:

| Listener | 0.4 (today) | 1.0 | 2.0 |
|---|---|---|---|
| club floor (195,6,−170) | off .130 on .291/.284 | off .131 on .284/.283 | off .131 on .280/.284 |
| vestibule (154,6,−178) | off .055 on .053/.053 | off .055/.048 on .053/.047 | off .049/.052 on .052/.054 |
| outside flush door (138,6,−178) | off .043/.044 on .030/.038 | off .043/.044 on .059/.039 | off .044 on .038/.046 |
| HWA (130,6,−170) | off .041 on .039/.038 | off .041/.038 on .046/.026 | off .037/.042 on .011/.033 |
| bar lounge (100,7,−119) | off .027/.030 on .0005/.0075 | off .029 on .008 | off .029 on .008 |

- Leaves at 2.0 and a sealed 10-stud Concrete box (1 thick, AudioCanCollide) placed in Edit before Play: outside flush door off .040/.044 on .036/.038; inside the closed box off .044/.042 on .036/.0045; vestibule unchanged; bar lounge on .008.
- Result: a thicker flush door changes nothing measurable just outside it (on/off within about −1 to −3 dB at every thickness, round-to-round noise ±2 dB). A fully sealed box gave −1.6 dB in one round and −20 dB in the other, so the simulation's transmission loss is not dependable. The bar-lounge drop (−11 dB) is distance and path, not the door.
- Restored: leaves 0.4, box and emitter destroyed; building snapshot 7613 / 600961001.

Window 2 restore: 144 test lights and 12 test attachments destroyed, 7 lights re-enabled (10 lights, all enabled), LightingStyle Soft, Ambient (62,56,54), Exposure 0, Atmosphere as recorded, context Neon at Kit.Glow. Snapshots building 7613 / 600961001 and context 8911 / 510345112, unchanged. Not saved.

(g) check, fresh Play, leaves 0.4: DoorSwing closes the flush leaf at runtime to (144.2,5,−170), yaw 180, across the opening (z −174..−166); its Edit position (143.8,5,−178) is the parked-open pose. A ray scan at y 5 hits the leaf at z −172..−168, so every (g) run above measured the door closed. Attributes: Hinge (144,0,−174), Reach 8, AutoClose 4, SwingTime 1, ClosedYaw 0, OpenYaw −180; children ProximityPrompt and DoorSwing script.
- On axis, three rounds: vestibule (150,6,−170) off .052/.052/.052 on .052/.052/.046; just outside the closed door (138,6,−170) off .041/.045/.044 on .042/.041/.042. That's 0 to −0.6 dB from the simulation.
- The docs (SoundService.AcousticSimulationEnabled, BasePart.AudioCanCollide) describe occlusion only as a per-part on/off (AudioCanCollide), with no thickness or material term, which fits the flat result. Caveat: the sealed test box had CanQuery off; if the simulation's rays honour CanQuery, the box may have leaked, which would explain −1.6 vs −20 dB between rounds.
- Edit afterwards: no stray test objects; Soft; snapshots 7613 / 600961001 and 8911 / 510345112.

## Answers to window 2 (relayed by the director, 2026-10-28)
- 2a, 2b: LightingStyle Realistic with set C, Ambient (37,34,32), ExposureCompensation −0.3. Approved frozen-Lighting changes.
- 2d: Atmosphere warm2, Color (250,180,120), Decay (230,140,80). Approved.
- Club leak: the client muffle (ii): low-pass plus volume drop on the club AudioPlayer while the listener is outside ECLIPSE, keyed to the zone and the flush door's DoorSwing state. Thicker doors withdrawn; leaves stay 0.4, no geometry change. DECISIONS records the thicker-door choice, the test, and the switch.
- Context dim glow: no change, no new Context.Finish entry.
- Standing: moon kept, ember shadows on, raft uplights off, new Audio API, music-driven strips in 5b, music picked by BA1 and reviewed by the user.
- Build zone by zone, snapshot per zone, captures one at a time with the camera moved first, frame time per zone; every zone its own fixtures (hall, bar lounge, ECLIPSE especially). Records: DECISIONS S6 correction; README §7 and §9 Lighting values. The user's published-client F9 check after the commit goes in the report.

## Build plan of record (BA1, 2026-10-28)

Stage 1, Kit.Light refactor, byte-identical. Kit.Light = { HoodLight, EmberLight, RaftDown, RaftUp, Soffit } (class, face, brightness, range, angle, shadows; colour from Kit.LightColor*). Kit.light(part, name) builds the light named by its key (SeatResponse finds HoodLight by name). The Kit.Detail light constants move into it; readers Fu:73/197, R:125/128/158. Gate A: unparented Build.slice = 489 / 546628619 and unparented Build.building = 7613 / 600961001, exactly.

Stage 2, approved values, lights everywhere. Hood 3.0/16/60°; Ember 1.2/8 shadows on; RaftDown 0.3/25; RaftUp not built (carrier part kept, so no part lines change); soffit unchanged. Every lights=false goes; if nothing passes false, the flag goes too (README §17 sentence fixed). Gate B: diff vs building.txt is light lines only, traced by the override method; the slice re-baselined, light lines only.

Stage 3, lights on the existing Glow fixtures: HWA CoveGlow, back-bars (glass bar, UMBRA, ECLIPSE service), butcher case, kitchen trough, lift-lobby ceilings, light-shaft core, trench ember, UMBRA chandeliers, sconces, banquette panels, lamps (main lounge and UMBRA), ECLIPSE Strip, RailStrip, ConsoleLed, CounterLed. Kit.LightColorLed derived from Palette.LedWhite (the ECLIPSE exception, recorded in DECISIONS). Wordmark washers, channel grazers and bar-lounge lamps hang off existing plan objects, with offsets in Kit.Detail; no render_plan.py change. Gate C: diff vs building.txt is light lines plus any new carrier parts, all traced.

Stage 4, sibling-folder rebuild (README §17.5), snapshot per system/zone/props step, swap with the user's yes, with the Lighting service values (Realistic, Ambient (37,34,32), Exposure −0.3, Atmosphere warm2) in the same question. Then captures and frame times per zone. Hall, bar lounge and ECLIPSE are judged here; any hall fixture with a new plan position is proposed to the user with captures, through render_plan.py → export_luau.py.

Stage 5, sound: a Sound system in Build.SYSTEMS (Building/Sound). Per zone AudioPlayer → AudioFader → AudioFilter → AudioEmitter; fader/filter pass-through except ECLIPSE. Kit.Sound (ids, library names, reasons, volumes). SoundService.AcousticSimulationEnabled on (a service write, in the swap question; README §14). DoorSwing publishes an Open attribute. ClubMuffle client Script writes only the ECLIPSE filter frequency and fader volume locally, keyed to Plan's ECLIPSE rectangle and the flush door's Open. Snapshot gains audio lines; Gate S: the new Snapshot reproduces the pre-sound checksum exactly, then the Sound system adds only audio and carrier lines. Music is picked by measurable criteria (length, genre and name, RMS energy); the user's Play review is the audition.

Stage 6, StripMotion becomes a client Script (RunContext Client, TaxiMotion pattern): an AudioAnalyzer off the ECLIPSE AudioPlayer drives Transparency and the strip SurfaceLights' Brightness; the server template is removed. Base brightness in Kit.Light.

Context rebuild (corrections 1–2 plus the DETAIL table; no dim glow): delegated, its own step, never concurrent with the building rebuild; Building snapshot checked unchanged before and after.

User confirmations: (1) staging the kit in a ServerStorage clone and running Gates A/B/C unparented; (2) the sibling build; (3) the swap plus Lighting and SoundService; (4) the commit after the user's save.

## Build log

- Stage 1 (Kit.Light refactor) pushed to ServerStorage.DalbitBuild_5b (a staging clone; the user's yes): Gate A passed, unparented Build.slice 489 / 546628619 and Build.building 7613 / 600961001, exactly.
- Stages 2–3 pushed (all 17 staged modules match their mirrors). Gate B/C, traced per instance (scratchpad gate_trace: every added/removed snapshot line attributed to its part name or light type):
  - Slice: 489 / 546628619 → 487 / 393438148. Hood 1.5/16/100° → 3/16/60° (2); ember 0.8/7 no shadows → 1.2/8 shadows (3); raft down 1.2 → 0.3 (1); raft up light and its RaftUplight carrier removed (2 lines).
  - Building vs live: 7613 / 600961001 → 7780 / 244378683; 196 lights, 175 shadowed. Lights added: HoodLight 42, EmberLight 48 (replacing 2 + 3), RaftDown 21 (replacing 1), Cove 5, BackBar 6, BackBarLed 3, CaseGlow 1, Trough 1, LobbyCeiling 2, Shaft 4, TrenchEmber 1, Chandelier 10, Sconce 9, Panel 3, Lamp 20, Strip 9, RailStrip 4, Led 2, WordmarkWash 2; raft up light removed. Parts: −21 RaftUplight; +2 WordmarkWash carriers; 20 LampShade and 10 chandelier Core CastShadow true → false (a light inside a shadow-casting part is boxed in). Nothing else changed.
- Build and swap done (the user's yes): Building_Kit built step by step, every system/zone/props snapshot equal to an unparented build; whole 7780 / 244378683. Old Building → ServerStorage.Building_Phase4; old kit → ServerStorage.DalbitBuild_Phase4; DalbitBuild_5b → DalbitBuild. Lighting: Realistic, Ambient (37,34,32), Exposure −0.3, Atmosphere Color (250,180,120) Decay (230,140,80). Context unchanged 8911 / 510345112. Not saved.
- Tuning by capture (docs/lighting-captures/build/): hall lit by the light-shaft lantern and daylight (02-hall-v1); north dining, UMBRA as window 2; ECLIPSE a dark club with the strips rim-lighting the pit (L07-eclipse-pit-v1). Bar lounge black at Cove 1/10/90° (the strip is 0.7 under the ceiling, so a 90° cone lights a ~1.4-wide band): Cove → 3/20/180°, plus a brass lamp on each of the 5 lounge tables (LAMP_INSET in from the NE corner; tumblers sit on the axes, the bottle in the middle) (L04-bar-lounge-v2). Lift lobby black at 0.6/14 (ceiling 14 up): LobbyCeiling → 1.5/24 (lobby-main-test-2-24 at 2/24).
- Pushed Kit and Build to the live kit; rebuilt Core, Lower/HwaCoves, Lower/BarLounge (+ props) in place. Live = fresh unparented build: 7795 / 488317634.
- Music picks (by length, library and name; the user's Play review is the audition): hall DJ 125586394550795 Deep Hotel Lobby (deep house, the hall booth); dining 1842214884 Mellowment (APM, the longer and mellower of the two); lower HWA 110831173378858 Moonlight Lounge (slower; Dalbit means moonlight); ECLIPSE 132406979286759 Modern Techno Instrumental Mix (228 s, fewest repeats); UMBRA 92315202227466 Blue Hour Jazz (dusk). Alternates: 76317451904114, 1842340224, 127155481513585, 1840697773, 135265275902947.
- Sound design: a Sound system (last in Build.SYSTEMS). One AudioPlayer per sound (AutoPlay, Looping) wired to an emitter on a hidden carrier at each of its Plan points (one player per sound keeps emitters in sync). ECLIPSE: player → AudioFader → AudioFilter (low-pass, pass-through as built) → emitter; ClubMuffle (client Script) writes the filter frequency and fader volume locally: inside ECLIPSE (lower floor, x ≥ INT_X, y ≥ PARTITION_Y, vestibule included) pass-through; outside with the flush door open, partly muffled; closed, muffled. DoorSwing publishes Open. Snapshot gains audio lines.
- Sound and strips pushed (all 18 kit scripts match their mirrors; StripMotion and ClubMuffle are Scripts with RunContext Client, disabled templates). Gate S: the new Snapshot reproduces the live building with no audio, 7795 / 488317634. Unparented test build: +118 lines, none removed (12 AudioPlayer, 27 AudioEmitter, 1 AudioFader, 1 AudioFilter, 50 Wire, 27 emitter carriers).
- Rebuild with sound and swap (the user's yes): every step equal to an unparented build; 7913 / 184063510; the lit intermediate building deleted (reproducible), ServerStorage.Building_Phase4 kept; SoundService.AcousticSimulationEnabled = true.
- Play check 1: all 12 players IsReady and IsPlaying on server and client; every zone audible (listener RMS: lobby 0.051, hall channel 0.017, hall DJ 0.110, north dining 0.031, south raft 0.038, portal 0.014, bar lounge 0.157, club 0.125, UMBRA 0.157; 0 at (68,25,−600)). Found: StreamingEnabled is on, so ClubMuffle started before the flush door streamed in (nil Door, script died) and StripMotion gathered no strips. Fix: the Strips model is ModelStreamingMode Atomic; ClubMuffle reads Door each check (Closed until it streams in). Rebuilt Sound and Lower/Eclipse (+ props); live still = fresh build 7913 / 184063510.
- Play check 2: ClubMuffle states right (club and vestibule 20000 Hz / 1.0; outside 400 Hz / 0.35; door held open → Open true → 2500 Hz / 0.8). Club leak just outside the closed flush door, on axis (138,6,−170), other players muted locally, listener/source: muffled 0.0257 and 0.0258 vs unmuffled 0.0746 → −9.2 dB plus the 400 Hz low-pass; door open 0.0601 → −1.9 dB; bar lounge: the club is inaudible either way. Strips: light 0–1, transparency 0–0.85 over 361 frames with the set playing (club source RMS 0.13). SeatResponse: GrillTable_118_62 HoodLight 255,196,140 → seated 255,176,112 → 255,196,140 after.
- Frame time, Play, Realistic C, 201 lights (180 shadowed), sound and acoustic simulation on, RenderCPU ms r1/r2: hall 7.92/7.85, north dining 7.93/7.86, portal north 7.93/7.86, lower HWA 7.93/7.88, ECLIPSE pit 7.94/7.86, UMBRA 7.87/7.88, south raft 7.87/7.86, bar lounge 7.88/7.86, private room 7.88/5.60. Primitives 16,557; memory about 5,690 MB. Against: Soft no new lights 6.5–7.2 (4,990 MB); Realistic no new lights 7.2–7.7 (about 5,210 MB). GPU unmeasured in Studio: the published-client F9 check is the user's step after the commit.
- Final captures (35, docs/lighting-captures/build/final/, a capture subagent, editor camera moved first): main floor, UMBRA and the private-room tables read as dark rooms with warm pools; HWA (stair foot, glass bar, communal grill, bar lounge, room corridor) near black apart from the fixtures.
- The user (2026-10-28): HWA → "Brighten existing fixtures" (Cove 3 → 5, BackBar 1 → 2, TrenchEmber 1.2/8 → 2/10, Lamp 0.8 → 1.2); club → "speakers throughout ... relatively equal throughout the club" (a message relayed by the capture subagent, confirmed with the user); main floor DJ → "somewhat audible in the interior section containing it - it should not fall off sharply".
- Kit.Sound.Zones gained a roll-off mode per zone. DJ: Linear 20–180. Club: 7 emitters (DJ platform, the four DANCE corners, VIP_LEDGE centre, SERVICE_BAR centre).
- Play, one sound at a time (others muted locally), listener/source: DJ at the booth 1.19, hall middle 0.90, hall lounge 0.91, south raft 0.72, hall north 0.43, north dining 0 (beyond 180; the dining music takes over). Club at 15/60: pit centre 0, near DJ +5.1, pit SW corner +5.2, north end +0.2, VIP ledge +3.8, service bar +7.4 dB; at 35/80 (client test): 0, −1.2, −2.4, −4.2, −2.5, −3.4 dB, outside the closed door −33.4, UMBRA −42.5; at 50/100 less even (to −6.2). Kit: Eclipse 35/80.
- Rebuilt whole and swapped (all steps equal to unparented), then Sound and Lower/Eclipse (+ props) rebuilt for 35/80: live = fresh build 7931 / 259199450 (7,627 parts, 201 lights, 103 audio); context 8911 / 510345112.
- UMBRA views lower-18–21 retaken after the brightening (lamps, back-bar).
- Reported for phase 5c (the user asked, through the capture subagent, for it to be documented; visual only, not measured): in UMBRA's seat clusters, neighbouring armchairs and sofas overlap at their arms and backs (lower-18 right pair; lower-19 the banquette and sofa arms into each other and the round table's edge; lower-20 lower right, a sofa runs into the armchair and table, and the rug-corner seats overlap and poke past the rug trim; lower-21 a sofa back against the armchair behind it). Seats against seats, not against tables or walls. A bounding-box overlap pass would measure it.
- Part counts at the 5b commit: Workspace.Dalbit 7,627, Workspace.DalbitContext 8,911, 16,538 in all (phase 5c's cap is 4 ×, 66,152).
