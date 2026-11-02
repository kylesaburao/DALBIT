# Pass 10: Sound

Reviewed by scope(s): 10s.
Findings: High 1, Medium 1, Low 3, Nit 3 (total 8).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F10-01 | High | State lifetime and leaks | Likely | Footsteps' weak-keyed `states` never drops a model, because each value holds its own key; every character and NPC model the client has seen stays for the session |
| F10-02 | Medium | Error handling and observability | Likely | One slow load drops a track for the server's life; when none load, the zone loops its built track forever and leaves Track and TrackStart stale for every reader |
| F10-03 | Low | Error handling and observability | Confirmed | Sound.server starts Playlists first and unguarded: one missing playlist zone silences the footsteps config, walla, rain, one-shots and the whole street soundscape |
| F10-04 | Low | Efficiency | Confirmed | Footsteps samples every streamed-in NPC every 0.1 s, re-finding its Humanoid, whether or not it can be heard |
| F10-05 | Low | Correctness | Likely | MusicSync re-syncs only on events, so a client copy that falls behind stays behind until the next track |
| F10-06 | Nit | Correctness | Confirmed | A flash that lands within the previous flash's thunder delay cancels that thunder |
| F10-07 | Nit | Error handling and observability | Confirmed | A street soundscape build that errors midway leaves a half-built folder, while the warning says the street has none of it |
| F10-08 | Nit | Design | Confirmed | "It rains at the street" is two different thresholds: wet footsteps from any rain, umbrellas from level 0.25 |

## Findings

### F10-01  Footsteps' weak-keyed `states` never drops a model, because each value holds its own key; every character and NPC model the client has seen stays for the session
- Severity: High
- Angle: State lifetime and leaks
- Confidence: Likely. This rests on Luau's weak tables not being ephemerons: Lua 5.1 semantics, which Luau keeps, mark a weak-key table's values strongly, so a value that references its key keeps the key alive.
- Where: studio/sound/client/Footsteps.client.luau:65-67 (the table), :117-131 (the record holds `model`, `humanoid`, `root`, `sound`, and `wet`, which holds the splash player). Nothing in the file ever clears an entry.
- Scenario: Every 0.1 s the loop calls follow() for each player's character and each DalbitNpc-tagged model streamed in. Each new Model gets a Follow record whose fields reference that Model, its Humanoid, its root part, its Running sound and its WetSteps splash player. Because the value references the key, the weak key never frees, and no code removes entries. So the table keeps every respawned character, every house, club and street NPC body that was built and later destroyed, and every NPC that streamed out and back in (the client gets a new Instance each time), together with their destroyed Instances. Client memory grows with session length times NPC churn: parties come and go, and the 32 street bodies churn with the stream rule. If Luau did treat these tables as ephemerons, a different bug appears instead. An entry dropped while its model lives is rebuilt the next tick with `f.volume, f.speed = s.Volume, s.PlaybackSpeed` read from the already-scaled sound (:141), so the group multiple compounds (Soft 0.35 becomes 0.12, and so on). That is the bug class b3.md records for HousePrompts.
- Evidence: studio/sound/client/Footsteps.client.luau:66-67 and :119-121
  ```
  local states: { [Model]: Follow } = {}
  setmetatable(states, { __mode = "k" })
  		c = {
  			model = model,
  			humanoid = humanoid,
  ```
- Fix direction: Make the table strong and remove entries explicitly, either on the model's Destroying/AncestryChanged or by sweeping out keys not seen in the round. Keep the sound's own volume and speed somewhere a rebuilt record can't misread, for example an attribute set once on the sound.
- Related: docs/builders/b3.md "719edb3f item 0: HousePrompts ... (a weak Instance table lost entries ...)", the same bug class with the other failure mode.
- Verification: CONFIRMED by an independent re-read. About 90% sure Luau has no ephemerons (5.1 weak-table semantics; luau-lang's compatibility page lists 5.2 ephemeron tables as not implemented), so the values keep their keys alive and nothing ever prunes states. Either way it is a defect.

### F10-02  One slow load drops a track for the server's life; when none load, the zone loops its built track forever and leaves Track and TrackStart stale for every reader
- Severity: Medium
- Angle: Error handling and observability
- Confidence: Likely. The code path is confirmed. How often a library track takes over 10 s to load on a live server is not known; DECISIONS 5d-36 records slow loads in Play.
- Where: studio/sound/Playlists.luau:197-204 (drop), :209-219 (fallBack), :280-281 and :313-314 (nothing reschedules after fallBack)
- Scenario: A probe that isn't ready within Kit.Sound.Sync.loadTimeout (10 s) treats the track as withdrawn: it is removed from z.list and never tried again. A short asset-service slowdown inside the 20 s lead can drop two tracks in one change. Over hours, lists of four shrink. When none is left, fallBack loops the built track, and nothing ever retries the playlist. Dining and UMBRA have no staff SKIP, so they loop one track until the server closes. fallBack clears PausedAt and NextStart but leaves Track, TrackStart and NextAsset from the last track. Every reader of the player (MusicSync, the club's ClubLifeMusic, DjGear and DanceTempo, DancePlay) keeps treating the looped built track as the old key and start, and its cues and tempo run past their end. Meanwhile SoundSync's Track_<zone> (publish) reads nil for the STAFF panel, so the two views disagree. Each client also keeps a preload of the stale NextAsset. The runtime glue has no test seam for any of this.
- Evidence: studio/sound/Playlists.luau:201-203 and :213-214
  ```
  		table.remove(z.list, i)
  		publish(z)
  		warn("DalbitSound: " .. key .. " (" .. a.id .. ") didn't load; dropped from " .. z.name)
  	z.now, z.length, z.paused, z.cued = nil, nil, nil, nil
  	p:SetAttribute(N.Attr.PausedAt, nil)
  ```
- Fix direction: Skip a failed track for this draw only and count its failures, dropping it only after several. From fallBack, schedule a retry of the list after some minutes. Clear Track, TrackStart and NextAsset (or publish the built track as its own key) when falling back.
- Related: DECISIONS 5d-36 (the documented intent "one that doesn't load is dropped"; this finding is about conflating slow with withdrawn and the permanent fallBack)
- Verification: CONFIRMED by an independent re-read. Precision: the list never empties: :198 refuses to drop the last track, so one slow load of the last track goes straight to the permanent fallBack.

### F10-03  Sound.server starts Playlists first and unguarded: one missing playlist zone silences the footsteps config, walla, rain, one-shots and the whole street soundscape
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed (the order and the unguarded waits and assert are in the code; the trigger is a place missing a zone's model or player)
- Where: studio/sound/Sound.server.luau:22-23, 47-50; studio/sound/Playlists.luau:325-331; studio/sound/client/Footsteps.client.luau:31
- Scenario: Playlists.start() runs synchronously and WaitForChild's (no timeout) the Building tree and each zone's player, after an assert on Kit. If any zone's model or player is missing (a test place, a rebuild that renamed a key), start either yields forever or errors. Then Ambience.start and StreetAmbience.start never run: no SoundSync.Footsteps, so every client's Footsteps waits forever on it and no footsteps play; no walla, rain faders, lift dings, kitchen sounds or street sounds. Only an "infinite yield possible" line or the assert says why.
- Evidence: studio/sound/Sound.server.luau:22-23 and :47-48; Playlists.luau:331
  ```
  local Playlists = require(folder:WaitForChild(N.Module.Playlists)) :: PlaylistsT
  Playlists.start()
  local Ambience = require(folder:WaitForChild(N.Module.Ambience)) :: AmbienceT
  Ambience.start()
  		local player = sound:WaitForChild(P.SoundPrefix .. name):WaitForChild(list[1]) :: AudioPlayer
  ```
- Fix direction: Start each subsystem in its own task.spawn wrapped in pcall, publish the Footsteps config first, and make Playlists skip (warn about) a zone whose player isn't there after a bounded wait.
- Related: none

### F10-04  Footsteps samples every streamed-in NPC every 0.1 s, re-finding its Humanoid, whether or not it can be heard
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/sound/client/Footsteps.client.luau:197-213 (the loop), :112 (FindFirstChildOfClass on every call), :170-195 (step)
- Scenario: On every client, ten times a second, the loop allocates GetPlayers() and GetTagged(tag) arrays. For every player and every DalbitNpc model streamed in (the house, club and street NPCs, easily 100 or more), it calls FindFirstChildOfClass("Humanoid"), even though the record already caches the humanoid, and reads FloorMaterial, an attribute and AssemblyLinearVelocity. It also keeps NPC footstep AudioPlayers playing for NPCs far beyond the emitter's 150-stud reach. The cost scales with players × NPCs and runs whatever the listener's position.
- Evidence: studio/sound/client/Footsteps.client.luau:206-207 and :112
  ```
  	for _, model in CollectionService:GetTagged(tag) do
  		local c = if model:IsA("Model") then follow(model, true) else nil
  	local humanoid = model:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid?
  ```
- Fix direction: Track tagged models through the added and removed signals with their cached records (which also fixes F10-01's lifetime). Skip or slow the cadence for models beyond NpcFar from the listener, and stop their footstep players.
- Related: F10-01

### F10-05  MusicSync re-syncs only on events, so a client copy that falls behind stays behind until the next track
- Severity: Low
- Angle: Correctness
- Confidence: Likely. It depends on the client's audio clock stalling while the server clock runs, as when a mobile app is backgrounded or audio hitches.
- Where: studio/sound/client/MusicSync.client.luau:94-116 (the only triggers)
- Scenario: sync() runs on TrackStart, PausedAt, Asset, IsReady and IsPlaying changes and on stream-in, and never on a timer. If a player's copy loses time while IsPlaying stays true (a phone app backgrounded for 20 s, an audio-device change, a long hitch), no event fires, and the copy plays seconds behind everyone else for up to a whole track (4 to 6 min). ECLIPSE's dancers and DjGear follow the server clock through TrackStart, so the player sees them off the beat of what they hear.
- Evidence: studio/sound/client/MusicSync.client.luau:104-106 and :115
  ```
  	on(player:GetAttributeChangedSignal(N.Attr.TrackStart), again)
  	on(player:GetAttributeChangedSignal(N.Attr.PausedAt), again)
  	on(player:GetPropertyChangedSignal(ASSET), again)
  	on(player:GetPropertyChangedSignal(IS_PLAYING), again)
  ```
- Fix direction: Add a slow periodic check (every few seconds) per followed player that runs the same Transport.client rule; the tolerance already keeps it from seeking needlessly.
- Related: none

### F10-06  A flash that lands within the previous flash's thunder delay cancels that thunder
- Severity: Nit
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/sound/client/ThunderSound.luau:110-116
- Scenario: Thunder plays 1 to 2 s after its flash, and there is a single `pending` thread. The storm's slots (WeatherConfig.Storm.slot 9 s, at most one flash each) can put two flashes under 2 s apart across a slot boundary. The second FlashAt cancels the first flash's thunder, so a visible bolt goes silent (about 1 to 2% of flashes).
- Evidence: studio/sound/client/ThunderSound.luau:110-113
  ```
  		if pending ~= nil then
  			task.cancel(pending)
  		end
  		pending = task.delay(due, function()
  ```
- Fix direction: Schedule each flash's thunder independently (the play already stops the other take), or only cancel a pending thunder that is due later than the new one.
- Related: none

### F10-07  A street soundscape build that errors midway leaves a half-built folder, while the warning says the street has none of it
- Severity: Nit
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/sound/StreetAmbience.luau:139-145, :174-177; header :14
- Scenario: build() parents Workspace.DalbitStreetSound first and then flushes cell after cell. An error in a later zone leaves the earlier zones' cells playing while the warning (and the header) say the street has none of these sounds, which misleads whoever debugs it.
- Evidence: studio/sound/StreetAmbience.luau:141 and :174-176
  ```
  	folder.Parent = Workspace
  		local ok, result = pcall(build, kit, plan)
  		if not ok then
  			warnOf("the street's sound failed to build, so the street has none of it: " .. tostring(result))
  ```
- Fix direction: Parent the folder after the build, or destroy it on failure, so the message holds; or word the warning as partial.
- Related: none

### F10-08  "It rains at the street" is two different thresholds: wet footsteps from any rain, umbrellas from level 0.25
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/sound/client/WetSteps.luau:80 (and WeatherSoundRules.luau:78); studio/streets/StreetRain.luau:20-22; studio/streets/StreetLifeConfig.luau:29
- Scenario: In a drizzle (RainLevel 0 to 0.25), and as a shower fades, players hear wet steps and splash beds on the street while no pedestrian opens an umbrella or hurries. The two systems decide the same fact from the same RainLevel with drifted rules.
- Evidence: studio/sound/client/WetSteps.luau:80 and studio/streets/StreetRain.luau:21
  ```
  		if level <= 0 then
  	return level >= from
  ```
- Fix direction: Publish one "wet at the street" threshold (the sky's or StreetLifeConfig's) and have both read it.
- Related: none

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
