--!strict
-- The PlayKit's play recipes (brief 83 item 5; the user, 2026-11-20: a feature's Play checks are committed recipes the
-- playtest runs): each checklist item a feature's Play needs is one Luau recipe, run through this one runner. A recipe
-- takes the player's steps (seat, lay a dish, pick, bite, pour, walk away) through what the game uses (PlayKitRecipeWorld,
-- the live Eat's own calls) and reads each result from live state (a snapshot of the model a client built, a held copy's
-- parts, an instance's attributes), never from source; it ends in one PASS, FAIL or NOT RUN line per check. Server data
-- model, Play only, with a run open and the client staged and armed (PlayKit.open, PlayKit.stageClient, then once in the
-- Client data model PlayKitRecipeClient.arm). In the Server data model:
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRecipe).report("food.rotations")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRecipe).report("food")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRecipe).names()
--
--   PlayKitRecipe.run(name) -> { string }   runs the recipe `name` (PlayKitRecipeNames.Group's prefix runs every
--                                  recipe under it, in registry order) and returns its lines "PASS <recipe>.<check>:
--                                  <evidence>", "FAIL ..." or "NOT RUN ..." (PlayKitRecipeNames.Verdict). A recipe that
--                                  errors gives one FAIL line with the error; the rest still run. Errors on an unknown
--                                  name, naming the known ones. A call waits for what the steps need (each wait bounded
--                                  by PlayKitRecipeNames.Timeout), so a group takes a while
--   PlayKitRecipe.report(name, opts?) -> string    run's lines as one JSON string (PlayKitJson), { name, pass, fail,
--                                  notRun, lines }: the call an execute_luau makes, since the MCP mangles a table
--   PlayKitRecipe.names() -> string                JSON { recipes }: every registered recipe's name
-- A recipe is { name: string, run: (ctx: Ctx) -> () }, registered by a module PlayKitRecipeNames.Modules names
-- (PlayKitRecipesFood) through its `recipes()`. ctx: world() (the player seated at a grill table, PlayKitRecipeWorld; made
-- on first use), ask(request) -> reply (a client's snapshot, PlayKitRecipeAsk; errors with the reason when none comes),
-- check(name, ok, evidence) and notRun(name, evidence) (a line). opts.maxChars as the other entries.
-- Side effects, undone by PlayKit.close(): the player's seat move and every entry and attribute the steps write.
-- Test: the judgements are tests/playkit_recipe_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipe. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau.

local Players = game:GetService("Players")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitRecipeAsk = require("./PlayKitRecipeAsk")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRecipeRules = require("./PlayKitRecipeRules")
local PlayKitRecipeWorld = require("./PlayKitRecipeWorld")
local PlayKitRun = require("./PlayKitRun")

local Names = PlayKitRecipeNames

export type Ctx = {
	world: () -> PlayKitRecipeWorld.World,
	ask: (request: { [string]: any }) -> { [string]: any },
	check: (name: string, ok: boolean, evidence: string) -> (),
	notRun: (name: string, evidence: string) -> (),
}
export type Recipe = { name: string, run: (ctx: Ctx) -> () }
export type Options = { maxChars: number? }

local PlayKitRecipe = {}

local function registry(): { Recipe }
	local all: { Recipe } = {}
	for _, module in Names.Modules do
		local sibling = assert(script.Parent, "PlayKitRecipe sits in its folder"):FindFirstChild(module)
		if sibling == nil then
			error("PlayKitRecipe: the recipe module " .. module .. " is missing", 3)
		end
		local list = (require(sibling :: ModuleScript) :: any).recipes() :: { Recipe }
		for _, recipe in list do
			table.insert(all, recipe)
		end
	end
	return all
end

-- the recipes a name selects: the recipe itself, or every recipe under a group prefix
local function chosenBy(all: { Recipe }, name: string): { Recipe }
	local out = {}
	for _, recipe in all do
		if recipe.name == name or string.sub(recipe.name, 1, #name + #Names.GroupSep) == name .. Names.GroupSep then
			table.insert(out, recipe)
		end
	end
	return out
end

function PlayKitRecipe.run(name: string): { string }
	PlayKitGuard.assertPlay()
	PlayKitRun.ensure()
	local all = registry()
	local chosen = chosenBy(all, name)
	if #chosen == 0 then
		local known = {}
		for _, recipe in all do
			table.insert(known, recipe.name)
		end
		error("PlayKitRecipe: no recipe or group " .. name .. "; known: " .. table.concat(known, ", "), 2)
	end
	local player = assert(Players:GetPlayers()[1], "PlayKitRecipe: no player in Play")
	local lines: { string } = {}
	local world: PlayKitRecipeWorld.World? = nil
	local current = ""
	local ctx: Ctx = {
		world = function()
			if world == nil then
				local opened = PlayKitRecipeWorld.open(player)
				opened.sit()
				world = opened
			end
			return world :: PlayKitRecipeWorld.World
		end,
		ask = function(request)
			local reply, why = PlayKitRecipeAsk.ask(player, request)
			if reply == nil then
				error(why, 0)
			end
			return reply
		end,
		check = function(check, ok, evidence)
			local verdict = if ok then Names.Verdict.Pass else Names.Verdict.Fail
			table.insert(lines, PlayKitRecipeRules.line(verdict, current .. Names.GroupSep .. check, evidence))
		end,
		notRun = function(check, evidence)
			table.insert(
				lines,
				PlayKitRecipeRules.line(Names.Verdict.NotRun, current .. Names.GroupSep .. check, evidence)
			)
		end,
	}
	for _, recipe in chosen do
		current = recipe.name
		local ok, err = pcall(function()
			recipe.run(ctx)
		end)
		if not ok then
			table.insert(lines, PlayKitRecipeRules.line(Names.Verdict.Fail, recipe.name, "error: " .. tostring(err)))
		end
	end
	return lines
end

function PlayKitRecipe.report(name: string, opts: Options?): string
	local lines = PlayKitRecipe.run(name)
	local pass, fail, notRun = 0, 0, 0
	for _, line in lines do
		if string.sub(line, 1, #Names.Verdict.Pass) == Names.Verdict.Pass then
			pass += 1
		elseif string.sub(line, 1, #Names.Verdict.NotRun) == Names.Verdict.NotRun then
			notRun += 1
		else
			fail += 1
		end
	end
	return PlayKitJson.encode(
		{ name = name, pass = pass, fail = fail, notRun = notRun, lines = lines },
		{ maxChars = if opts ~= nil then opts.maxChars else nil }
	)
end

function PlayKitRecipe.names(): string
	PlayKitGuard.assertPlay()
	local out = {}
	for _, recipe in registry() do
		table.insert(out, recipe.name)
	end
	return PlayKitJson.encode({ recipes = out })
end

return table.freeze(PlayKitRecipe)
