--!strict
-- LaserPlanFallbacks: each stretch's fallbacks, their contract LaserPlan's header: the earlier stretches' layers of the
-- same index, latest first, each refitted to the layer's budget, and a groove's or build's hero's own shape in each
-- other neighbour group (none for a hero that takes every laser, LaserPlanLayers.everyLaser), and a drop accent's
-- last fallback its hero's shape on the accent's own lasers (brief 76 item 4: the hero's own shape stands in for its
-- family). Allocation: each stretch's lists. State: none.
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserPlanFallbacks. Mirror of
-- studio/club/client/Show/Laser/LaserPlanFallbacks.luau. Test: studio/club/tests/show/laser_engine.luau.
local EnergyStep = require("./EnergyStep")
local LaserDraw = require("./LaserDraw")
local LaserFit = require("./LaserFit")
local LaserPlanLayers = require("./LaserPlanLayers")
local LaserScore = require("./LaserScore")

type Rig = LaserDraw.Rig
type Layer = LaserDraw.Layer
type Engine = LaserDraw.Engine
type Pool = LaserFit.Pool

local STEP = EnergyStep.Step

local LaserPlanFallbacks = {}

-- the fitting rule (LaserFit) and the layers (LaserPlanLayers)
local whole, groupsFrom, within = LaserFit.whole, LaserFit.groupsFrom, LaserFit.within
local everyLaser, heroBudget, budgeted =
	LaserPlanLayers.everyLaser, LaserPlanLayers.heroBudget, LaserPlanLayers.budgeted

-- a layer's fallbacks: the earlier layers (latest first) in another shape, each refitted to the budget (within pool,
-- count lasers, beams beams) in this layer's colour, level and index, one beam per laser in a calm layer or for a roof
-- shape (heroBudget); those that fit none left out
local function fallbacksFor(
	rig: Rig,
	layer: Layer,
	seen: { Layer },
	pool: Pool?,
	count: number,
	beams: number,
	calm: boolean
): { Layer }
	local out: { Layer } = {}
	for _, before in seen do
		local found = rig.members[LaserDraw.key(before.level, before.shape)]
		if before.shape ~= layer.shape and found ~= nil then
			local members = within(found, pool)
			local one = calm or whole(found.level, found.shape)
			local fallback = budgeted(rig, found, members, count, beams, layer.colour, layer.bright, layer.index, one)
			if fallback ~= nil then
				table.insert(out, fallback)
			end
		end
	end
	return table.freeze(out)
end

-- notes a layer as the latest seen: each shape once, latest first
local function note(seen: { Layer }, layer: Layer)
	for k, before in seen do
		if before.shape == layer.shape then
			table.remove(seen, k)
			break
		end
	end
	table.insert(seen, 1, layer)
end

-- each stretch's fallbacks (the header), budgeted by what its layer was meant to light: a hero its phase's budget (a
-- drop's hero the cap less its accent's beams), an accent its own beams
-- a groove's or build's layer's own shape in each other neighbour group alone, from the one after place round (the
-- header)
local function otherGroups(rig: Rig, layer: Layer, place: number, count: number, beams: number, out: { Layer })
	local found = rig.members[LaserDraw.key(layer.level, layer.shape)]
	local order = rig.layout.groupOrder
	for j = 1, #order - 1 do
		local members = within(found, groupsFrom(rig.layout, place + j, 1))
		local other =
			budgeted(rig, found, members, count, beams, layer.colour, layer.bright, layer.index, layer.oneBeam)
		if other ~= nil then
			table.insert(out, other)
		end
	end
end

-- an accent's fallbacks with its hero's shape last, on the accent's own lasers within its beams (the header): a thin
-- same-family accent whose own shape lights none of its lasers in a frame shows the hero's shape there. None for a
-- hero of the accent's shape or a whole-core hero (its accent takes the lasers the hero's core leaves)
local function heroStandIn(rig: Rig, accent: Layer, hero: Layer, beams: number, fallbacks: { Layer }): { Layer }
	local found = rig.members[LaserDraw.key(hero.level, hero.shape)]
	if found == nil or hero.shape == accent.shape or whole(hero.level, hero.shape) then
		return fallbacks
	end
	local own: Pool = {}
	for _, i in accent.members do
		own[i] = true
	end
	local members = within(found, own)
	local standIn = budgeted(
		rig,
		found,
		members,
		#accent.members,
		beams,
		accent.colour,
		accent.bright,
		accent.index,
		hero.oneBeam
	)
	if standIn == nil then
		return fallbacks
	end
	local out = table.clone(fallbacks)
	table.insert(out, standIn)
	return table.freeze(out)
end

local function fallbacksOf(
	engine: Engine,
	score: LaserScore.Score,
	pools: { [number]: Pool },
	places: { [number]: number }
)
	local rig = engine.rig
	local heroes: { Layer }, accents: { Layer } = {}, {}
	local between = engine.between
	if between ~= nil then
		note(heroes, between)
	end
	for k, step in engine.steps do
		local slot = score.slots[k]
		local hero, accent = step.hero, step.accent
		local accentBeams = 0
		if accent ~= nil then
			local found = rig.members[LaserDraw.key(accent.level, accent.shape)]
			accentBeams = #accent.members * math.max(1, found.perEmitter)
			-- an accent's fallbacks keep off the hero's lasers, so drawing one never overwrites the hero
			local free: Pool = {}
			for _, i in rig.layout.order do
				free[i] = true
			end
			if hero ~= nil then
				for _, i in hero.members do
					free[i] = nil
				end
			end
			local fallbacks = fallbacksFor(rig, accent, accents, free, #accent.members, accentBeams, false)
			if hero ~= nil then
				fallbacks = heroStandIn(rig, accent, hero, accentBeams, fallbacks)
			end
			step.accentFallbacks = fallbacks
			if #accent.members > 0 then
				note(accents, accent)
			end
		end
		if hero ~= nil then
			local found = rig.members[LaserDraw.key(hero.level, hero.shape)]
			local pool = pools[k]
			local _, count, beams = heroBudget(rig, slot, found, pool)
			local calm = EnergyStep.ofPhase(slot.phase) == STEP.Calm
			local fallbacks = fallbacksFor(rig, hero, heroes, pool, count, beams - accentBeams, calm)
			local place = places[k]
			if place ~= nil and not everyLaser(rig, slot, hero.level) then
				fallbacks = table.clone(fallbacks)
				otherGroups(rig, hero, place, count, beams, fallbacks)
				table.freeze(fallbacks)
			end
			step.heroFallbacks = fallbacks
			if #hero.members > 0 then
				note(heroes, hero)
			end
		end
	end
end

LaserPlanFallbacks.fallbacksOf = fallbacksOf

return table.freeze(LaserPlanFallbacks)
