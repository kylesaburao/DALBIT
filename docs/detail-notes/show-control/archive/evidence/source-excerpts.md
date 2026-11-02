# Re-inspected ECLIPSE source evidence

These are static excerpts from the user-provided `k-bbq-roblox.zip`, re-read while preparing this plan. They are not runtime observations and do not validate every claim in earlier conversational summaries. The original game source was not changed. Line numbers refer to the files inside the archive.

## `CLAUDE.md`

Lines 153–163. SHA-256: `7eff1639c4f09536da7362452f76db320a9d14f423aab776c85ddc0e689e25e7`.

```text
  153  tests drive them offline (for example Grill, Interact, MenuLayout, Seating, CelebRules, BarRules). Each
  154  file, attribute, remote and Instance tree has one owner, and other writers go through it.
  155  
  156  **Docs:**
  157  - `docs/ROADMAP.md`: phases and their status.
  158  - `docs/DECISIONS.md`: every decision, with the user's words.
  159  - `docs/HANDOFF.md`: everyone's entry point.
  160  - `docs/BUILDER.md` and `docs/DIRECTOR.md`: the two roles. `docs/DIRECTOR-HANDOFF.md` is the live state
  161    (history in `-history.md`).
  162  - `docs/prompts/NN-*.md`: phase and task briefs, with the user's answers recorded in them. A brief's
  163    numbered items are the spec.
```

## `studio/club/client/RaveBus.luau`

Lines 1–38. SHA-256: `704d43b6dc44e00040952a0a587415c9e48c3c38f178b80d084392c2d1da3331`.

```text
    1  --!strict
    2  -- ECLIPSE's rave (README "ECLIPSE rave"): the cones' bus, the one table of shared state between the rave's two client
    3  -- scripts. Its writer is RaveRig (ReplicatedStorage.DalbitClub.RaveRig); its reader is ClubRig's rave hook on the same
    4  -- client. ClubRave re-exports it as ClubRave.bus (the same table).
    5  -- The cones' values this frame, from RaveRig to ClubRig's hook (one table for both): active while RaveRig drives them
    6  -- (ClubRig reads them only while it answers RaveRig's ask); by head number the heads' levels, aims and whether each is
    7  -- white (else the room's colour), by lens the pars' levels and whether each is white; shaft the beams' share of a
    8  -- head's level, speed the heads' share of their pan and tilt caps, open and openRange their cones' opening (0 the wash
    9  -- .. 1 the burst cone), each nil while ClubRig uses its own (RaveRig's cones with Aim off); through a special moment and its ease (ClubRave.moment) accel the heads' acceleration limit in
   10  -- radians a second a second (ClubRig moves them by ClubRave.slew), and blend the share of each head's aim that is the
   11  -- bus's (the rest ClubRig's own scan target; nil: all the bus's)
   12  -- ModuleScript at ReplicatedStorage.DalbitClub.RaveBus. Mirror of studio/club/client/RaveBus.luau in the project folder.
   13  export type Bus = {
   14  	active: boolean,
   15  	heads: { [number]: number },
   16  	aim: { [number]: Vector3 },
   17  	headWhite: { [number]: boolean },
   18  	pars: { [BasePart]: number },
   19  	parWhite: { [BasePart]: boolean },
   20  	shaft: number,
   21  	speed: number?, -- nil: ClubRig uses its own
   22  	open: number?, -- nil: ClubRig uses its own
   23  	openRange: number?, -- nil: ClubRig uses its own
   24  	accel: number?,
   25  	blend: number?,
   26  }
   27  
   28  local bus: Bus = {
   29  	active = false,
   30  	heads = {},
   31  	aim = {},
   32  	headWhite = {},
   33  	pars = {},
   34  	parWhite = {},
   35  	shaft = 0,
   36  	speed = 1,
   37  	open = 1,
   38  	openRange = 1,
```

## `studio/club/client/RaveMoments.luau`

Lines 15–33. SHA-256: `63bd5814c986ce4ff90af6a957b80908cd587345f39f8031b78ac861f64f7d63`.

```text
   15  -- The only time the cones aim together (Kit.ClubLife.Rave.Cones' Moment values): each peak drop in a track's cue map
   16  -- starts one, and at Event any other drop with chance MomentEventChance, drawn from the drop's time so every client
   17  -- agrees (a track with no map has none). A moment runs one shape, never the one before it. Its heads move in black into
   18  -- the shape's first pose before the drop (momentLead: the drop's dark gap beats, else MomentBlackBeats), light on the
   19  -- drop already in it, and run the shape for MomentPhrases phrases (a break inside them included): every cone on at
   20  -- MomentBase, pulsing to the flash peak (conePeak) every MomentPulse beats under the rig's flash cap. Then over
   21  -- MomentEaseBeats each head's aim blends back from the shape's into ClubRig's own scan (the blend 1 to 0 on a half
   22  -- cosine, so it leaves and lands with no jolt) while the cones run their looks again. Through it all the heads move as
   23  -- a real fast fixture would (slew, in ClubRig's hook): at most MomentPanSpeed and MomentTiltSpeed, speeding up and
   24  -- slowing down at most MomentAccel. The shapes run a lap each momentLap beats: the fewest whole beats in which the
   25  -- circle turns no head's beam faster than MomentPanSpeed (momentFactor), over the level's MomentPace (Club half speed).
   26  -- Never at Normal.
   27  --   circle  each head tilts out to its own bearing on a true circle MomentRing of the pit's short half round its
   28  --           middle, the set spinning a lap a lap
   29  --   fan     each head aims across the pit at its own side and sweeps the pit's length and back, one after another
   30  --           from the west side to the east going, the east side first coming back, there and back a lap
   31  --   eight   a figure eight through the pit's middle, its loops along the pit's length, once round a lap, the heads
   32  --           strung MomentChain of a lap along it by their bearings
   33  -- ModuleScript at ReplicatedStorage.DalbitClub.RaveMoments. Mirror of studio/club/client/RaveMoments.luau in the
```

## `studio/club/client/RaveClock.luau`

Lines 23–32. SHA-256: `cf25a913dc853fdc0a096de71e6f1c255b9caabb82fd3e4d13afe623a624cdf9`.

```text
   23  function RaveClock.tempoBeat(bpm: number, maxRate: number): number
   24  	local len = SECONDS_PER_MINUTE / bpm
   25  	while len < 1 / maxRate do
   26  		len *= 2
   27  	end
   28  	return len
   29  end
   30  
   31  function RaveClock.anchor(cues: { Cue }): number
   32  	for _, c in cues do
```

## `studio/club/client/RaveLasers.luau`

Lines 165–179. SHA-256: `ed773403f59d45f30be7ee0d83cce9e3003c13d32d5608695285c900f95d3440`.

```text
  165  function RaveLasers.beam(s: State, i: number, k: number, n: number): (number, number, number, boolean)
  166  	-- the second unit mirrors the first: its beam k is the first's beam n + 1 - k, turned the other way, in its colour
  167  	if i % 2 == 0 then
  168  		local m = n + 1 - k
  169  		return s.beamG[m], -s.beamYaw[m], s.beamTilt[m], s.beamAccent[m]
  170  	end
  171  	return s.beamG[k], s.beamYaw[k], s.beamTilt[k], s.beamAccent[k]
  172  end
  173  
  174  -- the lasers' looks in state s (a set: their look period's LooksAtOnce looks; none at Club, where ClubRig runs them)
  175  function RaveLasers.laserLooks(s: State, P: Params): { [string]: boolean }
  176  	local found: { [string]: boolean }? = s.laserSet
  177  	local set: { [string]: boolean } = if found ~= nil then found else {}
  178  	s.laserSet = set
  179  	table.clear(set)
```

## `studio/club/client/RaveLevel.luau`

Lines 3–14. SHA-256: `946bd4d33181120da268cd12262a5fa746c893b7fe7e782c7fa061a3ff455fe0`.

```text
    3  --   RaveLevel.level(track, hard, event, cue, calm, forced)
    4  --                               -- Normal, Club, Rave or Event: Normal under a cue other than Music or with reduce
    5  --                               -- motion on, Event while the event mode is on, Rave for a hard track or while forced
    6  --                               -- (the staff's LASER SWEEP, ClubLightsNames.Player.Sweep), else Club
    7  --   RaveLevel.scope(level, P)   -- what RaveRig asks ClubRig for at a level: nothing at Normal, the loop alone at Club
    8  --                               -- (P.OwnLoop), the loop and the lasers with the beat flashes at Rave and Event (P.OwnAll)
    9  --   RaveLevel.drive(scope, answer, asked, hookWait, P)
   10  --                               -- how to write, given what ClubRig answered (RaveNames.DRIVE): "none" (nothing asked,
   11  --                               -- or the loop asked of a ClubRig without the hook: ClubRig's show), "wait" (asked, no
   12  --                               -- answer yet), "own" (ClubRig answers the scope) or "over" (the lasers and loop asked,
   13  --                               -- no answer after hookWait seconds: a ClubRig without the hook; write after it)
   14  -- ClubRave re-exports all three. Pure: values in, a name out.
```

## `studio/build/Kit.luau`

Lines 6734–6748. SHA-256: `4850f7218f15d8bf15bd2c1f5fb27c1ee246efabfad57fd92f3a24c2af1b06a4`.

```text
 6734  	Cones = {
 6735  		Enabled = true,
 6736  		Mirror = false,       -- the cones flash alone or in pairs with no mirroring (the user, item 45)
 6737  		GroupMin = 1,
 6738  		GroupMax = 2,
 6739  		BreakPeak = 0.8,      -- a break's flashes dimmed to this share of the level's Peak; the glow and beams stay
 6740  		SwellPeak = 0.9,      -- with no map the flashes from this share at no swell to full at the swell's crest
 6741  		Aim = false,           -- the cones flash on their own; their aim and motion are ClubRig's own scan (the user: "I was mainly
 6742  		                      -- interested in the flashing"); true aims each group by its look
 6743  		Shaft = 2.5,          -- over 1: a cone's long beam still reads after ClubRig thins it by length
 6744  		Glow = 0.3,
 6745  		Open = 1,
 6746  		Air = 0.5,
 6747  		Down = 0.25,          -- sometimes down onto the floor; mostly up into the air (the user, item 40)
 6748  		HitBeats = 1,
```

## `studio/club/tests/rave.luau`

Lines 13–17. SHA-256: `87ad0bed6f0f88dcc45fd9a47d8f885134bce69397259ab2ec1ae35106c294ef`.

```text
   13  -- maps and rig. The mock rig has no moving heads (their CFrame maths is not mocked): the head and strobe flashes are
   14  -- checked on the strobes, which share them.
   15  local ClubRave = require("../client/ClubRave")
   16  local ClubCues = require("../client/ClubCues")
   17  local HaloShow = require("../client/HaloShow")
```

## `studio/sound/client/MusicSync.client.luau`

Lines 2–18. SHA-256: `e7411142f14050d49f8dc87594914a2d1e8244dffdba7d17e64b3fa70044aca2`.

```text
    2  -- Every player hears the same moment of each zone's music (phase 5d, README section 14), on each client: for every
    3  -- AudioPlayer with the playlist tag (ReplicatedStorage.SoundSync's Tag), once it is loaded, a player that is not
    4  -- playing is started when the server clock is inside the track from its TrackStart attribute (this client's copy
    5  -- stops itself at the old track's end, which can come before the new track's attributes arrive, and the server's
    6  -- own IsPlaying never changes at a track change); then its TimePosition is set to the time since TrackStart, when
    7  -- it is more than Tolerance seconds off. While the player carries PausedAt (the staff's pause, phase 5q), this
    8  -- client's copy is stopped and held at PausedAt seconds instead; a resume clears it with a new TrackStart, and the
    9  -- copy plays on from there. The rule is ReplicatedStorage.DalbitSound.Transport's. It runs when a track starts, when
   10  -- the asset changes, on a pause or resume, when this client finishes loading it, when the player stops and when the
   11  -- player streams in, so a late joiner starts mid-track (or holds a paused one). A player the server has stopped is
   12  -- not started: past the track's end the clock is outside the window.
   13  -- While a track plays, the next one's asset (the player's NextAsset attribute, published by the server as it
   14  -- preloads it) is loaded on a silent local player wired to nothing, so the track change finds it loaded; it is
   15  -- dropped once that track has started. Nothing it sets replicates. A player that loses the tag or leaves this client
   16  -- (streamed out) has its connections disconnected and its preload dropped; it is followed afresh when it is back.
   17  -- Script (RunContext Client) at ReplicatedStorage.DalbitSound.MusicSync. Mirror of
   18  -- studio/sound/client/MusicSync.client.luau in the project folder.
```

## `studio/build/Build/ClubRig.client.luau`

Lines 66–77. SHA-256: `c4a82a8fca3432daa130439325363feb8e375beda807280e0e5aa2f7b564d44b`.

```text
   66  -- Motion runs on a frame-time clock that drifts toward workspace:GetServerTimeNow() over ClockResync seconds,
   67  -- so every player sees about the same scan and a clock re-sync never steps it; the heads ease toward their
   68  -- targets (HeadEase) under a speed cap per frame (dt), taking whichever of the two equivalent pan and tilt
   69  -- pairs (pan a half turn round, tilt mirrored) is nearer, so a target passing under a head never whips the
   70  -- yoke round. The VIP heads (the ones nearest the VIP ledge in plan, each with the part of the ledge it can
   71  -- light as its VipLo and VipHi attributes) sweep that part for half of each VipPeriod, always in reach; a pit
   72  -- scan target beyond a head's Range (HeadRange) comes in along the floor
   73  -- toward the point under it, so every pool lands. The lasers tilt between LaserRise and LaserTilt above level (never down: no
   74  -- beam toward the crowd), and each beam ends where a ray along it hits (characters and the lasers excluded), at most
   75  -- LaserMax; an emitter whose lens stands under LaserMinY stays dark. Parts are anchored: the heads move by CFrame
   76  -- from their rest pose (the Pan and Tilt models' Pivot attributes), which is what the server keeps.
   77  -- The club signal, for the club's other client scripts (ClubShake, Hina's drop hands-up): each frame the rig model
```

## Archive identity

Input archive SHA-256: `59178b6319e79b692f347c3872072f0b2b091b024937c4cc4bd9d96450fa311e`.

No original audio assets, model weights, font files, credentials, full git history or copied full game archive are included in the planning bundle.
