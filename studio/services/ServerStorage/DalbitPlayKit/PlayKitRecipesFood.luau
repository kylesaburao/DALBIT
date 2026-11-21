--!strict
-- The food recipes of the PlayKit's play recipes (PlayKitRecipe; brief 83 item 5): one recipe per checklist item of the
-- food mesh runtime switch's Play (brief 72, docs/detail-notes/72/runtime-switch.md section 1). Each takes the player's
-- steps through PlayKitRecipeWorld (seat, lay a dish, pick, bite, sip, pour, cut, walk away) and reads the result from live
-- state: the model a client built (PlayKitRecipeSnap over PlayKitRecipeAsk), a held copy's parts, entry attributes and
-- instances. A meshed model carries Kit.Food.Mesh.ItemAttribute and StageAttribute. Registered by recipes(), under the group
-- PlayKitRecipeNames.Group.Food ("food"):
--   food.rotations   a drink's Liquid stands upright and its height (X size) follows Fill (half a drink, half of FullH); a
--                    grilled strip cut at its middle (the SCISSORS Tool's Cut) shortens its meat along the pivot's X only
--   food.plate       a laid plate is meshed (MeshParts); eating steps its stage down; a Plate flair (FlairId) drops only
--                    the vessel parts; with the player beyond the detail distance and back it is still the meshed model
--   food.drink       sips step a held beer glass down its fill stages, Foam riding the Liquid (bottom fixed, foam-to-top
--                    gap kept) and no hidden-stage part below Transparency 1; put back empty it shows its empty stage; a
--                    pour into an empty shot glass steps its stage up
--   food.stew        a spoonful steps the pot's stage down; with the pot's StewAt moved so one spoonful falls in
--                    StewWaitS, the untouched pot steps down by itself (the restage at changeAt)
--   food.sear        a grilled strip's meat changes colour as it cooks and its sear overlay parts stay fully transparent
--                    until the browning time (real cooking, Kit.Food.Grill's BrowningAt seconds)
--   food.held        a bite swaps a held morsel's stage with no part size changing; a held beer glass keeps its Liquid and
--                    Foam in place (bottom fixed, foam on the top) through a sip, its joints kept
--   food.tablet_tray the tablet's SurfaceGui draws words and its MENU prompt is there; a tray in the world is meshed and
--                    joined to its carrier: a tray already carried is read, else the player orders a drink through the
--                    client's real Order remote and the recipe waits (Timeout.Delivery) for the staff to carry its tray
--                    (NOT RUN when the order is refused or no tray appears in that time)
--   food.finish      a chopsticks finish worn at the table (a FlairId in Settings/<key>) shows as mesh parts in the held
--                    pair (NOT RUN when none is worn: no live path grants and equips an owner-only item)
-- Not the game's own path, but for the tray's order: a dish is laid as a TableItems entry (no order and delivery), the Plate flair is a FlairId on
-- the entry (no equipped cosmetic), and a bite, sip or pour is the live Eat's call (EatCall, no HandServer checks).
-- Values: Kit.Food (Eat, Detail, Mesh, Models, Stew, Grill, Table, Tablet), FoodSides.NAME, FoodMeshes (item order,
-- Finishes), FoodMeshRules (showsAt, ROLE), FoodModelKit.PART, Stew.ATTR, Grill.ATTR. Server only, Play only.
-- Test: the judgements are tests/playkit_recipe_rules.luau's; the steps are proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipesFood. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesFood.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitRecipeCtx = require("./PlayKitRecipeCtx")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRecipeRules = require("./PlayKitRecipeRules")
local PlayKitRecipeSnap = require("./PlayKitRecipeSnap")
local PlayKitRecipeWorld = require("./PlayKitRecipeWorld")

local Catalogue = require(ReplicatedStorage.DalbitShared.Catalogue)
local FoodMeshes = require(ReplicatedStorage.DalbitFood.FoodMeshes)
local FoodMeshRules = require(ReplicatedStorage.DalbitFood.FoodMeshRules)
local FoodModelKit = require(ReplicatedStorage.DalbitFood.FoodModelKit)
local FoodSides = require(ReplicatedStorage.DalbitFood.FoodSides)
local Grill = require(ReplicatedStorage.DalbitFood.Grill)
local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local Stew = require(ReplicatedStorage.DalbitFood.Stew)

local Names = PlayKitRecipeNames
local Rules = PlayKitRecipeRules
local EAT, DETAIL, MESH, MODELS = Kit.Food.Eat, Kit.Food.Detail, Kit.Food.Mesh, Kit.Food.Models
local A = DETAIL.Attr
local PART = FoodModelKit.PART
local R = FoodSides.NAME
local ROLE = FoodMeshRules.ROLE

type Ctx = PlayKitRecipeCtx.Ctx
type Snap = PlayKitRecipeRules.ModelSnap
type World = PlayKitRecipeWorld.World

-- the recipes' names, the entries' attribute values the game's own writers give them (FoodRules.layPieces), the live Eat's
-- calls and the steps' bounds; the mesh item ids are FoodMeshes' keys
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
	Call = table.freeze({ Pick = "handPick", Place = "handPlace", Eat = "eatHeld", Drop = "drop", Pour = "pour" }),
	Kind = table.freeze({ Glass = "Glass", Plate = "Plate", Stew = "Stew", Meat = "Meat", Bottle = "Bottle" }),
	Item = table.freeze({ Tablet = "tablet", Tray = "tray" }),
	Food = table.freeze({
		Plated = "Japchae",
		Beer = "Beer", -- also the menu item the tray recipe orders: a drink, the kitchen's quickest class (no cook step)
		Stew = "KimchiJjigae",
		Meat = "Samgyeopsal",
		Soju = "Soju",
	}),
	Cut = "Thick",
	MeatClass = "Pork",
	Half = 0.5, -- the share a drink is filled to, and the point of a strip a cut is made at
	Empty = 0,
	MaxBites = 8, -- bites tried before a plate is called unchanged
	MaxSips = 6, -- sips tried on a beer glass
	JointsWaitS = 2, -- seconds a carried tray is given to show the weld to its carrier
	StewWaitS = 5, -- seconds until the moved pot's next spoonful falls
	SlackS = 3, -- seconds past a wait the client gets to show it
	FarWaitS = 1, -- seconds past the client's scan a far model is read
})

local PlayKitRecipesFood = {}

-- ---------------------------------------------------------------- shared steps

local function qualified(name: string): string
	return Names.Group.Food .. Names.GroupSep .. name
end

local function orderOf(item: string?): { string }
	local found = if item ~= nil then FoodMeshes.Items[item] else nil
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
	return ctx.askModel(request)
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

local function heldSnap(w: World): Snap?
	local held = PlayKitRecipeSnap.heldMeshed(w.character)
	return if held ~= nil then PlayKitRecipeSnap.take(held) else nil
end

-- the hand picks an entry: ok, or the game's reason and where the player stood against the entry
local function pick(w: World, entry: Instance): (boolean, string)
	local ok, why = w.call(NAMES.Call.Pick, w.character, w.key, entry.Name)
	if ok == true then
		return true, tostring(why)
	end
	return false, tostring(why) .. " (" .. w.reachNote(entry) .. ")"
end

local function bite(w: World)
	w.call(NAMES.Call.Eat, w.character)
	task.wait(Names.Timeout.Settle)
end

local function beerGlass(w: World, fill: number): Instance
	return w.lay(R.BeerGlass, { [A.FoodKind] = NAMES.Kind.Glass, [A.FoodItem] = NAMES.Food.Beer, [A.Fill] = fill })
end

local function plate(w: World): Instance
	return w.lay(R.Plate, {
		[A.FoodKind] = NAMES.Kind.Plate,
		[A.FoodItem] = NAMES.Food.Plated,
		[A.Level] = MODELS.Levels[1],
	})
end

-- a strip of meat on the grill through the hand's own acts: its new slab, or nil and why
local function meatOnGrill(w: World): (BasePart?, string)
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
	local placed, placeWhy = w.call(NAMES.Call.Place, w.character, w.key, spot, w.grillAt())
	if placed ~= true then
		return nil, "the hand's place on the grill was refused: " .. tostring(placeWhy)
	end
	if not w.waitFor(function()
		return #w.slabs() > before
	end, Names.Timeout.Model) then
		return nil, "no slab appeared on the grill after the place"
	end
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
	else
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
	end
	local slab, why = meatOnGrill(w)
	if slab == nil then
		ctx.notRun("slab_cut_shortens", why)
		return
	end
	local before = modelOf(ctx, w.key, slab.Name, nil)
	local cut, cutWhy = w.cutStrip(tostring(slab:GetAttribute(Grill.ATTR.Id)), NAMES.Half)
	if not cut then
		ctx.notRun("slab_cut_shortens", "the scissors' Cut was refused: " .. cutWhy)
		return
	end
	task.wait(Names.Timeout.Paint)
	local after = modelOf(ctx, w.key, slab.Name, nil)
	local ok, evidence = Rules.shortenedAlong(before, after, 1)
	ctx.check("slab_cut_shortens", ok, "cut at " .. NAMES.Half .. " of the strip: " .. evidence)
end

-- the vessel parts and the food's mesh parts of a snapshot
local function countParts(snap: Snap): (number, number)
	local vessels, food = 0, 0
	for _, p in snap.parts do
		if p.vessel then
			vessels += 1
		elseif p.stages ~= nil then
			food += 1
		end
	end
	return vessels, food
end

-- a flair's id for the Plate slot: the first Catalogue item of the slot whose house part is the Plate flair
local function plateFlair(): string?
	local slotName: string? = nil
	for name, slot in Catalogue.PartSlots do
		if slot.house == Kit.Profile.Flair.PLATE then
			slotName = name
		end
	end
	if slotName == nil then
		return nil
	end
	for _, item in Catalogue.List do
		if item.slot == slotName then
			return item.id
		end
	end
	return nil
end

local function plateRecipe(ctx: Ctx)
	local w = ctx.world()
	local dish = plate(w)
	local first = modelOf(ctx, w.key, dish.Name, nil)
	ctx.check("meshed", first.found and first.item ~= nil and Rules.meshParts(first) > 0, describe(first))
	local picked, why = pick(w, dish)
	if not picked then
		ctx.notRun("eaten_steps_down", "the hand's pick of the plate was refused: " .. why)
	else
		local left = dish:GetAttribute(A.DishLeft)
		for _ = 1, NAMES.MaxBites do
			bite(w)
			if dish:GetAttribute(A.DishLeft) ~= left or dish:GetAttribute(A.Level) ~= MODELS.Levels[1] then
				break
			end
		end
		local eaten = modelOf(ctx, w.key, dish.Name, { notStage = first.stage })
		ctx.check(
			"eaten_steps_down",
			Rules.steppedDown(orderOf(first.item), first.stage, eaten.stage),
			string.format(
				"stage %s>%s, DishLeft %s, Level %s",
				tostring(first.stage),
				tostring(eaten.stage),
				tostring(dish:GetAttribute(A.DishLeft)),
				tostring(dish:GetAttribute(A.Level))
			)
		)
		w.clearHand()
	end
	-- a Plate flair replaces only the vessel (the plate); the food's parts stay
	local id = plateFlair()
	if id == nil then
		ctx.notRun("flair_keeps_food", "the Catalogue has no item for the " .. Kit.Profile.Flair.PLATE .. " flair slot")
	else
		local vessels0, food0 = countParts(modelOf(ctx, w.key, dish.Name, nil))
		w.set(dish, { [A.FlairId] = id })
		task.wait(Names.Timeout.Paint)
		local vessels1, food1 = countParts(modelOf(ctx, w.key, dish.Name, nil))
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
	-- beyond the detail distance and back, it is still the meshed model (the sitting's grace outlasts the trip)
	local point = w.farPoint()
	if point == nil then
		ctx.notRun("stays_meshed_far", "no floor found past the detail distance")
		return
	end
	local near = modelOf(ctx, w.key, dish.Name, nil)
	w.goFar(point)
	task.wait(DETAIL.ScanSeconds + NAMES.FarWaitS)
	local far = modelOf(ctx, w.key, dish.Name, nil)
	w.comeBack()
	local back = modelOf(ctx, w.key, dish.Name, nil)
	local function stays(s: Snap): boolean
		return s.found and s.item == near.item and Rules.meshParts(s) > 0 and (s.plain or 0) <= (near.plain or 0)
	end
	ctx.check(
		"stays_meshed_far",
		near.found and stays(far) and stays(back),
		string.format("near: %s; far: %s; back: %s", describe(near), describe(far), describe(back))
	)
end

-- the held glass through its sips: a snapshot before the first and after each, stopping at the empty stage
local function sips(w: World, order: { string }, limit: number): { Snap }
	local seen: { Snap } = {}
	local first = heldSnap(w)
	if first == nil then
		return seen
	end
	table.insert(seen, first)
	for _ = 1, limit do
		local ok = w.call(NAMES.Call.Eat, w.character)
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
	-- a served glass stands on its seat's Drink spot, which a pick frees for the put back
	local _, standWhy = w.standOnDrinkSpot(glass)
	local table0 = modelOf(ctx, w.key, glass.Name, nil)
	local order = orderOf(table0.item)
	local emptyStage = order[#order]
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
				-- the empty stage has no liquid or foam to ride
				if s.stage ~= emptyStage then
					riding = riding and (Rules.riding(seen[i - 1], s, PART.Liquid, PART.Foam))
				end
			end
		end
		ctx.check("sips_step_down", #seen > 1 and down, "held stages " .. table.concat(stages, ">"))
		ctx.check(
			"foam_rides_liquid",
			#seen > 1 and riding,
			"Liquid bottom fixed, top falls, foam-to-top gap kept, over " .. #seen .. " snapshots"
		)
		ctx.check(
			"no_hidden_part_visible",
			#hidden == 0,
			if #hidden == 0 then "every hidden-stage part is at Transparency 1" else table.concat(hidden, "; ")
		)
		local last = seen[#seen]
		ctx.check(
			"empty_stage_held",
			last ~= nil and last.stage == emptyStage,
			string.format(
				"last held stage %s, empty stage %s",
				tostring(if last ~= nil then last.stage else nil),
				tostring(emptyStage)
			)
		)
		-- put back as the hand's own Place (a carried glass is a tool, which the drop refuses), onto the spot the game's
		-- put back picks: the Drink spot the glass stood on. A glass with no spot of its own finds none at a grill
		-- table (each spot holds a glass), so the check is not run
		local back, backWhy = w.putBack()
		if not back then
			w.clearHand()
			ctx.notRun(
				"empty_stage_on_table",
				"the game has no spot to set the glass on: " .. backWhy .. " (" .. standWhy .. ")"
			)
		else
			-- the entry's name is read now: a lay under another table's folder may have renamed it
			local empty = modelOf(ctx, w.key, glass.Name, { stage = emptyStage })
			ctx.check(
				"empty_stage_on_table",
				empty.found and empty.stage == emptyStage and #Rules.hiddenVisible(empty, FoodMeshRules.showsAt) == 0,
				string.format("put back (%s), entry %s, %s: %s", backWhy, glass.Name, standWhy, describe(empty))
			)
		end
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
	local poured = w.call(NAMES.Call.Pour, w.character, shot)
	local filled = modelOf(ctx, w.key, shot.Name, { notStage = emptyShot.stage })
	ctx.check(
		"pour_steps_up",
		poured == true and Rules.steppedDown(orderOf(emptyShot.item), filled.stage, emptyShot.stage),
		string.format(
			"pour %s, stage %s>%s, Fill %s",
			tostring(poured),
			tostring(emptyShot.stage),
			tostring(filled.stage),
			tostring(shot:GetAttribute(A.Fill))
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
	local spooned = modelOf(ctx, w.key, pot.Name, { notStage = full.stage })
	ctx.check(
		"spoon_steps_down",
		Rules.steppedDown(order, full.stage, spooned.stage),
		string.format("stage %s>%s", tostring(full.stage), tostring(spooned.stage))
	)
	w.clearHand()
	-- untouched: move StewAt back so one spoonful falls in StewWaitS, then wait for the client's restage
	local level, at = pot:GetAttribute(Stew.ATTR.Level), pot:GetAttribute(Stew.ATTR.At)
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
	local placedAt = os.clock()
	local class = slab:GetAttribute(Grill.ATTR.Class)
	local browning = Grill.times(if type(class) == "string" then class else NAMES.Cut, Kit.Food.Grill).browning
	local raw = modelOf(ctx, w.key, slab.Name, nil)
	local overlay = Rules.byRole(raw, ROLE.Sear)
	local hiddenRaw = #overlay > 0
	for _, p in overlay do
		hiddenRaw = hiddenRaw and p.tr >= 1
	end
	ctx.check(
		"overlay_transparent_raw",
		hiddenRaw,
		string.format("%d sear parts at raw, all Transparency 1: %s", #overlay, tostring(hiddenRaw))
	)
	local tone = Rules.byRole(raw, ROLE.Tone)[1]
	if tone == nil then
		ctx.notRun("colour_changes", "no tone part on the raw meat: " .. describe(raw))
	else
		task.wait(math.max(0, browning * NAMES.Half - (os.clock() - placedAt)))
		local ok, evidence = Rules.colourChanged(raw, modelOf(ctx, w.key, slab.Name, nil), tone.name)
		ctx.check("colour_changes", ok, "half the browning time cooked: " .. evidence)
	end
	task.wait(math.max(0, browning - (os.clock() - placedAt)) + Names.Timeout.Paint)
	local shown = 0
	for _, p in Rules.byRole(modelOf(ctx, w.key, slab.Name, nil), ROLE.Sear) do
		if p.tr < 1 then
			shown += 1
		end
	end
	ctx.check(
		"overlay_shows_when_browning",
		shown > 0,
		string.format("%d sear parts below Transparency 1 after the %ds browning time", shown, browning)
	)
end

-- the joints a model's parts have to anything outside it
local function jointsOutside(model: Instance): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			for _, joint in d:GetJoints() do
				local a: BasePart?, b: BasePart? = nil, nil
				if joint:IsA("WeldConstraint") or joint:IsA("JointInstance") then
					a, b = joint.Part0, joint.Part1
				end
				if a ~= nil and b ~= nil and a:IsDescendantOf(model) ~= b:IsDescendantOf(model) then
					n += 1
				end
			end
		end
	end
	return n
end

local function jointCount(copy: Instance): number
	local n = 0
	for _, d in copy:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
			n += 1
		end
	end
	return n
end

local function held(ctx: Ctx)
	local w = ctx.world()
	local dish = plate(w)
	local picked, why = pick(w, dish)
	if not picked then
		ctx.notRun("bite_swaps_stage", "the hand's pick of the plate was refused: " .. why)
	else
		local before = heldSnap(w)
		bite(w)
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
		w.clearHand()
	end
	local glass = beerGlass(w, 1)
	local took, glassWhy = pick(w, glass)
	local copy = if took then PlayKitRecipeSnap.heldMeshed(w.character) else nil
	if copy == nil then
		ctx.notRun(
			"copy_keeps_liquid_foam",
			"no meshed held beer glass: pick refused or the copy is not meshed (" .. glassWhy .. ")"
		)
		return
	end
	local itemId = copy:GetAttribute(MESH.ItemAttribute)
	local jointsBefore = jointCount(copy)
	local seen = sips(w, orderOf(if type(itemId) == "string" then itemId else nil), 1)
	if #seen < 2 then
		ctx.check("copy_keeps_liquid_foam", false, "a sip gave no second snapshot of the held copy")
		return
	end
	local ok, evidence = Rules.riding(seen[1], seen[2], PART.Liquid, PART.Foam)
	local jointsAfter = jointCount(copy)
	ctx.check(
		"copy_keeps_liquid_foam",
		ok and jointsBefore == jointsAfter,
		evidence .. string.format("; joints %d>%d", jointsBefore, jointsAfter)
	)
end

local function tabletTray(ctx: Ctx)
	local food = Workspace:FindFirstChild(EAT.WorkspaceFolder)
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
			"tablet_screen_draws",
			"no meshed tablet under Workspace." .. EAT.WorkspaceFolder .. "." .. Kit.Food.Table.TabletsFolder
		)
	else
		local gui = ctx.askGui({ kind = Names.Kind.Gui, gui = Kit.Food.Tablet.GuiName })
		ctx.check(
			"tablet_screen_draws",
			gui.found and gui.drawn > 0,
			string.format("%d enabled %s SurfaceGuis with words", gui.drawn, Kit.Food.Tablet.GuiName)
		)
		local prompt: Instance? = nil
		for _, d in tablet:GetDescendants() do
			if d:IsA("ProximityPrompt") and d.Name == Kit.Food.Table.PromptName then
				prompt = d
			end
		end
		ctx.check(
			"tablet_menu_prompt",
			prompt ~= nil,
			if prompt ~= nil
				then prompt:GetFullName()
				else "no " .. Kit.Food.Table.PromptName .. " under the tablet model"
		)
	end
	-- a meshed tray in the world now: the staff carry one from the pass to the table
	local function meshedTray(): Instance?
		for _, d in Workspace:GetDescendants() do
			if d:GetAttribute(MESH.ItemAttribute) == NAMES.Item.Tray then
				return d
			end
		end
		return nil
	end
	local tray = meshedTray()
	if tray == nil then
		local w = ctx.world()
		local ordered = ctx.order({
			kind = Names.Kind.Order,
			key = w.key,
			items = { [NAMES.Food.Beer] = Names.Order.Count },
			seq = Names.Order.Seq,
		})
		if not ordered.taken then
			ctx.notRun(
				"tray_carries_and_welds",
				string.format(
					"the %s order at %s was not taken (sent %s, answered %s): the game tells the player why",
					NAMES.Food.Beer,
					w.key,
					tostring(ordered.sent),
					tostring(ordered.answered)
				)
			)
			return
		end
		-- the tray is in the world from the pass's pickup to the table's set-down: watch for it as it is parented
		local arrived: Instance? = nil
		local connection = Workspace.DescendantAdded:Connect(function(d: Instance)
			if arrived == nil and d:GetAttribute(MESH.ItemAttribute) == NAMES.Item.Tray then
				arrived = d
			end
		end)
		w.waitFor(function()
			return arrived ~= nil
		end, Names.Timeout.Delivery)
		connection:Disconnect()
		tray = arrived or meshedTray()
	end
	if tray == nil then
		ctx.notRun(
			"tray_carries_and_welds",
			string.format(
				"the %s order was taken but no meshed tray was carried in %ds (no staff free to carry it, or the tray is not meshed)",
				NAMES.Food.Beer,
				Names.Timeout.Delivery
			)
		)
		return
	end
	local carried = tray
	-- the grip's weld is made as the tray is parented: give it a moment
	ctx.world().waitFor(function()
		return carried.Parent == nil or jointsOutside(carried) > 0
	end, NAMES.JointsWaitS)
	if carried.Parent == nil then
		ctx.notRun("tray_carries_and_welds", "the tray was set down and removed before it could be read")
		return
	end
	local meshParts, joints = Rules.meshParts(PlayKitRecipeSnap.take(carried)), jointsOutside(carried)
	ctx.check(
		"tray_carries_and_welds",
		meshParts > 0 and joints > 0,
		string.format("%s: %d mesh parts, %d joints to its carrier", carried:GetFullName(), meshParts, joints)
	)
end

local function finish(ctx: Ctx)
	local w = ctx.world()
	local worn: string? = nil
	for _, entry in w.settings() do
		local flair = entry:GetAttribute(A.FlairId)
		if worn == nil and type(flair) == "string" and FoodMeshes.Finishes[flair] ~= nil then
			worn = flair
		end
	end
	local found = if worn ~= nil then FoodMeshes.Finishes[worn] else nil
	if worn == nil or found == nil then
		ctx.notRun(
			"owner_holds_mesh",
			"no chopsticks finish is worn at this table (no FlairId of FoodMeshes.Finishes in Settings/"
				.. w.key
				.. "): an owner-only item needs a test-place grant and equip bridge from the Profile owner"
		)
		return
	end
	local picked, why = pick(w, plate(w))
	if not picked then
		ctx.notRun("owner_holds_mesh", "the hand's pick of the plate was refused: " .. why)
		return
	end
	local meshName = found.meshes[1].name
	local holds = false
	for _, d in w.character:GetDescendants() do
		if d:IsA("MeshPart") and d.Name == meshName then
			holds = true
		end
	end
	ctx.check(
		"owner_holds_" .. worn,
		holds,
		string.format("%s worn at the table: the held pair has a MeshPart %s", worn, meshName)
	)
end

function PlayKitRecipesFood.recipes(): { PlayKitRecipeCtx.Recipe }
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
