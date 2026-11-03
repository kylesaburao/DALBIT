# The venue contract (brief 41 item 21, answer 23)

b1's contract for running the show rig in more than one venue (ECLIPSE first, d2's Seoul 2100 stadium later) with no
copied scripts. Version 1.2.1, 2026-11-02 (1.2.1: a dormant venue's Manifest and Plan are optional; Beat stays required; 1.2 adds the optional `Plan` and `Room` fields, an optional `Rave` and the
dormant venue). Owners: b1 the runner, the venue table and the rig scripts; b2 venue types in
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
| `Manifest` | the name of the venue's pure manifest builder module (`build(plan, Kit) -> ShowTypes.Manifest`, I02: from Plan/Kit build data, never from loaded Instances). ECLIPSE: `EclipseManifest`. The manifest holds the moving heads only (`ShowNames.Family`); every other family reaches the core through `Room` |
| `Plan` | optional: the name of a generated client data module in `ReplicatedStorage.DalbitShared` that the runner passes to `Manifest.build` and `Room.build` as `plan`, in place of the house Plan. Absent: the house Plan (ECLIPSE). The module is generated from the venue's own plan source, never hand-edited, and an offline test checks the two agree |
| `Room` | optional: the name of the venue's pure room builder module, `build(plan, Kit) -> RoomVenue`, the venue values RoomShow's config takes (laser projectors, architecture domains, atmosphere zones, event emitters and each family's params, flash ranks, cluster window and tolerance). Absent: the venue has no room families (every `Show.Families` switch reads off) |
| `Show` | the venue's show values: the shape of today's `Kit.ClubLife.Show` (Heads and Families switches, Scenes, Rooms rows, Cues, scan values, ForceScene, ...) |
| `Rave` | optional: the venue's rig values, the shape of today's `Kit.ClubLife.Rave` (RaveParams needs every listed key, so a venue gives all of them or none). Absent: no RaveRig session (a dormant venue, below) |
| `Beat` | the venue's beat-consumer switches and values (b4's): the shape of `Kit.ClubLife.ShowBeat` (Shake, Djs, Dancers, Npcs, EnergyStep, MaxLate) |
| `Crowd` | optional, b4's: the venue's club-NPC crowd, `{ Counts = { Low, Night, Full }, StartDancing, Shake, ArriveRate, LeaveRate, Looks, Runner }` (`Looks` a module name from ClubLifeNames.Looks, `Runner` a boolean). Absent: the venue runs no crowd |
| `Djs` | optional, b4's: the venue's DJs, `{ Cast = { Headliner, Hype }, Rotation = { Kind, Every }, Lane, Step, DropMove, Runner }` (Cast's values look names in the Looks module's DJ_LOOKS; Rotation's Kind a `Kit.ShowVenueRotation` value: Handover, Counter or Track). Absent: the venue runs no DJs |
| `Geometry` | optional, b4's: where the venue's crowd and DJ geometry lives, `{ Plan, Path, Base? }`: Plan the plan module under ServerStorage.DalbitContext, Path the path to its Spots table, Base an optional height offset. Absent: the default venue (ECLIPSE) takes the house Plan's club geometry (ClubLifeGeo); any other venue warns once and runs no crowd or DJs (VenueStage) |

ECLIPSE's `Crowd` and `Djs` reference Kit.ClubLife's values: its Crowd.Runner is true (ArriveRate 0.25, LeaveRate 0.5,
Looks "EventLooks", the Night count Dancers + floor(EventDancers * Kit.ClubLife.NightShare)), mirrored by
Kit.Npc.ClubExtrasRunner so the house Life drops its pit extras; its Djs.Runner is false because it keeps B2B, with
DropMove = Kit.ClubLife.B2B.DropMove and no Lane or Step. Only ECLIPSE carries `Vip`, `GuestSet` and `Names` (its crowd
folder, event folder, in-venue attribute and config). The Kit names are b4's (ClubLifeVenues, b4-42-venue 71713284).

ECLIPSE is `Kit.ShowVenues.eclipse`, whose `Show` and `Rave` are the same tables as `Kit.ClubLife.Show` and
`Kit.ClubLife.Rave` (and `Beat` the same table as `Kit.ClubLife.ShowBeat`) (one table, two names), so every existing reader keeps working. `Kit.ShowVenues` is additive and no
Build constructor reads its show values. A venue's family switches are its own `Show.Heads` and `Show.Families.*`:
turning one off hands that family back to today's code in that venue only.

### A dormant venue (a venue whose show isn't designed yet)

The smallest entry: `Id`, `Zone`, `Lists`, and `Manifest` and `Plan` once the venue has them (both optional while the
venue is dormant: the runner never builds a dormant venue's manifest), and
- `Show = { Heads = false, Families = {} }`: an empty or absent `Families` reads as every family off;
- `Beat`, required, with all six keys (b4's per-venue consumers build every venue's beat source at server start,
  whatever its switches, and read EnergyStep and MaxLate): `Shake`, `Djs`, `Dancers` and `Npcs` false, and `EnergyStep` and `MaxLate` taken by
  reference from `Kit.ClubLife.ShowBeat` (b4: its consumers read those two even when every switch is off);
- no `Rave` and no `Room`.

A venue with `Show.Heads` off, every family off and no `Rave` is dormant: the runner starts no RaveRig session for its
rigs and warns once per venue that no show family is on, so nothing fails silently. Its heads join when `Show.Heads`
turns on with a designed `Show` and a full `Rave`.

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
- **plan:** the venue's `Plan` data module when it names one, else the house Plan;
- **manifest:** the venue's `Manifest` builder over that plan, validated by `Show/Manifest.validate`;
- **room:** the venue's `Room` builder over that plan, when it names one (RoomShow's per-venue values);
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

## v1.3 items (open)

- **Fixtures outside the rig model.** The core makes no spatial assumption: architecture domains are abstract (a sample's
  u along its run, a radius share), with no position, bounds, distance or culling, and the session gates nothing by
  distance or by the music Zone (the show runs on the music's song time wherever the player stands). The renderers do
  assume containment: a rig session finds its fixtures among the rig model's descendants (RigCache, ClubRig) and its
  haze machines among the rig's parent's. A venue whose lit runs stand outside both (d2's stadium towers, about 450
  studs from its centre, brief 42 answer 63) needs v1.3: each such run carries the venue's `ShowVenue` attribute and a
  fixture tag from VenueNames, and the rig session takes them by tag as they stream in and drops them on removal (no
  WaitForChild, no position test), keyed by the domain and sample ids the venue's `Room` builder gives.
