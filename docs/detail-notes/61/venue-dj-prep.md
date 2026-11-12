# The player DJ at ECLIPSE and HANMADANG: preparation (brief 61 items 140 and 144)

venue-prep (Opus designer), 2026-11-11. Design preparation only, read from `origin/main` at 123aece04. Nothing here is
built or decided: section 5 holds the questions for the user, section 6 the points for director-1, and section 7 a
build sketch that waits on both.

Paths are relative to `studio/` unless they start with `docs/`. Line numbers are as read at 123aece04. ECLIPSE is the
club, HANMADANG the stadium, and the hall is the entrance hall's DJ booth, the one venue with a player DJ today.

**In short.**
- Both venues already have what a player DJ needs underneath: every track either venue plays has a full beat and
  level analysis (the 33 entries in `club/client/Show/TrackData.luau`), and every one has a saved show for its venue
  (10 at ECLIPSE, 33 at HANMADANG).
- The light shows already read the song's own position from the audio, not the clock. A deck playing 6% fast moves its
  saved show 6% fast with it, so tempo, nudge, loops and cue jumps stay in time with no change to the show data.
- **Recommendation for the light rule:** the lights follow one deck at a time, the deck carrying the bassline. They
  change over at the DJ's bass swap, on the incoming track's next bar. This is item 60's "the show follows whichever
  track is louder", made precise. It needs no show-data regeneration, because every change is in runtime files the
  saved data does not fingerprint.
- DalbitMix is hall-shaped in about a dozen places: one zone constant, singleton instance names, one line chip, one
  hall claim, hall-only analysis and Plan spots. A small venue registry (section 2) makes it per-venue and leaves every
  hall name and value as it is.
- Open DJ bugs that block a second venue are listed in section 2.6. The main one is that presence isn't wired, so
  everyone in the server counts as "in the hall".

## 1. What exists per venue

### 1.1 The gear and where it is

| | Hall | ECLIPSE | HANMADANG |
|---|---|---|---|
| Built gear | 2 decks and a mixer on the console (`build/Build/init.luau` about 4613, `Props.djGear`; remodel proposed in `docs/detail-notes/61/cdj-booth.md`) | Two CDJs, a 4-channel mixer, laptop, headphones (`build/Build/Club.luau:674-782`, `Club.djGear` at `Club.djGearSite()` :709-712; built at `build/Build/init.luau:5164-5166`) | Two DJ sets on the stage podium, `Set01` and `Set02`, each a counter with a mixer and 4 media players (`context/seoul_stadium_djgear.py:1-34`, `DJ_SET_DJS = 4` at `context/seoul_stadium_dims.py:97`) |
| Plan keys | `DJ_CONSOLE` {58,10,78,15}, `DJ_SPOT` (68,7), `DJ_FRONT` (68,22), `DJ_BASE`, `DJ_PLINTH` 1 (`build/Plan.luau:411-422`) | `DJ_CLUB` {223,158,227,182} (the console), `DJ_PLATFORM` {223,150,237,190}, `DJ_CLUB_SPEAKERS`, `CLUB_LED_WALL`, `CLUB_LASERS_BOOTH` (`build/Plan.luau:186-207, 413-420`) | None in `Plan.luau`. The stadium's plan is the context's: `Spots.Sets` in `context/SeoulPlanProduction.luau:21176-21198` (also `context/SeoulPlanStadium.luau:9822-9853`) |
| Where the DJ stands | `DJ_SPOT` (68, 7) at +20, facing north | `Kit.ClubLife.B2B.Deck` = console east edge + WorkGap, y 170 (`build/Kit.luau:6413-6420`), about (227.9, 170) on the plinth at +1, back to the east glass | Set01's stands 1-4 at about x 1673, y -204.5 to -195.5, z 8.333, facing outward over the mixer at (1669.4, -200, 11.7). The podium's one way is the spiral stair in the deck's centre opening, down to the pit under the stage (Workspace.README 33.2, lines 7615-7619; its walkability is checked, 7686-7690). Whether a player can reach that pit from the crowd floor is to be checked |
| Touch points | none | `Club.djGearPoints` (`build/Build/Club.luau:714-760`): jogs, PLAY, CUE, pitch, faders, knobs, cue buttons | set attributes `Station`, `FacingYaw`, per-stand DjFront lights (`context/SeoulPlanStadium.luau:8680-8710`) |

Rule for this round: no new booth model is proposed anywhere. ECLIPSE's player uses the club's existing gear, and the
stadium's player uses the NPC DJs' existing Set01. Any new prompt is made at runtime, not built, because a stadium
model change is a context rebuild (director-1's).

### 1.2 The NPC DJ rosters and how a turn runs

**ECLIPSE** (its own runtime, `ClubLife*` plus `club/B2B.luau`; `DjRotation`, `VenueDjs` and `DjSwap*` are the
stadium's and refuse ECLIPSE: `club/VenueDjs.luau:7-8`):
- The cast is Hina, the headliner, plus two B2B looks (`club/ClubLooks.luau:3-8`). On an event night 3 DJs play B2B
  (`build/Kit.luau:6365`); otherwise Hina plays alone (`club/ClubLifeB2BLoop.luau:237-247`).
- A stint is counted in phrases, not tracks. The DJs hand over every 2 phrases of 32 beats, or one phrase after a
  track change's mix (`build/Kit.luau:6366-6367`, `club/B2B.luau:17-22`). The grid comes from `Tempo_<key>`, else the
  cue map's drop spacing, else 140 BPM (`club/ClubLifeMusic.luau:212-227`).
- Published on `ReplicatedStorage.ClubLife`: `DjOnAir`, `DjMixEnd` and `DjHandoverAt` (`club/DjMix.luau:40-51`,
  `club/ClubLifeB2BLoop.luau:197-201`). On each DJ: `DjRole`, `DjSlot` and `DjNext` (`club/ClubLifeDj.luau:6-10`).
  `DjOnAir` A/B is cosmetic: there is one audio stream.
- **A player seat already exists.** The `EclipseDj` chip (`services/ReplicatedStorage/DalbitWork/WorkConfig.luau:252-261`,
  `seat = true`, no `line`) gives the player today's DECKS. While the player holds it:
  - Hina walks to the free waiting spot and hypes, and the rotation pauses, resuming "from now"
    (`club/ClubLifeDeck.luau:6-12`);
  - an event, or a guest B2B set, takes the deck back and clocks the player out;
  - CROSSFADE is refused at ECLIPSE (`services/ServerScriptService/DalbitWork/Decks.luau:17-21, 392-398`: "its saved
    shows follow one track at a time on the shared clock");
  - HYPE fires the dancers' drop and the camera shake (Workspace.README 35, lines 8730-8745).

**HANMADANG** (`club/VenueStage.luau`, `club/VenueDjs.luau`, `club/DjRotation.luau`):
- Seven DJs: Dain headlines, then Yeseo, Lumi, Ahyoung, Saebom, Junho and Kai (`build/Kit.luau:8552-8555`). Four are
  on stage at once, and the group plays a run of 1 to 4 tracks at one set before walking to the other
  (`build/Kit.luau:9062-9077`).
- Every track change moves the deck to the next of the four on stage: `(play - 1) % 4 + 1`
  (`club/DjRotation.luau:81-83`, `club/VenueDjs.luau:367-394`). The three off stage swap in through the green room.
- Published on the `HanmadangLife` Configuration: `DjStand` and `DjSet` (`club/VenueStage.luau:573-581`), plus
  `DjOnAir` and `DjMixEnd` (:774-800).
- There is no player seam and no "house" concept. The rotation is driven only by the zone's track-change signal
  (`club/VenueDance.luau:341-366`). While the zone is handed to decks, its track never changes, so the NPC on the deck
  would keep miming a stopped track.
- No stadium work chip exists in `WorkConfig.luau`.

### 1.3 Music: how a track is chosen, started and timed

All three venues use the same server playlist, `sound/Playlists.luau`. It shuffles without repeats and never plays two
party tracks in a row (:6-9).
- **Start.** A track starts with `TrackStart` set to `GetServerTimeNow()` and `NextStart` = start + length
  (:277-310). The next track preloads 20 s ahead and starts gaplessly at the end.
- **Position.** Position is `now - TrackStart`, and zone players never change PlaybackSpeed (:72-74;
  `sound/client/Transport.luau:39-41`).
- **Client copies.** Each client seeks its copy when it is more than 0.5 s off (`sound/client/MusicSync.client.luau:4-8`).
- **Lists.**
  - ECLIPSE plays `Kit.Sound.Playlists.Eclipse` (5 tracks) and `Kit.Sound.Party.Eclipse` (5); the hard set takes about
    30% on normal nights (`build/Kit.luau:1014, 1224-1246`).
  - HANMADANG plays 13 festival tracks plus ECLIPSE's 5, and its hard set is 10 plus ECLIPSE's 5
    (`build/Kit.luau:1173, 1231-1232`). That is 33 keys in all, the same 33 the saved-show manifest covers
    (`docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json`, coverage).
- **Stadium player.** The stadium's music is one placed AudioPlayer on 18 emitters (`build/Kit.luau:1174-1186`;
  Workspace.README 33.3, "Sound"). `Playlists.hand` and `release` work on a placed zone exactly as on a house zone (the
  same zone record, `sound/Playlists.luau:27-36, 699-734`).
- **Handing over.** `hand(zone)` stops the zone's player but leaves its `Track` and `TrackStart` attributes
  (:699-721). `release(zone, endsAt)` starts the next drawn track at `endsAt` less 8 s of overlap (:723-734).

### 1.4 How a saved show is chosen, started, timed and synced

Both venues share one show runtime:
- the chain is `RigSession` (`club/client/RigSession.luau:2-5, 104-123`), then `VenueStep`, then `VenueShow`, then
  `VenueTrack` and `ShowCore`;
- ECLIPSE drives it through `RigClub`, HANMADANG through `RigStadium`.

- **Which show.** The key is the `Track` attribute on the venue's music player (`club/client/RigClub.luau:626-627`;
  `club/client/RigStadium.luau:413-432`). The saved scene numerics are looked up by (venue, key) through
  `PreparedTracks.get` (`club/client/RaveRigVenue.luau:217-219`; `PreparedNumerics/Index.luau`).
- **The playhead.** The playhead is the local AudioPlayer's `TimePosition`, which is song seconds
  (`RigClub.luau:563`, `RigStadium.luau:419`). It is not `now - TrackStart`. ECLIPSE finds its player through the rig's
  `Music` ObjectValue (`RigClub.luau:487-492`); the stadium uses its placed player.
- **Tempo.** Every cue, beat and section in the saved and compiled show is in song seconds. So a player running at
  speed s moves the show at speed s, in time with the music.
- **Seeks and jumps.** The rig's seek test already scales by the player's speed:
  `VenueStep.jumped(pos, lastPos, dt, PlaybackSpeed, beat)` (`club/client/VenueStep.luau:100-101`). A seek resets the
  event cursors so nothing replays (`club/client/VenueShow.luau:38-41`). `Show/Transport.luau` has a `rate` field
  (:2-7, 48-56), but nothing at runtime uses it.
- **A track change.** A new key bumps the session's epoch and swaps the show hard (`VenueShow.luau:337-341`).
  `Show/Transitions.luau` only blends cue to cue inside one track (:1-7). A track compiles on its first frame unless
  `session.prepare(key, duration, comfort)` ran first (`VenueShow.luau:386-389`).
- **No saved show.**
  - A track with no analysis plays BASELINE on a steady tempo (`VenueShow.luau:292-296`).
  - A shipped track missing its numerics plays an empty frame (:306-309).
  - The player missing altogether leaves the stadium rig resting dark (`RigStadium.luau:385-411`).
- **Comfort (partly checked).** One flash cap is applied last, on the room's frame clock:
  `room.clock += input.dt` and `FlashGuard.emitter(..., room.clock, input.flashMaxRate)`
  (`club/client/RoomLights.luau:369, 422`). Its header says it covers laser projectors and arch domains. I did not
  trace what feeds `input.dt`, nor whether the heads, the room strobes and ClubRig's own strobes have any wall-time
  cap, or rely only on the compiled plan, which is planned in song time. A show played 12% fast could then flash up
  to 12% over the plan's rate. **To be checked** (section 6, point 9).

### 1.5 What drives the lights, lasers and screens

| Output | Source |
|---|---|
| ECLIPSE heads, engine lasers, room strobes, wash, LED and VIP fields, blasts | the saved show's frame (`RigClub.luau:56-69`, `VenueShow.luau:47-51`) |
| ECLIPSE base layer (wash level, halo swell) | a live AudioAnalyzer wired off the rig's `Music` player (`club/client/ClubRigLevels.luau:39-47`, called by `build/Build/ClubRig.client.luau`) plus the cue map |
| ECLIPSE DJ screens and DJ gear hands | `ClubBeat` at `now - TrackStart` (`club/client/DjScreens.client.luau:12-17`; `club/client/DjPlan.luau:4, 44-47`) |
| ECLIPSE dancers, drops, B2B timing (server) | `ClubLifeMusic.playingOf`, which is `now - TrackStart` (`club/ClubLifeMusic.luau:150-167`), and `club/CueClock.luau:49`, which expects speed 1 |
| Stadium heads, cones, lasers, rings, strips, haze, blasts | the saved show and the analysis, all sampled at (track, TimePosition). There is no live audio anywhere in the stadium rig (`RigStadium.luau:461, 477`; `club/client/StadiumLasers.luau:2-16`; `club/client/HazeSwell.luau:2-16`) |
| Stadium DJ front lights | the server's `DjSet` and `DjStand` (`club/client/StadiumDjLights.luau:2-21`) |
| Staff LIGHTS cues, both venues | server attributes on top of everything (`club/client/ClubLightsRig.client.luau:2-26`; `club/client/StadiumLightsCues.luau`) |

**What a handed venue would do today.** If DalbitMix handed ECLIPSE's or the stadium's zone over now:
- the zone's player stops but keeps its `Track`;
- the rig keeps reading that stopped player, so the show stalls on the old track's position (to be checked in Play:
  what `TimePosition` reads after `Stop()`);
- ECLIPSE's live analyzer hears silence, because the decks play through their own players
  (`player/client/MixEngine.luau:150-200`);
- the server's dancers, screens and NPC DJ clocks keep counting `now - TrackStart` on a track nobody hears.

So every light option in section 3 first needs the same thing: an **on-air source**. That is one place that says,
per venue, which player the show and the server clocks follow (the zone's player, or a deck), with its track, song
position and speed.

## 2. What DalbitMix assumes is the hall, and the per-venue change

### 2.1 The hall assumptions, line by line

**The zone.**
- `MixConfig.Audio.HallZone = "Dj"` (`services/ReplicatedStorage/DalbitMix/MixConfig.luau:340`) is read for:
  - the server zone (`services/ServerScriptService/DalbitMix/Mix.server.luau:71`);
  - the panel's track list (`player/client/MixPanel.client.luau:112`);
  - the output routing (`player/client/MixEngine.luau:155`);
  - HallPulse's bass scale and house watch (`player/client/HallPulse.client.luau:118, 389`).

**Singleton names.** Two venues would collide on every one of these:
- deck state on `ReplicatedStorage.HallMix` (`MixNames.luau:128`);
- the remotes `MixRequest` and `MixRated` (:127);
- the line strip `HallMixLine` (`MixLineNames.luau:99`);
- the console folder `MixLineConsole` (:125);
- the bus `ServerStorage.DalbitMix` (:124);
- the client audio folder `SoundService.HallMixAudio` (`MixAudioRules.luau:54`).

`MixDecksEnv.fresh` destroys any existing instance of the same name (`MixDecksEnv.luau:28-37`), so a second venue would
wipe the first.

**One line chip.** `Mix.server` keeps the last chip with `line == true` (`Mix.server.luau:59-70`), and only `HallDj`
has it (`WorkConfig.luau:241-250`).

**One hall claim.** `DeckHooks.claimHall()` is a single global token (`services/ServerScriptService/DalbitWork/DeckHooks.luau:274-288`).

**Plan spots, all hall-only:**
- `DJ_SPOT` is the idle-clock spot: a DJ within 12 studs at `Z_MAIN` counts as busy (`Mix.server.luau:105-116`,
  `MixLine.luau:156-160`);
- `DJ_CONSOLE` places the JOIN prompt, assuming the booth faces +y (`MixLineSpot.luau:20-23`);
- `DJ_FRONT` is HallPulse's gate (`HallPulse.client.luau:64-70`).

**Analysis.**
- The server reads only `HallTrackData` (`MixDecksEnv.luau:17, 52-75`), and LOAD refuses any key without hall analysis
  (`MixDecksRequests.luau:118-119`).
- The panel's waveform and BPM read `HallTrackData` too (`MixPanel.client.luau:25, 132, 166`).
- The venue tracks' analysis is a different module, `Show/TrackData` (`club/client/Show/TrackData.luau`), with the same
  `TrackAnalysis` shape and all four curves on all 33 tracks (no `missing` entries).

**Audio routing.** The deck chains are wired to whatever the hall zone's player feeds (`MixEngine.luau:178-200`, via
`MusicFade.outputs`). This part is already venue-neutral once the zone is a parameter: ECLIPSE's eight speakers and the
stadium's 18 emitters are those zones' outputs.

**The sound handover.** This is venue-neutral already:
- `MixDecks.take` calls `hand` (`MixDecks.luau:125-143`), and deck A takes over the handed track at its position;
- `release` (:186-203) is called from `MixLineApply.settle` (`MixLineApply.luau:315-336`).

The handed track must have analysis. It always will at all three venues, because each venue's list is exactly its
analysed keys.

**The line rules.** `MixLineRules`, `MixLineTurn`, `MixLineVote`, `MixLineB2b` and `MixLineData` take plain data and
know no venue (`MixConfig.luau:242-267`). The hall enters only through presence, the Plan spots and the wiring.

**Pay.**
- JOB through `DeckHooks.job` (`MixLineApply.luau:350-367`).
- SHIFT through the line chip's seat (`Mix.server.luau:218`).
- HEADLINER's count through `ProfileApi.bump` and `SetRated(player, word, zone)` with zone `"Dj"`
  (`Mix.server.luau:224-232`).

**Words.** "HALL DECKS" (`MixNames.luau:240`), "NO ONE ELSE IN THE HALL" (:246), "out of the hall"
(`MixLineNames.luau:70, 85`).

**HallPulse.** It is hall fixtures only (`HallPulseFixtures.luau:22-30`). Its pattern, deriving everything on the
client from the published deck state, is the model for any venue.

### 2.2 What the state already publishes for a show to follow

On `HallMix` (`MixNames.luau:128-160`, `MixState.luau:157-192`):
- per deck: Track, Anchor, Pos, Playing, Tempo, Nudge, Cue, LoopStart, LoopLength and Owner;
- per channel: Low, Mid, High, Filter and Fader;
- shared: Crossfader.

Each client computes a deck's position as `pos + (t - anchor) x speed` with `speed = 1 + tempo + nudge x 0.04`
(`DeckMath.luau:63-80`). Writes are event-driven, with changed attributes only (`MixDecksRequests.luau:279`,
`MixDecksWatch.luau:229`).

**Not published:** which deck is on air or louder, and the judge's levels. Section 3's rule needs one new pair:
`ShowDeck` (A or B) and `ShowAt` (the server time of the change).

### 2.3 The smallest per-venue change: a venue registry

There is one new pure module in `ReplicatedStorage.DalbitMix`. Its hall entry reproduces today's literals exactly, so
every hall name, attribute and test stays byte-identical. The other two entries land switched off until their slices.

```luau
-- MixVenues: the venues a player DJ can play, one entry each (draft for the design round)
export type VenueId = "Hall" | "Eclipse" | "Hanmadang"
export type Point = { x: number, y: number, z: number }

export type Booth = {
	stand: Point, -- where the DJ stands at the decks (hall: Plan.DJ_SPOT at Z_MAIN; ECLIPSE: Kit.ClubLife.B2B.Deck on
	-- the plinth; HANMADANG: Set01's stands 2 and 3 midpoint, from SeoulPlanProduction Spots.Sets)
	facing: number, -- the yaw the DJ faces, so the prompt and the stand follow the booth, not +y
	prompt: Point, -- the JOIN DJ LINE prompt's place (made at runtime, never built). Hall: today's, off DJ_CONSOLE's
	-- north edge. ECLIPSE: off DJ_CLUB's pit (west) face at y 170, between the pit rim (x 214) and the console (x 223),
	-- to be checked. HANMADANG: on the floor at the stage front, to be checked (the floor starts at InnerR 40)
	busyRadius: number, -- the idle clock's "at the decks" radius (today 12 at the hall)
	arrive: "Walk" | "Carry", -- Carry: the called-up DJ is moved to the stand and back (the stadium podium)
}

export type MixVenue = {
	id: VenueId,
	enabled: boolean, -- a venue's entry lands off and is switched on by its own slice
	zone: string, -- the Kit.Sound.Playlists zone the decks take over: "Dj", "Eclipse", "Hanmadang"
	word: string, -- the screen word: "HALL", "ECLIPSE", "HANMADANG"
	chip: string, -- the WorkConfig chip the line seats: "HallDj", "EclipseDj", and a new stadium chip
	names: { -- the venue's own instances; the hall's are today's names
		state: string, -- "HallMix"
		line: string, -- "HallMixLine"
		audio: string, -- "HallMixAudio"
		console: string, -- "MixLineConsole"
		request: string, -- "MixRequest"
		rated: string, -- "MixRated"
	},
	tracks: { string }, -- LOAD's list: Kit.Sound.Playlists[zone] then Kit.Sound.Party[zone]
	analysis: "Hall" | "Show", -- HallTrackData, or Show/TrackData (read only, never edited)
	presence: "Room" | "ShowVenue", -- RoomAt's rects (the hall), or VenueAt over Kit.ShowVenues (the shows' zone box)
	booth: Booth,
	show: "None" | "Saved", -- Saved: the server publishes ShowDeck and ShowAt, and the venue's rig follows them
	lights: "HallPulse" | "Rig",
	house: "None" | "EclipseBooth" | "StadiumStage", -- the NPC roster adapter that yields to a player and comes back
}
```

**What changes around it.**
- **Server.** `Mix.server` builds one `MixDecks` and one `MixLine` per enabled entry, each with its own state, names and
  tick. The chip is found by `venue.chip`, not by "the last line chip".
- **The claim.** `DeckHooks.claimHall()` becomes `claim(zone)` / `claimed(zone)`. `claimHall` stays as the hall's
  alias until its callers move.
- **Analysis.** `MixDecksEnv` takes the venue's analysis module. `MixBeat` already reads either shape.
- **Client.** The panel, audio and line HUD bind to the venue the local player is seated or queued at, or else the one
  they stand in. The audio chain is built only for the venue the player is in, never all three at once.
- **The prompt.** `MixLineSpot` takes `booth.prompt` and `booth.facing`.
- **Presence.** `RoomAt` is used for the hall. For the two show venues, the existing `club/client/VenueAt.luau`
  (pure; ClubLights already uses it on the server, `club/ClubLights.luau:7, 90`) is used over `Kit.ShowVenues`.
- **Plan and Kit.** No `Plan.luau` edit, because the Plan is a fingerprinted show input (section 6). Every spot is
  derived from values that exist now: Plan keys, `Kit.ClubLife.B2B`, and SeoulPlan's `Spots.Sets`. New values go in a
  new Kit section that the show compiler never reads.

### 2.4 Line, turns, vote and pay per venue

The rules carry over unchanged (items 69 to 79): 3 songs a turn, the line, a vote by the venue's players only, B2B,
a JOB per good blend, and SHIFT per completed turn. Three things become per-venue:
- the presence test;
- the busy spot;
- the zone passed to `SetRated`, so goals can tell venues apart.

Whether one player may queue at two venues is question 9.

### 2.5 The sound handover per venue

`hand` and `release` need no change for either venue. What changes is what follows the zone while it is handed:
- **The show.** Both rigs follow the on-air source (section 3).
- **ECLIPSE's server clocks** (dancers' drops, the B2B schedule, `CueClock`) follow the on-air source: track, position,
  speed. `CueClock`'s continuity test multiplies by the speed (`club/CueClock.luau:49`).
- **ECLIPSE's DJ screens and gear hands** read the deck's position, not `now - TrackStart`.
- **The stadium's NPC rotation** holds while handed and resumes on release (section 4).

### 2.6 Open DJ bugs that would affect a venue

From `docs/builders/mb2.md` open item 0 and `docs/reviews/61-dj-review.md`. g2 and bug-review are working on them now,
and landings continue. Main moved after 123aece04 with f92a78c75, 7d0138542 (B6, below, now fixed) and 21b9262df
(panel waveform ticks); items 1 to 5 and 7 below were still open at that point.
1. **Presence isn't wired (G1).** `MixLineProbe.presence` returns true for everyone (`MixLineProbe.luau:71-90`). With
   two venues, the hall's vote and B2B invites would count the stadium's players. This blocks slice 1.
2. **Retake during a pending release (item 142).** `hand` refuses while the zone is still handed, so the DJ is seated
   with no decks (`MixDecks.luau:127-129`). `Playlists.handed` exists but isn't called. This applies equally at every
   venue.
3. **Any failed take leaves a seated DJ with no decks.**
4. **A genuine second fill hands back at once** (`heldDeck` is nil, so `releaseAt = now`; `MixLineApply.luau:324-333`).
5. **An ended track is never filled while the house holds and a line waits.** Outro quiet stretches trigger fills.
   Every venue track needs the same check against its analysis; the hard sets have long breakdowns.
6. **HallPulse's house branch was unreachable (B6)**, fixed at 7d0138542: the house track now drives the hall
   lights whenever the hall isn't handed. The lesson carries over: the venues' on-air source must key on "handed",
   not on "the state exists".
7. **The item 141 fixes are not Play-tested.**

## 3. The light through a mix

**Common ground.** Each option needs the on-air source from 1.5. Its cost is the same for all three:
- The rigs' input reads a player and a track from that source, instead of always the zone's player. This is in
  `RigClub.luau:487-492, 620-660` and `RigStadium.luau:413-432`.
- On a client, the deck's player is the local AudioPlayer that MixEngine already builds. Its `TimePosition` is song
  seconds, and its `PlaybackSpeed` is the deck's speed (plus the ±1% sync bend), so `VenueStep.jumped` stays right.
- ECLIPSE's live analyzer gets a wire from the mix's output (`ClubRigLevels.luau:39-47`). `RigClub` gives the show
  no input unless ClubRig answers RaveRig's ask (`RigClub.luau:607, 633-636`, the `unanswered` branch). ClubRigHook's
  answer reads as independent of the analyzer's level (`club/client/ClubRigHook.luau:4-15`), so the analyzer wire
  should matter for the base layer only. That is to be confirmed in the ECLIPSE Play run. If silence does stop the
  answer, the wire becomes a prerequisite for the whole ECLIPSE show.
- On the server, `ClubLifeMusic.playingOf` and `CueClock` read the same source with its speed.
- When a deck LOADs, the client calls `session.prepare(key, ...)`, so the switch never compiles on its first frame.

**None of these files is fingerprinted by the saved show data, on one condition.** The condition: the seam's new
names and types must live in unlisted modules (for example a new names module beside the seam), because the
no-magic-strings rule would otherwise pull them into `RigTypes`, `RaveRigNames`, `VenueNames`, `ClubNames` or
`RaveNames`, which are in the list. I checked each against the dependency list in
`docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json`:
- **Not in the list:** `RigClub`, `RigStadium`, `RigSession`, `VenueStep`, `ClubRigLevels`, `ClubBeat`, `CueClock`,
  `ClubLifeMusic`, `DjScreens`, `DjPlan` and all of DalbitMix.
- **In the list:** `VenueShow`, `VenueTrack`, every `Show/*`, `RoomLights`, `RaveClock`, `ClubCues`, `CueMaps`,
  `DjGearTimes`, `Plan.luau` and Kit's compiler reads. An edit to any of these is a director-1 regeneration, even when
  the output wouldn't change.

### Option 1: follow the louder deck, switching at the crossfader's midpoint on a phrase line (item 140's first)

- **Show runtime.** Only the common ground, plus the switch rule. The server publishes `ShowDeck` and `ShowAt`. The
  switch is a track change the session already handles: an epoch bump, entering the new track's show at its position
  as a seek. **No fingerprinted file changes, so no regeneration.**
- **The movement-data procedure.** Not triggered: no stage, fixture, movement, track membership or show input changes
  (README "Decide what changed", third row). `prepared_freshness` must pass, and `eclipse_proofs.sh` and
  `rave_golden.sh` must read SAME, because ECLIPSE's rig code changes.
- **Network.** Two attributes per blend.
- **Tempo and nudge.** Exact, because the show reads the deck's song position.
- **The weakness.** Many DJs leave the crossfader in the middle and blend on the channel faders and EQ. The switch
  would then never fire, or fire on the wrong deck. A phrase-line snap can also wait up to a phrase, about 15 s at
  128 BPM, after the room has clearly changed track.

### Option 2: cross-dissolve the two decks' shows by the crossfader

- **Show runtime.** Two show sessions at once, plus a blend of their outputs.
  - A moving head can't aim two ways: interpolating two choreographies points the beams at nothing in particular.
    Lasers have the same problem. A real dissolve has to live in the compositor, `ShowCore` and `VenueShow`, which are
    fingerprinted, so it needs **a regeneration and new proofs**.
  - Two flash budgets add up. The final cap in `RoomLights.luau:369, 422` would ramp away many of both shows' hits
    for the projectors it covers; whether the heads and strobes are capped at all is to be checked (1.4). So two
    shows could exceed the flash cap, which on its own may rule this option out.
  - The stadium's 168-head rig would run two full evaluations a frame.
- **The movement-data procedure.** Yes: a show-input change, a full `generate_numerics.py --plain` and `--check
  --plain`, and both proofs. The saved scene numerics themselves wouldn't change, but every fingerprint would.
- **Network.** None beyond the common ground.
- **Tempo and nudge.** Exact per session.
- **Verdict.** The highest cost, and it looks worst at the moment that matters most.

### Option 3: a live beat layer over a generic show during the overlap, each deck's saved show returning when it plays alone

- **Show runtime.** A new "overlap mode" in the rig: BASELINE-like heads and room driven by the decks' beat, from
  `MixBeat` over the analysis, as HallPulse does.
  - ECLIPSE has a live layer to build on (`ClubRigLevels`).
  - The stadium has no live path at all. Its nine output families all read the saved show, so each needs a new
    overlap writer.
  - It can be done outside the fingerprinted files, if the rig writes the bus itself during the overlap rather than
    through `VenueShow`.
- **The movement-data procedure.** Not triggered if kept in the rig. Triggered if done through `VenueShow` or `Show/*`.
- **Network.** None beyond the common ground.
- **Tempo and nudge.** Exact, since the beat comes from the deck state.
- **Verdict.** It is the most new code, about a new show per venue. The room drops to a plain beat show for the 16 or
  more beats of every blend, which is when a lighting operator would be at their busiest.

### Option 4 (recommended): follow the deck carrying the bassline, switching at the bass swap on the next bar

This is option 1 with a better trigger. It is item 60's "the show follows whichever track is louder", with "louder"
made precise.
- **Which deck.** The judge already computes each deck's effective bass every 0.25 s: its bass curve x LOW gain x the
  filter's pass at 100 Hz x fader x crossfader gain (`docs/detail-notes/61/dj-workflow.md` section 3). The show deck
  is the deck whose effective bass is higher. If both bass levels are under the audible floor, the higher full level
  decides.
- **When.** When the other deck's bass passes the show deck's and stays above it for one beat (the hysteresis, so a
  kick-for-kick overlap doesn't flicker), the server sets `ShowAt` to the incoming deck's next downbeat. That is at
  most one bar, under 2 s at 128 BPM, read from its analysis grid.
- **Special cases.**
  - If the show deck goes silent or stops, the change happens at once.
  - A loop or a cue jump on the show deck plays as a seek in its own show, which the session already handles.
  - With no player DJ, the show follows the zone's player exactly as today.
- **Why the bass.** The bass swap is the musical moment of a club transition: the instant the new kick and bassline
  take the room. A hard scene change on that downbeat reads as a lighting operator's cue, not a glitch. It works
  however the DJ blends (crossfader, channel faders or EQ), and it uses a number the judge already has.

**Costs.**
- **Show runtime.** The common ground plus one pure rule module on the server, with offline tests: the bass compare,
  the hysteresis and the downbeat snap.
- **Show data.** No fingerprinted file changes, so no regeneration.
- **The movement-data procedure.** Not triggered. The final candidate runs `prepared_freshness`, `eclipse_proofs.sh`
  and `rave_golden.sh` against its base (they must read SAME for house playback) and the `prepared`, `venue_wire` and
  `rave_show` suites.
- **Network.** Two attributes per blend.
- **Tempo and nudge.** Kept by reading the deck's song position. Up to 12% fast (+8% tempo, +4% nudge) the show runs
  12% fast. Its planned flashes then come up to 12% closer together. Whether every family's flashes stay under the
  venue's cap at that speed is to be checked (1.4, and section 6 point 9). If they don't, the fix is a runtime cap in
  an unlisted file, or a plan margin of 12% (a regeneration). Key lock doesn't touch the show.
- **Where it costs a little.**
  - Each switch enters the incoming show mid-song, so its scene starts cold, without its build-up. That is acceptable
    on a bass-swap downbeat and is what a seek does today.
  - The first switch to a track not yet prepared would hitch; prepare-on-LOAD covers it. Today's per-key first-use
    cost is not recorded in the 45 notes (their 91 s figure is the old baseline before the saved data), so the slice 4
    Play run measures it.

**Recommendation: option 4.** It confirms item 60, makes it work for every way of blending, keeps the saved shows
exact under tempo, nudge and loops, and needs no show-data regeneration.

## 4. The NPC DJ hand-over per venue

**ECLIPSE (the `EclipseBooth` adapter).** This builds on `ClubLifeDeck`'s existing yield:
- **Yield.** When the line's first DJ is called up, Hina finishes her phrase. The hand happens at the next phrase line
  of the playing track: she walks to the waiting spot and hypes, as today. The B2B rotation pauses.
  - The player stands at `B2B.Deck`.
  - A B2B guest takes the other CDJ, deck B on the north side (`Kit.ClubLife.Gear.Players`).
  - The on-air track is handed to deck A at its position.
- **Return.** When the line empties and the last track's end is known, `release` starts the house's next track 8 s
  under it. Hina walks back on that downbeat and becomes primary again, and the rotation resumes "from now".
- **Event nights** (3 NPC DJs B2B) conflict with the hall rule that an event never removes a DJ. That is question 3.
- **Retires** with the mixer at ECLIPSE: the `EclipseDj` seat chip and today's DECKS verbs there (NEXT, SKIP, the pads,
  HYPE). The chip becomes the line's seat. Whether HYPE survives is question 4.

**HANMADANG (the `StadiumStage` adapter; new, in `VenueStage`/`VenueDjs`).**
- **Yield.**
  - At call-up, the group walks off the stage to its waiting spots (the recommendation in question 5; the other
    answers keep them on stage as hype DJs or move them to Set02). The rotation's play counter holds.
  - The player reaches Set01's middle stands, carried or walking (question 6), facing the floor.
  - `DjSet` and `DjStand` are published as the player's stand, so the DjFront light over the player plays and the
    others go dark (`StadiumDjLights`).
- **Return.** On release, the next track starts 8 s under the last. The group walks back so the next NPC is on the deck
  by its start, and the rotation resumes from its held counter. The player is carried back to the floor at the turn's
  end.
- **Hold.** `VenueDjs` gets a hold: while handed, no track change can advance it, and nothing else may advance it
  either.

**The hall.** There is no NPC on the decks. The hall's DJ chip already has the line.

## 5. Questions for the user

Plain words, recommended option first, at most 4 per batch.

**Batch 1: the lights and ECLIPSE**

1. **When a player blends two songs at ECLIPSE or HANMADANG, when do the lights change over to the new song?**
   - **At the bass swap, on the next bar (recommended).** The lights follow whichever song carries the bassline, and
     change the moment the DJ brings the new bass in. This works however the DJ blends.
   - When the crossfader passes the middle, on the next 32-beat line. This never fires if the DJ blends on the
     channel faders with the crossfader centred.
   - A plain beat show for the whole overlap, then the new song's full show. The room goes simpler during every blend.
   - Both songs' shows blended by the crossfader. This is the most work: it means rebuilding the show data, the moving
     lights can't point two ways at once so they wander between the two, and two shows' flashes together may pass the
     flash limit.
2. **Which venue opens first?**
   - **ECLIPSE first, then HANMADANG (recommended).** ECLIPSE has the gear and an NPC hand-over already.
   - Both together.
   - HANMADANG first.
3. **On an ECLIPSE event night, when the three guest DJs are due on:**
   - **The player finishes their turn, then the guest DJs take over, and the line waits until the event ends
     (recommended).**
   - The event takes the decks at once, and the turn pays as completed.
   - Players keep the decks through events, and the guest DJs wait.
4. **ECLIPSE's current deck buttons (NEXT, SKIP, the pads, HYPE) when the full mixer arrives there:**
   - **Retire them all. The crowd's cheer comes from good blends, and the drops from the song's own show
     (recommended).**
   - Keep a HYPE button on the mixer at ECLIPSE.

**Batch 2: HANMADANG**

5. **Where the player DJs on the stadium stage:**
   - **At the main DJ set's centre. The NPC DJs leave the stage to their waiting spots until the house takes the music
     back (recommended).**
   - At the main set, with the NPC DJs staying beside the player as hype DJs.
   - At the second set, while the NPC DJs stay on the main set.
6. **How the player gets up onto the stage:**
   - **A JOIN DJ LINE point on the floor at the stage front. When called up, the player is moved onto the stage, and
     back to the floor after the turn, as the lifts move riders (recommended).**
   - The player walks up the stage's existing spiral stair from the area under the stage. This works only if players
     can reach that area from the floor, which is to be checked; if they can't, it means rebuilding part of the
     stadium.
7. **The stadium DJ role:**
   - **A new HANMADANG DJ role with the same unlock and pay as the hall DJ (recommended).**
   - One DJ unlock and role for all three venues.
   - The stadium pays nothing; it is for fun.
8. **Songs per turn at the stadium:**
   - **3, as the hall (recommended).**
   - 2, because more people are waiting.

**Batch 3: across the venues**

9. **Can a player stand in more than one venue's DJ line?**
   - **One line at a time. Joining another leaves the first (recommended).**
   - Any number of lines.
10. **Which songs the decks can load:**
    - **Every song the venue plays, including its hard set, any time: ECLIPSE 10, HANMADANG 33 (recommended).**
    - Only the normal-night list, with the hard set during events.
11. **Good sets at ECLIPSE and HANMADANG:**
    - **Pay like the hall and count toward HEADLINER the same (recommended).**
    - Count toward HEADLINER only at ECLIPSE and HANMADANG, with no extra pay.
    - A separate title per venue.
12. **Who can vote to skip a DJ:**
    - **Only the players in that venue at the time (recommended).**
    - Everyone in the server.

## 6. Points to settle with director-1

director-1 owns the serves, the MOONLIGHT turns, the show-data regenerations and the Rust tooling.

1. **No regeneration on the recommended path.** director-1 confirms that the on-air source, the show-deck rule and the
   rig seams touch no file in the saved data's fingerprint list (section 3). The candidate proves it with
   `prepared_freshness`. When: before slice 3 starts.
2. **The proofs.** The rig slice changes code ECLIPSE runs, so its final candidate runs `eclipse_proofs.sh --plain
   <base>` and `rave_golden.sh <base>` by hand (the 45 README). Both must read SAME, since house playback is unchanged.
   director-1 approves that run's slot. When: at slice 3's landing.
3. **No `Plan.luau` edit, no context edit.** Spots are derived from existing Plan, Kit and SeoulPlan values, and the
   stadium prompt is made at runtime. If the user picks walking (question 6) and the area under the stage is not
   reachable from the floor, opening a route is a stadium context rebuild plus a full numerics regeneration on
   director-1's schedule, and the stadium slice waits for it.
4. **ECLIPSE's live analyzer** is wired in `build/Build/ClubRig.client.luau`, a Build file that merges only at its
   owner's MOONLIGHT turn.
   - **Preferred:** the mix's client adds a wire into the analyzer at runtime, with no Build change.
   - **If director-1 prefers the Build change:** it needs a MOONLIGHT turn.
5. **New Kit values** go in a new section the show compiler never reads. `prepared_freshness` still runs (BUILDER.md
   3a).
6. **Serves.** All new files, no folder deleted or renamed, so no Rojo serve plan is needed (Rojo quirks).
7. **A future regeneration.** If the user later wants option 2, or a show that blends inside `VenueShow`, that is
   director-1's regeneration with new proofs. Not proposed now.
8. **Item 60's record.** director-1 agreed the show follows the louder track. Option 4 defines "louder" as the
   bassline with a one-bar snap; director-1 confirms that refinement.
9. **Flash caps under tempo (to be checked before slice 3).** Trace whether the heads, the room strobes and ClubRig's
   strobes are capped at runtime in wall time, or only by the compiled song-time plan. If only by the plan, at 12% fast
   they can run up to 12% over its rate; the choice is then a runtime cap in an unlisted file, or a 12% margin in the
   plan (a regeneration). The probe for it is `flash_probe`'s ROOMRATE lines at a 1.12 rate.

## 7. Build sketch (pending the design round; not a brief)

Authored as preparation only. It authorizes no build: each slice becomes a brief after the user's answers and
director-1's points, and lands per `docs/BUILDER.md` 3a (its own direct suites, `prepared_freshness` when Kit is
touched, and the gate).

Handoff workflow: not offered; assessed unnecessary (a sketch whose slices are each briefed and handed off separately
by the director).

0. **Blockers first (g2's loop, already running).** Presence (G1) through `RoomAt` and `VenueAt`, and item 142's retake.
   Suites: `mix_line`, `mix_decks`, `mix_takeover`, `mix_line_rules`, and the gate.
1. **The registry, hall only.** Add `MixVenues` with the hall entry. Server: per-venue names, chip and `claim(zone)`.
   Client: binding by venue. The hall must stay byte-identical in names and values.
   - Suites: every DalbitMix suite (`deck_math`, `mix_state`, `mix_names`, `mix_judge`, `mix_line*`, `mix_decks`,
     `mix_takeover`, `mix_panel*`, `mix_audio_rules`, `mix_track_list`), the DalbitWork deck suites, `prepared_freshness`
     if Kit is touched, and the gate.
   - Pass: no hall test expectation changes.
2. **The show-deck rule.** A pure server module: bass compare, hysteresis and downbeat snap. Publishes `ShowDeck` and
   `ShowAt`, and is off for the hall.
   - Offline tests over the analysis: a channel-fader blend, a crossfader blend, an EQ bass swap, a kill on both decks,
     a loop, and a stop.
3. **The on-air source and the rig seams.**
   - Client: `RigClub` and `RigStadium` read the source; prepare-on-LOAD; ECLIPSE's analyzer wire.
   - Server: `ClubLifeMusic` and `CueClock` read the source with its speed.
   - Suites: `prepared`, `venue_wire`, `rave_show`, `prepared_freshness`, the club suites the server change reaches, and
     the gate. By hand, `eclipse_proofs.sh` and `rave_golden.sh`, which must read SAME.
4. **ECLIPSE on.** The ECLIPSE entry, the `EclipseBooth` adapter on `ClubLifeDeck`, and the retirements from
   question 4. DJ screens and gear hands read the deck.
   - One two-client Play run: a blend on each method, the bass-swap switch, tempo at +8% and -8% with the show in time,
     a loop, a vote, the hand-back and Hina's return.
5. **HANMADANG on.** The stadium entry, the `StadiumStage` adapter (hold, walk-off and resume in `VenueDjs`), the
   carry to and from Set01, the runtime prompt, and the stadium chip.
   - Suites: the venue and stadium club suites (not the Seoul generators, unless question 6 needs a new route), plus the
     gate.
   - One two-client Play run at the stadium.
