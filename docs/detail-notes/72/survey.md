# Brief 72 survey: the table's food, drinks and tableware (read-only, facts only)

Worktree: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/035226ac-9951-41ff-8e5d-66e8e6db5ace/scratchpad/meshes/wt` (git main at 98090e35a).
Extends `docs/detail-notes/72/table-meshes-plan.md`. No Luau was run: every part count and size box below is a hand count
or hand calculation from the constructor loops and the Kit values, marked "hand" where it is arithmetic and not a quoted
number. "Kit" is `studio/build/Kit.luau`; line numbers are that file's.

Path shorthand used below:
- `FD/` = `studio/services/ReplicatedStorage/DalbitFood/`
- `FS/` = `studio/services/ServerScriptService/DalbitFood/`
- `DP/` = `studio/services/ReplicatedStorage/DalbitProfile/`
- Detail constants: `Kit.Detail` (PLATE_R 0.55, PLATE_T 0.08 at Kit:2284-2285; BANCHAN_R 0.4, BANCHAN_H 0.15 at :2291-2292;
  FOOT_H 0.06 :2296; SLICE_L/W/T 0.9/0.5/0.06, CUT_L/W 1/0.7 :2306-2310; BOTTLE_R 0.2, BOTTLE_H 0.65, NECK_H 0.3 :2340-2343;
  TUMBLER_R 0.2, TUMBLER_H 0.35 :2377-2378; SHOT_R 0.08, SHOT_H 0.15 :4190-4191; DOLSOT_R 0.32, DOLSOT_H 0.3 :4195-4196;
  BASKET_R 0.35 :4153; COPLANAR_SET = 2 * COPLANAR_TOL = 2 * JOINT_TOL = 2 * SEAM_W/10 = 0.02 at :3062, :3082, :3087, SEAM_W 0.1 :2241).

---------------------------------------------------------------------------------------------------------------------
## 1. Item table

### 1.0 How a model is built and addressed today (applies to every row)

- `FoodModels` is only a facade. Its re-exports are `FD/FoodModels.luau:115-139`; every constructor that builds at a plate pose
  is wrapped by `framed` (`:98-106`) which calls `BuildingFrame.setModel` after the build; `slab`, `tone`, `fatTone`, `recolour`,
  `setLevel`, `setFill`, `plateSize`, `platePieceAt`, `plateTop`, `wellTop`, `scrapFloor`, `mushroomAt`, `mushroomPlateSize`,
  `note`, `setNote` are not framed.
- A constructor builds a `Model` (`FoodModelKit.newModel`, `FD/FoodModelKit.luau:102-109`) with attributes `PivotYaw` and
  `PivotPlan`; `seal` (`:117-127`) sets `WorldPivot` (the foot at plan x,y,z turned by yaw) and converts each `FullCF` into `RelCF`.
  Models have **no PrimaryPart** (no constructor sets one); `FoodTray.newTray` sets PrimaryPart = the part named Board
  (`FS/FoodTray.luau:182-193`) and `EatHeldModel` picks PrimaryPart = the largest-volume part that is not named Liquid or Foam
  (`FS/EatHeldModel.luau:91-101`). Models carry no Attachments (grep over the nine model modules: none); spots are separate
  Configurations (`FD/Spots.luau:1-8`), the plate's and scrap dish's landing heights are `FoodModels.wellTop()` (= FootH + WellT +
  StepH = 0.02 + 0.03 + 0.006 = 0.056, `FD/FoodDishes.luau:469-472`) and `FoodModels.scrapFloor()` (= FootH + FloorT = 0.04,
  `FD/FoodSides.luau:115-118`) and `Spots.raise` (`FD/Spots.luau:156`).
- Every part is decor, anchored, no collision/touch/shadow (`FoodModelKit.PROP`, `:86`).
- Part-name constants: `FoodModelKit.PART` (`:60-68`: Liquid, Foam, FoamCrown, Piece, ScreenRow, Screen, Tones); attribute names
  `FoodModelKit.ATTR` (`:70-83`: PivotYaw, PivotPlan, FullCF, RelCF, FullH, Keep, T0, Level, BaseR, Rise, Period, Phase); model
  names `FoodSides.NAME` (`FD/FoodSides.luau:40-50`).
- Finishes come from `Kit.Food.Models.Finish` (Kit:14497-14523, plus additions :16370-16380, :16553-16610) and are resolved by
  `FoodModelKit.with/fin` (`:278-305`): a Palette entry `{material, colour, Transparency?, Reflectance?}` or a blend.
- Building blocks are chord-block rings (`ring`, `:225-257`), stacked discs, boxes. A round form is built as `WallN`/`RimN`/`LipN`
  chord blocks, so part counts are dominated by rings.
- Near/far: each client builds an entry with the recipe's `full` within `Kit.Food.Detail.Radius` = 50 studs of the player on the
  player's floor (Hysteresis 10, scan every `Kit.Food.Table.Tick`), else the recipe's `simple` (one plain part; Kit:15692-15745,
  `D.Simple` :15735-15744, additions :16507-16510, :16607; `FD/TableDetail.luau:113-144`,
  `FD/TableDetailClient.client.luau:1-14`). Held copies on the server always use `full`.

### 1.1 Meat and stone plates (Kit.Food.Models Cuts/StonePlate: Kit:14438-14469, :14597-14605)

| Constructor | Used by (menu items / recipe) | Parts (hand) | Size box (x along, y up, z across), studs | Named parts / attributes read or written | Stage driver |
|---|---|---|---|---|---|
| `FoodMeat.meat(.., "thin")` (`FD/FoodMeat.luau:115-361`) | recipes `MeatPlate` (a plate's 4 pieces), `Piece` (a grill piece taken to a plate, cooked as taken), and the near meat built on every grill slab (`FoodRecipes.onSlab`, `FD/FoodRecipes.luau:147-161`). Items: Chadolbaegi, Bulgogi, BeefTongue, WagyuFlight (`GrillClass` Thin, `Kit.Food.Table.GrillClass` Kit:14944); also every grill SIDE on the grill (Kimchi, Garlic, Mushroom classes take the thin cut's slab and model: Kit:15617-15620) | 32 = 4 segments x 3 layers (BottomCrust, Lean, TopCrust) 12 + 14 flecks (12 top, 2 bottom) + 6 sear marks (3 positions x 2 sides). +8 if `opts.glaze` (no non-test caller passes glaze: grep `glaze *=` outside FoodMeat/FoodTone) | L 0.675 x W 0.375 x T 0.036 (hand: `L = SLICE_L*PieceScale 0.75`, `W = SLICE_W*0.75`, `T = 2*SideT 0.014 + Bands 0.008`; wave Amp 0.006 adds up to 0.012; ends curl 6 deg) (`D.SlabT[thin]`, Kit:15725-15731) | Part names BottomCrust, Lean, TopCrust, Fleck, Sear (GlazeTop/GlazeBottom). Every side-marked part carries `FoodSide` (1 = the Grill side down when placed, 2 = other) and `FoodRole` ("tone","fat","sear","glaze") (`FoodMeat.luau:145-150`; names Kit:14420-14422). The interior `Lean`/`Fat` bands carry neither attribute (`:208-215`), so no recolour touches them. Model attrs PivotYaw/PivotPlan; recipes add `MeatClass` to the model (`FoodRecipes.luau:158`) | cooking ramp (section 3): stages raw, browning, done, burnt, each side its own; no bite stage (a taken piece is a WHOLE item: 2 bites default, last bite deletes the entry, `FS/EatFood.luau:7-12`, :366-379) |
| `FoodMeat.meat(.., "thick")` | same recipes; Samgyeopsal, Moksal, Hangjeongsal, HanwooRibeye, HanwooGalbi, YangnyeomGalbi, MoonriseCut, HanwooOmakase (Set), MoonlightSet, PorkSet, SixHundredBoard (`MenuData.luau:176-257`; `GrillClass` Thick incl. Set) | 57 = 4 x 6 layers (BottomCrust, 4 bands lean/fat/lean/fat, TopCrust) 24 + 8 FatCap halves (Lower/Upper x 4) + 8 Seam + 11 flecks (9 top, 2 bottom) + 6 sear (3 x 2) | L 0.75 x W 0.3675 (lean 0.2875 + FatCap 0.08 on one long side) x T 0.18 (hand: `L = CUT_L*0.75`, `W = CUT_W*0.7*0.75`; `T = 2*0.03 + 0.035+0.03+0.035+0.02`); wave +0.012; curl 4 deg | as thin, plus names FatCapLower (bottom, fat), FatCapUpper (top, fat), Seam (top, fat) | as thin |
| (variants) | Class `Beef`/`Pork` is only a tone choice: `FoodMeat.meat` takes `opts.class` else `Cuts[cut].Class` (thin = Beef, thick = Pork; `Kit.Food.Table.CutKind`, `NpcCuts` Kit:14945-14946); lean bands use `V.Lean[class]` (Kit:14406-14409). Three used combos: thin/Beef, thick/Pork, thick/Beef (`MenuData.luau` `meat =`; MoonlightSet and SixHundredBoard name none, so thick -> Pork) | | | | |
| `FoodDishes.meatPlate` (`FD/FoodDishes.luau:71-111`) | recipe `MeatPlate` (every MeatThin/MeatThick/Set item: `FoodRules.LAY.MeatSet`, `FS/FoodRules.luau:483-489`), `Kit.Food.Table.PlatePieces` = 2*Cols = 4 raw pieces (Kit:15637) | 6 (Slab, Inset, LipLong x2, LipShort x2) + 4 child Models `Piece1..Piece4`, each a raw meat (`sear=false`, so 26 thin / 51 thick parts each) | thin plate L 1.59 x W 0.99; thick L 1.74 x W 0.975 (hand: `plateSize`: Cols*L + (Cols-1)*Gap 0.04 + 2*Margin 0.1; rows*W + ...); top of inset 0.10 (`plateTop` = T 0.07 + TopT 0.03), lip to 0.12, meat on top (+0.036 / +0.18) | Parts Slab, Inset, LipLong, LipShort in `Stone` finish; child Models named `Piece<i>` (= `PART.Piece..i`) so a client can trim by name; `FoodModels.platePieceAt(cutKind, n, i)` is the layout the far recipe also reads | `Pieces` attribute 4..0: `FoodRecipes.trimTo` destroys `Piece<left+1..count>` (`FoodRecipes.luau:164-175`, :333-339) |
| `FoodSides.mushroomPlate` (`FD/FoodSides.luau:170-186`) | recipe `MushroomPlate`: item Saesongi (`SideRecipe` Kit:16513; `FoodRules.LAY.Side` lays Pieces = Mushroom.Count) | 2 (Slab, Inset) + 6 slice Models | L 1.18 x W 0.504 (hand: `mushroomPlateSize`, `:153-159`) x top 0.10 + 0.033 | child Models `Piece1..Piece6` (`PART.Piece..i`) | `Pieces` 6..0 (`FoodRecipes.luau:413-431`) |
| `FoodSides.mushroom` (`:122-149`) | slice inside the plate; recipe `Side` (class Mushroom) laid off the plate; held `Side` | 8 (Flesh, Cap, Score x6) | L 0.30 x W 0.11 (cap 0.132) x T 0.03 (cap 0.033) (Kit:16438-16452) | Parts Flesh, Cap, Score; model name `Piece<i>` or `Side` | a grill side is a thin-cut slab on the grill; as a laid Side it is a WHOLE-style item (2 bites default) |

### 1.2 Plates and dishes (Kit: Plate :14588-14596, Banchan :14618-14630, Pieces :14631-14636, Pile :14637-14655, additions :16370-16611)

| Constructor | Used by | Parts (hand) | Size box | Named parts / attributes | Stage driver |
|---|---|---|---|---|---|
| `FoodDishes.plate` (`FD/FoodDishes.luau:33-44`) | recipe `Plate` with no FoodItem (the diner's own place plate, `Setting.luau:812`); the base of every `plated` dish | 31 (Foot, Well, WellStep, Rim x14 chords, Bead x14 chords) | outer diameter 1.10 (R 0.55), H 0.08 (hand: Foot 0.02 + Well 0.03 + Rim 0.018 + Bead 0.012); footprint radius `R + BeadT` = 0.572 (`FoodModels.footprint`, `:164-165`); flair base 1.144 x 0.08 (Kit:11463) | names Foot, Well, WellStep, Rim, Bead; returns `.well` and `.z`; `wellTop()` 0.056 is the landing height of food set on it (`Spots.raise`) | none for the bare plate (`R.Plate.update` ignores Level when no FoodItem, `FoodRecipes.luau:224-233`) |
| `FoodSides.plated` (`:266-294`) = plate + `FoodDishes.pile` on the well, kind by `Kit.Food.Models.Plated[item]` (Kit:16487-16509) | recipe `Plate` with a FoodItem: MidnightNaengmyeon (noodle), Japchae (noodle), KimchiFriedRice (cube), HaemulPajeon (round), SteamedRice (cube), StageCornDogs (cube); desserts BlackSesameMoon (round), CloudlineBingsu (cube), Hotteok (round), BlackoutChocolate (round), PineCloudTeaSet (round); any other item -> `Plated.Default` (cube, Oak tone). `LAY.Plate` lays class Plate and Dessert items as `Plate` with Level = full (`FS/FoodRules.luau:495-499`) | 31 + 2 (Juice, Smear) + pieces: cube 21 -> 54; round 11 x 2 = 22 -> 55; noodle 22 x 2 = 44 -> 77 | plate Ø1.10 x 0.08 + pile (piece heights `V.Pieces[kind].H`: cube 0.07, round 0.03, noodle 0.03; the pile stands on the well top 0.056) | Parts named `Food`, `FoodCore` (round/garlic), `FoodHead`, `FoodRib`, `FoodCurl`, `FoodSeed`, `Juice`, `Smear`; each food part carries `Keep` k (1 mound, 2 layer + Juice, 3 last bits + Smear) and `T0` (`FoodModelKit.keep`, `:308-312`); model attr `Level` | `Level` + `DishLeft` (shared dish, `Portions.Dish.Plate` = 6, Kit:15232-15235); section 2 |
| `FoodDishes.banchan` (`:388-405`) | recipe `Banchan`, 4 foods by `Kit.Finish.Banchan[Food]` (Kit:222): Kimchi -> `leaf`, Greens -> `heap` (spinach), Ceramic -> `sprout` (bean sprouts), Bark -> `cube` (radish/potato) (`V.Banchan.Kind`, Kit:14625-14629). Setting lays `Kit.Food.Setting.Banchan` = 6 dishes, food index `(i-1) % 4 + 1` (`Setting.luau:755-764`); `BanchanPer` 2 per delivered Banchan item (Kit:14953) | bowl 30 (Foot, Floor, Wall x14, Lip x14) + 2 (Juice, Smear) + pieces: leaf 14 x 3 = 42 -> 74; heap 8 x 5 = 40 -> 72; sprout 14 x 3 = 42 -> 74; cube 21 -> 53 | outer Ø0.84 (lip ring r = R + Lip.T - WallT = 0.42), H 0.15; floor top 0.06; inner r 0.365 | as plated: `Keep`/`T0` on food parts, `Level` on model | `Level` + `DishLeft` (`Portions.Dish.Banchan` = 6) |
| `FoodSides.garlicDish` (`:84-102`) | recipe `GarlicDish`: item Maneul (`SideRecipe`, `FS/FoodRules.luau:514-525`) | bowl 30 + 2 + 28 slices x 2 (Food, FoodCore) = 88 | as banchan | as banchan | `Level` + `DishLeft` (`FoodKind` Side -> `Portions.Dish.Side` = 6) |
| `FoodSides.scrapDish` (`:106-112`) | recipe `ScrapDish`, steel bowl, empty; burnt pieces and stems go in it; `.floor` | 30 (same bowl, `ScrapDish.WallN` 14) | Ø0.67 (R 0.32, lip +0.015), H 0.105 (Kit:16405-16414) | `.floor` = FootH + FloorT = 0.04 (`scrapFloor`) | none; `R[ScrapDish].update` accepts Level and ignores it (`FoodRecipes.luau:395-397`); contents are its own entries |
| `FoodSides.lettuceLeaf` flat (`:191-262`) | recipe `Leaf` (from the basket) | 8 (Food main, 6 lobe boxes (Lobes 3 x 2 sides), FoodRib) | 0.34 + stem 0.06 long x 0.28 wide x ~0.026 (Kit:16455-16472) | parts named Food, FoodRib | held `Leaf`: WHOLE-style, bites default 2 |
| `FoodSides.lettuceLeaf{wrap=true}` | recipe `Wrap` (the hand's laid wrap) | 8 (6 blades round the axis, FoodFill coin, FoodRib) | 0.20 long x Ø0.11 + rib (hand: `Wrap = { L 0.2, R 0.055, Sides 6 }`) | FoodFill is the meat at the open end | `Eat.Bites.Wrap` = 3 (Kit:15154) |
| `FoodSides.morsel` / `FoodSides.side` (`:299-331`) | recipes `Morsel`, `Side`: one pile piece of a dish (`FoodDishes.piece`, `FD/FoodDishes.luau:430-465`) laid off a banchan or plated dish or a stew's spoonful; `Side` by grill class (mushroom slice, garlic slice, else morsel) | one piece's own parts (leaf 3, heap 5, sprout 3, cube 1, garlic/round 2, noodle 2); stews' spoonful = cube pieces in `Kit.Finish.Stew` | piece sizes: `V.Pieces` (leaf L 0.2 W 0.12 T 0.014; sprout L 0.26 R 0.011; heap R 0.055; cube S 0.07; garlic R 0.03 T 0.01; round R 0.06 T 0.025; noodle L 0.3 R 0.008) | model named `Morsel`/`Side`; fitted to `Kit.Food.Eat.Morsel` (L 0.16, W 0.1, H 0.06) when carried (`EatHeldModel.luau:8-13`) | bites: `Eat.Bites.Default` = 2, shown by scaling the held copy (section 2.4) |

Shared shapes (one mesh family each, different colour):
- All four banchan dishes and the garlic dish share one bowl (`FoodDishes.bowl`, `:378-384`, 30 parts) and one pile builder with three
  `Keep` bands; the scrap dish is the same bowl in steel at 0.8 scale.
- The `plated` dishes share one plate and one pile builder; they differ only in `Plated[item]` food finish and piece kind
  (cube, round, noodle). Hand-counted distinct pile kinds on plates: 3; on banchan: 4 (+ garlic).
- Thin and thick meat are two shapes shared by 3 tone combos; the meat plate is one stone slab shape (two sizes).
- `Stew` plated looks (DoenjangJjigae, KimchiJjigae, GyeranJjim) exist only as spoonful morsels; all three lay the same `StewPot` model.

### 1.3 The pot (Kit.Food.Models.Pot :14470-14496, Finish :14497-14523, Bubble :14524-14533)

| Constructor | Used by | Parts (hand) | Size box | Named parts / attributes | Stage driver |
|---|---|---|---|---|---|
| `FoodPot.stewPot` (`FD/FoodPot.luau:25-160`) | recipe `StewPot`: items DoenjangJjigae, KimchiJjigae, GyeranJjim (all class Stew, `LAY.Stew` Level = full, `FS/FoodRules.luau:490-494`); no per-item variants | 97 = Foot, BellyLower, Belly 3 + Neck x14 + Lip x14 + StewFill + Ear x2 + StewOil + Stew + StewSheen + OilSpot x9 + Tofu 4 cubes x 2 + Zucchini 4 x 2 coins + Scallion 6 x 2 + StewPork x3 + Kimchi 3 x 2 + Bubble x14 (plus a `Props.steam` emitter on the `Stew` part) | R 0.32, H 0.30; neck outer radius 0.307; ears out to 0.39 on one axis (footprint `R*WallR + EarW - WallT/2`, `FoodModels.footprint` :161-163) -> 0.78 x 0.614 x 0.30; stew surface at H - 2*FOOT_H = 0.18; inner radius 0.272 | `Stew` (surface, the part steam attaches to: `return .surface`), 14 `Bubble` balls each tagged `FoodStewBubble` (`V.Bubble.Tag`, Kit:14525) with attributes BaseR, Rise, Period, Phase (`FoodPot.luau:143-156`). **No script in studio reads the tag or those attributes** (`grep -rn Bubble studio` excluding tests finds only `Kit.Finish.Bubble` Kit:14506, `V.Bubble` :14524, the sound key `StewBubble` Kit:15547/:15572, FoodPot/FoodModelKit, and unrelated hits: chat bubbles in `studio/npc`, a `DalbitWork/WorkPropsCues.luau:124` emitter; so no aliased use; the 2026-11-01 external review pass 02 `docs/reviews/2026-11-01-external-review/passes/02-food-client.md:687-689` records the same). The bubbles are therefore static balls today, with the steam emitter `Props.steam(surf)` (Kit.Motion.SteamTag, driven by the client motion script) | spoonfuls: `Kit.Food.Stew.Spoonfuls` = 8 (Kit:14330-14335), `Portions.Dish.Stew` = Spoonfuls. The server writes the entry `Level` (`EatFood.spoonOff`, `FS/EatFood.luau:273`) but the pot shows none: `R.StewPot.update = noLevel` returns true for Level and changes nothing (`FoodRecipes.luau:342-354`) |

### 1.4 Drinks vessels (Kit.Food.Models Shot :14566, BeerGlass :14575, Soju :14534, Bead :14554, then WaterBottle :16388, BrownBottle :16555, Spill :16596)

| Constructor | Used by | Parts (hand) | Size box | Named parts / attributes | Stage driver |
|---|---|---|---|---|---|
| `FoodDrinks.sojuGlass` (`FD/FoodDrinks.luau:59-72`) | recipe `SojuGlass`: the diner's place glass (`Setting.luau:818`, Fill 0 at laying) and the default glass of every drink (`T.DrinkLay.Default`, Kit:16610-16613), i.e. all drink items except Beer; also the water cup (key `WaterCup`, Kit:16187-16189 and `PourRules.sipsKey`) | 14 (Body, Base, Foot, Lip x10, Liquid) | Ø0.176 (foot r = R*1.1 = 0.088) x H 0.15; liquid r 0.068, bottom 0.035, full height 0.0978 (hand: `(H - BaseT)*Fill 0.85`) | `Liquid` (attrs `RelCF`, `FullH`; Size.X is the height axis since it is a `Kit.cylinder`, X up) | `Fill` 0..1; sips `Eat.Sips.SojuGlass` = 1 (Kit:15158); `WaterCup` = 2; pour fills continuously (section 2.3) |
| `FoodDrinks.beerGlass` (`:80-122`) | recipe `BeerGlass`: item Beer (`DrinkLay.Beer`), and a Somaek (opts.drink / FoodItem, a paler `Somaek` finish, `FoodRecipes.luau:287-297`); also the default card glass (`Card.Recipes.Drink`, Kit:16634) | 30 (3 tiers: 2 discs + 1 ring x12, Base, Lip x12, Liquid, Foam, FoamCrown) | Ø0.356 x H 0.5075 (R 0.17, lip +0.008); beer r 0.135, full beer height 0.288, Foam 0.07, FoamCrown 0.02 r 0.108 (hand) | `Liquid` (`FullH` overwritten to `h - HeadH`, `:118`); riders `Foam`, `FoamCrown` carry `RelCF` and move with the level (`FoodModelKit.rides`, :332-335) | `Fill`; sips `Eat.Sips.BeerGlass` = 3 |
| `FoodDrinks.sojuBottle` (`:156-227`) | recipe `SojuBottle`: lay for every drink except Beer (a bottle per `GlassesPerBottle` 2 glasses, Kit:14954); card glyph `bottle` | 47 (Base, Body, Liquid 3 + Shoulder x10 + Neck x2 + Lip + Cap + CapRib x12 + Label 3 + LabelName x2 + 9 beads + 2 drips x 2) | Ø0.30 x H 0.95; liquid r 0.135, full height 0.456 (hand) | `Liquid`; condensation `Bead`/`Drip` parts (no attrs); `.beads`, `.liquid` returned | bottle `Fill` falls by shots: `Kit.Food.Eat.PourShots` = 7 (Kit:15159), `Kit.Food.Pour.BottleShots` (:15386) |
| `FoodDrinks.brownBottle` (`:234-295`) | recipe `BrownBottle`: Beer's bottle | 58 (Base, Body, Liquid 3 + Shoulder x10 + Neck x3 + Lip + Cap + Crimp x21 + Label 3 + LabelName x2 + NeckFoil + 13 beads) | Ø0.328 x H 1.026; liquid r 0.145, full 0.496 (hand) | as soju bottle | `Fill`, 7 shots (`BottleShots.Default`) |
| `FoodDrinks.waterBottle` (`:326-360`) | recipe `WaterBottle` (every table; `Kit.Food.Pour.WaterBottle`) | 12 (Base, Body, Liquid, Shoulder x5, Neck, Cap, Band x2) | Ø0.348 x H 0.855; water (unseen) r 0.158, full 0.564 | `Liquid` | `Fill`, 8 cups (`BottleShots.WaterBottle`) |
| `FoodDrinks.spill` (`:301-320`) | recipe `Spill` (`Kit.Food.Pour.SpillRecipe`): a thin puddle where a pour went past full | 10 (6 Puddle discs stacked COPLANAR_SET apart + 4 Drop) | R 0.2 (drops out to 0.27), T 0.004 per disc | `Spill` finish (transparent, reflective) | none; wiped by a WipeSpill job; no far recipe |

### 1.5 Trays, tablet, stand, gift card (Kit.Food.Models Tray :14606, Tablet :14656, TabletNote :14673, GiftCard :14691, TabletStand :16474)

| Constructor | Used by | Parts (hand) | Size box | Named parts / attributes | Stage driver |
|---|---|---|---|---|---|
| `FoodDevices.tray` (`FD/FoodDevices.luau:28-100`) | server only: the service-car tray (`FS/FoodTray.luau:183`), the player cook's/server's carried board (`studio/services/ServerScriptService/DalbitWork/WorkGear.luau:261`, `WorkPropsParts.luau:308`) | 40 (Board 1 + Plank 3 + Grain 14 + 2 x [BorderLong, EdgeLong, BorderShort, EdgeShort, Handle + 2 x (CornerLong, CornerShort, CornerRivet)] = 2 x 11 = 22) | 2.8 x 1.8, board 0.07, top ~0.174 (hand) | part `Board` is the tray's base and the PrimaryPart `FoodTray` welds the loaded pieces to (`FoodNames.TRAY.Base`, `FS/FoodTray.luau:182-193`) | none |
| `FoodDevices.tablet` (`:107-156`) | server: one per grill/tablet place (`FS/FoodTablets.luau:157`) | 8 (TabletFoot, TabletLip, Tablet slab, TabletStrut, Screen, ScreenRow x3) | slab 0.62 x 0.42 x 0.022 leaning 62 deg on a foot 0.36 x 0.34 x 0.02; height 0.406 (hand: 0.035 + 0.42*sin 62 deg); faces local -y | `Tablet` (the slab; the MENU `ProximityPrompt` is parented to it, `FoodTablets.luau:167`); `Screen` (lit, `Glow` finish, Transparency 0.95, size 0.54 x 0.02 x 0.34, **Top face** is the lit face; TabletScreenClient finds it by name `PART.Screen` and adorns its own SurfaceGui, `TabletDraw.luau:120-126`, `FD/TabletScreenClient.client.luau:92`); `ScreenRow` x3 (Transparency 0.7, hidden by `setNote`, `FoodDevices.luau:213-234`); `ModelStreamingMode = Atomic` (`:110`); model attrs Screen, TableNumber, OrderLine, Key, Place, Class | screen content is data on the model, not a stage |
| `FoodDevices.tabletStand` (`:161-170`) | defined and re-exported; **no caller outside FoodModels/FoodDevices/Kit/tests** (grep) | 3 (StandFoot, StandPost, StandTop) | Ø0.4 foot, top plate 0.42 x 0.40, H 0.20 (hand) | `.z` = top | none |
| `FoodDevices.giftCard` (`:240-301`) | recipes `GiftCard` and `KitchenCard` | 4 (CardPanel, CardTrim x2 sides) + 2 SurfaceGuis with 2 TextLabels each (FROM / NAME) | W 0.34 x base 0.1 x H 0.17 | SurfaceGui `GiftFrom` (`Kit.Food.Models.GiftCard.GuiName`) on each panel's outer face | none |

### 1.6 Place-setting pieces (`FD/SettingModels.luau`, recipes `FD/SettingRecipes.luau:70-120`; sizes Kit.Food.Setting.Pieces :16307-16328)

| Constructor | Recipe | Parts (hand) | Size box (half-extent fn `SettingModels.half`, `:158-173`) | Named parts / attributes | Stage driver / flair |
|---|---|---|---|---|---|
| `utensils` (`:178-212`) | `Utensils` (per diner, `Setting.luau:817`) | 15: Rest + RestEnd x2; nested Model `Chopsticks` (2 sticks x [ChopstickGrip, ChopstickShank, ChopstickTip, ChopstickBand] = 8); nested Model `Spoon` (SpoonHandle, SpoonNeck, SpoonBowl x2) | 0.95 long x ~0.425 across x ~0.05 high (hand: `utensilWidth` 0.325 + 2*EndL 0.05; Rest H 0.03 + EndH 0.02); utensils tilt up over the rest | nested Models named `Chopsticks`, `Spoon` each with its own WorldPivot; `built.chopsticks` is the Model the Chopsticks flair replaces | Chopsticks flair (`SettingRecipes.luau:73-83`, `flairOver` :36-45) |
| `dish` (`:215-243`) | `Dish` (per diner, Seed) | 13 (DishWell x2, DishBridge, SesameOil, Salt x4, Ssamjang x2, Sesame x3) | 0.51 x 0.26 x ~0.07 | parts as listed | none |
| `tools` (`:287-311`) | `ToolRest` (table's centre, `Setting.luau:743`) | 35: Tray, TrayLip x4; nested Model `Tongs` (TongArm x2, TongHead x2, TongRidge x6, TongHinge = 11); nested Model `Scissors` (ScissorBlade/Tip/Shank x2 each, ScissorLoop ring of 6 chords x 2 = 12, ScissorPivot = 19) | 1.15 x 0.5 x 0.05 | nested Model `Tongs` is what the Tongs flair replaces (`flairOver(.., S.TableSlot, ..)`, `SettingRecipes.luau:98`); the hand lifts `ToolRest` as the scissors (`HandRules.lift`, `FD/HandRules.luau:242-243`) | Tongs flair |
| `basket` (`:314-356`) | `Basket` (Seed) | 39: BasketBase, BasketSlat x12, BasketRim x12, 9 leaves (Lettuce 6 + Perilla 3), Garlic x3, Chilli x2 | Ø0.71, H 0.18 plus leaves tilted 36 deg (up to ~0.3) | leaf parts named `Lettuce`/`Perilla`; the hand lifts a `Leaf` from the Basket recipe (`HandRules.luau:244-245`) | none |
| the empty setting's block props (not FoodModels) | see 1.6b | | | | |

#### 1.6b The Edit-time empty setting (block props; the "cutlery holders" and the rest of the place setting before anyone sits)

Built by `studio/build/Build/Props.luau` and `Dining.luau` into the Building's `TableSetting_<x>_<y>` chunks (`Kit.Food.Table.SettingPrefix`, Kit:14921; `Dining.SETTING = { spread = true }`,
`Dining.luau:73`, :738-740; `Props.tableSetting` `:981-998`). While a diner's place is laid the pieces owned by it are hidden and the live FoodModels/SettingModels pieces take over
(`Setting.hide/show`, `FS/SettingPieces.luau:1-18`; ownership by `Kit.Food.Table.PlaceReach` 1.45 / `PlaceToward` 0.6, Kit:14925-14935); `Kit.Food.Table.KeepVisible` (Kit:14924) names parts that always
stay (NumberBase, NumberStem, NumberPlate). Names are Kit.Detail keys (Kit:4142-4192).

| Constructor (Props.luau line) | What it is | Parts | Size box (Kit.Detail) | Notes |
|---|---|---|---|---|
| `Props.utensilBox` (:603-621) | the table's **cutlery holder** (a sujeo box): a walnut box with spoon handles and chopsticks standing in it, at the low end of a grill table | 3 (UtensilBox, Spoons, Chopsticks blocks) | L 0.7 x W 0.35 x H 0.35 + stainless blocks standing `UTENSIL_H / 2` = 0.3 above (UTENSIL_H 0.6, Kit:2331), so about 0.65 high | `Props.spreadSetting` end row (`:939-975`); only on spread tables |
| `Props.chopstickRest` (:505-507) | the per-place **chopstick holder**: a ceramic block the chopsticks lie across | 1 (ChopstickRest) | REST_L 0.3 x REST_W 0.12 x REST_H 0.06 | `Props.places` (:874-910); live equivalent is the `Rest` bar + `RestEnd` x2 of `SettingModels.utensils` (1.6) |
| `Props.chopsticks` (:237-239) | the per-place chopstick pair as one block | 1 | CHOPSTICK_L 1.2 x W 0.12 x T 0.05 | live: `Utensils` |
| `Props.spoon` (:496-503) | spoon: bowl disc + handle block | 2 (SpoonBowl, Spoon) | SPOON_L 0.9, BOWL_R 0.1, W 0.05, T 0.03 | |
| `Props.napkinBox` (:596-600) | napkin holder | 2 (NapkinBox, Napkin) | L 0.6 x W 0.4 x H 0.3 + tuft 0.15 | high-end row |
| `Props.plate` (:213-215) | place plate, one disc | 1 | PLATE_R 0.55 x 0.08 | live: `Plate` |
| `Props.riceBowl` (:510-512) | stainless rice bowl (`footed`: foot + body) | 2 | RICE_BOWL_R 0.3 x H 0.25 | no live equivalent in SettingModels |
| `Props.waterCup` (:515-517) | stainless water cup | 1 | CUP_R 0.18 x CUP_H 0.35 | no live equivalent (the live place glass is `SojuGlass`) |
| `Props.disc(.., "Shot", ..)` in `places`/`spreadSetting` | empty shot glass | 1 each | SHOT_R 0.08 x SHOT_H 0.15 | live: place glass `SojuGlass` |
| `Props.sauceTrio` (:541-551) | three ceramic sauce dishes with a sauce disc each | 6 | SAUCE_R 0.14 x SAUCE_H 0.08, pitch 0.38 | live equivalent is the two-well `DippingDish` |
| `Props.ssam` (:520-536) | walnut basket with 3 fanned leaves | 4 | BASKET_R 0.35 x H 0.15, leaves 0.55 x 0.35 x 0.03 | live: `Basket` (`SettingModels.basket`) |
| `Props.callButton` (:590-594) | black base + brass button | 2 | CALL_R 0.15 x 0.06 | |
| `Props.menuCard` (:624-639) | oak card in a slotted walnut base | 2 | 0.5 wide x 0.7 high x 0.03 | |
| `Props.tableNumber` (:641-662) | brass stand: base, stem, plate; `Dining.numberPlate` puts digits on its faces by SurfaceGui | 3 | base R 0.12, stem 0.35 high, plate 0.3 x 0.2 x 0.03 | named parts `NumberBase`, `NumberStem`, `NumberPlate` (KeepVisible) |
| `Dining.budVase` (`Dining.luau:545-551`) | 2-top bud vase | 4 (Vase, VaseNeck, Stem, Bloom) | `D.VASE_*` | |
| `Props.banchan`, `Props.tumbler`, `Props.bottle`, `Props.dolsot` (:232-250, :799-806) | other Edit-time props (one disc each; dolsot = trivet + pot + rim + `Stew` disc with `Props.steam`) | 1-4 | BANCHAN_R/H, TUMBLER, BOTTLE, DOLSOT | used in kitchens, bars and shelves as well as tables |

The brief names "cutlery holders" among the table's items (brief 72 item 1); in code the holders are `Props.utensilBox` and `Props.chopstickRest` (Edit-time) and the `Rest` pieces of
`SettingModels.utensils` (run-time, `SettingModels.luau:189-194`); the in-hand utensils are separate (next row).

In-hand utensils (not FoodModels constructors): `HeldUtensil.shape` (`FS/HeldUtensil.luau:1-60`) describes the chopsticks and tongs a held food rides on as a pair of plain sticks
(`Kit.Food.Eat.Chopsticks` L 0.75 x W 0.03, Gap 0.05, Kit:15195; part names `EatNames.PART.Chopstick`/`Tong`, `FS/EatNames.luau:91-92`) and the spoon as one handle (`PART.SpoonHandle`) with a
`SpoonBowl` disc sized from `Kit.Food.Setting.Pieces.Spoon`; `EatHeldModel` builds them. Parts carrying the utensil attribute (`Kit.Food.Tools.UtensilAttribute`) keep their size when
the food is trimmed or scaled (`FS/HeldSize.luau:1-40`).

### 1.7 Where each model is laid (what a delivery lays; for the "menu items using it" column)

- Class -> recipe (`FS/FoodRules.layPieces`, `:473-567`; `Kit.Food.Table.KitchenClass` Kit:14938-14939):
  MeatThin/MeatThick/Set -> `MeatPlate`, n plates per item; grill sides -> `SideRecipe` (`GarlicDish`/`MushroomPlate`); Banchan -> 2 per
  item (`Banchan`, Food cycles 1..4) or a refill (no new model); Plate and Dessert -> `Plate` + FoodItem (plated); Stew -> `StewPot`;
  Drink -> bottles + glasses by `Kit.Food.Table.DrinkLay` (`Beer` -> `BrownBottle` + `BeerGlass`; every other drink item ->
  `SojuBottle` + `SojuGlass`, Kit:16610-16613). ChampagneTower's coupes and tower are server parts built by DalbitBars, not by FoodModels
  (`studio/services/ServerScriptService/DalbitBars/BarModels.luau:1-40`: `BarModels.coupe`, `BarModels.tower`, tray with brass rim, `Coupe_1..`, Kit.Bars.Coupe/Tower;
  it only borrows `FoodModels.resolve` for finishes, `:30-32`; `Bars.server.luau:207`, :368 call `FoodModels.footprint`). LightstickSoda has
  no lightstick model anywhere in the services (grep: only `MenuData.luau:375` and `DalbitWork/WorkConfig.luau:491`); `Card.GlyphOnly` (Kit:16636-16637) lists the glyphs `coupe`
  and `lightstick` whose ordering cards show the glyph instead of a model, and the class-based `LAY.Drink` below still lays LightstickSoda as the soju bottle and glass.
- Liquid colour is chosen by model, not by item: glasses have two liquid finishes (`SojuLiquid`; `Beer`/`Somaek` for the beer glass only,
  `FoodRecipes.luau:287-297`) and the bottles hold `SojuLiquid`/`Beer`/`Water`. `DrinkLay` names only `Beer`, so every other Drink-class
  item (Soju, GrapefruitSoju, YujaSoju, Somaek, Makgeolli, BarleyTea, Eclipse, FullMoon, Halo, Moonwater, UmbraOldFashioned,
  OxbloodNegroni, WalnutSmoke, Gramophone, BlueHour, LightstickSoda: `MenuData.luau:268-366`) lays the soju bottle and shot glass
  (`FS/FoodRules.luau:502-510`). A beer glass holds somaek only by a pour of soju into a glass holding Beer (`Kit.Food.Pour.SomaekFrom/Into/Item`, Kit:15396-15398).
- Ordering cards and the hotbar draw the same recipes: `MenuCardModel.of` (`FD/MenuCardModel.luau:29-55`) picks a recipe per item by
  `Card.GlyphRecipes`/`Card.Recipes` (Kit:16634-16635), `MenuCardFood` builds its `full` at the origin (`FD/MenuCardFood.luau:1-40`);
  `HotbarModel` copies a Tool's held copy into a ViewportFrame and follows its changes (`FD/HotbarModel.luau:1-30`).

### 1.8 Stage counts that brief 72 items 9 to 11 imply (arithmetic only: the brief's "one per bite step plus finished")

| Item | Source of the count | Stages |
|---|---|---|
| Default food (piece, side, morsel, spoonful, leaf) | `Eat.Bites.Default` = 2 (Kit:15154) | full, 1 bite, finished = 3 |
| Wrap | `Eat.Bites.Wrap` = 3 | 4 |
| Rice | `Eat.Bites.Rice` = 5 | 6 (but no model carries FoodKind "Rice": `EatNames.KIND.Rice` exists (`FS/EatNames.luau:43`) and `HandRules.lift` handles it (`FD/HandRules.luau:252-253`), while `FoodRules.layPieces` lays SteamedRice as FoodKind "Plate" (`FS/FoodRules.luau:495-499`)) |
| Shared dish (banchan, garlic dish, plated plate) | `Portions.Dish` Banchan/Plate/Side = 6 (Kit:15232-15235) | 7 |
| Stew pot | `Portions.Dish.Stew` = `Kit.Food.Stew.Spoonfuls` = 8 | 9 (client shows none today) |
| Soju shot glass | `Eat.Sips.SojuGlass` = 1 | 2 fill states (1, 0) + continuous pour |
| Beer glass | `Eat.Sips.BeerGlass` = 3 | 4 fill states (1, 2/3, 1/3, 0) + continuous pour |
| Water cup | `Eat.Sips.WaterCup` = 2 (cup is the SojuGlass model) | 3 |
| Tower coupe | `Eat.Sips.ChampagneTower` = 3 (server parts in DalbitBars, not FoodModels) | n/a |
| Meat plate | `Pieces` 4 = `Kit.Food.Table.PlatePieces` (Kit:15637), a piece leaves per grill place (child Model destroyed) | 5 piece-count states (4, 3, 2, 1, 0) |
| Mushroom plate | `Pieces` 6 = `Kit.Food.Models.Mushroom.Count` | 7 piece-count states |
| Grill piece on the grill / taken piece | cooking stage per side (section 3), not bites; a taken piece is eaten in 2 bites (Default) and then deleted | 4 stages per side x 2 sides |
| Bottles | 7 shots soju/brown, 8 water | 8 / 9 fill values (pour by shot: `Interact.pour`, `FD/Interact.luau:238-243`) |

---------------------------------------------------------------------------------------------------------------------
## 2. The stage contract today

### 2.1 Which attributes and functions decide what is visible

- **Entry attributes** (a table entry is a Configuration named by id under `Workspace.DalbitFood/Tables/<key>` or `Settings/<key>`,
  `FD/TableItems.luau:1-9`, with the names `Kit.Food.Detail.Attr`, Kit:15702-15720): `Recipe`, `Pivot`, `Seed`, `Held`, `Food`
  (banchan index), `FlairId`, `Cut`, `Class`, `Level` (= `Eat.LevelAttribute` "Level"), `Fill` ("Fill"), `FoodKind`, `FoodItem`, `MeatClass`,
  `Pieces` (`Kit.Food.Table.PiecesAttribute` "Pieces", Kit:14996), `DishLeft` (`Eat.Portions.LeftAttribute`, Kit:15232-15236), `GiftFrom`,
  `GiftName`.
- **Dishes: `FoodDishes.setLevel(model, stage, step?)`** (`FD/FoodDishes.luau:342-373`):
  - `stage` is one of `Kit.Food.Models.Levels` = `{ "full", "half", "little", "empty" }` (Kit:14398); the model attribute `Level` is set.
  - A part is part of "band k" when it has the attribute `Keep` = k (and `T0`, its own transparency, `FoodModelKit.keep` `:308-312`).
    Bands: k=1 the heaped top pieces ("Mound"), k=2 the half layer plus the lining disc `Juice`, k=3 the last bits plus the `Smear`
    (`FoodDishes.pile`, `:267-325`; counts `Kit.Food.Models.Pile.Counts`, Kit:14637-14655, :16419, :16422, :16435).
  - A band is shown while the stage's index <= k. So full = bands 1+2+3, half = 2+3, little = 3, empty = none. The bowl or plate
    itself (no `Keep`) always shows.
  - `step` (a number from the stage's index to the next one) hides `round((step - k) * n)` parts of band k, tallest first, ties by X
    then Z (`goesFirst`, `:329-337`), by setting `Transparency = 1` (shown = `T0`). No geometry is swapped; nothing is destroyed.
- **Shared-dish portions** (`FS/EatFood.luau:293-322`, `FD/FoodActRules.luau:254-310`): a dish gives `Portions.Dish[FoodKind]` morsels
  (Banchan 6, Plate 6, Side 6, Stew 8). `FoodActRules.portionShown(levels, portions, left)` returns the Level and the share left
  (written as `DishLeft`); the client's `stepAt` turns Level + DishLeft back into `step = 1 + (1 - share) * (#levels - 1)` when the
  share agrees with the Level (`FD/FoodActRules.luau:293-301`). For 6 portions (hand; the thirds sit on floating-point edges):

  | portions left | Level | step | what hides |
  |---|---|---|---|
  | 6 | full | 1.0 | nothing |
  | 5 | full | 1.5 | half of band 1 (tallest first) |
  | 4 | half | 2.0 | band 1 |
  | 3 | half | 2.5 | band 1 + half of band 2 |
  | 2 | little | 3.0 | bands 1+2 |
  | 1 | little | 3.5 | bands 1+2 + half of band 3 |
  | 0 | empty | - | all |

  A stew writes Level from `Stew.fill` (`EatFood.luau:273`); the pot client ignores it (section 1.3).
- **Meat plates and mushroom plates**: attribute `Pieces` counts raw pieces left; `FoodRecipes.trimTo` destroys child Models
  `Piece<n>` from the highest index (`FD/FoodRecipes.luau:164-175`; `EatFood.takePiece` writes it, `FS/EatFood.luau:279-291`).
- **Glasses and bottles: `FoodDrinks.setFill(model, fraction)`** (`FD/FoodDrinks.luau:37-55`): finds the **direct child** named `Liquid`
  (`FindFirstChild`, not recursive) that has `RelCF` (its full CFrame relative to the model pivot) and `FullH` (its full height, along
  Size.X because it is a `Kit.cylinder`); sets `Size.X = max(FullH * fraction, COPLANAR_SET 0.02)`, `CFrame = pivot*RelCF*CFrame.new(-(FullH - h)/2,0,0)`,
  `Transparency = 1 if fraction <= 0 else 0`; every other **direct-child BasePart** carrying a `RelCF` (the beer's `Foam`, `FoamCrown`)
  is moved down by `FullH - h` and hidden at fraction <= 0. No other part reacts (condensation beads, lip, foot do not change).
  The beer glass overwrites `FullH` to `h - HeadH` (`:118`) so the head rides the top.
- **Meat tint: `FoodMeat.recolour(meat, side, stage, fraction)`** (`FD/FoodMeat.luau:96-107`) sets `Color`, `Material`, `Transparency` of every part
  in `meat[side][role]` (role tables `tone`, `fat`, `sear`, `glaze`, filled by `mark`, `:145-150`).
- Models built with `FoodModels.meat` start recoloured to raw on both sides (`:356-358`).

### 2.2 Where they are called

| Function / attribute | Writers | Readers |
|---|---|---|
| `Level` on an entry | `EatWorld.setLevel` -> `TableItems.set` (`FS/EatWorld.luau:115-117`) from `EatFood` (`:273`, `:316`, `:398`: stew spoon, portion taken, rice bowl's eaten share); initial laying `FS/FoodRules.luau:492-533`; `Setting.luau:755-765` (banchan laid at Level full); the free banchan refill sets every banchan entry's Level back to full (`FS/FoodLay.luau:158-165`, `TableItems.set(entry, { [A.Level] = MODELS.Levels[1] })`; it does not reset `DishLeft`) | each client's `TableDetailClient`: `entry.AttributeChanged` (`FD/TableDetailClient.client.luau:188`) -> recipe `update(model, attrs, name)` (`:158-174`); `FoodRecipes.showLevel` -> `FoodModels.setLevel(model, level, stepAt(Levels, level, DishLeft))` (`FD/FoodRecipes.luau:178-185`) |
| `DishLeft` | `EatFood.takePortion` via `world.setAttrs` (`FS/EatFood.luau:293-322`) | same recipes (Plate with FoodItem, Banchan, GarlicDish) through `showLevel` |
| `Fill` on an entry | `EatHeldModel.world.setFill` (`FS/EatHeldModel.luau:138-162`; also writes the holder's `Hand.ATTR.Fill`), called by `EatDrinks` sips (`:306`), pours (`:372-387`), swig/douse/water (`:551`, `:590`, `:638`, `:688`), `ToolDrop` (`FS/ToolDrop.luau:255-261`); the place glass starts at Fill 0 (`Setting.luau:818-821`) | recipes `SojuGlass`, `BeerGlass`, `SojuBottle`, `BrownBottle`, `WaterBottle` `update = fills` -> `FoodModels.setFill(model, attrs.Fill or 1)` (`FoodRecipes.luau:256-262`) |
| `Pieces` | `EatFood.takePiece`; the grill (`FoodGrill`, place takes a piece off a plate) | recipes MeatPlate, MushroomPlate `update` -> `trimTo` |
| any other attribute (Seed, Food, Class, FlairId, EntryBitesLeft, ...) | various | recipes without an `update`, or an `update` that returns false, **rebuild the whole model** (`TableDetailClient.client.luau:158-174` then `later(rec)` :138-149); `Held` rebuilds to nothing |
| Held copies (a glass, bottle or dish in a hand or a Tool) | the **server** builds the copy from the recipe's `full` and mutates the replicated Model: `FoodModels.setFill(copy, f)` (`EatHeldModel.luau:159`, weld handling :140-162), `FoodModels.setLevel(copy, level)` (`:692-697`), bites by `trimHeld` which resizes/moves the copy's parts about its grip (`:655-679`, `FS/HeldSize.luau:1-40`) | every client sees the replicated Model; `FoodRecipes` do not run for it |
| Per-bite state on the diner | `Hand.ATTR.BitesLeft` on the holder (`world.setBitesLeft`, `EatHeldModel.luau:646-650`), `SipAt` on the eater (`EatWorld.luau:131-133`), `ToolBitesLeft/ToolBitesTotal/ToolFill/ToolEmpty` on a carried Tool (`Kit.Food.Tools.ToolAttr`, Kit:16122-16130), `EntryBitesLeft` on a laid half-eaten entry (`world.keepBites`, `EatHeldModel.luau:681-690`) | HUD/hotbar ring; `FoodMeals` counts a bite or sip by `SipAt` changing (`FS/FoodMeals.luau:618-621`) |

### 2.3 Sips and pours (drinks)

- Sip: `Interact.sip(fill, sips)` = `max(0, round(fill*sips) - 1)/sips` (`FD/Interact.luau:230-236`); `sips` = `Eat.Sips[key]` by the glass's recipe,
  or `WaterCup` while the glass holds water (`PourRules.sipsKey`, `FS/PourRules.luau:211-216`). Beer glass 1 -> 2/3 -> 1/3 -> 0.
- Pour: a held pour raises the glass `Fill` every `Kit.Food.Pour.Tick` = 0.1 s over `FillTime` (`SojuGlass` 1 s, `BeerGlass` 2 s, Default 1.5,
  Kit:15379) and the bottle falls by `GlassShots` (`SojuGlass` 1, `BeerGlass` 5 shots, Kit:15384); holding past full for
  `SpillAfter` 0.5 s lays a `Spill` entry (`Kit.Food.Pour.SpillRecipe`, `EatDrinkWorld.luau:125-153`).
- Because `setFill` is the only thing that moves with `Fill`, "condensation fades" and "foam thins/lacing" have no existing driver.

### 2.4 Bites of held food

- A held food gives `Eat.Bites[kind]` (Default 2, Wrap 3, Rice 5) bites (`FoodActRules.bitesFor`, `FD/FoodActRules.luau:219-224`).
  Each bite (`biteInto`, `FS/EatFood.luau:381-418`): sets the eater's `SipAt`; `biteStep` (`FoodActRules.luau:239-252`) returns `left`, `done`,
  `portion` (first bite of a morsel off a shared dish: one portion taken from the dish), `consume` (WHOLE items Piece/Wrap: the entry
  is deleted), `eaten` (VESSEL = Rice only: the share eaten, shown as the dish's `Level`) and `scale` (= left/total, the held model
  is **continuously scaled** by `trimHeld`, not swapped).
- WHOLE items (a grill piece taken to a plate, a wrap) end by `world.consume(entry)`: the entry is removed (`eatenUp`, `EatFood.luau:366-379`,
  `EatHeldModel.consume`, `:700-707`); no "finished" model persists for them. A morsel off a shared dish leaves the dish
  (its portion) and the morsel is a held copy that scales to nothing then goes. Only dishes, glasses and bottles leave a persistent
  emptied entry until cleared (ClearPot, EmptyScrap jobs, `EatFood.luau:30-35`; empties tagged `Kit.Food.Tools.EmptyTag` for servers'
  tidy, `studio/npc/LifeTidy.luau:6`).
- A rice VESSEL (FoodKind "Rice", never laid today, see 1.8) would show `levelFor(levels, taken/total)`: bites 1-5 of 5 give
  full, half, half, little, empty.

### 2.5 Do NPC diners go through the same path?

- The server API is shared: `Eat.pick/bite/sip/pour/eat/feed/toast` take a character Model, players' or NPCs' (`FS/Eat.luau:3-5`,
  `:23-44`), entry writes are the same `TableItems.set` calls.
- **But greps over `studio/npc` and `studio/services/ServerScriptService` (excluding tests) found no NPC-side caller of `Eat.bite/sip/eat/pour/pick/handPick`
  and no write of `Level`, `Fill`, `DishLeft` or `Pieces` outside `DalbitFood`** (patterns tried: `Eat\.(pick|bite|sip|eat|feed|pour|handPick|handPlace)`,
  `LevelAttribute|A\.Level|FillAttribute|A\.Fill|LeftAttribute|PiecesAttribute|"Level"|"Fill"`; the one NPC use of the tipsy `LevelAttribute` is a different attribute, `studio/npc/LifeBodies.luau:80`;
  `LifeFood` calls the bus as `(FoodBus.x :: any)(...)`, so the bus surface was checked from the other side: the `FoodBus.<name> =` assignments in `Food.server.luau:203-293` are sendGift, keyOf, placeOf,
  trayFor, trayForJob, setDown, hasFood, npcGrill, help, none a bite or sip; the bite/sip words in `DinerPoses.luau:9` and `LifePoses.luau:4-7` are about animation scheduling). What NPC code does with table food:
  - it plays eating animations only: `Machine.activity` -> `N.Anim.Eat`, then `C.NoFoodAnim`/`C.FirstBite`/`C.FedEat[...]` by whether
    `FoodBus.hasFood(grillKey)` says food stands on the table (`studio/npc/LifeWalkers.luau:262-270`, `Machine.activity` `studio/npc/Machine.luau:340`, Kit:12943-12949);
  - grills: `FoodBus.npcGrill` (`FS/FoodGrill.luau:356`, wired `Food.server.luau:292`) places, flips and takes pieces for the party
    (`Grill.npcStep`), so grill pieces and meat plates change for NPCs through the grill, not through bites (`Pieces`, slabs);
  - gets a glass handed at a no-top seat (`SeatServe.handOver` -> `Eat.pick(occupant, entry)` for an NPC, `FS/SeatServe.luau:222-227`) and
    picks up a glass for a group toast (`EatDrinks.luau:728-760`, `Toast.luau:1-30`), which builds a held copy with the same recipe;
  - servers tidy empty vessels (`LifeTidy`, `TidyRules`) and clear scrap dishes, pots, spills by FoodBus jobs.
  So today NPC diners' dishes and glasses do not receive `Level`, `DishLeft` or sip `Fill` writes. The shared write path
  (`TableItems.set` via `EatWorld`) would be the one NPC bites would use if the NPC runtime called `Eat.bite/sip`.

---------------------------------------------------------------------------------------------------------------------
## 3. Cooking tint

- Ramp data: `Kit.Food.Models` (`FoodMeat.tones()`, `FD/FoodMeat.luau:44-70`): classes `Beef`, `Pork`, stages `raw, browning, done, burnt`
  (`V.Stages`, Kit:14397; must equal `FoodTone.STAGES`, `FD/FoodTone.luau:28`). Per class/stage `{ Color, Material }` from Palette (Kit:14399-14403,
  `KitPalette.luau:80-88`): Beef raw (160,60,62) Marble, browning (140,74,58) Marble, done (98,62,46) Concrete, burnt (44,34,30) Concrete;
  Pork raw (222,176,164) Marble, browning (208,156,118) Marble, done (168,112,70) Concrete, burnt (54,40,33) Concrete.
  Other keys: `Fat` (Ceramic toward Pork by 0.4, SmoothPlastic, Kit:14405), `Lean[class]` (static interior band, Kit:14406-14409),
  `MarbleMix` 0.5 (Kit:14410), `FatPull` 0.92 (:14411), `Sear` (Base Hood, Material Concrete, Mix 0.3, From 1, To 2, T 0.004, W 0.03, Reach {0.25,0.5}, Spread 0.5; :14415),
  `Glaze` (Base BeefDone, Mix 0.4, SmoothPlastic, Reflectance 0.03, T 0.006, Inset 0.012; :14418).
- Per role (`FoodTone.part`, `FD/FoodTone.luau:79-93`), with `fraction` 0..1 within the stage:
  - `tone`: `Color = lerp(stage tone, next stage tone, fraction)` (burnt holds: `a == b` for the last stage, so the 0..1 burnt "deepening"
    of `GrillPiece` has no colour effect, `FoodTone.luau:51-56`); `Material` = the **current** stage's (Marble to Concrete changes at done);
    Transparency 0.
  - `fat`: `lerp(Fat.Color, sideTone, pull)` with `pull = MarbleMix + (FatPull - MarbleMix) * min(cooked, 1)`,
    `cooked = ((stageIndex-1) + fraction)/3`; Material `Fat.Material` (SmoothPlastic); Transparency 0 (`:58-63`).
  - `sear`: `sideTone:Lerp(Sear.Color, Mix)`, Material Concrete, **Transparency = 1 - shown**, `shown = clamp((position - From)/(To - From), 0, 1)`,
    `position = (stageIndex-1) + fraction`, so the marks are invisible until browning starts and fully opaque at done (`:65-71`).
  - `glaze`: `sideTone:Lerp(Glaze.Color, Mix)`, SmoothPlastic (`:73-77`). Glaze parts exist only with `opts.glaze`, which no caller passes.
- Which parts, per side: `FoodMeat.meat` marks `BottomCrust` (tone), `FatCapLower` (fat), bottom flecks (fat), bottom sear (sear),
  `GlazeBottom` as side 1 (down) and `TopCrust` (tone), `FatCapUpper`, top `Seam` and top flecks (fat), top sear, `GlazeTop` as side 2 (`FoodMeat.luau:199-264`,
  :267-354). The interior `Lean`/`Fat` bands (the cut face) have no side or role attribute and keep their raw colour (`:208-215`).
  Hand counts per piece: thin 4+2+3 bottom and 4+12+3 top parts; thick 4+4+2+3 bottom and 4+4+8+9+3 top parts; 4 and 16 unmarked interior parts.
- Where it runs:
  - near client meat: every frame, per piece within `Kit.Food.Eat.ColourRange` of the camera, `FoodClient.colour` (`FD/FoodClient.client.luau:247-268`) scans the model's
    descendants for `FoodSide` and `FoodRole` (`scanColoured`, `:172-181`), takes the stage and fraction from `Grill.look(piece, now, cfg)`
    (the up side its `top`, the down side its `edge`), and writes `Color`, `Material` and `Transparency` (`paint`, `:228-235`); slabs beyond range
    colour every `ScanSeconds` (`:404`). The ramp comes from the Configuration `ReplicatedStorage.DalbitFood.Tones`
    (`FoodMeat.publishTones`, `FD/FoodMeat.luau:73-81`, published at `FS/Food.server.luau:160`; attributes named `Tone_<Class>_<stage>_Color|Material`, `Fat_Color`, `Fat_Material`, `MarbleMix`,
    `FatPull`, `Sear_Color|Material|Mix|From|To`, `Glaze_Color|Material|Mix`, `FD/FoodTone.luau:96-116`; read back by `fromAttributes`, `:118-141`).
  - far slab (one Part per grill piece): the up side's `tone` role only (`colourSlab`, `FoodClient.luau:237-244`).
  - a taken piece (recipe `Piece`): `FoodRecipes.cooked` calls `FoodModels.recolour` once per side at the stage it had when taken, then turns the model if its
    Down side is not side 1 (`FD/FoodRecipes.luau:112-124`); the far look is a slab in the up side's tone (`slabOf`, :127-141).
- `FoodTone` is pure Luau with no requires (offline testable); the part work is `Color3`, `Material`, `Transparency` on parts only.

---------------------------------------------------------------------------------------------------------------------
## 4. Cosmetic meshes that already exist

- `DP/CatalogueMeshes.luau` is generated by `tools/meshes/gen_catalogue_meshes.py` (header :1-13). It lists, per catalogue item id, the meshes
  `{ name, mesh (asset id or nil), maps {color, normal, roughness, metalness}, want (kinds needed), size (box in the item's frame and unit), centre,
  glow, liquid, finish }` (`:14-27`). **In this checkout no `mesh` or map id is set** (`grep -c 'mesh = "'` is 0), so `complete(id)` returns
  nil for every item and every cosmetic still builds as parts.
- Table-relevant entries (names are catalogue item ids; sizes are in the item's unit, and the unit for table flair is the house piece's size,
  `Kit.Profile.FlairBase`, Kit:11462-11468):
  - cups: `cup_brass_soju` (BrassCup + BrassCupFill liquid mesh, `:116`), `cup_celadon_makgeolli` (`:133`), `cup_crystal_tumbler` (`:150`),
    `cup_gold_rim_coupe` (cup + band + fill, `:167`), `cup_onggi_shot` (`:191`), `cup_smoke_glass_soju` (`:208`), `gold_moon_cup` (`:291`);
  - plates: `plate_bangjja_brass` (`:722`), `plate_black_stoneware` (`:731`), `plate_celadon` (`:740`), `gold_leaf_plate` (`:273`);
  - chopsticks: `chopsticks_bangjja_brass` (`:56`), `_lacquer` (`:65`), `_najeon` (`:74`), `_red_lacquer` (`:83`), `_titanium_2100` (`:99`),
    `gold_moon_chopsticks` (`:282`), `obsidian_chopsticks` (`:662`);
  - tongs: `tongs_copper` (3 meshes: CopperTongLock, TongArms, TongHinge, `:798`), `tongs_gilt` (`:821`), `tongs_moonstone` (`:844`), `tongs_titanium` (`:867`), `jade_tongs` (`:502`).
  - Maps: `want` lists e.g. `color, metalness, normal, roughness` for plates and chopsticks, no maps for liquid meshes.
- How a cosmetic attaches to a place:
  1. `Setting.equip(player, set)` writes the player's slots as `FlairId` on their place's `Utensils`, `SojuGlass` and `Plate` entries and the table's
     `Tongs` on the `ToolRest` (header `FS/Setting.luau:110-120`; slots `Kit.Food.Setting.Slots` = Chopsticks, Cup, Plate and `TableSlot` Tongs, Kit:16351-16352;
     `Kit.Profile.Flair`, Kit:11391).
  2. The recipes call `TableDetail.wear(slot, FlairId, attrs)` (`FD/TableDetail.luau:85-109`) which calls the slot's registered builder (`TableDetail.flair`, `:55-63`);
     `DP/ProfileFlair.luau:20-27` registers `ProfileParts.flairs(Kit, Catalogue, ProfileMeshes.session())` for every `Kit.Profile.Flair` slot, on the server and,
     through `DP/ProfileFlairClient.client.luau`, on each client. `wear` returns an anchored decor Model or nil (house piece stays).
  3. `ProfileParts.flair` (`DP/ProfileParts.luau:596-628`) builds each piece (meshes via `itemRecs`, :510-545, when `meshes.get(id)` is ready and `ProfileMeshRules.place`
     succeeds; otherwise parts), anchored, CFrame = `lean * r.cf`; a liquid piece is named `Liquid` with attributes `FullH` = size.X and `RelCF` = its cframe and Transparency 1; the Model's
     `WorldPivot` is the house piece's pivot.
  4. In place:
     - **Cup**: `R.SojuGlass.full` builds the house glass, then destroys every direct-child BasePart not named `Liquid` and parents the flair Model into the glass Model; the house `Liquid`
       (soju) stays and `setFill` still moves it (`FoodRecipes.luau:264-279`). The flair's own liquid piece is inside the nested Model, so `setFill`'s non-recursive
       `FindFirstChild("Liquid")` (`FoodDrinks.luau:38`) does not reach it.
     - **Plate** (no FoodItem): the flair is pivoted onto the house plate, parented to the parent, and the house plate is destroyed (`FoodRecipes.luau:211-219`); with a FoodItem it
       destroys the plate's non-`Keep` BaseParts and parents the flair inside, so the food stays (`:196-208`).
     - **Chopsticks**: `flairOver(TableDetail, "Chopsticks", attrs, built.chopsticks)` pivots the flair onto the nested `Chopsticks` Model and destroys it (`SettingRecipes.luau:36-45`, :73-83).
     - **Tongs**: same on the nested `Tongs` Model of the `ToolRest` (`:94-105`).
  5. A flair change (`FlairId`) has no `update`, so the entry is rebuilt; `TableDetail.worn()` records which slots a build asked for so a late registration rebuilds only those entries (`TableDetailClient.client.luau:151-157`).
- What brief 72 item 14 says to keep: these four slots (cups, plates, chopsticks, tongs) stay theirs; the food meshes are a different set of items and a different `CatalogueMeshes`-style module.

---------------------------------------------------------------------------------------------------------------------
## 5. ProfileMeshes API (reusable for food)

- `DP/ProfileMeshCache.luau` (`:1-105`): `ProfileMeshCache.new(seam) -> Cache<T>` with seam `{ list(id) -> (M?, reason?), create(id, meshes) -> T (yields, erroring on failure, run in pcall),
  spawn(fn), warn(msg) }` (`:26-31`, :44-103). `cache.get(id)` returns the template when ready, else nil and the first call starts one build; a finished build serves new requests
  only (no hot swap); a `list` of nil with no reason is silent (`:72-91`). `cache.onReady(fn(id)) -> disconnect` (`:93-100`) calls fn once per item after it is ready; callers rebuild what
  they showed as parts. `cache.fault(id, reason)` warns once per item via `SayOnce` (`:50-52`). Pure (no Roblox API); offline test `tests/mesh_cache.luau`. The type is generic (`Seam<M, T>`), so it
  can be used as is for another mesh table.
- `DP/ProfileMeshes.luau` (`:1-108`): `session()` the machine's one cache (`:81-106`); its seam looks `CatalogueMeshes.Items[id]`/`CatalogueMeshes.complete(id)` up (`:82-92`), builds with `ProfileMeshes.build(meshes)` (`:66-79`)
  = for each mesh `AssetService:CreateMeshPartAsync(Content.fromUri(m.mesh))` and, when maps exist, `AssetService:CreateSurfaceAppearanceAsync` with `MAP_KEYS` {color = ColorMap, normal = NormalMap,
  roughness = RoughnessMap, metalness = MetalnessMap} parented to the MeshPart (`:35-64`); it destroys what it made and errors if any create fails. Server and each client build once and clone.
  The look-up seam is hard-wired to CatalogueMeshes (`:83-87`), so reuse means a second `ProfileMeshCache.new` with a different `list`, or a parametrised `list`.
- `DP/ProfileMeshRules.luau` (`:1-94`): `place(meshes, pieces, unit) -> ({Placed}?, reason?)` returns per mesh `size` (= mesh box x unit), `centre` (x unit; none for a liquid mesh), `finish`
  (a glow mesh's finish, else the mesh's own, else nil), `fx`/`fxTo` (from the parts piece sharing the glow finish) and `liquidAt` (index of the first `liquid` piece whose size and cframe the liquid mesh takes);
  nil with a reason when a liquid mesh finds no liquid piece. `scaled(v, unit)`. Pure; test `tests/mesh_rules.luau`.
- `DP/CatalogueMeshes.luau` (`:14-27`, :901-926): the generated table `Items[id] -> { Mesh }`; `complete(id)` returns the list only when every mesh id and every `want` map id is set (`completeList` :903-916).
- Consumer: `DP/ProfileParts.itemRecs` (`:510-545`) clones the template's MeshPart per mesh, sets `p.Size` = mesh box x unit and `p.CFrame` from `centre`; a liquid mesh adopts the parts Liquid piece's size and
  cframe and name; then every ProfileParts transform applies. The parts version is used whenever `meshes.get(id)` is nil (header `ProfileParts.luau:32-45`).
- The cosmetic path scales a MeshPart by setting `Size` to the mesh's box (a MeshPart's `Size` stretches the mesh non-uniformly); `FoodDrinks.setFill` changes `Size.X` of the part named `Liquid`.
- Not in the Profile modules: any food-specific placement, stage choice, or `setLevel`/`setFill` handling.

---------------------------------------------------------------------------------------------------------------------
## 6. The grill top (excluded by brief 72 item 1) versus what sits on it

Grill top, all Edit-time Build parts in the table model, not FoodModels:
- `Furniture.grill` (`studio/build/Build/Furniture.luau:678-715`): `GrillRim` (brass ring, CSG cylinder minus cylinder), `GrillPan` (`P.Grate`), the ember cylinder (named by `buildNames().Motion.Ember`) with its
  `EmberLight` and (motion = true) a `Smoke` ParticleEmitter, and the `GrateBar` boxes (`2k+1` bars `GRATE_PITCH` apart at `zTop - GRATE_DROP`).
- `detailTable` (`Furniture.luau:748-790`): `WellPlate` (stainless square with the round hole), `GrateRing`, the A7 table top layers `TopEdge`, `TopBorder`, `TopInlay`, `TopField` (`Furniture.wellTop`, `:720-740`), the gas cabinet, kick, drawers, bag hooks.
- The runtime's invisible grill Part named `Kit.Grills.Tag` ("DalbitGrill", Kit:13474-13484) that `Tables.start` adds in each grill table model: no collision or query, top on the grate (centre - `GRATE_DROP` 0.1, Kit.Detail), as wide as the pan,
  carrying `GrillKey`/`GrillSize` (`FS/Tables.luau:11-16`).

What sits on the grill (in scope or not for the brief is the director's call; facts only):
- Grill pieces: one server Part per piece ("slab", `FoodModels.slab`, `FD/FoodMeat.luau:367-379`, `FS/FoodGrill.luau:168-175`) under `Workspace.DalbitFood/Grills/<key>/Piece_<id>`, size L x W x `D.SlabT[cut]`
  (thin 0.675 x 0.375 x 0.036, thick 0.75 x 0.3675 x 0.18), carrying `Grill.encode`'s attributes and `MeatClass`. Each near client builds a full `FoodModels.meat` on the slab (`FoodRecipes.onSlab`, `FoodRecipes.luau:147-161`),
  hides the slab (`LocalTransparencyModifier`, `TableDetailClient.client.luau:10-14`) and follows its pose; a far client shows the slab (up-side tone). A grill side (kimchi, garlic, mushroom) uses the thin cut's slab and meat on the grill
  (Kit:15617-15620).
- Capacity: `Kit.Food.Grill.Capacity` Small 4, Trench 4, Large 8 pieces (Kit:14283-14287; brief 73); pieces lie `Kit.Food.Table.GrillGap` 0.05 apart (Kit:14955); `Kit.Food.Grill.Strip.Pieces` = 4 pieces a strip (Kit:14289-14290).
- Flare-ups, smoke, sizzle, grate dirt are separate (`GrillFlare`, `FoodClient` smoke and sizzle, `Kit.Food.Grill.Dirt`).
- Tablet, banchan, plates, tray, glasses, bottles, pot sit on the table top beside the grill (spots `Kit.Food.Spot.Capacity`, Kit:15600-15613); the stew pot stands on the burner (`Kit.Food.Stew`, "its burner") on the grill table's top.

---------------------------------------------------------------------------------------------------------------------
## 7. Observations a builder will otherwise rediscover (facts)

1. `FoodRecipes` models are rebuilt per client from recipes with a Seed, so any mesh switch has to live in the recipe `full` (and `update` for Level/DishLeft/Fill/Pieces); `FoodModels` constructors are also called on the server for held copies and trays.
2. Models have no PrimaryPart; held copies pick the largest non-Liquid, non-Foam part (`EatHeldModel.luau:91-101`), and `trimHeld`/`HeldSize.set` resize every part of the copy about its grip, moving parts welded to the PrimaryPart off their weld first.
3. `setFill` expects direct-child `Liquid` with `RelCF` and `FullH`; riders must be direct children with `RelCF`. The `FoodModelKit.liquid` builder records those on the part (`:315-329`).
4. `setLevel` expects `Keep` and `T0` attributes on BaseParts only (it asserts, `FoodDishes.luau:351-355`); parts hidden by Transparency 1 stay in the model.
5. The stew pot shows no level; the stew bubbles and tag are written but unread.
6. NPC diners do not call `Eat.bite`/`Eat.sip` (section 2.5).
7. `Kit.Food.Eat.Bites.Rice` and the VESSEL path have no laid FoodKind "Rice" behind them (section 1.8).
8. `FoodModels.tabletStand` has no run-time caller; `opts.glaze` has no non-test caller; `FoodModels.use` swaps values/palette for the TestPlace2 prototype (`FoodModels.luau:67-68`, :86-88).
9. `CatalogueMeshes` has no ids set in this tree; `tools/meshes` host scripts (`build.py`, `dump_specs.py`, `gen_catalogue_meshes.py`) are Python (per the earlier partial survey).

---------------------------------------------------------------------------------------------------------------------
## 8. Drinks' vessels (brief 72 item 18; the user, 2026-11-16, and the director's acceptance of the type mapping)

Each drink comes in its own vessel. Food owns the parts constructors, the recipes, DrinkLay, PourRules and the sips; meshes
owns the vessel meshes.
- Soju, Grapefruit Soju, Yuja Soju: the green bottle and the shot glasses, as now. Beer and Somaek: the brown bottle and
  the beer glass, as now.
- Makgeolli: a BrassKettle that pours into BrassBowls. Barley Tea: a Teapot that pours into handle-less TeaCups. Both pour
  as the soju bottle does.
- Served poured, one glass each: Full Moon, a HighballGlass with ice; Eclipse, a Coupe; Halo, a StemGlass; Moonwater, a
  TallGlass with a crescent of ice; Umbra Old Fashioned, a RocksGlass with one big cube.
- The other drinks, by type: Oxblood Negroni and Walnut Smoke, a RocksGlass; Gramophone, a Coupe; Blue Hour, a
  HighballGlass; Lightstick Soda, a TallGlass (with its glow stick).
- Champagne Tower: its coupes, as now (out of brief 72's meshes).
