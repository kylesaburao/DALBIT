# Pass 09: Sky, weather, STAFF panel

Reviewed by scope(s): 9a, 9b. Findings marked `Source: handoff` were added by the handoff triage, which re-checked defects one reviewer saw in another reviewer's files.
Findings: Medium 1, Low 19, Nit 2 (total 22).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F9-01 | Medium | UX and HUD | Confirmed | The per-control queue replays toggles and collapses repeated actions: a double-press on a VISIT act starts the visit and sends it home |
| F9-02 | Low | Design | Confirmed | The banner strip and the panel's SHOWING compute the banner's window differently (the hold at full is 7 s, not 8) |
| F9-03 | Low | UX and HUD | Confirmed | BANNER's answer isn't matched to the send it answers: a second SEND before the first answer clears or keeps the wrong text |
| F9-04 | Low | Brittleness | Confirmed | The STAFF panel's build blocks on other systems with untimed WaitForChild, so one missing folder leaves no panel at all |
| F9-05 | Low | Design | Confirmed | Sky.server is now past the 1,000-line split rule, and its rain schedule and request queue have no test seam |
| F9-06 | Low | Design | Confirmed | PanelWidth is dead code whose header still says the panel sizes from it |
| F9-07 | Low | Spec | Confirmed | The event-night banner, Kit's own text, is drawn in mixed case as if staff typed it |
| F9-08 | Low | Efficiency | Confirmed | SkyCycle rebuilds the interior-zone list every frame, even on frames where it applies nothing |
| F9-09 | Low | Efficiency | Confirmed | CityLights and DayNight check every item on each ClockTime write, which SkyCycle makes up to every frame |
| F9-10 | Low | Efficiency | Confirmed | The drone show does its full per-frame work on every client whether or not either swarm can be seen |
| F9-11 | Low | Tests | Confirmed | Pure sky logic has no offline tests: SkyLit, and the rules buried inside SkyCycle, CityLights and Weather |
| F9-12 | Low | Brittleness | Confirmed | Names another system owns, and Roblox class and property names, written as literals in the sky clients |
| F9-13 | Low | Trust and security | Likely | The staff request parses untrusted strings before the staff check, with no length cap and no limiter for non-staff |
| F9-14 | Low | UX and HUD | Likely | The staff chat commands are server TextChatCommands, visible to and swallowing messages from every player |
| F9-15 | Low | Efficiency | Likely | Unneeded work every second: inForce() clones every party list, and unchanged attributes are rewritten |
| F9-16 | Low | Correctness | Likely | The floor-weight band reaches up to normal main-floor camera heights, so the main floor is often treated as partly the lower floor |
| F9-17 | Low | Concurrency and yielding | Likely | CityScreens can start several redraw loops at once, because `ticking` stays nil while a redraw waits for a text measurement |
| F9-18 | Low | Correctness | Likely | Each lightning flash is published only at its own time, so clients receive it a network trip late, after the attack and often after the restrike and the bolt's flicker |
| F9-19 | Low | Trust and security | Speculative | Staff is any member of the owning group at any rank: if the group allows open joining, any player gets every staff power |
| F9-20 | Low | Brittleness | Speculative | SkyCycle caches original Lighting values in a weak table keyed by Instances that nothing else holds |
| F9-21 | Nit | Brittleness | Confirmed | Leftover magic strings and an inconsistent warn prefix in the sky panel family |
| F9-22 | Nit | Efficiency | Confirmed | Weather rewrites the cloud colour and the overcast every 0.1 s whether or not they changed |

## Findings

### F9-01  The per-control queue replays toggles and collapses repeated actions: a double-press on a VISIT act starts the visit and sends it home
- Severity: Medium
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/sky/Sky.server.luau:953-971 (press, and the delayed apply); studio/sky/StaffRules.luau:340-346; studio/sky/Sky.server.luau:866-869 (VISIT's control is its key); studio/sky/client/PanelVisit.luau:68 (`repress = true`). Far end: services/ServerScriptService/DalbitCeleb/CelebRules.luau:241-243
- Scenario: A staff member double-clicks SEOAH's VISIT row; the review says staff habitually press 2 or 3 times. The first press starts her visit (CelebRuntime `start` inserts it into `visits` synchronously). The second press is queued and applied 0.5 s later. `CelebRules.press` finds her active and sends her home. Both presses answer "" (ok), so the panel shows no reason: the row flickers and nothing comes. The same happens with `/visit seoah` sent twice. A double-pressed RANDOM starts two visits. For actions, "latest wins" drops presses: SKIP pressed three times inside the gap skips twice, which goes against the user's answer ("a too-fast repeat of the same control is queued and applied, never silently lost"). The README's claim that "none is dropped" holds only for settings.
- Evidence: studio/sky/StaffRules.luau:344-345
  ```
  	local wait = if control.pending == nil then control.free - now else nil
  	return nil, wait, { free = control.free, pending = value }
  ```
  CelebRules.luau:242-243: `if p.act == act and p.home ~= true then` / `return { action = ACTION.Home, party = p }`
- Fix direction: Separate setting controls (latest wins) from action controls. For actions, count the presses so none is lost (SKIP ×3 = 3). For toggles, send the intent ("Start" or "Home", read from the row's state at press time), so a repeat can't invert the first press. Or ignore an identical toggle inside the gap and answer it.
- Related: docs/reviews/2026-11-01-staff-panel.md finding 2 and its answer "Per control, no drops"; finding 1 (VISIT repress, fixed).
- Verification: CONFIRMED by an independent re-read. Path traced; the user's answers in staff-panel.md:200-203 literally produce start-then-home, so the fix needs the user's call. Citation corrected: repress = true is at PanelVisit.luau:68.

### F9-02  The banner strip and the panel's SHOWING compute the banner's window differently (the hold at full is 7 s, not 8)
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/sky/client/Banner.client.luau:177-201; studio/sky/client/PanelLayout.luau:242-248
- Scenario: A banner is sent at time `at`. The strip fades in over Fade (1 s) from the moment it arrives and starts fading out at `at + Hold` (8 s), so it is at full for only 7 s and gone at 9 s. Kit says `Hold = 8 -- seconds shown at full` and the header says it "holds for its Hold". The panel's SHOWING uses Fade+Hold+Fade (10 s), so it reads SHOWING for a second after the strip has gone. It is one window computed twice, and the two have drifted.
- Evidence: Banner.client.luau:177 `local left = at + B.Hold - workspace:GetServerTimeNow()`, :186 `task.delay(left, function()`; PanelLayout.luau:246 `local left = at + fade + hold + fade - now`
- Fix direction: Have one pure rule give the fade-out start (`at + Fade + Hold`) and the end, and use it in both Banner.client and PanelBanner.
- Related: none

### F9-03  BANNER's answer isn't matched to the send it answers: a second SEND before the first answer clears or keeps the wrong text
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/sky/client/PanelBanner.luau:44-48, 99-104
- Scenario: Staff send A, edit to B and press SEND within 0.5 s. B is queued on the server and `sent = B`. A's `Taken` arrives: the field holds B and `sent` is B, so B is cleared before B is up, and `sent = nil`. If B's filter then fails, B is lost: its `Refused` finds `sent` nil and the field already empty. In the other order (A refused, B taken), the field keeps B after B is showing.
- Evidence: PanelBanner.luau:99-103
  ```
  		answer = function(verdict: string)
  			if PanelLayout.bannerClears(box.Text, sent, verdict, N.BannerAnswer.Taken) then
  				hud.text(box, "")
  			end
  			sent = nil
  ```
- Fix direction: Have the server echo the folded text, or a per-send id, in BannerAnswer, and clear only when the echo matches what the field still holds.
- Related: docs/reviews/2026-11-01-staff-panel.md finding 7 (fixed for a single send).

### F9-04  The STAFF panel's build blocks on other systems with untimed WaitForChild, so one missing folder leaves no panel at all
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/sky/client/SkyPanel.client.luau:69, 86; studio/sky/client/PanelLights.luau:144-147; studio/sky/client/PanelMusic.luau:101-102
- Scenario: In a test place without ReplicatedStorage.DalbitClub or DalbitSound, or after a module rename, the panel's top-level build waits forever. No section is built, the disc never appears, and the only sign is an infinite-yield warning. This is unlike the pattern the panel uses for SoundSync, the crowd Configuration and the celeb State (`ui.spawn`, cancellable, with the other sections still built).
- Evidence: SkyPanel.client.luau:86 `local club = PanelLights.club(ReplicatedStorage:WaitForChild(O.DalbitClub))`; PanelLights.luau:144 `local names = require(folder:WaitForChild(O.ClubLightsNames)) :: ClubLightsNamesApi`
- Fix direction: Build LIGHTS and MUSIC after their dependencies arrive, inside `ui.spawn` with a timeout and a warn, so the rest of the panel stands without them.
- Related: none

### F9-05  Sky.server is now past the 1,000-line split rule, and its rain schedule and request queue have no test seam
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/sky/Sky.server.luau (1,007 lines): rain machine :332-434 (`wanted`, `plannedIn`, `reconcile`), request queue :906-974
- Scenario: The script does six jobs: publishing SkySync, the clock and cues, the rain and storm schedule, the staff request queue, the event mode, and the adapters to Sound, Crowd, Club and Celeb. The rain state machine (planned, fading and waiting showers, cue overrides) and the per-control queue with its delayed threads are pure logic that the offline tests can't reach (staff.luau tests only `StaffRules.press`). The handoff describes it as "about 980" lines; it is now 1,007.
- Evidence: Sky.server.luau:399 `local function reconcile()` and :932 `local function request(player: Player, attribute: unknown, value: unknown)`
- Fix direction: The approved step 7 split: move the shower plan and reconcile decision into a pure module (the stopped SkyRain.luau) and the queue into a StaffQueue beside StaffRules, each with offline tests.
- Related: docs/DIRECTOR-HANDOFF.md "Code health in the area files"; docs/builders/b5.md next step 1 (step 7, DECISIONS arch-b5-7-8)

### F9-06  PanelWidth is dead code whose header still says the panel sizes from it
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/sky/client/PanelWidth.luau:1-42; studio/sky/client/SkyNames.luau:80
- Scenario: Since the panel took a fixed Width (PanelLayout.contentWidth), no runtime module requires PanelWidth; only tests/panelwidth.luau does. Its header and SkyNames.Module still present it as a live part, which would mislead a maintainer tuning chip widths.
- Evidence: PanelWidth.luau:3 `-- row of a given number of columns, as pure Luau on plain values, so SkyPanel's parts size from it and the offline test`
- Fix direction: Retire it per P9: leave the file, mark the header retired and drop it from SkyNames.Module, or use it.
- Related: BannerNames.luau, also unrequired (known: docs/builders/b5.md "BannerNames.luau stays, unrequired")

### F9-07  The event-night banner, Kit's own text, is drawn in mixed case as if staff typed it
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/sky/client/Banner.client.luau:153; studio/sky/Sky.server.luau:687, 710; studio/build/Kit.luau:1492
- Scenario: At an event night's dusk every player sees "EVENT NIGHT at MOONLIGHT: the hall and ECLIPSE party until dawn" in mixed case. The strip keeps every text's own case (`Keep.Typed`). The Screen UI rule keeps own case only for user-typed text and track names; HUD text is upper case.
- Evidence: Banner.client.luau:153 `local strip = HudLines.strip(group, { keep = HudText.Keep.Typed })`
- Fix direction: Publish a banner kind (or a flag) beside BannerText so the client upper-cases Kit's text and keeps staff text as typed, or write Kit's banner in capitals.
- Related: docs/ops/rules.md "Screen UI" (upper case)

### F9-08  SkyCycle rebuilds the interior-zone list every frame, even on frames where it applies nothing
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/sky/client/SkyCycle.client.luau:391-412 (interiorEntry), 450-454 (called every Heartbeat)
- Scenario: every Heartbeat, `update` calls `interiorEntry()` before deciding whether to update at all. For every DalbitInterior zone (each lift hall and each lift cab) it allocates a new list and a zone table, reads CFrame, Size and an attribute, then runs `Interior.pick`. That happens 60 times a second on every client for the session, although the look is applied only every 0.1 s outside eases. The full look rebuild (`lookAt` → `mix` → `apply`, about 20 tables plus closures) also runs every frame during any ease, flash, interior fade or camera movement inside the stair band (F9-16).
- Evidence: `SkyCycle.client.luau:452-454`
  ```
  	local scale, exposure = Interior.step(inside, interiorEntry(), dt, v.Interiors.EaseS)
  	local moved = w ~= lastW or scale ~= lastScale or exposure ~= lastExposure
  	if k ~= nil or moved or flashing(now) or os.clock() - lastAt >= v.UpdateInterval then
  ```
- Fix direction: build the zone records once per tagged part, refresh only the cab zones' CFrames, and test the camera against zones only when it has moved or a cab has moved. Reuse the look tables between frames.
- Related: F9-16, F9-09

### F9-09  CityLights and DayNight check every item on each ClockTime write, which SkyCycle makes up to every frame
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/sky/client/CityLights.client.luau:178-196, 203; studio/sky/client/DayNight.client.luau:140-155, 163; the writer studio/sky/client/SkyCycle.client.luau:314
- Scenario: both scripts listen to `Lighting:GetPropertyChangedSignal("ClockTime")`. SkyCycle sets ClockTime at least ten times a second, and every frame during the cases in F9-08. Each change makes CityLights loop over every floor line and feature of the skyline (hundreds to thousands of items) and DayNight over every streamed-in tagged lamp and fader, although an item's state changes only a few times a day. During a 20 s staff ease, each 0.8 s storm flash, or while a player stands on the stair, that is two full sweeps per frame. The work itself is cheap, but it is O(items) every frame for nothing.
- Evidence: `CityLights.client.luau:187-189` and `:203`
  ```
  	for _, item in items do
  		local on = lit(item.at, t)
  		if on ~= item.on then
  	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update),
  ```
- Fix direction: sort items by their on-hour and their mirror, and advance a cursor to the next switch hour (or skip the sweep until ClockTime crosses the next switch). Alternatively run these updates at most every UpdateInterval.
- Related: F9-08

### F9-10  The drone show does its full per-frame work on every client whether or not either swarm can be seen
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/sky/client/Drones.client.luau:130-153, 181-185 (and 74-107: the parts built at join)
- Scenario: for the 102 s of each show (every event night plus staff starts), every client runs flight, drift and twinkle math for 600 drones each Heartbeat. It allocates 1,200 new CFrames, BulkMoves 1,200 parts and writes the colour and glow of each one whose step changed. That includes players in the windowless ECLIPSE club, on the lower floor or at the street, where neither swarm is visible. The 1,200 parts and 1,200 BillboardGui and ImageLabel pairs are also built at join and kept for the whole session. The user set the swarm size, so the cost per show is by design; the missing visibility gate is not.
- Evidence: `Drones.client.luau:146-152`
  ```
  		for s, at in swarms do
  			local i = (s - 1) * count + k
  			frames[i] = CFrame.new(at.centre + at.u * u + at.v * v + at.w * w)
  			shade(i, warm, shine)
  		end
  ```
- Fix direction: skip a swarm whose box is behind the camera or far outside the view (or whose viewers' zone the camera is not in), and resume it from the show clock when it comes back into view (the clock-driven design allows this). Build the parts on the first show rather than at join.
- Related: none

### F9-11  Pure sky logic has no offline tests: SkyLit, and the rules buried inside SkyCycle, CityLights and Weather
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/sky/client/SkyLit.luau (no test in studio/sky/tests); SkyCycle.client.luau:162-208 and 309-313 (mix, forward/nearer, lookAt, the moon bracket); CityLights.client.luau:49-110 (FNV hash, lineAt, stepAt); Weather.client.luau:92-103 (tintAt)
- Scenario: the folder's own convention ("pure rules beside thin runtimes") is followed for Interior, StormPlan, DawnMist, NightCount, ScreenContent and the drones, and all of those have tests. The lit rule that DayNight and CityLights share (SkyLit), and the day's interpolation, the shorter-way ClockTime ease, the moonrise brightness bracket, the city's hash and tier windows and the cloud tint all sit untested. Several are midnight-wrap or ordering cases where an off-by-one would show only at certain hours. The city hash is meant to be identical on every client.
- Evidence: `SkyLit.luau:14-16` (the lit rule no test covers)
  ```
  	local function lit(at: number, t: number): boolean
  		return t >= at or t < mirror(at)
  	end
  ```
- Fix direction: add tests/skylit.luau, and move SkyCycle's look math and CityLights' line rules into pure sibling modules with tests (P1).
- Related: none

### F9-12  Names another system owns, and Roblox class and property names, written as literals in the sky clients
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/sky/client/CityLights.client.luau:39, 41, 203; DayNight.client.luau:163; SkyCycle.client.luau:156; Weather.client.luau:41, 143; Lightning.client.luau:31; StreetRain.client.luau:34; Instance.new class literals across Weather, Lightning, Drones, CityScreens, RainParts
- Scenario: CityLights retypes ContextPlan.CITY's window key `"own"`, a name the context owns (P2: "A name another system owns is read from that system's table"). If context_plan.py renames the key (context_plan.py:446 writes it), the own tower's lines silently fall back to always-lit. Property names (`"ClockTime"`, `"CurrentCamera"`) and class names (`"Configuration"`, `"Folder"`, `"Part"`) are literals beside a SkyNames.Class table that exists for exactly this.
- Evidence: `CityLights.client.luau:39`
  ```
  local OWN = "own" -- the own tower's window in City.windows (ContextPlan.CITY)
  ```
- Fix direction: have the server publish the own window's key on SkySync's City (or put it in a context names table). Put the property and class names in SkyNames.
- Related: none

### F9-13  The staff request parses untrusted strings before the staff check, with no length cap and no limiter for non-staff
- Severity: Low
- Angle: Trust and security
- Confidence: Likely (the real cost depends on the engine's remote payload and throughput limits)
- Where: studio/sky/Sky.server.luau:932-943; studio/sky/StaffRules.luau:126 (music), :222 (banner); studio/sky/SkyStaff.luau:109-118 (a failed group check is asked again on each call)
- Scenario: Any player can fire SkySync.Request. `target.ok(value)` runs before `mark(player)`. For "Music", that `string.split`s the whole value on spaces, so a very long string of spaces builds a table with one entry per space. For "Banner", it runs `gsub` and `utf8.len` over the whole value. None of this is rate-limited for non-staff, since the per-control gap starts after the staff check. While the group service is failing, every request from a non-staff player whose check failed calls `IsInGroupAsync` again, without throttling.
- Evidence: Sky.server.luau:940-943
  ```
  	local read = target.ok(value)
  	if read == nil or mark(player) ~= true then
  		return
  	end
  ```
- Fix direction: Run the cached `mark` (or a cheap `#value` cap, a few times Banner.Max in bytes) before `target.ok`. Back off on failed group checks per player rather than re-asking on each request.
- Related: docs/ops/rules.md "Remotes trust nothing"

### F9-14  The staff chat commands are server TextChatCommands, visible to and swallowing messages from every player
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (engine: a TextChatCommand's alias match and its autocomplete apply to every client)
- Where: studio/sky/Sky.server.luau:982-996
- Scenario: The ten commands (/sky, /rain, /tp, /music, /crowd, /banner, /event, /visit, /drones, /lights) replicate under TextChatService. Every player sees them in chat autocomplete. A non-staff player who types "/event tonight?" or "/tp" gets nothing: the message is treated as a command, never sent, and the server drops it silently.
- Evidence: Sky.server.luau:983-986
  ```
  	local c = Instance.new("TextChatCommand")
  	c.Name = N.CommandPrefix .. name
  	c.PrimaryAlias = alias
  	connect(c.Triggered:Connect(function(source: TextSource, text: string)
  ```
- Fix direction: Set `AutocompleteVisible = false`, or give the commands staff-only aliases (a prefix unlikely to appear in normal chat).
- Related: none

### F9-15  Unneeded work every second: inForce() clones every party list, and unchanged attributes are rewritten
- Severity: Low
- Angle: Efficiency
- Confidence: Likely (whether an unchanged SetAttribute replicates is engine behaviour)
- Where: studio/sky/Sky.server.luau:705 (nightStep), :283-288 (follow), :628-644 (inForce); studio/sky/SkyStaff.luau:128-129
- Scenario: Every EventNights.tick (1 s), `nightStep` calls `inForce()`. That finds three folders and calls `Playlists.list` for each Kit.Sound.Party zone (a `table.clone` each). The result is used only when `StaffRules.nightEvent` steps, at a dusk or dawn. `follow()` writes NightCount and NightDark at least once a second, mostly unchanged. `mark()` sets the player's SkyStaff attribute to true again on every staff request.
- Evidence: Sky.server.luau:705 `local state, new, dusked = StaffRules.nightEvent(night, mode, inForce(), E, Kit.Sound.Party)`; :286-287 `put(EN.CountAttribute, nights.count)` / `put(EN.DarkAttribute, NightCount.dark(at, period, dusk, dawn))`
- Fix direction: Pass `inForce` as a function that nightEvent calls only when it steps. Have `put` (and `mark`) write only when the value differs.
- Related: none
- Triage: Also (triage): reconcile writes RainStart and RainEnd as nil on every tick while dry (Sky.server.luau:405-412); the same write-only-on-change fix covers it.

### F9-16  The floor-weight band reaches up to normal main-floor camera heights, so the main floor is often treated as partly the lower floor
- Severity: Low
- Angle: Correctness
- Confidence: Likely (depends on the default camera's height relative to the head)
- Where: studio/sky/client/SkyCycle.client.luau:327-334 (floorWeight), 343-346, 355, 360-362; the band's top is set at studio/sky/Sky.server.luau:257 (MainEye = Plan.Z_MAIN + Plan.AVATAR_H, a standing avatar's top)
- Scenario: the weight runs from 0 at LowerTop (plan z 16) to 1 at MainEye (plan z 25.5, the top of a standing avatar's head). A main-floor camera sits below that whenever:
  - the game is in first person (eye height about z 24.5, w about 0.9);
  - the camera is level while seated;
  - the camera is pitched up to look at the sky or the drone show (the camera drops toward the floor, w about 0.5).
  In those cases the exposure blends toward the lower floor's fixed exposure, the misty dawn is multiplied by w, and the rain look and the storm flash are multiplied by `max(w, street)`. A player on the terrace looking up during a storm sees about half the flash and rain grey, and the exposure changes as they pitch the camera. While the camera moves inside the band, SkyCycle also recomputes the whole look every frame. The README says the blend happens "across the stair and the lifts".
- Evidence: `SkyCycle.client.luau:332-333` and `:362`
  ```
  	local lo, hi = v.LowerTop, v.MainEye
  	return math.clamp((camera.CFrame.Position.Y - lo) / (hi - lo), 0, 1)
  	return { rain = rainLevel(sync, now) * outside, mist = mist, flash = flash }
  ```
- Fix direction: end the band at the main floor's level (Plan.Z_MAIN, or the stair's top landing) rather than a standing avatar's top, or weight by the camera subject's position instead of the camera's.
- Related: README §9 "Sky cycle" (the stair blend)

### F9-17  CityScreens can start several redraw loops at once, because `ticking` stays nil while a redraw waits for a text measurement
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Likely (needs a second screen to stream in during the first measurement)
- Where: studio/sky/client/CityScreens.client.luau:137-145, 213-218 (draw → measure → HudText.width → GetTextBoundsAsync, :92; HudText.luau:381)
- Scenario: `tick()` sets `ticking = nil`, then `draw()` waits on `HudText.width` (GetTextBoundsAsync) for a row not measured yet. That always happens for the first row at join. If another CityScreen part streams in during that wait (the three screens are on Persistent towers that arrive at join), its `add` sees `ticking == nil` and starts a second `tick()` chain. Both chains then set `ticking = task.delay(...)`; the first handle is overwritten and lost. Two or three chains then redraw every screen every second for the session (the towers never stream out), and `remove` can cancel only the last handle. A measurement that finishes late can also briefly set `measured` back to a stale row.
- Evidence: `CityScreens.client.luau:139-144`
  ```
  	ticking = nil
  	if next(screens) == nil then
  		return
  	end
  	draw()
  	ticking = task.delay(ScreenConfig.Refresh, tick)
  ```
- Fix direction: keep a separate "running" flag that is set before `draw()` yields (or schedule the next tick before drawing). Have `add` only mark the screen dirty for the running loop.
- Related: none

### F9-18  Each lightning flash is published only at its own time, so clients receive it a network trip late, after the attack and often after the restrike and the bolt's flicker
- Severity: Low
- Angle: Correctness
- Confidence: Likely. The size of the effect depends on each player's one-way latency and replication delay.
- Where: studio/sky/SkyStorm.luau:95-96 (fire writes FlashStrength and FlashAt), :100-106 (fire runs by task.delay at flash.at, although the plan is known S.lookahead = 2 s ahead). Clients: studio/sky/client/SkyCycle.client.luau:360 and :368; studio/sky/client/Lightning.client.luau:106-107. Timings: studio/sky/client/WeatherConfig.luau:42, 47, 49.
- Scenario: a flash planned for server time T is written at T. Each client gets FlashAt about 0.05-0.25 s later and measures the flash from T. The flash rises in 0.04 s, restrikes at 0.14 s, and the bolt goes dark from 0.08 to 0.16 s. A player on a 150 ms connection never sees the rise or first peak: the sky arrives already fading, the double strike reads as one, and the bolt shows as one stroke. Players see different parts of the same flash depending on their connection.
- Evidence: studio/sky/SkyStorm.luau:95-96 and :103, then studio/sky/client/WeatherConfig.luau:47, 49
  ```
  		put(ATTR.FlashStrength, flash.strength * level)
  		put(ATTR.FlashAt, flash.at)
  			thread = task.delay(math.max(0, flash.at - now), function()
  	rise = 0.04, -- seconds to the flash's peak
  	second = 0.14, -- seconds after the first: the restrike
  ```
- Fix direction: publish each flash when it is scheduled, ahead of its time. The envelope and bolt code already show nothing for a future FlashAt (dt < 0). SkyCycle's flashing() would then also need to wake for an upcoming flash, and ThunderSound's single pending thread would need checking (F10-06).
- Related: F10-06
- Source: handoff from scope 9b

### F9-19  Staff is any member of the owning group at any rank: if the group allows open joining, any player gets every staff power
- Severity: Low (reviewer said High; changed after verification)
- Angle: Trust and security
- Confidence: Speculative (depends on the community's join setting, which isn't in the code)
- Where: studio/sky/SkyStaff.luau:101-123 (isStaff), studio/build/Kit.luau:1375 (Staff.group); every staff target in studio/sky/Sky.server.luau:822-897
- Scenario: The place is owned by group 802018614 (DECISIONS 6e-22: "DALBIT (group-owned, group 802018614)"). That is the game's public community, which fans usually join with one click. A player who joins it (and rejoins the server, or joins it before entering) passes `mark`. From then on they can broadcast a banner to every player every 0.5 s (filtered, but unmoderated), force night, storm or rain on everyone, toggle the event mode, change the crowd and the music, start or send home celebrity visits, run drone shows and fire club light cues. No rank is checked, and staff powers aren't logged.
- Evidence: studio/sky/SkyStaff.luau:109-111
  ```
  		local ok, inGroup = pcall(function(): boolean
  			return player:IsInGroupAsync(A.Staff.group)
  		end)
  ```
- Fix direction: Gate staff on a minimum rank (`GetRankInGroupAsync` >= a Kit `Staff.minRank`), or on a dedicated staff group. Confirm the group's join setting with the user. Consider a server log line for each broadcast or event action.
- Related: DECISIONS 5d-19 (the user chose "members of group"), so this is a spec question as much as a code one.
- Verification: PLAUSIBLE by an independent re-read. Severity lowered pending the maintainers' answer: the code does exactly what DECISIONS 5d-19 records as the user's choice ('members of group'), with no rank check anywhere in studio/. If the group allows open joining this is High or arguably Critical. Membership is also cached per session, so a member removed from the group stays staff until they rejoin. Listed under Questions for the maintainers.

### F9-20  SkyCycle caches original Lighting values in a weak table keyed by Instances that nothing else holds
- Severity: Low
- Angle: Brittleness
- Confidence: Speculative (latent: no property is affected today)
- Where: studio/sky/client/SkyCycle.client.luau:219-232 (restOf), 237-251 (each); same misleading "weak keys" pattern at studio/sky/client/CityLights.client.luau:64-68 (harmless there: item.parts holds the parts strongly)
- Scenario: `rest` keeps each property's own value "read before this script first writes it", keyed by the Instance. Children of Lighting (Atmosphere, Sky, SunRaysEffect) are reached through `FindFirstChildOfClass` and no Lua reference is kept, so their entries can be dropped when the garbage collector frees the wrapper. Today every property that rain, mist or flash change is also set by every key, and the one rest-read property (Ambient) is on Lighting, which the script holds. But if a Shift or Scale is ever added for a child property no key sets (for example `SunRaysEffect.Spread`), `restOf` would re-read the already-shifted value after a collection, and the shift would build up on every apply. This is the weak-key bug class this codebase has hit before.
- Evidence: `SkyCycle.client.luau:219-222`
  ```
  local rest: { [Instance]: { [string]: SkyProps.Value } } = {}
  setmetatable(rest, { __mode = "k" })
  local function restOf(inst: Instance, group: string, prop: string): SkyProps.Value
  	local r = rest[inst]
  ```
- Fix direction: drop `__mode`, since the instances are a handful of Lighting's children, or key by group name. Remove the misleading weak-key comments and metatables in CityLights.
- Related: Interact.luau:197 handoff (the same bug class, live there)

### F9-21  Leftover magic strings and an inconsistent warn prefix in the sky panel family
- Severity: Nit
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/sky/client/PanelFrame.luau:187-188, SkyPanel.client.luau:186, Banner.client.luau:165, 167 (property names in GetPropertyChangedSignal); studio/sky/client/SkyRead.luau:10 (`IsA("Configuration")`, with no SkyNames.Class entry); studio/sky/client/VisitRow.luau:19 (its own `","` for Celeb's State lists, which Celeb's names should export); studio/sky/Sky.server.luau:751 (`"Sky: "` where every other warn says `"DalbitSky: "`)
- Scenario: A rename or a format change in another system's list separator isn't caught by a names table. Grepping for one warn prefix misses the celeb load failure.
- Evidence: SkyRead.luau:10 `if child:IsA("Configuration") then`; VisitRow.luau:19 `local LIST_SEPARATOR = "," -- between the keys of a State attribute (Kit.Celeb.State's comma-joined lists)`
- Fix direction: Add the class and property names to SkyNames (Class, Prop), read Celeb's separator from Celeb's names, and unify the warn prefix.
- Related: docs/reviews/2026-11-01-staff-panel.md finding 8 (LIST_SEPARATOR: PanelUi, SkyStaff and Sky.server now use SkyNames.ListSeparator; VisitRow still keeps its own)

### F9-22  Weather rewrites the cloud colour and the overcast every 0.1 s whether or not they changed
- Severity: Nit
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/sky/client/Weather.client.luau:166-173, 190-192
- Scenario: the cloud tint follows the continuously moving ClockTime, so `c ~= tint` is true on almost every 0.1 s tick. Each tick allocates a ColorSequence and sets it on all nine banks, an imperceptible change. `overcast.Cover` is written every tick, including `0` all through the dry part of the day. These are client-local writes, so the cost is small. CityLights uses a step count for the same kind of work.
- Evidence: `Weather.client.luau:190-191`
  ```
  	if overcast ~= nil then
  		overcast.Cover = (if storm then STORM.cover else rain.Overcast.Cover) * r
  ```
- Fix direction: quantise the tint into steps, as Kit.Atmosphere.CityGlow.steps does, and write Cover only when it changes.
- Related: F9-09

## Coverage

### Scope 9a


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/sky/Sky.server.luau | 1007 | full | request entry now at :932-974 (rules.md cites 1105-1123) |
| studio/sky/SkyCarriers.luau | 318 | full | start-time only; no per-tick cost |
| studio/sky/SkyDrones.luau | 87 | full | tick per second, writes only on show start/stop |
| studio/sky/SkyStaff.luau | 193 | full | staff check, teleport |
| studio/sky/SkyStorm.luau | 145 | full | storm/flash/mist state |
| studio/sky/SkyValues.luau | 236 | full | start-time asserts and derived tables |
| studio/sky/StaffRules.luau | 356 | full | pure rules |
| studio/sky/client/PanelBanner.luau | 108 | full | |
| studio/sky/client/PanelCrowd.luau | 101 | full | |
| studio/sky/client/PanelDrones.luau | 72 | full | |
| studio/sky/client/PanelFrame.luau | 207 | full | |
| studio/sky/client/PanelLayout.luau | 250 | full | |
| studio/sky/client/PanelLights.luau | 131 | full | |
| studio/sky/client/PanelMusic.luau | 172 | full | |
| studio/sky/client/PanelRain.luau | 41 | full | |
| studio/sky/client/PanelTeleport.luau | 87 | full | |
| studio/sky/client/PanelTime.luau | 47 | full | |
| studio/sky/client/PanelUi.luau | 397 | full | |
| studio/sky/client/PanelVersion.luau | 90 | full | brief 39 |
| studio/sky/client/PanelVisit.luau | 117 | full | |
| studio/sky/client/PanelWidth.luau | 42 | full | no runtime requirer (dead) |
| studio/sky/client/SkyPanel.client.luau | 209 | full | |
| studio/sky/client/VisitRow.luau | 40 | full | |
| studio/sky/client/VersionText.luau | 39 | full | brief 39 |
| studio/sky/client/LightsRow.luau | 33 | full | |
| studio/sky/client/CrowdRow.luau | 33 | full | |
| studio/sky/client/Banner.client.luau | 128 | full | |
| studio/sky/client/BannerNames.luau | 15 | full | unrequired (known, b5.md) |
| studio/sky/client/SkyNames.luau | 276 | full | names data |
| studio/sky/client/SkyRead.luau | 17 | full | |
| studio/sky/client/SkyEvent.luau | 40 | full | |

##### Other files read for context
- studio/sky/client/SkyClock.luau (eventOn, skyAt, resume, read), studio/sky/client/NightCount.luau (at, dark, dusks; 9b's)
- studio/sky/client/WeatherConfig.luau (Storm values), studio/sky/Sky.meta.json, client/SkyPanel.meta.json, client/Banner.meta.json
- studio/sky/tests: staff.luau (press, VISIT looks, tests list), panellayout.luau (names + banner/visit tests), storm.luau (header + last test), versiontext.luau (full), test name lists of drones/storm/panellayout
- studio/build/Kit.luau: Atmosphere (1228-1510: Jumps, Night, Cues, Attributes, Rain, Staff, Panel, Banner, Event, EventNights), 7655-7677 (teleports, StaffAttribute, Remote), 5740-5770 (Panel spacing/DisplayOrder), 9790-9811 (panel staff-tool values), 12791-12814 (Celeb State, ReasonText, VisitRandom), Kit.world (19-21)
- studio/sound/Playlists.luau (setList, staff, list), studio/sound SetAttribute writers (SoundSync attrs)
- studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau (visit, start, visiting, waitingKeys), CelebRules.press, Celeb.luau header
- studio/club/client/ClubLightsRig.client.luau (Running publishing), ClubLightsNames (Player names)
- studio/player/client/HudTracks.luau (repress support, select/choose/items signatures)
- studio/npc/Crowd.luau header (Crowd.set exists), LifeSetup/ClubLifeSetup club Event writes (grep)
- default.project.json (DalbitSky mappings, globIgnorePaths)

##### Known items / spec docs read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b5.md (all), docs/reviews/2026-11-01-staff-panel.md (all, with answers)
- docs/ops/rules.md: Values have one home, Code quality, Architecture patterns, Screen UI
- studio/Workspace.README.lua: STAFF/sky panel section 3380-3570, day cycle/rain/storm 1395-1480
- docs/prompts/39-staff-version.md (all), docs/prompts/36-hud-pass.md (staff/panel 04 lines, answers 12 and 20)
- docs/DECISIONS.md: 5d-16, 5d-19, 5d-31, 5d-37, 6e-22 (grep)
- CLAUDE.md (For everyone, Architecture map)

### Scope 9b

_Scope 9b also contributes to another pass; its coverage list covers both._


##### Pass 9 (sky visuals, client)

| File | Lines | Read | Notes |
|---|---|---|---|
| studio/sky/client/SkyCycle.client.luau | 476 | full | F9-16, F9-08, F9-20, F9-11 |
| studio/sky/client/DayNight.client.luau | 173 | full | F9-09 |
| studio/sky/client/Weather.client.luau | 205 | full | F9-11 (tint untested), F9-22 |
| studio/sky/client/CityLights.client.luau | 213 | full | F9-09, F9-11, F9-12 |
| studio/sky/client/CityScreens.client.luau | 258 | full | F9-17 |
| studio/sky/client/Drones.client.luau | 208 | full | F9-10 |
| studio/sky/client/Lightning.client.luau | 121 | full | REDUCE MOTION conforms to brief 34 item 8; handoff (flash latency, server) |
| studio/sky/client/StreetRain.client.luau | 108 | full | no finding |
| studio/sky/client/DroneShow.luau | 331 | full | no finding |
| studio/sky/client/DroneConfig.luau | 249 | skimmed | data (glyph stroke tables skimmed); header, counts, swarms, timings read |
| studio/sky/client/DroneFlight.luau | 189 | full | no finding |
| studio/sky/client/SkyProps.luau | 213 | full | accessor table; no finding |
| studio/sky/client/SkyClock.luau | 147 | full | client/server clock agreement checked (conforms) |
| studio/sky/client/StormPlan.luau | 143 | full | no finding |
| studio/sky/client/NightCount.luau | 132 | full | no finding |
| studio/sky/client/ScreenContent.luau | 129 | full | no finding |
| studio/sky/client/Interior.luau | 97 | full | no finding (per-frame use in SkyCycle is F9-08) |
| studio/sky/client/WeatherConfig.luau | 83 | full | data + header; checked every Shift/Toward prop is a key prop |
| studio/sky/client/ScreenConfig.luau | 72 | full | data |
| studio/sky/client/RainParts.luau | 66 | full | no finding |
| studio/sky/client/DawnMist.luau | 64 | full | DECISIONS 5d-37 conforms |
| studio/sky/client/RainFade.luau | 36 | full | no finding |
| studio/sky/client/RainLevel.luau | 29 | full | no finding |
| studio/sky/client/SkyLit.luau | 25 | full | F9-11 (no test) |
| studio/sky/client/Outdoors.luau | 21 | full | used by F9-16 |
| studio/sky/client/StreetSharedNames.luau | 20 | full | no finding |

##### Pass 12 (loose service scripts, display, DalbitShared helpers)

| File | Lines | Read | Notes |
|---|---|---|---|
| studio/services/ServerScriptService/DoorWords.server.luau | 30 | full | F12-04 |
| studio/display/Display.server.luau (+ Display.meta.json) | 42 | full | header "RunContext Legacy" matches meta.json (conforms) |
| studio/services/ReplicatedStorage/DalbitShared/HudLayout.luau | 88 | full | F12-03 |
| studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau | 94 | skimmed | swatch data skimmed; header and return read; F12-05 |
| studio/services/ReplicatedStorage/DalbitShared/Limiter.luau | 57 | full | F12-02 |
| studio/services/ReplicatedStorage/DalbitShared/PathFind.luau | 43 | full | F12-02 |
| studio/services/ReplicatedStorage/DalbitShared/SayOnce.luau | 29 | full | bounded in current use (inventory) |
| studio/services/ReplicatedStorage/DalbitShared/Scope.luau | 76 | full | F12-01 |
| studio/services/ReplicatedStorage/DalbitShared/StoreRetry.luau | 51 | full | F12-02 |
| DalbitShared/tests/{hudlayout,limiter,pathfind,sayonce,scope,storeretry}.luau | 494 | full (names) / scope + hudlayout bodies read | F12-01 (no error-path test) |
| Empty service folders | - | checked | Lighting, ServerStorage, SoundService, StarterGui, StarterPack, Teams, TextChatService hold only `.gitkeep`; StarterPlayer holds StarterCharacterScripts/.gitkeep and StarterPlayerScripts/.gitkeep only. default.project.json maps each with `$ignoreUnknownInstances: true` |

##### Other files read for context
- studio/sky/client/SkyNames.luau, SkyRead.luau (full); studio/sky/Sky.server.luau lines 1-520 (header, publish, clock, showers, parenting); SkyDrones.luau, SkyStorm.luau (full); SkyValues.cycle; tests name lists for sky/tests/*.luau.
- studio/build/Kit.luau: Atmosphere (1026-1420), Display (185-237), SwingDoors (9767), dayNight (8596), ReduceMotion aliases (8231); studio/build/KitPalette.luau; studio/build/Build/Walls.luau 205-240; studio/build/Build/DoorSwing.server.luau 1-140.
- studio/context/ContextPlan.luau CITY (686-716); Context.luau build/skyline (1937-2047) and lit part names; Build5o.luau roots.
- studio/player/client/HudText.luau width (369-394); player/client/HudLayout.luau header; SettingsRules.scale; LiftHudLayout.scale; DanceHudLayout.scale; DalbitFood/Interact.luau limiter (196-220); DalbitFood/Scope.luau (diffed); Settings.server 120-132; Profile.server 490-505; LifeGeo, Updraft path walkers; PanelUi spawn/subscope; Lifts.luau Limiter use.
- default.project.json (service mappings), meta.json RunContext survey.

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b5.md and b6.md (all), docs/reviews/2026-11-01-staff-panel.md (all).
- docs/ops/rules.md (Values have one home, Code quality, Architecture patterns); CLAUDE.md For everyone + Architecture map.
- README (studio/Workspace.README.lua) §9 LIGHT 1360-1504, §13 MOTION 2030-2170, §16 SKYLINE 3722-3832, Streaming 4640-4660.
- docs/prompts/34-area-features.md, docs/detail-notes/b5-features-design.md (items 1-19); DECISIONS 5d-22, 5d-24, 5d-28, 5d-37.
