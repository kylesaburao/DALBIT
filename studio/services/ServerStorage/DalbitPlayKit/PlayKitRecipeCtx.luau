--!strict
-- The PlayKit play recipes' types (brief 83 item 5): what a recipe module is handed and returns, so the runner
-- (PlayKitRecipe) and a recipe module (PlayKitRecipesFood) share them without requiring each other. Types only.
--   Ctx.world()                    the player seated at a grill table (PlayKitRecipeWorld), made on first use
--   Ctx.askModel(request)          a client's model snapshot (PlayKitRecipeClient's Kind.Model request), read by type
--   Ctx.askGui(request)            a client's gui snapshot (Kind.Gui)
--   Ctx.order(request)             a client's order (Kind.Order): it fires the real Order remote; { sent, answered, taken }
--   Ctx.check(name, ok, evidence)  one PASS or FAIL line for the recipe's check `name`
--   Ctx.notRun(name, evidence)     one NOT RUN line: what the check needed and the live game did not give
--   Recipe                         { name, run }: run takes the Ctx and ends in its lines
-- Test: none (types). ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCtx. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCtx.luau.

local PlayKitRecipeRules = require("./PlayKitRecipeRules")
local PlayKitRecipeWorld = require("./PlayKitRecipeWorld")

export type Ctx = {
	world: () -> PlayKitRecipeWorld.World,
	askModel: (request: { [string]: any }) -> PlayKitRecipeRules.ModelSnap,
	askGui: (request: { [string]: any }) -> PlayKitRecipeRules.GuiSnap,
	order: (request: { [string]: any }) -> PlayKitRecipeRules.OrderSnap,
	check: (name: string, ok: boolean, evidence: string) -> (),
	notRun: (name: string, evidence: string) -> (),
}
export type Recipe = { name: string, run: (ctx: Ctx) -> () }

return table.freeze({})
