--!strict
-- Where a point is, for the weather sounds (brief 34 items 4 and 6): ProfileAreas' area for a world point, from the
-- boxes the server publishes on ReplicatedStorage.SoundSync.Weather.Areas (ServerScriptService.DalbitSound
-- .WeatherSound), tried in their Order: a Building box (its Building attribute true) holds the point by its plate
-- terms, through the building frame (Kit.Building, the client's copy of Kit in ReplicatedStorage.DalbitShared). The
-- boxes are read once, on the first call that finds them; until the server has published them every point is
-- unplaced. Cover is the rain's own rule (the sky mask, ReplicatedStorage.DalbitSky.SkyMaskLive, brief 66 answer
-- 21.5), so sound and rain agree: no box, since an area can hold open air and roofed ground alike (the stadium's site).
--   WeatherPlace.new(soundSync) -> Place
--   place.areaAt(p) -> (area, ready)  the area's name (WeatherSoundNames.Area) or nil outside every box, and whether
--                                     the boxes were there to ask (false: not published yet, the area is nil)
--   place.roofedAt(p) -> boolean      whether something solid stands over p, so no rain falls on it (the sky mask's
--                                     live.covered; false while the mask isn't read, or with none in the place)
-- ModuleScript at ReplicatedStorage.DalbitSound.WeatherPlace. Mirror of studio/sound/client/WeatherPlace.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require("../DalbitShared/Kit")
local SkyMaskLive = require("../DalbitSky/SkyMaskLive")
local N = require("./WeatherSoundNames")

-- the profile's place helper's type from its static path; the runtime require below waits for it by name
type ProfileAreasT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileAreas))
local ProfileAreas =
	require(ReplicatedStorage:WaitForChild(N.Profile.Folder):WaitForChild(N.Profile.Areas)) :: ProfileAreasT

-- a published box as ProfileAreas.Box: its corners in plate terms when building, else world terms
export type Point = { X: number, Y: number, Z: number }
export type Box = { area: string, building: boolean, min: Point, max: Point }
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
			local building = c:GetAttribute(N.Attr.Building) == true
			local lo, hi = { X = min.X, Y = min.Y, Z = min.Z }, { X = max.X, Y = max.Y, Z = max.Z }
			table.insert(list, { order = order, box = { area = c.Name, building = building, min = lo, max = hi } })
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
		local known = if boxes ~= nil then boxes else read(soundSync)
		if known == nil then
			return nil, false
		end
		boxes = known
		return ProfileAreas.areaOf({ X = p.X, Y = p.Y, Z = p.Z }, known, Kit.Building), true
	end
	local mask = SkyMaskLive.get()
	local function roofedAt(p: Vector3): boolean
		return mask.covered(p.X, p.Y, p.Z)
	end
	return { areaAt = areaAt, roofedAt = roofedAt }
end

return table.freeze(WeatherPlace)
