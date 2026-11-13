--!strict
-- Offline tests for the sky mask build's arithmetic and text (brief 66 answer 21.5: the pure module
-- studio/context/SkyMaskPlan.luau). Run from the repo root:
--     luau studio/context/tests/skymaskplan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The grid values
-- are the tests' own, not WeatherConfig.Mask's. The sources are loaded back with loadstring, as require reads a
-- ModuleScript's Source in the place.
local SkyMaskPlan = require("../SkyMaskPlan")
local Snapshot = require("../../build/Snapshot")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function raises(fn: () -> (), what: string)
	if pcall(fn) then
		error(what .. ": expected an error", 2)
	end
end

-- a source's returned table
local function load(source: string): any
	local chunk = loadstring(source)
	assert(chunk ~= nil, "the source parses")
	return chunk()
end

local IDENTITY = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }

local function at(x: number, y: number, z: number, r: { number }): { number }
	return { x, y, z, table.unpack(r) }
end

test("box: an unturned part's box is its own", function()
	local b = SkyMaskPlan.box(at(10, -4, 3, IDENTITY), 4, 2, 6)
	eq(b.minX, 8, "minX")
	eq(b.maxX, 12, "maxX")
	eq(b.minY, -5, "minY")
	eq(b.maxY, -3, "maxY")
	eq(b.minZ, 0, "minZ")
	eq(b.maxZ, 6, "maxZ")
end)

test("box: a quarter turn about Y swaps X and Z, an eighth turn grows both", function()
	local q = SkyMaskPlan.box(at(0, 0, 0, { 0, 0, 1, 0, 1, 0, -1, 0, 0 }), 4, 2, 6)
	eq(q.maxX, 3, "X half extent is Z's")
	eq(q.maxZ, 2, "Z half extent is X's")
	local r = math.sqrt(0.5)
	local e = SkyMaskPlan.box(at(0, 0, 0, { r, 0, r, 0, 1, 0, -r, 0, r }), 2, 2, 2)
	assert(math.abs(e.maxX - 2 * r) < 1e-12, "a turned cube's X reach is its half diagonal")
end)

test("union: the box round both, nil taken as nothing", function()
	local a = SkyMaskPlan.box(at(0, 0, 0, IDENTITY), 2, 2, 2)
	local b = SkyMaskPlan.box(at(10, -20, 5, IDENTITY), 2, 2, 2)
	eq(SkyMaskPlan.union(nil, a), a, "nil and a")
	local u = SkyMaskPlan.union(a, b)
	eq(u.minX, -1, "minX")
	eq(u.maxX, 11, "maxX")
	eq(u.minY, -21, "minY")
	eq(u.maxZ, 6, "maxZ")
end)

test("grid: the extent snaps outward to world multiples of cell * tile, Base floors to the quantum", function()
	local box = { minX = -1863.4, minY = -2015.1, minZ = -2243, maxX = 3121.2, maxY = 400, maxZ = 2146 }
	local g = SkyMaskPlan.grid(box, 2, 64, 0.25)
	eq(g.originX, -1920, "originX on the 128 lattice, below minX")
	eq(g.originZ, -2304, "originZ")
	eq(g.tilesX, 40, "tilesX reaches past maxX: -1920 + 40 * 128 = 3200")
	eq(g.tilesZ, 35, "tilesZ: -2304 + 35 * 128 = 2176")
	eq(g.base, -2015.25, "Base floored to 0.25")
end)

test("grid: an edge on the lattice stays put, a box inside one tile gets one", function()
	local g = SkyMaskPlan.grid({ minX = 128, minY = 3, minZ = -256, maxX = 256, maxY = 4, maxZ = -128 }, 2, 64, 0.25)
	eq(g.originX, 128, "originX on the lattice")
	eq(g.tilesX, 1, "exactly one tile")
	eq(g.base, 3, "Base on the quantum")
	local p = SkyMaskPlan.grid({ minX = 5, minY = 0, minZ = 5, maxX = 5, maxY = 0, maxZ = 5 }, 2, 64, 0.25)
	eq(p.tilesX, 1, "a point still has a tile")
	raises(function()
		SkyMaskPlan.grid({ minX = 0 / 0, minY = 0, minZ = 0, maxX = 1, maxY = 1, maxZ = 1 }, 2, 64, 0.25)
	end, "a NaN box")
end)

test("pack: index order, every source under the cap, every entry once, canonical", function()
	local entries: { [number]: string } = {}
	for i = 1, 40 do
		entries[i * 3] = string.rep("A", i) .. "=="
	end
	local cap = 300
	local sources = SkyMaskPlan.pack(entries, cap)
	assert(#sources > 1, "split over several modules")
	local seen, last = 0, 0
	for _, s in sources do
		assert(#s <= cap, "a source within the cap")
		local t = load(s)
		local indices = {}
		for index, v in t do
			eq(v, entries[index], "entry " .. index)
			table.insert(indices, index)
			seen += 1
		end
		table.sort(indices)
		assert(indices[1] > last, "modules hold rising runs of indices")
		last = indices[#indices]
	end
	eq(seen, 40, "every entry once")
	local again: { [number]: string } = {}
	for i = 40, 1, -1 do
		again[i * 3] = entries[i * 3]
	end
	eq(table.concat(SkyMaskPlan.pack(again, cap), "|"), table.concat(sources, "|"), "same sources")
	eq(#SkyMaskPlan.pack({}, cap), 0, "nothing gives no modules")
	raises(function()
		SkyMaskPlan.pack({ [1] = string.rep("B", cap) }, cap)
	end, "an entry past the cap")
end)

test("headerSource: reads back every field exactly", function()
	local fields = {
		OriginX = -1920,
		OriginZ = -2304,
		Cell = 2,
		Tile = 64,
		TilesX = 40,
		TilesZ = 35,
		Base = -2015.25,
		Quantum = 0.25,
		Fingerprint = "0badf00d",
	}
	local t = load(SkyMaskPlan.headerSource(fields))
	eq(t.OriginX, fields.OriginX, "OriginX")
	eq(t.OriginZ, fields.OriginZ, "OriginZ")
	eq(t.Cell, fields.Cell, "Cell")
	eq(t.Tile, fields.Tile, "Tile")
	eq(t.TilesX, fields.TilesX, "TilesX")
	eq(t.TilesZ, fields.TilesZ, "TilesZ")
	eq(t.Base, fields.Base, "Base")
	eq(t.Quantum, fields.Quantum, "Quantum")
	eq(t.Fingerprint, fields.Fingerprint, "Fingerprint")
	local odd = table.clone(fields)
	odd.OriginX = 1 / 3
	eq(load(SkyMaskPlan.headerSource(odd)).OriginX, 1 / 3, "a third reads back exactly")
end)

test("rows: counts, bytes and a checksum over the strings in index order", function()
	local tiles = { [5] = "AAAA", [2] = "BBBBCCCC" }
	local glass = { [2] = "DDDDDDDDDDDDDDDD" }
	local text = SkyMaskPlan.rows(tiles, glass, 1, Snapshot.sum)
	local expected = "Glass count 1 bytes 16 checksum "
		.. Snapshot.sum("2 DDDDDDDDDDDDDDDD\n")
		.. "\nTiles count 2 bytes 12 checksum "
		.. Snapshot.sum("2 BBBBCCCC\n5 AAAA\n")
		.. "\n"
	eq(text, expected, "rows")
	local changed = SkyMaskPlan.rows({ [5] = "AAAA", [2] = "BBBBCCCD" }, glass, 1, Snapshot.sum)
	assert(changed ~= text, "a changed tile changes the rows")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skymaskplan: " .. table.concat(failed, ", "))
end
