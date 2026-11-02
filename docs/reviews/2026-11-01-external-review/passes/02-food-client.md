# Pass 02: Food loop, client (hand, tools, MENU, hotbar)

Reviewed by scope(s): 2a, 2b, 2c, 2d.
Findings: High 1, Medium 8, Low 34, Nit 4 (total 47).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F2-01 | High | Correctness | Likely | The hand turns input positions into rays in the wrong screen space: a phone tap acts about one topbar height above the finger, and the arm aims off the cursor between scans |
| F2-02 | Medium | Correctness | Confirmed | With a tool out, clicking a bottle sends the Pick with the key of the table under the cursor, not the bottle's own: off your table's top the key is nil and the click does nothing |
| F2-03 | Medium | Spec | Confirmed | Flare-ups, grate grime and a scorched stew pot are published but never shown |
| F2-04 | Medium | Efficiency | Confirmed | Every client re-decodes and recolours every near grill piece on every frame |
| F2-05 | Medium | Efficiency | Likely | Every scan (15 a second) walks every TableDetail model in the place before the reach filter, whenever the hand is on: seated, or on foot with any food or drink tool out, anywhere |
| F2-06 | Medium | Design | Likely | HandAim is sent exactly at the rate the server drops at, so jitter throws away many samples and others' arms stall and jump |
| F2-07 | Medium | Design | Likely | FoodClient's own click path and Interact's click and check rules are a second, drifted rule set that only runs in the presence-tick window |
| F2-08 | Medium | Correctness | Likely | A cut strip's pieces are all drawn at a whole cut's size: no model builder reads PieceLen |
| F2-09 | Medium | Efficiency | Likely | A table that comes near builds all its full detail in one frame, and so does every other table that swaps at the same scan |
| F2-10 | Low | Correctness | Confirmed | Seated on a seat that belongs to no table while the hand is on, the client puts the hand on the nearest table anywhere in the place |
| F2-11 | Low | UX and HUD | Confirmed | On foot, a right-click with a food tool out lays the tool on the nearest table spot (a cooked piece onto the grill) instead of putting it away, as it does seated |
| F2-12 | Low | Spec | Confirmed | The pick-up clink or tap is keyed by the Tool's name, so it plays only for the first item of each kind in a session |
| F2-13 | Low | Design | Confirmed | Dead targeting and act branches left from the head click and feeding, and contracts that still describe them |
| F2-14 | Low | Design | Confirmed | DalbitFood/Scope is a second copy of DalbitShared/Scope, still required by the whole food system |
| F2-15 | Low | State lifetime and leaks | Confirmed | Another diner's arm side is fixed at their first sample: a LEFT-HANDED switch shows on the wrong arm to others |
| F2-16 | Low | UX and HUD | Confirmed | The MENU list is still sized in pre-card item rows: on a phone it is shorter than one card, and on desktop the second card row is cut |
| F2-17 | Low | UX and HUD | Confirmed | ORDER's limits other than the open-items caps stop the basket silently: + stays live and nothing says why |
| F2-18 | Low | Design | Confirmed | MenuPanel types its fifteen sibling modules as any, so strict mode checks none of those calls |
| F2-19 | Low | State lifetime and leaks | Confirmed | The panel's connection list grows with every respawn and every meal, and old characters' signals stay connected |
| F2-20 | Low | Efficiency | Confirmed | TabletScreenClient listens to every descendant added anywhere in Workspace, for the whole session |
| F2-21 | Low | Brittleness | Confirmed | Kit.Display and HudText names are retyped as literals across the Menu modules, though the owners' tables exist |
| F2-22 | Low | Design | Confirmed | Interact.limiter is a drifted copy of DalbitShared.Limiter: weak-keyed and silent, yet it's the food server's rate limit |
| F2-23 | Low | UX and HUD | Confirmed | The toast clink is cut about a second short: its carrier's life counts from the cue's arrival, not from the clink |
| F2-24 | Low | UX and HUD | Confirmed | The hotbar loses the player's slot order on every respawn or tool reissue |
| F2-25 | Low | Design | Confirmed | FoodClient overrides two other owners' writes and restores them with a copy of their rule |
| F2-26 | Low | Spec | Confirmed | The stew pot's bubbles are tagged and configured for a client animator that doesn't exist |
| F2-27 | Low | Design | Confirmed | Stew's "ClearPot once" doesn't survive its own encode and decode |
| F2-28 | Low | Brittleness | Confirmed | FoodTone and FoodPot miss the code-quality rules: no `--!strict`, untyped APIs, literal role and attribute names |
| F2-29 | Low | Design | Confirmed | Dead modules and functions with live-looking contracts: PlaceWorldText, FoodModels.note and setNote |
| F2-30 | Low | Brittleness | Confirmed | The model and recipe family breaks the type and names rules: four modules not strict, `type Inst = any`, `:: any` on a require, literal slot and attribute names |
| F2-31 | Low | Error handling and observability | Confirmed | The MENU's JOIN press waits silently, and for ever, when PartyHud never binds |
| F2-32 | Low | Error handling and observability | Confirmed | Model-build warnings repeat on every rebuild, with no once-only or rate limit |
| F2-33 | Low | Efficiency | Confirmed | PlaceClient listens to every instance added anywhere in Workspace to spot two folder names |
| F2-34 | Low | State lifetime and leaks | Likely | The tool gesture's track cache is weak-keyed by Animator, and a newly loaded track's Length is 0, so the busy window and the IK pause can be too short and tracks can be reloaded |
| F2-35 | Low | UX and HUD | Likely | The right-click "put back" test can't see a camera turn, so a quick right-drag returns or puts away what the player holds |
| F2-36 | Low | Spec | Likely | Dipping is unreachable for players since picked pieces and wraps became tools |
| F2-37 | Low | Correctness | Likely | A MENU opened while standing never closes when the player walks away |
| F2-38 | Low | Correctness | Likely | "LeftAlt and a click" never starts the toast; with a tool out it takes a bite or sip instead |
| F2-39 | Low | Concurrency and yielding | Likely | PlaceClient's label, card and away ring yield inside their draw (HudText.width), and a close or redraw during that yield is lost |
| F2-40 | Low | Brittleness | Speculative | The whole hand needs an R15 arm rig: without one the hand never starts, so the player can't pick anything |
| F2-41 | Low | Concurrency and yielding | Speculative | Every render measures each card's name again with a yielding call, and render is not safe when two overlap |
| F2-42 | Low | UX and HUD | Speculative | A card spun by a finger may keep its RenderStepped turn running after the touch becomes a scroll |
| F2-43 | Low | Spec | Speculative | The category track hides AFTER DARK where brief 36 asks for a ghost tab, citing a user answer the docs don't record |
| F2-44 | Nit | Design | Confirmed | Dead code with live-looking contracts: MenuGlyphs and MenuChrome.chip |
| F2-45 | Nit | Efficiency | Confirmed | A gift result renders the whole MENU while it is hidden |
| F2-46 | Nit | Tests | Confirmed | Stale header pointers: HotbarRingPath's test file and Interact's limiter signature |
| F2-47 | Nit | UX and HUD | Confirmed | The lit place's line and the label's brass link are world parts that photo mode doesn't hide |

## Reviewers' notes

Notes the scope reviewers wrote ahead of their findings (path conventions, verdicts on known items).

**Scope 2a:**

Paths are repo-relative to `k-bbq-roblox/`. `DF/` = `studio/services/ReplicatedStorage/DalbitFood/`,
`SF/` = `studio/services/ServerScriptService/DalbitFood/`.

**Scope 2b:**

Paths are under studio/services/ReplicatedStorage/DalbitFood/ unless given in full.

**Scope 2c:**

All paths are under `studio/services/ReplicatedStorage/DalbitFood/` unless written in full.


## Findings

### F2-01  The hand turns input positions into rays in the wrong screen space: a phone tap acts about one topbar height above the finger, and the arm aims off the cursor between scans
- Severity: High
- Angle: Correctness
- Confidence: Likely (rests on Roblox's documented screen spaces: `GetMouseLocation` is viewport space, the space `ViewportPointToRay` takes; `InputObject.Position` and `TouchTap` positions have the GUI inset applied, the space `ScreenPointToRay` takes)
- Where: `DF/HandClient.client.luau:633` (MouseMovement), `:641-643` (press's `at`, used by `dinerAt` at `:503-510`), `:661` and `:612-622` (TouchTap → `tap` → `aimAt`), `:259-270` (`aimAt` uses `ViewportPointToRay`); compare `:357` (scan aims from `GetMouseLocation`) and `DF/FoodClient.client.luau:620` (the same TouchTap positions through `ScreenPointToRay`)
- Scenario: The HUD keeps the topbar (every panel sets `IgnoreGuiInset = false`), so the inset is non-zero.
  - Phone: the player taps a shot glass. `tap` aims with the inset-applied position through `ViewportPointToRay`, so
    the ray passes about one inset (the topbar's height) above the finger. A touch-only client never re-aims in
    `scan` ("a phone keeps its last tap's ray"), so `press` → `hitHere` → `castCursor` picks whatever lies one
    topbar-height up the screen: the item further across the table, or nothing. Every phone pick and place is
    shifted. Brief 35 answer 4 says a tap picks the item under the finger.
  - Desktop: each MouseMovement sets `l.input.x/z` and `l.ray` from the shifted ray, and each scan (15 Hz) resets them
    from `GetMouseLocation`. While the mouse moves, the arm's target (HandAim.step every frame) mostly follows the
    shifted point and snaps back at each scan, so the arm jitters and leads the cursor. The outline (scan) sits where
    the cursor is. At a click, `dinerAt` uses the shifted ray. So a pour into a held-out glass is judged on a
    different ray from the pour glow (`l.rayHit` from the scan). When the shifted ray misses the diner, a bottle click
    there becomes a swig.
- Evidence: `DF/HandClient.client.luau`:
  ```
  264	local ray = camera:ViewportPointToRay(at.X, at.Y)
  357		aimAt(l, UserInputService:GetMouseLocation()) -- a phone keeps its last tap's ray
  633				aimAt(l, Vector2.new(input.Position.X, input.Position.Y))
  661			tap(l, Vector2.new(positions[1].X, positions[1].Y))
  ```
  and `DF/FoodClient.client.luau:620`: `local ray = camera:ScreenPointToRay(position.X, position.Y)`
- Fix direction: Make every screen point one kind before it becomes a ray. Use `ScreenPointToRay` for InputObject and
  TouchTap positions, as FoodClient does, or turn them into viewport space with `GuiService:GetGuiInset()`. One
  helper should serve `aimAt` and `dinerAt`.
- Related: DIRECTOR-HANDOFF "Bug logged 2026-11-01 ... the food item hover/selection is based on where the IK arm
  points, not where the mouse is over" (known, stopped). This may be the mechanism behind the mismatch the user saw
  (the arm and the outline come from two different rays). It is different and worse on phones, where the act itself
  lands off the finger. Brief 35 answer 4.
- Verification: PLAUSIBLE (about 80% sure) by an independent re-read. API semantics as stated; no GetGuiInset compensation anywhere. On desktop, press re-aims from GetMouseLocation, so click targets are right; only dinerAt and the arm between scans are shifted.

### F2-02  With a tool out, clicking a bottle sends the Pick with the key of the table under the cursor, not the bottle's own: off your table's top the key is nil and the click does nothing
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed (the nil-key path and its refusal); how often the cursor's table point leaves the top behind a tall bottle is geometry
- Where: `DF/ToolIntent.luau:227-231`; `DF/ToolHit.luau:118-134` (the key is set only when `ownTable`); `DF/HandTools.luau:206-224, 422-423`; `SF/HandServer.luau:250-253` (a non-string Key is refused Gone; the Pick row is `{ Key, Name, OptName }`, `SF/EatHand.luau:103`); compare `DF/HandIntent.luau:151-152` (the empty hand's Pick uses `item.key`); test gap `DF/tests/tool_intent.luau:258-266` (own table only)
- Scenario: Seated with a shot-glass tool out, the player clicks the soju bottle near the far side of the table
  (brief 37 answer 61: picking a bottle puts the tool away). The ray hits the bottle, so it is the pick. The cursor's
  point on the table plane lies past the bottle and off the top, so `HandTools.under` says the cursor isn't on your
  table. `ToolHit.hit` fills `item` from `pick.id` but leaves `key` nil. ToolIntent sends `Pick(nil, id)`, the server
  answers Gone, nothing sounds and the tool stays out. When the point is on the top but the bottle belongs to another
  key the hand lists (an Open table, or your place's table within reach), the Pick names the wrong table and is also
  refused Gone. On foot the key can likewise come from a spot of another table near the ray's hit.
- Evidence: `DF/ToolIntent.luau:227-230` and `DF/ToolHit.luau:134`:
  ```
  	if itemKind ~= nil and HandTarget.POURS[itemKind] == true and hit.item ~= nil then
  		local one = ToolRules.oneThing(false, true, ToolRules.PICKED.Bottle)
  		local i = make(N.Pick)
  		i.key, i.id, i.stow = hit.key, hit.item, one == ToolRules.ONE.PutToolAway
  	h.ownTable, h.key, h.spots, h.standing, h.at = true, view.key, view.spots, view.standing, view.at
  ```
- Fix direction: Carry the pick's own table key in `ToolIntent.Hit` (from `pick.key` in ToolHit.hit) and send it for
  the bottle Pick, as HandIntent does. Add a test with `ownTable` false.
- Related: none known.
- Verification: CONFIRMED by an independent re-read. Seated, the input point is the ray's hit on the y=0 plane, so a click high on a bottle lands behind it and onTop fails; send forwards the nil key and HandServer refuses it Gone.

### F2-03  Flare-ups, grate grime and a scorched stew pot are published but never shown
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where: Grill.luau:419-451 (`encodeGrill` is written to every grill Part each tick; `decodeGrill`, at 435, has no
  caller outside tests); FoodClient.client.luau:405-429 (the grill's client loop reads only the piece slabs, never the
  grill Part's flare or grime); Stew.luau:31 and 147-150 (`StewScorched` is published, and no client reads it);
  `studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau:143-147` (the server drops the FlareStart and
  FlareOut events)
- Scenario: a player grills samgyeopsal (a Thick, fatty class). About every 2 minutes of fatty grilling
  (`Kit.Food.Grill.Flare.Every` 90 to 150 s), a flare-up makes the pieces near it cook at twice the rate for 10 s.
  Nothing is drawn, and the `FlareWhoosh` sound in `Kit.Food.Sounds.Flare` is never played. The pieces burn early for
  no visible reason, and the player can't tell when to pour water on the grill, even though dousing exists
  (EatDrinks' douse). Also, the grate never darkens as burnt pieces pile up: the `Grime` attribute is published but
  nothing reads it. A pot that boils dry doesn't "scorch dark": nothing reads `StewScorched`.
  - Brief 22 item 43 asks for all three: "Flames show over that spot", "the grate darkens", "the pot scorches dark".
  - `docs/detail-notes/6b/6b3-c4-grill.md`, "What the caller posts", says FlareStart and FlareOut "are for the flames'
    visual and sound".
  - `grep -rn decodeGrill` over `studio/` finds only Grill.luau and tests/grill_v2.luau. No reader of `StewScorched` or
    `Stew.ATTR` exists outside Stew.luau.
- Evidence: `studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau:143-147`
  ```
  for _, e in Grill.step(rec, t, rng) do
  	if e.kind == Grill.EVENT.SwapGrate then
  		swapGrate(key)
  	end
  end
  ```
- Fix direction: give FoodClient (the grill's client side) a pass, on the ScanSeconds beat, that reads
  `Grill.decodeGrill(part:GetAttributes())` for near grills and shows the flames at `flare.pos` with the flare sound,
  and darkens the grate by `grime`. Have TableDetail's stew pot read `StewScorched`. Until that exists, drop the
  "flames show" and "darkens" claims from the contracts.
- Related: docs/builders/b2.md "Grill v2 choices" lists "flames" among the callers to update, which wasn't done;
  b2.md open item "The StewPot shows no fill level" (the fill level only, not the scorch).

### F2-04  Every client re-decodes and recolours every near grill piece on every frame
- Severity: Medium
- Angle: Efficiency
- Confidence: Confirmed (the per-frame work); Likely (how much frame time it costs)
- Where: FoodClient.client.luau:405-429 (RenderStepped), 380-401 (`colourGrill`), 247-269 (`colour`), 350-366
  (`smokeAndSizzle`); GrillPiece.luau:170-173 (`times` allocates a table on every call, and `look`, `state`, `stage`,
  `smoke` and `sizzle` all call it)
- Scenario: on a busy main floor, the camera has tens of grills within `ColourRange` (`Kit.Motion.Range`, 120 studs),
  each with up to 8 pieces (`Capacity.Large`). Every frame, for every slab in range, the client:
  - calls `GetChildren` once per grill and `GetAttributes` once per slab (a table of 17 attributes);
  - runs `Grill.decode`, then `Grill.look`, which makes about seven stage evaluations, each allocating a `times`
    table, plus `smoke` and `sizzle` for the grill;
  - makes the two `stage` and `fraction` tables in `colour`;
  - writes `Color`, `Material` and `Transparency` on every coloured part of each near meat model. At 4 segments of
    several layers each, that's tens of parts per piece and hundreds per busy table within TableDetail's 50 studs;
  - writes `Rate` on the table's smoke emitters and `Volume` on its fader.

  The cooking colour moves over about 20 s a side, so updating it about ten times a second wouldn't look any
  different. The rule "allocate nothing per frame in hot loops" applies.
- Evidence: FoodClient.client.luau:386-387 and 262-263
  ```
  local close = (part.Position - eye).Magnitude <= COLOUR_RANGE
  local piece = if meat ~= nil or close or far then Grill.decode(part:GetAttributes()) else nil
  ...
  local colour3, materialName, transparency = FoodTone.part(tones, class, c.role, s, fraction[c.side])
  paint(c.part, colour3, materialName)
  ```
- Fix direction: keep a decoded piece per slab and refresh it on the slab's `AttributeChanged`. Recolour on a fixed
  beat (`Kit.Food.Detail.ScanSeconds`, or about 10 Hz), and write a part only when its stage or fraction has moved a
  visible step. Have `GrillPiece.times` return a cached frozen table per class, and write `Rate` and `Volume` only when
  they change.
- Related: F2-03 (any flare and grime pass should go on the same beat)

### F2-05  Every scan (15 a second) walks every TableDetail model in the place before the reach filter, whenever the hand is on: seated, or on foot with any food or drink tool out, anywhere
- Severity: Medium
- Angle: Efficiency
- Confidence: Likely (the cost is an estimate from the call counts; the paths are confirmed)
- Where: `DF/HandScene.luau:678-699` (readEntries), `:668-675` (mayTake: `classOf` before the distance check), `:660-664` (classOf: three FindFirstChild and a GetAttribute per entry), `:724-749` (refresh clears and rebuilds every record); `DF/HandClient.client.luau:776-782` (Heartbeat scan at `Kit.Food.Hand.ScanRate` = 15) and `:353`; `DF/TableDetailClient.client.luau:132` (every built model, full or simple, is registered); `SF/ToolHold.luau:225` and `SF/HandServer.luau:407-415, 436-446` (HandOn on foot while HeldKind is a hand kind, which a tool out sets)
- Scenario: `TableDetail.live.entryOf` holds a model for every TableItems entry at every table the client has built:
  settings (plate, utensils, glass, dish per diner, tool rest, banchan and basket per table) and food. A busy evening
  with NPC parties at most tables gives several hundred. For each one, every scan does two GetAttribute calls,
  IsDescendantOf and IsA. It then runs `mayTake`, which resolves the table's class through the Workspace folders
  before it reads the entry's Pivot and checks the distance. That is about 8 Instance calls per entry, 15 times a
  second, plus new Pickable, standing and spot tables each scan. On foot, `readStandSpots` also walks every table's
  Spots folder. HandOn is on wherever the player holds a hand kind. `ToolHold.equip` writes the tool's kind to
  HeldKind, so with brief 37's carried tools every player with a tool out runs this sweep on the street, in ECLIPSE
  and in lifts, not only at a table.
- Evidence: `DF/HandScene.luau`:
  ```
  681	for model, entry in live.entryOf do
  682		local m, e = model :: Instance, entry :: Instance
  683		local key, id = m:GetAttribute(D.Attr.TableKey), m:GetAttribute(D.Attr.ItemId)
  684		local mine = character ~= nil and m:IsDescendantOf(character)
  685		if m:IsA(MODEL) and m.Name ~= E.HeldName and type(key) == "string" and type(id) == "string" and not mine then
  ```
- Fix direction: Check the distance first and cache `classOf` per key per refresh. Better, keep a per-key or near set
  in TableDetail's live registry, updated on build and drop, so a scan reads only entries within Eat.Reach. Reuse
  the record tables.
- Related: none known.

### F2-06  HandAim is sent exactly at the rate the server drops at, so jitter throws away many samples and others' arms stall and jump
- Severity: Medium
- Angle: Design
- Confidence: Likely (depends on network jitter and server frame quantisation, which every live session has)
- Where: `DF/HandClient.client.luau:434, 455` and `DF/HandInterp.luau:48` (send gate at `Kit.Food.Hand.SendRate`); `SF/HandServer.luau:365, 376` (drop gate at the same `1/SendRate`, scope 1d); `Kit.Food.Hand.Delay = 1.5 / SendRate` (`studio/build/Kit.luau:11132`). The same pattern applies to act gaps: `DF/HandClient.client.luau:472` vs `SF/HandServer.luau:323`, and `DF/HandTools.luau:352` vs `SF/ToolServer.luau:277`.
- Scenario: The client sends on the first RenderStepped at least 100 ms after its last send, so sends are 100 to
  117 ms apart. The server stamps each arrival with its own `os.clock` when it handles the event. That time is
  quantised to server frames and shifted by network jitter, and the server drops any arrival less than 100 ms after
  the last accepted one. The remote is unreliable, so nothing is resent. An arrival five server frames (83 ms) after
  the previous one is dropped, which leaves 200 ms holes. Receivers play 150 ms behind, so after a hole the playback
  passes the newest sample, holds, then jumps. Tablemates see each seated player's arm move in fits. The same
  equality makes a legitimate act just past its gap (two picks 0.26 s apart) arrive inside the server's 0.25 s gap,
  and it is refused Rate silently.
- Evidence: `DF/HandInterp.luau:48`: `if rate <= 0 or now - s.at < 1 / rate then` against `SF/HandServer.luau:376`:
  ```
  		if t - (lastAim[player] or -math.huge) < aimGap or (target - root.Position).Magnitude > H.ArmReach then
  ```
- Fix direction: Give the server slack: accept a gap of about 0.5 to 0.8 of `1/SendRate`, or use a small token
  bucket. Alternatively, send under the rate on the client. Keep Delay at two send periods or more.
- Related: Handoff note for 1d (the server's gate).

### F2-07  FoodClient's own click path and Interact's click and check rules are a second, drifted rule set that only runs in the presence-tick window
- Severity: Medium
- Angle: Design
- Confidence: Likely (it depends on HandPresence setting HandOn as `HandRules.presence` and interfaces.md C2 describe)
- Where: FoodClient.client.luau:628-677 (`click`, its DropKey and TouchTap paths); Interact.luau:105-135 (`click`) and
  139-194 (`check`); HandRules.luau:151-156 (`presence`); the server side is in the Handoff notes
  (`studio/services/ServerScriptService/DalbitFood/FoodGrill.luau:256-263`, `Eat.luau:558-572`)
- Scenario: `click` returns at once while `Hand.ATTR.HandOn` is true. `HandRules.presence` turns the hand on whenever
  the player is seated at any table key, and on foot whenever they hold something (HeldKind, which a tool that's out
  sets) or a pickable item is in reach. So the branches of `Interact.click` that do anything can't be reached in
  normal play:
  - grill place, flip and take need a seat at a table;
  - bite and sip need HeldKind;
  - pour needs a held bottle;
  - the R DropKey needs something held.

  They can only fire in the 0.25 s or less (`Kit.Food.Hand.PresenceTick`) after sitting or picking up, before the
  server sets HandOn. They keep the legacy Act and Grill remotes live, and those are judged by `Interact.check`'s older
  rules, which have drifted from `HandRules`:
  - a pick needs a seat at that table, where HandRules allows a group pick on foot;
  - the server's Grill "take" checks neither `Grill.pickable` nor doneness, so a hand-made remote call lifts an uncut
    strip and skips the scissors rule the hand enforces.

  A maintainer who fixes a rule in HandRules has a second copy here that still answers.
- Evidence: FoodClient.client.luau:628-631 and HandRules.luau:151-155
  ```
  local function click(position: Vector2 | Vector3)
  	if handOn() then
  		return
  	end
  ...
  function HandRules.presence(seated: string?, itemsInReach: number, holding: boolean): (boolean, string?)
  	if seated ~= nil then
  		return true, seated
  	end
  	return HandRules.standingOn(itemsInReach, holding), nil
  ```
- Fix direction: retire the legacy client path (FoodClient's `click`, its R drop, TouchTap and `playAct`) and
  `Interact.click`. Keep the toast key, in FoodClient or the hand client. Then close the Act and Grill remotes' acts, or
  route them through HandRules (P9: stop requiring, don't delete).
- Related: docs/builders/b2.md "Hand client (6b3-A) findings for wave 1" ("FoodClient must stop its own clicks once
  the hand is live"); DIRECTOR-HANDOFF "Interact's constant tables" (a known item about Interact's names, not this
  duplication); F2-38
- Triage: The server Grill-take bypass it mentions is counted under F1-21 (the handler's owning file); this finding is the client's drifted rule set.

### F2-08  A cut strip's pieces are all drawn at a whole cut's size: no model builder reads PieceLen
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (no builder reading PieceLen is Confirmed; what the grill then looks like also depends on the server placing the cut pieces, in another scope)
- Where: studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau:146-160 (onSlab, the near meat on a grill slab); FoodRecipes.luau:470-494 (Piece, a taken piece on a plate, full and simple); FoodMeat.luau:367-379 (slab, the server's one Part per piece and the far look). Related sites in other scopes are in the handoff notes: FoodGrill mirrorPlace/mirrorUpdate, FoodGrillHand.placeStrip, GrillCuts.split.
- Scenario: Grill v2 (README section 31, Kit.Food.Grill.Strip) lays an order as two strips. Each strip takes 4 grate slots and is cut 3 times with the scissors into 4 bites. `Grill.encode` publishes each piece's share of its strip as `PieceLen` (Grill.luau:370), but no model code reads it. The server's slab is always `cut.L` long, and the client's near meat is always a whole `FoodModels.meat` of the cut. So a raw strip (4 slots) is drawn the size of one bite, and every cut makes another full-size piece.
  On the server, `FoodGrillHand.placeStrip` never passes an axis, so `GrillCuts.split` gives both halves the strip's own position. `mirrorUpdate` leaves the old slab where it was, and `mirrorPlace(other)` builds the new one at that same point. After a player's 3 cuts, 4 full-size slabs sit on top of each other. Each gets its own seeded meat on every near client, so the strip reads as a ragged, z-fighting heap rather than 4 bites. A pick takes the top one.
  A taken piece laid on a plate (the `Piece` recipe) is also full length. NPC cuts (no position, FoodGrill.luau:318) land on free grid spots instead, so they look like whole pieces.
- Evidence: FoodRecipes.luau:151-156 and FoodMeat.luau:373
  ```
  local cutKind = T.CutKind[piece.cls]
  ...
  local built = FoodModels.meat(parent, 0, 0, 0, 0, cutKind, opts)
  p.Size = Vector3.new(cut.L, Kit.Food.Detail.SlabT[cutKind], cut.W)
  ```
- Fix direction: Give `FoodMeat.slab` and `FoodMeat.meat` a length share (scale `cut.L` by `piece.len` × the strip's length), read `PieceLen` in `onSlab` and the `Piece` recipe, and rebuild the near meat when `PieceLen` changes. Have the server lay the cut halves apart (pass an axis to `placeStrip`, and move or resize the old slab in `mirrorUpdate`).
- Related: handoff notes (FoodGrill.luau:180-190, FoodGrillHand.luau:227, GrillCuts.luau:91-94); b2.md "Grill v2 choices to confirm with the director" (lists the cut rules, not their look).
- Triage: Server sites of the same defect: FoodGrillHand.luau:227 (placeStrip passes no axis), FoodGrill.luau:180-190 (mirrorUpdate never moves or resizes a cut slab) and ReplicatedStorage/DalbitFood/GrillCuts.luau:91-94 (split returns the unsplit position for both halves).

### F2-09  A table that comes near builds all its full detail in one frame, and so does every other table that swaps at the same scan
- Severity: Medium
- Angle: Efficiency
- Confidence: Likely (the code builds everything synchronously; the size of the hitch depends on the engine's cost per part, which can't be measured here)
- Where: studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau:337-377 (scan), 108-135 (build)
- Scenario: Every ScanSeconds (0.5 s), `scan` rebuilds every record whose near or far state changed, in one loop, with no yield or budget. A fully set 6-top is about 1,570 parts (DECISIONS b22-f10). One thick-cut meat plate alone is about 210 parts (4 pieces × 51, plus the stone), and a banchan dish 55 to 80. Every grill table within 50 studs swaps together, all in one frame, whenever the player:
  - joins (they spawn on the main floor);
  - steps out of a lift onto a floor;
  - walks into the dining hall.
  On the main floor that is several tables, so thousands of `Instance.new` calls, each with property writes, land in one frame on every client, phones included.
  The same first scan also builds a simple model for every entry of every other table on every floor, and at street level too: the brief asks for "a simplified version for farther tables in view".
- Evidence: TableDetailClient.client.luau:359-364
  ```
  -- only an entry whose state swapped is built again
  for _, rec in records do
  	if rec.full ~= nearOf(rec) then
  		build(rec)
  	end
  end
  ```
- Fix direction: Queue the swapped records and build them under a per-frame part or time budget, nearest table first. Skip simple models for tables on other floors, or far out of view.
- Related: brief 22 item 22 (the spec of the near and far swap); DECISIONS b22-f10 (only the part count was accepted, not a frame cost).

### F2-10  Seated on a seat that belongs to no table while the hand is on, the client puts the hand on the nearest table anywhere in the place
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: `DF/HandScene.luau:145-168` (keyFor: the nearest spot of any table, with no distance bound); `DF/HandClient.client.luau:694-703, 723`; server side `SF/EatWorld.luau:73-77` (seatKey nil for a seat Tables doesn't know) and `SF/HandServer.luau:436-446` (HandOn stays on while holding)
- Scenario: A player with a soju glass tool out (HeldKind set, so HandOn is on and HandKey is unset) sits on a
  lift-hall bench (`studio/build/Build/Circulation.luau` benches) or a street bench. `start` finds no HandKey but a
  seat, so `keyFor` returns the table with the nearest spot, at any distance, even a restaurant table 600 studs above
  a street bench. The scene and its frame are that table's. Aiming toward that table's plane lights its top outline,
  spots and ghost (`HandTools.hover`). A click there becomes a put back, which the server refuses for Reach, instead of
  the bite brief 37 answer 101 promises ("Eat anywhere seated: loungers, benches"). The fallback was meant for the
  moment before HandKey reaches the client at a real table seat.
- Evidence: `DF/HandClient.client.luau:696-698` and `DF/HandScene.luau:160-161`:
  ```
  	local key: string? = if type(named) == "string" then named else nil
  	if key == nil and seat ~= nil then
  		key = HandScene.keyFor(root, seat, T)
  				local d = (p.Position - rootPart.Position).Magnitude
  				if d < bestD then
  ```
- Fix direction: Accept only a table whose spot names the seat, or bound the fallback by `Kit.Food.Eat.Reach`.
  Otherwise treat the seat as on foot (the HandStand scene).
- Related: brief 37 answer 101.

### F2-11  On foot, a right-click with a food tool out lays the tool on the nearest table spot (a cooked piece onto the grill) instead of putting it away, as it does seated
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: `DF/HandClient.client.luau:595-608`; `DF/HandStand.luau:83-100`; `SF/Eat.luau:306-319` (handPlace with a tool out: a Grill spot is `tools.grill`, else `tools.putBack`); `SF/Eat.luau:321-327` (seated Return = `putAway`); `SF/ToolHold.luau:225` (HeldKind is the tool's kind)
- Scenario: Standing by their own grill table with a cooked samgyeopsal piece tool out, the player right-clicks (or
  quick-flicks the camera, F2-35). `heldState` reads the tool's HeldKind (Piece). `HandStand.putBack` picks the
  nearest free spot within Eat.Reach (12 studs) that takes a Piece, a Plate or the Grill, and sends Place. The server
  routes a Grill spot to `tools.grill`, so the piece goes back on and can burn. Seated, the same right-click sends
  Return, which puts the tool away. Brief 37 answer 51 makes putting away the number key or the slot. The two
  postures disagree, and the on-foot one moves food the player carries.
- Evidence: `DF/HandClient.client.luau:598-604`:
  ```
  	if not l.standing then
  		send(l, HandIntent.back(held))
  		return
  	end
  	local intent = HandStand.putBack(held, s.spots, s.standing, { x = at.X, z = at.Z }, s.spotKey, s.spotId)
  ```
- Fix direction: With a tool out (`tools.holdsTool`), make a right-click send Return (put away) in both postures, or
  do nothing.
- Related: F2-35.

### F2-12  The pick-up clink or tap is keyed by the Tool's name, so it plays only for the first item of each kind in a session
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: `DF/HandTools.luau:461-479`; `SF/ToolWorld.luau:261` (each Tool is named by its item key)
- Scenario: The player picks a soju shot glass and hears the clink. Every later shot glass they pick that session,
  each a new Tool named the same item key, plays nothing, and the same goes for every second piece of the same meat.
  Brief 37 answer 33: "a clink for glasses and cups, a tap for food on pick-up and put-back, nothing on a switch".
  `heard` was meant to tell a pick-up from a switch.
- Evidence: `DF/HandTools.luau`:
  ```
  469			local t = if child:IsA(ROBLOX.Tool) then toolOf(character, A.Kind) else nil
  470			if t == nil or t ~= child or heard[t.Name] == true then
  471				return
  472			end
  473			heard[t.Name] = true
  ```
- Fix direction: Key `heard` by the Tool instance (cleared on its Destroying), or play the sound from the HandResult
  of a Pick that made a tool.
- Related: brief 37 answer 33.

### F2-13  Dead targeting and act branches left from the head click and feeding, and contracts that still describe them
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - `DF/HandIntent.luau:87-89`: the mouth's Eat and Swig. No caller sets `hit.mouth`.
  - `DF/HandIntent.luau:102-106`: Feed. `SF/Eat.luau:166-168`: "Eat and Feed have no row", so the server answers
    Gone.
  - `DF/HandIntent.luau:114-115` and `DF/HandClient.client.luau:545`: `hit.full` is never true, because
    `heldUnder` and `HandStand.target` only return spots with room (`Spots.nearest` and `spotUnder` filter by room).
  - `DF/HandTarget.luau:106-123, 174-213`: `pick`, `nearEdge`, `atNearEdge` and `mouth` are used only by tests.
  - `DF/HandTap.luau:23-49`: `rayGap` and `onSelf` are unused.
  - `DF/HandGlow.luau:60-62`: `mouthLevel` is unused.
  - `DF/HandOutline.luau:68, 93-95`: a third Highlight is made for every hand for `mouth`, which is never called.
  - Kit.Food.Hand MouthRadius, MouthBand, TapHead and TapBody are read by nothing at run time.
  - Stale text:
    - `DF/HandTarget.luau:10-11` ("HandClient targets with under, heldUnder and atNearEdge");
    - `DF/HandIntent.luau:5-7` ("at your mouth ... food on another diner feeds them");
    - `DF/HandClient.client.luau:41, 101` ("the hand's server side is 6b3-B's: until it exists", also printed in the
      warning);
    - `studio/Workspace.README.lua:6223-6225` ("Put the cursor on your own head ... (on a phone, tap your
      character); on another diner it feeds them"), against brief 37 answers 7 and 8.
- Scenario: A maintainer reads README §31 or HandIntent and expects a head click to eat and a click on a tablemate
  to feed. Neither works. A hand-held leaf or strip clicked on a diner sends a Feed the server always refuses. The
  hand also carries an always-false `hit.full` path that looks like answer 138's implementation, although answer 138
  actually holds because full spots are never chosen.
- Evidence: `SF/Eat.luau:167`: `-- EatDrinks'; Dip and Wrap EatFood's. Eat and Feed have no row (brief 37 answers 7, 8): a bite is the tool's Use. A`, and `DF/HandIntent.luau:102-104`:
  ```
  	if hit.diner ~= nil and not Hand.isDrink(kind :: Hand.ItemKind) then
  		local i = act(A.Feed)
  		i.diner = hit.diner
  ```
- Fix direction: Remove the mouth, feed and `full` branches and the unused helpers, along with their tests and Kit
  values (or mark them retired per P9). Bring HandTarget's and HandIntent's headers and README §31 "Eating" up to
  brief 37.
- Related: brief 37 answers 7, 8, 138.

### F2-14  DalbitFood/Scope is a second copy of DalbitShared/Scope, still required by the whole food system
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: `DF/Scope.luau:1-72`, the same code as `studio/services/ReplicatedStorage/DalbitShared/Scope.luau:1-76` (only the header differs). Required by `DF/HandClient.client.luau:71`, `DF/HandTools.luau:61`, `DF/FoodClient.client.luau:54`, `DF/Hotbar.client.luau:46`, `DF/HotbarModel.luau:34`, `DF/MenuCard.luau:43`, `DF/PlaceCard.luau:21`, and through `SF/Eat.luau:522` the food server's ToolServer, ToolWorld and ToolDrop. Other systems use the shared copy.
- Scenario: rules.md P8 names `DalbitShared.Scope` ("from 6b3-b2's DalbitFood/Scope.luau") as the one helper, and the
  rules say "No duplicated helpers". A fix to one copy (for example, making `clean` survive an item that throws, which
  today aborts the remaining releases) won't reach the other. Only the shared copy has a test
  (`DalbitShared/tests/scope.luau`). There is no drift yet.
- Evidence: `diff DF/Scope.luau DalbitShared/Scope.luau` shows only header lines 11-15. The food copy's header reads
  `-- ModuleScript at ReplicatedStorage.DalbitFood.Scope. Mirror of studio/services/ReplicatedStorage/DalbitFood/Scope.luau.`
- Fix direction: Point the food requires at `../DalbitShared/Scope`, as DalbitCeleb and HousePrompts do. Leave the old
  file unrequired (P9).
- Related: none known.

### F2-15  Another diner's arm side is fixed at their first sample: a LEFT-HANDED switch shows on the wrong arm to others
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Confirmed
- Where: `DF/HandClient.client.luau:869-902` (otherOf reads the owner's LEFT-HANDED attribute once)
- Scenario: A tablemate turns LEFT-HANDED on in SETTINGS while seated. Their own client rebuilds its rig (`watch`
  listens to the attribute). On every other client, that diner's Other keeps the right-arm IK chain and carry side
  until their HandOn goes false. Others see the right arm reach while the tool's hold pose and gestures play on the
  left (ToolAnim left keys, answer 82).
- Evidence: `DF/HandClient.client.luau:874-876`:
  ```
  	local owner = Players:GetPlayerFromCharacter(character)
  	local left = if owner ~= nil then owner:GetAttribute(T.LeftHandedAttr) else nil
  	local rig = HandRig.new(character, HandArm.chain(T.Arm, left), T)
  ```
- Fix direction: In otherOf's scope, listen to the owner's LeftHandedAttr and drop the Other, so the next sample
  rebuilds it on the right arm.
- Related: brief 37 answer 82.

### F2-16  The MENU list is still sized in pre-card item rows: on a phone it is shorter than one card, and on desktop the second card row is cut
- Severity: Low (reviewer said Medium; changed after verification)
- Angle: UX and HUD
- Confidence: Confirmed. Worked out from the quoted code and Kit, at the screen sizes tests/menulayout.luau uses.
- Where:
  - MenuLayout.luau:160-164: the fit counts V.RowHeight rows.
  - MenuLayout.luau:12-14: the header says "whole rows (RowHeight, RowGap) ... never a cut row".
  - studio/build/Kit.luau:12310-12312: the comment on Kit.Food.Menu.Card.PictureHeight.
  - Kit.luau:10650-10655: ListRows, MinListRows, RowHeight.
  - README §31 "Ordering": "the item list and the orders' window show whole rows only".
  - tests/menulayout.luau:290-292: the test accepts the phone's MinListRows aim.
- Scenario:
  - Each MENU card is 180 GUI units tall: 8 + picture 76 + 8 + name 20 + English 16 + 8 + footer 36 + 8.
  - The fit still counts 48-unit item rows (RowHeight 12 Units).
  - Phone, 844x390: topbar 58, scale 0.7, room 442 units. No fit step reaches a card row, so the fit falls back to MinListRows = 2 rows = 104 units. The player sees the top 58% of the first card. The stepper and its "n / 10" readout sit at y 136-172, so they are never in view. No scroll position shows a whole card.
  - Tall desktop: ListRows 6 = 328 units. The second card row needs 372, so its steppers are cut off at the bottom.
  - The Kit comment claims the opposite.
- Evidence: MenuLayout.luau:163-164
  `local rows = math.clamp(math.floor((maxH - fixed + V.RowGap) / (V.RowHeight + V.RowGap)), 1, V.ListRows)`
  `local listH = L.list(rows)`
  Kit.luau:10650-10655 (lines 10650, 10652, 10655)
  `-- the picture's height: two cards a column, RowGap apart, fill the item list's ListRows on a tall screen`
  `PictureHeight = 19 * Kit.Display.Unit,`
- Fix direction: fit in card rows (cardH + RowGap, plus the grid's ring padding), with a phone fallback that keeps one whole card. Then fix the Kit comment, the header and README §31, and assert this in menulayout.luau (menucard.luau:137 only prints it).
- Related: brief 36 answers 22 and 24; brief 22 item 39.
- Verification: OVERSTATED by an independent re-read. Arithmetic redone: card 180, phone list 104 (as claimed), but no phone layout can hold a whole card even fully folded (room 142), and rows on phones is the designed, tested aim (tests/menulayout.luau:286; brief 36 answer 22 promises a whole card on desktop only); the list scrolls, so the stepper can be scrolled into view. Real defects: the Kit comment, the 'never a cut row' header and wasted room. Citation fix: the PictureHeight comment is at Kit.luau:12310-12312, not 10650-10655. Also missed: with YOUR ORDERS open on a phone the list drops to 1 row (48 units).

### F2-17  ORDER's limits other than the open-items caps stop the basket silently: + stays live and nothing says why
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: MenuBasket.luau:64-70; MenuBasket.luau:123-125; MenuData.luau:678-680; MenuRows.luau:153-160; MenuPanel.client.luau:209-215
- Scenario:
  - A table's basket reaches 8 kinds (MaxLines) or 24 items (MaxPerOrder).
  - The 9th kind's + or a tap on its picture does nothing. Plus still looks enabled, because its max is MaxPerItem (10), and the count snaps back.
  - Only the open caps get words on ORDER (HeldWord<Reason>), so nothing tells the player why.
- Evidence: MenuBasket.luau:66-69
  `return count(key) < maxItem`
  `and total < maxOrder`
  `and (items[key] ~= nil or MenuData.lines(items) < maxLines)`
  `and (open == nil or MenuData.full(total + 1, open, V) == nil)`
  MenuData.luau:679 `return MenuData.full(math.max(MenuData.total(basket), 1), open, V)`
- Fix direction: give the basket's own limits a held reason; Kit.Food.Menu.Notice already words TooMany and TooManyLines. Disable + on a card the basket can't take.
- Related: brief 22 item 30.

### F2-18  MenuPanel types its fifteen sibling modules as any, so strict mode checks none of those calls
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: MenuPanel.client.luau:99-116; also V: any at 137, items: { any } at 154, rows: any at 204; MenuRows.luau:77 (cards: any)
- Scenario:
  - Every sibling is required through module() -> any, so luau-lsp checks no call across those boundaries. For example, MenuSend.titleBox takes 8 positional numbers and nothing checks them.
  - This is the workaround rules.md forbids. The gate's `:: any` count can't see a `: any` return annotation.
  - The same file already uses the typeof cast for MenuParts, EdgeSlot and HudText.
- Evidence: MenuPanel.client.luau:99-103
  `local function module(name: string): any`
  `return require(folder:WaitForChild(name))`
  `local MenuData = module(NAMES.MenuData)`
- Fix direction: use require("./X") or the typeof(require(...)) cast.
- Related: theme T2.

### F2-19  The panel's connection list grows with every respawn and every meal, and old characters' signals stay connected
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Confirmed for the growth. Likely for keeping old characters alive: PlayerCharacterDestroyBehavior isn't set.
- Where: MenuPanel.client.luau:147-150, 478-490 and 285-292; MenuOrderRules.luau:191-197 with MenuState.luau:87 (lastState)
- Scenario:
  - Each character adds 3 humanoid connections to the script-lifetime list, and each Dine folder adds 1. None is ever disconnected.
  - If an old character is only unparented, those connections keep it alive.
  - S.lastState keeps every order id for the session.
  - This goes against P8.
- Evidence: MenuPanel.client.luau:482-484
  `local humanoid = character:WaitForChild(NAMES.Humanoid) :: Humanoid`
  `own(humanoid:GetPropertyChangedSignal("SeatPart"):Connect(leftSeat))`
  `own(humanoid.Seated:Connect(leftSeat))`
- Fix direction: give each character and each Dine folder its own Scope, and prune lastState.

### F2-20  TabletScreenClient listens to every descendant added anywhere in Workspace, for the whole session
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: TabletScreenClient.client.luau:170-174
- Scenario: to find a folder two levels down, the client runs a callback for every streamed part, NPC accessory, food entry and effect, on every client, all session (about 250,000 parts with streaming).
- Evidence:
  `local _workspaceAdded = workspace.DescendantAdded:Connect(function(d)`
  `if d.Name == T.TabletsFolder or d.Name == E.WorkspaceFolder then`
- Fix direction: watch workspace.ChildAdded, then the food folder's ChildAdded.
- Related: theme T3.

### F2-21  Kit.Display and HudText names are retyped as literals across the Menu modules, though the owners' tables exist
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: MenuChrome.luau:27-29, 78, 80, 121-122; MenuShell.luau:44, 196; MenuCard.luau:48-49, 128-130, 151-154, 309-310; MenuPanel.client.luau:156, 160; MenuGlyphs.luau:93
- Scenario:
  - These files read look("RingWidth"), look("Button"), look("Led") and so on, and copy HudText's names ("Rest", "Primary", "Label", "Panel").
  - HudLook.Name and HudText.Role, RingRole, Size and PlateRole are the owners' tables; MenuParts already uses HudLook.Name.
  - After a rename, look() quietly returns nil.
  - This breaks P2.
- Evidence: MenuCard.luau:48-49
  `local RING_REST = "Rest" -- Kit.Display's ring role at rest`
  `local PRIMARY, SECONDARY, LABEL_SIZE = "Primary", "Secondary", "Label" -- HudText's role and size names`
- Fix direction: use HudLook.Name.* and HudText.*, and make MenuChrome's Ring, Role and Size tables aliases of HudText's.

### F2-22  Interact.limiter is a drifted copy of DalbitShared.Limiter: weak-keyed and silent, yet it's the food server's rate limit
- Severity: Low
- Angle: Design
- Confidence: Confirmed (the drift); Speculative (an entry lost to garbage collection while its player plays)
- Where: Interact.luau:196-220 (and its header at 22, which omits `forget`); the users are
  `studio/services/ServerScriptService/DalbitFood/HandServer.luau:121`, `ToolServer.luau:241`, `EatHold.luau:164` and
  `EatFood.luau:822`, and on the client HandClient.client.luau:218, HandTools.luau:148 and FoodClient.client.luau:497;
  the shared helper is `studio/services/ReplicatedStorage/DalbitShared/Limiter.luau:31-55`
- Scenario: the house rule (rules.md "Remotes trust nothing", P3) is the shared `Limiter`. It is strong-keyed, has
  `forget` on leave, and warns once for an act with no gap. The food remotes still use Interact's older copy instead,
  which is weak-keyed (`__mode = "k"`) by Player or character and refuses an unknown act silently. So:
  - an act added to a remote whose gap is missing from Kit is dropped with no warning, on both client and server
    (FoodClient's `send` returns quietly);
  - a weak-keyed table keyed by Instance wrappers can lose an entry while its object is still in play, which resets
    that sender's rate record. This is the bug class rules.md and b2.md name.
- Evidence: Interact.luau:197 and 201-202
  ```
  local last: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
  ...
  	if gap == nil then
  		return false
  ```
- Fix direction: have every caller use `DalbitShared.Limiter.new(gaps, say)` (strong keys, warn on unknown, `forget` on
  PlayerRemoving or character removal), then retire `Interact.limiter`.
- Related: docs/builders/b2.md open item "Weak-keyed Instance tables remain in DalbitFood (... HandServer ...)". This
  finding is the shared rate limiter itself, keyed by Player, and its duplication of the house helper.

### F2-23  The toast clink is cut about a second short: its carrier's life counts from the cue's arrival, not from the clink
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: FoodClient.client.luau:709-711 (the carrier is destroyed `E.Clink.life` after it's made) and 743-750 (it's
  made on arrival and plays at the cue); `studio/build/Kit.luau:10937` (ToastLead 1.5) and 10950-10954 (a 3.6 s take,
  life 4); the lead comes from `studio/services/ServerScriptService/DalbitFood/Eat.luau:456`
- Scenario: a table toasts. The cue reaches each client about `ToastLead` (1.5 s) before it's due. FoodClient makes
  the clink's carrier at once and schedules its destruction 4 s later, but plays the clink at the cue. The 3.6 s
  "Glass Tinks" take is destroyed about 2.5 s into play, so its ring is cut off. Kit's own comment says life is meant to
  run "past the 3.6 s take". A cue with a lead of 4 s or more plays no clink at all, because `sound.Parent` is nil by
  then.
- Evidence: FoodClient.client.luau:709-711 and 744
  ```
  task.delay(E.Clink.life, function()
  	carrier:Destroy()
  end)
  ...
  task.delay(math.max(0, cue - workspace:GetServerTimeNow()), function()
  ```
- Fix direction: schedule the carrier's destruction from the cue (`cue - now + Clink.life`), or destroy it on the
  AudioPlayer's `Ended`.
- Related: none

### F2-24  The hotbar loses the player's slot order on every respawn or tool reissue
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: Hotbar.client.luau:476-491 (`resync` keys slots by Tool instance); HotbarRules.luau:144-159 (`sync`);
  `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:30-34` (respawn and heal give "a new Tool in the new
  Backpack")
- Scenario: a player drags their soju glass to slot 1 and their wrap to slot 2 (answer 43), with a hole left after
  eating. They fall off a ledge and respawn, or a heal replaces a lost Tool. Every carried item comes back as a new
  Tool instance. `sync` drops every old slot and refills the new Tools from the left in the Backpack's child order
  (lines 155-157). The arrangement and the holes are gone, and the number keys now pick different items. Answer 10
  keeps the tools through a respawn; nothing keeps their places.
- Evidence: HotbarRules.luau:150-154
  ```
  for i, item in slots do
  	if held[item] == true then
  		out[i] = item
  	end
  end
  ```
- Fix direction: key slots by the carried item's id (the Tool's `Kit.Food.Tools.ToolAttr.Id`, which the server sets
  from the entry), so a reissued Tool takes its old slot.
- Related: none

### F2-25  FoodClient overrides two other owners' writes and restores them with a copy of their rule
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: FoodClient.client.luau:359-375 (it writes the emitters' `Rate` and the fader's `Volume` every frame, then
  "restores" them); `studio/build/Build/SeatResponse.server.luau:98` (the server tweens the same fader's Volume);
  `studio/build/Build/Ambient.client.luau:234` (Ambient sets the emitter's Rate as it switches it on)
- Scenario: the table's sizzle fader belongs to SeatResponse, which eases it between rest and seated. The smoke
  emitter's Rate belongs to Ambient's `puffLook`. FoodClient writes both every frame while pieces cook. When the last
  piece goes, it puts them back with its own copy of SeatResponse's rule (`occupied(f.seats)`, any seat of the model)
  and snaps the value instead of easing it. If either owner changes its value or rule (a rest level per room, or the
  private-room grill smoke that DIRECTOR-HANDOFF's open item plans), FoodClient's restore disagrees until the owner
  writes again.
- Evidence: FoodClient.client.luau:371-374
  ```
  local fader = f.fader
  if fader ~= nil then
  	fader.Volume = if occupied(f.seats) then SIZZLE_SEATED else SIZZLE_REST
  end
  ```
- Fix direction: drive the lift as a separate layer, such as a second AudioFader in the wire or a multiplier attribute
  the owner applies. Or have the owners expose the rest value, so FoodClient never has to recompute it.
- Related: F2-04

### F2-26  The stew pot's bubbles are tagged and configured for a client animator that doesn't exist
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: FoodPot.luau:143-155 (and its header, lines 4-5 and 23-24); `studio/build/Kit.luau:10335` (`Tag =
  "FoodStewBubble", -- the client animates the parts carrying this tag`)
- Scenario: every stew pot built (TableDetail's near model, trays and held copies) makes `Bubble.Count` (14) bubble
  parts. Each gets four attributes and the `FoodStewBubble` tag, "for the client" to swell and burst them. No script
  reads that tag or those attributes: a grep of `studio/` for the tag, and for readers of `BaseR`, `Period` and
  `Phase`, finds only FoodPot's writes. So the "bubbling ttukbaegi" sits still, and each build pays for 14 tag and
  attribute writes that nothing uses.
- Evidence: FoodPot.luau:150-154
  ```
  p:SetAttribute(ATTR.BaseR, r)
  p:SetAttribute(ATTR.Rise, bv.Rise)
  p:SetAttribute(ATTR.Period, bv.Period[1] + rng:NextNumber() * (bv.Period[2] - bv.Period[1]))
  p:SetAttribute(ATTR.Phase, rng:NextNumber())
  CollectionService:AddTag(p, bv.Tag)
  ```
- Fix direction: add the animator, a CollectionService reader on a slow beat that respects REDUCE MOTION. Or stop
  tagging, and correct the FoodPot header and the Kit comment.
- Related: F2-03

### F2-27  Stew's "ClearPot once" doesn't survive its own encode and decode
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: Stew.luau:24 (the header), 138-145 (`step`), 147-150 (`encode` leaves out `clearRaised`) and 158-164
  (`decode` sets it false); the caller is `studio/services/ServerScriptService/DalbitFood/EatFood.luau:236-262`
  (`potOf` decodes from attributes on every use, `potCheck` keeps its own `s.potPosted` guard)
- Scenario: the contract promises ClearPot "once, the first time the pot needs clearing". But the pot is stored only as
  attributes, and `decode` resets `clearRaised`. So every `Stew.step` on a scorched pot reports ClearPot again. The
  only caller survives this because it keeps a separate `potPosted` flag. A second caller that trusts the header would
  post the job every time.
- Evidence: Stew.luau:149 and 163
  ```
  	return { [A.Level] = pot.level, [A.At] = pot.at, [A.On] = pot.on, [A.Scorched] = pot.scorched }
  ...
  		clearRaised = false,
  ```
- Fix direction: encode `clearRaised` (add a `Stew.ATTR.Cleared`), or reword the contract to "ClearPot whenever it
  needs clearing; the caller dedups".
- Related: none

### F2-28  FoodTone and FoodPot miss the code-quality rules: no `--!strict`, untyped APIs, literal role and attribute names
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: FoodTone.luau:1 (no `--!strict`), 45-56 (an untyped `tones`), 79-92 (the roles "tone", "fat", "sear" and
  "glaze" as literals), 110-114 and 135-139 (the attribute names "Fat_Color", "MarbleMix", "Sear_Mix" and the rest,
  spelled out twice); FoodClient.client.luau:86 (`TONE_ROLE = "tone"`, a third copy); FoodPot.luau:25-26 (`options:
  any?`, `opts: any`, returns `any`)
- Scenario: FoodTone is the colour ramp the server's FoodModels and every client share. Its role names and attribute
  keys are typed out in `part`, in `publish`, in `fromAttributes` and again in FoodClient. A rename in one place errors
  at run time, in `FoodTone.part`'s `error("no role")` or in a nil `Fat.Color:Lerp`, and nothing catches it
  statically. FoodPot's `any`-typed options and return leave the stew pot's callers unchecked.
- Evidence: FoodTone.luau:79-83
  ```
  function FoodTone.part(tones, class: string, role: string, stage: string, fraction: number?)
  	if role == "tone" then
  		local c, m = FoodTone.tone(tones, class, stage, fraction)
  		return c, m, 0
  	elseif role == "fat" then
  ```
- Fix direction: put FoodTone under `--!strict` with an exported `Tones` type, a frozen `FoodTone.ROLE` table and one
  table of attribute keys that `publish` and `fromAttributes` both use. Have FoodClient read `FoodTone.ROLE.Tone`.
  Type FoodPot's options and its returned record.
- Related: none

### F2-29  Dead modules and functions with live-looking contracts: PlaceWorldText, FoodModels.note and setNote
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - studio/services/ReplicatedStorage/DalbitFood/PlaceWorldText.luau:1-79: nothing requires it.
  - FoodDevices.luau:172-234 (note, setNote), re-exported at FoodModels.luau:35 and 99. Only tests/foodmodels.luau:194-198 calls them.
  - FoodDevices.luau:158-170 (tabletStand): no caller, waiting on the deferred F5.
  - Kit.Food.Models.TabletNote: read only by note and setNote.
- Scenario: PlaceWorldText's header says the place and tablet labels are made there, "instead of through HudText (which draws screen text only)". PlaceClient now draws them through HudText.Face.World, and nothing requires PlaceWorldText. interfaces.md ("Shared pure modules": note and setNote, the tablet's note) and FoodState.luau:30 still describe a server note on the tablet. C8 says "the server writes no note on the screen", and TabletScreenClient draws the screen. A maintainer fixing the tablet's or a label's text will edit the wrong module.
- Evidence: PlaceWorldText.luau:3-5
  ```
  -- the switch note, the way-back disc and its caption. In-world displays keep the house sign type (Kit.Display.LabelFont
  -- at LabelFontWeight), not the screen HUD's face, so these labels are made here instead of through HudText (which
  -- draws screen text only). The colour is Kit.Display.Led, the transparency a text role's (Kit.Display's
  ```
- Fix direction: Retire PlaceWorldText (P9: leave the file, mark it retired in its header) and note/setNote, along with their test lines and Kit.Food.Models.TabletNote. Update interfaces.md's FoodModels list. Keep tabletStand, labelled as waiting for F5.
- Related: brief 31 lines 680-681 ("Keep prompts for now": F5 deferred).

### F2-30  The model and recipe family breaks the type and names rules: four modules not strict, `type Inst = any`, `:: any` on a require, literal slot and attribute names
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where:
  - No --!strict (beyond the two files hud-food L3 already lists): TableDetail.luau:1, SettingModels.luau:1, SettingRecipes.luau:1 and PartyClient.luau:1.
  - TableItems.luau:53-56 (`type Inst = any`, with a reason, the offline analyzer having no Roblox types, that went stale with luau-lsp) and :85 (`require(...) :: any` on Kit).
  - Literal names: SettingRecipes.luau:77 (the chopsticks flair slot "Chopsticks", a copy of Kit.Food.Setting.Slots[1], while the tongs use S.TableSlot), and SettingRecipes.luau:75-109 (attrs.Pivot, attrs.Seed, attrs.FlairId, where FoodRecipes uses Kit.Food.Detail.Attr).
  - TableDetailClient.client.luau:26-33 and :340 ("DalbitShared", "Kit", "TableDetail", "FoodRecipes", "Grill", "HumanoidRootPart") and :262-323 (the kinds "entries" and "slabs").
  - SeatMenuClient.client.luau:15, 59-60 ("Humanoid", "SeatPart").
- Scenario: If Kit renames the chopsticks slot or the Detail attribute names, SettingRecipes keeps reading the old names. A diner's chopsticks flair and the setting's pivots then go silently wrong, and nothing fails: `wear` with an unknown slot just returns nil. Because `Inst = any` covers every Instance in TableItems (the one writer of entries), the gate's strict analysis checks none of its Instance calls.
- Evidence: SettingRecipes.luau:77 and TableItems.luau:55, 85
  ```
  flairOver(TableDetail, "Chopsticks", attrs, built.chopsticks)
  type Inst = any
  kitCache = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit")) :: any
  ```
- Fix direction: Add a ChopsticksSlot beside CupSlot and PlateSlot in Kit.Food.Detail, and read the attrs by Kit.Food.Detail.Attr. Move the four modules to --!strict. Type TableItems with Roblox's Instance types now that the gate has the definitions, and require Kit with the P5 typeof alias.
- Related: docs/reviews/2026-11-01-hud-food.md L3 (TableDetailClient and SeatMenuClient lack --!strict: known).

### F2-31  The MENU's JOIN press waits silently, and for ever, when PartyHud never binds
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitFood/PartyClient.luau:15-29
- Scenario: The MENU shows JOIN at a grill table whenever DalbitFood.PartyClient exists (MenuPanel.client.luau:198), and it always does: the module ships with DalbitFood. If PartyHud (studio/npc/client) errors before its bind at line 462, or hasn't loaded yet, a JOIN press sets `waiting = true` and does nothing visible, and every later press does the same. No warning is given. A late bind then opens the picker unasked. A second press before the bind doesn't toggle the picker, though the header says "a second press closes it".
- Evidence: PartyClient.luau:15-20
  ```
  function PartyClient.openJoin()
  	if opener then
  		opener()
  	else
  		waiting = true
  ```
- Fix direction: Warn once when a press finds no opener, and drop a waiting press after a short time. Better, let MenuPanel show JOIN only once a picker is bound (an isBound() check).
- Related: none.

### F2-32  Model-build warnings repeat on every rebuild, with no once-only or rate limit
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitFood/FoodSides.luau:307 (an unknown banchan food); FoodRecipes.luau:136 (a meat tone naming no material); TableDetailClient.client.luau:129 and :229 (a recipe or the meat on a slab erroring)
- Scenario: An entry rebuilds on every attribute change its recipe can't show (and a far one on every change). Every near or far swap and every flair registration rebuilds too. A bad entry therefore warns again on each sip, bite, DishLeft step or walk past, on every client. Rules: "warns ... rate-limited where it can repeat".
- Evidence: FoodSides.luau:307
  ```
  warn("FoodSides: no banchan food " .. tostring(opts.food) .. "; the morsel is drawn as a plated dish's")
  ```
- Fix direction: Use a warn-once keyed by the bad value, as EatHeldModel's warnOnce does, in FoodSides and FoodRecipes, and in TableDetailClient keyed by recipe and table.
- Related: none.

### F2-33  PlaceClient listens to every instance added anywhere in Workspace to spot two folder names
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau:589-593
- Scenario: workspace.DescendantAdded fires for every part this client gets or makes: streaming, NPC bodies and accessories, the club rig, and TableDetailClient's thousands of food parts on each swap (F2-09). PlaceClient runs a closure with two string comparisons for each one, all session long, only to notice Workspace.DalbitFood or its Tablets folder arriving once.
- Evidence: PlaceClient.client.luau:589-593
  ```
  local _workspaceAdded = workspace.DescendantAdded:Connect(function(d)
  	if d.Name == T.TabletsFolder or d.Name == E.WorkspaceFolder then
  		task.defer(watchTablets)
  	end
  end)
  ```
- Fix direction: Watch workspace.ChildAdded for the food folder, then that folder's ChildAdded for Tablets. Or use WaitForChild with a timeout in a spawned thread, and disconnect once found.
- Related: F2-09.

### F2-34  The tool gesture's track cache is weak-keyed by Animator, and a newly loaded track's Length is 0, so the busy window and the IK pause can be too short and tracks can be reloaded
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Likely (engine behaviour: Instance wrappers held only as weak keys can be collected while the Instance lives; `AnimationTrack.Length` is 0 until the asset loads)
- Where: `DF/ToolAnimPlayer.luau:53, 70-79, 122-125`
- Scenario: `tracks[animator]` is keyed by the Animator's Lua wrapper. Nothing else in Lua holds that wrapper (the
  hand keeps the character Model), so after a collection the entry can go. The next bite then loads another
  AnimationTrack on the same Animator, which repeats `LoadAnimation` and counts against Roblox's per-Animator track
  limit. A just-loaded track's Length reads 0, so on the first bite of a session, and after every lost cache entry,
  the busy window and the IK pause are only the server gap. A click during the gesture then starts another, which
  goes against brief 37 answer 25 ("a click during one is ignored").
- Evidence: `DF/ToolAnimPlayer.luau`:
  ```
  53	setmetatable(self.tracks, WEAK) -- weak-keyed: a gone character's Animator drops out
  122	local length = if track ~= nil then track.Length else 0
  123	local window = ToolAnim.window(length, ToolAnim.gapFor(use, E.Gaps))
  ```
- Fix direction: Key the cache in a strong table cleared when the character goes (HandTools already watches
  CharacterAdded). Take the window from a known length, or extend `untilClock` once `Length` becomes known.
- Related: b2.md open item "Weak-keyed Instance tables remain in DalbitFood (...)". That list names server modules
  only; this is a client instance of the same class.

### F2-35  The right-click "put back" test can't see a camera turn, so a quick right-drag returns or puts away what the player holds
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (Roblox's default camera locks the cursor in place while the right button turns the view, so the release position equals the press position)
- Where: `DF/HandClient.client.luau:644-656`; `Kit.Food.Hand.ReturnClickMove` (`studio/build/Kit.luau:11079-11082`, "a right drag turns the camera")
- Scenario: Seated with a raw strip in the tongs, the player flicks the camera with the right button in under
  0.3 s. The cursor didn't move on screen, so `(at - l.rightFrom).Magnitude` is 0 and `back` runs: the strip goes
  back. With a tool out seated, the flick puts the tool away; on foot it lays the tool on a table spot (F2-11).
  `rightAt` is also never cleared, so a right release within 0.3 s of an earlier recorded press counts, even when
  this press began over UI.
- Evidence: `DF/HandClient.client.luau`:
  ```
  645			l.rightAt, l.rightFrom = os.clock(), at
  653				local quick = os.clock() - l.rightAt <= T.ReturnClickTime
  654				if quick and (at - l.rightFrom).Magnitude <= T.ReturnClickMove and reaches(false) then
  655					back(l)
  ```
- Fix direction: Add up the MouseMovement `Delta` between the press and the release (InputChanged reports it while
  the cursor is locked) and compare that. Clear `rightAt` after each release.
- Related: F2-11.

### F2-36  Dipping is unreachable for players since picked pieces and wraps became tools
- Severity: Low
- Angle: Spec
- Confidence: Likely (assumes every Piece and Wrap pick is adopted as a Tool, as `SF/Eat.luau:283-293` does)
- Where: `DF/ToolIntent.luau:201-222` (no Dip branch: a Dip spot is `Full`); `DF/HandIntent.luau:107-111` (Dip only for a hand-held Piece or Wrap); `SF/Eat.luau:177` (the Dip row still exists)
- Scenario: Brief 31 (items 19 and 112, B3) and contract C2 let a diner dip a held piece or wrap in the dipping dish.
  Since brief 37, every picked Piece and Wrap becomes a Tool. With a tool out, the click goes to ToolIntent, where
  the Dip spot accepts nothing, so the intent is `none(W.Full)` and nothing happens. The Dip act, the Dipped
  attribute and EatFood's dip remain, but no player input reaches them. Brief 37 doesn't say dipping goes. This needs
  the user's answer.
- Evidence: `DF/HandIntent.luau:108-109` and `DF/ToolIntent.luau:217-219`:
  ```
  	if spot ~= nil and spot.kind == Spots.KIND.Dip and DIPS[kind] == true then
  		local i = act(A.Dip)
  	local landed, at = ToolIntent.landing(kind, hit.standing, spot, hit.at)
  	if landed == nil or at == nil then
  		return none(W.Full)
  ```
- Fix direction: Add a Dip intent to ToolIntent (a Piece or Wrap tool on a Dip spot sends the Hand remote's Dip, or
  a Tools act), or record that dipping went with the tools and retire the path.
- Related: brief 31 items 19 and 112; interfaces.md C2 "Dip".

### F2-37  A MENU opened while standing never closes when the player walks away
- Severity: Low
- Angle: Correctness
- Confidence: Likely
- Where: MenuPanel.client.luau:443 and 473-477. The server side that opens it: studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:167-170 (Setting.assigned and reach, seated or not).
- Scenario:
  - A grill diner whose place is held is standing nearby and presses the tablet prompt (brief 22 item 32).
  - The client records openSeat = nil, and leftSeat only closes when openSeat ~= nil.
  - The player walks off with the panel still open. It closes only when another edge panel opens, the prompt is pressed again, or the place's hold runs out and the server sends OpenMenu nil.
- Evidence: MenuPanel.client.luau:443 `openSeat = seatNow()`; :474 `if edge.isOpen() and openSeat ~= nil and seatNow() ~= openSeat then`
- Fix direction: when opened without a seat, close the panel once the player leaves the tablet's reach or sits anywhere. Or refuse a standing open on the server.
- Related: brief 22 item 35.

### F2-38  "LeftAlt and a click" never starts the toast; with a tool out it takes a bite or sip instead
- Severity: Low
- Angle: Correctness
- Confidence: Likely (it depends on HandOn, as F2-07 does)
- Where: FoodClient.client.luau:642-646 (the modifier is read only inside `click`, after the `handOn()` return at
  629-631); `studio/Workspace.README.lua:6230-6231`; FoodClient.client.luau:28-29 (header); Kit.Food.Eat.ToastModifier
  (`studio/build/Kit.luau:10942`)
- Scenario: the README says "The toast (T, or LeftAlt and a click)", and FoodClient's header says "ToastModifier held,
  a click starts the toast with any hand". A seated diner, or one with a drink tool out, holds LeftAlt and clicks.
  FoodClient returns because the hand is on. Nothing in the hand client reads the modifier: a grep for `IsKeyDown` or
  `Modifier` in HandClient, HandTools and ToolIntent finds nothing. So the click becomes the tool's sip or bite
  (brief 37 answer 17) or a pick. Only T works. The pure test `tests/interact.luau:125` passes because it drives
  `Interact.click` directly, which the game never reaches.
- Evidence: FoodClient.client.luau:642-646
  ```
  local intent = Interact.click({
  	seated = humanoid.SeatPart ~= nil,
  	near = near,
  	held = held(),
  	modifier = MODIFIER ~= nil and UserInputService:IsKeyDown(MODIFIER),
  ```
- Fix direction: either handle the modifier in the hand client's press, before tools and picks, by sending the Act
  toast, or remove the LeftAlt claim from the README, the header and Kit. Brief 37 answer 7 names only T.
- Related: F2-07

### F2-39  PlaceClient's label, card and away ring yield inside their draw (HudText.width), and a close or redraw during that yield is lost
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Likely (HudText.width calls TextService:GetTextBoundsAsync, which yields, at least while the face's font is loading. The orphan label also needs two place events to run during one yield: deferred signals, which deliver a SWITCH's Key and Seat changes together, would do it)
- Where:
  - studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau:265-307 (showLabelAt: dropLabel, then the measure at 277, then `label = mine` at 305)
  - PlaceClient.client.luau:248-251 (fadeLabel drops only the current label)
  - PlaceClient.client.luau:600-617 (onPlace sets shownKey and shownSeat only after showLabel returns)
  - PlaceClient.client.luau:427-443 (drawDisc: caption's measure at 418, then awayTimer.start at 442)
  - PlaceCard.luau:112-126 (show measures three times, then sets `card.Visible = true`)
- Scenario:
  1. A table SWITCH changes Dine's Key and Seat. If both changes reach onPlace while the first label's measure is yielding, two labels are built. `shownKey` is still the old key, and each call's `dropLabel` ran before anything existed. The second assignment to `label` orphans the first. The first label's fade thread then returns at `label ~= mine`, so "TABLE 14 | SEAT 2" and its brass link stay at full opacity over the mat for the rest of the session.
  2. The player sits in another chair at their own table and gets off again before the card's three measures finish. `closeCard` hides the card, then `show` resumes and sets it visible again. `open` is nil by then, so the 10 s timeout never closes it, and the card stays up until a button is pressed.
  3. The player stands and quickly sits back down. The away disc's caption measure yields, and the return's `drawDisc` runs `dropDisc` and returns. The first call then resumes and starts the away ring, world and screen-edge copy, which runs for the full 3-minute hold while the player is seated.
- Evidence: PlaceClient.client.luau:248-251 and 266, 277, 305
  ```
  task.delay(P.LabelFadeIn + P.LabelHold, function()
  	if label ~= mine then
  		return
  ```
  ```
  dropLabel()
  local textW = HudText.width(text, HudText.Size.Chip, nil, HudText.Face.World)
  label = mine
  ```
- Fix direction: Measure first, then re-check a draw epoch after the yield and give up if a newer draw or close came in. Or drop the previous label at assignment time rather than before the measure. Do the same for `card.show` (check `open` before showing) and for `drawDisc` (check Away again before `awayTimer.start`).
- Related: docs/reviews/2026-11-01-hud-food.md L4 (HudText.width now has a pcall but still yields).

### F2-40  The whole hand needs an R15 arm rig: without one the hand never starts, so the player can't pick anything
- Severity: Low
- Angle: Brittleness
- Confidence: Speculative (depends on the experience's avatar settings, which aren't in the repo)
- Where: `DF/HandClient.client.luau:723-727`; `DF/HandRig.luau:42-56` (one module-wide `warned` flag)
- Scenario: If the place allows R6, or a character arrives without `RightUpperArm` or `RightHand`, `HandRig.new`
  returns nil and `start` returns. There is no hover, no pick and no place. FoodClient stands down while HandOn, and
  tools come only from picks, so that player can't take food or drink at all. Only the first such character in a
  session warns, so later failures, the own character's included, are silent. Brief 35: "the IK arm is just a visual
  representation".
- Evidence: `DF/HandClient.client.luau`:
  ```
  723	local scene = HandScene.new(key, seat, T)
  724	local rig = HandRig.new(character, HandArm.chain(T.Arm, player:GetAttribute(T.LeftHandedAttr)), T)
  725	if scene == nil or rig == nil then
  726		return
  727	end
  ```
- Fix direction: Run the hand's targeting and acts with an optional rig (skip the IK calls when nil), and warn per
  character.
- Related: none known.

### F2-41  Every render measures each card's name again with a yielding call, and render is not safe when two overlap
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Speculative. It depends on GetTextBoundsAsync yielding after its font has loaded.
- Where: MenuRows.luau:143-146 and 223-241; MenuPanel.client.luau:352-357 and 271; studio/player/client/HudText.luau:369-385 (no cache)
- Scenario:
  - showItems clears the list, then calls HudText.width (GetTextBoundsAsync) once per card.
  - If a second render runs during a yield (a tab tap, or a gift result), its clear() sets grid to nil. The first render resumes, makes a new grid, and both renders' cards land in it: two categories mixed in one list.
  - Even without the race, 10 to 15 measures repeat on every render for names that never change.
- Evidence: MenuRows.luau:143-145
  `local function nameOf(item: MenuData.Item): MenuCardText.Name`
  `local nameW = HudText.width(item.name, MenuCardText.Size.Name)`
- Fix direction: measure each name once (memoise by key), or give render a generation token so a superseded build stops.
- Related: review L4.
- Triage: The repeat-measure half has the same fix as F6-30 (memoise inside HudText.width) and is counted there; this finding keeps the overlapping-render race.

### F2-42  A card spun by a finger may keep its RenderStepped turn running after the touch becomes a scroll
- Severity: Low
- Angle: UX and HUD
- Confidence: Speculative. It depends on whether the button still gets InputEnded once the ScrollingFrame takes the drag.
- Where: MenuCard.luau:247-278
- Scenario: Touch InputBegan starts the turn. If InputEnded never comes, the card spins until the next render, and several cards can be left spinning this way. REDUCE MOTION is only checked when a spin starts.
- Evidence: MenuCard.luau:268-270
  `scope:add(tap.InputBegan:Connect(function(input: InputObject)`
  `if input.UserInputType == Enum.UserInputType.Touch then`
  `start()`
- Fix direction: stop on the input object's End or Cancel state, or when CanvasPosition changes, and re-check reduce motion each step.

### F2-43  The category track hides AFTER DARK where brief 36 asks for a ghost tab, citing a user answer the docs don't record
- Severity: Low
- Angle: Spec
- Confidence: Speculative
- Where: MenuTabs.luau:5-9 and 145-161; MenuShell.luau:291-301 never passes ghost; tests/menulayout.luau:338-339 cites "answer A"
- Scenario:
  - Brief 36 panel 09 asks for "category tab track with the AFTER DARK ghost tab".
  - The code cites a "brief 36 look round" user answer, which appears in neither docs/prompts/36-hud-pass.md nor DECISIONS.
  - The ghost support in MenuParts/HudTracks goes unused.
- Evidence: MenuTabs.luau:6-7 `A gated tab (MenuData.tabs) is off the track until its player attribute is true (the` / `user, brief 36 look round: AFTER DARK appears only once UMBRA is found`
- Fix direction: record that answer in brief 36, or draw the ghost tab.
- Related: docs/detail-notes/36/hud-survey.md:167.

### F2-44  Dead code with live-looking contracts: MenuGlyphs and MenuChrome.chip
- Severity: Nit
- Angle: Design
- Confidence: Confirmed. Nothing requires MenuGlyphs and nothing calls chrome.chip.
- Where: MenuGlyphs.luau:1-15; MenuChrome.luau:20-21 and 161-177
- Scenario: MenuGlyphs' header still says "MenuRows draws them". MenuChrome still documents and builds a chip that nothing uses.
- Evidence: MenuGlyphs.luau:2 `-- The MENU panel's item glyphs and tags (README section 15 "House UI kit"; MenuRows draws them in an item's row): a`
- Fix direction: mark MenuGlyphs retired (P9) and drop chrome.chip.

### F2-45  A gift result renders the whole MENU while it is hidden
- Severity: Nit
- Angle: Efficiency
- Confidence: Confirmed
- Where: MenuPanel.client.luau:306-314 and 541-544
- Scenario: holdResult's first render() isn't guarded by panel.Visible (its timer's is), so it rebuilds the tabs, cards (with their measures and ViewportFrames) and bar while the panel is closed.
- Evidence: MenuPanel.client.luau:306-308
  `local function holdResult(sent: boolean, words: string)`
  `local token = MenuState.giftResult(S, sent, words)`
  `render()`
- Fix direction: `if panel.Visible then render() end`
- Related: F2-41.

### F2-46  Stale header pointers: HotbarRingPath's test file and Interact's limiter signature
- Severity: Nit
- Angle: Tests
- Confidence: Confirmed
- Where: HotbarRingPath.luau:2-3 (it cites `tests/hotbar_ring_path.luau`, which doesn't exist; its cases are in
  `tests/hotbar_item.luau:125-192`); Interact.luau:22 (the header gives `{ allow }`, but the module also returns
  `forget`, 216-218)
- Scenario: a maintainer who looks for the ring path's tests, or for how to forget a sender, follows a header that
  points at nothing or leaves out the call.
- Evidence: HotbarRingPath.luau:2-3
  ```
  -- Where a hotbar slot's ring segments lie on screen (brief 37 answer 35): pure Luau on numbers passed in, so the offline
  -- test (studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_ring_path.luau) drives it. HotbarRing gives each
  ```
- Fix direction: point the header at `tests/hotbar_item.luau` (or move the cases), and list `forget` in Interact's
  header.
- Related: F2-22

### F2-47  The lit place's line and the label's brass link are world parts that photo mode doesn't hide
- Severity: Nit
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau:166-177 (thinPart, parented to workspace); 327-350 (the four Neon line parts); 234-240 (the link)
- Scenario: PhotoHold hides every LayerCollector in PlayerGui, so the label's BillboardGui goes when photo mode starts. The Neon line round the mat and the brass link are Parts, though, and stay lit for the rest of the 3 s hold. A photo taken right after a sit, a SWITCH or a return shows a bare glowing rectangle and a hairline with no label.
- Evidence: PlaceClient.client.luau:348
  ```
  table.insert(lines, thinPart(NAMES.Line, Vector3.new(side[3], w, side[4]), at, D.Led, Enum.Material.Neon))
  ```
- Fix direction: Fade the lines and link out at once when Kit.PhotoMode.Attribute turns on (or never glow while it's on).
- Related: brief 36 panel 15 ("every other HUD element is hidden").

## Coverage

### Scope 2a


Repo root: `/home/user/moonlight-review/k-bbq-roblox/`. All paths below are under
`studio/services/ReplicatedStorage/DalbitFood/` unless stated.

| File | Lines | Read | Notes |
|---|---|---|---|
| Hand.luau | 230 | full | names table only; no findings of its own |
| HandAim.luau | 228 | full | pure; tested in tests/hand.luau |
| HandArm.luau | 45 | full | pure |
| HandClient.client.luau | 958 | full | F2-01, -03, -05, -07, -08, -11, -13, -14; size (958) is a known open item (DIRECTOR-HANDOFF "Code health", b2.md), not re-reported |
| HandGlow.luau | 79 | full | dead `mouthLevel` (F2-13) |
| HandIntent.luau | 179 | full | dead Feed/Eat/`hit.full` branches (F2-13) |
| HandInterp.luau | 111 | full | send gate (F2-06) |
| HandOutline.luau | 189 | full | unused mouth Highlight (F2-13) |
| HandRig.luau | 110 | full | R15-only coupling (F2-40) |
| HandRules.luau | 293 | full | pure, shared with the server; no defects found |
| HandScene.luau | 763 | full | F2-05 (per-scan sweep), F2-10 (unbounded keyFor) |
| HandStand.luau | 138 | full | putBack with a tool out (F2-11) |
| HandTap.luau | 56 | full | `onSelf`/`rayGap` dead (F2-13) |
| HandTarget.luau | 222 | full | `mouth`/`nearEdge`/`atNearEdge`/`pick` dead, header stale (F2-13) |
| HandTools.luau | 504 | full | F2-12 (pick-up sound keyed by name); photo-mode gate verified fixed |
| Spots.luau | 183 | full | pure; no defects found |
| ToolAnim.luau | 104 | full | pure |
| ToolAnimPlayer.luau | 152 | full | F2-34 |
| ToolHit.luau | 152 | full | F2-02 (key only on own table) |
| ToolIntent.luau | 261 | full | F2-02 (bottle pick key), F2-36 (no dip) |
| ToolNames.luau | 79 | full | names table |
| ToolRules.luau | 137 | full | pure; no defects found |
| InputGate.luau | 23 | full | verified used at every hand/tool input site |
| Scope.luau | 72 | full | F2-14 (duplicate of DalbitShared/Scope) |

All 24 files (5,268 lines) read in full.

##### Other files read for context (not reviewed line by line)
- `studio/services/ServerScriptService/DalbitFood/HandServer.luau` (1-60, 60-480: the remote handlers, decode, HandAim
  relay, presence loop) — scope 1d.
- `.../ServerScriptService/DalbitFood/Eat.luau` (160-200, 280-330, 515-525: Eat.HAND rows, tool wrappers for Pick,
  Place, Return), `EatWorld.luau` (70-105: seatKey), `ToolServer.luau` (250-310: remote handler and answers),
  `ToolWorld.luau` (1-20, 250-265, 370-380: Tool naming and flags), `ToolHold.luau` (1-30, 95-240: HeldKind while a
  tool is out), `Tables.luau` (305-330), `SettingSpots.luau` (100-175).
- `.../ReplicatedStorage/DalbitFood/TableDetail.luau` (header, live registry), `TableDetailClient.client.luau` (95-140),
  `FoodClient.client.luau` (600-640: its ScreenPointToRay pairing, for comparison).
- `.../ReplicatedStorage/DalbitShared/Scope.luau` (diffed against DalbitFood/Scope.luau).
- `studio/player/client/Mixer.client.luau` (header, legacy SoundGroup), `TipsyMuffle.luau` and
  `TipsyMuffleSound.luau` headers (to check the hand's sounds are muffled: they are, via the legacy group),
  `studio/player/Settings.server.luau` header (LEFT-HANDED attribute writer).
- `studio/build/Kit.luau` 11034-11135 (Kit.Food.Hand), 11500-11524 (SeatTop), grep for Eat.Reach and ClickRange;
  `studio/build/Plan.luau` (TABLE_DEPTH).
- Tests: `tests/tool_intent.luau` (250-270), grep of `tests/hand.luau`, `tests/tool_hit.luau`; the tests folder listing.
- Seat constructors grepped: `studio/build/Build/Circulation.luau` (lift-hall benches), `studio/context/StreetKit.luau`,
  `District.luau` (street seats).

##### Known items and spec read
- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b2.md` (all), `docs/reviews/2026-11-01-hud-food.md` (all, with
  answers).
- `docs/detail-notes/6b/interfaces.md` 486-666 (C1 to C3) and 764-796 (C8).
- `studio/Workspace.README.lua` §31 (6016-6265).
- `docs/prompts/35-hand-mouse-selection.md` (all), `docs/prompts/37-food-tools.md` (all, answers 1-146),
  `docs/prompts/31-6b3-hand-eating.md` (grep for dip, feed).
- `docs/ops/rules.md` (Values, Code quality, Architecture patterns, Screen UI), `CLAUDE.md` (For everyone, map).
- `docs/DECISIONS.md` grepped for answers 140/141 (nothing recorded).

### Scope 2b


All paths under `studio/services/ReplicatedStorage/DalbitFood/`.

| File | Lines | Read | Notes |
|---|---|---|---|
| MenuBasket.luau | 152 | full | send/answer/keep paths traced against MenuServer |
| MenuCard.luau | 384 | full | shared with MOON SHOP (MoonShopTab, scope 3m) |
| MenuCardFood.luau | 65 | full | |
| MenuCardLayout.luau | 122 | full | card height arithmetic recomputed from Kit (180 GUI units) |
| MenuCardModel.luau | 57 | full | |
| MenuCardText.luau | 54 | full | |
| MenuChrome.luau | 181 | full | `chip` is unused |
| MenuData.luau | 710 | full (item table skimmed as data) | functions read in full; items 164-427 skimmed |
| MenuGlyphs.luau | 141 | full | no requirer (dead) |
| MenuIcons.luau | 33 | full | |
| MenuLayout.luau | 240 | full | fit recomputed by hand for 844x390 and the tall case |
| MenuOrderRules.luau | 71 | full | |
| MenuOrders.luau | 108 | full | |
| MenuPanel.client.luau | 595 | full | every remote handler, open/close and seat path traced |
| MenuParts.luau | 131 | full | |
| MenuRemotes.luau | 114 | full | |
| MenuRows.luau | 283 | full | |
| MenuSend.luau | 131 | full | |
| MenuShell.luau | 328 | full | |
| MenuState.luau | 226 | full | |
| MenuTabs.luau | 49 | full | |
| TabletDraw.luau | 226 | full | |
| TabletLayout.luau | 157 | full | |
| TabletScreen.luau | 115 | full | |
| TabletScreenClient.client.luau | 175 | full | |
| OrderBar.luau | 145 | full | |
| OrderBarDraw.luau | 114 | full | |
| OrderBarRules.luau | 84 | full | |

##### Other files read for context
- Server side of the remotes: `studio/services/ServerScriptService/DalbitFood/MenuServer.luau` (full), `MenuRules.luau`
  (full), `FoodHooks.luau` (80-170), `FoodTablets.luau` (150-205, 395-420), `FoodMeals.luau` (189-240, 430-560),
  `FoodMoves.luau` (140-220), `FoodFollow.luau` (plan), `FoodWorld.luau` (150-175), `Tables.luau` (mayOrder),
  `HandServer.luau` (Tablet remote, grep), `Food.server.luau` (main loop), `FoodDevices.luau` (setNote/rows, grep).
- Shared HUD helpers (b3's): `studio/player/client/HudText.luau` (header, new, scale, ring, plate, width),
  `HudChips.luau` (header, state, chip), `HudInputs.luau` (stepper header), `HudLayout.luau` (tabsHeight),
  `EdgeBox.luau` (full), `EdgeSlot.luau` (full), `SettingsRules.luau` (scale, panel), `Settings.client.luau` (place).
- `Hotbar.client.luau` (EdgeBox reader, grep), `PlaceCard.luau` (grep), `MenuPanel.meta.json`, `TabletScreenClient.meta.json`.
- Tests (to learn intent): `tests/menucard.luau` (1-154), `tests/menulayout.luau` (200-360, 470-520, grep),
  test-name lists of `menu.luau`, `menubasket.luau`, `menustate.luau`, `orderbar.luau`, `tabletlayout.luau`,
  `tabletscreen.luau`.
- Kit: `Kit.Display` spacing block (315-405), `Kit.Food.Menu` (10529-10700), the derived Menu block (11542-11600),
  `Kit.Food.Menu.Card` (12301-12325), `Kit.Food.Tablet` (12207-12229), `Kit.Food.Models.Tablet` (10466-10497).
- `studio/gates/tests/screen_text_test.py` (what the Screen UI gate forbids, grep).

##### Known items and spec docs read
- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b2.md` (all), `docs/reviews/2026-11-01-hud-food.md` (all, with its
  appended answer; fix claims from b2.md "92b3a1d4" checked: H1, H2 (MENU plate), L2, M1 (MENU's EdgeBox), L4 via HudText).
- `docs/detail-notes/6b/interfaces.md` (1-40, 100-215, MENU/TabletPlace parts by grep).
- `studio/Workspace.README.lua` section 31 "Ordering" and "Cards" (6140-6264), section 15 HUD text/spacing (3360-3420).
- `docs/ops/rules.md` "Values have one home", "Code quality", "Architecture patterns", "Screen UI".
- `CLAUDE.md` "For everyone", "Architecture map".
- Brief 36 (`docs/prompts/36-hud-pass.md` 1-140: answers 1-27, panels 09-12), brief 22 items 30-39 and 44.
- `docs/detail-notes/36/hud-survey.md` (grep for the ghost tab), `docs/DECISIONS.md` (grep AFTER DARK).

Nothing in scope was skipped.

### Scope 2c


All paths under `studio/services/ReplicatedStorage/DalbitFood/`.

| File | Lines | Read | Notes |
|---|---|---|---|
| FoodClient.client.luau | 752 | full | colour, smoke/sizzle, gestures, legacy clicks, toast key, ToastCue clink |
| Hotbar.client.luau | 643 | full | GUI, slots, keys/touch/gamepad, HANDS FULL, EdgeBox obstacles |
| HotbarItem.luau | 98 | full | |
| HotbarModel.luau | 235 | full | |
| HotbarRing.luau | 129 | full | |
| HotbarRingPath.luau | 128 | full | |
| HotbarRules.luau | 392 | full | |
| HotbarSlot.luau | 215 | full | |
| Grill.luau | 546 | full | facade, encode/decode, npcStep, helpStep |
| GrillChef.luau | 53 | full | |
| GrillCuts.luau | 148 | full | |
| GrillFlare.luau | 194 | full | |
| GrillGrate.luau | 82 | full | |
| GrillPiece.luau | 324 | full | timing/doneness math checked against Kit.Food.Grill |
| Stew.luau | 167 | full | |
| FoodPot.luau | 162 | full (model data skimmed for logic, not for geometry values) | model builder: geometry numbers not checked |
| FoodActRules.luau | 428 | full | |
| Interact.luau | 269 | full | |
| DropRules.luau | 100 | full | |
| FoodTone.luau | 143 | full | |

##### Other files read for context (partially, as needed)

- `ReplicatedStorage/DalbitFood/`: InputGate.luau, Scope.luau (API), TableDetail.luau (live registry), ToolNames.luau,
  ToolAnim.luau (raisesOwn), HandRules.luau (presence, standingOn), HandIntent.luau (toast), HandClient/HandTools (grep
  for toast/modifier/limiter only), tests/ listing and test names (grill, grill_v2, hotbar_item).
- `ReplicatedStorage/DalbitShared/Limiter.luau` (the shared limiter, compared to Interact.limiter).
- `ServerScriptService/DalbitFood/`: Eat.luau (publish 334-370, Act handler grep), EatNames.luau (CONFIG), Toast.luau
  (bind/cue 130-180), FoodGrillHand.luau (step, douse, encode 100-175, 280-305), FoodGrill.luau (encode 120-140,
  onPlate 200-225), EatFood.luau (stew potOf/potCheck 230-275, jobDone 700-725, biteInto 375-410), ToolServer.luau
  (Equip act 195-240), ToolWorld.luau (attribute writes, grep), Tables.luau (tagTable 570-605).
- `studio/build/Kit.luau`: Kit.Food.Grill (10060-10140), Kit.Food.Stew, Kit.Food.Eat (10896-10998), Kit.Food.Tools
  and Hotbar (11895-11955), Kit.Food.Sounds (11320-11345), Kit.Celeb.Prompts and the key-claim check (12742-12760,
  13192-13215), Kit.Motion.Range, PresenceTick, V.Bubble.
- `studio/build/Build/Ambient.client.luau` (puff effect 225-270), `SeatResponse.server.luau` (sizzle fader tween, grep).
- `studio/player/client/EdgeBox.luau` (header/API).

##### Known items and spec docs read

- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b2.md` (all), `docs/reviews/2026-11-01-hud-food.md` (all; H2, H3,
  M1, L3 checked as fixed for this scope's files: Hotbar slots are ImageButtons, FoodClient and Hotbar gate photo mode,
  the hotbar reads EdgeBox obstacles, FoodClient is `--!strict` with its Eat/Tones/Grill literals named).
- `docs/detail-notes/6b/interfaces.md` (Shared pure modules, Workspace, Remotes, Held items, item 22's FoodClient line,
  6b3 C1-C4), `docs/detail-notes/6b/6b3-c4-grill.md` (caller posts, attributes).
- `studio/Workspace.README.lua` §11 (1518-1555) and §31 (6016-6265).
- `docs/ops/rules.md` (Values have one home, Code quality, Architecture patterns, Screen UI).
- Briefs: 37 (answers 1-61, 66-69, 85-99, 133-135 read), 22 item 43 (lines 500-520).

### Scope 2d


All paths under `studio/services/ReplicatedStorage/DalbitFood/`.

| File | Lines | Read | Notes |
|---|---|---|---|
| FoodRecipes.luau | 505 | full | every recipe traced against TableDetailClient and the server's held copy (EatHeldModel) |
| FoodDishes.luau | 481 | full | piece builders read in full; setLevel and goesFirst traced |
| FoodMeat.luau | 381 | full | part counts per cut worked out from Kit.Food.Models.Cuts |
| FoodDrinks.luau | 362 | full | |
| FoodModelKit.luau | 337 | full | |
| FoodSides.luau | 333 | full | plated / item 48 fix checked against Kit.Food.Models.Plated and tests/foodmodels.luau |
| FoodDevices.luau | 291 | full | |
| FoodModels.luau | 179 | full | facade; footprint kinds checked against every recipe a Tables folder can hold |
| SettingModels.luau | 355 | full | constructors are geometry data; read through, not re-derived numerically |
| SettingRecipes.luau | 126 | full | |
| TableItems.luau | 366 | full | callers of table/rehome/seatSpot/set grepped server-side |
| TableDetail.luau | 154 | full | |
| TableDetailClient.client.luau | 385 | full | |
| PlaceCard.luau | 137 | full | |
| PlaceClient.client.luau | 724 | full | traced against Setting.publish (server writer of Dine) |
| PlaceWords.luau | 112 | full | |
| PlaceWorldText.luau | 79 | full | no requirer anywhere (dead) |
| SeatMenuClient.client.luau | 76 | full | |
| PartyClient.luau | 31 | full | |
| AwayRing.luau | 47 | full | |
| AwayRingGui.luau | 83 | full | |
| AwayTimer.luau | 185 | full | |

##### Other files read for context
- `studio/build/Kit.luau`: Kit.world/yaw/finish/boxAt/cylinder/segment/tube (15-32, 3837-3960); Kit.Food.Models
  (10202-10532, cuts, pot, plate, stone plate, banchan, pile counts); Kit.Food.Place (10840-10893); Kit.Food.Detail
  (11410-11470); Kit.Food.Setting slots/simple (12030-12048); 6b3-F additions (12050-12300: Plated, Simple.*,
  SideRecipe, Tablet); Kit.Food.Grill.Strip (10100-10112); Kit.Lifts.Floors (7153-7158, 7631-7637); Kit.Food.Hotbar
  (11925-11945); Kit.Food.Table.Tick (10791).
- Server side: `ServerScriptService/DalbitFood/Setting.luau` (publish 990-1100, seat 1162-1215, connect/move
  1519-1576), `FoodGrill.luau` (120-200), `FoodGrillHand.luau` (61-75, 200-275), `FoodTablets.luau` (1-60, 110-215),
  `EatHeldModel.luau` (170-215, 295-335, 545-575), `Eat.luau` (405-440), `FoodLay.luau` (195-215), `FoodMoves.luau`
  (95-190), `CarriedItems.luau` (1-40), `FoodRules.luau` (606-613), `FoodWorld.luau` (now), `Food.server.luau` (300-330).
- Shared client: `Grill.luau` (68-110, 209-240, 283-294, 370, 411), `GrillCuts.luau` (55-150), `GrillPiece.luau`
  (Piece type), `FoodClient.client.luau` (Tones lines), `MenuData.luau` (meat classes), `MenuPanel.client.luau`
  (JoinModule lines), `studio/player/client/HudText.luau` (width 369-394, faces), `PhotoCamera.client.luau` /
  `PhotoHold.luau` (what photo mode holds), `studio/npc/client/PartyHud.client.luau` (bind), `DalbitProfile/ProfileFlair.luau`,
  `ServerScriptService/DalbitProfile/Profile.server.luau` (server flair registration), `studio/build/Build/Furniture.luau`
  (chair models, 30-95).
- Tests skimmed for intent: `tests/foodmodels.luau` (headers, item 48 and answer 145 checks), `tests/tabledetail.luau`
  (headers), `tests/foodmodels.py` (driver).

##### Known items and spec read
- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b2.md` (all), `docs/reviews/2026-11-01-hud-food.md` (all, with
  answers), `docs/detail-notes/6b/interfaces.md` (1-40, 160-215, 332-562, 764-796), `docs/detail-notes/6b/6b3-c4-grill.md`
  (160-215), README section 31 (6016-6265), CLAUDE.md "For everyone" and "Architecture map", `docs/ops/rules.md`
  ("Values have one home", "Code quality", "Architecture patterns", "Screen UI").
- Briefs: 22 items 13-25, 36-48, 44 (`docs/prompts/22-6b1-food-loop.md`), 31 (prompt lines, "Keep prompts for now"
  680-681), 36 answers 2-11 and panel 12 (`docs/prompts/36-hud-pass.md`,
  `docs/ui-spec/moonlight-hud/docs/panels/12-tablet-and-place.md`), 37 (prompt grep), DECISIONS b22-f10, b22-f21,
  b22-32-1, b29-9, b23-7.
- Known items not re-reported: brief 22 item 47 (communal SEAT 1 to 4), item 48 (hotteok: verified fixed: Plated has
  Hotteok, FoodRecipes' Plate recipe draws FoodModels.plated, tests/foodmodels.luau checks every menu item), the
  hud-food review's H2 (PlaceCard plate `Active = true`: verified fixed, PlaceCard.luau:81) and L3 (TableDetailClient
  and SeatMenuClient lack `--!strict`: still true, not re-reported), DECISIONS b22-f10 (part cap risk accepted), b2.md's
  weak-keyed Instance tables (TableDetail.live is safe: TableDetailClient holds the models strongly).
