# 5d sound design (b3, offline stage)

Status: every proposal answered by the user (rounds 1 to 4, DECISIONS 5d-1 to 5d-17, all as recommended) and
written offline on 5d; untested until b3 holds the place. Asset survey: `audio-candidates.md` (every asset
below is from it, by id).

## Settled (round 1)

- **Listener:** the character's head, `SoundService.DefaultListenerLocation` = Character (a place write
  at the 5d swap; README §14). MusicRooms follows whichever location is set.
- **The club on the main floor:** silent (MusicRooms' floor weight: no lower-floor music upstairs, 5d-35).
- **ECLIPSE's SW corner:** a west-wall speaker at `Plan.CLUB_SW_SPEAKER` (146, 99), the 8th emitter at
  `CLUB_SW_SOUND` (156, 99), the west wall's acoustic panels broken round it (`CLUB_SW_SPEAKER_BAY`).
- **Playlists:** one AudioPlayer per zone swaps its track; the server shuffles and times it; each
  client seeks to the shared moment (`studio/sound/`).

## Code on 5d

| What | Where | State |
|---|---|---|
| One club box | `Kit.clubBox()`; Systems.Sound; ClubLife | written, analyze-clean |
| Music by floor and room, the club's muffle and door spill (5d-33, 5d-35) | `Kit.Sound.Rooms`, `Kit.Sound.Muffle`; `Build/MusicRooms.client.luau`; Systems.Sound (rooms, doors); UMBRA zone adds its bookcase | written, analyze-clean |
| HWA's even music (5d-34) | `Kit.Sound.Zones.Hwa`, `HWA_MUSIC`; Build `hwaPoints`; `tools/hwa_field.py` | written, analyze-clean |
| Playlist preload (5d-36) | `Kit.Sound.Sync.lead`; `studio/sound/Playlists.luau` (`nextTrack`, `play`), `MusicSync.client.luau` (NextAsset) | written, analyze-clean |
| SW speaker and 8th emitter | `render_plan.py` 5d block; Plan.luau; Systems.Sound; the Eclipse zone's Speakers | written; both plan checks pass |
| Playlists (5d-10) | `Kit.Sound.Playlists` (4-5 tracks a zone), `Kit.Sound.Sync`; `studio/sound/Playlists.luau`, `MusicSync.client.luau` | written |
| Zone wiring, generalized | `Build.luau` Systems.Sound: per asset an optional low-pass (`lowpass`), per zone `faded` sounds (own fader), `oneShot` zones (server-played), `voices` (movable carriers) | written, analyze-clean |
| Grill sizzle (5d-11) | `Kit.Sound.Sizzle`, `Kit.Sound.sizzleName`; `Build.luau` Tables.grills and Systems.Sound (chunks `Sizzle_Main`, `Sizzle_Lower`); `Furniture.seatResponse(m, sizzle)` (the table's Sizzle attribute); `SeatResponse.server.luau` | written |
| Walla (5d-11) | `Kit.Sound.Walla`; faded sounds in Dining, Hwa, Umbra; `studio/sound/Ambience.luau` | written |
| The city at the portal (5d-12) | zone City; `Kit.Sound.TaxiHum`; `Context.taxis` (attributes); `TaxiMotion.client.luau` | written |
| Footsteps (5d-9) | `Kit.Sound.Footsteps`; `Ambience.luau` publishes it; `studio/sound/client/Footsteps.client.luau` | written |
| Doors (5d-17) | `Kit.Sound.Doors`; `Walls.swing(..., sound)`; `DoorSwing.server.luau` | written |
| Lift, kitchen, fire, record (5d-17; nothing on sitting, 5d-20) | zones Lift, Kitchen, Fire, Record; `Ambience.luau` | written |
| Rain (5d-15) | zones Rain, RainLower; `Kit.Sound.Rain`; `Ambience.luau` with the sky's `RainLevel` | written |

Rojo: `ServerScriptService.DalbitSound.Ambience` (ModuleScript, started by `Sound` after the playlists) and
`ReplicatedStorage.DalbitSound.Footsteps` (RunContext Client) are new entries in `default.project.json`.

## What was built

### Playlists (5d-10)

Each list's first entry is the in-use key Build names the player by; every new track is at its zone's in-use
volume. ECLIPSE's light rig is to be rechecked on each new club track (its burst rate).

| Zone | Tracks (asset id) |
|---|---|
| Dj | Deep Hotel Lobby (125586394550795, in use), Smooth Horizon (129946272187651), Afterhours Vibe (136675939357510), Serenity Bay (102043756780351), House In The Sky (1835490471, APM) |
| Dining | Mellowment (1842214884, in use), Quiet Jazz for Restaurant Nights (122197983100024), Table for Two (134524664210033), Background Jazz Near the Window (138384476501129), Waiting (1837629598, APM) |
| Hwa | Moonlight Lounge (110831173378858, in use), Moonlight Lounge Romance (80000517899797), Moonlight Whisper Lounge (80001685221451), A Place Without Time (119722312754654) |
| Eclipse | Modern Techno Instrumental Mix (132406979286759, in use), Dark Techno (81363891323914), Club Music 2026 Dark House (130686419149176), Deep House Techno Pulse (80225919436233), Deep Focus Futuristic Minimal Techno (95955214052101) |
| Umbra | Blue Hour Jazz (92315202227466, in use), Empty Jazz Bar (135265275902947, NOIR TOM JAZZ), Piano Bar Jazz (b) (1841984324, APM), A Seat Near the Stage (123478785061928) |

### Grill sizzle (5d-11)

Every grill with the seating response: 40 on the main floor (the slice's 2, dining 20, banquette 4, wing 8,
terrace 6) and 13 on the lower floor (north rooms 5, west rooms 5, HWA's open floor 2, the west platform's soban),
53 in all (`Tables.grills`; the brief's 48 predates 5c2's tables). Systems.Sound builds them, not the grill table
constructor: it runs after Systems.Main and Systems.Portal (which build the slice's tables and the first terrace
grill) and before the zones (the rest), so only it can wire every table without a second wiring site, and a
rebuilt zone keeps its sizzle; Build.slice has no Sound, so its snapshot is unchanged. Per floor, one looping player
per loop, and at each grill's top a carrier named `Kit.Sound.sizzleName(x, y, zFloor)` with an emitter (near 3, far
18) and its own fader at `rest` 0.35. Dealing: in list order, each table takes the loop whose nearest already-dealt
table is farthest (ties in turn). Checked offline on the plan's points: no table's nearest neighbour shares its
loop, and the closest two tables on one loop are 25.5 studs apart on the main floor and 46 on the lower floor, past
the emitters' far 18, so no two emitters of one loop overlap. SeatResponse finds the fader by the table's Sizzle
attribute and eases it to `seated` 1 with the hood (TWEEN_TIME). The Dining zone's old shared Sizzle is gone.
Loops: Fry Or Sizzle 1 (9114542867, in use), Fry Or Sizzle 2 (9114542880), Frying Halloumi Cheese (93132518920784,
the only other long pan sizzle; not auditioned).

### Walla (5d-11)

One murmur per walla zone through its own fader, built at the floor (0.35); the server eases it over 3 s to
floor + WallaLevel x (1 - floor) when 6a sets `WallaLevel` on `Building.Sound.Sound_<zone>`. Dining: Restaurant
Ambience 4 (9112862817). Hwa: BarWalla folded in (Bar Walla Los Angeles 1, 9112746607, already playing; a bar crowd
suits the glass bar and lounge, and one bed per zone keeps one owner); its asset volume is divided by the floor in
Kit, so an empty HWA sounds as 5b tuned it (0.15) and a full one louder. Umbra: Murmur Walla 1 (9112832954, a small
subdued group).

### One music zone at each spot (5d-33, 5d-35; brief 13 §5 items 12, 13 and 16)

MusicRooms (`Build/MusicRooms.client.luau`, a client script Systems.Sound clones into `Building.Sound`) owns every
music zone's fader: `<key>Fader` after each zone's playlist player (`faded = { <key> = 1 }` in Kit; ECLIPSE's is its
muffle fader, before its low-pass filter). Every 0.2 s it reads the listener (the head, else the camera) and sets each
fader to the floor's weight times the room's, each change a linear tween over the interval.

- **Floor:** the head's height from the lower ceiling (`Plan.Z_LOWER_CEIL`, the sky's LowerTop) to the main floor's
  level (`Plan.Z_MAIN`) gives 0 to 1; the main floor's zones (Dj, Dining) take it, the lower floor's (Hwa, Eclipse,
  Umbra) the rest. The sky's upper bound, MainEye (`Z_MAIN + AVATAR_H`, 25.5), is a standing avatar's top for the
  camera; a head stands at about 24.5 there, which would leave a tenth of the lower floor's music on the main floor,
  so the sound's top is the floor's level. The head crosses 16 to 20 while the feet climb about 11.5 to 15.5: the
  lower part of the stair's upper flight, the landing (10) and below being the lower floor.
- **Rooms** (plan rects, world Rects over X and Z): Dining in north dining {0, 172, 144, 240} (from `NORTH_RAFTS`' south
  edge; the 4-stud gap between the two rafts stays inside it), south dining {104, 0, 144, 90} (east of the hall's east
  water channel, `CHANNELS[2]`, and south of the way to the portal door, `PORTAL_DOOR`, so the walk to the portal
  never crosses it), and the east wing {200, 0, 240, 240} (`PORTAL_X1` to the glass line); the DJ (the main floor's
  rest) everywhere else on the main floor. On the lower floor ECLIPSE in the club box's footprint {146, 82, 240, 240},
  UMBRA in {146, 0, 240, 82} (its doorway in the partition included), HWA (the rest) everywhere else. A crossing
  fades over `Kit.Sound.Rooms.fade` (1 s).
- **Places that are neither:** the lift lobby, the kitchen, the restrooms and core-side dining (`CORE_RAFT`, two
  grills, not in the brief's dining list and with no Dining emitter: the DJ is what it hears today) keep the DJ, the
  hall's music, as each opens onto the hall. The portal keeps the DJ too: it opens off the hall by its door, the DJ is
  already the louder source there (Play-test 3: −25 to −40 against Dining's −35 to −57), and its own wind, leaves and
  city carry its north half, beyond the DJ's far; the music changes at the wing's glass line, a wall with a door.
  The DJ's roll-off stays (far 180 reaches the hall's north corners, about 180 from DJ_SPOT).
- **The club:** in its room at Inside's level and cut-off; outside it, only through an open door into the listener's
  room (the flush door HWA, UMBRA's bookcase UMBRA): Open's 0.8 at 2500 Hz at the opening's centre (an `At` attribute
  from Plan at ear height, not the leaf, which moves as it swings and may not be streamed in), fading evenly to 0 at
  `Kit.Sound.Muffle.Open.reach` (24) from it. Doors shut: nothing; the main floor: nothing (floor weight). The bass-only
  copy (5d-12) is gone.

### HWA's even music (5d-34)

Play-test 3 measured HWA's music at −11 dB at the lounge groups and −40 or silence at the ends and west of x 78:
all seven emitters stood on `LOUNGE_GROUPS`, six within 18 studs of each other, at 0.35 (near 10, far 60).

- **Points (32):** Build's `hwaPoints(pitch)`: the floor inside the perimeter wall (x 5 to 144, y 5 to 204: west of
  the club's wall, south of the north rooms) cut into 4 x 6 cells about 32 square; holes the core, the stair's void,
  the centre column's arms, the columns and the west rooms; each cell at least 15% open gets a point at its open
  part's centre (or the open spot nearest it), so the glass bar, the A1 and A2 pockets and the strip north of the west
  rooms are covered (22 points); plus one at each private room's table (`Tables.northRooms()`, `westRooms()`: 10).
  Open floor: (28.5, 21.5), (36.5, 49.7), (28.5, 121.0), (26.5, 196.3), (57.2, 21.5), (54.1, 49.1), (53.4, 93.6),
  (54.7, 113.2), (52.2, 164.2), (57.2, 187.3), (92.0, 21.5), (95.0, 52.8), (95.4, 89.7), (94.9, 118.1), (97.6, 156.3),
  (92.0, 187.3), (128.6, 21.9), (126.8, 54.7), (126.8, 87.8), (136.8, 122.0), (126.8, 154.2), (126.8, 187.3).
- **Roll-off:** Linear, near 16, far 40 (the old InverseTapered 10/60 stacked).
- **The model** (`tools/hwa_field.py`): a zone's emitters play one player in step and Play-test 3 shows their gains add
  as amplitudes (the lounge cluster fits a coherent sum within 0.5 dB at every near point; a power sum misses by up to
  7 dB). Fitted on the points within 20 studs of an emitter: one emitter at volume 0.3 within its near gives about
  −22.8 dB in HWA and −26.6 in Dining (HWA's lower, enclosed room reflects more). With the rooms modelled as closed
  (each heard only from its own table), the summed gain over HWA has its 5th to 95th percentile at −0.9 to 8.7 dB
  (median 5.2): the open floor about 0 to 8.5, the one-table rooms 0, the two-table west rooms about 5.5. The far west
  corner of the westmost north room, behind column A3, is the one dip (about −17, 10 studs of a 45-wide room).
- **Level:** −30 dB (the dining rooms read −26 to −35) less the anchor and the summed gain: 0.08 for each HWA track
  (`HWA_MUSIC`), giving a median of −29.0 dB on HWA's anchor and −32.8 on Dining's. BarWalla keeps 3/7 of the music's
  level (its 5b balance, 7.4 dB under it) on the same points, so the bar crowd reads as before against the music,
  now across all of HWA.

### The playlists' preload (5d-36)

`Kit.Sound.Sync.lead` (2 x loadTimeout, 20 s: room for one track to fail and the next to load) before a track's end the
server probes the next (`nextTrack`: drawn, probed, a failure dropped and the next drawn), keeps the loaded probe
until the swap, publishes its asset as the player's `NextAsset` (MusicSync loads it on a silent local player on each
client, dropped once the track is ready there), and swaps at the end on the server clock. If the lead runs out (two
failures in a row) the next starts as soon as one loads; with none left, the built track loops. skip and pick bump
the token, which cancels a pending preload.

### The city at the portal (5d-12)

Zone City at the portal's two open ends (x midway between INT_X and PORTAL_X1, y 0 and PLATE): Japanese Traffic 3
(9112798079) low-passed at 700 Hz, and Barstow Wind Light Blustery Low Howl 2 (9113286969). The air-taxi hum: Energy
Pass Bys Slow Buzzing Synth Drone Hum, two takes (9125548429, 9125548393) alternating by slot; Context.taxis writes
HumAsset<i>, HumVolume<i>, HumMode, HumNear (40), HumFar (500, as the routes keep 300 from the plate) on the Taxis
model, and TaxiMotion makes each craft's player and emitter on the client. Needs a context rebuild (the clone of
TaxiMotion in the place and the attributes); the context snapshot rows are unchanged (no parts).

### Footsteps (5d-9)

Roblox's built-in footstep (`rbxasset://sounds/action_footsteps_plastic.mp3`), varied by group: Crisp (stone,
slate, marble, concrete, glass and the other stones) x1 volume, x1.1 speed; Wood x0.9, x0.85; Soft (fabric, carpet,
leather) x0.35, x0.8; Grass x0.6, x0.7; Metal x1.1, x1.25; any other material the engine's own. What the engine's
source shows (`/Applications/RobloxStudio.app/Contents/Resources/ExtraContent/scripts/PlayerScripts/StarterPlayerScriptsCommon/RbxCharacterSounds.lua`):
it runs on each client for every player's character (Players only, so NPCs get nothing); it makes `Running` in the
HumanoidRootPart, a Sound (Volume 0.65, Pitch 1.85) or, when `SoundService.CharacterSoundsUseNewApi` is Enabled and
its flag is on, an AudioPlayer (PlaybackSpeed 1.85) wired to an emitter in the root part; after that it only starts
and stops it, so Footsteps' Volume and PlaybackSpeed hold. Footsteps scales the sound's own values as first seen, so
no engine number is copied for players. A model tagged `DalbitNpc` gets its own `Running` AudioPlayer and emitter
(RbxCharacterSounds' values, cited in Kit), played while it moves faster than 0.5 studs a second over a floor and
isn't seated.

### Doors and the small sounds (5d-17)

- Doors: Walls.swing takes the door's kind; an emitter on the carrier (near 4, far 30) and DoorOpen/DoorClose
  players in the door; DoorSwing plays them on every swing after its silent closing at run start. Flush: Stairwell
  Door 1 (9119569390) opening, Door Slams 8 (9114153594) closing. Bookcases: Door Creak 1 (9114135682) opening, Wood
  Door Creak Squeak 1 (9120838740) closing.
- The portal's sliding glass has no script (its panels are built parked; `Facade.glassLine`), so no slide sound was
  built, as the brief's condition asked.
- Lift: Elevator Bell Synth Chimes 11 (9114302479) at both lobbies, every 30-90 s at random.
- Kitchen (at `Plan.KITCHEN`'s centre): Pan Rattle Movement On Stove (9125720578), Fry Pan Scrape Stove 1
  (9114542854), Plate China Or Ceramic 1 (9117654146), Plates Moving Dishes 1 (9117656067), Pots And Pans 2
  (9117857275), one every 1.5-6 s at random. Not Restaurant Kitchen 1/2 (surgery-lab ambience).
- Sitting makes no sound (5d-20: the user removed the chair scrape); a grill's sizzle still rises while seated.
- UMBRA: Fireplace Constant Burning Flame 1 (9112780193) at `Plan.UMBRA_FIREPLACE` (near 3, far 25); Shellac Record
  Noise (1847366261, APM, 78 rpm noise; not auditioned) at `Plan.UMBRA_GRAMOPHONE` (near 2, far 12).

### Rain (5d-15)

Zone Rain (Rain On Window 1, 9112856881, at 0.4) on the main floor's dining points and the portal's halves; zone
RainLower (Rain Through Nearly Closed Window 1, 9112858540, at 0.2) at the private-room tables along the lower
floor's north and west glass. Both faders are 0 as built. Every 0.5 s the server sets them to the rain level from
`ReplicatedStorage.DalbitSky.RainLevel(SkySync, now)` (the Sky writer's one formula on RainStart, RainEnd and
`Kit.Atmosphere.Rain` inS/outS), and the portal's wind fader to 1 + level x 0.5.

## Play tests

- **Walk-listen** (the list below), once with WallaLevel unset and rain dry.
- **Playlists:** each zone's track change and a late join (same TimePosition within `Kit.Sound.Sync.tolerance`);
  every new track loads (a withdrawn one warns "didn't load"); the user auditions each list. ClubRig's analyzer and
  burst rate on each new club track.
- **Sizzle:** stand by a few neighbouring tables: each at rest is quiet and none phases with its neighbour; sit at
  one: its sizzle rises over TWEEN_TIME with the hood and falls when the last seat empties; the soban too. Audition
  Sizzle3 (Frying Halloumi): if it has voices or isn't a sizzle, swap it in `Kit.Sound.Sizzle.loops`.
- **Startup:** the rain hookup waits for `ReplicatedStorage.DalbitSky.RainLevel` (the Sky writer's Rojo entry);
  without it the rain stays dry and the rest runs.
- **Walla:** in the server view set `WallaLevel` on Sound_Dining, Sound_Hwa, Sound_Umbra to 0, 0.5, 1 and remove
  it: the murmur eases between the floor and full; an empty room still murmurs.
- **Music by room and floor:** `playtest-3.md` "Play-test 4, sound".
- **Footsteps** per material: walk on stone or slate (the hall), marble, wood (decks, the platform), fabric (rugs),
  the lawn, metal; check which API the place runs (`SoundService.CharacterSoundsUseNewApi`) and that the change is
  heard on another client's character too. With 6a: a tagged NPC walking steps, stops when it stands or sits, and
  its FloorMaterial reads on the client (else the ray finds the floor).
- **Taxi hum** (after a context rebuild): heard from the portal's ends and the east wing as a craft passes; it
  moves with the craft; check `HumFar` reaches.
- **Rain fader:** a staff rain cue: the rain on the main floor's glass and in the portal fades in over inS, the
  lower floor quieter, the portal's wind rises; it fades out over outS after the stop.
- **Doors:** the flush door's open and close (heavy), each bookcase's creaks; none at run start.
- **Small sounds:** the lift ding now and then in each lobby; kitchen bustle by the pass; nothing on sitting
  anywhere; the fire by the fireplace and the record crackle by
  the gramophone, under the jazz. Server-played AudioPlayers (one-shots, doors) must be heard on every
  client, as the playlists' are.

## Walk-listen (the place stage)

Per zone, the character standing and the camera zoomed onto the floor: lobby, hall, north and south
dining, the portal (over the pit, over the VIP ledge, the terrace, each open end), the east wing, the kitchen
pass, HWA (stair foot, glass bar, bar lounge, outside the flush door), the vestibule, ECLIPSE (pit, step, VIP
ledge, service bar, SW corner, north lounge), UMBRA (by the fireplace, by the gramophone, by the bookcase into
ECLIPSE, both doors shut and each open). Each: what's heard, MusicRooms' fader volumes (read on the client), and the listener RMS by 5b's method.
