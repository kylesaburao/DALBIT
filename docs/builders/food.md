# food: food and ordering

Live state only. Builder food, started by director dir4 (2026-11-16).
Test place: TestPlace4 (placeId 132261704591630, Rojo port 34876), served checkout `../k-bbq-roblox-testplace4` (the
director's; moves go through the director with the sha).

## The area
Food and ordering: the DalbitFood runtime (server `studio/services/ServerScriptService/DalbitFood`, client
`studio/services/ReplicatedStorage/DalbitFood`: tablets, MENU panel, food models and recipes, the table detail),
DalbitBars' tablet places, and `Kit.Food`. Earlier owners' records: `history/b2-history-food.md`.

Shared edges:
- `studio/npc` Kitchen, FoodBus, TrayCarry and LifeJobs belong to npc-clock: a hook there is proposed to it first.
- Builder quality (id aba31838cf4b2ae1f since 2026-11-16) has fixes in flight in DalbitFood and DalbitBars (agreed split, 2026-11-16): ToolServer, HandServer,
  ToolFlip, Eat, EatDrinks, Food.server, Setting, SettingSpots, HandRules, HandClient, HandTools, HandIntent, Hand,
  FoodClient, Interact, Bars.server, BarRules. Message quality before touching any of them.

## Worktrees and branches
- `../k-bbq-roblox-food-71`, branch `food-71`: brief 71.
- `../k-bbq-roblox-food-73`, branch `food-73`: brief 73.

## Live
- Nothing landed yet.

## In flight
- Brief 71 (`docs/prompts/71-order-progress.md`): the order progress row over each tablet. Design note
  `docs/detail-notes/71/order-row-design.md`.
- Brief 73 (`docs/prompts/73-grill-capacity.md`): the one-piece grill bug first (failing offline test), then
  capacity doubled (Small 8, Trench 8, Large 16). Its Play check rides the next TestPlace4 run.

- Brief 74 (`docs/prompts/74-eating-depth.md`): eating with depth (reactions, PERFECT bites, wraps and the wrap
  book, etiquette bond, NPC and celebrity asks, meal summary, hints, fullness). After 73's bug, beside 71; the tablet
  carries 71's row and 74's meal summary. Food also owns DalbitProfile's Earn, titles and the MOON panel tab for it
  (sky-car is splitting Profile.server: message it first). Worktree `../k-bbq-roblox-food-74`, branch `food-74`.

## Shared with builder meshes (brief 72, TestPlace5)
- meshes owns brief 72. Food owns FoodModels, SettingModels and FoodDrinks: meshes agrees each change there with food.

## Decisions (via the director, 2026-11-16)
- 71 Q1 A: NPC tickets' icons come from a Kit map, one menu item per kitchen class, matching what lands; no npc change.
- 71 Q3 A: carry length is the straight line x 1.3 at walk speed plus the lift ride; the ring holds at 95% if long.
- 71 Q5 B: one merged icon per item with the total count; its ring shows the oldest open ticket of that item and
  moves to the next when that ticket lands.
- 73: the refused piece was an uncut strip; doubling is the fix (Small 8, Trench 8, Large 16); garlic and mushroom
  take 2 places each; no size or grill change.
- TestPlace4: rebuild its Building from the tested checkout before each Play (rojo.md, a5a483c3e).

## Open items
- Brief 72 item 18 (d8f63b1c3): a vessel per drink (makgeolli brass kettle and bowls, barley tea teapot and
  handle-less cups, each cocktail its own glass). Food owns laying and pouring (DrinkLay, PourRules, the drink tools;
  kettle and teapot pour like the soju bottle, cocktails come poured) and a parts version of each new vessel until its
  meshes exist. Agree the contract with meshes; slotted after 73, beside 71 and 74.
- Brief 72 item 17: food owns an NPC bite and sip API (working name `FoodBus.npcBite(character, place)`, filled by
  DalbitFood like npcGrill) that takes one portion or sip and writes the same entry attributes a player's bite writes
  (Level, DishLeft, Fill, Pieces through EatWorld and TableItems.set). npc-clock calls it and chooses the pacing.
  Spec it to npc-clock before it codes against it.
