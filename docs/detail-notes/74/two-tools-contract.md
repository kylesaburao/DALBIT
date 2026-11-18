# Brief 74 items 35, 36 and 38: the two seated tools (contract)

Items 35 (CHOPSTICKS and SCISSORS as seated Tools; chopsticks do it all), 36 (TONGS cosmetics become chopsticks) and 38
(the tools are meshes) in `docs/prompts/74-eating-depth.md`. Base: origin/main with items 33 and 34 landed
(food-grill-simple: no grill sides, no flip; a done strip or piece is eaten, cut or not). Every Kit key below is new
unless marked "(today)"; values are the builder's, by name only.

## 1. Names and the two Tools

| Name | Home | Value and use |
|---|---|---|
| `ToolNames.SEAT` | ToolNames (food) | `{ Chopsticks, Scissors }`: the seat Tools' kinds; also each Tool's `Name` |
| `ToolNames.GEAR.Seat` | ToolNames (food) | the `Kit.Food.Tools.GearAttribute` (today) value on both Tools: `ToolRules.isGear` true, so never counted toward `Kit.Food.Tools.Max` (today); `WorkStandDown` stays `Work` only, so the hand never stands down for them |
| `Kit.Food.SeatTools.KindAttribute` | Kit | Tool attribute: its `ToolNames.SEAT` value |
| `Kit.Food.SeatTools.FlairAttribute` | Kit | CHOPSTICKS only: the owner's equipped CHOPSTICKS item id; unset is the house pair |
| `Kit.Food.SeatTools.Words` | Kit | `ToolTip` and the hotbar pill: CHOPSTICKS, SCISSORS (Kit.Display spacing) |
| `Kit.Food.SeatTools.Sizes` | Kit | `Chopsticks` (by reference to `Kit.Food.Eat.Chopsticks`, today) and `Scissors` (by reference to `Kit.Food.Setting.Pieces.Scissors`, today) |
| `Kit.Food.SeatTools.Grip` | Kit | per kind, the grip frame: a CFrame in the model's pivot axes that the hand's grip attachment (`Kit.Food.Eat.GripAttachment`, today) meets |
| `Kit.Food.SeatTools.TipName` | Kit | the Attachment at the chopsticks' tips where a load sits |
| `Kit.Food.SeatTools.Mesh` | Kit | per kind, the recipe key the mesh switch dresses (section 6) |

Both Tools are made as `ToolWorld` makes a carried Tool today: `RequiresHandle` false, `CanBeDropped` false,
`ManualActivationOnly` true; visible copy a child Model named `Kit.Food.Eat.HeldName` (today), chopsticks and scissors
parts marked `Kit.Food.Tools.UtensilAttribute` (today).

**Who gives and takes them (food).** A new pure state machine `SeatToolRules` (ServerScriptService.DalbitFood, offline
test `tests/seat_tool_rules.luau`): states `Away`, `Seated(key)`; events `Sat(key)`, `Stood`, `Respawned`, `Left`;
outputs give, take and the load's fate (section 2). `ToolActs.seat(char, key?)` feeds it and applies its outputs
through `ToolWorld` (`world.makeSeat(char, kind)`, `world.dressSeat(tool, flairId?)`, `world.takeSeat(tool)`). The
trigger is the character's Humanoid `SeatPart` change, resolved to a table key by `EatWorld`'s `world.seatKey` (today);
`ToolServer` (quality) connects it per character beside its other character wiring and calls `tools.seat`. One rule
covers every way off a seat (stand, jump, death, teleport, leaving).

**The cosmetic.** `Setting.equip(player, set)` (quality, today) forwards the set's Chopsticks id to
`ToolActs.flair(player, id?)` (a hook `Food.server` wires); `ToolWorld.dressSeat` rebuilds the CHOPSTICKS model in that
item's finish (section 6) and keeps any load. The table's own place chopsticks keep `TableDetail.wear` as today.

## 2. Loaded

Seated, every food rides the CHOPSTICKS Tool: no tongs, no spoon, and no food Tool of its own.

| State | Today | Under item 35 |
|---|---|---|
| Hand (`Hand.ATTR`, C3) | `HeldKind`, `Utensil` by `UTENSIL_FOR` | `HeldKind` as today; `Utensil` `Chopsticks` for every food kind, `None` for drinks, `Dish` and `Card` |
| Carried food (Piece, Wrap, Side, Morsel, Rice, Spoonful) | `ToolActs.adopt` mints a new food Tool | `ToolActs.adopt(char, into)` (today's `into`) adopts it into the CHOPSTICKS Tool: the carried entry as today, the Tool gets `Kit.Food.Tools.ToolAttr` (today: Id, Kind, BitesLeft, BitesTotal, MealKey) |
| Hand-only food (Strip off a platter, Leaf, Stem) | in the hand under the character (`holdFood`), tongs for a strip | the same hand record, drawn on the CHOPSTICKS Tool; no carried entry |
| Its end (last bite, PutBack, Grill, Scrap, Drop) | the entry and the Tool go | the entry goes; the CHOPSTICKS Tool stays, its ToolAttr cleared and its model back to bare chopsticks |
| Fold | a wrap in the piece's own Tool | the wrap in the CHOPSTICKS Tool |

- **Loaded** means: the CHOPSTICKS Tool carries ToolAttr `Kind` (a carried load) or its owner's `Hand.ATTR.HeldKind` is a
  hand-only food kind while it is out (a hand-only load). Its visible copy is the item's own model at the tip (section 6).
- **One load at a time.** A pick needs empty chopsticks (HandRules: Busy otherwise). A carried load counts toward
  `Kit.Food.Tools.Max` as any carried item; a pick at Max is `HandsFull` (today).
- **The hotbar** shows the load's bites left on the CHOPSTICKS slot's ring from its ToolAttr (`HotbarRing`, today);
  empty chopsticks and scissors show no ring.
- **Drinks** stay their own Tools as today (Glass, Cup, Bottle; the steel water bottle in the hand).
- **Switching away** (SCISSORS, a drink, the hotbar key): a carried load stays in the CHOPSTICKS Tool in the Backpack; a
  hand-only load goes back where it came from (EatHand's Return, today), as C3's standing does.
- **Standing, respawn, no seat** (`SeatToolRules`' one rule: a load with no seat Tools): a carried load becomes its own
  food Tool, as today's carried items (`ToolActs.adopt` without `into`, equipped if the chopsticks were out); a hand-only
  load goes back (Return); then both seat Tools go. On foot, picking works as today (a food Tool of its own).

## 3. The press (no dead clicks)

The client decides from the Tool actually out at the press: a seat Tool (its `KindAttribute`), a carried Tool (its
ToolAttr `Kind`), else none. `HandIntent` decides for none, empty CHOPSTICKS, SCISSORS and a hand-only load;
`ToolIntent` decides for a carried load and a drink, as today.

| Out \ under the cursor | food entry (dish, banchan, rice, stew, platter, a laid morsel) | grill strip or piece | a spot | off the spots | drink entry |
|---|---|---|---|---|---|
| nothing | Pick: loads, the server equips CHOPSTICKS | Pick: loads | none, silent | none, silent | Pick: its own Tool |
| CHOPSTICKS, empty | Pick: loads | Pick: loads | none, silent | none, silent | Pick: its own Tool, chopsticks to the Backpack |
| CHOPSTICKS, carried load | ToolIntent step 6 as today (Fold, Grill, Scrap, Dip, PutBack, Full) | Grill as today | PutBack as today | Use (a bite) | Full, silent (today) |
| CHOPSTICKS, hand-only load | Place where it takes it, else tick (HandIntent today) | Place on the grill | Place | none, silent | tick |
| SCISSORS | Pick: loads, the server swaps to CHOPSTICKS (open 1) | a strip `Grill.cut` takes: Cut; any other: Pick, loads | none, silent | none, silent | Pick: its own Tool |
| a drink, work gear | as today | as today | as today | as today | as today |

A leaf on your own plate with nothing or empty CHOPSTICKS out folds a Wrap (HandIntent, today). Right click is Return
of a hand-only load (today); with nothing loaded it is nothing.

**No dead clicks on a switch.** The hotbar's Equip (`ToolNames.ACT.Equip`, today) is pending until its ToolsResult; a
press made while it is pending is held (one, the latest) and sent on the answer, judged against the Tool then out. A
server act that equips (a pick from nothing or SCISSORS) equips inside the act, so the next press already sees it.

## 4. The scissors' cut

- **Wire:** `Remotes.Hand`, `Hand.ACT.Cut` (today), arguments `(seq, Cut, key, pieceId, at)` as `EatHand.HAND.Cut`
  (today: `ARG.Key, ARG.Name, ARG.Number`).
- **Server checks (HandServer, then EatHand):** seq a whole number; key a string, pieceId a name, `at` a finite number
  clamped to 0..1 (`FoodGrillHand.cut`, today); rate `Kit.Food.Hand.Gaps` Cut (today); table access (`HandRules.TABLE_ACTS`
  Cut, today: a member seated there, in reach); **the character's SCISSORS seat Tool is equipped on the server**
  (a Tool under the character with `KindAttribute` Scissors), replacing today's `Utensil == Scissors` fact
  (`HandRules.check`'s `facts.scissorsOut`); the piece exists on that table's grill (Gone).
- **The call:** `FoodGrillHand.cut(key, pieceId, at, actor)` -> `Grill.cut(grill, id, at, now, actor)` (today);
  `Grill.cut`'s own refusals answer as Spot (`Whole`: not a strip's piece; `Short`: too near an end).
- NPC diners cut through `FoodGrill`'s step (`hand.cut`, `Kit.Food.Grill.Strip.NpcCutAt`, today) and never read the
  Utensil, so they are untouched.

## 5. What retires

| What | Readers today (owner) | Fate |
|---|---|---|
| `Hand.UTENSIL` Tongs, Spoon, Scissors | Hand, HandRules, HandIntent, EatHand, HeldUtensil, EatHeldModel (quality) | gone; `Hand.UTENSIL` is `{ Chopsticks, None }` |
| `Hand.UTENSIL_FOR` and its auto-swap | Hand, `Hand.utensilFor`, `ToolRules.utensilFor` (food), HandRules.lift, EatHand | gone: `Hand.utensilFor(kind)` is None for drinks, Dish and Card, else Chopsticks |
| the empty-hand scissors (the rest's pick, `scissors[char]`, Return to the rest) | EatHand, HandRules (lift, holdsFood, check), HandIntent, HandClient (quality) | gone; the cut is section 4 |
| `HeldUtensil` Tongs and Spoon shapes, `EatNames.PART` Tong, SpoonHandle, SpoonBowl | HeldUtensil, EatHeldModel (quality) | gone |
| `Kit.Food.Hand.Tools` (Tongs, Spoon) | EatHeldModel (quality); **Tongs also WorkGear (DalbitWork)** | Spoon goes; Tongs stays for the staff TONGS until open 3 is settled |
| `Kit.Food.Hand.SpoonItems` | Eat, HandRules.lift (quality) | gone: a plate dish lifts a Morsel; a stew still a Spoonful (a kind, not a utensil) |
| the player's tong clips: `Kit.Food.Eat.Anims` place, flip, take | EatWorld (quality) | place and take become `ChopsticksPick` (Kit.Npc.Anim, today); flip goes with item 34 |
| the TongsPlace and TongsFlip animations | `Kit.Npc.GrillAnim`, `Kit.Npc.StaffAct.GrillFor`, `WorkGearConfig` (gesture), `Kit.Npc.Anim` and `Once`, `anim/anims/sets/food.py` | **stay**: NPC diners, NPC staff and the staff TONGS still play them |
| the tongs on the ToolRest and the spoon on the place's rest | `SettingModels.tools` and `.utensils`, `SettingRecipes` (flairOver tongs), Setting (`dressTongs`, the set's Tongs), `Kit.Food.Setting.Pieces` Tongs and Spoon, `Kit.Food.Setting.TableSlot`, `Kit.Food.Setting.Tongs` | gone; the rest keeps the scissors as decor (not pickable) |
| the TONGS flair slot | `Kit.Profile.Flair` TONGS and its house size, ProfileFlair, Profile.server, Catalogue (Slots, PartSlots, the `tongs` builder) | gone (section 7) |

`Setting.luau` is 1,828 lines: the tongs removal lowers it, but it is over the split line; quality reports its split.
No Build constructor reads the retiring Kit values (`Build/Props` and `Build/Fitout` use their own `D.TONGS_*`), so
they merge with their scripts.

## 6. Models and meshes (item 38)

- **Food builds the models:** `SettingModels.seatChopsticks(parent, finish?)` and `SettingModels.seatScissors(parent)`,
  part-built stand-ins from `Kit.Food.SeatTools.Sizes`, each with its pivot at the foot, the `TipName` Attachment
  (chopsticks), the grip box attributes (`Kit.Food.Tools.GripAttribute` and `GripSizeAttribute`, today) from
  `Kit.Food.SeatTools.Grip`, and `GripKindAttribute` its `ToolNames.SEAT` value. `SettingRecipes` registers both under
  `Kit.Food.SeatTools.Mesh` keys, so the table items' mesh switch (`docs/detail-notes/72/runtime-switch.md`:
  `FoodMeshModels.dress` on the parts model) swaps in builder meshes' meshes once their ids exist, and the stand-ins
  until then.
- **One chopsticks mesh, many finishes.** A CHOPSTICKS item's finish has one home, `Catalogue.ToolFinish[id]` (a
  `Kit.Profile.Finish` key; the item's `Catalogue.Parts` builder reads the same entry). The mesh is painted with it
  through `FoodMeshModels.paint`, the one painter; the stand-in takes it as its part finish.
- **Quality welds them (EatHeldModel):** `gripSeat(char, model, left?) -> boolean`: the model welded in the grip hand
  at its grip frame, the left for a LEFT-HANDED owner (`Kit.Food.Hand.LeftHandedAttr`, today), the hold pose as
  `gripModel` (today), no entry held; `letGoSeat(char, model)`. ToolActs calls them from the Tools' Equipped and
  Unequipped (today's hooks). The weld is made on the server in the Tool, so the owner and everyone else see it.
- **The load's own model (quality, EatHeldModel):** `loadModel(chopsticks, source, kind) -> Model?` builds the item's
  own model from its recipe (TableDetail's full: the strip, piece, banchan morsel, rice or spoonful at its real shape,
  at `Kit.Food.Tools.HeldScale`, today), at the `TipName` Attachment; `unload(chopsticks)`. The same call serves a
  carried load (its entry) and a hand-only load (the hand's source), so a platter strip's placement ghost is the
  strip's shape. `trimHeld` (today) trims the load.

## 7. Item 36: TONGS items become CHOPSTICKS

- **Ids are kept** (Catalogue's header: an id outlives a renamed item). `tongs_copper`, `tongs_moonstone`,
  `tongs_titanium`, `tongs_gilt` and `jade_tongs` stay their ids; each becomes slot CHOPSTICKS, named and described as
  chopsticks in the same finish (`Catalogue.ToolFinish`), its `Catalogue.Parts` a chopsticks pair. Prices and the Robux
  sale stay. The TONGS slot leaves `Catalogue.Slots`, so the shop no longer lists it.
- **What the saves hold:** `owned`, `gifts`, `giving`/`owedOut`/`owedMoon` `.item`, `pendingGifts` and the store's
  `Kit.Store` row `jade_tongs` all key by id, so nothing owned changes. Only `equipped.TONGS` names the retired slot.
- **The migration hook:** `ProfileRules.Upgrades[1]` (format 1 to 2) with `Kit.Profile.Version` 2. The step lives in a
  new pure `ReplicatedStorage.DalbitProfile.ProfileUpgrades` and moves a retired slot's equip to its successor when the
  successor is empty, else drops it; the slot map is `Catalogue.Retired` (`{ TONGS = "CHOPSTICKS" }`), reached through
  R (`R.retired = catalogue.Retired` in `ProfileRules.new`), so `decode` calls `up(raw, R)`. The step is idempotent: an
  older server that writes `v` 1 back is upgraded again. `decode` runs inside the save's transform too, so the stored
  value is migrated at the first save. Owner: DalbitProfile (builder sky-car); the test is in `tests/profile.luau` (a
  v1 profile with `equipped.TONGS` and none, and with both slots equipped; owned ids unchanged), and the existing
  upgrade test saves and restores the real step 1.
- **Other readers:** `profile.luau:414` equips the TONGS slot (moves to CHOPSTICKS); `CatalogueMeshes`' tongs entries
  (builder meshes, item 38); `Kit.Store.Items.jade_tongs.Description` (the Roblox product's own name and description are
  the user's, in `USER_REQUIRED_ACTIONS.md`); `context/DistrictPlan.luau`'s TONGS shelf (generated by
  `context/district_plan.py`, a context constructor input: open 4).

## 8. The split

| Owner | Files |
|---|---|
| quality | Hand (UTENSIL, utensilFor), HandRules (lift, check's `scissorsOut`, holdsFood, SpoonItems), HandIntent (the press table's HandIntent rows), HandClient (the Tool out at the press, the held press on a pending Equip), EatHeldModel (gripSeat, letGoSeat, loadModel, unload), HeldUtensil, EatNames, EatHand (the scissors path), HandServer (Cut's check), ToolServer (the SeatPart wiring), Setting and SettingSpots (the rest, the set's Tongs, the flair forward), Eat, EatWorld (clip rows), Food.server (the flair hook) |
| food | ToolNames, ToolRules, SeatToolRules (new) and its test, ToolActs (seat, flair, adopt into, unload instead of destroy), ToolWorld (makeSeat, dressSeat, takeSeat), ToolIntent, Hotbar and its modules (the two seat slots first, their tone, the ring), SettingModels, SettingRecipes, Kit (section 1 and 5's values), Catalogue (item 36, ToolFinish, Retired), `Workspace.README` section 31 |
| sky-car | ProfileRules (`R.retired`, `up(raw, R)`), ProfileUpgrades (new), ProfileFlair and Profile.server (TONGS slot), their tests |
| meshes | the two tool meshes and the chopsticks finishes; CatalogueMeshes' tongs entries |

## 9. Open questions (for builder food)

1. SCISSORS out, a click on food that is not a cuttable strip: the table loads it (swapping to CHOPSTICKS). The brief
   names only "chopsticks out, or no tool out"; the other reading is a soft tick.
2. Rice: a whole bowl on chopsticks reads oddly. Proposed: rice loads one Morsel off the bowl, the bowl stays (a lift
   change in HandRules); the other reading keeps today's whole-bowl lift.
3. The staff TONGS (WorkGear, DalbitWork) read `Kit.Food.Hand.Tools.Tongs` and dress with `jade_tongs`
   (`WorkGearPlan.FLAIR`); once `jade_tongs` builds chopsticks, staff would hold chopsticks scaled as tongs. Proposed:
   the size row moves to the work gear's own config and `WorkGearPlan.FLAIR` drops its entry (steel tongs for every
   server), by DalbitWork's owner.
4. The ground district's TONGS shelf (`district_plan.py`): which slot replaces it, and its owner's MOONLIGHT turn.
5. Renaming the ids instead (`chopsticks_copper` and so on) would need the step to rewrite `owned`, `gifts`, `giving`,
   `owedOut`, `owedMoon`, `pendingGifts` and `equipped`, re-key `Kit.Store`'s product, and change the store tests;
   section 7 keeps the ids to avoid that.
6. Seat Tools at a grill-less seat (a tablet place, a bar): the contract gives both at every table seat; SCISSORS only
   where the table has a grill is the other reading.
7. The place's own chopsticks on the table while the CHOPSTICKS Tool is out: left as decor here; hiding them would be
   Setting's `Kit.Food.Detail.Attr.Held` (today).
