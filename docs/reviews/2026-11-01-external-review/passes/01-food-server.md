# Pass 01: Food loop, server

Reviewed by scope(s): 1a, 1b, 1c, 1d. Findings marked `Source: handoff` were added by the handoff triage, which re-checked defects one reviewer saw in another reviewer's files.
Findings: High 4, Medium 13, Low 45, Nit 5 (total 67).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F1-01 | High | Correctness | Confirmed | SWITCH moves a place's entries but leaves its four hand spots (Plate, Drink, Rest, Dip) at the old seat or table |
| F1-02 | High | Trust and security | Confirmed | Gifts have no per-target limit: any seated player can bury another table in food and lock its ordering (TABLE FULL) |
| F1-03 | High | Correctness | Confirmed | Drinks jobs never finish: WipeSpill and ReplaceWater ids are stored as strings but JobDone sends numbers, so spills are never wiped and an empty water bottle is never refilled |
| F1-04 | High | Trust and security | Confirmed | The legacy Act remote still accepts pick, pour, bite, sip and drop from any client, bypassing the hand's access rules and the tools; a legacy hold followed by a hand Pick leaves a glass or bottle stuck hidden |
| F1-05 | Medium | Correctness | Confirmed | A diner with no place who sits on an away diner's held seat claims that seat and shares the other diner's place |
| F1-06 | Medium | Spec | Confirmed | CHEF counts a Done piece as grilled at every lift, and a hand flip is a lift then a land, so one piece can count three times |
| F1-07 | Medium | Design | Confirmed | Setting.luau is 1,745 lines, non-strict, holds about a dozen module-level mutable tables, and retypes Kit's names as literals |
| F1-08 | Medium | Correctness | Confirmed | A diner who opens MENU from their grill tablet while standing (away within the hold, or a host-desk lead) can never order |
| F1-09 | Medium | Correctness | Confirmed | After CHECK, ordering again (item 41's supported path) leaves the meal checked and billed for good: THANK YOU over the new order, CHECK dead, no second bill |
| F1-10 | Medium | Spec | Confirmed | Brief 22 item 44 / C8's ordering device isn't wired: nothing handles Remotes.Tablet, the prompts remain, and no surface can be Open |
| F1-11 | Medium | Correctness | Confirmed | A grill piece lifted into the hand is stranded as a frozen Piece entry at the grill's centre when its holder stands, dies or leaves, or when the held copy fails to build |
| F1-12 | Medium | Correctness | Confirmed | A swig from a beer bottle counts as a whole beer, 5 times what the same beer counts when poured into a glass |
| F1-13 | Medium | Spec | Confirmed | The water bottle can no longer put out a flare-up or thin the stew: douse and stewWater have no caller and no hand act |
| F1-14 | Medium | Spec | Confirmed | A held bottle stays in the hand when a seated player stands up; brief 37 answer 24 says bottles go back on the table |
| F1-15 | Medium | Spec | Confirmed | Cooked grill pieces, grill sides, taken pieces and the rice bowl become tools with no utensil |
| F1-16 | Medium | Trust and security | Confirmed | Mix into a diner's held glass skips the table access that PourBegin applies to the same glass |
| F1-17 | Medium | Spec | Confirmed | No Scrap, Bowl, Stand or Ledge spot is ever written: the scrap dish (answers 28, 72) can't be used and a rice tool can never be put back (answers 18, 64) |
| F1-18 | Low | Spec | Confirmed | Item 38's "shared things never move onto a table where others are seated" counts place owners, not seated diners |
| F1-19 | Low | Correctness | Confirmed | A same-table SWITCH onto a seat that still has a leftover place moves the player's plate pieces back to the old seat |
| F1-20 | Low | Error handling and observability | Confirmed | A piece taken off the grill onto a seat with no plate disappears without a warning, and its entry names the taker's seat rather than their place's |
| F1-21 | Low | Trust and security | Confirmed | The old Grill remote is still served: any seated diner can place, flip or take any piece without the hand's reach, carry or CHEF rules |
| F1-22 | Low | Trust and security | Confirmed | The SWITCH remote has no per-player limiter, refuses silently, and doesn't check the offer its header promises |
| F1-23 | Low | Design | Confirmed | The "strict" modules type their Instances and deps as `any`, and four pure modules aren't strict at all |
| F1-24 | Low | Brittleness | Confirmed | `Setting.seat` defaults to `os.clock()` while all its holds and the Dine `AwaySince` run on server time; `Setting.preview` mixes the two clocks |
| F1-25 | Low | Tests | Confirmed | No offline test reaches the place glue where this scope's bugs are |
| F1-26 | Low | Design | Confirmed | Setting's header contract is stale in three places |
| F1-27 | Low | Error handling and observability | Confirmed | One pcall wraps the whole food loop: a repeating error in any step skips every later step (and every later player) each tick, and is warned once ever |
| F1-28 | Low | Correctness | Confirmed | An Open table's clearing job, once posted, wipes the table even after its diner has come back |
| F1-29 | Low | Error handling and observability | Confirmed | A CHECK whose bill couldn't be posted is never retried and nobody is told; the documented re-press is impossible |
| F1-30 | Low | Error handling and observability | Confirmed | Order and check refusals are logged nowhere on the server (why the HEXA drop looked silent) |
| F1-31 | Low | State lifetime and leaks | Confirmed | FoodMeals keeps references to players who have left: `warned` entries and connections it never stores |
| F1-32 | Low | Spec | Confirmed | MOON bite credit goes to the eater's open meal, not to the seating the food came from (brief 37 answer 79) |
| F1-33 | Low | Concurrency and yielding | Confirmed | An old meal ending closes the MENU the player just opened at their new table |
| F1-34 | Low | Design | Confirmed | FoodState's ownership header is wrong: three modules write the meals and four write the table records |
| F1-35 | Low | Design | Confirmed | The food server modules' dependencies are all `any`, so strict mode checks nothing between them; `Inst = any` rests on a stale reason |
| F1-36 | Low | Tests | Confirmed | No offline test covers the meal and tab machine, the tablets, or the MENU handlers |
| F1-37 | Low | Efficiency | Confirmed | The gift target list goes to every seated player whenever any table's seated count changes |
| F1-38 | Low | Concurrency and yielding | Confirmed | A running pour overwrites the glass's fill from its start snapshot on every tick, erasing concurrent sips and a second pour into the same glass |
| F1-39 | Low | Correctness | Confirmed | A mixed pour keeps whatever the glass held first: soju poured into a part-full water cup counts as water, and water topping a soju glass counts as full-strength soju |
| F1-40 | Low | Error handling and observability | Confirmed | Building a held model fails silently: the recipe's pcall swallows its error and a missing hand part returns nil |
| F1-41 | Low | Design | Confirmed | Eat's API and headers describe callers that no longer exist (NPC eat, feed and pour, onTablet), and acts that brief 37 removed are still implemented |
| F1-42 | Low | Design | Confirmed | The food and drink paths duplicate plumbing that has already drifted: up to three rate limiters per hand act, two legacy-kind mappers, three copies of the folder helpers and three module-name tables |
| F1-43 | Low | Tests | Confirmed | The Eat family's tests encode three of these defects and miss several risky paths |
| F1-44 | Low | Correctness | Confirmed | Fold lays the piece on the plate before the wrap is checked, and a refused wrap destroys the tool |
| F1-45 | Low | State lifetime and leaks | Confirmed | A food tool put away by a dance survives a respawn as "stowed" and pops out at a later stow's end |
| F1-46 | Low | Spec | Confirmed | The tower's coupe can never be put back, so an emptied coupe stays a tool until dropped, and a spilled one lies full-looking |
| F1-47 | Low | Trust and security | Confirmed | PourEnd has no rate gap, and invalid acts are answered before the limiter, so both remotes can be flooded |
| F1-48 | Low | Tests | Confirmed | The food system's main trust surface has no offline test of its decoding and access |
| F1-49 | Low | Design | Confirmed | HandServer's dependencies are untyped, and its argument helpers are copied (and already drifted) in ToolServer |
| F1-50 | Low | UX and HUD | Confirmed | A refused pick has already put the player's tool away |
| F1-51 | Low | Correctness | Likely | SeatServe hands the first glass to whoever sits on the seat at delivery time, not the person who ordered |
| F1-52 | Low | Efficiency | Likely | Every 0.5 s tick rewrites mostly unchanged attributes on every grill, every slab and every dining player's Dine folder, and rescans every tablet place |
| F1-53 | Low | Design | Likely | Every entry moved between tables keeps stale `Spot` and `Seat` attributes, and the move skips TableItems.rehome |
| F1-54 | Low | Error handling and observability | Likely | An error after admit leaves the order unanswered: the basket vanishes with no toast |
| F1-55 | Low | State lifetime and leaks | Likely | The drinks' per-glass state lives in weak tables keyed by table entries that nothing else holds, so a glass put back on the table can lose its mixed flag and pour count |
| F1-56 | Low | Efficiency | Likely | The stew beat rewrites every pot's four Stew attributes every Food tick even when nothing changed |
| F1-57 | Low | Error handling and observability | Likely | When a Tool can't be made, the item is lost or left counted with no Tool, and the side effects stay |
| F1-58 | Low | Efficiency | Likely | HandPresence walks every table folder of both roots four times a second for each player on foot |
| F1-59 | Low | Efficiency | Likely | The hold pose is loaded as a new Animation and track on the server at every equip |
| F1-60 | Low | Spec | Likely | Brief 37 answer 103 isn't built: a player's own order beyond Kit.Food.Eat.Reach can't be picked |
| F1-61 | Low | State lifetime and leaks | Likely | A leaving player's tickets at other keys are never dropped: the kitchen still cooks them and a server serves an empty seat |
| F1-62 | Low | Brittleness | Speculative | Held copies are re-welded by the server on a client-owned character every pour tick and every bite |
| F1-63 | Nit | Correctness | Confirmed | Fixed seeds: every place's Dish, and every table's banchan and basket with the same key length, get the same random look |
| F1-64 | Nit | Design | Confirmed | Small leftovers: double dispatch in Eat.jobDone, orphan comments, and stale reasons given for `any` |
| F1-65 | Nit | UX and HUD | Confirmed | A spilled drink's TAKE prompt still names the drink over an empty glass |
| F1-66 | Nit | State lifetime and leaks | Confirmed | ToolDrop's per-dropper lists are never pruned |
| F1-67 | Nit | Design | Confirmed | The Tools remote's Equip act is handled, but nothing sends it |

## Reviewers' notes

Notes the scope reviewers wrote ahead of their findings (path conventions, verdicts on known items).

**Scope 1a:**

# inventory.md: scope 1a

**Scope 1b:**

**The known Order drop, traced.** Known item: DIRECTOR-HANDOFF "HEXA Play run" bug 1 and brief 23 item 13, "dropped before mayOrderAt, with no warning".
- `MenuServer.admit` runs `limiter.allow(player, KIND.Order, os.clock())` before `may`. The limiter is per player across every table (`MenuRules.luau:171-183`, `Kit.Food.Menu.OrderGap = 2`), so an order at any table within 2 s of the last allowed one is TooSoon. A request that `may` or the basket rules refuse afterwards still uses up the window.
- The only other refusal before `may` is BadKey (not a string of 1–64 characters).
- Both go only to `hooks.onRefused`: a toast that stays quiet for 3 s per reason, and no server log on purpose (`FoodHooks.luau:109-112`).
- Probes that fire several orders within 2 s, or send the arguments in the wrong order, give exactly the reported result. I found no path that refuses orders spaced more than 2 s apart.
- b2.md records the lost-orders fix (c2ea7767) and "Bug 1 at carts, bars and the jeongja: PASS".


## Findings

### F1-01  SWITCH moves a place's entries but leaves its four hand spots (Plate, Drink, Rest, Dip) at the old seat or table
- Severity: High
- Angle: Correctness
- Confidence: Confirmed
- Where: Setting.luau:1390-1451 (`relay`), 1476-1514 (`moveAcross`), 1519-1555 (`Setting.move`); SettingSpots.luau:179-204 (`place` and `drop`, called only from `layPlace` 818 and `drop` 1124); FoodMoves.luau:150-188 (writes no spots either).
- Scenario: A player sits at seat 5 of their table (place at seat 3) and presses SWITCH, or SWITCHes to table 14 (brief 22 items 29 and 38). `relay` rewrites the entries' `Pivot` and reparents them, but nothing calls `SettingSpots.place` for the new seat or `SettingSpots.drop` for the old one.
  - The spots `Plate_<id>`, `Drink_<id>`, `Rest_<id>` and `Dip_<id>` stay at the old seat's position and still name the old Seat.
  - The hand lands only on spots: `EatHandWorld.landing` and `spotInfo` read `TableItems.spotsOf`, and `HandScene.onOwnPlate` matches the spot's Seat. After the switch, meat put on "my plate" glows at and lands on the old seat, where the empty setting shows again.
  - The Drink and Dip spots are also left behind. The moved Cup keeps `Spot = Drink_<id>`.
  - Across tables, the new table has no spots for the place at all. The old table keeps ghost spots until its `Setting.clear`, so a later diner at that seat gets two Plate spots.
  - When the moved place ends, `SettingSpots.drop` unspots on the new table's key (`plate.Parent.Name`), so the ghosts are never removed.
- Evidence: Setting.luau:1399-1403
  ```
  local function put(entry: Instance?, at: CFrame)
  	if entry and entry.Parent then
  		m.TableItems.set(entry, { [A.Pivot] = at })
  		if entry.Parent ~= folder then
  			entry.Parent = folder
  ```
  `grep -n "SettingSpots\." Setting.luau` finds only lines 667, 775, 818, 1124 and 1638. None is in relay, move or moveAcross.
- Fix direction: In `relay`, drop the place's spots under the old key before reparenting. Then re-write them with `SettingSpots.place(m, key, to, place)`, which also resets the Cup's Spot. Add a test that checks the spots' Pivot and Seat after a move.
- Related: F1-19, F1-25, F1-53; interfaces.md C1 ("per place Plate_<n> ... each names its Seat").
- Verification: CONFIRMED by an independent re-read. When shared things follow a cross-table move, Setting.clear(fromKey) (FoodMoves.luau:185) removes the old table's ghost spots; ghosts persist only when the old table stays.

### F1-02  Gifts have no per-target limit: any seated player can bury another table in food and lock its ordering (TABLE FULL)
- Severity: High
- Angle: Trust and security
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/MenuServer.luau:283-308; FoodHooks.luau:171-196; FoodMeals.luau:286-327
- Scenario: Player A, seated anywhere, sends a free gift every 5 s (GiftGap) to player B's grill table.
  - A gift isn't held to the caps (MenuServer header), and each one gets its own kitchen ticket at player priority (`isPlayer = true`), ahead of every NPC party's order.
  - Delivered gift entries sit under `Tables/<key>` with a FoodItem and no Owner. Since item 46 (e5ff8dc1), `FoodMeals.heldAt` counts them in the TABLE total.
  - After 24 unfinished gift items at a table with one seated diner (cap 24 × 1), every one of B's own orders is refused TABLE FULL until they eat or clear them.
  - Each gift also leaves a GiftCard tent that nothing clears before the sitting ends.
  - A can retarget whenever B moves, and B has no way to decline gifts. The queue of player-priority gift tickets slows service for everyone.
- Evidence: MenuServer.luau:293-297 checks the gift's basket without the open-items caps:
  ```
  	local clean, why = rules.basket(
  		if type(itemKey) == "string" then { [itemKey] = 1 } else nil,
  		hooks.placeOf(key),
  		attributesOf(player)
  	)
  ```
  FoodMeals.luau:317: `local total = ordered + heldAll`
- Fix direction: Cap gifts per target table (in flight plus held, a small Kit value). Leave gift entries out of the recipient's TABLE count, or let a seated diner turn gifts off.
- Related: interfaces.md "Open items and the order caps" ("Gifts are neither counted ... nor held to the caps", written before item 46); brief 22 item 46
- Verification: CONFIRMED by an independent re-read. Works from the stock client (one gift per GiftGap 5 s); TableHolds.count adds every owner's held entries.

### F1-03  Drinks jobs never finish: WipeSpill and ReplaceWater ids are stored as strings but JobDone sends numbers, so spills are never wiped and an empty water bottle is never refilled
- Severity: High
- Angle: Correctness
- Confidence: Confirmed
- Where:
  - studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:672-677 (the lookup), :231-239 (stored by string id), :252-255 (waterJob keeps the id)
  - FoodWire.luau:66-67 (the id turned into a string)
  - studio/npc/TableJobs.luau:34 and :76, studio/npc/Service.luau:185 (JobDone's id is the queue's number)
  - Eat.luau:543-544 (JobDone wired straight to api.jobDone with no conversion)
- Scenario: A player holds the pour 0.5 s past full and it spills.
  - EatDrinks lays a Spill entry and posts WipeSpill. FoodWire.poster returns `tostring(id)` ("12"), so the job is stored as `jobs["12"]`.
  - A server wipes it, and Service.finish fires FoodBus.JobDone with `{kind="WipeSpill", id=12}`. `jobs[12]` is nil, so jobDone returns false and the puddle stays until the table clears.
  - ReplaceWater fails the same way: `setFill(entry, 1)` never runs. `waterJob[bottle]` keeps the old id, so no new job is posted and the bottle stays empty for the rest of the sitting.
  - Knock-on effects:
    - The spill carries the glass's `Spot` (EatDrinkWorld.luau:152-155), and a Drink spot holds 1 (Kit.luau:11365). Once the glass is lifted, it can never go back on its own spot: the put-back silently does nothing (answer 138).
    - The leftover spill keeps FoodBus.hasFood true for that table.
    - `jobs` is a strong table, so every spill and every emptied bottle leaks a record (with refs to the destroyed spill entries) for the server's lifetime.
  - The grate path does this correctly (FoodWire.luau:162: `open[key] ~= tostring(job.id)`).
  - The tests miss it: the stand-in postJob returns "job1" (tests/drinks.luau:222) and the same string is passed back to jobDone (:355).
- Evidence: EatDrinks.luau:672-675 `local function jobDone(info: JobInfo): boolean` / `local job = jobs[info.id]` / `if job == nil or job.kind ~= info.kind then` / `return false`. FoodWire.luau:67 `return if id ~= nil then tostring(id) else nil`. TableJobs.luau:34 `export type Done = { kind: string, key: string, spot: string?, id: number }`
- Fix direction:
  - Normalise the id in one place: look up `jobs[tostring(info.id)]`, or carry the number end to end.
  - Make the test's postJob return a number.
  - Drop records for jobs that end without a JobDone.
- Related: FoodWire.grateSwap compares the same id correctly. EatDrinkWorld also writes spills into Setting's `Settings/<key>` tree (see the inventory).
- Verification: CONFIRMED by an independent re-read. Traced: Service.post's numeric id → TableJobs.payload → LifeJobs.fireDone → Eat.luau:544 → EatDrinks.jobDone; jobs stored under tostring(id). EatFood's jobs are unaffected.

### F1-04  The legacy Act remote still accepts pick, pour, bite, sip and drop from any client, bypassing the hand's access rules and the tools; a legacy hold followed by a hand Pick leaves a glass or bottle stuck hidden
- Severity: High
- Angle: Trust and security
- Confidence: Confirmed (needs a modified client)
- Where:
  - Eat.luau:558-572 (the Act handler)
  - EatDrinks.luau:337-344 (the instant pour)
  - EatHold.luau:300-302 (the old-style record has no `hand` field)
  - EatHand.luau:133-144 (`holding` is read from `rec.hand`)
  - EatHold.luau:167-168 (`ctx.hold` overwrites the record)
- Scenario: The shipped client only sends Act "toast", and "drop" when the hand is off (FoodClient.client.luau:659, :668). Act still runs every Interact act, behind only Interact.check and Kit.Food.Eat.Gaps. None of HandServer's checks apply (HandRules.access, mayPick, mayUse), and neither do the tools (carry limit, heal).
  1. **Pour into other parties' glasses.** Holding a bottle, a client sends `Act("pour", key, id)` for any glass within Kit.Food.Eat.Reach at any table, including another party's Assigned table. The glass fills instantly and beer can turn into somaek. Interact.luau:174-183 checks only the held kind, the fill, the target kind and distance, so answer 98 ("other parties' Assigned tables no") is bypassed.
  2. **Lock glasses and bottles.** Seated, a client sends `Act("pick", key, glassId)`. world.hold marks the glass Held, which hides it on every client, and the record has no `hand` field. The client then sends `Hand(Pick, …)` for another item. EatHand reads `holding = rec.hand = nil`, HandRules.check sees an empty hand, and `take` overwrites the first record without releasing it. tools.heal skips a record with no `hand` (ToolActs.luau:707-709). The first glass stays Held: hidden and unpickable for tablemates until the table clears. The client can repeat this item by item.
  3. **Bite or sip out of band.** Act "bite" and "sip" bypass ToolServer's own pace for a tool that is out.
  - interfaces.md C2 says "Act stays … until B removes it". B has landed and the handler is unchanged.
- Evidence: Eat.luau:563-571 `if act == ACT.pick or act == ACT.pour then` / `local target = ... TableItems.find(key, id) else nil` / `calls[act](char, target)` / `else calls[act](char)`. EatHand.luau:137 `holding = if rec ~= nil then rec.hand else nil,`
- Fix direction:
  - Restrict Act to toast (and drop, if FoodClient's hand-off path still needs it).
  - In EatHand's facts, treat any non-nil `held[char]` as busy.
- Related: interfaces.md C2; F1-41
- Verification: CONFIRMED by an independent re-read. Correction: while HandOn is false the shipped FoodClient also sends Act pour, sip and bite (FoodClient.client.luau:625-645); it never sends pick, so the Held-lock path needs a modified client. Pick needs a seat at that table, so the lock reaches only tablemates' items.

### F1-05  A diner with no place who sits on an away diner's held seat claims that seat and shares the other diner's place
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where: PlaceRules.luau:36-43 (`claim`); Setting.luau:1217-1236, 1539-1547 (`move`), 1682-1689 (`plateOf`).
- Scenario: Player A's place is seat 1. A walks away, and the place is held 180 s, laid with A's plate, glass and food.
  - Player B (or an NPC) sits on seat 1. Nothing prevents it: sit prompts show for any seat with no Occupant and no Claims reservation (Kit.Seats).
  - B holds no place anywhere, so gets no offer. After two passes, `claim` sets `owners[B] = {seat = seat1}` without checking `PlaceRules.free`. `layPlace` is skipped because the place exists, and `s.diners[seat1]` becomes B.
  - B's Dine folder now shows SEAT 1, and B's deliveries and grill takes go to A's plate.
  - A comes back, sits at seat 2 and presses SWITCH. `move` relays the shared place and sets `s.places[seat1] = nil`.
  - B still sits there with an owner record and no place, and is never re-laid (claims only lay for a diner with no record). The empty setting shows under B, B's grill takes are lost (F1-20), and B has no Plate spot.
  - Brief 22 item 27: "the first seat a player takes at a table is their place".
- Evidence: PlaceRules.luau:36-40
  ```
  for seat, diner in seated do
  	here[diner] = true
  	if owners[diner] == nil then
  		owners[diner] = { seat = seat, lastAt = now, checked = marks[diner] }
  		marks[diner] = nil
  ```
- Fix direction: In `claim`, skip a seat where `PlaceRules.free` is false. The client can show the KEEP-style "someone's place" note. Add a `tests/places.luau` case.
- Related: F1-20, F1-25.
- Verification: CONFIRMED by an independent re-read. Kit.luau:13224-13225 confirms every player's Sit prompt still shows on a held seat.

### F1-06  CHEF counts a Done piece as grilled at every lift, and a hand flip is a lift then a land, so one piece can count three times
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where: FoodGrillHand.luau:184-198 (`lift`), 74-75 and 149-153 (`burnCounted`). Callers: EatHand.luau:176, EatHand.luau:288 (`onGrill` lands a held piece with flip), ToolActs.luau:444. ReplicatedStorage/DalbitFood/Grill.luau:284 (`adopt` makes a new piece table).
- Scenario: Each pick-up of a Done piece calls `noteChef(piece, 1, 0)`. Landing it makes a new record through `adopt`, so lifting it again counts again.
  - FoodMeals.luau:48-52 promises "once per piece, at the moment the piece's outcome is settled".
  - ProfileRules.chef (498-514) pays CHEF (10 MOON) at CHECK when grilled is at least MinPieces (3) and none are burnt. One piece lifted and put back three times earns it.
  - `burnCounted` is weak-keyed by the old record, so a burnt piece lifted and put back counts as burnt again (inflates MealComplete's `burnt`).
- Evidence: FoodGrillHand.luau:188-196
  ```
  local wasDone = before ~= nil and Grill.state(before, t, G) == Grill.STATE.Done
  local piece = if rec ~= nil then Grill.take(rec, pieceId, t) else nil
  ...
  if wasDone and not Grill.needsCut(piece, G) then
  	noteChef(piece, 1, 0)
  ```
- Fix direction: Count grilled when the piece leaves the grill for good. Or carry a "counted" mark through `Grill.adopt` the way `clean` is carried, and do the same for the burn mark.
- Related: brief 22 item 43; interfaces.md C7.

### F1-07  Setting.luau is 1,745 lines, non-strict, holds about a dozen module-level mutable tables, and retypes Kit's names as literals
- Severity: Medium
- Angle: Design
- Confidence: Confirmed
- Where: Setting.luau, whole file. Module state at 147-150, 218, 989-990, 1134, 1463, 1558, 1707. Literals at 224-235, 542, 552-554, 715, 735, 748-765, 804-816, 845-847, 871 (`FlairId`), 752/767/816 (`Seed`), 898, 1064, 1523.
- Scenario: The file does about eight jobs: show and hide, layout and raycasts, laying, flair, the one-place rule and holds, Dine publishing and offers, SWITCH within and across tables, and its own remote.
  - That is 1.75× the about-1,000-line split rule.
  - It has no `--!strict` and its API is untyped.
  - The gate baseline records 14 literals, but the file retypes many more names: about 12 module and folder names, eight recipes, `"Glass"`, `"Humanoid"` and `"TextLabel"`. It also writes `FlairId` and `Seed` as bare keys although `Kit.Food.Detail.Attr.FlairId` and `.Seed` exist (Kit 11430, 11433).
  - Its hidden module state goes against architecture pattern P6.
  - Concrete cost: the move and relay glue, where F1-01 and F1-19 sit, has no test seam.
- Evidence: Setting.luau:224-227
  ```
  local shared = ReplicatedStorage:WaitForChild("DalbitFood")
  mods = {
  	Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit")),
  	Tables = require(here:WaitForChild("Tables")),
  ```
- Fix direction: Split it as P7 split Food.server. Possible strict siblings: SettingShow, SettingLay, SettingPlaces, SettingDine and SettingMove, with Setting kept as a facade over one State record.
- Related: F1-23, F1-25.

### F1-08  A diner who opens MENU from their grill tablet while standing (away within the hold, or a host-desk lead) can never order
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed (reviewer said: Likely (the trace runs through LifeFood.orderAt and the kitchen's coverage tables); changed after verification)
- Where: FoodHooks.luau:61-75; FoodMeals.luau:323-325; FoodTablets.luau:168-171
- Scenario:
  - **Reachable:** the tablet prompt opens MENU for anyone with `Setting.assigned` at that table. PlaceClient shows it to the place's diner and to the led player whether seated or not, and MenuPanel:474 never closes a panel opened while standing. `Tables.mayOrder` lets such a member order.
  - **The failure:** `toKitchen` sends `seat = seatOf(player)`, which is nil while standing. LifeFood `Food.orderAt(nil, place)` finds no group, area, floor, ride or bar, so `order` returns nil and the player sees "NOBODY SERVES HERE NOW".
  - **With nobody else seated:** `seated = 0` makes the TABLE cap 24 × 0, so the order is refused earlier as TABLE FULL.
  - Every standing order from the tablet fails with a misleading reason. `onCheck` already falls back to `Setting.placeOf`'s seat (lines 146-150); the order path doesn't.
- Evidence: FoodHooks.luau:62 `local _, seat = seatOf(player)` and :71 `seat = seat,`. FoodMeals.luau:323-325:
  ```
  		local seated = if Tables.classOf(key) == Kit.Food.Table.Class.Open
  			then Kit.Food.Open.CapDiners
  			else #world.occupiedSeats(key)
  ```
- Fix direction: In `toKitchen`, use the place's seat when the player isn't seated at `key`, as `onCheck` does. Count a member's held place as a diner for the TABLE cap.
- Related: brief 22 item 32; brief 29 (LedTable)
- Verification: CONFIRMED by an independent re-read. The trace closes: Tables.mayOrder admits an assigned standing player; with seat nil LifeFood.orderAt and Kitchen.lane give nil, so the order returns NotServed.

### F1-09  After CHECK, ordering again (item 41's supported path) leaves the meal checked and billed for good: THANK YOU over the new order, CHECK dead, no second bill
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where: FoodHooks.luau:100-107, 139-160; ReplicatedStorage/DalbitFood/MenuPanel.client.luau:560
- Scenario: Item 41 says that once the diner orders again, the usual hold applies.
  - `onOrder` calls `Setting.ordered` but never clears `meal.checked` or `meal.billed`. The only writes to them are FoodState's defaults and FoodHooks lines 152 and 158.
  - So the next Orders message carries `checked = true`: CHECK stays disabled (MenuPanel:560) and the orders area shows the thank-you message.
  - The tablet shows THANK YOU / 0 WON over the new order, because "checked wins" in TableWatch. No second Bill is ever posted.
  - On the same path, `Setting.ordered` runs before the kitchen answers, so a refused order still turns a checked place back into a held one.
- Evidence: FoodHooks.luau:151-155:
  ```
  			if not meal.checked then
  				meal.checked = true
  				meal.sent = nil
  				Setting.release(key, player) -- their place is no longer theirs (item 27)
  				lay.clearFinished(key)
  ```
- Fix direction: When an order is taken on a checked record, reset `checked` and `billed`. Call `Setting.ordered` only after `toKitchen` returns true.
- Related: brief 22 item 41; F1-29
- Verification: CONFIRMED by an independent re-read. Staying seated keeps the same meal record; the client's checkedAt keeps CHECK disabled.

### F1-10  Brief 22 item 44 / C8's ordering device isn't wired: nothing handles Remotes.Tablet, the prompts remain, and no surface can be Open
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where: FoodTablets.luau:1-11, 133-143, 160-172, 189-223; HandServer.luau:390-398 (scope 1d); studio/build/Kit.luau:11008-11019
- Scenario: Item 44 (the user) asks for a device on every table in place of the proximity prompts, with Open tables that anyone within 4 studs can order at. C8 says both prompts go, a click sends `Remotes.Tablet (key)`, and a free Assigned table takes a place first. As built:
  - HandServer creates and rate-limits Tablet, but no module calls `Eat.onTablet` and no client fires it (grep).
  - FoodTablets still makes the tablet prompt and a prompt on every tablet-place seat.
  - `Kit.tabletPlace` writes no Class, so every tablet place is Assigned. The cart, bars and loungers that item 44 classes Open take orders only from someone seated, and a standing table can't open MENU at all.
  - The Open-only code (standing orders, `CapDiners`, the clearing job) is dormant.
  - No open item in b2.md or the director's handoff tracks this.
- Evidence: Eat.luau:678 `-- fn(player, key) for each Remotes.Tablet request (C8: B4's FoodTablets opens the menu); false before connect`. FoodTablets.luau:160-162:
  ```
  		local prompt = menuPrompt()
  		prompt.Parent = built.tablet
  		prompt.Triggered:Connect(function(player: Inst)
  ```
- Fix direction: Either finish item 44 (register `Eat.onTablet` in FoodTablets with C8's checks, build the Open anchors, retire the prompts), or mark C8 and item 44 "not built".
- Related: interfaces.md C8; ROADMAP 6b3 row; F1-28
- Also reported separately by scope 1d (as its own Low finding) "Remotes.Tablet is made, limited and documented, but nothing fires or handles it; HandServer's stand-ins and comments are stale" — merged here as the same defect (the same dead Remotes.Tablet (brief 22 item 44 / C8 never built); F1-10's C8 stand-ins (HandServer.luau:123-193) and stale dinerNamed comment belong to the same fix). Its sites: studio/services/ServerScriptService/DalbitFood/HandServer.luau:389-402 (header 10, 20; stand-ins 123-154, 157-193; comment 226-231)

### F1-11  A grill piece lifted into the hand is stranded as a frozen Piece entry at the grill's centre when its holder stands, dies or leaves, or when the held copy fails to build
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where:
  - EatFood.luau:649-663 (stand → clearHand → ctx.finish)
  - EatHold.luau:328-333 (forget → finish)
  - EatHeldModel.luau:515-527 (release leaves the entry in place)
  - EatHandWorld.luau:224-235 (mintPiece lays the entry at the grill plane's centre, then holds it)
  - EatHand.luau:176-180
- Scenario: Flipping meat is a pick off the grill and a place back (item 43).
  - An uncooked or uncut piece lifts as a Strip, which is hand-held, not a tool. FoodGrillHand.lift has already taken it off the grill, and mintPiece has laid a frozen Piece entry in `Tables/<key>` at `Tables.plane(key)`.
  - **Standing up:** standAct goes through `clearHand` → finish → release. The copy goes, but the frozen entry stays in the middle of the grill and never cooks. Anyone can then pick it: HandRules.lift turns a frozen piece into a Piece tool, so they eat raw meat.
  - **Death or leaving:** forget does the same.
  - **The grill fills while the strip is in hand:** Return is refused (EatHand.luau:356-357), so standing is the only way out, and that strands the piece.
  - **The copy fails to build:** world.hold returns nil after `TableItems.add`. EatHand answers Missed, but the piece is already off the grill, with no warning.
  - C3 says standing returns food via Return. handReturn (EatHand.luau:353-361) is the path that lands a piece back on the grill, but stand and forget never use it.
- Evidence: EatFood.luau:655-659 `if rec == nil or rec.tool == true or not d.Rules.backOnStand(s.kindOf(rec)) then` … `s.clearHand(char)`. EatHandWorld.luau:233-234 `local entry = TableItems.add(folder, RECIPE.Piece, plane, attrs)` / `return world.hold(char, entry)`
- Fix direction:
  - Send records with a `grill` field through EatHand's Return on stand and forget: land the piece on the grill, else lay it on the diner's plate.
  - In mintPiece, build the copy before adding the entry, or undo the entry when the hold fails.
- Related: interfaces.md C3 "Standing"; F1-40; F1-43
- Verification: CONFIRMED by an independent re-read. rec.grill is read only by handPlace and handReturn (EatHand.luau:283, 353), never by stand or forget.

### F1-12  A swig from a beer bottle counts as a whole beer, 5 times what the same beer counts when poured into a glass
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where:
  - EatDrinks.luau:582-595
  - Kit.luau:11151 (BeerGlass takes 5 pours), :11153 (a bottle holds 7 pours by default), :11623-11628 (Beer weighs 2 shots), :12299 (a beer order lays the BrownBottle with FoodItem Beer, FoodRules.luau:503-506)
- Scenario: A swig (answer 136) takes one of the bottle's 7 pours but reports `servings = P.SwigShots` (1). That is one full Beer serving, 2 shots. A beer glass uses 5 pours, so a swig is only a fifth of a glass. Four swigs give 8 shots, which is SPINNING, for about 0.8 of a glass. Drinking that from a glass counts about 1.6 shots. Soju comes out right only because one soju pour is one shot glass.
- Evidence: EatDrinks.luau:582 `local f = PourRules.draw(world.fill(bottle), P.SwigShots, recipe, P)`; :595 `drank(char, HELD.Bottle, item, P.SwigShots, nil)`
- Fix direction:
  - Weigh a swig in servings of its drink's glass: SwigShots over the GlassShots of the glass Kit.Food.Table.DrinkLay lays with it, or use PourRules.measure.
  - Add a beer swig test; tests/drinks.luau:450 covers soju only.
- Related: interfaces.md C5

### F1-13  The water bottle can no longer put out a flare-up or thin the stew: douse and stewWater have no caller and no hand act
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where:
  - Eat.luau:169-180 (Eat.HAND has no row for them)
  - Eat.luau:720-725 (Eat.douse and Eat.stewWater: no callers anywhere)
  - EatDrinks.luau:645-651
  - ReplicatedStorage/DalbitFood/Hand.luau:79-92 (Hand.ACT has no such act)
- Scenario: A fatty cut flares up. The player picks the water bottle and clicks the grill. The Place reaches EatHand.onGrill, which refuses anything that isn't a strip, piece or side (only a tick), so the flare burns out on its own after 10 s while the meat under it burns twice as fast. The stew can't be thinned either, though Food.server wires FoodWire.stewWater for it.
  - Promised by brief 22 item 43 ("putting out a flare-up; thinning the stew") and brief 31 ("puts out flare-ups, thins the stew").
  - Still listed in README §31 Drinks.
  - Only the offline test at tests/drinks.luau:589 ever calls douse.
- Evidence: Eat.luau:169-179 `Eat.HAND = table.freeze({ Pick = …, … PourBegin = { call = "pourBegin", … }, PourEnd = …, Swig = { call = "swig", args = {} }, …` (no Douse or StewWater row)
- Fix direction: Route a Place or PourBegin of the held water bottle on the Grill spot or the stew pot to `douse` or `stewWater`, or add hand acts for them with client intents (scope 2a). Otherwise record the cut in DECISIONS and the README.
- Related: F1-41; handoff to 2a

### F1-14  A held bottle stays in the hand when a seated player stands up; brief 37 answer 24 says bottles go back on the table
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where: EatFood.luau:655; ReplicatedStorage/DalbitFood/FoodActRules.luau:424-426; Hand.luau:151-156 (Hand.DRINKS includes Bottle and Water)
- Scenario: A seated player picks the table's soju bottle or water bottle (hand-held, not a tool, answer 1) and stands. `backOnStand` is false for every drink kind, so standAct returns and the player walks off with the table's bottle; tablemates have nothing to pour from. Answer 24 is later than C3's "a drink stays held anywhere" and overrides it. No other code returns a bottle on stand. The stand test (tests/eat_food.luau:607) checks a glass only, with no bottle case.
- Evidence: EatFood.luau:655 `… not d.Rules.backOnStand(s.kindOf(rec)) then`; FoodActRules.luau:425 `return kind ~= nil and not isDrink(kind)`
- Fix direction: On stand, Return a held Bottle or Water bottle. Update C3, the README and the stand test.
- Related: interfaces.md C3; README §31

### F1-15  Cooked grill pieces, grill sides, taken pieces and the rice bowl become tools with no utensil
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolActs.luau:301-302 (also EatHeldModel.luau:422-435, ToolHold.luau:212)
- Scenario: A player takes a cooked piece of brisket off the grill. `grillPick` lifts it whole, and its held model is the entry itself (`world.hold` returns the entry). In `adoptNow`, `copy` is therefore true and `utensil` becomes nil. `toolModel(entry, nil)` then builds only the piece's recipe copy, so the meat sits in the bare hand with no chopsticks, for the player and everyone watching. The same applies to grill sides (garlic, mushroom, kimchi), pieces taken off a plate and the rice bowl. Meanwhile ToolHold.equip still sets the `Utensil` attribute to Chopsticks, so the attribute and the model disagree. Brief 37 answer 15 says "a piece, wrap, side or rice in chopsticks". Answer 64 says rice is "carried with chopsticks". Answer 46 says others see the tool with its utensil, and answer 62 says MOON chopstick cosmetics show on it. This hits the most common food in the restaurant.
- Evidence: `ToolActs.luau:301-302`
  ```
  		local copy = whole and rec.model == source
  		local utensil = if copy then nil elseif rec.utensil ~= nil then rec.utensil else hold.utensilFor(kind)
  ```
  `EatHeldModel.luau:423-429`: `if utensil ~= nil then ... utensilModel(...) ... end` then `local copy, primary, at = copyOf(entry)`
- Fix direction: Keep nil (the item's own copy) only for drinks. For a whole food kind, carry `utensilFor(kind)` and have toolModel draw the whole piece or bowl on that utensil.
- Related: none

### F1-16  Mix into a diner's held glass skips the table access that PourBegin applies to the same glass
- Severity: Medium
- Angle: Trust and security
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolServer.luau:204-209 (target decoding: HandServer.luau:236-238)
- Scenario: A stranger with a full soju shot tool walks up to a player holding a beer, seated at another party's table or simply standing. They send `Tools (seq, "Mix", "Held", "<victim name>")`. `hand.target` only requires the victim within Kit.Food.Eat.Reach, and the Held branch skips `mayAct` entirely. EatDrinks.mix then checks distance only, so the victim's beer becomes somaek without their consent. A pour into that same held glass goes through Remotes.Hand PourBegin, which refuses non-members: its key is the diner's seat key, a table act, so `mayAct` applies. Brief 37 answer 63 allows a mix into a glass "another diner holds out", which means a tablemate.
- Evidence: `ToolServer.luau:204-209`
  ```
  		if a ~= Hand.TARGET.Held then
  			local ok, why = hand.mayAct(player, char, Hand.ACT.PourBegin, key or a, { target })
  ```
- Fix direction: Run the same `mayAct(PourBegin, key)` for the Held branch using the diner's seat key (refuse Reach when that diner sits nowhere), as Remotes.Hand does for a pour.
- Related: none
- Verification: CONFIRMED by an independent re-read. Whether answer 63's 'another diner holds out' means only tablemates is open to reading, but answer 98's access rule supports the finding.

### F1-17  No Scrap, Bowl, Stand or Ledge spot is ever written: the scrap dish (answers 28, 72) can't be used and a rice tool can never be put back (answers 18, 64)
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/SettingSpots.luau:140-163 (table and centre: only Grill, Rest, Lettuce), 166-190 (a place: only Plate_n, Drink_n, Rest_n, Dip_n; the kind list is at 173). SettingSpots.open writes the extent alone. SettingSpots.write (:120-136, :152) is the only spot writer in the repo. The readers find nothing:
  - ReplicatedStorage/DalbitFood/Spots.luau:111, 115, 117-118: the Bowl, Scrap, Stand and Ledge accept lists.
  - ServerScriptService/DalbitFood/ToolActs.luau:397-398 and 461: the Scrap act.
  - Eat.luau:316: handPlace's Scrap branch.
  - EatFood.luau:683: scrapped and EmptyScrap.
  - ReplicatedStorage/DalbitFood/ToolIntent.luau:123, 211.
  - studio/npc/Service.luau:115: the EmptyScrap job.
  - No server module lays the ScrapDish recipe (FoodRecipes.luau:386).
- Scenario:
  - **Burnt piece.** A player's piece burns. Answer 28 says it "can still go in the scrap dish", and answer 72 says "the scrap dish takes any food tool clicked on it". No table has a scrap dish or a Scrap spot, so `spotFor(..., K.Scrap)` always answers Spot, and the client never sees a Scrap spot to aim at. The piece can only be eaten or dropped. The npc EmptyScrap job can never be posted.
  - **Rice.** Answer 64 says rice "is the whole bowl" as a tool, but only a Bowl spot accepts Rice (Spots.luau:111), and nothing writes one. With the rice tool out, a click on the table finds no spot that takes it (answer 18's put back), so the bowl stays a tool until it is eaten or dropped.
  - **Open tables (same root).** SettingSpots.open writes no point spots, and no Stand or Ledge spot exists, so no tool can be put back at a bar, cart or lounge. b2.md knows only the lounge-booth case.
  - **Why it went unnoticed.** The offline test stubs a Scrap spot by hand (tests/eat_food.luau:684), so it passes.
- Evidence:
  ```
  SettingSpots.luau:173  	for _, kind in { K.Plate, K.Drink, K.Rest, K.Dip } do
  Spots.luau:111  	[K.Bowl] = set({ I.Rice, I.Dish }),
  Spots.luau:115  	[K.Scrap] = set({ I.Piece, I.Side, I.Stem }),
  ToolActs.luau:461  		local spot, refused = spotFor(key, spotId, carried.kind, K.Scrap)
  ```
- Fix direction: Lay a scrap dish with a Scrap spot at each grill table and give each place a Bowl spot (or let the Plate spot take Rice). Have SettingSpots.open write Stand or Ledge area spots for Open surfaces. Otherwise record in DECISIONS that answer 72, the scrap path of answer 28 and the rice put-back are cut, and retire the Scrap act.
- Related: docs/builders/b2.md:30-32 lists Scrap under "What's live"; b2.md:89-90 is the known lounge-booth "spotless tablet place" item; F1-15; F1-46
- Source: handoff from scope 1d
- Triage: Pass 19 traced a further consequence: because only ToolActs.putBack tags an empty (Kit.Food.Tools.EmptyTag, ToolActs.luau:417-427), a player's empties at bars, carts, lounges, the jeongja and the Sky Garden are never tidied by the servers (answers 29 and 81), so a night of bar orders can end in HANDS FULL from the player's own empties; and at a grill table the rice bowl can't go back because the Plate spot doesn't accept Rice (Spots.luau:111).
- Triage: Pass 18: five documents describe the scrap dish as live, so a maintainer would not know it is missing: studio/Workspace.README.lua:6242-6243 (§31), docs/detail-notes/6b/interfaces.md:542 and :721, docs/builders/b2.md:32 ('What's live'), and the headers of ToolActs.luau:19-20, ToolServer.luau:15, ToolIntent.luau:14 and EatFood.luau:31-32. Building the dish or recording the cut should also correct these.

### F1-18  Item 38's "shared things never move onto a table where others are seated" counts place owners, not seated diners
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: Setting.luau:1508-1509 and 980-987 (`anyoneBut`); consumed at FoodMoves.luau:158-187.
- Scenario: Player C sits at table 14 on a KEEP (their place is at table 9), so C isn't one of table 14's owners. A diner seated for less than two passes isn't an owner yet either. Player A, alone at table 12, SWITCHes to table 14: `newOccupied` is false, and table 12's grill pieces, banchan, platters and open orders move in front of C. The same miscount in `oldEmpty` can strip a table where an offer-seated player still sits.
- Evidence: Setting.luau:1508-1509
  ```
  local info = { oldEmpty = not anyoneBut(a, player), newOccupied = anyoneBut(s, player) }
  info.shared = info.oldEmpty and not info.newOccupied
  ```
- Fix direction: Also count `s.seated` occupants other than the mover, on both tables.
- Related: brief 22 item 38.

### F1-19  A same-table SWITCH onto a seat that still has a leftover place moves the player's plate pieces back to the old seat
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: Setting.luau:1541-1546, and the on-plate sweep at 1426-1449.
- Scenario: A leftover place (`left`) survives only while someone sits on its seat, for example the mover on a just-expired diner's seat.
  - `relay(mine, toSeat)` first shifts the mover's pieces onto `toSeat`'s plate.
  - `relay(left, from)` then sweeps every Piece within a plate radius of `left`'s plate. That is the same spot, so the mover's pieces are shifted back to `from` and seated there.
- Evidence: Setting.luau:1541-1546
  ```
  if mine then
  	relay(s, key :: string, mine, toSeat)
  end
  if left then
  	relay(s, key :: string, left, from)
  end
  ```
- Fix direction: Collect both plates' pieces before moving either.
- Related: F1-01.

### F1-20  A piece taken off the grill onto a seat with no plate disappears without a warning, and its entry names the taker's seat rather than their place's
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: FoodGrill.luau:203-221 (`onPlate`), 256-264 (`take`), 328-331 (`npcGrill` picks a random occupied seat).
- Scenario: The seat has no plate in three cases: an NPC Take lands on an unsettled diner's seat, on an offer or KEEP player's seat, or on B's seat from F1-05; or a player uses the Grill remote's take. `Grill.take` has already removed the piece and its slab, and `onPlate` returns silently, so the meat is gone. When a plate is found, the entry is seated to the taker's seat, not the plate's place seat, so `FoodMoves.placeEnded` misses it or removes it with another diner's place.
- Evidence: FoodGrill.luau:203-207
  ```
  local function onPlate(key: string, piece: Piece, seat: Inst?)
  	local plate = seat and Setting.plateOf(key, seat)
  	local pivot = plate and plate:GetAttribute(A.Pivot)
  	if typeof(pivot) ~= "CFrame" then
  		return
  ```
- Fix direction: Check for a plate before the take, or adopt the piece back onto the grill and warn once. Seat the entry to the plate entry's own Seat.
- Related: F1-05, F1-21.

### F1-21  The old Grill remote is still served: any seated diner can place, flip or take any piece without the hand's reach, carry or CHEF rules
- Severity: Low
- Angle: Trust and security
- Confidence: Confirmed
- Where: FoodGrill.luau:270-289 and 224-264; wired at Food.server.luau:172.
- Scenario: The hand (EatHand: reach, `mayHold`, tools, CHEF) owns grill acts, and FoodClient sends the Grill remote only while the hand is off, which never happens at a seated grill table. The server still accepts `("take", key, id)` from anyone seated at `key`, gapped only by `Gaps.grill`. An exploiting client can sweep every piece at its table onto its plate from the far end. Through this path `act.take` skips CHEF, and `act.flip` passes no actor.
- Evidence: FoodGrill.luau:281-285
  ```
  local seatKey, seat = world.seatOf(player)
  if seatKey ~= key then
  	return
  end
  local ok, err = pcall(acts[action], key, arg, seat)
  ```
- Fix direction: Retire the handler, or send it through the hand's checks and FoodGrillHand.
- Related: F1-06, F1-20.
- Triage: Also (from F2-07's handoff): the server's Grill take checks neither Grill.pickable/needsCut nor doneness, so a client firing Grill('take', key, stripId) lifts an uncut strip or a raw piece and bypasses the scissors rule the hand enforces.

### F1-22  The SWITCH remote has no per-player limiter, refuses silently, and doesn't check the offer its header promises
- Severity: Low
- Angle: Trust and security
- Confidence: Confirmed
- Where: Setting.luau:1559-1577, 1519-1555, 1476-1482; header 82-83.
- Scenario: The handler has no limiter (rules.md "Remotes trust nothing"). Every refusal returns false with no warning and no answer to the client, so the player presses SWITCH and nothing happens. The header says a move across tables happens "where they hold an offer", but `moveAcross` never reads `offers`, so a client can move on its first pass on the seat. Impact is small because the player must sit on `toSeat`.
- Evidence: Setting.luau:1572-1575
  ```
  (remote :: RemoteEvent).OnServerEvent:Connect(function(player, action, seat)
  	if action == switchAction and typeof(seat) == "Instance" and seat:IsA("Seat") then
  		Setting.move(player, seat)
  	end
  end)
  ```
- Fix direction: Add the shared limiter, require a matching offer, and answer refusals.
- Related: F1-26.

### F1-23  The "strict" modules type their Instances and deps as `any`, and four pure modules aren't strict at all
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - `type Inst = any`: Tables.luau:107, FoodSittings.luau:30, FoodMoves.luau:35, FoodGrill.luau:59-60, FoodGrillHand.luau:36-37, SettingSpots.luau:35-36, FoodLay.luau:112.
  - `m: any` deps: FoodSittings:52, FoodMoves:46, FoodGrill:89, FoodGrillHand:53, FoodLay:136; also Tables.luau:129.
  - No `--!strict`: PlaceRules, SettingLayout, SettingPieces (and Setting, F1-07).
- Scenario: These files pass the gate as strict with 0 `:: any`, yet luau-lsp checks nothing across the food server's module boundaries. rules.md "Types" forbids this: "no `:: any` on ... a deps table". The comments' reason, that offline luau-analyze has no Roblox types, is obsolete now that the gate runs luau-lsp with Roblox definitions. The three pure, tested modules could be strict at no cost.
- Evidence: FoodGrill.luau:57-60
  ```
  -- Instances, Vector3s and Grill records, typed as any so the offline luau-analyze, which has no Roblox type
  -- definitions, reports only real problems
  type Inst = any
  type Piece = any
  ```
- Fix direction: Type deps with the P5 `typeof(require(...))` aliases, type Instances properly, and add `--!strict` to the pure modules.
- Related: F1-07.

### F1-24  `Setting.seat` defaults to `os.clock()` while all its holds and the Dine `AwaySince` run on server time; `Setting.preview` mixes the two clocks
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: Setting.luau:1171 and 1580-1591. The runtime passes `workspace:GetServerTimeNow()` (FoodSittings.luau:148/153; FoodWorld.luau:137-138).
- Scenario: Running the checks tool `Setting.preview` on a live table stamps present diners' `lastAt` with os.clock. At the next real pass, any of them who has stood up looks about 1.7e9 s away and loses their place at once. Their AwaySince is published wrong, so the away ring reads as expired.
- Evidence: Setting.luau:1171
  ```
  local t = now or os.clock()
  ```
- Fix direction: Make `now` required, or default it to `GetServerTimeNow`.

### F1-25  No offline test reaches the place glue where this scope's bugs are
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: tests/setting.luau:236-254 (the SWITCH tests drive only `Setting.show`); tests/places.luau (no held-seat claim case); tests/food_sittings.luau (only the chunk helpers); no tests for FoodGrillHand's CHEF counting or for FoodMoves.
- Scenario: `move`, `moveAcross`, `relay`, the claim, offer and vacate pass, FoodSittings' sat/held/grace machine and the CHEF notes all have no seam. F1-01, -02, -03 and -06 pass every suite. The SWITCH tests' names claim moves but check only hide and show.
- Evidence: tests/setting.luau:236-240
  ```
  test("SWITCH within the table: the old seat's empty place comes back, the new seat's hides", function()
  	local t = sixTop()
  	sit(t, { [5] = true })
  	sit(t, { [6] = true })
  	eq(shownCount(t.of[5]), 4, "seat 5 back")
  ```
- Fix direction: With F1-07's split, make the move and claim parts pure and test that spots follow a move, that claims respect held seats, and that a lift and land counts CHEF once.
- Related: F1-01, F1-05, F1-06, F1-19.

### F1-26  Setting's header contract is stale in three places
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: Setting.luau:28-30, 76-81, 82-83.
- Scenario:
  - Lines 28-30 say a player's place ends when they "take a seat at another table". Item 38 replaced that with an offer (code at 1194-1210; README §31 and Kit agree).
  - `placeOf` is listed twice (76-77 and 80-81).
  - `move`'s "where they hold an offer" isn't checked (F1-22).
- Evidence: Setting.luau:28-29
  ```
  -- the server (Setting.leave), take a seat at another table, or have been off this table's seats for
  -- Kit.Food.Place.Hold; an NPC until it takes another table or has been off it for Kit.Food.Table.SittingGrace. A player
  ```
- Fix direction: Rewrite the place paragraph per item 38, drop the duplicate, and state what `move` requires.
- Related: F1-22.

### F1-27  One pcall wraps the whole food loop: a repeating error in any step skips every later step (and every later player) each tick, and is warned once ever
- Severity: Low (reviewer said Medium; changed after verification)
- Angle: Error handling and observability
- Confidence: Confirmed (the coupling is in the code; I found no specific repeating error)
- Where: Food.server.luau:314-335 and 178-187; FoodWire.luau:46-53; FoodMeals.luau:555-561
- Scenario:
  - If `sittings.sittings` or `grill.step` throws on every pass, `meals.step` and `tablets.notes` never run: no meal ends, no MealComplete or MOON, no Orders on the panel, no tablet screens, no Open-table clearing.
  - `report` goes through `sayOnce`, so the error is logged once for the server's life.
  - One player's error inside `meals.step` skips every player after them, every tick.
  - If `newBuilding` fails halfway, it's retried, wiping state each time, every 0.5 s.
  - On leave, only `endMeal` is guarded. An error in `grill.forgetPlayer` skips `notice.forget`, `Setting.equip` and `Setting.leave`.
- Evidence: Food.server.luau:321-325:
  ```
  			local t = world.now()
  			sittings.sittings(t)
  			grill.step(t)
  			tablets.syncPlaceTablets()
  			tablets.notes(meals.step(t))
  ```
- Fix direction: Give each step its own pcall, and each player in `meals.step` too. Rate-limit repeated warnings (for example once a minute with a count) instead of once ever. Guard each leave cleanup separately.
- Related: none
- Verification: OVERSTATED by an independent re-read. sittings.sittings already runs each table in its own xpcall with a per-key warning (FoodSittings.luau:165-172); the coupling is real for grill.step, syncPlaceTablets, meals.step and the leave handler, and report warns once per distinct message, but no trigger is known.

### F1-28  An Open table's clearing job, once posted, wipes the table even after its diner has come back
- Severity: Low (dormant: no Open surface is built, see F1-10)
- Angle: Correctness
- Confidence: Confirmed
- Where: FoodTablets.luau:377-388, 432-439
- Scenario:
  - A diner is more than 4 studs from an Open table for 3 min, and the ClearOpenTable job is posted.
  - They come back, and a fresh tray lands, before the server arrives.
  - `clearStep` resets its record, but the posted job isn't withdrawn.
  - `onJobDone` then removes every loose entry, the new food included, without checking `anyoneNear`.
- Evidence: FoodTablets.luau:378-382:
  ```
  		if type(done) ~= "table" or done.kind ~= kind or type(done.key) ~= "string" or done.spot ~= nil then
  			return
  		end
  		for _, entry in loose(done.key) do
  			TableItems.remove(entry)
  ```
- Fix direction: Re-check `anyoneNear` at JobDone (or clear only entries older than the post), or withdraw the job on reset.
- Related: F1-10

### F1-29  A CHECK whose bill couldn't be posted is never retried and nobody is told; the documented re-press is impossible
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: FoodHooks.luau:135-137, 157-159; MenuPanel.client.luau:560
- Scenario:
  - `FoodBus.bill` returns false when no server covers the table, or when the seat is nil.
  - The header says a re-press asks again. But `checked` is set by the same press, the next pass sends `checked = true`, and the client then ignores CHECK.
  - The bill is never retried, with no warn and no toast. The player sees THANK YOU and no server ever comes.
- Evidence: FoodHooks.luau:157-159:
  ```
  			if not meal.billed then
  				meal.billed = FoodBus.bill ~= nil and seat ~= nil and FoodBus.bill(seat) == true
  			end
  ```
- Fix direction: Retry an unbilled checked record each pass, and warn once when nobody can bring the bill.
- Related: F1-09

### F1-30  Order and check refusals are logged nowhere on the server (why the HEXA drop looked silent)
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: FoodHooks.luau:109-112; MenuServer.luau:231-243, 257-268
- Scenario:
  - Every refusal (BadKey, TooSoon, NotHere, the basket and cap reasons) is only a toast, quiet for 3 s per reason.
  - The rules require a rate-limited warn for any early return that changes what the player sees.
  - So a playtest can't tell the cross-table 2 s TooSoon window from a real loss.
- Evidence: FoodHooks.luau:109-112:
  ```
  		-- a refused order or check: the player sees why (the server's log keeps nothing: a refusal is the rules working)
  		function hooks.onRefused(player: Inst, _kind: string, reason: string)
  			notice.tell(player, reason)
  		end
  ```
- Fix direction: Warn once per (player, reason) per minute with the key, or keep per-reason counters.
- Related: DIRECTOR-HANDOFF HEXA bug 1; brief 23 item 13

### F1-31  FoodMeals keeps references to players who have left: `warned` entries and connections it never stores
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Confirmed (`warned`); Likely (the connections, which depend on Roblox not destroying characters and Players)
- Where: FoodMeals.luau:119, 237-241, 564-569, 573-591
- Scenario:
  - `lost()` sets `warned[player]` for a bite, spill or CHEF note outside a meal (common: a sip after the meal completed).
  - It's cleared only in `closeMeal`, `beginMeal` and `promote`. `endMeal` on leave returns early when there's no meal, so the strongly keyed Player stays for the server's life.
  - `watch`/`joined` connect `GetAttributeChangedSignal` and `CharacterAdded` without storing either, against the rules' connection-lifetime rule.
  - The project doesn't set `PlayerCharacterDestroyBehavior`, so old characters and departed Players stay reachable through those connections.
- Evidence: FoodMeals.luau:564-568:
  ```
  	local function lost(player: Inst, why: string)
  		if not warned[player] then
  			warned[player] = true
  			warn("FoodMeals: " .. why .. " for " .. player.Name .. ": not counted")
  		end
  ```
- Fix direction: Clear `warned` and `moon` in `endMeal`. Put the per-character and per-player connections in a Scope cleaned on CharacterRemoving and PlayerRemoving.
- Related: none (b2.md's weak-table item is a different class)

### F1-32  MOON bite credit goes to the eater's open meal, not to the seating the food came from (brief 37 answer 79)
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: FoodMeals.luau:244-253, 437-444, 573-582; MealMoon.luau:79-87
- Scenario: Answer 79 says bites of food from a seating count toward that seating's meal wherever they're eaten.
  - A player is served at table A, carries the food as a tool with no bite yet, and sits at table B.
  - `beginMeal` calls `endKept` at once, so A's kept meal completes with 0 bites and earns no MealComplete.
  - The bites they then take of A's food go to B's meal. A SipAt change carries no MealKey, so the server can't credit by origin.
  - The header records this as a simplification, but it isn't the answer as written.
- Evidence: FoodMeals.luau:437-440:
  ```
  	local function beginMeal(player: Inst, key: string, t: number): Meal
  		endKept(player)
  		local meal = FoodState.newMeal(key, t)
  		meals[player] = meal
  ```
- Fix direction: Credit tool bites by `ToolAttr.MealKey` (Eat passes it), and don't complete a kept meal while its tools are carried. Or record the narrower rule as the user's answer.
- Related: brief 37 answers 79, 80, 132

### F1-33  An old meal ending closes the MENU the player just opened at their new table
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Confirmed
- Where: FoodMeals.luau:212-214, 474-479; MenuServer.luau:186-190
- Scenario:
  - A player reseats at another table within SittingGrace (5 s), or straight after a CHECK, with nothing open at the old table.
  - They press the new table's MENU prompt at once (HoldDuration 0).
  - On the next pass (up to 0.5 s later), `visitMeal` ends the old meal, and `closeMeal` sends `OpenMenu(nil)`.
  - That closes whatever panel is open and drops its kept basket.
- Evidence: FoodMeals.luau:212-214:
  ```
  		if player.Parent and not keepPanel then
  			MenuServer.showMenu(player, nil)
  		end
  ```
- Fix direction: Send the meal's key with the close, and have the client ignore a close for another table.
- Related: none
- Triage: closeTab's OpenMenu(nil) at FoodMeals.luau:231-233 is a second site of the same race.

### F1-34  FoodState's ownership header is wrong: three modules write the meals and four write the table records
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: FoodState.luau:2-19; FoodHooks.luau:132, 152-153, 158; FoodMoves.luau:153-154, 185, 211-212; FoodTablets.luau:148-177, 230; FoodGrill.luau:97; FoodSittings.luau:143
- Scenario:
  - P6 asks the header to name each field's one writer.
  - FoodState says FoodHooks and FoodMoves only "read" meals, but FoodHooks writes `checked`, `billed`, `sent` and `giftSent`, and FoodMoves rewrites `key`.
  - The table records list no writers at all. F1-09 and F1-29 sit in exactly those unlisted writes.
- Evidence: FoodState.luau:10 `--   State.meals[player]         the player's meal (FoodMeals makes and ends it; FoodHooks and FoodMoves read it)`
- Fix direction: List each field's writer in the header, or route the CHECK and move writes through FoodMeals functions.
- Related: F1-09, F1-29

### F1-35  The food server modules' dependencies are all `any`, so strict mode checks nothing between them; `Inst = any` rests on a stale reason
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: Food.server.luau:82-84, 120-123, 178; FoodHooks.luau:48; FoodMeals.luau:108; FoodTablets.luau:73; FoodTray.luau:59, 117; FoodWorld.luau:29-31, 88; Menu.server.luau:1-4; FoodRules.luau (not strict: known)
- Scenario:
  - `sibling()` returns `any`, and every module takes `m`, `world`, `lay`, `meals` and `tablets` as `any`. Wrong-arity or misspelled calls between modules check clean.
  - The "offline luau-analyze has no Roblox type definitions" reason given for `type Inst = any` predates the gate's luau-lsp with Roblox definitions.
  - Menu.server isn't strict and finds `"MenuServer"` by a literal.
  - FoodRules compares kind, recipe and reason literals ("MeatPlate", "Meat", "StewPot", "MeatSet", "NotSeated", "OwnTable", "BadPlace", "Large", ...).
- Evidence: Food.server.luau:82-84:
  ```
  local function sibling(name: string): any
  	return require(here:WaitForChild(name))
  end
  ```
- Fix direction: Type `m` and `world` as exported records (`World` exists already), require siblings with the string form, use Roblox types, and move FoodRules' names into a names table.
- Related: rules.md "Types", P5; b2.md "FoodRules and SeatServe are not --!strict"

### F1-36  No offline test covers the meal and tab machine, the tablets, or the MENU handlers
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: FoodMeals.luau (visitMeal, visitTab, promote, closeMeal, openAt); FoodTablets.luau; FoodHooks.luau (onCheck, sendGift, onDelivered); MenuServer.luau (handlers)
- Scenario:
  - No test builds FoodMeals or FoodTablets (grep of both tests folders).
  - `food_hooks.luau` tests only `onOrder`'s boolean.
  - FoodFollow.plan is tested, but the glue that applies it isn't. That glue is where bug 1, F1-08, F1-09 and F1-33 sit.
- Evidence: tests/food_hooks.luau:1-2 `-- Offline test of the MENU's order hook (FoodHooks.install's MenuServer.hooks.onOrder, the module` / `-- studio/services/ServerScriptService/DalbitFood/FoodHooks.luau): it returns true only when the kitchen took a ticket,`
- Fix direction: Drive `FoodMeals.new` with stand-ins through sit, stand, move, tab, CHECK and leave sequences. Add onCheck and toKitchen cases.
- Related: F1-08, F1-09, F1-33

### F1-37  The gift target list goes to every seated player whenever any table's seated count changes
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: FoodRules.luau:201-207; FoodMeals.luau:363-381, 427-429
- Scenario:
  - The gift signature holds every target's `seated` count, and that count includes NPC occupants.
  - So each NPC sit or stand anywhere sends up to 60 rows to every seated player, after `grillRows` walks every grill.
  - The panel shows targets only in send mode. H1 fixed the client's redraw, not this traffic.
- Evidence: FoodRules.luau:203-205:
  ```
  	for _, t in targets do
  		table.insert(parts, t.key .. "=" .. t.seated)
  	end
  ```
- Fix direction: Send targets only while the panel is in send mode, or leave the counts out of the signature.
- Related: docs/reviews/2026-11-01-hud-food.md H1

### F1-38  A running pour overwrites the glass's fill from its start snapshot on every tick, erasing concurrent sips and a second pour into the same glass
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Confirmed
- Where: EatDrinks.luau:384-392 (apply), :465-512 (pourBegin takes no claim on the glass)
- Scenario:
  - **Two players pour into one held glass at once (answer 13).** Each pour writes its own absolute fill every tick, so the level flickers between them. Both bottles drain as if each poured alone, and each pour judges its own spill.
  - **The holder sips during a pour.** The next tick (0.1 s later) writes the fill back up. Every sip still goes to Tipsy, so the same liquid counts again and again.
- Evidence: EatDrinks.luau:385-387 `local s = PourRules.at(r.pour, now, P)` / `world.setFill(r.glass, s.glassFill)` / `world.setFill(r.bottle, s.bottleFill)`
- Fix direction: Allow one running pour per glass, and refuse sips during it. Alternatively, restart the pour model whenever another writer changes the fill.
- Related: none

### F1-39  A mixed pour keeps whatever the glass held first: soju poured into a part-full water cup counts as water, and water topping a soju glass counts as full-strength soju
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: PourRules.luau:183-195 (mix); EatDrinks.luau:259-272 (a glass labelled Water is treated as water)
- Scenario:
  - Soju poured into a half-full water cup: `PourRules.mix("Water", 0.5, "Soju")` returns "Water". The full cup fires no Drink event, and a sip may even trigger the chaser relief.
  - Water topping half a shot of soju: the glass is labelled Soju and counts as one full serving.
  - Answer 93 talks about "any matching pour", but any pour is accepted.
- Evidence: PourRules.luau:184-194 `if glassItem == nil or glassFill <= 0 then return bottleItem end` … `return glassItem`
- Fix direction: Refuse a pour that doesn't match what a non-empty glass holds (somaek aside), or track the alcoholic share of the glass.
- Related: F1-38

### F1-40  Building a held model fails silently: the recipe's pcall swallows its error and a missing hand part returns nil
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: EatHeldModel.luau:184-194 (copyOf), :197-205 (hold), :411-415 (holdFood); EatHold.luau:296-299; EatHand.luau:242-244
- Scenario: When a recipe's `full` throws, the pick answers Gone or noHand and nothing reaches the output; in the grill case it also strands the piece (F1-11). This breaks the "no silent failures" rule. portionPiece and gripModel in the same file already warn once.
- Evidence: EatHeldModel.luau:189-192 `local ok, built = pcall(def.full, nil, TableItems.read(entry), entry)` / `if not ok or typeof(built) ~= "Instance" then return nil, nil, nil end`
- Fix direction: Warn once per recipe with the pcall's error, and once per character for a missing grip part.
- Related: F1-11

### F1-41  Eat's API and headers describe callers that no longer exist (NPC eat, feed and pour, onTablet), and acts that brief 37 removed are still implemented
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: Eat.luau:24-25, :40-45, :55-57 (header), :679-686 (onTablet), :693-800 (wrappers); EatFood.luau:17 (feed), :596-645 (spoon); EatDrinks.luau:13-14 (instant pour "the NPC routine")
- Scenario: The header says "the NPC routine still calls Eat.eat and Eat.feed", but a repo grep finds no outside caller of most of the API.
  - No callers: eat, feed, bite, sip, pour, pourBegin, pourEnd, swig, douse, stewWater, spoon, dip, wrap, stand, restore, scrapped, handPlace, handReturn, handCut, utensilOf, heldOf, onAct, jobDone, onTablet.
  - The NPC side calls only pick (SeatServe), drop (LifeLinks, Celeb, Bars) and toast (Emotes).
  - Nothing registers `Eat.onTablet`, and no client fires `Remotes.Tablet`, so HandServer's Tablet remote is dead. interfaces.md C2 says FoodTablets registers it.
  - Feeding (removed by answer 7) and the spoon act stay as live, tested code that only exploit paths reach (F1-04).
- Evidence: Eat.luau:54-55 `-- gone (answers 7, 8): Eat.HAND has no Eat or Feed row … and the NPC routine still calls Eat.eat and Eat.feed.`
- Fix direction: Retire the unused acts and wrappers, or name their real callers; fix the header and interfaces.md C2/C8.
- Related: F1-04, F1-13
- Triage: Its onTablet point is counted under F1-10 (the dead Tablet remote); the rest of the dead-API content stays here.

### F1-42  The food and drink paths duplicate plumbing that has already drifted: up to three rate limiters per hand act, two legacy-kind mappers, three copies of the folder helpers and three module-name tables
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - EatHand.luau:116-123 vs ToolHold.luau:107-109 (legacy kinds)
  - EatFood.luau:819-827, EatHold.luau:164 and HandServer.luau:121/:323 (limiters)
  - EatWorld.luau:34-60, EatFoodWorld.luau:29-38, EatHandWorld.luau:94-108 (root, folder and roots helpers)
  - EatFood.luau:188-194, EatNames.luau:103-126, PourRules.luau:77-83 (module-name tables)
  - EatNames.luau:52 and :55 (RECIPE.LettuceLeaf equals RECIPE.Leaf)
- Scenario:
  - **Legacy kinds:** EatHand maps a Bottle or Water bottle to "Bottle", while ToolHold maps every drink to "Glass". Any path that ever makes a bottle a tool would be checked as a glass.
  - **Rate limiting:** each hand act is limited first by HandServer (per player, os.clock), then by EatFood's limiter or ctx.limiter (per character, server time) with the same gap. A request at the edge can pass one and fail the next. Kit names each gap twice (Kit.luau:11174-11178).
  - **HeldKind:** the attribute takes two vocabularies, legacy Food/Glass/Bottle and Hand.ITEM, depending on which path wrote it.
- Evidence: EatHand.luau:116-120 `local function legacy(kind)` / `if kind == I.Glass or kind == I.Cup then return HELD.Glass` / `elseif kind == I.Bottle or kind == I.Water then return HELD.Bottle`. ToolHold.luau:108 `return if isDrink(kind) then HELD.Glass else HELD.Food`
- Fix direction:
  - Keep one legacy-kind function.
  - Rate-limit once, at the remote; keep Eat's limiter for NPC calls only.
  - Share one world helper for the folder lookups.
  - Keep one names table for the module names.
- Related: b2.md B0 note "EatNames repeats Interact's act and held-kind names" (known, not re-reported)

### F1-43  The Eat family's tests encode three of these defects and miss several risky paths
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: tests/drinks.luau:220-223 and :355; tests/eat_food.luau:607-621; tests/hand_acts.luau (nothing on stand or forget with a grill piece); nothing drives the Act handler
- Scenario:
  - F1-03 passes because the test uses string job ids both ways.
  - The stand test asserts the old rule (F1-14) with a glass, never a bottle.
  - F1-11's stand, forget and failed-mint paths have no case.
  - The swig test is soju only (F1-12).
  - The Act handler (F1-04) has no test seam.
- Evidence: tests/drinks.luau:222 `local id = "job" .. w.nextJob`; tests/eat_food.luau:607 `test("stand: held food goes back; a held drink stays in the hand", …`
- Fix direction: Make the test postJob return numbers, and add cases for a bottle on stand, a grill strip on stand and forget, a beer swig, and a legacy pick followed by a hand pick.
- Related: F1-03, F1-04, F1-11, F1-12, F1-14

### F1-44  Fold lays the piece on the plate before the wrap is checked, and a refused wrap destroys the tool
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolActs.luau:481-500
- Scenario: A player holds a cooked-piece tool and clicks a lettuce leaf on their plate. Fold puts the tool away, lays the piece on the leaf's Plate spot without the room check `spotFor` applies, and removes the carried record. Only then does it call `food.wrap`. Wrap can still refuse: the leaf is held or hidden by a tablemate, EatFood's own Wrap rate gap after a recent hand wrap, or no hand part. On a refusal the Tool is destroyed and the piece is left on the plate, so the tool leaves the hotbar with no feedback. A Plate spot can also go past its capacity of 6 this way.
- Evidence: `ToolActs.luau:487-497`
  ```
  		if not world.lay(carried.entry, key, world.landing(spot, nil), spotId) then
  ...
  		store.remove(carried.owner, carried)
  		local ok, refused = deps.food.wrap(char, leaf)
  		if not ok then
  ```
- Fix direction: Check the wrap's facts (FoodActRules.checkWrap, the rate, the room) before laying the piece. On a refusal, re-carry the piece into its Tool rather than dropping the Tool.
- Related: none

### F1-45  A food tool put away by a dance survives a respawn as "stowed" and pops out at a later stow's end
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolActs.luau:600-616 (ToolStore.luau:59, 122-124)
- Scenario: A player dances with a piece tool out, so StowFood is set and `setStowed(owner, A)`. They die or reset mid-dance. The new character never clears StowFood, so `stowedOf[owner]` still names A, whose Tool `reissue` has replaced. Later they start an emote with nothing out: the `on` branch stores nothing and leaves the stale record. When the emote ends, the `off` branch equips A, a food tool the player never had out.
- Evidence: `ToolActs.luau:601-609`
  ```
  			local carried = hold.out(char)
  			if carried ~= nil and ToolRules.stows(carried.kind, true) then
  ...
  		local stowed = store.stowed(owner)
  		store.setStowed(owner, nil)
  ```
- Fix direction: Clear the stowed record on reissue (a new character). Also overwrite it, with nil when nothing is stowed, on every StowFood set.
- Related: none

### F1-46  The tower's coupe can never be put back, so an emptied coupe stays a tool until dropped, and a spilled one lies full-looking
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolActs.luau:413-416; ToolDrop.luau:146-150
- Scenario: A player takes a champagne coupe from the tower (Eat.give with a `build`) and drinks it empty.
  - **Put back is refused.** Every put back answers Spot. No bottle refills champagne, so answer 23's "until it's refilled, put back on a table or dropped" leaves dropping as the only way out. The empty coupe uses one of the 10 slots until then, and servers never tidy it (answers 29 and 81 need a laid, tagged empty).
  - **A spilled coupe looks full.** A full coupe dropped (spills) is rebuilt by `build()`, which ignores the entry's Fill of 0. It lies looking full, but whoever takes it gets an empty tool.
- Evidence: `ToolActs.luau:413-416`
  ```
  		if carried.build ~= nil then
  			warnOnce("build" .. carried.kind, "a " .. carried.kind .. " with its own look has no table model to lay")
  			return false, R.Spot
  		end
  ```
- Fix direction: Give the coupe a recipe that FoodRecipes can lay (or lay it as a SojuGlass-class entry with a coupe look). Pass the fill to `build` when rebuilding a spilled drop.
- Related: none

### F1-47  PourEnd has no rate gap, and invalid acts are answered before the limiter, so both remotes can be flooded
- Severity: Low
- Angle: Trust and security
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/HandServer.luau:318-326; ToolServer.luau:273-279; studio/build/Kit.luau:11102
- Scenario: An exploit client spams `Hand(seq, "PourEnd")`. With a gap of 0, `Interact.limiter` always allows it (`now - at < 0` is never true), and each message runs the api call and a `HandResult:FireClient`. Separately, any message whose act is not a row (Remotes.Hand) or not a ToolNames.ACT (Remotes.Tools) is answered Gone with a FireClient before any limiter runs. Each message is cheap, but nothing bounds the rate, against the project rule "rate-limits per player".
- Evidence: `HandServer.luau:319-325`
  ```
  	if char == nil or row == nil then
  		answer(player, seq, false, R.Gone)
  		return
  	end
  	if not limiter.allow(player, act, os.clock()) then
  ```
- Fix direction: Give PourEnd a small non-zero gap. Drop unknown acts silently, or answer them under one shared per-player gap.
- Related: none

### F1-48  The food system's main trust surface has no offline test of its decoding and access
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/HandServer.luau:233-294 (decode, pourTarget), 131-215 (access, pickAccess, standAccess, mayAct), 436-447 (presence); HandPresence.luau (all); tests/hand_acts.luau:732-747 (the only HandServer test)
- Scenario: The only HandServer test covers `entryArg`. Nothing offline checks the argument shapes, the Held-diner target, the on-foot Place reach, the Pick-versus-access split, PourBegin keying by the diner's seat, or HandPresence's counting. ToolServer.dispatch, the Tools remote's checks and the gap F1-16 describes, is also only reached through ToolActs stand-ins. A regression in who may act on a table would ship unnoticed.
- Evidence: `hand_acts.luau:732-734`
  ```
  	"Wrap takes an entry: HandServer.entryArg finds it, and refuses a held glass, a bad name or a gone one Gone",
  ...
  		local HandServer = require("../HandServer")
  ```
- Fix direction: Split decode, mayAct and the presence decision into pure functions over passed-in lookups, as entryArg already is. Test each act's refusals: wrong table, standing out of reach, a Held target not seated, a bad shape.
- Related: F1-16

### F1-49  HandServer's dependencies are untyped, and its argument helpers are copied (and already drifted) in ToolServer
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/HandServer.luau:52, 67-71, 86-88, 99, 110-118; ToolServer.luau:81-94, 113-122, 118; ToolWorld.luau:373
- Scenario:
  - **Untyped dependencies.** HandServer types its whole API and deps as `any` (`type Inst = any`, `api: any`, `m: any`, `callOptional(fn: any)`). Strict mode therefore checks nothing across the hand's module boundary, against the "Types" rule and P5. ToolServer, by contrast, types its deps properly.
  - **Copied helpers.** `MAX_NAME`, `validName`, `finite` and the remote maker are duplicated between the two modules. They have already drifted: ToolServer checks that a found remote is a RemoteEvent, while HandServer uses any child of that name.
  - **Literal class names.** These are used beside the module's own constant tables, e.g. `Instance.new("Tool")` while ToolWorld's `ROBLOX.Tool` exists, and `Instance.new("RemoteEvent")` while ToolServer's `ROBLOX.RemoteEvent` exists.
- Evidence: `HandServer.luau:99`
  ```
  function HandServer.connect(remotes: Inst, api: any, m: any): Server
  ```
- Fix direction: Type HandServer's `m` and `api` as ToolServer types its deps. Move the argument checks and the idempotent remote maker into one shared helper both servers use.
- Related: none

### F1-50  A refused pick has already put the player's tool away
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/Eat.luau:288-296 (api.handPick); EatHand.luau:197-235 (the refusals that can come after: Missed/Taken, Reach, Spot, mayHold); ToolHold.luau:155-166 (putAway stows and unequips)
- Scenario: A seated player with a soju glass tool out clicks a bottle (answer 61: picking a bottle puts any tool away). A tablemate grabbed that bottle a moment earlier, or it lies beyond Reach. `tools.putAway(char)` runs first and unequips the glass, then `h.handPick` refuses. The player is left empty-handed and has to equip the glass again from the hotbar. Answer 61 puts a tool away for a pick, not for a refused one.
- Evidence: Eat.luau:288-291
  ```
  		api.handPick = function(char: EatHold.Diner, key: string, id: string, pieceId: string?): (boolean, string?)
  			tools.heal(char)
  			tools.putAway(char)
  			local ok, why = h.handPick(char, key, id, pieceId)
  ```
- Fix direction: Put the tool away only once the pick will succeed: check first, or re-equip the stowed tool when handPick refuses.
- Related: brief 37 answer 61; F2-02
- Source: handoff from scope 2a

### F1-51  SeatServe hands the first glass to whoever sits on the seat at delivery time, not the person who ordered
- Severity: Low
- Angle: Correctness
- Confidence: Likely. The caller, Bars.server.luau:315-366, passes the seat and no owner.
- Where: SeatServe.luau:312-323 and 215-234.
- Scenario: Player A orders at a lounger (no top) and stands up. Player B (or an NPC) sits there before the tray lands. The glass becomes a carried Tool in B's hand through `Eat.handPick` and takes one of B's slots (B may see HANDS FULL). Otherwise it would lie beside the seat.
- Evidence: SeatServe.luau:312-322
  ```
  local occupant = seat.Occupant and seat.Occupant.Parent
  ...
  if hand and i == 1 and occupant then
  	handed = if handOver(occupant, key, entry) then entry else nil
  ```
- Fix direction: Pass the tray owner to `lay`, and hand over only to them.
- Related: DIRECTOR-HANDOFF "Loungers lay food on the floor", which b2 fixed in 16964147; this is a different defect.

### F1-52  Every 0.5 s tick rewrites mostly unchanged attributes on every grill, every slab and every dining player's Dine folder, and rescans every tablet place
- Severity: Low
- Angle: Efficiency
- Confidence: Likely. Whether an unchanged SetAttribute replicates is engine behaviour; the CPU work is certain.
- Where: FoodGrillHand.luau:139-158; FoodGrill.luau:129-133 and 180-191; Setting.luau:1249 (`publishAll` every pass) and 991-1105; Tables.luau:641-679.
- Scenario:
  - Grills: about 60 grills × 8 attributes, plus 17 per piece, rewritten every Tick, empty grills included. The values change only on events.
  - Dine: each dining player's folder is rewritten every pass, including the Held attribute on every seat entry and two number-plate sweeps. At the counter, every counter seat is re-sorted on each publish.
  - Places: `syncPlaces` rebuilds the place registry every pass.
- Evidence: FoodGrillHand.luau:148-150
  ```
  encode(key, rec, t)
  for _, piece in rec.pieces do
  	mirrors.mirrorUpdate(key, piece)
  ```
- Fix direction: Encode on change (a dirty flag, or the last encoded values), publish only changed attributes, and drive `syncPlaces` from tag and attribute signals.

### F1-53  Every entry moved between tables keeps stale `Spot` and `Seat` attributes, and the move skips TableItems.rehome
- Severity: Low
- Angle: Design
- Confidence: Likely
- Where: FoodLay.luau:199-210 (`relayEntry`; evidence at 208-209); Setting.luau:1402-1403 and 1446.
- Scenario: Item 38's moves rewrite `Pivot` and set `Parent` directly. Each entry keeps its `Spots.ATTR.Spot` and its Seat ref from the old table. A table-wide spot id such as `Lettuce` then counts that entry toward the new table's Lettuce spot (`Spots.count`), though the entry lies elsewhere. The move also bypasses `TableItems.rehome`, the folders' owner, which handles name clashes and refuses Settings entries.
- Evidence: FoodLay.luau:208-209
  ```
  TableItems.set(entry, { [A.Pivot] = TableItems.pivot(x, y, z, yaw) })
  entry.Parent = world.tableFolder(toKey)
  ```
- Fix direction: Move through `rehome`, clear `Spot` (`TableItems.NONE`), and fix or clear the Seat ref.
- Related: F1-01.
- Triage: Line numbers corrected by the triage (FoodLay.luau has 238 lines).

### F1-54  An error after admit leaves the order unanswered: the basket vanishes with no toast
- Severity: Low
- Angle: Error handling and observability
- Confidence: Likely (I found no specific throwing input)
- Where: MenuServer.luau:257-271
- Scenario:
  - These calls run with no pcall: `rules.basket` (it asserts on a malformed `openOf`), `hooks.openOf` (`FoodMeals.openAt`), and `hooks.onOrder` (`FoodRules.classes` asserts; `FoodBus.order` runs Life's code).
  - If any of them throws, `answer` never runs, so the client's sent basket stays unanswered in MenuBasket.
  - The player's items disappear, the one case the L2 fix doesn't cover.
- Evidence: MenuServer.luau:264-268:
  ```
  	local clean, bad = rules.basket(basket, hooks.placeOf(key), attributesOf(player), hooks.openOf(player, key))
  	if clean == nil then
  		refuse(player, KIND.Order, bad or REASON.Empty)
  		answer(player, seq, false)
  		return
  ```
- Fix direction: Wrap everything after `admit` in a pcall that warns and answers false.
- Related: docs/reviews/2026-11-01-hud-food.md L2 (fixed for refusals)
- Also reported separately by scope 2b (as its own Low finding) "An order the server never answers is lost without a word" — merged here as the same defect (the same defect: a server throw after admit leaves an order unanswered and the basket vanishes; F1-54's client-side deadline is a second fix site and MenuRules.luau:135's assert the concrete throw). Its sites: MenuPanel.client.luau:547-554; MenuBasket.luau:127-132; studio/services/ServerScriptService/DalbitFood/MenuServer.luau:257-271

### F1-55  The drinks' per-glass state lives in weak tables keyed by table entries that nothing else holds, so a glass put back on the table can lose its mixed flag and pour count
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Likely (depends on Roblox collecting an entry's Luau wrapper while the entry still exists)
- Where: EatDrinks.luau:175-183; EatFood.luau:869-871 (`potPosted`)
- Scenario: Once a glass is back on the table, nothing in Luau holds its entry (TableItems keeps no cache).
  - If the garbage collector drops the key, a watered beer glass of soju is measured as straight: 5 shots instead of 1 serving.
  - The drink id restarts at `ref(at, "0")`, colliding with an earlier fill's id, which Tipsy uses to keep the quick factor.
  - b2's known item says these weak tables are "low risk while closures hold the characters", but these keys are entries, not characters.
- Evidence: EatDrinks.luau:175-181 `local pours: { [Entry]: number } = {}` / `local mixed: { [Entry]: boolean } = {}` / `setmetatable(pours, WEAK)` / `setmetatable(mixed, WEAK)`
- Fix direction: Keep the pour count and the mixed flag as attributes on the entry, as the grip offset already moved to GripAttribute.
- Related: docs/builders/b2.md open item "Weak-keyed Instance tables remain … (EatDrinks, EatFood …)"

### F1-56  The stew beat rewrites every pot's four Stew attributes every Food tick even when nothing changed
- Severity: Low
- Angle: Efficiency
- Confidence: Likely (the CPU cost is certain; whether unchanged writes replicate depends on the engine)
- Where: EatFood.luau:250-254 (potCheck), :636-642 (stewStep); Food.server.luau:256-261 runs it every 0.5 s
- Scenario: The stew model is analytic, so these values change only on a spoonful or a splash.
  - Each pass still writes level, at, on and scorched.
  - Each pass raises ClearPot again, because `clearRaised` isn't stored on the pot. Repeat posts are stopped only by the weak `potPosted` table (F1-55).
  - Where no server covers the table, the post fails, and postJob is retried every tick.
- Evidence: EatFood.luau:252-254 `local events = d.Stew.step(p, now, d.stew)` / `world.setAttrs(pot, d.Stew.encode(p))` / `local due = #events > 0 or …`
- Fix direction: Write only when the state changed, and keep whether ClearPot was posted on the pot.
- Related: F1-55

### F1-57  When a Tool can't be made, the item is lost or left counted with no Tool, and the side effects stay
- Severity: Low
- Angle: Error handling and observability
- Confidence: Likely (the triggers depend on Roblox Backpack timing or a build error; the outcomes are traced)
- Where: studio/services/ServerScriptService/DalbitFood/ToolServer.luau:307-313; ToolActs.luau:254-258, 564-566, 627-633; CarriedItems.luau:119-120; ToolDrop.luau:175-178
- Scenario: Several paths fail badly when a Tool can't be made:
  - **No Backpack within ReissueWait after a respawn.** ToolServer warns and returns, and every carried record stays in ToolStore without a Tool. They count toward HANDS FULL at 10 but are invisible. Nothing remakes them: `healTool` needs a tool record in hand, and no Tool exists to equip.
  - **`makeTool` fails in `carry`.** The entry is consumed. If it came from a live setting (the place glass or rice bowl), CarriedItems has set the setting's own entry Held, so it stays hidden for the rest of the sitting.
  - **`take` fails after `world.carry` moved the entry.** ToolDrop keeps the loose model and its prompt, but the entry has been consumed, so every later TAKE is refused Gone until the 2-minute tidy.
- Evidence: `ToolServer.luau:308-312`
  ```
  			local backpack = player:WaitForChild(ROBLOX.Backpack, T.ReissueWait)
  			if backpack == nil then
  				warn("ToolServer: " .. player.Name .. " has no Backpack: the carried items get no Tools")
  				return
  ```
- Fix direction: Retry reissue on the next Backpack ChildAdded (or Player.ChildAdded). On a carry failure, un-hide a setting original and put a taken entry back into the dropped folder, so state stays consistent.
- Related: docs/builders/b2.md open item "A carried item that's stowed (not out) whose Tool is destroyed outside a respawn counts toward Max until the next reissue" (a different trigger, the same class)

### F1-58  HandPresence walks every table folder of both roots four times a second for each player on foot
- Severity: Low
- Angle: Efficiency
- Confidence: Likely (the cost depends on the live table count)
- Where: studio/services/ServerScriptService/DalbitFood/HandServer.luau:451-462; HandPresence.luau:82-103
- Scenario: Every 0.25 s (PresenceTick), each standing player with an empty hand triggers a scan. It goes over `Tables/*` and `Settings/*`: a FindFirstChild on the Spots folder and an extent check per table, and a GetChildren of every entry in any table with no extent or within reach. The scan stops at the first item found. A crowd far from any table is the worst case, since nothing is found and every folder is checked. That is O(players × tables) of allocations and lookups at 4 Hz. HandOn also turns on near entries that aren't pickable (a spill), because countIn counts any un-held entry with a Pivot.
- Evidence: `HandPresence.luau:82-88`
  ```
  	for _, rootName in cfg.Roots do
  		local tables = root:FindFirstChild(rootName)
  		if tables ~= nil then
  			for _, folder in tables:GetChildren() do
  				local key = folder.Name
  ```
- Fix direction: Keep a per-floor or spatial index of table extents, built once and updated on table add or remove, and test only the tables near the root. Or slow the tick for players far from every extent.
- Related: none

### F1-59  The hold pose is loaded as a new Animation and track on the server at every equip
- Severity: Low
- Angle: Efficiency
- Confidence: Likely (depends on how long the Animator keeps stopped, unreferenced tracks)
- Where: studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:176-190
- Scenario: Each hotbar switch or put-away, followed by a re-equip, runs `Instance.new("Animation")` and `animator:LoadAnimation` on the player's Animator, then plays the loop. The track is never kept, and the header deliberately avoids a table keyed by the character. A player flicking between tools loads a fresh track each time. The Animator caps loaded tracks (256), and REVIEW_INSTRUCTIONS flags "animation tracks loaded repeatedly".
- Evidence: `ToolWorld.luau:181-183`
  ```
  		local animation = Instance.new("Animation")
  		animation.AnimationId = id
  		local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
  ```
- Fix direction: Keep one Animation per id (module level, two ids) and reuse a stopped hold track found on the Animator with the same id. The existing `stopPoses` scan already finds it.
- Related: none

### F1-60  Brief 37 answer 103 isn't built: a player's own order beyond Kit.Food.Eat.Reach can't be picked
- Severity: Low
- Angle: Spec
- Confidence: Likely. That nothing implements answer 103 is confirmed; how often an order lands more than 12 studs away depends on table size and layout.
- Where:
  - studio/services/ServerScriptService/DalbitFood/EatHand.luau:216-219: handPick's reach check, the same for every entry.
  - studio/services/ReplicatedStorage/DalbitFood/HandScene.luau:38: the client lists only entries within the same Reach.
  - HandRules.luau:177-179.
  - Kit.Food.Eat.Reach = Plan.TABLE_DEPTH * 2, which is 12 studs.
  - Setting.luau:1656-1680: an order lands at the free spot nearest the grill, or on a ring past the rim when the layout is full.
- Scenario: Answer 103 says "what the player ordered can be picked from their seat however far it was laid; other items use today's reach". As built, every pick past 12 studs from the root is refused with Reach, the orderer's own included, and the client doesn't even list such entries. This bites on a full table that falls back to the ring, or on a key that spans several booths (EatHand's own comment names Eclipse_1). The orderer has to stand up to reach their order. No code cites answer 103, and none treats the orderer differently.
- Evidence: EatHand.luau:216-218
  ```
  		-- the entry within the diner's reach: one key can span a zone's booths (Eclipse_1), so access alone is not enough
  		if not HandRules.reaches(ctx.world.distance(char, entry), ctx.cfg.Reach) then
  			return false, R.Reach
  ```
- Fix direction: Mark each laid order entry with its orderer. On both sides, skip the reach test when the picker is that orderer seated at that key. Otherwise record in DECISIONS that answer 103 is dropped.
- Related: brief 37 answer 103; F2-05
- Source: handoff from scope 1d

### F1-61  A leaving player's tickets at other keys are never dropped: the kitchen still cooks them and a server serves an empty seat
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Likely. The drops are confirmed; the delivery was traced as far as FoodBus.Delivered, not through the lay.
- Where:
  - studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:207-210 (closeMeal) and 229-231 (closeTab).
  - Food.server.luau:178-187: PlayerRemoving calls endMeal.
  - FoodMoves.luau:53-55 and 208-221: followFromTablet moves the meal to toKey, and the player's food tickets stay at the tablet place.
  - studio/npc/Kitchen.luau:98-100 and 555-568: drop's key filter. Kitchen.luau:160-167: openOrders counts per key.
  - studio/npc/LifeFood.luau:250-268: deliver doesn't check that the owner is still in the game.
- Scenario: A player at a bar (a tablet place) orders tteokbokki, then sits at a grill table. followFromTablet re-keys their meal to the grill and leaves the food ticket at the bar ("what stayed"). Then they leave the game. endMeal drops tickets only at the meal's key and the tab's key, so the bar ticket survives:
  - the kitchen still cooks it, and a server carries it to the empty bar seat;
  - until it is served, it can count against that bar key's OpenOrders cap, which every diner there shares.

  Kitchen.drop has a keyless form that NPC parties use (LifeParties.luau:263), but nothing calls it for a player.
- Evidence: FoodMeals.luau:207-210
  ```
  		if FoodBus.kitchen then
  			-- only the meal's table's: food orders left at another table by a move of their place are that table's
  			-- (item 38)
  			Kitchen.drop(FoodBus.kitchen, player, meal.key)
  ```
- Fix direction: On PlayerRemoving, also drop the player's tickets at keys where nobody they shared with is still seated. At the least, drop all of them (`Kitchen.drop(k, player)`) when the place they moved from is a tablet place.
- Related: F4-03; F1-31
- Source: handoff from scope 4c

### F1-62  Held copies are re-welded by the server on a client-owned character every pour tick and every bite
- Severity: Low
- Angle: Brittleness
- Confidence: Speculative (depends on how a server-made WeldConstraint picks up its offset on a client-simulated assembly)
- Where: EatHeldModel.luau:112-137 (setFill), :255-268 (scaleAbout), :197-215 (hold)
- Scenario: While a player pours, the server destroys the liquid's weld every 0.1 s, moves the liquid relative to its own lagged view of the hand, and welds it again. The client simulates that character, so a weld made against a stale hand position can leave the liquid, or after a bite the morsel, visibly off the glass or utensil. Making and destroying welds 10 times a second is also churn.
- Evidence: EatHeldModel.luau:128-135 `w:Destroy()` … `FoodModels.setFill(copy, f)` / `for _, p in loose do weld(primary, p, PART.HeldWeld)`
- Fix direction: Use a Weld or Motor6D and update its C0, or let clients draw the held fill from HeldFill.
- Related: b2.md open item "Held morsel 1.78 studs from the RightHand" (a possible link, unproven)

### F1-63  Fixed seeds: every place's Dish, and every table's banchan and basket with the same key length, get the same random look
- Severity: Nit
- Angle: Correctness
- Confidence: Confirmed
- Where: Setting.luau:802 and 697.
- Scenario: `s.places` is keyed by Seat Instances, so `#s.places` is always 0, and every place's Dish gets the same Seed. The centre's rng is seeded only by the key's length, so `GrillTable_<x>_<y>` keys of equal length lay identical banchan and basket seeds.
- Evidence: Setting.luau:802
  ```
  local rng = Random.new(#key + #s.places)
  ```
- Fix direction: Use FoodWorld's rng, or hash the key and seat.

---

### F1-64  Small leftovers: double dispatch in Eat.jobDone, orphan comments, and stale reasons given for `any`
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where:
  - Eat.luau:782-788 (both branches call api.jobDone, which dispatches again at :274-279)
  - Eat.luau:106-107 (an orphan comment)
  - EatHeldModel.luau:167-170 (two stacked comments)
  - `type Diner = any` / `type Entry = any`, justified as "the offline luau-analyze has no Roblox type definitions": Eat.luau:106, EatWorld.luau:18-23, EatHeldModel.luau:47-51, EatFoodWorld.luau:18-20, EatHandWorld.luau:34-36. This is stale: the gate now runs luau-lsp with the Roblox definitions.
- Scenario: A maintainer reads two dispatches for one choice and an outdated reason for leaving Instances untyped.
- Evidence: Eat.luau:784-787 `if isDrinkJob(job) then return api.jobDone(job :: EatDrinks.JobInfo) end` / `return api.jobDone(job :: EatFood.Job)`
- Fix direction: Make Eat.jobDone `return connected().jobDone(job)`, remove the orphan comments, and type Diner as Model and Entry as Configuration.
- Related: none

### F1-65  A spilled drink's TAKE prompt still names the drink over an empty glass
- Severity: Nit
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolDrop.luau:241, 161
- Scenario: A full somaek dropped spills and lies as an empty glass (answer 50), but its prompt reads TAKE SOMAEK from the Tool's ToolTip. A player who takes it gets an empty glass tool.
- Evidence: `ToolDrop.luau:241`: `local name = if tool ~= nil then tool.ToolTip else ""`
- Fix direction: For a spilled drop, use the vessel's name (or an EMPTY word from Kit.Food.Tools) in the prompt.
- Related: F1-46

### F1-66  ToolDrop's per-dropper lists are never pruned
- Severity: Nit
- Angle: State lifetime and leaks
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolDrop.luau:103, 191-192
- Scenario: `lists[userId]` is created on a player's first drop and stays after their drops expire and they leave: one empty table per distinct dropper for the server's life. The growth is negligible, but it grows with uptime.
- Evidence: `ToolDrop.luau:191-192`
  ```
  		local kept, removed = DropRules.add(lists[l.owner] or {}, { id = l.id, at = at }, T.DropMax)
  		lists[l.owner] = kept
  ```
- Fix direction: Set `lists[owner] = nil` in `remove` when the list empties.
- Related: none

### F1-67  The Tools remote's Equip act is handled, but nothing sends it
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/services/ServerScriptService/DalbitFood/ToolServer.luau:211-218 (the handler) and header :19; ReplicatedStorage/DalbitFood/ToolNames.luau:24, 51; the hotbar equips locally at Hotbar.client.luau:336 (`h:EquipTool(tool)`)
- Scenario: A repo grep finds no client that fires Tools with ACT.Equip; the hotbar calls Humanoid:EquipTool itself. So the server branch is dead code on a live remote, while the header lists it as a live act. A maintainer could fix equip behaviour in the wrong place.
- Evidence: ToolServer.luau:211-213
  ```
  	elseif act == ACT.Equip then
  		local h = char:FindFirstChildOfClass(ROBLOX.Humanoid)
  		if typeof(a) ~= INSTANCE or not a:IsA(ROBLOX.Tool) or not a:IsDescendantOf(player) then
  ```
- Fix direction: Retire the Equip act (P9: stop handling it), or route the hotbar's equip through it if the server is meant to own equipping.
- Related: F1-49
- Source: handoff from scope 2c

## Coverage

### Scope 1a


All paths relative to `k-bbq-roblox/studio/services/ServerScriptService/DalbitFood/`.

| File | Lines | Read | Notes |
|---|---|---|---|
| Setting.luau | 1745 | full | F1-01, -02, -04, -05, -06, -10, -13, -15, -16, -17 |
| SettingSpots.luau | 230 | full | F1-01 (no move path), F1-23 |
| SettingLayout.luau | 218 | full | pure; no defect beyond F1-23 (not strict) |
| SettingPieces.luau | 89 | full | pure; no defect beyond F1-23 (not strict) |
| Tables.luau | 738 | full | F1-52 (syncPlaces rescan), F1-23 |
| PlaceRules.luau | 125 | full | F1-05 (claim ignores another diner's held seat), F1-23 |
| FoodSittings.luau | 182 | full | sitting state machine traced; F1-25 |
| CounterSeats.luau | 52 | full | conforms (brief 22 item 47 fixed in code) |
| TableHolds.luau | 48 | full | pure; no defect |
| TableWatch.luau | 78 | full | pure; no defect |
| SeatServe.luau | 328 | full | F1-51; known items (not strict, weak cache) not re-reported |
| DropPlace.luau | 81 | full | no defect found |
| FoodGrill.luau | 389 | full | F1-20, F1-21, F1-52 |
| FoodGrillHand.luau | 305 | full | F1-06, F1-52 |
| FoodMoves.luau | 255 | full | F1-18 (consumer of Setting's info), F1-01 (no spot re-write) |
| FoodLay.luau | 238 | full | F1-53 |

Note: the harness refused to let this subagent write `findings.md` ("Subagents should return findings as text"), so
`findings.md` and `inventory.md` content is in the subagent's hand-back message instead of this folder.

##### Other files read for context (not reviewed line by line)
- `Food.server.luau` (full: wiring, PlayerRemoving, loop and Tick), `FoodHooks.luau` 85-160 (order/check hooks,
  Setting.release), `FoodWorld.luau` (now() = GetServerTimeNow), `FoodTablets.luau` 150-245 (placeTablet, prompts),
  `FoodMeals.luau` 40-60, 605-650 (noteChef), `MealMoon.luau` (full), `EatHand.luau` 160-200, 270-365 (grill lift/land),
  `ToolActs.luau` 425-450 (tool onto grill), `EatHandWorld.luau` (landing via spots), `CarriedItems.luau` header,
  `ToolWorld.luau` header, `ToolDrop.luau` 250-262, `EatDrinkWorld.luau` 130-145, `Eat.luau` handPick/pick signatures.
- `ReplicatedStorage/DalbitFood/`: `TableItems.luau` 80-370 (add, rehome, spots API), `HandScene.luau` 140-175,
  615-640 (keyFor, onOwnPlate), `Grill.luau` (encode, encodeGrill, adopt), `GrillGrate.luau` 1-67, `GrillChef.luau`,
  `PlaceClient.client.luau` 620-660, `FoodClient.client.luau` header and remote use.
- `DalbitBars/Bars.server.luau` 300-370 (SeatServe caller), `DalbitProfile` `ProfileRules.chef` (498-518).
- `studio/build/Kit.luau`: Kit.Food.Table (10640-10800), Kit.Food.Place, Kit.Grills (9709-9733), Kit.Food.Grill.Capacity,
  Kit.Food.Spot.Capacity, Kit.Profile Chef values (8275-8280).
- `studio/build/Build/init.luau` 4370-4460 (tablet place seat folders).
- Tests: `tests/places.luau` (names), `tests/setting.luau` 150-260 and test names, `tests/second_diner.luau`,
  `tests/food_sittings.luau`, `tests/open_tables.luau`, `tests/counter_seats.luau` (names).
- `studio/gates/code_quality_baseline.json` entries for the scope's files.

##### Known-items and spec docs read
- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b2.md` (all), `docs/reviews/2026-11-01-hud-food.md` (all).
- `docs/detail-notes/6b/interfaces.md` 1-215, 395-562, 666-681, 764-796.
- `studio/Workspace.README.lua` section 11 (1518-1555) and section 31 (6016-6265).
- `CLAUDE.md` "For everyone" and "Architecture map"; `docs/ops/rules.md` 32-233.
- Brief 22 (`docs/prompts/22-6b1-food-loop.md`) items 27-30, 38-43; brief 29 item 9; brief 38 grep for RELEASE.

### Scope 1b


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/services/ServerScriptService/DalbitFood/Food.server.luau | 336 | full | wiring, loop, PlayerRemoving |
| studio/services/ServerScriptService/DalbitFood/Menu.server.luau | 4 | full | starter; not strict, literal child name |
| studio/services/ServerScriptService/DalbitFood/FoodState.luau | 135 | full | shared state; header's writer list checked against grep of writers |
| studio/services/ServerScriptService/DalbitFood/FoodWire.luau | 176 | full | |
| studio/services/ServerScriptService/DalbitFood/FoodHooks.luau | 223 | full | order/check/gift hooks, onDelivered |
| studio/services/ServerScriptService/DalbitFood/FoodRules.luau | 652 | full | seatSpots/grillSpots lattice maths read, not re-derived numerically |
| studio/services/ServerScriptService/DalbitFood/FoodMeals.luau | 660 | full | meal/tab state machine traced for grill, tab, tablet place, follow, promote, leave |
| studio/services/ServerScriptService/DalbitFood/MenuServer.luau | 311 | full | Order/Check/Gift handlers traced end to end |
| studio/services/ServerScriptService/DalbitFood/MenuRules.luau | 194 | full | limiter traced |
| studio/services/ServerScriptService/DalbitFood/FoodTablets.luau | 462 | full | prompts, seat prompts, screens, Open-table clearing |
| studio/services/ServerScriptService/DalbitFood/FoodTray.luau | 440 | full | |
| studio/services/ServerScriptService/DalbitFood/TrayRules.luau | 251 | full | shelf packing read |
| studio/services/ServerScriptService/DalbitFood/FoodWorld.luau | 190 | full | |
| studio/services/ServerScriptService/DalbitFood/FoodNotice.luau | 106 | full | |
| studio/services/ServerScriptService/DalbitFood/Toast.luau | 217 | full | |
| studio/services/ServerScriptService/DalbitFood/FoodFollow.luau | 97 | full | |
| studio/services/ServerScriptService/DalbitFood/MealMoon.luau | 89 | full | |
| studio/services/ServerScriptService/DalbitFood/FoodNames.luau | 107 | full | |

##### Other files read for context (not reviewed line by line)

- `studio/services/ServerScriptService/DalbitFood/Tables.luau` (header 1-80, classOf/isMember/near/mayOrder 380-500)
- `studio/services/ServerScriptService/DalbitFood/TableWatch.luau` (header and clearStep, 1-60)
- `studio/services/ServerScriptService/DalbitFood/TableHolds.luau` (full, 48 lines)
- `studio/services/ServerScriptService/DalbitFood/HandServer.luau` (Tablet remote, 385-400; grep of onTablet)
- `studio/services/ServerScriptService/DalbitFood/Eat.luau` (onTablet, 675-685)
- `studio/services/ServerScriptService/DalbitFood/FoodLay.luau` (grep: gift marks, Owner)
- `studio/services/ServerScriptService/DalbitFood/FoodMoves.luau` (grep: meal writes)
- `studio/services/ReplicatedStorage/DalbitFood/MenuData.luau` (checkAll..held, 500-700)
- `studio/services/ReplicatedStorage/DalbitFood/MenuRemotes.luau` (full), `MenuBasket.luau` (1-130), `MenuPanel.client.luau` (seat close 427-484, ORDER/CHECK press 540-575)
- `studio/services/ReplicatedStorage/DalbitFood/FoodDevices.luau` (header)
- `studio/npc/LifeFood.luau` (orderAt/order 113-180, deliver 246-269), `studio/npc/Kitchen.luau` (ride 212-218), `studio/npc/TrayCarry.luau` (setDown/finish 340-390), `studio/npc/FoodBus.luau` (gift 136-170)
- `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau` (MealComplete/Spill/ToastDone/gift rule watchers 690-790)
- `studio/build/Kit.luau`: Kit.Food.Menu (10536-10700, 10983-10987), Kit.Food.Table (10725-10800), Kit.Food.Open (12330-12341)
- `studio/build/Build/init.luau` 4380-4440 (tablet place anchors: no Open class anchors built)
- Tests skimmed for intent: `ServerScriptService/DalbitFood/tests/food_hooks.luau`; test-to-module map by grep

##### Known items and spec read

- `CLAUDE.md` (For everyone, Architecture map); `docs/ops/rules.md` (Values have one home, Code quality, Architecture patterns)
- `studio/Workspace.README.lua` section 31 THE FOOD LOOP (6016-6264)
- `docs/detail-notes/6b/interfaces.md` (1-215, TabletPlace 395-486, C7, C8 751-796)
- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b2.md` (all), `docs/reviews/2026-11-01-hud-food.md` (all)
- `docs/prompts/22-6b1-food-loop.md` items 41, 44, 46 (395-420, 598-685)
- `docs/ROADMAP.md` 6b3 row (grep)

### Scope 1c


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/services/ServerScriptService/DalbitFood/Eat.luau | 818 | full | facade, Eat.core composition, Eat.publish, Eat.connect (Act remote, character watch, EatCall bridge, HandServer/ToolServer wiring), public wrappers |
| studio/services/ServerScriptService/DalbitFood/EatDrinkWorld.luau | 165 | full | drinks' Roblox glue: spill entries, Tipsy events, douse |
| studio/services/ServerScriptService/DalbitFood/EatDrinks.luau | 791 | full | sip, instant pour, held pour state machine, mix, swig, splash, spills, jobs, toast |
| studio/services/ServerScriptService/DalbitFood/EatFood.luau | 935 | full | bites, portions, eat/feed/dip/wrap/spoon/stand/scrap/jobs, hold/release hooks |
| studio/services/ServerScriptService/DalbitFood/EatFoodWorld.luau | 115 | full | |
| studio/services/ServerScriptService/DalbitFood/EatGrill.luau | 23 | full | |
| studio/services/ServerScriptService/DalbitFood/EatHand.luau | 394 | full | hand pick/place/return/cut |
| studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau | 290 | full | |
| studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau | 595 | full | held copies, utensil models, welds, trims |
| studio/services/ServerScriptService/DalbitFood/EatHold.luau | 354 | full | held record, act context, pick/drop/forget |
| studio/services/ServerScriptService/DalbitFood/EatNames.luau | 135 | full | names table |
| studio/services/ServerScriptService/DalbitFood/EatWorld.luau | 210 | full | |
| studio/services/ServerScriptService/DalbitFood/PourRules.luau | 250 | full | pure pour rules |

##### Other files read for context (not reviewed line by line)

- `studio/services/ReplicatedStorage/DalbitFood/Interact.luau` (lines 75-269: check, limiter, sip/pour steps, toast members)
- `studio/services/ReplicatedStorage/DalbitFood/HandRules.luau` (check 181-220, lift 231-266, grillLift 268-276)
- `studio/services/ReplicatedStorage/DalbitFood/FoodActRules.luau` (heldKind, FOOD/VESSEL sets, backOnStand)
- `studio/services/ReplicatedStorage/DalbitFood/Hand.luau` (ACT, DRINKS, ATTR)
- `studio/services/ReplicatedStorage/DalbitFood/Stew.luau` (encode/decode/step), `Spots.luau` (room), `TableItems.luau` (header), `Grill.luau` (frozen, grep)
- `studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau` (Act remote senders, 588-676)
- `studio/services/ServerScriptService/DalbitFood/HandServer.luau` (header, decode, onHand, presence; scope 1d)
- `studio/services/ServerScriptService/DalbitFood/ToolActs.luau` (adopt, heal, use, finished; scope 1d), `ToolHold.luau` (legacy, hold record), `CarriedItems.luau` (header)
- `studio/services/ServerScriptService/DalbitFood/FoodWire.luau` (poster, grateSwap), `Food.server.luau` (Eat wiring, stew beat, loop), `FoodGrillHand.luau` (lift/land), `FoodRules.luau` (LAY.Drink), `FoodWorld.luau` (hasFood), `Setting.luau` (clear), `SeatServe.luau` / `Bars.server.luau` (Eat callers, grep)
- `studio/npc/LifeJobs.luau` (postJob, fireDone), `studio/npc/TableJobs.luau` (Done type, payload), `studio/npc/Service.luau` (job ids), `FoodBus.luau` (grep)
- `studio/player/client/Tipsy.luau` (shotsFor)
- `studio/build/Kit.luau`: Kit.Food.Eat (10895-10990), Kit.Food.Hand.Gaps (11094-11109), Kit.Food.Pour (11143-11178), Kit.Food.Tipsy.Shots (11615-11638), Kit.Food.Table.DrinkLay (12297-12300), Kit.Food.Spot.Capacity (11363-11369)
- Tests (to learn intended behaviour): `DalbitFood/tests/drinks.luau` (job ids, swig, stand), `eat_food.luau` (test list, stand test), `hand_acts.luau` (test list), `food_wire.luau` (postJob id test)

##### Known-items and spec docs read

- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b2.md` (all), `docs/builders/b1.md` (tipsy and Eat-related sections), `docs/reviews/2026-11-01-hud-food.md` (all)
- `docs/detail-notes/6b/interfaces.md`: server modules, Remotes, Held items, Events, C2, C3, C5 (lines 41-208, 562-702)
- `studio/Workspace.README.lua` §31 FOOD LOOP (6016-6265)
- `docs/prompts/37-food-tools.md` (all, answers 1-146); `docs/prompts/22-6b1-food-loop.md` item 43 (500-515); `docs/prompts/31-6b3-hand-eating.md` (80-90, 300-310)
- `CLAUDE.md` (For everyone, Architecture map), `docs/ops/rules.md` (Values have one home, Code quality, Architecture patterns)

### Scope 1d


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/services/ServerScriptService/DalbitFood/ToolActs.luau | 751 | full | every act traced against ToolHold, ToolStore, Eat.core's wiring (Eat.luau:280-334) and EatHold |
| studio/services/ServerScriptService/DalbitFood/ToolWorld.luau | 395 | full | Tool making, hooks, hold pose, empties |
| studio/services/ServerScriptService/DalbitFood/ToolServer.luau | 346 | full | Remotes.Tools handler, dispatch, player/character lifetimes |
| studio/services/ServerScriptService/DalbitFood/ToolHold.luau | 266 | full | |
| studio/services/ServerScriptService/DalbitFood/ToolDrop.luau | 266 | full | loose items, TAKE prompt, tidy-away |
| studio/services/ServerScriptService/DalbitFood/ToolStore.luau | 133 | full | |
| studio/services/ServerScriptService/DalbitFood/HandServer.luau | 475 | full | Remotes.Hand, HandResult, HandAim, Tablet; HandOn/HandKey loop |
| studio/services/ServerScriptService/DalbitFood/HandPresence.luau | 107 | full | |
| studio/services/ServerScriptService/DalbitFood/HeldUtensil.luau | 57 | full | |
| studio/services/ServerScriptService/DalbitFood/CarriedItems.luau | 164 | full | |

##### Other files read for context (partial unless noted)

- ServerScriptService/DalbitFood: Eat.luau (165-345 the dispatch rows and tool hooks, 505-700 the wiring, legacy Act
  remote, CharacterRemoving/Died), EatHand.luau (full: pick/place/return/cut and reach), EatHold.luau (150-352),
  EatHeldModel.luau (1-80, 184-216, 411-595: hold, toolModel, gripModel, letGo, release, consume), EatHandWorld.luau
  (nearestFree, holdTool, holdCarried, mintPiece, tablesFolder), EatDrinks.luau (pourBegin, pourEnd, mix, glassOf),
  EatFood.luau (wrap, hold/release hooks), EatWorld.luau (distance, placeOf), Tables.luau (header 50-70, classOf,
  isMember, inReach 390-500), SettingSpots.luau (header, spot writers), FoodNotice.luau (forHand), FoodGrillHand.luau
  (cut clamp), Setting.luau/FoodMoves.luau (grep for Held handling only).
- ReplicatedStorage/DalbitFood: Hand.luau (REMOTE, REMOTE_CLASS, TARGET), HandRules.luau (95-293), Spots.luau
  (ACCEPTS, CARRIED), TableItems.luau (add, set, rehome, find), Interact.luau (limiter), ToolNames.luau (full),
  ToolRules.luau (full), DropRules.luau (full), GrillCuts.luau (cut), HandArm.leanAngle, HandRig.set, HandStand.otherPulse,
  HandInterp (grep), HandClient.client.luau (220-250, 900-958: the HandAim receiver), HandTools.luau (sendTool),
  ToolIntent.luau (mix/pour targets), HandScene.landingWorld.
- studio/build/Kit.luau: Kit.Food.Hand (11030-11132 incl. Gaps), PresenceTick/StandOffMargin/Tools rows (11340-11372),
  Kit.Food.Tools (11833-11935), Kit.Food.Eat.Reach (10922).
- DalbitBars/Tower.luau (give's caller, grep), club/ClubStickTool.luau (header, grep).
- Tests (to learn intent): DalbitFood/tests/tool_acts.luau (test list and 36-80), hand_acts.luau (entryArg test 732-747),
  grep of tool_grip/tool_stage/tool_pose/tool_drops.

##### Known-items and spec docs read

- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b2.md (all), docs/reviews/2026-11-01-hud-food.md (all, with answers).
- docs/detail-notes/6b/interfaces.md: 1-210 (folders, modules, remotes, held items) and 486-680 (6b3 C1-C4).
- studio/Workspace.README.lua §31 FOOD LOOP (6016-6265).
- docs/prompts/37-food-tools.md (all, answers 1-146), docs/prompts/35-hand-mouse-selection.md (all).
- CLAUDE.md "For everyone" and "Architecture map"; docs/ops/rules.md "Values have one home", "Code quality",
  "Architecture patterns".
- Not read: docs/DECISIONS.md (no decision cited by the scope's code that needed it).
