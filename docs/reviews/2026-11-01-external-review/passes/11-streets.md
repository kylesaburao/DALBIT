# Pass 11: Streets

Reviewed by scope(s): 10s.
Findings: Medium 2, Low 6 (total 8).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F11-01 | Medium | Error handling and observability | Confirmed | A body that fails to build once is never tried again, for walkers, shopkeepers and the busker/vendor posts |
| F11-02 | Medium | Brittleness | Likely | Street bodies are built only after a player has arrived by lift, so the street fills in view, against the stream rule's "never in view" |
| F11-03 | Low | Efficiency | Confirmed | A piece whose first path finding fails is kept as "no path" forever: every later body re-plans it from scratch, and the header's "found again next time" doesn't hold |
| F11-04 | Low | Brittleness | Confirmed | Walkers time crossings with no node offset while the lamps use each node's offset; it works only because the plan sets them all to 0 |
| F11-05 | Low | Error handling and observability | Confirmed | One walker's error in the pass skips the other walkers and the whole stream step, warning every 0.5 s |
| F11-06 | Low | Design | Confirmed | Streets.server is 925 lines doing five jobs, and walkBody is one 150-line function nested six deep |
| F11-07 | Low | Design | Confirmed | The vendor's flip sizzle is a legacy Sound with a literal asset URI, so it sits under EFFECTS and outside the street's Audio API chain |
| F11-08 | Low | State lifetime and leaks | Likely | StreetUmbrellas loads a fresh AnimationTrack on a body at every shower and only stops it after; the tracks pile up on long-lived bodies |

## Findings

### F11-01  A body that fails to build once is never tried again, for walkers, shopkeepers and the busker/vendor posts
- Severity: Medium
- Angle: Error handling and observability
- Confidence: Confirmed that a failure is permanent. Whether builds fail depends on catalogue load behaviour.
- Where: studio/streets/Streets.server.luau:810-816 and :881 (walkers); :608-613 and :659 (keepers and posts)
- Scenario: NpcBody.spawn → StreetLooks.build → Players:CreateHumanoidModelFromDescription yields on catalogue loads and can fail, and nothing retries it. Any failure sets `failed = true`, and the stream rule then skips that walker or post for the server's life. The burst in F11-02 (about 41 concurrent builds when the first player arrives) is the likeliest time for throttling or load errors. One bad arrival permanently thins the street: walkers become positions only, a shop has no keeper, and the busker never plays (its post is skipped, so its Playing tag never appears for BuskerSound). The shortfall only grows over a long-running server. rules.md "Yields and external calls (... asset loads ...) run in pcall with a bounded retry".
- Evidence: studio/streets/Streets.server.luau:812-815 and :881
  ```
  		if npc == nil then
  			-- not tried again: one warning, and this walker stays a position
  			warn("Streets: " .. wk.name .. " has no body: " .. tostring(err))
  			wk.failed = true
  		if wanted and not hasBody and wk.spawning ~= true and wk.failed ~= true and (night or wk.night ~= true) then
  ```
- Fix direction: Replace the flag with a bounded retry with backoff (a retry-at time and a try count, giving up for good only after N tries). Stagger the builds a burst requests, for example a few per StreamTick.
- Related: F11-02

### F11-02  Street bodies are built only after a player has arrived by lift, so the street fills in view, against the stream rule's "never in view"
- Severity: Medium
- Angle: Brittleness
- Confidence: Likely. The code path is clear. How visible the pop-in is depends on body build time and the view from the G hall.
- Where: studio/streets/StreetStream.luau:6-8 (the claim); studio/streets/Streets.server.luau:13-18 (header) and :866-886 (player points are only character roots); studio/lifts/Lifts.luau:525-552 (the ride pre-streams the destination, which Streets never sees)
- Scenario: Players reach the street only by a lift teleport ride (see ProfileAreas' header). During the ride the rider's root is still up at the junction, about 2000 studs above, so StreetStream sees no player near the district. Meanwhile Lifts streams the G landing in through AddReplicationFocus and RequestStreamAroundAsync. At the ride's end the root appears at G, within the 1056-stud in-radius of nearly every walker, keeper, the busker and the vendor. At the next StreamTick (≤1 s) about 41 bodies are requested at once. Each yields in CreateHumanoidModelFromDescription, and they pop onto the plaza and streets the arriving player is already looking at. The rule only holds for a player walking in from beyond the radius, which never happens here. This repeats whenever the street goes from empty to occupied.
- Evidence: studio/streets/StreetStream.luau:7-8 and studio/streets/Streets.server.luau:867-869
  ```
  -- edge does not flicker). The runtime sets inRadius past the client's streaming radius, so a body is made where the
  -- player's client does not stream it yet and appears the way the district streams in, never in view.
  	for _, root in NpcWalk.playerRoots() do
  		local p = root.Position
  		table.insert(players, { p.X, p.Y, p.Z })
  ```
- Fix direction: While a ride to the street floor runs, add its destination (the landing Lifts already focuses) as a player point for StreetStream, so the bodies build during the ride. Alternatively, pre-build them out of view when the first rider sets off for G.
- Related: F11-01 (the same spawn burst raises the failure odds).
- Verification: PLAUSIBLE by an independent re-read. StreetStream reads only NpcWalk.playerRoots(); lifts are teleport rides and Lifts' replication focus at the destination is never seen by Streets. How visible the pop-in is depends on build time and the G lobby's sightline.

### F11-03  A piece whose first path finding fails is kept as "no path" forever: every later body re-plans it from scratch, and the header's "found again next time" doesn't hold
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/streets/StreetRoute.luau:299-308 (kept stores NONE); studio/streets/Streets.server.luau:465-467, :512-515 (forget only when points ~= nil); header :354-358
- Scenario: The first body to walk a piece calls NpcWalk.waypoints. If that fails once (a ComputeAsync error, the navmesh not built yet at the first walk after start, a body standing on the curb spot), StreetRoute.kept stores NONE. On a give-up, the walk forgets only pieces it had points for. So that piece never gets a kept path again: every body on it pays a full ComputeAsync in walkTo, plus walkTo's step-out probe before its first plan, for the server's life. The first walk pays the path twice (waypoints, then walkTo's own). This contradicts "planning afresh only when it is blocked" and "A piece whose walk gave up is found again next time".
- Evidence: studio/streets/StreetRoute.luau:304 and studio/streets/Streets.server.luau:512-514
  ```
  		row[k] = if v == nil then NONE else v
  			if not arrived then
  				if points ~= nil then
  					StreetRoute.forget(pieces, w, key)
  ```
- Fix direction: Don't cache a nil path, or cache it with an expiry. Forget the piece on any give-up, kept or not.
- Related: DECISIONS 6a-34 (direct legs)

### F11-04  Walkers time crossings with no node offset while the lamps use each node's offset; it works only because the plan sets them all to 0
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/streets/StreetSignal.luau:3, :36-38; studio/context/CarModel.luau:161, :169 (the clients' lamps)
- Scenario: DistrictPlan exports an `offset` per node, and CarMotion's lamps apply it (`(t - off) % cycle`). StreetSignal and StreetRoute.advance use one schedule for every crossing with no offset; the assumption is written only in StreetSignal's header comment, and nothing checks it at runtime or in a test. The day district_plan.py staggers a node (a common traffic choice), walkers cross on that node's car green while its lamps show red for them, and nothing warns.
- Evidence: studio/streets/StreetSignal.luau:36-38 and studio/context/CarModel.luau:169
  ```
  local function since(signals: Signals, name: string, t: number): number
  	local start = StreetSignal.window(signals, name)
  	local d = (t - start) % signals.cycle
  	local rel = (t - off) % sig.cycle - ph.start
  ```
- Fix direction: Carry the crossing's node offset on the Leg (StreetRoute.build already finds the node) and pass it to waitFor, or assert at start that every signalised node's offset is 0.
- Related: none

### F11-05  One walker's error in the pass skips the other walkers and the whole stream step, warning every 0.5 s
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed (the structure; the trigger is any persistent error, for example a bad route or malformed SkySync clock attributes)
- Where: studio/streets/Streets.server.luau:901-924; header :57
- Scenario: The pass wraps takeGuests, umbrellas:sync, every walker's advance/apply and stream() in one pcall. If one walker's advance errors, or stream() errors in nightLeft or a keeper's shown(), the rest of the walkers stop moving and no body is made or dropped anywhere. If the error persists, the warning repeats every Tick, with no rate limit. The header says one that errors "is warned about and the rest go on".
- Evidence: studio/streets/Streets.server.luau:908 and :911, :921-922
  ```
  		for k, wk in walkers do
  				StreetRoute.advance(routes[wk.w.route], wk.w, from, now - from, SIGNALS, S, SPEED)
  	if not ok then
  		warn("Streets: " .. tostring(err))
  ```
- Fix direction: Run each walker's step and stream() in their own pcall, and rate-limit the warning per reason.
- Related: none

### F11-06  Streets.server is 925 lines doing five jobs, and walkBody is one 150-line function nested six deep
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/streets/Streets.server.luau:408-557 (walkBody); the file holds walkers, lanes, keepers and posts, guests, and the clubbers' sky clock (:246-296)
- Scenario: The script nears the ~1,000-line split rule. walkBody mixes the curb wait, lane holding, kept paths, rain pace, the walk call, two warning formats, the give-up reset and the busker watch, nested while → for → if → if → if. The F11-03 and F11-05 bugs live in this kind of code, and it has no offline test seam (the pure modules are tested; this glue is not).
- Evidence: studio/streets/Streets.server.luau:408 and :446-450
  ```
  local function walkBody(wk: Walker, gen: number)
  		for k, d in StreetRoute.stops(leg, w.s, S.SegmentStep) do
  			if not live() then
  				return
  			end
  ```
- Fix direction: Split along the existing seams (StreetLanes for takeLane/laneOn, StreetKeepers, StreetGuestWalk, a piece-walk helper returning an outcome the pure side can test) per P7, keeping Streets.server as wiring.
- Related: F11-03, F11-05

### F11-07  The vendor's flip sizzle is a legacy Sound with a literal asset URI, so it sits under EFFECTS and outside the street's Audio API chain
- Severity: Low
- Angle: Design
- Confidence: Confirmed (Mixer: every legacy Sound goes to LegacyGroup, Kit.luau:8185 "Effects")
- Where: studio/streets/StreetPerformers.luau:219-228; studio/player/client/Mixer.client.luau:18; studio/build/Kit.luau:8185
- Scenario: Every other street sound is an AudioPlayer wired to emitters, and the README puts them all under AMBIENCE (b3's StallSizzle was chosen "so AMBIENCE covers it"). The vendor's per-flip sizzle is a legacy Sound with RollOffMaxDistance, so the Mixer puts it in the legacy group at the EFFECTS volume. A player who turns AMBIENCE down still hears the vendor's sizzle every 30 s, and turning EFFECTS down silences it. It also ignores the house's audio emitters and acoustic simulation, and builds its URI from a literal string.
- Evidence: studio/streets/StreetPerformers.luau:221-225
  ```
  		local s = Instance.new("Sound")
  		s.Name = N.Prop.Sizzle
  		s.SoundId = "rbxassetid://" .. V.SizzleId
  		s.Volume = V.SizzleVolume
  		s.RollOffMaxDistance = V.SizzleReach
  ```
- Fix direction: Build it as an AudioPlayer, emitter and wire (Kit.Audio's helpers, as StreetAmbience does) with the URI from a names table.
- Related: none

### F11-08  StreetUmbrellas loads a fresh AnimationTrack on a body at every shower and only stops it after; the tracks pile up on long-lived bodies
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Likely. Loaded tracks stay owned by their Animator until destroyed; Roblox warns past 256 per Animator.
- Where: studio/streets/StreetUmbrellas.luau:113-123 (undress), :125-137 (dress); studio/npc/NpcBody.luau:104-123 (loadTrack has no cache)
- Scenario: When it starts raining, each bodied walker is dressed: NpcBody.loadTrack creates a new Animation and loads a new track. When it stops, undress calls track:Stop() and forgets the record without destroying the track. A body kept for hours, for example by a player who stays in the district, gains one more loaded track on its Animator per shower.
- Evidence: studio/streets/StreetUmbrellas.luau:115-116 and :127
  ```
  	if track ~= nil then
  		track:Stop()
  	local track: AnimationTrack? = NpcBody.loadTrack(npc.animator, id, Enum.AnimationPriority.Action, true)
  ```
- Fix direction: Destroy the track in undress, or load each body's two rain tracks once and keep them on the dressed record until the body goes.
- Related: Handoff note on NpcBody.loadTrack

## Coverage

### Scope 10s

_Scope 10s also contributes to another pass; its coverage list covers both._


##### Pass 10: Sound (studio/sound)

| File | Lines | Read | Notes |
|---|---|---|---|
| studio/sound/Ambience.luau | 230 | full | walla, rain, one-shots, Footsteps config |
| studio/sound/AmbienceRules.luau | 42 | full | pure |
| studio/sound/PlaylistRules.luau | 158 | full | pure transport state machine |
| studio/sound/Playlists.luau | 532 | full | traced every token path (advance, carryOn, pause, resume, seek, setList, fallBack) |
| studio/sound/Shuffle.luau | 105 | full | pure; bag growth checked |
| studio/sound/Sound.server.luau | 50 | full | Sound.meta.json: RunContext Legacy, Disabled false (runs) |
| studio/sound/StreetAmbience.luau | 188 | full | |
| studio/sound/WallaRules.luau | 35 | full | pure |
| studio/sound/WeatherSound.server.luau | 127 | full | no meta.json (runs as Server) |
| studio/sound/client/BuskerSound.luau | 113 | full | |
| studio/sound/client/DroneHum.luau | 132 | full | |
| studio/sound/client/Footsteps.client.luau | 213 | full | Footsteps.meta.json: RunContext Client, Disabled false |
| studio/sound/client/MusicState.luau | 204 | full | no runtime caller (see inventory Contracts) |
| studio/sound/client/MusicSync.client.luau | 143 | full | MusicSync.meta.json: RunContext Client, Disabled false |
| studio/sound/client/SoundNames.luau | 85 | full | |
| studio/sound/client/StreetSoundConfig.luau | 95 | full | data |
| studio/sound/client/StreetSoundNames.luau | 92 | full | |
| studio/sound/client/StreetSoundRules.luau | 155 | full | pure |
| studio/sound/client/ThunderSound.luau | 132 | full | |
| studio/sound/client/Transport.luau | 93 | full | pure |
| studio/sound/client/WeatherAudio.luau | 53 | full | |
| studio/sound/client/WeatherPlace.luau | 67 | full | |
| studio/sound/client/WeatherSound.client.luau | 61 | full | WeatherSound.meta.json: RunContext Client, Disabled false |
| studio/sound/client/WeatherSoundConfig.luau | 155 | full | data |
| studio/sound/client/WeatherSoundNames.luau | 89 | full | |
| studio/sound/client/WeatherSoundRules.luau | 87 | full | pure |
| studio/sound/client/WetSteps.luau | 122 | full | |

##### Pass 11: Streets (studio/streets)

| File | Lines | Read | Notes |
|---|---|---|---|
| studio/streets/Streets.server.luau | 925 | full | Streets.meta.json: RunContext Legacy, Disabled false (runs) |
| studio/streets/StreetLookData.luau | 916 | skimmed | data (looks); header, types, SHOP kinds read; SHOPKEEPERS kinds checked against DistrictPlan.KEEPERS (all 7 match) |
| studio/streets/StreetRoute.luau | 333 | full | pure |
| studio/streets/StreetPerformers.luau | 317 | full | |
| studio/streets/StreetProps.luau | 220 | full | |
| studio/streets/StreetUmbrellas.luau | 167 | full | |
| studio/streets/StreetNames.luau | 117 | full | |
| studio/streets/StreetLooks.luau | 110 | full | |
| studio/streets/StreetLifeConfig.luau | 110 | full | data |
| studio/streets/StreetActs.luau | 92 | full | pure |
| studio/streets/StreetGuests.luau | 65 | full | |
| studio/streets/StreetSignal.luau | 57 | full | pure |
| studio/streets/StreetStream.luau | 42 | full | pure |
| studio/streets/StreetRain.luau | 42 | full | pure |

##### Other files read for context
- Tests (headers and test names; assertions sampled): studio/sound/tests/{shuffle,playlistrules}.luau; list of all sound and streets tests with assertion counts.
- studio/build/Kit.luau: Kit.Sound.Playlists/Sync/Staff/Party/PartyShare/Rotation (901-970), Kit.Sound.Footsteps (835-860), Kit.Sound.Walla (~726), Kit.Streets (9551-9585), Kit.chunk (~5202), LegacyGroup (~8185).
- studio/build/Build/init.luau:690-840 (Systems.Sound: where the zone players live).
- studio/npc/NpcBody.luau (spawn, enter, own, hold, loadTrack, walkSpeed), studio/npc/NpcLooks.luau (build), studio/npc/NpcWalk.luau (Why, walkTo head), studio/npc/NpcDrive.luau (header), studio/npc/LifeVisits.luau:70-96, studio/npc/LifeBodies.luau:55-75, studio/npc/HouseRules.luau:538-550, studio/npc/LifeController.luau:280-300.
- studio/sky/Sky.server.luau:560-665 (staff music, event-mode setList), studio/sky/SkyStorm.luau header, studio/sky/client/WeatherConfig.luau (flash slots).
- studio/context/CarModel.luau:140-180 (signal phases), studio/context/DistrictPlan.luau (SIGNALS, KEEPERS, node offsets), studio/context/StreetSound.client.luau (grep only; not my scope).
- studio/lifts/Lifts.luau:92-110, 525-552 (ride pre-streaming).
- studio/club/ClubLifeMusic.luau:70-96 (re-decodes the music attributes), grep of TrackStart readers.
- studio/player/client/Mixer.client.luau:10-24, 75-85 (groups, legacy group).
- studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau:1-50.

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b3.md (all), docs/builders/b5.md (all).
- studio/Workspace.README.lua section 14 SOUND 2169-2380 (ECLIPSE LIFE and HOUSE LIFE skipped: other scopes), section 23 GROUND DISTRICT 5078-5308.
- CLAUDE.md (For everyone, Architecture map), docs/ops/rules.md (Values, Code quality, Architecture patterns).
- docs/prompts/34-area-features.md; docs/detail-notes/b3-features-design.md section 2 (items 3-6); docs/detail-notes/b5-features-design.md items 9, 11-16.
- docs/DECISIONS.md: 5d-4, 5d-9, 5d-20, 5d-36, 5q-b3-1, 6a-33, 6a-34 (grep).
- docs/reviews/architecture-proposal.md (T3, the b4 and b5 migration tables: MusicState/ClubMusic and StreetNames copies are planned migrations, so not re-reported).
- docs/lighting-sound-notes.md: not cited by the code in scope; not read.
