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
-- A recipe is a PlayKitRecipeCtx.Recipe, { name, run }, listed by `recipes()` of a recipe module this one requires
-- (PlayKitRecipesFood, PlayKitRecipesCoord, PlayKitRecipesSound); ctx is PlayKitRecipeCtx.Ctx: world() (the player seated at a grill table, made
-- on first use),
-- askModel and askGui (a client's snapshots, PlayKitRecipeAsk; an unanswered ask errors with the reason, and every later
-- ask in the run fails at once), order (a client fires the real Order remote, the same ask), check and notRun (a line each). The hand is emptied before and after each recipe.
-- opts.maxChars as the other entries.
-- Call length: a recipe waits in the call for what its steps need (a few seconds each, a grilled piece about ten, each wait
-- bounded by PlayKitRecipeNames.Timeout or its recipe's own), so call one recipe at a time.
-- Undone by PlayKit.close(): the entries laid, the attributes written and the player's position. Not restored: what the
-- game did with them (a strip grilled, food eaten, a glass emptied); the sitting's end clears the table.
-- Test: the judgements are tests/playkit_recipe_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipe. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipe.luau.

local Players = game:GetService("Players")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitRecipeAsk = require("./PlayKitRecipeAsk")
local PlayKitRecipeCtx = require("./PlayKitRecipeCtx")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRecipeRules = require("./PlayKitRecipeRules")
local PlayKitRecipeWorld = require("./PlayKitRecipeWorld")
local PlayKitRecipesCoord = require("./PlayKitRecipesCoord")
local PlayKitRecipesFood = require("./PlayKitRecipesFood")
local PlayKitRecipesSound = require("./PlayKitRecipesSound")
local PlayKitRun = require("./PlayKitRun")

local Names = PlayKitRecipeNames

export type Ctx = PlayKitRecipeCtx.Ctx
export type Recipe = PlayKitRecipeCtx.Recipe
export type Options = { maxChars: number? }

local PlayKitRecipe = {}

-- every registered recipe: each module's list, in order
local function registry(): { Recipe }
	local all: { Recipe } = {}
	for _, list in { PlayKitRecipesFood.recipes(), PlayKitRecipesCoord.recipes(), PlayKitRecipesSound.recipes() } do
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
	-- the first request the client does not answer ends every later ask at once, so an unarmed client costs one wait
	local clientDown: string? = nil
	local function ask(request: { [string]: any }): { [string]: any }
		if clientDown ~= nil then
			error(clientDown, 0)
		end
		local reply, why = PlayKitRecipeAsk.ask(player, request)
		if reply == nil then
			clientDown = why
			error(why, 0)
		end
		return reply
	end
	local function line(verdict: string, check: string, evidence: string)
		table.insert(lines, PlayKitRecipeRules.line(verdict, current .. Names.GroupSep .. check, evidence))
	end
	local ctx: Ctx = {
		world = function()
			if world == nil then
				local opened = PlayKitRecipeWorld.open(player)
				opened.sit()
				world = opened
			end
			return world :: PlayKitRecipeWorld.World
		end,
		askModel = function(request)
			return PlayKitRecipeRules.snapOf(ask(request))
		end,
		askGui = function(request)
			return PlayKitRecipeRules.guiOf(ask(request))
		end,
		order = function(request)
			return PlayKitRecipeRules.orderOf(ask(request))
		end,
		check = function(check, ok, evidence)
			line(if ok then Names.Verdict.Pass else Names.Verdict.Fail, check, evidence)
		end,
		notRun = function(check, evidence)
			line(Names.Verdict.NotRun, check, evidence)
		end,
	}
	for _, recipe in chosen do
		current = recipe.name
		if world ~= nil then
			world.clearHand()
		end
		local ok, err = pcall(function()
			recipe.run(ctx)
		end)
		if world ~= nil then
			world.clearHand()
		end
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
