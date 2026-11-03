# The venue contract (brief 41 item 21, answer 23)

b1's contract for running the show rig in more than one venue (ECLIPSE first, d2's Seoul 2100 stadium later) with no
copied scripts. Version 1, 2026-11-02. Owners: b1 the runner, the venue table and the rig scripts; b2 venue types in
ShowTypes; b3 the room generators (venue-neutral already); b4 the per-venue server consumers; d2 registers its venue
through this contract.

## 1. Declaring a venue (Kit, data only)

(`Kit.Venues` is the house directories' table, which Build reads, so the show venues are `Kit.ShowVenues`.)

`Kit.ShowVenues` is one table keyed by venue id (a lower-case string, stable for the venue's life). Each entry:

| Field | Meaning |
|---|---|
| `Id` | the key again, so an entry passed alone names itself |
| `Zone` | the venue's music zone: the `Kit.Sound` zone key its playlists play in (ECLIPSE: its existing zone key) |
| `Lists` | `{ Club = <Kit.Sound.Playlists key>, Hard = <Kit.Sound.Party key>? }`: the club and hard sets, for the scene plan's `set` |
| `Manifest` | the name of the venue's pure manifest builder module (`build(Plan, Kit) -> ShowTypes.Manifest`, I02: from Plan/Kit build data, never from loaded Instances). ECLIPSE: `EclipseManifest` |
| `Show` | the venue's show values: the shape of today's `Kit.ClubLife.Show` (Heads and Families switches, Scenes, Rooms rows, Cues, scan values, ForceScene, ...) |
| `Rave` | the venue's rig values: the shape of today's `Kit.ClubLife.Rave` |
| `Beat` | the venue's beat-consumer switches and values (b4's): the shape of `Kit.ClubLife.ShowBeat` (Shake, Djs, Dancers, Npcs, EnergyStep, MaxLate) |

ECLIPSE is `Kit.ShowVenues.eclipse`, whose `Show` and `Rave` are the same tables as `Kit.ClubLife.Show` and
`Kit.ClubLife.Rave` (and `Beat` the same table as `Kit.ClubLife.ShowBeat`) (one table, two names), so every existing reader keeps working. `Kit.ShowVenues` is additive and no
Build constructor reads its show values. A venue's family switches are its own `Show.Heads` and `Show.Families.*`:
turning one off hands that family back to today's code in that venue only.

## 2. A rig carries its venue id

- Each rig model (the Model holding the rig's script, heads, lasers and so on; ECLIPSE: Systems.Lower's Rig) carries
  the attribute `ShowVenue` = its venue id and the CollectionService tag `ShowRig`. Names come from one frozen names
  table, `studio/club/client/VenueNames.luau` (`Attr.Venue`, `Tag.Rig`, `Default`).
- The Build sets both when it builds the rig (a studio/build change, in the one MOONLIGHT build turn). Until then a
  rig with no `ShowVenue` attribute is read as `VenueNames.Default` (= "eclipse"), so today's ECLIPSE rig keeps
  running.
- A rig's music is its own `Music` ObjectValue (as today), pointing at the zone's AudioPlayer; its `Track` attribute
  names the playing `Kit.Sound.Assets` key.

## 3. Finding rigs (client, streaming-safe)

One client runner script finds rigs by tag (`CollectionService:GetInstanceAddedSignal(Tag.Rig)` plus the tagged rigs
already present, and, until the build turn, the existing Building DescendantAdded path for an untagged ECLIPSE rig).
It starts one rig session per rig as it streams in and cleans it (Scope) on removal or untag. No WaitForChild chains
across the place; a rig whose venue id has no `Kit.ShowVenues` entry warns once and runs nothing.

## 4. Per venue, per rig

Each rig session holds its own:
- **manifest:** the venue's `Manifest` builder, validated by `Show/Manifest.validate`;
- **bus:** `RaveBuses.of(venueId)`, one bus table per venue. `RaveBuses.of(VenueNames.Default)` is the same table as
  today's `ClubRave.bus`, so a ClubRig built before the build turn keeps reading ECLIPSE's bus;
- **show adapter:** the venue's ShowCore per track (TrackData by `Kit.Sound.Assets` key, the venue's `Lists` as the
  plan's set, its `Show` values), its scene plan, forced scene and family switches;
- **RaveRig session:** RaveRig's code runs once per rig session (the script becomes the runner over a per-rig module),
  writing only its venue's bus;
- **ClubRig:** stays one script per rig (inside the rig, as built); it reads its rig's `ShowVenue` and its bus through
  `RaveBuses.of`. ClubRig's change joins the one build turn.

Nothing is shared between venues but pure modules: no module-level mutable state outside the per-venue registries
(`RaveBuses.of`, the runner's sessions), each with one owner.

## 5. Server side (b4)

The server's DJs, dancers and club NPCs run per venue on that venue's `Zone` music, reading the same published cue
map and the shared beat (b4's design).

## 6. Proof

- Offline: two synthetic venues at once (different manifests, tracks, scenes and buses) step side by side with no
  shared state: each bus holds only its venue's intents.
- Play: ECLIPSE runs unchanged as venue one.
