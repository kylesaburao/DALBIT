# 5o atmosphere: design (b3)

Phase 5o's sound and day-night light for the ground district, the Sky Garden and the lifts, on branch `5o-atmos`
(b1's `5o` with main merged in), written offline: no Studio calls and no place writes. Every asset is from the
library survey `audio-candidates.md` (this folder) and none is auditioned; the user's Play review decides. b1 merges
the branch into `5o`.

## Ownership

| Concept | Owner | Users |
|---|---|---|
| Audio build helpers: wire, emitter, carrier, player, chain, spread | `Kit.Audio` (studio/build/Kit.luau) | Systems.Sound, Build.sizzle, Walls.swing's doors, LiftBuild's cars, DistrictSound, SkyGardenSound |
| The signals' phase schedule | `CarModel.signals`, `CarModel.phase` (b1's yes) | CarMotion (lamps), StreetSound (walk beeps) |
| The ClockTime lit rule (on from `at` to its dawn mirror, by `Kit.Atmosphere.Sun`) | `ReplicatedStorage.DalbitSky.SkyLit` | CityLights, DayNight |
| Outdoor zones | `Kit.Sound.Outdoor` (apart from `Kit.Sound.Zones`, which Systems.Sound builds from the building's points) | DistrictSound, SkyGardenSound |
| Outdoor lights' hours and off look | `Kit.Atmosphere.DayNight`, published on SkySync by DalbitSky | Kit.dayNight (build), DayNight (client) |

Moving the helpers left the built audio unchanged: the offline build gives the same parts, lights and audio (45
players, 148 emitters, 72 faders, 3 filters, 269 wires), and a full signature of every audio instance (path, order,
class, asset, volume, looping, autoplay, filter, roll-off, wire ends) matches the one before the move except that the
door players now set Looping and AutoPlay to false explicitly, the engine's defaults, so the place is the same.

CityLights stays the skyline's: it finds parts by name under the context and hides them by Transparency. DayNight is
a sibling script because its parts are tagged, stream in and out, and switch differently (lights' Enabled and a
Neon lens's finish, not Transparency); both take the hour rule from SkyLit.

## Street (DistrictSound, StreetSound)

DistrictSound.build(folder) runs from District.build after Traffic (b1's guarded call). Heights are
`DP.GROUND_Z + z`, as Shophouse's. Points sit a zone's `far` apart (`Kit.Audio.spread`: the rect cut into the
fewest cells no longer than that, a point at each cell's centre), SOUND_Z (5) over their floor.

| Zone | Points (count) | Asset | Volume | Roll-off (near / far) |
|---|---|---|---|---|
| Traffic | along the 11 streets' centre lines, over the road (106) | StreetTraffic 9112822203, Las Vegas Traffic 2 | 0.3 | 20 / 120 |
| Walla | along the 46 sidewalks (578), across the plaza's stone, forecourt, south, east and the pocket park (28), the sunken market at its floor (12), the transit stop (1) | StreetWalla 9112787153, Gas Town Canada 2 | 0.3 | 8 / 40 |

- **Cells (streaming).** A Wire needs both its ends on the client, so a zone's points are grouped by
  `Kit.Sound.Outdoor.cell` (400 studs): each cell is an Atomic Model `Sound_<zone>_<i>_<j>` with its carriers and one
  player per sound wired to them. A player streams in with the emitters it feeds, and a client holds only the nearby
  cells' players: 43 models, 43 players, 725 carriers (invisible, no collision).
- **Crossings.** Per signalled node (20) an Atomic Model `Crossing_<node>`: a carrier at each end of each of its
  crosswalks (116, the curbs), tagged `DalbitCrossing` with Node and Phase (the phase its walk heads follow, read
  from `DP.GROUND.nodes`), and one player of Crossing (9118777437, Scanner Beeps 10, 0.8 s, volume 0.4, near 3, far
  25), neither looping nor playing on its own. **The beep is a stand-in**: the library has no walk signal, Korean or
  other.
- **StreetSound** (client, cloned into `folder.Traffic` beside CarMotion with Kit's values as attributes):
  - Cars: one looping player per hum (TaxiHum 9125548429 and TaxiHumAlt 9125548393, the air taxis' two takes, at
    their 0.5) and an emitter on every car's body (near 6, far 60), the cars taking the hums in turn by their place
    in CARS; the roll-off is the pass-by. far is asserted inside TRAFFIC.car_range (700), so no parked car beyond
    CarMotion's reach is ever heard; every car carries its emitter all the time.
  - Beeps: each node's player beeps while its walk phase is green, every `Kit.Sound.Crossing.steady` (1 s) from the
    green's start, and while it flashes once at each change of the walk lamp (`2 x TRAFFIC.flash_hz` a second, as
    CarMotion flashes it), faster, as Seoul's signals speed up before the red. Beats come from
    `workspace:GetServerTimeNow()` and `CarModel.phase`, so every client beeps together; steady is asserted slower
    than the flash's beat.

## Sky Garden (SkyGardenSound)

SkyGardenSound.build(garden) runs at the end of SkyGarden.build (b1's guarded call). Per zone an Atomic Model
`Sound_<zone>` in the SkyGarden model with one player per sound wired to all the zone's emitters (29 carriers, 4
players).

| Zone | Points | Asset | Volume | Roll-off |
|---|---|---|---|---|
| Wind | along the west observation deck (SG.DECK), over its boards (4) | Wind 9114057128 (the portal's) | 0.4 | 10 / 60 |
| Water | along the reflecting pool (8) and at the stepping stones' middle (1) | GardenWater 9120557315, Water Fountain 2 | 0.2 | 6 / 40 |
| Garden | over the gardens east of the deck (16) | Birds 9112832297, Mountain Birds 2; Insects 9112835862, Night Ambience 1 | 0.3 each | 15 / 60 |

Birds and insects each run through their own fader, built at 1, tagged `DayNight` with Sound "day" or "night" and
FadeS 8. DayNight (client) sets the birds on while the sun is up and the insects from sunset to sunrise
(`SkyLit.lit(Sun.set, t)`, the same Sun values as the sky: no new hours), easing over FadeS when the hour crosses.

## Lifts

`Kit.Lifts.Hum = "LiftHum"` (9119131979, Shuttle Craft Mid Size Interior 1, 0.3: a steady cabin hum with no events;
the library has no clean lift motor) and `Kit.Lifts.Chime = "LiftDing"` (9114302479, the lobbies' chime, at its 0.4),
both Kit.Sound.Assets keys that LiftBuild builds with Kit.Audio.player (b1's request) and wires to the cab's emitter
(the Lobby zone's roll-off); Lifts plays the hum through a ride and the chime on arrival.

## Light groups on the day

A part tagged `DayNight` (`Kit.dayNight(part, onAt?)`) is lit from its hour to the hour's dawn mirror: its OnAt
attribute when given, else the hour of its light's kind (its Kit.Light child by name) in
`Kit.Atmosphere.DayNight.kinds`. Lit: lights on and a Neon part its own finish; off: lights off and a Neon part
`Kit.Palette.Water`, the dark lens the signal lenses show unlit.

| Group (kind) | Parts | On at | Off at | Why |
|---|---|---|---|---|
| Sky Garden (GardenLantern, GardenBollard, GardenStep, GardenUplight) | the jeongja's lanterns, the bollards, each flight's step slot, the pine uplights | Sun.set (18.00) | its mirror, Sun.rise (6.00) | the garden at the junction lights as the sun goes down the corridor |
| Street (StreetLamp, Lamp) | the district's street lamps, the transit shelter's light, the market stalls' lamps | the Blue key (18.45) | its mirror (5.55) | last, when every lit skyline floor is on (ContextPlan.CITY.full_by), so the city wakes from the towers down to the street; DalbitSky asserts the street is not earlier |
| Lit all day (OnAt `allDay`, 0) | shop light boxes (SignLight), the glow behind the other shopfronts (ShopGlow), the six interiors' lights (ShopDown, ShopCase, ShopLantern, ShopTask) and glow strips (HoodGlow, CaseGlow), the near towers' street lobbies (LobbyGlow), the G hall's ceiling (CeilingGlow), Dalbit's canopy (CanopyGlow) | always | never | shops and lobbies are open; 0 is ClockTime's first hour, so SkyLit has them lit at every hour |
| Not here | signal lamps | CarMotion | | the phase schedule |

The tower floors keep CityLights' wake (17.75 to 18.45 by hash). DayNight finds tagged parts as they stream in
(GetInstanceAddedSignal) and drops them as they stream out; only the client's copies change, so no snapshot does.

## Interfaces with b1

- b1's guarded calls: `DistrictSound.build(folder)` at the end of District.build (after Traffic), and
  `SkyGardenSound.build(garden)` at the end of SkyGarden.build (48b6c68).
- b1's yeses: the phase schedule moved into CarModel (CarMotion unchanged in behaviour, tests/carmodel.luau 36 pass);
  StreetSound cloned into `folder.Traffic`; LiftBuild on Kit.Audio (same instances, names and order; lifts.luau
  passes); heights `DP.GROUND_Z + z`.
- Tag lines only, after b1 said the files were quiet: District (stall, shelter and street-lamp lights) and SkyGarden
  (lantern, bollard, step-light and uplight lights); then Shops and, once b1's 5o-buildings landed (22695e5),
  Shophouse (the all-day group). Untagged and lit all day as well: the G lift lobby's ceiling (Build.Core's) and the
  hall's wordmark washes (Fitout.wordmark's), built by the Building's shared constructors.
- The lift chime as an asset key (b1's request): `Kit.Lifts.Chime = "LiftDing"`, built by `Kit.Audio.player`, so it
  plays at the asset's volume; the car record's `chime` is always set.

## Checks (offline)

- `python3 studio/gates/tests/build_mock_test.py`: ALL PASS, the same counts (it now prints the audio by class).
- `luau studio/context/tests/district.luau -a "$(cat studio/build/Kit.luau)" "$(cat studio/context/District.luau)"`:
  ALL PASS; with `"$(cat studio/context/DistrictSound.luau)" "$(cat studio/context/SkyGardenSound.luau)"` added it
  also runs both sound builds: every sound model Atomic, every wire's ends inside its own model, one player per
  street zone cell and per signalled node, every crossing carrier tagged with Node and Phase, the street script
  cloned with its attributes, the garden's day and night faders tagged; and every tagged light has its hour.
- `luau studio/context/tests/carmodel.luau`, `luau studio/lifts/tests/lifts.luau`, `luau studio/lifts/tests/run.luau`:
  pass.

## What Play must verify

- **Street walk-listen** (day and night): the traffic bed along a street and fading off it; walla on the
  sidewalks, the plaza, the transit stop and in the sunken market; no gap or loud seam between cells; that the
  district's cells stream in with their players (a Wire's ends both present; no "Wire target missing" in F9).
- **Cars:** a car's hum heard passing on the sidewalk, moving with the car, alternating takes; no hum from cars far
  off; the level against the traffic bed.
- **Crossings:** each node beeps through its walk green and faster through the flash, silent otherwise, in step on
  two clients; audition the stand-in tone (and its 0.8 s length at the flash's 0.5 s beat).
- **Sky Garden:** wind on the deck, water by the pool and the stones, birds by day; at sunset the birds ease out and
  the insects in, the reverse at sunrise, and on a staff jump (Sunrise, Night).
- **Lifts:** the ride's hum through a ride, the chime on arrival and its level against the lobbies' LiftDing (which
  still sounds every 30 to 90 s in the 150 and 151 lobbies).
- **Lights:** the garden lights at sunset and the street lamps at Blue, off at the mirrors; a lamp lens dark by day;
  a staff jump to Noon and to Night switches them at once; parts streaming in mid-dusk arrive in the right state;
  shops lit all day.
