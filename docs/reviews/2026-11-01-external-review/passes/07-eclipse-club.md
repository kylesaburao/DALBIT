# Pass 07: ECLIPSE club

Reviewed by scope(s): 7a, 7b, 7c. Findings marked `Source: handoff` were added by the handoff triage, which re-checked defects one reviewer saw in another reviewer's files.
Findings: Medium 5, Low 31, Nit 7 (total 43).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F7-01 | Medium | Correctness | Likely | A booth DJ removed while it holds the deck leaves S.primary past the list, and the next event handover kills the B2B controller |
| F7-02 | Medium | Correctness | Likely | A handover while a B2B DJ is still walking in can put a booth DJ on the waiting spot the walker is heading for, so two DJs stand in one spot |
| F7-03 | Medium | Correctness | Likely | B2B and early DJs keep their walk animation while they stand after a walked leg (lounging, the vestibule wait, the gap hold, the exit wait) |
| F7-04 | Medium | Efficiency | Likely | The whole rave show runs every frame anywhere the Rig is streamed in, with no check that the player is in or near ECLIPSE |
| F7-05 | Medium | Correctness | Likely | The DANCE panel starts a dance on a seated (or dead) character; the emote wheel refuses the same states |
| F7-06 | Low | Correctness | Confirmed | A DJ set Leaving at the event's end stays Leaving in the booth if the event restarts before it has left |
| F7-07 | Low | Design | Confirmed | If Hina's body can't be built, the B2B controller never starts, so the server also has no guest sets and no early DJs |
| F7-08 | Low | Correctness | Confirmed | A staff seek back in the ECLIPSE track counts as a new track: DjOnAir flips and the guest set counts a track it didn't mix |
| F7-09 | Low | Efficiency | Confirmed | DjHandoverAt is rewritten every Tick while the ECLIPSE track is paused during the event |
| F7-10 | Low | Design | Confirmed | The club server retypes names other modules own, finds the ECLIPSE player in two places, and requires two modules by fixed path |
| F7-11 | Low | Efficiency | Confirmed | Any ClubLife attribute change re-parses all rave values, and ClubRig's client-local WashColor changes every frame through each crossfade |
| F7-12 | Low | Error handling and observability | Confirmed | A missing or invalid published rave value silently turns the whole rave off |
| F7-13 | Low | Error handling and observability | Confirmed | Unchecked attribute reads throw inside RenderStepped on every frame |
| F7-14 | Low | Design | Confirmed | The club client tables retype names that BuildNames and Kit own, and the rig finder is duplicated |
| F7-15 | Low | Correctness | Confirmed | A forced special moment (MomentForce) replays at the same track time in every later track |
| F7-16 | Low | State lifetime and leaks | Confirmed | RaveRig keeps streamed-out haze-machine emitters until the next drop's puff, which never comes at Normal |
| F7-17 | Low | Efficiency | Confirmed | Per-frame allocations in hot loops |
| F7-18 | Low | Correctness | Confirmed | RaveShared.hash loses its low bits to float rounding, and the lasers' draws still use them |
| F7-19 | Low | Brittleness | Confirmed | Club client scripts wait forever for ClubLife, and four of them keep the first ClubLife for good |
| F7-20 | Low | Efficiency | Confirmed | Three scripts each sweep and watch the whole Building to find the Rig |
| F7-21 | Low | Tests | Confirmed | The streaming, haze-puff and forced-moment paths have no tests |
| F7-22 | Low | Correctness | Confirmed | DjGear: a one-shot skipped as late shows the rest pose, not the idle step under it; a planned step with no uploaded id shows nothing |
| F7-23 | Low | Efficiency | Confirmed | Per-frame allocations and lookups in DjGear's Heartbeat and DanceBounce's Stepped |
| F7-24 | Low | Correctness | Confirmed | DanceTempo's fold and cycle loops never end for a non-positive bpm, fold or MaxRate |
| F7-25 | Low | Correctness | Confirmed | DjPlan.idle's free-deck fallback casts a draw that can be nil |
| F7-26 | Low | UX and HUD | Confirmed | The SHAKE slider stays live under REDUCE MOTION while the shake is forced to 0 |
| F7-27 | Low | Design | Confirmed | Names and the club-box test duplicated across the club client |
| F7-28 | Low | Correctness | Likely | The guest set's bench fallback can bench a DJ already in the booth, even the one at the deck, and send the guest to that DJ's stale trip side |
| F7-29 | Low | Error handling and observability | Likely | A B2B DJ whose look fails to build is spawned again, and warned, every Tick for the whole event |
| F7-30 | Low | UX and HUD | Likely | The event's scheduled handover doesn't wait for a stand-aside, so the aside DJ pops from the back line to its waiting spot |
| F7-31 | Low | Design | Likely | Four cue-map readers use different seek rules; RaveRig's one-beat rule differs from ClubCues' SeekJump |
| F7-32 | Low | Correctness | Likely | DanceBounce takes a body's first playing DanceBeats track as its dance, so a BounceSkip layer on top doesn't stop the dip |
| F7-33 | Low | UX and HUD | Likely | The GLOWSTICKS switch is set back to the attribute after a fixed 0.5 s, before a slow server reply arrives |
| F7-34 | Low | State lifetime and leaks | Speculative | DjGear's weak caches reload gear tracks, with no Destroy, each time a proxy is collected |
| F7-35 | Low | Concurrency and yielding | Speculative | DanceTempo's lazy first read can yield inside DanceBounce's Stepped |
| F7-36 | Low | UX and HUD | Speculative | The offering player's own JOIN prompt is hidden but stays enabled, so it can take their E key from every other prompt while they offer the pair |
| F7-37 | Nit | Design | Confirmed | The GuestSetEnded signal fires, but nothing listens to it |
| F7-38 | Nit | Error handling and observability | Confirmed | Every walked trip leg warns "stuck on the way to the booth", including the lounge, vestibule and exit walks |
| F7-39 | Nit | Design | Confirmed | Stale headers |
| F7-40 | Nit | Design | Confirmed | Some modules return their table unfrozen |
| F7-41 | Nit | Brittleness | Confirmed | DjPlan.hash is not FNV-1a: the product overflows double precision |
| F7-42 | Nit | Design | Confirmed | Stale section citations in the DANCE HUD headers |
| F7-43 | Nit | UX and HUD | Confirmed | Opening the panel scrolls the grid to the top, which can hide the playing dance's chip |

## Reviewers' notes

Notes the scope reviewers wrote ahead of their findings (path conventions, verdicts on known items).

**Scope 7b:**

This covers the ECLIPSE club's client visuals: RaveRig and the Rave* modules, RigCache, ConePlaces, HaloShow, ClubLightsRig and ClubLights*, ClubBlasts*, ClubPeaks, ClubCues, ClubShake and ShakeMath, StickColor and StickTone, GlassHold, and the club client names tables.

These parts check out (details under Contracts vs code and Spec checks):
- every REDUCE MOTION path;
- the flash cap;
- photo mode overriding the shake;
- the Atomic Rig's cache being rebuilt when it streams back in;
- the LIGHTS cue latch.


## Findings

### F7-01  A booth DJ removed while it holds the deck leaves S.primary past the list, and the next event handover kills the B2B controller
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (the error path is proven by the code. The trigger depends on the house removing the guest's lent body while it holds the deck during the event. ClubLifeTrip's own header names that case, but I couldn't trace how often the house does it)
- Where: studio/club/ClubLifeTrip.luau:143-148 (leaveDjs), :330-336 (endTrip), :391-394; studio/club/ClubLifeBooth.luau:91-98, :108 (handover); studio/club/ClubLifeSpeech.luau:158-164; studio/club/ClubLifeB2BLoop.luau:229-233, :286-289
- Scenario: the event is on and HEXA's lent body is primary at the deck, with S.djs = {Hina, Yena, HEXA} and S.primary = 3. The house removes the body. ClubLifeTrip's header allows for this: "A body gone from under it (the house removed a lent one) leaves the booth too". The trip loop ends and endTrip calls leaveDjs(3). That removes index 3, but S.primary stays 3, because it is lowered only when it is greater than the removed index. On the next tick Guest.step ends the set, and eventTick builds a new schedule with n = 2 and a base derived from 3. B2B.primaryAt returns 1 or 2, which is never 3, so Booth.handover(want) runs with `out = S.djs[3] = nil`. The code then calls Speech.setEnd(nil), which indexes `npc.model`. Even with no staff speech, `Dj.djWalk(out, ...)` indexes nil. The error goes up through tick into ClubLifeB2BLoop.run, which has no pcall, so the controller thread is gone for the life of the server. After that the server gets no handovers, no B2B DJs on later events, no early DJs and no guest sets: the next HEXA visit's lent body is never taken up and stands at the hand-over point. Outside the event, offTick happens to repair the index by calling eventEnded, so only the event path crashes.
- Evidence: studio/club/ClubLifeTrip.luau:143-147
  ```
  local function leaveDjs(booth: number)
  	table.remove(S.djs, booth)
  	if S.primary > booth then
  		S.primary -= 1
  	end
  ```
  studio/club/ClubLifeBooth.luau:92-97
  ```
  	local inc, out = S.djs[to], S.djs[S.primary]
  	if inc == nil or inc == out then
  		return
  	end
  	if S.primary ~= ClubLifeBooth.guestIndex() then
  		Speech.setEnd(out)
  ```
- Fix direction: when leaveDjs removes the primary itself, give the deck to a valid DJ (run the primaryFor/eventOff recovery, or clamp S.primary and hand the deck to Hina). Have handover refuse a nil `out`, and run each controller tick under pcall with a rate-limited warning.
- Related: F7-28; Handoff note on LifeCelebParty.takeBack
- Verification: PLAUSIBLE by an independent re-read. Error path traced end to end (ClubLifeSpawn.luau:62 starts the loop with task.spawn and no pcall); how often the house takes a lent body mid-set is unverified.

### F7-02  A handover while a B2B DJ is still walking in can put a booth DJ on the waiting spot the walker is heading for, so two DJs stand in one spot
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (the slot logic is proven by the code. How often it happens depends on walk-in times)
- Where: studio/club/ClubLifeBooth.luau:80-89 (handoverPlan), studio/club/B2B.luau:254-268 (handoverSlots), studio/club/ClubLifeTrip.luau:206-215 (joinBooth)
- Scenario: on an event night with one early DJ, Yena lounges on the VIP floor. When the event starts she reaches the booth within seconds and takes waiting side 1. Riku spawns at the service lift (once that spot is unseen) and walks the whole way to side 2. With n = 2 the schedule hands over every second phrase (about 27 s at 140 BPM). At a Hina-to-Yena handover, handoverSlots sends the upcoming DJ (Hina, the one going out) to side `free`, the side beside the player that is not on air. It doesn't look at booth-bound trips. When `free` is side 2, Hina walks there. When Riku arrives, joinBooth puts his anchored root on `t.side`, which was chosen when his trip began and is the spot Hina now stands on. Two DJs overlap with the same DjSlot, and later handovers trade from that broken state. The same happens when a benched DJ walks back in after a guest set. ClubLifeGuest.heldSides counts pending trips for a new trip's side, but handoverPlan doesn't.
- Evidence: studio/club/ClubLifeBooth.luau:85-86
  ```
  	local up = B2B.nextPrimary(to, #S.djs)
  	local after = B2B.handoverSlots(slots, to, S.primary, up, ClubLifeBooth.freeSide(), DECK)
  ```
  studio/club/ClubLifeTrip.luau:210-211
  ```
  		npc.root.CFrame = Dj.atSpot(routeFeet(t.route[t.pos])) + Vector3.new(0, NpcBody.rootHeight(npc), 0)
  		npc.slot = t.side
  ```
- Fix direction: give handoverPlan the sides that booth-bound trips hold (heldSides' pending list) and never move the upcoming DJ onto one of them. Or, at joinBooth, pick a free side again when the trip's side is taken.
- Related: F7-28

### F7-03  B2B and early DJs keep their walk animation while they stand after a walked leg (lounging, the vestibule wait, the gap hold, the exit wait)
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (depends on the root still reading walking speed on the arrival tick. NpcWalk stops the walk and animates in the same resumption, before physics steps)
- Where: studio/club/ClubLifeTrip.luau:101-116 (walkLeg), :186-194 (lounge), :225-231 (tryLounge wait), :264-267 (gap hold), :295-299 (exit wait); studio/npc/NpcWalk.luau:840-845
- Scenario: NpcWalk.walkTo ends within `reach` of its goal, issues `MoveTo(root.Position)` and calls `NpcBody.animate` once, in the same resumption. The root's velocity still reads about WalkSpeed at that moment, so the Walk base track is chosen. Every other club caller animates again on its next Tick (the dancers' stintTick and sit). ClubLifeTrip doesn't: after walkLeg, nothing in a trip calls NpcBody.animate. The lounge only plays Drink and Toast gestures over the base track, and the vestibule, gap and lift-front waits only `task.wait`. djLoop hasn't started before joinBooth and skips LEAVING DJs after leaveBooth. So:
  - an early DJ walks in place on the VIP inlay for its whole lounge (EarlyChance 0.4 per DJ per auto event night);
  - the second B2B DJ walks in place at the booth front during its gap hold, on every event;
  - a leaving DJ walks in place at the lift while a player watches it.
- Evidence: studio/club/ClubLifeTrip.luau:186-194
  ```
  local function lounge(t: Trip)
  	if os.clock() >= t.nextGesture then
  		t.nextGesture = os.clock() + S.rng:NextNumber(L.gap[1], L.gap[2])
  ...
  	task.wait(C.Tick)
  ```
  studio/npc/NpcWalk.luau:840-845
  ```
  		if arrived then
  			if not through then
  				h:MoveTo(npc.root.Position)
  			end
  			NpcBody.animate(npc)
  			return true
  ```
- Fix direction: set the idle base when walkLeg ends (NpcBody.setBase(npc, Idle), as djWalk does), or call NpcBody.animate in each trip wait.
- Related: none

### F7-04  The whole rave show runs every frame anywhere the Rig is streamed in, with no check that the player is in or near ECLIPSE
- Severity: Medium
- Angle: Efficiency
- Confidence: Likely. The missing gate is confirmed in code. How far the cost reaches depends on Roblox keeping the Atomic Rig loaded within StreamingTargetRadius, which DECISIONS 5o-32 records as 1024 studs.
- Where:
  - studio/club/client/RaveRig.client.luau:828-836 (the only early-outs), :484-487 (each loop segment, each frame), :520-528 and :557-559 (a ray per lit beam, each frame), :885.
  - Lesser cases of the same pattern: ClubLightsRig.client.luau:247 (Heartbeat while a cue runs), ClubBlastsWire.client.luau:74 (Heartbeat, always), StickColor.client.luau:179 (RenderStepped, always).
- Scenario:
  - A player sits at a main-floor table or in the Sky Garden. The Rig is one Atomic model (studio/build/Build/init.luau:3652) a few hundred studs away at most, well inside the radius. So it stays streamed in, and its ClubRig runs too.
  - Every frame, RaveRig:
    - re-reads ClubLife and the sky flag;
    - runs ClubRave.frame, the cones and the moments;
    - calls HaloShow.glow and writes Transparency (and Color on a step) for every halo and corona Glow segment: three rings cut into segments of about 3 studs, so over a hundred parts;
    - at Rave and Event, also rebuilds the ray filter and casts up to 14 rays, with 5 property writes per lit beam.
  - None of this is visible from the table. Only the Rig streaming out, or the music player going missing, stops it.
- Evidence (RaveRig.client.luau:828-832, then :834):
  ```
  local function onRender(dt: number)
  	clock += dt
  	refreshLife()
  	refreshRig()
  	local c, r, params, lf = cache, rig, P, life
  ```
  `if c == nil or r == nil or params == nil or haloP == nil or lf == nil or music == nil then`
- Fix direction: gate the frame on the camera or root being in the club box, or within sight of its door and glass. ClubLife already publishes ClubMin/ClubMax and the vestibule, and DanceHud keeps InEclipse. Outside the club, call release() and idle. ClubRig needs the same gate (see Handoff notes) so the two hand over together.
- Related: Handoff note 1 (ClubRig); theme "no zone gating".
- Verification: CONFIRMED by an independent re-read. The Normal-level early return is the only gate besides streaming; at Club level (any club track) the full loop write runs. The Rig is Atomic and StreamRadius is 1024.

### F7-05  The DANCE panel starts a dance on a seated (or dead) character; the emote wheel refuses the same states
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (the visual result depends on Roblox's sit animation running at Core priority under the dance's Action; the missing check itself is confirmed)
- Where: studio/club/client/DanceHudDance.luau:228-256 (`ctl.start`, reached from `pick`, `replay` and random mode); studio/club/client/DanceHudDance.luau:275-279 (sitting only stops a dance on the transition). Contrast studio/player/client/EmoteWheel.client.luau:559-563. Server side: studio/player/Emotes.server.luau:296-307 and studio/player/DanceSession.luau:124-139 (handoff).
- Scenario: a player seated at a grill table opens DANCE and taps JACKING or RANDOM. `ctl.start` checks only that an Animator exists, so the loop plays at Action priority over the sit pose. The seated body dances in the chair, legs through the table. The client reports the dance, and the server's Playing handler checks only that the key is listed and the character is alive. DanceSession then calls `dancing(player, true)` and Emotes sets StowFood, so the player's equipped food tool is put away while they sit eating. The README says sitting, dying and respawning stop a dance, and the wheel refuses emotes while seated, jumping, falling or dead. Here only half of that applies: sitting stops a playing dance, but nothing stops one starting while seated. The same gap lets a tap between death and respawn play a dance on the corpse. The server ignores that report ("no living character") while the client keeps `reported = true`.
- Evidence: studio/club/client/DanceHudDance.luau:228-232
  ```
  function ctl.start(slice: Slice, mirror: boolean, sync: Sync?): boolean
  	ctl.stopTrack(true)
  	local animator = s.animator
  	if animator == nil or animator.Parent == nil then
  		warnOnce(s, "animator", "no Animator on the character; the dance does not play")
  ```
  versus studio/player/client/EmoteWheel.client.luau:559-560
  ```
  	-- no emote while seated, jumping, falling or dead: the states that end one
  	if STOP_STATES[who:GetState()] == true then
  ```
- Fix direction: refuse a start in `ctl.start` while `Sit`/`SeatPart ~= nil` or Health <= 0, using one rule shared with the wheel's STOP_STATES minus jumping, and show the chips Unavailable while seated. Have the server's Playing handler refuse a seated character too, as `tryJoin` (Emotes.server.luau:210) already does.
- Related: README "Player dancing" (studio/Workspace.README.lua:2785-2788)

### F7-06  A DJ set Leaving at the event's end stays Leaving in the booth if the event restarts before it has left
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/club/ClubLifeBooth.luau:163 (clearDeck), studio/club/ClubLifeTrip.luau:206-222 (joinBooth), studio/club/ClubLifeRules.luau:143-144, studio/club/ClubLifeDj.luau:174-176
- Scenario: staff turn the event off and on within a few seconds. clearDeck sets each B2B DJ to LEAVING and walks it to its waiting spot. Before its trip reaches leaveBooth, the event is back on: the trip wants Booth at its route's last point, so tripAction answers Booth. joinBooth with `inBooth = true` only waits; it sets HYPE only when a DJ joins. The DJ stays in S.djs with DjRole Leaving. djLoop gives it no act and onDrop skips it, so it stands idle, and its clients' DjGear treats it as leaving, until the rotation next hands it the deck.
- Evidence: studio/club/ClubLifeTrip.luau:206-208
  ```
  local function joinBooth(t: Trip, inBooth: boolean)
  	local npc = t.npc
  	if not inBooth then
  ```
- Fix direction: in joinBooth, set an in-booth DJ whose role is LEAVING back to HYPE when it is wanted in the booth again.
- Related: none

### F7-07  If Hina's body can't be built, the B2B controller never starts, so the server also has no guest sets and no early DJs
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/club/ClubLifeSpawn.luau:46-63
- Scenario: Hina's look fails to build at server start, or ClubLooks has no DJ look. ClubLifeSpawn.hina returns before `task.spawn(B2BLoop.run, ...)`. The controller is also the only thing that steps the guest set (ClubLifeGuest.step). So on that server HEXA's lent body is never taken up and stands at the DJ front for its whole visit (the house stops driving a lent body), and events get no B2B DJs. Only the one "skipping" warning explains it.
- Evidence: studio/club/ClubLifeSpawn.luau:51-62
  ```
  	local npc = Spots.spawnNpc(hinaLook)
  	if npc == nil then
  		return
  	end
  ...
  	task.spawn(B2BLoop.run, ClubLooks.B2B)
  ```
- Fix direction: start the controller whatever happens to Hina. When the booth has no DJ, refuse the guest set cleanly and warn, naming the consequence.
- Related: F7-29

### F7-08  A staff seek back in the ECLIPSE track counts as a new track: DjOnAir flips and the guest set counts a track it didn't mix
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/club/CueClock.luau:42-43; studio/club/ClubLifeMusic.luau:160-163; studio/club/ClubLifeGuest.luau:170-173; studio/club/ClubLifeB2BLoop.luau:214-217
- Scenario: staff seek ECLIPSE's track back by more than SeekJump (Playlists.seek). CueClock reports CHANGE.NEW, because it treats "the same key started again" and a seek alike. The drop signal's clock then flips DjOnAir, so every client's DjGear shows the other deck on air. DjMixEnd is published again. A guest DJ counts one more of its `tracks` and can hand back a track early, and the B2B schedule restarts.
- Evidence: studio/club/CueClock.luau:42-43
  ```
  	elseif track ~= c.track or pos < lastPos - seekJump then
  		change = CueClock.CHANGE.NEW
  ```
- Fix direction: tell a real restart from a seek using a signal from the player (a play counter Playlists publishes, or a new TrackStart with pos near 0), and count only real starts.
- Related: none

### F7-09  DjHandoverAt is rewritten every Tick while the ECLIPSE track is paused during the event
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/club/ClubLifeRules.luau:174-178; studio/club/ClubLifeB2BLoop.luau:197-201, :228; studio/club/ClubLifeMusic.luau:89
- Scenario: staff pause the ECLIPSE player during an event. `pos` is then the frozen PausedAt, so `now - pos + t` grows every tick. publishHandover sees a new value each time and writes DjHandoverAt on ReplicatedStorage.ClubLife five times a second, to every client, for the whole pause. The value it publishes means nothing while paused.
- Evidence: studio/club/ClubLifeRules.luau:175-177
  ```
  	for _, t in times do
  		if t > pos then
  			return now - pos + t
  ```
- Fix direction: publish nil, or keep the last value, while p.paused.
- Related: none

### F7-10  The club server retypes names other modules own, finds the ECLIPSE player in two places, and requires two modules by fixed path
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - studio/club/ClubLifeMusic.luau:51 (`PLAYER_SEPARATOR = ","`, which is ClubNames.ListSep at client/ClubNames.luau:88);
  - studio/club/ClubLifeNames.luau:118-119 (`Change.New = "new"`, CueClock.CHANGE.NEW; `Cue.Drop = "drop"`, ClubCues.KIND.drop);
  - studio/club/B2B.luau:113 (`DROP = "drop"`) and :115-119 (Plan's target names retyped);
  - studio/club/DanceCrowd.luau:22 (`"Hard", "Club", "Hype"`, Kit.ClubLife.Mix's keys);
  - studio/club/ClubDance.luau:110-114 (NAMES copies ClubLifeNames.Inst/Music) and literal class names at :157, :163, :181 and :279;
  - the ECLIPSE player found twice: ClubLifeMusic.luau:72-79 and ClubDance.luau:199-204;
  - fixed-path requires: ClubLooks.luau:23-25 and ClubDance.luau:171, :306-307.
- Scenario: a rename in CueClock, ClubCues, ClubNames, Build's sound folders or Plan's targets breaks these copies quietly. For example, if ClubCues renamed "drop", onDrop and B2B.drops would match nothing, and the hype DJs' drop moves and the B2B phrase grid would stop with no warning. The two player lookups have to be kept in step by hand.
- Evidence: studio/club/ClubLifeNames.luau:118-119
  ```
  ClubLifeNames.Change = table.freeze({ New = "new" })
  ClubLifeNames.Cue = table.freeze({ Drop = "drop" })
  ```
- Fix direction: read each name from its owner (CueClock.CHANGE, ClubCues.KIND, ClubNames.ListSep, Kit's keys), share one player lookup, and use the typed WaitForChild require form (rules.md P5).
- Related: b4.md "Smaller items" already lists ClubDance's move to `--!strict`, so that is not reported here
- Triage: Also (triage): ClubLifeMusic.luau:92 casts the ECLIPSE AudioPlayer as `(p :: Sound)`, the wrong class (it runs because AudioPlayer also has TimeLength).

### F7-11  Any ClubLife attribute change re-parses all rave values, and ClubRig's client-local WashColor changes every frame through each crossfade
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where:
  - studio/club/client/RaveRig.client.luau:661-675. The AttributeChanged handler doesn't filter by name. Each frame it marks dirty, RaveRig runs GetAttributes, ClubRave.params and HaloShow.params and clears three colour caches.
  - The writer is studio/build/Build/ClubRig.client.luau:567-569.
  - Also studio/club/client/ClubBlasts.luau:211-213, which makes a new ColorSequence on each change, on an emitter that is switched off.
- Scenario:
  - A player with REDUCE MOTION on stands in ECLIPSE, so RaveRig is at Normal. ClubRig then crossfades the wash colour itself, over WashFade (2 bars of 2 s, so 4 s), at least once every 16 bars.
  - Each frame of the fade writes WashColor on ReplicatedStorage.ClubLife. That is about 240 frames per fade.
  - On each of those frames RaveRig copies every ClubLife attribute. That is hundreds of values, each track's CueMap_ string among them. It then looks up about 240 Rave_/RaveCone_/RaveHalo_ keys, re-splits the lists and drops its caches. RaveRig never reads WashColor.
- Evidence (RaveRig.client.luau:661-663, then ClubRig.client.luau:567, 569):
  ```
  lifeConn = if now ~= nil
  	then now.AttributeChanged:Connect(function()
  		dirty = true
  	end)
  ```
  ```
  if washColor ~= washLast then
  	clubLife:SetAttribute(clubLife:GetAttribute(ClubNames.Config.StickWashAttribute), washColor) -- stick wash
  ```
- Fix direction: filter the handler by attribute name, marking dirty only for the rave prefixes or at least ignoring the wash's name. Better, have ClubRig publish the wash on the Rig model, which it already owns on the client, rather than on the server's ClubLife tree.
- Related: Handoff note 2; F7-17.

### F7-12  A missing or invalid published rave value silently turns the whole rave off
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/club/client/RaveParams.luau:102-106 and every other `return nil` in that file (readList at :44-51, laserLevels, coneValues, the CLUB_LASER and CAP_MODES checks); HaloShow.luau:167-195; RaveRig.client.luau:834-836.
- Scenario:
  - A Kit edit puts an unknown look name in a Looks list, drops a key, or misspells an accent. ClubRave.params returns nil.
  - RaveRig takes nil to mean "values not here yet", forever. It calls release() every frame.
  - For every player, Club, Rave and Event, the halo patterns, the cones, the moments, the DJ front light and the haze puffs all vanish, with no warning in the output.
  - ClubRig's Normal show keeps the room lit, so nobody notices the regression. This breaks the rule "No silent failures".
- Evidence (RaveParams.luau:102-106):
  ```
  function RaveParams.params(attrs: Values): Params?
  	local P: Params = {}
  	if not readKeys(attrs, N.PREFIX, N.SHARED_KEYS, P) then
  		return nil
  	end
  ```
- Fix direction: return the first missing or invalid key with the nil, and have RaveRig warn once. Do the same for HaloShow.params.
- Related: F7-14.

### F7-13  Unchecked attribute reads throw inside RenderStepped on every frame
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed for the code path. The trigger is Likely: the built Rig is older than the Rojo-synced runtime code whenever studio/build hasn't been rebuilt yet.
- Where:
  - studio/club/client/RigCache.luau:119-165. readRig does `1 / a(...)`, `math.rad(a(...))` and `a(R.PitMin) + a(R.PitMax)` with no checks.
  - RaveRig.client.luau:680-690. refreshRig retries the build every frame while the cache is nil.
  - RaveRig.client.luau:627-632. The puff's `h()` values are typed `any`, so a missing one throws on a drop.
- Scenario:
  - A runtime change adds a ClubRig build attribute, as PitMin/PitMax and VipPeriod were added for the cones, and Rojo syncs it into a place whose Rig was built earlier. studio/build merges only at its owner's turn, and b4.md notes "TestPlace4's Building is stale".
  - RigCache.build throws "attempt to perform arithmetic on nil" in RenderStepped. The cache stays nil, so the build is retried and throws again every frame: 60 errors a second, and no rave.
  - The header promises "A rig part it can't read ... is left out with one warning".
- Evidence (RigCache.luau:138, then :157-159):
  ```
  		fastest = 1 / a(R.FlashMaxRate),
  		pitMid = (a(R.PitMin) + a(R.PitMax)) / 2,
  		pitHalf = (a(R.PitMax) - a(R.PitMin)) / 2,
  		pitY = a(R.PitMin).Y,
  ```
- Fix direction: have readRig check each attribute's type and return nil with the names it's missing. RaveRig then warns once and stays at Normal until the Rig streams in again. Read the puff's values through the same checked reader.
- Related: F7-12.

### F7-14  The club client tables retype names that BuildNames and Kit own, and the rig finder is duplicated
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - studio/club/client/RaveRigNames.luau:18-31: Root and Building, DalbitSound and SoundNames, "SkySync", "CueMap_", "Tempo_".
  - RaveRigNames.luau:39-58 (the Rig names) and :84 (`Cue = "Cue"`).
  - ClubClientNames.luau:99-108: Dalbit, Building, Rig, ClubRig and DalbitSound typed again.
  - RaveNames.luau:16, 18, 124: "Music", "Rave_", "RaveCone_".
  - HaloShow.luau:145 ("RaveHalo_") and :147 (its own "," separator).
  - ClubShake.client.luau:55-58: its own rig test.
  - ClubBlasts.luau:51, 68, 91, 169: literal class names, although ClubClientNames.Class exists.
- Scenario:
  - The owners already export these names:
    - BuildNames.Rig (readable by clients as DalbitShared.BuildNames, studio/build/BuildNames.luau:345-376) holds Model "Rig", Cue "Cue", CueDefault "Music" and every fixture name.
    - Kit.ClubLife.CueMapAttribute and TempoAttribute hold "CueMap_" and "Tempo_" (Kit.luau:5800, 5829).
    - Kit's publish loop types the rave prefixes yet again (Kit.luau:7023-7025, 7100).
  - If any of these is renamed, the club clients don't follow, and RaveParams returns nil silently (F7-12).
  - Two headers say otherwise:
    - ClubNames' header says the Cue attribute "is BuildNames.Rig.Cue ... read from BuildNames".
    - RaveRigNames' header says it holds only names "no other module exports".
  - This breaks rules P2.
- Evidence (RaveRigNames.luau:18-20, then :84):
  ```
  	Place = table.freeze({ Root = "Dalbit", Building = "Building" }),
  	Module = table.freeze({ SoundFolder = "DalbitSound", SoundNames = "SoundNames" }),
  	Sky = table.freeze({ Sync = "SkySync" }),
  		Cue = "Cue",
  ```
- Fix direction: re-export these from BuildNames.Rig, Kit.ClubLife's attribute names, SkyNames and SoundNames. Give Kit's publish loop named prefixes for RaveNames, HaloShow and ClubRig to read. Have ClubShake call ClubFixtures.rigOf.
- Related: b4.md "Next steps" 3 (section-4 step 2, ClubZone with BuildNames' rig finder) plans this, but it isn't done; F7-12; F7-20.

### F7-15  A forced special moment (MomentForce) replays at the same track time in every later track
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: RaveRig.client.luau:799-809
- Scenario:
  - Someone sets RaveMoment = "circle" at 100 s into a track. `forced` stores t ≈ 101 s, and it's cleared only when the attribute's value changes.
  - On the next track, or after a seek back, the cones jump into the circle again at about 101 s, ahead of any mapped moment that started earlier.
  - This repeats for as long as the attribute stays set.
- Evidence (RaveRig.client.luau:800-804, then :807):
  ```
  	if force ~= forceLast then
  		forceLast = force
  		forced = if type(force) == "string" and ClubRave.MOMENT_SHAPES[force]
  			then { t = pos + lead, shape = force }
  	if forced ~= nil and pos + lead >= forced.t and (m == nil or forced.t >= m.t) then
  ```
- Fix direction: clear `forced` on a new track or map (as clockFor does for the cues), and once its moment and ease have run.

### F7-16  RaveRig keeps streamed-out haze-machine emitters until the next drop's puff, which never comes at Normal
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Confirmed. The effect is small.
- Where: RaveRig.client.luau:113-122 (entries added on DescendantAdded) and :636-639 (pruned only inside puff). Compare ClubLightsRig.client.luau:148-153, which drops them on DescendantRemoving.
- Scenario:
  - The nozzles stream in part by part, and each stream-in adds a new emitter key. The old destroyed emitter stays strongly held.
  - puff only runs on a drop at Club, Rave or Event. For a player who stays at Normal (REDUCE MOTION on), the table is never pruned and grows by one entry per stream cycle all session.
  - The two scripts keep the same machines with different lifetimes.
- Evidence (RaveRig.client.luau:636-639):
  ```
  	for src in machines do
  		if not src:IsDescendantOf(workspace) then
  			machines[src], puffs[src] = nil, nil
  			continue
  		end
  ```
- Fix direction: drop the entry on DescendantRemoving, or keep one shared machine set in ClubFixtures.

### F7-17  Per-frame allocations in hot loops
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where:
  - ClubCues.luau:108: two new tables per step (ClubBlastsWire calls it every Heartbeat, ClubRig every frame).
  - RaveCones.luau:139-145: a CapGroups table per coneCycle, once or twice a frame.
  - RaveRig.client.luau:520-528: FilterDescendantsInstances re-assigned (an array copy) on every Rave/Event frame.
  - RaveRig.client.luau:726 and :757: the CueMap_ and Tempo_ names concatenated every frame. ClubLightsRig.client.luau:164-169 caches the same names.
  - StickTone.luau:260-264, called from StickColor.client.luau:195: a new Color3 per stick per frame, even outside the club where nothing changes.
- Scenario: these run every frame for every client in the junction (F7-04) and break the rule "allocate nothing per frame in hot loops". The result is steady garbage-collection churn, which matters most on mobile.
- Evidence (ClubCues.luau:107-108, then RaveCones.luau:139-140):
  ```
  ): ({ string }, { string }, boolean, boolean)
  	local early, due = {}, {}
  	return RaveShared.capGroups(
  		{ on = on, size = G.size },
  ```
- Fix direction: reuse arrays kept on the reader and the state. Reset the ray filter only when the player list or a character changes. Cache the attribute names per track. Skip sticks whose mix hasn't changed.

### F7-18  RaveShared.hash loses its low bits to float rounding, and the lasers' draws still use them
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed by the arithmetic. Latent at today's Kit values.
- Where: RaveShared.luau:26-30 (the hash), :55 (partition's default `hash % span`, used for the lasers' groups); RaveLasers.luau:46 (`hash % (2 * SpeedSteps + 1)`).
- Scenario:
  - `x` goes up to 2^32 and HASH_OUT is about 2^26.3, so the product reaches about 2^58, past the 2^53 limit of exact doubles. As a result about 97% of hashes are even and about 80% are multiples of 16.
  - RaveCones already works around this (coneDraw, with the comment at RaveCones.luau:95-96), but the lasers' code doesn't.
  - Today's moduli are 3 and 3, both odd, so the bias doesn't show. A Kit change to an even span, such as GroupMin 2 and GroupMax 3, would make almost every laser group the smallest size. Every client would still agree, so no test catches it.
- Evidence (RaveShared.luau:27-29, then :55):
  ```
  function RaveShared.hash(a: number, b: number): number
  	local x = bit32.bxor((a * HASH_A) % WORD, (b * HASH_B) % WORD)
  	return (x * HASH_OUT) % HASH_RANGE
  		local size = gmin + (if draw ~= nil then draw(key, count, span) else RaveShared.hash(key, count) % span)
  ```
- Fix direction: keep the product under 2^53 (multiply in 16-bit halves, or use a smaller multiplier), or use `share` for both draws. Add a test that `hash % 2` is balanced.

### F7-19  Club client scripts wait forever for ClubLife, and four of them keep the first ClubLife for good
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed in code. That ClubLife gets remade is the README's own claim.
- Where:
  - WaitForChild with no timeout: RaveRig.client.luau:64, 88; ClubLightsRig.client.luau:40, 52; ClubShake.client.luau:44-45; StickColor.client.luau:31; ClubBlasts.luau:200; ClubBlastsWire.client.luau:23-32.
  - ClubLife kept from start: ClubShake:44, StickColor:31, ClubBlasts:200 and ClubBlastsWire:32. RaveRig (:654-666) and ClubLightsRig (:282-313) look it up again instead.
- Scenario:
  - If ClubLife.server errors before it makes ClubLife, every club client script hangs, with only Roblox's generic "Infinite yield possible" warning.
  - If ClubLife is remade, ClubRig writes WashColor to the new instance. StickColor and the confetti keep reading the old one, so the sticks freeze at a stale colour, and the shake's values freeze too.
- Evidence (StickColor.client.luau:31, 33-35):
  ```
  local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
  local function cfg(name: string): any
  	return life:GetAttribute(name)
  end
  ```
- Fix direction: wait with a timeout and a named warning, and follow ClubLife the way ClubLightsRig's hookLife does, through one small shared helper.

### F7-20  Three scripts each sweep and watch the whole Building to find the Rig
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: RaveRig.client.luau:124-127; ClubLightsRig.client.luau:304-308 (also DescendantRemoving); ClubShake.client.luau:64-68 (with its own copy of the rig test at :55-58); and DanceHudLook.luau:142 in scope 7c.
- Scenario:
  - The Building has about 50,000 parts plus their attachments, lights, beams and emitters.
  - As it streams in, at join and on every later stream-in, each instance fires four DescendantAdded handlers and one DescendantRemoving handler, each reading Parent and Name. All of it is to find one ClubRig script and a few nozzles.
  - ClubFixtures was written to be the shared finder, but each script still does its own sweep and watch.
- Evidence (RaveRig.client.luau:124-127):
  ```
  for _, d in building:GetDescendants() do
  	take(d)
  end
  table.insert(connections, building.DescendantAdded:Connect(take))
  ```
- Fix direction: give ClubFixtures one watcher that signals rig and machine arrivals to every club script. It could listen on the Rig's container only, or on a CollectionService tag set at build time.
- Related: F7-14.

### F7-21  The streaming, haze-puff and forced-moment paths have no tests
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where:
  - RaveRig.client.luau:611-651 (newPuff and puff), :680-691 (the rebuild after the Rig streams out and back in), :799-812 (the forced moment); RigCache.luau:119-165 (missing build attributes).
  - studio/club/tests/rave.luau has no puff, nozzle, MomentForce or stream-out case. The only "RaveMoment" in it is in the values table at :102.
- Scenario: F7-13, F7-15 and F7-16 all sit in these paths. The mock rig in rave.luau (from :1519) already supports Destroy and DescendantAdded, so these cases can be tested offline.
- Evidence (RaveRig.client.luau:621-624):
  ```
  local function puff(peak: boolean)
  	local c, lf = cache, life
  	local haze = if c ~= nil then c.haze else nil
  	if c == nil or haze == nil or lf == nil then
  ```
- Fix direction: add cases for:
  - a drop puffing every streamed-in nozzle;
  - a nozzle streaming out and back in;
  - the Rig streaming out and back in (release, then rebuild);
  - a forced moment across a track change;
  - a Rig missing a build attribute.

### F7-22  DjGear: a one-shot skipped as late shows the rest pose, not the idle step under it; a planned step with no uploaded id shows nothing
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/club/client/DjGear.client.luau:343-345, 354-357, 358-364 (`showStep`), 561-565 (`onHeartbeat`); the header's claim at :3
- Scenario:
  - (a) A player streams into the club, or a frame hitch passes, while the deck DJ's drop action (2-3 s) or laptop load (3 s) is past its hit. `DjPlan.late` marks it skipped and `showStep` returns false, so `onHeartbeat` plays IDLE_REST (DjgRide) for the rest of the step. The idle loop DjPlan scheduled beneath it doesn't play, because DjPlan.at returns only the top step. Late clients show a different DJ from everyone else for that span, against "every client agrees".
  - (b) A step whose Anim id is 0 is still planned, because DjPlan reads DjGearTimes, not the ids. `trackFor` returns nil, `showing` gets an entry with no track and `showStep` returns true. For the step's length the deck DJ has no gear layer and no idle, and the server plays no DjLoop at the deck. The header says such a step is skipped. (b) is latent, since every id is non-zero today; (a) happens live.
- Evidence: studio/club/client/DjGear.client.luau:561-565
  ```
  	if deck ~= nil then
  		local step, elapsed = DjPlan.at(all, now)
  		if not (step ~= nil and showStep(deck, step, elapsed, m)) then
  			showLoop(deck, IDLE_REST, m, 0)
  		end
  ```
- Fix direction: when the top step is skipped or has no track, fall back to the next step under it, and drop steps with no uploaded animation when the plan is made. A pure seam for showStep's choice would let djplan.luau test it.
- Related: none

### F7-23  Per-frame allocations and lookups in DjGear's Heartbeat and DanceBounce's Stepped
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where:
  - DjGear Heartbeat:
    - studio/club/client/DjGear.client.luau:382-393: `planInputs` builds a table of eight strings plus its concat every frame, only to compare it with the last key.
    - DjGear.client.luau:295: `TEMPO_PREFIX .. key` every frame.
    - DjGear.client.luau:499-524: `prepNext` refills `drops`, makes a fresh PrepState and DjPlan.prep's closures every frame.
  - DanceBounce Stepped:
    - studio/club/client/DanceBounce.client.luau:157-176: attribute reads and string concat every frame.
    - Per dancer, `table.find(d.bounce.skip, name)` in DanceTempo.dip (DanceTempo.luau:336).
  - Rig sweeps:
    - The first `music()` call of each DancePlay.musicOf closure sweeps `Building:GetDescendants()` and adds a Building.DescendantAdded listener. In this scope that first call happens inside these callbacks (DjGear :285, DanceBounce :162).
    - DanceHud and DanceHudLook.watchRig add two more sweeps and listeners.
- Scenario: whenever the deck DJ is streamed in, every client allocates each Heartbeat to find the plan unchanged. On hard tracks DanceBounce does a linear BounceSkip search for each of 30-40 dancers every frame. Each cost is small, but the rules say nothing is allocated per frame.
- Evidence: studio/club/client/DjGear.client.luau:382-386
  ```
  local function planInputs(m: Music, onAir: string, into: string, mixEnd: unknown, hyped: boolean): string
  	return table.concat({
  		if m.key ~= nil then m.key else "",
  		tostring(m.start),
  		tostring(m.nextStart),
  ```
- Fix direction:
  - Compare the plan's inputs field by field against the last ones.
  - Precompute each dancer's skip and airborne flags at scan time, and the tempo attribute name once per track.
  - Share one rig finder (architecture step 2) and prime it outside the frame callbacks.
- Related: F7-32, F7-35; b4.md "step 2 ClubZone with BuildNames' rig finder"

### F7-24  DanceTempo's fold and cycle loops never end for a non-positive bpm, fold or MaxRate
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed (latent: Kit asserts every tempo is in B2B.TempoRange and MaxRate > 1)
- Where: studio/club/client/DanceTempo.luau:166-180 (`speed`), :193-207 (`cycle`). Two callers pass a bpm with only a type check: studio/player/client/DancePlay.luau:258-261 and DanceBounce.client.luau:170-171. DjGear and ClubLifeMusic check `bpm > 0`.
- Scenario: a Tempo_<key> of 0 or below (a placeholder for a new track, a relaxed assert, a client's local edit) reaches `speed` through DancePlay's `reading` in the HUD's 0.25 s club check. With `s = 0`, `while s < fold[1] do s *= 2` spins forever and freezes the client script. The server's ClubDance uses the same module. MaxRate <= 0 does the same in `cycle`.
- Evidence: studio/club/client/DanceTempo.luau:172-178
  ```
  	local s = bpm / base
  	while s > fold[2] do
  		s /= 2
  	end
  	while s < fold[1] do
  		s *= 2
  ```
- Fix direction: treat a bpm that is <= 0 or not finite as no tempo inside DanceTempo itself, and add the case to dance.luau.
- Related: none

### F7-25  DjPlan.idle's free-deck fallback casts a draw that can be nil
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed (latent with today's nine uploaded idle entries)
- Where: studio/club/client/DjPlan.luau:487-505 (`draw` returns `pick[#pick]`), :544-546
- Scenario: suppose the pool is only the free-deck prep plus one other entry (the rest at id 0 awaiting upload, or zero hyped weights). If a slot right after that other entry is too short for JogFind and CUE, `draw(t, last, FREE_DECK)` excludes both entries and returns nil. The `:: string` cast hides it, and `ending(t, nil)` indexes `cfg.idle[nil]` inside DjGear's makePlan. The deck DJ then keeps a plan with no idle chain until its inputs change.
- Evidence: studio/club/client/DjPlan.luau:544-546
  ```
  			if #steps < #FREE_STEPS then
  				name = draw(t, last, DjPlan.FREE_DECK) :: string
  				e = math.min(ending(t, name), if dig ~= nil then dig.start else nextStart)
  ```
- Fix direction: handle the nil (reuse `last` or end the chain) and add a two-entry pool test.
- Related: none

### F7-26  The SHAKE slider stays live under REDUCE MOTION while the shake is forced to 0
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/club/client/DanceHud.client.luau:339-341; studio/club/client/ClubShake.client.luau:140-144
- Scenario: with REDUCE MOTION on, SHAKE shows 100% in ECLIPSE and drags to 200% with no effect, because ClubShake returns 0 whatever the slider says. Nothing on the panel explains it.
- Evidence: studio/club/client/DanceHud.client.luau:339-341
  ```
  local function clubChanged()
  	view.shake.root.Visible = inClub()
  	dancer.syncGlass()
  ```
- Fix direction: show the slider Unavailable (or hidden) while reduce motion is on, following its changes.
- Related: none

### F7-27  Names and the club-box test duplicated across the club client
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - TempoPrefix and CueMapPrefix are typed three times: DjGear.client.luau:77, DanceHudNames.luau:98-99 and ClubClientNames.luau:94-97.
  - The player system's names are copied: DjGear.client.luau:38-44 and DanceHudNames.luau:113-117.
  - "rbxassetid://" is typed twice: DjGear.client.luau:80 and DanceHudNames.luau:155.
  - DanceHudLayout.luau:51-58 (inBox and inClub) duplicates ClubZone.luau:15-21, "the one box test the club's client scripts share".
- Scenario: renaming a Kit.Emotes key or PlayerNames.Config.Emotes means editing every copy. ClubNames' header and pattern P2 say these names live in one table, and the two zone tests can drift apart.
- Evidence: studio/club/client/DjGear.client.luau:77
  ```
  local EMOTES = table.freeze({ TempoPrefix = "TempoPrefix", CueMapPrefix = "CueMapPrefix" })
  ```
- Fix direction: move the shared keys into ClubNames (or read EmoteNames and PlayerNames), and have DanceHud use ClubZone.inClub.
- Related: b4.md "DjGear still has literal class names" (class names, not repeated here)

### F7-28  The guest set's bench fallback can bench a DJ already in the booth, even the one at the deck, and send the guest to that DJ's stale trip side
- Severity: Low
- Angle: Correctness
- Confidence: Likely
- Where: studio/club/ClubLifeGuest.luau:99-113 (benchFor); compare :203-210 (benchHeld)
- Scenario: the event is on and S.djs = {Hina, Yena} with Yena primary at the deck (S.primary = 2). Riku is walking in, so his side is pending, and Hina is on the other side. HEXA's set begins. stepWait finds no free side and calls benchFor. GuestSet.replaced(2, 2) returns nil, because its only candidate is Hina. The fallback is meant for "one walking in", but it takes any running, unbenched trip with no `inBooth` check (benchHeld has one). Hash order can pick Yena. She is benched while she holds the deck, and holds it there because the rotation pauses while the guest has the booth. The guest is sent to `S.tripSide[Yena]`, the side her trip started on, which handovers may since have given to Hina. Riku still arrives. The booth briefly holds four DJs, which README rules out ("the booth never holds a fourth"), and two of them may share a spot.
- Evidence: studio/club/ClubLifeGuest.luau:106-110
  ```
  	for look, s in S.tripSide do
  		if S.trips[look] and S.kinds[look] == nil and not S.benched[look] then
  			S.benched[look] = true
  			return s
  		end
  ```
- Fix direction: restrict the fallback to trips not in the booth (`not inBooth(S.bodies[look])`). When a DJ in the booth must be benched, use its current `slot`, not S.tripSide.
- Related: F7-02

### F7-29  A B2B DJ whose look fails to build is spawned again, and warned, every Tick for the whole event
- Severity: Low
- Angle: Error handling and observability
- Confidence: Likely (depends on the build failing the same way again, for example an item removed from the catalogue)
- Where: studio/club/ClubLifeTrip.luau:163-170, :368-372; studio/club/ClubLifeB2BLoop.luau:183-189; studio/club/ClubLifeSpots.luau:157-160
- Scenario: ClubLooks.build for Yena throws. NpcBody.spawn returns nil, ClubLifeSpots warns "skipping Yena: ...", and trip() calls done(), which clears S.trips[look]. On the next controller tick startTrips starts another trip, which builds the look again. That is a catalogue load and a warning about once a second or more for as long as the event runs, with no backoff and no once-only warning.
- Evidence: studio/club/ClubLifeTrip.luau:368-371
  ```
  	local npc = bodyFor(key, route, start, body)
  	if npc == nil then
  		done(key, kind)
  		return
  ```
- Fix direction: keep a failed look's retry time (a backoff, or once per event) in the state and warn once per look.
- Related: F7-07

### F7-30  The event's scheduled handover doesn't wait for a stand-aside, so the aside DJ pops from the back line to its waiting spot
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (needs a handover boundary inside a laptop load's stand-aside window)
- Where: studio/club/ClubLifeB2BLoop.luau:169-170, :229-233; studio/club/ClubLifeBooth.luau:118, :122-123; compare studio/club/ClubLifeGuest.luau:181
- Scenario: the north waiting DJ has stepped back to the back line for a laptop load (`d.aside = true`). A 2-phrase handover boundary falls inside that window. eventTick calls Booth.handover with no aside check, unlike the guest hand-back. The incoming or trading DJ's scripted walk starts at `djSpot(wait)`, so djWalk moves its anchored root instantly from the back line to the waiting spot (about 2.4 studs).
- Evidence: studio/club/ClubLifeB2BLoop.luau:230-233
  ```
  		local want = B2B.primaryAt(times, p.pos, t.base, n)
  		if want ~= S.primary then
  			Booth.handover(want)
  		end
  ```
- Fix direction: hold the scheduled handover while any DJ is aside, as stepDeck does, or start each walk from the DJ's actual feet (feetPlan), as eventEnded does.
- Related: none

### F7-31  Four cue-map readers use different seek rules; RaveRig's one-beat rule differs from ClubCues' SeekJump
- Severity: Low
- Angle: Design
- Confidence: Likely. It depends on the size of a MusicState resync falling between the two thresholds.
- Where:
  - RaveRig.client.luau:843-851. A seek is a jump of more than one beat (0.33 to 0.67 s).
  - ClubCues.luau:127. A seek is a jump of more than SeekJump (Kit.Sound.Sync.tolerance / 2 = 0.25 s). ClubRig (13a), ClubPeaks/ClubBlastsWire and ClubLightsRig's BLACKOUT all use this rule.
  - ClubLightsRig.client.luau:164-178 and ClubBlastsWire.client.luau:54-65 each parse the map again.
- Scenario:
  - The sound system corrects the club's AudioPlayer by about 0.5 s (its tolerance) across a mapped drop, on a track with a 0.6 s beat.
  - ClubCues treats that as a seek: ClubRig skips the drop's cut and flash, and ClubPeaks fires no CO2.
  - RaveRig doesn't treat it as a seek: `newDrop` holds, so it puffs the haze machines and starts the beat flashes.
  - The room shows half a drop.
- Evidence (RaveRig.client.luau:845 and :850, then ClubCues.luau:127):
  ```
  	local jumped = lastPos ~= nil and math.abs(pos - lastPos - dt * music.PlaybackSpeed) > clockNow.len
  	local newDrop = sec.dropAt ~= nil and sec.dropAt ~= lastDropAt and not jumped
  	if moved or prev == nil or math.abs(pos - prev - dt) > seekJump then
  ```
- Fix direction: use ClubCues' rule and SeekJump in RaveRig. Better, give each client one shared cue reader (one parse, one seek decision).
- Related: Handoff note 7.

### F7-32  DanceBounce takes a body's first playing DanceBeats track as its dance, so a BounceSkip layer on top doesn't stop the dip
- Severity: Low
- Angle: Correctness
- Confidence: Likely (GetPlayingAnimationTracks' order is unspecified)
- Where: studio/club/client/DanceBounce.client.luau:81-97 (`dancerOf`), :176-182
- Scenario: on a hard track the deck DJ plays a client gear loop at Action3 (DjgRide or DjgFilter, both in BounceSkip "so their hands stay on the decks"). The server still plays its reacts on the primary DJ (DjPoint and DjWave at Action2, studio/club/ClubLifeDj.luau:152-157), and those are DanceBeats names not in BounceSkip. When the scan finds the react first, the body dips BounceDepth on every beat while the gear layer holds the hands on the knobs, so the hands sink into the console, which is exactly what BounceSkip prevents. The same rule can let a non-airborne track outvote an airborne one.
- Evidence: studio/club/client/DanceBounce.client.luau:88-92
  ```
  	for _, track in animator:GetPlayingAnimationTracks() do
  		local animation: Animation? = track.Animation
  		local digits = if animation ~= nil then string.match(animation.AnimationId, "%d+") else nil
  		local name = if digits ~= nil then names[digits] else nil
  		if name ~= nil then
  ```
- Fix direction: give no dip when any playing DanceBeats track is airborne or in BounceSkip (or choose by priority), and resolve the skip flag at scan time.
- Related: F7-23

### F7-33  The GLOWSTICKS switch is set back to the attribute after a fixed 0.5 s, before a slow server reply arrives
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (depends on the round trip)
- Where: studio/club/client/DanceHud.client.luau:240-245; Kit.Emotes.SticksSettle = 0.5 (studio/build/Kit.luau:6477)
- Scenario: a player on mobile with 400-600 ms of round trip taps GLOWSTICKS on. The switch flips ON at once. 0.5 s later `refresh` sees the attribute still false and flips it OFF, then ON again when the attribute lands. The switch flickers, and a second tap in the OFF moment sends `false`, taking the sticks away. This is the fix for review L3, but it uses a wall-clock guess for "the server ignored it".
- Evidence: studio/club/client/DanceHud.client.luau:242-245
  ```
  	onSticks = function(on: boolean)
  		c.remotes.sticks:FireServer(on)
  		task.delay(c.sticksSettle, refresh)
  	end,
  ```
- Fix direction: have the server reply to an ignored toggle (or echo the attribute), or ignore presses while a request is in flight.
- Related: docs/reviews/2026-11-01-hud-club-lifts-npc.md L3

### F7-34  DjGear's weak caches reload gear tracks, with no Destroy, each time a proxy is collected
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Speculative (depends on the proxies being collected while the instances live, which the repo itself reports, and on whether the engine frees stopped, unreferenced AnimationTracks before the 256-per-Animator limit)
- Where: studio/club/client/DjGear.client.luau:200-228 (`loaded`, `trackFor`), :230-242 (`warmed`, `warm`), :465-476 (scan warms every DjRole model every GearScan)
- Scenario: `loaded` is weak-keyed by the Animator proxy and `warmed` by the Model proxy. Between scans nothing holds a hype DJ's model or any DJ's Animator. The repo's own note says such an entry is lost once its userdata proxy is collected (SeatClient.client.luau:42-43). After a GC both entries vanish, and the next scan (every 0.5 s) re-warms the model with about 33 more `LoadAnimation` calls. The old tracks are never destroyed. The deck DJ reloads a track per step change the same way. The review judged these caches harmless ("only reloads a track"), but the reload is the cost: LoadAnimation churn all night, and, if the engine keeps the old tracks, a climb toward the per-Animator track limit.
- Evidence: studio/club/client/DjGear.client.luau:232-236
  ```
  local warmed: { [Model]: boolean } = {}
  setmetatable(warmed, { __mode = "k" })
  local function warm(model: Model)
  	if warmed[model] or model:FindFirstChildWhichIsA("Animator", true) == nil then
  		return
  ```
- Fix direction: key both caches strongly by model, cleared and the tracks destroyed when scan sees the model leave the crowd folder.
- Related: review L6 (DjGear's weak tables judged caches); b4.md 91df2afe; DIRECTOR-HANDOFF-history "leftover weak-keyed tables (LiftDisplays, ClubShake, DjGear)"

### F7-35  DanceTempo's lazy first read can yield inside DanceBounce's Stepped
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Speculative (needs DalbitSound to arrive after DanceBounce's first dancing frame)
- Where: studio/club/client/DanceTempo.luau:116-120, 155-159 (`get` → `fromPlace` → WaitForChild); DanceBounce.client.luau:166 (its first DanceTempo call is in Stepped); DanceBounce never waits for DalbitSound at load, unlike DjGear.client.luau:92
- Scenario: if DanceBounce's Stepped is DanceTempo's first caller before ReplicatedStorage.DalbitSound has arrived, the frame handler blocks in WaitForChild. Each later frame starts another handler that blocks the same way, so threads stack until the folder arrives. This breaks "nothing yields inside a per-frame callback".
- Evidence: studio/club/client/DanceTempo.luau:118-120
  ```
  	local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
  	-- DalbitSound's modules are required once the folder has arrived (a string require does not wait for replication)
  	ReplicatedStorage:WaitForChild(N.Inst.DalbitSound)
  ```
- Fix direction: initialise DanceTempo at each script's load, before frame handlers connect, or wait for DalbitSound in DanceBounce.
- Related: F7-23

### F7-36  The offering player's own JOIN prompt is hidden but stays enabled, so it can take their E key from every other prompt while they offer the pair
- Severity: Low
- Angle: UX and HUD
- Confidence: Speculative. The code that leaves the prompt enabled is confirmed. The effect depends on Roblox giving a Custom-style prompt on the local player's own character input and default OnePerButton exclusivity like any other prompt.
- Where: studio/club/client/DanceHudDance.luau:264-268 (hideOwn sets Style and PromptOff only); studio/player/Emotes.server.luau:236-241 (the JOIN prompt: default key E / ButtonX, default Exclusivity, PairRange, no line-of-sight test); studio/player/DanceSession.luau:146 (a self-join is refused, with no answer)
- Scenario: a player picks JUMPSTYLE PAIR and stands offering it. The server parents a JOIN ProximityPrompt to their HumanoidRootPart. Their client makes it Custom with PromptOff, so nothing is drawn, but it stays Enabled. A Custom prompt still takes its key. Under the default exclusivity the engine gives a key to one prompt, the nearest (Kit.luau:9723 relies on this for seats). The player's own prompt is 0 studs away, so it is likely always that prompt. While offering, E and gamepad X can't reach a seat's Sit, a door's OPEN, CALL LIFT or a bar prompt, and those get no PromptShown, so no pill is drawn. Pressing E fires JOIN at themselves, and the server refuses it with no answer.
- Evidence: studio/club/client/DanceHudDance.luau:265-267, then studio/player/Emotes.server.luau:240-241
  ```
  		if inst:IsA(N.Class.ProximityPrompt) and inst.Name == env.config.pairPrompt then
  			(inst :: ProximityPrompt).Style = Enum.ProximityPromptStyle.Custom
  			inst:SetAttribute(HudNames.Attr.PromptOff, true) -- the house prompt look leaves it unshown too
  	prompt.MaxActivationDistance = E.PairRange
  	prompt.RequiresLineOfSight = false
  ```
- Fix direction: in hideOwn, also set the own prompt's Enabled = false on the owner's client. Other clients keep it.
- Related: docs/reviews/2026-11-01-hud-club-lifts-npc.md, "The DANCE HUD's own JOIN prompt" (checked only that it is hidden, not its input); F6-01
- Source: handoff from scope 6b

### F7-37  The GuestSetEnded signal fires, but nothing listens to it
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/club/ClubLifeGuest.luau:67; studio/club/ClubLifeSetup.luau:150; studio/club/GuestSet.luau:28-30
- Scenario: the headers and README present ServerStorage.DalbitClub.GuestSetEnded (starKey, played) as the announcement of the set's end. A repo-wide grep finds no listener; the celebrity runtime polls GuestSet.showing instead, and `played` is never read.
- Evidence: studio/club/ClubLifeGuest.luau:67
  ```
  	S.guestEnded:Fire(g.star, played)
  ```
- Fix direction: have the celebrity runtime listen to it, or retire it and name showing() as the contract.
- Related: none

### F7-38  Every walked trip leg warns "stuck on the way to the booth", including the lounge, vestibule and exit walks
- Severity: Nit
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/club/ClubLifeTrip.luau:101-113 (callers :122, :202, :235)
- Scenario: an early DJ walking to its lounge tile, or a DJ walking out to the lift, gets stuck and is set onto its goal. The log says it was on the way to the booth.
- Evidence: studio/club/ClubLifeTrip.luau:106-109
  ```
  		warn(
  			"ClubLifeTrip: "
  				.. tostring(npc.name)
  				.. " stuck on the way to the booth ("
  ```
- Fix direction: pass the leg's purpose into walkLeg and name it in the warning.
- Related: none

### F7-39  Stale headers
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where:
  - RaveRig.client.luau:22-23 says the loop lerps toward violet only. The code at :392-414 lerps toward the room's accent, violet or red.
  - HaloShow.luau:4-5 says that "without the hook ... this is not called". At Rave and Event, the "over" mode still calls it (RaveRig.client.luau:881-882).
  - ClubBlastsWire.client.luau:4-5 says the confetti falls "a frame later". Line 70 uses task.defer, which runs in the same frame.
  - GlassHold.luau:4-5 doesn't list DalbitCeleb's CardHold.client.luau:14 among its users.
- Scenario: a reader of RaveRig's header would expect the halo never to turn red.
- Evidence (RaveRig.client.luau:22-23):
  ```
  -- The loop's colour: each Glow part (and each corona light) takes its built Color lerped toward ClubRig's LensA (the
  -- ClubUv lens's violet) by HaloShow's violet, in Rave_ColorSteps steps, each colour made once, written only on a step
  ```
- Fix direction: update the four headers.

### F7-40  Some modules return their table unfrozen
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: HaloShow.luau:376, ClubCues.luau:149, GlassHold.luau:61, StickTone.luau:56. RaveBus is mutable by design.
- Scenario: any script that requires them can overwrite a shared function (for example HaloShow.glow) for every other script on the client.
- Evidence (HaloShow.luau:376): `return HaloShow`
- Fix direction: return `table.freeze(...)`.

### F7-41  DjPlan.hash is not FNV-1a: the product overflows double precision
- Severity: Nit
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/club/client/DjPlan.luau:250-260
- Scenario: `h * FNV_PRIME` reaches about 2^56, past the exact range, so low bits are rounded before the modulo. Every client still gets the same value, so the draws agree. But the "FNV-1a" comment is wrong, and a port to another language would draw different idle chains.
- Evidence: studio/club/client/DjPlan.luau:255-258
  ```
  	for i = 1, #s do
  		h = bit32.bxor(h, string.byte(s, i))
  		h = (h * FNV_PRIME) % TWO_32
  	end
  ```
- Fix direction: multiply in 16-bit halves for a real FNV-1a, or rename it as this module's own hash.
- Related: none

### F7-42  Stale section citations in the DANCE HUD headers
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/club/client/DanceHud.client.luau:2; studio/club/client/DanceHudDance.luau:2
- Scenario: both headers cite "README section 17", which is BUILD WORKFLOW (Workspace.README.lua:3832). Player dancing is in section 14's ECLIPSE LIFE (:2785) and section 15's "Players' dances" (:3637).
- Evidence: studio/club/client/DanceHud.client.luau:2
  ```
  -- Player dancing (phase 6e, README section 17; brief 18 item 34: every dance lives here, the DANCE disc shows
  ```
- Fix direction: cite the section by name.
- Related: none

### F7-43  Opening the panel scrolls the grid to the top, which can hide the playing dance's chip
- Severity: Nit
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/club/client/DanceHudLook.luau:206-221
- Scenario: on a short phone screen, the player reopens the panel while a dance near the bottom of CLUB plays. `showPanel` calls `showTab`, which zeroes CanvasPosition, so the lit chip is scrolled out of view.
- Evidence: studio/club/client/DanceHudLook.luau:206-211
  ```
  	function look.showTab(i: number)
  		s.tabIndex = i
  		for j, grid in view.tabGrids do
  			grid.Visible = j == i
  		end
  		view.body.CanvasPosition = Vector2.zero
  ```
- Fix direction: reset the scroll only when the player changes tab; on open, keep the position or scroll the playing chip into view.
- Related: none

## Coverage

### Scope 7a


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/club/ClubLife.server.luau | 147 | full | header contract and startup order checked |
| studio/club/ClubLifeDeps.luau | 164 | full | |
| studio/club/ClubLifeState.luau | 139 | full | |
| studio/club/ClubLifeSetup.luau | 195 | full | F7-37 |
| studio/club/ClubLifeNames.luau | 124 | full | F7-10 |
| studio/club/ClubLifeSpeech.luau | 42 | full | F7-01 (setEnd(nil)) |
| studio/club/ClubLifeGeo.luau | 124 | full | |
| studio/club/ClubLifeCast.luau | 87 | full | |
| studio/club/ClubLifeRules.luau | 203 | full | F7-09 |
| studio/club/ClubLifeStint.luau | 120 | full | |
| studio/club/ClubLifeSpots.luau | 132 | full | |
| studio/club/ClubLifeDancer.luau | 439 | full | known double bench lookup not re-reported |
| studio/club/ClubLifeMusic.luau | 226 | full | F7-08, F7-10 |
| studio/club/CueClock.luau | 62 | full | F7-08 |
| studio/club/ClubLifeDj.luau | 247 | full | |
| studio/club/ClubLifeBooth.luau | 211 | full | F7-01, F7-02, F7-06 |
| studio/club/ClubLifeTrip.luau | 398 | full | F7-01, F7-02, F7-03, F7-06, F7-29, F7-38 |
| studio/club/ClubLifeGuest.luau | 256 | full | F7-28, F7-37 |
| studio/club/ClubLifeB2BLoop.luau | 292 | full | F7-01, F7-30, F7-09 |
| studio/club/ClubLifeSpawn.luau | 141 | full | F7-07 |
| studio/club/EarlyDjs.luau | 73 | full | |
| studio/club/GuestSet.luau | 166 | full | |
| studio/club/B2B.luau | 406 | full | F7-02, F7-10 |
| studio/club/ClubDance.luau | 333 | full | F7-10 (strictness known in b4.md) |
| studio/club/DanceCrowd.luau | 661 | full | per-tick cost checked: sound (about 27 NPCs, prunes removed models) |
| studio/club/ClubStick.luau | 48 | full | |
| studio/club/ClubStickToolRules.luau | 39 | full | |
| studio/club/ClubStickTool.luau | 215 | full | one Tool per character, leave hook cleans: sound |
| studio/club/ClubThrow.luau | 351 | full | gap, cap, zone, pending cleanup: sound |
| studio/club/ClubThrowRules.luau | 70 | full | |
| studio/club/ClubThrowConfig.luau | 25 | full | |
| studio/club/ClubLights.luau | 83 | full | kind validation sound; staff check and gap are Sky.server's (9a) |
| studio/club/ClubLooks.luau | 109 | full | F7-10 (fixed-path requires) |
| studio/club/EventLooks.luau | 29 | full | |
| studio/club/ClubLookData.luau | 706 | skimmed | look data: header, types, helpers and structure read; per-look rows skimmed |
| studio/club/ClubberLookData.luau | 479 | skimmed | look data: header, types and accent derivation read; per-look rows skimmed |

##### Other files read for context
- studio/club/client/ClubThrowNames.luau, ClubLightsNames.luau, ClubLightsConfig.luau (Span), ClubNames.luau (ListSep), DanceTempo.luau (track, hyped)
- studio/sound/client/Transport.luau (at), studio/sound/Playlists.luau (seek)
- studio/npc/NpcBody.luau (spawn, hold, sitDown, gait, animate), NpcWalk.luau (walkTo tail, walkBack, unanchoring), Claims.luau, LifeCelebParty.luau (lend, takeBack), LifePartyStep.luau (Leave and lent gating); grep of house Claims owners
- studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau (setStep, sendHome, stopSet)
- studio/player/Emotes.server.luau (Sticks remote: throw checks), studio/player/ThrowConfig.luau
- studio/sky/Sky.server.luau (lights entry, request handler: staff mark and gap)
- studio/build/Kit.luau: Kit.ClubLife (5338-5520), Mix (5502), B2B (5958-6004), DropSignal (5826), GuestSet.Ended (6134), SeekJump (5816)
- studio/club/tests/ listing and sizes; clublights.luau test names

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b4.md (all), docs/reviews/2026-11-01-hud-club-lifts-npc.md (all), docs/reviews/2026-11-01-npc-efficiency.md (findings A1-B6, notes)
- CLAUDE.md "For everyone" and "Architecture map"; docs/ops/rules.md "Values have one home", "Code quality", "Architecture patterns"
- studio/Workspace.README.lua 1672-1830, 1960-2168 (ECLIPSE, blasts, LIGHTS), 2380-2848 (ECLIPSE LIFE)
- docs/prompts/37-food-tools.md answers 16, 44, 131, 135-137; 11-eclipse-life.md (cycle); 18-qol.md items 14, 16, 23, 24; 34-area-features.md (owners); docs/detail-notes/b4-features-design.md items 1-6

### Scope 7b


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/club/client/ClubBlasts.luau | 262 | full | F7-11, -05, -11 |
| studio/club/client/ClubBlastsConfig.luau | 49 | full | |
| studio/club/client/ClubBlastsLayout.luau | 51 | full | |
| studio/club/client/ClubBlastsNames.luau | 30 | full | |
| studio/club/client/ClubBlastsWire.client.luau | 82 | full | F7-04, -06, -11, -14 |
| studio/club/client/ClubClientNames.luau | 139 | full | F7-14 |
| studio/club/client/ClubCues.luau | 149 | full | F7-31, -09, -15 |
| studio/club/client/ClubFixtures.luau | 36 | full | |
| studio/club/client/ClubLightsConfig.luau | 38 | full | |
| studio/club/client/ClubLightsNames.luau | 62 | full | |
| studio/club/client/ClubLightsRig.client.luau | 331 | full | F7-04, -11, -12 |
| studio/club/client/ClubLightsRules.luau | 145 | full | |
| studio/club/client/ClubNames.luau | 94 | full | F7-14 |
| studio/club/client/ClubPeaks.luau | 48 | full | |
| studio/club/client/ClubRave.luau | 173 | full | facade |
| studio/club/client/ClubShake.client.luau | 231 | full | F7-14, -11, -12 |
| studio/club/client/ClubThrowNames.luau | 33 | full | |
| studio/club/client/ClubWarn.luau | 34 | full | |
| studio/club/client/ClubZone.luau | 23 | full | |
| studio/club/client/ConePlaces.luau | 90 | full | |
| studio/club/client/GlassHold.luau | 61 | full | F7-39, -15 |
| studio/club/client/HaloShow.luau | 376 | full | F7-12, -14, -15 |
| studio/club/client/RaveBus.luau | 41 | full | |
| studio/club/client/RaveClock.luau | 75 | full | |
| studio/club/client/RaveCones.luau | 352 | full | F7-17 |
| studio/club/client/RaveDj.luau | 59 | full | |
| studio/club/client/RaveFrame.luau | 100 | full | |
| studio/club/client/RaveHaze.luau | 41 | full | |
| studio/club/client/RaveLasers.luau | 190 | full | F7-18 |
| studio/club/client/RaveLevel.luau | 63 | full | |
| studio/club/client/RaveMoments.luau | 242 | full | |
| studio/club/client/RaveNames.luau | 190 | full | F7-14 |
| studio/club/client/RaveParams.luau | 129 | full | F7-12 |
| studio/club/client/RaveRig.client.luau | 898 | full | F7-04..09, -11..14 |
| studio/club/client/RaveRigNames.luau | 103 | full | F7-14 |
| studio/club/client/RaveSection.luau | 116 | full | |
| studio/club/client/RaveShared.luau | 100 | full | F7-18 |
| studio/club/client/RigCache.luau | 366 | full | F7-13 |
| studio/club/client/ShakeMath.luau | 47 | full | |
| studio/club/client/StickColor.client.luau | 211 | full | F7-04, -09, -11 |
| studio/club/client/StickTone.luau | 56 | full | F7-17, -15 |

All 41 files were read in full.

**Other files read for context:**
- studio/build/Build/ClubRig.client.luau (partial: 290-310, 392, 540-580, 745-830, 975-1000, plus greps);
- studio/build/Build/init.luau:3600-3700 (Rig Atomic, Cue "Music");
- studio/build/BuildNames.luau (Rig);
- Kit.luau (2037-2044, 5530-5560, 5800-5829, 6660-6940, 7023-7100);
- PhotoCamera.client.luau:595-700;
- ClubStickTool.luau header; ClubDance.sticks;
- DanceHudLook.luau:96, 142 (grep only);
- tests: rave.luau (test list, mock rig), rave.sh, clublights, blasts, clubclient and stick test names;
- code_quality_baseline.json (the scope's entries);
- DECISIONS 5o-32, 10b, rave-9, rave-10, rave-11.

**Known-item and spec documents read:**
- DIRECTOR-HANDOFF.md; docs/builders/b4.md; docs/reviews/2026-11-01-hud-club-lifts-npc.md (nothing in this scope is claimed fixed; L6 drops ClubShake's and StickColor's weak tables as caches, and ClubShake:70-71 is commented as such);
- CLAUDE.md; rules.md;
- README 1672-2168, 2380-2440, 2800-2848, 5552-5640, 5735-5750;
- briefs 18 (items 21, 29-35, 39-51) and 27.

### Scope 7c


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/club/client/DjPlan.luau | 694 | full | pure schedule; traced mix/blend/drop/idle/dig/prep loops for termination and nil paths |
| studio/club/client/DjGear.client.luau | 581 | full | runtime glue; per-frame cost, weak caches, late/skip and id-0 paths |
| studio/club/client/DjGearTimes.luau | 42 | full | generated data; checked A/B lengths equal (server aside vs client into) and lengths > 0 |
| studio/club/client/DanceHud.client.luau | 375 | full | wiring, club check loop, THROW, GLOWSTICKS settle |
| studio/club/client/DanceHudConfig.luau | 182 | full | |
| studio/club/client/DanceHudControls.luau | 9 | full | empty, unused (known, b4.md) |
| studio/club/client/DanceHudDance.luau | 453 | full | dancing state, pair calls, random mode, character hooks |
| studio/club/client/DanceHudLayout.luau | 176 | full | pure geometry |
| studio/club/client/DanceHudLook.luau | 232 | full | refresh, breath, rig watch |
| studio/club/client/DanceHudNames.luau | 157 | full | |
| studio/club/client/DanceHudRules.luau | 161 | full | |
| studio/club/client/DanceHudSlider.luau | 89 | full | traced against HudInputs.slider/drag/setValue/setNotches |
| studio/club/client/DanceHudView.luau | 432 | full | confirmed plain Frame root (review M2 fixed) |
| studio/club/client/DanceHudWidgets.luau | 88 | full | |
| studio/club/client/DanceTempo.luau | 383 | full | edge cases (bpm <= 0, empty steps, fold), lazy init |
| studio/club/client/DanceBounce.client.luau | 189 | full | per-frame cost, dancer selection, reduce motion |
| studio/club/client/DanceBeats.luau | 51 | full | generated data; used to work scales() for every move at Kit's tempos |

##### Other files read for context
- studio/player/client/DancePlay.luau (full) — the HUD's tempo/slider engine (scope 6b).
- studio/player/client/HudInputs.luau (switch, drag, slider, setValue, setNotches: lines 219–545).
- studio/player/client/EdgeDisc.luau (header, level), studio/player/client/EmotePages.luau (pair), studio/player/EmoteList.luau (resolve).
- studio/player/client/EmoteWheel.client.luau (STOP_STATES, seated refusal: 424–427, 550–570).
- studio/player/Emotes.server.luau (publish order 100–146, Playing handler 296–307, Sticks toggle/throw 430–527, tryJoin 205–215).
- studio/player/DanceSession.luau (report 122–140).
- studio/club/ClubZone.luau, ClubClientNames.luau (parts), ClubNames.luau (header), ClubShake.client.luau (138–146).
- studio/club/ClubLifeSetup.luau (publish 55–83), ClubLifeMusic.luau (100–125), ClubLifeB2BLoop.luau (140–175), ClubLifeDj.luau (18–34, 84–165), ClubThrow/ClubThrowConfig/ClubThrowNames (Gap).
- studio/npc/client/SeatClient.client.luau:40–44 (the repo's own weak-key note).
- studio/build/Kit.luau, grepped sections only: Kit.ClubLife.Client (5586–5700), tempo/fold/steps/lock/bounce (5557, 5837–5930), Tempo table and assert (6295–6324), Gear (6186–6294), Anim ids (5385–5420), Emotes (6465–6513, List 6520–6560), DisplayOrder sites, ReduceMotion wiring (8231–8234). Python-free text comparison of Kit.ClubLife.Anim vs Kit.Npc.Anim keys (no overlap).
- studio/club/tests: dancehud.luau, djplan.luau, dance.luau, djgear.luau (test names / headers only).

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b4.md (all), docs/reviews/2026-11-01-hud-club-lifts-npc.md (all).
- docs/ops/rules.md: Values have one home, Code quality, Architecture patterns, Screen UI.
- studio/Workspace.README.lua: 2400–2440, 2570–2680 (DJ gear, DJ speed), 2715–2745 (tempo, bounce), 2780–2845 (Player dancing, Rig signal), 3600–3700 (§15 Players' dances).
- docs/prompts/36-hud-pass.md (answers 1–25, panel 05), docs/DECISIONS.md (grepped: 6e-23, 16-15, dj-7, dj-8, dj-12, 5q-b4-13).
- Review items checked as fixed: M2 (CanvasGroup root) fixed — DanceHudView.luau:112 is a Frame; L3 (GLOWSTICKS switch) fixed by the settle refresh at DanceHud.client.luau:242–245 (residual timing issue reported as F7-22); S1 (brief 36 answer 16 stale) still stale, as the review says (known, not re-reported).
