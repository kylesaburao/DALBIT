# food: food and ordering

## Pause record (2026-11-18, form: replacement; director dir5)
- Phase / step: brief 74 (items 1 to 41) and brief 72 items 17, 18 are built. Everything but item 35's branch is on main.
- Landed on main: briefs 71 and 73 (77b063329); the eating clips d50c26db8 and their ids d8bc19999; brief 74 S1 to S9
  plus 72 item 18 vessels (842965081); 72 item 17 npcBite plus npc-clock's ledge-open (d054220bb); the combined fixes,
  items 30 to 34 and 37 (no hints, no hot or blow, one grill doneness with no flip or TURN, done strips eat, the grill
  preview's own shape, the meal card's world size and 12 s timeout, quality's Dip, sky-car's quiet PERFECT grant,
  npc-clock's no-flip) at 8956a9d86.
- Ready, not landed: `food-play3` df9d78e76 (worktree `../k-bbq-roblox-food-play3`): items 35, 36, 38, 39, 40 (quality's
  hand half merged in), 41 (Kit.Food.Grill.PlayerRoom, NPCs leave room), the relaid-garlic fix, the seat-tool grip fix
  and the laid-chopsticks hide (PairInHand, Setting.pairHeld). Gate ALL PASS, 32 suites pass. Contract:
  docs/detail-notes/74/two-tools-contract.md. Brief 74 is one builder's work on this one branch (the user's rule).
- Next, in order:
  1. TestPlace (the director moves it to df9d78e76): size compare, then rerun only checklist-35 items 5 and 6 (the
     scissors in hand; a cosmetic pair in hand; the laid chopsticks hide). Check the seat Tool no longer vanishes.
  2. Land food-play3 as one squash onto a fresh branch from origin/main (it holds merges of pre-landing copies), with
     land.sh (`--director` only if the director clears it). If main moves at step 4, rebase and push (DECISIONS
     f2941b030).
  3. Items left for the user's own Play in MOONLIGHT: the grill preview, the PERFECT word and ring flash, NEW WRAP and
     the WRAPS tab, OWNED and the TONGS case, PourAssist with a second diner, and the reviewer's captures.
- Checklists (scratchpad, may be gone; rebuild from the brief if so):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/82bf69af-2f23-4851-8f58-dc86996a2b10/scratchpad/food-72-play/checklist.md`
  (the combined Play, run at 39a0e231d) and `.../checklist-35.md` (item 35's Play).
- Place state: TestPlace (34874) Building rebuilt at f33d9408c; backup ServerStorage.Building_PreFoodPlay3 may go once
  food-play3 lands. Five older Building_* backups there are not food's.
- Rice (item 39 b, corrected 7ceb043cc): a spoonful-sized morsel on the chopsticks, which is how it behaves now.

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
- sky-car is splitting Profile.server: message it before touching DalbitProfile.

## Worktrees
`../k-bbq-roblox-food-play3` (food-play3, the live branch). Every other `../k-bbq-roblox-food-*` worktree is merged or
superseded; remove each with plain `git worktree remove` once food-play3 lands, checking nothing runs in it first.

## Live
- Briefs 71, 73, 74 (items 1 to 34, 37), 72 items 17 and 18: on main (shas in the pause record).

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
