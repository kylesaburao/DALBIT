# Pass 08: Lifts

Reviewed by scope(s): 8a, 8b.
Findings: Medium 2, Low 13, Nit 2 (total 17).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F8-01 | Medium | Correctness | Confirmed | A locked hall call is stranded for as long as a rider keeps re-pressing OPEN (no cap) |
| F8-02 | Medium | Efficiency | Confirmed | The lift client polls every tagged leaf, strip, display and LED every frame, with per-frame allocations, whether or not anything changed |
| F8-03 | Low | Error handling and observability | Confirmed | Silent failures in the arrival and streaming path (swallowed pcalls, no warning for a door with no landing leaves) |
| F8-04 | Low | Efficiency | Confirmed | Per-frame allocation and repeated work in the Heartbeat and Scan for cars that don't change |
| F8-05 | Low | Design | Confirmed | Hidden module-level mutable state in Lifts and ServiceLift (P6) |
| F8-06 | Low | UX and HUD | Confirmed | The arrival chime plays at the stationary move, up to 10 s before the doors open |
| F8-07 | Low | Design | Confirmed | Stale contracts in the lift headers |
| F8-08 | Low | Design | Confirmed | LiftHud's measure-retry machinery is unreachable: HudText.width already retries, falls back to an estimate and never throws |
| F8-09 | Low | UX and HUD | Confirmed | The HUD's door discs are 68 px with 12 px between rings, against the spec's 64 px discs 16 apart |
| F8-10 | Low | Correctness | Confirmed | A display's inverted-look fade reversed mid-way jumps to the far end (a blink on a reopen) |
| F8-11 | Low | Design | Confirmed | LiftNames retypes names other systems own and carries 16 dead entries left from the pre-brief-36 HUD |
| F8-12 | Low | Design | Likely | The call panel's runtime outline drifted above the Edit-time wall hole cut for it (LED window behind the slats) |
| F8-13 | Low | Brittleness | Likely | One failure stops every lift: a single unisolated start pass and Heartbeat loop |
| F8-14 | Low | Concurrency and yielding | Likely | The HUD build (about 187 sequential yielding text measures, plus another system's modules waited on with no timeout) runs before the doors, displays, prompts, rumble and load exist |
| F8-15 | Low | UX and HUD | Likely | The held strips keep pulsing amber with REDUCE MOTION on, while every other lift pulse holds still |
| F8-16 | Nit | Design | Confirmed | Dead and redundant bits: Lifts.pick, a double folder destroy, a read that writes |
| F8-17 | Nit | Design | Confirmed | Rule breaks in LiftGui and LiftHud: Parent set before properties, module tables not frozen |

## Findings

### F8-01  A locked hall call is stranded for as long as a rider keeps re-pressing OPEN (no cap)
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/lifts/Dispatch.luau:873-876 (doorOpen: an Open car's dwell restarts, a Closing car reopens with no ReopenLimit), studio/lifts/Dispatch.luau:853-856 (a car call for the car's own floor does the same), studio/lifts/Dispatch.luau:709-711 (_due), studio/lifts/Dispatch.luau:772-778 (only unassigned calls are ever placed again), studio/lifts/Dispatch.luau:834-842 (a repeat press of a locked call returns its car), studio/lifts/Lifts.luau:892-893 (Open is passed straight through with no overrule and no cap)
- Scenario: Car 2 of the West bank stands open at 151. Rider B keeps tapping the HUD's door-open disc (or the 151 floor chip) every few seconds to hold the car for friends; one tap per Dwell (5 s) is enough, and a script can do it forever within the 0.1 s limiter. Player A at 150 presses Up. Cars 1 and 3 are on far rides, so car 2's estimate (its dwell end plus doors plus 4 s) is cheapest and the call is locked to car 2, LED ▲ 2. The lock is permanent until car 2 opens at 150, which it never does while B holds it. Cars 1 and 3 later go idle or even open at 150, and still never take the call: "another car opening at the floor does not serve it". A pressing Up again only joins the locked call. NPC parties departing 150 that way wait on car 2 alone (Lifts.depart) until LiftWait, then give up and crowd the lobby. Every other way of holding the doors has a cap: a body in the doorway (DoorHoldMax), an NPC hold (BoardHold/ExitHold), the rider keep (StrandTimeout), Landing (ArrivalLoadMax). The HUD's OPEN, and a floor press for the car's own floor, have none.
- Evidence: studio/lifts/Dispatch.luau:873-874
  ```
  	elseif state == STATE.Open then
  		car.deadline = self.t + self.cfg.dwell
  ```
  studio/lifts/Dispatch.luau:775-776
  ```
  			if self.halls[way][f] == 0 then
  				self:_placeHall(f, way)
  ```
- Fix direction: Cap how far a rider's OPEN (and own-floor) presses can extend one stop, the way DoorHoldMax caps a body, and apply ReopenLimit to doorOpen's reopen. Or keep the lock for the LED but release a call to the next cheapest car once its locked car has stood open elsewhere past a bound. Add a Dispatch test for it.
- Related: brief 26 answer 3 / DECISIONS b26-2 (the lock itself is the spec); none known.
- Verification: CONFIRMED by an independent re-read. Borderline Low: 'forever' needs a script or a deliberate holder; in normal play it is a 10-30 s extra wait while idle cars sit. The Dispatch header itself says a locked call is never reassigned (Dispatch.luau:47-48).

### F8-02  The lift client polls every tagged leaf, strip, display and LED every frame, with per-frame allocations, whether or not anything changed
- Severity: Medium
- Angle: Efficiency
- Confidence: Confirmed (the per-frame work is in the code; its frame cost depends on the device)
- Where: studio/lifts/client/LiftClient.client.luau:78-90 (the frame); LiftDoors.luau:32-46 (heldStep), 62-82 (doorStep); LiftDisplays.luau:111-122 (`string.split` per landing display per frame), 275-284 (boards), 285-294 (`gui:GetChildren()` per LED per frame); LiftHud.luau:455 (`string.format` key per frame), 506 (`LiftRead.set` table per frame); LiftLoad.luau:86 (a table per frame, always); LiftRead.luau:45-47 (two concatenations per call, per service-gate leaf per frame)
- Scenario: the whole lift client sits on one RenderStepped handler.
  - Each frame it walks every tagged part and re-derives its state from attributes: about 72 landing leaves and seams, about 26 car leaves and gates, about 105 held-strip members (3 per door, DECISIONS 5o-41), about 35 displays and about 11 LED windows.
  - Per leaf that is about 10 Instance calls: `carOf` (GetAttribute + FindFirstChild), LiftSlide, LiftFloor, Floor/Riding, and `doorFrac`'s four door attributes. `doorFrac` is computed per leaf, although it is per car (7 cars).
  - The cars are Persistent, so their leaves, strips and displays are processed even when the player is at G or 181 and can't see them.
  - Most of the time every car is idle and nothing changes, yet the work runs on every client, every frame: roughly 1,500 to 2,700 bridge calls plus some 100 short string and table allocations.
  - This breaks the project's "Events over polling ... allocate nothing per frame in hot loops". The 2026-11-01 review's L4 fixed this pattern for the prompts only.
- Evidence: studio/lifts/client/LiftDoors.luau:62-66
  ```
  local function doorStep(w: LiftWorld.World, t: number)
  	for leaf, first in w.leaves do
  		local s = w.carOf(leaf)
  		local slide = w.attr(leaf, ATTR.LiftSlide)
  		if s ~= nil and slide ~= nil then
  ```
  Also LiftDisplays.luau:116 `for _, name in string.split(list, N.Separator) do` and :289 `local rows: { Instance } = if gui ~= nil then gui:GetChildren() else {}`.
- Fix direction: read each car state once per frame, or on its AttributeChanged, and group parts by car as they arrive (LiftWorld.follow). Update a car's parts only while it animates (doors moving, riding, held pulse, pulse or fade running). Cache each display's SurfaceGui, Halls split and LED rows on arrival.
- Related: docs/reviews/2026-11-01-hud-club-lifts-npc.md L4 (same pattern, prompts only, fixed)
- Verification: CONFIRMED by an independent re-read. The cars are Persistent (LiftBuild.luau:282, ServiceBuild.luau:83), so the work runs from every floor; broader than the known prompts-only L4.

### F8-03  Silent failures in the arrival and streaming path (swallowed pcalls, no warning for a door with no landing leaves)
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/lifts/Lifts.luau:549 (RequestStreamAroundAsync in task.spawn(pcall), result dropped), studio/lifts/LiftBodies.luau:134 (same), studio/lifts/Lifts.luau:568 (RemoveReplicationFocus pcall, result dropped), studio/lifts/Lifts.luau:1060-1094 (tagLandings: no warning when a live floor's door gets no LiftDoor leaves; compare tagServiceLandings 1117-1119, which warns), studio/lifts/Lifts.luau:1266-1270 and 1485-1487 (arrive/depart return nil for a floor that isn't live or served, without a word), studio/lifts/Lifts.luau:1225 and 1233 (the service handle's call/send ignore an unserved floor)
- Scenario: A context lobby (G or 181) is rebuilt and its door leaves no longer match Kit.Lifts.DoorName. The floor is still live, because its lobby exists, but `car.landing[floor]` stays nil. Lifts then never switches that landing's collision and adds no replication focus there. Each rider's LiftLoad never finds a landing leaf, so Loaded never comes, and every arrival at that floor sits doors-shut on LOADING for ArrivalLoadMax (10 s). Nothing in the log says why. A failing RequestStreamAroundAsync is also invisible, while the AddReplicationFocus failure beside it does warn.
- Evidence: studio/lifts/Lifts.luau:549
  ```
  			task.spawn(pcall, player.RequestStreamAroundAsync, player, destination, duration + L.ArrivalLoadMax)
  ```
  studio/lifts/Lifts.luau:1076-1080
  ```
  				local leaves = car.landing[floor]
  				if leaves == nil then
  					leaves = {}
  					car.landing[floor] = leaves
  				end
  ```
- Fix direction: After tagging, warn once per (car, live floor) that has no landing leaves. Wrap the streaming calls in a function that warns, rate-limited, through the SayOnce the module already holds. Warn once for arrive/depart on an unserved floor.
- Related: rules.md "No silent failures"

### F8-04  Per-frame allocation and repeated work in the Heartbeat and Scan for cars that don't change
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/lifts/Lifts.luau:1134-1145 (every Heartbeat: publish per car and callButtons per bank), studio/lifts/Lifts.luau:665-681 (publish: Dispatch.state, stateValues, concat, changes), studio/lifts/Dispatch.luau:1063-1105 (state: _stopsOf clones and _nextStop closures each call), studio/lifts/Lifts.luau:705-713 (L.hallName string building per bank × floor × way per frame), studio/lifts/LiftBodies.luau:104-121 (aboardIn loops every player for every car each Scan), studio/lifts/Lifts.luau:885 (onRequest re-runs aboardIn's box queries and player loop per HUD request)
- Scenario: With 7 cars, every frame builds about 10 tables per car (stops copies, two closures, a state record, a values table, a changes list, the Calls string) and about 22 Halls attribute names. That is roughly 5,000 short-lived objects a second while every car is idle and nothing is written. Every 0.1 s, each car's aboardIn walks all players (7 × P rootOf lookups), and rescue walks all 7 cars for every player outside a car. Each HUD request runs two more box queries and a full player loop, although the last Scan already holds each player's car.
- Evidence: studio/lifts/Lifts.luau:1138-1144
  ```
  		for _, e in Dispatch.step(bank.d, now()) do
  			onEvent(e)
  		end
  		for _, car in bank.cars do
  			publish(car)
  		end
  ```
- Fix direction: Have Dispatch mark cars dirty when an input or transition changes them, and publish only those. Precompute the Halls names once per bank. Resolve each player's root once per Scan and check it against each cab. Check a request's car against the Scan's `inCar`.
- Related: rules.md "Events over polling … allocate nothing per frame in hot loops"

### F8-05  Hidden module-level mutable state in Lifts and ServiceLift (P6)
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/lifts/Lifts.luau:332-348 and 1126, 1208 (started, ready, live, banks, cars, tickets, partyCalls, halls, carried, clock, nextScan, serviceHandle), studio/lifts/ServiceLift.luau:151-159 (rack, trays, unbased, arrived, handle), studio/lifts/LiftParts.luau:99-100 (the measure cache and its failure flag)
- Scenario: All the lifts' runtime state sits in upvalues of a 1,608-line module, with no State module naming each field's writer. The planned step-8 split (LiftButtons, LiftCalls) has to thread these tables through by hand, and an offline test can't build a second runtime or reset one. ServiceLift's `unbased` set also grows by one entry for every ticket id whose tray lacked a PrimaryPart, and is never cleared.
- Evidence: studio/lifts/Lifts.luau:332-336
  ```
  local started, ready = false, false
  local live: { [string]: boolean } = {} -- floor key -> true for the floors the lifts serve
  local banks: { Bank } = {}
  local cars: { [string]: Car } = {} -- car name -> its record
  local tickets: { [TicketRec]: boolean } = {} -- NPC ticket record -> true
  ```
- Fix direction: As part of step 8, add a LiftState module made once by Lifts.start and handed to the parts, its header naming each field's one writer (P6). Clear `unbased` when a ticket loads or leaves.
- Related: docs/builders/b5.md open items (Lifts.luau and Dispatch.luau need their splits; steps 7 and 8, DECISIONS arch-b5-7-8)

### F8-06  The arrival chime plays at the stationary move, up to 10 s before the doors open
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/lifts/Lifts.luau:620-628 (RideEnd plays the chime), studio/lifts/LiftParts.luau:556 (header: "a one-shot Lifts plays as the doors open"), studio/lifts/Dispatch.luau:689-691 (a loading car lands shut for up to arrivalLoadMax)
- Scenario: A rider on a slow device goes G to 150. The car "arrives" (RideEnd), the hum stops and the ding plays. Then the doors stay shut on LOADING for up to ArrivalLoadMax (10 s), and later open silently. A ding normally means the doors are opening, so the rider hears an arrival that doesn't happen. A car carrying NPCs or a tray always waits SettleHold (1 s) after its ding. LiftParts' comment describes the intended order, and the code does something else.
- Evidence: studio/lifts/Lifts.luau:627-628
  ```
  		car.hum:Stop()
  		car.chime:Play()
  ```
- Fix direction: Play the chime on DoorsOpening (or keep the ding at RideEnd only when the car isn't loading), and update LiftParts' comment or README §22 to match the choice.
- Related: README §22 "The ride" (says the chime sounds at the move)

### F8-07  Stale contracts in the lift headers
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/lifts/LiftBuild.luau:5-7 (claims the joints and locks gates call LiftBuild.build in Edit; no gate does, and grep of studio/gates finds only the baseline entry), studio/lifts/Lifts.luau:900-901 (a copy of Lifts.start's doc comment left above liveFloors), studio/lifts/Dispatch.luau:33-36 (says a car serves its stops whenever its doors begin to open; Dispatch.open and doorOpen open without _serve)
- Scenario: A maintainer trusting LiftBuild's header thinks the Edit-time gates check the runtime-built cars and panels against the Building. Nothing does, which is how F8-12's drift got through. The duplicated comment above liveFloors reads as that function's contract.
- Evidence: studio/lifts/LiftBuild.luau:6-7
  ```
  -- matches the live code and the floors whose lobbies are built; LiftBuild.build can also be called in Edit (the joints
  -- and locks gates; offline: studio/lifts/tests/liftbuild.py). Nothing here is structural: the cars move, the panels and
  ```
- Fix direction: Say that only the offline mock (liftbuild.py and runtime.py) builds the lifts, or add an Edit-time clearance check of the built panels against the hall. Delete the stray comment, and qualify Dispatch's serving sentence.
- Related: F8-12

### F8-08  LiftHud's measure-retry machinery is unreachable: HudText.width already retries, falls back to an estimate and never throws
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/lifts/client/LiftHud.luau:20-26 (header contract), 307-376 (left, measureOne, measure, pending, remeasure), 393-402 (the held-list path in serve); studio/lifts/tests/runtime.luau:663-668 (a stub that throws); Kit.Lifts.Hud.MeasureTries and MeasureGap (studio/build/Kit.luau:7458-7459)
- Scenario:
  - LiftHud wraps each `HudText.width` in pcall, counts tries per text, warns through SayOnce, spawns a re-measure thread MeasureGap apart, gives up after MeasureTries, and holds the last floor list while a width is missing.
  - `HudText.width` pcalls GetTextBoundsAsync itself, Kit.Display.MeasureTries times, then returns an estimate. Its only throws are deterministic asserts on an unknown size or face, which a retry can't fix.
  - So `ok` is always true. About 80 lines, three warnings, a thread and two Kit values never run in the game.
  - The header documents a failure mode that can't happen. The runtime test makes its HudText stub throw ("as TextService can"), so it tests a path the real dependency never takes.
- Evidence: studio/lifts/client/LiftHud.luau:326-327
  ```
  	local ok, result = pcall(p.ui.text.width, words, size)
  	if ok then
  ```
  against studio/player/client/HudText.luau:381-384 and 393:
  ```
  		local ok, result = pcall(TextService.GetTextBoundsAsync, TextService, bounds)
  		if ok then
  			return result.X
  		end
  	return HudLayout.estimateWidth(shown, px, HudLook.number(HudLook.Name.TextAdvanceEstimate))
  ```
- Fix direction: drop the retry, hold and give-up layer and the two Kit values, keeping the cached widths, and make the runtime stub return widths like the real helper. Alternatively, if the HUD must know when a width was only estimated, have HudText.width say so.
- Related: F8-14

### F8-09  The HUD's door discs are 68 px with 12 px between rings, against the spec's 64 px discs 16 apart
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/lifts/client/LiftHud.luau:284-296, 442-445; studio/lifts/client/LiftHudLayout.luau:142-143, 165
- Scenario:
  - Each door disc is a TextButton `ButtonSize` (64) across with a `HudText.ring` UIStroke, which is ApplyStrokeMode Border and so drawn outside the box, RingWidth 2.
  - Each disc therefore spans 68 px. The rings stand SectionGap − 4 = 12 px apart. Each disc reaches 2 px into the panel's bottom padding (18 px instead of 20) and 2 px nearer the rule.
  - Spec 14 draws two 64 px discs (the ring included) 16 apart (x 61..125 and 141..205).
  - The house helper `HudLayout.discFace(size, ring)` exists for exactly this; EdgeDisc uses it ("as the spec's 64 px disc includes its ring").
- Evidence: studio/lifts/client/LiftHud.luau:292 `text.ring(b, text.RingRole.Rest)` and :444 `b.Size = UDim2.fromOffset(l.disc, l.disc)`; LiftHudLayout.luau:142-143 `local disc = s.ButtonSize` / `local discLeft = (contentW - (2 * disc + section)) / 2`; HudText.luau:335 `s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border`
- Fix direction: size each disc's face `HudLayout.discFace(ButtonSize, RingWidth)` inside a ButtonSize slot, or build the discs on EdgeDisc's disc look.
- Related: docs/reviews/2026-11-01-hud-club-lifts-npc.md "Checked and found sound: Spec 14 ... door discs at ButtonSize" (missed the outside ring)

### F8-10  A display's inverted-look fade reversed mid-way jumps to the far end (a blink on a reopen)
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/lifts/client/LiftDisplays.luau:214-220
- Scenario:
  - The fade restarts from 0 whenever the target look flips. When the doors start closing, the display fades from the inverted look back to black over InvertFade (0.25 s).
  - If someone steps into the doorway in that window, the doors reopen (Closing to Opening) and `on` flips again.
  - `k` restarts at 0, so `amount` jumps from its partial value (say 0.6) straight to 0 (fully black), then fades back up: a visible blink on the landing display and the car's display.
  - Reopens during the first quarter-second of a closing are common when NPC parties or players walk into closing doors.
- Evidence: studio/lifts/client/LiftDisplays.luau:216-220
  ```
  		rec.t0 = if rec.on == nil then -math.huge else t
  		rec.on = on
  	end
  	local k = math.clamp((t - rec.t0) / inv.fade, 0, 1)
  	local amount = if on then k else 1 - k
  ```
- Fix direction: keep the current amount in the record and move it toward the target at 1/InvertFade per second, or start the new fade's clock offset by the amount already reached.
- Related: none

### F8-11  LiftNames retypes names other systems own and carries 16 dead entries left from the pre-brief-36 HUD
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/lifts/client/LiftNames.luau:30-57 (Module: Build, Kit, Shared, Display copy PlaceNames' entries; HudText, HudChips and the rest copy DalbitPlayer's module names), 63-64 (Inst.Dalbit, Inst.Building copy PlaceNames.Root and Building), 291-329 (Look retypes Kit.Display attribute names that DalbitPlayer.HudLook.Name owns), 331-339 (Role, Size); dead entries: Inst.Symbol, Inst.Number, Inst.En, Prefix.TextRole, Suffix.Transparency, Look.GlyphWeight, GlassTransparency, GlassEdge, GlassEdgeTransparency, Ring, RingLit, RingTransparency, Role.Primary, Role.Secondary, Size.Title, Size.Chip; the header at :22 says Role and Size are "HudText's text roles and sizes the HUD uses"
- Scenario:
  - rules.md P2: "A name another system owns is read from that system's table, never copied into yours".
  - LiftNames keeps its own copies of PlaceNames' folder names and of HudLook's Kit.Display keys, so a rename on the owner's side silently breaks the lift client. A `kit(name)` returns nil and errors later in arithmetic.
  - It also keeps 16 names nothing in studio/lifts reads, found by a scan of every `ATTR.` / `LOOK.` / `N.<group>.` use. LiftHud uses HudText's own `text.Size` and `text.Role`.
  - b5.md lists only the `DalbitDisplay` copy at :42 as known. The rest is wider than that entry.
- Evidence: studio/lifts/client/LiftNames.luau:331-334
  ```
  LiftNames.Role = table.freeze({
  	Primary = "Primary",
  	Secondary = "Secondary",
  })
  ```
  and :42 `Display = "DalbitDisplay",`, :63-64 `Dalbit = "Dalbit",` / `Building = "Building",`.
- Fix direction: read folder names from DalbitShared.PlaceNames and Kit.Display keys from HudLook.Name (or a names export of Display). Delete the dead groups and entries, and fix the header.
- Related: docs/builders/b5.md "Next steps" item 5 (`LiftNames.luau:38` DalbitDisplay; now :42)

### F8-12  The call panel's runtime outline drifted above the Edit-time wall hole cut for it (LED window behind the slats)
- Severity: Low
- Angle: Design
- Confidence: Likely
- Where: studio/lifts/LiftParts.luau:636-641 (the faceplate from zc - h/2 up to the LED window's top + inset + Bezel), studio/build/Build/Core.luau:490-493 (the lift hall's reveal hole, cut symmetric about cp.z from cp.h)
- Scenario: With Kit's values (CallPanel z 4, h 2; Button pitch 0.5, r 0.15, ring 0.03; led gap 0.12, h 0.6, inset 0.12; Bezel 0.03; reveal R = RECESS 0.15), the runtime faceplate spans floor + 3.00 to floor + 5.30. The hole Core cuts spans floor + 2.85 to floor + 5.15. On 150 and 151 (and the Core.floor halls at G and 181) the panel sits on the bare wall face inside walnut slats that stand 0.05 to 0.45 off the wall. The slats above the hole start at floor + 5.15, which is exactly the LED screen's top. The panel's top glass border and bezel (0.15 studs) are buried in the slats, and the LED has no reveal above it while it has one on every other side. Brief 26 added the LED window at runtime, and Kit's `h` no longer gives the panel's height. No gate builds the lifts in Edit, so nothing caught it.
- Evidence: studio/lifts/LiftParts.luau:638-640
  ```
  	local ledFoot = zc + (WAYS - 1) / 2 * b.pitch + b.r + b.ring + led.gap
  	local ledTop = ledFoot + led.h
  	local top = ledTop + led.inset + L.Bezel
  ```
  studio/build/Build/Core.luau:492
  ```
  			{ y - cp.w / 2 - R, zFloor + cp.z - cp.h / 2 - R, y + cp.w / 2 + R, zFloor + cp.z + cp.h / 2 + R }
  ```
- Fix direction: Give the panel's outline one home, a pure LiftGeometry/Kit function both LiftParts and Core read. Then fix the hole in a b6 MOONLIGHT turn, or bring the panel back inside `h`.
- Related: handoff note to 13a (Core.luau:490-493); DECISIONS b26-5, b26-14

### F8-13  One failure stops every lift: a single unisolated start pass and Heartbeat loop
- Severity: Low
- Angle: Brittleness
- Confidence: Likely
- Where: studio/lifts/Lifts.luau:1182-1199 (build, then config, banks and tags, and only then the remote, prompt and Heartbeat connections and `ready`), studio/lifts/ServiceBuild.luau:192-195 (a hard-coded layout assert), studio/lifts/LiftGeometry.luau:478-481 and 525 (asserts on the service layout), studio/lifts/LiftParts.luau:67-81 (errors on a Kit font or key name), studio/lifts/Lifts.luau:1134-1145 (heartbeat steps every bank in one unprotected loop)
- Scenario: A Kit data change gives the service lift a landing on another core face (say a door on the east face for a new floor). At the next server start, ServiceBuild's assert throws inside LiftBuild.build, after the six passenger cars and their landings are already built. Lifts.start never connects LiftRequest, the Heartbeat or `ready`. Players see every car and "CALL LIFT" prompt, but nothing works. NPC tickets wait out their timeouts, and the only trace is the script error. At runtime, an error in one bank's step or events would likewise stop every later bank's frame, because nothing isolates them. I found no reachable runtime error, so that half is Speculative.
- Evidence: studio/lifts/ServiceBuild.luau:192-195
  ```
  	assert(
  		front.north and front.west and not front.east and not front.south,
  		"LiftBuild.service: the fittings stand on the east and south walls, the doors on the north and west"
  	)
  ```
- Fix direction: Build and start the service bank after the passenger banks, under pcall with a warning, so a service-layout failure leaves the passenger lifts running. Step each bank in its own pcall with a rate-limited warning.
- Related: none

### F8-14  The HUD build (about 187 sequential yielding text measures, plus another system's modules waited on with no timeout) runs before the doors, displays, prompts, rumble and load exist
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Likely (how long each GetTextBoundsAsync yields depends on the engine; the ordering is certain)
- Where: studio/lifts/client/LiftClient.client.luau:71-78; LiftHud.luau:127-136 (`shared()`: WaitForChild with no timeout), 535, 579-582; LiftHudLayout.luau:229-247 (texts: every counter number 0..181)
- Scenario:
  - `LiftHudLayout.texts` lists every figure from the lowest floor number to the highest: G is GroundN 0 and the top floor is 181, so 183 title texts plus 4 chip words.
  - `LiftHud.new` measures all of them synchronously, at up to 2 TextService tries each inside HudText.width.
  - LiftClient calls it before `LiftPrompts.new`, `LiftRide.new` and `LiftLoad.new`, and before connecting RenderStepped.
  - Until it returns, a joining client draws every lift door shut, even a car the server holds open (its collision off), and the displays and LEDs stay frozen.
  - If HudText, HudChips or HudLook errors or never arrives, the whole lift client dies with it: no door slides, displays or LEDs for that player.
  - The 3D displays already size every ride figure from ten digit measures (`LiftGui.figureWidth`). The HUD measures 183 whole texts only to find the widest.
- Evidence: studio/lifts/client/LiftClient.client.luau:71-74
  ```
  local doors = LiftDoors.new(world)
  local displays = LiftDisplays.new(world, surface)
  local hud = LiftHud.new(world)
  local prompts = LiftPrompts.new(world)
  ```
  LiftHud.luau:579 `measure(p) -- at build, outside the frame`; LiftHudLayout.luau:243-245 `for n = lo, hi do` / `once(figures, figureSeen, tostring(n))`.
- Fix direction: connect the frame and the non-HUD parts first, and build the HUD last or in its own thread with its step a no-op until ready. Measure the ten digits and the floor keys, and sum digit widths as `LiftGui.figureWidth` does.
- Related: docs/reviews/2026-11-01-hud-club-lifts-npc.md L1 (its fix moved the measures here); F8-08

### F8-15  The held strips keep pulsing amber with REDUCE MOTION on, while every other lift pulse holds still
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (the intent for the strips isn't stated; the house pattern is that pulses go still)
- Where: studio/lifts/client/LiftDoors.luau:32-46, 91-93; studio/lifts/client/LiftClient.client.luau:84
- Scenario:
  - A player with REDUCE MOTION on gets a steady car-number pulse (`LiftGui.pulse(t, calm)`), resting arrows and no rumble. The MOON and edge discs also hold still under reduce motion (README section 29 "Reduce motion"; EdgeDisc).
  - The amber held strips round every held door still throb every HeldPulse (1.2 s): `heldStep` takes no `still` and LiftClient calls `doors.held(t)` without it.
- Evidence: studio/lifts/client/LiftDoors.luau:32-33
  ```
  local function heldStep(w: LiftWorld.World, t: number, held: string, period: number, off: Color3, lit: Color3)
  	local glow = off:Lerp(lit, LiftRead.pulse(t, period))
  ```
  and LiftClient.client.luau:84 `doors.held(t)`.
- Fix direction: pass `still` to `doors.held` and show a steady lit strip while held with reduce motion on. Record the choice in README section 22 or 29.
- Related: none

### F8-16  Dead and redundant bits: Lifts.pick, a double folder destroy, a read that writes
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/lifts/LiftGeometry.luau:139-153 (pick: only studio/npc/tests/life.luau calls it), studio/lifts/Lifts.luau:1178-1181 and studio/lifts/LiftBuild.luau:474-477 (both destroy Workspace.DalbitLifts), studio/lifts/Lifts.luau:1453 (assignedCar caches call.car inside a getter)
- Scenario: Maintenance only. Phase 6a's door chooser stays in the public API although no runtime code uses it, and two writers clear one folder.
- Evidence: studio/lifts/LiftGeometry.luau:139-140
  ```
  -- a door index: a random shut one (openUntil[i] <= now), else the one shutting soonest (phase 6a's door choice)
  function LiftGeometry.pick(openUntil: { number }, now: number, rng: Random): number
  ```
- Fix direction: Retire `pick` (keep the file, drop the export and its test), leave the destroy to LiftBuild.build, and make assignedCar a pure read (boardable and HallServed already keep call.car current).
- Related: none

### F8-17  Rule breaks in LiftGui and LiftHud: Parent set before properties, module tables not frozen
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/lifts/client/LiftGui.luau:147 then :155-159 (Rotation and the UICorner after parenting); LiftHud.luau:167-173 (`frame()` parents first, and callers set AnchorPoint, Size and Position after, e.g. :224-227, :231-234); LiftGui.luau:496 and Rumble.luau:75 return unfrozen tables (the other modules use `table.freeze`)
- Scenario: rules.md: "`Instance.new(class)` gets its properties first and its `Parent` last"; constant tables are `table.freeze`d. This only runs at build, so no runtime cost.
- Evidence: studio/lifts/client/LiftGui.luau:147 `f.Parent = parent` and :156 `f.Rotation = pill.rotation`; LiftGui.luau:496 `return LiftGui`
- Fix direction: set properties before Parent, and freeze both module tables.
- Related: none

## Coverage

### Scope 8a


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/lifts/Lifts.luau | 1608 | full | runtime: Scan, void net, Heartbeat, events, LiftRequest handler, call prompts, arrive/depart tickets, service handle |
| studio/lifts/Dispatch.luau | 1108 | full | pure dispatcher; traced hall (lock, serve-at-once, Players win), car, doorOpen/Close, blocked, summon/firm/release, hold/unhold/overrule, keep, loading, _eta, _settle |
| studio/lifts/LiftParts.luau | 739 | full | build pieces; measure (TextService at server start); call panel outline vs Core's wall hole |
| studio/lifts/LiftGeometry.luau | 565 | full | pure geometry (doors, shafts, spots, aboard, void, banks, way/toward) |
| studio/lifts/LiftBuild.luau | 502 | full | runtime constructor (cars, landings, directory) |
| studio/lifts/ServiceBuild.luau | 391 | full | service car and its call panels |
| studio/lifts/ServiceLift.luau | 277 | full | tray rack contract and runtime |
| studio/lifts/LiftRules.luau | 203 | full | pure rules |
| studio/lifts/LiftBodies.luau | 138 | full | body queries, stand |
| studio/lifts/LiftConfig.luau | 74 | full | client values, remote, Halls |
| studio/lifts/LiftTypes.luau | 56 | full | types |
| studio/lifts/LiftServer.server.luau | 9 | full | (+ LiftServer.meta.json: RunContext Legacy) |

##### Other files read for context
- studio/lifts/client/LiftNames.luau (names, actions, Published), LiftLoad.luau (Loaded protocol, full); spot checks of
  LiftHud.luau, LiftPrompts.luau, LiftDisplays.luau (to verify the 2026-11-01 review's L1/L4/L6 claimed fixes).
- studio/lifts/tests: run.luau, runtime.luau, service.luau, liftrules.luau (test names and the checks around the cases
  traced; not reviewed line by line: tests belong to this pass only as intent).
- studio/build/Kit.luau: Kit.Lifts (7152-7650), Kit.LiftHall (7795-7830), Kit.finish/box/chunk (3858-3893, 5202-5210),
  Detail RECESS/PANELLING_D/SLAT_T.
- studio/build/Build/Core.luau 78-130 (cladWall, slat cutting), 355-372, 470-500 (the lift hall's wall holes).
- studio/build/Build/Walls.luau 136-171 (landing seam, for drift against LiftBuild's car seam: none).
- studio/services/ReplicatedStorage/DalbitShared/Limiter.luau (API).
- studio/npc: LifeLinks.luau 160-200, LifeLeave.luau 120-175 and 255-280, LifeFood.luau 260-380, TrayCarry.luau
  437-451, LifeDeps.luau grep (how NPC code uses Lifts and ServiceLift); studio/sky/SkyStaff.luau grep (LiftCar reads).
- studio/gates (grep: no gate calls LiftBuild.build).

##### Known-items and spec docs read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b5.md (all; open items: Dispatch/Lifts splits, LiftDisplays weak
  cache, Lifts.front n>=3, Kit.Lifts.Step comment), docs/builders/b4.md 20-40 (15ddccf6: the HUD review's L1, L4, L6
  fixes), docs/reviews/2026-11-01-hud-club-lifts-npc.md (all; lift items L1, L4, L6 are client-side and verified
  fixed), docs/reviews/2026-11-01-npc-efficiency.md (lift mentions only).
- studio/Workspace.README.lua §22 THE LIFTS (4730-5077) and §25 FLOORS AND LANDINGS (5413-5443).
- docs/prompts/26-lift-car-numbers.md (all), docs/detail-notes/5o/lifts.md (all), docs/DECISIONS.md rows 5o-33..5o-45
  and b26-1..b26-18 (grep).
- CLAUDE.md (For everyone, Architecture map), docs/ops/rules.md (Values have one home, Code quality, Architecture
  patterns).

### Scope 8b


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/lifts/client/LiftClient.client.luau | 90 | full | wiring, frame order, startup order (F8-02, F8-14) |
| studio/lifts/client/LiftWorld.luau | 352 | full | tag watches, Config wait, accessors |
| studio/lifts/client/LiftDoors.luau | 97 | full | leaves and held strips per frame (F8-02, F8-15) |
| studio/lifts/client/LiftDisplays.luau | 298 | full | displays and call LEDs per frame; the weak cache is now strong and dropped on leave (review L6 fixed) (F8-02, F8-10) |
| studio/lifts/client/LiftGui.luau | 496 | full | arrow geometry, glide/pulse, display/LED rows (F8-17) |
| studio/lifts/client/LiftHud.luau | 594 | full | HUD build, measure/retry, per-frame show; PhotoHold interaction checked, no defect (F8-14, F8-08, F8-09) |
| studio/lifts/client/LiftHudLayout.luau | 276 | full | pure layout (F8-09) |
| studio/lifts/client/LiftNames.luau | 352 | full | names table; usage scanned with a script over studio/lifts (dead and duplicated entries, F8-11) |
| studio/lifts/client/LiftPrompts.luau | 92 | full | review L4 fix checked: prompts collected on arrival, set on change |
| studio/lifts/client/LiftRead.luau | 61 | full | pure reckoning |
| studio/lifts/client/LiftRide.luau | 143 | full | rumble binding, death/respawn, reduce motion: sound |
| studio/lifts/client/LiftLoad.luau | 123 | full | arrival Loaded report: conforms to b26-18 |
| studio/lifts/client/Rumble.luau | 75 | full | pure curve |

##### Other files read for context
- studio/lifts/Lifts.luau: header 1-230; loadRide 530-570; onRequest 860-905; tagLandings/tagServiceLandings 1060-1130
- studio/lifts/LiftConfig.luau (full); LiftBuild.luau 370-450; LiftParts.luau 555-580; ServiceBuild.luau 150-190;
  Dispatch.luau door-duration lines (572, 664, 1099)
- studio/lifts/tests: hud.luau 1-460; liftnames.luau (full); runtime.luau 1-60, 593-770 and its client checks list
- studio/build/Kit.luau: Kit.Lifts 7152-7260, 7420-7500, 7585-7650; Kit.Display lines for RingWidth, ButtonSize,
  text sizes, InvertFade, CarPulse; ReduceMotion wiring 8231-8234; DisplayOrder grep
- studio/build/PlaceNames.luau (full)
- studio/player/client: PhotoHold.luau (full); PhotoCamera.client.luau 1-30, 505-560, 640-700, 820-840; PhotoRules.luau
  116-134; HudText.luau 175-183, 241-393; HudChips.luau 1-60; HudLook.luau 1-40 and its Name keys; EdgeDisc.luau 1-40;
  HudLayout.luau discFace
- studio/sky/client/StreetRain.client.luau 1-40 (instance churn for LiftLoad's quiet window: particles, not instances)

##### Known-items and spec docs read
- CLAUDE.md "For everyone", "Architecture map"; docs/ops/rules.md "Values have one home", "Code quality",
  "Architecture patterns", "Play and players", "Screen UI"
- docs/DIRECTOR-HANDOFF.md (full); docs/builders/b5.md (full); docs/reviews/2026-11-01-hud-club-lifts-npc.md (full:
  L1, L4, L6 checked against code: all three fixed; L1's fix moved the measures to startup, F8-14)
- studio/Workspace.README.lua section 22 (4730-5077) and the Reduce motion entry (5736-5770)
- docs/prompts/26-lift-car-numbers.md (full); docs/prompts/36-hud-pass.md (grep for the lift panel);
  docs/ui-spec/moonlight-hud/docs/panels/14-lift.md
- docs/DECISIONS.md: b26-18 (full row), 5o-33, 5o-39, 5o-41, b26-10 to b26-17 (rows' heads)
