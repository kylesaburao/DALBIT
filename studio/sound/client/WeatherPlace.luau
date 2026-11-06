--!strict
-- Where a point is, for the weather sounds (brief 34 items 4 and 6): ProfileAreas' area for a world point, from the
-- boxes the server publishes on ReplicatedStorage.SoundSync.Weather.Areas (ServerScriptService.DalbitSound
-- .WeatherSound), tried in their Order. The boxes are read once, on the first call that finds them; until the server
-- has published them every point is unplaced. Under the Seoul stadium's roof is the rain's own rule (the sky's
-- DryZoneLive, brief 42 answer 129): no box, since the areas there also hold the site's open air.
--   WeatherPlace.new(soundSync) -> Place
--   place.areaAt(p) -> (area, ready)  the area's name (WeatherSoundNames.Area) or nil outside every box, and whether
--                                     the boxes were there to ask (false: not published yet, the area is nil)
--   place.roofedAt(p) -> boolean      whether p is under the stadium's roof, where the rain doesn't fall
-- ModuleScript at ReplicatedStorage.DalbitSound.WeatherPlace. Mirror of studio/sound/client/WeatherPlace.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DryZoneLive = require("../DalbitSky/DryZoneLive")
local N = require("./WeatherSoundNames")

-- the profile's place helper's type from its static path; the runtime require below waits for it by name
type ProfileAreasT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileAreas))
local ProfileAreas =
	require(ReplicatedStorage:WaitForChild(N.Profile.Folder):WaitForChild(N.Profile.Areas)) :: ProfileAreasT

export type Box = { area: string, min: Vector3, max: Vector3 }
export type Place = {
	areaAt: (p: Vector3) -> (string?, boolean),
	roofedAt: (p: Vector3) -> boolean,
}

local WeatherPlace = {}

-- the published boxes in their order, or nil while there are none; a box missing its values is left out, warned
local function read(soundSync: Instance): { Box }?
	local weather = soundSync:FindFirstChild(N.Inst.Weather)
	local areas = if weather ~= nil then weather:FindFirstChild(N.Inst.Areas) else nil
	if areas == nil then
		return nil
	end
	local list: { { order: number, box: Box } } = {}
	for _, c in areas:GetChildren() do
		local order, min, max = c:GetAttribute(N.Attr.Order), c:GetAttribute(N.Attr.Min), c:GetAttribute(N.Attr.Max)
		if type(order) == "number" and typeof(min) == "Vector3" and typeof(max) == "Vector3" then
			table.insert(list, { order = order, box = { area = c.Name, min = min, max = max } })
		else
			warn("DalbitSound.WeatherPlace: area " .. c.Name .. " lacks its Order, Min or Max; it is left out")
		end
	end
	table.sort(list, function(a, b)
		return a.order < b.order
	end)
	local boxes: { Box } = {}
	for i, entry in list do
		boxes[i] = entry.box
	end
	return boxes
end

function WeatherPlace.new(soundSync: Instance): Place
	local boxes: { Box }? = nil
	local function areaAt(p: Vector3): (string?, boolean)
		if boxes == nil then
			boxes = read(soundSync)
			if boxes == nil then
				return nil, false
			end
		end
		return ProfileAreas.areaOf(p, boxes), true
	end
	local roof = DryZoneLive.new("DalbitSound.WeatherPlace")
	local function roofedAt(p: Vector3): boolean
		return roof.dry(p.X, p.Y, p.Z)
	end
	return { areaAt = areaAt, roofedAt = roofedAt }
end

return table.freeze(WeatherPlace)
