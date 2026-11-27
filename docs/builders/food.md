# food: food and ordering

## State (2026-11-19, director dir6)
- Brief 74 (items 1 to 41) and brief 72 items 17, 18 are all on main; nothing of food's is in flight. Items 35, 36 and
  38 to 41 (food-play3, squashed as food-74c-land) landed as 2a28a715b, fef3d89f8 and fdb4f2f81; checked 2026-11-19:
  the branch's three-commit range and the landed range give the same diff. MOONLIGHT size compare clean and saved by
  the user (dir5 handoff).
- Contract for the two seated tools: docs/detail-notes/74/two-tools-contract.md.
- Left for the user's own Play in MOONLIGHT (listed in USER_REQUIRED_ACTIONS by the director): the grill preview, the
  PERFECT word and ring flash, NEW WRAP and the WRAPS tab, OWNED and the TONGS case, PourAssist with a second diner,
  and the reviewer's captures.
- Place state: TestPlace (34874) still holds the backup ServerStorage.Building_PreFoodPlay3, which may go (a Studio
  write the next time TestPlace is open). Five older Building_* backups there are not food's.
- Rice (item 39 b): a spoonful-sized morsel on the chopsticks.

Builder food, started by director dir4 (2026-11-16), resumed by dir5 (2026-11-17).

## The area
Food and ordering: the DalbitFood runtime (server `studio/services/ServerScriptService/DalbitFood`, client
`studio/services/ReplicatedStorage/DalbitFood`: tablets, MENU panel, food models and recipes, the table detail),
DalbitBars' tablet places, `Kit.Food`, and for brief 74 DalbitProfile's Earn, titles and the MOON panel tab, plus
the SHOW HINTS AGAIN Settings row in studio/player. Earlier owners' records: `history/b2-history-food.md`.

Shared edges:
- `studio/npc` (Kitchen, FoodBus, TrayCarry, LifeJobs) belongs to npc-clock (a7194c02790767fa2): propose a hook
  there to it first.
- Builder quality (aba31838cf4b2ae1f) owns ToolServer, HandServer, ToolFlip, Eat, EatDrinks, EatHand, EatHeldModel,
  EatFood, Food.server, Setting, SettingSpots, HandRules, HandClient, HandTools, HandIntent, Hand, FoodClient,
  Interact, Bars.server, BarRules and DalbitCeleb. Agree any change there with it first.
- Builder meshes (brief 72, TestPlace5) agrees each change to FoodModels, SettingModels, FoodDrinks, FoodRecipes and
  FoodMeat with food. Its runtime switch (`docs/detail-notes/72/runtime-switch.md` on meshes-72-rt) applies after 71
  and 73 land; FoodClient, EatHeldModel and EatFood go through quality.
  Brief 86 item 2.1 (meshes, while food has no live builder): `FoodDrinks.setFill` steps each part in its RelCF pose's
  frame and keeps the part's own turn about that pose (a table mesh carries `FoodMeshes.Turn`; a meshed liquid's RelCF
  is its item-frame pose, `FoodMeshRules.unturn`); a parts liquid is unchanged.
- sky-car is splitting Profile.server: message it before touching DalbitProfile.

## Worktrees
None. Every `../k-bbq-roblox-food-*` worktree was removed 2026-11-19 (their branches remain). This file's update is on
`food-area-dir6` (worktree `../k-bbq-roblox-food-area`, removed once it lands).

## Live
- Briefs 71 and 73 (77b063329); the eating clips d50c26db8 and their ids d8bc19999; brief 74 S1 to S9 plus 72 item 18
  vessels (842965081); 72 item 17 npcBite (d054220bb); brief 74 items 30 to 34 and 37 (8956a9d86, squash e98b4253b on
  main); brief 74 items 35, 36, 38 to 41 (2a28a715b, fef3d89f8, fdb4f2f81).

## Decisions (via the director)
- 71 Q1 A: an NPC ticket's icon comes from `Kit.Food.OrderRow.ClassItem`, one menu item per kitchen class.
- 71 Q3: the carry is the straight line x `Detour` at walk speed plus the lift ride, held at 95% if late. Detour is
  1.6, as measured in Play (the director, 2026-11-17).
- 71 Q5 B: one merged icon per item with the total count; its ring is the oldest open ticket's.
- 71: a rail ticket shows Waiting; +N counts the folded icons; a table with no tablet has no row; distance is measured
  from the character.
- 73: doubling is the fix (Small 8, Trench 8, Large 16); garlic and mushroom take 2 places (kimchi 1); a cut bite is
  drawn at a quarter of a strip. A scattered-grate refusal (23 of 1,454 churn placements on a 6-top) is accepted.
- 74 (items 22 to 29): feeding is cancelled, never to be reintroduced; NPC and celebrity asks are dropped; PERFECT is
  meat only, once per piece, cap 10; GRILL MASTER keeps done pieces; each CHECK pays the bond as it stands, and solo
  diners can earn it; MOON is private (table totals on the card, own MOON on own tablet); no per-bite toast.
- 72 item 18: the cocktail glass map (OxbloodNegroni and WalnutSmoke rocks, Gramophone coupe, BlueHour highball,
  LightstickSoda tall) is accepted.

## Open items (next pass)
- hand_rules.luau on main holds the test "a done strip, cut or not, is eaten ..." twice (lines 226 and 247, a squash
  merge artifact); delete the second copy.
- Meshes: CatalogueMeshes entries for the five renamed chopsticks ids; recipe keys for HeldChopsticks/HeldScissors.
- USER_REQUIRED_ACTIONS: the jade product is owner-only now; the uploaded BlowCool and QuickFan clips are orphaned.
- Design notes 6b/interfaces.md, 6b3-c4-grill.md and 61/phase3-design.md still describe grill sides and flipping;
  two-tools-contract.md section 5 still says "unturned".
- OWNED lists the five converted chopsticks after the CUP items (Catalogue.List order).
- HeldTools warns on a failed cosmetic build on every build (not rate-limited).
- Setting.luau is past the split line (1,850+ lines).
- An NPC's emptied glass is not tagged EmptyTag for the tidy.
- The wrap ToolTip title needs a subtitle map; every WRAPS card shows the same folded leaf.
- MEAL/CHEF grants for a meal kept open past Place.Hold don't reach the tablet's MOON EARNED.
- A cut half-strip held on chopsticks shows bite-sized (quality's tips rule).
