# Brief 74 items 35, 36 and 38: the two seated tools (contract)

Items 35 (CHOPSTICKS and SCISSORS as seated Tools; chopsticks do it all), 36 (TONGS cosmetics become chopsticks) and 38
(the tools are meshes) in `docs/prompts/74-eating-depth.md`. Base: origin/main with items 33 and 34 landed
(food-grill-simple: no grill sides, no flip; a done strip or piece is eaten, cut or not). Names marked "(today)" exist
on main; every other name is new.

## 1. Names and the two Tools

| Name | Home | Use |
|---|---|---|
| `ToolNames.GEAR.Chopsticks`, `ToolNames.GEAR.Scissors` | ToolNames (food) | the `Kit.Food.Tools.GearAttribute` (today) value on each seat Tool, and its `Name`; `Chopsticks` is `Hand.UTENSIL.Chopsticks`'s value. Gear: `ToolRules.isGear` true, so never counted toward `Kit.Food.Tools.Max`, not in `ToolNames.KINDS`, and `HotbarItem` gives it no ring. `WorkStandDown` stays `GEAR.Work` only |
| `Kit.Food.SeatTools.Words` | Kit | `ToolTip` and the hotbar pill: CHOPSTICKS, SCISSORS (Kit.Display spacing) |
| `Kit.Food.Tools.Grip.Chopsticks`, `.Scissors` | Kit (today's table, new rows) | the seat Tools' grip rows, keyed by the GEAR value (their `Kit.Food.Tools.GripKindAttribute`, today) |
| `Kit.Food.Eat.Chopsticks` (today) | Kit | the held chopsticks' length L, for every held pair, house or cosmetic |

Both Tools are made as `ToolWorld` makes a carried Tool today: `RequiresHandle` false, `CanBeDropped` false,
`ManualActivationOnly` true; the visible copy a child Model named `Kit.Food.Eat.HeldName` (today), its parts marked
`Kit.Food.Tools.UtensilAttribute` (today). `ToolServer`'s Equip (today) already takes any Tool of the player's, so the
hotbar equips them as it equips carried Tools. Drop (Backspace) with a seat Tool out does nothing: the hotbar sends no
Drop, and the server refuses one Gone (today's drop finds no carried item).

**Who gives and takes them (food).** A pure state machine `SeatToolRules` (ServerScriptService.DalbitFood, offline test
`tests/seat_tool_rules.luau`): states `Away`, `Seated(key)`; events `Sat(key)`, `Stood`; outputs give both, take both.
`ToolActs.seat(char, key?)` feeds it and applies its outputs through `ToolWorld` (`world.makeSeat(char, gear)`,
`world.takeSeat(tool)`). The trigger is the character's Humanoid `SeatPart` change, resolved to a table key by
`EatWorld`'s `world.seatKey` (today); `ToolServer` (quality) connects it with its other per-character wiring and calls
`tools.seat`. That one event covers every way off a seat (stand, jump, death, teleport, leaving); a new character is
seated nowhere, so a respawn gives none.

## 2. Loaded

Seated, every food is picked with chopsticks: no tongs, no spoon. A load is today's held food, unchanged in kind:

- **Wire:** today's `Remotes.Hand` Pick `(seq, Pick, key, id, pieceId?)`, sent with nothing, the CHOPSTICKS or (open 1)
  the SCISSORS out. The server checks it as today.
- **A carried kind** (Piece, Wrap, Morsel, Rice, Spoonful) becomes its own food Tool as today (`ToolActs.adopt`,
  equipped), counted toward `Kit.Food.Tools.Max` with today's `HandsFull`, its bites on the hotbar ring as today. Its
  visible copy is the item on the chopsticks (section 5), so the food Tool out *is* the loaded chopsticks.
- **A hand-only kind** (a Strip off a platter, a Leaf, a Stem) stays in the hand as today (C3), drawn on the same
  chopsticks.
- **The seat CHOPSTICKS step aside:** a pick puts the seat Tool out away first (`tools.putAway`, today, answer 61), so
  one pair shows. When a load ends while out and its owner is still seated (the last bite, PutBack, Grill, Scrap, a
  hand-only Place), the server equips the seat CHOPSTICKS again, so the next click is a pick.
- **Utensil:** `Hand.utensilFor(kind)` stays: Chopsticks for every food kind, None for drinks, Dish and Card.
- **Drinks** are unchanged: their own Tools, the steel water bottle in the hand.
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
| SCISSORS | Pick: loads (open 1) | a strip: Cut; a piece `Grill.cut` refuses: Cut, refused Spot (tick) | none, silent | none, silent | Pick: its own Tool |
| a carried food Tool (loaded) | ToolIntent as today (Fold, Grill, Scrap, Dip, PutBack, Full) | Grill as today | PutBack as today | Use (a bite) | Full, silent |
| a hand-only load | HandIntent as today (Place where it takes it, else tick) | Place on the grill | Place | none, silent | tick |
| a drink, work gear | as today | as today | as today | as today | as today |

A leaf on your own plate with nothing or the CHOPSTICKS out folds a Wrap (HandIntent, today). Right click returns a
hand-only load (today); with nothing loaded it is nothing.

**On a switch:** the hotbar's Equip (`ToolNames.ACT.Equip`, today) is pending until its ToolsResult; one press made
while it is pending (the latest) is held and sent on the answer, judged against the Tool then out. A server act that
changes the Tool out (a pick putting the seat Tool away, a load ending) does it inside the act, before its HandResult,
so the next press sees it.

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

- **One entry point (food):** `HeldTools.chopsticks(flairId?) -> Model` (new, ServerScriptService.DalbitFood): the
  cosmetic when `flairId` builds one, else the house pair, scaled to `Kit.Food.Eat.Chopsticks` L (as WorkGear scales its
  flair, today), pivot at the handle end, `UtensilAttribute` on every part; `HeldTools.scissors() -> Model`. No new
  upload: the house pair and scissors reuse m6, and builder meshes makes only the five converted items' meshes.
- **The cosmetic's id:** the owner's place `Utensils` entry's FlairId, which Setting writes from the profile's equip
  today (Profile.server -> `Setting.equip`). Setting (quality) exposes it as `Setting.flairOf(player) -> string?`, and
  `Setting.equip` calls a hook `ToolActs.flair(player)` (wired in Food.server) so the seat CHOPSTICKS are rebuilt with the
  new look; a load keeps the look it was made with.
- **Quality's EatHeldModel:** `gripSeat(char, model, gear, left?) -> boolean` welds a seat Tool's model at the grip
  hand by its `Kit.Food.Tools.Grip` row (the left for a LEFT-HANDED owner, `Kit.Food.Hand.LeftHandedAttr`; the hold
  pose as `gripModel`, today), with no entry held; `letGoSeat(char, model)`. ToolActs calls them from the seat Tools'
  Equipped and Unequipped (today's hooks). The weld is made on the server in the Tool, so everyone sees it.
- **The load's own model (quality, EatHeldModel):** `toolModel` and `holdFood` (today) take the chopsticks from
  `HeldTools.chopsticks(flairId)` instead of `HeldUtensil`'s parts, and the item at the tips is its own model from its
  recipe (TableDetail's full: the strip, piece, banchan morsel, rice or spoonful at its real shape, at
  `Kit.Food.Tools.HeldScale`, today), not a generic morsel. So the placement ghost, which leaves utensil parts out
  (food-grill-preview ec40d0e37), is the item's shape: a platter strip's ghost is the strip. `trimHeld` (today) trims it.

## 6. What retires

| What | Readers today (owner) | Fate |
|---|---|---|
| `Hand.UTENSIL` Tongs, Spoon, Scissors | Hand, HandRules, HandIntent, EatHand, HeldUtensil, EatHeldModel (quality) | gone; `Hand.UTENSIL` is `{ Chopsticks, None }` |
| `Hand.UTENSIL_FOR` and its auto-swap | Hand, HandRules.lift, EatHand (quality); `ToolRules.utensilFor` (food) | gone; `Hand.utensilFor` stays (section 2) |
| the tool rest's scissors pick (`scissors[char]`, the rest's lift, Return to the rest, holdsFood's scissors) | EatHand, HandRules, HandIntent, HandClient (quality) | gone; the cut is section 4 |
| `HeldUtensil` (all of it) and `EatNames.PART` Tong, SpoonHandle, SpoonBowl | EatHeldModel (quality) | gone: `HeldTools` builds the chopsticks |
| `Kit.Food.Hand.Tools` Spoon | EatHeldModel (quality) | gone |
| `Kit.Food.Hand.Tools` Tongs | EatHeldModel (quality), **WorkGear (DalbitWork)** | stays for the staff TONGS until open 3 is settled |
| `Kit.Food.Hand.SpoonItems` | Eat, HandRules.lift (quality) | gone: a plate dish lifts a Morsel; a stew still lifts a Spoonful (a kind, not a utensil) |
| `Kit.Food.Eat.Anims` place, flip, take (TongsPlace, TongsFlip) | EatWorld (quality) | place and take become `ChopsticksPick` (Kit.Npc.Anim, today); flip goes with item 34 |
| the TongsPlace and TongsFlip animations | `Kit.Npc.GrillAnim`, `Kit.Npc.StaffAct.GrillFor`, `WorkGearConfig`'s gesture, `Kit.Npc.Anim` and `Once`, `anim/anims/sets/food.py` | **stay**: NPC diners, NPC staff and the staff TONGS still play them |
| the tongs on the ToolRest and the spoon on the place's rest | `SettingModels.tools` and `.utensils`, `SettingRecipes` (flairOver tongs), Setting (`dressTongs`, the set's Tongs), `Kit.Food.Setting.Pieces` Tongs and Spoon, `Kit.Food.Setting.TableSlot`, `Kit.Food.Setting.Tongs` | gone; the rest keeps its scissors as decor, not pickable |
| the TONGS flair slot | `Kit.Profile.Flair` TONGS and its house size, ProfileFlair, Profile.server, Catalogue (`Slots`, `PartSlots`, the `tongs` builder, `TONG`) | gone (section 7) |

`Setting.luau` is 1,828 lines, over the split line; the tongs removal lowers it, and quality reports its split. No Build
constructor reads the retiring Kit values (`Build/Props` and `Build/Fitout` use their own `D.TONGS_*`). Catalogue is
read at Edit time by `context/district_plan.py` (the boutique vitrines by slot, `_ROOM` CHOPSTICKS 7 and TONGS 8), so
item 36's Catalogue change lands with a re-export at that generator's owner's MOONLIGHT turn (open 4).

## 7. Item 36: TONGS items become CHOPSTICKS

**The new items** (slot CHOPSTICKS, each replacing its TONGS row, same price or sale; `sticks(w, t, f, extra)` as the
CHOPSTICKS specs today, unit the house pair's length; every extra piece is per stick at `z`):

| Old id | New id | Name | Price | Spec |
|---|---|---|---|---|
| `tongs_copper` | `chopsticks_copper` | COPPER CHOPSTICKS | 100 | `sticks(0.05, 0.03, "Copper")`; Band `box s {0.03, 0.034, 0.058} p {-0.3, 0.017, z}` and Cap `box s {0.04, 0.034, 0.054} p {-0.48, 0.017, z}`, both BrassShade |
| `tongs_moonstone` | `chopsticks_moonstone` | MOONSTONE CHOPSTICKS | 150 | `sticks(0.05, 0.03, "Stainless")`; Sleeve `box s {0.32, 0.036, 0.06} p {-0.26, 0.018, z}` Moonstone |
| `tongs_titanium` | `chopsticks_titanium` | TITANIUM CHOPSTICKS | 200 | `sticks(0.046, 0.03, "Titanium")`; Pad `box s {0.22, 0.036, 0.054} p {-0.27, 0.018, z}` Hood |
| `tongs_gilt` | `chopsticks_gilt` | GILT CHOPSTICKS | 300 | `sticks(0.05, 0.022, "Gold")`; two Bands `box s {0.012, 0.026, 0.058} p {-0.3 and -0.26, 0.013, z}` BrassShade |
| `jade_tongs` | `jade_chopsticks` | JADE CHOPSTICKS | Robux sale | `sticks(0.05, 0.03, "Celadon")`; Band `box s {0.014, 0.034, 0.058} p {-0.3, 0.017, z}` Gold |

Each keeps its old item's finish and its handle detail moved onto the grip (x -0.5 to -0.08). `Kit.Store`'s
`jade_tongs` product row is re-keyed `jade_chopsticks` with its product `Id` unchanged (a receipt maps by product Id), its
Description about chopsticks; the product's own name and description on Roblox are the user's to change
(`USER_REQUIRED_ACTIONS.md`).

**The migration hook:** `ProfileRules.Upgrades[1]` (format 1 to 2) with `Kit.Profile.Version` 2.
- The step lives in a new pure `ReplicatedStorage.DalbitProfile.ProfileUpgrades`. Its map is `Catalogue.Retired`
  (`{ items = { [old id] = new id }, slots = { TONGS = "CHOPSTICKS" } }`), reached through R (`R.retired =
  catalogue.Retired` in `ProfileRules.new`), so `decode` calls `up(raw, R)`.
- It renames every old id in the fields that hold item ids: `owned` and `gifts` keys (an existing new-id entry wins),
  `equipped` values, and the `.item` of `giving`, `owedOut` and `owedMoon` records. It moves `equipped.TONGS` to
  `equipped.CHOPSTICKS` when that is empty, else drops it. `pendingGifts` is keyed by product Id and needs nothing.
- It is idempotent: an older server that writes `v` 1 back (or grants a tongs id meanwhile) is upgraded again. `decode`
  also runs inside the save's transform, so the stored value is migrated at the first save.
- Owner: DalbitProfile (builder sky-car). Test in `tests/profile.luau`: a v1 profile owning and equipping a tongs item,
  with and without CHOPSTICKS equipped, a gift record and an owed record, decodes to the new ids with nothing lost; the
  existing upgrade test saves and restores the real step 1.
- Other readers: `profile.luau`, `store.luau`, `store_rules.luau`, `profile_api.luau` use tongs ids and the TONGS slot in
  fixtures; `CatalogueMeshes`' tongs entries go and builder meshes adds the five new ids.

## 8. The split

| Owner | Files |
|---|---|
| quality | Hand (UTENSIL), HandRules (lift, `scissorsOut`, holdsFood, SpoonItems), HandIntent (section 3's HandIntent rows), HandClient (the Tool out at the press, the held press on a pending Equip), EatHeldModel (gripSeat, letGoSeat, the item's own model on `HeldTools`' chopsticks), HeldUtensil (retired), EatNames, EatHand (the scissors path), HandServer (Cut's fact), ToolServer (the SeatPart wiring), Setting and SettingSpots (the rest, the set's Tongs, `flairOf`, the flair hook), Eat and EatWorld (SpoonItems, the clip rows), Food.server (the hook's wiring) |
| food | ToolNames, ToolRules, SeatToolRules (new) and its test, HeldTools (new), ToolActs (seat, flair, the seat CHOPSTICKS back after a load), ToolWorld (makeSeat, takeSeat), ToolIntent, Hotbar and its modules (the two seat slots first, their tone), SettingModels and SettingRecipes (agreed with builder meshes, `docs/builders/food.md`), Kit, Catalogue (the five items, `Retired`), `Workspace.README` section 31 |
| sky-car | ProfileRules (`R.retired`, `up(raw, R)`), ProfileUpgrades (new) and its test, ProfileFlair and Profile.server (the TONGS slot), the store tests' fixtures |
| meshes | the five converted chopsticks meshes; CatalogueMeshes' entries |

## 9. Open questions (for builder food)

1. SCISSORS out, a click on food that is not a grill strip: the table loads it (the server puts the scissors away). The
   brief names only "chopsticks out, or no tool out"; the other reading is a soft tick.
2. Rice: today a rice bowl lifts whole, which reads oddly on chopsticks. One morsel off the bowl (a HandRules lift
   change) is the alternative.
3. The staff TONGS (WorkGear, DalbitWork) read `Kit.Food.Hand.Tools.Tongs` and dress with `jade_tongs`
   (`WorkGearPlan.FLAIR`); with that id gone, WorkGear warns and issues steel. Proposed: its size row moves to the work
   gear's own config and the FLAIR entry goes, by DalbitWork's owner.
4. `context/district_plan.py`'s TONGS vitrine and CHOPSTICKS room (7, for 12 items after item 36): which slot takes the
   TONGS case, and its owner's MOONLIGHT turn.
5. Whether the five converted items stay on sale (this note keeps their prices and the Robux sale) or are kept only by
   their owners (the brief: "for everyone who owns it"); owner-only needs a Catalogue field, since an item now has
   exactly one of price, earn and sale. The user's call, through the director.
6. Seat Tools at a grill-less seat (a tablet place, a bar): both at every table seat here; SCISSORS only at a grill is
   the other reading.
7. The place's own chopsticks on the table while a pair is in hand: left as decor; hiding them would be Setting's
   `Kit.Food.Detail.Attr.Held` (today).
