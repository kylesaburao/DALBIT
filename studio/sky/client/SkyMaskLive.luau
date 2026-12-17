--!strict
-- The sky mask in the place (brief 66 answer 21.5; docs/builders/sky-rain.md "The plan"), the runtime glue over the
-- pure SkyMaskGrid on each client: the one reading of ReplicatedStorage.DalbitSkyMask, the folder the Edit-time
-- skymask build makes, so every reader (the rain, the haze) answers from the same data. No raycasts.
--   SkyMaskLive.get() -> Live
--       the client's one Live. The first call starts the single look in its own thread, so it never yields its
--       caller: it waits for the game to load (the folder and all its children replicated), then up to
--       WeatherConfig.Mask.ReadyWait seconds for the folder, and reads it once
--   live.ready() -> boolean               whether the mask is read and usable
--   live.covered(x, y, z) -> boolean      SkyMaskGrid.covered at world (x, y, z); false while not ready
--   live.height(x, z) -> number?          SkyMaskGrid.height at world (x, z); nil while not ready
--   live.maxIn(x0, z0, x1, z1) -> number? SkyMaskGrid.maxIn over the world rect; nil while not ready
--   live.settled() -> boolean             whether the single look has ended, read or failed: not ready once settled
--                                         means no mask for good
--   live.glassNear(x, y, z, radius, cap) -> { WetGlass.Face }
--                                         WetGlass.near over the folder's wet glass: the faces centred within radius
--                                         of world (x, y, z), nearest first, at most cap; none while not ready, with
--                                         no glass, or once the glass has failed. A new list each call (its faces are
--                                         read-only): call it when the reader replans, not every frame
-- covered and height are O(1) and allocate nothing once their tile is decoded (on the first lookup that reaches it),
-- so the readers call them every frame; maxIn reads the tiles, blocks and cells its rect reaches (SkyMaskGrid.new's
-- default block), each tile's maxima found once. The folder holds the ModuleScript Header (SkyNames.Inst.Header), returning the Header
-- fields SkyMaskGrid.header takes, any number of ModuleScripts Tiles<n> (SkyNames.Inst.Tiles then digits), each
-- returning { [index] = encoded tile } over distinct indices from 1 to TilesX * TilesZ, and any number of ModuleScripts
-- Glass<n> (SkyNames.Inst.Glass then digits), each returning { [index] = encoded faces } (WetGlass.encode's buckets)
-- over distinct indices in the same range; other children are not read.
-- When the folder is missing or its data is malformed (a module that fails to load, a header SkyMaskGrid.header
-- refuses, a missing or non-string tile, an index out of range or in two modules, a tile that fails to decode on its first
-- lookup), it warns once, naming this module, and stays not ready for good. Malformed glass (the same faults in the
-- Glass modules, or a bucket that fails to decode on its first lookup) warns once and leaves no glass wet; the mask
-- stays ready.
-- State: this module owns the client's one Live, its mask and its glass, kept at module level because the data is built in
-- Edit and never changes while the game runs, so every caller shares them. ModuleScript at
-- ReplicatedStorage.DalbitSky.SkyMaskLive. Mirror of studio/sky/client/SkyMaskLive.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local SkyMaskGrid = require("./SkyMaskGrid")
local WeatherConfig = require("./WeatherConfig")
local WetGlass = require("./WetGlass")

export type Live = {
	ready: () -> boolean,
	covered: (x: number, y: number, z: number) -> boolean,
	height: (x: number, z: number) -> number?,
	maxIn: (x0: number, z0: number, x1: number, z1: number) -> number?,
	settled: () -> boolean,
	glassNear: (x: number, y: number, z: number, radius: number, cap: number) -> { WetGlass.Face },
}

local SkyMaskLive = {}

local WHO = N.Module.SkyMaskLive
local FOLDER = N.Inst.DalbitSkyMask
local TILES_NAME = `^{N.Inst.Tiles}%d+$` -- a tiles module's name: the prefix, then its number
local GLASS_NAME = `^{N.Inst.Glass}%d+$` -- a glass module's name: the prefix, then its number
local NO_FACES: { WetGlass.Face } = table.freeze({})

local mask: SkyMaskGrid.Mask? = nil -- the mask once read; nil before, and for good after a failure
local glass: WetGlass.Glass? = nil -- the wet glass once read; nil before, with none, and for good after a failure
local isSettled = false -- whether the single look has ended
local live: Live? = nil -- the one Live, made by the first get

type Fail = (why: string) -> ()

local function fail(why: string)
	warn(`{WHO}: {why}, so nothing reads as covered`)
end

local function failGlass(why: string)
	warn(`{WHO}: {why}, so no glass is wet`)
end

-- the table a ModuleScript child returns, nil when it is not one (warned through report)
local function moduleTable(module: Instance, report: Fail): { [any]: any }?
	if not module:IsA(N.Class.ModuleScript) then
		report(`{FOLDER}.{module.Name} is not a {N.Class.ModuleScript}`)
		return nil
	end
	local ok, value = pcall(require, module :: ModuleScript)
	if not ok then
		report(`{FOLDER}.{module.Name} failed to load: {value}`)
		return nil
	elseif type(value) ~= "table" then
		report(`{FOLDER}.{module.Name} returned a {type(value)}, not a table`)
		return nil
	end
	return value
end

-- the folder's header, nil when it is missing or malformed (warned)
local function readHeader(folder: Instance): SkyMaskGrid.Header?
	local module = folder:FindFirstChild(N.Inst.Header)
	if module == nil then
		fail(`no {FOLDER}.{N.Inst.Header}`)
		return nil
	end
	local t = moduleTable(module, fail)
	if t == nil then
		return nil
	end
	local ok, h = pcall(
		SkyMaskGrid.header,
		t.OriginX,
		t.OriginZ,
		t.Cell,
		t.Tile,
		t.TilesX,
		t.TilesZ,
		t.Base,
		t.Quantum,
		t.Fingerprint
	)
	if not ok then
		fail(`{FOLDER}.{N.Inst.Header} is malformed: {h}`)
		return nil
	end
	return h
end

-- every module named by `pattern`'s strings by tile index merged (the tiles, or the glass's buckets), nil when any is
-- malformed (warned through report)
local function readBuckets(
	folder: Instance,
	h: SkyMaskGrid.Header,
	pattern: string,
	report: Fail
): { [number]: string }?
	local count = h.TilesX * h.TilesZ
	local out: { [number]: string } = {}
	for _, child in folder:GetChildren() do
		if string.match(child.Name, pattern) == nil then
			continue
		end
		local t = moduleTable(child, report)
		if t == nil then
			return nil
		end
		for index, s in t do
			local isIndex = type(index) == "number" and index == math.floor(index) and index >= 1 and index <= count
			if not isIndex or type(s) ~= "string" then
				report(`{FOLDER}.{child.Name} has an entry that is not an index from 1 to {count} and a string`)
				return nil
			elseif out[index] ~= nil then
				report(`{FOLDER}.{child.Name} repeats tile {index}`)
				return nil
			end
			out[index] = s
		end
	end
	return out
end

-- the mask and its glass, each nil when it can't be read (warned)
local function load(): (SkyMaskGrid.Mask?, WetGlass.Glass?)
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local folder = ReplicatedStorage:WaitForChild(FOLDER, WeatherConfig.Mask.ReadyWait)
	if folder == nil then
		fail(`no ReplicatedStorage.{FOLDER} (the skymask build has not run)`)
		return nil, nil
	end
	local h = readHeader(folder)
	if h == nil then
		return nil, nil
	end
	local tiles = readBuckets(folder, h, TILES_NAME, fail)
	if tiles == nil then
		return nil, nil
	end
	if not SkyMaskGrid.complete(h, tiles) then
		fail("incomplete sky mask tile coverage")
		return nil, nil
	end
	local buckets = readBuckets(folder, h, GLASS_NAME, failGlass)
	return SkyMaskGrid.new(h, tiles), if buckets ~= nil then WetGlass.new(h, buckets) else nil
end

-- a lookup raised decodeTile's error: warn and stay not ready
local function broken(err: any)
	mask = nil
	fail(`a tile is malformed: {err}`)
end

local function ready(): boolean
	return mask ~= nil
end

local function settled(): boolean
	return isSettled
end

local function glassNear(x: number, y: number, z: number, radius: number, cap: number): { WetGlass.Face }
	local g = glass
	if g == nil or mask == nil then
		return NO_FACES
	end
	local ok, result = pcall(WetGlass.near, g, x, y, z, radius, cap)
	if not ok then
		glass = nil
		failGlass(`a glass bucket is malformed: {result}`)
		return NO_FACES
	end
	return result
end

local function covered(x: number, y: number, z: number): boolean
	local m = mask
	if m == nil then
		return false
	end
	local ok, result = pcall(SkyMaskGrid.covered, m, x, y, z)
	if not ok then
		broken(result)
		return false
	end
	return result
end

local function height(x: number, z: number): number?
	local m = mask
	if m == nil then
		return nil
	end
	local ok, result = pcall(SkyMaskGrid.height, m, x, z)
	if not ok then
		broken(result)
		return nil
	end
	return result
end

local function maxIn(x0: number, z0: number, x1: number, z1: number): number?
	local m = mask
	if m == nil then
		return nil
	end
	local ok, result = pcall(SkyMaskGrid.maxIn, m, x0, z0, x1, z1)
	if not ok then
		broken(result)
		return nil
	end
	return result
end

function SkyMaskLive.get(): Live
	local existing = live
	if existing ~= nil then
		return existing
	end
	local made: Live = table.freeze({
		ready = ready,
		covered = covered,
		height = height,
		maxIn = maxIn,
		settled = settled,
		glassNear = glassNear,
	})
	live = made
	task.spawn(function()
		mask, glass = load()
		isSettled = true
	end)
	return made
end

return table.freeze(SkyMaskLive)
