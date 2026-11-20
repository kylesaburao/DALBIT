--!strict
-- The food recipes of the PlayKit's play recipes (PlayKitRecipe; brief 83 item 5; the food mesh runtime switch, brief 72,
-- docs/detail-notes/72/runtime-switch.md section 1): one recipe per Play checklist item, each taking the player's steps
-- through PlayKitRecipeWorld (seat, lay a delivered dish, pick, bite, sip, pour, walk away) and reading the result from
-- live state: the model a client built (PlayKitRecipeSnap over PlayKitRecipeAsk), a held copy's parts, entry and slab
-- attributes, instances. A meshed model carries Kit.Food.Mesh.ItemAttribute and StageAttribute. Registered under the
-- group PlayKitRecipeNames.Group.Food ("food"):
--   food.rotations   a drink's Liquid stands upright and its height (X size) follows Fill (a half drink, half of FullH); a
--                    grill slab's cut (PieceLen halved) shortens its meat along the pivot's X only
--   food.plate       a laid plate is meshed (MeshParts, few plain parts); eating steps its stage down; a Plate flair
--                    (FlairId) drops only the vessel parts; it stays meshed with the player beyond the detail distance
--   food.drink       sips step a held beer glass down its fill stages with Foam riding the Liquid (bottom fixed, gap
--                    kept) and no hidden-stage part below Transparency 1; the emptied glass put back shows its empty
--                    stage on the table; a pour into an empty shot glass steps its stage up
--   food.stew        a spoonful steps the pot's stage down; with the pot's StewAt moved so one spoonful falls in
--                    StewWaitS, an untouched pot steps down by itself (the restage at changeAt)
--   food.sear        a placed strip's meat changes colour as its CookSecs rise (written to the slab, the grill's own
--                    attribute), and its sear overlay parts stay fully transparent until the browning time
--   food.held        a bite swaps a held morsel's stage with no part size changing; a held beer glass keeps its Liquid
--                    and Foam in place (bottom fixed, foam on the top) through a sip, its welds and PrimaryPart kept
--   food.tablet_tray the tablet's PlayerGui SurfaceGui draws words and its MENU prompt is there; a tray in the world is
--                    meshed with a joint to its carrier
--   food.finish      a player who owns a chopsticks finish holds that finish's mesh parts (NOT RUN when the player owns
--                    none: ProfileApi gives no item grant)
-- Not driven by the game's own path: the slab cut writes PieceLen and the sear writes CookSecs on the slab (no scissors
-- Tool, no 40 s of cooking); a dish is laid as a TableItems entry (no order and delivery); the Plate flair is a FlairId
-- on the entry (no equipped cosmetic). Each check's evidence says which.
-- Values: Kit.Food (Eat, Detail, Mesh, Models, Stew, Grill, Table, Tablet), FoodSides.NAME, FoodMeshes (item order,
-- Finishes), FoodMeshRules.showsAt, FoodModelKit.PART, Stew.ATTR, Grill.ATTR. Server only, Play only.
-- Test: the judgements are tests/playkit_recipe_rules.luau's; the steps are proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipesFood. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRecipeRules = require("./PlayKitRecipeRules")
local PlayKitRecipeSnap = require("./PlayKitRecipeSnap")
local PlayKitRecipeWorld = require("./PlayKitRecipeWorld")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local FoodMeshes = require(ReplicatedStorage.DalbitFood.FoodMeshes)
local FoodMeshRules = require(ReplicatedStorage.DalbitFood.FoodMeshRules)
local FoodModelKit = require(ReplicatedStorage.DalbitFood.FoodModelKit)
local FoodSides = require(ReplicatedStorage.DalbitFood.FoodSides)
local Grill = require(ReplicatedStorage.DalbitFood.Grill)
local Stew = require(ReplicatedStorage.DalbitFood.Stew)

local Names = PlayKitRecipeNames
local Rules = PlayKitRecipeRules
local V, DETAIL, MESH, MODELS = Kit.Food.Eat, Kit.Food.Detail, Kit.Food.Mesh, Kit.Food.Models
local A = DETAIL.Attr
local PART = FoodModelKit.PART
local R = FoodSides.NAME

type Ctx = {
	world: () -> PlayKitRecipeWorld.World,
	ask: (request: { [string]: any }) -> { [string]: any },
	check: (name: string, ok: boolean, evidence: string) -> (),
	notRun: (name: string, evidence: string) -> (),
}
type Snap = PlayKitRecipeRules.ModelSnap

-- the recipes' names, the entries' attribute values the game's own writers give them (FoodRules.layPieces), and the
-- steps' bounds; the mesh item ids are FoodMeshes' keys
local NAMES = table.freeze({
	Recipe = table.freeze({
		Rotations = "rotations",
		Plate = "plate",
		Drink = "drink",
		Stew = "stew",
		Sear = "sear",
		Held = "held",
		TabletTray = "tablet_tray",
		Finish = "finish",
	}),
	Kind = table.freeze({ Glass = "Glass", Plate = "Plate", Stew = "Stew", Meat = "Meat", Bottle = "Bottle" }),
	Item = table.freeze({ Tablet = "tablet", Tray = "tray" }),
	Food = table.freeze({
		Plated = "SteamedRice",
		Beer = "Beer",
		Stew = "KimchiJjigae",
		Meat = "Samgyeopsal",
		Soju = "Soju",
	}),
	Cut = "Thick",
	MeatClass = "Pork",
	Class = table.freeze({ Prompt = "ProximityPrompt", Weld = "WeldConstraint", Joint = "JointInstance" }),
	Half = 0.5, -- the share a drink is filled to, and a cut piece's share of its length
	Empty = 0,
	MaxBites = 8, -- bites tried before a plate is called unchanged
	MaxSips = 6, -- sips tried on a beer glass
	StewWaitS = 5, -- seconds until the moved pot's next spoonful falls
	SlackS = 3, -- seconds past a wait the client gets to show it
})

local PlayKitRecipesFood = {}

-- ---------------------------------------------------------------- shared steps

local function qualified(name: string): string
	return Names.Group.Food .. Names.GroupSep .. name
end

local function orderOf(item: string?): { string }
	local found = if item ~= nil then (FoodMeshes.Items :: any)[item] else nil
	return if found ~= nil then found.order else {}
end

-- the client's model of an entry (or slab) by name; extra names a stage to wait for (stage, notStage, timeoutS)
local function modelOf(ctx: Ctx, key: string, name: string, extra: { [string]: any }?): Snap
	local request: { [string]: any } = { kind = Names.Kind.Model, key = key, name = name }
	if extra ~= nil then
		for k, v in extra do
			request[k] = v
		end
	end
	return ctx.ask(request) :: any
end

local function describe(snap: Snap): string
	if not snap.found then
		return "no model (" .. tostring(snap.why) .. ")"
	end
	return string.format(
		"item %s stage %s, %d mesh parts",
		tostring(snap.item),
		tostring(snap.stage),
		Rules.meshParts(snap)
	)
end

local function heldSnap(w: PlayKitRecipeWorld.World): Snap?
	local held = PlayKitRecipeSnap.heldMeshed(w.character)
	return if held ~= nil then PlayKitRecipeSnap.take(held) else nil
end

local function attrOf(entry: Instance, name: string): any
	return entry:GetAttribute(name)
end

-- the hand picks an entry: ok, or the game's reason
local function pick(w: PlayKitRecipeWorld.World, entry: Instance): (boolean, string)
	local ok, why = w.call("handPick", w.character, w.key, entry.Name)
	return ok == true, tostring(why)
end

local function beerGlass(w: PlayKitRecipeWorld.World, fill: number): Instance
	return w.lay(R.BeerGlass, { [A.FoodKind] = NAMES.Kind.Glass, [A.FoodItem] = NAMES.Food.Beer, [A.Fill] = fill })
end

local function plate(w: PlayKitRecipeWorld.World): Instance
	return w.lay(R.Plate, {
		[A.FoodKind] = NAMES.Kind.Plate,
		[A.FoodItem] = NAMES.Food.Plated,
		[A.Level] = MODELS.Levels[1],
	})
end

-- a strip of meat on the grill through the hand's own acts: its new slab, or nil and why
local function meatOnGrill(w: PlayKitRecipeWorld.World): (BasePart?, string)
	local meat = w.lay(R.MeatPlate, {
		[A.FoodKind] = NAMES.Kind.Meat,
		[A.FoodItem] = NAMES.Food.Meat,
		[A.Class] = NAMES.Cut,
		[A.MeatClass] = NAMES.MeatClass,
		[Kit.Food.Table.PiecesAttribute] = Kit.Food.Table.PlatePieces,
	})
	local ok, why = pick(w, meat)
	if not ok then
		return nil, "the hand's pick of the meat plate was refused: " .. why
	end
	local spot = w.spotOf(PlayKitRecipeWorld.SpotKind.Grill)
	if spot == nil then
		return nil, "the table has no Grill spot"
	end
	local before = #w.slabs()
	local placed, placeWhy = w.call("handPlace", w.character, w.key, spot, w.grillAt())
	if placed ~= true then
		return nil, "the hand's place on the grill was refused: " .. tostring(placeWhy)
	end
	w.waitFor(function()
		return #w.slabs() > before
	end, Names.Timeout.Model)
	local slabs = w.slabs()
	return slabs[#slabs], "placed"
end

-- ---------------------------------------------------------------- the recipes

local function rotations(ctx: Ctx)
	local w = ctx.world()
	local glass = beerGlass(w, 1)
	local full = modelOf(ctx, w.key, glass.Name, nil)
	local liquid = Rules.partNamed(full, PART.Liquid)
	if liquid == nil then
		ctx.check("liquid_upright", false, "no shown " .. PART.Liquid .. ": " .. describe(full))
		return
	end
	local up, value = Rules.upright(liquid, 1)
	ctx.check("liquid_upright", up, string.format("%s's X axis world-Y component %.3f", PART.Liquid, value))
	w.set(glass, { [A.Fill] = NAMES.Half })
	local half = modelOf(ctx, w.key, glass.Name, { notStage = full.stage })
	local low = Rules.partNamed(half, PART.Liquid)
	local share = if low ~= nil then Rules.heightShare(low) else nil
	ctx.check(
		"liquid_shortens",
		share ~= nil and Rules.near(share, NAMES.Half, Names.Tolerance.Ratio),
		string.format(
			"Fill %.2f: %s X size over FullH %s (stage %s)",
			NAMES.Half,
			PART.Liquid,
			tostring(share),
			tostring(half.stage)
		)
	)
	local slab, why = meatOnGrill(w)
	if slab == nil then
		ctx.notRun("slab_cut", why)
		return
	end
	local before = modelOf(ctx, w.key, slab.Name, nil)
	local length = slab:GetAttribute(Grill.ATTR.Length)
	w.set(slab, { [Grill.ATTR.Length] = (if type(length) == "number" then length else 1) * NAMES.Half })
	task.wait(Names.Timeout.Paint)
	local after = modelOf(ctx, w.key, slab.Name, nil)
	local ok, evidence = Rules.shortenedAlong(before, after, 1)
	ctx.check("slab_cut_shortens", ok, "PieceLen halved on the slab (no scissors Tool): " .. evidence)
end

local function plateRecipe(ctx: Ctx)
	local w = ctx.world()
	local dish = plate(w)
	local first = modelOf(ctx, w.key, dish.Name, nil)
	ctx.check("meshed", first.found and first.item ~= nil and Rules.meshParts(first) > 0, describe(first))
	local order = orderOf(first.item)
	local picked, why = pick(w, dish)
	if not picked then
		ctx.notRun("eaten_steps_down", "the hand's pick of the plate was refused: " .. why)
	else
		local left = attrOf(dish, A.DishLeft)
		for _ = 1, NAMES.MaxBites do
			w.call("eat", w.character)
			task.wait(Names.Timeout.Settle)
			if attrOf(dish, A.DishLeft) ~= left or attrOf(dish, A.Level) ~= MODELS.Levels[1] then
				break
			end
		end
		local eaten = modelOf(ctx, w.key, dish.Name, { notStage = first.stage })
		ctx.check(
			"eaten_steps_down",
			Rules.steppedDown(order, first.stage, eaten.stage),
			string.format(
				"stage %s>%s, DishLeft %s, Level %s",
				tostring(first.stage),
				tostring(eaten.stage),
				tostring(attrOf(dish, A.DishLeft)),
				tostring(attrOf(dish, A.Level))
			)
		)
		w.call("drop", w.character)
	end
	-- a Plate flair replaces only the vessel (the plate), the food's parts stay
	local catalogue = require(ReplicatedStorage.DalbitShared.Catalogue) :: any
	local slotName: string? = nil
	for name, slot in catalogue.PartSlots do
		if slot.house == Kit.Profile.Flair.PLATE then
			slotName = name
		end
	end
	local id: string? = nil
	for _, item in catalogue.List do
		if id == nil and slotName ~= nil and item.slot == slotName then
			id = item.id
		end
	end
	if id == nil then
		ctx.notRun("flair_keeps_food", "the Catalogue has no item for the " .. Kit.Profile.Flair.PLATE .. " flair slot")
	else
		local before = modelOf(ctx, w.key, dish.Name, nil)
		local vessels0, food0 = 0, 0
		for _, p in before.parts do
			if p.vessel then
				vessels0 += 1
			elseif p.stages ~= nil then
				food0 += 1
			end
		end
		w.set(dish, { [A.FlairId] = id })
		task.wait(Names.Timeout.Paint)
		local after = modelOf(ctx, w.key, dish.Name, nil)
		local vessels1, food1 = 0, 0
		for _, p in after.parts do
			if p.vessel then
				vessels1 += 1
			elseif p.stages ~= nil then
				food1 += 1
			end
		end
		ctx.check(
			"flair_keeps_food",
			vessels0 > 0 and vessels1 == 0 and food1 == food0,
			string.format(
				"FlairId %s on the entry: vessel parts %d>%d, food mesh parts %d>%d",
				id,
				vessels0,
				vessels1,
				food0,
				food1
			)
		)
	end
	-- beyond the detail distance and back, it is still the meshed model
	local point = w.farPoint()
	if point == nil then
		ctx.notRun("stays_meshed_far", "no floor found past the detail distance")
		return
	end
	local near = modelOf(ctx, w.key, dish.Name, nil)
	w.goFar(point)
	task.wait(DETAIL.ScanSeconds * 2 + Names.Timeout.Settle)
	local far = modelOf(ctx, w.key, dish.Name, nil)
	w.comeBack()
	task.wait(DETAIL.ScanSeconds * 2 + Names.Timeout.Settle)
	local back = modelOf(ctx, w.key, dish.Name, nil)
	local plain = function(s: Snap): number
		return s.plain or 0
	end
	ctx.check(
		"stays_meshed_far",
		far.found
			and far.item == near.item
			and Rules.meshParts(far) > 0
			and back.found
			and back.item == near.item
			and Rules.meshParts(back) > 0
			and plain(back) <= plain(near),
		string.format("near: %s; far: %s; back: %s", describe(near), describe(far), describe(back))
	)
end

-- the held glass through its sips: each snapshot, stage and the check that no hidden part shows
local function sips(w: PlayKitRecipeWorld.World, order: { string }, limit: number): { Snap }
	local seen: { Snap } = {}
	local first = heldSnap(w)
	if first == nil then
		return seen
	end
	table.insert(seen, first)
	for _ = 1, limit do
		local ok = w.call("sip", w.character)
		task.wait(Names.Timeout.Settle)
		local now = heldSnap(w)
		if ok ~= true or now == nil then
			break
		end
		table.insert(seen, now)
		if now.stage == order[#order] then
			break
		end
	end
	return seen
end

local function drink(ctx: Ctx)
	local w = ctx.world()
	local glass = beerGlass(w, 1)
	local table0 = modelOf(ctx, w.key, glass.Name, nil)
	local order = orderOf(table0.item)
	local picked, why = pick(w, glass)
	if not picked then
		ctx.notRun("sips_step_down", "the hand's pick of the beer glass was refused: " .. why)
	else
		local seen = sips(w, order, NAMES.MaxSips)
		local stages, down, riding, hidden = {}, true, true, {}
		for i, s in seen do
			table.insert(stages, tostring(s.stage))
			for _, line in Rules.hiddenVisible(s, FoodMeshRules.showsAt) do
				table.insert(hidden, line)
			end
			if i > 1 then
				down = down and Rules.steppedDown(order, seen[i - 1].stage, s.stage)
				riding = riding and (Rules.riding(seen[i - 1], s, PART.Liquid, PART.Foam))
			end
		end
		ctx.check("sips_step_down", #seen > 1 and down, "held stages " .. table.concat(stages, ">"))
		ctx.check(
			"foam_rides_liquid",
			#seen > 1 and riding,
			"Liquid bottom fixed, top falls, Foam gap kept, over " .. #seen .. " snapshots"
		)
		ctx.check(
			"no_hidden_part_visible",
			#hidden == 0,
			if #hidden == 0 then "every hidden-stage part is at Transparency 1" else table.concat(hidden, "; ")
		)
		local last = seen[#seen]
		ctx.check(
			"empty_stage_held",
			last ~= nil and last.stage == order[#order],
			string.format("last held stage %s, empty stage %s", tostring(last and last.stage), tostring(order[#order]))
		)
		w.call("drop", w.character)
		local empty = modelOf(ctx, w.key, glass.Name, { stage = order[#order] })
		ctx.check(
			"empty_stage_on_table",
			empty.found and empty.stage == order[#order] and #Rules.hiddenVisible(empty, FoodMeshRules.showsAt) == 0,
			"put back: " .. describe(empty)
		)
	end
	-- a pour into an empty shot glass steps it up
	local bottle =
		w.lay(R.SojuBottle, { [A.FoodKind] = NAMES.Kind.Bottle, [A.FoodItem] = NAMES.Food.Soju, [A.Fill] = 1 })
	local shot =
		w.lay(R.SojuGlass, { [A.FoodKind] = NAMES.Kind.Glass, [A.FoodItem] = NAMES.Food.Soju, [A.Fill] = NAMES.Empty })
	local emptyShot = modelOf(ctx, w.key, shot.Name, nil)
	local took, bottleWhy = pick(w, bottle)
	if not took then
		ctx.notRun("pour_steps_up", "the hand's pick of the soju bottle was refused: " .. bottleWhy)
		return
	end
	local poured = w.call("pour", w.character, shot)
	local filled = modelOf(ctx, w.key, shot.Name, { notStage = emptyShot.stage })
	ctx.check(
		"pour_steps_up",
		poured == true and Rules.steppedDown(orderOf(emptyShot.item), filled.stage, emptyShot.stage),
		string.format(
			"pour %s, stage %s>%s, Fill %s",
			tostring(poured),
			tostring(emptyShot.stage),
			tostring(filled.stage),
			tostring(attrOf(shot, A.Fill))
		)
	)
end

local function stew(ctx: Ctx)
	local w = ctx.world()
	local pot = w.lay(
		R.StewPot,
		{ [A.FoodKind] = NAMES.Kind.Stew, [A.FoodItem] = NAMES.Food.Stew, [A.Level] = MODELS.Levels[1] }
	)
	local full = modelOf(ctx, w.key, pot.Name, nil)
	local order = orderOf(full.item)
	local picked, why = pick(w, pot)
	if not picked then
		ctx.notRun("spoon_steps_down", "the hand's pick of the stew pot was refused: " .. why)
		return
	end
	w.call("eat", w.character)
	local spooned = modelOf(ctx, w.key, pot.Name, { notStage = full.stage })
	ctx.check(
		"spoon_steps_down",
		Rules.steppedDown(order, full.stage, spooned.stage),
		string.format("stage %s>%s", tostring(full.stage), tostring(spooned.stage))
	)
	-- untouched: move StewAt back so one spoonful falls in StewWaitS, then wait for the client's restage
	local level, at = attrOf(pot, Stew.ATTR.Level), attrOf(pot, Stew.ATTR.At)
	if type(level) ~= "number" or type(at) ~= "number" then
		ctx.notRun(
			"simmer_steps_down",
			"the pot carries no " .. Stew.ATTR.Level .. " or " .. Stew.ATTR.At .. " after a spoonful"
		)
		return
	end
	local loss = Kit.Food.Stew.LossEvery
	local levelNow = level - (Workspace:GetServerTimeNow() - at) / loss
	local nextFall = (levelNow - (math.ceil(levelNow) - 1)) * loss
	w.set(pot, { [Stew.ATTR.At] = at - (nextFall - NAMES.StewWaitS) })
	local before = modelOf(ctx, w.key, pot.Name, nil)
	local after = modelOf(ctx, w.key, pot.Name, { notStage = before.stage, timeoutS = NAMES.StewWaitS + NAMES.SlackS })
	ctx.check(
		"simmer_steps_down",
		Rules.steppedDown(order, before.stage, after.stage),
		string.format(
			"StewAt moved so a spoonful falls in %ds: stage %s>%s",
			NAMES.StewWaitS,
			tostring(before.stage),
			tostring(after.stage)
		)
	)
end

local function sear(ctx: Ctx)
	local w = ctx.world()
	local slab, why = meatOnGrill(w)
	if slab == nil then
		ctx.notRun("colour_changes", why)
		return
	end
	local class = slab:GetAttribute(Grill.ATTR.Class)
	local times = Grill.times(if type(class) == "string" then class else NAMES.Cut, Kit.Food.Grill)
	local raw = modelOf(ctx, w.key, slab.Name, nil)
	local overlay = Rules.byRole(raw, "sear")
	local hiddenRaw = #overlay > 0
	for _, p in overlay do
		hiddenRaw = hiddenRaw and p.tr >= 1
	end
	ctx.check(
		"overlay_transparent_raw",
		hiddenRaw,
		string.format("%d sear parts at raw, all Transparency 1: %s", #overlay, tostring(hiddenRaw))
	)
	local tone = Rules.byRole(raw, "tone")[1]
	if tone == nil then
		ctx.notRun("colour_changes", "no tone part on the raw meat: " .. describe(raw))
		return
	end
	w.set(slab, { [Grill.ATTR.Secs] = times.browning * NAMES.Half })
	task.wait(Names.Timeout.Paint)
	local cooking = modelOf(ctx, w.key, slab.Name, nil)
	local ok, evidence = Rules.colourChanged(raw, cooking, tone.name)
	ctx.check("colour_changes", ok, "CookSecs written to half the browning time: " .. evidence)
	w.set(slab, { [Grill.ATTR.Secs] = (times.browning + times.done) * NAMES.Half })
	task.wait(Names.Timeout.Paint)
	local browned = modelOf(ctx, w.key, slab.Name, nil)
	local shown = 0
	for _, p in Rules.byRole(browned, "sear") do
		if p.tr < 1 then
			shown += 1
		end
	end
	ctx.check(
		"overlay_shows_when_browning",
		shown > 0,
		string.format("CookSecs between browning and done: %d sear parts below Transparency 1", shown)
	)
end

local function held(ctx: Ctx)
	local w = ctx.world()
	local dish = plate(w)
	local picked, why = pick(w, dish)
	if not picked then
		ctx.notRun("bite_swaps_stage", "the hand's pick of the plate was refused: " .. why)
	else
		local before = heldSnap(w)
		w.call("eat", w.character)
		task.wait(Names.Timeout.Settle)
		local after = heldSnap(w)
		if before == nil or after == nil then
			ctx.check(
				"bite_swaps_stage",
				false,
				"no meshed held copy " .. (if before == nil then "before" else "after") .. " the bite"
			)
		else
			local changed = Rules.sizesUnchanged(before, after)
			ctx.check(
				"bite_swaps_stage",
				before.stage ~= after.stage and #changed == 0,
				string.format(
					"held stage %s>%s, sizes changed: %s",
					tostring(before.stage),
					tostring(after.stage),
					if #changed == 0 then "none" else table.concat(changed, "; ")
				)
			)
		end
		w.call("drop", w.character)
	end
	local glass = beerGlass(w, 1)
	local took, glassWhy = pick(w, glass)
	if not took then
		ctx.notRun("copy_keeps_liquid_foam", "the hand's pick of the beer glass was refused: " .. glassWhy)
		return
	end
	local copy = PlayKitRecipeSnap.heldMeshed(w.character)
	local weldsBefore = 0
	if copy ~= nil then
		for _, d in copy:GetDescendants() do
			if d:IsA(NAMES.Class.Weld) or d:IsA(NAMES.Class.Joint) then
				weldsBefore += 1
			end
		end
	end
	local seen = sips(w, orderOf(if copy ~= nil then copy:GetAttribute(MESH.ItemAttribute) :: any else nil), 1)
	local weldsAfter = 0
	if copy ~= nil then
		for _, d in copy:GetDescendants() do
			if d:IsA(NAMES.Class.Weld) or d:IsA(NAMES.Class.Joint) then
				weldsAfter += 1
			end
		end
	end
	if #seen < 2 then
		ctx.check("copy_keeps_liquid_foam", false, "a sip gave no second snapshot of the held copy")
		return
	end
	local ok, evidence = Rules.riding(seen[1], seen[2], PART.Liquid, PART.Foam)
	ctx.check(
		"copy_keeps_liquid_foam",
		ok and weldsBefore == weldsAfter,
		evidence .. string.format("; joints %d>%d", weldsBefore, weldsAfter)
	)
end

local function tabletTray(ctx: Ctx)
	local food = Workspace:FindFirstChild(V.WorkspaceFolder)
	local tablets = if food ~= nil then food:FindFirstChild(Kit.Food.Table.TabletsFolder) else nil
	local tablet: Instance? = nil
	if tablets ~= nil then
		for _, d in tablets:GetDescendants() do
			if d:GetAttribute(MESH.ItemAttribute) == NAMES.Item.Tablet then
				tablet = d
				break
			end
		end
	end
	if tablet == nil then
		ctx.notRun(
			"tablet_screen",
			"no meshed tablet under Workspace." .. V.WorkspaceFolder .. "." .. Kit.Food.Table.TabletsFolder
		)
	else
		local reply = ctx.ask({ kind = Names.Kind.Gui, gui = Kit.Food.Tablet.GuiName })
		local drawn = 0
		for _, surface in (reply.surfaces :: any) or {} do
			if surface.enabled == true and surface.texts > 0 then
				drawn += 1
			end
		end
		ctx.check(
			"tablet_screen_draws",
			reply.found == true and drawn > 0,
			string.format("%d enabled %s SurfaceGuis with words", drawn, Kit.Food.Tablet.GuiName)
		)
		local prompt: Instance? = nil
		for _, d in (tablet :: Instance):GetDescendants() do
			if d:IsA(NAMES.Class.Prompt) and d.Name == Kit.Food.Table.PromptName then
				prompt = d
			end
		end
		ctx.check(
			"tablet_menu_prompt",
			prompt ~= nil,
			if prompt ~= nil
				then (prompt :: Instance):GetFullName()
				else "no " .. Kit.Food.Table.PromptName .. " under the tablet model"
		)
	end
	local tray: Instance? = nil
	for _, d in Workspace:GetDescendants() do
		if d:GetAttribute(MESH.ItemAttribute) == NAMES.Item.Tray then
			tray = d
			break
		end
	end
	if tray == nil then
		ctx.notRun(
			"tray_carries_and_welds",
			"no meshed tray is in the world now (a server carries one while an order is delivered)"
		)
		return
	end
	local snap = PlayKitRecipeSnap.take(tray :: Instance)
	local carried = false
	for _, d in Workspace:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("Weld") then
			local joint = d :: any
			local a, b = joint.Part0, joint.Part1
			if a ~= nil and b ~= nil and (a:IsDescendantOf(tray :: Instance) ~= b:IsDescendantOf(tray :: Instance)) then
				carried = true
			end
		end
	end
	ctx.check(
		"tray_carries_and_welds",
		Rules.meshParts(snap) > 0 and carried,
		string.format(
			"%s: %d mesh parts, joined to its carrier: %s",
			(tray :: Instance):GetFullName(),
			Rules.meshParts(snap),
			tostring(carried)
		)
	)
end

local function finish(ctx: Ctx)
	local w = ctx.world()
	local api = require(ServerScriptService.DalbitProfile.ProfileApi) :: any
	local read = api.read(w.player)
	if read == nil then
		ctx.notRun("owner_holds_mesh", "the player's profile is not loaded here")
		return
	end
	local owned: { string } = {}
	for key in FoodMeshes.Finishes do
		if read.owns(key) == true then
			table.insert(owned, key)
		end
	end
	table.sort(owned)
	if #owned == 0 then
		ctx.notRun(
			"owner_holds_mesh",
			"the player owns no chopsticks finish and ProfileApi has no item grant: the Profile owner needs a test-place grant (an item id to a player)"
		)
		return
	end
	local dish = plate(w)
	local picked, why = pick(w, dish)
	if not picked then
		ctx.notRun("owner_holds_mesh", "the hand's pick of the plate was refused: " .. why)
		return
	end
	for _, key in owned do
		local meshName = ((FoodMeshes.Finishes :: any)[key].meshes[1]).name
		local found = false
		for _, d in w.character:GetDescendants() do
			if d:IsA("MeshPart") and d.Name == meshName then
				found = true
			end
		end
		ctx.check(
			"owner_holds_" .. key,
			found,
			string.format("%s owned: the held pair has a MeshPart %s (the finish must be equipped)", key, meshName)
		)
	end
	w.call("drop", w.character)
end

function PlayKitRecipesFood.recipes(): { { name: string, run: (Ctx) -> () } }
	local N = NAMES.Recipe
	return {
		{ name = qualified(N.Rotations), run = rotations },
		{ name = qualified(N.Plate), run = plateRecipe },
		{ name = qualified(N.Drink), run = drink },
		{ name = qualified(N.Stew), run = stew },
		{ name = qualified(N.Sear), run = sear },
		{ name = qualified(N.Held), run = held },
		{ name = qualified(N.TabletTray), run = tabletTray },
		{ name = qualified(N.Finish), run = finish },
	}
end

return table.freeze(PlayKitRecipesFood)
