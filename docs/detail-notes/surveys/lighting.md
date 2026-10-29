# 5c lighting survey: lower HWA downlights and the ECLIPSE rig (read-only)

Repo: /Users/kyle/Desktop/k-bbq-roblox at HEAD 1fb7315 "Pass phase 5b; add the phase 5c detail
refinement prompt". That is the director's commit after fb73d85 (BA1's context follow-up: the NE-a
greens and the Context literals), which follows b94251c (5b). The working tree was clean when read;
the session-start `git status` was stale. This is the state brief §0 describes. The director still
says when BA2 is released. No repo or Studio writes.
Coordinates are plan (x, y, z): world = (x, z, -y) (Kit.world; HANDOFF "World mapping").
Light positions below were derived from `studio/snapshots/building.txt` (its `at` field = the
parent part's world position) and checked against the Build code.

NOTE: `docs/prompts/08-detail-refinement.md` changed while I was reading it. It now has §2 item 7
(the 5c interview: "choose the colour values (violet, oatmeal, charcoal) yourself and show them at
the end"; "the club rig first") and item 8 (more lit ECLIPSE/HWA fixtures and a client flicker
script). The part cap is now **80,000** total (Dalbit up to 71,070). Item 6 still says "confirm the
value [of violet] through me"; item 7 says choose it yourself and show it at the end. Ask the
director which applies.

---

## 1. Kit.Light (studio/build/Kit.luau:137-176) and the 5b totals

Colours (Kit.luau:137-141):
- `Kit.LightColor = rgb(255,196,140)`: the default for every light.
- `Kit.LightColorSeated = rgb(255,176,112)`: SeatResponse warms a hood to this.
- `Kit.LightColorEmber = rgb(255,156,84)`: fire.
- `Kit.LightColorLed = Kit.Palette.LedWhite[2] = rgb(222,228,236)`: ECLIPSE white.
  The palette entry is `LedWhite = { Neon, rgb(222,228,236) }` (Kit.luau:75).
- There is no violet anywhere yet. A violet light colour can be a `Kit.LightColor*` constant
  without touching the palette. A violet Neon lens part would need a new `Kit.Palette` entry
  (frozen; user's yes).

`Kit.light(part, kind, face)` (Kit.luau:699-717) builds `Instance.new(spec.class)` named `kind`,
sets `Color = Kit.LightColor` and `Shadows = true`, copies every spec key except `class`, takes an
optional face override, and parents the light to the part.
Defaults that no entry overrides are Roblox's: Angle 90 for SpotLight and SurfaceLight, Face Front.

| Entry | Class | Face | Bright | Range | Angle | Colour | Shadows | Where | Count |
|---|---|---|---|---|---|---|---|---|---|
| HoodLight | SpotLight | Left (hood axis = local X) | 3 | 16 | 60 | warm | yes | every hood (main 26, wing 8, **lower rooms 8**) | 42 |
| EmberLight | PointLight | - | 1.2 | 8 | - | ember | yes | every grill table (**8 lower rooms**) | 48 |
| RaftDown | SurfaceLight | Bottom | 0.3 | 25 | 90 | warm | yes | oak rafts (main floor) | 21 |
| Soffit | SurfaceLight | Bottom | 0.6 | 52 | 90 | warm | yes | portal soffit | 3 |
| WordmarkWash | PointLight | - | 1 | 3 | - | warm | no | main hall | 2 |
| Trough | SurfaceLight | Bottom | 1.5 | 12 | 90 | warm | yes | kitchen | 1 |
| CaseGlow | SurfaceLight | Bottom | 1 | 6 | 90 | warm | no | butcher case | 1 |
| Lamp | PointLight | - | 1.2 | 8 | - | warm | yes | main lounge, **bar lounge 5**, UMBRA | 25 |
| LobbyCeiling | SurfaceLight | Bottom | 1.5 | 24 | 90 | warm | yes | lift lobbies (one per floor) | 2 |
| Shaft | SurfaceLight | per side | 0.6 | 16 | 90 | warm | yes | stair light shaft (4 sides, z -0.2..68) | 4 |
| **Cove** | SurfaceLight | Top | 5 | 20 | 180 | warm | yes | **HWA coves** | 5 |
| **BackBar** | SurfaceLight | Bottom | 2 | 6 | 90 | warm | no | **glass bar 3**, UMBRA 3 | 6 |
| **TrenchEmber** | SurfaceLight | Top | 2 | 10 | 90 | ember | yes | **communal trench** | 1 |
| Chandelier | PointLight | - | 1 | 16 | - | warm | yes | UMBRA | 10 |
| Sconce | SurfaceLight | out from wall | 0.6 | 8 | 90 | warm | yes | UMBRA | 9 |
| Panel | SurfaceLight | out from wall | 0.6 | 8 | 90 | warm | no | UMBRA banquette | 3 |
| **Strip** | SurfaceLight | Bottom | 1 | 16 | 90 | LedWhite | yes | **ECLIPSE overhead strips** | 9 |
| **RailStrip** | SurfaceLight | Top | 0.5 | 6 | 90 | LedWhite | no | **ECLIPSE VIP rails** | 4 |
| **Led** | SurfaceLight | block side | 0.5 | 4 | 90 | LedWhite | no | **ECLIPSE DJ console, service-bar front** | 2 |
| **BackBarLed** | SurfaceLight | Bottom | 1 | 6 | 90 | LedWhite | no | **ECLIPSE service back-bar** | 3 |

Lower HWA kinds: Cove, BackBar (glass bar), TrenchEmber, Lamp (bar lounge), and HoodLight plus
EmberLight (private rooms). The lower LobbyCeiling and Shaft sit at the edge of HWA.
ECLIPSE kinds: Strip, RailStrip, Led, BackBarLed: 18 lights, 9 of them shadowed (the strips).

**Totals at 5b: 201 lights, 180 casting shadows.** Sources:
- the snapshot: 201 `light` lines, 180 with `shadows true` (grep);
- the last line, `count 7931 checksum 259199450`;
- README §9 and §18; DECISIONS "Made while building (phase 5b)"; DIRECTOR-HANDOFF 2026-10-28
  review.

The per-kind counts above sum to 201, and the shadowed kinds sum to 180.

---

## 2. Lower HWA now: every light per area, and the ceiling

### Ceiling and structure
- `Z_LOWER = 0` and `Z_LOWER_CEIL = 16` (plans/render_plan.py:196-197).
- The HWA ceiling is one flat finish skin, `CeilingHwa`, `Kit.box` from z 16 to 16.2
  (`FINISH_T` 0.2). It covers `{po, po, ix, P1}` = x 3.3..145, y 3.3..236.7, minus the stair VOID
  (48,52,88,92) and the CORE (44,116,92,164) (Build.luau:584-591, `Systems.Lower`).
  Above it is the main slab, 16.2..19.8. `Slab_ChannelRecess` cuts the slab top down to 18.7 under
  the main-floor water channels at x 32-36 and 100-104, y 6..92. So only the 0.2 skin can be
  recessed without cutting into the slab.
- The skin is Charcoal: Concrete rgb(86,82,78) (`Kit.Finish.HwaCeiling`).
- **There are no coffers, rafts or bulkheads in HWA.** Only the coves hang from the ceiling, plus
  the private-room hood rods.
- Cove (`Fitout.cove`, Fitout.luau:820-832):
  - a ledge `COVE_D` 1.5 out from the wall, its underside at z 15 (`COVE_DROP` 1), `COVE_T` 0.2
    thick;
  - a lip to z 15.5;
  - a Glow strip `GLOW_W` 0.3 wide at z 15.2..15.3, carrying the Cove light.
- Other ceiling heights in HWA:
  - private rooms: the same skin at 16. Their walnut walls run z -0.2..16.2; the screens reach
    `DOOR_H` 10 with the shell's head panel above.
  - glass bar: glazed to 16.
  - lift lobby (inside the core): +14.
  - under the stair landing: walk-under headroom 9 (`Z_LANDING` 10, `LANDING_SLAB` 1).
  - the VOID is open to the main floor.
- Columns in HWA (`COL_R` 8): A1 (20,20), A2 (20,120), A3 (20,220) inside north room 1, B1 (120,20),
  B3 (120,220) inside north room 4, and the cruciform B2 at (120,120) (arms 16 thick, span 32).
- Hood rods: `D.ROD` 0.3 square, from the hood top z 12.2 to the ceiling at 16, over each room
  table (Furniture.luau `hood`). `HOOD_Z = (8.2, 12.2)`.

### Lights per area (plan x, y, z; parent part)

| Area | Light | Plan position | Parent part | Notes |
|---|---|---|---|---|
| Glass bar, BAR_GLASS (42,5,94,40) | BackBar ×3 | (68, 5.65, 5.4 / 7.4 / 9.4) | `Glow` strips in the back-bar shelf slots (`Fitout.backBar`, Fitout.luau:726) | no shadows; range 6 |
| Communal, COMMUNAL (44,181,124,187) | TrenchEmber ×1 | (84, 184, 2.0) | `Ember` bed, trench x 46..122 (`Fitout.emberTrench`, :782) | Top face, 2/10, ember colour, shadows |
| Bar lounge | Lamp ×5 | (110,62), (132,62), (110,84), (132,84), (120,158), all z 2.35 | `LampShade` (`Fitout.lamp`, :371) | groups at LOUNGE_GROUPS (108,60) (130,60) (108,82) (130,82) (118,156); lamp at g + (2,2) |
| North rooms (front y 204) | HoodLight + EmberLight ×4 | (39,220), (61,220), (83,220), (102,220); hood z 10.4, ember z 2.0 | `Hood` union / `Ember` cylinder | tables 8×5, long axis x |
| West rooms (front x 36) | HoodLight + EmberLight ×4 | (20,56), (20,88), (20,151), (20,181); same z | same | long axis y |
| Coves | Cove ×5 | (119, 6.15) south wall x 94..144; (142.85, 104.5) bar-lounge wall y 6.5..202.5; (74.5, 202.85) north room fronts x 5..144; (37.15, 72) west fronts y 40..104; (37.15, 166) west fronts y 136..196; all z 15.25 | `CoveGlow` | Top, Angle 180, 5/20, shadows |
| Corridors / lanes | none of their own | - | - | lit only by the coves above and spill from fixtures |
| Edge: lift lobby | LobbyCeiling | (68, 134.5, 14.25) | lobby ceiling | 1.5/24, inside the core |
| Edge: stair shaft | Shaft ×4 | core (63,65)-(73,89), z -0.2..68 | shaft `Core` | 0.6/16, one per side; lights the stair foot |

Lower HWA proper has **30 lights** (3 BackBar + 1 TrenchEmber + 5 Lamp + 8 Hood + 8 Ember + 5 Cove),
27 of them shadowed. With the lower lobby and the shaft it has 35.

Key positions, from Plan.luau:
- `BAR_COUNTER (50,20,86,23)`; `BAR_STOOLS` x 53..83 every 5, at y 26; `BACK_BAR (44,5,92,8)`.
- `COMMUNAL_STOOLS` x 46.5..121.5 every 5, rows at y 178.5 and 189.5.
- Lanes:
  - core to the south stools: 13.4;
  - north stools to the room fronts: 13.4 (y 190.6..204 built);
  - target "north private rooms (front)" at (74,198), width 12;
  - "communal counter (south side)" at (84,170), width 12.

What the captures show:
- `docs/lighting-captures/build/final/lower-01..05` are the recaptures after LS14 (timestamps
  20:19-20:20; SESSION-LOG §20: "still dark between the fixtures, as the recaptures show").
- lower-03: the cove lights a thin band of ceiling only, the trench glows, and the stools, floor
  and room fronts are near black.
- lower-04: the lamp pools reach only their own tables.
- lower-05: the hood pool lights its table; the corridor and the screens are black.
- lower-01: only the lift lobby reads.
- lower-02: only the three back-bar shelf glows read. The counter, the stools, the floor and the
  glass enclosure are near black.
- lower-05b (inside north room 2): the hood pool lights the table top, the settings and the chair
  backs nearest it. The room's walls, the floor beyond the table and the corners are black. A faint
  cove line shows through the screen.

ECLIPSE captures:
- lower-06 (vestibule): black. Only the strips and one rail strip show through the inner door.
- lower-07 (pit): the strips are bright lines overhead. The pit floor, the rail and the walls are
  near black, so the strips don't light the floor.
- lower-08 (DJ): the console's LED line is the only light. The speakers, the DJ spot and the plinth
  are black, and the glass behind reads faintly.
- lower-09 (VIP, looking south from the pit): the nine strips and the four rail strips glow. The
  booths and tables are dark grey, the floor black.
- lower-10 (service bar): the counter LED and the back-bar LED lines glow, the bottles are dim, and
  the rest is black.

The VIP ledge and the DJ, both scan targets, are lit at present only by their own edge LEDs.

Placement constraints for downlights, from the code:
- the coves occupy the 1.5 band along each run above;
- the hood rods stand over each room table;
- the void and the core have no ceiling;
- the glass bar's glass runs to the ceiling at x 42, x 94 and y 40;
- the room walls run to the ceiling.

### Precedent for a hidden downlight
`Raft.raftLights` (studio/build/Build/Raft.luau:114-125):
- a `RaftDownlight` carrier, `P.Invisible` (Transparency 1, decor), `CARRIER_T` 0.1 thick, with
  `Kit.light(down, "RaftDown")`, a SurfaceLight on the Bottom face;
- it must cast shadows so it doesn't light the floor below through the slab (Kit.luau:151;
  DECISIONS LS6).

The soffit lines are the same, on `LightCarrier_*` carriers. For HWA, an invisible carrier just
under the skin (z 15.9..16) needs no CSG. A visible recessed can would need a hole in the skin
(`Surfaces.minus` holes, as `skin()` already takes) plus trim. README §9 requires hidden
architectural light (quoted below).

---

## 3. README §9 rules for the lower floor (quoted) and the 5b numbers

studio/Workspace.README.lua §9 LIGHT:
> Rule: All architectural light is hidden: coves, wall washers, glowing panels, the light shaft. The only visible fixtures are the grill hoods / pendants and a few small brass lamps; in UMBRA only, its chandeliers and small gold lamps (U2). One warm colour temperature everywhere except inside ECLIPSE (below).
> Mood by zone: Main floor bright and open; lower floor dark and intimate; club and speakeasy dimmest.
> Light colour: 255,196,140 (about 2800 K) for every light; a seated hood warms to 255,176,112. The one exception is fire: grill ember PointLights are 255,156,84.
> ECLIPSE: The one zone exception, inside the club only: white-only LED strips overhead, running north-south across the room, with rave motion (strobes, chases, pulses) driven by the music (DECISIONS F14): nine exposed LedWhite Neon strips flush under the ceiling, each with a white SurfaceLight (Kit.LightColorLed, the LedWhite colour), looped by the StripMotion script on each client, which scales each lit strip and its light by the level of the club's set. The flush door keeps them unseen from HWA.
> Neon: The only self-lit material. Use it only recessed and at low value (Glow and Embers in section 7); real illumination comes from SurfaceLight / SpotLight / PointLight. The exceptions are ECLIPSE's exposed LED strips (F14) and UMBRA's chandelier cores.
> Fixtures: Every light is built by Kit.light from its fixture type's Kit.Light entry (class, brightness, range, angle, face, shadows) ... 201 lights, 180 of them casting shadows; small accent lights (a few studs of range, or behind fabric) cast none. A part with a light inside it casts no shadow (lamp shades, chandelier cores), or it would box the light in.
> Lighting (Lighting service): FROZEN since kit lock ... LightingStyle Realistic (local lights cast shadows), PrioritizeLightingQuality on ... Brightness 2.2, Exposure -0.3, Ambient 37,34,32 ...

README §6, HWA coves:
> Charcoal cove ledges under the lower ceiling (COVE_DROP, COVE_D) along the bar-lounge wall, the south wall east of the glass bar, the north room fronts and the west room fronts, each with a hidden light on its glow strip that washes the ceiling.

Brightness targets: **none are numeric.** No lux or luminance targets exist. The target is the
qualitative "lower floor dark and intimate" (brief 08: "dark and intimate, but readable"). The 5b
lower-floor history:
- Cove 1/10/90° lit a band about 1.4 wide, so it went to 3/20/180° (notes, build log).
- The bar lounge was near black at Cove 3, so it got lamps.
- LS14 (the user's answer to "HWA near black"): "Brighten existing fixtures" (rec):
  - Cove 3 → 5;
  - BackBar 1 → 2;
  - TrenchEmber 1.2/8 → 2/10;
  - Lamp 0.8 → 1.2.
  It was still dark; hidden ceiling downlights were the next option (HANDOFF open items;
  DIRECTOR-HANDOFF: "lower HWA's darkness is fixed in 5c by BA2 with hidden ceiling downlights").

RenderCPU in Play (ms; the GPU is unmeasured in Studio):

| View | Soft, no lights | Realistic, no lights | 147 shadowed test lights | Final (201 / 180) |
|---|---|---|---|---|
| lower HWA | 6.94 | 7.31-7.37 | 8.24 / 8.41 | 7.93 / 7.88 |
| bar lounge | - | - | - | 7.88 / 7.86 |
| private room | - | - | - | 7.88 / 5.60 |
| ECLIPSE pit | 7.16 | 7.62-7.74 | 8.50 / 8.67 | 7.94 / 7.86 |

Other notes from docs/lighting-sound-notes.md:
- Ember shadows alone cost about +0.1-0.2 ms CPU.
- Research: no documented light cap; shadowed lights cost far more; Range is capped at 60 (staff
  post); narrow SpotLight (<120°) < SurfaceLight << PointLight in cost; clients below graphics
  quality 4 drop shadows.
- README §19 lever: "turn shadows off by class in Kit.Light (embers first, then lamps, then raft
  downlights)".
- The user's published-client F9 / MicroProfiler check is still open.

The 5c brief drops the frame-time gate, but asks for the shadowed-light total and the movers to be
added to the F9 check.

---

## 4. ECLIPSE: strips, pit, ceiling, rig positions, StripMotion

### Geometry (Plan.luau / render_plan.py)
- **Ceiling:** `CeilingEclipse` skin z 16..16.2 over `{ix, py, P1, P1}` (x 145..236.7,
  y 81..236.7), Black SmoothPlastic rgb(18,18,18).
- **Strips** (`Zones.Lower.Eclipse`, Build.luau:1478-1508):
  - 9 `Strip` parts at `ECLIPSE_STRIP_X` = 178, 182, ... 210 (pitch 4 over the pit's width).
  - Each is `GLOW_W` 0.3 wide, from y `ECLIPSE_STRIP_Y` = (82, 237), clipped by `inMullions` to
    82..236.7.
  - z 15.9..16 (`DIFFUSER_T` 0.1): **flush under the ceiling. There is no hung rig, truss or
    hanger.**
  - LedWhite Neon, decor, each carrying a Strip SurfaceLight (Bottom, 1/16, shadows).
  - The model is `Strips`, with ModelStreamingMode Atomic, inside the Eclipse zone folder
    (Building/Lower/Eclipse).
  - It holds the 9 strips plus the StripMotion clone and its `Music` ObjectValue.
  - The gaps between strips are 3.7 clear. Their centres are **x 180, 184, 188, 192, 196, 200,
    204, 208: eight gaps, one per head.**
- **Dance pit** `DANCE (176,134,214,206)`:
  - two 1-stud risers: a `DANCE_STEP` 3-wide step at -1, and the floor at -2 over
    (179,137,211,203);
  - PolishedBlack Marble rgb(24,24,26), refl 0.25;
  - a glass rim rail (`BALUSTRADE_H` 3.5 above the club floor) with openings at the west axis
    y 164..176 and at x 189..201 on the north and south sides; none on the east side (the DJ).
- **Clear heights:** ceiling 16. Over the pit floor that is **18**, over the step 17, over the club
  floor 16, over the VIP ledge 15.
  - The strip lights' range 16 from z 15.9 ends at z -0.1, so **they cannot reach the pit floor
    (-2)**. lower-07 shows the pit floor black, with the strips only rim-lighting.
  - A head or strobe hung about 2-3 under the ceiling sits about 15-16 above the pit floor; the
    VIP ledge centre (186,104) is about 30-50 away in plan from pit-centre heads.
  - Both are within the 60 range cap.
- **DJ:**
  - `DJ_CLUB (223,158,227,182)` on `DJ_PLATFORM (223,150,237,190)`; plinth top z 1
    (`DJ_PLINTH`); console top z 4.6.
  - The console's LED is on its pit (west) face at (222.95,170,4.45).
  - Speakers (223,150..156) and (223,184..190) run to z 13 (`SPEAKER_H` 12).
- **VIP ledge** `(166,82,206,126)` at +1, with rail strips on top of its rails (z 4.5).
  - VIP booths at x 174 and 190 (`BOOTH` 16), backs on the partition.
- **Service bar** `(155,194,158,224)`; back-bar `(146,192,149,226)`.
- **Columns:**
  - C2 (220,120) spans x 212..228, y 112..128.
  - C3 (220,220) spans x 212..228, y 212..228.
  - Both stand just east of the last strip (x 210). Heads near x 208 should keep clear of them in
    pan.
- **Club box** (ClubMuffle's inside test, Build.luau:683-685): world of plan (144, 80, 0) to
  (240, 240, 20).
- **Where 8 heads and strobes can hang:**
  - One head per strip gap (x 180..208), either staggered in y over the pit (y 134..206) or as two
    rows of four (for example y ≈ 152 and 188, alternate gaps).
  - Strobes can share the remaining gap and y slots, or sit on the strip lines between heads.
  - Everything hangs from the ceiling at 16, between the 0.3 strips (3.7 clear each).
  - To read as "hung in the strip rig", a rig needs new geometry: hangers or a truss, since none
    exists. Its positions go in render_plan.py.
- **Lights:**
  - Movers: SpotLight on a tilt part, so client CFrame changes carry the pool.
  - Strobes firing down: a SpotLight or SurfaceLight facing down, with range ≥ 18 to reach the pit
    floor.

### StripMotion (studio/build/Build/StripMotion.client.luau)
- **Template.** A Script with RunContext Client, disabled, stored as a child of the Build module.
  Build clones it into the `Strips` model, sets attributes and `Enabled = true`
  (Build.luau:1497-1508).
- **Attributes** (from Kit): `Step` = STRIP_STEP 0.08, `Strobe` = STRIP_STROBE 0.06, `Pulse` =
  STRIP_PULSE 1.6, `Mode` = STRIP_MODE 8, `Dim` = STRIP_DIM 0.85, `PeakFall` = STRIP_PEAK_FALL 0.5,
  `Quiet` = STRIP_QUIET 0.0001, `LitBrightness` = Kit.Light.Strip.Brightness.
- **Music.** The ObjectValue `Music`, a child of the script, points to
  `Building.Sound.Sound_Eclipse.MusicEclipse`: the AudioPlayer, asset 132406979286759 "Modern
  Techno Instrumental Mix". `CLUB_SOUND = {"Eclipse","MusicEclipse"}` (Build.luau:129).
  - The player's chain is player → AudioFader → AudioFilter → 7 emitters (ClubMuffle sets the fader
    and filter per client).
  - The analyzer taps the player before the fader, so muffling and distance don't change the beat.
  - **Build-order dependency.** `Zones.Lower.Eclipse` resolves
    `f.Parent.Parent.Sound["Sound_Eclipse"]["MusicEclipse"]` at build time (Build.luau:1475 comment:
    "driven by the club's set, so Systems.Sound comes first"). A rig script given the same `Music`
    ObjectValue has the same dependency: Systems.Sound must be built before the rig, or the value
    is nil.
- **How it finds its strips.** `script.Parent:GetChildren()`, keeping each child that **IsA
  BasePart**, sorted by Position.X. Each strip's light is `FindFirstChildOfClass("SurfaceLight")`.
  - No tags, no attributes and no names are used.
  - **So a BasePart parented directly into `Strips` would be driven as a strip.** Put heads and
    strobes in their own model, or in sub-Models, which GetChildren doesn't descend into.
  - A separate model needs `ModelStreamingMode = Atomic` as well. StreamingEnabled is on, and
    StripMotion first gathered no strips until Strips was made Atomic (notes, Play check 1).
- **Analyzer.** It creates its own `AudioAnalyzer` (SpectrumEnabled false) under the script, wired
  by a new `Wire` from `script.Music.Value`. It reads only `analyzer.RmsLevel`.
- **Loop.** On `RunService.RenderStepped`:
  - `peak = max(level, peak*(1-fall)^dt)`;
  - `beat = peak < quiet and 1 or level/peak`;
  - mode = chase, strobe or pulse in turn, `Mode` s each;
  - `t` from `os.clock()` at script start, **so it is not synced between clients** (TaxiMotion
    uses `workspace:GetServerTimeNow()`);
  - per strip `on = mode(t % Mode, i) * beat`, `Transparency = Dim*(1-on)`,
    `light.Brightness = Lit*on`.
  - Nothing replicates.
- **Sharing the analysis with a sibling script.** Nothing is exposed today: the analyzer is local to
  StripMotion. Options:
  - (a) The sibling makes its own AudioAnalyzer wired from the same `Music` player. An AudioPlayer
    can feed several Wires, and the player already feeds the fader. It could enable
    `SpectrumEnabled` and call `GetSpectrum()` for kick or drop detection.
  - (b) StripMotion publishes `level`, `peak` or `beat` as attributes on a shared instance, for
    the rig script to read.
  - (c) One script drives both.
- **Cue hook for phase 6.** For example a `Cue` attribute on the rig model, set on the server so it
  replicates, read by the client through `GetAttributeChangedSignal`. Using
  `GetServerTimeNow()` would keep players in step. These are proposals; nothing exists yet.
- **FLASH-RATE FLAG.** The existing strip strobe toggles every `STRIP_STROBE` 0.06 s, a period of
  0.12 s, which is **≈ 8.3 flashes per second**. That is above the brief's 3/s cap "for strobes
  and head flashes alike".
  - The brief doesn't say whether the cap covers the existing strips. Ask the director.
  - Chase: each strip lights once every 9 × 0.08 = 0.72 s (≈ 1.4/s per strip).
  - Pulse: 1.6 s.

### F14 and related, quoted (docs/DECISIONS.md)
- B3: "**Club-only exception**: cool moonlight-white and controlled, music-driven light inside
  ECLIPSE only, invisible from HWA and UMBRA (README §9)."
- F14: "**Rave treatment** (user's own answer): parallel overhead LED strips running
  **north–south** across the room, **white only** with rave motion (strobes, chases, pulses),
  driven by the music. Supersedes B3's "corona" wording; the white-only, club-only,
  invisible-from-HWA/UMBRA limits stand."
- F15: "**All black, strips only** (rec): matte black walls, ceiling and floor; pit floor black
  polished stone reflecting the strips."
- F16: "**Black with white edge light** (rec): a thin cool-white strip along the VIP rail and the
  service-bar edge."
- Phase 4 item 3: "ECLIPSE strips (F14) | **Strips plus a white-only motion script now (rec)**:
  chase, strobe and pulse on a loop; hooked to the music in phase 5b/6."
- LS9: "**5b**: a client StripMotion scales each lit strip and its light by the club set's level
  (an AudioAnalyzer off its AudioPlayer, before distance, so every player sees the same beat)."

Brief 08 §2.6 amends F14 for the new fixtures only: "white plus one accent, violet/UV ... the
strips stay white." F15's "strips only" and README §9's ECLIPSE and Neon lines will need amending
for the heads, strobes and any violet lens.

---

## 5. Snapshot.luau: how lights are recorded (studio/build/Snapshot.luau)

- One line per `Light` descendant (`d:IsA("Light")`):
  `light <ClassName> rgb <r,g,b> brightness <b> range <r> angle <a|-> face <Face|-> shadows <bool> at <parent position|->`.
- Angle and Face are written only for SpotLight and SurfaceLight; a PointLight shows `-`.
- `at` is the **parent BasePart's world Position**. A light under an Attachment or a Model gets
  `at -`, which loses its position, so parent lights to parts.
- **Not recorded:** the light's Name, `Enabled`, the part's Name, Range units, or anything about
  scripts and attributes. A disabled light looks the same as an enabled one, and a cue attribute
  or motion script doesn't show.
- Parts are recorded by class, material, colour, transparency, reflectance, anchored, collide,
  touch, CastShadow, Position, Size and Orientation.
- So a head's **rest pose** (yoke and head CFrames on the server) and its SpotLight at the Kit
  values are what the snapshot shows. Client motion never replicates, so the snapshot stays stable,
  as it does with TaxiMotion.
- Lines are sorted and nameless; the last line is `count <n> checksum <sum>`.
- Each new light adds a `light` line. Each new carrier or fixture part adds a `part` line.

---

## 6. Open items and user feedback on lighting

- README §19:
  - "Lighting cost on players' devices: Studio reads only RenderCPU (7.9 ms in every zone with all
    201 lights, 180 casting shadows, and sound); shadow maps cost mostly GPU, which reads 0 in
    Studio. The user checks a published client with F9 / MicroProfiler; if it is heavy, turn
    shadows off by class in Kit.Light (embers first, then lamps, then raft downlights). Clients
    below graphics quality 4 drop shadows themselves."
  - Private-room screens: the glow on occupancy is phase 6 (LS12).
  - The channel water still reads dark.
  - Deferred: UMBRA's Charcoal ceiling between the coffers.
- HANDOFF open items: "the lower floor's HWA still dark between its fixtures (hidden ceiling
  downlights are the next option)"; the published-client GPU check.
- DECISIONS LS14: HWA brightened, existing fixtures only (above). LS0: the user chose **more
  contrast** and **maximum fidelity** (shadows wherever they look better).
- DIRECTOR-HANDOFF:
  - 2026-10-28 review: "Open: lower HWA reads near black between fixtures (lower-03 communal
    grill)".
  - The user's answer: "lower HWA's darkness is fixed in 5c by BA2 with hidden ceiling
    downlights".
  - The club-lighting interview, as in brief §2.6.
  - The 5c interview: "club rig first (against rec)".
- Brief 08 §2.8 adds more lit fixtures:
  - ECLIPSE: edge-lit white banquettes, a lit champagne wall, a lit ECLIPSE wordmark photo wall,
    a lit bottle wall, speaker stacks at the 7 sound positions;
  - HWA: a lit dry-aging cabinet and a lit soju/makgeolli fridge;
  - a client flicker script for embers, candles and lamps ("the snapshot records lights at rest").
- Observation, not investigated: lower-10 (camera (175,209,6) → (152,209,4)) shows a small warm
  glow at the top of the bar-lounge wall above the service back-bar. It may be HWA cove light (the
  cove at x 142.85, z 15.25) leaking at the wall/ceiling junction into ECLIPSE.
- Stale text: README §18's last paragraph still lists the phase 4 backups `Building_Phase4` and
  `DalbitBuild_Phase4` in ServerStorage. SESSION-LOG §20 and HANDOFF say they were deleted at the
  user's yes.
