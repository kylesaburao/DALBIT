# sound: player features and sound

Builder **sound**'s durable state (`docs/builders/README.md`, row "Player features and sound"). Started by the
director on 2026-11-27 for brief 86 item 1 (`docs/prompts/86-bug-fixes.md`). Test place: TestPlace2 (placeId
72231162201649, Rojo port 34873, checkout `../k-bbq-roblox-testplace2`, moved only by the director).

## Area

- `studio/sound`: playlists, ambience, music sync, footsteps, weather sound.
- The sound side of `studio/player`: the settings mixer and TipsyMuffle.
- The rest of `studio/player` and `studio/first` by the README row.
- The music-room build pieces it reads are b6's files (`studio/build/Build/Sound.luau`, `MusicRooms.client.luau`,
  `Kit.Sound`). Changes there are briefed on this area's branch and need a MOONLIGHT write turn.

## Worktrees and branches

- `$MOONLIGHT_ROOT/k-bbq-roblox-sound`, branch `sound-86-1`: brief 86 item 1, from main 0d221db65.

## Live

- Nothing landed by this builder yet.

## In flight

- Brief 86 item 1: hall music muffled near the DJ booth, and heard in the wind portal.
  - Portal cause (code): MusicRooms falls back to the main floor's rest zone, Dj, wherever no Dining room holds the
    listener. The portal (plan x 144-200) has no room, so it gets the Dj fader at 1.
  - The director was asked to confirm the portal reading and to choose what plays there: no music, recommended, or
    Dining's music.
  - The user's answer (1.1) and the director's call: Dining's music plays in the portal and anywhere else outside
    the hall side.
  - Muffle cause: MOONLIGHT's acoustic simulation occludes the one Dj emitter. It sat at DJ_SPOT, 5 up, inside the
    DJ NPC and next to the console mixer's parts.
  - The fix, 5743efcf4 on sound-86-1: Dining is the main floor's rest, Dj has the hall side's rooms, and the Dj
    emitter is at Plan.SPEAKER_H. TestPlace2 was moved to it. Next: the TestPlace2 Sound rebuild, the Play, then the
    MOONLIGHT write turn the director releases.

## Open items

- TestPlace2's SoundService doesn't match MOONLIGHT. It has AcousticSimulationEnabled false and DefaultListenerLocation
  Camera, where MOONLIGHT has true and Character. These settings aren't in the repo; they're set by hand per place. A
  sound Play in TestPlace2 sets them for the run and restores them. Not fixed; it's on the director's list.
- TestPlace2's console repeats "ContentId ... Asset type does not match requested type" for MusicDj's asset
  129946272187651 and others (102043756780351, 138773736757090, 136675939357510, 105297737079379, 86296207348812,
  203785492), plus "124485454 ... Request asset was not found". MusicDj still plays and advances. Not fixed.
- Seen in the brief 86 item 1 Play (TestPlace2, after a Building graft): the Mixer had wired Sound_Dj's player through
  MixerAmbience, not MixerMusic. The Mixer classifies a player once, when it first wires it
  (`Mixer.client.luau` classify: the MusicTag), and Playlists `begin` adds that tag on the server. A client that wires
  the player before the tag arrives files the hall music under the ambience slider. The cause is not confirmed, and
  this is not item 1's change. Not fixed.
