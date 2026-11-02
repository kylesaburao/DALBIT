# Pass 04: NPCs and staff

Reviewed by scope(s): 4a, 4b, 4c, 4d. Findings marked `Source: handoff` were added by the handoff triage, which re-checked defects one reviewer saw in another reviewer's files.
Findings: High 1, Medium 8, Low 43, Nit 3 (total 55).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F4-01 | High | Trust and security | Confirmed | The Party remote's throttle is keyed by the client's raw action value: unknown actions grow server memory without bound, and a nil or NaN action skips the throttle and logs a warning per message |
| F4-02 | Medium | UX and HUD | Confirmed | Party and JOIN flows never tell a player the server refused or is waiting |
| F4-03 | Medium | Correctness | Confirmed | A batch split across two tables by Kitchen.rekey is broken by Kitchen.drop with a key: the kitchen step can throw (a whole pass's deliveries lost) or the old table's order cap leaks for good |
| F4-04 | Medium | Correctness | Confirmed | An unreachable job is retried forever: no attempt limit, no warning from the queue, and a player's food never arrives |
| F4-05 | Medium | Correctness | Likely | The arrival deadline (ArriveLimit) is shorter than the arrival's own waits, so a slow arrival is deleted in view |
| F4-06 | Medium | State lifetime and leaks | Likely | A star lent to the club holds its party's stay with no time limit |
| F4-07 | Medium | Correctness | Likely | Splitting a ticket whose trays are already filled lays the moved items at both tables |
| F4-08 | Medium | Correctness | Likely | A formation leader slows to its own members' speed, so a party can lock at half pace (WalkSpeed 4.00) |
| F4-09 | Medium | Error handling and observability | Likely | A look whose build fails is never retried or built plain: a staff post stays empty for the server's life, while its area still counts as served |
| F4-10 | Low | Correctness | Confirmed | Visit.pose keeps one end time for every pose name, so an overlapping pose leaves the earlier looped track playing |
| F4-11 | Low | Correctness | Confirmed | Per-index assignments are reused after the member list is compacted (Visit.back, LifeLeave.board) |
| F4-12 | Low | Correctness | Confirmed | A party whose guests are all gone still pays: a Bill job goes to an empty table and holds it for PayWait |
| F4-13 | Low | Error handling and observability | Confirmed | Half of the controller's pass runs outside any pcall, unlike its header says; one error stalls the whole house |
| F4-14 | Low | Design | Confirmed | The house and ClubLife read "the club event is on" from two different places; Life.server's header and the README name the folder attribute |
| F4-15 | Low | Correctness | Confirmed | Late guests cut at the gather limit leave the door sweep, so their swing doors are let go while they walk through |
| F4-16 | Low | Spec (brief 18 item 25) | Confirmed | Experienced clubbers lose their near-booth places after their first dance stint |
| F4-17 | Low | Efficiency | Confirmed | Per-Tick loops the efficiency fixes didn't cover: guards scan every player, and MoveTo is re-issued each Tick |
| F4-18 | Low | Design | Confirmed | LifeState names no writer per field, and several fields have three or four writers |
| F4-19 | Low | Error handling and observability | Confirmed | Silent fallbacks where other systems are missing or fail |
| F4-20 | Low | Brittleness | Confirmed | Other systems are hard-required at load, against LifeLinks' "found on first use, nil where absent" |
| F4-21 | Low | Brittleness | Confirmed | Pure modules aren't --!strict, and state and count names are literals |
| F4-22 | Low | Spec | Confirmed | The booking trail shows in ECLIPSE and UMBRA (anywhere on the two floors), but brief 38 answer 5 says it hides in the club |
| F4-23 | Low | Spec | Confirmed | JOIN MY TABLE: the host leads an invitee only if they are already at the desk when they press JOIN |
| F4-24 | Low | Correctness | Confirmed | RELEASE while the booker's TABLE FOR N party is on its way leaves the rest of the party's table unclaimed |
| F4-25 | Low | Trust and security | Confirmed | BOOK and RELEASE are throttled separately, so one player can rebuild a room's plates and glow four times a second for everyone |
| F4-26 | Low | Design | Confirmed | The seat and claim headers describe who writes Claims wrongly |
| F4-27 | Low | Design | Confirmed | The seat registry and seating rules aren't strict, and their cfg and plain-table APIs are untyped |
| F4-28 | Low | Error handling and observability | Confirmed | The host desk drops a marker or a room's glow without a warning |
| F4-29 | Low | Efficiency | Confirmed | The trail's wave writes every stroke's Transparency every frame |
| F4-30 | Low | Correctness | Confirmed | Players' tickets are posted in an area no server covers on ride-along floors, so a Carry that loses its rider is never taken again |
| F4-31 | Low | Design | Confirmed | A player's CHECK bill is never dropped when the player stands up or leaves, though the header and contract say it is |
| F4-32 | Low | Error handling and observability | Confirmed | serverStep marks the state change as seen before building the walk, so an error there leaves the server with no walk, holding its job |
| F4-33 | Low | Brittleness | Confirmed | Kitchen.luau and StaffBus.luau are not --!strict, and Kitchen writes its kinds, stages and states as literals |
| F4-34 | Low | Design | Confirmed | The contract's FoodBus.trayForJob and StaffBus.clockIn have no runtime caller |
| F4-35 | Low | Efficiency | Confirmed | LifeTidy re-resolves every table with empties on every pass, the uncovered ones forever, through full scans of the seat groups |
| F4-36 | Low | Error handling and observability | Confirmed | kitchenStep's service-car load and unload pcalls swallow errors with no warning |
| F4-37 | Low | Efficiency | Confirmed | A server's table walk re-plans every seat's approaches and room checks for each job (the efficiency review's B1 bullet for LifeStaff is unchanged) |
| F4-38 | Low | Correctness | Confirmed | LifeWalk.go's NoPath retries are budgeted from the first try's start, so a long walk that hits NoPath near its end gets no retry |
| F4-39 | Low | Efficiency | Confirmed | Walking's floor and room queries still build their filter params per call |
| F4-40 | Low | Design | Confirmed | NpcSense's shared body and zone caches ignore which cfg built them |
| F4-41 | Low | Brittleness | Confirmed | Project-rule breaks across the walking and looks modules |
| F4-42 | Low | Brittleness | Confirmed | The host desk's remote handler matches literal verbs, while Kit.Party.Verbs names them and the clients send through it |
| F4-43 | Low | UX and HUD | Confirmed | The DESK panel writes the faint BOOK's TextTransparency and ring Transparency directly, outside HudText's roles |
| F4-44 | Low | Concurrency and yielding | Likely | A star sent home mid guest set is driven by the house and the club at once |
| F4-45 | Low | Efficiency | Likely | The host desk searches the whole Building recursively twice a second to find its tablet |
| F4-46 | Low | UX and HUD | Likely | The DESK panel never closes on walk-away when it opens with the player already out of the prompt's range |
| F4-47 | Low | UX and HUD | Likely | Posted workers re-greet a guest each time it crosses PostReach, because there is no hysteresis |
| F4-48 | Low | State lifetime and leaks | Likely | A walk keeps running on a despawned body until StuckTime, then warns a false "Stuck" line and a set-onto |
| F4-49 | Low | Spec | Likely | Seat walks can't be halted: a party whose table is taken mid-walk still walks there and waits up to RegroupWait beside the player |
| F4-50 | Low | Error handling and observability | Speculative | If restoring the host after a lead throws, the host stays "leading" for good: no more bows and no more leads |
| F4-51 | Low | State lifetime and leaks | Speculative | A staff body that is lost or removed is never replaced, and its record keeps taking jobs |
| F4-52 | Low | Brittleness | Speculative | A tray gripped mid-walk joins the body's assembly without the server claiming network ownership again |
| F4-53 | Nit | Design | Confirmed | Stale or dead contract lines |
| F4-54 | Nit | Design | Confirmed | README section 14 says 23 staff, but the roster has 24 |
| F4-55 | Nit | Design | Confirmed | Stale contract lines in the scope's headers |

## Findings

### F4-01  The Party remote's throttle is keyed by the client's raw action value: unknown actions grow server memory without bound, and a nil or NaN action skips the throttle and logs a warning per message
- Severity: High
- Angle: Trust and security
- Confidence: Confirmed
- Where: studio/npc/HostDesk.luau:898-902 (and the handler's pcall at :1068-1072); studio/npc/HostRules.luau:267-273
- Scenario: the handler throttles before it checks that `action` is a verb, and `HostRules.throttled` writes `last[action] = now` for whatever the client sent.
  - An exploit client that fires `Party` with a new string (or a table, which arrives as a fresh key each time) adds one entry per message to `lastMessage[player]`. A new key is never throttled, and the map is cleared only when that player leaves, so server memory grows for as long as they stay. Long strings make each entry as large as the remote allows.
  - `FireServer()` with no arguments (action nil), or with NaN, makes `last[action] = now` raise "table index is nil/NaN". The pcall at :1069 catches it and warns. Nothing was recorded, so nothing throttles the next message: one server warning per message.
  - The offline throttle test sends only real verbs.
- Evidence: studio/npc/HostDesk.luau:898-902
  ```
  local function onMessage(player: Player, action: any, arg: any)
  	lastMessage[player] = lastMessage[player] or {}
  	if HostRules.throttled(lastMessage[player], action, os.clock(), P.Tick) then
  		return
  	end
  ```
  studio/npc/HostRules.luau:268-271
  ```
  	if last[action] ~= nil and now - last[action] < gap then
  		return true
  	end
  	last[action] = now
  ```
- Fix direction: drop any message whose action isn't a client verb in Kit.Party.Verbs before throttling, or use the shared per-player limiter. Add a test that sends unknown, nil and NaN actions.
- Related: rules.md "Remotes trust nothing"; F4-25
- Verification: CONFIRMED by an independent re-read. No upstream limiter; real verbs are still throttled per action, so the damage is memory growth for the exploiter's session plus log spam.

### F4-02  Party and JOIN flows never tell a player the server refused or is waiting
- Severity: Medium
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/npc/HostDesk.luau:490-493 (invite), :524-527 and :536-538 (accept), :921-930 (results discarded), :438 (TableWait is written but no client reads it); studio/npc/client/PartyHud.client.luau:355-358, :434-437
- Scenario: the only server-to-client verbs are desk, lead and invite.
  - Common case: A, seated at table 12, invites B, who is eating at another table. `invite` refuses only when B's place is already at table 12 ("There"), so B gets a card with JOIN. B presses JOIN, and acceptRefusal returns "Place". The card closes, nothing happens, and neither player is told.
  - The same silent end follows Busy, Full and Gone for the invitee, and TooSoon and NotSeated for the inviter.
  - TABLE FOR N when no grill table is free: the prompt vanishes for up to 180 s and then comes back, because TableWait has no reader.
  - A group member who already has a place elsewhere is offered TABLE FOR N, then dropped from the hold at the next pass, so their marker flashes and disappears.
- Evidence: HostDesk.luau:490-493 and :524
  ```
  	local refusal = HostRules.inviteRefusal((M().Setting.placeOf(to)), key)
  	if refusal then
  		return nil, refusal
  	end
  	local refusal = HostRules.acceptRefusal(busy[player] == true, (m.Setting.placeOf(player)))
  ```
  HostDesk.luau:926-927
  ```
  	elseif action == "join" and type(arg) == "number" then
  		HostDesk.accept(player, arg)
  ```
- Fix direction: send a "refused" verb with a Kit word per reason and show it. Refuse Place and Busy at invite time and tell the inviter. Show a waiting state from TableWait.
- Related: rules.md "No silent failures"; README "JOIN (refused while waiting or held for, or with a place anywhere)"

### F4-03  A batch split across two tables by Kitchen.rekey is broken by Kitchen.drop with a key: the kitchen step can throw (a whole pass's deliveries lost) or the old table's order cap leaks for good
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/npc/Kitchen.luau:555-568 (drop), 539-551 (rekey keeps the batch's key while one ticket stays), 406-407 (update assumes the batch exists), 160-168 (openOrders counts released batches by key); callers studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:210, 230 (drop with a key), FoodMoves.luau:65-75 (whole moves of a drinks-only ticket)
- Scenario: Kitchen.order puts one order's tickets in one batch (a drinks-only fast ticket and a cooked ticket, or a bar ticket and a kitchen ticket). Item 38's move takes a drinks-only ticket whole (FoodRules.ticketMove "all", classes nil). Kitchen.rekey then moves that ticket to table B and leaves the batch keyed to table A, as the test "rekey: the batch keeps its table while another of its tickets stays there" expects. Kitchen.drop(owner, key) removes batches by `b.key` without checking where their tickets are, and never lowers `b.open` for the tickets it removes:
  (a) drop(P, A) while the moved ticket is still open at B removes the batch. When the moved ticket is served, `batchOf(...) :: Batch` is nil and `b.open -= 1` throws inside Kitchen.update. LifeController's pcall warns, but the trays already taken off `k.tickets` that pass never reach Food.deliver: no FoodBus.Delivered fires, and an NPC party's last tray sends no Served. The `loaded` list is lost too, so those trays never go onto the service car.
  (b) drop(P, B) (the player's meal at B ends, for example they leave before the drinks arrive) removes the moved ticket but keeps the batch (key A, released, `open` still counting it). The count never reaches 0, so `Kitchen.openOrders(k, A)` counts that batch for the life of the server. A shared key (a bar's or the cart's tablet place) gives every diner there one cap of OpenOrders = 3, so after three such leaks every later order at that place stays Held and is never released.
- Evidence: studio/npc/Kitchen.luau:562-566
  ```
  	for i = #k.batches, 1, -1 do
  		local b = k.batches[i]
  		if b.owner == owner and (key == nil or b.key == key) then
  			table.remove(k.batches, i)
  ```
  and studio/npc/Kitchen.luau:406-407
  ```
  			local b = batchOf(k, t.batch) :: Batch
  			b.open -= 1
  ```
- Fix direction: when rekey leaves a batch with tickets at two keys, give the moved ticket its own batch, as split does. Otherwise make drop lower `b.open` for each ticket it removes and remove a batch only when its count reaches 0. Guard the nil batch in update, and add a test for drop-with-key after a partial rekey.
- Related: none known
- Verification: CONFIRMED by an independent re-read. Path (b) fully traced (placeMoved moves only the drinks ticket; closeMeal's drop(P, B) leaves the released batch keyed A counting against OpenOrders 3 forever). Path (a), the nil b.open throw, depends on a later drop(P, A) and could not be closed.

### F4-04  An unreachable job is retried forever: no attempt limit, no warning from the queue, and a player's food never arrives
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/npc/Staff.luau:432-449 (Failed: give back plus a per-server cooldown), studio/npc/Service.luau:261-267 (giveBack), Kit.Npc.JobCooldown (studio/build/Kit.luau:9438-9440)
- Scenario: a server takes a job whose table no server can reach (no path to the spot, a pocket, a seat the path agent can't approach), and the walk fails. Staff gives the job back and skips it for JobCooldown (30 s), but only for that server. Any other server covering the zone takes it at once and fails too, and after 30 s the first server takes it again. Nothing counts the failures or ends the job:
  - an NPC party's jobs end when the party gives up;
  - these cycle for as long as the table has them: a player's Carry (until their meal closes), a CHECK Bill, a Visit, and every C6 table job (WipeSpill, SwapGrate and the rest, CollectEmpties).
  Each cycle costs a path plan, a WalkFail line and a server's time, and the player sees no food and no notice. With a sole taker (a bar's or the cart's bartender) the job waits 30 s plus a failed walk each round. That fits the known slow lane deliveries, but I haven't proven it.
- Evidence: studio/npc/Staff.luau:433-435, 445
  ```
  		if s.job and cfg.JobCooldown then
  			s.cooldown[s.job] = now + cfg.JobCooldown
  		end
  ...
  		Service.giveBack(q, s.id)
  ```
- Fix direction: count failures on the Job record. After N failures, drop the job or fall back (set the server onto its first point, as the off-floor rider already does), warn once with the job's kind and key, and let the food side tell the player.
- Related: docs/DIRECTOR-HANDOFF.md HEXA run bug 3 (NoPath/Stuck reports) and "Slow bartender deliveries to the Sky Garden loungers" (b1.md). This finding is about how the queue handles those failures, not the walks themselves.
- Verification: CONFIRMED by an independent re-read. No failure count exists anywhere in studio/npc; the trigger needs a pathing failure (a known item), and the finding correctly limits itself to the queue's retry policy.

### F4-05  The arrival deadline (ArriveLimit) is shorter than the arrival's own waits, so a slow arrival is deleted in view
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (the budget arithmetic is confirmed against Lifts' code; how often real arrivals run past it depends on lift traffic and body-build time)
- Where: studio/npc/LifeArrive.luau:276-282 (the check); studio/npc/LifeArrive.luau:59-93 (callCars: one Lifts.arrive per car, called one after another, then t.ready); studio/build/Kit.luau:9457-9463 (the formula); studio/lifts/Lifts.luau:1265 and :1330 (two separate `timeout` waits); studio/npc/tests/kit.luau:827-830 (a test that locks in the formula)
- Scenario:
  - `p.since` is set when the party record is made, before its bodies are built.
  - ArriveLimit = LiftWait + ArriveEntryWait + SettleHold + StarHold + WalkPatience = 30+5+1+12+45 = 93 s. That allows one LiftWait for the lift.
  - But Lifts.arrive can wait up to `timeout` for a car to be summoned (Lifts.luau:1265), and ticket.ready then waits up to another `timeout` (Lifts.luau:1330).
  - A party that needs a second car (any visit bigger than one car, such as UNBROKEN's 12) calls Lifts.arrive again after the first returns.
  - Body builds (makeBody, run before any lift is called) aren't in the budget at all.
  - On a busy bank the car stage alone can take 60 to 90 s. The greeting walk, which still runs in Arrive, gets what is left, or nothing.
  - At the deadline the party goes Failed→Gone and removeParty destroys every body: in the open arrival car (the doors open before p.entered) or mid-walk at the host desk, in front of players.
  - A celebrity visit removed this way also ends the visit (cm.gone).
  - The warning says "never came out of the lift" even when the guests are standing in the hall.
  - The known live walk slowdown makes all of this more likely.
- Evidence:
  studio/npc/LifeArrive.luau:277-280
  ```
  	-- not out of the lift by ArriveLimit (Arrive is the party's first state, so since is its start): failed and removed
  	if now - p.since >= C.ArriveLimit then
  		warn("Life: party " .. p.id .. " never came out of the lift; removed")
  		Machine.handle(p, Event.Failed, now, C, S.rng)
  ```
  studio/build/Kit.luau:9459-9463
  ```
  Kit.Npc.ArriveLimit = Kit.Npc.LiftWait
  	+ Kit.Npc.ArriveEntryWait
  	+ Kit.Lifts.SettleHold
  	+ Kit.Npc.StarHold
  	+ Kit.Npc.WalkPatience
  ```
- Fix direction: Start the walk's budget when the party is entered (`p.entered`), with its own limit, and bound the lift stage per car (2 × LiftWait each) plus a build allowance. A party that is out of the car and walking should never be removed for the deadline: let it go on to Seek, or set it onto its greeting places. Make the warning name the stage that ran out.
- Related: docs/builders/b1.md "Live NPC walk slowdown" (parked)

### F4-06  A star lent to the club holds its party's stay with no time limit
- Severity: Medium (raised after the lifecycle pass (17) found concrete triggers; was Low)
- Angle: State lifetime and leaks
- Confidence: Likely (raised after pass 17 traced the triggers; reviewer said: Speculative)
- Where: studio/npc/LifePartyStep.luau:138-146; studio/npc/Population.luau:199 (a visit's party, `keep`, is never a leaver)
- Scenario:
  - While any member is lent, the party's Stay timer never runs, and a visit's party is never chosen as a leaver.
  - So only GuestSet giving the body back, or STAFF sending the visit home, ends the stay.
  - If the club never takes up the request (its board runs one set at a time) or its loop dies, the party stays in ECLIPSE indefinitely. It keeps its VIP tiles and standing places, counts against the ceiling (the house thins for it), and its fans keep holding lobby waiting spots.
- Evidence: studio/npc/LifePartyStep.luau:139-143
  ```
  		before ~= State.Gone
  		and not (p.event and before == State.Stay)
  		and not (before == State.Stay and Visit.lent(p))
  	then
  		-- an event party stays till the event ends (the controller then sends it out); a celebrity party while the club
  ```
- Fix direction: Bound the hold (the stay's deadline plus a guest-set allowance from Kit). Past it, warn and stop the set through the handle.
- Related: F4-44
- Triage: Pass 17 traced the trigger: ClubLifeGuest.step runs only inside the club's B2B controller loop (ClubLifeB2BLoop.luau:255), which never starts when Hina's body fails to build (F7-07) and dies for good on F7-01's error; GuestSet.start's board.shown[star] then never clears, CelebRuntime stays Lent (CelebRuntime.luau:729-735) and the house freezes the stay, so every DJ-star visit reaching ECLIPSE on that server never ends until STAFF sends it home.

### F4-07  Splitting a ticket whose trays are already filled lays the moved items at both tables
- Severity: Medium
- Angle: Correctness
- Confidence: Likely
- Where: studio/npc/LifeFood.luau:187-219 (move), studio/npc/Kitchen.luau:467-518 (split); food side studio/services/ServerScriptService/DalbitFood/FoodTray.luau:251-289, 398-430 (trayFor plans the pieces once; setDown lays that plan); studio/npc/TrayCarry.luau:177-182 (fill returns the set already in the book)
- Scenario: a player's fast ticket {Drink, Banchan} is already on a tray: a server is carrying it from the pass, or the runner holds it at the Lift, or it is on the service car's rack. The player moves their place (not shared), and FoodRules.ticketMove says "split". Kitchen.split makes a new ticket n for the drinks at the same step and posts its Carry open; t keeps the banchan. LifeFood.move never touches `S.trays[t.id]`, whose trays FoodTray filled from t's items before the split. The first server sets t's tray down at the old table, and setDown lays `rec.plan`, drinks included. A second server then takes n at the pass, and TrayCarry.fill(n) gets a fresh tray of the drinks from FoodBus.trayFor, which is laid at the new table. The mover's drinks appear at both tables, and the old table's copy is owned by the player who left it. Splitting a riding ticket (stage "ride") does the same: the rack holds t's whole tray, and n gets a fresh one at the pickup.
- Evidence: studio/npc/LifeFood.luau:189 `local moving = if classes then Kitchen.split(S.kitchen, t, classes, now) else t` and studio/services/ServerScriptService/DalbitFood/FoodTray.luau:420 `local ok, err = pcall(lay.place, key, rec.plan, rec.indices)`
- Fix direction: refuse a split once `S.trays[t.id]` holds trays (move the whole ticket or none). Otherwise rebuild t's set after the split (destroy it and refill from the remaining items) so n's items are not laid twice.
- Related: F4-03 (the same item 38 move path)

### F4-08  A formation leader slows to its own members' speed, so a party can lock at half pace (WalkSpeed 4.00)
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (the missing exclusion is in the code; how often the lock forms depends on live geometry and timing)
- Where:
  - studio/npc/NpcSense.luau:155-163 (nearBodies leaves out only `self`)
  - studio/npc/NpcManners.luau:140-146 (the follow rule)
  - studio/npc/NpcWalk.luau:495-503 and 557-561 (steer: `me.speed = base`, the leader's speed)
  - The other half of the loop is studio/npc/NpcParty.luau:327, AheadSlow (another scope).
- Scenario:
  - steer passes every body near the leader to NpcManners.avoid, including its own party's members. They are in `walking` while they follow.
  - A side-by-side member stands Pair 2.5 ± 0.5 across, which is under Pass (3).
  - It walks at pace × LeaderPace = 7.2, which is under the leader's `me.speed = base` (8).
  - So whenever that member is slightly ahead, the leader "follows" it and sets its own speed to the member's measured speed.
  - Any dip then compounds:
    - A turn, a sidestep, or LeaderWait while a rear member lags lets the member get more than SlotSlack (1.5) ahead of its slot. The member then drops to AheadSlow, 0.5 × pace = 4.0.
    - The leader follows it down to 4.0.
    - Both stay at 4: the member never drops back, so the lock holds until the path turns or the member is released.
  - The same rule latches two unrelated walkers whose path headings converge. Each sees the other ahead and holds the other's lowest speed.
  - This matches b1's readings: 4.00 on the client, 7.2 (LeaderPace) and a non-round 2.13 (a follow) on the server.
  - It is a plausible code-level part of the parked slowdown for party walks, and guests mostly walk as parties.
  - But NpcBody.gait sets the leg rate from the root's velocity, so the legs slow too. It doesn't explain "normal leg speed", which still fits the review's A1 (a server behind wall-clock time; not re-reported).
- Evidence:
  - NpcSense.luau:157-160:
    ```
    if
        b.model ~= self
        and math.abs(b.y - p.Y) < cfg.AgentHeight
        and dx * dx + dz * dz < M.Look * M.Look
    ```
  - NpcManners.luau:140-142:
    ```
    elseif not still and along > M.Cone * ospeed then
        if not me.carry and me.speed > 0 and ospeed < me.speed then
            out.slow = math.min(out.slow, ospeed / me.speed)
    ```
  - NpcWalk.luau:557-560:
    ```
    local speed = base * sv.avoid.slow
    if sv.leads and not sv.crowd then
        local F = M.Formation
        speed = math.min(speed, party.pace * (if next(party.lagging) then F.LeaderWait else F.LeaderPace))
    ```
- Fix direction:
  - Leave the walker's own party out of the leader's avoid input.
  - Make follow asymmetric: follow only a body clearly ahead (fwd > Body), against its target speed rather than its measured one.
  - Add a steer.luau test case for a leader with a member slightly ahead.
- Related: b1.md "Live NPC walk slowdown (parked)" (the readings, and "2.6% ... at LeaderWait 4.0"); efficiency review A1; brief 24 item 7.

### F4-09  A look whose build fails is never retried or built plain: a staff post stays empty for the server's life, while its area still counts as served
- Severity: Medium
- Angle: Error handling and observability
- Confidence: Likely (depends on CreateHumanoidModelFromDescription failing live, for example a transient asset load during the burst of builds at server start)
- Where:
  - studio/npc/LifeBodies.luau:187-199 (makeBody)
  - studio/npc/NpcLooks.luau:229-230 (no fallback)
  - Consequences in other scopes: LifeStaff.luau:429-431 and LifeFood.luau:70
- Scenario:
  - On a build error, makeBody warns "skipping" and returns nil. It never tries NpcLooks.plain; the "built plain" contract covers only look == nil.
  - For staff, staffMain returns and nothing retries it.
  - LifeFood's `served` comes from the static roster, not from live staff. An area or bar lane whose only worker failed to build (UmbraBar, CartBar, the host) still takes orders that no body works.
- Evidence: LifeBodies.luau:189-199:
  ```
  if look ~= nil then
      npc, err = NpcBody.spawn(look, if build ~= nil then build else HouseLooks.build, S.cfg)
  ...
  if npc == nil then
      warn("Life: skipping " .. tostring(name) .. ": " .. tostring(err))
      return nil
  ```
- Fix direction: retry once, then fall back to NpcLooks.plain(name). Or retry in the staff spawner and drop an entry from `served` while it has no body.
- Related: HouseLooks header ("built plain"); DIRECTOR-HANDOFF brief 23 item 13 (cart orders never arrive; same symptom, unconfirmed).

### F4-10  Visit.pose keeps one end time for every pose name, so an overlapping pose leaves the earlier looped track playing
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/npc/LifeCelebParty.luau:379-404. Callers: studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:436 (PHOTO, "PhotoPose", 8 s) and :532 (the chef's plating, plateAnim "Cook", claim.seconds)
- Scenario:
  - Tracks are cached per name (`npc.poses[name]`, looped), but the end time `npc.poseUntil` is one field per body.
  - A player presses PHOTO on CHEF ODA RYU at the pass. Within 8 s he claims a plate and starts "Cook", which moves poseUntil past the photo's end.
  - When the photo's task.delay fires, os.clock() < poseUntil, so the looped PhotoPose is never stopped. "Cook" is later stopped by its own delay.
  - The chef keeps the photo pose looping at Action priority through plating, the walk back and his seat. The same happens the other way round.
  - `seconds <= 0` clears poseUntil for every name, so an early end of plating can also cut a photo pose short.
- Evidence: studio/npc/LifeCelebParty.luau:393-397
  ```
  		elseif t then
  			(t :: any):Play(C.Fade)
  			npc.poseUntil = os.clock() + seconds
  			task.delay(seconds, function()
  				if os.clock() >= (npc.poseUntil or 0) then
  ```
- Fix direction: Key the end time by name (`npc.poseUntil[name]`).
- Related: none

### F4-11  Per-index assignments are reused after the member list is compacted (Visit.back, LifeLeave.board)
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/npc/LifeCelebParty.luau:566-583 (Visit.back reads `stands[k]`, k a p.members index); studio/npc/LifeLeave.luau:264-282 (board reads `ticket.spots[k]`); the compaction is studio/npc/LifeParties.luau:347-367 (prune's table.remove)
- Scenario:
  - (a) Visit.standsAt returns stands keyed by the visit's member index: CelebRuntime's R.stands builds `out[k]` over v.members (CelebRuntime.luau:297-307), and LifeSeek correctly reads `stands[m.index]` (LifeSeek.luau:163).
    - Visit.back instead reads `stands[k]` with the guard's position in p.members.
    - After any prune (a failed build, no lift spot, a lost body), a guard following the chef back gets another member's stand, or none.
  - (b) callLift gives member k the ticket's spot k. If a member is pruned during the boarding hold, board sets a doorway guest onto `spots[newIndex]`, which is another guest's spot. Two bodies then share one car spot.
  - greetWants already avoids this class by keying places by member (LifeArrive.luau:258-261).
- Evidence:
  studio/npc/LifeCelebParty.luau:571-573
  ```
  			local gw = g.want
  			if not g.dead and gw and gw.kind == Want.Follow and gw.leader == m then
  				local f = stands[k]
  ```
  studio/npc/LifeLeave.luau:269-270
  ```
  				local fix = HouseRules.unblock(ticket.inDoor(npc.root), ticket.aboard(npc.root.Position))
  				local spot = ticket.spots[k]
  ```
- Fix direction: Use `stands[g.index]` in Visit.back. Store each guest's boarding spot on its want, and have board read that.
- Related: none

### F4-12  A party whose guests are all gone still pays: a Bill job goes to an empty table and holds it for PayWait
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/npc/LifePartyStep.luau:110-121; studio/npc/Machine.luau:213-223; studio/npc/LifePartyStep.luau:56-60 (Pay posts Service.JOB.Pay = Bill)
- Scenario:
  - Every guest of a seated HWA party is pruned. The step sends Leave.
  - The Machine turns Leave in Order, Wait or Stay into Pay (PayWait 40 s), and `changed` posts a Bill job in the table's area.
  - A server walks over and presents the check to an empty table. The table's claims stay held until Pay times out.
- Evidence:
  studio/npc/LifePartyStep.luau:111-115
  ```
  		p.entered
  		and #p.members == 0
  		and p.state ~= State.Arrive
  		and p.state ~= State.Leave
  		and p.state ~= State.Gone
  ```
  studio/npc/Machine.luau:218-219
  ```
  		if s == STATE.Order or s == STATE.Wait or s == STATE.Stay then
  			stayOver(party, now, cfg)
  ```
- Fix direction: Send an emptied party straight to Gone (removeParty), or add a flag that skips Pay when nobody is left.
- Related: none

### F4-13  Half of the controller's pass runs outside any pcall, unlike its header says; one error stalls the whole house
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed (the steps are unprotected; no persistent trigger was found)
- Where: studio/npc/LifeController.luau:134-259 (newBuilding, the view, the counts, visitIn's cm.entered, Population.starArrival/arrival/eventArrival and their canSeat closures, the leavers, the fans and event-over loops); :289-293 (the error path's removeParty is itself unprotected). Contract: LifeController.luau:11-13, Life.server.luau:17-18
- Scenario:
  - Only the servers, kitchen, tidy, grills, host, greetings, each party, visits and doors are wrapped.
  - A throw in the first half (a malformed visit record in canSeat or `#p.visit.lobby`, a Celeb call, Seating.choose) is caught only by Life.server's outer pcall. That skips the rest of the pass: every server step, the kitchen, every party's step.
  - If the cause persists, it recurs every ControlTick. The house freezes, and the only sign is one warning line a second.
- Evidence: studio/npc/LifeController.luau:11-13 (the header) and :226-228 (unprotected)
  ```
  -- the grills, the host, the posted staff's greetings (LifeSpeech.postStep), each party's step (one that errors is
  -- warned about and sent out of the house), visits and walla, and the doors. Each step runs in a pcall, so one that errors is warned about and the rest
  -- go on.
  ```
  ```
  	for _, p in Population.leavers(guests, popView, Seating.evictions(view, C), C) do
  		Machine.handle(p, Event.Leave, now, C, S.rng)
  	end
  ```
- Fix direction: Wrap the arrivals, the visit, leaver and fan section, and the event-over section each in its own pcall. Drop a visit whose canSeat throws, and pcall the error path's removeParty.
- Related: none

### F4-14  The house and ClubLife read "the club event is on" from two different places; Life.server's header and the README name the folder attribute
- Severity: Low
- Angle: Design
- Confidence: Confirmed (two sources exist; an actual disagreement is Speculative)
- Where: studio/npc/LifeSetup.luau:108-136 (S.eventOn from SkySync's Event via SkyEvent); studio/club/ClubLifeSetup.luau:136-141 (ClubLife reads ServerStorage.DalbitClub.Event); studio/sky/Sky.server.luau:662 and :675 (the sky writes the two separately). Stale contracts: studio/npc/Life.server.luau:92-98, studio/Workspace.README.lua:2492-2500
- Scenario:
  - The house's event dancers and its no-sit rule follow SkySync.Event. ClubLife's dancers, B2B DJs and pit rules follow the folder's Event.
  - The sky writes the folder only when it exists ("never made"), with the kept value `state.club`. It writes SkySync with `mode.kept ~= nil`.
  - If they diverge, the house sends 19 event dancers into a club that isn't in event mode, or the reverse.
  - LifeSetup still creates the folder's Event attribute, though the house never reads it.
- Evidence:
  studio/npc/LifeSetup.luau:109-111
  ```
  local function trackEvent(sync: Instance)
  	S.eventOn = SkyEvent.on(sync)
  	table.insert(
  ```
  studio/npc/Life.server.luau:92
  ```
  -- The club event (phase 5q): while ServerStorage.<Kit.Npc.Event.folder>'s Event attribute is true, EventDancers
  ```
- Fix direction: Give "event on" one owner with an API both NPC systems call (like Crowd), have the sky write only through it, and update the header and README §14.
- Related: F4-18

### F4-15  Late guests cut at the gather limit leave the door sweep, so their swing doors are let go while they walk through
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed (the sweep misses them; whether a late guest is at a door is situational)
- Where: studio/npc/LifeVisits.luau:99-124 (releaseDoors walks only p.members and S.staff); studio/npc/LifeLeave.luau:108-125 (dropLate moves guests to p.lateGuests, but their gather walk keeps running)
- Scenario:
  - A late guest still walking out through UMBRA's or ECLIPSE's door had the door held by LifeWalk.go.
  - The next pass's releaseDoors no longer sees the guest and clears HoldOpen, so DoorSwing shuts the door on it.
  - The walk then blocks and ends in a reset (teleport), or the guest stands there until the party is removed.
- Evidence: studio/npc/LifeVisits.luau:108-115
  ```
  	for _, p in S.parties do
  		for _, m in p.members do
  			add(m)
  		end
  	end
  ```
- Fix direction: Include p.lateGuests in the sweep, or stop a late guest's walk (a Stand want) when it is cut, so it really does stand where it is.
- Related: F4-11

### F4-16  Experienced clubbers lose their near-booth places after their first dance stint
- Severity: Low
- Angle: Spec (brief 18 item 25)
- Confidence: Confirmed
- Where: studio/npc/LifeClub.luau:226-249 (clubCycle's re-pick); compare LifeSeek.luau:102 and LifeWarm.luau:81, where the first pick goes through takeSpot with the clubber preference
- Scenario: After each stint, clubCycle releases the spot and draws the next one uniformly from all free spots, so over a night-long stay the clubbers spread across the whole pit.
- Evidence: studio/npc/LifeClub.luau:242-244
  ```
  			local i = free[S.rng:NextInteger(1, #free)]
  			Claims.claim(set.key(i), r.party)
  			r.spot = i
  ```
- Fix direction: Use `takeSpot(free, r.clubber and set == PIT)` here too.
- Related: none

### F4-17  Per-Tick loops the efficiency fixes didn't cover: guards scan every player, and MoveTo is re-issued each Tick
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/npc/LifeCelebParty.luau:216-245 (Visit.guardStep, every Tick for each posted guard); :188 (followWant's MoveTo every Tick); studio/npc/LifeClub.luau:151-153 (a drifted dancer's `h:MoveTo(spot)` every Tick, same target)
- Scenario:
  - Up to 3 visits × 4 guards each do FindFirstChild, planOf and cm.sidestep (three new tables) per player, 5 times a second. With 30 players that is about 1,800 calls and 5,400 small allocations a second.
  - This is the review's A3 pattern, fixed in NpcCast but not here.
  - The MoveTo calls are the A2 pattern that NpcDrive fixed for walks.
- Evidence: studio/npc/LifeCelebParty.luau:231-235
  ```
  	for _, player in Players:GetPlayers() do
  		local r = player.Character and player.Character:FindFirstChild(N.Inst.HumanoidRootPart)
  		if r then
  			local x, y = planOf(r.Position)
  			local at = cm.sidestep({ px, py }, { sx, sy }, { x, y })
  ```
- Fix direction: Use CastFilter.playerRoots on the SenseTick, and route these MoveTo calls through NpcDrive.moveTo.
- Related: docs/reviews/2026-11-01-npc-efficiency.md A2, A3

### F4-18  LifeState names no writer per field, and several fields have three or four writers
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/npc/LifeState.luau:2-5 and :16-60. Writers:
  - S.held: LifeWalk.luau:85, LifeVisits.luau:118, LifeController.luau:87.
  - S.visitGroup: LifeVisits.luau:77/91, LifeFood.luau:234, LifeJobs.luau:276/284/293, LifeController.luau:98. It is keyed both by "Visit:"/"Bill:" strings and by party records.
  - S.q, S.kitchen and FoodBus.kitchen: made in LifeSetup.luau:89-91 and again in LifeController.luau:93-95.
  - S.cfg.FloorExclude[2]: rewritten every pass at LifeController.luau:146.
  - S.rideLoad: LifeFood and LifeWalkers. S.host: LifeSetup, LifeHost and LifeStaff.
- Scenario:
  - rules.md P6 asks the header to list each field's one writer. LifeState says only "Owner: the Life modules".
  - S.visitGroup mixes key kinds with different lifetimes: "Bill:" keys are cleared only on a new Building.
  - The book creation is duplicated in LifeSetup.books and newBuilding, and the two already differ: newBuilding doesn't replace S.pop or S.host.
- Evidence: studio/npc/LifeState.luau:2-5
  ```
  -- The house life's one shared state (6b3-L, the Life split): every value the Life modules share that is set at start
  -- or changes while the house runs, in one table. Owner: the Life modules of ServerScriptService.DalbitNpcs, started by
  -- Life.server.luau (LifeSetup.init fills the folders, the modules' values and the books; LifeController replaces the
  -- books on a new Building). No module keeps state of its own, and nothing lives in _G or shared.
  ```
- Fix direction: List one writer per field. Give each multi-writer field an owning module with functions, split visitGroup by meaning, and have newBuilding call LifeSetup's books.
- Related: docs/builders/b1.md, "LifeState.aboard … typed any" (known; covers the typing only)

### F4-19  Silent fallbacks where other systems are missing or fail
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/npc/LifeLinks.luau:139-147 (eatDrop), :51-62 (eventLookList), :68-88 (clubberLookList), :128-136 (streetGuests), :184-197 (liftCar's Arrived connect); studio/npc/LifeParties.luau:72-74 and :266-268 (pcall(ticket.done), pcall(p.depart.release))
- Scenario:
  - A failing Eat.drop leaves a despawned diner's held food in the food system's records, with no log.
  - A broken EventLooks or ClubberLookData module silently dresses the event dancers plain or the clubbers in house looks.
  - A failed ServiceLift.Arrived connection silently leaves every lower-floor tray on the ride timer.
  - Each of these breaks rules.md "No silent failures".
- Evidence: studio/npc/LifeLinks.luau:142-146
  ```
  	if module and m.npc then
  		pcall(function()
  			require(module).drop(m.npc.model)
  		end)
  	end
  ```
- Fix direction: Add a rate-limited warn on each failed pcall and each fallback taken.
- Related: none

### F4-20  Other systems are hard-required at load, against LifeLinks' "found on first use, nil where absent"
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/npc/LifeVisits.luau:27-29 (WaitForChild with no timeout for DalbitSound); studio/npc/LifeSetup.luau:27-28 and LifeLinks.luau:32-33 (direct ReplicatedStorage.DalbitSky.X requires); studio/npc/LifeDeps.luau:47 and :52 (WaitForChild with no timeout). Contract: LifeLinks.luau:2-3
- Scenario: Without the sound folder, Life.server hangs forever at load with no warning, for walla alone. Without DalbitSky it errors at load, so no NPC spawns at all.
- Evidence: studio/npc/LifeVisits.luau:27-29
  ```
  local SN = require(ReplicatedStorage:WaitForChild(BOOT.Sound):WaitForChild(BOOT.SoundNames)) :: SoundNamesT
  local Ambience =
  	require(ServerScriptService:WaitForChild(SN.Module.Folder):WaitForChild(SN.Module.Ambience)) :: AmbienceT
  ```
- Fix direction: Find these modules through first-use finders with a timeout and a warning, and skip walla or the event when they are absent.
- Related: none

### F4-21  Pure modules aren't --!strict, and state and count names are literals
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/npc/Population.luau:1 (no --!strict), :199, :222, :225 (literal "Order", "Wait", "Stay", "Gone", "Pay"); studio/npc/Clubbers.luau:1 and ClubSpots.luau:1 (no --!strict); studio/npc/NpcParty.luau:197, :233, :278, :298 (WalkStats count names as literals)
- Scenario: Population picks who goes home by typed state strings. Renaming a Machine state would quietly give no leavers, and players would stop getting tables back, with nothing failing.
- Evidence: studio/npc/Population.luau:199
  ```
  		if not p.early and not p.keep and (p.state == "Order" or p.state == "Wait" or p.state == "Stay") then
  ```
- Fix direction: Read Machine.STATE (Population already requires Machine), add --!strict with typed cfg shapes, and export the count names from WalkStats.
- Related: b1.md section-4 step 2 (the `:: any` requires across Life*: known, not re-reported)

### F4-22  The booking trail shows in ECLIPSE and UMBRA (anywhere on the two floors), but brief 38 answer 5 says it hides in the club
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/npc/HostTrail.luau:269-271; Kit.Party.Trail.Floors (studio/build/Kit.luau:13434)
- Scenario: answer 5 says "anywhere else (outside, the club, the street) ... it hides". The only hide rule is a height band from the lower floor to the main floor, and ECLIPSE is on the lower floor (`LifePlaces.CLUB_FLOOR = LOWER`, LifePlaces.luau:121). A booker who goes down to ECLIPSE or UMBRA keeps a live trail through the club.
- Evidence: HostTrail.luau:269-271
  ```
  	local low, high = Kit.world(0, 0, T.Floors[1]).Y, Kit.world(0, 0, T.Floors[2]).Y
  	if not TrailRules.onFloors(feet.Y, low, high, T.FloorSlack) then
  		hide(state, player, view)
  ```
- Fix direction: also hide while the feet are in the club's or UMBRA's zones, or confirm the reading with the user.
- Related: docs/prompts/38-booking-trail.md answer 5; README "hides off the two dining floors"

### F4-23  JOIN MY TABLE: the host leads an invitee only if they are already at the desk when they press JOIN
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/npc/HostDesk.luau:547-550 (the only lead for a Join hold; stepHolds :817-836 never leads)
- Scenario: DECISIONS b29-11 and the README say "the host leads them when they are at the desk". The card shows wherever the invitee is, so most press JOIN away from the desk. An invitee who then walks to the desk is never led.
- Evidence: HostDesk.luau:547-550
  ```
  	markLead({ player }, inv.key, chair)
  	if atDesk(player) then
  		lead(chair)
  	end
  ```
- Fix direction: in the holds phase, lead a Join member who reaches the desk and hasn't been led (a `led` flag on the hold), or record that the lead happens only at JOIN.
- Related: DECISIONS b29-11; brief 29 item 1

### F4-24  RELEASE while the booker's TABLE FOR N party is on its way leaves the rest of the party's table unclaimed
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/npc/HostDesk.luau:380-384 (assign), :747-751 (release); HostRules.luau:341-360
- Scenario:
  1. A (who booked ROOM 2) and C press TABLE FOR 2 and get ROOM 2's table (b29-20).
  2. Every seat is already the booking's, so all of the Party hold's claims fail.
  3. A presses RELEASE before they sit. `Claims.releaseAll(bookOwner)` frees the seats, and clearRoom drops A from the hold.
  4. C keeps the hold, LedTable and the marker, but the table is now free in Claims, so an NPC party may take it while C walks there.
- Evidence: HostDesk.luau:380-384 and :749-751
  ```
  	local owner = HostRules.hold("Party", { id = id, key = key })
  	local seats = m.Tables.seatsOf(key)
  	for _, seat in seats do
  		Claims.claim(seat, owner) -- a seat the party's own booking holds stays the booking's
  	end
  	if owner then
  		Claims.releaseAll(owner)
  ```
- Fix direction: after releasing the booking, let each surviving hold at the room's tables claim its now-free seats (or re-claim every pass, as holdRoom does).
- Related: brief 29 item 9 (correct for the booker); DECISIONS b29-20

### F4-25  BOOK and RELEASE are throttled separately, so one player can rebuild a room's plates and glow four times a second for everyone
- Severity: Low
- Angle: Trust and security
- Confidence: Confirmed
- Where: studio/npc/HostDesk.luau:914-920, :654-691 (relook), :643-651 (unlook); HostRules.luau:267-273
- Scenario: alternating book and release passes both throttles about twice a second. Each BOOK makes a CaseGlow SurfaceLight per screen fabric part and a SurfaceGui, TextLabel and washer per plate. Each RELEASE destroys them, unassigns the booker and rewrites the Rooms attributes. All of it replicates to every client, and the corridor flickers for everyone.
- Evidence: HostDesk.luau:916-920
  ```
  		if root and deskPoint and (root.Position - deskPoint.WorldPosition).Magnitude <= P.PromptDistance + P.PromptReach then
  			HostDesk.book(player, arg)
  		end
  	elseif action == "release" then
  		HostDesk.release(player)
  ```
- Fix direction: one per-player booking cooldown across BOOK and RELEASE.
- Related: F4-01

### F4-26  The seat and claim headers describe who writes Claims wrongly
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/npc/SeatPrompts.server.luau:42 (and :6); studio/npc/SeatPrompt.luau:2-3; studio/npc/Claims.luau:1-10
- Scenario: three headers misdescribe Claims:
  - SeatPrompts says "Nothing here writes Claims.", yet its lines 36-37 and the code at :205-206 and :220 claim and release the slide's seats. Line 6 calls the prompt "the default ProximityPrompt look", but HousePrompts restyles it.
  - SeatPrompt says Claims is "the one table Life and ClubLife write"; HostDesk and SeatPrompts write it too.
  - Claims' header never mentions HostRules' player-hold owners.
- Evidence: SeatPrompts.server.luau:42 and :205-206
  ```
  -- Nothing here writes Claims.
  	for _, s in bench.path do
  		Claims.claim(s, humanoid)
  ```
- Fix direction: correct the three headers.
- Related: none

### F4-27  The seat registry and seating rules aren't strict, and their cfg and plain-table APIs are untyped
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - no `--!strict`: Claims.luau:1, Seating.luau:1, SeatGroups.luau:1, SeatPrompt.luau:1, SeatMemo.luau:1;
  - untyped `cfg` in Seating and SeatGroups;
  - literals "HumanoidRootPart" (SeatGroups.luau:552, SeatPrompts.server.luau:162) and "Seat" (SeatGroups.luau:314, :626).
- Scenario: these five modules are the shared seat contract for Life, ClubLife, HostDesk and SeatPrompts. Nothing checks them across modules, so a renamed Kit.Npc field (SeatSlack, FreeTablesFloor) fails only at run time. b1.md lists only HostDesk, SeatPrompts.server and HouseRules as unstrict.
- Evidence: Seating.luau:77-79
  ```
  function Seating.required(tables: number, cfg): number
  	return math.min(tables, cfg.FreeTablesFloor)
  end
  ```
- Fix direction: migrate the five to `--!strict` with a typed Cfg and typed owners. Tests already exist.
- Related: b1.md strict list

### F4-28  The host desk drops a marker or a room's glow without a warning
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/npc/HostDesk.luau:289-294 (markLead), :669-679 (relook's screens)
- Scenario: when `Tables.partOf(key)` has no part, the party is held a table with no YOUR TABLE marker. When a booked room's screens chunk is missing, there's no glow. Neither is logged.
- Evidence: HostDesk.luau:290-294
  ```
  	local m = M()
  	local part = m.Tables.partOf(key)
  	if not part then
  		return
  	end
  ```
- Fix direction: warn once per key or room.
- Related: rules.md "No silent failures"

### F4-29  The trail's wave writes every stroke's Transparency every frame
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed (the cost is estimated)
- Where: studio/npc/client/TrailClient.client.luau:133-140, :157-159
- Scenario: Heartbeat writes two Parts per chevron each frame, up to 400 (MaxChevrons 200). A 120-stud path writes about 120 a frame, for a wave of 4 studs/s with a 10-stud wavelength.
- Evidence: TrailClient.client.luau:133-139
  ```
  local function flow()
  	local t = os.clock()
  	for i = 1, drawn do
  		local tr = TrailRules.transparency(alongs[i], t, CFG, false)
  		bars[2 * i - 1].Transparency = tr
  		bars[2 * i].Transparency = tr
  ```
- Fix direction: step the wave at 10-15 Hz, or write only on a changed step.
- Related: none

### F4-30  Players' tickets are posted in an area no server covers on ride-along floors, so a Carry that loses its rider is never taken again
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/npc/LifeFood.luau:169 (order), 197 (move); compare 229 (bill) and studio/npc/LifeJobs.luau:248-252 (resolve); studio/npc/Kitchen.luau:501, 512-514 (split clears the rider), 207-209 (post's taker is t.rider)
- Scenario: for a Sky Garden table (or the jeongja, place "Jeongja"), `area` is that group's zone, which no roster entry covers, and `zone = area or ...` keeps it. bill() and LifeJobs.resolve choose RideZone when the area isn't served. The ticket's Carry works only because it is posted already taken by the rider (t.rider). If the rider is lost, the Carry is posted open in an unserved zone, and no server takes it until the meal closes. Two paths lose the rider: Kitchen.split of a riding ticket clears `n.rider`, so the ride timer posts n's Carry with no taker; and Staff.handle gives the job back when a rider's table walk fails after its reset.
- Evidence: studio/npc/LifeFood.luau:169 `zone = area or Kitchen.lane(Food.FOOD, place) or (rides and Food.FOOD.RideZone),` vs :229 `local zone = if area and served[area] then area elseif rides then Food.FOOD.RideZone else nil`
- Fix direction: choose the zone as bill() does (the area only when `served[area]`, else RideZone with the ride floor), in one shared helper for order, move, bill and LifeJobs.resolve.
- Related: F4-07 (split), F4-04

### F4-31  A player's CHECK bill is never dropped when the player stands up or leaves, though the header and contract say it is
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/npc/LifeFood.luau:226-245 (bill posts; the only drop of a bill key is the next CHECK, at :235); studio/npc/Staff.luau:9-13 (header); docs/detail-notes/6b/interfaces.md:262
- Scenario: a player presses CHECK and walks away (item 41's stand after a CHECK). The Bill job stays on the queue at Priority.Bill, above every other job. It turns a walking server (Staff's preemption). On a ride-along floor it sends a main-floor server up the service lift and back to present a bill to an empty seat. Service.drop is called for a bill key only by the next CHECK at the same table, so standing or leaving never drops it, and a second CHECK sends a second rider. The header's "dropped on the way (a new CHECK, the guest left)" describes something the code doesn't do.
- Evidence: studio/npc/LifeFood.luau:233-236
  ```
  	local key = N.Key.Bill .. g.key
  	S.visitGroup[key] = g
  	Service.drop(S.q, key)
  	Service.post(
  ```
- Fix direction: add a bill cancel to FoodBus, or drop the Bill key when the table's visit ends (as LifeVisits drops a Visit). Make the header and interfaces.md match the code.
- Related: none

### F4-32  serverStep marks the state change as seen before building the walk, so an error there leaves the server with no walk, holding its job
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed for the structure; the trigger needs an error in that span
- Where: studio/npc/LifeStaff.luau:262-300
- Scenario: `s.since = s.m.since` is written first. Then come the unload bookkeeping, LifeSpeech.speakJob (StaffSpeech, carryLine and the menu lookups) and serverWant (approach box queries, FoodBus.route), and only then `s.want`. If anything in between throws, the controller's pcall warns once. On every later pass `s.m.since == s.since`, so no walk is planned again. The server stays in ToTable, ToPickup or Returning with no want and no Arrived or Failed, holding its job until the job goes away. A table job or a player's Carry is then never released.
- Evidence: studio/npc/LifeStaff.luau:262-263, 297
  ```
  	if s.m.since ~= s.since then
  		s.since = s.m.since
  ...
  		s.want = goal and serverWant(s, goal) or nil
  ```
- Fix direction: set `s.since` only after the new want is built, or reset it on the error path, so a failed plan is retried on the next pass.
- Related: F4-51

### F4-33  Kitchen.luau and StaffBus.luau are not --!strict, and Kitchen writes its kinds, stages and states as literals
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/npc/Kitchen.luau:1, 174-189, 196-204, 401-424, 570; studio/npc/StaffBus.luau:1
- Scenario: the project rules ask for `--!strict` and names from a constant table. Kitchen posts "Cook", "Plate", "Lift" and "Carry" instead of using Service.KIND. It compares the stages "held", "cook", "plate", "lift", "ride" and "carry" as bare strings, and LifeNames.Stage.Ride = "ride" copies one of them by hand. Kitchen.STATES is a plain list, not a names table. Renaming a kind or stage would break with no type error.
- Evidence: studio/npc/Kitchen.luau:195-197
  ```
  	if t.stage == "cook" then
  		kind, zone, duration = "Cook", t.lane, t.cookTime
  	elseif t.stage == "plate" then
  ```
- Fix direction: add `--!strict` to both files, read kinds from Service.KIND, and export a frozen STAGE names table for LifeNames to use.
- Related: none

### F4-34  The contract's FoodBus.trayForJob and StaffBus.clockIn have no runtime caller
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/npc/FoodBus.luau:66-69, 75-79, 164; studio/npc/LifeJobs.luau:23-25, 553-577 (holdStep builds Kit.Npc.JobProps blocks instead); docs/detail-notes/6b/interfaces.md:739-748; studio/npc/StaffBus.luau:5-8, studio/npc/LifeFood.luau:459-491
- Scenario: interfaces.md C6 says the SwapGrate and ReplaceWater taker carries the tray from `FoodBus.trayForJob` (the food side's full steel bottle or clean grate), and that `setDown(job, tray)` takes the job record. The food side fills both (Food.server.luau:276), but Life never calls trayForJob: the server holds LifeJobs' block prop instead. Two maintained versions of "what the server holds" now disagree with the contract. StaffBus.clockIn is similar: LifeFood fills it, but nothing in the repo calls it (only clockOut, from LifeHost when a player leaves). Clock-in is dead code with its own parking thread.
- Evidence: studio/npc/FoodBus.luau:164 `FoodBus.trayForJob = nil :: ((kind: string, key: string, spotId: string?) -> { any })?`. A grep finds only this definition and the fill at Food.server.luau:276.
- Fix direction: either have LifeJobs call trayForJob for the fetch kinds, or remove it and the setDown(job) branch from the contract. Mark clockIn as a 6c hook not yet wired, or remove it.
- Related: none

### F4-35  LifeTidy re-resolves every table with empties on every pass, the uncovered ones forever, through full scans of the seat groups
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/npc/LifeTidy.luau:156-176, 194-212; studio/npc/LifeJobs.luau:128-158, 216-232; studio/npc/LifeFood.luau:133-140
- Scenario: on each controller pass with any idle server, LifeTidy builds a fresh `placings` cache and calls LifeJobs.resolve for every key with empties. Each resolve runs seatAt (three FindFirstChild calls and a GetChildren), then Food.orderAt's `table.find` over every group's seats (about 650 seats). For a key whose spots carry no Seat link (Open tables), groupSeat also calls FoodBus.placeOf on every group. A key nobody covers goes into `placings.none` for that pass only, so it is resolved again every second while its glass stays, and warned every JobWarnGap.
- Evidence: studio/npc/LifeTidy.luau:206 `local placings: Placings = { at = {}, none = {} }` (made in every LifeTidy.step)
- Fix direction: keep the placings across passes, invalidated on a new Building or a roster change, and index each seat to its group once at scan time.
- Related: F4-37

### F4-36  kitchenStep's service-car load and unload pcalls swallow errors with no warning
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/npc/LifeFood.luau:391, 408-418
- Scenario: `pcall(lift.load, ...)` and `pcall(lift.unload, ...)` are retried every pass. When either throws (the ServiceLift API changed, a bad model), `ok` is false and nothing is warned. The tray then sits on the rack or waits for it, with S.toUnload and S.aboard holding it, and is retried silently once a second for as long as the error lasts. This breaks the project rule "no silent failures".
- Evidence: studio/npc/LifeFood.luau:408-409
  ```
  			local ok, model = pcall(lift.unload, tostring(id))
  			if ok and model then
  ```
- Fix direction: warn the error through a rate-limited warning, per ticket or per reason, as LifeFood's own `release` already does for aboard and release.
- Related: none

### F4-37  A server's table walk re-plans every seat's approaches and room checks for each job (the efficiency review's B1 bullet for LifeStaff is unchanged)
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/npc/LifeStaff.luau:129-181
- Scenario: each time a server enters ToTable, and again when a ticket move replans its walk, serverWant runs synchronously in the controller pass. For each seat of the group it calls NpcWalk.approaches (one or two box queries per candidate, up to rings of 16 by 4 when a side has no room), casts a floorBy ray and runs a clear check. It then runs one more `clear(p, wide)` box query for every point found. On a six- to twelve-seat table that is dozens of spatial queries per job. The 540a7724 fix (BenchMemo) covers guests sitting down; this bullet of B1 still applies.
- Evidence: studio/npc/LifeStaff.luau:137, 172
  ```
  				local near = NpcWalk.approaches(seat, S.cfg)
  ...
  			table.insert(if NpcWalk.clear(p, S.cfg, wide) then roomy else tight, p)
  ```
- Fix direction: cache each group's serve points (behind and beside, split by room) at scan time or with a short expiry, and only sort them by distance per job.
- Related: docs/reviews/2026-11-01-npc-efficiency.md B1 ("A server's table want runs approaches ... LifeStaff.luau:133-171")

### F4-38  LifeWalk.go's NoPath retries are budgeted from the first try's start, so a long walk that hits NoPath near its end gets no retry
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed (the arithmetic)
- Where: LifeWalk.luau:169 and 188; HouseRules.luau:600-606
- Scenario:
  - The retry window is measured from the first try's start, so it includes all the walking time.
  - Take a 30 s walk that re-plans beside a lift lobby while the navmesh rebuilds round a car that moved.
  - After its one stepBack and one stepOut, `left <= 0`: no retry. It gives up and is set onto its place (a teleport).
- Evidence: HouseRules.luau:600-605:
  ```
  function HouseRules.retryWait(tries: number, elapsed: number, cfg): number?
      local left = cfg.StuckTime - elapsed
      if left <= 0 then
          return nil
      end
      return math.min(cfg.BlockedTime * 2 ^ (tries - 1), left)
  ```
  and LifeWalk.luau:188: `local wait = HouseRules.retryWait(tries, os.clock() - since, C)`
- Fix direction: start the window at the first NoPath return, not at go's start.
- Related: DECISIONS 6a-32, 24-2.

### F4-39  Walking's floor and room queries still build their filter params per call
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: NpcCast.luau:59-63 and 121-129; NpcApproach.luau:124-129
- Scenario:
  - The A3 fix shares params for castPast and for box queries past players.
  - But floorUnder still makes a new RaycastParams and copies FloorExclude into it on every call. So does `clear` without pastPlayers, with an OverlapParams.
  - floorUnder runs per waypoint and per steered sense (fits), per waypoint in pocket() after every plan, and in roomNear and LifeGeo.snap.
  - NpcApproach's `fit` runs `clear(p)` and then `clear(p, wide)`, though the wide box contains the narrow one. That is up to 68 candidates per approaches call.
- Evidence: NpcCast.luau:60-62:
  ```
  local rayParams = RaycastParams.new()
  rayParams.FilterType = Enum.RaycastFilterType.Exclude
  rayParams.FilterDescendantsInstances = cfg.FloorExclude
  ```
- Fix direction: keep a per-cfg floor RaycastParams and a plain OverlapParams in CastFilter. Check the agent's box first.
- Related: efficiency review A3.

### F4-40  NpcSense's shared body and zone caches ignore which cfg built them
- Severity: Low
- Angle: Design
- Confidence: Confirmed (latent: today every cfg with manners is a Kit.Npc clone)
- Where: NpcSense.luau:126-145, 147-150, 227-242
- Scenario:
  - One module-level `near` is rebuilt each SenseTick from the first caller's Tag, Busy and Carry attributes and Cell.
  - Later walkers read it with their own Cell.
  - A cfg with another Tag or Cell would see the wrong bodies, depending on which thread asks first.
- Evidence: NpcSense.luau:128-136:
  ```
  if now - near.at < M.SenseTick then
      return near.cells
  end
  near.at = now
  ...
  for _, model in tagged:GetTagged(cfg.Tag) do
  ```
- Fix direction: key the caches by Tag and Cell, or assert that every cfg reaching them shares them.
- Related: none.

### F4-41  Project-rule breaks across the walking and looks modules
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where:
  - Not `--!strict`: NpcManners, NpcFormation, NpcLooks, Garments, HouseLooks, HouseLookData.
  - Literal strings in HouseRules:
    - :238-246 N/S/E/W;
    - :145 Arrived/Failed;
    - :726-729, Machine's event and state names copied as literals;
    - :767-772 Vip/Stand/Pit;
    - :788 Photo;
    - :810-815 Party/Seat/Club/Stand.
  - Garments' rig part names written inline.
  - HouseLooks.luau:278-282, module names inline.
  - LifeWalk.luau:451, `GetService("RunService")` inline.
  - NpcBody.luau:268-270, a silent pcall around SetNetworkOwner.
  - HouseLooks.luau:278-282 and LifePoses.luau:33-35, WaitForChild with no timeout at module load.
  - `:: any` requires (known: section-4 step 2).
- Scenario:
  - A Machine event rename breaks HouseRules.warm only at run time.
  - A failed ownership call leaves no trace for b1's ownership check.
- Evidence: HouseRules.luau:726-729:
  ```
  for _, event in { "Arrived", "Greeted", "Found", "Arrived", "OrderTaken", "Served" } do
      Machine.handle(party, event, now, cfg, rng)
  end
  assert(party.state == "Stay", "HouseRules.warm: the party did not reach its stay (" .. party.state .. ")")
  ```
- Fix direction:
  - Read Machine.Event and Machine.State and a names table instead of the literals.
  - Make the six modules strict.
  - Warn on an unexpected SetNetworkOwner failure.
  - Give the load-time waits a timeout.
- Related: b1.md (NpcWalk and HouseRules not strict; section-4 step 2).

### F4-42  The host desk's remote handler matches literal verbs, while Kit.Party.Verbs names them and the clients send through it
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/npc/HostDesk.luau:903, 914, 919, 921, 926, 928. Names: studio/build/Kit.luau:13309-13319 (Kit.Party.Verbs). HostDesk itself uses P.Verbs.Lead at :324, and the clients use P.Verbs (studio/npc/client/DeskPanel.client.luau:52, PartyHud.client.luau:67).
- Scenario: renaming a verb in Kit.Party.Verbs (Book, say) changes what DeskPanel sends but not what onMessage compares. BOOK then silently stops working: the message passes the throttle, matches no branch, and nothing warns. rules.md "No magic strings" names string comparisons explicitly, and the gate can't count them (F14-01). The known item at b1.md:188-189 covers HostDesk's hold kinds and refusal reasons, not these verbs.
- Evidence: studio/npc/HostDesk.luau:903, 914, 919, then studio/build/Kit.luau:13309
  ```
  	if action == "table" then
  	elseif action == "book" and type(arg) == "string" then
  	elseif action == "release" then
  	-- the remote's verbs (the first argument), each named once here
  ```
- Fix direction: compare against P.Verbs.*. A dispatch table keyed by P.Verbs values also gives F4-01's "drop unknown actions before the throttle". Warn once on an unknown verb.
- Related: F4-01; docs/builders/b1.md:188-189
- Source: handoff from scope 14

### F4-43  The DESK panel writes the faint BOOK's TextTransparency and ring Transparency directly, outside HudText's roles
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/npc/client/DeskPanel.client.luau:196-198 (the header at :17-18 describes it); rule: docs/ops/rules.md:335; value: studio/build/Kit.luau:13338-13341 (Kit.Party.BookUnavailableTransparency)
- Scenario: the user asked for the unavailable BOOK at 40% (0.6), against the Unavailable role's 0.8 (Kit.luau:417). DeskPanel paints the Unavailable state through HudChips.state, then overwrites the label's and the ring's transparency by hand. It holds today, because each render repaints the state first and there is no tween. But the look lives outside Kit.Display's roles, against "no client sets TextColor3, TextTransparency or a stroke directly". A tweened HudChips.state (the API takes a TweenInfo) would finish after the direct write and undo it. The gate misses this chained write (F14-06).
- Evidence: studio/npc/client/DeskPanel.client.luau:196-198
  ```
  		if look.faint then
  			r.chip.label.TextTransparency = P.BookUnavailableTransparency
  			r.chip.ring.Transparency = P.BookUnavailableTransparency
  ```
- Fix direction: add the faint look as a text and ring role in Kit.Display (or as a HudChips state), so HudChips.state paints it.
- Related: F14-06; docs/builders/b1.md:118 (the user's 40%)
- Source: handoff from scope 14

### F4-44  A star sent home mid guest set is driven by the house and the club at once
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Likely (follows from GuestSet's contract; the HEXA Play run did not test the send-home mid-set)
- Where: studio/npc/LifeCelebParty.luau:618-633 (Visit.takeBack); studio/npc/LifePartyStep.luau:72-75 (called on entering Leave); studio/npc/LifeController.luau:232-233 (visit.home leads to Leave); club side: studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:185-202 (sendHome calls GuestSet.stop), studio/club/GuestSet.luau:21-23
- Scenario:
  - STAFF sends HEXA home during his guest set, and CelebRuntime calls GuestSet.stop.
  - Per GuestSet's contract, the club then ends the set: "the deck handed back, the body walked out to the hand-over point and given back". So ClubLife keeps driving the body through its scripted legs.
  - Within a second, Life's pass sees `visit.home` and sends the party Leave.
  - Visit.takeBack clears `m.lent` at once, without checking GuestSet.showing.
  - The house's walker then idles the body (base tracks, overlay off) and starts its gather walk (MoveTo and re-plans) while the club is still moving it.
  - The two drivers fight: jitter, scripted pivot moves against the house's path, and possibly a reset (teleport) onto the lobby spot.
- Evidence: studio/npc/LifeCelebParty.luau:618-622
  ```
  function Visit.takeBack(p: Party)
  	for _, m in p.members do
  		if m.lent ~= nil then
  			m.lent = nil
  			warn("LifeCelebParty: " .. tostring(m.name) .. " taken back from the club as its party leaves")
  ```
- Fix direction: Keep a lent body lent until the club gives it back (GuestSet.showing false, through the celeb handle). The gather goes on without it, and the star joins once it is given back.
- Related: F4-06; docs/DIRECTOR-HANDOFF.md, HEXA Play run, "Not run: the send-home mid-set"

### F4-45  The host desk searches the whole Building recursively twice a second to find its tablet
- Severity: Low
- Angle: Efficiency
- Confidence: Likely (the cost depends on where HostDeskTop falls in descendant order)
- Where: studio/npc/HostDesk.luau:171-177 and :203-207 (the "desk" phase of every pass, :878; Kit.Party.Tick is 0.5)
- Scenario: each pass, `deskTablet()` calls `building:FindFirstChild(P.DeskChunk, true)` over a Building of about 50k parts, only to confirm that the tablet holding its Attachment is still there.
- Evidence: HostDesk.luau:174 and :204-206
  ```
  	local chunk = building and building:FindFirstChild(P.DeskChunk, true)
  ...
  	local tablet = deskTablet()
  	local want = tablet or workspace.Terrain
  	if deskPoint and deskPoint.Parent == want then
  ```
- Fix direction: cache the tablet, and search again only when it leaves the Workspace or the Building instance changes.
- Related: none

### F4-46  The DESK panel never closes on walk-away when it opens with the player already out of the prompt's range
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (it depends on PromptHidden having fired before the watch connects)
- Where: studio/npc/client/DeskPanel.client.luau:245-249, :255-274
- Scenario: the player presses DESK while walking past. The "desk" reply arrives a round trip later. By then the player is past PromptDistance, so PromptHidden has already fired, but still inside PromptDistance + PromptReach, so `walkedOff` is false. The watch waits for a PromptHidden that won't come, and the panel stays open across the hall.
- Evidence: DeskPanel.client.luau:261-264 and :271-273
  ```
  	if walkedOff(at) then
  		task.defer(edge.close)
  		return
  	end
  	openScope:add(prompt.PromptHidden:Connect(function()
  		edge.close()
  	end))
  ```
- Fix direction: track the prompt's shown state from PromptShown and PromptHidden for the whole session and close at open when it isn't shown, or make `walkedOff` use PromptDistance.
- Related: docs/reviews/2026-11-01-hud-club-lifts-npc.md L5

### F4-47  Posted workers re-greet a guest each time it crosses PostReach, because there is no hysteresis
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (depends on where guests linger relative to a post)
- Where: studio/npc/LifeSpeech.luau:117-140
- Scenario: a guest's "visit" ends the moment its root is more than PostReach (10 studs) from the post. A guest standing about 10 studs away flips in and out of range, and is greeted again on each re-entry ("Welcome to ECLIPSE" every 6 s, within the floor cap). Examples: a lift-hall queue, a dancer drifting at ECLIPSE's door, a diner shifting near the end of a bar. The repeats use up the floor's 5 lines per 10 s, which delivery lines and goodbyes need.
- Evidence: studio/npc/LifeSpeech.luau:134-137
  ```
  		if (root.Position - at).Magnitude > SPEECH.PostReach then
  			seen[key] = nil
  		elseif seen[key] == nil and StaffSpeech.say(r.npc.model, action) then
  			seen[key] = true
  ```
- Fix direction: forget a guest only past a larger leave radius (PostReach plus a margin in Kit.Npc.Speech), or after it has been out of reach for some seconds.
- Related: none

### F4-48  A walk keeps running on a despawned body until StuckTime, then warns a false "Stuck" line and a set-onto
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Likely (assumes reads, MoveTo and casts on a destroyed model don't raise)
- Where:
  - studio/npc/NpcWalk.luau:740-751 (the loop checks only keep() and reach)
  - studio/npc/LifeWalk.luau:200 and 537-538
  - The despawn is LifeParties.luau:92-97 (other scope).
- Scenario:
  - Late guests at a leaving party's gather limit are mid-walk by definition, and they are destroyed.
  - keep() still answers true, because `r.want` is unchanged. The frozen root makes no progress for 8 s.
  - The walk then gives up as Stuck. go warns a WalkFail Stuck line for a body that's gone, and walkWant's reset warns "set onto its place (Gather)".
  - Meanwhile the dead model sits in NpcSense's `walking` set, a ghost body others avoid.
  - These are the Gather/Regroup lines b1 reads to diagnose walk failures.
- Evidence: NpcWalk.luau:740-748:
  ```
  while not blocked do
      if keep and not keep() then
  ...
      if (flat(npc.root.Position) - flat(goal)).Magnitude <= reach then
  ```
- Fix direction: return Halted once `npc.model.Parent == nil`, checked in the loop and before each plan. Have go and walkWant skip reportFail and the reset when `r.dead`.
- Related: b1.md "Walk-failure follow-ups"; "GuestSet isn't told when a straggler is despawned".

### F4-49  Seat walks can't be halted: a party whose table is taken mid-walk still walks there and waits up to RegroupWait beside the player
- Severity: Low
- Angle: Spec
- Confidence: Likely (the path is traced; it happens when a player sits by touch, since the Sit prompt is hidden on NPC-claimed seats)
- Where: studio/npc/LifeWalk.luau:344-346 and 368-374; LifeWalkers.luau:196-202
- Scenario:
  - toSeatsStep sees Taken and gives the guests new Seat wants.
  - But the running Seat walk has keep = nil, so each guest finishes walking to the taken table.
  - sitAt then waits up to 4 s while `seat.Occupant` is set, and returns false.
  - Only then does walkerLoop start the new want. Brief 29 item 7 says the party "picks another free table ... and walks there".
- Evidence: LifeWalk.luau:344-345 and 368-373:
  ```
  for k = 1, math.min(#points, C.TargetTries) do
      if go(r, points[k], C.SitReach, to, nil, opts) then
  ...
  local stop = os.clock() + C.RegroupWait
  while blocked() and os.clock() < stop do
      task.wait(C.Tick)
  end
  if seat.Occupant then
  ```
- Fix direction: give Seat wants a halt-style keep (`r.want == want`), passed to go and to the wait.
- Related: brief 29 item 7; Machine.luau:18-21.

### F4-50  If restoring the host after a lead throws, the host stays "leading" for good: no more bows and no more leads
- Severity: Low
- Angle: Error handling and observability
- Confidence: Speculative (it needs hold or animate to throw on a still-parented host)
- Where: studio/npc/LifeHost.luau:95-116
- Scenario: the walk runs inside a pcall; the restore and `S.host.leading = false` run outside it. If either throws, hostStep skips every bow (:62) and setLeader returns false (:89) for the rest of the server's life, so every party is sent rather than led.
- Evidence: LifeHost.luau:112-116
  ```
  				if npc.model.Parent then
  					hold(npc, true)
  					animate(npc)
  				end
  				S.host.leading = false
  ```
- Fix direction: clear the flag first, or move the restore inside the pcall.
- Related: none

### F4-51  A staff body that is lost or removed is never replaced, and its record keeps taking jobs
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Speculative (depends on a staff body being removed or lost at run time)
- Where: studio/npc/LifeStaff.luau:428-473 (spawned once), studio/npc/LifeController.luau:260-266 (every non-retired server stepped), studio/npc/LifeWalkers.luau:192 (the walker thread ends when the model leaves the DataModel), studio/npc/LifeWalk.luau:206-214 (lose sets r.lost; only guest code reads it)
- Scenario: guests whose body is lost are removed (LifeParties reads m.lost), but staff have no such path. A server whose model is removed from the workspace still runs Staff.update every pass: it takes the best job, enters ToTable, and gets a want that no walker thread runs, so the job is held forever. A lost server (r.lost after a set-onto that didn't take) keeps working with a body the house no longer controls.
- Evidence: studio/npc/LifeController.luau:260-262
  ```
  	for _, s in S.servers do
  		if not s.retired then
  			local ok, err = pcall(serverStep, s, now)
  ```
- Fix direction: in serverStep, treat a server with no live model (or with r.lost) as gone: give its jobs back, empty its hand, and respawn it at its post, or retire it with a warning.
- Related: F4-32

### F4-52  A tray gripped mid-walk joins the body's assembly without the server claiming network ownership again
- Severity: Low
- Angle: Brittleness
- Confidence: Speculative (depends on whether welding into a server-owned assembly resets SetNetworkOwner(nil))
- Where: studio/npc/LifeJobs.luau:496-507 (grip welds and parents the trays), studio/npc/TrayCarry.luau:355-361 (handStep re-grips whenever its sets change), studio/npc/NpcBody.luau:267-271 (own is called only at enter, at hold, and at each walk's start)
- Scenario: most grips happen in the same pass as a state change, before the walker thread starts the new walk, and that walk's NpcBody.hold(false) claims ownership again. A lower-floor or ride-along server leaving the pickup is different. Its walk starts while the tray is still on the service car (TrayCarry.ready is false), and the tray is gripped a pass later, mid-walk, with no own(). If the engine resets ownership when the assembly changes, the nearest player's client simulates the walking server and its tray.
- Evidence: studio/npc/LifeJobs.luau:502-505
  ```
  		local weld = weldAt(hand, board, C.TrayHold)
  		for _, tray in trays do
  			tray.Parent = s.npc.model
  		end
  ```
- Fix direction: call NpcBody.own(s.npc) after every grip and unweld in trayOps; it is cheap and idempotent.
- Related: docs/reviews/2026-11-01-npc-efficiency.md "Passing note for b1 (ownership)"; b1.md (ownership ruled out by a one-player measurement)

### F4-53  Stale or dead contract lines
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where:
  - studio/npc/Life.server.luau:98 says the count is "written each pass"; it is now written on change (LifeController.luau:171-173).
  - studio/npc/LifeWarm.luau:4-5 and :114-115: a warm party "in Wait orders", but HouseRules.warm asserts every warm party reaches Stay (HouseRules.luau:729), so the branch is dead.
  - studio/npc/Machine.luau:38 says handle returns "true when the state changed", but Leave in Pay returns true with the state unchanged (:217-223).
- Evidence: studio/npc/LifeWarm.luau:114-115
  ```
  				if p.state == State.Wait then
  					Food.orderFood(p, now)
  ```
- Fix direction: Correct the three lines and remove the dead branch.
- Related: none

### F4-54  README section 14 says 23 staff, but the roster has 24
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/Workspace.README.lua:2899; studio/build/Kit.luau:8846-8908 (24 `{ name = ...}` entries, CartBartender last)
- Scenario: a maintainer working out the body count reads 23 in the README; the efficiency review used 24.
- Evidence: studio/Workspace.README.lua:2899 `Workspace.DalbitHouse            the customers and the 23 staff, scaled`
- Fix direction: say 24, or "every Kit.Npc.Staff entry".
- Related: none

### F4-55  Stale contract lines in the scope's headers
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where:
  - HouseLooks.luau:8-9: the uniform list leaves out CartBar.
  - NpcWalk.luau:154: "raycasts (floorUnder's, floorBy's and roomNear's)", but castPast counts every cast.
  - NpcWalk.luau:120-122 and 484-545: the Rays budget. steer spends at most 3 of 6, so `budget >= 3` (line 545) is always true and Kit's "past it a check fails safe" never happens. The sight rays and the player sidestep's fits queries sit outside the budget.
- Scenario: a maintainer trusts a cast cap and a count the code doesn't keep.
- Evidence: NpcWalk.luau:545: `sv.fit = budget >= 3`
- Fix direction: fix the three header lines; drop the budget, or count every cast.
- Related: none.

## Coverage

### Scope 4a


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/npc/Life.server.luau | 220 | full | header contract checked against the Life* modules |
| studio/npc/LifeController.luau | 344 | full | the pass, newBuilding, teardown |
| studio/npc/LifeState.luau | 191 | full | field writers mapped by grep across studio/npc (inventory) |
| studio/npc/LifeSetup.luau | 169 | full | |
| studio/npc/LifeDeps.luau | 56 | full | |
| studio/npc/LifeNames.luau | 155 | full | |
| studio/npc/Machine.luau | 346 | full | state graph traced against LifePartyStep and the step modules |
| studio/npc/LifeParties.luau | 483 | full | |
| studio/npc/LifePartyStep.luau | 156 | full | |
| studio/npc/LifeArrive.luau | 346 | full | ArriveLimit traced against Lifts.arrive / ticket.ready waits |
| studio/npc/LifeLeave.luau | 393 | full | |
| studio/npc/LifeSeek.luau | 248 | full | |
| studio/npc/LifeVisits.luau | 129 | full | |
| studio/npc/LifeWarm.luau | 148 | full | |
| studio/npc/LifeLinks.luau | 202 | full | |
| studio/npc/LifeBuilding.luau | 64 | full | |
| studio/npc/LifeGeo.luau | 85 | full | |
| studio/npc/NpcParty.luau | 355 | full | lagging release checked in NpcWalk.luau:619 (cleared) |
| studio/npc/Population.luau | 257 | full | |
| studio/npc/FriendCache.luau | 60 | full | B4 fix verified with HostDesk.luau:783-788, 1132 |
| studio/npc/LifeCelebParty.luau | 780 | full | |
| studio/npc/LifeClub.luau | 265 | full | |
| studio/npc/Clubbers.luau | 106 | full | |
| studio/npc/ClubSpots.luau | 106 | full | |
| studio/npc/Crowd.luau | 76 | full | |
| studio/npc/CrowdRules.luau | 33 | full | |

##### Other files read for context (not reviewed for findings)

- studio/npc: LifeWalkers.luau (full), LifeWalk.luau (go, holdDoors, benchOf, takeSeat, walkWant), LifePlaces.luau
  (module tables 70-140, 262-300), LifeHost.luau (36-127), LifeFood.luau (bill 220-245, FOOD), HouseRules.luau
  (regroup, lateGuests, warm, rejoin, fansOf, clearStands, visits), SeatGroups.luau (view 546-610), Seating.luau
  (taken), Claims.luau (full), CastFilter.luau (header), NpcDrive.luau (rate/speed/moveTo), NpcWalk.luau (WHY,
  leader pace 556-561, inFormation 610-640), NpcBody.luau (grep animate), WalkStats.luau (header), TicketGroups.luau
  (full), HostDesk.luau (friends 775-790, PlayerRemoving 1120-1140), Service.luau (JOB), CastFilter.
- studio/services/ServerScriptService/DalbitCeleb: CelebRuntime.luau (start 120-160, stopSet/railBack 177-205,
  entered/gone 252-280, stands 293-310, interact 425-440, chef 525-550, guest set 690-760), CelebRules.luau (cast
  440-494).
- studio/club: GuestSet.luau (header, showing/show), ClubLifeSetup.luau (event read, grep).
- studio/lifts/Lifts.luau (arrive 1264-1340, depart waits), studio/streets/StreetGuests.luau,
  studio/sky/Sky.server.luau (crowd 578-592, club state / event 615-676), studio/sky/client/SkyEvent.luau,
  SkyClock.eventOn.
- studio/build/Kit.luau: Kit.Npc sections (8614-8820, 9173, 9334-9467), Kit.Lifts holds (7160-7215, 7254),
  Kit.ClubLife Event (5575), Kit.Celeb pose/kitchen names (12701-12850) by grep.
- Tests: studio/npc/tests/run.luau (test list, evening sim header), life.luau (test list), kit.luau:827-830,
  prunes.luau (grep), steer.luau (grep).
- default.project.json (ServerStorage and ServerScriptService mappings).

##### Known items and spec read

- Brief: the review's shared brief, REVIEW_INSTRUCTIONS.md.
- CLAUDE.md "For everyone" and "Architecture map"; docs/ops/rules.md "Values have one home", "Code quality",
  "Architecture patterns".
- docs/DIRECTOR-HANDOFF.md (all); docs/builders/b1.md (all).
- docs/reviews/2026-11-01-npc-efficiency.md (all; no separate appended-answers section in the file, the fixes are
  recorded in b1.md "540a7724": A2, A3, A4, B1, B4, B5 fixed, A1 not). Checked in code: A2 (NpcDrive.rate/speed/
  moveTo), A3/A4 (CastFilter snapshot and BodyFolders), B1 (LifeWalk.benchOf + BenchMemo, LifeSeek.luau:148),
  B4 (TicketGroups.prune at LifeFood.luau:344; FriendCache.forget at HostDesk.luau:1132): all fixed as claimed.
  B5 is LifeStaff (scope 4c), not checked.
- docs/reviews/2026-11-01-hud-club-lifts-npc.md: headings and the NPC lines (all client-side, scope 4b).
- studio/Workspace.README.lua §14 HOUSE LIFE (2848-3311) in full; the ECLIPSE "Club event" lines (2486-2505).
  §13 MOTION was not read beyond grep: nothing in it is cited by this scope's code.
- docs/prompts/29-6c2-party-seating-and-booking.md items 5-9; docs/prompts/24-npc-nopath.md items 6-8.

### Scope 4b


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/npc/Seating.luau | 185 | full | not strict (F4-27) |
| studio/npc/SeatGroups.luau | 725 | full | not strict (F4-27) |
| studio/npc/Claims.luau | 105 | full | not strict; header misses the player holds (F4-26) |
| studio/npc/SeatPrompts.server.luau | 413 | full | not strict (known, b1.md); stale header (F4-26) |
| studio/npc/SeatPrompt.luau | 92 | full | not strict; header says only Life and ClubLife write Claims (F4-26) |
| studio/npc/SeatMemo.luau | 50 | full | not strict; weak keys are fine (seats are held strongly by S.groups and SeatPrompts.prompts) |
| studio/npc/BenchMemo.luau | 49 | full | clean |
| studio/npc/HostDesk.luau | 1150 | full | over the split rule and not strict: known (b1.md "HostDesk.luau is 1,153 lines ... split before adding"); literals known; F4-01, 02, 04, 05, 06, 08, 11 |
| studio/npc/HostDeskRun.server.luau | 4 | full | clean |
| studio/npc/HostTrail.luau | 376 | full | F4-22 |
| studio/npc/HostRules.luau | 370 | full | F4-01 (throttled) |
| studio/npc/LifeHost.luau | 127 | full | 7 `:: any` requires: known (b1.md next steps, section-4 step 2); F4-50 |
| studio/npc/TicketGroups.luau | 26 | full | clean; prune call site LifeFood.luau:344 verified |
| studio/npc/WaitHold.luau | 19 | full | clean |
| studio/npc/LifePlaces.luau | 358 | full | 5 `:: any` requires: known (same migration); no defect found |
| studio/npc/ArriveSpots.luau | 120 | full | clean |
| studio/npc/FillOrder.luau | 94 | full | clean |
| studio/npc/client/DeskPanel.client.luau | 299 | full | F4-46 |
| studio/npc/client/DeskRows.luau | 80 | full | clean |
| studio/npc/client/HouseClient.client.luau | 26 | full | `any` params: known (HUD review L7, not claimed fixed) |
| studio/npc/client/NpcNames.luau | 54 | full | clean |
| studio/npc/client/PartyHud.client.luau | 487 | full | F4-02 (no reply shown) |
| studio/npc/client/PartyLayout.luau | 143 | full | halves unused: known (b1.md) |
| studio/npc/client/PartyLook.luau | 119 | full | clean |
| studio/npc/client/PartyNames.luau | 90 | full | clean |
| studio/npc/client/SeatClient.client.luau | 106 | full | the HUD review's L7 items are fixed |
| studio/npc/client/TrailClient.client.luau | 231 | full | F4-29 |
| studio/npc/client/TrailRules.luau | 185 | full | clean |

All 28 files read in full (6,083 lines).

##### Other files read for context
- studio/npc/FriendCache.luau (full), studio/npc/PostSlots.luau (pick), studio/npc/NpcBody.luau (hold, own, animate),
  studio/npc/Kitchen.luau (ticket removal paths), studio/npc/LifeFood.luau (kitchenStep), studio/npc/LifeController.luau
  (isParty, pass head), studio/npc/LifeStaff.luau (header, host setup), studio/npc/LifeLinks.luau (liftCar)
- studio/npc/tests: hostdesk.luau (names, release test 300-345), trail.luau, seatprompts.luau, deskrows.luau,
  partylayout.luau, benchmemo.luau, prunes.luau (test names)
- studio/services/ServerScriptService/DalbitFood: Setting.luau (placeOf, assigned, lead, held, unassign),
  MenuServer.luau (Remotes folder), FoodWorld.luau (MealEvent), FoodMeals.luau (MealComplete payload)
- studio/player/client/HousePrompts.client.luau (header, adoption), HudText.luau (width), studio/player/Settings.server
  (ReduceMotion writer), PhotoCamera.client.luau (photo attribute writer)
- studio/build/Kit.luau: Kit.Party and Kit.Party.Trail (13225-13440), Kit.Seats (9725-9770), Kit.Lifts.Floors
  (7152-7165), Kit.PhotoMode.Attribute, Kit.House.ReduceMotion; studio/build/Plan.luau (Z_LOWER, Z_MAIN)
- tools/luau/globalTypes.None.d.luau (Player.IsFriendsWithAsync, PartyId)

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b1.md (all)
- docs/reviews/2026-11-01-hud-club-lifts-npc.md (all), docs/reviews/2026-11-01-npc-efficiency.md (all)
- studio/Workspace.README.lua section 14 HOUSE LIFE (2848-3311)
- docs/prompts/38-booking-trail.md, 29-6c2-party-seating-and-booking.md, 28-no-sit-prompts-while-seated.md
- docs/DECISIONS.md b29-1 .. b29-21 and b29-plates-1..5 (grep)
- CLAUDE.md "For everyone" and "Architecture map"; docs/ops/rules.md (values, code quality, patterns, play, screen UI)

##### Known items checked (not re-reported)
- HUD review M1 (YOUR TABLE marker in photo mode): fixed (PartyHud.client.luau:210-214; PhotoCamera sets the attribute).
- HUD review L5 (DeskPanel polling): fixed (PromptHidden, DeskPanel.client.luau:271-273); a gap remains, F4-46.
- HUD review L7 SeatClient literals and truthiness: fixed. HouseClient `any`: still there, not claimed fixed.
- Efficiency review B1 (bench lookups): fixed by BenchMemo through LifeWalk.benchOf. B4: FriendCache.forget on leave
  (HostDesk.luau:1132) and TicketGroups.prune (LifeFood.luau:344) are in.
- Brief 29 item 9 (RELEASE leaves the booker's table assignment): fixed by HostRules.clearRoom + Setting.unassign
  (HostDesk.luau:757-767). A related gap for the booker's party is F4-24.
- Brief 22 item 47 (communal seats repeat SEAT 1 to 4): the seat labels are food's (DalbitFood/CounterSeats, Setting),
  not in this scope; SeatGroups' communal grouping is unrelated to the labels.
- HostDesk over 1,000 lines and not strict; its literals (hold kinds, verbs, refusal reasons); SeatPrompts.server and
  HouseRules not strict; `:: any` requires in the Life* modules (section-4 step 2); PartyLayout.halves unused.

### Scope 4c


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/npc/Service.luau | 279 | full | the one job queue; F4-04 context |
| studio/npc/Staff.luau | 517 | full | staff machines; F4-04, F4-31 (header claim) |
| studio/npc/Kitchen.luau | 647 | full | tickets, batches, rekey/split/drop; F4-03, F4-30, F4-33 |
| studio/npc/LifeJobs.luau | 595 | full | postJob, trays' Ops, held props; F4-34, F4-52 |
| studio/npc/LifeStaff.luau | 523 | full | serverStep, serverWant; F4-32, F4-51, F4-37 |
| studio/npc/LifeFood.luau | 525 | full | order/move/bill, kitchenStep, clock-in; F4-03, F4-07, F4-30, F4-31, F4-36 |
| studio/npc/LifeTidy.luau | 240 | full | servers' tidy runtime; F4-35 |
| studio/npc/TidyRules.luau | 108 | full | pure; no finding |
| studio/npc/TableJobs.luau | 107 | full | pure; no finding (warnDue reused by StaffSpeech: theme note) |
| studio/npc/TrayCarry.luau | 490 | full | pure tray book; no defect of its own; F4-07 depends on it |
| studio/npc/FoodBus.luau | 200 | full | shared refs; F4-34 (trayForJob unused) |
| studio/npc/StaffLines.luau | 356 | full (line table skimmed as data) | pure; no finding |
| studio/npc/StaffSpeech.luau | 102 | full | bubble route; no finding of its own |
| studio/npc/StaffBus.luau | 55 | full | not strict (F4-33); clockIn has no runtime caller (F4-34) |
| studio/npc/LifeSpeech.luau | 153 | full | greetings/farewells; F4-47 |
| studio/npc/PostSlots.luau | 117 | full | pure, spawn-time only; no finding |
| studio/npc/GuardExits.luau | 86 | full | pure; no finding |

##### Other files read for context (not reviewed for findings)
- studio/npc/LifeController.luau (newBuilding reset, the pass and its pcalls, lines 70-115, 240-305)
- studio/npc/LifeWalkers.luau (ride, runWant, walkerLoop, guestIdle: 55-254)
- studio/npc/LifeWalk.luau (go header, lose/setOnto, walkWant: 125-160, 200-260, 495-566)
- studio/npc/LifeVisits.luau (Visit posting/drop, 55-110), LifePartyStep.luau (changed, 40-80), LifeState.luau (fields),
  LifeNames.luau (Job/Server/Goal tables), TicketGroups.luau, HouseRules.luau (area, covered), NpcBody.luau (own, hold,
  enter), client/HouseClient.client.luau (HostLine handler)
- studio/services/ServerScriptService/DalbitFood: FoodMoves.luau (moveOrders, placeMoved, followFromTablet),
  FoodMeals.luau (closeMeal/closeTab drops, promote), FoodState.luau (mealAt), FoodRules.luau (ticketMove, layPieces),
  FoodTray.luau (trayFor, setDown), FoodLay.luau (plan), Tables.luau (grillKeyOf)
- studio/build/Kit.luau sections: Kit.Npc JobRoles/Priority (8662-8673), Areas and Staff roster (8834-8908), Speech
  (9152-9168), JobCooldown (9438-9440), Priority.Tidy (9511), Kit.Food.Kitchen (10145-10200), PersonalClasses (10726)
- studio/services/ReplicatedStorage/DalbitShared/SayOnce.luau, Limiter.luau (headers only)

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b1.md (all), docs/reviews/2026-11-01-npc-efficiency.md (all; no
  appended answers in the file, the fixes are listed in b1.md's close-out 540a7724)
- studio/Workspace.README.lua section 14 HOUSE LIFE (2848-3040)
- docs/detail-notes/6b/interfaces.md: Jobs (216-330), C6 job kinds and the visible tray (706-748)
- docs/prompts/37-food-tools.md answers 29 and 81; docs/prompts/22-6b1-food-loop.md item 45
- docs/ops/rules.md headings only (rules as summarised in REVIEW_INSTRUCTIONS §4.1)

##### Efficiency-review items checked against the code
- B5 (staff attributes every pass): fixed, LifeStaff.luau:242-247 markIf writes on change only.
- B4 (S.ticketGroup growth): fixed, LifeFood.luau:344 TicketGroups.prune after each kitchen update.
- B1 (repeated approaches): the guests' part is outside this scope; the LifeStaff serverWant bullet of B1 is unchanged
  (F4-37, Low).
- Passing note on ownership after mid-stint welds: mostly covered by the next walk's NpcBody.hold/own; one narrow gap
  noted (F4-52, Speculative).

### Scope 4d


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/npc/NpcWalk.luau | 927 | full | walk loop, steer, stepOff/stepBack/slide, reportFail; not strict (known) |
| studio/npc/LifeWalk.luau | 566 | full | go/retry, doors, sitAt/standUp, followRoute hops, walkWant |
| studio/npc/LifeWalkers.luau | 307 | full | walkerLoop, guestIdle, ride, guestMain |
| studio/npc/NpcManners.luau | 174 | full | pure lane/band/avoid/steer rules; not strict |
| studio/npc/NpcFormation.luau | 141 | full | pure slot layout; not strict |
| studio/npc/NpcApproach.luau | 182 | full | floorBy memo, approaches, roomNear |
| studio/npc/WalkFail.luau | 178 | full | failure line, limiter |
| studio/npc/WalkStats.luau | 50 | full | |
| studio/npc/NpcDrive.luau | 66 | full | verified the 540a7724 write guards (A2) |
| studio/npc/StandSearch.luau | 62 | full | pure |
| studio/npc/NpcSense.luau | 266 | full | shared body/zone caches, probes |
| studio/npc/NpcCast.luau | 177 | full | casts past bodies |
| studio/npc/CastFilter.luau | 177 | full | verified A3/A4 fixes |
| studio/npc/NpcBody.luau | 392 | full | gait/animate, own/hold, seat, spawn/enter |
| studio/npc/LifeBodies.luau | 309 | full | makeBody, overlays, tipsy walk, AnimationPlayed sweep |
| studio/npc/LifePoses.luau | 164 | full | |
| studio/npc/DinerPoses.luau | 189 | full | pure |
| studio/npc/NpcLooks.luau | 257 | full | describe/buildFrom/restPose |
| studio/npc/Garments.luau | 726 | skimmed | data-like geometry builders: read header, `piece`/`cloth`/`button`, apron, towel, headband and `dress` in full; the other per-kind builders skimmed (same `piece` path: massless, no collide/query/touch) |
| studio/npc/HouseLooks.luau | 43 | full | |
| studio/npc/HouseLookData.luau | 1152 | skimmed | data: header, helpers and structure read; counted 56 customer looks and 8 uniform keys; item tables not checked id by id |
| studio/npc/HouseRules.luau | 827 | full | pure rules; not strict (known) |

##### Other files read for context
- studio/npc/NpcParty.luau (full: the formation member/leader loop, which F4-08 depends on)
- studio/npc/LifeSeek.luau (seek/toSeatsStep/seatStragglers), studio/npc/LifeParties.luau (setWants, despawn),
  studio/npc/LifeStaff.luau (staffMain, work loop), studio/npc/LifeFood.luau (served), studio/npc/LifeSetup.luau
  (cfg values), studio/npc/LifeController.luau (FloorExclude), studio/npc/Machine.luau (header), studio/npc/Seating.luau
  (taken), studio/npc/HostDesk.luau (assign: Claims), studio/npc/Claims.luau (header)
- studio/club/ClubLifeSetup.luau (club cfg), studio/club/ClubLifeDancer.luau (stepOff/approach callers, grep)
- studio/streets/Streets.server.luau (cfg clone, grep), studio/player/client/Sprint.client.luau (WalkSpeed writer)
- studio/services/ServerScriptService/DalbitFood/Toast.luau and ToolWorld.luau (LoadAnimation caching on NPC animators)
- studio/build/Kit.luau: Kit.ClubLife body/walk block (5425-5500, 5725-5750), Kit.Npc.Manners (9205-9300), Kit.Npc copies
  and WalkFail (9300-9420), Kit.Npc.Staff roster (8846-8905), BodyFolders (9753-9758)
- plans/npc_approaches.py (header and constants only: not consumed by this scope's runtime)
- tests: studio/npc/tests/steer.luau, npcdrive.luau, castfilter.luau (test names and assertions), grep of the rest

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b1.md (all), docs/reviews/2026-11-01-npc-efficiency.md (all; it has
  no appended answers section in this export; the fixed list is b1.md's 540a7724 entry: A2, A3, A4, B1, B4, B5; not A1)
- studio/Workspace.README.lua: ECLIPSE LIFE NPC modules (2400-2475), HOUSE LIFE incl. Manners (2848-3160)
- docs/prompts/24-npc-nopath.md (all, items 1-8); docs/DECISIONS.md brief 24 rows 24-1 to 24-7 (1893-1902), 6a-31,
  6a-32, 6a-34, 6a-35 (1497-1501), b22-f14
- docs/prompts/29-6c2-party-seating-and-booking.md item 7 (cited by Machine/LifeSeek, checked against LifeWalk.sitAt)
- CLAUDE.md "For everyone" and "Architecture map"; REVIEW_INSTRUCTIONS.md; the review's shared brief
