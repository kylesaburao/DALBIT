# Life review

Assignment — NPC, simulation and PlayKit on main 4437a1708.

Start UTC 2026-12-26T05:42:46Z. Minimum finish UTC 2026-12-26T06:27:46Z (+2700 s).

## Evidence and running findings

**05:44:02 UTC.** Verified the clean tracked main revision 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78 by git status and rev-parse. Reviewed project role, rules, briefs 29 and 70, the house and animation contracts in studio/Workspace.README.lua. Filtered inventory.tsv to 296 life paths. An awk header and hotspot scan read all 296 (67,631 lines including symlink targets, 236 first-line strict, 90 connection expressions outside tests, 35 GetDescendants calls, 81 task.wait calls). Counts are search leads. Direct Luau tests in studio/npc/tests passed hostdesk 39, run 66, seatgroups 36 and seatprompts 24. hostdesk_runtime needs fixture injection, direct invocation stopped at line 104. Reviewed the desk to seat claim path and ruled out simple evictions from unoccupied holds via Seating.unsat. Outstanding work includes desk cleanup, active service, movement, animation and PlayKit.

### LIFE-01 | High | Confirmed | Bug | Booking a room misses an NPC party already walking to it

- **Subsystem and requirement.** House seating and HostDesk. docs/prompts/29-6c2-party-seating-and-booking.md:57-68 answers 6–7 protect seated diners but require a new choice if a player reserves the table while they walk.
- **Evidence.** In studio/npc/LifeSeek.luau:124-139 the whole table gets `Claims.claim(s, p)` before walking. A player then books that room while its party is still in ToSeats. studio/npc/HostDesk.luau:611-624 accepts the booking, and :587-600 writes `bookedSeat[seat] = id` but only claims it `if Claims.isFree(seat)`. studio/npc/Claims.luau:48-58,79-85 preserves the existing owner. LifeSeek.luau:180-199 gives Seating.taken only occupant and Claims.owner. studio/npc/Seating.luau:176-183 sees neither another owner nor another occupant. The booking map is visible to HostTrail, never this check.
- **Result and verification.** A group can walk into the player's newly booked room and eat there. The Taken transition at studio/npc/Machine.luau:274-275 never fires. Source trace with all seats owned by p and occupant nil. The passing studio/npc/tests/run.luau:464-486 manually supplies another owner to test a hold, a state this booking cannot produce. No live run.
- **Direction.** Expose pending room reservations to the ToSeats check while keeping Claims with a party that has already sat. Medium complexity across HostDesk, LifeSeek and Seating. Regress a real claim followed by BOOK both before and after seating, including a two-table group, and check RELEASE before the next pass. Avoid displacing seated parties or double-counting reserved seats.

### LIFE-02 | Medium | Confirmed | Bug | An expired VIP direction clears a newer table marker

- **Subsystem.** VIP host, party HUD and standard desk. studio/services/ServerScriptService/DalbitWork/FrontSeams.luau:192-208 calls desk.seatVip. studio/npc/HostDeskVip.luau:46-56 drops the request and schedules `task.delay(party.ArriveTimeout, send, player, party.Verbs.Lead)`. studio/npc/HostDesk.luau:303-312 frees each player immediately. A new JOIN or assignment sends a fresh marker at :244-255, :386 and :563.
- **Trigger and result.** Accept a booth direction, then accept a table invite while still walking, shortly before the first timer ends. The second marker should last for its own hold or arrival. The old timer sends an unqualified Lead, and studio/npc/client/PartyHud.client.luau:136-160,257-263 unconditionally calls `dropMarker()` on that message. The hold remains active with no guidance.
- **Verification and direction.** Traced the delayed callback through the same remote and the absence of an identity check. Scope expiration to the active marker's generation, including repeated directions to one key. Low complexity. Exercise two successive Leads with the first timeout between the second start and arrival. Ensure genuine hold releases still clear immediately.

### LIFE-03 | Medium | Strong evidence | Reliability | A bench slide fails to reserve seats already held for players

- **Subsystem.** Multiplayer seating. studio/npc/SeatPrompts.server.luau:33-42 promises an exclusive slide. At :210-226 it allows a path over a player hold, then ignores the result of `Claims.claim(s, humanoid)` and waits. studio/npc/Claims.luau:48-53 returns false for a different owner. studio/npc/SeatPrompt.luau:38-42,63-70 continues to offer the unoccupied destination under HostRules.isPlayerHold.
- **Trigger and result.** Two players choose the same inner bench seat in a held booth or at a held table while the first still slides. The second can sit directly because the approach is now occupied and the destination still offered. studio/npc/NpcSlide.luau:103-130 only checks the original seat and weld during the move, then unseats the first player and tries the now occupied target. Their successful arrival is no longer assured. No engine result for competing Sit calls was measured.
- **Verification and direction.** Followed the false claim return and subsequent offer checks. studio/npc/tests/hostdesk.luau:630-641 only checks permission to pass. Retain an independent temporary exclusion for the slide and clear it on arrival, jump and error without discarding the underlying booking. Medium complexity across Claims, SeatPrompts and the slide. Regress two interleaved presses with a player hold already present.

**05:45 UTC.** The existing hostdesk_runtime fixture passed (1) when supplied the runtime source directly with `luau studio/npc/tests/hostdesk_runtime.luau -a "$(cat studio/npc/HostDesk.luau)"`. The earlier failure was an invocation issue. Reviewed party offers, VIP booth eligibility, direct press distance and line-of-sight checks, bench slides and the WorkHost consumer. The player-held reservation transfer in the fixture survives RELEASE as expected.

### LIFE-04 | Medium | Confirmed | Bug | The booking trail considers ECLIPSE a dining floor

- **Requirement.** docs/prompts/38-booking-trail.md:20-26 says to hide a booking trail in the club and resume it on return. A booker who walks through the club door while heading downstairs remains inside the allowed height band.
- **Evidence and impact.** studio/npc/HostTrail.luau:265-274 calls only `TrailRules.onFloors(feet.Y, low, high, T.FloorSlack)`. studio/npc/client/TrailRules.luau:173-175 checks Y alone. studio/services/ReplicatedStorage/DalbitShared/KitParty.luau:247-250 and studio/build/Plan.luau:15,737,1069-1071 give the relative band −5.5 through 25.5. The club floor at 0 and pit at −2 both pass, as studio/build/Kit.luau:2027-2032 and studio/npc/LifePlaces.luau:148 show. With an existing trail it stays up until a redraw fails, and a successful path redraws there. studio/npc/client/TrailClient.client.luau:150-159 hides only for photo mode or no chevrons. A path computation returning after hide can also re-show a trail because HostTrail.luau:197-221 checks only view identity.
- **Verification and direction.** Checked the arithmetic and the passing height-only cases in studio/npc/tests/trail.luau:153-157. Include the venue in trail visibility using existing building-frame bounds and discard results computed for a no-longer-visible location. Medium complexity. Compare dining and club positions at equal heights, a delayed path completion after leaving, then return. Preserve the connecting stairs and jump tolerance.

### LIFE-05 | Low | Confirmed | Reliability | SeatClient registers a child scope that the cleanup helper cannot release

- **Evidence.** studio/npc/client/SeatClient.client.luau:84-103 calls `session:add(character)` on a Scope containing the character's SeatPart connection. When the script is destroyed with a live character it calls session:clean. studio/services/ReplicatedStorage/DalbitShared/Scope.luau:36-70 accepts a function or Disconnect/Destroy, whereas a Scope has only add, clean and size. It warns `an item with no Disconnect or Destroy was not released` and skips the child, leaving the watch outside explicit cleanup.
- **Verification and direction.** Followed teardown without CharacterRemoving. Normal character replacement does call character:clean. Register its cleanup as a function as studio/npc/client/DeskPanel.client.luau:67-70 does. Low complexity, no change to the shared helper needed. Exercise session cleanup before character removal and assert the child is empty with no warning.

### LIFE-06 | Low | Confirmed | Reliability | VIP booth tracking retains per-player subscriptions after departures

- **Evidence.** studio/npc/VipBooths.server.luau:223-245 appends `player:GetAttributeChangedSignal(V.VipAttribute):Connect(rescan)` to the script's session on every join. PlayerRemoving just defers rescan. studio/services/ReplicatedStorage/DalbitShared/Scope.luau:27-29,64-74 keeps every entry strongly until clean, called only when the script is destroyed.
- **Result and verification.** Join and leave repeatedly with a constant active population. The session's item array grows by one connection handle per join, even if the engine subsequently disconnects the player's signal. This count is source-derived, with no claim that each full Player instance is retained. Player departure should release the watch and its entry.
- **Direction.** Use per-player cleanup keyed by the current Player. Low complexity. Check tracked watch count against active players after join/leave cycles and preserve the immediate VIP rescan on attribute change.

### LIFE-07 | High | Strong evidence | Bug | VIP reservations cover the prompt but leave touch seating active

- **Requirement and trigger.** docs/prompts/61-monetization.md:107-108,164-165 holds an empty VIP booth while a VIP is in ECLIPSE. A non-VIP player without staff privileges makes physical contact with a cushion instead of using its Reserved prompt.
- **Evidence.** studio/build/Build/ZonesClub.luau:47-60,818-821, studio/build/Build/Fitout.luau:881-887,1698-1709 and studio/build/Build/Furniture.luau:71-76 build the cushion top with `{ className = "Seat" }`. studio/build/Kit.luau:5101-5106,5123-5130 disables touch only for decor. studio/npc/VipBooths.server.luau:65-90 writes Claims and an attribute, leaving the actual seat enabled. Only studio/npc/SeatPrompts.server.luau:178-185 checks `VipBooth.maySit`. The separate touch path is explicitly documented by studio/npc/NpcBody.luau:286-298 and studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotSeats.luau:16-20. No analogous player or booth touch guard appears here.
- **Result and verification.** Touch can seat a player without the prompt check, after which studio/npc/client/VipBooth.luau:55-64 releases the booth for everyone. The 11 passing vipbooth tests exercise plain rule inputs. This is a source trace, with no contact simulation or live-place confirmation.
- **Direction.** Enforce eligibility before both forms of sitting while preserving existing sitters, VIP and staff access, and normal climbing. Medium complexity because Disabled also affects prompt visibility. Regress ordinary contact and explicit seating on an empty held booth, then on an occupied or released one.

### LIFE-08 | Low | Confirmed | Performance | Every player recomputes the same host desk list each pass

- **Evidence and frequency.** studio/npc/HostDesk.luau:691-715,778-791,949-955 calls `HostDesks.at(player)` for every player each Kit.Party.Tick (0.5 s at studio/services/ReplicatedStorage/DalbitShared/KitParty.luau:19). In studio/npc/HostDesks.luau:196-211,220-232 each rooted player builds a list of all desks, sorts it, then allocates a second list of their coordinates. The main tablet lookup also performs a recursive building search before checking for an unchanged point at :61-66,122-135.
- **Cost.** With P rooted players and D live desks, P sorts and P × (2 + 2D) list/record tables per offers pass, before the separate group work. For example 30 players and two desks give 30 sorts and 180 tables per pass. These are source counts and an illustrative population, no measured frame cost. Only the root and nearest-distance comparison differ by player.
- **Direction and check.** Compute ordered desk positions once per pass, keep immediate reads for out-of-pass requests, and reuse the present tablet while its owner and ancestry remain valid. Low complexity. Count list builds in a deterministic two-desk pass and compare nearest and tied results before and after moving or removing a site. Do not retain stale coordinates between passes.

**05:47 UTC.** Followed HostDesk → HostTrail → TrailClient and the seating code into building constructors and Work front-of-house. Direct Luau checks passed trail 12, vipbooth 11, deskrows 5 and guest_pages (PASS). Rejected a claim that every HostDesk site is accepted without reach checks because HostDesks checks the DESK press and BOOK. Outstanding areas include kitchen/service queue transitions, population, walking and PlayKit.

### LIFE-09 | Medium | Confirmed | Bug | A refused table move still splits a plated ticket and posts a second job

- **Subsystem and trigger.** FoodMoves and LifeFood. Order Drink and Banchan at a main-floor grill and change to a lower-floor table while another diner remains, after plating and before pickup. They share one fast ticket per studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:148-158,747,954-966 and studio/npc/Kitchen.luau:292-307. Only the drink follows per studio/services/ServerScriptService/DalbitFood/FoodRules.luau:611-631. The house allows floor changes at studio/npc/StaffSites.luau:138-140.
- **Evidence and result.** studio/npc/LifeFood.luau:215-245 calls `Kitchen.split` before validating the zone and calling rekey. The unclaimed Carry has no filled hand tray yet (studio/npc/LifeJobs.luau:537-563). studio/npc/Kitchen.luau:493-516,531-554 creates another released batch and ticket, writes `t.items = left`, and posts its job. Then :559-564 refuses this floor change for plated food. The caller reports the failure at studio/services/ServerScriptService/DalbitFood/FoodMoves.luau:69-84,160-165, but both jobs and batches now exist at the old table. A refusal should leave the one original order intact. The extra batch consumes a slot at Kitchen.luau:184-192 and can take a fully released table from three to four.
- **Verification and direction.** Traced the partial split with an empty hand, stage carry and different food floors (studio/npc/LifePlaces.luau:417-420). studio/npc/tests/kitchen.luau:1264-1290,1325-1339 covers the primitives separately. Preflight the whole destination and stage before splitting or publishing any change. Medium complexity. Regress the above refusal against the exact batch, job, item and group identities and ensure same-floor partial moves still work.

**05:50 UTC.** Continued after context compaction, with no change of checkout or review scope. Traced Kitchen through Service, FoodMoves, FoodRules and LifeJobs, including the empty-hand interval. Direct `luau studio/npc/tests/kitchen.luau` passed 61 checks. Ruled out a blanket split of filled trays because Kitchen.canSplit rejects partial classes when filled. Remaining traces include successful moves, queue growth, shift turnover and service-lift handoff.

### LIFE-10 | Medium | Confirmed | Bug | A successful move of a whole round counts each lane as another open order

- **Subsystem and trigger.** The last diner moves from T1 to an empty T2 on the same floor with a Drink and MeatSet in progress. studio/services/ServerScriptService/DalbitFood/Setting.luau:89-91,1550 and FoodRules.luau:586-588,611-631 select all classes. FoodMoves.luau:68-84,160-162 calls LifeFood.move once per ticket. Neither move in this example requires a class split or fails.
- **Evidence and result.** studio/npc/Kitchen.luau:297-333 issues two tickets under one released batch. The first rekey to T2 sees a sibling still at T1 and allocates a released batch at T2 (:568-594). The second now has no sibling under its original ID and moves the original batch to T2. That one order now consumes two of three slots. Two such rounds produce four slots. Conversely an individual released ticket joining an already full table is always released too. The cap at :58-65,184-192,454-459 and studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:148-149 is per table and order. This can hold a legitimate third round prematurely or exceed the release limit.
- **Verification and direction.** The passing studio/npc/tests/kitchen.luau:1341-1354 fixture checks just the first rekey, which correctly separates the two keys. Trace its second ticket through the same call. Preserve the original batch identity per destination for tickets moved together, with an explicit policy for a saturated destination and already active jobs. Medium complexity across FoodMoves and Kitchen. Regress two lanes moving together, the genuinely split-destination case, released vs held orders, and single final completion.

### LIFE-11 | Medium | Confirmed | Reliability | Shutting down Life leaves an apparently operational kitchen and staff dispatch

- **Subsystem and trigger.** Remove Life.server while Food and Work remain active. studio/npc/Life.server.luau:204-218,232-238 binds shutdown callbacks and runs passes only while alive. studio/npc/LifeController.luau:314-346 sets `S.alive = false`, clears the jobs bridge and destroys the house. studio/npc/LifeFood.luau:502-514 clears only the parked folder. The order, move and bill callbacks and the kitchen from studio/npc/LifeSetup.luau:91 remain published. So do clocking, posts and greet from studio/npc/LifeClock.luau:201-210 and studio/npc/LifeHost.luau:198-200.
- **Result and verification.** studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:110-131,216-218 sees a non-nil order or bill function. A still-existing served table can receive a ticket via LifeFood.luau:183-207. No further kitchen pass will serve it. The intended NoKitchen response never fires. This trace requires a surviving consumer, not total DataModel shutdown. The contrast with explicit cleanup in studio/npc/LifeJobs.luau:604-607 and LifeHands.luau:292-293 verifies the missing lifetime boundary.
- **Direction.** Unpublish the installed Life callbacks and kitchen when Life stops, checking ownership during replacement. Low complexity for slots, medium for in-flight tickets. Regress independent Life teardown with Food and Work alive, a request after teardown, and replacement binding before stale cleanup.

### LIFE-12 | Medium | Confirmed | Bug | A tray can be set down at the new table while the NPC acts at the old one

- **Subsystem and trigger.** Move a whole same-floor ticket after the server finishes its walk to T1 and before the next controller pass, or during its four-second Carry act at T1 (studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:78,161). The serving NPC should turn to the new T2, as studio/npc/LifeFood.luau:210-214 specifies.
- **Evidence and result.** LifeFood.luau:245-253 replaces the ticket group and clears only `s.since` in ToTable. It neither invalidates the completed old walk nor handles Acting. studio/npc/LifeStaff.luau:305-332 checks `w.since == s.m.since` and processes the old arrival before re-evaluating the walk. studio/npc/Staff.luau:491-492,416-433 proceeds to Acting and finishes the job there. LifeStaff.luau:390 → studio/npc/LifeJobs.luau:556-563,463-474 → studio/npc/TrayCarry.luau:369-375 uses the mutated ticket. studio/services/ServerScriptService/DalbitFood/FoodTray.luau:469-481 lays the food at T2. The diners see food appear without the carrier arriving.
- **Verification and direction.** Traced two orderings against the tick and act boundaries. Invalidate the specific outdated arrival and return an affected in-progress Carry to ToTable with the existing tray. Medium complexity across the worker state machine and LifeFood. Regress rekey just before a done-walk is consumed and midway through Acting, preserving a second tray and exactly one successful set-down.

### LIFE-13 | Low | Confirmed | Performance | The kitchen recounts every released batch separately for every waiting order

- **Subsystem and frequency.** Life.server.luau:232-237 → studio/npc/LifeController.luau:276 → studio/npc/LifeFood.luau:380-381 on each one-second ControlTick (studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:161). studio/npc/Kitchen.luau:454-459 calls `Kitchen.openOrders(k, b.key)` once per held batch. At :184-192 that walks every batch, even when no job changed. The same pass at :419-422 independently searches the entire job list per still-open job.
- **Scaling.** B batches with H held generate H × B batch visits per pass plus up to T × J job comparisons for T active tickets and J queue jobs. Example with six diners submitting a single slow dish every two seconds for 24 rounds each, the permitted 144 items and 46 seconds of entry fit inside a 70-second stew (studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:148-157,794-803). Three released, 141 held means 20,304 batch visits per pass for just this count. This is a source-derived stress case, not measured latency or a typical server claim.
- **Direction and measurement.** Derive counts by key once after completions, increment when releasing in order. Consider one membership set for current jobs, accounting for changes during the pass. Low to medium complexity. Instrument visits and pass time at ordinary load and at the stress mix, with FIFO, lost-job recovery and two tables competing. An extra small map per pass avoids maintaining another persistent owner.

**05:52 UTC.** Direct Luau tests passed tablejobs 29, traycarry 29, staffbus 12, tidyrules 13 and life 58. Sampled the StaffSites test header only because the specified bundle command writes a file. Traced queue loss, body-free and occupied tray sets, staff clock-in, service car arrival and the Life shutdown path. Staff.update checks queue membership for abandoned acts. The proposed additional Food table lifecycle cross-check was withdrawn after a file/function and anchor-name search. No peer findings were received or consulted. Existing Food subsystem traces are limited to direct Life dependencies. Next are staff failure handling, tidy work, NPC population and transport.

### LIFE-14 | High | Confirmed | Reliability | Losing the single Pass worker silently stalls all kitchen orders

- **Trigger.** A server with no players on shift exhausts the body and plain fallback retries for PassCook, or entering that NPC fails. studio/npc/LifeBodies.luau:163-180 and LifeStaff.luau:503-517 call `Food.postEmpty` and return. studio/npc/tests/buildretry.luau:93-98 verifies this nil result. The startup roster is launched once (Life.server.luau:227, LifeStaff.luau:580-597).
- **Evidence and impact.** studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:90-97,396-398 defines a single Pass, without zones. Only a Pass or Bartender can take Plate. Kitchen access is added separately to kitchen staff and runners at studio/npc/LifeStaff.luau:520-537, leaving no remaining Plate worker in the Kitchen zone. studio/npc/HouseRules.luau:520-530 and LifeFood.luau:71-85,183-207 check explicit roster zones and delivery coverage. Losing PassCook removes none, so a new grill order still succeeds. Kitchen.luau:217-232,419-447 posts Plate and never advances an open, unclaimed job. Service.luau:216-246 checks both role and zone. The work fallback at studio/services/ServerScriptService/DalbitWork/Jobs.luau:169-185 returns with no held shifts. No ordinary kitchen ticket completes for the rest of this server unless another path intervenes. Bar-only tickets use their own lanes.
- **Verification and direction.** Passed the seven buildretry cases, then matched role and zone sets by hand. No live estimate of body-failure likelihood. Include available preparation stages in coverage, with a recovery or explicit refusal for affected orders and existing queued tickets. Medium complexity across staff spawning, Food and Work cover. Regress an unavailable Pass with all servers and cooks healthy, an order submitted during startup, and a still-working bar.

### LIFE-15 | Medium | Confirmed | Bug | Removed NPCs still need seats, count toward population and order food

- **Subsystem and trigger.** In a six-person ordinary party, two bodies fail before entering. studio/npc/LifeWalkers.luau:295-300 and LifeArrive.luau:174-184 continue with the four ready guests. studio/npc/LifeParties.luau:169-175,346-366 removes the failed records with `table.remove(p.members, i)` but never reconciles p.size. LifePartyStep.luau:99-121 only abandons an empty party.
- **Evidence and impact.** LifeController.luau:167-170 still counts six. LifeHost.luau:148-150 reports six to a player host. LifeSeek.luau:118 uses six as the minimum capacity, so a spare four-top cannot take these four. If seated elsewhere, LifeFood.luau:101 and Kitchen.luau:672-682 still order six drinks at a served table (studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:183-188 promises one each). The stale count can last a full stay. Existing buildretry coverage exercises the loss only.
- **Direction and verification.** Trace one partially failed build through greet, selection and kitchen. Use current membership for ordinary groups, separately retaining celebrity seating policy, original identity and departures already in progress. Low to medium complexity. Regress partial loss at arrival and after seating and preserve fixed-party and event counts.

### LIFE-16 | High | Strong evidence | Reliability | The departure cleanup task exits before its sky car is registered

- **Subsystem and trigger.** A departing NPC party books a car, then is removed while walking to board. For example studio/npc/LifeController.luau:80-82,296-301 removes parties on a Building swap or a failed party step. The contract at studio/npc/LifeSkyCar.luau:20-24 and :532 requires releasing the booking.
- **Evidence.** LifeSkyCar.luau:565-578 calls `task.spawn(holdWatch, p, car)` inside bookOut. Only after it returns is `p.skyCarLeave` assigned. Under the immediate-to-first-yield task.spawn scheduling model also used by studio/club/tests/venuebuilds.luau:133, both tests of `p.skyCarLeave == car` at :533-539 are false. The task exits. studio/npc/LifeParties.luau:252-289 releases the lift but no sky car. studio/services/ServerScriptService/DalbitSkyCar/SkyCarTrips.luau:103-114,124-132,179-184 leaves Waiting trips out of follow, retains the trip in open and rejects the still-held car. SkyCarFleet.luau:381-385 keeps its seats guarded and prompts held. The party will no longer run BoardLimit or go. This can permanently remove a car from service for players and NPCs.
- **Verification and direction.** Traced the scheduler ordering and all normal release paths. The stand-in at studio/npc/tests/skycarlife.luau:3-8 expressly omits LifeSkyCar glue. Publish the car before starting its watch, or put release in the owning teardown and protect the post-book setup path. Low to medium complexity. Exercise removal between booking and boarding with an immediate-spawn scheduler, a setup error and a normal departure. Check exactly one release and that the car becomes bookable.

**05:55 UTC.** Inspected Population, LifeWarm, LifeArrive, LifePartyStep, LifeLeave, LifeWalkers, LifeSkyCar, the SkyCarTrips owner and fleet hold path. Direct Luau tests passed arriverules 5, skycarjoin 2, walkertick 7 and prunes 6. Prunes covers ticket groups, not party membership. Ruled out simultaneous NPCs choosing the same free group during an ordinary pass because LifeSeek stamps the shared view before posting wants. Confirmed the ordinary warm path cannot produce Seating.choose pairs without the explicit option. Pure skycarlife tests need a bundle and omit task scheduling. Still checking the host while a shift starts, the lift lifecycle, celebrity handoffs, movement, looks and PlayKit.

### LIFE-17 | Medium | Strong evidence | Reliability | A host shift can give the same NPC two independent walks

- **Subsystem and trigger.** Start the Host shift during a desk lead or its LeadPause. studio/npc/HostDesk.luau:260-272,386-387 invokes studio/npc/LifeHost.luau:158-194. It sets h.leading, spawns a private walker over the host body, walks to the seat, waits, walks back and anchors the root. Neither `go` call supplies the cancellation predicate used at studio/npc/LifeWalk.luau:210-224.
- **Evidence and impact.** studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:236-239 names Host. studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:84-100,143-165 passes that name into studio/npc/LifeClock.luau:104-136. Its free check does not see h.leading. At :47-57,137-155 unpost starts the other walker for the same body, clears the host pointer and sends the body to the service door. The first walker retains the old reference and can still reset and anchor it at the desk (studio/npc/NpcBody.luau:272-275). A player taking over may see the NPC reverse course or freeze, and neither walker exclusively owns movement. Actual path outcomes require Studio.
- **Direction.** Coordinate shift eligibility with the active lead or cancel the lead and its final anchor by ownership before handing off. Low to medium complexity. Regress clock-in during outbound walk, pause and return, with one body and a single active movement owner.

### LIFE-18 | High | Confirmed | Bug | The player host can receive job credit for greeting themself

- **Subsystem and trigger.** A player on the Host shift returns through the lift core with no other guests waiting. studio/npc/LifeHost.luau:103-117 tracks every player entering and leaving the core, including the replacement host, and calls `Staff.arrive(S.host.m, player, nil)`. The door centre (68,116) and the nearby desk at (79,113.5) are within GreetReach 24 in studio/build/Plan.luau:314-315,467, studio/npc/LifePlaces.luau:150-155,451-452 and studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:304-306. The retired host does not advance its queue at LifeHost.luau:80-83.
- **Evidence and impact.** LifeHost.luau:131-152 validates the holder, never excludes the same player as guest and returns 0 for a queued player. Per studio/npc/StaffBus.luau:14-17 only nil means no waiting guest. studio/services/ServerScriptService/DalbitWork/JobPress.luau:354-362 treats 0 as success and Work.server.luau:108-115 fires Job. studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:279 and DalbitProfile/ProfileShift.luau:61-77 increment shift work and submit a guestsSeated credit with Job MOON, even for the worker's own passage. This can recur without serving any guests. Normal reach and uniform checks do not establish a separate recipient.
- **Verification and direction.** Traced the empty queue with one on-shift player. Exclude the active host from the greeting population and disregard any earlier queued or current self entry during handover. Low complexity. Regress a solo shift, a role transition with a queued self and a real second player, retaining a valid zero-size return for the latter.

### LIFE-19 | Medium | Confirmed | Reliability | An abandoned greeting is credited after the waiting party has moved on

- **Trigger and result.** Clock in during the NPC host's three-second greeting, then let the guest party pass its six-second Greet deadline (studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:70,106). studio/npc/LifeHost.luau:80-83 pauses the NPC host. Machine.luau:303-311 advances the party. LifePartyStep.luau:51-55 calls Staff.leave. At studio/npc/Staff.luau:519-525 leave only removes queued entries, never the active one.
- **Evidence.** LifeHost.luau:52-63 prunes only the queue. At :136-152 `m.current or table.remove(m.queue, 1)` takes the stale greeting first, ignores the unsuccessful Machine.handle return and gives a size even when the party already reached another state. A removed party returns 0, also a success in studio/services/ServerScriptService/DalbitWork/JobPress.luau:354-362. This displaces a real waiting arrival and awards work for an expired one.
- **Direction and verification.** Keep the current entry subject to the same presence and state checks, including the deadline/host animation cleanup. Low complexity. Extend studio/npc/tests/run.luau:1134-1141 beyond a departing queued player to a departing current guest, and assert that the next valid arrival or NoGuest is selected.

**05:57:19 UTC.** Traced the LifeHost service to the Work job and profile credit boundary, including a paused NPC greeting, an empty queue and role handover. The direct player guest result of zero is intentional, so replacing the success check with a positive-size test would break valid customers. Reviewed the shared walker tick and the separate ordinary guest loop. Upcoming checks include ride failure, crowd and movement work, character animation and the PlayKit test shell.

## Coverage register

Deep traces (D), sampled (S) and mechanical (M). This first snapshot includes all inventory paths. Later dated blocks promote individual paths and supersede their earlier grades. Use the latest row per path. Totals now D 53, S 40, M 203.

```
M studio/npc/ArriveRules.luau
S studio/npc/ArriveSpots.luau
M studio/npc/BenchMemo.luau
S studio/npc/BoardSpots.luau
D studio/npc/BuildRetry.luau
M studio/npc/CastFilter.luau
D studio/npc/Claims.luau
M studio/npc/ClubSpots.luau
M studio/npc/Clubbers.luau
M studio/npc/Crowd.luau
M studio/npc/CrowdRules.luau
M studio/npc/DinerPoses.luau
M studio/npc/DjWay.luau
M studio/npc/FillOrder.luau
S studio/npc/FoodBus.luau
M studio/npc/FrameLazy.luau
D studio/npc/FriendCache.luau
M studio/npc/Garments.luau
M studio/npc/GuardExits.luau
S studio/npc/HostCalls.luau
D studio/npc/HostDesk.luau
M studio/npc/HostDeskRun.meta.json
M studio/npc/HostDeskRun.server.luau
D studio/npc/HostDeskVip.luau
D studio/npc/HostDesks.luau
D studio/npc/HostRooms.luau
D studio/npc/HostRules.luau
D studio/npc/HostTrail.luau
M studio/npc/HouseLookData.luau
M studio/npc/HouseLooks.luau
S studio/npc/HouseRules.luau
D studio/npc/Kitchen.luau
M studio/npc/Life.meta.json
D studio/npc/Life.server.luau
D studio/npc/LifeArrive.luau
M studio/npc/LifeBites.luau
S studio/npc/LifeBodies.luau
M studio/npc/LifeBuilding.luau
S studio/npc/LifeCelebParty.luau
D studio/npc/LifeClock.luau
M studio/npc/LifeClub.luau
D studio/npc/LifeController.luau
M studio/npc/LifeDeps.luau
D studio/npc/LifeFood.luau
D studio/npc/LifeGeo.luau
D studio/npc/LifeHands.luau
D studio/npc/LifeHost.luau
D studio/npc/LifeJobs.luau
D studio/npc/LifeLeave.luau
S studio/npc/LifeLinks.luau
M studio/npc/LifeNames.luau
D studio/npc/LifeParties.luau
D studio/npc/LifePartyStep.luau
S studio/npc/LifePlaces.luau
M studio/npc/LifePoses.luau
D studio/npc/LifeSeek.luau
S studio/npc/LifeSetup.luau
D studio/npc/LifeSkyCar.luau
S studio/npc/LifeSpeech.luau
D studio/npc/LifeStaff.luau
S studio/npc/LifeState.luau
D studio/npc/LifeTidy.luau
D studio/npc/LifeVisits.luau
S studio/npc/LifeWalk.luau
D studio/npc/LifeWalkerTick.luau
D studio/npc/LifeWalkers.luau
D studio/npc/LifeWarm.luau
D studio/npc/Machine.luau
M studio/npc/NpcAnimNames.luau
M studio/npc/NpcAnimPlace.luau
M studio/npc/NpcAnimRecord.luau
M studio/npc/NpcAnimSlotBook.luau
M studio/npc/NpcAnimSlots.luau
M studio/npc/NpcApproach.luau
S studio/npc/NpcBody.luau
M studio/npc/NpcCast.luau
M studio/npc/NpcDrive.luau
M studio/npc/NpcFormation.luau
M studio/npc/NpcGait.luau
M studio/npc/NpcLooks.luau
M studio/npc/NpcManners.luau
M studio/npc/NpcParty.luau
M studio/npc/NpcPlan.luau
M studio/npc/NpcSense.luau
D studio/npc/NpcSlide.luau
M studio/npc/NpcSteer.luau
S studio/npc/NpcWalk.luau
M studio/npc/PlanMemo.luau
D studio/npc/Population.luau
M studio/npc/PoseHold.luau
M studio/npc/PostSlots.luau
M studio/npc/SeatBench.luau
S studio/npc/SeatGroups.luau
M studio/npc/SeatMemo.luau
M studio/npc/SeatOrder.luau
D studio/npc/SeatPrompt.luau
M studio/npc/SeatPrompts.meta.json
D studio/npc/SeatPrompts.server.luau
D studio/npc/Seating.luau
M studio/npc/ServeSpot.luau
D studio/npc/Service.luau
M studio/npc/SkyCarJoin.luau
D studio/npc/SkyCarPartyRules.luau
D studio/npc/Staff.luau
D studio/npc/StaffBus.luau
M studio/npc/StaffLines.luau
S studio/npc/StaffSites.luau
M studio/npc/StaffSpeech.luau
M studio/npc/StandSearch.luau
D studio/npc/TableJobs.luau
M studio/npc/TicketGroups.luau
S studio/npc/TidyRules.luau
D studio/npc/TrayCarry.luau
M studio/npc/VipBooths.meta.json
D studio/npc/VipBooths.server.luau
M studio/npc/WaitHold.luau
M studio/npc/WalkFail.luau
M studio/npc/WalkStats.luau
M studio/npc/WalkerTick.luau
D studio/npc/client/DeskPanel.client.luau
M studio/npc/client/DeskPanel.meta.json
M studio/npc/client/DeskRows.luau
D studio/npc/client/GuestPages.luau
M studio/npc/client/HouseClient.client.luau
M studio/npc/client/HouseClient.meta.json
M studio/npc/client/NpcAnimBase.luau
M studio/npc/client/NpcAnimBody.luau
M studio/npc/client/NpcAnimLock.luau
M studio/npc/client/NpcAnimNames.luau
M studio/npc/client/NpcAnimPathRun.luau
M studio/npc/client/NpcAnimPlace.luau
M studio/npc/client/NpcAnimPlayer.client.luau
M studio/npc/client/NpcAnimPlayer.meta.json
M studio/npc/client/NpcAnimRecord.luau
M studio/npc/client/NpcAnimSlotRun.luau
M studio/npc/client/NpcGait.luau
M studio/npc/client/NpcNames.luau
D studio/npc/client/PartyHud.client.luau
M studio/npc/client/PartyHud.meta.json
M studio/npc/client/PartyLayout.luau
M studio/npc/client/PartyLook.luau
D studio/npc/client/PartyMarker.luau
M studio/npc/client/PartyNames.luau
D studio/npc/client/SeatClient.client.luau
M studio/npc/client/SeatClient.meta.json
D studio/npc/client/TrailClient.client.luau
M studio/npc/client/TrailClient.meta.json
D studio/npc/client/TrailRules.luau
D studio/npc/client/VipBooth.luau
D studio/npc/client/VipBoothClient.client.luau
M studio/npc/client/VipBoothClient.meta.json
S studio/npc/tests/arriverules.luau
M studio/npc/tests/benchmemo.luau
S studio/npc/tests/buildretry.luau
M studio/npc/tests/castfilter.luau
M studio/npc/tests/castturn.luau
M studio/npc/tests/crowdrules.luau
S studio/npc/tests/deskrows.luau
M studio/npc/tests/dinerposes.luau
M studio/npc/tests/djway.luau
M studio/npc/tests/garments.luau
M studio/npc/tests/garments.sh
S studio/npc/tests/guest_pages.luau
S studio/npc/tests/hostdesk.luau
D studio/npc/tests/hostdesk_runtime.luau
M studio/npc/tests/kit.luau
M studio/npc/tests/kit.sh
S studio/npc/tests/kitchen.luau
M studio/npc/tests/kitload.luau
S studio/npc/tests/life.luau
M studio/npc/tests/lifebites.luau
M studio/npc/tests/lifenames.luau
M studio/npc/tests/lookrules.luau
M studio/npc/tests/looks.luau
M studio/npc/tests/npcanim.luau
M studio/npc/tests/npcanimrun.luau
M studio/npc/tests/npcanimslots.luau
M studio/npc/tests/npcdrive.luau
M studio/npc/tests/npcgait.luau
M studio/npc/tests/npcnames.luau
M studio/npc/tests/npcplan.luau
M studio/npc/tests/npcslide.luau
M studio/npc/tests/partyfixes.luau
M studio/npc/tests/partylayout.luau
M studio/npc/tests/planmemo.luau
S studio/npc/tests/prunes.luau
S studio/npc/tests/run.luau
S studio/npc/tests/seatgroups.luau
S studio/npc/tests/seatprompts.luau
M studio/npc/tests/servespot.luau
S studio/npc/tests/skycarjoin.luau
S studio/npc/tests/skycarlife.luau
S studio/npc/tests/staffbus.luau
M studio/npc/tests/stafflines.luau
S studio/npc/tests/staffsites.luau
M studio/npc/tests/stalls.luau
M studio/npc/tests/stands.luau
M studio/npc/tests/steer.luau
M studio/npc/tests/streetfloor.luau
S studio/npc/tests/tablejobs.luau
S studio/npc/tests/tidyrules.luau
S studio/npc/tests/trail.luau
S studio/npc/tests/traycarry.luau
S studio/npc/tests/vipbooth.luau
S studio/npc/tests/waiting.luau
S studio/npc/tests/walkertick.luau
M studio/npc/tests/walkplaces.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKit.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitAudio.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitAudioRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitClient.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitGo.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitGoRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitGuard.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitHud.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitHudRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitJson.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitLocks.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitLocksRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitLog.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitNames.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitNoise.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitProbe.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeClient.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeNames.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRead.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRec.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeAsk.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeClient.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordAims.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordBeat.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLanding.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLimits.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordSteps.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCtx.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeMixerClient.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeNames.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeSnap.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeWorld.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesCoord.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitRun.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitSeatRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitSizes.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitSky.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitSkyRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitStaged.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitStream.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitStreamRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitUndo.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitUndoRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitView.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitViewRules.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitWalk.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkProbe.luau
M studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkRules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_audio_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_hud_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_json.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_locks_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_noise.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_probe_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_rec_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_aims.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_beat.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_eclipse.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_burst.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_canopy.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_carousel.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_kick.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_quiet.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_reduce.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_runway.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_judge.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_landing.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_limits.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_seat_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sky_go_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_stream_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_undo_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_view_rules.luau
M studio/services/ServerStorage/DalbitPlayKit/tests/playkit_walk_rules.luau
```

### LIFE-20 | Medium | Confirmed | Quality | The host API and fixtures use party IDs while the live host requires records

- **Subsystem and risk.** studio/npc/Staff.luau:92,138-140,507,527 types the queued party as `number?`. studio/npc/tests/run.luau:1128-1135,1537 queues IDs. LifePartyStep.luau:130 and LifeHost.luau:73 instead queue the entire party twice. LifeHost.luau:52-58,84-85,148-150 reads .state, checks object identity in partySet and returns .size. Following the declared contract in a new caller would break pruning on a number or miss the lookup. LifeDeps.luau:46 erases Staff's type with `:: any`.
- **Verification and direction.** Compared production and passing fixture argument shapes on both host desks. Use a typed arrival payload, generic if the pure queue genuinely needs both shapes. Medium complexity. Include a production-shaped party with the same ID but distinct identity, a player and a departure in the fixture. Preserve identity-based deduplication.

### LIFE-21 | Medium | Confirmed | Quality | The move bridge advertises an array but consumes a class-count map

- **Subsystem and risk.** studio/npc/LifeFood.luau:215,223-226 accepts `classes: { string }?`. Kitchen.luau:493-514 reads `classes[class]` with string keys. studio/services/ServerScriptService/DalbitFood/FoodRules.luau:610-631 and FoodMoves.luau:69-72 pass a class-to-count dictionary. An array matching the declared API would select no items. studio/npc/FoodBus.luau:18-28,200-224 documents move and bill but supplies neither typed callback slot alongside order. LifeFood.luau:502-505 adds them later through its untyped dependency.
- **Verification and direction.** Traced Drink as key versus array element in the split predicate. Current production passes the dictionary. Future callers and static checks are misled. Use the same class-count type at the bus and the kitchen and declare the callback slots explicitly. Low complexity. Check typing through both modules and partial and whole transfers, retaining nil as whole-ticket selection.

### LIFE-22 | High | Confirmed | Bug | A walk can report arrival one floor above its destination

- **Subsystem and trigger.** A party transitions from HWA to UMBRA or ECLIPSE. These itineraries exist at studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:39-55. The upper dining wing and lower rooms overlap in plan, with 20 studs between levels (studio/build/Plan.luau:393-409,933-947,1069-1071). Give a walker a valid path down the stairs while its current feet are directly over the endpoint or it passes above it en route.
- **Evidence and result.** studio/npc/LifeWalk.luau:174-180 checks feet height on its early return. The normal route then goes through NpcWalk.luau:256-258,665-676 which tests only `flat(npc.root.Position) - flat(goal)` before a single move. Horizontal distance zero ends the walk on the wrong floor. NpcParty.luau:283-286 does the same in formation, as does NpcPlan.luau:150-152,170-174 for the path endpoint. LifeWalk.luau:427-452,726-733 tries seating or records the new venue with no step down. A server may act at the wrong level, a diner can skip the stair walk, and LifeCelebParty.luau:519-526,578-587 can report arrival at a distant spot.
- **Verification and direction.** Evaluated equal X/Z with the floor difference above. The 16 passing npcplan cases include a wrong-floor stand query (studio/npc/tests/npcplan.luau:185) but no wrong-floor endpoint success bound. Use feet height and an appropriate level tolerance consistently through path end, leader, follower and final checks. Medium complexity. Regress stacked goals, stairs and same-level rugs/slopes, preserving deliberate flat steering.

### LIFE-23 | Medium | Confirmed | Bug | NPCs dodge players on other floors

- **Subsystem and evidence.** studio/npc/NpcWalk.luau:316-344 compares a player's `flat(r.Position)` with flat NPC position before picking the nearest player to avoid. studio/npc/CastFilter.luau:80-105 gives it all rooted characters. Unlike NpcSense.luau:179-183 there is no height check. An upper-floor player two studs ahead in plan and twenty studs above a lower-floor server still satisfies all thresholds (studio/build/Kit.luau:6940-6942). On a clear aisle it steers three studs sideways at :726. A false nearest player can also displace a real person on the same floor from the decision.
- **Impact and direction.** This is separate from arrival detection. A valid, entirely same-floor route zigzags or spends extra probes in response to unrelated movement upstairs. Compare vertical overlap before projecting candidates, with a stair allowance. Low complexity. Check an upstairs-only player, overlapping players with the nearer one upstairs and a same-floor player. The threshold result is arithmetic, without runtime movement measurement.

### LIFE-24 | Medium | Strong evidence | Reliability | A replanned walk can reuse clearance from another waypoint

- **Subsystem and evidence.** NpcWalk.luau:127-135 requires a free target and straight line at every new waypoint. studio/npc/NpcWalk.luau:517,591-618,653-665,761-766 creates `sv` once per walk and reuses it over different paths. studio/npc/NpcSteer.luau:128-142,175-202 caches floor height, fit and plain-path status by numeric waypoint index. Replanning from another position commonly restarts at index 2. If it follows a recently checked index 2 before the next sense, no check runs for a completely new target. Even on a sense the floor read is skipped for the same index. A previous refusal, plain fallback or stale height can also persist. KitNpc.luau:1028-1034 senses every other update.
- **Impact and verification.** Traced a blocked two-point route followed immediately by another at the same index. The old true fit can send a walker toward furniture, or a stale height can suppress a valid sidestep on a stair. No live collision rate measured. Reset path-dependent state on each new route or key it to actual path and point identity. Low complexity. Inject a blocked route, change direction and floor at the reused index and count clearance calls, keeping the intended sense cadence between unchanged points.

**06:00:08 UTC.** Confirmed height handling, replan state and crowd filters through NpcWalk, NpcSense, NpcParty, NpcManners, NpcSteer, NpcCast and CastFilter. PlanMemo.lookup does compare both start and goal heights. Direct Luau checks passed npcplan 16, planmemo 13, npcdrive 8, castfilter 4 and steer 35. Castturn and stalls stopped at their missing fixture assertions. The standard luau_bundle.py runner writes a private tree. A read-only pipe of its existing bundle_text into Luau gave no test results, and /dev/stdin was not supported. No bundled results are claimed. Next are path query cost, seat cache, parallel movement and crowd lifetimes.

Coverage changes. Totals now D 64, S 47, M 185.

```
D studio/npc/CastFilter.luau
S studio/npc/LifeDeps.luau
D studio/npc/LifeWalk.luau
D studio/npc/NpcCast.luau
D studio/npc/NpcDrive.luau
D studio/npc/NpcManners.luau
D studio/npc/NpcParty.luau
D studio/npc/NpcPlan.luau
D studio/npc/NpcSense.luau
D studio/npc/NpcSteer.luau
D studio/npc/NpcWalk.luau
D studio/npc/PlanMemo.luau
S studio/npc/tests/castfilter.luau
S studio/npc/tests/castturn.luau
S studio/npc/tests/kitload.luau
S studio/npc/tests/npcdrive.luau
S studio/npc/tests/npcplan.luau
S studio/npc/tests/planmemo.luau
S studio/npc/tests/stalls.luau
S studio/npc/tests/steer.luau
```

### LIFE-25 | Medium | Confirmed | Reliability | A redirected party can still sit at its abandoned table

House guest routing. A player occupies one chair as two guests are walking up to a group. The entire party should stop using that group. `studio/npc/LifeSeek.luau:180-198` sends `Event.Taken` and `studio/npc/Machine.luau:274-276` enters Seek. On a normal reselection, LifeSeek:83-88,126-155 releases the old claims, claims a new group and sends new seat wants. `studio/npc/LifeParties.luau:296-310` changes the epoch and replaces `m.want`. But `studio/npc/LifeWalkers.luau:202-217,228-245` is still blocked in the old `pcall(runWant, r, want)`. `studio/npc/LifeWalk.luau:164-172,212-242,401-457` calls `go(r, points[k], C.SitReach, to, nil, opts)` with no keep callback, waits for a bench and calls `sitDown(npc, first)` without rechecking this want or claim. Even the other chair, empty or reissued to a different party, is still eligible. The replacement is serialized behind the stale walk and possible bench wait. Once it finally starts, it immediately stands that guest back up. This applies even when the initial takeover was correctly detected.

Static interleaving. In a two-group fixture suspend guest B before reaching the still-empty chair, give A's chair to a player, reselect the second group, resume B and observe an old sit before the new want. Supply the old want's identity through approach, waits and seat commitment, as in the interruptible walk at LifeWalk:675-679. Assert zero old sits, slides and retry delays on cancellation, including a retarget while already queueing. Medium effort across walkers and bench cleanup. Keep forced seating and interrupted-slide recovery intact.

### LIFE-26 | Low | Confirmed | Performance | Walks excluded from the memo still copy the waypoint list

Path planning. `studio/npc/NpcWalk.luau:582-589,604-631` builds `query`, `trial` and an initial points table, then on the first successful plan executes `trial.points = {}` and `trial.points[i] = waypointAt(w)` regardless of `memoable`. For party members, direct plans or ordinary callers without opt-in, `studio/npc/PlanMemo.luau:172-174` explicitly returns false. Both lookup and settlement are guarded and those copied points have no reader. Life opts in on the main attempt (`studio/npc/LifeWalk.luau:120-124,212-214`) but formation members still bypass the memo. For N ineligible first-plan successes with L waypoints on average this is N×L extra projections and stores, and four table constructions per walk at source level. Those are static counts. The engine path search may easily dominate them.

Guard the copy at minimum and allocate query and trial lazily for eligible walks. Low complexity, watch first-plan counters on retries and warm hits. Compare tables, projections and GC/step time over a fixed formation route plus a solo cache hit, with identical path counts, hit counts and endpoints. The existing planmemo tests check eligibility and settlement but cannot see these runtime allocations.

### LIFE-27 | Low | Confirmed | Performance | A successful approach search throws away the path before walking it

House path recovery. Once per `go` that needs the off-mesh fallback (`studio/npc/LifeWalk.luau:229-237`), `walkIn` (:130-145) asks for a stage point. `studio/npc/NpcApproach.luau:208-238` can ask up to StandRings path questions after checking geometry (4 in `studio/build/Kit.luau:6933`, wired via `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:1128`). `studio/npc/NpcWalk.luau:298-312` creates and computes a full path and materializes waypoints, just to evaluate `~= nil`. LifeWalk:136 immediately sends the same stage to walkTo with nil points. On a cold, unchanged, ordinary successful route from the same position, NpcWalk:531-567,604-618 computes a second path. Thus for K such recoveries there are K redundant successful path queries and waypoint lists. This is source accounting limited to equivalent searches, with no claim about how often it happens or whether the second plan is always equivalent.

Return the successful path with its stage and keep it for the first leg only when the start, radius, endpoint tolerance and clearance policy still agree. Retain the live Blocked response if possible. Low to medium effort, since supplying a bare waypoint list loses that response (NpcWalk:433-435). Count ComputeAsync calls, waits and recovery success over fixed narrow goals with a cold memo, an intervening blockage, a too-short path and a cancellation. Existing `NpcWalk.stats.paths` covers both calls.

**06:02:55 UTC.** After a second context compaction, followed stale seat requests, path fallback and the club handoff through LifeClub, LifeCelebParty and CelebRuntime:745-795. Rejected simultaneous ordinary dancing on lend because setStep issues away and waits for arrived before lending the body. BenchMemo.take correctly preserves a newer lookup at a different seat. Direct Luau checks passed benchmemo 5, npcslide 3 and djway 6. Stands needs the offline fixture bundle. Next are animation records and client lifecycle, NPC appearance and population, then PlayKit.

Coverage changes. Totals now D 70, S 50, M 176.

```
D studio/npc/BenchMemo.luau
D studio/npc/LifeCelebParty.luau
D studio/npc/LifeClub.luau
D studio/npc/NpcApproach.luau
D studio/npc/SeatBench.luau
D studio/npc/SeatMemo.luau
S studio/npc/tests/benchmemo.luau
S studio/npc/tests/djway.luau
S studio/npc/tests/npcslide.luau
S studio/npc/tests/stands.luau
```

### LIFE-28 | Medium | Confirmed | Reliability | The DJ animation queue can keep missed drops until the song returns

Client NPC animation. `studio/club/ClubLifeMusic.luau:389-405,419-426,441-446` publishes a Shot for a stationary hype DJ keyed to a song and a point in that song. It only explicitly stops the shot here if the DJ is moving. `studio/npc/client/NpcAnimSlotRun.luau:109-124,134-149,225-264` appends all Shot records. A record that missed its song gets `return WAIT` before any deadline is set. Only an already due record with an unloaded track gets the load timeout. Moving to a different song and receiving newer shots never evicts that missed record. `studio/npc/client/NpcAnimPlayer.client.luau:105-114` steps every streamed body every Heartbeat. With Q missed drops on a body, every frame revisits Q records until slot stop, stream-out, or the same song returns. A later play of the same key can also fire the obsolete one-shot when it reaches that cue.

Static repro. Use the Shot fixture of `studio/npc/tests/npcanimrun.luau:344-350` with clock Music, key A, future start. Change the listener from A to B before the start and keep the stationary body streamed while B shots arrive. Inspect waiting length, then replay A. Existing tests cover the intended short hold for a delayed listener and an unloaded track, which are distinct. Bound a shot to the relevant song occurrence or a server-clock validity interval, keeping listener delay and pause behavior. Medium complexity across publisher and client. Include skipped, paused, buffered, repeated and streamed-in cases. Measure outstanding queue depth and heartbeat visits, not an assumed frame-rate impact.

### LIFE-29 | Medium | Strong evidence | Reliability | A late venue configuration can silence an NPC music clock for the session

Client initialization. `studio/npc/client/NpcAnimPlayer.client.luau:48-57,60-68,105-115` waits for two module folders, then caches a reader on the first tagged body of a venue. If the venue Configuration has yet to replicate, `studio/club/client/VenueHere.luau:44-51,79-84` returns nil and `studio/club/client/VenueHeard.luau:97-101,174-188` throws `"its Configuration has not arrived"` inside the one-time builder. `studio/club/client/VenueSets.luau:44-61` sets `asked[id] = true` even on that failure. The reader stays cached across body removals, always returns nil and `studio/npc/client/NpcAnimSlotRun.luau:134-148` cannot start a Music record. A player joining a running venue could miss all of those dance starts despite the configuration becoming available shortly afterwards.

The ordering is an unmeasured replication condition. Permanent failed build behavior is intentional for generic sets and covered by `studio/club/tests/venuesets.luau:77-93`. Distinguish a temporary missing instance from a malformed venue before consuming that attempt. Low to medium complexity. Delayed-configuration fixture should recover once per venue without per-frame rebuilds or listeners surviving scope cleanup. Keep permanent invalid IDs bounded.

### LIFE-30 | Low | Confirmed | Performance | Every seated activity scans all parties before the pose roll

Diner animation. `studio/npc/LifeWalkers.luau:259-275` evaluates `LifePoses.between(m)` at each seated activity pick, normally every 4–10 seconds per diner (`studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:68`, holds and other activity can change that). `studio/npc/LifePoses.luau:71-102,128-138` eagerly requests `taken = taken(m)`. That builds a place record for the caller, then for every other party, and a list of tablemates with pose and fade metadata. For other groups with a seat, `studio/services/ServerScriptService/DalbitFood/Food.server.luau:297-305` also resolves the place. Only after this work does `studio/npc/DinerPoses.luau:114-125` return on an existing pose, a busy diner, no uploads, recent exit or the chance gate. KitNpc:1308 sets Chance to 0.3. For A activity picks and P parties that is about A×P place records. Among otherwise eligible picks, about 70% of scans are discarded even before checking availability. This is an expected count from the configured probability, not a timing sample.

Compute the tablemates lazily only once a pose is eligible and the roll has passed. Low complexity. Preserve the random draw sequence and simultaneous claims including fades. Use the busy, no-draw and chance tests in `studio/npc/tests/dinerposes.luau:98-141`, counting place resolutions and comparing allocation and activity time at steady populations.

### LIFE-31 | Low | Confirmed | Reliability | A failed one-shot can suppress all later poses on a diner

Server animation bookkeeping. If a non-looping Shot fails to load, `studio/npc/NpcAnimSlots.luau:113-143,163-167,197-203` records `s.failed[id] = true`, returns zero for unknown length and still leaves the record active. `studio/npc/NpcAnimSlotBook.luau:50-64` treats unknown length as no end, then `return ends == nil or now < ends`. The client drops a missing or timed-out one-shot (`studio/npc/client/NpcAnimSlotRun.luau:236-245`), but the server still considers the diner busy. `studio/npc/LifeBodies.luau:64,275-286` includes the Shot slot, which `studio/npc/DinerPoses.luau:142-163` treats as Action, so the activity logic at :118-120 skips every pose until another shot, a stop, or the shared length cache acquiring this asset from another body. Ordinary bites and meal processing may still continue.

Repro with an uncached shot id, a failed LoadAnimation, otherwise idle diner and no replacement shot. `studio/npc/tests/npcanimslots.luau:189` checks that an initially unknown length still plays, which should remain true while loading. Bound the server's unresolved one-shot grace period and expire terminal load failures. Low to medium effort. Exercise permanent failure, successful late load, and a looped record that must remain live.

### LIFE-32 | Low | Confirmed | Quality | A passing uniform test checks an obsolete 23-person roster

NPC appearance fixtures. `studio/npc/tests/looks.luau:65-75,515-528` maintains a hand-counted `ROSTER` and asserts `#pool <= n` to ensure each look can be worn. The live assignment logic reads the complete roster via `studio/npc/LifeStaff.luau:566-573,597-603` and `studio/npc/HouseRules.luau:693-721`. Counting the actual `look =` values in `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:327-541` yields 27 entries including 2 HwaHost, 13 HwaFront and 2 CartBar, where the test says 1, 11 and 1. The separate `studio/npc/tests/kit.luau:354-365` checks only for a nonempty pool for each real key.

Direct `luau studio/npc/tests/looks.luau` passed 23 checks despite the drift. A second CartBar variant for the park attendant could be rejected even after updating the intended pool size. Removing the final wearer of an existing key could also leave that key undetected by both checks. Move the capacity and reverse membership assertions to the fixture with the actual Kit. Low complexity. Keep a separate design assertion for the intended number of curated variants and differentiate roster entries from copied bay postings.

### LIFE-33 | Low | Confirmed | Quality | Both the main and fallback rigs use the same deprecated constructor

NPC creation. `studio/npc/NpcLooks.luau:230-255` routes both `build` and `plain` through `Players:CreateHumanoidModelFromDescription`. The checked-in API contract explicitly marks this deprecated at `tools/luau/globalTypes.None.d.luau:14457-14458`, with the corresponding Async form at :14486. `studio/npc/HouseLooks.luau:38-41`, `studio/npc/LifeBodies.luau:163-178` and `studio/streets/StreetLooks.luau:105` all use this seam. On a constructor compatibility failure, dropping clothing and retrying the same API cannot recover. This is concrete maintenance exposure across both branches, with no evidence of an outage on this revision. The looks tests explicitly duplicate the slot rules without invoking the constructor (`studio/npc/tests/looks.luau:7-9`).

Use the pinned replacement at the common construction boundary and preserve the asynchronous error and retry contract. Low implementation complexity with engine-level compatibility risk. Exercise a dressed R15 rig, plain fallback, rest-pose constraints, and failed creation during shutdown.

**06:05:30 UTC.** Checked actor streaming and clock readers, animation publication, pose gating, menu lookup at bites, rig construction and roster drift. NpcBody:361 sets Atomic before play, and LifeBodies:220-224 rereads the assigned sequence-bearing record. Direct Luau checks passed npcanim 15, npcanimrun 32, npcgait 2, npcnames 4, lifenames 4, dinerposes 29, lifebites 7, looks 23, crowdrules 4, servespot 4, stafflines 15 and partylayout 19. Npcanimslots passed 11 using -a with the exact NpcAnimSlots and NpcBody source. Next are support modules, metadata, and the PlayKit session, probe and recipe paths.

Coverage changes. Totals now D 93, S 73, M 130.

```
D studio/npc/Crowd.luau
D studio/npc/CrowdRules.luau
D studio/npc/DinerPoses.luau
S studio/npc/Garments.luau
S studio/npc/HouseLookData.luau
D studio/npc/HouseLooks.luau
D studio/npc/LifeBites.luau
S studio/npc/LifeNames.luau
D studio/npc/LifePoses.luau
S studio/npc/NpcAnimNames.luau
D studio/npc/NpcAnimPlace.luau
D studio/npc/NpcAnimRecord.luau
D studio/npc/NpcAnimSlotBook.luau
D studio/npc/NpcAnimSlots.luau
D studio/npc/NpcGait.luau
D studio/npc/NpcLooks.luau
D studio/npc/client/HouseClient.client.luau
D studio/npc/client/NpcAnimBase.luau
D studio/npc/client/NpcAnimBody.luau
D studio/npc/client/NpcAnimLock.luau
S studio/npc/client/NpcAnimNames.luau
D studio/npc/client/NpcAnimPathRun.luau
D studio/npc/client/NpcAnimPlace.luau
D studio/npc/client/NpcAnimPlayer.client.luau
D studio/npc/client/NpcAnimRecord.luau
D studio/npc/client/NpcAnimSlotRun.luau
D studio/npc/client/NpcGait.luau
S studio/npc/client/NpcNames.luau
S studio/npc/tests/crowdrules.luau
S studio/npc/tests/dinerposes.luau
S studio/npc/tests/garments.luau
S studio/npc/tests/garments.sh
S studio/npc/tests/kit.luau
S studio/npc/tests/kit.sh
S studio/npc/tests/lifebites.luau
S studio/npc/tests/lifenames.luau
S studio/npc/tests/lookrules.luau
D studio/npc/tests/looks.luau
S studio/npc/tests/npcanim.luau
S studio/npc/tests/npcanimrun.luau
S studio/npc/tests/npcanimslots.luau
S studio/npc/tests/npcgait.luau
S studio/npc/tests/npcnames.luau
S studio/npc/tests/partylayout.luau
S studio/npc/tests/servespot.luau
S studio/npc/tests/stafflines.luau
```

### LIFE-34 | Medium | Confirmed | Bug | A seat sweep keeps moving the test player after PlayKit closes

PlayKit cleanup. `studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau:289-327` records the root's CFrame and spawns a detached run. The only cancellation test (:260-269) is at the start of a case. `runCase` (:228-250) yields during unseating and settling, then calls `character:PivotTo`, `seat:Sit`, `free` and another pivot without checking the run. Even final cleanup (:281-286) reacquires a body and pivots it. `studio/services/ServerStorage/DalbitPlayKit/PlayKit.luau:150-162` applies undo and destroys the run immediately. Destroying the state folder does not cancel this spawned function.

Static repro. Start seated, call run, then close during the first settle delay. The old worker can subsequently place the player at the test table, remove its seat weld and move it again after another tool has teleported it. A respawn or change of first player also puts a different body within reach of a cleanup intended for the old root. Close should end the worker's authority. Tie mutations to the run and exact character, checking after waits and before final cleanup. Medium complexity across the detached loop and undo. Test close during each wait, reopen immediately and respawn. Assert no old move, sit or unseat after close.

### LIFE-35 | Medium | Confirmed | Bug | Missing head clearance can still pass the vent gate

PlayKit seat validation. `docs/ops/gates.md:525-535` requires the raised vent top below the seated head's bottom. `studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau:102-110,243-256` admits a character with no Head, or one losing it during the settle delay, then records nil. `studio/services/ServerStorage/DalbitPlayKit/PlayKitSeatRules.luau:140-153` only inserts the clearance row when `params.headBottom ~= nil`. The aggregate :356-375 in PlayKitSeat accepts the remaining checks. This can provide a green verdict with no evidence for that required dimension.

Reproduced by the existing passing test `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_seat_rules.luau:96-102`, which explicitly expects `v.pass and not found`. Require a valid seated head measurement for vent certification, leaving hood cases unaffected. Low complexity. Test missing head as failed or incomplete, touching and positive clearance, and a player who stands or resets before the sample.

### LIFE-36 | Medium | Confirmed | Quality | The default seat sample cannot demonstrate the documented set of cases

PlayKit gate. `docs/ops/gates.md:523-535` describes a new terrace grill **and** the slice terrace grill, a lightless table, a slice table with its HoodLight, and a banquette. `studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau:171-203` stores the first model per kind, with a single `NAMES.Kind.Vent` and no slice distinction. The banquette selector runs on the same model, so a table can even supply two cases. `studio/build/Plan.luau:897` has six terrace rows, `studio/build/Build/Systems.luau:347` builds the first and `studio/build/Build/ZonesMain.luau:435-440` builds the rest. The handoff cannot show both independent terrace results from one selected Vent row. Conversely, `studio/build/Build/Furniture.luau:537-546,865` creates HoodLight unconditionally for hood assemblies through `studio/build/Kit.luau:6630-6645`. A place consisting of these current hoods alone will always have the lightless default missing, making `#missing == 0` false (:375). No assumption about the actual served snapshot.

Use fixtures with both terrace families, a lit table, a directly parented banquette and the required lightless case. Check which model and seat each verdict actually covered. Align the default case identities with the gate and distinguish required fixtures unavailable in the current authored world from a failed animation. Medium effort coordinating PlayKit with builders and gate documentation. Preserve the ability to test deliberate lightless fixtures.

### LIFE-37 | Low | Confirmed | Performance | Default seat discovery probes every descendant for two children

PlayKit setup. On every default `PlayKitSeat.run`, `studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau:171-193,299-305` materializes the complete root's descendants and, even after computing `isTable`, runs both `d:FindFirstChild(G.Hood)` and `d:FindFirstChild(G.Vent)` before the condition. It then scans matching tables for seats including when a kind has already been found. For D descendants and T tagged table models this issues 2D child lookups instead of 2T plus up to two seat enumerations per match. This is synchronous setup time before the detached worker, once per sweep. No impact estimate for live gameplay.

Filter on the model and SizzleAt marker before looking up children. Stop once each required distinct case is collected where the sample policy allows. Low complexity, keep the missing-case report complete. Count calls and wall time until run returns on a representative build, comparing selected instances, including a missing-kind build.

**06:07:58 UTC.** Traced the remaining NPC helpers, metadata to Rojo routing, host speech rate limits, walk failure reporting, geometry and party layout. Direct Luau checks passed walkplaces 31 and partyfixes 6. Started PlayKit with brief 70, brief 83, docs/ops/gates.md and the module contracts. A Go teleport explicitly remains after close. Seat moves are registered for undo. Twenty direct PlayKit Luau test files reported zero failures, including seat_rules 13, undo_rules 6 and noise 6. Nine fixture-dependent cases remain offline-only source checks. Upcoming are walk probes, recorder, HUD, staging, logs and recipes.

Coverage changes. Totals now D 116, S 107, M 73.

```
D studio/npc/ArriveRules.luau
D studio/npc/ClubSpots.luau
D studio/npc/Clubbers.luau
S studio/npc/DjWay.luau
S studio/npc/FillOrder.luau
D studio/npc/FrameLazy.luau
S studio/npc/GuardExits.luau
S studio/npc/HostDeskRun.meta.json
S studio/npc/HostDeskRun.server.luau
S studio/npc/Life.meta.json
D studio/npc/LifeBuilding.luau
S studio/npc/NpcFormation.luau
D studio/npc/PoseHold.luau
S studio/npc/PostSlots.luau
S studio/npc/SeatOrder.luau
S studio/npc/SeatPrompts.meta.json
S studio/npc/ServeSpot.luau
D studio/npc/SkyCarJoin.luau
S studio/npc/StaffLines.luau
D studio/npc/StaffSpeech.luau
S studio/npc/StandSearch.luau
D studio/npc/TicketGroups.luau
S studio/npc/VipBooths.meta.json
D studio/npc/WaitHold.luau
S studio/npc/WalkFail.luau
S studio/npc/WalkStats.luau
D studio/npc/WalkerTick.luau
S studio/npc/client/DeskPanel.meta.json
D studio/npc/client/DeskRows.luau
S studio/npc/client/HouseClient.meta.json
S studio/npc/client/NpcAnimPlayer.meta.json
S studio/npc/client/PartyHud.meta.json
D studio/npc/client/PartyLayout.luau
S studio/npc/client/PartyLook.luau
S studio/npc/client/PartyNames.luau
S studio/npc/client/SeatClient.meta.json
S studio/npc/client/TrailClient.meta.json
S studio/npc/client/VipBoothClient.meta.json
S studio/npc/tests/partyfixes.luau
S studio/npc/tests/streetfloor.luau
S studio/npc/tests/walkplaces.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKit.luau
S studio/services/ServerStorage/DalbitPlayKit/PlayKitGo.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitGuard.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitLog.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitNames.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitNoise.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRun.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSeatRules.luau
S studio/services/ServerStorage/DalbitPlayKit/PlayKitSky.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitUndo.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitUndoRules.luau
S studio/services/ServerStorage/DalbitPlayKit/PlayKitWalk.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_noise.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_seat_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_undo_rules.luau
```

### LIFE-38 | Low | Confirmed | Bug | The JSON helper can throw or silently overwrite fields on mixed tables

PlayKit serialization. `studio/services/ServerStorage/DalbitPlayKit/PlayKitJson.luau:15-20,107-117,121-130,146-150,171-182` says only tables keyed exactly 1..n are arrays. `isArray` checks only `count == n` where n is the length boundary. A string key can offset a numeric hole. On a real Luau REPL in that directory, `require("./PlayKitJson").encode({1,nil,3,x=5})` failed at :180 with `invalid value (nil) at index 2 in table for 'concat'`. The object branch also uses `byName[tostring(k)]` without a collision check. Encoding `{[1]="numeric",["1"]="text"}` emitted `{"1":"text","1":"text"}` on this run.

A tool returning such a table loses its result despite a successful probe. Scope is the shared plain-table contract, with no evidence all ordinary replies contain these shapes. Validate the actual index set, handle string-key collisions explicitly and deterministically, and add those examples beside `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_json.luau:53-63`. Low complexity. Preserve dense arrays and sorted ordinary objects.

### LIFE-39 | Low | Confirmed | Bug | Rounding can convert a finite probe into invalid JSON

`studio/services/ServerStorage/DalbitPlayKit/PlayKitJson.luau:50-72` filters nonfinite inputs before rounding, then scales by 1000, floors and divides. Finite `1e308` overflows that intermediate. The direct Luau REPL returned the invalid bare token `inf` from `require("./PlayKitJson").encode(1e308)`, where a valid JSON number was expected. Extreme diagnostic inputs can break downstream decoding even though infinities themselves correctly become null. The direct test at `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_json.luau:39-49` covers actual infinities but skips large finite inputs. Avoid scaling numbers with no representable fractional part and use a JSON-valid finite representation. Low complexity. Verify both signs, large integer identifiers and ordinary fractional rounding.

### LIFE-40 | Medium | Confirmed | Reliability | A recorder can permanently truncate its own samples before pagination

PlayKit recorder. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRec.luau:16-20,85-93` promises samples shaped as `{ t, v }` but saves the result of the display encoder with the 2,000-character limit from `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecRules.luau:46-54`. Any long string attribute or combined keys and values can exceed it. `studio/services/ServerStorage/DalbitPlayKit/PlayKitJson.luau:201-209` appends a marker instead of producing complete JSON, and PlayKitRec:140-154 then inserts the undecodable text into the samples list. Raising `read`'s maxChars cannot recover it. With the real shape and encoder in the Luau REPL, one `Workspace.Door@State` value of 2,100 x characters produced `...[trimmed at 2000 of 2139 chars]`. This changes the sample type and loses later fields irreversibly.

Keep a complete bounded record or return a structured overflow result identifying the missing data. Apply presentation trimming only to replies. Medium effort, as the sampler permits 240 records and memory still needs a cap. Cover one oversize sample between two normal samples, multibyte text and pagination with a raised reply limit.

**06:10:48 UTC.** Correction to the earlier fixture gap. Passing the repository's luau_bundle.bundle_text output as in-memory chunks to Luau's REPL solved argv length without a scratch checkout or writing a test. I used Python -B to import the helper and loadstring with the original @path. The first Kit attempt leaked its stub script into the REPL module loader and failed at LifeNames:40. Isolating the root environment with setfenv resolved that invocation issue. Passed castturn 12, stalls 9, garments 8, kit 68, skycarlife 12, staffsites 7, stands 5, streetfloor 9 and waiting 359. The same approach ran all nine PlayKit fixture scripts, with 35 Eclipse calibration checks, stadium burst 4, canopy 14, carousel 10, kick 7, quiet 4, reduce 3, runway 5 and limits 8 passed. These are existing offline tests, no Studio results. Verified client vs server log marks, viewport restoration, sky cue timing, recorder bounds and JSON edge cases. Next are probe fidelity, pathfinding controls, recipes and report cross-checks.

Coverage changes. Totals now D 126, S 121, M 49.

```
D studio/services/ServerStorage/DalbitPlayKit/PlayKitClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitJson.luau
S studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRead.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRec.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSky.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSkyRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitStaged.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitView.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitViewRules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_json.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_probe_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_rec_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_eclipse.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_burst.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_canopy.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_carousel.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_kick.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_quiet.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_reduce.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_runway.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_limits.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sky_go_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_view_rules.luau
```

### LIFE-41 | Medium | Confirmed | Bug | Targeting a scrolling frame changes the HUD verdict for its rows

PlayKit HUD gate. `docs/ops/ui-loop.md:143-150` permits a ScreenGui or an inner path. `studio/services/ServerStorage/DalbitPlayKit/PlayKitHud.luau:74-99` introduces the scroll window in `enter`, called on children by `walk` (:101-117). But `scrolled` starts at `root.Parent` (:165-177) and `check` passes the root straight to `walk` (:220-229), so a ScrollingFrame chosen as root never contributes its own clip. For a screen containing a list with one visible row and another below the window, checking the screen drops the invisible row. Checking the list directly can report it outside its pane instead. `studio/player/client/HudOverlapRules.luau:70-76,99-126` depends on that clip to omit a row. The same traversal also fails a lone label as an empty walk when it is the root.

Apply the root's clip once along with its ancestors, and define whether a leaf root should itself be checked. Low complexity, keep parent pane identity intact. Compare the same list via both entry paths with fully hidden, partially clipped and overlapping visible rows. The four checks in `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_hud_rules.luau` exercise report splitting, leaving this traversal uncovered.

### LIFE-42 | Low | Confirmed | Performance | GUI and prompt probes build every record for each page

PlayKit diagnostics. `studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRead.luau:138-162` builds every prompt's full name, world position and range record before paging. `studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeClient.luau:89-104,117-123` does the same for GUI rows, computing ancestor paths, text, layout and click points after sorting but before slicing. Default limit is 20 (`studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeNames.luau:43-46`). For N matches and P calls to read all pages this yields P×N costly row constructions instead of N. For example, 200 prompts across ten calls would build 2,000 rows. The underlying descendant walk and GUI ordering still need the complete candidate list. Counts are structural, no latency measurements.

Page the ordered instance references first, then project only that page. Low complexity, avoid stale snapshots across calls. Measure row conversions, memory and reply time on the documented whole-Building prompt query and a long button list, checking total, next and order parity.

### LIFE-43 | Low | Confirmed | Performance | Recording several fields resolves the same instance repeatedly per tick

PlayKit sampling. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecRules.luau:46-54,112-126` samples every 0.25 seconds up to 240 times with up to 16 target entries. For each field, `studio/services/ServerStorage/DalbitPlayKit/PlayKitRec.luau:50-66,85-94` splits the same path and descends from game again. At T paths, F requested fields each and depth D, a complete run can perform 240×T×F×D lookups on present targets. Four attributes at depth five for 16 targets would cost 76,800 lookups, compared with 19,200 when resolved once per sample. No measured time claimed.

Pre-split each specified path and reuse a target within one sample. Low complexity. Re-resolve between samples to observe replacement instances. Measure splits, lookups and sampling drift using a multi-field spec with a removed and reinserted target and verify missing fields remain absent.

### LIFE-44 | Low | Confirmed | Performance | A clean structural-lock check still formats every part's full path

PlayKit lock gate. Every sweep of the default Building and Context (`docs/ops/gates.md:337-344`, `studio/services/ServerStorage/DalbitPlayKit/PlayKitLocks.luau:34-57`) computes `path = p:GetFullName()` and constructs a record for every BasePart. Only up to 20 failures per root consume those paths (`studio/services/ServerStorage/DalbitPlayKit/PlayKitLocksRules.luau:50-59,68-95`). For B parts at average hierarchy depth H the current pass pays B name traversals and allocations over approximately B×H path components, even for a zero-failure result. The building and context snapshot totals, 58,567 and 22,466, include non-parts and are only an indication of tree scale.

Defer path resolution to the first listed failures while preserving the pure tally's counts, order and per-part double failure semantics. Low complexity. Compare full-name calls, elapsed time and exact reports on a clean build and a fixture with more than 20 failures. Avoid introducing one closure per part.

### LIFE-45 | Low | Confirmed | Reliability | A respawn during teleport can mix two different characters

PlayKit movement. `studio/services/ServerStorage/DalbitPlayKit/PlayKitGo.luau:114-122,156-166` gets Humanoid and root from character A, unseats, waits one frame, then reads `player.Character` again and computes `root.CFrame:ToObjectSpace(character:GetPivot())`. If character B has replaced A, the pivot offset now includes the displacement between the two spawns. It moves B, clears A's velocity and returns A's position. If the replacement happens during the streaming wait at :140-152, the status still reports an obsolete root. This can misdirect a subsequent recipe and make its reported position unreliable.

Force a character swap during each wait. Keep one character identity through the operation and either reacquire the complete body after a change or return a clear interrupted result. Verify the moved root, velocity target and reported position belong to the same live character. Low effort for the tool and callers. Preserve the deliberate policy that Go leaves the player at the destination.

### LIFE-46 | Medium | Strong evidence | Reliability | A pathfinding exception can count as the expected blocked door

PlayKit negative controls. `docs/ops/gates.md:481-488` requires evidence the control's goal is reachable open and unreachable with narrowed jambs. `studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkProbe.luau:145-153` wraps `path:ComputeAsync` in `pcall` but discards its boolean and error. If computation throws and the Path remains in a non-success status, the call becomes an ordinary nil path. Exhausting such attempts goes through :182-184 to `Class.Fail`. The outer `pcall` at :304-310 then succeeds, so `studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkRules.luau:229-230` accepts the combination of an open pass, `ran=true` and a shut failure. The standalone `an errored narrowed probe does not hold` assertion in `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_walk_rules.luau:75-80` exercises only `ran=false`.

Static repro with a Path double that succeeds before the blocker, then raises while exposing a non-success Status on all blocked attempts. Propagate computation failure separately from geometric rejection. Low to medium complexity. Ensure the blocker is always removed and an infrastructure error can never establish a passing negative control, while a genuine no-path result still can.

### LIFE-47 | Medium | Strong evidence | Reliability | A moving body can become the walk gate's reference floor

PlayKit geometry. `studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkProbe.luau:91-107` captures just the current player characters in `params.FilterDescendantsInstances = chars`. NPC body folders collected at :124-141 only reach the later path queries. Arrival and target points as well as both controls (:198-211,288-295) use `floorAt` directly, taking the first ray hit's Y without checking for a body or seat. A queryable NPC part, a respawn, or a joining character during the long sweep can therefore move an endpoint vertically, misclassifying geometry based on transient traffic. `docs/ops/gates.md:467-471` permits running with Life active. The regular walk code already has a body-aware casting path at `studio/npc/NpcCast.luau:117-149`.

Repeat a target before and after placing a queryable body below the ray origin at that target, including a player who joined after start. Record hit instance and computed floor. Exclude current bodies at endpoint selection, preserving the intentional pit and raised-floor detection. Medium complexity, compare static geometry coordinates against the same scene with no actors. No live hit frequency measured.

### LIFE-48 | Low | Confirmed | Quality | The path failure diagnostic can contradict its verdict

PlayKit walking. If no waypoint list is found, `studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkProbe.luau:174-184` runs a further `pathTo` and returns `Class.Fail, path.Status.Name` from different observations. During a navmesh update a target can thus say FAIL with a Success status from a second attempt whose endpoint was never judged. For each exhausted search this also adds a new path query solely for its status. The baseline requires interpreting each failed target (`docs/ops/gates.md:459-466,497-498`). Keep the rejection reason of the actual judged attempt, or separately label and judge a retry. Low complexity. Use a sequence of failed attempts followed by a successful one and require that the reported status and endpoint describe the verdict's attempt.

**06:14:28 UTC.** Traced PlayKit probe, command filters, client reports, HUD, walk and streamed measurement paths, then followed recipe startup through world access, hand cleanup and GUI probes. Negative controls include lock roots absent (fails), Go's deliberate change of location and horizontal-only walking per its contract. Direct walk 14, audio 5, stream 4, HUD 4, locks 6 and sizes 6 checks passed. Next are recipe setup, food evidence, sound and coordination, then final NPC verification.

Coverage changes. Totals now D 151, S 126, M 19.

```
D studio/services/ServerStorage/DalbitPlayKit/PlayKitAudio.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitAudioRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitGo.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitGoRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitHud.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitHudRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitLocks.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitLocksRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbe.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeNames.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRead.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeAsk.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCtx.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeNames.luau
S studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeWorld.luau
S studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSizes.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitStream.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitStreamRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitWalk.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkProbe.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkRules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_audio_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_hud_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_locks_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_stream_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_walk_rules.luau
```

### LIFE-49 | Medium | Confirmed | Reliability | The first recipe can run with a full hand and cleanup can cancel its group

PlayKit food isolation. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau:13-26,93,111-119,136-149` promises “The hand is emptied before and after each recipe” and continuation after errors. In `run`, `if world ~= nil` skips first cleanup. `ctx.world()` only opens and seats. Both calls to `world.clearHand()` sit outside the recipe's `pcall`. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeWorld.luau:88-91,176-191,454-467` neither reports an unsuccessful fourth drop nor checks the hand after it.

Trace a seated player already holding a raw strip through `food.plate`. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau:142-148,275-283` tries to pick before any clear. `studio/services/ServerScriptService/DalbitFood/Eat.luau:304-307` puts away Tools, but a raw strip is excluded by `studio/services/ReplicatedStorage/DalbitFood/ToolRules.luau:11-12,77-84`. `studio/services/ServerScriptService/DalbitFood/EatHand.luau:156-161,240-255` supplies the held kind to `studio/services/ReplicatedStorage/DalbitFood/HandRules.luau:125,203-206` (“return false, R.Busy”). The step reports NOT RUN even if plate behavior is correct. Separately, a throwing cleanup bridge skips both the error line and remaining recipes. Static verification.

Clear and verify on first acquisition, contain cleanup failures within each recipe and preserve lazy opening for unrelated groups. Low complexity with the existing Eat bridge. Exercise a held raw strip, repeated refused returns and a throwing cleanup followed by a healthy recipe. Preserve the original failure if cleanup also errors.

### LIFE-50 | Medium | Confirmed | Reliability | Missing setup can leave a recipe waiting forever

PlayKit dependency discovery. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau:16-18,28-29,141-149` promises bounded waits. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeWorld.luau:158-168` calls `ServerStorage:WaitForChild(EAT.ServerFolder)` with no timeout before checking the call bridge. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordSteps.luau:210-228` and `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau:211-235,311-316` wait the same way for SoundSync. If the setup script fails before creating its folder, the later timed waits and hook diagnostics cannot run. An enclosing pcall does not time out a yielded thread. A sound run also misses its mixer cleanup until this returns.

Verified by tracing each discovery call to its first deadline. Give dependency discovery a finite budget and name the missing service in a FAIL or NOT RUN result. Low complexity, depends on per-recipe timeout constants. Verify missing Eat and SoundSync separately, alongside a normal late arrival just before expiry. Avoid misreporting normal cold starts.

### LIFE-51 | Low | Confirmed | Performance | PlayKit re-sorts a complete table once per seat

PlayKit table discovery. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeWorld.luau:266-280,300-320` calls `tableOf(d)` before `seatsOf[key] == nil`. `studio/services/ServerScriptService/DalbitFood/EatWorld.luau:208-211` returns `Tables.seatsOf(key)` on every valid lookup through the Eat bridge. Each call allocates a fresh filtered list and sorts all members by two GetFullName calls per comparison, then discards the list if the table was already seen. The current acceptable seat bypasses this scan.

For T registered tables of S seats, fallback discovery on first world access performs T×S bridge calls and T×S sorts of S elements, in addition to the full descendant enumeration and unregistered seats. Twenty four-seat tables imply 80 such sorts where 20 suffice. These are structural counts, no time measured. Mark returned seats seen in a per-scan instance set before continuing, or partition before sorting. Low complexity with the seat registry, trading O(T×S) transient references for fewer calls. Measure lookup counts, comparisons and initialization time for valid, occupied and non-grill tables. Preserve selection order and tolerate partial registrations.

### LIFE-52 | Medium | Confirmed | Bug | A detached or unrelated tablet screen can pass the drawing check

PlayKit food evidence. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau:21-24,642-678` selects one meshed tablet, asks only by `gui = Kit.Food.Tablet.GuiName`, passes on `gui.found and gui.drawn > 0` and checks the prompt on the original tablet. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeClient.luau:93-119` counts every nonempty label in every matching PlayerGui surface, including hidden labels. It records an empty adornee when detached. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeRules.luau:331-340` discards that information.

Direct Luau invocation of `guiOf({found=true,surfaces={{adornee="",enabled=true,texts=1}}})` returned found=true and drawn=1. A tablet without a working display can therefore pass on a detached surface, or a second tablet's words. `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_rules.luau:209-216` only tests enabled and text count. Correlate the selected screen's stable identity and require a shown label on its enabled attached surface. Moderate complexity across the client reply and pure reducer. Cover hidden ancestors, no adornee, a healthy second tablet beside a broken first, and a streamed-out subject. Do not conflate unavailable client evidence with a verified UI failure.

### LIFE-53 | Medium | Confirmed | Bug | Music slider checks can pass without moving the slider

PlayKit mixer. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau:19-22,71-74,149-186,191-206` requires a value no group used. The two candidates are 0.4 and 0.7. `local want = NAMES.Volumes[#NAMES.Volumes]` survives if both conflict. With Music at 70%, Ambience at 40% and Effects at 100%, both are taken and Music is “set” to 70% again. All are normal values under `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:35-36,53-55`.

`studio/player/client/Settings.client.luau:113-125,427-433` returns immediately on `want[name] == v` but the hook still reports success. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau:646-649` reads the current value. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeMixerClient.luau:115-126` accepts already-matching volume. Thus broken propagation can pass both slider checks. Verified the decision table and no-op branch by inspection. Choose an unused representable step outside tolerance of every prior reading and require actual change. Low complexity using client min, max, step. Exercise all candidate collisions including a no-op panel and verify restoration.

### LIFE-54 | Low | Confirmed | Performance | The mixer probe rebuilds the entire client wire graph for every retry

PlayKit mixer. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeMixerClient.luau:50-83,88-107,129-140,166-168,178-197,202-219` performs `Workspace:GetDescendants()` and builds adjacency lists for every Wire whenever a player exists. The identical graph is rebuilt for a volume-only wait. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeNames.luau:54-61` uses a one-second Settle interval and `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau:74-78,183-185,276-305` requests waits up to 15 seconds for hall discovery and six for the other routine probes.

A healthy complete run with all targets present needs at least six world traversals (hall, make, tag, two slider reads, tail). A present hall player with no fader can alone trigger around 15. Work scales with all streamed instances plus the graph per poll, with allocations, rather than only the small reachable graph. No timing measured. Retain a short-lived wiring index or refresh on topology changes while reading live volumes. Moderate complexity. Count visits, allocation and client frame time during a streamed arrival and delayed fader. Avoid keeping stale edges when a wire is retargeted or a tail ends.

### LIFE-55 | Low | Confirmed | Quality | Three recipe request paths disagree on a failed client

PlayKit transport ownership. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau:25-26,95-107,120-127` says a first unanswered request ends later requests immediately. Its run-local `clientDown` is consulted by model, GUI and order requests. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordSteps.luau:152-164,179-185` and `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau:93-106,137-154,267-315` bypass that wrapper and call `PlayKitRecipeAsk.ask` independently. All three are registered under the same recipe runner.

Stage the client but omit arm. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeAsk.luau:26-41,44-68` creates the event, so each unhandled request waits its own timeout plus slack. Even excluding hall and crossfade, sound pays nominal 9 + 7 + 9 seconds for Make, setting read and Clear, derived from `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau:75-77` and `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeNames.luau:54-59`. A missing staged folder returns immediately, a distinct case. This split makes timeout and teardown behavior vary with recipe family and causes repeated waits on the same unavailable client.

Centralize run-scoped request failure state while retaining an explicit cleanup policy for late replies. Moderate complexity across the recipe context and callers. Exercise a staged silent client, an absent client, and a mid-run timeout after Make. Check request count, bounded elapsed time, and removal of any probe already created.

**06:17:22 UTC.** Verified hand and mixer integration through the real settings entry, Eat bridge, carried-tool exclusion, client waits, crossfade hooks and group selection. Confirmed an unattached GUI passing via the existing pure reducer. Rejected a generic claim that all no-reply cases wait repeatedly because a missing staged folder returns immediately. Next are coordination sampling and judgment, snapshot fidelity, then NPC follow-up and final verification.

Coverage changes. Totals now D 155, S 128, M 13.

```
S studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordSteps.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeMixerClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesCoord.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_rules.luau
```

### LIFE-56 | Medium | Confirmed | Bug | A runway that only fades out passes the rising rows check

PlayKit coordination. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau:172-178` uses `Rules.rises` to establish the count rises to target. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau:39,328-354` computes global minimum and maximum, then returns `most > fewest and most == want` regardless of order. Directly called the existing Luau reducer with four heads, signatures 1111, 1100, 0000 at t = 0, 1, 2 and window [0,3). It returned pass, fewest 0, most 4 at 0 s. No row ever turned on. Same predicate applies to live 12 and 72 head cases in `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData.luau:76-81,133-138`.

Require a lower observed count before a later target peak, retaining the overshoot check. Low complexity, one pass. Extend `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau:115-119` with reversed, constant, rising and late-spike sequences. Avoid requiring every intervening frame to increase when a hold is legitimate.

### LIFE-57 | Medium | Confirmed | Bug | Color changes on fixed emitters count as traveling firing

PlayKit coordination. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau:343-349` serializes dark, lit and white distinctly. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau:75-77,387-405,426-429` keys `seen[sig]` on that raw string for `Rules.family`. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau:206-212,250-256` interprets distinct strings as distinct lit sets for KICK WAVE and CANOPY. The KICK WAVE target is four sets at both venues (`studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData.luau:101,158`).

Direct Luau call to `moves` with family lasers and 1100, 1200, 2100, 2200 in sequence returned pass with four distinct sets. Exactly the same two lasers stayed on. A peak-count test does not disambiguate this if all target emitters stay lit. Normalize white and lit to the same membership in the family movement selector. Low complexity. Exercise fixed membership with changing colors and genuine travel in `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau:130-152`. Keep peak-pointer brightness and separate white-hit judgments distinct.

### LIFE-58 | Medium | Confirmed | Bug | A post-hit window without any observed state can pass

PlayKit coordination. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordBeat.luau:210-228,264` only checks for an empty census. When both `Rules.within` and `Rules.stateAt` supply no state, `most` stays zero and `most == 0` is success. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau:114-121,216-220,241-247` reaches this for a non-moment venue after filtering the samples. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordSteps.luau:248-266` requires some sample overall, without requiring a timestamp in the evaluated interval.

Direct invocation of `Beat.noWhite` with one head in the census and only t = 14 for [10,12) returned “pass … samples (t/at): none”. A late or misaligned clock can therefore certify no second flash without observing that period, even when sibling checks fail. Return NOT RUN for neither held nor in-window state. Low complexity. Add only-late, empty, held-dark and held-white cases alongside `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_beat.luau:129-142`. Preserve the explicit treatment of a hit just before the boundary.

**Additional LIFE-58 evidence.** The same empty-window fault occurs in `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordAims.luau:178-187`. Calling `slotOff` on a single t = 14 sample and [0,12) printed “pass no pattern on any sample”. The companion movement check can return NOT RUN; it does not invalidate that PASS. Cover this sibling in the same missing-evidence regression.

### LIFE-59 | Medium | Confirmed | Reliability | Reduce Motion can be certified on a different pattern and an empty rig

PlayKit coordination. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesCoord.luau:28-30,181-192` specifies the riser/burst case. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData.luau:103-114,160-171` provides its identity and normal fixture census requirements. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau:278-287` checks for the expected pattern only to choose a start, falling back to the seek when absent. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordBeat.luau:284-306,311-331` accepts `s.pattern ~= nil` and zero strobe and white counts. The streamed rig can exist with empty families in `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau:296-306,596-615`.

Executed the existing `Judge.reduce` against `Data.Venues.eclipse.cases[Data.Case.RiserBurst]`, barBeats 4, one “carousel” sample at the seek, reduce true, empty heads, lasers and strobes in both census and signatures. Its single check returned PASS for 99.344–104.757 s. The wrong slot and absence of fixtures were enough. Require evidence of the requested pattern and sufficient visible fixture coverage before interpreting silence. Moderate complexity across judge, data and client. Exercise wrong pattern alone, each unstreamed family alone and expected reduced behavior. Avoid requiring any strobe to light for a legitimate reduced form.

### LIFE-60 | Medium | Strong evidence | Reliability | A backward seek drops the samples but keeps their aim references

PlayKit coordination. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau:389-405,469-470,549-561` clears `run.samples` on a backward clock step but keeps each emitter's `e.dir`. The next frame is retained, yet a continuing lit beam facing its old direction omits that direction. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordAims.luau:40-75,113-142` builds its own references only from retained entries. A later large turn can become that beam's first reference, or a missing beam may be ignored while its neighbors pass.

Traced a late replicated seek as documented by the sampler. Direct `Aims.still` with two lit beams, only index 1 recorded and a second frame with no direction delta, returned “pass 1 lit beams read”. A genuinely missing direction and a discarded baseline cannot be distinguished. Reset direction history with the sample history, preserving sparsity within a segment. Low complexity in the sampler. Verify late seek with a previously steady pair followed by a single large turn, a dark-to-lit case, and an intentional new stage. No live replication timing measured.

### LIFE-61 | Medium | Confirmed | Bug | Missing drink models can produce passing visual evidence

PlayKit food. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau:108-111,136-138,350-368,377-416,432-436` uses `{}` for an unrecognized item. Then `emptyStage = order[#order]` is nil. A first missing held snapshot returns no observations. In that branch `#hidden == 0` still reports “every hidden-stage part is at Transparency 1”. With an undressed table model, the expected nil and the actual nil stage also match. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeRules.luau:151-163` returns an empty violations list for a missing stage. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeClient.luau:79-85` does not wait for a stage when the expected value is nil.

Verified by tracing a successful game pickup with the mesh unavailable, then a plain returned model whose pivot exists. Neighboring stage checks can fail but the visual assertions individually pass. Require a known order, nonempty expected stage, observed meshed subject and at least one usable held sample before reporting success. Low complexity. Exercise unmeshed glass, no held copy, missing stage and an actual empty glass. Preserve `hiddenVisible`'s “nothing to judge” semantics in `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_rules.luau:113`; make the caller identify absent evidence.

### LIFE-62 | Low | Confirmed | Performance | A one-table stage wait repeatedly scans and snapshots every retry

PlayKit model probing. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeClient.luau:54-90` calls `root:GetDescendants()` across all client table details for a known key on each poll. On each hit it calls `PlayKitRecipeSnap.take(model)` before deciding whether the stage changed. `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeSnap.luau:45-79,82-109` walks every descendant, constructing per-part geometry and color tables that almost every intermediate poll discards. Both entry and grill builders already use `ownFolder(rec.key)` in `studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau:59-70,154-164,254-267`.

At 0.1 s poll, a normal 5 s restage implies about 50 attempts and an 8 s miss about 80 (`studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeNames.luau:54-59`, `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau:95-96,498-500`). Work scales with attempts × (all table descendants + target geometry). Counts are estimates. Search the key's folder and read the stage before full capture, retaining timeout diagnostics. Low to moderate complexity. Compare captures, visit counts, allocations and client time with several busy tables. Reacquire a replaced model and preserve the last-seen behavior on timeout.

**06:20:01 UTC.** Completed coordination, mixer, food snapshots and rule traces after a context refresh. Pure checks passed for recipe rules 21, aims 7, beat 7, judge 6, landing 13 and coordination rules 9. Direct calls exposed false passes on reversed runway rows, color-only firing, unobserved intervals and unrelated reduced patterns. Rejected an assumption that current food items normally exceed the 64-part limit. A read-only Luau count over FoodMeshes.Items found at most 55 stage mesh entries per item before reuse. This does not bound future or nested assemblies. Next are NPC test coverage gaps, owner interfaces, regressions and final report verification.

Coverage changes. Totals now D 166, S 130, M 0.

```
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordAims.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordBeat.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLanding.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLimits.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeSnap.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_aims.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_beat.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_judge.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_landing.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau
```

### LIFE-63 | High | Strong evidence | Reliability | Returning a parked worker can strand a newly claimed job

NPC shift handoff. `studio/npc/LifeClock.luau:126-135,159-179` releases existing jobs and creates an idle machine on clock-in. On clock-out it sets `r.retired = false` before calling `NpcBody.enter` for a parked worker. `studio/npc/NpcBody.luau:380-386` parents the model and explicitly yields at `task.wait()`. A controller pass here sees the worker as active (`studio/npc/LifeController.luau:268-276`), reaches `studio/npc/LifeStaff.luau:305-326` and `studio/npc/Staff.luau:327-357`, and can claim a waiting Carry. On resume clock-out overwrites the walk and calls `Food.freshMachine(r)`. `studio/npc/LifeFood.luau:496-499` discards the machine without releasing what it just took. `studio/npc/Service.luau:216-233,268-281` still has `job.staff` equal to the worker, so the job is unavailable to others, with no active machine advancing it.

Reproduced the queue consequence directly in Luau using Service.new, Staff.newServer, Service.post(Carry, ticket 7), Staff.update, another Staff.newServer with the same record, and another update. The first was ToPickup with the job claimed. The second was AtPost, job still assigned to that record, done=false, zero open jobs. The live trigger is a shift ending with a parked worker and an intervening controller tick during re-entry, not measured live. A customer's tray can remain undelivered until an unrelated release or cancellation.

Keep the record unavailable to scheduling and re-acquisition through its yielding re-entry and final machine setup. Moderate complexity across LifeClock, worker eligibility and the Work callback. Inject a pass at the yield with an available tray and verify exactly one worker completes it. Include entry failure and immediate re-clock-in, preserving rollback.

### LIFE-64 | Medium | Strong evidence | Reliability | A staff body becomes eligible before its post or machine exists

NPC startup. `studio/npc/LifeStaff.luau:503-518,522-550,590-596` appends the staff record, assigns `r.npc = npc`, enters the body, then builds the machine or sets the host post. `studio/npc/NpcBody.luau:380-386` yields in entry. On failure the model is destroyed but `r.npc` is still non-nil. `studio/npc/LifeClock.luau:104-122,136-146` considers a non-nil body sufficient for this part of eligibility. Work passes a name set through `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:84-100,159-170`, thus selecting from all staff, including these records.

A shift taken during startup can retire a server as if it were a posted worker with no machine. `LifeClock.unpost` at `studio/npc/LifeClock.luau:47-57` starts a walker, and successful entry then starts another at `studio/npc/LifeStaff.luau:542-543`. After failed entry, `studio/npc/LifeWalkerTick.luau:34-35,62-79` exits for the missing parent without completing the requested walk, leaving the park waiter at `studio/npc/LifeClock.luau:147-155` until retirement ends. Static interleaving trace. Publish eligibility only after successful initialization and invalidate the record on entry failure. Low to moderate complexity. Check name-based takeover during entry, after failure, and after success, including the single walker and optional work when a post is genuinely absent.

**06:22:24 UTC.** Rechecked shared state publication and replacement, the service lift and staff ownership handoffs. Staff.update drops a stale queued object by identity as intended. Reproduced the very different case of an assigned job stranded after replacing its machine. Direct buildretry passed 7. The kitload and lookrules paths are imported helpers. Next are complete suite accounting, shift and coverage evidence checks, and the final ownership summary.

Coverage changes. Totals now D 170, S 126, M 0.

```
D studio/npc/LifeBodies.luau
D studio/npc/LifeLinks.luau
D studio/npc/LifeSetup.luau
D studio/npc/LifeState.luau
```

### LIFE-65 | Low | Confirmed | Performance | Each service worker asks Work for the same staffing decision

NPC scheduling. `studio/npc/LifeController.luau:268-275` runs serverStep for each active queue worker, including kitchen roles. `studio/npc/LifeStaff.luau:72-88,305-326,522-543` evaluates `grillPassOver(now)` on every call, even for an empty queue or a worker unable to grill. `studio/services/ServerScriptService/DalbitTableside/Tableside.server.luau:108-115` and `studio/services/ServerScriptService/DalbitWork/TablesideHooks.luau:81-84` reach `studio/services/ServerScriptService/DalbitWork/Work.server.luau:252-260`, which traverses active player shifts and runs `table.find(chip.jobs, WorkNames.Verb.Grill)`. A positive result also generates a new skip closure per worker.

One-second controller cadence per `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:161`. For W active NPC workers, P non-grilling shifts and J verbs per shift the worst case is O(W × P × J) per pass. Ten workers and five such shifts produce 50 chip inspections where a single scan needs five. Static estimates, no measured slowdown. Compute the shared coverage predicate once per controller pass or lazily when first considering a GrillFor. Low complexity across LifeController and LifeStaff. Count hook calls and queue processing time for empty and occupied shifts. Keep hook errors isolated and refresh on subsequent passes.

### LIFE-66 | Low | Confirmed | Quality | The full evening test does not establish its forty ordering tables

NPC simulation. `studio/npc/tests/run.luau:1361-1379,1441-1462,1620-1623,1646-1669` advertises “all forty player tables order”. It increments `players` before finding a free table. If every candidate is occupied on a scheduled arrival, there is no insertion into `playerTables` and no retry for that player. Orders use the shorter list. The output prints players, the bounds check deliveries and elapsed time in aggregate, and no assertion counts how many distinct players placed a successful order. A lost arrival reduces offered load while still contributing to Population's player count and thus thinning NPCs.

The existing direct run passed, which cannot distinguish 40 actual orderers from a lower offered load. This is a test gap, not a claim that this seed lost a player. Require the promised number of successful distinct orderers before interpreting throughput, or report the actually exercised load. Low complexity in the test fixture. Verify a deliberately blocked arrival and the current seed without changing the existing latency bounds.

### LIFE-67 | Low | Confirmed | Quality | The shared-state contract lists obsolete caches and promises a reset it does not perform

NPC state ownership. `studio/npc/LifeState.luau:41-45,107-114,171-179` directs readers to LifeLinks for `nightCount` and `nightCountLooked`. Neither is used there or elsewhere in the NPC runtime. `studio/npc/LifeLinks.luau:92-104` reads SkyClock directly. The older Clubbers helper remains separately exercised, including by `studio/streets/tests/run.luau:551-565`. The same state contract says `landings` is cleared with the trays on a replacement Building. `studio/npc/LifeFood.luau:327-363` clears four ticket maps but leaves landings, whose non-nil fallback locations `studio/npc/LifePlaces.luau:426-443` keeps indefinitely.

A maintainer following the state registry can modify a dead clock cache or assume a fallback landing will be recomputed on replacement. Verified references across Life modules and the reset path. Current normal service stops are computed from fixed Kit data in `studio/lifts/ServiceLift.luau:187-196`, so this alone does not demonstrate a player being placed incorrectly. Align declarations and documented lifetimes with the actual clock reader and landing policy. Low complexity, preserve independently used pure helpers. Exercise a failed first stand lookup followed by a successful one across the documented reset boundary.

**06:24:08 UTC.** Checked the full evening fixture's demand accounting, clock data ownership, lift landing fallback, Work grill staffing call frequency, stale job disposal, table collection and active controller passes. The service car's normal stand comes from fixed Kit geometry, so no placement regression inferred from the cache lifetime alone. An inventory reconciliation identified 52 NPC executable test scripts, two imported helper modules, two shell wrappers and 29 PlayKit scripts. Every executable script has a successful offline run recorded or grouped above. Next are report evidence validation and final control checks.

Coverage changes. Totals now D 177, S 119, M 0.

```
D studio/npc/LifeDeps.luau
D studio/npc/LifePlaces.luau
D studio/npc/TidyRules.luau
D studio/npc/tests/kitchen.luau
D studio/npc/tests/life.luau
D studio/npc/tests/run.luau
D studio/npc/tests/staffbus.luau
```

### LIFE-68 | Medium | Strong evidence | Bug | The host greets passengers who ride down instead of entering the hall

NPC host arrival geometry. `studio/npc/LifeHost.luau:2-5,103-120` promises greetings for players stepping from the lift core onto the hall. `if S.inCore[player] and not inside` treats every exit from a three-dimensional box as an arrival. `studio/npc/LifePlaces.luau:150-155,164,451-452` and `studio/npc/LifeGeo.luau:96-98,103-112` include the shafts between floor 151 and its ceiling in that box, then discard height for the 24-stud host range (`studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:304-306`).

Remain inside the first east car for a pass on 151 and ride to 150. Direct Luau calls to HouseRules.post, LiftGeometry.doors and LiftGeometry.shaft returned the host plan position (79,112.6) and car 4 center (84.8,123), only 11.91 studs apart horizontally. Geometry sources are `studio/build/Plan.luau:314-319,467,659-669,1069-1071`, `studio/build/Kit.luau:2674,10906-10922,11028-11031`, `studio/lifts/LiftGeometry.luau:175-187,255-271,590-606`. Descending below main-floor height leaves the box while staying well inside the horizontal limit. The rider can therefore consume a greeting, delay an arriving diner or count for a player host without approaching the hall. Actual car timing unmeasured.

Qualify the transition by hall exit or compatible floor and recheck eligibility before serving a queued guest. Low to moderate complexity. Regress a downward passenger, an actual main-hall arrival and a departing passenger through the same car, allowing for avatar height.

**06:25:51 UTC.** Rechecked the high-risk paths against hold recovery, touch seating, controller handoff and flight release. HostDesk's deferred claim at lines 917–925 requires a free seat, so it cannot preempt an existing walking claim. The contact guard search found no additional seat restriction in SeatResponse. Direct LiftGeometry and HouseRules calls reproduced the east-car geometry. The report-reference validator checked every explicit full-path line range through LIFE-67. Remaining checks are final grades, source identity and report readback.

Coverage changes. Totals now D 179, S 117, M 0.

```
D studio/npc/HouseRules.luau
D studio/npc/NpcBody.luau
```

## Consolidated coverage

This single final set supersedes the timestamped grades above. D means a substantive subsystem trace, S a targeted sample, M a mechanical screen only. Sampling a test refers to source inspection depth, independent of whether it executed. There are 296 distinct primary paths. NPC runtime and metadata contribute 113 D and 38 S. NPC test and helper files contribute 6 D and 50 S. PlayKit contributes 60 D runtime paths and 29 S tests. Total 179 D, 117 S, 0 M. Dependencies traced elsewhere are evidence only.

```
D studio/npc/ArriveRules.luau
S studio/npc/ArriveSpots.luau
D studio/npc/BenchMemo.luau
S studio/npc/BoardSpots.luau
D studio/npc/BuildRetry.luau
D studio/npc/CastFilter.luau
D studio/npc/Claims.luau
D studio/npc/ClubSpots.luau
D studio/npc/Clubbers.luau
D studio/npc/Crowd.luau
D studio/npc/CrowdRules.luau
D studio/npc/DinerPoses.luau
S studio/npc/DjWay.luau
S studio/npc/FillOrder.luau
S studio/npc/FoodBus.luau
D studio/npc/FrameLazy.luau
D studio/npc/FriendCache.luau
S studio/npc/Garments.luau
S studio/npc/GuardExits.luau
S studio/npc/HostCalls.luau
D studio/npc/HostDesk.luau
S studio/npc/HostDeskRun.meta.json
S studio/npc/HostDeskRun.server.luau
D studio/npc/HostDeskVip.luau
D studio/npc/HostDesks.luau
D studio/npc/HostRooms.luau
D studio/npc/HostRules.luau
D studio/npc/HostTrail.luau
S studio/npc/HouseLookData.luau
D studio/npc/HouseLooks.luau
D studio/npc/HouseRules.luau
D studio/npc/Kitchen.luau
S studio/npc/Life.meta.json
D studio/npc/Life.server.luau
D studio/npc/LifeArrive.luau
D studio/npc/LifeBites.luau
D studio/npc/LifeBodies.luau
D studio/npc/LifeBuilding.luau
D studio/npc/LifeCelebParty.luau
D studio/npc/LifeClock.luau
D studio/npc/LifeClub.luau
D studio/npc/LifeController.luau
D studio/npc/LifeDeps.luau
D studio/npc/LifeFood.luau
D studio/npc/LifeGeo.luau
D studio/npc/LifeHands.luau
D studio/npc/LifeHost.luau
D studio/npc/LifeJobs.luau
D studio/npc/LifeLeave.luau
D studio/npc/LifeLinks.luau
S studio/npc/LifeNames.luau
D studio/npc/LifeParties.luau
D studio/npc/LifePartyStep.luau
D studio/npc/LifePlaces.luau
D studio/npc/LifePoses.luau
D studio/npc/LifeSeek.luau
D studio/npc/LifeSetup.luau
D studio/npc/LifeSkyCar.luau
S studio/npc/LifeSpeech.luau
D studio/npc/LifeStaff.luau
D studio/npc/LifeState.luau
D studio/npc/LifeTidy.luau
D studio/npc/LifeVisits.luau
D studio/npc/LifeWalk.luau
D studio/npc/LifeWalkerTick.luau
D studio/npc/LifeWalkers.luau
D studio/npc/LifeWarm.luau
D studio/npc/Machine.luau
S studio/npc/NpcAnimNames.luau
D studio/npc/NpcAnimPlace.luau
D studio/npc/NpcAnimRecord.luau
D studio/npc/NpcAnimSlotBook.luau
D studio/npc/NpcAnimSlots.luau
D studio/npc/NpcApproach.luau
D studio/npc/NpcBody.luau
D studio/npc/NpcCast.luau
D studio/npc/NpcDrive.luau
S studio/npc/NpcFormation.luau
D studio/npc/NpcGait.luau
D studio/npc/NpcLooks.luau
D studio/npc/NpcManners.luau
D studio/npc/NpcParty.luau
D studio/npc/NpcPlan.luau
D studio/npc/NpcSense.luau
D studio/npc/NpcSlide.luau
D studio/npc/NpcSteer.luau
D studio/npc/NpcWalk.luau
D studio/npc/PlanMemo.luau
D studio/npc/Population.luau
D studio/npc/PoseHold.luau
S studio/npc/PostSlots.luau
D studio/npc/SeatBench.luau
S studio/npc/SeatGroups.luau
D studio/npc/SeatMemo.luau
S studio/npc/SeatOrder.luau
D studio/npc/SeatPrompt.luau
S studio/npc/SeatPrompts.meta.json
D studio/npc/SeatPrompts.server.luau
D studio/npc/Seating.luau
S studio/npc/ServeSpot.luau
D studio/npc/Service.luau
D studio/npc/SkyCarJoin.luau
D studio/npc/SkyCarPartyRules.luau
D studio/npc/Staff.luau
D studio/npc/StaffBus.luau
S studio/npc/StaffLines.luau
S studio/npc/StaffSites.luau
D studio/npc/StaffSpeech.luau
S studio/npc/StandSearch.luau
D studio/npc/TableJobs.luau
D studio/npc/TicketGroups.luau
D studio/npc/TidyRules.luau
D studio/npc/TrayCarry.luau
S studio/npc/VipBooths.meta.json
D studio/npc/VipBooths.server.luau
D studio/npc/WaitHold.luau
S studio/npc/WalkFail.luau
S studio/npc/WalkStats.luau
D studio/npc/WalkerTick.luau
D studio/npc/client/DeskPanel.client.luau
S studio/npc/client/DeskPanel.meta.json
D studio/npc/client/DeskRows.luau
D studio/npc/client/GuestPages.luau
D studio/npc/client/HouseClient.client.luau
S studio/npc/client/HouseClient.meta.json
D studio/npc/client/NpcAnimBase.luau
D studio/npc/client/NpcAnimBody.luau
D studio/npc/client/NpcAnimLock.luau
S studio/npc/client/NpcAnimNames.luau
D studio/npc/client/NpcAnimPathRun.luau
D studio/npc/client/NpcAnimPlace.luau
D studio/npc/client/NpcAnimPlayer.client.luau
S studio/npc/client/NpcAnimPlayer.meta.json
D studio/npc/client/NpcAnimRecord.luau
D studio/npc/client/NpcAnimSlotRun.luau
D studio/npc/client/NpcGait.luau
S studio/npc/client/NpcNames.luau
D studio/npc/client/PartyHud.client.luau
S studio/npc/client/PartyHud.meta.json
D studio/npc/client/PartyLayout.luau
S studio/npc/client/PartyLook.luau
D studio/npc/client/PartyMarker.luau
S studio/npc/client/PartyNames.luau
D studio/npc/client/SeatClient.client.luau
S studio/npc/client/SeatClient.meta.json
D studio/npc/client/TrailClient.client.luau
S studio/npc/client/TrailClient.meta.json
D studio/npc/client/TrailRules.luau
D studio/npc/client/VipBooth.luau
D studio/npc/client/VipBoothClient.client.luau
S studio/npc/client/VipBoothClient.meta.json
S studio/npc/tests/arriverules.luau
S studio/npc/tests/benchmemo.luau
S studio/npc/tests/buildretry.luau
S studio/npc/tests/castfilter.luau
S studio/npc/tests/castturn.luau
S studio/npc/tests/crowdrules.luau
S studio/npc/tests/deskrows.luau
S studio/npc/tests/dinerposes.luau
S studio/npc/tests/djway.luau
S studio/npc/tests/garments.luau
S studio/npc/tests/garments.sh
S studio/npc/tests/guest_pages.luau
S studio/npc/tests/hostdesk.luau
D studio/npc/tests/hostdesk_runtime.luau
S studio/npc/tests/kit.luau
S studio/npc/tests/kit.sh
D studio/npc/tests/kitchen.luau
S studio/npc/tests/kitload.luau
D studio/npc/tests/life.luau
S studio/npc/tests/lifebites.luau
S studio/npc/tests/lifenames.luau
S studio/npc/tests/lookrules.luau
D studio/npc/tests/looks.luau
S studio/npc/tests/npcanim.luau
S studio/npc/tests/npcanimrun.luau
S studio/npc/tests/npcanimslots.luau
S studio/npc/tests/npcdrive.luau
S studio/npc/tests/npcgait.luau
S studio/npc/tests/npcnames.luau
S studio/npc/tests/npcplan.luau
S studio/npc/tests/npcslide.luau
S studio/npc/tests/partyfixes.luau
S studio/npc/tests/partylayout.luau
S studio/npc/tests/planmemo.luau
S studio/npc/tests/prunes.luau
D studio/npc/tests/run.luau
S studio/npc/tests/seatgroups.luau
S studio/npc/tests/seatprompts.luau
S studio/npc/tests/servespot.luau
S studio/npc/tests/skycarjoin.luau
S studio/npc/tests/skycarlife.luau
D studio/npc/tests/staffbus.luau
S studio/npc/tests/stafflines.luau
S studio/npc/tests/staffsites.luau
S studio/npc/tests/stalls.luau
S studio/npc/tests/stands.luau
S studio/npc/tests/steer.luau
S studio/npc/tests/streetfloor.luau
S studio/npc/tests/tablejobs.luau
S studio/npc/tests/tidyrules.luau
S studio/npc/tests/trail.luau
S studio/npc/tests/traycarry.luau
S studio/npc/tests/vipbooth.luau
S studio/npc/tests/waiting.luau
S studio/npc/tests/walkertick.luau
S studio/npc/tests/walkplaces.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKit.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitAudio.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitAudioRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitGo.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitGoRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitGuard.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitHud.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitHudRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitJson.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitLocks.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitLocksRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitLog.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitNames.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitNoise.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbe.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeNames.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRead.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRec.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeAsk.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordAims.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordBeat.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLanding.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLimits.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordSteps.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCtx.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeMixerClient.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeNames.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeSnap.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeWorld.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesCoord.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesSound.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitRun.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSeat.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSeatRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSizes.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSky.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSkyRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitStaged.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitStream.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitStreamRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitUndo.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitUndoRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitView.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitViewRules.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitWalk.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkProbe.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkRules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_audio_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_hud_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_json.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_locks_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_noise.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_probe_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_rec_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_aims.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_beat.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_eclipse.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_burst.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_canopy.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_carousel.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_kick.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_quiet.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_reduce.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_runway.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_judge.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_landing.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_limits.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_seat_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sky_go_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_stream_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_undo_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_view_rules.luau
S studio/services/ServerStorage/DalbitPlayKit/tests/playkit_walk_rules.luau
```

## Ownership and integration checks

| Boundary | Primary state and inspected consumers | Guard or gap |
| --- | --- | --- |
| Room and seat | HostDesk owns bookings, holds and the party remote. Claims stores exclusive seat ownership. LifeSeek, SeatPrompts, HostTrail and VipBooths consume or apply claims. | HostDesk checks presence and room eligibility. Claims.watch reclaims a free seat at studio/npc/HostDesk.luau:917-925. A walking owner's claim survives, as described in LIFE-01. |
| House and service | LifeSetup creates the replicated configuration, house folder, statistics and books. LifeState stores parties, jobs, walkers, connections and shared references. LifeController handles pass, replacement and teardown. Kitchen owns tickets and batches, Service owns claimable jobs and Staff owns active actions. | A worker abandoning an old queue object is checked by identity. LIFE-63 shows why replacing the worker's machine after a new claim is different. |
| Work and dining | FoodBus carries callbacks in both directions. LifeFood supplies orders, moves and bills. LifeJobs supplies table jobs and tray operations. LifeClock and LifeHands supply shift and hand behavior over StaffBus. Work checks the shift and issues job credit. | A greeting's zero-size player result is a valid success. LIFE-18 and LIFE-19 concern who qualifies to produce that success. |
| Walkers and animation | LifeWalkerTick runs the shared scheduler, with distinct guest threads in LifeWalkers. NpcWalk, NpcParty and LifeWalk share goals. NpcAnimSlots publishes server intent, and the client handles tracks and clock alignment. | Movement completion, handoff cancellation and reference lifetimes are separate failure points. The pure path and timing fixtures cannot establish engine behavior. |
| PlayKit | PlayKit.open and close use PlayKitRun and PlayKitUndo. Client staging clones a controlled module set. PlayKitRecipeAsk correlates replies by requesting player and ID. Recipe clients supply observations and the server evaluates results. | Correlation prevents a different player from satisfying that pending call. A correctly identified reply may still contain incomplete observations. Manual Go teleports are deliberately persistent, as distinct from recorded seat operations. |

## Verdict and evidence limits

Findings warrant attention. Seven are high severity. They concern a room booked during NPC arrival, physical entry to reserved seating, loss of the only Pass worker, sky-car release on party removal, a host greeting themself, wrong-floor arrival, and a shift return losing ownership of a claimed job. The report records independent findings for adjudication.

- **High (7)** LIFE-01, LIFE-07, LIFE-14, LIFE-16, LIFE-18, LIFE-22, LIFE-63.
- **Medium (36)** LIFE-02, LIFE-03, LIFE-04, LIFE-09, LIFE-10, LIFE-11, LIFE-12, LIFE-15, LIFE-17, LIFE-19, LIFE-20, LIFE-21, LIFE-23, LIFE-24, LIFE-25, LIFE-28, LIFE-29, LIFE-34, LIFE-35, LIFE-36, LIFE-40, LIFE-41, LIFE-46, LIFE-47, LIFE-49, LIFE-50, LIFE-52, LIFE-53, LIFE-56, LIFE-57, LIFE-58, LIFE-59, LIFE-60, LIFE-61, LIFE-64, LIFE-68.
- **Low (25)** LIFE-05, LIFE-06, LIFE-08, LIFE-13, LIFE-26, LIFE-27, LIFE-30, LIFE-31, LIFE-32, LIFE-33, LIFE-37, LIFE-38, LIFE-39, LIFE-42, LIFE-43, LIFE-44, LIFE-45, LIFE-48, LIFE-51, LIFE-54, LIFE-55, LIFE-62, LIFE-65, LIFE-66, LIFE-67.

The 68 entries comprise 23 bugs, 23 reliability findings, 13 performance findings and 9 quality findings. Fifty-six are confirmed by direct offline output or a deterministic code path. Twelve have strong evidence with an engine, timing or related condition still unmeasured. Severity concerns consequences when triggered. No incidence rate is inferred.

**Independent checks.** Read-only inventory and reference checks used Git, rg, awk and Python with bytecode writes disabled. Ran focused existing Luau entries, including `luau studio/npc/tests/run.luau` and `luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau`. The NPC subtotal is 41 direct tests, two receiving exact source via -a and nine receiving fixture bundles. PlayKit is 20 direct and nine bundled. All 81 executable entries produced pass output. The two NPC .sh launchers were inspected only. Their underlying test scripts were executed directly in memory. The two helper modules were transitively loaded. Unsuccessful fixture invocations and their recovery are recorded above. Extra reducer calls used the unmodified modules in Luau's interpreter.

**Limits.** The assignment was offline. No Studio, Rojo, player input, published state, external services, repository-wide gates or generated file updates were used. Actual seating contacts, replication timing, scheduler races, dynamic pathfinding, GUI rendering, sound hardware and engine resource costs remain unverified. Counts for performance findings describe work performed or a stated example. They are not timings. Context refreshes are recorded in the progress entries. The withdrawn extra assignment contributed no conclusion and no peer findings were read.

**06:27:28 UTC.** Final readback checks reconciled 207 NPC and 89 PlayKit inventory paths against the consolidated 296-row block, validated 68 unique ordered headings and ranks, and checked existence plus line bounds for 302 distinct explicit source references. Earlier partial or abbreviated references remain next to their full path context. Coverage rows from the running log are preserved for timing only. The longest interval between progress markers through the requested deadline is 220 seconds, interpreting minute-only stamps at their start. Git rev-parse still returned 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78 and tracked status remained clean. No conclusions use historical reviews.

**End UTC 2026-12-26T06:27:49Z.** Elapsed 2703 seconds since 05:42:46 UTC. Independent offline review complete. Only this report was written.
