# Pass 03: Bars, MOON profile and shop

Reviewed by scope(s): 3m. Findings marked `Source: handoff` were added by the handoff triage, which re-checked defects one reviewer saw in another reviewer's files.
Findings: High 3, Medium 2, Low 10 (total 15).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F3-01 | High | Error handling and observability | Confirmed | Leave and shutdown saves are tried once: one DataStore error loses all unsaved changes, and the warning claims a retry |
| F3-02 | High | Trust and security | Confirmed | The profile Request remote has no rate limit: alternating requests rebuild welded parts, table flair and photocards for every client |
| F3-03 | High | Trust and security | Likely | No session lock: a second server's stale load lets a player spend the same MOON twice, and the merge's floor at 0 makes the second purchase free |
| F3-04 | Medium | Spec | Confirmed | Any seated toast pays the Toast 5 MOON once per table key per session, meal or not, so MOON can be farmed table by table |
| F3-05 | Medium | Correctness | Likely | `boothOf` and `holderOf` climb past the zone folder: a tower ordered at a non-booth ECLIPSE seat stands at some VIP booth, and every surface counts as the seat's own |
| F3-06 | Low | Correctness | Confirmed | A gift is charged even when it never lands |
| F3-07 | Low | Design | Confirmed | A profile saved by a newer server is rewritten by an older one with the older format number |
| F3-08 | Low | Correctness | Confirmed | The tower stands without regard to what is on the top, the tray's pieces don't keep clear of it, and a basket of two towers delivers one |
| F3-09 | Low | Design | Confirmed | `takenOf` measures laid entries with `FoodModels.footprint(recipe)` alone, which drifts from `FoodRules.footprintOf` |
| F3-10 | Low | Brittleness | Confirmed | None of the 13 DalbitProfile/DalbitBars files is `--!strict`, and the profile protocol names are literals |
| F3-11 | Low | UX and HUD | Confirmed | STAFF's free items show in OWNED exactly like owned ones (what produced the brief 25 item 9 report) |
| F3-12 | Low | UX and HUD | Confirmed | Refused Buy, Gift, Equip and Hold requests are silent, and SEND closes the gift picker as if the gift went |
| F3-13 | Low | Trust and security | Likely | VISIT, UMBRA FOUND (and its badge) and Sky Garden nights are granted from the client-owned character position |
| F3-14 | Low | Correctness | Likely | A photocard granted while the player's profile is still loading never reaches the album |
| F3-15 | Low | Correctness | Likely | The display server fills tagged anchors outside the Workspace, so a build backup in ServerStorage takes boutique items from the live shop |

## Reviewers' notes

Notes the scope reviewers wrote ahead of their findings (path conventions, verdicts on known items).

**Scope 3m:**

**Brief 25 item 9 ("a shop item can be equipped without buying it"): this is STAFF free use, working as designed under answer 3. No non-staff path exists.**
- Equip goes through `ProfileRules.equip` → `usable(view, id, staff)` (ProfileRules.luau:750), which accepts only an owned item, or a priced item when staff.
- `staff` is `player:GetAttribute(SkyStaff) == true` (Profile.server.luau:180-181). Only `SkyStaff.mark` sets that attribute, for the owner or a group member (SkyStaff.luau:101-131). A client-side SetAttribute doesn't replicate to the server.
- The save merges without staff (ProfileRules.luau:363), so a staff equip is never stored.
- The UX that made it look like a bug is F3-11.


## Findings

### F3-01  Leave and shutdown saves are tried once: one DataStore error loses all unsaved changes, and the warning claims a retry
- Severity: High
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: Profile.server.luau:885-895, 406-427, 897-904
- Scenario:
  1. PlayerRemoving clears `states[player]`, then calls `save` once.
  2. On failure, a retry is scheduled only `if states[player] == s`, which is never true after leaving. BindToClose iterates `states`, which no longer holds the leaver.
  3. Everything unsaved is lost: the last ≤8 s normally, or up to 120 s after a failed autosave. That can include a purchase, or a received gift whose giver's debit did save.
  4. The warning says "tried again within 120 s".

  The rules require pcall with a bounded retry. `StoreRetry` exists for this and names the profile as a user, but nothing uses it.
- Evidence:
  ```
  Profile.server.luau:887  	states[player] = nil
  Profile.server.luau:894  	save(player, s)
  Profile.server.luau:424  		if states[player] == s then
  Profile.server.luau:425  			schedule(player, s, K.AutosaveEvery)
  ```
- Fix direction: use `StoreRetry.save` with a few short-gap tries on leave and in BindToClose (within its 30 s), keep the leaver's record until the save settles, and fix the warning's words.
- Related: DalbitShared/StoreRetry.luau header; F3-06.
- Verification: CONFIRMED by an independent re-read. BindToClose waits on inflight but loops only over states; StoreRetry has no caller outside its tests.

### F3-02  The profile Request remote has no rate limit: alternating requests rebuild welded parts, table flair and photocards for every client
- Severity: High
- Angle: Trust and security
- Confidence: Confirmed
- Where: Profile.server.luau:541-573. Cost sites: 256-286 (wear builds a welded part Model), 308-315 (Setting.equip on each flair change), 350-362 (view, JSON, FireClient). Contract: studio/player/client/MoonRequests.luau:2-4.
- Scenario:
  1. Only an exact repeat inside 0.25 s is dropped; any different request is applied.
  2. A new account buys COPPER TONGS (100 MOON, exactly the welcome).
  3. It fires Equip TONGS tongs_copper and Equip TONGS nil alternately, hundreds of times a second.
  4. Each request does two deep copies of the profile view (up to 1,000 grant ids) and calls `Setting.equip`. That rewrites the ToolRest's FlairId, so every client's TableDetail rebuilds. It also JSON-encodes and fires a State.
  5. With a wearable, a welded Model is built and destroyed on the character, replicated to everyone. Hold A / Hold nil churns Celeb.hold's photocard the same way.

  MoonRequests' header says the server "applies no more" than one per gap, which isn't true.
- Evidence:
  ```
  Profile.server.luau:547  	local ask = string.format("%s|%s|%s", tostring(action), tostring(a), tostring(b))
  Profile.server.luau:548  	if ask == s.lastAsk and clock - s.lastRequest < C.RequestGap then
  Profile.server.luau:549  		return
  Profile.server.luau:551  	s.lastRequest, s.lastAsk = clock, ask
  ```
- Fix direction: put a per-player limiter (DalbitShared.Limiter) in front of every action: one applied request per gap, coalescing the latest Equip per slot.
- Related: none.
- Verification: CONFIRMED by an independent re-read. Needs an exploit client; every applied request runs changed→publish→applyPublic.

### F3-03  No session lock: a second server's stale load lets a player spend the same MOON twice, and the merge's floor at 0 makes the second purchase free
- Severity: High
- Angle: Trust and security
- Confidence: Likely (depends on server B's GetAsync landing before server A's leave save commits; nothing prevents it)
- Where: studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:294-312 (claim), 337, 355 (merge), 699-712 (buy checks the session's view); studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:494-503 (load, no lock), 885-895 (leave save)
- Scenario:
  1. A player buys a 300 item in server A with 300 MOON. It autosaves after 8 s.
  2. They make one more change and immediately join server B from another device, so A kicks them.
  3. A's leave UpdateAsync is queued behind the per-key write limit. B's join reads the old value with GetAsync at once: 300 MOON, item not owned.
  4. `buy` accepts a second 300 item in B.
  5. B's save merges onto the real value (0 MOON, first item owned): `max(0, 0 - 300) = 0`. The second item is kept and never paid for.

  Repeating this mints items, and GIFT works the same way. The failed-load path has the same forgiveness: once-ever grants are re-earned in the view and spent, then refused at the merge while the items stay. tests/profile.luau:355 ("floors at 0 and keeps its items") codifies this.
- Evidence:
  ```
  ProfileRules.luau:708  	if v.balance < item.price then
  ProfileRules.luau:337  		spent += e.price or 0
  ProfileRules.luau:355  	out.balance = math.max(0, out.balance + earned - spent)
  ```
- Fix direction: in merge, apply priced entries (buy, gave) in order against the running balance and drop any it can't cover. Alternatively, add a session lock (a lock field written in the UpdateAsync transform; the load waits or refuses while another live JobId holds it).
- Related: brief 25 item 1; tests/profile.luau:330, :355.
- Verification: PLAUSIBLE by an independent re-read. No lock or version field exists. The failed-load floor at 0 is by decision (DECISIONS b25-15, 'keep it fun'), but docs/detail-notes/6c/datastore-sketch.md:75-77 promised a spend checked inside the UpdateAsync transform against the stored balance; the stale cross-server spend breaks that design.

### F3-04  Any seated toast pays the Toast 5 MOON once per table key per session, meal or not, so MOON can be farmed table by table
- Severity: Medium
- Angle: Spec
- Confidence: Confirmed
- Where:
  - studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:547-561: toast pays whenever the key isn't in memory.toasted.
  - ProfileRules.luau:383-385: that memory is per session and never stored.
  - ProfileRules.luau:471-473: only a MealComplete clears a key.
  - studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:730-747: the ToastDone handler takes the key as the sitting.
  - studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:722 and 769: the key is the toaster's seat key, meal or not.
  - FoodMeals.luau:168-170: MealComplete fires only for a meal with a served ticket and a bite.
  - ReplicatedStorage/DalbitFood/Interact.luau:181-182: a toast is always allowed, with any hand.
- Scenario: A player sits on a free seat, orders nothing and presses the toast key with empty hands. The toast is a solo one (members is just the caller), and ToastDone fires with that table's key. ProfileRules.toast finds the key not yet toasted and pays 5 MOON. The player moves to the next table and repeats. With no meal, no MealComplete ever ends those sittings. Because the memory isn't stored, a rejoin makes every table pay again. The spec it breaks:
  - decision 17 (docs/detail-notes/6c-design.md:83): "a toast during the meal +5";
  - DECISIONS b25-1: first-of-sitting was chosen because it "keeps toasting from being farmed";
  - DECISIONS b25-17: "so each meal's first toast earns 5".
- Evidence: ProfileRules.luau:556-558
  ```
  	if type(ev.sitting) == "string" and not session.memory.toasted[ev.sitting] then
  		session.memory.toasted[ev.sitting] = true
  		e.points = R.earn.Toast
  ```
- Fix direction: Pay Toast only to a player with an open meal at that key. The food side could pass, per player, whether they have a meal there (or the meal's id, and key `toasted` by meal). Every toast still counts in the stats and for FULL TABLE.
- Related: DECISIONS b25-1, b25-17; the "Spec checks" section of the 3m inventory
- Source: handoff from scope 3m

### F3-05  `boothOf` and `holderOf` climb past the zone folder: a tower ordered at a non-booth ECLIPSE seat stands at some VIP booth, and every surface counts as the seat's own
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (depends on an ancestor above the zone Folders being a Model. README §2 says the building moves by "one PivotTo of Workspace.Dalbit", which only a Model supports)
- Where: studio/services/ServerScriptService/DalbitBars/Bars.server.luau:211-227 (boothOf), 144-153 (holderOf), 170
- Scenario:
  1. CHAMPAGNE TOWER is on the ECLIPSE menu for the whole Eclipse_1 place, which covers every Lower.Eclipse seat.
  2. From a non-booth seat, the walk finds no TowerAt in the seat's own chunk and skips the Folders.
  3. It then reaches Workspace.Dalbit, and `FindFirstChild(TowerAt, true)` returns the first VipBooth's attachment.
  4. The tower, its POUR prompt and the coupes go to that booth's strangers. The "elsewhere" branch (228-242) is unreachable.
  5. `holderOf` likewise returns Dalbit, so the "own furniture" test (170) is always true and BarRules' preference for the seat's own table does nothing.
- Evidence:
  ```
  Bars.server.luau:213  	while node and node ~= workspace do
  Bars.server.luau:214  		if node:IsA("Model") then
  Bars.server.luau:215  			local at = node:FindFirstChild(TW.PlaceName, true)
  ```
- Fix direction: stop both walks at the zone Folder (Build's `sourceSeats` holder rule) and search for TowerAt only inside the booth's own Model.
- Related: none.

### F3-06  A gift is charged even when it never lands
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: ProfileRules.luau:716-733, 294-301; Profile.server.luau:557-564
- Scenario: the giver's entry has `gave` but no `item`, so `claim` never refunds it. The recipient's entry is dropped at merge if the store already shows the item owned (bought on another server, or their load had failed). The same happens if the recipient's single leave save fails (F3-01). Either way the giver pays for nothing, and neither player is told.
- Evidence:
  ```
  ProfileRules.luau:298  		or (e.item and out.owned[e.item]) -- owned already (bought or given on another server meanwhile): no charge,
  ProfileRules.luau:730  	local _, paid = add(sender, { id = newId(sender, "gave"), kind = "Gift", price = item.price, gave = id })
  ```
- Fix direction: refuse a gift while the recipient isn't loaded (`ledger.loaded`), and add a compensating refund entry when the gift is skipped, or document it.
- Related: F3-03, F3-01.

### F3-07  A profile saved by a newer server is rewritten by an older one with the older format number
- Severity: Low
- Angle: Design
- Confidence: Confirmed (latent: Version 1, no Upgrades today)
- Where: ProfileRules.luau:143-149, 186
- Scenario: after a Version 2 publish, an old server still running decodes v2 data "as this one" and writes `v = 1`. The next v2 server then runs Upgrades[1] again on already-upgraded data, which silently corrupts or resets fields.
- Evidence:
  ```
  ProfileRules.luau:143  	local v = if type(raw.v) == "number" then raw.v else R.version
  ProfileRules.luau:186  	t.v = R.version
  ```
- Fix direction: write max(stored v, R.version), and have an older server not save known fields over a newer format.

### F3-08  The tower stands without regard to what is on the top, the tray's pieces don't keep clear of it, and a basket of two towers delivers one
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: Bars.server.luau:231 (taken `{}`), 336-342 (`takenOf(folder)` excludes the tower; towersRoot isn't cast), 325-328 (`towers.deliver` called once for nTowers)
- Scenario:
  1. In the "elsewhere" placement, the tower can stand on glasses already at the seat.
  2. The same tray's other pieces can be laid inside the tower.
  3. Two towers in one basket are both taken off the tray, but only one is stood, and nothing warns.
- Evidence:
  ```
  Bars.server.luau:231  	local spot = BarRules.spots(s, { BarRules.tower(Kit.Bars.Coupe, TW.Tiers, TW.Gap).trayR }, cast, {}, L)[1]
  ```
- Fix direction: pass `takenOf(folder)` when placing the tower, add the tower's footprint before laying the rest, and cap or warn on a second tower.
- Related: F3-05, F3-09.

### F3-09  `takenOf` measures laid entries with `FoodModels.footprint(recipe)` alone, which drifts from `FoodRules.footprintOf`
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: Bars.server.luau:176-187
- Scenario: a MeatPlate's footprint needs its cut and count (FoodModels.luau:129-131), which `FoodRules.footprintOf` (FoodRules.luau:606) provides. Called with the recipe alone it errors, the pcall turns that into radius 0, and a new piece can be laid on top of the plate.
- Evidence:
  ```
  Bars.server.luau:181  			local ok, r = pcall(FoodModels.footprint, recipe)
  Bars.server.luau:183  			table.insert(out, { x = x, y = y, r = if ok then r else 0 })
  ```
- Fix direction: call `FoodModels.footprint(FoodRules.footprintOf(attrs, T, A))` and warn once on failure.

### F3-10  None of the 13 DalbitProfile/DalbitBars files is `--!strict`, and the profile protocol names are literals
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: none of the 13 has `--!strict`: Profile.server, Displays.server, ProfileRules, ProfileParts, ProfileAreas, DisplayRules, ProfileFlair, ProfileFlairClient, Bars.server, BarRules, BarModels, Tower, TowerClient. Examples:
  - Profile.server.luau:553/557/565/570 "Buy"/"Gift"/"Equip"/"Hold", while the client's copy is `MoonRules.Request`, MoonRules.luau:123;
  - 582/596 "Umbra"/"SkyGarden" (VisitAreas entries);
  - 217 "Head", 238/250 "Label", 611 "HumanoidRootPart";
  - ProfileParts.luau:488-489 "FullH"/"RelCF" (FoodModels' fill names), 424/470/569 `:: any`;
  - Bars.server.luau:92 `nil :: any`, 99/108/300/362 food("Eat"/"Toast"/"SeatServe"), 289 "Coupe_";
  - BarModels.luau:51 "ChampagneTower".
- Scenario: a rename silently breaks something: requests are ignored, a VISIT is never granted, or a flair cup never fills.
- Evidence:
  ```
  Profile.server.luau:553  	if action == "Buy" and type(a) == "string" then
  Profile.server.luau:582  	if area == "Umbra" and not s.umbraEntered then
  ```
- Fix direction: add a DalbitProfile names module shared with MoonRules, read the fill names from FoodModels, and migrate the files to `--!strict` when next touched.
- Related: hud-food review L3.
- Correction: an earlier draft also called the four server scripts' "RunContext Legacy" headers wrong; that was an error in the review's shared brief. Their .meta.json files set "RunContext": "Legacy" (e.g. studio/services/ServerScriptService/DalbitProfile/Profile.meta.json), so the headers are correct.

### F3-11  STAFF's free items show in OWNED exactly like owned ones (what produced the brief 25 item 9 report)
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: studio/player/client/MoonRules.luau:405-427, 485-490; MoonOwnedTab.luau:278-297
- Scenario: STAFF see about 60 sold items in OWNED, each with EQUIP and nothing marking them as staff-only. Only SHOP's opened row says FOR STAFF. Equipping one looks like "equipped without buying", and the items vanish when STAFF is revoked.
- Evidence:
  ```
  MoonRules.luau:410  			if item.slot == slot and MoonRules.usable(view, item.id, item.price ~= nil) then
  MoonRules.luau:349  	return view ~= nil and (view.owned[id] == true or (view.staff and sold))
  ```
- Fix direction: tag rows where `view.staff and not view.owned[id]` (a STAFF tag, drawn like GIFT FROM's), as item 9 suggests.
- Related: brief 25 item 9.

### F3-12  Refused Buy, Gift, Equip and Hold requests are silent, and SEND closes the gift picker as if the gift went
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: Profile.server.luau:553-571 (the rule's reason is discarded); MoonShopTab.luau:116-122
- Scenario: a gift the recipient already owns, a balance now short, or a recipient still loading: the player taps SEND, the picker closes, and nothing else happens. This breaks the "No silent failures" rule.
- Evidence:
  ```
  Profile.server.luau:560  		if ts and ProfileRules.gift(s.session, ts.session, a, player.DisplayName, t, R) then
  MoonShopTab.luau:119  			draw.send(REQUEST.Gift, r.item, target)
  MoonShopTab.luau:120  			state.giftFor = nil
  ```
- Fix direction: answer a refusal with a Toast in Kit words (ALREADY OWNED, NOT ENOUGH MOON).
- Related: F3-06.

### F3-13  VISIT, UMBRA FOUND (and its badge) and Sky Garden nights are granted from the client-owned character position
- Severity: Low
- Angle: Trust and security
- Confidence: Likely
- Where: Profile.server.luau:606-618, 577-604
- Scenario: by teleporting into each ProfileAreas box, an exploiter collects VISIT ×7 plus UMBRA (275 MOON), the badge and the UMBRA INITIATE title. Server-hopping at night farms CLOUD WATCHER. It's bounded (once ever, or once per server night).
- Evidence:
  ```
  Profile.server.luau:611  			local root = character and character:FindFirstChild("HumanoidRootPart")
  Profile.server.luau:612  			local area = root and ProfileAreas.areaOf(root.Position, boxes)
  ```
- Fix direction: require the area for several ticks with a plausible path (the previous area or a lift arrival), or document it as accepted.

### F3-14  A photocard granted while the player's profile is still loading never reaches the album
- Severity: Low
- Angle: Correctness
- Confidence: Likely. The drop is in the code; getting an autograph inside the load window needs a slow or retried GetAsync.
- Where:
  - studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:190-196: stateOf is nil until the state is ready.
  - Profile.server.luau:484-520: ready is set only after the GetAsync tries (LoadTries 2, LoadRetry 2 s).
  - Profile.server.luau:750-760: the CardGranted handler.
  - studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:227-235: CardGranted fires only the first time in a session.
  - The ToastedWith (:764), MealComplete (:690), Spill (:715) and ToastDone (:730) handlers drop events the same way.
- Scenario: A player joins while DataStore calls are slow, or the first GetAsync fails, and gets a star's autograph in those seconds. CelebRuntime sets Card_<star> and fires CardGranted, but the profile handler sees `stateOf` nil and returns. Later grants of that card don't fire again, because the attribute is already true. So the album never records the card, and it is gone after a rejoin. The other hooks only lose events that are unlikely so early in a session.
- Evidence: Profile.server.luau:194-195 and 755-756
  ```
  	local s = states[player]
  	return if s and s.ready then s else nil
  		local s = stateOf(player)
  		if s and type(star) == "string" then
  ```
- Fix direction: Queue hook events for a player whose state exists but isn't ready yet, and apply them once it is ready. Alternatively, after the load, have Celeb re-fire CardGranted for any session card the album lacks.
- Related: F3-03
- Source: handoff from scope 5

### F3-15  The display server fills tagged anchors outside the Workspace, so a build backup in ServerStorage takes boutique items from the live shop
- Severity: Low
- Angle: Correctness
- Confidence: Likely. It needs a Build5o backup in ServerStorage while a server runs: a MOONLIGHT turn's Play tests, or a publish before the release check deletes the backup.
- Where: studio/services/ServerScriptService/DalbitProfile/Displays.server.luau:133-134 (anchors), :155-163 (slot sort and hand-out), :174 (prompts). Compare studio/services/ServerScriptService/DalbitFood/Tables.luau:645, where tablet places filter on IsDescendantOf(workspace). Backups: studio/context/Build5o.luau:19, :267-268.
- Scenario: Build5o.swap moves the live district (and the Building) into ServerStorage as `<name>_Pre5o`, tags included; docs/detail-notes/6c records such backups lingering. While one is there, GetTagged returns the live boutique anchors and their twins. Each slot's list then holds two `DisplayAnchor<i>` per index with the same Index and Name (Shops.luau:1211, 1217), so their order is arbitrary. `want[a] = bySlot[slot][i]` then deals the slot's items across both copies: the live vitrines show about half the items, out of order, and the rest stand empty. The backup's lift anchors also get featured models built in ServerStorage.
- Evidence: Displays.server.luau:133, :160, :163, then Tables.luau:645
  ```
  	for _, a in CollectionService:GetTagged(D.AnchorTag) do
  			return x.Name < y.Name
  			want[a] = bySlot[slot][i] or false
  		if anchor:IsA("Attachment") and anchor.Name == T.TabletPlaceName and anchor:IsDescendantOf(workspace) then
  ```
- Fix direction: skip anchors and prompts that aren't under the Workspace, as Tables.syncPlaces does.
- Related: docs/ops/release-check.md:4 (backups are deleted at turn close)
- Source: handoff from scope 13b

## Coverage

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
