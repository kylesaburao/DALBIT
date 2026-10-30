# 5d sound design (b3's proposal, offline stage)

Status: round 1 answered by the user (2026-10-30, all as recommended; brief 13 §5). Items marked
**Q** are in later rounds. Asset candidates: `audio-candidates.md` (a Sonnet survey of the library).

## Settled (round 1)

- **Listener:** the character's head, `SoundService.DefaultListenerLocation` = Character (a place write
  at the 5d swap; README §14). ClubMuffle follows whichever location is set.
- **The club on the main floor:** silent (`Kit.Sound.Muffle.Above`, volume 0).
- **ECLIPSE's SW corner:** a west-wall speaker at `Plan.CLUB_SW_SPEAKER` (146, 99), the 8th emitter at
  `CLUB_SW_SOUND` (156, 99), the west wall's acoustic panels broken round it (`CLUB_SW_SPEAKER_BAY`).
- **Playlists:** one AudioPlayer per zone swaps its track; the server shuffles and times it; each
  client seeks to the shared moment (`studio/sound/`).

## Code on 5d

| What | Where | State |
|---|---|---|
| One club box | `Kit.clubBox()`; Systems.Sound; ClubLife | written, analyze-clean |
| Muffle: Above, listener, doors per side | `Build/ClubMuffle.client.luau`; UMBRA zone adds its bookcase | written |
| SW speaker and 8th emitter | `render_plan.py` 5d block; Plan.luau; Systems.Sound; the Eclipse zone's Speakers | written; both plan checks pass |
| Playlists | `Kit.Sound.Playlists`, `Kit.Sound.Sync`; `studio/sound/Playlists.luau`, `Sound.server.luau`, `MusicSync.client.luau`; `default.project.json` | written; lists hold today's one track each until the survey's picks are chosen |

Untested until b3 holds the place. Play tests: the walk-listen per zone (below), the playlist's
track change and a late join (two clients, the second joining mid-track: same TimePosition within
`Kit.Sound.Sync.tolerance`), ClubRig's analyzer across a track change.

## Proposed (later rounds)

1. **Grill sizzle at every table** (48). An emitter in each grill table (near 3, far 18), wired to one of
   three sizzle players per floor, given to the tables in turn so that neighbours never play the same
   loop (one loop on many nearby emitters is the "phasing" the ROADMAP lists). Quiet at rest; louder
   while someone sits there (SeatResponse already reacts to a seat).
2. **Crowd walla.** A low restaurant-murmur bed in the dining zones and the east wing, beside the bar
   walla HWA already has; one player per zone over its existing emitters.
3. **Doors and objects.** DoorSwing plays an open and a close sound from the leaf (the flush door a
   heavy thud, the bookcases a wood creak); the lift lobby a ding now and then (the lifts are scenery);
   a chair scrape when a player sits (SeatResponse).
4. **Material footsteps.** A client script swaps the default running sound for a step sound by
   `Humanoid.FloorMaterial` (stone and slate, wood, fabric and carpet, grass, marble, metal), for every
   character on that client, in `Kit.Sound.Footsteps`.
5. **Kitchen bustle.** A kitchen emitter at `Plan.KITCHEN`, pans and plates, short range.
6. **The city at the portal.** Far traffic and gusts at the portal's open ends (beside today's wind and
   leaves); an air-taxi hum on each taxi, moved with it by TaxiMotion on the client.
7. **ECLIPSE's bass in HWA and UMBRA.** A second path off the club's player, low-passed hard (about
   120 Hz) and quiet, to emitters in HWA and UMBRA, so the beat is felt there beyond the door's reach.
   ClubMuffle turns it off with the Above state as well.
8. **UMBRA.** A fire crackle at `Plan.UMBRA_FIREPLACE`; a record crackle at `Plan.UMBRA_GRAMOPHONE`,
   under the jazz.
9. **Weather and time.** Rain on the glass when it rains (with the time-of-day work); the portal's wind
   stronger in the rain.

## Walk-listen (the place stage)

Per zone, the character standing and the camera zoomed onto the floor: lobby, hall, north and south
dining, the portal (over the pit, over the VIP ledge, the terrace), the east wing, HWA (stair foot,
glass bar, bar lounge, outside the flush door), the vestibule, ECLIPSE (pit, step, VIP ledge, service
bar, SW corner, north lounge), UMBRA (by the bookcase into ECLIPSE, both doors shut and each open).
Each: what's heard, ClubMuffle's state, and the listener RMS by 5b's method.
