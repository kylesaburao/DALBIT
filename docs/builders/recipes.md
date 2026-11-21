# recipes: the PlayKit Play recipes (brief 83 item 5)

**Area:** the committed Play recipes the playtest runs (`docs/prompts/83-tools-over-agents.md` item 5): the runner
`PlayKitRecipe` (`run(name)`, `report(name)`, `names()`), its client side and helpers, and the recipe modules, starting
with the 8 food recipes of brief 72's runtime switch (`PlayKitRecipesFood`). Builder recipes, started by the Windows
desktop director (session `windows`, 2026-11-20) on the Mac director's order ("Food play - delegate to desktop").
Test place: TestPlace4 (placeId 132261704591630, port 34876, checkout `$MOONLIGHT_ROOT/k-bbq-roblox-testplace4`).
This machine never opens MOONLIGHT and never regenerates a generated page (`docs/ops/two-machines.md`).

## Files owned
`studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe*.luau` (Recipe, RecipeAsk, RecipeClient, RecipeCtx,
RecipeNames, RecipeRules, RecipeSnap, RecipeWorld), `PlayKitRecipesFood.luau`, `tests/playkit_recipe_rules.luau`; the
recipe lines in `.claude/skills/moonlight-playtest/SKILL.md`. PlayKit core (`PlayKit.luau`, `PlayKitNames.luau`) is
quality's; the recipes add only their client-module and remote names there.

## Branches (worktrees under `$MOONLIGHT_ROOT/k-bbq-roblox-recipes/`)
- `recipes-83` (wt): meshes' `meshes-p2-recipes` (e8f877669) recipe commits c20afb7da and e8f877669 picked onto
  origin/main (its other 9 commits were already on main, squashed), then the glue fixes from four Plays: sit only at a
  free grill table with no other diner, nearest the grill; lay within the hand's reach; sit back before a reach act; the
  act gaps; a real Order (client ask kind `order`) so a server carries a meshed tray; the drink's glass stands on its
  seat's Drink spot so the put-back has room. Plus one game fix the director approved (brief 72 runtime-switch.md 2.6):
  `FoodMeshModels.meshedIn` prefers a dressed child, so a held morsel under the dressed `held_chopsticks` root restages
  its bite stages instead of scaling (MOONLIGHT had the bug since the pass 2 ids).

## In flight
- The final Play in TestPlace4 (every recipe PASS, `food.finish` NOT RUN), then `recipes-83` pushed for the director's
  land.sh.

## TestPlace4 state
- `ReplicatedStorage.DalbitFoodMeshes` built in Edit by runtime-switch.md section 1 (594 templates, 594 MeshParts, 572
  SurfaceAppearances; about 7 minutes in a spawned task). Unsaved: a Studio restart loses it, so rebuild before a Play.
- The recipes sit at `Communal_1` (lowest free grill key); the tray check orders a Beer and waits for a staff carry.

## Open items
- `food.finish` stays NOT RUN until the Profile owner adds a test-place grant for owner-only items (out of scope).

## Rules learned
- A food recipe Play needs the mesh templates in the place first (`FoodMeshModels: there is no DalbitFoodMeshes` in the
  console means every item stays parts).
- A loose glass has no spot at a sat grill table (every Drink spot holds the place's glass; Stand and Ledge spots only
  exist at tablet places and set-down anchors), so a put-back check must start from a glass standing on a spot.
- The desktop's non-interactive Bash has no `~/.cargo/bin` on PATH: export
  `PATH=$HOME/.cargo/bin:$HOME/.local/bin:$PATH` before `places.sh move` (its msizes step needs cargo) and the gates.
