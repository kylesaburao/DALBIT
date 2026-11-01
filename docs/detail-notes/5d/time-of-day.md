# 5d: time of day and weather (proposal)

Design proposal for the time-of-day cycle and the weather in phase 5d, written offline: no Studio calls, no place reads. Every Lighting, Atmosphere, Sky or post-effect value here is a proposal for the user's yes (README §9: Lighting is frozen). The Kit.Palette and Kit.Finish entries don't change. Everything is built from parts and engine particles. Particles use only the engine's own `rbxasset://` textures, as the club haze already does (Kit.luau:878–879).

Sources: ROADMAP 5d row (docs/ROADMAP.md:47), README §9 (studio/Workspace.README.lua:595–703), §13 (755–794), §16 (879–977), §20 (1423–1482), docs/lighting-sound-notes.md, docs/DECISIONS.md (S5, S6c, S7, LS1–LS4, LS13), studio/build/Kit.luau, studio/context/Context.luau, ContextPlan.luau, context_plan.py, TaxiMotion.client.luau.

"Estimate" marks a value derived offline that must be measured in a Studio test window before it is built.

---

## 1. Today's frozen values

The Lighting service values live only in the place, not in Kit. README §9 is their written record.

### Lighting

| Property | Value | Source |
|---|---|---|
| LightingStyle | Realistic | README:687–688; DECISIONS LS1 (768), S6c (195) |
| PrioritizeLightingQuality | on | README:688 |
| ClockTime | 17.65 | README:688; DECISIONS S7 (201–202) |
| GeographicLatitude | 37.5 | README:688–689; DECISIONS S5 (193) |
| Brightness | 2.2 | README:692 |
| ExposureCompensation | −0.3 | README:692; DECISIONS LS2 (769) |
| Ambient | 37,34,32 | README:693; LS2 |
| OutdoorAmbient | 120,106,98 | README:693 |
| ColorShift_Top | 255,206,160 | README:694 |
| ColorShift_Bottom | 0,0,0 | lighting-sound-notes:204 (recorded 2026-10-28; README doesn't list it) |
| EnvironmentDiffuseScale | 1 | README:694 |
| EnvironmentSpecularScale | 0.6 | README:695 |
| GlobalShadows | on | README:695 |
| ShadowSoftness | 0.2 | lighting-sound-notes:203 |
| FogStart / FogEnd | 0 / 100000 (no fog) | lighting-sound-notes:204 |

### Atmosphere

| Property | Value | Source |
|---|---|---|
| Density | 0.35 | README:696 |
| Offset | 0.2 | README:696 |
| Color | 250,180,120 | README:696; LS4 (771) |
| Decay | 230,140,80 | README:697; LS4 |
| Glare | 0.6 | README:697 |
| Haze | 2.6 | README:697 |

### Sky

| Property | Value | Source |
|---|---|---|
| Skybox | default (sky512 textures) | README:697–698; lighting-sound-notes:208 |
| CelestialBodiesShown | true; the moon kept | README:698; LS3 (770) |
| MoonAngularSize / SunAngularSize | 11 / 21 | lighting-sound-notes:208–209 |
| StarCount | 0 | README:698 |
| SkyboxOrientation | 0,0,0 | lighting-sound-notes:209 |

### Post-effects

| Effect | Values | Source |
|---|---|---|
| Bloom | Intensity 0.5, Size 24, Threshold 1.8 | README:698–699 |
| SunRays | Intensity 0.05, Spread 0.5 | README:699 |
| ColorCorrection | Brightness 0, Contrast 0.05, Saturation −0.1, TintColor 255,248,240 | README:700–701; Brightness: lighting-sound-notes:211 |
| DepthOfField | none | README:701 |

### Measured sun and moon at the frozen values

- **Sun:** `GetSunDirection()` is world (−0.966, 0.089, 0.242). That puts it 5.1° up at bearing 255.9°, 14° south of west (context_plan.py:44–47; the script prints "sun bearing 255.9 deg, elevation 5.1 deg").
- **Moon:** `GetMoonDirection()` is (0.97, −0.09, 0.24) (lighting-sound-notes:370). That is 5.2° below the horizon at bearing about 104°, in the ESE. It mirrors the sun in world X and Y, with the same Z.
- **Neon in the context:** the context has 847 Neon parts, all at Kit.Glow 128,106,82. They are Lit 800, PodGlow 16, Light 16, RoomCeiling 6, HallCeiling 4, BridgeCeiling 2, MastGlow 1, LanternCore 1 and FinialGlow 1 (lighting-sound-notes:583). So **today's golden-hour look already has every lit window on.**

---

## 2. The day's keyframes

The day (DECISIONS 5d-26 to 5d-29): a full 24 h of ClockTime looping in 20 real minutes, continuously, with no break. The server starts it at Golden, the saved look.

### Which keyframe is today's look

**Golden (ClockTime 17.65) reproduces today's frozen Lighting, Atmosphere, Sky and post-effects exactly.**
- Every tuning decision was made at 17.65: S7 found that 17.5 "still read as afternoon blue sky" (DECISIONS:201), LS1–LS4 were judged there, and so were the 5b final captures, the haze tiers (FADE_READ/GHOST/GONE) and the sun corridor.
- The saved place keeps these values: clients change Lighting locally (§7), so edit mode, snapshots and captures stay at Golden.
- The one difference at Golden is the city's windows: only part of them are lit at 17.65, so today's full set of lit windows is reached at Blue.

### Measured, and mirrored for the dawn

**Measured in the Lighting test (latitude 37.5; DECISIONS 5d-21 to 5d-24):**
- The sun sets at ClockTime 18.000, bearing 256°, and its direct light is gone by 17.95.
- There is no directional light from about 18.0 to 19.2.
- The moon's directional light switches on at once between 19.20 and 19.23 (about 19.21), at full strength with hard shadows. The moonrise fade (below) hides that.
- The sun's disc stays drawn below the horizon, a pale disc in the west glass at Blue unless shrunk (Sky.SunAngularSize).

**Mirrored for the dawn (estimates, to confirm in the test window).** The sun's path is symmetric about noon at this latitude, so sunrise is taken as 6.000 and every dawn hour is its dusk hour mirrored, `mirror(t) = rise + set − t = 24 − t` (`Kit.Atmosphere.Sun = { rise = 6.0, set = 18.0, day = 24 }`):
- the sun rises at 6.000, bearing about 104°, and its direct light is back by 6.05 (the mirror of 17.95);
- the moon's directional light leaves at once between 4.77 and 4.80 (the mirror of 19.20 to 19.23): the moonset fade hides it;
- no directional light from about 4.8 to 6.0;
- the night's end (4.75), the pre-dawn key (5.55) and Sunrise (6.05) mirror Night, Blue and Sunset.

**The corridor and the moon** (from the dusk estimates):

**The corridor:**
- Between Golden and Sunset the sun stays between bearings about 256° and 260°, inside the clear gap. The flanking towers are WSW-mid at 222°, WNW-mid at 298° and SW at 207°, and every corridor margin is at least 245 studs (context_plan.py run, 2026-10-30).
- A 4° drift at 600–800 studs moves the sun 40–55 studs, well inside those margins.
- **So yes, the sun goes down the corridor: it sets into the gap seen from the west glass at 18.00 (measured).** After sunset the corridor no longer matters.

**The moon and the Jade Pagoda (estimate):**
- Seen from the plate centre, tower E (the Jade Pagoda, centre 790,20, 260 × 220, top 1,100) covers bearings of about 89–111°, up to about 60° of elevation. A moon at 104–110° is hidden behind it all evening from the centre and the north half of the east glass.
- From the plate's south-east corner the tower covers about 79–102°, so the moon shows there: UMBRA's east and south glass, the east wing's south end and the portal's south end.
- Q10 asks whether to steer it.

### Keyframe values

Interpolation:
- ClockTime is the single driver. Every value is interpolated between the two keys either side of the current ClockTime: numbers linearly, colours by `Color3:Lerp`, ClockTime forward through midnight.
- So a staff jump to a key gives the same look as the day passing through it.

Values that don't move (with the reason):
- **Ambient 37,34,32** stays at all keys. It sets the occluded interiors: lower HWA, UMBRA and ECLIPSE were tuned on it (LS2, LS14). They have no daylight to lose, so their look must not change with the time.
- **Bloom 0.5 / 24 / 1.8**, **ColorCorrection** (Brightness, Contrast, Saturation and Tint), **ShadowSoftness 0.2**, **EnvironmentSpecularScale 0.6**, the moon's angular size (11), **LightingStyle** and **GeographicLatitude** don't move either.

Exposure moves on the main floor and outside only. On the lower floor it stays −0.3 at every hour, blended by the camera's height across the stair (§4).

The keys round the day, from the saved look (Brightness is the directional light's strength; between the sun's and the moon's there is none, so there it only carries the ramp; † marks a dawn value, an estimate to confirm in the test window):

| Key | ClockTime | Brightness | OutdoorAmbient | Exposure (main floor) | ColorShift_Top | ColorShift_Bottom | EnvDiffuseScale | Atm Density | Atm Offset | Atm Color | Atm Decay | Atm Glare | Atm Haze | SunRays Intensity | Sky StarCount | Sky SunAngularSize |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Golden | 17.65 | 2.2 | 120,106,98 | −0.3 | 255,206,160 | 0,0,0 | 1 | 0.35 | 0.2 | 250,180,120 | 230,140,80 | 0.6 | 2.6 | 0.05 | 0 | 21 |
| Sunset | 17.95 | 2.0 | 112,94,90 | −0.25 | 255,176,120 | 20,12,8 | 0.95 | 0.36 | 0.2 | 250,168,112 | 230,116,64 | 0.9 | 2.6 | 0.10 | 0 | 21 |
| Blue | 18.45 | 0.8 | 70,80,108 | −0.1 | 150,170,215 | 36,24,14 | 0.85 | 0.38 | 0.15 | 112,124,164 | 190,110,80 | 0.3 | 2.0 | 0 | 0 | 0 |
| Night | 19.25 | 0.5 | 34,40,58 | 0 | 170,184,220 | 48,32,20 | 0.7 | 0.40 | 0.1 | 56,62,88 | 110,76,58 | 0 | 1.6 | 0 | 2000 | 0 |
| NightEnd † | 4.75 | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night | = Night |
| Dawn † | 5.55 | 0.8 | 66,78,110 | −0.1 | 150,170,215 | 28,22,18 | 0.85 | 0.38 | 0.15 | 116,126,168 | 200,130,140 | 0.3 | 2.0 | 0 | 0 | 0 |
| Sunrise † | 6.05 | 2.0 | 112,90,100 | −0.25 | 255,204,128 | 12,10,10 | 0.95 | 0.36 | 0.2 | 250,128,148 | 255,200,90 | 0.9 | 2.6 | 0.10 | 0 | 21 |
| Noon | 12.00 | 3 | 150,148,145 | −0.5 | 255,250,240 | 0,0,0 | 1 | 0.30 | 0.2 | 200,196,190 | 214,208,198 | 0 | 1.2 | 0 | 0 | 21 |

Reasons per row:
- **Golden:** today's frozen values, unchanged (see above).
- **Sunset (17.95, DECISIONS 5d-21):** the sun about 0.7° up in the corridor gap, glare and rays still showing; it sets at 18.00.
  - The light deepens toward orange: ColorShift_Top and the haze Color and Decay go redder, so the frozen warm haze (LS4) reads as the last of the sun.
  - Glare 0.9 widens the glow round the sun, since Decay only shows with Glare above 0 (lighting-sound-notes:266).
  - SunRays double so the rays reach through the gap.
  - Brightness 2.0: the sun's direct light is gone by 17.95 (measured), so it lights nothing; it only shapes the fade from Golden's.
  - Exposure starts to open; a faint warm ColorShift_Bottom starts the city glow from below.
- **Blue:** the sun is down and the sky dominates.
  - OutdoorAmbient and the haze turn blue and darker; Decay keeps a warm residue on the west horizon while Glare (0.3) still lets it show.
  - Brightness 0.8: no directional light at this hour (measured), so it lights nothing; it is the ramp toward the moon's 0.5.
  - The sun's disc has shrunk from 21 at Sunset to 0 (DECISIONS 5d-23), so no pale disc shows in the west glass. The saved SunAngularSize stays 21.
  - SunRays go to 0; Haze drops to 2.0 so the coming city lights carry further; Exposure −0.1 as eyes adapt.
- **Night:** the moon at about 14°.
  - Moonlight is cool (ColorShift_Top 170,184,220) and the sky dark navy (OutdoorAmbient 34,40,58); ColorShift_Bottom 48,32,20 is the warm city glow from below.
  - Haze 1.6 is clearer night air, so lit floors read out to the ghost tier. Density 0.40 keeps the ring's fade order. EnvironmentDiffuseScale 0.7 keeps the skybox's night colour from greying the exterior.
  - StarCount 2000 (DECISIONS 5d-24): 400 showed as a handful of dots. The stars ramp in from Blue's 0.
  - The lit windows warm toward 255,190,120 from Blue to Night (§9, the night glow).
- **NightEnd (4.75, Night mirrored):** Night's values held through midnight, just before the moonset. The stars ramp out from here to Dawn's 0.
- **Dawn (5.55, Blue mirrored):** Blue's look a shade cooler (OutdoorAmbient 66,78,110, haze 116,126,168), a pink residue on the east horizon (Decay 200,130,140), the city's glow from below fading (28,22,18); no directional light; the stars gone; the disc still hidden.
- **Sunrise (6.05, Sunset mirrored, cooler; DECISIONS 5d-28, 5d-32):** the sun about 0.7° up in the east (bearing 104°, measured). Pink and gold rather than orange, each colour at about Sunset's saturation with its hue turned cooler: a rose haze (Color 250,128,148, hue 350° at 49% against Sunset's 24° at 55%), a gold glow round the sun (Decay 255,200,90, 40° at 65% against 19° at 72%; Glare 0.9 as Sunset), the low sun's gold light (ColorShift_Top 255,204,128, 36° at 50% against 25° at 53%) and a rose sky fill (OutdoorAmbient 112,90,100, Sunset's strength and 20% saturation, 333° against 11°). Density 0.36 and Haze 2.6 stay Sunset's: at those Sunset's saturated colours read warm, and a pastel haze reads as flat grey (playtest-3.md, the sunrise capture), so the colours, not the haze, set the look. The disc back at 21; the last of the city's glow (12,10,10). The cloud deck's tint is pink at Sunset's saturation (CLOUDS Sunrise 250,172,188).
  - Judged by eye and a capture facing east (bearing 104°) from world (228, 27, −130) (playtest-3.md, Play-test 4). The Jade Pagoda stands across bearings of about 89–111° from the plate centre (§2), so the haze toward it and the sky beside it carry most of the look.
- **Noon (12.00, halfway between sunrise and sunset; DECISIONS 5d-27):** a clear high noon. Brightness 3, neutral light (ColorShift_Top 255,250,240), a brighter near-neutral sky fill (150,148,145), a thinner paler haze (Density 0.30, Haze 1.2, Color a pale warm grey 200,196,190, Decay pale 214,208,198 so nothing colours it), Glare 0, sun rays off, the main floor's exposure −0.5. Golden's values where nothing changes by day: ColorShift_Bottom 0,0,0 (no city glow), EnvironmentDiffuseScale 1, Offset 0.2.
- **The moonrise (DECISIONS 5d-22):** each client takes Lighting.Brightness to 0 across the whole measured bracket 19.20 to 19.23 and eases it (smoothstep) down to it and up from it over `Kit.Atmosphere.Moonrise.fadeS` (3) seconds of the Blue to Night pace, 0.016 h: dark from 19.20 to 19.23, full again by 19.246, before the Night key (19.25). 3 s, not more: at this pace a longer fade would reach past 19.25, and a jump to Night would land in it.
- **The moonset (the mirror, to confirm):** the same across 4.77 to 4.80, with the same fade at the NightEnd to Dawn pace (0.016 h): the moonlight fades out from 4.754.

### The real-time map

| Segment | From → to | ClockTime | Real time | Clock speed (game hours a real minute) |
|---|---|---|---|---|
| Golden hour | Golden → Sunset | 17.65 → 17.95 | 1 min 30 s | 0.2 |
| Sunset | Sunset → Blue | 17.95 → 18.45 | 1 min | 0.5 |
| Blue into night (the moonrise) | Blue → Night | 18.45 → 19.25 | 2 min 30 s | 0.32 |
| Through midnight | Night → NightEnd | 19.25 → 4.75 | 2 min | 4.75 |
| Before dawn (the moonset; the stars fade) | NightEnd → Dawn | 4.75 → 5.55 | 2 min 30 s | 0.32 |
| Sunrise | Dawn → Sunrise | 5.55 → 6.05 | 1 min 30 s | 0.33 |
| Morning | Sunrise → Noon | 6.05 → 12.00 | 4 min | 1.49 |
| Afternoon | Noon → Golden | 12.00 → 17.65 | 5 min | 1.13 |

- **Period:** 20 min. Sunset 2.5 min (Golden to Blue, lingering on golden hour), night 7 (Blue to Dawn), sunrise 1.5 (Dawn to Sunrise), day 9 (Sunrise to Golden), as DECISIONS 5d-29.
- **The server asserts** that the segments loop (each starts where the last ended), that their keys' ClockTimes go once round the day, and that the moonrise and the moonset, with their fades, each fall inside one segment.
- **Updates:** clients update every 0.1 s (`Kit.Atmosphere.Client.UpdateInterval`), so by day the sun moves under 0.04° between updates (the moon about 0.12° at midnight's pace).

---

## 3. The city's lights coming on

### What is there

- **Lit floors:** the 800 `Lit` panels sit in each tower's `<slot>_Detail` chunk models and in the own tower's `_Detail` models (Context.luau:152, 1459, 1498). Each is Neon at Kit.Glow on the glass face, from −gi to −gi + lit_t.
- **People:** the `Person` silhouettes (Hood black) stand in front of their panel, on the same floor line. They share the panel's bottom z (lz0, Context.luau:139–157).
- **Lit shares:** about 25% of floors on the near tier and the own tower, 20% on mid, none on far (ContextPlan.luau:18, 33, 48, 58).
- **Feature glows:** LanternCore (Hanji), FinialGlow (Jade), RoomCeiling ×6, BridgeCeiling ×2, HallCeiling ×4 (the conservatory ring), MastGlow, and each taxi's PodGlow and Light.
- **Streaming:** every context model is Persistent, so every client holds every one of these parts (README:1445–1448).

### Mechanism (client only)

A client script, `CityLights`, runs in the same Script as the sky client (§7).
- **Keys:** it finds `Lit` and `Person` parts by Name under `Workspace.DalbitContext` once at start. Each floor line gets a key: the tower model's name plus the part's bottom z rounded to 0.1. The key's hash, h in 0..1, is a deterministic FNV hash of the string, so every client agrees with no network traffic.
- **When each floor turns on** (values in ContextPlan.CITY, generated by context_plan.py):
  - `on_at_start` = 0.3: floors with h < 0.3 are on from Golden. That is about 7.5% of the near floors, a few offices still working.
  - The rest turn on at a ClockTime spread linearly by h over a window:
    - near tier and the own tower: 17.75 to 18.35;
    - mid tier: 17.90 to 18.45.
    - The mid towers sit deeper in the haze and read later.
  - Every lit floor is on by Blue (18.45), which is today's full set.
- **Feature glows** turn on at fixed thresholds (ContextPlan.CITY.features):

  | Feature | On at |
  |---|---|
  | LanternCore and FinialGlow | 18.10, just after sunset: the crowns light as the sun goes |
  | RoomCeiling and BridgeCeiling | 18.15 |
  | HallCeiling | 18.20 |
  | MastGlow, PodGlow and the taxi Light | always on (aviation and craft lights) |

- **What changes:** only `Transparency`, 0 (on) or 1 (off), on the panel and on its floor's `Person` parts.
  - Material and Color don't change. An off panel disappears and shows the tower's own curtain wall behind it: TowerGlass, SilverGlass or JadeGlass, whichever that tower has. So no finish is copied into the script.
  - Dimming the Neon instead was tested in 5b: it "turned the windows to brown paint" (LS13, DECISIONS:780; context-notes:47).
- **At dawn (DECISIONS 5d-28):** each floor line and feature goes off again at its on-hour's mirror (`rise + set − at`, so 5.55 to 6.25 for the floors and 5.80 to 5.90 for the features), the reverse of the dusk wake: the last on are the first off, down to the 30% lit all day.
- **Writes:** the script writes only when a key crosses its threshold, about 750 writes at dusk and as many at dawn.
- **Staff override:** a jump to a keyframe resets every key to that ClockTime's state at once.

### Why the context snapshot stays stable

- The writes happen on each client and never on the server, so nothing replicates. The server's parts keep Transparency 0, so `Workspace.DalbitContext` stays 8930 / 717132973.
- No attributes or tags are added. The parts are found by Name, as TaxiMotion finds the craft by attribute (TaxiMotion.client.luau:68–75).
- The structural lock (README §17 item 9) is a build rule. A client-local Transparency change neither edits nor unlocks anything.
- The same pattern already runs: the taxis, ClubRig and Ambient all move or light parts only on the client (README:762–793).

### Night window colour (Q9)

Kit.Glow at night may read dim against a dark sky, or bright enough once exposure opens.
- Option: a night colour, between Glow and the colour that "read as neon" in 5a (190,140,90, context-notes:47), with the client switching `Color` from Blue to Night. The proposed value is 150,124,94 in ContextPlan.CITY.
- That is a new context finish, so it needs the user's yes.
- Recommendation: judge it in the test window first.

---

## 4. Interior lights adapting

**Recommendation: no per-fixture change.** The adaptation comes from exposure and the outside light, not from Kit.Light.

- Kit.Light was tuned for "dark rooms with warm pools" under set C (LS0, LS2; 5b final captures). Palette.Glass at Transparency 0.75 passes the sun's light (lighting-sound-notes:377–378). On the main floor, part of what fills the room at golden hour is daylight through the glass and the open portal.
- As OutdoorAmbient and Brightness fall, the main floor darkens by itself and the fixtures (hood pools, raft downlights, the soffit lines, the lamps) carry the room. That is how a real dining room changes at dusk.
- Exposure opening from −0.3 to 0 on the main floor brightens what the fixtures light by 2^0.3 ≈ 1.23 at night: the pools read stronger without touching a light.
- **The lower floor keeps Exposure −0.3 and Ambient 37,34,32.**
  - HWA has solid walls, and UMBRA's and ECLIPSE's EclipseGlass (Transparency 0.5) casts full shadow (lighting-sound-notes:378–379). So no daylight reaches them, and their tuning (LS14, the ECLIPSE rig) must look the same at any hour.
  - The client blends exposure by the camera's height between Plan.Z_LOWER_CEIL (16) and Plan.Z_MAIN + Plan's standing eye height across the stair and lift. Those values come from Plan, written on the replicated config by the server.
- **Why not scale fixtures:**
  - Several scripts already write fixture Brightness at runtime: SeatResponse warms the HoodLight on the server, which replicates and would overwrite a client's scaling; Ambient flickers the embers and the fireplace; ClubRig drives every ECLIPSE light.
  - A second writer would fight them.
  - The lights are named by their Kit.Light key (Kit.luau:1747), so it's possible if the test shows the main floor too dark at night.
- **Option (b), for Q8:**
  - A night factor on RaftDown, Soffit and the main-floor Lamp only (`Kit.Atmosphere.Interior = { RaftDown = 1.5, Soffit = 1.6, Lamp = 1.2 }` at Night), applied by the client to lights of those names under the main floor's, the portal's, the east wing's and the Lighting system's folders.
  - It excludes HoodLight and EmberLight (SeatResponse and Ambient own them).

---

## 5. Clouds below the junction

### Roblox's Clouds instance

**What I know (create.roblox.com Clouds reference; the "Dynamic Skies Are Getting Cloudy" announcement, devforum 869476):**
- Properties: `Cover` (0–1, the fraction of the sky covered), `Density` (0–1, how opaque each cloud is), `Color` (Color3) and `Enabled`.
- It renders only as a child of `Workspace.Terrain`. It is part of the sky and can work together with Atmosphere.
- "The volume of Clouds extends to the horizon and includes a visual curvature to extend down to the horizon."
- **It has no altitude property.** Flying "through and above clouds" was announced as a later phase, and nothing in the docs or the forum shows it shipped. Developers in the forum say the clouds "stay at the same distance and are flat."
- Wind: I believe the clouds drift with `Workspace.GlobalWind` (a later update), but I haven't confirmed it.

**What follows for this place:**
- The junction's camera is at world height 20–80, because plan z maps to world Y and the datum is the lower floor; the ground is at z −2000 (README:889–893).
- Clouds render as a sky layer above the camera whatever its height. So **they can't make a layer below the junction.**
- They can still darken the sky overhead during rain (§6).

**To test in Studio (read-only on a scratch copy, or in the test window):**
- whether Clouds ever shows below the horizon from this camera;
- how it composes with Atmosphere Density 0.35;
- whether it follows GlobalWind;
- how it looks at night.

### Alternatives under the built-in rule

The deck values go in **ContextPlan.CLOUDS** (context_plan.py). It is part of the context, not of Dalbit.

**(a) A particle cloud deck (recommended).**
- **Carriers:** 9 invisible anchored carriers in a 3 × 3 grid of 900 × 900 boxes centred on the plate, built by Context.build into a Persistent `Clouds` model. They are decor, with no collision, query or shadow.
- **Emitter on each carrier:** a Box `ParticleEmitter` with ShapeStyle Volume, filling z −220 (top) to −400 (base).
  - Texture: the engine's smoke texture, Kit.Detail.HAZE_TEXTURE `rbxasset://textures/particles/smoke_main.dds`. That has precedent: "an rbxasset, not an upload" (Kit.luau:878–879).
  - Size 90–160 (test the engine's size cap); Lifetime 60–90 s; Rate 0.6/s, so about 40–50 puffs alive per carrier.
  - Speed 1.5 along the wind's bearing; Transparency 1 → 0.55 → 1 over a puff's life; LightInfluence 1 so the sun lights the tops at golden; LightEmission 0; Orientation FacingCamera.
- **Clouds are patchy:** about 0.4 cover, from a per-carrier Rate jitter, so the towers' lower segments still show between them.
- **Colour per keyframe,** set on the client like the Lighting: Golden 255,226,200; Sunset 255,200,170; Blue 140,150,184; Night 64,70,92.
- **Why that height:**
  - The south taxis fly at z −130 to −180 (context_plan.py:271–272), so a top at −220 keeps them gliding 40–90 above the cloud tops.
  - The deck is about 230 studs (≈ 70 m) below the deck bottom: seen from the portal's south end and the west and south glass looking down 15–30°.
  - Within the haze it reads out to about 1,300 horizontally before FADE_GONE.
  - It sits well above the own tower's lower sky junction (about z −612 and below), so that junction shows only through the gaps.
- **Snapshot:** 9 new context lines, an intended and traced change.

**(b) A part deck.**
- 80–120 flattened Ball parts (SmoothPlastic, white, Transparency 0.45, no shadow) in clumps at the same heights, drifting on the client like the taxis.
- Every value lives in ContextPlan and it is visible in edit mode. But hard edges read as blobs, against "detail over low poly".

**(c) None.**
- The Atmosphere haze already hides the ground below about −20° of depression.
- Cheapest, but the user asked for clouds.

---

## 6. Rain on the glass

### What to show (built-in only)

**(a) Drops and rivulets on the glass (recommended, always part of rain).**
- **Carriers:** thin invisible carriers 0.1 outside the facade glass on all four sides, and on the lower floor's EclipseGlass runs (UMBRA and ECLIPSE see drops dimly).
- **Emitter:** a Box ParticleEmitter, flat, 0.1 deep.
  - Texture smoke_main.dds at Size 0.15–0.35, which reads as a soft round drop.
  - Speed 0; Acceleration (0, −3, 0) and Drag 1.5, so a drop sits and then slides; Lifetime 3–6 s.
  - `Squash` from 0 to −0.6 over its life, with Orientation VelocityParallel, so a sliding drop stretches down the glass into a streak (negative: under VelocityParallel a positive Squash stretches a particle across its travel, a negative one along it).
  - Color 196,210,214, the glass's own colour (derived from Kit.Palette.Glass, not a new value); Transparency 0.35; LightInfluence 1.
- **Range:** the client enables only the carriers within Kit.Atmosphere.Rain.range (120, as Kit.Motion.Range) of the camera.

**(b) Rain falling past the facade.**
- A ring of Box emitters outside the plate edge, from the plate edge out to about 40 studs, from the deck top (+80) down. Long thin streaks: `rbxasset://textures/particles/SquareParticle.png` (a built-in square) with Orientation VelocityParallel and Squash −3, long along the fall; Speed 70–90 down with a lean of 10° along the wind; Lifetime 2.5 s; Transparency 0.75; Color 200,206,212.
- **The emitters stay outside the plate** because particles pass through parts. An emitter over the plate would rain through the soffit into the rooms.

**(c) Rain into the wind portal's open ends** (x 144–200, y 0 and y 240).
- A strip emitter on each end, outside the invisible wall, blowing 6–10 studs in, so the terrace ends and loungers get wet and the middle under the soffit stays dry.

**Beams: not proposed.**
- A Beam with a scrolling texture (TextureSpeed) can fake a rivulet. But it needs attachment pairs per streak, and the built-in textures tile poorly.

**Lighting while it rains,** driven by the rain level r (0..1, ramped):
- Atmosphere Density +0.06 × r, Haze +1.5 × r, Glare × (1 − r);
- Brightness × (1 − 0.4 × r);
- Clouds overhead (`Terrain.Clouds`, created on the client) Cover 0.85 × r and Density 0.7, if the test shows it works with Atmosphere.

**Where the carriers come from:**
- All three, (a), (b) and (c), are built by Build into a `Weather` folder (decor, tagged), from Plan's facade lines and portal ends: one rule, as the cloud deck in §5, so every carrier is visible and reviewable in edit mode.
- Emitters are built with Rate 0, and the client sets the Rate locally from r, so the server's emitters never emit and rain never changes the snapshot after the build.
- The building snapshot gains the carrier lines (about 4 facade drop runs plus the lower EclipseGlass runs, 4 falling-rain boxes and 2 portal strips), an intended and traced change.

### How often

- **Who decides:** at each cycle's start the server rolls Random once.
  - Chance 0.35 per cycle, so about one night in three (DECISIONS 5d-29).
  - If it rains, it starts fading in at a random time from the Blue key, lasts 4 to 6 minutes, and is dry (its fade out of 45 s included) by the Dawn key: about 5 of the night's 7 minutes, only at night. The server asserts the longest shower fits.
  - Staff's `On` starts rain at any hour (§9).
- **What the clients read:** the server writes `RainStart` and `RainEnd` (server time) on the replicated config, so a late joiner computes the same r.
- **Values** in Kit.Atmosphere.Rain.

### Sound hook

- **New assets:**
  - Kit.Sound.Assets `RainGlass`: rain on a window, for the main floor and east wing interior.
  - `RainOpen`: rain on paving, for the portal ends.
  - Both are from the PSE partner library; ids to be surveyed as in 5b, no uploads.
- **Wiring:** each plays through an AudioFader whose Volume the sky client sets to r × the asset's volume.
  - RainOpen is wired to the Portal zone's emitters (Kit.Sound.Zones.Portal, Kit.luau:345).
  - RainGlass goes on a new zone of emitters along the facade.
- **Lower floor:** HWA (no glass) gets none. UMBRA gets RainGlass through ClubMuffle's Closed values (400 Hz, 0.35), and ECLIPSE's set masks it.
- The wind (Wind, Kit.luau:321) rises with r by 0.2 of its volume.

---

## 7. Architecture

### One clock, on the server

- **Where the script lives:** `DalbitSky`, a Script (RunContext Legacy) in `ServerScriptService.DalbitSky`, mapped by Rojo from `studio/sky/Sky.server.luau` like 6e's ClubLife.
- **What it does:**
  - It requires Kit (ServerStorage, as ClubLife does).
  - It copies Kit.Atmosphere onto `ReplicatedStorage.DalbitSky`: one `Configuration` per keyframe whose attributes are the keyframe's values (numbers and Color3 are attribute types; tables aren't), plus the day's segment lengths, the rain values and the Plan heights the client needs. This is the pattern ClubShake reads (ClubShake.client.luau:14).
- **Shared start time:** it writes `CycleStart = workspace:GetServerTimeNow()` at server start, and re-bases it when CYCLE resumes a staff jump (DECISIONS 5d-37). Every client computes `t = (GetServerTimeNow() − CycleStart) % period` and from it the ClockTime and every value.
  - So every player sees the same sky. A late joiner lands on the same moment. Nothing is sent per frame.
  - This is TaxiMotion's clock (TaxiMotion.client.luau:80).
- **The server never sets Lighting itself.** The saved place keeps every frozen value at Golden. A gate (read-only) checks that the Lighting service equals `Kit.Atmosphere.Keys.Golden`, so Kit becomes the single source of truth for values that today live only in the place.

### Clients interpolate locally

- **Where the scripts live:** `SkyCycle`, `CityLights` and `Weather`, Scripts with RunContext Client in `ReplicatedStorage.DalbitSky`.
- **Every `UpdateInterval`** (Kit, 0.1 s): SkyCycle sets Lighting, Atmosphere, SunRays and Sky locally; CityLights (§3) follows the ClockTime it sets; Weather sets the cloud colour (§5) and the rain level (§6).
- Client writes to Lighting don't replicate, which is the point: no traffic, and the server's values never change.
- By day the sun moves under 0.04° between updates (the moon about 0.12° at midnight's pace). Judge any shadow shimmer by eye in Play (no performance checks, by the process rules).

### Staff override

- **The cue:** a `Cue` attribute on `ReplicatedStorage.DalbitSky`, written only by the server, as ClubRig's Cue is the hook for phase 6 control (README:788–790). Values:
  - `Cycle`: the default, the automatic 20-minute day on the shared clock. From a staff jump it carries on from the time shown (the server re-bases CycleStart); from a staff event's hold it rejoins the clock where it stands (DECISIONS 5d-37).
  - `Sunrise`, `Noon`, `Golden`, `Sunset`, `Blue`, `Night` (Kit.Atmosphere.Jumps): ease to that key over Kit.Atmosphere.Client.Ease (20 s), then hold that time (the server writes `HoldAt`) until the next cue.
  - There is no separate hold or resume (DECISIONS 5d-31): a jump holds, and Cycle rejoins the clock.
- **Rain:** a second attribute, `RainCue` (`Auto`, `On`, `Off`).
- **Who counts as staff:**
  - The place's owner (`game.CreatorId` when the creator is a user, or the creating group's owner) and every member of the community 802018614 (`Kit.Atmosphere.Staff.group`, checked on the server with `Player:IsInGroup`; brief 13 §5 item 6). One server check, `isStaff`, for both ways in.
  - Phase 6c's player staff roles (server, cook, DJ shifts) are roleplay. They don't count unless the user wants them to (Q7).
- **How staff set it:**
  - The sky panel (`SkyPanel`, staff only): a disc above the dance disc opening a panel of chips, in the house UI kit's look (Kit.Display) and the dance HUD's spacing. It fires the RemoteEvent `SkySync.Request` with `("Cue", cue)` or `("RainCue", cue)`.
  - Server-side `TextChatCommand`s (`/sky sunrise|noon|golden|sunset|blue|night|cycle`, `/rain on|off|auto`), the backup.
  - The server checks each request (strings, a known cue, the sender's rate, the sender is staff) and writes the attribute; anyone else is ignored.
  - In Studio, setting the attribute on the server view works for tests.

### Where each value lives

- **Kit.Atmosphere:** the Lighting keyframes, the cycle, the cue, the staff community, the rain, and exposure by floor.
- **ContextPlan:** the city lights and the cloud deck (context values, generated by context_plan.py).
- **Kit.Sound:** the rain sounds.
- No literal in a script: the scripts read the replicated attributes.

The built values are in `studio/build/Kit.luau`'s `Kit.Atmosphere` (Sun, Keys, Segments, Jumps, Moonrise, CityGlow, Client, Cues, Attributes, Wind, Rain, Staff, Panel); §2 tabulates the keys and the real-time map.

`ContextPlan.CITY` (the windows, features and on-at-start share) and `ContextPlan.CLOUDS` (the deck, its colours by key round the day) are in `studio/context/context_plan.py`'s 5d block.

**What else changes:**
- **README:** §9's "Time of day: Fixed golden hour into dusk" (README:597) and DECISIONS Q11 become the cycle; §9's Lighting block cites Kit.Atmosphere.Keys.Golden; §13 gains the sky client; §16 and §20 gain the cloud deck and the city-lights rule.
- **The sun's resting place in the fins' motion:** README §13's "facade fins drift with the sun" isn't built and the fins are structural, so this proposal leaves them.

---

## 8. Questions for the user

Blocking items first. Round 1 is Q1–Q4.

**Q1 (blocking). Today's look already has every city window lit. When do the lights come on?**
- (a) At Golden only part of today's lit floors are on (30% of them). The rest come on between 17.75 and 18.45, so today's full city is reached at Blue; the Lighting at Golden is still exactly today's.
- (b) Every window stays on all evening, and "coming on" applies only to the crowns, sky bridges and halls (the 14 feature glows that switch; MastGlow stays on).
- (c) Nothing comes on.
- **Recommendation (a).** It is the visible "city wakes up" the user asked for. It costs nothing in the snapshot (client-only Transparency), and it changes today's golden frame only in the context's windows.

**Q2 (blocking). Night light: the moon becomes the directional light after sunset.**
- (a) Brightness 0.8 at Blue and 0.5 at Night: soft moon shadows from the ESE, cool moonlight. Dalbit is "moonlight", and LS3 kept the moon.
- (b) Brightness 0.2 at Night: barely any moon shadow, the city and the fixtures carry everything.
- (c) As (a), and StarCount 0 → 400 at Night only, a few stars above the haze.
- **Recommendation (a), stars off.** The moon is the brand. Stars over a 2100 megacity at 600 m are unlikely through the haze, and StarCount was set to 0 on purpose (S7).

**Q3 (blocking). Timing and the skip back.**
- (a) 38 min 20 s: golden 12, sunset into blue 10, blue into night 8, night hold 8, then a 20 s cloud pass through the junction to golden (the lower floor gets a 4 s dip instead).
- (b) The same timing with an exposure blink everywhere (6 s).
- (c) 45 min, with the golden segment 16 and the night hold 11.
- **Recommendation (a).** The cloud pass fits a junction at cloud height and hides the switch. The golden segment keeps the corridor sunset, the place's signature, for 12 minutes.

**Q4 (blocking). A test window in the place before building.**
- The sun and moon positions after 17.65, the switch from sun to moon, the night colours, and whether the Clouds instance can sit below the camera are all estimates until measured.
- (a) One transient window, with the user's yes once b3 holds the place:
  - read `GetSunDirection`/`GetMoonDirection` at each keyframe;
  - set each keyframe on the client in Play;
  - view the cloud-deck and rain emitters;
  - restore everything, unsaved.
- (b) Build straight from these values and tune in Play review.
- **Recommendation (a).** Every value after 17.65 is offline arithmetic. 5b's two windows are how the frozen look was reached.

**Q5. The clouds below.**
- (a) A particle deck (9 emitters, the engine's smoke texture), z −220 to −400, patchy, below the south taxis.
- (b) The same deck higher (z −120 to −300), so the south taxis fly in and out of it.
- (c) A part deck (flattened balls).
- (d) None.
- **Recommendation (a).** Particles give soft edges with built-in content. Taxis gliding over the cloud tops read well and stay visible.

**Q6. The rain.**
- (a) Drops and rivulets on all the facade glass, rain falling past the facade, and rain blowing 6–10 studs into the portal's open ends, about one evening in three, 5 minutes, only after sunset.
- (b) Drops on the glass only.
- (c) As (a), with rain any time, golden hour included.
- **Recommendation (a).** The open portal is the one place a player can stand in the weather. Keeping rain off the golden segment protects the corridor sunset.

**Q7. Who is staff for the time and weather override, and how do they set it?**
- (a) The place's owner plus a UserId list in Kit, by chat command (`/sky night`, `/rain on`), with the phase 6 UI later firing the same server event.
- (b) As (a), plus a Roblox group rank once the game has a group.
- (c) Also phase 6c's player staff on shift.
- **Recommendation (a), with (b) when a group exists.** Events need a trusted few. Shift staff are roleplay and could flip the sky for everyone.

**Q8. Interior lights at night.**
- (a) No fixture changes: the main floor darkens as the daylight goes, exposure opens 0.3 on the main floor only, and the lower floor stays exactly as tuned.
- (b) As (a), plus a night factor on the main floor's raft downlights (×1.5), soffit lines (×1.6) and lounge lamps (×1.2).
- **Recommendation (a), with (b) ready if the test shows the main floor too dark.** Kit.Light was tuned for dark rooms with warm pools, and three scripts already write fixture brightness.

**Q9. The lit windows' colour at night.**
- (a) Kit.Glow all evening.
- (b) A night colour 150,124,94 (a new context finish) from Blue on.
- **Recommendation (a), judged in the test window.** Exposure opening at night already brightens the Neon, and 5a found 190,140,90 already reads as neon.

**Q10. The moon is behind the Jade Pagoda.**
- Estimated: from the plate centre and the north half of the east glass, tower E hides the rising moon (bearings about 89–111° up to about 60°). It shows from UMBRA's glass and the south-east corner.
- (a) Leave it: the moon is found from UMBRA and the portal's south end.
- (b) After sunset, ease GeographicLatitude (the azimuth knob, README §9) so the moon rises south of the tower. The sun is down by then, so the change can't be seen on it. This must be tested.
- (c) Move tower E (a context change).
- **Recommendation (a), pending the test window's real moon bearing.** It is free, and finding the moon from the speakeasy fits Dalbit.

---

## 9. Built: the day, the city's lights, the cloud deck, the rain and the staff panel and commands

Written offline on branch 5d (no Studio calls), on top of the engine (Kit.Atmosphere, DalbitSky, SkyCycle). Nothing here writes a part on the server, so `Workspace.DalbitContext` stays 8930 / 717132973 and the building's snapshot is unchanged.

### Where it lives

| What | File (place path) |
|---|---|
| City-light and cloud-deck values, with their checks | `studio/context/context_plan.py`, the block `# ---- 5d: ... ----` to `# ---- end 5d ----` (`CITY`, `CLOUDS`, `checks_5d`), exported as `ContextPlan.CITY` and `ContextPlan.CLOUDS` |
| The day's keys and timing; wind, rain, staff and panel values; the SkySync attributes | `studio/build/Kit.luau`: `Kit.Atmosphere.Sun`, `.Keys`, `.Segments`, `.Jumps`, `.Wind`, `.Rain` (with `.night`), `.Staff`, `.Panel`, `.Attributes` (RainStart, RainEnd, RainCue), `.Client` |
| Publishing, the rain schedule, the staff check, the panel's remote and the staff commands | `studio/sky/Sky.server.luau` (ServerScriptService.DalbitSky.Sky) |
| The staff's sky panel | `studio/sky/client/SkyPanel.client.luau` (ReplicatedStorage.DalbitSky.SkyPanel, RunContext Client) |
| The moonrise and the night glow's timing | `studio/build/Kit.luau`: `Kit.Atmosphere.Moonrise`, `.CityGlow`; applied in SkyCycle and CityLights |
| The night glow's colour | `studio/context/Context.luau`: `Context.Finish.NightGlow` (never built; published by DalbitSky in City.Glow) |
| The rain level, one formula for every reader | `studio/sky/client/RainLevel.luau` (ReplicatedStorage.DalbitSky.RainLevel, a ModuleScript returning `function(sync, now)`) |
| Reading SkySync as a table | `studio/sky/client/SkyRead.luau` (ReplicatedStorage.DalbitSky.SkyRead), used by SkyCycle, CityLights and Weather |
| The rain's look on Lighting | `studio/sky/client/SkyCycle.client.luau` (Rain.Shift and Rain.Scale by the level times the floor's weight) |
| The city's lights | `studio/sky/client/CityLights.client.luau` (ReplicatedStorage.DalbitSky.CityLights, RunContext Client) |
| The cloud deck and the rain's particles | `studio/sky/client/Weather.client.luau` (ReplicatedStorage.DalbitSky.Weather, RunContext Client) |
| Rojo | `default.project.json`: CityLights, RainLevel, SkyPanel, SkyRead and Weather under ReplicatedStorage.DalbitSky |

### What was built

**Publishing (one publisher, DalbitSky).** SkySync carries Keys, Segments and Sun, Moonrise and Moonset (§2), Cues and Panel (the sky panel), and three more Configurations:
- `City`: ContextPlan.CITY, plus `Towers` (one Configuration per skyline tower, named as its model, with its `tier`). DalbitSky asserts every window ends by the `full_by` key's ClockTime (Blue).
- `Clouds`: the deck's look (Kit.Detail.HAZE_TEXTURE, the sizes, life, speed, transparency, Colors as Color3 by key) and `Carriers`: nine banks' world CFrames (look vector along Kit.Atmosphere.Wind), sizes and rates.
- `Rain`: Kit.Atmosphere.Rain, plus `Carriers` derived from Plan: 54 Drop runs (the main floor's glass, Plan.GLASS_IN in from the plate edge less the portal's span, and the lower floor's Plan.TINTED_GLASS runs), 16 Streak strips round the plate's edge on Plan.Z_DECK_TOP, 2 Portal strips under the soffit at the open ends. Each has its kind, world CFrame, Size and Rate at full rain; a Portal strip also its Speed and Lifetime (the fall from Z_SOFFIT to Z_MAIN: each streak ends on the floor or at most 2.8 studs into the 4-stud main slab, asserted). The Streak strips run in from Rain.Streak.out outside the plate's edge to an inset DalbitSky derives on the sides the wind blows toward the plate (west 17.5 studs, north 3.3, and 0.2 south and 0.1 east for the strips' own tilt): a streak drifts tan(lean) per stud of fall, and DalbitSky asserts that no streak's start, nor where it reaches Plan.Z_DECK_BOT, is over the plate. Below the deck bottom the west streaks drift on into the own tower's opaque curtain wall, which hides them.

**The day (DECISIONS 5d-21 to 5d-29).**
- **The clock.** 24 h of ClockTime in 20 minutes, continuously, from Golden (§2's keys and real-time map). DalbitSky asserts the segments loop and their ClockTimes go once round the day; SkyCycle interpolates ClockTime forward through midnight. There is no skip: the day runs on through dawn.
- **Cues.** A jump (`Kit.Atmosphere.Jumps`: Sunrise, Noon, Golden, Sunset, Blue, Night) eases there over 20 s and holds; the ease takes ClockTime the shorter way round the day (Night to Sunrise runs forward through midnight; Night to Golden runs back 1.6 h). Cycle from a staff jump carries on from the time shown (CycleStart re-based), and from a staff event's hold rejoins the clock where it stands (DECISIONS 5d-37). Only the Jumps and Cycle are cues: NightEnd and Dawn are keys but no chips. There is no Hold or Resume (DECISIONS 5d-31).
- **The moonrise and the moonset.** `Kit.Atmosphere.Moonrise = { early = 19.20, late = 19.23, fadeS = 3 }`, the measured bracket of the moon's switch; the moonset is its mirror, 4.77 to 4.80 (to confirm). DalbitSky turns fadeS into ClockTime at the pace of the segment each bracket falls in (Blue to Night and NightEnd to Dawn: 0.016 h each) and asserts the fades stay inside it; it publishes `Moonrise` and `Moonset` (early, late, fade). SkyCycle multiplies Lighting.Brightness by smoothstep(distance of the shown ClockTime outside early..late / fade) for each: 0 across the bracket, whenever in it the engine switches. Under cues: a jump lands on a key, never in a fade (Night at 19.25 is past the moonrise's 19.246); an ease through a bracket dims and brightens through it instead of popping; a jump holds only at a key, so never inside a bracket. Rain's Brightness scale multiplies on top.
- **The sun's disc.** `Sky.SunAngularSize` in every key: 21 at Sunrise, Noon, Golden and Sunset, 0 at Blue, Night, NightEnd and Dawn. So it shrinks from 17.95 to 18.45 and grows from 5.55 to 6.05, hidden while the sun is below the horizon. Only the client writes it; the saved place keeps 21.
- **Stars.** 2000 at Night and NightEnd, ramping in from Blue and out by Dawn.
- **The night glow.** `Context.Finish.NightGlow` (Neon, 255,190,120; the user's yes in 5d-24) is published by DalbitSky as `City.Glow` with `Kit.Atmosphere.CityGlow`'s keys' ClockTimes (Blue 18.45 to Night 19.25) and steps (64). CityLights blends each Lit panel's Color from its own (Kit.Palette.Glow) toward it by the ClockTime, and back over the mirror hours (4.75 to 5.55), in 64 steps, recolouring the panels only when the step changes. People and the feature glows keep their colour. Client only: the context snapshot doesn't change.

**City lights (CityLights).** As section 3: Transparency only, keyed by tower and floor line, FNV-1a hash, 30% lit from golden hour, the rest by tier window (near and own 17.75 to 18.35, mid 17.90 to 18.45), features from 18.10 / 18.15 / 18.20; at dawn each goes off at its on-hour's mirror (floors 5.55 to 6.25, features 5.80 to 5.90), the reverse wake, down to the 30% lit all day. It runs off `Lighting.ClockTime`, which SkyCycle sets on the client, so staff cues and eases carry the lights with no extra code. Parts are found at start and as they stream in.

**Cloud deck (Weather).** Nine 900-stud banks in a 3 × 3 grid centred on the plate. The deck as seen runs from z −220 to −400; the puffs' centres stay half the largest puff (80) inside that, so the emitter boxes are z −300 to −320. Rates 0.6 × (1 ± 0.6) per bank, seeded, so the deck is patchy. Each bank is prefilled with a bank's worth of puffs at join. The colour follows ClockTime round the day between the keys' colours (CLOUDS.colors: all eight keys; Noon white, Sunrise pink, Dawn and NightEnd as Blue and Night).

**Rain (DalbitSky, RainLevel, Weather, SkyCycle).**
- Schedule (DECISIONS 5d-29): at each cycle's start the server rolls 0.35, about one night in three; a shower lasts 4 to 6 minutes from RainStart to RainEnd, starts fading in no earlier than the Blue key and is dry (RainEnd + 45 s) by the Dawn key (`Rain.night`; asserted at start for the longest shower: 150 + 360 + 45 ≤ 570 s into the cycle). Fades: 45 s in, 45 s out. Staff's On rains at any hour.
- RainCue: `Auto` (the roll above; none while a jump holds the sky), `On` (raining from now with no end, held or not, until another rain cue), `Off` (dry; this cycle's shower dropped). Every second and on every cue the server reconciles RainStart and RainEnd so the level carries on from where it is: a stop fades out from the level shown, a start fades in from it, and a shower still to come waits until the last has dried.
- Level: `RainLevel(sync, now)` = min((now − RainStart) / inS, (RainEnd + outS − now) / outS), clamped 0..1; 0 with no RainStart; no fall with no RainEnd. The Sound writer's rain sounds read the same function.
- Look: SkyCycle adds Rain.Shift (Atmosphere Density +0.06, Haze +1.5) and multiplies Rain.Scale (Brightness × 0.6, Glare × 0) at full rain, by the level times the floor's weight (the main floor and outside only). A client-made `Terrain.Clouds` (only if the place has none) takes Cover 0.85 × the level, Density 0.7.
- Particles: Drop runs emit only within 120 studs of the camera; Streak and Portal strips at any distance. Drops are smoke_main.dds at 0.15 to 0.35, sliding down (3 studs/s², Drag 1.5) and stretching down the glass (Squash 0 to −0.6), in the glass's colour. Streaks are SquareParticle.png (in the engine's content folder), Squash −3, 70 to 90 studs/s, leaning 10° toward the wind. Every rain particle is VelocityParallel, where a positive Squash stretches a particle across its travel and a negative one along it, so the Squash is negative and each streak and drop is long along its fall (DECISIONS 5d-30).
  - **Near-vertical travel.** A Streak carrier's look vector (its emitters fly along it, EmissionDirection Front, no spread, no acceleration) is the fall: 10° (`Rain.Streak.lean`) off the vertical toward bearing 100°, measured in Play as (0.17, −0.98, 0.03). A Portal strip's streaks fall at 80 studs/s and cross 10 studs inward over the 48-stud floor-to-soffit fall, about 12° off the vertical. Drops leave at Speed 0 and fall straight down the glass by their Acceleration. The portal streaks land 5.7 to 9.8 studs inside each end (the strip's tilted box adds a little to Rain.Portal's 6 to 10).

**Staff (DalbitSky, SkyPanel).**
- **Who:** `isStaff(player)` is the one check: the place's owner (game.CreatorId when a user created the place; the group's owner, read once with GroupService, when a group did) or a member of the community `Kit.Atmosphere.Staff.group` (802018614), asked with `Player:IsInGroup` in a pcall. The answer is kept per player for the session; a failed call passes no one and is asked again on the next request.
- **The panel's flag:** the server sets the Player attribute `SkyStaff` (`Staff.attribute`) true for each player who passes, at join and for players already in; a join check that fails is retried every `Staff.retry` (30) seconds while they stay. Anyone else has no attribute, and their client builds nothing.
- **The remote:** `ReplicatedStorage.SkySync.Request` (`Staff.remote`), a RemoteEvent the server creates with SkySync (SkyRead skips it). The client fires `Request:FireServer(attribute, cue)` with `attribute` "Cue" (Sunrise, Noon, Golden, Sunset, Blue, Night or Cycle) or "RainCue" (On, Off or Auto), the SkySync attribute it asks to set. The server drops it unless both are strings, the cue is one of that attribute's, it comes `Staff.gap` (0.5) seconds or more after the same player's last request, and the player is staff; then it calls `setCue` / `setRainCue`. Nothing the client sends is trusted, and a refused request gets no answer.
- **The panel (SkyPanel):** a disc ("하늘" over "SKY") at the dance disc's spot one ButtonSize + ButtonGap higher, so directly above the dance disc in ECLIPSE and alone on the right edge elsewhere; it shows everywhere for staff. Its panel opens to the disc's left, centred on it, in three columns (DECISIONS 5d-31):
  - STAFF / 하늘 SKY;
  - TIME, with the cue in force on the right (the held key's name, or Cycle); SUNRISE NOON GOLDEN; SUNSET BLUE NIGHT; CYCLE across the full row;
  - RAIN, with the rain cue in force on the right; ON OFF AUTO in one row.
  - The panel is as wide as its widest grid (the jumps: three chips as wide as the longest jump's text plus ChipPaddingX each side, rounded up to the HUD's Grid, RowGap between), and every row's chips fill that width in offset sizes, each row a horizontal list that never wraps (a grid layout whose cells fill its width exactly may put one fewer on a row), so no column is empty. The chip of each cue in force is lit violet (CYCLE while the day runs), from SkySync's Cue and RainCue (never from the tap).
  - Every number, colour and the font are the dance HUD's (ReplicatedStorage.ClubLife), so it needs ClubLife running; the orders and the jumps' columns (`KeyColumns` 3) are `Kit.Atmosphere.Panel`, published as SkySync's Panel Configuration; Cycle and the rain cues each take one row of their own.
- **The chat commands:** two server-side `TextChatCommand`s under TextChatService, `/sky sunrise|noon|golden|sunset|blue|night|cycle` and `/rain auto|on|off` (case-insensitive), go through the same request check as the panel.
- Setting `Cue` or `RainCue` on SkySync in Studio's server view does the same for tests.

### Choices made while building (where the brief left room)

- **Carriers created on each client at runtime**, not built by Context.build or Build (section 5 and 6 proposed built carriers): the user's answers ask that neither snapshot change. The server derives every carrier's world frame from Plan and publishes it, so the clients need neither Plan nor Kit.
- **The deck's top and base are the deck as seen** (puffs included): with 160-stud puffs, an emitter box topped at −220 would push puffs up to −140, over the south taxis. The check in context_plan.py measures from that top.
- **One wind** (`Kit.Atmosphere.Wind.toward`, 100°, Seoul's westerlies) for the deck's drift and the streaks' lean.
- **RainCue On has no end** until Off or Auto, so staff can hold rain through an event; Auto never rains while a jump holds the sky.
- **The rain level is linear** (no smoothstep), so the server's continuity rule is exact.
- **Commands are server-side TextChatCommands**: Triggered carries the sender's TextSource on the server, so they need no RemoteEvent; the panel's RemoteEvent and the commands share one request check.
- **The remote names the SkySync attribute it asks to set** ("Cue" or "RainCue") rather than a new kind word: the client already reads those names.
- **The panel's flag is named in `Kit.Atmosphere.Staff.attribute`**, not `Kit.Atmosphere.Attributes`: that table lists SkySync's own attributes (the server asserts every one it writes is there), and `SkyStaff` is on the Player.
- **Both panels open at once overlap** for a staff member in ECLIPSE: the dance panel is tall and centred, the sky panel opens above its middle. Close one to use the other; neither script knows the other.
- **Streak LightInfluence 0.5** (section 6 gave none): fully lit streaks would vanish at night.
- **Needs a yes before it ships (Lighting is frozen):** the rain's Lighting change (Rain.Shift: Atmosphere Density +0.06, Haze +1.5; Rain.Scale: Brightness × 0.6, Glare × 0, at full rain) and the client-made `Terrain.Clouds` overcast (Rain.Overcast) come from section 6's proposal, which made the overcast conditional on a test; DECISIONS 5d-15 names the drops, streaks, portal rain and sounds, not these. Both are built and on. `Rain.Shift = {}` with `Rain.Scale = {}` turns the Lighting change off, and removing `Rain.Overcast` (with its one use in Weather) the overcast. Streak LightInfluence 0.5 is also a new value.

### Play tests needed

Run in Studio Play (client view unless noted); press F9 for script errors first. The deck's and rain's starting values are offline estimates.

1. **The particle size cap (first).** Look down from the portal's south end and the west and south glass. If the cloud puffs read as small specks rather than 90 to 160-stud banks, the engine caps ParticleEmitter Size below that: tell the director before tuning. The fallback is a deck of client-made camera-facing parts with the same smoke texture, drifted like the taxis; the CLOUDS values stay as they are.
   **The particle Lifetime cap, with it.** Roblox is commonly said to cap ParticleEmitter Lifetime at 20 s (undocumented), and the deck's puffs live 60 to 90 s (CLOUDS.life). If the banks thin out to a few short-lived puffs, or the puffs vanish before they fade, the cap applies: tell the director. The fallback keeps the values' intent: CLOUDS.life at or under the cap and CLOUDS.rate raised by the old mean life over the new, so about 45 puffs stay alive per bank, with checks_5d checking life.max against the cap and rate × the mean life against that count.
2. **The deck's look and drift.** Banks below the taxis, patchy, towers' lower segments showing between them; the puffs drift toward bearing 100° (if they don't move, or rise, Box emitters ignore EmissionDirection: report it). Look for puffs clipping into the near towers' and the own tower's shafts from the east and west glass looking down. The deck is there within a few seconds of joining (each bank is prefilled).
3. **The deck's tint.** `Cue` = Sunrise, Noon, Golden, Sunset, Blue, Night in turn (server view): pink and gold, white, warm gold, pink-orange, blue-grey, dark blue-grey. Then Cycle through midnight and dawn: the deck follows with no jump.
4. **The city's wake-up.** At Golden about 30% of the lit floors are on (none of the crowns, bridges or halls); Cycle (or ease from Golden to Blue): floors come on one at a time by tower, the near ones first, the crowns at 18.10, the junction rooms and bridges at 18.15, the conservatory ring at 18.20; every floor on by Blue. An off panel shows the tower's glass, never a hole. Two clients see the same floors.
5. **A shower's start and stop.** `RainCue` = On: rain fades in over 45 s (streaks past the facade and none inside along the west glass, in west dining, the kitchen or HWA's west rooms, drops on the glass, rain about 6 to 10 studs into both portal ends, the middle under the soffit dry, nothing falling through the portal floor), the sky greys and dims on the main floor but not in HWA, UMBRA or ECLIPSE. `RainCue` = Off: it fades out over 45 s from where it was. Also Auto with a forced shower: set `Kit.Atmosphere.Rain.chance` to 1 in a test copy and let the day run from Blue: it starts and stops by itself within the night, dry by Dawn.
6. **The rain on the glass from inside.** On the main floor near the west, south, north and east glass and in the east wing: drops sit and slide into streaks on the outside, in the glass's colour; drops only near the camera (walk 120 studs away and back). In UMBRA and ECLIPSE, faint drops on the tinted glass.
7. **The overcast.** During rain, whether the client's `Terrain.Clouds` reads well with the Atmosphere at golden hour (staff On) and at night; if not, drop `Rain.Overcast` (ask b3).
8. **Staff commands, as the owner.** Check `TextChatService.ChatVersion` is TextChatService (the commands need it). In Play Solo as the place's owner: `/sky night`, `/sky cycle`, `/rain on`, `/rain off`, `/rain auto`; each changes the sky or rain as cued, with the 20 s ease. `/sky hold` and `/sky resume` do nothing. The command text isn't posted to chat.
9. **Staff commands, as a non-staff player.** "Start server" with two players in the Test tab (their user ids are negative, so neither is the owner nor a group member): `/sky night` and `/rain on` do nothing, and no error shows.
10. **The sky panel, as a group member.** Play (or a live server) as a member of community 802018614 who doesn't own the place, and once as the owner: the 하늘 SKY disc shows on the right edge above the middle, in the main dining room, the lower floor and ECLIPSE (there directly above the dance disc, not overlapping it). Open and close it; it fades like the dance panel. Each TIME chip (Sunrise, Noon, Golden, Sunset, Blue, Night, Cycle) and RAIN chip (On, Off, Auto) changes the sky or rain as the matching chat command does; the lit chip and the heading's right text follow the cue in force, also when the cue is changed by `/sky` or `/rain`. Tapping chips fast: only one request in each half second is taken. On a phone (or the device emulator) the disc and panel scale down and stay clear of the thumbstick and jump button.
11. **The sky panel, as a non-member.** In the two-player test above: no 하늘 SKY disc, and no `SkyPanel` ScreenGui under PlayerGui. A forged request from a non-member's client (in its command bar: `game.ReplicatedStorage.SkySync.Request:FireServer("Cue", "Night")`, and `("RainCue", "On")`) changes nothing and shows no error; nor does a staff client's request with a bad value (`("Cue", "Dawn")` (a key but no jump), `("Cue", "Midnight")`, `("Lighting", "Night")`, `(1, 2)`). Watch the server output for `DalbitSky: the group check for ... failed`: it shows at most once per player, and means the group service errored for that player (they get no panel until a retry passes).
12. **The chat commands still work for staff.** As a group member who isn't the owner: `/sky night` and `/rain on` act as in test 8 and light the matching chips on the panel.
13. **The moonrise has no pop.** From the main floor's east side and the portal (where the moon's shadows fall), let the day run through 19.20 to 19.25 (`/sky cycle`, then wait for the shared day to pass Blue: it reaches 19.20 about 2 minutes 20 seconds after Blue at the Blue to Night pace; watch Lighting.ClockTime in the client's Properties): no moonlight, then it rises over about 3 seconds with no sudden shadows. Then `/sky night` from Golden and from Blue (the 20 s ease passes the switch: it brightens softly at the end) and `/sky golden` from Night (it dims and goes, no flash).
14. **No sun disc at Blue.** `/sky blue`, look west through the west glass and the portal's north end: no pale disc low in the west. At Golden and Sunset the disc is its usual size. Before dawn (the day running from NightEnd), no disc in the east until it grows in toward Sunrise.
15. **Night's stars and warm windows.** `/sky night`, look up and out from the portal and the glass: a field of stars above the haze, not a handful. The lit window panels across the skyline read warm amber (255,190,120), not dull brown; at Blue they are still the usual glow, and they warm through the Blue to Night segment, and cool back to their own colour from NightEnd to Dawn. Two clients show the same.
16. **The four looks (captures).** `/sky noon`, `/sky sunset`, `/sky night` and `/sky sunrise` in turn, each held after its 20 s ease; capture the portal looking south and the west glass at each. Noon: a bright, neutral, clear midday, a pale thin haze, no glow round the sun, the main floor not blown out (exposure −0.5), the lower floor unchanged. Sunset: the sun just up in the corridor gap, glare and rays. Night: moonlight, 2000 stars, warm windows. Sunrise: pink and gold low in the east, cooler than the sunset, the disc just up.
17. **The moonset has no pop (dawn values to confirm).** Let the day run through NightEnd (`/sky cycle`, and wait for the shared day to pass 4.75, 2 minutes after Night): the moonlight fades out over about 3 seconds by 4.77, and no light switches off with a pop between 4.77 and 4.80. If the moon's light leaves elsewhere, read the hour it does (the Lighting test window) and tell b3: the bracket is `Kit.Atmosphere.Moonrise` mirrored about `Kit.Atmosphere.Sun`.
18. **The dawn's measured points (test window).** Read the sunrise's ClockTime and bearing (expected 6.000, about 104°), when the sun's direct light returns (expected by 6.05) and whether the sun's disc is drawn below the horizon before 6.0 (the keys hide it from 5.55 down). Any difference moves `Kit.Atmosphere.Sun.rise`.
19. **The city goes dark at sunrise.** Let the day run through Dawn (`/sky cycle`, and wait for the shared day to pass 5.55): the lit floors go off floor by floor and tower by tower between 5.55 and 6.25, the mid towers first and the near ones last (the reverse of dusk), the crowns, bridges and halls at 5.80 to 5.90, down to about 30% lit through the day. Two clients see the same floors go.
20. **Rain only at night.** With `Kit.Atmosphere.Rain.chance` 1 in a test copy, let the day run a whole 20 minutes: one shower, inside Blue to Dawn, none by day. `/rain on` at noon: rain at once (staff override); `/rain auto`: it fades out.
21. **Noon and Sunrise on the panel.** The TIME chips read SUNRISE, NOON, GOLDEN in the first row and SUNSET, BLUE, NIGHT in the second, then CYCLE alone across the third; all three rows the panel's width, no text clipped (also at the phone scale). Each jump lights its chip and the heading shows it.
