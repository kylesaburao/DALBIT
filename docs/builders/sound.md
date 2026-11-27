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

- `$MOONLIGHT_ROOT/k-bbq-roblox-sound`: sound-86-1 landed (2b4b78170); sums-86-1 carries the turn's building.sums.
  Free for the next sound work.

## Live

- Brief 86 item 1 and 1.1, landed on main at 2b4b78170 and live in MOONLIGHT. The turn was the b86_Building graft:
  66 units (Sound, plus 65 union units that are equal in every readable field). The new SwapStamp is
  3f9a4709-79cc-4a46-9621-d72ac385475d.
  - The main floor's music rest is Dining: the dining rooms, the wind portal and anywhere outside the hall side.
  - The hall DJ has the hall side's two rooms. Its emitter hangs at Plan.SPEAKER_H (12) over DJ_SPOT, clear of the
    console gear and the DJ.
  - Sound_Dining has two more emitters, at the portal halves.
  - Counts: the Building has 57,476 parts. building.sums Sound is 759 lines, the total 58,567 (checksum 710628647).
  - The TestPlace2 Play passed all three spots: the booth with a clear line and audibility 1, the portal with Dj 0
    and Dining 1, and north dining unchanged.
- ServerStorage.DalbitSkyMask_Pre5o in MOONLIGHT: the turn's sky-mask rebuild left it. It is byte-identical, and the
  director deletes it at a later turn.

- Brief 86 item 3, the Mixer's music group. The hall's server fader is fed by MusicDj and by the DJ decks'
  crossfaders (SoundService.HallMixAudio). MixerGraph now takes a source's group from every player it reaches, and
  music wins. It regroups on a music-tag change and when a new Wire is filed into a chain. A crossfade tail carries
  Kit.Sound.Sync.tailTag, which the Mixer files as music.
  - The staff/test hook Fade_<zone> sets a zone's crossfade.
  - The play recipe sound.mixer_music stands the player in front of the booth first, because Building emitters
    stream. Its TestPlace2 Play passed 6 of 6 at 2f2f017af.

## Open items

- TestPlace2's SoundService doesn't match MOONLIGHT. It has AcousticSimulationEnabled false and DefaultListenerLocation
  Camera, where MOONLIGHT has true and Character. These settings aren't in the repo; they're set by hand per place. A
  sound Play in TestPlace2 sets them for the run and restores them. Not fixed; it's on the director's list.
- TestPlace2's console repeats "ContentId ... Asset type does not match requested type" for MusicDj's asset
  129946272187651 and others (102043756780351, 138773736757090, 136675939357510, 105297737079379, 86296207348812,
  203785492), plus "124485454 ... Request asset was not found". MusicDj still plays and advances. Not fixed.
