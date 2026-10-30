# 5d place stage: runbook

b3, for its hold of the place after 5c3 (the director's order: 5c2 → 5j → 5c3 → 5d → 6a). Everything here
was written offline on branch `5d`; this is what runs in the place, in order. The design is answered in
full (DECISIONS 5d-1 to 5d-18). The standing yes covers the build, the swap, the transient Lighting test
(5d-8) and the SoundService write (5d-1). The user saves the place after each durable step.

## 1. Before taking the place

- Rebase `5d` onto main after 5c3 lands. Conflicts to expect: `plans/render_plan.py` (5c3 also edits
  the plan; keep both blocks), `studio/build/Kit.luau`, `Build.luau`, `Furniture.luau`, `Walls.luau`,
  DECISIONS and README. After resolving: run `render_plan.py` (both checks pass), re-render the PNG and
  re-export `Plan.luau` (never hand-merge it); run `context_plan.py` (checks pass) and re-export
  `ContextPlan.luau`; `luau-analyze` every changed module.
- Re-check what the rebase may have moved: the grill-table count for the sizzle (53 on today's main),
  the ECLIPSE emitter points, the club box (`Kit.clubBox`), the west wall's acoustic run round
  `CLUB_SW_SPEAKER`.
- Run the offline build mock (`python3 studio/gates/tests/build_mock_test.py`, ALL PASS) before every merge
  to main: it catches a Build.building break (the restroom doors' missing door-sound kind did).
- Merge `5d` into main and push only when holding the place (Rojo serves main, so the modules and the
  new runtime scripts reach the place on merge).

## 2. Start gates (phase start)

- Snapshot rows of `Workspace.Dalbit.Building` and `Workspace.DalbitContext` against
  `studio/snapshots/building.sums` and `context.sums`; locks gate; joints gate (README §17, TOOLING).

## 3. Transient Lighting test window (5d-8; restore everything, nothing saved)

- Lighting at each key's ClockTime (17.65, 18.05, 18.45, 19.25): the sun's and moon's bearing and
  altitude (`Lighting:GetSunDirection()`, `GetMoonDirection()`), when the light switches from sun to
  moon, the sun's path through the corridor (README §16).
- The keys' values (Kit.Atmosphere.Keys) applied by hand on the client: captures at the hall, the portal
  north, north dining and the west glass, a few views only.
- `Terrain.Clouds`: where it draws from 600 up, and the rain overcast (5d-18).
- ParticleEmitter size: do 90-160-stud smoke puffs render at that size (the cloud deck), and do Box
  emitters honour EmissionDirection (the deck's drift, the rain's slant)? Fallbacks in time-of-day.md §9.
- Adjust Kit.Atmosphere / ContextPlan from what's measured (Golden stays today's values exactly), then
  restore Lighting to README §9.

## 4. Build and swap

- Building: a whole sibling rebuild (README §17.5): the sizzle attribute reaches every grill table in the
  systems and zones, the doors' sounds come from Walls.swing (Systems.Lower and the UMBRA zone), the SW
  speaker and panels from the ECLIPSE zone, and Systems.Sound has new zones. Expected snapshot change:
  audio instances, emitter carriers, the SW speaker model, the west wall's acoustic panels; trace every
  changed row to one of those, nothing else.
- Context: rebuild for the taxi hum's attributes and a fresh TaxiMotion clone; its part rows unchanged.
- `SoundService.DefaultListenerLocation` = Character (5d-1).
- Delete own backups once the end gates pass.

## 5. Play tests

The full lists: sound-design.md (walk-listen, playlists, sizzle, walla, bass, footsteps, taxi hum, rain
sounds, doors, small sounds, replication) and time-of-day.md §9 (the cycle, the skip, cues, city lights,
deck, rain, staff commands). The three bugs, from bugs.md:
- Bug 1: the portal over the pit and over the VIP ledge, the terrace, the east wing: the club's set off
  (ClubMuffle Above; fader volume 0 on the client).
- Bug 2: ECLIPSE's SW corner (150,5,−86), (156,5,−99), (160,5,−120): within the club's 4 dB of the pit
  centre.
- Bug 3: the camera zoomed onto the floor in every zone, on ECLIPSE's floor, the pit and its step: no
  mute; ClubMuffle Inside in the pit.
- Sync: two clients, the second joining mid-track: the same TimePosition within `Kit.Sound.Sync.tolerance`;
  the same sky time and the same lit floors; door and muffle state right after a join and a respawn.
- Playlists on the server: the probe player (under the Playlists module) loads a track and reads its
  TimeLength; the zone's music plays on until the next is ready; a track change replicates (Asset, Play)
  and clients seek to TrackStart.
- ECLIPSE's light rig on each new club track: bursts about 5 a minute (5c1's gate); retune its Kit values
  if a track runs off.
- F9: no script errors on server or client.

## 6. End

- End gates (snapshots traced, locks, joints); README §14, §9 (the cycle), §13/§16/§20 (city lights,
  deck), §18 counts; HANDOFF; the user saves; commit and push; report to the director for review.
