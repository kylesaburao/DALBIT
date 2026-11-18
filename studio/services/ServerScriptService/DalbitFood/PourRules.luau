--!strict
-- The rules of pouring, spilling, the swig and the water bottle (part of Eat; brief 22 item 43, brief 31 B1): pure Luau
-- on plain values, no Roblox API and no requires, driven by the offline tests (tests/drinks.luau). Every number is cfg's
-- (Kit.Food.Pour, passed in). EatDrinks runs the acts on them.
--
-- A pour is analytic: it stores its start, the glass's and the bottle's fill then, and the rates its recipes give, so
-- its state at any moment is computed, not stepped. The glass fills at 1 / FillTime a second; the bottle drains at the
-- glass's rate times GlassShots / BottleShots (a full shot glass costs a soju bottle one of its shots). Past full the
-- glass stays full and the bottle keeps draining; SpillAfter seconds past full the pour spills and ends. A bottle that
-- runs dry ends it first, with no spill.
--
--   PourRules.ACT     the drinks acts that Interact does not name (their Kit.Food.Eat.Gaps keys)
--   PourRules.JOB     the job kinds the drinks post (C6: Service.KIND's values, FoodBus.postJob's first argument)
--   PourRules.WHY     the reasons the drinks acts give beside Interact's and EatNames.WHY's
--   PourRules.HOOK    the optional world functions a runtime may set later (EatDrinks' setHooks takes these keys; poured
--       is called at a pour's end with (char, target), a glass entry or a diner: FoodHooks.poured)
--   PourRules.MODULE  the module names the drinks' runtime glue looks up (EatDrinkWorld)
--   PourRules.byRecipe(map, recipe) -> number       map[recipe], else map.Default
--   PourRules.start(now, glassFill, bottleFill, glassRecipe, bottleRecipe, cfg) -> Pour
--   PourRules.at(pour, now, cfg) -> PourState       { glassFill, bottleFill, poured, spilled, ended }
--   PourRules.endsAt(pour, cfg) -> number           when the pour ends by itself (a spill or a dry bottle)
--   PourRules.mix(glassItem, glassFill, bottleItem, cfg) -> string?   what the glass holds after a pour: soju and beer
--       make somaek whichever went in first
--   PourRules.dropsIn(shotItem, shotFill, glassItem, glassFill, cfg) -> boolean   a full shot of a SomaekFrom drink
--       dropped into a glass holding SomaekInto makes somaek (brief 37 answer 63)
--   PourRules.sipsKey(recipe, item, waterItem, waterKey?) -> string?   the Kit.Food.Eat.Sips key a glass sips by: waterKey
--       while it holds water (the place's cup is one model whatever it holds, answer 74), else its recipe
--   PourRules.isStraight(wasStraight, glassItem, glassFill, bottleItem) -> boolean   whether the glass holds one drink
--       unmixed after a pour: an empty glass takes the bottle's drink straight; more of the same keeps it as it was;
--       anything else poured in mixes it
--   PourRules.draw(bottleFill, shots, bottleRecipe, cfg) -> number?   a bottle's fill after `shots` of its pours (a swig,
--       a splash), nil when it is empty
--   PourRules.servings(before, after) -> number     the share of a full glass one sip drank
--   PourRules.isChaser(lastShotAt, now, window) -> boolean   a water sip within `window` seconds of an alcoholic one
--   PourRules.measure(item, glassRecipe, share, straight, cfg) -> number   a sip's servings of its item, for C5's
--       weighing (Tipsy.shotsFor): a straight glass of an item of cfg.Volume.ByVolume counts by volume, `share` of the
--       glass's GlassShots over the shot glass's (cfg.Volume.ShotGlass), so a beer glass of straight soju is that many
--       shots; a mixed glass and any other item are `share`
-- Types: Cfg, Volume, Pour, PourState.
local PourRules = {}

PourRules.ACT = table.freeze({
	pourBegin = "pourBegin",
	pourEnd = "pourEnd",
	swig = "swig",
	douse = "douse",
	stewWater = "stewWater",
})

PourRules.JOB = table.freeze({
	WipeSpill = "WipeSpill",
	ReplaceWater = "ReplaceWater",
})

PourRules.WHY = table.freeze({
	notPouring = "notPouring",
	noGlass = "noGlass",
	ownGlass = "ownGlass",
	notWater = "notWater",
	otherTable = "otherTable",
	noFlare = "noFlare",
	noStew = "noStew",
	unwired = "unwired",
	noMix = "noMix",
})

PourRules.HOOK = table.freeze({
	postJob = "postJob",
	noteSpill = "noteSpill",
	douse = "douse",
	stewWater = "stewWater",
	laySpill = "laySpill",
	clearSpill = "clearSpill",
	drink = "drink",
	chaser = "chaser",
	poured = "poured",
})

PourRules.MODULE = table.freeze({
	Player = "DalbitPlayer", -- ReplicatedStorage.DalbitPlayer, which holds Tipsy (C5)
	Tipsy = "Tipsy",
	Spots = "Spots",
	Hand = "Hand",
	DropRules = "DropRules", -- the spill's table (DropPlace)
})

-- Kit.Food.Pour.Volume: the glass recipe one shot fills, and the items that count by volume (MenuData's item ids)
export type Volume = {
	ShotGlass: string,
	ByVolume: { [string]: boolean },
}

-- Kit.Food.Pour's values the rules read
export type Cfg = {
	Volume: Volume,
	FillTime: { [string]: number },
	SpillAfter: number,
	GlassShots: { [string]: number },
	BottleShots: { [string]: number },
	SomaekFrom: { [string]: boolean },
	SomaekInto: string,
	SomaekItem: string,
}

-- a running pour, as of its start
export type Pour = {
	start: number,
	glassFill: number,
	bottleFill: number,
	glassRate: number, -- glass fill a second
	bottleRate: number, -- bottle fill a second
}

-- a pour at a moment: the fills, the glass fill poured so far (spilt drink aside), whether it spilled, whether it ended
export type PourState = {
	glassFill: number,
	bottleFill: number,
	poured: number,
	spilled: boolean,
	ended: boolean,
}

function PourRules.byRecipe(map: { [string]: number }, recipe: string?): number
	local v = if recipe ~= nil then map[recipe] else nil
	if v == nil then
		v = map.Default
	end
	assert(v ~= nil, "PourRules: the map has no Default")
	return v
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

function PourRules.start(
	now: number,
	glassFill: number,
	bottleFill: number,
	glassRecipe: string?,
	bottleRecipe: string?,
	cfg: Cfg
): Pour
	local glassRate = 1 / PourRules.byRecipe(cfg.FillTime, glassRecipe)
	local shareOfBottle = PourRules.byRecipe(cfg.GlassShots, glassRecipe)
		/ PourRules.byRecipe(cfg.BottleShots, bottleRecipe)
	return {
		start = now,
		glassFill = clamp01(glassFill),
		bottleFill = clamp01(bottleFill),
		glassRate = glassRate,
		bottleRate = glassRate * shareOfBottle,
	}
end

-- seconds after the start: the glass full, the spill, the bottle dry
local function marks(p: Pour, cfg: Cfg): (number, number, number)
	local full = (1 - p.glassFill) / p.glassRate
	local dry = p.bottleFill / p.bottleRate
	return full, full + cfg.SpillAfter, dry
end

function PourRules.endsAt(p: Pour, cfg: Cfg): number
	local _, spill, dry = marks(p, cfg)
	return p.start + math.min(spill, dry)
end

function PourRules.at(p: Pour, now: number, cfg: Cfg): PourState
	local full, spill, dry = marks(p, cfg)
	local t = math.max(0, now - p.start)
	local stop = math.min(spill, dry)
	local run = math.min(t, stop)
	local glassFill = clamp01(p.glassFill + p.glassRate * math.min(run, full))
	return {
		glassFill = glassFill,
		bottleFill = clamp01(p.bottleFill - p.bottleRate * run),
		poured = glassFill - p.glassFill,
		spilled = spill <= dry and t >= spill,
		ended = t >= stop,
	}
end

-- an empty glass takes the bottle's drink; soju into beer, or beer into soju, makes somaek; any other glass keeps what
-- it holds
function PourRules.mix(glassItem: string?, glassFill: number, bottleItem: string?, cfg: Cfg): string?
	if glassItem == nil or glassFill <= 0 then
		return bottleItem
	end
	if bottleItem ~= nil then
		local sojuIntoBeer = glassItem == cfg.SomaekInto and cfg.SomaekFrom[bottleItem] == true
		local beerIntoSoju = bottleItem == cfg.SomaekInto and cfg.SomaekFrom[glassItem] == true
		if sojuIntoBeer or beerIntoSoju then
			return cfg.SomaekItem
		end
	end
	return glassItem
end

function PourRules.dropsIn(
	shotItem: string?,
	shotFill: number,
	glassItem: string?,
	glassFill: number,
	cfg: Cfg
): boolean
	return shotItem ~= nil
		and cfg.SomaekFrom[shotItem] == true
		and shotFill >= 1
		and glassItem == cfg.SomaekInto
		and glassFill > 0
end

function PourRules.sipsKey(recipe: string?, item: string?, waterItem: string, waterKey: string?): string?
	if item == waterItem and waterKey ~= nil then
		return waterKey
	end
	return recipe
end

function PourRules.isStraight(wasStraight: boolean, glassItem: string?, glassFill: number, bottleItem: string?): boolean
	if glassItem == nil or glassFill <= 0 then
		return true
	end
	return wasStraight and bottleItem == glassItem
end

-- fills are whole steps of 1 / pours (as Interact.pour), so repeated draws land exactly on 0
function PourRules.draw(bottleFill: number, shots: number, bottleRecipe: string?, cfg: Cfg): number?
	if bottleFill <= 0 then
		return nil
	end
	local n = PourRules.byRecipe(cfg.BottleShots, bottleRecipe)
	return math.max(0, math.floor(bottleFill * n + 0.5) - shots) / n
end

function PourRules.servings(before: number, after: number): number
	return math.max(0, before - after)
end

function PourRules.isChaser(lastShotAt: number?, now: number, window: number): boolean
	return lastShotAt ~= nil and now - lastShotAt >= 0 and now - lastShotAt <= window
end

function PourRules.measure(item: string?, glassRecipe: string?, share: number, straight: boolean, cfg: Cfg): number
	if not straight or item == nil or cfg.Volume.ByVolume[item] ~= true then
		return share
	end
	local shot = PourRules.byRecipe(cfg.GlassShots, cfg.Volume.ShotGlass)
	return share * PourRules.byRecipe(cfg.GlassShots, glassRecipe) / shot
end

return table.freeze(PourRules)
