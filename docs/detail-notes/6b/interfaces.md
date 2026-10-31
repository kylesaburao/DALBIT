# 6b1 stage A runtime contract (builder2, the interface owner)

Worktree /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-19-builder2, branch b2-food. Never merged to main in stage A.

## Folders (Rojo-mapped; no project change)
- studio/services/ServerScriptService/DalbitFood/  -> ServerScriptService.DalbitFood (server)
- studio/services/ReplicatedStorage/DalbitFood/    -> ReplicatedStorage.DalbitFood (shared pure + clients)
- studio/npc/ -> ServerScriptService.DalbitNpcs (Life, Service, Staff, Machine, Kitchen)
Tests in a tests/ subfolder (ignored by Rojo), run with luau (/opt/homebrew/bin/luau).

## Shared pure modules (ReplicatedStorage.DalbitFood)
- Grill (exists): cfg = Kit.Food.Grill. ATTR names: PieceId, Cut, Class, Down, DownAt, Secs1, Secs2, Frozen.
- FoodTone (new, models slice): tone(tones, class, stage, fraction) -> Color3, material; fatTone(...);
  fromConfig(config) -> tones. Tones come from Kit.Palette's Beef*/Pork* entries.
- MenuData (exists).

## Server modules (ServerScriptService.DalbitFood)
- Tables (integration slice): the registry.
  Tables.start(); Tables.all() -> {grillKey}; Tables.grillOf(key) -> Grill record; Tables.size(key);
  Tables.seatsOf(key) -> {Seat}; Tables.ofSeat(seat) -> key?; Tables.plane(key) -> CFrame (cooking plane centre, +Y up), radius;
  Tables.plateOf(key, seat) -> Model? (the diner's plate; a stub until builder1's live setting).
  Grills are Parts tagged "DalbitGrill" with attributes GrillKey, GrillSize (a Kit.Food.Grill.Capacity key);
  for the grill tables the runtime tags at start from each table model's SizzleAt.
- FoodModels (exists, models slice owns).
- Menu.server (exists): onOrder/onRefill/onCheck stubs; the integration slice wires them.
- Toast, Eat (client slice): Toast.start(origin, members, opts {anim, clink}) -> handle.
- FoodBus (integration slice; ServerScriptService.DalbitNpcs.FoodBus, a ModuleScript holding shared refs):
  FoodBus.kitchen (Life's Kitchen), FoodBus.Delivered (BindableEvent: tray record from Kitchen.update),
  FoodBus.order(spec) for players' orders.

## Workspace
- Workspace.DalbitFood/Grills/<GrillKey>/Piece_<id>: a Model from FoodModels.meat; the Grill.encode attributes on
  the Model; each tone and fat part carries attributes FoodSide (1 or 2, the Grill side) and FoodRole ("tone"|"fat").
  The server places and turns the model (a flip turns it over); clients only recolour.
- Workspace.DalbitFood/Tables/<GrillKey>/: delivered plates, pots, bottles, glasses (FoodModels), each Model
  carrying FoodItem (menu item key), FoodKind ("Meat"|"Plate"|"Stew"|"Bottle"|"Glass"|"Banchan"), Level/Fill.

## Remotes: ReplicatedStorage.DalbitFood.Remotes (server creates)
- From Menu: OpenMenu, Order, Refill, Check, Orders (as built).
- Grill (client -> server): ("place", grillKey, sourceModel) | ("flip", grillKey, pieceId) | ("take", grillKey, pieceId)
- Act (client -> server): ("pick", model) | ("bite") | ("sip") | ("pour", targetGlass) | ("toast") | ("drop")
- ToastCue (server -> clients): (cueServerTime, centre Vector3, members {Model})

## Held items (on the character Model)
- attributes HeldItem (item key), HeldKind ("Glass"|"Bottle"|"Food"|"Card"), SipAt (server time of last sip/bite);
  the held model welded under the character as Model "Held".

## Events
- ServerStorage.DalbitFood.MealComplete (BindableEvent): (player, mealId, {items={[key]=n}, bites=n, checked=bool});
  mealId = "<tableKey>:<userId>:<sitting start server ms>". A meal completes when a player's sitting ends after at least
  one served ticket and one bite or sip.
