# Audio audition list

Every music and sound asset in Moonlight, grouped by zone, with a Creator Store link to play each one. Written from
the code on `main` (b487248) and on `origin/5o` (78278ac); rows marked "(on 5o, not yet on main)" exist only on 5o.

Lengths are in seconds, from the comments in `studio/build/Kit.luau` and the audio surveys
(`docs/detail-notes/5d/audio-candidates.md`, and on 5o `docs/detail-notes/5o-atmos/audio-candidates.md`); "unknown"
means the repo records none. An asset used in several zones is listed in each. The place's sound assets are all in
`Kit.Sound.Assets`; the playlists are `Kit.Sound.Playlists`. To add or remove a music track, follow
[adding-music.md](adding-music.md).

## Main floor DJ

The hall's playlist, shuffled by the server.

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Terrace After Dark (Soulful Mix) (DistroKid, Deep Vocallo) | https://create.roblox.com/store/asset/105297737079379 | 256 s | Hall DJ playlist |
| Smooth Horizon (DistroKid, Aura Veraz) | https://create.roblox.com/store/asset/129946272187651 | 191 s | Hall DJ playlist |
| Afterhours Vibe (DistroKid, Aura Veraz) | https://create.roblox.com/store/asset/136675939357510 | 180 s | Hall DJ playlist |
| Serenity Bay (DistroKid, Chillout Lounge Music) | https://create.roblox.com/store/asset/102043756780351 | 255 s | Hall DJ playlist |

## Event mode: hall party candidates

Chosen (the user, 2026-10-30): **Mesmerize** (86296207348812) and **Moon** (138773736757090), the hall's event set (`Kit.Sound.Party.Dj`). Not chosen: Use It Or Lose It (105843180106661).

Three upscale-nightlife tracks for the hall DJ's party-night playlist: mature, sleek, steady four-on-the-floor, dark to
warm. Not yet in the game and not yet auditioned. All three are APM Music (the Roblox-held library, like Mellowment
and Piano Bar Jazz (b)). Lengths are the Creator Store API's whole seconds. These albums carry no mood tags and no
descriptions, so the fit is judged from title, album and genre only; vocals are unchecked (APM production-music
albums are normally instrumental). To add one, follow [adding-music.md](adding-music.md).

Rejected (the user, 2026-10-30): Classy Deep House (1836048714), Sunset Vibes (1842632976), Shiny Dance Floor (1835974840), "They are childish."

| Name | Store link | Length | Why it reads mature |
|---|---|---|---|
| Use It Or Lose It (APM, Luka) | https://create.roblox.com/store/asset/105843180106661 | 202 s | Album "PROGRESSIVE DEEP HOUSE", genre deep-house; progressive deep house is the sleek, steady-groove end of house, the hall's own genre. |
| Mesmerize (APM, Joshua Thomas Weller) | https://create.roblox.com/store/asset/86296207348812 | 248 s | Album "Analog Melodic Techno", genre edm; analog melodic techno is hypnotic and dark-to-warm, close to ECLIPSE's register but with melody; a title that signals trance-like, not playful. |
| Moon (APM, Joshua Thomas Weller) | https://create.roblox.com/store/asset/138773736757090 | 200 s | Same album; a night-themed melodic techno cut with the same analog palette. |

## ECLIPSE hard techno

Chosen (the user, 2026-10-30): all five below, ECLIPSE's hard set (`Kit.Sound.Party.Eclipse`, keys
`EclipseIndustrialHeartbeat`, `EclipseGravityPulse`, `EclipseDarkMatter`, `EclipseAcidWasteland`, `EclipseHardstyle`;
DECISIONS 5q-b3-5).

- **Normal nights**: ECLIPSE plays the club set (its table below) and the hard set mixed, about 70% club and 30% hard
  by plays (`Kit.Sound.PartyShare.Eclipse`), never a hard track right after another (so never the same one twice
  running).
- **Event mode** (staff-toggled): the hard set alone; turning it off brings the normal mix back.
- **Staff**: each hard track is a pick chip in the STAFF panel's MUSIC ECLIPSE and a `/music eclipse pick` title.
- **Cue maps**: one per track, like the club set's (`docs/detail-notes/eclipse-cues/cues.md`,
  [adding-music.md](adding-music.md) section 3); the user's ear check of them is pending
  (`docs/detail-notes/eclipse-cues/ear-check.md`).

The brief for the search: hard, industrial and peak-time techno, fast and pounding, edging toward Schranz or hardstyle,
dark and adult. The library data gives no BPM, so BPM is unknown for all five. The albums carry no mood tags, so the fit is
judged from title, album, genre and artist only; vocals are unchecked. Roblox's own library (APM) has almost no hard
techno, so four of the five are DistroKid (artist-distributed, and in principle withdrawable by the artist, as noted
in `docs/detail-notes/5d/audio-candidates.md`); the APM one is the exception. Lengths are the Creator Store API's
whole seconds; all five are published and free in the toolbox details API.

| Name | Store link | Length | BPM | Why it fits |
|---|---|---|---|---|
| Industrial Heartbeat (Dark Techno) (DistroKid, Herri Hauser) | https://create.roblox.com/store/asset/140420168611046 | 303 s | unknown | Album "Raw Frequencies"; a long, dark industrial cut, built for a sustained peak. |
| Gravity Pulse Through Endless Darkness (DistroKid, Ultimate Music Drive) | https://create.roblox.com/store/asset/80998757630565 | 174 s | unknown | Album "Tectonic Pulse: Hard, Driving Industrial Techno Rhythms"; the album name and title say hard, driving and dark. |
| DARK MATTER Hard Techno (DistroKid, ZAVRO) | https://create.roblox.com/store/asset/135249159607746 | 250 s | unknown | Album "Techno 2027"; titled hard techno, with a dark title and no melodic-trance framing. |
| Industrial Techno : Acid Wasteland (DistroKid, George Kraniotakis) | https://create.roblox.com/store/asset/96098552379356 | 194 s | unknown | Titled industrial techno with an acid line; a raw, bleak colour that stays adult. |
| Hardstyle (APM, Kosinus) | https://create.roblox.com/store/asset/1839246774 | 128 s | unknown | Album "TEK DANCE", genre techno, tags include Throbbing; the only Roblox-held option and the closest to hardstyle, but short and possibly dated or game-like, so audition it first. |

Not picked: Kronomancer's "Hard Industrial Techno" albums (for example BRUTAL OUTPUT, 125550937962545, 239 s) are
hard but sold as gym and workout mixes, and the Street Fighter 2 hard-techno covers and the "brainrot" tracks are
novelty.

## Dining

The north and south dining rooms and the east wing on the main floor.

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Mellowment (APM) | https://create.roblox.com/store/asset/1842214884 | 98 s | Dining playlist |
| Quiet Jazz for Restaurant Nights (DistroKid, ARVO Ambient Field) | https://create.roblox.com/store/asset/122197983100024 | 263 s | Dining playlist |
| Table for Two (DistroKid, ARVO Ambient Field) | https://create.roblox.com/store/asset/134524664210033 | 165 s | Dining playlist |
| Background Jazz Near the Window (DistroKid, ARVO Ambient Field) | https://create.roblox.com/store/asset/138384476501129 | 178 s | Dining playlist |
| Restaurant Ambience 4 (PSE) | https://create.roblox.com/store/asset/9112862817 | 61 s | Dining murmur (walla), louder as seats fill |

## Lower HWA

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Moonlight Lounge (DistroKid) | https://create.roblox.com/store/asset/110831173378858 | 210 s | HWA playlist |
| Moonlight Lounge Romance (DistroKid, Lounge Music Serenity) | https://create.roblox.com/store/asset/80000517899797 | 234 s | HWA playlist |
| Moonlight Whisper Lounge (DistroKid, Diana Jonews) | https://create.roblox.com/store/asset/80001685221451 | 354 s | HWA playlist |
| A Place Without Time (DistroKid, Nym.o) | https://create.roblox.com/store/asset/119722312754654 | 225 s | HWA playlist |
| Bar Walla Los Angeles 1 (PSE) | https://create.roblox.com/store/asset/9112746607 | 36 s | HWA bar crowd (walla), louder as seats fill |

## UMBRA

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Blue Hour Jazz (DistroKid) | https://create.roblox.com/store/asset/92315202227466 | 204 s | UMBRA playlist |
| Empty Jazz Bar (DistroKid, NOIR TOM JAZZ) | https://create.roblox.com/store/asset/135265275902947 | 197 s | UMBRA playlist |
| Piano Bar Jazz (b) (APM, KPM Main Series) | https://create.roblox.com/store/asset/1841984324 | 232 s | UMBRA playlist |
| A Seat Near the Stage (DistroKid, NY Piano Lounge) | https://create.roblox.com/store/asset/123478785061928 | 203 s | UMBRA playlist |
| Deep AC Hum 1 (PSE) | https://create.roblox.com/store/asset/9125446543 | 18 s | UMBRA room tone |
| Murmur Walla 1 (PSE) | https://create.roblox.com/store/asset/9112832954 | 56 s | UMBRA murmur (walla), louder as seats fill |
| Fireplace Constant Burning Flame 1 (PSE) | https://create.roblox.com/store/asset/9112780193 | 36 s | UMBRA fireplace, heard close |
| Shellac Record Noise (APM) | https://create.roblox.com/store/asset/1847366261 | 92 s | UMBRA gramophone surface noise, heard close |

## ECLIPSE

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Modern Techno Instrumental Mix (DistroKid) | https://create.roblox.com/store/asset/132406979286759 | 228 s | ECLIPSE playlist |
| Dark Techno (DistroKid, Oro Loco) | https://create.roblox.com/store/asset/81363891323914 | 368 s | ECLIPSE playlist |
| Club Music 2026 Dark House (DistroKid, Oro Loco) | https://create.roblox.com/store/asset/130686419149176 | 304 s | ECLIPSE playlist |
| Deep House Techno Pulse (DistroKid, Deep House Sanctuary) | https://create.roblox.com/store/asset/80225919436233 | 300 s | ECLIPSE playlist |
| Deep Focus Futuristic Minimal Techno (DistroKid, Love Sleep Repeat) | https://create.roblox.com/store/asset/95955214052101 | 220 s | ECLIPSE playlist |
| Industrial Heartbeat (Dark Techno) (DistroKid, Herri Hauser) | https://create.roblox.com/store/asset/140420168611046 | 303 s | ECLIPSE hard set (normal-night mix, event mode) |
| Gravity Pulse Through Endless Darkness (DistroKid, Ultimate Music Drive) | https://create.roblox.com/store/asset/80998757630565 | 174 s | ECLIPSE hard set (normal-night mix, event mode) |
| DARK MATTER Hard Techno (DistroKid, ZAVRO) | https://create.roblox.com/store/asset/135249159607746 | 250 s | ECLIPSE hard set (normal-night mix, event mode) |
| Industrial Techno : Acid Wasteland (DistroKid, George Kraniotakis) | https://create.roblox.com/store/asset/96098552379356 | 194 s | ECLIPSE hard set (normal-night mix, event mode) |
| Hardstyle (APM, Kosinus) | https://create.roblox.com/store/asset/1839246774 | 128 s | ECLIPSE hard set (normal-night mix, event mode) |

## The street (5o)

Ground-level district sounds, all on 5o only.

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Las Vegas Traffic 2 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9112822203 | 39 s | Traffic bed along every street's centre line |
| Gas Town Canada 2 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9112787153 | 62 s | Crowd along the sidewalks, plaza, market and transit stop |
| Scanner Beeps 10 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9118777437 | 0.8 s | Walk-signal beep at the crossings |
| Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 27 s) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9125548429 | 27 s | Hum on the ground cars, alternating with the other take |
| Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 28 s) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9125548393 | 28 s | Hum on the ground cars, alternating with the other take |

## The Sky Garden (5o)

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Desert Wind Whistley Light Gusts 2 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9114057128 | 92 s | Wind along the west observation deck |
| Water Fountain 2 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9120557315 | 66 s | Reflecting pool and stepping stones |
| Mountain Birds 2 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9112832297 | 40 s | Gardens by day, fading out at sunset |
| Night Ambience 1 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9112835862 | 50 s | Gardens by night, fading in at sunset |

## Lifts (5o)

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Shuttle Craft Mid Size Interior 1 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9119131979 | 36 s | Cabin hum through a lift ride |
| Elevator Bell Synth Chimes 11 (PSE) (on 5o, not yet on main) | https://create.roblox.com/store/asset/9114302479 | 2.9 s | Arrival chime when a lift reaches a floor |

## Small sounds

Doors, footsteps, grill sizzle, kitchen bustle, the lift lobby chime and rain. The code has no thunder asset.

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Stairwell Door 1 (PSE) | https://create.roblox.com/store/asset/9119569390 | 2.1 s | ECLIPSE flush door opening |
| Door Slams 8 (PSE) | https://create.roblox.com/store/asset/9114153594 | 3.0 s | ECLIPSE flush door closing |
| Door Creak 1 (PSE) | https://create.roblox.com/store/asset/9114135682 | 2.3 s | UMBRA bookcase doors opening |
| Wood Door Creak Squeak 1 (PSE) | https://create.roblox.com/store/asset/9120838740 | 5.0 s | UMBRA bookcase doors closing |
| Roblox's own footstep (built in, not an upload) | none (built into Roblox) | unknown | Every player's steps, varied by floor material |
| action_footsteps_plastic.mp3 (built in, not an upload) | none (`rbxasset://sounds/action_footsteps_plastic.mp3`) | unknown | NPC steps while they walk |
| Fry Or Sizzle 1 (PSE) | https://create.roblox.com/store/asset/9114542867 | 40 s | Grill-table sizzle, one of three loops dealt across the tables |
| Fry Or Sizzle 2 (PSE) | https://create.roblox.com/store/asset/9114542880 | 32 s | Grill-table sizzle, one of three loops dealt across the tables |
| Frying Halloumi Cheese (DistroKid, Human Sound Recorder) | https://create.roblox.com/store/asset/93132518920784 | 72 s | Grill-table sizzle, one of three loops dealt across the tables |
| Pan Rattle Movement On Stove Placing On Off (PSE) | https://create.roblox.com/store/asset/9125720578 | 2 s | Kitchen bustle, now and then |
| Fry Pan Scrape Stove 1 (PSE) | https://create.roblox.com/store/asset/9114542854 | 1 s | Kitchen bustle, now and then |
| Plate China Or Ceramic 1 (PSE) | https://create.roblox.com/store/asset/9117654146 | 0.7 s | Kitchen bustle, now and then |
| Plates Moving Dishes 1 (PSE) | https://create.roblox.com/store/asset/9117656067 | 7.1 s | Kitchen bustle, now and then |
| Pots And Pans 2 (PSE) | https://create.roblox.com/store/asset/9117857275 | 9.6 s | Kitchen bustle, now and then |
| Elevator Bell Synth Chimes 11 (PSE) | https://create.roblox.com/store/asset/9114302479 | 2.9 s | A lift arriving, now and then, in the lift lobbies on both floors |
| Rain On Window 1 (PSE) | https://create.roblox.com/store/asset/9112856881 | 46 s | Rain on the main floor's glass and in the portal, when it rains |
| Rain Through Nearly Closed Window 1 (PSE) | https://create.roblox.com/store/asset/9112858540 | 46 s | Rain on the lower floor, when it rains |

## Hall and portal ambience

Room tone, water, wind and city beds on the main floor.

| Name | Store link | Length | Where it plays |
|---|---|---|---|
| Command Room Tone Deep Air Conditioning Hum 2 (PSE) | https://create.roblox.com/store/asset/9125446564 | 34.6 s | Lift lobby hum |
| Stream Small River 1 (PSE) | https://create.roblox.com/store/asset/9119647236 | 27 s | The hall's water channels |
| Desert Wind Whistley Light Gusts 2 (PSE) | https://create.roblox.com/store/asset/9114057128 | 92 s | Wind in the open portal, stronger in rain |
| Leaf Movement 3 (PSE) | https://create.roblox.com/store/asset/9116248034 | 21.6 s | The portal garden's trees |
| Japanese Traffic 3 (PSE) | https://create.roblox.com/store/asset/9112798079 | 56 s | Far traffic at the portal's open ends, low-passed |
| Barstow Wind Light Blustery Low Howl 2 (PSE) | https://create.roblox.com/store/asset/9113286969 | 37 s | Gusts at the portal's open ends |
| Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 27 s) | https://create.roblox.com/store/asset/9125548429 | 27 s | Air taxi hover hum, alternating with the other take |
| Energy Pass Bys Slow Buzzing Synth Drone Hum (PSE, 28 s) | https://create.roblox.com/store/asset/9125548393 | 28 s | Air taxi hover hum, alternating with the other take |
