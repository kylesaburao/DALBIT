--!strict
-- SHOW-09: count rainy roof work and catch stale cover on reentry.
-- python3 studio/gates/luau_bundle.py studio/sound/tests/wetsteps.luau studio/sound/client/WetSteps.luau
local source = ...
local W = require("../client/WeatherSoundConfig").Wet
local Names = require("../client/WeatherSoundNames")
local Sky = require("../../sky/client/SkyNames")
local A = Names.Area

local now, rain = 0, 1
local skyPresent, ready = true, true
local warnings, areas, clocks = 0, 0, 0
local filters, rays, masks = 0, 0, 0
local excluded: {}? = nil
local exclude = {}
type Point = { area: string?, blocked: boolean, covered: boolean, model: {} }

local place = {
	areaAt = function(p: Point)
		areas += 1
		return if ready then p.area else nil, ready
	end,
	roofedAt = function(p: Point)
		masks += 1
		return p.covered
	end,
}
local modules: { [string]: any } = {
	["../DalbitSky/SkyNames"] = Sky,
	["./WeatherSoundNames"] = Names,
	["./WeatherSoundRules"] = require("../client/WeatherSoundRules"),
	["./WeatherSoundConfig"] = require("../client/WeatherSoundConfig"),
	["./WeatherAudio"] = {},
	["./WeatherPlace"] = {
		new = function()
			return place
		end,
	},
	[Sky.Module.RainLevel] = function()
		return rain
	end,
}
local storage = {
	WaitForChild = function(_, folder: string)
		assert(folder == Sky.Folder, "sky folder")
		return {
			WaitForChild = function(_, name: string)
				return name
			end,
		}
	end,
	FindFirstChild = function(_, name: string)
		assert(name == Sky.Inst.SkySync, "sky lookup")
		return if skyPresent then {} else nil
	end,
}
local function params()
	return setmetatable({ FilterType = {}, RespectCanCollide = false }, {
		__newindex = function(_, key: string, list: { {} })
			assert(key == "FilterDescendantsInstances" and #list == 1, "single filter")
			filters += 1
			excluded = list[1]
		end,
	})
end

local chunk = assert(loadstring(source))
setfenv(chunk, {
	math = math,
	table = table,
	require = function(name: string)
		return assert(modules[name], name)
	end,
	game = {
		GetService = function()
			return storage
		end,
	},
	Enum = { RaycastFilterType = { Exclude = exclude } },
	RaycastParams = { new = params },
	Vector3 = { new = vector.create },
	warn = function()
		warnings += 1
	end,
	os = {
		clock = function()
			clocks += 1
			return now
		end,
	},
	workspace = {
		GetServerTimeNow = function()
			return now
		end,
		Raycast = function(_, p: Point, up: vector, options: typeof(params()))
			assert(options.FilterType == exclude and options.RespectCanCollide, "collidable exclusion")
			assert(excluded == p.model and up == vector.create(0, W.roof, 0), "character and roof height")
			rays += 1
			return if p.blocked then {} else nil
		end,
	},
})
local WetSteps = chunk()
local wet = WetSteps.new({})
local function character(area: string?)
	local point: Point = { area = area, blocked = false, covered = false, model = {} }
	local state = WetSteps.state()
	return {
		point = point,
		check = function()
			return wet.isWet(state, point.model, { Position = point })
		end,
	}
end

local POPULATION = 40
local function population(outdoors: number)
	local group = {}
	for i = 1, POPULATION do
		group[i] = character(if i <= outdoors then A.Terrace else A.HwaMain)
	end
	filters, rays, masks, clocks = 0, 0, 0, 0
	for _, at in { 0, W.roofEvery } do
		now = at
		wet.begin()
		for i, actor in group do
			assert(actor.check() == (i <= outdoors), "rainy floor")
		end
	end
	print("outdoors", outdoors, "filters", filters, "rays", rays, "masks", masks, "clocks", clocks)
	return { filters, rays, masks, clocks }
end
local indoor = population(0)
local mixed = population(POPULATION / 2)
for _, count in indoor do
	assert(count == 0, "indoor roof work")
end
for _, count in mixed do
	assert(count == POPULATION, "mixed roof work")
end

now, areas, filters, rays, masks, clocks = 0, 0, 0, 0, 0, 0
local first, second = character(nil), character(A.Street)
rain = 0
wet.begin()
assert(not first.check() and warnings == 0, "dry round")
rain, skyPresent = 1, false
for _ = 1, 2 do
	wet.begin()
	assert(not first.check(), "no sky")
end
assert(warnings == 1 and areas == 0, "missing sky and dry rounds")
skyPresent, ready = true, false
wet.begin()
for _ = 1, 2 do
	assert(not first.check(), "areas pending")
end
assert(warnings == 2 and areas == 2 and clocks == 0 and filters == 0 and rays == 0 and masks == 0, "unpublished")

ready = true
assert(first.check() == W.outside, "published outside")
second.point.blocked = true
assert(not second.check() and rays == 2 and masks == 1, "ray hit skips mask")
now = W.roofEvery / 2
first.point.covered, second.point.blocked = true, false
assert(first.check() and not second.check() and rays == 2, "independent cached cover")
first.point.area = A.HwaLower
assert(not first.check() and not second.check() and rays == 2, "only first goes inside")
first.point.area = A.Terrace
assert(not first.check() and rays == 3 and masks == 2, "enter canopy from indoors")
first.point.area = A.HwaMain
assert(not first.check(), "back indoors")
first.point.area, first.point.covered = A.Terrace, false
assert(first.check() and rays == 4 and masks == 3, "enter open rain from indoors")
now = W.roofEvery
assert(first.check() and second.check() and rays == 5 and filters == rays and masks == 4, "second deadline")
print("PASS wetsteps")
