# Brief 74 items 35, 36 and 38: the two seated tools (contract)

Items 35 (CHOPSTICKS and SCISSORS as seated Tools; chopsticks do it all), 36 (TONGS cosmetics become chopsticks) and 38
(the tools are meshes) in `docs/prompts/74-eating-depth.md`, with the user's answers of item 39. Base: origin/main with
items 33 and 34 landed (food-grill-simple: no grill sides, no flip; a done strip or piece is eaten, cut or not). Names
marked "(today)" exist on main; every other name is new. The skeleton is food-74-tools 6ddf22ab0.

## 1. Names and the two Tools

| Name | Home | Use |
|---|---|---|
| `ToolNames.GEAR.Chopsticks`, `ToolNames.GEAR.Scissors` | ToolNames (food) | the `Kit.Food.Tools.GearAttribute` (today) value on each seat Tool, and its `Name`; `Chopsticks` is `Hand.UTENSIL.Chopsticks`'s value. Gear: `ToolRules.isGear` true, so never counted toward `Kit.Food.Tools.Max`, not in `ToolNames.KINDS`, and `HotbarItem` gives it no ring. `WorkStandDown` stays `GEAR.Work` only |
| `Kit.Food.SeatTools.Words` | Kit | `ToolTip` and the hotbar pill: CHOPSTICKS, SCISSORS (Kit.Display spacing) |
| `Kit.Food.Tools.Grip.Chopsticks`, `.Scissors` | Kit (today's table, new rows) | the seat Tools' grip rows, keyed by the GEAR value (their `Kit.Food.Tools.GripKindAttribute`, today): `{ yaw = 0, pitch = 0, hold = 0.5, gap = 0 }` each; an all-utensil model's grip box is empty, so gap alone seats it and 0 puts the foot at the fist |
| `Kit.Food.SeatTools.Mesh` | Kit | the recipe key the table items' mesh switch dresses each held model by: HeldChopsticks, HeldScissors |
| `Kit.Food.Eat.Chopsticks` (today) | Kit | the held chopsticks' length L, for every held pair, house or cosmetic |

Both Tools are made as `ToolWorld` makes a carried Tool today: `RequiresHandle` false, `CanBeDropped` false,
`ManualActivationOnly` true; the visible copy a child Model named `Kit.Food.Eat.HeldName` (today), its parts marked
`Kit.Food.Tools.UtensilAttribute` (today). `ToolServer`'s Equip (today) already takes any Tool of the player's, so the
hotbar equips them as it equips carried Tools. Drop (Backspace) with a seat Tool out does nothing: the hotbar sends no
Drop, and the server refuses one Gone (today's drop finds no carried item).

**Who gives and takes them (food).** A pure state machine `SeatToolRules` (ServerScriptService.DalbitFood, offline test
`tests/seat_tool_rules.luau`): states `Away`, `Seated(key)`; events `Sat(key)`, `Stood`; outputs give both, take both.
Sat at a table with a grill gives CHOPSTICKS and SCISSORS; at a table with no grill (a tablet place, a bar) CHOPSTICKS
alone (item 39g). `ToolSeats` (food) applies its steps: `tools.seat(char, key?)` (ToolActs) through `ToolWorld`
(`world.makeSeat(owner, gear, flairId?)`, `world.takeSeat(tool)`); a seat Tool's Equipped and Unequipped reach
`world.gripSeatTool`/`letGoSeatTool`, which call quality's `world.gripSeat(char, model, gear, left) -> boolean` and
`world.letGoSeat(char, model)` (EatHeldModel) with the hold pose. The trigger is the character's Humanoid `SeatPart` change, resolved to a table key by
`EatWorld`'s `world.seatKey` (today); `ToolServer` (quality) connects it with its other per-character wiring and calls
`tools.seat`. That one event covers every way off a seat (stand, jump, death, teleport, leaving); a new character is
seated nowhere, so a respawn gives none.

## 2. Loaded

Seated, every food is picked with chopsticks: no tongs, no spoon. A load is today's held food, unchanged in kind:

- **Wire:** today's `Remotes.Hand` Pick `(seq, Pick, key, id, pieceId?)`, sent with nothing, the CHOPSTICKS or the
  SCISSORS out (item 39a: with the SCISSORS out, a click on food that is not a grill strip loads it, and the CHOPSTICKS
  come back out as the server puts the scissors away). The server checks it as today.
- **A carried kind** (Piece, Wrap, Morsel, Rice: the whole bowl as today, item 39b; Spoonful) becomes its own food Tool as today (`ToolActs.adopt`,
  equipped), counted toward `Kit.Food.Tools.Max` with today's `HandsFull`, its bites on the hotbar ring as today. Its
  visible copy is the item on the chopsticks (section 5), so the food Tool out *is* the loaded chopsticks.
- **A hand-only kind** (a Strip off a platter, a Leaf, a Stem) stays in the hand as today (C3), drawn on the same
  chopsticks.
- **The seat CHOPSTICKS step aside:** a pick puts the seat Tool out (CHOPSTICKS or SCISSORS) away first (`tools.putAway`, today, answer 61), so
  one pair shows. When a load ends while out and its owner is still seated (the last bite, PutBack, Grill, Scrap, a
  hand-only Place), the server equips the seat CHOPSTICKS again, so the next click is a pick.
- **Utensil:** `Hand.utensilFor(kind)` stays: Chopsticks for every food kind, None for drinks, Dish and Card.
- **Drinks** are unchanged: their own Tools, the steel water bottle in the hand.
- **The table's own chopsticks** (the place's Utensils piece) hide while that diner's hand holds a pair (item 39d):
  Setting (quality) marks the entry with `Kit.Food.Detail.Attr.Held` (today) while a CHOPSTICKS seat Tool or a food on
  chopsticks is out.
- **Standing:** the seat Tools go; carried food Tools stay (today); a hand-only load settles (EatHand's Settle, today:
  back where it came from, or gone, never left in hand).

Today's flow, changed: the utensil no longer follows the item (no auto-swap, no tongs for a strip, no spoon for a
spoonful), the seat CHOPSTICKS give way to the load and come back after it, and the held model is the item's own model
on the chopsticks rather than a generic morsel on a parts utensil.

## 3. The press (no dead clicks)

The client decides from the Tool out at the press: a seat Tool (its GearAttribute), a carried Tool (its ToolAttr
`Kind`), else none. `HandIntent` decides for none, CHOPSTICKS, SCISSORS and a hand-only load; `ToolIntent` for a
carried Tool, as today.

| Out \ under the cursor | food entry (dish, banchan, rice, stew, platter, a laid morsel) | grill strip or piece | a spot | off the spots | drink entry |
|---|---|---|---|---|---|
| nothing, or CHOPSTICKS | Pick: loads | Pick: loads | none, silent | none, silent | Pick: its own Tool |
| SCISSORS | Pick: loads, the CHOPSTICKS come back (39a) | a strip: Cut; a piece `Grill.cut` refuses: Cut, refused Spot (tick) | none, silent | none, silent | Pick: its own Tool |
| a carried food Tool (loaded) | ToolIntent as today (Fold, Grill, Scrap, Dip, PutBack, Full) | Grill as today | PutBack as today | Use (a bite) | Full, silent |
| a hand-only load | HandIntent as today (Place where it takes it, else tick) | Place on the grill | Place | none, silent | tick |
| a drink, work gear | as today | as today | as today | as today | as today |

A leaf on your own plate with nothing or the CHOPSTICKS out folds a Wrap (HandIntent, today). Right click returns a
hand-only load (today); with nothing loaded it is nothing.

**On a switch:** the Hotbar equips locally (`Humanoid:EquipTool` on the client, replicated); no client sends
`ToolNames.ACT.Equip`, so a press is judged against the Tool out at that moment. A server act that changes the Tool out
(a pick putting a seat Tool away, a load ending) does it inside the act, before its HandResult.

## 4. The scissors' cut

- **Wire:** today's `Remotes.Hand` Cut `(seq, Cut, key, pieceId, cut)`, `EatHand.HAND.Cut`'s shapes (today:
  `ARG.Key, ARG.Name, ARG.Number`), sent only with the SCISSORS out.
- **Server (HandServer, EatHand, HandRules):** seq a whole number; the argument types and lengths (today); the rate
  `Kit.Food.Hand.Gaps` (today); table access (`HandRules.TABLE_ACTS` Cut, today: Member, Reach); then
  `HandRules.check(Cut, facts)` with `facts.scissorsOut`, true when a Tool whose GearAttribute is `GEAR.Scissors` is
  under the character on the server, replacing today's `Utensil == Scissors` (refused Gone otherwise); the piece on
  that table's grill (Gone).
- **The call:** `FoodGrillHand.cut(key, pieceId, at, actor)` clamps `at` to 0..1 and calls
  `Grill.cut(grill, id, at, now, actor)` (today); a false result (Grill's `Whole` or `Short`) is refused Spot (today).
- NPC diners cut through `FoodGrill`'s step (`hand.cut`, `Kit.Food.Grill.Strip.NpcCutAt`, today) and never read the
  Utensil: untouched.

## 5. Models and meshes (item 38)

| Model | Built by | From |
|---|---|---|
| the house chopsticks in the hand | food: `SettingModels.chopsticks(parent)`, the table place's Chopsticks piece split out of `SettingModels.utensils` | builder meshes' m6 table Chopsticks mesh through the table items' switch (`docs/detail-notes/72/runtime-switch.md`, `FoodMeshModels.dress`), the parts piece until then |
| a CHOPSTICKS cosmetic in the hand | the profile's registered flair builder (ProfileFlair on the server's TableDetail, today: `TableDetail.wear` of the CHOPSTICKS slot, ProfileParts with the session's ProfileMeshes) | the item's own meshes, 2 or 3 welded to one root as one unit |
| the scissors | food: `SettingModels.scissors(parent)`, split out of `SettingModels.tools` | the m6 ToolTray Scissors mesh, through the same switch |

- **One entry point (food):** `HeldTools.chopsticks(flairId?, dress?) -> Model` (ServerScriptService.DalbitFood): the
  cosmetic when `flairId` builds one, else the house pair, scaled to `Kit.Food.Eat.Chopsticks` L (as WorkGear scales its
  flair, today); `HeldTools.scissors(dress?) -> Model`. Each: pivot at the handle end, the length along the pivot's -Z
  (tips at `pivot * CFrame.new(0, 0, -L)`, as HeldUtensil's sticks lie today), every part unanchored, massless and
  inert, unmarked (a seat Tool's hotbar slot draws it whole; EatHeldModel marks the pair it puts food on with
  `UtensilAttribute`, as it marks a held utensil today); `dress(model, recipe)` is the mesh switch, called with the `Kit.Food.SeatTools.Mesh`
  key (nil until the switch lands: the part stand-in). The house
  pair and scissors have their own meshes (the table items held_chopsticks and held_scissors, uploads tools-74).
- **The cosmetic's id:** `Setting.equip(player, set)` (quality, today: Profile.server's push) calls
  `tools.flair(player, set.Chopsticks)` (nil on leaving: tolerated, no record made). ToolSeats keeps it and rebuilds the
  seat CHOPSTICKS at once; `world.flairOf(char) -> string?` (set in ToolActs.new; nil for an NPC or the house pair) is
  what every held pair reads. A load keeps the look it was made with.
- **Quality's EatHeldModel:** `gripSeat(char, model, gear, left?) -> boolean` welds a seat Tool's model at the grip
  hand by its `Kit.Food.Tools.Grip` row (the left for a LEFT-HANDED owner, `Kit.Food.Hand.LeftHandedAttr`; the hold
  pose as `gripModel`, today), with no entry held; `letGoSeat(char, model)`. ToolActs calls them from the seat Tools'
  Equipped and Unequipped (today's hooks). The weld is made on the server in the Tool, so everyone sees it.
- **The load's own model (quality, EatHeldModel):** `toolModel(entry, utensil?, kind, flairId?)` and
  `holdFood(char, source, utensil?, flairId?)` take the chopsticks from `HeldTools.chopsticks(flairId)` instead of
  `HeldUtensil`'s parts (ToolWorld passes `world.flairOf(owner's character)`; EatHandWorld reads `world.flairOf(char)`),
  and the item at the tips is its own model: the recipe of the entry it lays as, built by `TableDetail.recipe(..).full`
  (FoodRecipes) with the source's attributes, at `Kit.Food.Tools.HeldScale` (today). A banchan or plated dish: Morsel
  (Food or FoodItem, Seed); a grill side source: Side (its Class); the stew pot's spoonful: Morsel
  (`ToolRules.laysAs`); a platter strip: Piece on the raw strip's Grill attributes (the platter's Class, unturned,
  Frozen, its strip length); a grill piece's frozen entry: its own Piece; a leaf: Leaf. So the placement ghost, which leaves utensil parts out
  (food-grill-preview ec40d0e37), is the item's shape: a platter strip's ghost is the strip. `trimHeld` (today) trims it.

## 6. What retires

| What | Readers today (owner) | Fate |
|---|---|---|
| `Hand.UTENSIL` Tongs, Spoon, Scissors | Hand, HandRules, HandIntent, EatHand, HeldUtensil, EatHeldModel (quality) | gone; `Hand.UTENSIL` is `{ Chopsticks, None }` |
| `Hand.UTENSIL_FOR` and its auto-swap | Hand, HandRules.lift, EatHand (quality); `ToolRules.utensilFor` (food) | gone; `Hand.utensilFor` stays (section 2) |
| the tool rest's scissors pick (`scissors[char]`, the rest's lift, Return to the rest, holdsFood's scissors) | EatHand, HandRules, HandIntent, HandClient (quality) | gone; the cut is section 4 |
| `HeldUtensil` (all of it) and `EatNames.PART` Tong, SpoonHandle, SpoonBowl | EatHeldModel (quality) | gone: `HeldTools` builds the chopsticks |
| `Kit.Food.Hand.Tools` Spoon | EatHeldModel (quality) | gone |
| `Kit.Food.Hand.Tools` Tongs | EatHeldModel (quality), **WorkGear (DalbitWork)** | stays: the staff TONGS (a work tool, not item 35's) keep their size and finish |
| `Kit.Food.Hand.SpoonItems` | Eat, HandRules.lift (quality) | gone: a plate dish lifts a Morsel; a stew still lifts a Spoonful (a kind, not a utensil) |
| `Kit.Food.Eat.Anims` place, flip, take (TongsPlace, TongsFlip) | EatWorld (quality) | place and take become `ChopsticksPick` (Kit.Npc.Anim, today); flip goes (item 34); food's Kit |
| the TongsPlace and TongsFlip animations | `Kit.Npc.GrillAnim`, `Kit.Npc.StaffAct.GrillFor`, `WorkGearConfig`'s gesture, `Kit.Npc.Anim` and `Once`, `anim/anims/sets/food.py` | **stay**: NPC diners, NPC staff and the staff TONGS still play them |
| the tongs on the ToolRest and the spoon on the place's rest | `SettingModels.tools` and `.utensils`, `SettingRecipes` (flairOver tongs), Setting (`dressTongs`, the set's Tongs), `Kit.Food.Setting.Pieces` Tongs and Spoon, `Kit.Food.Setting.TableSlot`, `Kit.Food.Setting.Tongs` | gone; the rest keeps its scissors as decor, not pickable |
| the TONGS flair slot | `Kit.Profile.Flair` TONGS and its house size, ProfileFlair, Profile.server, Catalogue (`Slots`, `PartSlots`, the `tongs` builder, `TONG`) | gone (section 7) |

`Setting.luau` is 1,828 lines, over the split line; the tongs removal lowers it, and quality reports its split. No Build
or context constructor reads the retiring values (`Build/Props` and `Build/Fitout` use their own `D.TONGS_*`; the
boutique is built from the committed `DistrictPlan`, and `context/district_plan.py` is frozen and not re-run, item 39f).
At runtime the boutique's TONGS anchors take `DisplayRules.boutiqueItems("TONGS")`: the five converted items, display
only (their Catalogue `case`, `Catalogue.Cases.Tongs`; `DisplayRules.cases` keeps the case filled and
`DisplayRules.promptItem` gives its prompt no item, so it never sells them). CHOPSTICKS keeps 7 sold items for its room of
7 (the converted items are not sold), so `context/tests/boutique.luau` holds. Kit values quality's files still read
(`Kit.Food.Setting.TableSlot`, `Pieces.Spoon`, `Kit.Food.Hand.Tools`, `SpoonItems`) go when quality's half lands.

## 7. Item 36: TONGS items become CHOPSTICKS

**The new items** (slot CHOPSTICKS, each replacing its TONGS row; `sticks(w, t, f, extra)` as the CHOPSTICKS specs
today, unit the house pair's length; every extra piece is per stick at `z`). They are **owner-only** (item 39c): kept by
everyone who owns one, no longer sold. Catalogue's field `ownerOnly = true` marks an item with none of price, earn and
sale: SHOP shows no card for it (an item with no price and no Robux sale has none, `MoonShopRules`), OWNED lists it for
its owners, a gift or a buy of it is refused (no price), and STAFF may not use it unowned (`ProfileRules.usable`).

| Old id | New id | Name | Spec |
|---|---|---|---|
| `tongs_copper` | `chopsticks_copper` | COPPER CHOPSTICKS | `sticks(0.05, 0.03, "Copper")`; Band `box s {0.03, 0.034, 0.058} p {-0.3, 0.017, z}` and Cap `box s {0.04, 0.034, 0.054} p {-0.48, 0.017, z}`, both BrassShade |
| `tongs_moonstone` | `chopsticks_moonstone` | MOONSTONE CHOPSTICKS | `sticks(0.05, 0.03, "Stainless")`; Sleeve `box s {0.32, 0.036, 0.06} p {-0.26, 0.018, z}` Moonstone |
| `tongs_titanium` | `chopsticks_titanium` | TITANIUM CHOPSTICKS | `sticks(0.046, 0.03, "Titanium")`; Pad `box s {0.22, 0.036, 0.054} p {-0.27, 0.018, z}` Hood |
| `tongs_gilt` | `chopsticks_gilt` | GILT CHOPSTICKS | `sticks(0.05, 0.022, "Gold")`; two Bands `box s {0.012, 0.026, 0.058} p {-0.3 and -0.26, 0.013, z}` BrassShade |
| `jade_tongs` | `jade_chopsticks` | JADE CHOPSTICKS | `sticks(0.05, 0.03, "Celadon")`; Band `box s {0.014, 0.034, 0.058} p {-0.3, 0.017, z}` Gold |

Each keeps its old item's finish, its handle detail moved onto the grip (x -0.5 to -0.08). `Kit.Store.Items.jade_tongs`
has no product Id (nothing was ever sold for Robux, so no receipt is in flight) and goes with the sale.

**The migration hook:** `ProfileRules.Upgrades[1]` (format 1 to 2) with `Kit.Profile.Version` 2.
- The step lives in a new pure `ReplicatedStorage.DalbitProfile.ProfileUpgrades`. Its map is `Catalogue.Retired`
  (`{ items = { [old id] = new id }, slots = { TONGS = "CHOPSTICKS" } }`), reached through R (`R.retired =
  catalogue.Retired` in `ProfileRules.new`), so `decode` calls `up(raw, R)`.
- It renames every old id in the fields that hold item ids: `owned` and `gifts` keys (an existing new-id entry wins),
  `equipped` values, and the `.item` of `giving`, `owedOut` and `owedMoon` records. It moves `equipped.TONGS` to
  `equipped.CHOPSTICKS` when that is empty, else drops it. `pendingGifts` is keyed by product Id and needs nothing.
- It is idempotent: an older server that writes `v` 1 back (or grants a tongs id meanwhile) is upgraded again. `decode`
  also runs inside the save's transform, so the stored value is migrated at the first save. An older server reading a
  format 2 save loses nothing: `decode` reads a newer format as its own and keeps unknown ids in `owned` and `equipped`
  (it builds no flair for an id its Catalogue lacks).
- Owner: DalbitProfile (builder sky-car agreed; quality, whose the profile rules have been, is copied). Test in `tests/profile.luau`: a v1 profile owning and equipping a tongs item,
  with and without CHOPSTICKS equipped, a gift record and an owed record, decodes to the new ids with nothing lost; the
  existing upgrade test saves and restores the real step 1.
- Other readers: `tests/profile.luau` uses tongs ids and the TONGS slot (moved to the new ids and CHOPSTICKS);
  `store.luau`, `store_rules.luau` and `profile_api.luau` carry their own fixture catalogues and stay;
  `CatalogueMeshes`' tongs entries go and builder meshes adds the five new ids.
- The staff TONGS (WorkGear, DalbitWork) keep their jade look by finish (item 39e): `WorkGearPlan.FINISH` names the
  item (`jade_chopsticks`) and the Kit.Palette finish (Celadon) the steel pair takes for its owner; `WorkGearPlan.FLAIR`
  and the flair path are gone.

## 8. The split

| Owner | Files |
|---|---|
| quality | Hand (UTENSIL), HandRules (lift, `scissorsOut`, holdsFood, SpoonItems), HandIntent (section 3's HandIntent rows), HandClient (the Tool out at the press), EatHeldModel (gripSeat, letGoSeat, the item's own model on `HeldTools`' chopsticks), HeldUtensil (retired), EatNames, EatHand (the scissors path), HandServer (Cut's fact), ToolServer (the SeatPart wiring), Setting and SettingSpots (the rest, the set's Tongs, `tools.flair` from `equip`, the place chopsticks' Held while a pair is in hand), Eat and EatWorld (SpoonItems, the clip rows), Food.server (the hook's wiring) |
| food | ToolNames, ToolRules, SeatToolRules (new) and its test, HeldTools (new), ToolActs (seat, flair, the seat CHOPSTICKS back after a load), ToolWorld (makeSeat, takeSeat), ToolIntent, Hotbar and its modules (the two seat slots first, their tone), SettingModels and SettingRecipes (agreed with builder meshes, `docs/builders/food.md`), Kit, Catalogue (the five items, `Retired`), `Workspace.README` section 31 |
| food, with sky-car's OK | ProfileRules (`R.retired`, `up(raw, R)`, step 1), ProfileUpgrades (new), tests/profile.luau |
| meshes | the five converted chopsticks meshes; CatalogueMeshes' entries |

## 9. The user's answers (item 39)

a. SCISSORS out, a click on food that is not a grill strip loads it; the CHOPSTICKS come back out.
b. Rice loads the whole bowl, as today.
c. The converted items are owner-only (`ownerOnly`).
d. The table's own chopsticks hide while the hand holds a pair.
e. The staff grill tongs keep their jade look by finish, not by the retired id.
f. No district regeneration: `district_plan.py` is frozen; the TONGS vitrine keeps its built look (section 6).
g. Seats with no grill get CHOPSTICKS only.
