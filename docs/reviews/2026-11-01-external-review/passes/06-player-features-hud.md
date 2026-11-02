# Pass 06: Player features and HUD helpers

Reviewed by scope(s): 6a, 6b, 3m, 6d. Findings marked `Source: handoff` were added by the handoff triage, which re-checked defects one reviewer saw in another reviewer's files.
Findings: Medium 7, Low 25, Nit 3 (total 35).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F6-01 | Medium | Trust and security | Confirmed | The Playing remote has no per-player limit, and each report rebuilds the JOIN prompt and can flip StowFood |
| F6-02 | Medium | Correctness | Confirmed | A JOIN pulls the joiner through walls: no line of sight, and the stand point is never checked |
| F6-03 | Medium | Spec | Confirmed | The DANCE panel's default dances (CLASSIC 1–3) never put food away (brief 37 answer 22) |
| F6-04 | Medium | Trust and security | Confirmed | GustRequest lets any client trigger a wind gust anywhere, every 1.5 s, heard by everyone nearby |
| F6-05 | Medium | State lifetime and leaks | Likely | Mixer's weak Instance tables drop group faders, so the volume sliders stop reaching directly wired sounds |
| F6-06 | Medium | Error handling and observability | Likely | Settings' BindToClose doesn't wait for a leave save already in flight, so the last player's unsaved changes can be cut off |
| F6-07 | Medium | Correctness | Likely | Flying the photo camera ends a JUMPSTYLE PAIR or its offer |
| F6-08 | Low | Error handling and observability | Confirmed | The loading screen has no guard after the HudText require: any error leaves a full-screen black sheet for the session |
| F6-09 | Low | Error handling and observability | Confirmed | A failed settings save is never retried: nothing re-arms the timer, and the leave save tries once |
| F6-10 | Low | Brittleness | Confirmed | The Mixer reads the Settings Configuration by literal names the names table doesn't carry |
| F6-11 | Low | Design | Confirmed | Header contracts out of date: the edge column's discs, HudLines' strip, EdgeDisc's look source |
| F6-12 | Low | Design | Confirmed | `any` on the shared helpers' public API leaves callers unchecked |
| F6-13 | Low | Concurrency and yielding | Confirmed | An Emote start dropped by ReportGap is never re-sent, so the server's stow state stays wrong for that emote |
| F6-14 | Low | Design | Confirmed | `local session: any` and `any`-typed seams switch off strict checking across the dance session |
| F6-15 | Low | Brittleness | Confirmed | Other owners' names and Roblox property names written as literals |
| F6-16 | Low | Efficiency | Confirmed | HousePrompts runs a callback on every instance that enters the Workspace, for the whole session |
| F6-17 | Low | Design | Confirmed | The names tables re-export names nobody reads, and their headers name the wrong users |
| F6-18 | Low | Spec | Confirmed | The gift toast keeps the giver's name as typed, against brief 36 answer 26, and README §30 is stale |
| F6-19 | Low | Brittleness | Confirmed | The tipsy scripts re-declare shared names as literals; the review fix reached only TipsyIndicator |
| F6-20 | Low | Brittleness | Confirmed | UpdraftRules takes Kit.Updraft and the plans as `{ [string]: any }`, so the updraft's whole tuning is untyped |
| F6-21 | Low | Brittleness | Confirmed | HudText reads Kit.Display by literal attribute names through its own `any` getter, bypassing HudLook, the module that owns those names |
| F6-22 | Low | UX and HUD | Likely | An Unavailable edge disc drops both Active and Interactable, so a press on it falls through to the world |
| F6-23 | Low | UX and HUD | Likely | Drawn icons overlap translucent strokes at every join, so resting and disabled icons show brighter beads along their curves |
| F6-24 | Low | Spec | Likely | The muffle's breathing is not in step with the screen sway it is meant to follow |
| F6-25 | Low | UX and HUD | Likely | On touch screens the tipsy indicator follows the dynamic thumbstick's start ring as the finger moves it |
| F6-26 | Low | Design | Likely | The tipsy contract says NPCs drink through the tracker, but nothing fires DrinkEvent for an NPC |
| F6-27 | Low | Concurrency and yielding | Likely | TipsyWalk's per-character watch yields on WaitForChild with no timeout, and a quick respawn can interleave two watches |
| F6-28 | Low | Correctness | Likely | A dance started while the club's music player isn't on the client never follows a track change |
| F6-29 | Low | Error handling and observability | Speculative | A stored record of another version decodes to defaults that may be saved over it |
| F6-30 | Low | Efficiency | Speculative | HudText.width measures from scratch on every call: a new Instance and a TextService call per word, in render paths |
| F6-31 | Low | Correctness | Speculative | A slider drag whose mouse release is missed keeps following the mouse |
| F6-32 | Low | Design | Speculative | The tipsy muffle's chain tables are weak-keyed by Instances with a misleading comment; the chains survive only because MixerGraph holds their Wires strongly |
| F6-33 | Nit | Efficiency | Confirmed | A new Animation per emote play, and a gamepad state table per photo frame |
| F6-34 | Nit | Brittleness | Confirmed | The MOON client repeats protocol names as literals beside their tables |
| F6-35 | Nit | Design | Confirmed | Updraft.client's header calls it a LocalScript; it is a Script with RunContext Client |

## Reviewers' notes

Notes the scope reviewers wrote ahead of their findings (path conventions, verdicts on known items).

**Scope 3m:**

**Brief 25 item 9 ("a shop item can be equipped without buying it"): this is STAFF free use, working as designed under answer 3. No non-staff path exists.**
- Equip goes through `ProfileRules.equip` → `usable(view, id, staff)` (ProfileRules.luau:750), which accepts only an owned item, or a priced item when staff.
- `staff` is `player:GetAttribute(SkyStaff) == true` (Profile.server.luau:180-181). Only `SkyStaff.mark` sets that attribute, for the owner or a group member (SkyStaff.luau:101-131). A client-side SetAttribute doesn't replicate to the server.
- The save merges without staff (ProfileRules.luau:363), so a staff equip is never stored.
- The UX that made it look like a bug is F3-11.


## Findings

### F6-01  The Playing remote has no per-player limit, and each report rebuilds the JOIN prompt and can flip StowFood
- Severity: Medium (reviewer said High; changed after verification)
- Angle: Trust and security
- Confidence: Confirmed (the missing limit and the work each report does); Likely (the cost to the server and other clients)
- Where:
  - studio/player/Emotes.server.luau:296-307 (the handler)
  - studio/player/DanceSession.luau:124-140 (report always drops and re-offers)
  - studio/player/Emotes.server.luau:222-249 (offer destroys one ProximityPrompt and makes another)
  - studio/player/Emotes.server.luau:271-280 (StowFood is written on each dancing change)
  - Other site: the Sticks toggle, Emotes.server.luau:519-522 → 444-455, has no limit either. Each call equips or unequips the Tool, and ClubDance.sticks makes or destroys two stick parts (studio/club/ClubDance.luau:169-193).
- Scenario: an exploiting client fires Playing("Jumpstyle", true) as fast as it can send.
  - Each call runs drop() and a new offer: the JOIN prompt on the player's HumanoidRootPart is destroyed and remade. That churn replicates to every client, and each client's HousePrompts adopts every new prompt.
  - Alternating Playing("Jumpstyle") and Playing(nil) toggles DanceSession's dancing each time, so Kit.Food.Tools.StowFoodAttribute is rewritten each time. DalbitFood unequips or gives back the food tool in response (ToolServer.luau:304-305, ToolHold.luau:199-201).
  - A partner in a pair is sent Solo and gets its own prompt.
  - Emote and Cheers are limited by ReportGap, and throws by ThrowConfig.Gap, because of this same effect. Playing reaches the StowFood path unlimited, which breaks "Remotes trust nothing ... rate-limits per player".
- Evidence:
  - Emotes.server.luau:296-297: `playing.OnServerEvent:Connect(function(player: Player, key: unknown, pair: unknown)` / `	if key ~= nil and not (type(key) == "string" and dances[key] == true) then`
  - :306: `	session:report(player, key, pair == true and key == pairKey)`
  - DanceSession.luau:124-125: `function DanceSession.report(self: Session, player: any, key: string?, pair: boolean?)` / `	local was = drop(self, player)`
- Fix direction: put Playing and the Sticks toggle behind a per-player gap (ThrowRules.allow with a Kit gap), as Emote and Cheers are. Make report a no-op when the key and pair are unchanged.
- Related: F6-13
- Verification: CONFIRMED by an independent re-read. Severity lowered: each message's cost is bounded (the prompt is destroyed before a new one is made, nothing accumulates); the harm to others is replication churn scaled by the exploiter's send rate, and the StowFood flip affects only the exploiter's own food.
- Triage: Pass 15 (X15-01): the fix direction is incomplete: the glowsticks are a hotbar Tool the client equips itself, so every Equipped/Unequipped reaches ClubDance.sticks with no gap even once the Sticks remote is limited.

### F6-02  A JOIN pulls the joiner through walls: no line of sight, and the stand point is never checked
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed (no check exists); Likely (which walls are thin enough to cross)
- Where:
  - Emotes.server.luau:241 (no line of sight)
  - Emotes.server.luau:207-220 (tryJoin checks only distance, life and seat)
  - Emotes.server.luau:253-266 (begin pivots the joiner)
  - DanceSession.luau:193-207 (pairStand is pure arithmetic)
- Scenario:
  - The prompt reaches PairRange 6 with no line of sight, so a player behind a partition within 8 studs can trigger it: a private room's wall, the kitchen's west upstand, the edge glass.
  - The server then sets them PairGap (3) studs in front of the picker, wherever the picker faces.
  - A picker facing the edge glass or the upstand from under 3 studs gets the joiner placed outside the envelope (600 m up), in back-of-house, or inside the wall. That bypasses the barriers rules.md keeps, and a picker can set this up on purpose.
  - A JOIN that session:join refuses is silent: no warning, and the joiner sees nothing.
- Evidence:
  - Emotes.server.luau:258-260: `		local sx, sy, sz, fx, fy, fz = DanceSession.pairStand(at.X, at.Z, look.X, look.Z, b.Position.Y, E.PairGap)` / `		local facing = CFrame.lookAt(Vector3.new(sx, sy, sz), Vector3.new(fx, fy, fz))` / `		character:PivotTo(facing * b.CFrame:Inverse() * character:GetPivot())`
  - :241: `	prompt.RequiresLineOfSight = false`
- Fix direction: keep line of sight on the prompt. Before the pivot, raycast or box-query from the picker to the stand point; if it's blocked, don't move the joiner, or refuse with a warning.
- Related: none
- Verification: CONFIRMED by an independent re-read. Needs both players to cooperate but no exploit client: a picker against a thin wall puts the joiner about 2 studs past its face. The outside-the-envelope case is probably caught by the updraft's edge zones (Updraft.server.luau:156-193).

### F6-03  The DANCE panel's default dances (CLASSIC 1–3) never put food away (brief 37 answer 22)
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where:
  - studio/player/EmoteList.luau:45
  - Emotes.server.luau:151-158 (the `dances` set)
  - studio/club/client/DanceHudDance.luau:334-336 (7c's client gate)
  - studio/build/Kit.luau:6562-6564 (the Classic entries)
- Scenario: a player with food out picks CLASSIC 1, Roblox's `dance`.
  - It has no anim, so its slice has dance=false. DanceHud never reports it, and Playing only carries an anim key anyway.
  - DanceSession never sets dancing, StowFood stays unset, and the food stays in the dancing hand.
  - Every other DANCE-panel dance stows food, and so do the wheel's default emotes (wave and the rest, through the Emote remote). Here `dance` means both "follows the tempo" and "counts for StowFood", and the two meanings diverge.
- Evidence:
  - EmoteList.luau:45: `			dance = entry.anim ~= nil and groups[entry.group] == true,`
  - DanceHudDance.luau:334-336: `		if ctl.start(slice, false, nil) and slice.dance then` / `			s.reported = true` / `			remote:FireServer(slice.key, slice.pair ~= nil)`
- Fix direction: split "is a DANCE-tab entry" from "follows the tempo". Report and accept every tab entry for StowFood, a default dance by its emote name.
- Related: docs/prompts/37-food-tools.md:73 (answer 22)

### F6-04  GustRequest lets any client trigger a wind gust anywhere, every 1.5 s, heard by everyone nearby
- Severity: Medium
- Angle: Trust and security
- Confidence: Confirmed
- Where: studio/player/Updraft.server.luau:197-208; studio/player/client/Updraft.client.luau:295-313; studio/player/client/UpdraftRules.luau:550-569
- Scenario: An exploiter fires `UpdraftConfig.GustRequest` in a loop from a dining table.
  - The handler checks only that the character is alive and that `announce` isn't busy. It never checks that the player is near an edge, in a zone, or was just set down.
  - So every `OutTime + BackTime` (1.5 s) the server writes UpdraftKind=Direct and UpdraftGust on the character.
  - Every client then plays the gust at volume 0.8, audible to 60 studs, and draws 24 streak parts a second round that body (unless REDUCE MOTION is on).
  - The result is a never-ending wind howl over other diners. Brief 30 answer 4 says the gust plays "once per carry".
- Evidence: `studio/player/Updraft.server.luau:197-207`
  ```
  request.OnServerEvent:Connect(function(p: Player)
  	...
  		and humanoid.Health > 0
  		and Rules.announce(stateOf(p), KIND.Direct, os.clock(), U)
  	then
  		gust(model, KIND.Direct)
  ```
- Fix direction: Accept a request only when the server can corroborate a set-down: the root stands near an edge's return row (o ≈ -ReturnInset, within its span, on its floor), or the last scan saw it in that edge's net. Ignore anything else, with a rate-limited warn.
- Related: DECISIONS b30-16.
- Verification: CONFIRMED by an independent re-read. DECISIONS b30-16 claims a request can't replay the gust, but announce only spaces gusts out; it never checks that a set-down happened.

### F6-05  Mixer's weak Instance tables drop group faders, so the volume sliders stop reaching directly wired sounds
- Severity: Medium (reviewer said High; changed after verification)
- Angle: State lifetime and leaks
- Confidence: Likely. It depends on Roblox collecting an Instance's Lua userdata while the Instance still lives. This repo has hit that twice: HousePrompts 719edb3f (b3.md: "a weak Instance table lost entries") and SeatClient (DECISIONS b28-3).
- Where: studio/player/client/MixerGraph.luau:77-80, 99-105, 160-180, 226-235; studio/player/client/Mixer.client.luau:123-135 (nothing else holds the fader)
- Scenario: a Wire from an AudioPlayer straight into an AudioEmitter gets a fader keyed by that AudioPlayer in `faders`, which has weak keys. The fader is also listed in `groups[group]` and `ours`, both weak-keyed. No client Lua holds these server-built AudioPlayers:
  - doors, `Walls.luau:232` `Kit.Audio.wire(player, player, e)`;
  - the lift hum and chime, `LiftParts.luau:555,558`;
  - the crossing chimes, `DistrictSound.luau:142`;
  - also BuskerSound:69 and TaxiMotion.client:97-100.

  The fader is reachable only as the value of `faders[source]`. Once the GC collects the AudioPlayer's userdata, that entry goes. The fader's userdata then becomes unreachable and drops out of `groups[group]`, so `setVolume` never reaches it. A player who turns EFFECTS to 0 a few minutes in still hears doors, lift hum and chime at full volume, and AMBIENCE stops reaching the street crossings the same way. Chains through a processor survive, because `targetOf`'s strong values hold the processor. So the slider misses only some sounds, which looks random. The offline test (tests/settings.luau "mixer: ...") uses plain tables, which never collect, so it can't catch this.
- Evidence: studio/player/client/MixerGraph.luau:101-103, 232-233
  ```
  		faders = weak(), -- a source -> its group fader
  		ours = weak(), -- the Mixer's own faders and Wires -> their group
  		groups = {}, -- a group -> the set of its faders (weak)
  	for fader in set do
  		self.api.volume(fader, v)
  ```
- Fix direction: hold the faders strongly, for example a strong set per group, emptied when a fader is Destroying. Key the source by something that lives as long as the source does: its named fader child, or a strong map cleaned on Destroying. b28-3 and 719edb3f fixed their cases the same way. Add a test whose mock tree drops its references.
- Related: review 2026-11-01-hud-player "What I verified myself, The mixer" (it found no drift; this is new); b3.md 719edb3f; DECISIONS b28-3
- Verification: OVERSTATED by an independent re-read. The engine behaviour is established in this repo (b3.md:71-72, DECISIONS b28-3). Confirmed for doors (Walls.luau:231-232), the lift hum and chime (LiftParts.luau:554-558) and the taxi hum (TaxiMotion.client.luau:85-100). Two cited sites are wrong: BuskerSound keeps b.player in a strong table (BuskerSound.luau:35, 80) and StreetSound keeps the crossing player as a key of its strong nodes table (StreetSound.client.luau:125, 163-166), so the street crossings are not affected. Only some EFFECTS sounds miss the slider; no core loop breaks.

### F6-06  Settings' BindToClose doesn't wait for a leave save already in flight, so the last player's unsaved changes can be cut off
- Severity: Medium
- Angle: Error handling and observability
- Confidence: Likely. Roblox fires PlayerRemoving for the last player before shutdown, then waits only for BindToClose functions, not other threads.
- Where: studio/player/Settings.server.luau:183-191, 194-215
- Scenario:
  1. A solo player changes MUSIC, then leaves within SaveDelay (10 s).
  2. PlayerRemoving removes their state (:185) and yields in save's UpdateAsync.
  3. The server, now empty, shuts down. BindToClose counts `states`, finds none, and returns.
  4. The server can close before the UpdateAsync completes, so the next join loads the old volume.

  This is the normal end of every solo session. Profile.server handles the same case with an `inflight` count (Profile.server.luau:169, 399, 411, 901), so the two DataStore users have drifted.
- Evidence: studio/player/Settings.server.luau:184-185, 198-199
  ```
  	local s = states[player]
  	states[player] = nil
  	for _ in states do
  		left += 1
  ```
- Fix direction: count saves in flight and have BindToClose wait until the count is 0, as Profile.server does.
- Related: F6-09
- Triage: Pass 17: the scope is wider than the last player: at a server shutdown, if PlayerRemoving fires before Settings' BindToClose runs, states is already empty for everyone (Settings.server.luau:185, 198-200), so every player's in-flight leave save can be cut (depends on engine shutdown order).

### F6-07  Flying the photo camera ends a JUMPSTYLE PAIR or its offer
- Severity: Medium
- Angle: Correctness
- Confidence: Likely. It depends on MoveDirection replicating from the client to the server, which the walk-off check itself relies on.
- Where:
  - Emotes.server.luau:597-605 (the walk-off check)
  - studio/player/client/PhotoCamera.client.luau:615-616, with :658 anchoring the root
- Scenario: a player in a pair, or offering one, presses P and flies the camera with WASD or the thumbstick.
  - The root is anchored, but the control script still sets Humanoid.MoveDirection, and photo mode flies by it.
  - The server's Heartbeat sees MoveDirection × WalkSpeed over StopSpeed. It calls leave, fires Stop, and the partner gets Solo. The pair breaks in the shot.
- Evidence:
  - Emotes.server.luau:598-602: `	for _, player in session:paired(pairedNow) do` / `		local who = humanoidOf(player)` / `		if who ~= nil and who.MoveDirection.Magnitude * who.WalkSpeed > E.StopSpeed then` / `			session:leave(player)` / `			stop:FireClient(player)`
  - PhotoCamera.client.luau:615: `	local move = humanoid.MoveDirection`
- Fix direction: base the walk-off on the root's real flat speed, as the emote stop does, or have photo mode tell the server the player is held still.
- Related: README §15 ("whoever moves ... leaves"); README §28 ("Character Still")

### F6-08  The loading screen has no guard after the HudText require: any error leaves a full-screen black sheet for the session
- Severity: Low (reviewer said Medium; changed after verification)
- Angle: Error handling and observability
- Confidence: Confirmed for the missing guard. Triggering it needs a runtime error in the wordmark code, such as a Kit.Loading or Kit.Display key renamed or missing, a HudText assert, or a bad TweenInfo or DisplayOrder value.
- Where: studio/first/LoadingScreen.luau:295-338 (also `line` 158-186, `wordmark` 210-255)
- Scenario: review item 7's fix put the require in a pcall and waits for game.Loaded. Everything after that runs unprotected.
  - Example: a Kit.Loading key such as DrawScale is renamed in Kit, while KEY at :64-86 keeps the old name.
  - `centre * draw` in `line()` (:159) then errors on nil, as does `LoadingRules.fit` (:232).
  - `run()` throws, and `gui:Destroy()` at :338 is never reached.
  - The black Frame stays over the whole screen at DisplayOrder 7 (:306), above every HUD, for every player, for the session.

  The header promises "without them ... the screen goes at once, with a warning", and the brief says this screen must always dismiss.
- Evidence: studio/first/LoadingScreen.luau:305, 306, 315, 334, 338
  ```
  	local fade = TweenInfo.new(src.kit(KEY.FadeTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
  	gui.DisplayOrder = src.kit(KEY.DisplayOrder)
  	local lines, connections = wordmark(src, gui, glass)
  	last.Completed:Wait()
  	gui:Destroy()
  ```
- Fix direction: run everything after firstFrame under xpcall, and on error warn and destroy the gui. Optionally add a watchdog, task.delay(MaxWait + FadeTime), that destroys it whatever state the script is in.
- Related: review 2026-11-01-hud-player finding 7 (fixed for the require only)
- Verification: CONFIRMED by an independent re-read. Severity lowered: the guard is missing, but no normal-play error path was found; the trigger is a developer regression (a Kit key renamed against the literal KEY table) that the first Play run would show.

### F6-09  A failed settings save is never retried: nothing re-arms the timer, and the leave save tries once
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/player/Settings.server.luau:81-94, 105-109, 188-189; studio/player/client/SettingsRules.luau:260-262
- Scenario: the delayed save fails, say on a DataStore hiccup. `saveFailed` only sets `dirty` again, and no timer is armed. The next attempt is the leave save, a single UpdateAsync with no retry, which F6-06 can also cut off. So one failure mid-session plus one at leave loses every change of the session.

  The header says "a failed save stays unsaved for the next", but only a further change schedules that next save. The rules ask for a pcall with a bounded retry. DalbitShared.StoreRetry exists for exactly this ("the rule the settings' and the profile's loads keep by hand"), but nobody uses it.
- Evidence: studio/player/Settings.server.luau:90-93
  ```
  	if not ok then
  		SettingsRules.saveFailed(s.schedule)
  		warn(WARN .. "settings of " .. player.Name .. " not saved: " .. tostring(err))
  	end
  ```
- Fix direction: after a failure, schedule another save with a bounded backoff, and use StoreRetry with tries > 1 for the leave and shutdown saves.
- Related: F6-06; rules.md "Yields and external calls"; DalbitShared/StoreRetry.luau header

### F6-10  The Mixer reads the Settings Configuration by literal names the names table doesn't carry
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/player/client/Mixer.client.luau:48-55
- Scenario: review 1 item 8's fix moved Settings.client onto SettingsNames.Attr. The Mixer still reads the same Configuration through literal names: cfg("Prefix"), "MusicGroup", "CharacterGroup", "DefaultGroup", "MusicTag" and "LegacyGroup". They go through a wrapper the gate's literal count can't see. If one of these keys is renamed, the read silently returns nil:
  - a nil MusicTag makes `HasTag(p, nil)` throw inside classify;
  - a nil group name files sources under a nil group that no slider sets.
- Evidence: studio/player/client/Mixer.client.luau:48-52
  ```
  local PREFIX: string = cfg("Prefix")
  local MAP = table.freeze({
  	MusicGroup = cfg("MusicGroup"),
  	CharacterGroup = cfg("CharacterGroup"),
  	DefaultGroup = cfg("DefaultGroup"),
  ```
- Fix direction: add these keys to SettingsNames.Attr (edge.luau already checks each Attr name against Kit.Settings.Client), read them through it, and warn on nil.
- Related: review 2026-11-01-hud-player item 8; b3.md open item "SettingsRules.fromConfig still reads Configuration keys as literals"

### F6-11  Header contracts out of date: the edge column's discs, HudLines' strip, EdgeDisc's look source
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/player/client/EdgeSlot.luau:2-5; HudLines.luau:108; studio/player/Settings.server.luau:15; EdgeDisc.luau:116-118, 268
- Scenario:
  - EdgeSlot's header names six disc clients. Kit.luau:11400 appends Away (the away timer's copy, placed by AwayTimer.luau) to EdgeButtons and EdgePresence, so the column holds seven. README section 29 also says "all six".
  - HudLines' comment still credits "a clipping CanvasGroup" for the strip's glow, but the root is a plain Frame.
  - EdgeDisc reads its fade time from Kit.Settings.Client.FadeTime through the whole Kit module. hud-components.md says every look value comes from Kit.Display through HudLook.
- Evidence: EdgeSlot.luau:2-4 and HudLines.luau:108
  ```
  -- Where a disc stands among the screen's right-edge discs (Kit.Display.EdgeButtons, README section 29), shared by every
  -- disc's client (the settings gear, Settings; the STAFF disc, SkyPanel; the dance disc, DanceHud; the emote disc,
  -- EmoteWheel; the MOON disc, MoonHud; the photo disc, PhotoCamera) and driven by the offline tests
  	glow.Position = UDim2.new(0, 0, 1, -2 * hair) -- just above the line, inside root (a clipping CanvasGroup keeps it)
  ```
- Fix direction: update the four headers and README section 29. Publish the HUD fade time in Kit.Display and read it through HudLook.
- Related: review 2026-11-01-hud-player (noted the HudLines comment in passing)
- Correction: a bullet calling Settings.server's "RunContext Legacy" header wrong was removed; studio/player/Settings.meta.json sets "RunContext": "Legacy", so that header is correct (the review's shared brief had stated the RunContext mapping wrongly).

### F6-12  `any` on the shared helpers' public API leaves callers unchecked
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/player/client/HudText.luau:284, 293; EdgeSlot.luau:51, 61, 83; MixerGraph.luau:43-51, 78
- Scenario: HudText.new returns `any`, so `local b: TextButton = HudText.new("TextLabel", ...)` type-checks, as does any typo on a property of its result. EdgeSlot takes `player: any`. The rules allow `any` only where a value really is dynamic.
- Evidence: HudText.luau:284 and EdgeSlot.luau:51
  ```
  function HudText.new(class: string, parent: Instance?, opts: Options?): any
  function EdgeSlot.shown(player: any, spec: string): { [string]: boolean }
  ```
- Fix direction: give HudText.new a typed overload or wrapper per class, give EdgeSlot a small attribute-shape type, and make MixerGraph generic over its instance type.
- Related: rules.md "Types"

### F6-13  An Emote start dropped by ReportGap is never re-sent, so the server's stow state stays wrong for that emote
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Confirmed
- Where: Emotes.server.luau:329-335; studio/player/client/EmoteWheel.client.luau:458-463
- Scenario:
  - The player picks WAVE, presses it again to stop it (nil is reported), then picks TOAST within 0.25 s of WAVE's start.
  - The server drops the TOAST start (one server-wide warning). The client only reports a changed key, so it never re-sends, and food stays out for the whole TOAST.
- Evidence: Emotes.server.luau:330-334: `	if not ThrowRules.allow(lastEmote[player], now, E.ReportGap) then` / `		warnOnce("an Emote start within ...")` / `		return` / `	end` / `	lastEmote[player] = now`
- Fix direction: coalesce state reports: keep the latest one and apply it when the gap ends, rather than dropping it.
- Related: F6-01

### F6-14  `local session: any` and `any`-typed seams switch off strict checking across the dance session
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - Emotes.server.luau:203
  - studio/player/client/DancePlay.luau:76 and :213 (`tempo: any`)
  - EmoteList.luau:32 and :71 (`emotes: any`, `catalogue: any`)
- Scenario: every session call in Emotes.server goes unchecked, although DanceSession exports a `Session` type. The gate counts only `:: any` casts, so this passes it.
- Evidence: Emotes.server.luau:203: `local session: any -- DanceSession's Session, made below once its effects are defined`
- Fix direction: declare `local session: DanceSession.Session` (a typed forward declaration). Type `tempo` by the P5 typeof pattern.
- Related: none

### F6-15  Other owners' names and Roblox property names written as literals
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where:
  - Emotes.server.luau:76: "ClubDance" and "ClubThrowNames" are typed here because ClubNames.Module lacks them.
  - Emotes.server.luau:462 and :472: `IsA("ModuleScript")`, beside the MODULE_SCRIPT constant at :78.
  - Emotes.server.luau:72 and :351: direct static-path runtime requires, which rules.md P5 says not to use.
  - Sprint.client.luau:137-138, :196-197, :224: GetPropertyChangedSignal("WalkSpeed" / "HipHeight" / "AbsolutePosition" / "AbsoluteSize").
  - SeatPoseNames.luau:48-51: `Others.Kit = "Kit"`, read only by a test.
- Scenario: a club rename of ClubDance or ClubThrowNames silently drops the glowsticks and throws (one warnOnce). The club owner has no names entry that shows this dependency.
- Evidence: Emotes.server.luau:76-78: `local CLUB_DANCE, CLUB_THROW_NAMES = "ClubDance", "ClubThrowNames"` / `-- the class the club's modules are ...` / `local MODULE_SCRIPT = "ModuleScript"`
- Fix direction: ask the club's owner to add both names to ClubNames.Module. Use MODULE_SCRIPT, the P5 WaitForChild form, and a Prop table in SprintNames. Drop SeatPoseNames.Others.
- Related: F6-17

### F6-16  HousePrompts runs a callback on every instance that enters the Workspace, for the whole session
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed (the callback); Likely (the volume, under StreamingEnabled)
- Where: studio/player/client/HousePrompts.client.luau:426 and :437-439
- Scenario: `consider` runs a Lua call and an IsA for every part, limb and decal that streams in or is cloned: thousands a second in a streaming burst, to find a few hundred prompts. Start also sweeps the whole Workspace with GetDescendants.
- Evidence:
  - :426: `scriptScope:add(Workspace.DescendantAdded:Connect(consider))`
  - :437: `for _, inst in Workspace:GetDescendants() do`
- Fix direction: adopt unmarked prompts on PromptShown, or tag prompts and use CollectionService.
- Related: none

### F6-17  The names tables re-export names nobody reads, and their headers name the wrong users
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - SprintNames.luau:2-3 and :25-39. The header says "Sprint.server, Sprint.client: every string the two scripts use", but Sprint.server.luau:20 requires PlayerNames, and Sprint.client.luau:36 uses PlayerNames.Roblox.
  - EmoteNames.luau:84-90 (Character is never read) and :58-60 (WheelHeight is a test-only name in the runtime table).
  - SeatPoseNames.luau:10-12 and :48-51 (Others is never read by the pose player).
- Scenario: a maintainer renames something through SprintNames.Config or EmoteNames.Character, and nothing changes.
- Evidence: Sprint.server.luau:18-20: `local BOOT = table.freeze({ Folder = "DalbitPlayer", Names = "PlayerNames" })` / `local folder = ReplicatedStorage:WaitForChild(BOOT.Folder)` / `local NAMES = require(folder:WaitForChild(BOOT.Names)) :: PlayerNamesT`
- Fix direction: drop the unread re-exports, or route the scripts through them, and correct the headers.
- Related: F6-15

### F6-18  The gift toast keeps the giver's name as typed, against brief 36 answer 26, and README §30 is stale
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/player/client/MoonToast.luau:81-86; studio/Workspace.README.lua:5876-5877, 6005-6006
- Scenario: answer 26 says names in GIFT TO and GIFT FROM show in capitals. GIFT TO and the OWNED tag comply (`nameKeep = nil`, MoonLook.luau:379). The toast "GIFT FROM minji" keeps the typed case. README §30 still says typed for both GIFT TO and the toast.
- Evidence:
  ```
  MoonToast.luau:85  		keep = HudText.Keep.Typed,
  ```
- Fix direction: drop the Typed keep from the toast pill, and fix README §30 and MoonToast's header.
- Related: docs/prompts/36-hud-pass.md answer 26.

### F6-19  The tipsy scripts re-declare shared names as literals; the review fix reached only TipsyIndicator
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: TipsyTracker.server.luau:28-37; TipsyClient.luau:31-34; TipsyFx.client.luau:30-35; TipsyLook.luau:17; TipsyWalk.client.luau:17-23, 134-135
- Scenario: hud-player review item 8 (TipsyIndicator's `Kit = "Kit"`) was fixed, but only in TipsyIndicator.
  - Five sibling files still keep their own copies of "DalbitShared", "Kit", "DalbitPlayer", "Humanoid", "Animator", "PlayerGui" and "rbxassetid://".
  - TipsyWalk also uses `GetPropertyChangedSignal("WalkSpeed")` and `("HipHeight")` with inline literals.
  - A rename in PlayerNames or PlaceNames silently misses all of these: the WaitForChild calls hang with no timeout.
- Evidence: `TipsyWalk.client.luau:134-135`
  ```
  	characterConnections[#characterConnections + 1] = humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(update)
  	characterConnections[#characterConnections + 1] = humanoid:GetPropertyChangedSignal("HipHeight"):Connect(update)
  ```
- Fix direction: Use PlayerNames (Shared, Roblox) and PlaceNames, as TipsyIndicator, TipsyMuffle and Updraft.client do.
- Related: hud-player review item 8.

### F6-20  UpdraftRules takes Kit.Updraft and the plans as `{ [string]: any }`, so the updraft's whole tuning is untyped
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: UpdraftRules.luau:24-25 (every `K.`/`plan.`/`sky.` read, for example 171-176, 394-407, 486-521); Updraft.client.luau:161-197
- Scenario: The type checker and the gate can't see a renamed Kit or plan key.
  - On the client, `zoneOf` would then throw inside the unprotected Heartbeat every frame: the output spams and the carry is dead.
  - Only the server's scan is wrapped in xpcall.
  - This is `:: any` in a form the gate doesn't count.
- Evidence: `UpdraftRules.luau:24-25`
  ```
  export type Tuning = { [string]: any }
  export type PlanData = { [string]: any }
  ```
- Fix direction: Type `Tuning` as `typeof(Kit.Updraft)` or as an explicit record of the keys used, and type the plan inputs as records of the fields read.
- Related: none.

### F6-21  HudText reads Kit.Display by literal attribute names through its own `any` getter, bypassing HudLook, the module that owns those names
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/player/client/HudText.luau:61-63 (the getter), :153 ("TextRoles", "RingRoles", "PlateRoles"), :172 ("Text" .. role), :281 ("Glass"), :305 ("LineHeight"), :334 ("RingWidth"), :342 ("Ring" .. role), :357-358 and :361-362 ("Plate" .. role, "GlassEdge"). The owner: studio/player/client/HudLook.luau:2-4 (header), :31 (HudLook.Name, which lacks TextRoles, RingRoles, PlateRoles, LineHeight and GlassEdge), :148-151 (textLook, the same Text<Role> read, typed).
- Scenario: HudLook's header calls it "the one module that names the Kit.Display attributes the components read" and says a missing value is an error that names it. HudText, which every screen text goes through, already uses HudLook for faces and measure tries. Its roles, ring width, line height and plate looks go through a private getter with 10 quoted names. If Kit.Display renames one of those keys, HudText gets nil and fails without naming the key: string.split(nil) at :148 at load, or a bad property write in every HUD. The gate records HudText at 0 literals because it can't see wrapper calls (F14-01). The hud-player review's item 8 named this pattern in PhotoCamera, Settings and Sprint, and those were fixed. HudText wasn't named, and it still has it.
- Evidence: studio/player/client/HudText.luau:61-62 and :172, then studio/player/client/HudLook.luau:148
  ```
  local function kit(name: string): any
  	return look:GetAttribute(name)
  	return kit("Text" .. role), kit("Text" .. role .. "Transparency")
  function HudLook.textLook(role: string): (Color3, number)
  ```
- Fix direction: add the missing names to HudLook.Name, read them through HudLook.number/color/text, and use HudLook.textLook in roleOf.
- Related: F6-10 and F6-34 (the same getter pattern in Mixer and ProfileState); F2-21 (the Menu family); F14-01; docs/reviews/2026-11-01-hud-player.md item 8
- Source: handoff from scope 14

### F6-22  An Unavailable edge disc drops both Active and Interactable, so a press on it falls through to the world
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely. It depends on the engine: a GuiButton that is neither Interactable nor Active doesn't sink the click.
- Where: studio/player/client/EdgeDisc.luau:335-337 (header :8). Callers: PhotoCamera.client.luau:246 (in a lift car) and Settings.client.luau:281 (until the server's values arrive).
- Scenario: the food review's H2 fix keeps HudChips Active in every state, so a greyed control still sinks its press (HudChips.luau:322, 224-227). EdgeDisc does the opposite.
  - A player in a lift with a drink tool out presses the dimmed PHOTO disc.
  - The click isn't processed by the GUI, so HandClient treats it as a world click.
  - The tool sips (brief 37 answer 17), or the hand reaches for whatever is under the cursor.
  - The gear disc behaves the same way for the first seconds after joining.
- Evidence: studio/player/client/EdgeDisc.luau:335-337 and HudChips.luau:322
  ```
  	local pressable = state ~= State.Unavailable
  	disc.root.Active = pressable
  	disc.root.Interactable = pressable
  	root.Active = true -- it sinks every press in every state (HudChips.state)
  ```
- Fix direction: keep the disc Active when Unavailable and gate the press in its Activated handler, as HudChips does with `pressable`.
- Related: review 2026-11-01-hud-food H2 (fixed for chips; b3.md "b2's H2 (a greyed chip sinks the press)")

### F6-23  Drawn icons overlap translucent strokes at every join, so resting and disabled icons show brighter beads along their curves
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (how overlapping translucent Frames composite)
- Where: studio/player/client/HudIcons.luau:5-6, 104-111, 112-116; EdgeDisc.luau:77 (a resting icon is drawn in the Secondary role)
- Scenario: each segment is drawn len + stroke long with round caps, so consecutive segments overlap by about one stroke. Curves are flattened into many short segments: wave 43, point 32, meat 28, eye, heart and bowl 24 each. Disc icons at rest use Secondary (transparency 0.45) and greyed chips use Disabled (0.8). Where segments overlap, the stroke is about 80% opaque (1 - 0.45²) against 55% elsewhere. So the resting moon, gear and camera discs show a beaded outline instead of the spec's even stroke. At Primary, which is fully opaque, the overlap doesn't show.
- Evidence: studio/player/client/HudIcons.luau:107-110
  ```
  		local len = math.sqrt(dx * dx + dy * dy)
  		local f = piece(root, CHILD.Segment, x, y, len + stroke, stroke, math.deg(math.atan2(dy, dx)))
  		fill(f, colour, transparency)
  		HudLook.corner(f)
  ```
- Fix direction: draw the pieces opaque inside a CanvasGroup per icon (an icon holds no input) and tint through GroupTransparency and GroupColor3, or merge collinear runs.
- Related: none

### F6-24  The muffle's breathing is not in step with the screen sway it is meant to follow
- Severity: Low
- Angle: Spec
- Confidence: Likely (it depends on the two scripts starting in different frames)
- Where: TipsyFx.client.luau:129, 159; TipsyMuffle.luau:150, 196; Mixer.client.luau:40-41, 83
- Scenario: Answer 115 says the muffle "swells and eases slightly in time with the screen edge's sway".
  - TipsyFx times its roll from its own `start = os.clock()`, taken at script load.
  - TipsyMuffle uses a separate `start`, taken when the Mixer calls `start`. The Mixer only gets there after `WaitForChild(Player):WaitForChild(Settings)` and `Groups`.
  - The phase offset is the load-time difference modulo SwayPeriod (6 s). An offset of 1.5 s puts the two a quarter-cycle apart, and 3 s inverts the muffle against the sway.
- Evidence: `TipsyFx.client.luau:129` `local start = os.clock()`; `TipsyMuffle.luau:196` `apply(TipsyMuffleRules.breathe(RULES, hz, TipsyFxRules.swayPhase(RULES, os.clock() - start), reduce), wet)`
- Fix direction: Give both one shared time origin, for example `swayPhase(rules, os.clock())`.
- Related: none.

### F6-25  On touch screens the tipsy indicator follows the dynamic thumbstick's start ring as the finger moves it
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (it depends on DynamicThumbstick moving `ThumbstickStart` to the touch-down point)
- Where: TipsyIndicator.client.luau:185-203, 296-302
- Scenario: Answer 134 and the README put the indicator above the "resting thumbstick ring".
  - The script instead watches `ThumbstickStart.AbsolutePosition` and re-places the indicator on every change.
  - So each time a tipsy touch player puts a thumb down, the indicator jumps to sit above the thumb.
  - Secondary cost: `playerGui.DescendantAdded` runs a `table.find` for every GUI instance any HUD creates.
- Evidence: `TipsyIndicator.client.luau:193-197`
  ```
  		clear = gui.AbsolutePosition.Y + gui.AbsoluteSize.Y - stick.AbsolutePosition.Y
  		if stick ~= watchedStick then
  			unwatchStick()
  			watchedStick = stick
  			table.insert(stickConnections, stick:GetPropertyChangedSignal(NAMES.AbsolutePosition):Connect(place))
  ```
- Fix direction: Measure the thumbstick's container frame, which doesn't move, or sample the ring only while no movement touch is active. Watch `TouchGui`, not the whole PlayerGui.
- Related: hud-player review "What I couldn't check" (the indicator's clearance from the thumbstick).

### F6-26  The tipsy contract says NPCs drink through the tracker, but nothing fires DrinkEvent for an NPC
- Severity: Low
- Angle: Design
- Confidence: Likely
  - Grep found no caller of `Tipsy.event` outside the tests, and no NPC call to `Eat.sip`/`swig`.
  - `EatDrinkWorld.drink` is the only sender.
- Where: TipsyTracker.server.luau:19-20; TipsyLook.luau:7-8; Tipsy.luau:37-38, 166-168
- Scenario: The headers say NPCs "fire the same DrinkEvent" and that "the NPC side calls" TipsyLook.
  - b1 ruled out tipsiness for the NPC walk slowdown partly on that basis ("levels decay").
  - In fact no NPC's TipsyLevel is ever written, so the NPC wobbly walk and NPC cheeks are inert.
  - `Tipsy.event` is dead code outside the tests.
- Evidence: `TipsyTracker.server.luau:19-20`
  ```
  -- skipped with a warning at most every Kit.Food.Tipsy.WarnGap seconds. NPCs fire the same DrinkEvent with their model;
  -- the wobbly walk is each walker's own (TipsyWalk for the local player, the NPC side for NPCs).
  ```
- Fix direction: Either wire the NPC routine (C5 E3/E4) to fire `Drink`, or correct the headers and the C5 doc.
- Related: 6b3-c5-tipsy.md "NPCs (E, 6b3-E)"; b1.md:173.

### F6-27  TipsyWalk's per-character watch yields on WaitForChild with no timeout, and a quick respawn can interleave two watches
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Likely
- Where: TipsyWalk.client.luau:66-69, 119-136, 140-142
- Scenario: `watch` runs `unwatch()` first, then waits for the Humanoid and Animator with no timeout.
  - A reset while it waits parks that thread forever on a destroyed model.
  - If the older wait resolves after the newer character's watch, it appends its connections to the shared list and overwrites `stopTrack`. The new character's track is then never stopped by `unwatch`.
- Evidence: `TipsyWalk.client.luau:66-69`
  ```
  local function watch(character: Model)
  	unwatch()
  	local humanoid = character:WaitForChild(NAMES.Humanoid) :: Humanoid
  	local animator = humanoid:WaitForChild(NAMES.Animator) :: Animator
  ```
- Fix direction: Use a timeout, then check `character == player.Character` before connecting, or keep a generation token.
- Related: none.

### F6-28  A dance started while the club's music player isn't on the client never follows a track change
- Severity: Low
- Angle: Correctness
- Confidence: Likely. The one-time capture is confirmed. How often `env.music()` is nil when a dance starts depends on streaming.
- Where: studio/player/client/DancePlay.luau:346-356 (follow reads `env.music()` once); :334-339 (clubChanged re-applies the speed only, with place=false); :296-305 (the lock re-reads the music but steers only while hyped)
- Scenario: a player starts a dance where the ECLIPSE AudioPlayer isn't on their client: on the street, or before the rig has streamed in after joining. A solo dance keeps playing while the player walks (only sitting, death and a pair's jump stop it), so they dance into ECLIPSE. Entering fires clubChanged, which sets the current track's speed. On a normal night the next track changes the tempo, but follow attached no Track/TrackStart listener because `audio` was nil, and the lock only steers while hyped. The dance keeps the old track's speed, off the beat, until the player or random mode picks again.
- Evidence: studio/player/client/DancePlay.luau:336-337, then :346-348
  ```
  			env.clubChanged:Connect(function()
  				apply(track, name, false, sync)
  		local audio = env.music()
  		if audio ~= nil then
  			for _, attribute in { names.Track, names.TrackStart } do
  ```
- Fix direction: re-resolve the music player on clubChanged and at each lock tick. Re-place the dance when the track key it last applied differs from the one playing.
- Related: F7-24 (bpm on the same path)
- Source: handoff from scope 7c

### F6-29  A stored record of another version decodes to defaults that may be saved over it
- Severity: Low
- Angle: Error handling and observability
- Confidence: Speculative. It only matters if two store versions ever coexist: a rolling update, a rollback, or a future v = 2.
- Where: studio/player/client/SettingsRules.luau:133-144; studio/player/Settings.server.luau:137-139
- Scenario: when `stored.v ~= Version`, decode returns all defaults, and the server still sets canSave = true. The first change then writes v = 1 defaults over the newer record, with no warning that the format was unknown.
- Evidence: SettingsRules.luau:133-135 and Settings.server.luau:138-139
  ```
  function SettingsRules.decode(r: Rules, stored: any, version: number): { [string]: any }
  	local values = table.clone(r.defaults)
  	if type(stored) == "table" and stored.v == version then
  		s.values = SettingsRules.decode(rules, stored, S.Version)
  		s.canSave = true
  ```
- Fix direction: treat an unknown non-nil format like a failed load (warn, use the defaults, canSave = false).
- Related: none

### F6-30  HudText.width measures from scratch on every call: a new Instance and a TextService call per word, in render paths
- Severity: Low
- Angle: Efficiency
- Confidence: Speculative (how long GetTextBoundsAsync yields when the font is already loaded)
- Where: studio/player/client/HudText.luau:369-394. Callers: MenuRows.luau:144 (each card name, every MENU render), MenuPanel.client.luau:271, HousePrompts.client.luau:190-200 (every PromptShown), PartyHud.client.luau:351.
- Scenario: the same strings are measured again on every render. Each call allocates a GetTextBoundsParams and can yield mid-draw. A text that falls back to the estimate warns once, but is retried MeasureTries times on every later call.
- Evidence: studio/player/client/HudText.luau:375-381
  ```
  	local bounds = Instance.new("GetTextBoundsParams")
  	bounds.Font = font
  	bounds.Size = px
  	bounds.Text = shown
  		local ok, result = pcall(TextService.GetTextBoundsAsync, TextService, bounds)
  ```
- Fix direction: memoise measured widths by (text, size, face) inside HudText.width.
- Related: review 2026-11-01-hud-food L4 (the throw is fixed)

### F6-31  A slider drag whose mouse release is missed keeps following the mouse
- Severity: Low
- Angle: Correctness
- Confidence: Speculative (whether InputEnded can miss a MouseButton1 release, for example on focus loss mid-drag)
- Where: studio/player/client/HudInputs.luau:288-302, 319-328
- Scenario: while `dragging` holds a MouseButton1 input, every MouseMovement moves the slider, with no check that the button is still down. If the release never arrives, the MUSIC slider follows the cursor and Settings sends a new volume to the server on each step. The drag ends only at the next click anywhere.
- Evidence: studio/player/client/HudInputs.luau:293-297
  ```
  		if
  			input == held
  			or (
  				held.UserInputType == Enum.UserInputType.MouseButton1
  				and input.UserInputType == Enum.UserInputType.MouseMovement
  ```
- Fix direction: stop the drag when `IsMouseButtonPressed(MouseButton1)` is false, and on WindowFocusReleased.
- Related: none

### F6-32  The tipsy muffle's chain tables are weak-keyed by Instances with a misleading comment; the chains survive only because MixerGraph holds their Wires strongly
- Severity: Low (reviewer said High; the High claim was refuted on verification)
- Angle: Design
- Confidence: Speculative (only the 'second chain in front of an output' corner remains unproven)
  - It depends on Roblox collecting an Instance's Lua wrapper while the Instance still exists.
  - This codebase has already hit that: `docs/builders/b3.md:71-72`, 719edb3f, HousePrompts "a weak Instance table lost entries".
- Where: studio/player/client/TipsyMuffle.luau:144-145, 161-163, 176; studio/player/client/TipsyMuffleChains.luau:58-59, 61-75, 78-84
- Scenario: The Mixer starts the muffle at join, while the player is sober. Each AudioDeviceOutput gets a bypassed filter and echo chain, and the chain's filter becomes a key in `chainsShown`.
  - `chainsShown` is the only list `apply()` updates.
  - Nothing holds the filter's wrapper strongly:
    - `chainsShown` is weak-keyed;
    - `TipsyMuffleChains.inputs` holds the filter only as a value under a weak output key, and nothing holds the output's wrapper (ThunderSound keeps only its players and filter; the listener's output belongs to the engine);
    - `roles` is weak-keyed too.
  - After a GC cycle the entry goes, and no frame touches that chain again.
  - A player who drinks later gets no muffle or echo on anything that goes through the audio API: emitters, music, walla and voice chat (answers 105-107, 113). Only the legacy SoundGroup's EQ still works.
  - If the entry goes while the player is muffled, the filter stays at its last cutoff (800 Hz at SPINNING, `Bypass = false`). The game then sounds as if through a wall for the rest of the session, sober or not.
  - Speculative: losing `roles`/`inputs` could also build a second chain in front of an output when a later Wire into it is wrapped, or point a chain into itself.
- Evidence: `studio/player/client/TipsyMuffle.luau:144-145`
  ```
  	local chainsShown: { [AudioFilter]: AudioEcho } = {}
  	setmetatable(chainsShown, WEAK) -- a chain goes with its output
  ```
  `studio/player/client/TipsyMuffleChains.luau:58-59`
  ```
  	local roles = setmetatable({} :: { [I]: string }, WEAK) -- a chain's instance -> its ROLE
  	local inputs = setmetatable({} :: { [I]: I }, WEAK) -- an output -> its chain's input
  ```
- Fix direction: Keep the chains in strong tables keyed by output, and drop each entry on the output's `Destroying`/`AncestryChanged`. Mark the chain's instances by name or attribute, as HousePrompts now does. The test's mock-table instances can't catch this.
- Related: b3.md:71-72 (HousePrompts item 0); handoff note on Mixer/MixerGraph.
- Verification: REFUTED as originally stated (High: the muffle stops working or sticks on) by an independent re-read. Mixer.consider runs graph:consider then muffle.wrap (Mixer.client.luau:150-154); the wrap's TargetInstance change re-runs graph:consider, and MixerGraph.index sets targetOf[wire] = filter (MixerGraph.luau:112-127). targetOf's values are strong and its Wire keys are held by the watch closures, so every chain input stays reachable while a Wire feeds it; inputs[output] = filter holds it too. What remains: the comment 'a chain goes with its output' misdescribes what keeps the chain alive, and the module's correctness depends on another module's table.

### F6-33  A new Animation per emote play, and a gamepad state table per photo frame
- Severity: Nit
- Angle: Efficiency
- Confidence: Confirmed
- Where:
  - EmoteWheel.client.luau:500-505 and :524-529: trackOf calls animationOf first, so every custom-emote press makes an `Instance.new("Animation")`, even when the track is cached.
  - PhotoCamera.client.luau:581-591: GetGamepadState is called every frame while a gamepad is connected, plus three attribute reads.
- Evidence: EmoteWheel.client.luau:524-529: `local function trackOf(...)` / `	local animation = animationOf(slice, character)` / … / `	local loaded: AnimationTrack? = tracks[animation.AnimationId]`
- Fix direction: key the cache by slice id before making an Animation. Read Thumbstick2 from InputChanged, and cache the config values at enter.
- Related: none

### F6-34  The MOON client repeats protocol names as literals beside their tables
- Severity: Nit
- Angle: Brittleness
- Confidence: Confirmed
- Where: MoonAlbumTab.luau:65 (`HOLD_ACTION = "Hold"` beside `MoonRules.Request.Hold`); ProfileState.luau:108, 117, 122 (`cfg("State")` and `cfg("Folder")`, where MoonHud uses V.State/V.Folder); MoonHud.client.luau:66; MoonToast.luau:120
- Scenario: a rename reaches MoonHud but not these sites, so HOLD or ProfileState breaks.
- Evidence:
  ```
  MoonAlbumTab.luau:65  local HOLD_ACTION = "Hold" -- the profile server's Request action (Kit.Profile.Client.Request's contract)
  ```
- Fix direction: use `MoonRules.Request.Hold`, and read ProfileState's names through V.
- Related: F3-10.

### F6-35  Updraft.client's header calls it a LocalScript; it is a Script with RunContext Client
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/player/client/Updraft.client.luau:24 (and studio/player/client/Updraft.meta.json, which sets "RunContext": "Client")
- Scenario: The header names the wrong instance class. With `emitLegacyScripts: false` and the meta file's RunContext Client, Rojo emits a Script that runs on the client from ReplicatedStorage, not a LocalScript (a LocalScript would not run there). A maintainer moving or re-creating it by the header would make one that never runs.
- Evidence: `studio/player/client/Updraft.client.luau:24` `-- LocalScript (RunContext Client) at ReplicatedStorage.DalbitPlayer.Updraft. Mirror of`
- Fix direction: Say "Script (RunContext Client)", matching TipsyFx and TipsyWalk.
- Related: none.
- Correction: the original finding also flagged TipsyTracker.server.luau:23 and Updraft.server.luau:22 for "RunContext Legacy"; those headers are correct (their .meta.json files set "RunContext": "Legacy"), and the review's shared brief had stated the mapping wrongly. Narrowed to the client header.

## Coverage

### Scope 6a


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/player/client/HudText.luau | 396 | full | text helper; width() retry/estimate checked (review 1 item 10 fixed) |
| studio/player/client/HudChips.luau | 494 | full | Unavailable chip sinks press (food review H2 fix present) |
| studio/player/client/HudTracks.luau | 534 | full | items() keeps rows by key (review 1 item 2 fixed); repress (STAFF review 1 fixed) |
| studio/player/client/EdgeSlot.luau | 194 | full | place/index/rows/gap, presence, panel (one-open rule) traced |
| studio/player/client/EdgeBox.luau | 80 | full | publish/read; deferred-signal ordering reasoned |
| studio/player/client/EdgeDisc.luau | 370 | full | look/hover/motion/level/reduce traced |
| studio/player/client/EdgeDiscRules.luau | 91 | full | pure |
| studio/player/client/HudInputs.luau | 556 | full | stepper/switch/slider/field; drag lifetime |
| studio/player/client/HudLayout.luau | 256 | full | pure (DalbitPlayer's; not the DalbitShared one) |
| studio/player/client/HudLook.luau | 192 | full | |
| studio/player/client/HudLines.luau | 118 | full | |
| studio/player/client/HudIcons.luau | 208 | full | |
| studio/player/client/HudIconShapes.luau | 858 | skimmed | generated shape data: read header, name table, tail; counted segments per glyph (awk) |
| studio/player/client/HudNames.luau | 69 | full | |
| studio/player/client/PlayerNames.luau | 118 | full | |
| studio/player/client/Settings.client.luau | 369 | full | |
| studio/player/client/SettingsRules.luau | 321 | full | |
| studio/player/client/SettingsNames.luau | 86 | full | |
| studio/player/client/Mixer.client.luau | 226 | full | |
| studio/player/client/MixerGraph.luau | 237 | full | weak tables traced |
| studio/player/Settings.server.luau | 215 | full | DataStore load/save/leave/BindToClose traced |
| studio/first/LoadingRules.luau | 122 | full | |
| studio/first/LoadingScreen.luau | 339 | full | dismissal paths traced |

##### Other files read for context
- studio/first/Loading.model.json; studio/display/Display.server.luau (publish order)
- studio/player/Sprint.server.luau (Config/Settings/Groups publish, grep only)
- studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:160-180, 390-415 (grep), 890-905 (inflight/BindToClose pattern)
- studio/services/ReplicatedStorage/DalbitShared/StoreRetry.luau (header, attempt), DalbitShared/HudLayout.luau (header, scale)
- studio/player/client/TipsyMuffle.luau:40-140 (wrap, weak tables; not reviewed: scope 6d)
- studio/sound/client/Footsteps.client.luau:85-110, studio/context/TaxiMotion.client.luau:83-104, Kit.Audio.wire call sites (grep) — to see which chains are AudioPlayer -> emitter direct
- studio/club/client/DanceHudLook.luau:145-170, DanceHud.client.luau:265-335 (HudChips/EdgeSlot callers)
- studio/sky/client/PanelVisit.luau:55-120, PanelLayout.luau:188-225 (HudTracks callers)
- studio/services/ReplicatedStorage/DalbitFood/AwayTimer.luau:140-185 (EdgeSlot caller)
- Callers of HudChips.state/fill, HudInputs.*, HudTracks.items, HudText.width, EdgeSlot.panel/watch, EdgeBox.publish (grep)
- studio/build/Kit.luau: Display edge block 210-260, EdgePresence 5740-5770, Settings 8130-8240, Loading 9800-9852, EdgeButtons/Away extension 11392-11412, Food.Place 10858-10872
- tests (names only, to learn intent): player/tests/{settings,edge,edge_disc,edge_box,hud_layout}.luau, first/tests/loading_rules.luau

##### Known items / spec read
- CLAUDE.md "For everyone", "Architecture map"; docs/ops/rules.md "Values have one home", "Code quality", "Architecture patterns", "Play and players", "Screen UI"
- docs/DIRECTOR-HANDOFF.md (all); docs/builders/b3.md (all)
- docs/reviews/2026-11-01-hud-player.md (all, with answers); hud-food.md (H2, L4, answers); hud-club-lifts-npc.md (L1, L2, verified list, answers); staff-panel.md (findings 1-2, rebuild note, answers)
- README (studio/Workspace.README.lua) §29 PLAYER SETTINGS in full (5636-5787); §15 "House UI kit" paragraph (3343-3385) and the loading-screen paragraph (grep)
- docs/prompts/36-hud-pass.md answers 1-27 and panels; docs/detail-notes/36/hud-components.md (all)
- DECISIONS b28-3 (SeatClient weak table), grep for "weak" across docs

##### Not done
- No engine checks possible (read-only): the weak-table GC behaviour, Interactable/Active input sinking, GuiObject InputEnded off-control, script start order vs game.Loaded are reasoned from docs and the repo's own past bugs, marked Likely/Speculative where they matter.

### Scope 6b


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/player/Emotes.server.luau | 607 | full | every remote handler traced into DanceSession, EmoteFood, ClubStickTool, ClubDance.sticks, ToolServer/ToolHold stowFood |
| studio/player/EmoteList.luau | 110 | full | |
| studio/player/EmoteFood.luau | 76 | full | |
| studio/player/ThrowRules.luau | 54 | full | |
| studio/player/ThrowConfig.luau | 18 | full | |
| studio/player/DanceSession.luau | 209 | full | |
| studio/player/PhotoMode.server.luau | 33 | full | |
| studio/player/Sprint.server.luau | 52 | full | |
| studio/player/client/EmoteWheel.client.luau | 905 | full | near the split rule: known (DIRECTOR-HANDOFF, b3.md), not re-reported |
| studio/player/client/Wheel.luau | 97 | full | |
| studio/player/client/EmoteNames.luau | 111 | full | |
| studio/player/client/EmotePages.luau | 66 | full | |
| studio/player/client/DancePlay.luau | 397 | full | |
| studio/player/client/DanceClient.luau | 224 | full | |
| studio/player/client/SeatPosePlayer.luau | 224 | full | |
| studio/player/client/SeatPoseRules.luau | 77 | full | |
| studio/player/client/SeatPoseNames.luau | 56 | full | |
| studio/player/client/SeatPoses.luau | 52 | full | data (ids, labels) |
| studio/player/client/PhotoCamera.client.luau | 851 | full | |
| studio/player/client/PhotoRules.luau | 282 | full | |
| studio/player/client/PhotoNames.luau | 128 | full | names table; Attr list skimmed against cfg() uses |
| studio/player/client/PhotoHold.luau | 78 | full | |
| studio/player/client/Sprint.client.luau | 255 | full | |
| studio/player/client/SprintNames.luau | 54 | full | |
| studio/player/client/SprintRules.luau | 42 | full | |
| studio/player/client/HousePrompts.client.luau | 439 | full | |
| studio/player/client/HousePromptRules.luau | 177 | full | |

All 27 files read in full (5,674 lines).

##### Other files read for context
- studio/club/ClubStickTool.luau (header, set/give/changed: no limiter of its own), studio/club/ClubDance.luau:169-194
  (ClubDance.sticks makes and destroys stick parts), studio/club/client/ClubNames.luau (Module table).
- studio/club/client/DanceHudDance.luau:180-300, 320-460 (the client side of Playing/Start/Solo/Stop, the own-prompt
  hide, which dances are reported).
- studio/services/ServerScriptService/DalbitFood/ToolServer.luau:300-306, ToolHold.luau:60-230, EatWorld.luau:110-140
  (the StowFood reaction and the held attributes the poses read).
- studio/lifts/client/LiftHud.luau:570-590, studio/lifts/Lifts.luau:770-780, studio/npc/client/PartyHud.client.luau:195-215,
  studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau:135-150, studio/player/client/TipsyFx.client.luau:95-125,
  studio/sky/client/SkyPanel.client.luau:190 (who toggles a PlayerGui gui's Enabled, against PhotoHold's rules).
- studio/npc/client/SeatClient.client.luau:1-30 (brief 28's sit-prompt hide, against HousePrompts).
- studio/player/client/EdgeSlot.luau:83-130 (panel semantics: B or P closes the other), HudText.luau:369-394 (width).
- studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:215-250 (title billboard, in the world).
- studio/build/Kit.luau: Kit.Player 565-577, Kit.Emotes 6386-6610, Kit.PhotoMode 7691-7768, Food.Eat held attributes 10913.
- Tests skimmed for intent: studio/player/tests/{dance,wheel,photo,sprint,house_prompts,seat_poses,throw,emote_food,
  dance_client}.luau (test names and the parts that drive DanceSession, PhotoHold and HousePromptRules).

##### Known-items and spec docs read
- CLAUDE.md "For everyone" and "Architecture map"; docs/ops/rules.md (Values have one home, Code quality, Architecture
  patterns, Play and players, Screen UI).
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b3.md (all), docs/reviews/2026-11-01-hud-player.md (all, with answers).
- studio/Workspace.README.lua: section 15 emotes/dances/JUMPSTYLE PAIR (3568-3690), section 28 PHOTO MODE (5552-5635),
  section 29 touch sprint and house prompts (5636-5660, 5740-5786), sprint in section 18 (4436-4456).
- docs/prompts/37-food-tools.md answers 22, 87, 88, 131, 135; docs/prompts/36-hud-pass.md answers 7-17;
  docs/prompts/18-qol.md items 16, 27, 33, 34; docs/prompts/34-area-features.md; docs/detail-notes/b3-features-design.md
  section 1 (seated poses); docs/prompts/28 (via SeatClient's header only).

### Scope 3m

_Scope 3m also contributes to another pass; its coverage list covers both._


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/services/ServerScriptService/DalbitBars/BarModels.luau | 72 | full | |
| studio/services/ServerScriptService/DalbitBars/BarRules.luau | 212 | full | fan/way geometry read, not re-derived numerically |
| studio/services/ServerScriptService/DalbitBars/Bars.server.luau | 410 | full | |
| studio/services/ServerScriptService/DalbitBars/Tower.luau | 110 | full | |
| studio/services/ReplicatedStorage/DalbitBars/TowerClient.client.luau | 23 | full | |
| studio/services/ServerScriptService/DalbitProfile/Displays.server.luau | 209 | full | |
| studio/services/ServerScriptService/DalbitProfile/Profile.server.luau | 904 | full | traced load, save, leave, BindToClose, requests, hooks |
| studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau | 139 | full | |
| studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau | 57 | full | |
| studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau | 26 | full | |
| studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.client.luau | 18 | full | |
| studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau | 591 | full | piece geometry (OPS.*) read, not re-derived |
| studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau | 757 | full | merge/claim/view/equip traced against two-server and failed-load cases |
| studio/player/client/MoonAlbumFace.luau | 132 | full | |
| studio/player/client/MoonAlbumParts.luau | 64 | full | |
| studio/player/client/MoonAlbumTab.luau | 294 | full | |
| studio/player/client/MoonEventsTab.luau | 229 | full | |
| studio/player/client/MoonHud.client.luau | 385 | full | |
| studio/player/client/MoonHudState.luau | 99 | full | |
| studio/player/client/MoonLook.luau | 389 | full | |
| studio/player/client/MoonNames.luau | 85 | full | |
| studio/player/client/MoonOwnedTab.luau | 71 | full | |
| studio/player/client/MoonPanel.luau | 254 | full | |
| studio/player/client/MoonRequests.luau | 66 | full | |
| studio/player/client/MoonRing.luau | 62 | full | |
| studio/player/client/MoonRules.luau | 681 | full | |
| studio/player/client/MoonScroll.luau | 83 | full | |
| studio/player/client/MoonShopTab.luau | 255 | full | |
| studio/player/client/MoonStatsRows.luau | 41 | full | |
| studio/player/client/MoonStatsTab.luau | 40 | full | |
| studio/player/client/MoonToast.luau | 151 | full | |
| studio/player/client/MoonToastRules.luau | 114 | full | |
| studio/player/client/ProfileState.luau | 128 | full | |
| studio/player/client/EventsRules.luau | 83 | full | |
| studio/player/Moon.server.luau | 34 | full | |
| studio/player/Events.server.luau | 34 | full | |

All 36 scope files read in full.

##### Other files read for context
- `studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau` (test names; lines 330-378 merge cases in full);
  `DalbitBars/tests/*.luau` (test names).
- `studio/build/Kit.luau`: Kit.Profile (8236-8500), Kit.MoonPanel (9925-10040), Kit.Atmosphere.Staff (1374-1390),
  Kit.Bars.Tower (13095-13140), Kit.Bars.Places (13055-13075), Kit.world/clubBox/umbraBox (10-30, 980-1000),
  Kit.folder/Kit.chunk (5189-5210), Kit.Settings ChangeGap (8167).
- `studio/sky/SkyStaff.luau` (full, who gets the staff attribute), `studio/sky/Sky.server.luau` 495-515.
- `studio/services/ServerScriptService/DalbitFood/MealMoon.luau` (full), FoodMeals.luau (MealComplete firing, grep),
  `ReplicatedStorage/DalbitFood/FoodModels.luau` 120-177 (footprint), `ServerScriptService/DalbitFood/FoodRules.luau`
  606-613 (footprintOf), `ServerScriptService/DalbitCeleb/CelebHeld.luau` 1-40.
- `studio/build/Build/init.luau` 3975-4010 (VIP booth TowerAt), 4330-4475 (zones, placeSeats), 5503-5516.
- `studio/services/ReplicatedStorage/DalbitShared/StoreRetry.luau` (full), `studio/player/client/HudText.luau` header.
- `studio/gates/clearances.luau`, `joints.luau`, `locks.luau` (root names only).

##### Known items and spec read
- `CLAUDE.md` (For everyone, Architecture map); `docs/ops/rules.md` (Values have one home, Code quality, Architecture
  patterns); `docs/DIRECTOR-HANDOFF.md` (all); `docs/builders/b2.md`, `docs/builders/b3.md` (all);
  `docs/reviews/2026-11-01-hud-player.md` (all; MOON out of its scope), `docs/reviews/2026-11-01-hud-food.md` (all: its
  MOON items H2 and L1 checked, both fixed on this commit).
- `studio/Workspace.README.lua` section 30 MOON PANEL (5787-6015), section 2/3 excerpts (60-116), section 18 head.
- `docs/prompts/25-6c-progression-and-roles.md` (all, item 9 and answer 3); `docs/prompts/36-hud-pass.md` (MOON answers
  10, 17, 21, 26, 27; panel list); `docs/detail-notes/6c-design.md` decisions 17-25.

### Scope 6d


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/player/TipsyTracker.server.luau | 374 | full | the one server writer of TipsyLevel/TipsyShots/TipsyDropAt; hiccups, chaser |
| studio/player/Updraft.server.luau | 230 | full | publish, scan, net set-down, GustRequest handler |
| studio/player/client/Tipsy.luau | 304 | full | pure level machine; decay traced by hand against Kit values |
| studio/player/client/TipsyClient.luau | 152 | full | |
| studio/player/client/TipsyFx.client.luau | 248 | full | camera sway/swirl, edge bands |
| studio/player/client/TipsyFxRules.luau | 119 | full | |
| studio/player/client/TipsyIndicator.client.luau | 329 | full | checked against hud-player review item 8/9 (fixed here) |
| studio/player/client/TipsyIndicatorRules.luau | 118 | full | |
| studio/player/client/TipsyLook.luau | 80 | full | |
| studio/player/client/TipsyMuffle.luau | 239 | full | |
| studio/player/client/TipsyMuffleChains.luau | 96 | full | |
| studio/player/client/TipsyMuffleRules.luau | 99 | full | |
| studio/player/client/TipsyMuffleSound.luau | 95 | full | |
| studio/player/client/TipsyWalk.client.luau | 156 | full | |
| studio/player/client/Updraft.client.luau | 373 | full | carry, Direct set-down, gust sound and streaks |
| studio/player/client/UpdraftNames.luau | 36 | full | |
| studio/player/client/UpdraftRules.luau | 588 | full | zones, carry curve, announce; geometry spot-checked against Plan/SkyGardenPlan/DistrictPlan values |

All 17 files read in full. Nothing skipped.

##### Other files read for context (partial unless noted)
- studio/build/Kit.luau: Kit.Food.Tipsy (11600-11830, with its asserts), the earlier Kit.Food.Tipsy.DrinkEvent block (11130-11140),
  Kit.Npc.Anim tipsy ids (8780-8792), Kit.Updraft (13443-13560), Kit.Sound.Muffle.filter (867), tool hold priorities (grep).
- studio/build/Plan.luau (values: PLATE, INT_X, PORTAL_X1, BALUSTRADE_INSET/H, Z_*, LEAN_RAILS, SHAFT, benches/planters/cart);
  studio/context/SkyGardenPlan.luau (Z, CEIL, GUARD, DECK); studio/context/DistrictPlan.luau (GROUND_Z, REACH).
- studio/player/client/Mixer.client.luau (1-40, 76-230: how the muffle is started and fed Wires).
- studio/player/client/MixerGraph.luau (grep: its weak tables).
- studio/player/client/PhotoHold.luau (header: photo mode's hold on ScreenGuis).
- studio/player/client/PhotoCamera.client.luau (grep: Scriptable camera).
- studio/player/client/Sprint.client.luau (grep: the tipsy WalkSpeed).
- studio/player/client/PlayerNames.luau, SettingsNames.luau (names tables, grep/part).
- studio/services/ServerScriptService/DalbitFood/EatDrinkWorld.luau (1-140: the DrinkEvent sender), EatDrinks.luau (255-320 and greps),
  Eat.luau (240-275, greps), EatWorld.luau (now()).
- studio/npc/LifeBodies.luau (55-80, 160-185: NPC tipsy walk), LifeDeps.luau (grep), FoodBus.luau (grep).
- studio/sound/client/ThunderSound.luau (25-70: an AudioDeviceOutput the muffle wraps).
- studio/services/ReplicatedStorage/DalbitFood/Hotbar.client.luau (515-532), HandClient.client.luau (150-172): local UI sounds.
- studio/build/Build/Facade.luau (portalEnd signature: invisible wall removed).
- studio/anim/anims/sets/dining.py (grep: upload names).
- studio/player/tests/: listing and updraft.luau test names (not run).

##### Known-items and spec docs read
- docs/DIRECTOR-HANDOFF.md (all).
- docs/builders/b1.md (tipsy sections: 60-140, 160-260), docs/builders/b3.md (all).
- docs/reviews/2026-11-01-hud-player.md (all, with the user's answers).
- docs/ops/rules.md "Asset names".
- studio/Workspace.README.lua section 32 THE UPDRAFT (6265-6363), tipsy indicator (3387-3402), tipsy muffle / reduce motion (5715-5760),
  drinks (6225-6264), the gust sound (2252-2255), lifts (4730-4800 skimmed).
- docs/prompts/30-updraft-edges.md (all) and DECISIONS b30-1..b30-16.
- docs/prompts/37-food-tools.md answers 105-129, 124-126, 134.
- docs/detail-notes/6b/6b3-c5-tipsy.md (60-90), docs/prompts/31-6b3-hand-eating.md (E1-E4 rows).
