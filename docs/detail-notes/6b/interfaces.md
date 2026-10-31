# 6b1 stage A runtime contract (builder2, the interface owner)

Worktree /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-19-builder2, branch b2-food. Never merged to main in stage A.

## Folders (Rojo-mapped; no project change)
- studio/services/ServerScriptService/DalbitFood/  -> ServerScriptService.DalbitFood (server)
- studio/services/ReplicatedStorage/DalbitFood/    -> ReplicatedStorage.DalbitFood (shared pure + clients)
- studio/npc/ -> ServerScriptService.DalbitNpcs (Life, Service, Staff, Machine, Kitchen)
Tests in a tests/ subfolder (ignored by Rojo), run with luau (/opt/homebrew/bin/luau).

## Shared pure modules (ReplicatedStorage.DalbitFood)
- Grill (exists): cfg = Kit.Food.Grill. ATTR names: PieceId, Cut, Class, Down, DownAt, Secs1, Secs2, Frozen.
- FoodTone: tone(tones, class, stage, fraction) -> Color3, material; fatTone(...); sear(...); glaze(...);
  part(tones, class, role, stage, fraction) -> Color3, material, transparency; STAGES; publish(tones) -> attributes;
  fromAttributes(Configuration:GetAttributes()) -> tones. Tones come from Kit.Palette's Beef*/Pork* entries; the
  server publishes them as the Configuration "Tones" (FoodModels.publishTones).
- MenuData (exists).

## Server modules (ServerScriptService.DalbitFood)
- Tables (integration slice): the registry.
  Tables.start(); Tables.all() -> {grillKey}; Tables.grillOf(key) -> Grill record; Tables.size(key);
  Tables.seatsOf(key) -> {Seat}; Tables.ofSeat(seat) -> key?; Tables.plane(key) -> CFrame (cooking plane centre, +Y up), radius;
  Tables.plateOf(key, seat) -> Model? (the diner's plate; a stub until builder1's live setting);
  Tables.partOf(key) -> the grill Part; Tables.modelOf(key) -> the table Model (nil for a trench section).
  Names (tag, attributes, Seats/SeatList) are Kit.Grills'.
  Grills are Parts tagged "DalbitGrill" with attributes GrillKey, GrillSize (a Kit.Food.Grill.Capacity key);
  the Part's top face centre is the cooking plane's centre, its X and Z sizes the cooking area; its seats are the
  Seats under the nearest ancestor Model holding Seats, or the targets of the ObjectValues in the Folder an
  ObjectValue "Seats" on the Part points at (the trench's sections);
  for the grill tables the runtime tags at start from each table model's SizzleAt.
- FoodModels (exists; builder2 owns): tray, plate, meatPlate, meat, stewPot, sojuBottle, sojuGlass, beerGlass,
  banchan, tablet; setLevel, setFill, recolour; footprint(kind) -> radius on the table top (MeatPlate, StewPot, Plate,
  Banchan, SojuBottle, SojuGlass, BeerGlass).
- Setting (builder1 builds it, A5; the integration slice ships a stub with these names):
  Setting.register(grillKey, parts) -- the empty setting's parts for that grill (the grill tables' are found by
  the runtime from TableSetting_<x>_<y>; the trench's owner registers each section's parts at build);
  Setting.seat(grillKey) / Setting.clear(grillKey) -- hide the empty setting and lay the live one, and put it back;
  Setting.plateOf(grillKey, seat) -> Model? (the shown plate, a flair one when equipped);
  Setting.spot(grillKey, r) -> x, y, z, yaw: the plan point and bearing for the next delivered item of footprint
  radius r (FoodModels.footprint(kind)), clear of the places; Setting.clear frees them. The setting owns the table's
  layout; the runtime lays every delivered item through it.
  The live setting's pieces live under Workspace.DalbitFood/Settings/<grillKey> with FoodKind, FoodItem and
  Level/Fill as delivered food carries them: Eat's reach (glasses, bottles, dishes) and the banchan refill read both
  Settings/<key> and Tables/<key>; "food on the table" (FoodBus.hasFood) reads Tables/<key> only. An ordered Banchan
  item or a REFILL fills every Banchan dish back to full; new dishes are laid only when the table has none. A Glass
  of any Fill can be poured into.
  Flair (6c, stored by the stub, placed by A5): Setting.equip(player, set?) ({Chopsticks?, Cup?, Plate?, Tongs?}; nil
  clears); Setting.flairOf(player) -> set?; Setting.flairBuilder(slot, fn).
- ServiceLift (builder3, B1; ServerScriptService.DalbitLifts.ServiceLift): stand(floor) -> CFrame;
  load(from, to, tray, ticketId) -> boolean; Arrived (event: ticketId, floor); unload(ticketId) -> Model?;
  rackFree(floor) -> number; call(floor). ticketId is the Kitchen ticket's id as a string; floors are Kit.Lifts keys;
  the tray a Model with a PrimaryPart (FoodBus.trayFor). Life retries load each step until it returns true (load
  calls the car), then Kitchen.boarded times the ride from there; Arrived -> Kitchen.arrive; at the pickup the runner
  queues an unload that Life retries each step until the tray comes off (destroyed then), and a departed party's
  tray comes off the same way. Kitchen's ride timer stays the fallback.
- MenuServer (ModuleScript; Menu.server only requires it): MenuServer.hooks {mayOrderAt, placeOf, onOrder, onRefill,
  onCheck} (Food sets them), MenuServer.showMenu(player, key?), MenuServer.showOrders(player, key, list), .items.
- Toast, Eat (client slice): Toast.start(origin, members, opts {anim, clink}) -> handle.
- FoodBus (integration slice; ServerScriptService.DalbitNpcs.FoodBus, a ModuleScript holding shared refs):
  FoodBus.kitchen (Life's Kitchen), FoodBus.Delivered (BindableEvent: tray record from Kitchen.update),
  FoodBus.order(spec) for players' orders (Life fills: spec {owner, key, seat, items (kitchen classes), payload}).
  A Delivered tray's owner is the Player for a player's tray, else nil. Food fills FoodBus.keyOf(seat),
  FoodBus.hasFood(key), FoodBus.npcGrill(key, rng) -> actions, FoodBus.help(key) -> action?, FoodBus.sendGift.
  Gifts: FoodBus.setGiftRule(fn(from, toKey, itemKey) -> ok, reason?); FoodBus.gift(from, toKey, itemKey) -> ok,
  reason? ("NoRule" without a rule); a player-priority ticket for a table with a seated party, payload {giftFrom,
  giftName, basket}; delivered models get GiftFrom and GiftName; ServerStorage.DalbitFood.GiftDelivered (BindableEvent):
  (fromUserId, toKey, itemKey, recipients {Player seated there}).

## Workspace
- Workspace.DalbitFood/Grills/<GrillKey>/Piece_<id>: a Model from FoodModels.meat; the Grill.encode attributes on
  the Model; each meat part carries attributes FoodSide (1 or 2, the Grill side) and FoodRole ("tone"|"fat"|"sear"|"glaze").
  The server places and turns the model (a flip turns it over); clients only recolour.
- Workspace.DalbitFood/Tables/<GrillKey>/: delivered plates, pots, bottles, glasses (FoodModels), each Model
  carrying FoodItem (menu item key), FoodKind ("Meat"|"Plate"|"Stew"|"Bottle"|"Glass"|"Banchan"), Level/Fill.

## Remotes: ReplicatedStorage.DalbitFood.Remotes (server creates)
- From Menu: OpenMenu, Order, Refill, Check, Orders (as built).
- Grill (client -> server): ("place", grillKey, sourceModel) | ("flip", grillKey, pieceId) | ("take", grillKey, pieceId)
- Act (client -> server): ("pick", model) | ("bite") | ("sip") | ("pour", targetGlass) | ("toast") | ("drop")
- ToastCue (server -> clients): (cueServerTime, centre Vector3, members {Model}, opts {anim, clink})
- ToastDone (ServerStorage.DalbitFood, BindableEvent; 6c's earning): (key, players {Player}, count, kind) once per
  toast at its cue. key is the table's GrillKey (or the opts.key a caller gives Toast.start; nil standing), count is
  everyone who clinked, NPCs included, kind is "Toast" unless Toast.start's opts.kind says otherwise (6b2's tower).

## Held items (on the character Model)
- attributes HeldItem (item key), HeldKind ("Glass"|"Bottle"|"Food"|"Card"), SipAt (server time of last sip/bite);
  the held model welded under the character as Model "Held".

## Events
- ServerStorage.DalbitFood.MealComplete (BindableEvent): (player, mealId, {items={[key]=n}, bites=n, checked=bool});
  mealId = "<tableKey>:<userId>:<sitting start server ms>". A meal completes when a player's sitting ends after at least
  one served ticket and one bite or sip.

## Empty settings and tablets (agreed with builder3)
- Setting registers every part (or every BasePart of a Model or Folder) carrying the attribute SettingOf =
  "<GrillKey>", at start and as instances appear; the grill tables' TableSetting_<x>_<y> chunks are matched by name.
- The runtime places FoodModels.tablet at a grill Part's TabletAt CFrame attribute when it has one, else at a spot
  computed from its table; the tablet carries GrillKey and Place.

## Jobs (6c's clocked-in player takes the same jobs; studio/npc/Service.luau, Staff.luau, Kitchen.luau headers)
- Service is the house's one job queue. Kinds: Order, Bill, Visit (a party's own), Cook, Plate, Lift, Carry (a
  ticket's steps). A taker is any key (an NPC's id, or a player key); its role decides what it may take
  (Kit.Npc.JobRoles[kind][role]: Cook -> Cook; Plate -> Pass; Lift -> Pass and runner servers; Order, Bill, Visit,
  Carry -> Server).
- Take: Service.takeAs(q, taker, role, zones, now, cfg, skip) -> job? (zones a set; the kitchen's steps are in
  Kit.Food.Kitchen.Zone). Act for job.duration or cfg.ActTime[kind]. Finish: Service.finish(q, job) -> party event?;
  Kitchen.update sees a ticket's finished step and posts its next. Can't reach: Service.giveBack(q, taker).
- A Lift's load: Kitchen.loaded(k, ticketId, now); the car's arrival: Kitchen.arrive(k, ticketId, now).
- The chef at the pass (6b2, decision 74): Kitchen.claimPlate(k, key, taker, now) -> ticket? takes the Plate job of
  the oldest Ready ticket for that table key for taker and marks it chefPlate; the taker ends it with Service.finish
  (update moves it on to the carry) or hands it back with Kitchen.unclaim(k, ticket). The MENU panel shows the
  ticket as CHEF'S PLATE from the claim until it is served.
- Toast.start's opts.key is the table's GrillKey, else the seat group's key (lounge, ECLIPSE).
- Clocking in (ServerScriptService.DalbitNpcs.StaffBus; Life fills it): StaffBus.clockIn(taker, role) -> NPC id? parks a
  free NPC of that role (nil when none is free); StaffBus.clockOut(taker) returns it to its post; leaving clocks out.
