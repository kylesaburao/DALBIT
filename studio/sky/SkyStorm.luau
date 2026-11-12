--!strict
-- The storm and the misty dawn on the server (brief 34; docs/detail-notes/b5-features-design.md items 7, 8, 10 and
-- 11): ServerScriptService.DalbitSky.Sky decides the showers and calls this at every reconcile of the rain; this
-- module publishes what the clients need beyond the rain's level (ReplicatedStorage.DalbitSky.RainLevel, unchanged).
-- Values in ReplicatedStorage.DalbitSky.WeatherConfig; names in SkyNames.
--   SkyStorm.world(Kit, Plan, CP) -- the WeatherWorld Configuration's values, which Sky publishes on SkySync before
--                                 -- it parents it: Origin (the plate's centre, through the building frame
--                                 -- Kit.Building, at the cloud deck's top, ContextPlan CLOUDS.top, a site height),
--                                 -- East and North (the plate's +x and +y as world unit vectors), Height (the
--                                 -- deck's top to its base), StreetTop (the deck's base as a world height: below it
--                                 -- is the street), Ground (ContextPlan GROUND_Z as a world height) and ReduceMotion
--                                 -- (the player attribute Kit.Motion.ReduceMotion names)
--   SkyStorm.isStorm(seed, cycle) -- whether cycle `cycle`'s automatic shower is a storm (StormPlan.isStorm at
--                                 -- Storm.chance), `seed` the server's first CycleStart (fixed)
--   SkyStorm.start(deps) -> Storm -- deps: SkySync (`config`), Sky's `put`, the storm plan's `seed` (the first
--                                 -- CycleStart) and `level(now)`, the rain's level on SkySync. Then
--     storm.follow(now, want, level) -- at each reconcile: `want` the shower that should be in force (nil for dry)
--                                 -- (its start `s`) with whether it is a storm, `level` the level shown. SkySync's Storm
--                                 -- follows the wanted shower once it has started (false before), and stays while a
--                                 -- storm fades out until dry; while it rains in a
--                                 -- dark night (NightDark) MistNight is set to the night count (NightCount), so that
--                                 -- night's dawn rises misty; while Storm is true the flashes of StormPlan.flashes are
--                                 -- scheduled Storm.lookahead seconds ahead
--     storm.stop()                -- cancels the flashes scheduled
-- A flash, at its time, is dropped while Storm is false or the level is under Storm.minLevel; else FlashStrength
-- (its plan strength times the level) is written first and FlashAt (its planned server time) second, in one frame,
-- for the clients' sky flash and bolt (SkyCycle, Lightning) and the thunder (DalbitSound).
-- ModuleScript at ServerScriptService.DalbitSky.SkyStorm. Mirror of studio/sky/SkyStorm.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local StormPlan = require(ReplicatedStorage.DalbitSky.StormPlan)
local WeatherConfig = require(ReplicatedStorage.DalbitSky.WeatherConfig)

-- the modules passed in, typed from their fixed places (types only; Sky requires them)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanApi = typeof(require(ServerStorage.DalbitBuild.Plan))
type ContextPlanApi = typeof(require(ServerStorage.DalbitContext.ContextPlan))

local ATTR = N.Attr
local S = WeatherConfig.Storm

local SkyStorm = {}

export type Want = { s: number, storm: boolean }
export type Deps = {
	config: Configuration,
	put: (name: string, value: any) -> (),
	seed: number,
	level: (now: number) -> number,
}
export type Storm = {
	follow: (now: number, want: Want?, level: number) -> (),
	stop: () -> (),
}

function SkyStorm.world(Kit: KitApi, Plan: PlanApi, CP: ContextPlanApi): { [string]: any }
	local C = CP.CLOUDS
	local half = Plan.PLATE / 2
	local frame = Kit.Building
	local east: Vector3 = BuildingFrame.toWorldVector(frame, 1, 0, 0)
	local north: Vector3 = BuildingFrame.toWorldVector(frame, 0, 1, 0)
	local cx, _, cz = BuildingFrame.plateToWorld(frame, half, half, 0)
	local origin = Vector3.new(cx, Kit.world(0, 0, C.top).Y, cz)
	local base: Vector3 = Kit.world(0, 0, C.base)
	local ground: Vector3 = Kit.world(0, 0, CP.GROUND_Z)
	assert(C.top > C.base, "ContextPlan.CLOUDS: top is not above base")
	return {
		Origin = origin,
		East = east.Unit,
		North = north.Unit,
		Height = C.top - C.base,
		StreetTop = base.Y,
		Ground = ground.Y,
		ReduceMotion = Kit.Motion.ReduceMotion,
	}
end

function SkyStorm.isStorm(seed: number, cycle: number): boolean
	return StormPlan.isStorm(seed, cycle, S.chance)
end

function SkyStorm.start(deps: Deps): Storm
	local config, put = deps.config, deps.put
	local scheduled = -math.huge -- server time up to which the flashes are scheduled
	local pending: { [thread]: true } = {}

	local function fire(flash: StormPlan.Flash)
		if config:GetAttribute(ATTR.Storm) ~= true then
			return -- the storm ended before this flash: it never comes
		end
		local level = deps.level(flash.at)
		if level < S.minLevel then
			return -- the storm's first or last moments: no lightning
		end
		put(ATTR.FlashStrength, flash.strength * level)
		put(ATTR.FlashAt, flash.at)
	end

	local function schedule(now: number)
		local to = now + S.lookahead
		for _, flash in StormPlan.flashes(deps.seed, math.max(scheduled, now), to, S) do
			local thread: thread
			thread = task.delay(math.max(0, flash.at - now), function()
				pending[thread] = nil
				fire(flash)
			end)
			pending[thread] = true
		end
		scheduled = to
	end

	local function follow(now: number, want: Want?, level: number)
		local storm = config:GetAttribute(ATTR.Storm) == true
		if want ~= nil and want.s <= now then
			storm = want.storm
		elseif level <= 0 then
			storm = false
		end
		if storm ~= (config:GetAttribute(ATTR.Storm) == true) then
			put(ATTR.Storm, storm)
		end
		if level > 0 and config:GetAttribute(ATTR.NightDark) == true then
			local night = config:GetAttribute(ATTR.NightCount)
			if type(night) == "number" and config:GetAttribute(ATTR.MistNight) ~= night then
				put(ATTR.MistNight, night)
			end
		end
		if storm then
			schedule(now)
		else
			scheduled = now
		end
	end

	local function stop()
		for thread in pending do
			task.cancel(thread)
		end
		table.clear(pending)
	end

	return { follow = follow, stop = stop }
end

return table.freeze(SkyStorm)
