# The hall's lights follow the player mix (brief 61 item 119): proposal

cdj-designer, 2026-11-11, revision 2. Design only. This covers the entrance hall's player DJ (the hall booth,
`Plan.DJ_CONSOLE`). ECLIPSE is out of scope.

## Sources read

- `studio/Workspace.README.lua`:
  - section 5, "Entrance hall", "Core south face" and "The moon";
  - section 7, the frozen palette;
  - section 9, "Rule", "Neon" and "Fixtures";
  - section 18, the light count.
- `studio/build/Plan.luau`:
  - `Z_MAIN` 20 and `Z_SOFFIT` 68;
  - `DJ_CONSOLE`, `DJ_FRONT`, `DJ_SPOT` and `DJ_PLINTH` 1;
  - `COUNTER_Z` 3.6;
  - `RAFTS`;
  - the channels.
- `studio/build/Kit.luau`:
  - `Kit.Detail` `FLASH_ON` 0.05, `FLASH_CAP_RATE` 10, `FLASH_CALM_RATE` 3 and `LEVEL_SMOOTH`;
  - `Kit.LightColor` 255,196,140;
  - the `Glow` finish 128,106,82;
  - `Kit.House.ReduceMotion`.
- `Build/Hall.luau`: `Hall.moonField` and its 3 `HanjiGlow` Panels (Brightness 0.6, Range 8). `Hall.moonField` is also
  called by G's lobby in `studio/context/Shophouse.luau:1443`.
- `ProfileFxClient` (the lightsticks' 0 to 1 beat envelope).
- `docs/detail-notes/61/dj-workflow.md` section 3: the judge's deck level, `MixBeat` and `HallTrackData`, which must be
  read with its gaps checked.

## The hall today, as it bears on light

- **The space.** The main floor is at z 20 and the hall's soffit at z 68, so the floor-to-soffit drop is 48. There are
  no rafts over x 36 to 100. The water channels run at x 32 to 36 and 100 to 104, from y 6 to the stair head at y 92.
  The main floor is one open volume, so the lounge, the south dining and the stair all see the hall.
- **Ceiling services.** Service points sit on a 16 grid at x 40, 56, 72 and 88, and y 8, 24 and 40.
- **Light rules (section 9).**
  - All architectural light is hidden.
  - There is one warm colour everywhere outside ECLIPSE.
  - Neon is used only recessed and at low value. The moons glow steadily.
- **What already lights the hall.**
  - The light shaft.
  - The hanji field's 3 `HanjiGlow` Panels.
  - The moon.
  - The stair pendant.
  - The seokdeung.
- **The booth.** The console's top is at z 24.6 (20 + 1 + 3.6). It is built by `Fitout.block` with a kick on every
  side, and the brass line runs on its hall (N) face.

## Fixtures (the Build change)

Every new light is warm `Kit.LightColor`, and every lit part is the existing `Glow` finish. The recommended set needs
no palette exception, and the Lighting service is untouched.

| # | Fixture | Where | Parts | Lights (all shadowless) |
|---|---|---|---|---|
| 1 | **Booth kick wash.** A `Glow` strip in the console's north kick recess, plus 2 hidden carriers in the recess, each with one SurfaceLight tilted 30 degrees down from horizontal to wash the floor before the booth | x 59 to 77, at y 15 (the N face's kick), z 21.0 to 21.3 (the plinth top plus 0 to 0.3) | 3 | 2 `HallBoothWash`: SurfaceLight, Brightness 1.5, Range 16, Angle 120 |
| 2 | **Kerb lines.** A recessed `Glow` strip under the inner lip of each channel's kerb, grazing the water, cut into 8 segments a channel | Inner kerbs, y 10 to 90, 10 a segment | 16 | 0 (lit parts only, like the stair nosings) |
| 3 | **Ceiling cans.** 6 cans, each a `Hood` cylinder 1.2 across and 0.6 deep, flush in the soffit, with one SpotLight | x 52, 68, 84 (centred on the hall's axis, x 68); y 16, 32; z 68. Each can's centre is about 8.9 from the nearest service point | 6 | 6 `HallCan`: SpotLight, Brightness 2, Range 60, Angle 40, a pool about 35 across at the floor |
| 4 | **Hanji field.** The existing 3 `HanjiGlow` Panels, modulated | Core south face | 0 | 0 new |
| 5 | **The moon.** Untouched: the steady house mark | - | 0 | 0 |

- **Budget: 25 new parts and 8 new lights, none shadowed.** Section 18's count goes from 415 lights (252 shadowed) to
  423 (252).
- **Built state, with no client running:**
  - cans and kick wash at their rest brightness, `Kit.Light.HallRest` (0.4) of their Kit entry;
  - strips at `Kit.Light.HallStripRest` (Transparency 0.6).
  Build and the client both read these two values from Kit, and nothing copies them. The strip's 0.3 height comes
  from `KICK_H` less the kick's lip.
  A client without the script sees a calm, lit hall.
- **Plan.** The cans and segments are Plan values (`HALL_LIGHT_CANS`, `HALL_KERB_SEGMENTS`). The layout goes through
  `plans/render_plan.py` first, and its check gains a can-to-service-point clearance of at least 4.
- **The hanji panels.** `Hall.moonField` gains an optional argument that tags its Panels. Only the main floor's call
  (`Zones.Main.Hall`) passes it. G's call in Shophouse doesn't, so the context build is unchanged.

## Behaviour (the client layer)

`MixLights.client` (DalbitMix) and a pure `MixLightRules` (no Roblox API, offline tests) do all of this.
- **Inputs.** They read `ReplicatedStorage.HallMix` and `MixBeat` over `HallTrackData`.
- **Outputs.** They write only local light `Brightness` and strip `Transparency`.
- **Constants.** Every new number lives once, in `MixConfig.Lights`. The flash constants are read from `Kit.Detail`,
  never copied.
- **No server work.**

**When it runs.**
- **Gate:** the hall is streamed in, the player is on the main floor (z 20 to 68), and the player is within 120 studs
  of `DJ_FRONT`. That covers the hall, the lounge, the south dining and the stair.
- **Fade:** on entering the gate the lights fade from the built state over 1 s, and on leaving they fade back over 1 s.
- **Outside the gate:** nothing is connected.
- `RoomAt` is only planned (dj-workflow section 5) and isn't on main, so the gate doesn't use it.

**Level, L (0 to 1).** L is the room's effective bass on the analysis's absolute scale. There is no running-peak
normaliser.
1. Each deck contributes: bass curve, times LOW gain (linear), times the filter's pass at 100 Hz, times the fader,
   times the crossfader gain (the judge's formula).
2. The two decks' contributions are summed.
3. L = min(1, sum / `BassFull`). `BassFull` is the 95th percentile of the hall tracks' bass at full faders,
   computed from `HallTrackData` when `MixLightRules` loads, never stored. So it follows a track swap such as item
   97's.
4. L is smoothed one-pole: attack 1/`FLASH_CALM_RATE` (0.33 s), release 1 s. Under reduce motion the attack is 1 s
   and the release 2 s.

So L can't flash on kicks, and a LOW kill holds it down for as long as it lasts.
- **Curve gaps.** Across a gap in the curves, the last known L holds for up to 2 s, then falls to 0 over 1 s.
- **Test:** LOW killed on the only audible deck for 8 bars keeps L at or under 0.1 throughout.

**Beat pulses.**
- **Source.** A deck fires a pulse only on a grid beat its effective position crosses moving forward between two
  frames, while it is playing and audible (judge level over 0.1).
- **Re-anchors.** A re-anchor (CUE, a hot cue recall, a nudge release, a loop wrap or a load) moves the deck's last
  position to the new one without firing. So pressing CUE over and over, or a jump, fires nothing. A loop fires only
  the grid beats it plays through. LOOP 4 and LOOP 8 are the shortest loops, so a loop never fires faster than its
  beats.
- **Weight.** Deck d's weight w_d = level_d / (level_A + level_B), using the judge's deck level (rms-based, after EQ,
  filter, fader and crossfader). So the pulse hands over as the crossfader and faders move. If neither deck is
  audible, there are no pulses.
- **Height:** h = w_d × (0.5 + 0.5 L).
- **Shape:** rise over `FLASH_ON`, then decay with an e-fold of a quarter beat.
- **Merging.** Per fixture, pulses closer than 1/`FLASH_CAP_RATE` merge, and a merged pulse takes the larger height.
- **Room bound.** At most 2 pulses per beat of the louder deck (one per grid) and never more than `FLASH_CAP_RATE` a
  second per fixture, whoever is DJing.

**A clashing blend.** Each grid pulses on its own beats, at its deck's weight.
- Pulses closer than 1/`FLASH_CAP_RATE` (100 ms) merge, so the lights show a clash only at 100 ms or more of phase
  gap. The ear hears a flam from 20 to 30 ms. The lights are a coarse picture of a clash, not a meter.
- In phase, or within 100 ms, the two pulses merge into one.
- Out of phase by 100 ms or more, the room sees a flam: two pulses a beat.
- With the tempos apart, the pulses walk apart and back together.

There is no colour, word or rating; item 67 keeps ratings to the DJ.

**Phrase lift.** On each phrase line (32 beats) of the louder deck:
- **Lift envelope, per fixture:** rise over max(1 beat, 1/`FLASH_CALM_RATE`), hold 1 bar, fall over 1 bar.
- **Kerb run:** segment i of 8, counted from the booth north, starts i half-beats after the line. Each segment uses
  the lift envelope, rising over max(half a beat, 1/`FLASH_CALM_RATE`).
- **Hanji field:** the 3 Panels go from 0.6 to 0.9 (+50%), the only change they ever see.

**Brightness.** Each fixture's peak is its Kit entry (`HallCan` 2, `HallBoothWash` 1.5).
- **Cans and kick wash:** B = peak × min(1, rest + 0.25 L + 0.35 × max(pulse, lift)), with rest = `HallRest` (0.4).
  Rest (L = 0, no pulse) is the built value.
- **Strips:** Transparency = `HallStripRest` − 0.4 × max(pulse, lift, run), so 0.6 at rest and 0.2 at the most.

A full pulse lifts a can from 0.4 to 1.0 of its peak at most, and a phrase lift does the same over a bar. That is the
lift's size against a beat.

**No timing prompts.** The lights fire on beats as the position crosses them, never ahead of the grid. They show only
what the room hears, which is nothing the DJ's own meter and waveform don't already show.

**With no player DJ.** The house track drives the same rules, with heights halved:
- its track and position come from `SoundSync`'s hall zone, and its grid from `HallTrackData`;
- L comes from its bass curve times the `MusicRooms` level, and it pulses only while its rms times that level is
  audible, so it doesn't pulse where the hall's fader is 0.

With nothing playing, or no analysis, the lights stay at rest.

**Comfort.**
- **Reduce motion** is the existing setting (`Kit.House.ReduceMotion`). With it on:
  - no beat pulses and no kerb run;
  - L uses the slow attack above;
  - the phrase lift becomes a 2 s rise and a 2 s fall;
  - nothing changes faster than `FLASH_CALM_RATE`.
- **Without it,** every fixture keeps `FLASH_CAP_RATE`.
- No fixture goes above its Kit brightness. The hall's architectural light (shaft, pendant, seokdeung, moon) is
  never touched.

**Lightsticks in the hall.**
- `MixLights` publishes the pulse on one attribute, `HallPulse` (0 to 1), over a full-weight beat's height at the
  current L and scale, so a full-weight beat reaches 1 under the house track and the decks as ClubRig's `Beat` does
  (in a deck blend a beat's peak is its deck's weight). It sits on a client-made Folder, `HallLights`, under the
  LocalPlayer (a respawn clears PlayerGui, not the Player), both names in `MixNames`. The fixtures' own pulse
  heights are unchanged.
- `ProfileFxClient` tests each lightstick part's own position with the same pure gate predicate,
  `MixLightRules.inGate(position)`, as it calls `VenueHere.at` today, and reads `HallPulse` while it holds. The HOLO and UNBROKEN lightsticks then pulse
  with the hall's beat.
- Reduce motion holds them, as now.

## Performance

- **Writes.** About 27 values per frame at most: 2 washes, 6 cans, 16 strips and 3 panels. A value is written only
  when it changes by 2% of its range or more, so a steady hall writes almost nothing.
- **Cost.** Nothing is allocated per frame. There is one `RenderStepped` connection on a Scope, connected only inside
  the gate.
- **Events.** Beats and phrases come from the anchors and the grid, never from audio.

## Owners and process

- **Build (director-1's MOONLIGHT turn, under the merge rule):**
  - the fixtures and the `moonField` argument;
  - the Plan values through `render_plan.py`, with the clearance check;
  - the `Kit.Light` entries `HallCan` and `HallBoothWash`, with `HallRest` and `HallStripRest`;
  - the `BuildNames` keys.
- **Expected diff:** `building.sums` only (the Hall props and fit-out: 25 parts, 8 lights, the 3 Panels' tags).
  `context.sums` doesn't change.
- **README, in the same turn:** section 5's hall paragraph, section 9's fixture list, and section 18's count (415 and
  252 become 423 and 252).
- **Client (g2, DalbitMix):** `MixLights.client`, `MixLightRules` (with `BassFull` and `inGate`) and
  `MixConfig.Lights`. The Build turn
  adds the `BuildNames` keys it reads, so the client merges after that turn has landed.
- **Lightsticks:** `ProfileFxClient` belongs to DalbitProfile's owner. g2 sends it `HallPulse`'s name.

## Questions for the user (recommendation first)

1. **Colour.**
   - **Recommended:** warm only (255,196,140 and `Glow`). The hall keeps one warm colour, and ECLIPSE keeps the cool
     LED.
   - Alternative: the hall borrows LedWhite for the kick wash and kerb lines during player sets, a palette exception.
   - Not recommended: BlueLed or UvViolet, which are ECLIPSE's.
2. **Idle.**
   - **Recommended:** the house track's beat at half height.
   - Alternative: steady at rest.
3. **The flam.**
   - **Recommended:** show it.
   - Alternative: pulse on the louder deck only.
4. **Ceiling cans.**
   - **Recommended:** six.
   - Alternatives: two (x 68, y 16 and 32: 21 parts, 4 lights) or none (19 parts, 2 lights).
5. **Lightsticks in the hall.**
   - **Recommended:** yes. The HOLO LIGHTSTICK's description would read "pulses on the beat in ECLIPSE and the hall".
