# 6b1 stage A runtime contract (builder2, the interface owner)

Worktree /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-19-builder2, branch b2-food. Never merged to main in stage A.

## Folders (Rojo-mapped; no project change)
- studio/services/ServerScriptService/DalbitFood/  -> ServerScriptService.DalbitFood (server)
- studio/services/ReplicatedStorage/DalbitFood/    -> ReplicatedStorage.DalbitFood (shared pure + clients)
- studio/npc/ -> ServerScriptService.DalbitNpcs (Life, Service, Staff, Machine, Kitchen)
Tests in a tests/ subfolder (ignored by Rojo), run with luau (/opt/homebrew/bin/luau).

## Shared pure modules (ReplicatedStorage.DalbitFood)
- Grill (exists): cfg = Kit.Food.Grill. ATTR names: PieceId, Cut, Class, Down, DownAt, Secs1, Secs2, Frozen.
  Grill.adopt(grill, piece, now) -> piece?, "full"?: a piece taken from another grill cooks on here (a new id, its
  sides' seconds kept, the down side cooking from now); nil at capacity (item 38's move).
- FoodTone: tone(tones, class, stage, fraction) -> Color3, material; fatTone(...); sear(...); glaze(...);
  part(tones, class, role, stage, fraction) -> Color3, material, transparency; STAGES; publish(tones) -> attributes;
  fromAttributes(Configuration:GetAttributes()) -> tones. Tones come from Kit.Palette's Beef*/Pork* entries; the
  server publishes them as the Configuration "Tones" (FoodModels.publishTones).
- MenuData (exists); its kept basket (brief 22 item 35): kept() -> { key, basket }, keepOpen(kept, key) -> basket (the
  kept one at the same key, else emptied), keepEnd(kept) (emptied, no key); each changes the basket in place.
- MenuLayout (ReplicatedStorage.DalbitFood.MenuLayout; builder2's; pure): the MENU panel's arithmetic, in GUI units at
  ReferenceHeight. new(V, measure(text, "Chip" | "Label")) -> the panel's boxes (innerW, rowW, cellW, sendW, buttonW,
  countW, groupW, textX, textW, toW, targetW, counterW, stateW, barH, ordersBoxH; chipWidth, orderW(join), tagW,
  name(name, tag), title(giftsOn, where), head(shown, scroll?), chipsW(shown), list(rows), fixed(headH)); fit(L, V,
  shown, maxH) -> the panel's height, the list's height and rows (whole rows, 1 to Kit.Food.Menu.ListRows), whether the
  category chips stand in one row that scrolls across (when their grid would leave the list under MinListRows), and the
  head's height; where(Kit.Food.Place, name, seat) -> the title row's words (LabelFormat, SeatOnlyFormat for a "" name,
  the name alone with no seat, nil with neither); orderLine(V, { { count, name } }) -> an open order's one row, its
  first item then OrderLineSeparator and MoreFormat ("+N MORE", N its other kinds).
  Tested by tests/menulayout.luau at 844 x 390 and 1920 x 1080 with Studio-measured widths.
- FoodModels (builder2 owns; ReplicatedStorage.DalbitFood.FoodModels, on ReplicatedStorage.DalbitShared's Kit and
  Build.Props, so the server and the clients build with it alike): tray, plate, meatPlate, meat, stewPot, sojuBottle,
  sojuGlass, beerGlass, banchan, tablet, note(screen) -> SurfaceGui and setNote(note, lines?) (the tablet's note: a
  label a line, Kit.Food.Models.TabletNote's Line high, Row tall, Gap apart, Margin in, the block centred, the screen's
  faint menu rows hidden under it; nil turns it off and brings the rows back), giftCard (GiftCard.From over the name,
  each one row, Gap apart, Margin in; the name set smaller only when too wide), slab (a grill piece as one Part); setLevel, setFill, recolour,
  resolve (a Models finish as a Palette entry); footprint(kind) -> radius on the table top (MeatPlate, StewPot, Plate,
  Banchan, SojuBottle, SojuGlass, BeerGlass, GiftCard); plateSize, platePieceAt, plateTop (the stone plate's layout).
- TableItems, TableDetail, FoodRecipes: item 22, below.

## Server modules (ServerScriptService.DalbitFood)
- Tables (integration slice): the registry of the grills and the tablet places (TabletPlace, below).
  Tables.start(); Tables.all() -> {grillKey}; Tables.grillOf(key) -> Grill record; Tables.size(key);
  Tables.seatsOf(key) -> {Seat}; Tables.ofSeat(seat) -> key?; Tables.plane(key) -> CFrame (cooking plane centre, +Y up), radius;
  Tables.plateOf(key, seat) -> the diner's Plate entry or nil (Setting.plateOf);
  Tables.partOf(key) -> the grill Part; Tables.modelOf(key) -> the table Model (nil for a trench section).
  Names (tag, attributes, Seats/SeatList) are Kit.Grills'.
  Grills are Parts tagged "DalbitGrill" with attributes GrillKey, GrillSize (a Kit.Food.Grill.Capacity key);
  the Part's top face centre is the cooking plane's centre, its X and Z sizes the cooking area; its seats are the
  Seats under the nearest ancestor Model holding Seats, or the targets of the ObjectValues in the Folder an
  ObjectValue "Seats" on the Part points at (the trench's sections);
  for the grill tables the runtime tags at start from each table model's SizzleAt.
- Setting (builder1 builds it, A5; the integration slice ships a stub with these names):
  Setting.register(grillKey, parts) -- the empty setting's parts for that grill (the grill tables' are found by
  the runtime from TableSetting_<x>_<y>; the trench's owner registers each section's parts at build);
  Setting.seat(grillKey) / Setting.clear(grillKey) -- lay the live setting, each seat's empty place hidden while a
  diner's place is laid there (brief 22 item 40), and put it all back;
  Setting.ordered(player, grillKey) -- the player ordered there: a place re-taken after the CHECK holds again (item 41);
  Setting.plateOf(grillKey, seat) -> the diner's Plate entry (TableItems), or nil;
  Setting.spot(grillKey, r) -> x, y, z, yaw: the plan point and bearing for the next delivered item of footprint
  radius r (FoodModels.footprint(kind)), clear of the places; Setting.clear frees them. The setting owns the table's
  layout; the runtime lays every delivered item through it.
  The live setting's pieces are TableItems entries under Workspace.DalbitFood/Settings/<grillKey> with FoodKind,
  FoodItem and Level/Fill as delivered food carries them: Eat's reach (glasses, bottles, dishes) and the banchan refill read both
  Settings/<key> and Tables/<key>; "food on the table" (FoodBus.hasFood) reads Tables/<key> only. An ordered Banchan
  item or a REFILL fills every Banchan dish back to full; new dishes are laid only when the table has none. A Glass
  of any Fill can be poured into.
  Flair (6c, stored by Setting, written as the entries' FlairId by A5, worn by the clients' recipes):
  Setting.equip(player, set?) ({Chopsticks?, Cup?, Plate?, Tongs?}; nil clears); Setting.flairOf(player) -> set?;
  the builders are TableDetail.flair(slot, fn) (item 22).
- Moving a place (brief 22 item 38; builder1's Setting side, builder2's food side). Setting.placeOf(player) -> key?,
  seat?: the player's place wherever they sit. A player holding a place who settles at another table gets an offer
  (Dine's Offer*); SWITCH moves the personal setting (Plate, Utensils, place glass, Dish, the pieces on the plate) and
  its four hand spots (SettingSpots.move: Plate_, Drink_, Rest_ and Dip_<id> leave the old table and name the new
  seat; the Cup's Spot follows), and
  then fires Setting.onMoved(fn(player, fromKey, toKey, toSeat, info { oldEmpty, newOccupied, shared })) (task.spawn,
  so it runs before Setting.move returns); KEEP, or the card's timeout, fires nothing. The SWITCH remote takes only
  Kit.Food.Place.SwitchAction (PlaceRules.admit, before the limiter), one per Kit.Food.Place.SwitchGap per player
  (DalbitShared.Limiter, forgotten in Setting.leave), and a move across tables only to the seat the server offered
  (PlaceRules.offered). A placeless diner who sits on another diner's held place gets no place there while the hold
  lasts (PlaceRules.claim skips it; Setting.plateOf gives them no plate): the server sets the Player's
  Kit.Food.Place.TakenMatSizeAttribute and TakenMatAttribute (the held place's mat), and PlaceClient shows
  Kit.Food.Place.TakenText on it; both clear when they stand, claim a place or the table clears. Food's handler:
  - the meal: at a grill seat a player's meal is keyed by Setting.placeOf (so it stays at the old table on an offer or
    after KEEP); onMoved re-keys it to toKey. A tablet place keeps its seated rule.
  - personal, always moved: the held glass or bottle (its entry re-laid at the new table, the held copy's TableKey
    set to toKey; the put-back lands at the entry's Pivot as it is then), the player's own drinks (FoodRules.personal:
    Owner = their UserId and a Kit.Food.Table.PersonalClasses class), and their open drink orders
    (FoodRules.ticketMove: whole when a ticket holds only drinks, else its drinks split off with Kitchen.split).
  - shared (FoodRules.shared: info.shared and no other player's place still Setting.held at the old table): every
    player's and gift's open ticket at the old table, its grill pieces (Grill.take, then Grill.adopt at the new grill
    while it has room, the rest onto the mover's plate as taken pieces), its table food (re-laid at Setting.spot by
    FoodRules.footprintOf; its banchan dropped where the new table has dishes); then Setting.clear and the food
    cleared at the old table. Otherwise the shared things stay and clear as usual.
  - an entry moves by TableItems.set(Pivot) at a Setting.spot of the new table and a reparent to Tables/<toKey>.
  - the panel: MenuServer.follow(player, fromKey, toKey) sends OpenMenu (toKey, place, where, fromKey); a panel open at
    fromKey goes on at toKey and the kept basket moves (MenuData.keepMove); a closed panel stays closed.
- One place ending while the table stays sat (brief 22 items 40(b) and 41; builder1's 40-builder1, landing with item 36's
  Build): Setting.onEnded(fn(diner, key, seat)) clears the pieces on that diner's plate (a taken piece's entry names
  its Seat, TableItems.seat). Setting.ordered(player, key), from Food's hooks.onOrder, makes a place re-taken after a
  CHECK hold again. Food calls both only where Setting has them.
- ServiceLift (builder3, B1; ServerScriptService.DalbitLifts.ServiceLift): stand(floor) -> CFrame;
  load(from, to, tray, ticketId) -> boolean; Arrived (event: ticketId, floor); unload(ticketId) -> Model?;
  rackFree(floor) -> number; call(floor). ticketId is the Kitchen ticket's id as a string; floors are Kit.Lifts keys;
  the tray a Model with a PrimaryPart (FoodBus.trayFor). Life retries load each step until it returns true (load
  calls the car), then Kitchen.boarded times the ride from there and posts the tray's Carry, marked waiting
  (job.waiting), so a lower server walks to the pickup on 150 during the ride and waits there (Staff's AtPickup state);
  Arrived (or the ride timer) -> Kitchen.arrive clears waiting and the server leaves with it; at the pickup the server
  queues an unload that Life retries each step until the tray comes off (destroyed then), and a departed party's
  tray comes off the same way. Kitchen's ride timer stays the fallback. A ride-along tray (Jobs, "Riding along") is
  loaded only once its rider is aboard the service car (or riding without it), and comes off at the landing as its
  rider leaves the car for the table.
- MenuServer (ModuleScript; Menu.server only requires it): MenuServer.hooks {mayOrderAt, mayCheckAt, placeOf, onOrder,
  onCheck, onGift, onOpen, openOf} (Food sets them), MenuServer.showMenu(player, key?), MenuServer.follow(player, from,
  to), MenuServer.showOrders(player, key, list,
  checked, open), .items. hooks.openOf(player, key) -> Open? (below); nil holds no caps.
- Open items and the order caps (brief 22 item 30; MenuData.caps, full, held, open; MenuRules.basket's `open`):
  Open = { player, table, seated }, whole numbers. An item is open from its order until its tray is delivered: it
  counts while its ticket has a panel state (FoodRules.stateWord: Sent, Cooking, ChefPlate, OnItsWay), each ticket
  its share of its order's basket (FoodRules.basketOf), and a delivered ticket frees its items. `player` is the
  player's own open items at that table key; `table` is the sum over every player whose meal is at that key (the
  player included); `seated` is the key's occupied seats now (a grill's or a TabletPlace's, Tables.seatsOf) plus
  the players whose place there holds while they are away from it (Setting.placeOf), a seated owner once.
  FoodMeals.openAt counts them; hooks.openOf counts them at the order, so the last order is in them. Gifts are not
  counted (a gift ticket's owner is "Gift:...", not a Player, and a laid gift's entries, GiftFrom set and no Owner,
  hold no slot) nor held to these caps; NPC parties are not counted. A table holds at most
  Kit.Food.Menu.GiftMaxOpen unfinished gifts instead: its gift tickets in the kitchen (one a gift) plus its laid gift
  items not finished (FoodMeals.giftsAt over TableHolds.giftsInFlight and TableHolds.gifts); FoodBus.sendGift
  (FoodHooks') refuses the next with FoodNames.GIFT.TooManyGifts, which the panel shows as GiftWordTooManyGifts. Caps: Kit.Food.Menu.MaxOpenPerPlayer (24) for `player`, MaxOpenPerDiner (24) times `seated` for `table`
  (144 at a full 6-top). MenuData.full(n, open, V): PlayerFull when open.player + n passes the player's cap, else
  TableFull when open.table + n passes the table's, else nil. The server refuses a basket that does not fit
  (MenuRules.basket, the same reasons; silently, as for TooMany); the panel's + stops at the caps, and
  MenuData.held(basket, open, V) (the basket, or one item while it is empty) puts HeldWord<Reason> on ORDER
  (WAIT FOR DELIVERY, TABLE FULL) and disables it. The order row's counters: OpenPlayerFormat and OpenTableFormat with
  the open items plus the basket over the caps, each lit (Primary) at its cap; an item row's count is CountFormat
  (n / MaxPerItem).
- The order's step (brief 22 item 31): every MenuData item has `step`, one of Kit.Food.Menu.Steps (Pouring, Preparing,
  Cooking), set from its class (drinks Pouring; raw cuts, sets, desserts and the banchan refill Preparing; hot plates
  and stews Cooking); MenuData.check refuses a missing or unknown one. Each open order the server sends carries
  `step` = MenuData.step(items, its basket, V): the step of its slowest item. Slowest is Kit.Food.Menu.Pace (server
  only, a table derived in Kit from Kit.Food.Table.KitchenClass and Kit.Food.Kitchen.Classes): the cooked lane after
  the fast lane, then the longer cook, then the longer plating; items the kitchen finishes together (a dessert and a
  hot plate are both its Plate) take the later step in Steps. Kitchen.order already splits an order by lane (fast,
  cooked, bar), so the panel's lines are per ticket and each is worded on its own items. The panel shows
  Step<step> while the order is in StepState (Cooking), else State<state> (SENT, CHEF'S PLATE, ON ITS WAY).
- Toast, Eat (client slice): Toast.start(origin, members, opts {anim, clink}) -> handle.
- FoodBus (integration slice; ServerScriptService.DalbitNpcs.FoodBus, a ModuleScript holding shared refs):
  FoodBus.kitchen (Life's Kitchen), FoodBus.Delivered (BindableEvent: tray record from Kitchen.update),
  FoodBus.order(spec) for players' orders (Life fills: spec {owner, key, seat, items (kitchen classes), payload, place
  (the tablet's Place; nil is the kitchen's route)}; "Bar lanes" below). A Delivered tray's owner is the Player for a
  player's tray, else nil; it also carries lane, place and seat. Food fills FoodBus.keyOf(seat) (grills only),
  FoodBus.placeOf(seat) -> key?, place? (a grill's key and its tablet's Place, or a TabletPlace's Key and Place),
  FoodBus.hasFood(key), FoodBus.npcGrill(key, rng) -> actions, FoodBus.help(key) -> action?, FoodBus.sendGift.
  Life fills FoodBus.move(ticket, classes?, key, seat, place) -> ticket? (item 38): classes split off the ticket first
  (Kitchen.split; nil moves it whole), then Kitchen.rekey to key and seat with the area and floor an order from that
  seat gets (Life's Food.orderAt, shared with FoodBus.order and FoodBus.bill) and its Carry's walk group; a server
  already walking the tray plans its walk again. Life fills FoodBus.bill(seat) -> boolean (a player's CHECK): the
  table Food.orderAt gives for the seat and its place (FoodBus.placeOf's second value), so a seat in no seat group is
  its own one-seat table whose area is its place; the Bill ("Bill:" .. the group's key, at Kit.Npc.Priority.Bill) is
  posted in that area where a server covers it, else, on a ride-along floor while some server covers
  Kit.Food.Kitchen.RideZone, in RideZone with job.ride = the floor (Jobs, "A ride-along Bill"); false where neither
  holds. Kitchen.rekey: a posted Carry moves zone in place (taker and age kept); a new floor is
  taken only before the tray is plated, else refused (nil: the tray rides where it was going); the batch's key
  follows once all its tickets have. Kitchen.split: a ticket and batch of their own at the old ticket's step, its job
  posted (none while held; a riding part arrives by the ride timer).
  Routes: FoodBus.setRoute(where, fn), FoodBus.route(where, npc, from, to), where a floor or a staff site (Jobs,
  "Routes").
  Gifts: FoodBus.setGiftRule(fn(from, toKey, itemKey) -> ok, reason?); FoodBus.gift(from, toKey, itemKey) -> ok,
  reason? ("NoRule" without a rule); a player-priority ticket for a table with a seated party, payload {giftFrom,
  giftName, basket}; delivered models get GiftFrom and GiftName; ServerStorage.DalbitFood.GiftDelivered (BindableEvent):
  (fromUserId, toKey, itemKey, recipients {Player seated there}).

## Workspace
- Workspace.DalbitFood/Grills/<GrillKey>/Piece_<id>: the piece's slab, ONE server Part (FoodModels.slab: the cut's L
  by W by Kit.Food.Detail.SlabT[cut], the cut's own thickness, in its tone), carrying the Grill.encode attributes and
  MeatClass; the click target and the far look. The server places it and turns it over about its long axis on a flip;
  a take removes it (the piece goes on the taker's plate as a Piece entry). Near clients build the meat on it (item 22).
- Workspace.DalbitFood/Tables/<GrillKey>/: the delivered food as TableItems entries (item 22): MeatPlate, StewPot,
  Plate, SojuBottle, SojuGlass, Banchan, GiftCard and Piece (a taken grill piece), each with FoodItem (menu item key),
  FoodKind ("Meat"|"Plate"|"Stew"|"Bottle"|"Glass"|"Banchan"|"Piece"), Level/Fill. Every table folder (Tables',
  Settings', Grills') carries Centre and Floor.

## Remotes: ReplicatedStorage.DalbitFood.Remotes (server creates)
- From Menu: OpenMenu, Order, Check, Orders, Gifts, Gift, GiftResult (as built; a banchan refill is the menu item
  RefillBanchan, ordered through Order). OpenMenu (server -> client): (key, place, where) opens the MENU panel at a
  table, where = { name (capitals, at most Kit.Food.Menu.WhereNameMax characters), seat (a whole number, or nil) } or
  nil (a grill key: the panel reads the player's Dine folder); (nil) closes it at the meal's end and drops the kept
  basket; the same key again closes it, the basket kept.
- The MENU panel (MenuPanel, builder2's; README section 15): the title row shows where the player sits, right-aligned
  left of SEND (Secondary; hidden in the gift modes and under a note): at a Kit.Food.Menu.JoinPlaces place (a grill
  table) the Dine folder's Table and Seat (Kit.Food.Place.LabelFormat, or SeatOnlyFormat at a table with no number),
  else OpenMenu's `where`. The order bar: ORDER, CHECK, then JOIN (Kit.Food.Menu.JoinText, CHECK's size; ORDER takes
  the rest in whole Units), JOIN shown only at a JoinPlaces place while ReplicatedStorage.DalbitFood.<JoinModule>
  (builder1's PartyClient) is there; a press calls require(it).openJoin(). The panel closes as soon as the player
  leaves the seat they opened it on (a jump, standing, an unseat, another seat, death, a new character); the prompt
  opens it again with the unsent basket kept for that key (MenuData.keepOpen) until the server's OpenMenu nil. Orders (server -> client): (key, orders {{ id, items { [itemKey] = count },
  state (one of States), step (one of Steps, or nil for an order with no items) }}, checked, open (Open or nil));
  Food sends it when a ticket's state, the check or the open counts change.
- Grill (client -> server): ("place", grillKey, the MeatPlate entry's id) | ("flip", grillKey, pieceId) | ("take",
  grillKey, pieceId)
- Act (client -> server): ("toast") only (`Eat.REMOTE_ACT`); the server refuses any other act with no state change (a
  pick, pour, bite, sip or drop is the hand's, C2, or the tools')
- ToastCue (server -> clients): (cueServerTime, centre Vector3, members {Model}, opts {anim, clink})
- ToastDone (ServerStorage.DalbitFood, BindableEvent; 6c's earning): (key, players {Player}, count, kind, meals) once
  per toast at its cue. key is the table's GrillKey (or the opts.key a caller gives Toast.start; nil standing), count is
  everyone who clinked, NPCs included, kind is "Toast" unless Toast.start's opts.kind says otherwise (6b2's tower).
  meals[i] is players[i]'s meal id (FoodMeals.mealIdOf: their meal once a ticket of it is served) or false; the
  profile pays a toast's MOON only during a meal.

## Held items (on the character Model)
- attributes HeldItem (item key), HeldKind ("Glass"|"Bottle"|"Food"|"Card"), SipAt (server time of last sip/bite);
  the held model welded under the character as Model "Held": a glass's or bottle's is a server copy built from its
  recipe's full (FoodRecipes), carrying TableKey and ItemId, while its entry carries Held = true; food is a pair of
  chopsticks and a morsel. A sip or a pour writes the entry's Fill (and shows it on the copy); the put-back destroys
  the copy and clears Held. Sips count by Recipe (Kit.Food.Eat.Sips: SojuGlass, BeerGlass, Default). Another system's
  HeldKind (6b2's photocard) is replaced by a pick.

## Events
- ServerStorage.DalbitFood.MealComplete (BindableEvent): (player, mealId, {items={[key]=n}, bites=n, checked=bool});
  mealId = "<tableKey>:<userId>:<sitting start server ms>". A meal completes when a player's sitting ends after at least
  one served ticket and one bite or sip. A meal moved to another table (item 38) keeps its start, and its id names the table it ends at; a
  player's tray counts toward their meal wherever it was laid.

## Empty settings and tablets (agreed with builder3)
- Setting registers every part (or every BasePart of a Model or Folder) carrying the attribute SettingOf =
  "<GrillKey>", at start and as instances appear; the grill tables' TableSetting_<x>_<y> chunks are matched by name.
- The runtime places FoodModels.tablet at a grill Part's TabletAt CFrame attribute when it has one, else at a spot
  computed from its table; every tablet (a grill's, or a tablet place's at its Attachment, TabletPlace below)
  carries GrillKey (its table's key) and Place.

## Jobs (6c's clocked-in player takes the same jobs; studio/npc/Service.luau, Staff.luau, Kitchen.luau headers)
- Service is the house's one job queue. Kinds: Order, Bill, Visit (a party's own), Cook, Plate, Lift, Carry (a
  ticket's steps). A taker is any key (an NPC's id, or a player key); its role decides what it may take
  (Kit.Npc.JobRoles[kind][role]: Cook -> Cook; Plate -> Pass and Bartender; Lift -> Pass and Server (a runner covers the
  kitchen's zone; a ride-along Lift is any server's covering Kit.Food.Kitchen.RideZone); Order,
  Bill, Visit -> Server; Carry -> Server and Bartender).
- Take: Service.takeAs(q, taker, role, zones, now, cfg, skip) -> job? (zones a set; the kitchen's steps are in
  Kit.Food.Kitchen.Zone). Act for job.duration or cfg.ActTime[kind]. Finish: Service.finish(q, job) -> party event?;
  Kitchen.update sees a ticket's finished step and posts its next. Can't reach: Service.giveBack(q, taker).
- Priorities (Kit.Npc.Priority {Party 0, Player 1, Bill 2}; Kit.Food.Kitchen.Priority is the same table): the highest
  is taken first, then the oldest. An NPC party's jobs and tickets are Party (its own Bill included), a player's tickets
  and gifts Player, a player's CHECK (FoodBus.bill) Bill, above every other job.
- Preemption (Staff.update): a worker with nothing in hand and not acting (ToPickup, AtPickup, ToTable for an Order,
  Bill or Visit, or Returning to its post) takes a waiting job above both Priority.Player and the job it holds (today
  only a Bill), at once; the job it held goes back open as it was (Service.release(q, job): its age, priority and
  ticket kept). A player's ticket turns nobody (it goes first at the next take from a post); the full-load evening
  showed that turning walkers for players' tickets sends NPC parties to the Wait fallback. A worker away on another
  floor after a ride, or riding there (Riding; s.away, below), is never turned.
- A waiting job (job.waiting, Service.post opts.waiting): its place is not ready (a tray riding the service car); a
  taker walks there and waits (AtPickup) until Kitchen clears it, and no second tray is taken while it waits.
- A pre-taken job (Service.post opts.taker -> job.staff): posted already taken, so no other take sees it (a ride-along
  rider's Carry). A ride-along Lift carries job.ride = true, a ride-along Bill job.ride = the Kit.Lifts floor key it
  rides to (Service.post opts.ride).
- A Lift's load: Kitchen.loaded(k, ticketId, now); the car's arrival: Kitchen.arrive(k, ticketId, now).
- The service lift's floors (Kit.Food.Kitchen.LiftRide, read only through Kitchen.ride(cfg, floor) -> seconds?,
  rideAlong): an entry is a number (the ride's seconds: the lower floor, a lower server unloads at the pickup) or
  { Seconds = n, RideAlong = true } (a floor a server rides up to with the tray; decision 27, 6b2 interfaces item 4).
  Kit sets only the lower floor's entry, so no floor is a ride-along floor and no ticket rides along.
- Riding along (Kitchen, Staff, Life): a ride-along ticket's Lift job is posted in Kit.Food.Kitchen.RideZone =
  Kit.Npc.Areas["Main.Dining"].south ("DiningSouth", covered by ServerSouth, ServerFloater and ServerDining; Kit asserts
  some roster entry that may take a Lift covers it), so a main-floor server takes it and the pass never does. Its taker
  walks to the 151 load point and acts the load (Acting, ActTime.Lift), then enters Staff's Riding (goal "Ride", s.ride
  = the ticket id, s.away = true). Kitchen.loaded remembers the Lift's taker (t.rider) and posts the Carry at once,
  pre-taken by it and waiting; Riding adopts it. The runtime's ride reports Arrived (Failed counts the same) once the
  rider stands on the tray's floor; Riding goes to ToTable once it has landed and Kitchen.arrive (the car's
  ServiceLift.Arrived, or the ride timer) has cleared waiting. Landed with no Carry (the ticket was dropped) it goes
  home. After the delivery its Returning, while away, is the way home: walk to the landing, ride to its post's floor,
  walk to its post; s.away clears at the post. An away server is not lent to a clocked-in player (StaffBus.clockIn).
- A ride-along Bill (FoodBus.bill at a table on a ride-along floor no server there covers): posted in RideZone with
  job.ride = the floor. Its taker, from its post or turned on a walk (preemption), enters Riding at once with no tray
  (s.ride nil, s.away = true): AtPost -> Riding -> ToTable -> Acting -> Returning -> AtPost. The runtime's "Ride"
  want goes from Kit.Lifts.MAIN to job.ride (serverWant: the ticket's floor when s.ride is set, else the job's), first
  walking to the main landing (the want's landing flag); Arrived or Failed lands it, then it walks to the table, acts
  ActTime.Bill and goes home as a tray rider does. A Riding or away server is never turned, so a bill it rides for is
  not lost to a newer one; a bill dropped meanwhile (a new CHECK, the guest left) sends it home once landed.
- The ride itself (Life's Food.ride, the one riding step; a Ride want run in the server's walker thread, as every
  call there yields): Lifts.depart(from, 1, Kit.Npc.LiftWait, to, Kit.Lifts.Service.Bank) (b22-12), the walk aboard
  the ticket's spot during its hold, the tray let onto the car then (Food.rideLoad: kitchenStep holds a ride-along
  tray's ServiceLift.load until its rider is aboard, so both ride in one car), ticket.close(), ticket.landed(LiftWait),
  the walk out to ticket.exits[1] (set onto it if still aboard once the car stops waiting), ticket.out(). With no
  ticket (a floor not live, no spot, a timeout, the hold ran out on the boarding walk) or no landing, the rider is set
  onto the landing on the tray's floor (Food.landing(floor): ServiceLift.stand(floor), else the floor's own pickup,
  else Kit.Lifts.Floors[floor].teleport) and the tray rides alone. Up: from Kit.Lifts.MAIN to the ticket's floor (a
  bill's: job.ride, with no tray, by the main landing);
  home: from the floor the rider stands on to its post's floor. A rider's table walk off its post's floor is set onto
  its first point when it gives up, so a ridden tray is always served.
- Routes (6b2's JeongjaRoute; FoodBus): FoodBus.setRoute(where, fn), where a floor (a Kit.Lifts floor key) or a staff
  site (a StaffSites key: Kit.Npc.ParkSite, SKY GATE's park), with fn(npc, from: Vector3, to: Vector3) -> { Vector3 }?,
  hops? (nil clears its route). On the floor or staff site a server stands on (LifeGeo.floorAt), its walks there (to a
  table, its pickup and its post, and back to the landing) ask FoodBus.route(where, npc, from, to) first: fn's waypoints are followed in order to to, the
  walk's goal; hops, a set { [index] = true }, marks the waypoints reached by a scripted step (JeongjaRoute's walk =
  false points: the stepping stones, the plinth, the maru), each a scripted leg: the body moved every Heartbeat in a
  straight line to it, height included (a riser is climbed, not jumped), over the time a stroll takes (its length /
  Kit.Npc.WalkSpeed), facing the way it goes, then set exactly onto it (NpcWalk.setOnto); a halted walk stops where
  it is; the runs between them are walked as NpcWalk paths (Life's Food.followRoute). Without hops every waypoint is walked (NpcWalk.walkTo's points, no planning). The points are bare
  feet-height Vector3s, not waypoint records: Life's go makes them NpcWalk.walkTo's kept waypoints (the walker's feet
  first, the goal last). nil, an empty list
  or an error is the normal pathfinding. DalbitBars' Bars calls FoodBus.setRoute(Kit.Npc.ParkSite, fn) for the park's
  tea attendant, fn built on JeongjaRoute.path over SKY GATE's park page (SkyGateParkPlan's JEONGJA_ROUTE): its plan
  points taken into and out of the park's frame (the page's FRAME, BuildingFrame), hops the scripted points' indices
  (the stepping stones onward); nil, so pathfinding, where the walk does not cross the water.
- The chef at the pass (6b2, decision 74): Kitchen.claimPlate(k, key, taker, now) -> ticket? takes the Plate job of
  the oldest Ready ticket for that table key for taker and marks it chefPlate; the taker ends it with Service.finish
  (update moves it on to the carry) or hands it back with Kitchen.unclaim(k, ticket). The MENU panel shows the
  ticket as CHEF'S PLATE from the claim until it is served.
- Toast.start's opts.key is the seat's table key (Tables.ofSeat: a grill's GrillKey or a tablet place's Key, whose
  seated diners are the toast's members), else the seat group's key (a lounge with no tablet place).
- Bar lanes (brief 22 task 3; decisions 19, 24, 29, 68; agreed with builder4, 6b2 interfaces item 17):
  - Which places have a bar, and what it makes there (my reading of the decisions): Kit.Food.Menu.BarPlaces =
    "GlassBar,Umbra,Eclipse,Cart" (24: the three lower bars make their bar's drinks; 29 and 68: the cart's
    bartender). The Jeongja has no bar (18, 27: tea and desserts come from the kitchen by the service lift); Grill and
    Trench are the kitchen's. Kit.Food.Menu.BarClasses = "Drink": every DRINKS item, LIGHTSTICK SODA, the AFTER DARK
    drinks, UMBRA OLD FASHIONED and the champagne tower (Drink class) are the bar's at a bar place (19: "drinks by the
    bartender, food by the kitchen"); plates, stews, desserts and corn dogs ordered there keep the kitchen's route.
    Kit.Food.Menu.BarAllPlaces = "Cart": the cart's bar makes every class on its menu (answer 19: drinks, plates, stews,
    desserts and corn dogs), so a cart order is wholly lane Bar:Cart, made by the cart bartender; the glass bar's and
    UMBRA's food still come from the kitchen. MenuData.barMakes(item, place, V) is the per-item reading.
  - Kit.Food.Kitchen.Bar {Prefix "Bar:", Role "Bartender", Places (set, from BarPlaces), Classes (set of kitchen
    classes, from BarClasses through Kit.Food.Table.KitchenClass), All (set, from BarAllPlaces)}. Kitchen.lane(cfg, place) -> "Bar:<Place>" or nil;
    Kitchen.barMakes(cfg, place, class).
  - Kitchen.order(spec) takes spec.place and spec.seat. At a bar place the bar's classes are a third ticket: zone and lane
    "Bar:<Place>", no cook and no lift stage; its Plate job (the make: the slowest class's plate time, and its cook
    time too for a cooked class at an All place) and its Carry are both in zone "Bar:<Place>". The lane is per Place:
    several tablet place keys of one Place (Cart_1, Cart_Garden, Cart_Lounge) share Bar:Cart and its bartender. Every ticket carries lane (Kit.Food.Kitchen.Zone or the bar's), place and seat; so does each
    delivered tray (FoodBus.Delivered): seat is the Seat the order came from, which its Carry walks to, on the
    kitchen's route as on a bar's (a player's order and a gift; nil for an NPC party's, whose Carry walks to its
    table), so 6b2 lays a bar seat's drink there. Kitchen.rail and Kitchen.lamps list the kitchen's tickets only.
  - Life: Food.barPlace(place) keeps the place only while some Kit.Npc.Staff entry's zones cover its lane
    (HouseRules.covered counts every roster zone, "Bar:<Place>" included); with nobody on it the order goes the
    kitchen's way. builder4 gives the 6a bartenders their lanes (GlassBartender and B "Bar:GlassBar", UmbraBartender
    "Bar:Umbra", ClubBartender and B "Bar:Eclipse"; the bars' TabletPlace keys GlassBar_1, Umbra_1, Eclipse_1), and a
    bartender with no pickup in its entry fetches at its post. The champagne tower's coupe and tower models are 6b2's. FoodBus.order returns nil when a ticket would have nobody to carry it (no
    server covers the seat's table, and the bar does not make it all). A bar ticket's Carry walks to the seat it was
    ordered from (a one-seat group, in its table's venue when the seat is in a seat group). An NPC party's order uses
    FoodBus.placeOf: its key is the grill key, else the TabletPlace Key, else its seat group's key, and its place
    routes its drinks the same way.
  - A Bartender whose roster entry has zones (6b2's: zones {"Bar:Cart"}, post "Cart", pickup "Cart") works the
    queue like a server: it makes at its post (its Work animations) and carries from its pickup. A bartender with no
    zones keeps its post's work loop.
  - The cart's points: POSTS.Cart {at = Plan.CART_BAR_POST's x and y, facing along its yaw (a plan yaw of 0 faces +y)}
    and PICKUPS.Cart {at = Plan.CART_BAR_PICKUP, facing the post}, both on the main floor, built only when Plan has
    both. Without them a roster entry on post "Cart" is skipped with a warning, the lane has no bartender, and the
    cart's drinks go the kitchen's way. Once this lands, builder4 turns Kit.Npc.Errands.CartDrinks.on off.
- Clocking in (ServerScriptService.DalbitNpcs.StaffBus; Life fills it): StaffBus.clockIn(taker, role) -> NPC id? parks a
  free NPC of that role (nil when none is free); StaffBus.clockOut(taker) returns it to its post; leaving clocks out.

## Item 22: TableDetail (brief 22 items 22 and 25; builder2, builder1 fits A5 to it)
The server holds a table's setting and food as data, with server parts only where gameplay needs them (the grill
slabs, held copies, the tablet). Each client builds the detail. Values: Kit.Food.Detail (Radius 50, Hysteresis,
ScanSeconds, ClientFolder, Attr (every attribute name below), SeatRef, SlabT, Simple, CupSlot, PlateSlot).
- TableItems (ReplicatedStorage.DalbitFood.TableItems), the one writer and reader of entries. An entry is a
  Configuration named by a unique id under Tables/<key> or Settings/<key>, with Recipe, Pivot (CFrame: the foot,
  turned as Kit.yaw turns a plan yaw), Seed, and where they apply Food (a Kit.Finish.Banchan index), Cut, Class,
  Pieces, Level, Fill, FoodKind, FoodItem, MeatClass, GiftName, GiftFrom, FlairId, Owner (the UserId of the player
  whose tray laid it); Held while a server copy is in a hand; an ObjectValue child "Seat" for a diner's piece.
  add(folder, recipe, pivot, attrs) -> entry; set(entry, attrs) (TableItems.NONE clears one); remove(entry);
  read(entry) -> attrs (with Seat when it has one); entries(folder); seat(entry, seat); find(key, id) -> entry?;
  table(parent, key, centre?) -> the table folder with Centre (Vector3) and Floor (parent the root, or the table folder
  itself); with centre nil both are cleared and the table is judged per entry (below); floorOf(position) -> the Kit.Lifts floor nearest by height; pivot(x, y, z, yaw) -> CFrame;
  planOf(pivot, frame?) -> x, y, z, yaw; nearestFloor(floors, datum, height) with datum(key) a floor's datum
  (TableItems.datumOf builds it) (pure).
- TableDetail (ReplicatedStorage.DalbitFood.TableDetail; pure at require):
  define(recipe, { full = fn(parent, attrs, entry) -> Model, simple = fn(parent, attrs, entry) -> Model? (nil or
  returning nil: nothing far off), update = fn(model, attrs, changedName) -> boolean (true: shown on the full model;
  false: rebuilt) }); recipe(name); flair(slot, fn(itemId, attrs) -> Model?) (6c's client registry; it then tells every
  onFlair listener the slot, so a builder registered after the first scan, as ProfileFlairClient may be, still reaches
  the pieces already built); onFlair(cb(slot)) -> remove(); flairFor(slot);
  wear(slot, id, attrs) -> the flair Model, anchored and decor, or nil (a call with an id notes its slot, builder or
  not); worn() -> { [slot] = true }, the slots wear was asked for with an id since the last call, then cleared;
  near(wasNear, sameFloor, distance, cfg);
  scan(units, at, floor, near, cfg) -> near', changed (units { [id] = { centre, floor } }: tables judged as one by key,
  or one table judged per entry's entries by the client's id for each, each kind in its own scan); live { entryOf [model] = entry, slabOf [model] = slab,
  pieces [slab] = meat model } (one client's, shared by its scripts).
- TableDetailClient (ReplicatedStorage.DalbitFood.TableDetailClient, a Script with RunContext Client; not
  TableDetail.client, whose instance would share the module's name): registers FoodRecipes and, when it exists,
  ReplicatedStorage.DalbitFood.SettingRecipes (SettingRecipes.register(TableDetail)); watches Tables/<key>,
  Settings/<key> and Grills/<key>; every ScanSeconds decides what is near (the player's floor, within Radius; a near
  one goes far only past Radius plus Hysteresis): a table key one of whose folders carries a Centre as one, by that
  Centre and its Floor (a grill table swaps all at once); a table key whose folders carry none (a tablet place's) per
  entry, each by its Pivot's position and the floor of it (TableItems.floorOf, kept until the Pivot changes), a new
  entry decided as it comes; builds each entry's full or simple under Workspace.<ClientFolder>/<key>, stamps TableKey
  and ItemId on every model, rebuilds it only when its own state swaps or an attribute changes (update first, on a full model; a new Pivot moves it), holds none while
  Held. A near grill piece gets FoodRecipes.onSlab's meat on its slab, following its CFrame, the slab hidden locally
  (LocalTransparencyModifier); a far one shows the slab. Late flair: each build keeps the slots its recipe asked for
  with the entry's FlairId (worn() round the build); on onFlair(slot) every entry that asked for that slot is built
  again (a Cup glass, a Plate plate, the setting's Chopsticks and Tongs alike). A registration before the first scan
  changes nothing: no build has asked yet.
- FoodRecipes (ReplicatedStorage.DalbitFood.FoodRecipes; builder2's): Plate (Plate flair), Banchan, SojuGlass (Cup
  flair round the soju), BeerGlass, SojuBottle, MeatPlate, StewPot, GiftCard, Piece (a taken grill piece). Simple:
  one disc, part or cylinder each (Kit.Food.Detail.Simple); MeatPlate one slab and one per piece; GiftCard nothing;
  Piece one slab. FoodRecipes.onSlab(parent, slab) and follow(model, slab).
- What a delivered tray lays: FoodRules.layPieces(tray, items, Kit, hasBanchan, pick) -> pieces, refill, unknown (server,
  pure; the one rule, Food lays a grill table's, 6b2 a tablet place's). tray { items ({ [class] = n }, the ticket's
  classes), payload? ({ basket }: a player's tray lays the basket's items in those classes, else a party's tray lays
  by its classes) }; items MenuServer.items (MenuData's); hasBanchan whether the table has banchan dishes already;
  pick(weights) -> key, a weighted pick for an NPC party's meat cut (T.NpcCuts). pieces, in order (the basket's item
  keys sorted, else the classes sorted): { recipe, kind, cutKind?, count?, attrs }, one TableItems entry each:
  TableItems.add(folder, recipe, pivot, attrs) with a Seed added (recipe its Recipe; kind, cutKind and count
  FoodModels.footprint's, for a spot; attrs by Kit.Food.Detail.Attr's names, with FoodItem and FoodKind). Per meat
  item a MeatPlate (Class, Pieces = Kit.Food.Table.PlatePieces, MeatClass when the item names one; FoodKind Meat), per
  stew a StewPot (Stew), per plate or dessert a Plate (Plate), both at Levels[1]; per GlassesPerBottle drinks a
  SojuBottle (Bottle), then per drink a SojuGlass (Glass), Fill 1; per banchan item BanchanPer Banchan dishes (Food
  cycling Kit.Finish.Banchan, Levels[1]) where the table has none. refill true: the table's banchan dishes fill again
  (a refill item, or banchan where dishes are already laid; no new dishes then). A gift's GiftFrom, GiftName and
  GiftCard are Food's (gifts go to grills only).
- builder1's SettingRecipes: Utensils, Dish, ToolRest, Basket (not Cup: the place glass is a SojuGlass entry).
- FoodClient colours only what TableDetail built (live.pieces' meat) and the slabs (the up side's tone; within
  ColourRange every frame, else every ScanSeconds); its clicks map a model's TableKey and ItemId to the entry, and a
  slab or the meat on it (live.slabOf) to the piece.

## TabletPlace (agreed with builder4, 6b2's bar places; builder2's runtime)
A place with a tablet and no grill: the glass bar, UMBRA, ECLIPSE, the cart, the jeongja (decisions 24-30). Several keys
may share one Place, each its own group for the TABLE counter (brief 23 answer 11); builder4's: Cart_1 (DRINKS CART, 2
stools, a tablet), Cart_Garden (WIND PORTAL, 10 loungers, no tablet), Cart_Lounge (HALL LOUNGE, 8 sofa seats, no
tablet), GlassBar_1 (GLASS BAR, 7, a tablet), GlassBar_Lounge (BAR LOUNGE, 35, no tablet), Umbra_1, Eclipse_1 and
Jeongja_1 (SKY GARDEN), each with a tablet. The bar lane, bill, toast and detail work per key or per Place as below.
- The build: an Attachment named Kit.Food.Table.TabletPlaceName ("TabletPlace"), tagged TabletPlaceTag
  ("DalbitTabletPlace"), anywhere in the Workspace (the Building, DalbitContext.SkyGarden). Its WorldCFrame is the
  tablet's foot centre turned as its diners face (a grill's Kit.Grills.TabletAt). Attributes: TabletPlaceAttribute
  ("Place"), one of Kit.Food.Menu.Places; TabletPlaceKeyAttribute ("Key"), its key, unique among the grills and places
  and at most Kit.Food.Menu.MaxKeyLength characters (e.g. "Cart_1", "Jeongja_1"). A child ObjectValue TabletPlaceSeats
  ("Seats") names its seats: a Folder of ObjectValues to the Seats (the trench's Kit.Grills.SeatList shape, as
  builder4 builds it), or a Folder or Model holding the Seats (their order is the seat numbers in `where`). Optional:
  TabletPlaceTitleAttribute ("Name"), its own words for the MENU title row (capitals, at most
  Kit.Food.Menu.WhereNameMax characters; else Kit.Food.Menu.PlaceNames[place]); TabletPlaceTabletAttribute ("Tablet")
  = false builds no tablet (its WorldCFrame is then not read). One with a bad Place, Key or Name is left out with a
  warning (FoodRules.tabletPlace: BadPlace, BadKey, BadName).
- Tables.syncPlaces() (the runtime, every Kit.Food.Table.Tick) reads every tagged Attachment and makes the registry's
  places match: a new one in, a gone one out, a changed place, Attachment or seat list taken again. Tables.places() ->
  {key}; Tables.placeOf(key) -> place? (nil for a grill); Tables.anchorOf(key) -> Attachment?; Tables.titleOf(key) ->
  its Name?; Tables.hasTablet(key); Tables.tabletKeyOf(key) -> its own key when it has a tablet, else the first by name
  of the other keys of its Place that have one (FoodRules.tabletKey), else nil; Tables.ofSeat and
  Tables.seatsOf answer for a place's seats as for a grill's; Tables.grillKeyOf(seat) -> the grill key only. A place's
  key has no grill, size, plane, Part, Model or setting (grillOf, size, plane, partOf, modelOf nil; not in
  Tables.all()). A key is a grill's or a place's: the one registered first keeps it.
- The tablet: FoodModels.tablet at the Attachment's WorldCFrame under Workspace.DalbitFood/Tablets, named
  Tablet_<Key>, carrying Kit.Grills.Key (GrillKey) = the place's Key and Kit.Food.Menu.PlaceAttribute (Place) = its
  place, with the grill tablets' MENU prompt (for a player seated on one of its seats) and note (ORDER ON ITS WAY,
  THANK YOU). Built again when the Attachment, its place or its Tablet attribute changes; destroyed when it goes; none
  for Tablet = false.
- The seats' MENU prompts (DECISIONS b22-f21; brief 23 answer 11, one ordering menu at every order point): every seat
  of a tablet place (with a tablet or without) carries a ProximityPrompt of its own, named Kit.Food.Table.PromptName
  with the tablet prompt's ActionText, ObjectText, HoldDuration and Distance, parented to the Seat and tagged
  Kit.Food.Table.SeatPromptTag ("DalbitSeatMenu"). ReplicatedStorage.DalbitFood.SeatMenuClient shows it only to the
  seat's occupant (MaxActivationDistance 0 on every other client and while they are not on that seat); SeatClient (the
  sit prompts, by Kit.Seats.Name's tag) and PlaceClient (the tablets under Workspace.DalbitFood/Tablets) never touch it.
  The server's Triggered opens MENU for the key it was made for when the presser's Humanoid is the seat's Occupant and
  Tables.ofSeat(seat) is still that key. Grill tables keep their tablet only. The prompts follow Tables.syncPlaces
  every pass (a seat leaving a place loses its prompt).
- The title row (OpenMenu's `where`, MenuServer.hooks.whereOf): at a tablet place key FoodRules.where(Tables.titleOf(key),
  place, Tables.seatsOf(key), the player's seat, Kit.Food.Menu) = { name (the Attachment's Name, else PlaceNames'),
  seat (the seat's index in the key's seats, or nil) }; nil at a grill key.
- MENU: hooks.placeOf(key) is the place's own Place (a grill's: its tablet's, else DefaultPlace), so the panel lists
  that place's menu (MenuData's places) and the Order remote holds the basket to it; mayOrderAt holds an order to a
  player seated on one of its seats; mayCheckAt lets a CHECK through also from a player whose place is there
  (Setting.assigned: a CHECK the server takes just after its diner stood), and onCheck brings it to their place's
  seat then. REFILL BANCHAN is served only where banchan are laid (MenuData's places).
- Nothing grill-specific runs for a place's key: no sitting (Setting.seat or clear), grill act, NPC grilling, laying
  of a delivered tray, banchan or refill.
- A seat with no top of 6b2's own (a lounger, a sofa): 6b2 calls ServerScriptService.DalbitFood.SeatServe.lay(key, seat,
  pieces) -> laid {entry}, handed entry?, left {piece} for the pieces it found no spot for (pieces in layPieces'
  shape: { recipe, kind?, cutKind?, count?, attrs }; every entry gets a Seed and its seat, under Tables/<key>):
  1. the nearest top within Kit.Food.Eat.Reach of the seat, in sight of it (FoodRules.seatSpots on
     Kit.Food.Table.SeatTop: straight casts down round the seat from SeatTop.Over over the floor under it, Clear over
     the highest top a diner eats at, Plan.COUNTER_Z, so a shelf, panel or canopy overhead is above them; any top at
     least SeatTop.Min over that floor, between a foot rail and the hall lounge's low table, so that table counts and a
     foot rail does not; a Seat, any other seat's furniture Model, characters, NPCs and the food folders are skipped,
     and of the seat's own furniture its seat and back: its own Model whole when it holds no other Seat, else the parts
     standing no higher than the seat's top or not in front of its front edge, so a booth's or banquette run's table
     is a top) takes them; a top where no piece fits is no top; 2. the rest go round the tablet of
     Tables.tabletKeyOf(key, seat position, SeatTop.Reach) (its own, else the nearest of its place, within reach of
     the seat) on its top (the Attachment's height, cast from SeatTop.Clear over it), clear of the tablet and what
     stands there; 3. with no top, or no tablet within reach, the first glass of the rest (FoodRules.handFirst) is
     laid on the floor beside the seat (its put-back place) and handed to the occupant through Eat.pick, as if they
     picked it up (it stays there when the pick is refused); 4. what nothing took lies on the open floor beside the
     seat, the glass first, nearest first. In sight: NpcWalk.sees from the seat (no wall or glass between, at
     Kit.Npc.AgentHeight / 2 over each). left is what not even the floor could take.
- 6b2 lays a place's delivered tray at payload.seat: FoodRules.layPieces(tray, MenuServer.items, Kit, false, pick)
  (Item 22's "What a delivered tray lays"), each piece a TableItems entry (its attrs and a Seed) at a spot by the seat,
  under Workspace.DalbitFood/Tables/<Key>, the folder made by TableItems.table(Tables, Key, nil) (Food's keyFolder
  does this for a key with no plane): no Centre and no Floor, so each client judges every entry by its own Pivot (a
  diner's drink at a far booth is full when the player is near that booth). Orders, open orders, CHECK, the tablet's note
  and meals (MealComplete) run as at a grill. Gifts go to grills only.
- To the Kitchen: FoodBus.order(spec) carries spec.place = hooks.placeOf(key) for a player's order and a gift (Life
  forwards it to Kitchen.order, whose lane is "Bar:<Place>" for a bar place's drinks while a bartender covers it);
  spec.key is the grill key or the place's Key. FoodBus.keyOf(seat) is the grill key only (a party with none orders
  no raw meat); FoodBus.placeOf(seat) -> key?, place? is a seat's table key and place, a grill's or a tablet place's
  (Life's NPC parties at a place order by it).
- Any floor (the jeongja's Jeongja_1 at 181): the ticket's floor is the service floor nearest the table's height
  (Kit.Lifts.Service.Floors, through Kit.Lifts.Floors; nil on the main floor, the kitchen's), so a 181 order rides once
  LiftRide has its entry. A seat in no seat group (the jeongja's cushions, outside the Building's SeatGroups) is a
  one-seat table whose service area is its place (spec.place, "Jeongja"); FoodBus.order takes the order when some
  roster entry covers that area (builder4's garden zone: a roster entry with zones { "Jeongja" }), or when the floor
  is a ride-along one and some server covers Kit.Food.Kitchen.RideZone (then its rider carries it). A ticket is still
  refused (nil, Food's "is at no table the house serves") when neither holds and its bar does not make it all. Note for
  a garden server: one whose zones hold that area takes any open job there (an Order, a Bill, a Carry given back) by
  normal pathfinding from its post; only the ride-along Carry is pre-taken.
- Kit.TabletPlaces (builder4's copy of these names) is the duplicate to drop at the merge: its KeyAttribute is
  TabletPlaceKeyAttribute here, its Seats TabletPlaceSeats, and its SeatList the Folder's name, which the runtime does
  not read.

## 6b3 (brief 31; b2 owns this section, b1 drafts C5 and the keyed-parts list)

The spec is brief 22 items 42 to 46. Names below are the constants a module exports (written `Module.TABLE.Name`)
or Kit's by key; no call site writes the string. Stubs: `ReplicatedStorage.DalbitFood.Hand` (the protocol's names
and types, C1 to C4) and `ReplicatedStorage.DalbitFood.Spots` (the pure spot rules, C1), both `--!strict`.
Sign-off: b1 for C1 (as a reader), C4, C5, C6 and C2's keyed parts; b2 signs the rest.

### C1 Spots
- A spot is where a held thing can go. Spots are data the server publishes and every client reads: one
  Configuration per spot under `Workspace.DalbitFood/<Kit.Food.Hand.SpotsFolder>/<key>/<spotId>` (TableItems owns the
  folder: `TableItems.spot(key, spotId, attrs)`, `TableItems.unspot(key, spotId?)`), written when a table's setting is
  laid and gone as it clears (SettingSpots, called from Setting) and for Open surfaces and ledges from their anchors
  (C8). The `Spots/<key>` folder carries the table top's extent, `Pivot` (its centre, Y up) and `Size` (its width and
  depth), and `Class`, the table's `Tables.classOf` (`TableItems.spotsExtent(key, pivot, size, class)`).
  - A grill table's extent is written as Setting lays it (`SettingSpots.table`): Pivot at the grill's centre on the
    top, Size the square its seats reach across.
  - An Open table is never laid by Setting (it has no plane), so the food server writes its extent alone
    (`SettingSpots.open`, from FoodTablets as the place is registered or changes):
    - Pivot at the centre of `Tables.boxOf(key)`, turned as the surface, at the top face of the anchor's parent Part
      (else the anchor's height);
    - Size the surface's width and depth (0 by 0 for an anchor with no Part);
    - Class Open.
    The folder goes when the place goes or stops being Open. Readers with no Seat to stand at (the NPC routine's
    job at an Open table) read the folder's Pivot, Size and Class.
- Written today at a sat grill table: the extent, `Grill` (`Grill`, the cooking plane), `Rest`, `Lettuce` and `Scrap` (the
  tool rest, the basket and the scrap dish, the centre's; the dish is a `ScrapDish` entry in the free spot nearest the
  grill, `Scrap` its foot's Pivot, scraps laid on it standing on its floor until EmptyScrap clears them), per place
  `Plate_<n>`, `Drink_<n>`, `Rest_<n>` and `Dip_<n>` (n the place's plate entry id; each names its Seat; the place glass
  stands on its Drink spot) and per stew pot `Bowl_<n>` (n the pot entry's id, written by FoodLay as the pot is laid, at
  the pot's Pivot; the pot stands on it; it moves with the pot and goes when the pot does). Still to write, by their
  owners' callers through `TableItems.spot`: `Bowl` for a rice bowl (no entry is laid for one yet), `Bottle` (the water
  bottle's, once laid) and `Ledge` (F's anchors).
  - At an Open surface (`SettingSpots.open(m, key, root)`, from FoodTablets): one `Scrap` spot with its `ScrapDish`
    entry (under `Settings/<key>`, so ClearOpenTable leaves it), at the surface's centre, slid along its longer side
    clear of the tablet's foot (`SpotPlans.dish`); one `Stand_<n>` spot per seat of the key (n the seat's place in
    `Tables.seatsOf`; each names its Seat), the part of the surface within `Kit.Food.Spot.StandReach` of the seat along
    each of its axes (`SpotPlans.stand`). A key anchored on a seat, a surface narrower than the dish, and a seat with no
    surface within reach get none, each said once.
  - Open item: `Stand` and `Ledge` spots hang off each surface's own `SetDown` anchor (C8), never a tablet place's
    anchor. One place key can span a zone's surfaces (`Eclipse_1`'s anchor is on the service bar counter while its
    seats are the whole club and its booths; `GlassBar_Lounge` and the cart's serves are anchored on a Seat), so a
    Stand at the place anchor would glow at the bar from a booth and land a glass far from its diner. A Stand is
    written only for a seat with the anchor's surface within reach (above); the other seats of such a key have none.
- An entry carries its hand kind as `Hand.ENTRY.Item` (a `Hand.ITEM` value) where FoodKind doesn't say it (a laid
  morsel, side or leaf); the client reads it before FoodKind.
- A wrap's contents (`FoodActRules.wrapContents`) are every wrappable entry (`FoodActRules.WRAPPABLE`: a Piece, a
  Side, a Morsel) standing on the same Plate spot as the leaf (its `Spots.ATTR.Spot`), not held or hidden, the leaf
  aside, in id order. No entry records "on the leaf"; the spot is the link.
  The client glows them; the server checks a place against them. Nothing in Build carries a spot except the
  anchors C8 names.
- Attributes (`Spots.ATTR`): `SpotKind` (one of `Spots.KIND`), `Pivot` (CFrame: the spot's centre, Y up), `Size`
  (Vector3: the area a landing may use; a point spot is its item's footprint), `Capacity` (whole number), `Seat`
  (ObjectValue child, a diner's spot only), `Class` (Assigned or Open, the table's, C8).
- Kinds and what each accepts (`Spots.ACCEPTS[kind]`, a set of `Hand.ITEM` kinds; capacities in
  `Kit.Food.Spot.Capacity[kind]`):
  - `Plate` (a diner's plate; also "another diner's plate"): Piece, Side, Wrap, Morsel (a banchan piece, a spoonful
    stays on the spoon), Leaf. Capacity 6.
  - `Grill` (one per grill, the grill's plane as its Size): Strip (raw), Piece, Side. Capacity is the grill record's
    slots (C4: a strip takes 4, a piece 1, a side 1 or its class's `Slots`: garlic and mushrooms 2); the client counts each slab once per `Grill.ATTR.Slots`; the
    landing point is the hand's, clamped into Size.
  - `Drink` (one per place, plus 2 guest spots per table): Glass, Bottle, Cup. Capacity 1.
  - `Bowl` (the rice bowl's and the stew burner's, by the dish they were laid with): the dish it came from
    (Rice, Stew), Capacity 1. Bottles and the water bottle return to `Drink` spots or their own `Bottle` spot.
  - `Bottle` (the table's bottle row and the steel water bottle's): Bottle, Water. Capacity per table size.
  - `Dip` (the dipping dishes): no landing; a held Piece or Wrap touched to it is a dip act (C2).
  - `Lettuce` (the basket): Leaf returns here.
  - `Scrap` (one per table): Piece (burnt or not), Stem, Side. Capacity 12; full posts EmptyScrap (C6).
  - `Rest` (the tool rest at each place): the utensils (C3); the hand swaps here, a player never places onto it.
  - `Stand` (an Open table's top, its whole top as Size): Glass, Bottle, Cup, Dish (a carried plate or dish).
  - `Ledge` (a bare ledge or rail, C8): Glass, Bottle, Cup, Dish. Set-down only.
- Not spots, but targets the same acts take: a diner's head (`eat` on yourself, `feed` on another, C2), another
  diner's held glass and a glass entry (`pourBegin`), a grill strip (`cut`).
- Occupancy is counted, not stored: an entry standing on a spot carries `Spots.ATTR.Spot = spotId`; a spot is full
  when `Spots.count(entries, spotId) >= Capacity`. Full spots stop glowing.
- Occupancy counts only entries not `Held` (a lifted glass frees its Drink spot), on the server and the client alike.
- Server lookups for the NPC routine (TableItems, so nobody walks the folders): `TableItems.spotsOf(key) ->
  { [spotId]: SpotInfo }` (a `Spots.Spot` in world studs, centre the Pivot's X and Z, plus `pivot`, `size3`, `class`
  and `seat`) and `TableItems.seatSpot(seat, kind) -> spotId?, key?` (a diner's Plate, Drink and Rest).
- `Spots.CLASS` (Assigned, Open) is the Class attribute's values on spots and folders; `Tables.CLASS` re-exports it.
- Pure (`Spots`, on plan-frame records): `Spots.accepts(kind, itemKind) -> boolean`, `Spots.count(entries, spotId)`,
  `Spots.room(spot, entries) -> number`, `Spots.landing(spot, at: Point?) -> Point` (a point spot lands at its centre,
  an area spot at `at` clamped into its size; the caller converts to and from the world), and
  `Spots.nearest(spots, at, itemKind, entries) -> Spot?` (the ghost's spot: the accepting spot with room whose landing
  is nearest, ties to the lower id). The server lands a world point with the same rule in the spot's Pivot frame
  (EatHandWorld.landing).

### C2 Hand acts and replication
- The remotes are named in `Hand.REMOTE`, their classes in `Hand.REMOTE_CLASS`; `HandServer` (server) makes them and
  owns their checks. One reliable RemoteEvent `Remotes.Hand` (client -> server) replaces `Act`'s arguments (`Act` takes
  only the toast, `Eat.REMOTE_ACT`; the server refuses a pick, pour, bite, sip or drop there with no state change, so
  each goes through the hand's or the tools' checks): `(seq: number, act: Hand.ACT, ...)`. One RemoteEvent
  `Remotes.HandResult` (server -> that client): `(seq, ok: boolean, reason: Hand.REASON?)`, for every act, a missed
  grab included. seq is the client's own counter. The dispatch is `Eat.HAND`: each act's Eat api call and its
  arguments' shapes (`EatNames.ARG`), which HandServer type- and range-checks before the call.
  - `Pick, key, id, pieceId?`: id a TableItems entry's name (a dish, glass, bottle, leaf, the tool rest for the
    scissors) or, for the grill, the slab's name with pieceId (the piece's id as a string). The server picks the
    utensil (C3, `HandRules.lift` and `grillLift`) and, from a shared dish, takes one Morsel, Spoonful, Strip or Side
    (the dish stays); a rice bowl, drinks, a taken piece and a leaf on a plate lift whole. A grill piece leaves the
    grill as a frozen Piece entry in the hand (HeldFrom its grill ref); placing it back on the grill turns it over
    (item 43's flip), Return lays it back unturned. A target someone else holds snaps to the nearest free one like it
    within `Kit.Food.Hand.SnapRadius`, else `Missed`. What a diner may pick (the user, 2026-11-01: "you can pick up
    everything EXCEPT for items not part of your table group"): `HandRules.mayPick(group, class, member)`, the item's
    table key its group; an item in no group, an Open table's, or one at a table `Tables.isMember` says is yours (the
    client: its HandKey or its Dine place's key), else `Member`. A Pick is judged by it in place of `HandRules.access`;
    the other table acts keep access. The entry must also lie within `Kit.Food.Eat.Reach` of the diner
    (`HandRules.reaches`), else `Reach`: one tablet place key can span a zone, so its group alone doesn't bound a pick.
    The client's hover takes the same two rules (`HandScene`), over every table's entries, not only the hand's table.
  - `Place, key, spotId, at?: Vector3`: at (a world point) only for area spots (Grill, Stand, Ledge); the server clamps
    it into the spot.
  - `Return`: back to where it came from (C3's HeldFrom); right-click.
  - `Eat`: the held food or drink, to your own mouth. `Feed, diner: Model`: to another diner within the table.
  - `PourBegin, key, glassId` and `PourEnd`: the held bottle into a glass (a glass entry, or a diner's held glass:
    glassId is then that diner's character name and `Hand.TARGET.Held`); the fill runs on the server between them. The
    pourer is the hand-held steel water bottle or a soju or beer bottle's tool (brief 37 answers 147, 148, 151: a
    bottle tool's click on a held-out glass, or on a glass on your own table, sends this act), with the same checks.
  - `Cut, key, pieceId, at: number`: scissors held; at is 0..1 along the strip (C4), measured along the slab's longer
    side.
  - `Dip, key, dishId`: the held Piece or Wrap gets Dipped.
  - `Toast`: as today, raising what you hold.
  - `Wrap, key, leafEntryId`: click a leaf on your plate holding nothing; the leaf and what lies on it fold into a
    held Wrap.
  - `Douse, key` and `StewWater, key`: the held water bottle clicked on your table's grill (the grill area or a piece on
    it) or on its stew pot (brief 22 item 43: "putting out a flare-up; thinning the stew"). One splash each, no release:
    `EatDrinks.douse` and `stewWater` (the bottle's `DouseShots` or `StewShots`, the table must be the diner's own seat's),
    through the hooks `Grill.douse` (`FoodGrillHand.douse`) and `Stew.water` (`FoodWire.stewWater`) that Food.server wires.
- Checks on every act (server; the pure rules `HandRules`, ReplicatedStorage): alive; the act's rate
  (`Kit.Food.Hand.Gaps[act]`, per player, HandServer); access for the table acts (`HandRules.TABLE_ACTS`: Pick,
  Place, Cut, Dip, Wrap, PourBegin, Feed, Douse, StewWater; `HandRules.access`): at an Assigned table `Tables.isMember` and seated at it,
  at an Open table `Tables.inReach`; on foot (seated nowhere) a Place or a PourBegin instead by `HandRules.mayUse`
  (an Open table, or your group's: `Tables.isMember`), a Place's spot within `Kit.Food.Eat.Reach` of the root (else
  `Reach`; a pour's glass is held to it by `Interact.check`); then `HandRules.check`: one thing in hand (Pick, Wrap
  and Cut need an empty hand, Cut the scissors), the target exists (`Gone`; a Pick off a shared dish with no portion left is `Gone` too) and isn't held (`Missed`), the spot accepts the item and has room
  (`Spot`). A drink is held anywhere, so `Eat` and `Toast` with a drink need no table. There is no Swig act: a soju or
  beer bottle is a tool, and its swig is the tool's Use on `Remotes.Tools` (brief 37 answer 148).
- Reasons (`Hand.REASON`): `Missed` (someone took it first: the chopsticks snap on air, a click), `Spot` (not a valid
  spot or full: the soft tick), `Reach`, `Member`, `Rate`, `Busy` (hand full), `Gone`. Only `Missed` and `Spot` make a
  sound; none shows text.
- Replication: the client sends its smoothed hand target over the unreliable `Remotes.HandAim` (client -> server)
  at `Kit.Food.Hand.SendRate` per second, `(target: Vector3, lean: number)`, only while the hand is on and the
  target has moved. The server drops a target farther than `Kit.Food.Hand.ArmReach` from the root, or sooner than
  1/SendRate after the last, and rebroadcasts `(character, target, lean, serverTime)` on `HandAim` to clients within
  `Kit.Food.Hand.ShowRadius`; they interpolate by serverTime with a `Kit.Food.Hand.Delay` buffer. Never per frame.
  Hand on or off: the character attributes `Hand.ATTR.HandOn` and `Hand.ATTR.HandKey` (the table it is on), set by
  HandServer every `Kit.Food.Hand.PresenceTick` (`HandRules.presence`): the hand is on from the seat at any table (a
  grill's or a tablet place's key, with spots or none: the hand is the one way to pick), HandKey that key. On foot (the
  user, 2026-11-01) HandKey is unset and the hand is on (`HandRules.standingOn`) while an item you may pick
  (`HandRules.mayPick`) lies within `Kit.Food.Eat.Reach` (`HandPresence.count`; once on, out to
  `Kit.Food.Hand.StandOffMargin` more, `HandRules.standingReach`) or while you hold something (HeldKind, or the
  scissors), with no button and no standing still. The client stops sending when HandOn is false, reads HandKey for
  its table and starts again when HandKey changes; at a table with no spots and no extent its frame is the seat's and
  its area the arm's reach (`HandScene`, `HandAim.area`). On foot (`HandStand`) the scene is every table in reach in the
  world's frame, its spots each a usable table's (`HandRules.mayUse`) within reach, listed by `Hand.ref(key, spotId)`;
  the hover is the cursor's ray alone; a right click places on the nearest free spot that takes the item, else Return;
  the arm keeps the walk's swing and reaches only on a click (`Kit.Food.Hand.StandReachTime`), carrying a held item at
  the chest (`Kit.Food.Hand.Carry`). Its HandAim target is then the reach point and its lean the reach's share 0..1,
  which others play from that character's chest (`HandStand.otherPulse`).
- `Remotes.Tablet (key)` (client -> server): a string key, `Gaps.Tablet` apart per player, handed to the functions
  registered with `Eat.onTablet(fn)` (B4's FoodTablets).
- Keyed parts (b1, 6b3-G; the list per animation: `6b3-g-keyed-parts.md`): while HandOn, the IK arm owns the hand
  side's UpperArm, LowerArm and Hand.
  - HiccupHop, ChaserRelief and TipsySway key no arm, so they play with the hand active.
  - ToastRaise and Swig (ToastRaiseL and SwigL for LEFT-HANDED) key the hand-side arm. The hand client pauses the IK
    for their length (the character attribute `Hand.ATTR.HandPause`, a server time it pauses until, set by Eat when
    it plays them).
  - Every food-set move, FeedTablemate, SpoonStew and the 6a set (CarryTray aside) key both arms: NPC-only, or with
    HandOn false.
  - Today's player gestures in Kit.Food.Eat.Anims (TongsPlace, TongsFlip, Eat, Drink, PourTwoHanded, Toast) key the
    hand-side arm. Eat v2 doesn't play them on a player while HandOn; the IK hand is the motion.
  - CarryTray keys the left arm, and GlassHold the right. Neither plays on a player's hand side while HandOn.
    WobblyWalk keys the whole body and plays only while walking, when the hand is off.

### C3 Held state (one model: the pour, 6c2's bartender and a drink on the dance floor)
- Eat (its hold module) is the one writer. Character attributes (`Hand.ATTR`): `HeldItem` and `HeldKind` (as today;
  kinds `Hand.ITEM`: Strip, Piece, Side, Morsel, Spoonful, Wrap, Leaf, Rice, Glass, Cup, Bottle, Water, Dish, Card;
  Bottle is a soju or beer bottle, always a carried tool when held (brief 37 answer 147), Water the steel water bottle,
  the one bottle held in the hand without a Tool),
  `Utensil` (`Hand.UTENSIL`: Chopsticks, Tongs, Spoon, Scissors, None; the resting default is Chopsticks), `HeldFrom`
  (`Hand.ref(key, id)`, the return target, or the spot it was lifted from), `HeldFill` (0..1, a held glass or bottle),
  `HeldBitesLeft` (`Hand.ATTR.BitesLeft`: the bites a held food has left, `Kit.Food.Eat.Bites` by its kind at the pick,
  one less per bite; unset for a drink and once the hand is empty), `Dipped` (boolean), `Wrap` (the wrapped item keys joined by `Hand.SEP`), `Pouring` (the target glass's ref while a pour
  runs, else unset), `SipAt` (as today). The welded Model `Held` shows it.
- Bites: every food is several bites (brief 31, the user: "I want all food to support multi bite"; no single-bite path).
  Each bite is one Act bite (the Hand remote's Eat or Feed, or a tool's Use): one `SipAt` on the eater (so one
  MealComplete bite), `HeldBitesLeft` one lower, and the `Held` model trimmed to left / total of its full size (a rice
  bowl shows its Level instead). The last bite empties the hand: a piece, a side or leaf held whole, and a wrap with all
  it holds, are eaten; a morsel's portion leaves its shared dish on its first bite (or as it is laid on a plate
  unbitten). Feeding another diner is the same bite, its SipAt on the diner fed.
- Half-eaten: food put back with bites left (Place, Return, drop, standing) keeps them on the entry it lands as, the
  TableItems attribute `EntryBitesLeft` (`Hand.ATTR.EntryBitesLeft`; unset when whole): a laid morsel, side or leaf, or
  the item's own entry when it was held whole. The next pick resumes from it and trims `Held` to match. A morsel off a
  dish returned to the dish keeps nothing. A morsel laid on a plate (FoodKind Morsel) is lifted again whole on the
  chopsticks (`HandRules.lift`'s carried). A Place clears `Dipped` and `Wrap`, as a drop and a Return do.
- The utensil follows the item (`Hand.UTENSIL_FOR[itemKind]`): Strip -> Tongs, Piece, Side, Morsel, Rice, Wrap ->
  Chopsticks, Spoonful (stew, bingsu, soups, rice dishes) -> Spoon, drinks -> None (the glass itself). Picking up the
  scissors from the rest makes Utensil Scissors with nothing held; a swap happens at the rest with no extra act.
- Standing: food goes back to HeldFrom (Return); a drink stays held anywhere, and a carried tool (a soju or beer bottle
  among them) comes along, so ECLIPSE's dance reads `HeldKind` in {Glass, Cup, Bottle}. An emptied soju or beer bottle
  vanishes, Tool and entry (answer 149). 6c2's player bartender hands a drink through `Eat.give(model, recipe, attrs)` (B adds it),
  never by writing the attributes.

### C4 Grill v2 piece record (6b3-C; the full contract is `6b3-c4-grill.md` beside this file)
- `Grill` is the facade over GrillPiece, GrillCuts, GrillFlare, GrillGrate and GrillChef, with Stew beside it, all pure
  and taking cfg (Kit.Food.Grill, Kit.Food.Stew).
- Strips: an order lays 2 strips, each taking 4 grate slots, and its cuts share them. `Grill.cut(grill, id, at, now,
  actor?)` cuts at `at`, a 0..1 fraction along the piece. A piece is pickable at most 0.4 of a strip long
  (`Grill.pickable`).
- Actors: place, flip and adopt take an optional actor (a UserId or NPC key); `chefTally(pieces, now, cfg)` gives
  `{ [actor] = { grilled, burnt } }`, and sides don't count.
- Flare-ups and grate: `Grill.step(grill, now, rng)` returns events FlareStart, FlareOut and SwapGrate. Also
  `douse(grill, now)`, `needsSwap` and `swapGrate(grill, now)`.
- Look: `Grill.look(piece, now, cfg)` gives the top, edge, wisp and sizzle. `encodeGrill` and `decodeGrill` replicate
  the grill's state.
- Stew: `Stew.new`, `spoon`, `water`, `state` (Simmering, Off, Empty, Scorched), and `step`, which returns ClearPot
  once.

### C5 Tipsy (b1's, 6b3-D; draft `6b3-c5-tipsy.md` on 31-b1-tipsy 31af31eb)
- The pure machine is `ReplicatedStorage.DalbitPlayer.Tipsy` (studio/player/client/Tipsy.luau; its header is the full
  contract), with values in `Kit.Food.Tipsy`.
- The drink source (B): Eat fires `ServerStorage.DalbitFood.Drink` (BindableEvent) on every alcoholic sip or swig:
  `(model, { kind, shots, at, drink? })`. `shots` is weighed by the sender with `Tipsy.shotsFor(Kit.Food.Tipsy, item,
  servings)` and split over the glass's sips (Tipsy trusts it as sent). A sip's servings are measured first
  (`PourRules.measure`): straight soju counts by volume (the user, brief 31 6b3-D), so a straight glass of an item in
  `Kit.Food.Pour.Volume.ByVolume` is the glass's `Kit.Food.Pour.GlassShots` over the shot glass's
  (`Kit.Food.Pour.Volume.ShotGlass`) servings: a shot glass of soju is 1 shot, a beer glass of it the beer glass's GlassShots. Beer and somaek count
  a full glass as one serving, and so does a mixed glass: one that took any other drink on top of its own
  (`PourRules.isStraight`) until it empties. Soju and beer make somaek whichever went in first (`PourRules.mix`). `at` is server time. `drink` is the id the
  sips of one fill share: `Hand.ref(key, id)` plus the glass's pour count, so the quick factor is decided at a drink's
  first sip and kept for its others, and the level climbs sip by sip. A swig sends no id; it is a whole drink of its
  own. Non-alcoholic drinks and water never fire it.
- The chaser (water within `Kit.Food.Eat.ChaserWindow` s of a shot) fires `ServerStorage.DalbitFood.Chaser (model)`:
  the relief animation only, with no change to the level or the decay.
- The tracker (b1's, server) is the one writer of `TipsyLevel` (`Kit.Food.Tipsy.LevelAttribute`, 0 to 4) on any
  character or NPC model. Levels are cumulative, at 3, 5, 7 and 8 shots. A drink within 30 s of the last counts 1.5.
  Each 180 s without a drink drops a level.
- Readers: `Tipsy.effects(rules, level, reduceMotion)`; REDUCE MOTION turns off the sway, blur and swirl only. NPC
  drinks fire the same `Drink` event (`Tipsy.event(...)`).

### C6 Job kinds (b1's Service; posted by the food server)
- New kinds, `Service.KIND.*` with `Kit.Npc.JobRoles`, `ActTime` and `Priority` entries (b1): `WipeSpill`,
  `SwapGrate`, `ReplaceWater`, `EmptyScrap`, `ClearPot`, `ClearOpenTable`. Item 42's tray is the existing `Carry`,
  made visible, with a payload kind (`Order`, `Refill`): no item reaches a table except carried. SwapGrate and
  ReplaceWater are each one self-contained job whose taker carries the clean grate or the full bottle itself (b1).
- Post: `FoodBus.postJob(kind, key, spotId?, opts?) -> id?` (nil: nobody covers that area; the food side warns); one
  open job per (kind, key, spotId), and a repost replaces it. End: `FoodBus.JobDone` fires `{ kind, key, spot, id }`
  when the taker finishes; the food side then acts (below). The id is one type end to end: Service's `job.id`, a
  number (`FoodWire.JobId`), returned by postJob and carried back unchanged in JobDone; the food side keys its open
  jobs by that number and never converts it. Each kind's trigger, place and end:
  - WipeSpill: a spill entry laid (B); at the spill's spot; the entry removed.
  - SwapGrate: `Grill.needsSwap` turns true (C4); at the grill; the taker fetches a clean grate at the pickup (held
    visibly), swaps it and walks back with the dirty one. JobDone fires after the swap; the food side calls
    `Grill.swapGrate` and the grate look cleans. Wiring (Food.server): `FoodGrill.onSwapGrate` hands the due key to
    `FoodWire.grateSwap`'s `due` (once per dirty grate), which posts at the table's `Spots.KIND.Grill` spot and keeps
    the last id per grill until its JobDone; its `done` (on `FoodBus.JobDone`) swaps only a SwapGrate whose key and
    id it posted (`FoodGrill.swapGrate(key)`: Grill.swapGrate at server time, the grill Part re-encoded) and warns
    once for one it did not post. A post that returns nil warns once and leaves the grate dirty.
  - ReplaceWater: the water bottle's Fill reaches 0; at its Bottle spot; the taker brings a full bottle (held
    visibly), sets it on the spot and takes the empty back. JobDone fires once it's set down; the food side resets Fill.
  - EmptyScrap: the scrap dish full, or at a visit with any scrap; at the Scrap spot; its entries removed.
  - ClearPot: `Stew.state` is Scorched; at the Bowl spot; the pot entry removed (reorderable).
  - ClearOpenTable: an Open table with food and nobody within reach for `Kit.Food.Open.ClearAfter` s; the whole
    table (spotId nil); every entry there removed.
- Empties (finished dishes and glasses) go back to their spots and are taken by the next visit's Carry or Bill, as
  item 43 has it; they need no kind.
- The visible tray (item 42; agreed b1 and b2, 2026-10-31). The food side fills, Life calls:
  - `FoodBus.trayFor(ticket) -> { Model }`: one or two trays for the ticket record (items, key, seat, place). The
    food side decides the split. Each tray is one hand-held board the size of the CarryTray prop, with PrimaryPart
    `Board` (Life welds it at the hand), and carries the order's actual FoodModels pieces, each tagged with the
    TableItems spot (C1) it goes to.
  - `FoodBus.setDown(ticket, tray) -> boolean`: at TraySetDown, once per tray. The food side moves each piece from the
    tray to its spot and does the delivery bookkeeping. It returns false, and warns, when the table is gone; Life
    then lets that tray go (destroyed with its pieces) once the server's act on the ticket ends.
  - After the last setDown that returned true, Life fires `Delivered` with `carried = true`, and the food side lays
    nothing more for that ticket. If none returned true, Life fires nothing. Gifts and anything not carried still lay
    on `Delivered` as before.
  - Refills go through the same pair, keyed by their ticket.
  - SwapGrate and ReplaceWater have no ticket: `FoodBus.trayForJob(kind, key, spotId?) -> { Model }` (b1 and b2,
    2026-10-31) gives one tray as `trayFor`'s (PrimaryPart `Board`, welded, unanchored, massless) carrying the job's
    load at the board's centre, tagged with the spot kind it lands on: SwapGrate the clean grate (built from
    `Kit.Npc.JobProps.SwapGrate.Fresh`, as the server holds it) for `Grill`, ReplaceWater the full steel water bottle
    (its recipe's full model, filled) for `Bottle`. Any other kind gets `{}` and a warning. The pure part is
    `TrayRules.jobLoad`.
  - `FoodBus.setDown(job, tray)` takes the job record for such a tray: JobDone's `{ kind, key, spot, id }`, or
    Service's job (it carries only its kind, so the tray's own key is used; `TrayRules.jobMatches`). The load leaves
    the tray and nothing on the table changes at the set-down: the job's end is JobDone's (SwapGrate's
    `Grill.swapGrate`; ReplaceWater's Fill reset is `EatDrinks.jobDone` on the table's existing bottle entry). It
    returns false, and warns, when the record is another job's or the table is gone.

### C7 MOON hooks (6c1's profile; the Profile edit needs its owner, see below)
- CHEF: `MealComplete`'s payload gains `chef = { grilled = n, burnt = n }` for that player's meal: the grill
  (FoodGrill, through `grill.setChef`) calls `FoodMeals.noteChef(actor, grilled, burnt)` once per piece as its outcome
  settles (a Done piece taken off counts grilled, a Burn counts burnt; the actor a piece's last placer or flipper, C4).
  The profile grants `Kit.Profile.Earn.Chef` (10) once per meal when `checked` and grilled >=
  `Kit.Profile.Chef.MinPieces` (3) and burnt == 0.
- SPILL: FoodMeals fires `ServerStorage.DalbitFood.Spill (player, mealId, count)` from `noteSpill(player)` on each
  spill in a meal. Eat's pour calls its `noteSpill(char)` hook on a spill; the food server wires it
  (`Eat.drinkHooks`, FoodWire) to `FoodMeals.noteSpill` for a player's character, and an NPC's spill is skipped.
  The profile debits `Kit.Profile.Spend.Spill` (5) once per meal at count == `Kit.Profile.Spill.Free + 1` (the 3rd),
  never below 0: a ledger entry like a Buy, with the toast `-5 MOON SPILL`. ProfileRules has no debit today; it needs
  a `spill` rule beside `meal` and `toast`.

### C8 Table classes, access and devices
- `Tables.classOf(key) -> Tables.CLASS.Assigned | Tables.CLASS.Open`: grill keys and the bar lounge's horseshoe booths
  are Assigned; every TabletPlace key whose anchor says `Class = Open`, and every standing or side surface (below),
  is Open. The table folders `Tables/<key>`, `Settings/<key>` and `Spots/<key>` carry `Class`.
- `Tables.isMember(player, key) -> boolean`: Assigned: `Setting.assigned(player, key)` (a held place, or the party's
  lead) or seated at one of its seats. Open: true. HostDesk's `assign` and `freeTables` stay as agreed; they read
  membership through this.
- `Tables.boxOf(key) -> Box?`: the surface's flat footprint `{ cx, cz, ax, az, hx, hz }` (centre, the X axis's flat
  direction, half extents): a grill's Part; a tablet place's anchor's parent Part, else the anchor as a point.
- `Tables.near(character, key) -> boolean`: Assigned: seated at key. Open: the root within `Kit.Food.Open.Reach` (4)
  studs of `boxOf`'s edge, moving or not (who keeps an Open table from clearing).
- `Tables.inReach(character, key) -> boolean`: `near`, and at an Open table standing still (speed under
  `Kit.Food.Open.StillSpeed`): an Open table's access for the seated table acts other than Pick (C2). An on-foot
  Place or PourBegin is judged by `HandRules.mayUse` instead, and HandOn follows the items in reach (C2).
- `Tables.mayOrder(player, key) -> boolean`: Assigned: `isMember`. Open: `near` (an order is a press on the MENU, not
  the hand's). MenuServer's `mayOrderAt` hook is `Tables.mayOrder` (FoodHooks).
- The ordering device is the tablet at every table (C1's Stand or the grill's), clicked or tapped. No prompts: the
  TABLET prompt and the seat MENU prompts go (F). Its Model `Tablet_<key>` carries `GrillKey`, `Place`, `Class`,
  `TableNumber` (the table's number, or none), and `Screen` (`Tables.SCREEN`: Menu, OnItsWay, ThankYou), written by
  the food server from the table's orders; the client draws TABLE n over MENU, ON ITS WAY, THANK YOU in
  Kit.Display spacing.
  It also carries `OrderRow` (brief 71; `OrderRowRules.ATTR.Row`): a JSON string (`OrderRowRules.encode`) of the
  table's open items for the row each client draws over the tablet, one entry per ticket per menu item, oldest ticket
  first: `{ id "<ticket>:<item>", item, count, phase (Waiting, Cooking, Carrying, Landed), start (server time,
  `workspace:GetServerTimeNow`), length (seconds), done }`. `FoodOrderRow` writes it for every grill tablet and every
  tablet place's tablet, NPC parties' tickets included, only when it changes: unset until the tablet first has an
  entry, then `"[]"` when it has none. Phases follow `FoodRules.stateWord` (Sent is Waiting); the carry starts at
  `FoodTray.pickup(ticketId)` (`{ at, trays }`, the latest `trayFor`), wired by `tablets.usePickups`. The client glows its screen only for a player `isMember` (Assigned) or `inReach` (Open);
  a click is the remote `OpenMenu`'s request: `Remotes.Tablet (key)` (client -> server), checked like a Pick, and at a
  free Assigned table it first takes the player a place (as sitting does).
- Anchors (F builds them at its turn): every Open surface gets a TabletPlace Attachment with `Class = Open` and the
  device on a brass stand (`FoodModels.tabletStand`); a surface with no seats has no Seats child. Each bare ledge or
  rail gets an Attachment `SetDown`, tagged `DalbitSetDown`, with `Size` (Vector3) for its Ledge spot and no device.
  Coverage per item 44's list: grill tables (their TabletAt), the 7 horseshoe booths (Assigned), the 3 bar counters
  (one per 2 stools), the window ledges with stools, all of UMBRA and ECLIPSE's tables, the cabanas, the lawn game
  table, the tea soban, the hall's 4 standing tables, the waiting lounge, the main lounge, the nook, HWA's side and low
  tables, the loungers, the cart and the pavilion.
- Open table menu: everything except GRILL and SETS; limits YOU 24, TABLE 24 (`Kit.Food.Open.Menu`).
- Item 46 (B): the limits count what the table holds: an item counts from its order until it's eaten, emptied or
  cleared. Delivery doesn't free it. An emptied plate or glass frees it before a server takes it.
