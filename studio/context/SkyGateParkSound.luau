--!strict
-- SKY GATE's park's sound (brief 67; docs/detail-notes/67/sky-garden-move.md section 5 item 2): Kit.Sound.Outdoor's
-- garden zones placed from the park page (DalbitContext.SkyGateParkPlan, PlaceNames.SkyGateParkPlan), built by the
-- context build (Build5o.context) into the context's folder, so every context swap rebuilds it.
--   Wind    along each open edge's guard line (the page's EDGES)
--   Water   over the pool (POOL.rect) and at the stepping stones' middle (STONES' mean centre)
--   Garden  over the planting inside the guard (GUARD.rect) less the deck (DECK.rect): birds by day, insects at night
-- Points are spread `far` apart (Kit.Audio.spread) in the park's own terms, SOUND_Z over the park's floor (the datum,
-- z 0) or over the deck (DECK.rise) where they stand on it, and each is taken into the world through the page's FRAME
-- (BuildingFrame.plateToWorld), so the turned park's carriers stand where its plan puts them.
-- The Model SkyGateParkSound.Model holds per zone a Model <PlaceNames.SoundPrefix><zone> (Atomic, so a player streams
-- in with the emitters it feeds) with a hidden carrier per point and one player per sound wired to every emitter of
-- the zone (Kit.Audio). The garden's birds and insects run through their own faders, tagged for
-- ReplicatedStorage.DalbitSky.DayNight with the day or night they play in (SkyNames.DaySound's values, which that
-- client compares) and the seconds they ease over (Kit.Atmosphere.DayNight's sound and fade); each client sets them by
-- the hour. With no park page in the context it builds nothing and warns.
--   SkyGateParkSound.Model                        the built Model's name
--   SkyGateParkSound.ZONES                        the zones, in build order
--   SkyGateParkSound.points(park) -> { [zone]: { Point } }   each zone's park-local points { x, y, z }
--   SkyGateParkSound.build(folder) -> Model?      the Model, built into folder, or nil without a page
-- Types: Park (the part of the park page read here), Point.
-- Mirror of studio/context/SkyGateParkSound.luau in the project folder (ServerStorage.DalbitContext.SkyGateParkSound).
local DalbitBuild = script.Parent.Parent.DalbitBuild
local Kit = require(DalbitBuild.Kit)
local BuildingFrame = require(DalbitBuild.BuildingFrame)
local PlaceNames = require(DalbitBuild.PlaceNames)

local O = Kit.Sound.Outdoor
local DN = Kit.Atmosphere.DayNight
local EAR = Kit.Detail.SOUND_Z
-- the values a DayNight fader's sound attribute takes: SkyNames.DaySound's, copied since ReplicatedStorage.DalbitSky is
-- not in the offline context build (build_mock_test's mock ReplicatedStorage holds only DalbitShared and DalbitFood)
local DAY_SOUND = table.freeze({ day = "day", night = "night" })

local SkyGateParkSound = {}

SkyGateParkSound.Model = "SkyGateParkSound"
SkyGateParkSound.ZONES = table.freeze({ "Wind", "Water", "Garden" })

export type Point = { number }
type Rect = { x0: number, y0: number, x1: number, y1: number }
export type Park = {
	FRAME: BuildingFrame.Frame,
	GUARD: { rect: Rect },
	DECK: { rect: Rect, rise: number },
	POOL: { rect: Rect },
	STONES: { { c: { x: number, y: number } } },
	EDGES: { { axis: string, line: number, a0: number, a1: number } },
}
-- an edge along plan y (its line a plan x): the page's axis value, UpdraftRules.Axis.Y's, copied since
-- ReplicatedStorage.DalbitPlayer is not in the offline context build (build_mock_test's mock, as DAY_SOUND)
local AXIS_Y = "y"

local function list(r: Rect): { number }
	return { r.x0, r.y0, r.x1, r.y1 }
end

local function within(r: Rect, x: number, y: number): boolean
	return x >= r.x0 and x <= r.x1 and y >= r.y0 and y <= r.y1
end

function SkyGateParkSound.points(park: Park): { [string]: { Point } }
	local deck = park.DECK
	-- the ear's height over the floor at (x, y): the deck's top on the deck
	local function lift(points: { Point }): { Point }
		for _, p in points do
			if within(deck.rect, p[1], p[2]) then
				p[3] += deck.rise
			end
		end
		return points
	end
	local wind: { Point } = {}
	for _, e in park.EDGES do
		local run = if e.axis == AXIS_Y then { e.line, e.a0, e.line, e.a1 } else { e.a0, e.line, e.a1, e.line }
		for _, p in Kit.Audio.spread(run, O.Wind.far, EAR) do
			table.insert(wind, p)
		end
	end
	local water: { Point } = Kit.Audio.spread(list(park.POOL.rect), O.Water.far, EAR)
	local stones = park.STONES
	if #stones > 0 then
		local sx, sy = 0, 0
		for _, s in stones do
			sx += s.c.x
			sy += s.c.y
		end
		table.insert(water, { sx / #stones, sy / #stones, EAR })
	end
	local garden: { Point } = {}
	for _, p in Kit.Audio.spread(list(park.GUARD.rect), O.Garden.far, EAR) do
		if not within(deck.rect, p[1], p[2]) then
			table.insert(garden, p)
		end
	end
	return { Wind = lift(wind), Water = lift(water), Garden = garden }
end

-- the park page in this context, or nil (warned) without one
local function page(): Park?
	local found = script.Parent:FindFirstChild(PlaceNames.SkyGateParkPlan)
	if found == nil or not found:IsA("ModuleScript") then
		warn(
			"SkyGateParkSound: no "
				.. PlaceNames.SkyGateParkPlan
				.. " in "
				.. script.Parent:GetFullName()
				.. ", so SKY GATE's park has no sound"
		)
		return nil
	end
	return require(found) :: Park
end

function SkyGateParkSound.build(folder: Instance): Model?
	local park = page()
	if park == nil then
		return nil
	end
	local points = SkyGateParkSound.points(park)
	local root = Instance.new("Model")
	root.Name = SkyGateParkSound.Model
	for _, name in SkyGateParkSound.ZONES do
		local zone = O[name]
		local m, flush = Kit.chunk(PlaceNames.SoundPrefix .. name)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local emitters = {}
		for i, p in points[name] do
			-- the park-local point in the world, then in Kit.world's terms (the site's frame), where the carrier is built
			local wx, wy, wz = BuildingFrame.plateToWorld(park.FRAME, p[1], p[2], p[3])
			local sx, sy, sz = BuildingFrame.worldToPlate(Kit.Site, wx, wy, wz)
			local _, e = Kit.Audio.carrier(m, name .. "_" .. i, { sx, sy }, sz, zone)
			table.insert(emitters, e)
		end
		for _, key in zone.sounds do
			local _, out = Kit.Audio.chain(m, key, zone)
			if key == zone.day or key == zone.night then
				out:SetAttribute(DN.sound, if key == zone.day then DAY_SOUND.day else DAY_SOUND.night)
				out:SetAttribute(DN.fade, zone.fade)
				out:AddTag(DN.tag)
			end
			for _, e in emitters do
				Kit.Audio.wire(m, out, e)
			end
		end
		flush(root)
	end
	root.Parent = folder
	return root
end

return table.freeze(SkyGateParkSound)
