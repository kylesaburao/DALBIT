--!strict
-- The street soundscape's rules (brief 34 item 3), pure: no Roblox API, the plan and helpers passed in, so the offline
-- tests (studio/sound/tests/streetsound.luau) drive it. Plan points are {x, y, z}: x east, y north, z the plan height
-- (DistrictPlan.GROUND_Z plus the height above the street), as Kit.Audio.carrier takes them.
--   StreetSoundRules.zoneOf(plan, x, y)        -- the street zone (StreetSoundNames.Zone) a plan point is in: the
--                                              -- sunken market's rect, the moon pool's (PLAZAS.pool), a street's or
--                                              -- a sidewalk's (Street); nil off the street
--   StreetSoundRules.points(plan, spread, spacing, ear) -- each zone's points: the market spread over SUNKEN.rect and
--                                              -- the stalls' centres at its floor, the pool spread over PLAZAS.pool at
--                                              -- the street, the street bed and the sirens spread along every street
--                                              -- (STREETS) over the road; street points in another zone are left out.
--                                              -- spread is Kit.Audio.spread's shape, spacing each zone's, ear the
--                                              -- emitters' height above their floor (Kit.Detail.SOUND_Z)
--   StreetSoundRules.cells(points, size)       -- the points grouped by the size x size plan cell they fall in, in
--                                              -- key order: {key, points}
--   StreetSoundRules.sirenDelay(every, draw)   -- seconds to the next siren: draw(lo, hi) over every's bounds
--   StreetSoundRules.sirenPick(count, draw)    -- which of count siren sets plays (1..count)
--   StreetSoundRules.walkRel(t, offset, cycle, start) -- seconds since a node's walk phase began at time t (negative
--                                              -- before it in the cycle), as CarModel.phase measures it
--   StreetSoundRules.crossingCue(rel, green, amber, steady, flashHz) -- the beat a crossing is on at rel and its cue
--                                              -- (StreetSoundNames.Cue): through the walk's green a tick every steady
--                                              -- seconds, the first one the chime; through its flash (from green to
--                                              -- amber, the amber's end) a beep at each lamp change, flashHz flashes a
--                                              -- second; nil outside both. Flash beats are negative, so they never
--                                              -- meet a green beat.
-- ModuleScript at ReplicatedStorage.DalbitSound.StreetSoundRules. Mirror of studio/sound/client/StreetSoundRules.luau
-- in the project folder.
local Names = require("./StreetSoundNames")

local Z = Names.Zone
local CUE = Names.Cue

export type Rect = { number }
export type Point = { number }
export type Plan = {
	GROUND_Z: number,
	LEVELS: { street: number },
	STREETS: { { rect: Rect } },
	SIDEWALKS: { Rect },
	PLAZAS: { pool: Rect },
	SUNKEN: { rect: Rect, z: number, stalls: { Rect } },
	GROUND: { road_z: number },
}
export type Spread = (r: Rect, spacing: number, z: number) -> { Point }
export type Draw = (lo: number, hi: number) -> number
export type Cell = { key: string, points: { Point } }

local StreetSoundRules = {}

local function inside(r: Rect, x: number, y: number): boolean
	return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4]
end

function StreetSoundRules.zoneOf(plan: Plan, x: number, y: number): string?
	if inside(plan.SUNKEN.rect, x, y) then
		return Z.Market
	elseif inside(plan.PLAZAS.pool, x, y) then
		return Z.Pool
	end
	for _, st in plan.STREETS do
		if inside(st.rect, x, y) then
			return Z.Street
		end
	end
	for _, r in plan.SIDEWALKS do
		if inside(r, x, y) then
			return Z.Street
		end
	end
	return nil
end

-- points spread along every street over the road, those in the street's own zone only
local function alongStreets(plan: Plan, spread: Spread, spacing: number, z: number): { Point }
	local out = {}
	for _, st in plan.STREETS do
		for _, p in spread(st.rect, spacing, z) do
			if StreetSoundRules.zoneOf(plan, p[1], p[2]) == Z.Street then
				table.insert(out, p)
			end
		end
	end
	return out
end

function StreetSoundRules.points(
	plan: Plan,
	spread: Spread,
	spacing: { [string]: number },
	ear: number
): { [string]: { Point } }
	local gz = plan.GROUND_Z
	local sunken = gz + plan.SUNKEN.z + ear
	local stalls: { Point } = {}
	for _, r in plan.SUNKEN.stalls do
		table.insert(stalls, { (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, sunken })
	end
	local road = gz + plan.GROUND.road_z + ear
	return {
		[Z.Market] = spread(plan.SUNKEN.rect, spacing[Z.Market], sunken),
		[Z.Stalls] = stalls,
		[Z.Pool] = spread(plan.PLAZAS.pool, spacing[Z.Pool], gz + plan.LEVELS.street + ear),
		[Z.Street] = alongStreets(plan, spread, spacing[Z.Street], road),
		[Z.Siren] = alongStreets(plan, spread, spacing[Z.Siren], road),
	}
end

function StreetSoundRules.cells(points: { Point }, size: number): { Cell }
	local byKey: { [string]: Cell } = {}
	local out: { Cell } = {}
	for _, p in points do
		local key = math.floor(p[1] / size) .. Names.Separator .. math.floor(p[2] / size)
		local cell = byKey[key]
		if cell == nil then
			cell = { key = key, points = {} }
			byKey[key] = cell
			table.insert(out, cell)
		end
		table.insert(cell.points, p)
	end
	table.sort(out, function(a: Cell, b: Cell): boolean
		return a.key < b.key
	end)
	return out
end

function StreetSoundRules.sirenDelay(every: { number }, draw: Draw): number
	return draw(every[1], every[2])
end

function StreetSoundRules.sirenPick(count: number, draw: Draw): number
	return math.clamp(math.floor(draw(1, count + 1)), 1, count)
end

function StreetSoundRules.walkRel(t: number, offset: number, cycle: number, start: number): number
	return (t - offset) % cycle - start
end

function StreetSoundRules.crossingCue(
	rel: number,
	green: number,
	amber: number,
	steady: number,
	flashHz: number
): (number?, string?)
	if rel >= 0 and rel < green then
		local beat = math.floor(rel / steady)
		return beat, if beat == 0 then CUE.Chime else CUE.Tick
	elseif rel >= green and rel < amber then
		return -1 - math.floor(2 * rel * flashHz), CUE.Flash
	end
	return nil, nil
end

return table.freeze(StreetSoundRules)
