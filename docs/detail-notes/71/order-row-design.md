# Brief 71: the order row over the tablets, build design

Design helper (opus) for builder food. Read-only survey of branch `food-71` at `707200be2`; spec is
`docs/prompts/71-order-progress.md` (its numbered items). This note is a planning deliverable: it authorizes no code
change by itself. Paths are from the worktree root. Line numbers are at `707200be2`; re-check them before editing.

Handoff workflow: not offered; assessed unnecessary (four one-context implementer sub-tasks from one skeleton, under a
builder that keeps its own area file).

## 1. Data source: what a ticket says about its menu items

- Tickets live in `FoodBus.kitchen.tickets` (`studio/npc/Kitchen.luau:122-127`, the exported `Kitchen` type). Read the
  list directly, by `ticket.key`. Do not use `Kitchen.of(kitchen, player)`, which is how FoodMeals:381 and
  FoodTablets:296 read it, because that sees only players' tickets. Direct reads have precedent at FoodMeals.luau:337
  (`kitchen.tickets`) and FoodMoves.luau:67. No npc change is needed.
- **Player and gift tickets** carry `payload.basket` (`{ [itemKey] = n }` over the whole order). A ticket's own items
  are `FoodRules.basketOf(payload.basket, MenuServer.items, ticket.items, T)` (FoodRules.luau:143). This is the call
  the panel uses (FoodMeals.luau:389). It also splits a bar-lane ticket (the bar's classes) from the kitchen's tickets
  of the same order. A gift's payload is `{ giftFrom, giftName, basket = { [itemKey] = 1 } }` (FoodBus.luau gift notes).
- **NPC party tickets carry no payload.** `LifeFood.foodSpec` (studio/npc/LifeFood.luau:76-99) sends kitchen classes
  only (`Kitchen.partyOrder`). What lands is laid per class with the class name as its FoodItem
  (FoodRules.layPieces:563-569). For example, `LAY.Drink("Drink", n)` lays `DrinkLay.Default` (a soju bottle and
  glasses), and a MeatSet lays a random `NpcCuts` cut. No menu item exists for an NPC ticket. **Recommendation (open
  question Q1):** add `Kit.Food.OrderRow.ClassItem = { [kitchen class] = menu item key }`. It names, per class, the
  menu item whose MENU model matches the lay best (for Drink, the soju item, so it matches `DrinkLay.Default`;
  `Card.Recipes.Drink` is a BeerGlass, which would mismatch). The row then always carries menu item keys, and one
  icon path (MenuCardFood) covers every ticket.
- Row key: a ticket belongs to the tablet whose key equals `ticket.key`, either a grill key or a TabletPlace Key. An
  NPC party at a seat group with no grill and no tablet place (key `g.key`) has no tablet and so no row. That is
  correct under item 7.

## 2. Phases, and the pickup moment

Kitchen clock: `os.clock()` (FoodBus.luau:9; LifeController.luau:135). `ticket.times` holds `released, cooked, plated,
loaded, arrived, served`. `cookTime` and `plateTime` are on the ticket (Kitchen.luau:298-318): each is the slowest
class's value, and a bar ticket's plateTime is its cook plus plate. Read those fields, never Kit.

| Ticket state (Kitchen.STATES) | Panel word (`FoodRules.stateWord`, Kit `TicketState` 14949) | Row phase |
|---|---|---|
| Held, Rail | Sent | **Waiting** (dim icon, empty ring) |
| Cooking, Ready, Plating (chefPlate: ChefPlate) | Cooking | **Cooking**, start `cookStart`, length `(cookTime or 0) + plateTime` (cookTime is nil for fast and bar tickets) |
| Plated, Loading, InLift, Arrived, Carried, before pickup | OnItsWay | **Cooking**, `done = true` (ring full at rest) |
| the same states, after pickup | OnItsWay | **Carrying**, start = the pickup, length = carry estimate (§3) |
| delivered (`FoodBus.Delivered`) | gone | **Landed**, start = delivered |

- The phase comes from `FoodRules.stateWord` plus the pickup stamp, so one mapping feeds both YOUR ORDERS and the row
  (item 14). Before the pickup the panel says ON ITS WAY while the ring stands full at rest; whether that counts as a
  disagreement is Q7. This maps Rail to Waiting; the caller's sketch had Rail as Cooking (Q2). `cookStart` is
  `times.released`. If the publisher saw the ticket in Rail, `cookStart` is instead the first step it saw the
  Cooking word. A ticket first seen already cooking (a server restart) uses `times.released`.
- **Pickup moment.** `FoodBus.trayFor(ticket)` is called through `TrayCarry.fill` when a server's hand first takes the
  set (`trayStepOf`, LifeJobs.luau:538-551):
  - Carry: when the server enters ToTable, after ToPickup and AtPickup, so the server is at the pass, the bar or the
    lower lift door with the tray (Staff.luau:58).
  - Lift: when the runner enters ToLift at the pass (Staff.luau:59). LifeFood.luau:409 fills at the car's load if
    the set is still missing.
  - A lower-floor tray's second server does not call trayFor again; the set is already in the book (`offRack`).
  - A Carry that is given back is filled again for the next taker (TrayCarry.luau:300-317), so trayFor can run more
    than once per ticket. **Rule: the latest trayFor call is the carry start.** A re-take restarts the ring.
- **The food side can stamp this alone**, in `FoodTray.trayFor` (FoodTray.luau, not on quality's list). No npc change
  is needed. Between Plated and the pickup, the ticket is Plated (Carry open) and then Carried while its taker walks
  to the pickup (ToPickup) or waits at a lift pickup (AtPickup). All of that is "before pickup": Cooking with done,
  ring full at rest.
- **Fallback when trayFor never fires** (FoodTray not running, or `fill` warned "NoFood"): the first step that sees
  state Loading or Carried becomes the carry start. Warn once per ticket. The ring then still runs.
- **Kitchen overrun:** Rail and Ready are queue waits, so Cooking can run past `cookTime + plateTime`. The general hold
  rule (§7) covers it. `done` is set once `times.plated` exists.

## 3. Carry length

- Life has no route length to give. `serverWant` (studio/npc/LifeStaff.luau:110-255) hands NpcWalk a goal, and the
  path is planned inside `NpcWalk.walkTo` (`ComputeAsync`, NpcWalk.luau:527). trayFor runs inside Life's step, so
  nothing may yield there. A server walks at `Kit.Npc.WalkSpeed` (`npc.cfg.WalkSpeed` through
  LifeBodies.luau:84; Kit.luau:12765).
- **Recommendation: compute it on the food side, with no npc change.** At the publisher's first step after the pickup,
  the trays FoodTray returned are already welded at the hand and parented. The board's position is the start point.
  - Same floor: `flat(trayAt, tabletAt) * Detour / Kit.Npc.WalkSpeed`.
  - Lift tray: `flat(trayAt, stand(MAIN)) * Detour / W + Kitchen.ride(Kit.Food.Kitchen, floor) + flat(stand(floor),
    tabletAt) * Detour / W`.
  - `stand(floor)` is `ServerScriptService.DalbitLifts.ServiceLift.stand(floor): CFrame`
    (studio/lifts/ServiceLift.luau:10,187), required the way `LifeLinks.liftCar` does (pcall). This reuses the lifts'
    own load and pickup points rather than copying LifePlaces.
  - With no tray position, the publisher uses `Kit.Food.OrderRow.CarryFallback` seconds and warns once.
  - `Detour` (Kit) is the path-over-straight-line factor and is tuned in the Play check. This is a straight-line
    estimate standing in for "the server's route" (Q3): the hold-short rule absorbs its error and any car wait.
- The pure part (`OrderRowFeed.carrySeconds`) is offline-testable; alternatives are in Q3. Assumed, not verified: the
  trays are parented by the next food tick (the grip is in the fill's `handStep`), and staff are never tipsy-slowed.

## 4. Landed

- `FoodBus.Delivered` gives `{ ticket = t.id (a number), key, items, payload, lift, times, ... }` (Kitchen.luau:260
  `trayOf`). The publisher connects to it itself and keeps the connection, as FoodTablets does with JobDone.
- On Delivered, the ticket's entries become Landed with `start` = now in server time. The server keeps the Landed
  entry, because the ticket has already left the kitchen. It drops the entry after `LandedFlash + FadeSeconds`.
- **A ticket that vanishes with no Delivered** (`Kitchen.drop` when a party leaves, or `TrayCarry.DELIVERY.None`) has
  its entries removed at once, with no flash.

## 5. Published state, owner and transport

- **Owner:** a new `ServerScriptService/DalbitFood/FoodOrderRow.luau`, created and stepped by **FoodTablets**, which
  already owns the tablet Models' attributes (Screen, OrderLine; FoodTablets.luau:12-15), holds `m` and `st`, has
  `notes()` run every food tick (Food.server.luau:418) and `reset()` on a new Building (395), where ticket ids restart
  and the publisher's books clear. Phases come from `FoodRules.stateWord`, the panel's own mapping (item 14).
- **Transport:** one string attribute on each tablet Model, the entries as JSON (`HttpService:JSONEncode`; precedent
  MenuServer.luau:90 `ItemsAttribute`).
  - It is written only when its encoding differs from what that tablet **Model instance** last got, tracked per
    Model and not per key, because tablets are built lazily and rebuilt. Nothing is sent per frame, and every phase
    change arrives as one atomic update.
  - It replicates to every client (item 6); tablets stream Atomic (FoodDevices.luau:110). Names are frozen tables in
    `OrderRowRules` (`ATTR.Row`, `FIELD.*`).
  - A Folder of Configurations, in the TableItems style, was considered and rejected: it needs many instances per
    tablet, and a client can see a partial update.
- **Shape**, an array already in row order: `{ id: string, item: string, count: number, phase:
  "Waiting"|"Cooking"|"Carrying"|"Landed", start: number (workspace:GetServerTimeNow() terms), length: number, done:
  boolean }`.
  - `id` is stable for the entry's life: the ticket id and the item key (`"<ticket>:<item>"`), or the item key alone
    if Q5 merges across tickets. The client keys its icons by `id`, so a ViewportFrame survives a phase change and a
    Landed entry fades in place.
- **Anchor:** each tablet Model under `Workspace.DalbitFood.Tablets`. These are grills' tablets and tablet places'
  tablets alike (TabletScreenClient.client.luau:3; `Kit.Food.Eat.WorkspaceFolder`, `Kit.Food.Table.TabletsFolder`).
  The client stands the row `Kit.Food.OrderRow.Lift` studs above the Model's bounding-box top, with Adornee the
  tablet's Screen part (TabletScreenClient already waits for that part as it streams in) and a world offset up. A tablet place with
  `Tables.hasTablet` false has no Model and no row (Q4).
- **The one Food.server line (quality's file).** FoodTray is built at Food.server.luau:287 and FoodTablets at 178;
  only Food.server sees both. Proposed one line after line 289 (`FoodBus.trayForJob = foodTray.trayForJob`):
  `tablets.usePickups(foodTray.pickup)`. Nothing else in Food.server changes. Until the line lands, the publisher runs
  on the §2 fallback. Bring it to builder quality, or take it at their merge.

## 6. Drawing

- **Icon model:** reuse `MenuCardFood.new(Kit)` (ReplicatedStorage/DalbitFood/MenuCardFood.luau). It builds the
  item's MENU model through `MenuCardModel.of` and FoodRecipes, the one builder. Cache it per key exactly as
  Hotbar.client.luau:207-224 `menuModel` does. When FoodModels and FoodRecipes switch to meshes, the rings follow with
  no change here (item 5).
- **Framing:** reuse `MenuCardLayout.distance`, `offset` and `turn` with `Kit.Food.Menu.Card` (as
  MenuCard.luau:185-214). For `turn`, pass a view copied from Card whose `TurnSpeed` is `360 / TurnSeconds`. The view
  is held at `Card.Yaw` while the LocalPlayer's `Kit.Motion.ReduceMotion` attribute (`Setting_ReduceMotion`,
  README §29) is true.
- **Ring:** reuse `AwayRingGui.build` (two clipped halves with stepped UIGradients; AwayRing.luau header). AwayRing
  empties clockwise. A filling ring needs its own pure function: `OrderRowRules.fillHalves(f)` returns `right = 180 +
  360*min(f, 0.5)` and `left = 360*max(f - 0.5, 0)`. That is clockwise from twelve, derived from AwayRing's rule "the
  visible side is p·(cos r, sin r) > 0". Its test checks f = 0, 0.25, 0.5, 0.75 and 1, and Play confirms the
  direction.
- **Look** (Kit.Display, Palette and Lighting unchanged; item 13):

  | Phase | Ring | Icon |
  |---|---|---|
  | Track (always) | `Display.Ring` at `RuleTransparency` | |
  | Waiting | empty | at `LedDim` |
  | Cooking | `Display.Ring` at `RingTransparency` (rest) | full |
  | Carrying | `RingLit` at 0 | full |
  | Landed | full, `RingLit` for LandedFlash | the whole icon fades over FadeSeconds |

  - The count badge (`2`, `3`...) and the `+N` chip are HudChips. `face = World` is confirmed on `chip`
    (HudChips.luau:13). On `pill` and `tag` it is assumed, so S3 checks it. They are px components, so the row lays
    out at design px under a UIScale set from the BillboardGui's AbsoluteSize on its change signal, not per frame.
  - Text is upper case through HudText, with no middle dot.
- **World:** one BillboardGui per near tablet, in PlayerGui, Adornee the tablet's Screen part (§5), with AlwaysOnTop false and
  LightInfluence 0 (the LED look).
  - Size in scale studs, `slots * (IconStuds + GapStuds)` by `IconStuds`: a fixed size in the world (item 11).
  - The client builds a row only for tablets within ShowDistance, checked every `CheckSeconds`, and drops it beyond,
    so few viewports exist (item 9). Whether the distance is measured from the character or the camera is Q8.
    `MaxDistance` is believed to measure from the camera (unconfirmed).
  - One RenderStepped connection turns the near rows' cameras. It allocates nothing per frame and is disconnected
    while no row is near or Reduce Motion is on.
  - Precedent for a world BillboardGui built under a Scope: `studio/npc/client/PartyMarker.luau`.
  - No ViewportFrame-in-BillboardGui exists in the repo yet; MoonPreview notes the reverse limit. **The client
    sub-task's first Play step proves a ViewportFrame draws inside a BillboardGui.** If it does not, the fallback is
    a SurfaceGui on a client-side, camera-facing part.
- **Landed close-up:** an entry past its fade is gone from the decoded list, and the UIListLayout closes the row up.
  With Reduce Motion on, nothing tweens.

## 7. Pure rules (item 15)

There are two pure modules, so the server feed and the client rules run in parallel.

**`ReplicatedStorage/DalbitFood/OrderRowRules.luau`** (shared; `--!strict`; no Roblox API). Test:
`.../DalbitFood/tests/order_row.luau`. Its header carries `-- luau studio/services/ReplicatedStorage/DalbitFood/tests/order_row.luau`,
which is how run_suites discovers a suite (docs/ops/gates.md:29-35). The style follows `tests/awayring.luau`.

- `ATTR`, `FIELD`, `PHASE` are frozen names tables.
- `encode(entries) -> string` and `decode(string) -> ({ Entry }?, why?)`. Decode type-checks every field and drops a
  bad entry with a reason.
- `row(entries, cap) -> { shown: { Entry }, more: number }`: the first `cap` entries in order, and `more` = the
  folded entries. The +N counts icons or quantity per Q6.
- `fraction(e, now, cfg) -> number`, the one hold rule for both passes: Waiting 0; Cooking with `done`, and Landed, 1;
  otherwise `min(cfg.Hold, max(0, now - e.start) / e.length)` (`length <= 0` gives `cfg.Hold`; `now < start`, clock
  skew, reads as the start).
- `alpha(e, now, cfg) -> number` is 1 except for Landed: 1 until `LandedFlash`, then linear to 0 over `FadeSeconds`.
- `gone(e, now, cfg) -> boolean`; `fillHalves(f) -> AwayRing.Halves`. The turn is `MenuCardLayout.turn` (§6).

**`ServerScriptService/DalbitFood/OrderRowFeed.luau`** (server, pure, values passed in). Test:
`.../DalbitFood/tests/order_row_feed.luau`.

- `entries(tickets, seen, now, conv, deps) -> { [key]: { Entry } }`: per tablet key, oldest ticket first (`born`, then
  id), then item key; items from the basket via `basketOf`, else per class through `ClassItem`; the same item on one
  ticket merges to one count (across tickets per Q5); phase from `stateWord` and the pickup book. `seen` is the
  per-ticket book: Rail seen, cooking since, pickup, carry seconds.
- `landed(tray, now) -> { Entry }`; `carrySeconds(...)`.
- `toServer(t, osNow, serverNow) = serverNow + (t - osNow)`. This converts Kitchen's `os.clock()` stamps once, at
  publish. Food's own `t` is already `workspace:GetServerTimeNow()` (FoodWorld.luau:13,147).

The tests drive each state and event once: the Waiting, Cooking, done, Carrying and Landed transitions; a re-take
restarting the pickup; vanish with no Delivered; overrun holding at Hold; skew; the cap with +N; merge; NPC class
items; a lift tray summing its legs.

## 8. Kit values

`Kit.Food.OrderRow` is runtime-only: no Build or context constructor reads it, so it merges with its scripts. Each
value carries its reason in Kit.

- From the brief: `MaxIcons 6` (item 4), `ShowDistance 24` (9), `TurnSeconds 8` (10), `IconStuds 1` (11),
  `LandedFlash 2` (8).
- Proposed (Q10): `FadeSeconds 0.5`, `Hold 0.95` ("just short of full"), `Detour 1.3` (tuned in Play),
  `CarryFallback 10`, `Lift 0.4` (studs above the tablet's top), `GapStuds 0.15`, `CheckSeconds 0.25`, and
  `ClassItem` (`Drink, Banchan, Plate, Stew, MeatSet` to MenuData item keys picked to match the lay; Q1).
- Look, by reference: `Track = Kit.Display.RuleTransparency`, `Rest = Kit.Display.RingTransparency`, `Lit = 0`,
  `WaitDim = Kit.Display.LedDim`, colours `Kit.Display.Ring` and `RingLit`.

## 9. File ownership

- **Touched files, none on quality's list.** New files: OrderRowRules, OrderRowFeed, FoodOrderRow, the client files;
  Kit.luau, a new block only.
  - FoodTablets.luau: it builds, steps (from `notes`) and resets FoodOrderRow, adds `usePickups`, and connects
    Delivered.
  - FoodTray.luau: it adds the pickup book and `pickup(id) -> { at: number (os.clock), trays: { Model } }?`, stamped
    at each `trayFor` with an injected clock, and keeps it until FoodOrderRow forgets the id.
- **Food.server.luau** needs the one line in §5 (quality's file). No other quality file is touched. FoodMeals is not
  edited. The one shared mapping, `FoodRules.stateWord`, is read, not changed.
- **studio/npc:** no change. The ticket list, `ticket.times`, `cookTime` and `plateTime`, trayFor and Delivered are
  all existing contracts.

## 10. Sub-tasks

**S0, skeleton (lands first; one implementer):** the `Kit.Food.OrderRow` block, and `OrderRowRules.luau` with its
types (`Entry`, `Phase`, `Config`), frozen `ATTR`, `FIELD`, `PHASE`, and `encode`/`decode` implemented; the other
functions are typed stubs that error "not yet". After S0 the published shape is fixed.

**S1, rules and tests:** OrderRowRules' remaining functions and `tests/order_row.luau`.

**S2, server publisher:** `OrderRowFeed.luau`, `tests/order_row_feed.luau`, `FoodOrderRow.luau`, and the FoodTablets
and FoodTray edits. It writes the attribute via `OrderRowRules.encode` (no wait for S1), warns rate-limited on an
unknown item, a missing tablet and a missing lift module, and hands builder quality the Food.server line.

**S3, client drawer:**
- `OrderRowClient.client.luau` with its `.meta.json`, copied from TabletScreenClient's: thin wiring that finds
  tablets, watches `ATTR.Row` and runs the near check.
- `OrderRowView.luau`: one tablet's BillboardGui row, the badges and the chip, under a Scope.
- `OrderRowIcon.luau`: one ViewportFrame with an AwayRingGui ring, with `set(fraction, alpha, look)` and
  `turn(yaw)`.
- It codes against S0's types and stubs, and its first step is the BillboardGui-viewport Play proof.

**Docs (S2):** add the tablet's row attribute to README §31 (Ordering, House; mirror `studio/Workspace.README.lua`
from line 7139) and to `docs/detail-notes/6b/interfaces.md` C8.

**Interfaces:** S2 to S3 is the attribute (S0). S1 to S3 is `row`, `fraction`, `alpha` and `fillHalves` (S0's
types). S1 and S2 share only the `Entry` type.

**Verification:**
- `tools/rs/bin/which_suites` and `run_suites --only order_row`.
- The code-quality gate at 0 for every new file.
- The brief's item 16 Play check through a playtest subagent, which also tunes `Detour`.

## 11. Open questions

Each line gives the options, then the recommendation, which is also the default to build until answered.

- **Q1. NPC icons. ANSWERED (a).** (a) A Kit `ClassItem` representative item per class; (b) the class's `Card.Recipes`, which shows
  a beer glass where a soju bottle lands; (c) an npc change so parties order menu items. Build (a).
- **Q2. Rail.** (a) Waiting, as the panel's SENT shows; (b) Cooking from `released`, per the caller's sketch. Build (a).
- **Q3. Carry length. ANSWERED (a): straight line x `Detour` at walk speed plus the lift ride, `Hold` 0.95.** (a) A food-side straight-line estimate times `Detour`; (b) a cached PathfindingService length,
  async, so the ring jumps; (c) an npc hook exposing NpcWalk's planned path (for example
  `FoodBus.carryPlanned(ticketId, seconds)` from LifeStaff `serverStep`; npc-clock's work). Build (a). It needs the
  user's word, since the brief says "the server's route".
- **Q4. A tablet place with no tablet.** (a) No row; (b) anchor at the place's Attachment. Build (a).
- **Q5. The same item on two tickets. ANSWERED (b): one icon per menu item across the table's open tickets, its count the total, its ring the oldest open ticket's; when that ticket lands it flashes and the ring moves to the next. The published array stays per ticket; `OrderRowRules.row` merges into `Icon`.** (a) One icon per item per ticket, each with its own ring; (b) one icon per item
  across tickets, showing the oldest ticket's ring. Build (a); the brief's "items sent on one ticket move together"
  fits it.
- **Q6. What +N counts.** (a) The icons folded away; (b) the quantity folded away. Build (a).
- **Q7. Item 14 before the pickup.** (a) Accept a full rest ring beside ON ITS WAY; (b) start Carrying at Plated, which
  breaks "when a server picks up the tray". Build (a).
- **Q8. Distance.** (a) From the character; (b) from the camera (`MaxDistance`). Build (a), so third-person zoom
  doesn't hide near rows.
- **Q9. Fusion** (rules.md "UI is built with Fusion"). (a) OrderRowView in Fusion, with the hand-built AwayRingGui ring
  and HudChips mounted inside it as existing components; (b) a Fusion ring and badge first, migrating AwayRingGui.
  Build (a); that migration belongs to the component-hierarchy work, not this brief.
- **Q10. Proposed Kit values** that need the user's word: `FadeSeconds 0.5`, `Hold 0.95`, `Detour 1.3`,
  `CarryFallback 10`, `Lift 0.4`, `GapStuds 0.15`, and the `ClassItem` picks.
