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
  - Muffle: being diagnosed with a TestPlace2 probe. The suspect is acoustic occlusion of the one Dj emitter at
    DJ_SPOT, 5 up, just above the console top and inside the DJ NPC.

## Open items

- None yet.
