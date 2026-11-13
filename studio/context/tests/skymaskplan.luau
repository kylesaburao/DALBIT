--!strict
-- Offline tests for the sky mask build's arithmetic and text (brief 66 answer 21.5: the pure module
-- studio/context/SkyMaskPlan.luau). Run from the repo root:
--     luau studio/context/tests/skymaskplan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The grid values
-- are the tests' own, not WeatherConfig.Mask's. The sources are loaded back with loadstring, as require reads a
-- ModuleScript's Source in the place. The slicer runs on a fake clock (docs/detail-notes/66/skymask-algorithm.md
-- section 9 item 5): the work and the yields move it by known amounts.
local SkyMaskPlan = require("../SkyMaskPlan")
local Snapshot = require("../../build/Snapshot")
local SkyMaskGrid = require("../../sky/client/SkyMaskGrid")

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

local function check(ok: boolean, what: string)
	if not ok then
		error(what, 2)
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

local FRAME = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }

local STAMPS: { SkyMaskPlan.Stamp } = {
	{ root = "Dalbit.Building", present = true, stamp = "A-1" },
	{ root = "DalbitDistrict", present = true, stamp = "B-2" },
	{ root = "DalbitSeoul", present = false, stamp = nil },
}
-- the tests' own settings: a 2-stud cell, 64-cell tiles, a reach of 100, the wind toward -X and two glazing finishes
local BASE_SETTINGS: SkyMaskPlan.Settings = table.freeze({
	cell = 2,
	tile = 64,
	quantum = 0.25,
	encoding = SkyMaskGrid.Encoding,
	reach = 100,
	windX = -1,
	windZ = 0,
	glazing = { "GlassA", "GlassB" },
})
local SETTINGS = SkyMaskPlan.settingsLine(BASE_SETTINGS)

-- BASE_SETTINGS' line with fields changed
local function settingsWith(change: { [string]: number }): string
	local s = table.clone(BASE_SETTINGS)
	for k, v in change do
		(s :: any)[k] = v
	end
	return SkyMaskPlan.settingsLine(s)
end

-- the Header's Fingerprint over stamps, frame and settings, nil when stampText is
local function printOf(stamps: { SkyMaskPlan.Stamp }, frame: SkyMaskPlan.Frame, settings: string): string?
	local text = SkyMaskPlan.stampText(stamps, frame, settings)
	return if text ~= nil then SkyMaskGrid.fingerprint(text) else nil
end

local function withStamp(i: number, stamp: string?, present: boolean?): { SkyMaskPlan.Stamp }
	local out = table.clone(STAMPS)
	out[i] = { root = STAMPS[i].root, present = if present == nil then true else present, stamp = stamp }
	return out
end

-- catches: a stale check that misses a swap (a stamp left out of the text), reads a root with no stamp as fresh (a
-- mask built or checked with one missing), or ignores the Building's frame or the grid's settings
test("stale check: a changed stamp, a missing stamp and a moved frame each read stale", function()
	local stored = printOf(STAMPS, FRAME, SETTINGS)
	assert(stored ~= nil, "every present root stamped")
	eq(SkyMaskPlan.isStale(stored, printOf(STAMPS, FRAME, SETTINGS)), false, "nothing changed")
	eq(SkyMaskPlan.isStale(stored, printOf(withStamp(1, "A-3"), FRAME, SETTINGS)), true, "a new stamp")
	eq(printOf(withStamp(2, nil), FRAME, SETTINGS), nil, "a present root with no stamp has no fingerprint")
	eq(SkyMaskPlan.isStale(stored, printOf(withStamp(2, nil), FRAME, SETTINGS)), true, "a missing stamp")
	eq(SkyMaskPlan.isStale(stored, printOf(withStamp(3, "C-1"), FRAME, SETTINGS)), true, "an absent root swapped in")
	eq(SkyMaskPlan.isStale(stored, printOf(withStamp(2, nil, false), FRAME, SETTINGS)), true, "a root removed")
	local moved = table.clone(FRAME)
	moved.yaw = -30.929
	eq(SkyMaskPlan.isStale(stored, printOf(STAMPS, moved, SETTINGS)), true, "the Building's frame moved")
	-- each setting changed reads stale, and its line differs, so the build reuses no stored tile or glass
	local changes: { [string]: { [string]: number } } = {
		["a new cell"] = { cell = 1 },
		["another tile encoder"] = { encoding = SkyMaskGrid.Encoding + 1 },
		["another glass reach"] = { reach = 90 },
		["another wind"] = { windX = 0, windZ = 1 },
	}
	local glazed = table.clone(BASE_SETTINGS)
	glazed.glazing = { "GlassA", "GlassB", "GlassC" }
	local lines: { [string]: string } = {
		["a finish added to the glazing"] = SkyMaskPlan.settingsLine(glazed),
	}
	glazed.glazing = { "GlassB", "GlassA" }
	lines["the glazing reordered"] = SkyMaskPlan.settingsLine(glazed)
	for what, change in changes do
		lines[what] = settingsWith(change)
	end
	for what, line in lines do
		check(line ~= SETTINGS, `{what}: the settings line differs`)
		eq(SkyMaskPlan.isStale(stored, printOf(STAMPS, FRAME, line)), true, what)
	end
	-- a mask built while a root had no stamp, checked once it has one (or still has none)
	eq(SkyMaskPlan.isStale(SkyMaskPlan.Unstamped, printOf(STAMPS, FRAME, SETTINGS)), true, "built unstamped")
	eq(SkyMaskPlan.isStale(SkyMaskPlan.Unstamped, nil), true, "built and checked unstamped")
	eq(SkyMaskPlan.isStale(nil, stored), true, "no live mask")
end)

test("stale check: the lines name every field", function()
	eq(SkyMaskPlan.frameLine(FRAME), "frame 68 134 1460.116 231.491 -30.928 12\n", "frame line")
	eq(
		SETTINGS,
		`grid 2 64 0.25 rule {SkyMaskPlan.Rule} encoding {SkyMaskGrid.Encoding} glass 100 -1 0 glazing GlassA,GlassB\n`,
		"settings line"
	)
	local fields: SkyMaskPlan.HeaderFields = {
		OriginX = -256,
		OriginZ = 128,
		Cell = 2,
		Tile = 64,
		TilesX = 3,
		TilesZ = 2,
		Base = -12.5,
		Quantum = 0.25,
		Fingerprint = "x",
	}
	eq(SkyMaskPlan.gridLine(fields), "origin -256 128 tiles 3 2 base -12.5\n", "grid line")
	eq(
		SkyMaskPlan.stampText(STAMPS, FRAME, SETTINGS),
		"Dalbit.Building A-1\nDalbitDistrict B-2\nDalbitSeoul absent\n" .. SkyMaskPlan.frameLine(FRAME) .. SETTINGS,
		"stamp text"
	)
end)

-- catches: stored sums that read back different (a root or tile lost, the settings line missing), so every rebuild
-- after the first would repaint the wrong tiles
test("sums: entries round-trip through pack and the module sources, settings at index 0", function()
	local p1, p2, p3 = SkyMaskPlan.newPrint(), SkyMaskPlan.newPrint(), SkyMaskPlan.newPrint()
	SkyMaskPlan.addValue(p1, 7)
	SkyMaskPlan.addValue(p1, 2 ^ 32 - 1)
	SkyMaskPlan.addValue(p2, 12345)
	SkyMaskPlan.addValue(p3, 99)
	local byRoot = { ["Dalbit.Building"] = { [1] = p1, [6] = p2 }, other = { [6] = p3 } }
	local entries = SkyMaskPlan.sumsEntries(SETTINGS, byRoot)
	eq(entries[0], SETTINGS, "settings at 0")
	local merged: { [number]: string } = {}
	for _, source in SkyMaskPlan.pack(entries, 200) do
		for index, text in load(source) do
			merged[index] = text
		end
	end
	local settings, back = SkyMaskPlan.readSums(merged)
	eq(settings, SETTINGS, "settings back")
	eq(back["Dalbit.Building"][1].count, 2, "count")
	eq(back["Dalbit.Building"][1].sum, 6, "sum mod 2^32")
	eq(back["Dalbit.Building"][6].sum, 12345, "a second tile")
	eq(back.other[6].sum, 99, "a second root in the same tile")
	eq(back.other[1], nil, "no print where the root has none")
	raises(function()
		SkyMaskPlan.sumsEntries(SETTINGS, { ["two words"] = { [1] = p1 } })
	end, "a root name with a space")
	local _, _, none = SkyMaskPlan.readSums(merged)
	eq(next(none), nil, "no marks where none were written")
end)

-- catches: a root's mark read back different (a stamp, an extent field or the top lost or rounded, none read as a
-- value), so the next build would leave a changed root unwalked or size the grid wrong
test("sums: the roots' marks round-trip at index -1, none as none", function()
	local extent = SkyMaskPlan.box({ 0.1, -3.25, 1e-7, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 3, 1.5, 7)
	local marks: { [string]: SkyMaskPlan.Mark } = {
		["Dalbit.Building"] = { stamp = "A-1", extent = extent, top = 612.5 },
		DalbitSeoul = { stamp = SkyMaskPlan.Absent, extent = nil, top = nil },
		DalbitDistrict = { stamp = nil, extent = nil, top = 3 },
	}
	local merged: { [number]: string } = {}
	for _, source in SkyMaskPlan.pack(SkyMaskPlan.sumsEntries(SETTINGS, {}, marks), 200) do
		for index, text in load(source) do
			merged[index] = text
		end
	end
	local settings, _, back = SkyMaskPlan.readSums(merged)
	eq(settings, SETTINGS, "settings back")
	local b = back["Dalbit.Building"]
	eq(b.stamp, "A-1", "a stamp")
	local e = b.extent :: SkyMaskPlan.Box
	check(
		e.minX == extent.minX
			and e.minY == extent.minY
			and e.minZ == extent.minZ
			and e.maxX == extent.maxX
			and e.maxY == extent.maxY
			and e.maxZ == extent.maxZ,
		"the extent, every field exact"
	)
	eq(b.top, 612.5, "a top")
	eq(back.DalbitSeoul.stamp, SkyMaskPlan.Absent, "an absent root")
	eq(back.DalbitSeoul.extent, nil, "no extent")
	eq(back.DalbitSeoul.top, nil, "no top")
	eq(back.DalbitDistrict.stamp, nil, "no stamp")
	eq(back.DalbitDistrict.top, 3, "a top with no extent")
	raises(function()
		SkyMaskPlan.sumsEntries(SETTINGS, {}, { root = { stamp = "two words" } })
	end, "a stamp with a space")
	eq(SkyMaskPlan.stampOf({ root = "r", present = false, stamp = nil }), SkyMaskPlan.Absent, "stampOf: absent")
	eq(SkyMaskPlan.stampOf({ root = "r", present = true, stamp = nil }), nil, "stampOf: unstamped")
	eq(SkyMaskPlan.stampOf({ root = "r", present = true, stamp = "C-3" }), "C-3", "stampOf: a stamp")
end)

-- The slicer on a fake clock: work moves it by each step's cost, a yield by a frame
type Run = {
	slices: { number }, -- each slice's length, ended by yield k (the last, ended by the run's end, after them)
	workAt: { number }, -- the steps of work done when yield k began
	work: number,
	raised: string?,
}

local function longest(r: Run, from: number?): number
	local out = 0
	for k = from or 1, #r.slices do
		out = math.max(out, r.slices[k])
	end
	return out
end

-- steps of work (each a seeded cost up to stepMax) through a slicer until steps run out or it raises; frame(k) is the
-- k-th yield's length, and onYield(k) runs inside the k-th yield (where a cancel lands: the job is suspended there)
local function run(
	steps: number,
	stepMax: number,
	frame: (number) -> number,
	stopped: () -> boolean,
	onYield: ((number) -> ())?
): (Run, SkyMaskPlan.SliceStats?)
	local t, sliceStart = 0, 0
	local out: Run = { slices = {}, workAt = {}, work = 0, raised = nil }
	local seed = 12345
	local s = SkyMaskPlan.slicer(function(): number
		return t
	end, function()
		table.insert(out.slices, t - sliceStart)
		table.insert(out.workAt, out.work)
		if onYield ~= nil then
			onYield(#out.slices)
		end
		t += frame(#out.slices)
		sliceStart = t
	end, stopped)
	local ok, err = pcall(function()
		for _ = 1, steps do
			seed = (seed * 1103515245 + 12345) % 2 ^ 31
			t += seed / 2 ^ 31 * stepMax
			out.work += 1
			SkyMaskPlan.step(s)
		end
	end)
	if not ok then
		out.raised = tostring(err)
		return out, nil
	end
	local stats = SkyMaskPlan.finish(s)
	table.insert(out.slices, t - sliceStart)
	return out, stats
end

local function never(): boolean
	return false
end

local function everyFrame(): number
	return 1 / 60
end

-- catches: a slice that runs on past its budget (the clock read too rarely, the start not reset after a yield), or a
-- maxSlice that misreports it
test("slicer: no slice passes the budget plus one step, and maxSlice says so", function()
	local stepMax = 0.002
	local r, stats = run(20000, stepMax, everyFrame, never)
	assert(stats ~= nil, "it finishes")
	check(#r.slices > 100, "it yields")
	check(longest(r) <= SkyMaskPlan.Budget + stepMax, `the longest slice {longest(r)} s`)
	check(math.abs(stats.maxSlice - longest(r)) < 1e-9, "maxSlice is the longest slice")
	eq(stats.yields, #r.slices - 1, "yields counted")
	eq(stats.peakBudget, SkyMaskPlan.Budget, "the budget never rose")
	check(math.abs(stats.waited - stats.yields / 60) < 1e-6, "the waits summed")
end)

-- catches: a throttled Studio (slow yields) left at the small budget, so the waits multiply, a budget raised past
-- BudgetMax, or one that never comes back down
test("slicer: slow yields raise the budget up to BudgetMax; fast ones bring it back", function()
	local stepMax = 0.001
	local slow, slowStats = run(20000, stepMax, function(): number
		return 0.2
	end, never)
	eq((slowStats :: SkyMaskPlan.SliceStats).peakBudget, SkyMaskPlan.BudgetMax, "the peak budget reported")
	check(longest(slow) <= SkyMaskPlan.BudgetMax + stepMax, `the longest throttled slice {longest(slow)} s`)
	check(longest(slow) > SkyMaskPlan.Budget * 2, "the budget rose")
	-- slow for the first 10 yields, then fast: every slice after the first fast yield is back within Budget
	local mixed = run(20000, stepMax, function(k: number): number
		return if k <= 10 then 0.2 else 1 / 60
	end, never)
	check(#mixed.slices > 30, "it ran on after the slow stretch")
	check(longest(mixed, 1) > SkyMaskPlan.Budget * 2, "raised while slow")
	check(longest(mixed, 12) <= SkyMaskPlan.Budget + stepMax, "back to Budget once fast")
end)

-- catches: a cancel or a newer generation that the job ignores, or work done after it (a half-made output)
test("slicer: a cancel or a newer generation stops the job at its next slice, with no work after", function()
	local cancelled = false
	local r, stats = run(20000, 0.002, everyFrame, function(): boolean
		return cancelled
	end, function(k: number)
		if k == 5 then
			cancelled = true
		end
	end)
	eq(stats, nil, "it does not finish")
	eq(r.raised, SkyMaskPlan.Cancelled, "the error is Cancelled, its text alone")
	eq(#r.slices, 5, "it stopped in the yield the cancel landed in")
	eq(r.work, r.workAt[5], "no work after the cancel")
	-- a superseded generation: the job's own number against the newest
	local newest, mine = 1, 1
	local g = run(20000, 0.002, everyFrame, function(): boolean
		return newest ~= mine
	end, function(k: number)
		if k == 3 then
			newest += 1 -- a retry spawned the same kind
		end
	end)
	eq(g.raised, SkyMaskPlan.Cancelled, "a superseded job stops")
	eq(#g.slices, 3, "at its next slice")
	eq(g.work, g.workAt[3], "no work after it was superseded")
end)

-- catches: a slice reported with no phase, the phase of the wrong slice, the last slice (closed by finish) left out, or
-- a stretch with no step before a phase change labelled with the phase after it
test("slicer: the longest slice keeps the phase it ended in, the last one's included", function()
	local P = SkyMaskPlan.Phase
	local t = 0
	local function slicerAt(): SkyMaskPlan.Slicer
		return SkyMaskPlan.slicer(function(): number
			return t
		end, function()
			t += 1 / 60
		end, never)
	end
	local s = slicerAt()
	eq(s.phase, P.Read, "a slicer starts in Read")
	SkyMaskPlan.enter(s, P.Walk)
	t += SkyMaskPlan.Budget * 3 -- a long stretch with no step, then the phase changes
	SkyMaskPlan.enter(s, P.Paint)
	t += SkyMaskPlan.Budget * 1.5
	SkyMaskPlan.step(s)
	local stats = SkyMaskPlan.finish(s)
	eq(stats.maxPhase, P.Walk, "the stretch before the change is the walk's")
	check(math.abs(stats.maxSlice - SkyMaskPlan.Budget * 3) < 1e-9, "its length")
	local last = slicerAt()
	SkyMaskPlan.enter(last, P.Index)
	t += SkyMaskPlan.Budget * 1.2
	SkyMaskPlan.step(last)
	SkyMaskPlan.enter(last, P.Write)
	t += SkyMaskPlan.Budget * 0.9 -- under the budget: no step yields, finish closes it
	t += SkyMaskPlan.Budget * 2
	eq(SkyMaskPlan.finish(last).maxPhase, P.Write, "the slice finish closes")
end)

-- The glass rule: the test's own materials (strings), colours ({ r, g, b } from 0 to 1) and parts. A part reads back
-- what Roblox stores: its Transparency and colour channels as float32, so a finish's double values never equal them
-- exactly. The failure it catches: J's facade panes (a glazing finish in SmoothPlastic, see-through, not Material
-- Glass) were not counted as glass, so J never got wet glass.
type Rgb = { r: number, g: number, b: number }
type GlassPart = { material: string, transparency: number, color: Rgb }
local F32 = buffer.create(4) -- one float32
local function f32(v: number): number
	buffer.writef32(F32, 0, v)
	return buffer.readf32(F32, 0)
end
local function byte(r: number, g: number, b: number): Rgb
	return { r = r / 255, g = g / 255, b = b / 255 } -- Color3.fromRGB's division, as a finish holds its colour
end
local function stored(c: Rgb): Rgb
	return { r = f32(c.r), g = f32(c.g), b = f32(c.b) }
end
local GLASS, PLASTIC, METAL = "Glass", "SmoothPlastic", "Metal"
local CLEAR = { material = PLASTIC, color = byte(101, 150, 203), transparency = 0.85 } -- a transparency f32 can't hold
local GUARD = { material = GLASS, color = byte(40, 60, 80), transparency = 0.68 }
local colourReads = 0
local READS: SkyMaskPlan.GlassReads<GlassPart, string, Rgb> = {
	material = function(p: GlassPart): string
		return p.material
	end,
	transparency = function(p: GlassPart): number
		return p.transparency
	end,
	color = function(p: GlassPart): Rgb
		colourReads += 1
		return p.color
	end,
	channels = function(c: Rgb): (number, number, number)
		return c.r, c.g, c.b
	end,
}
local function part(material: string, color: Rgb, transparency: number): GlassPart
	return { material = material, transparency = f32(transparency), color = stored(color) }
end

test("glass: a part in a glazing finish is glass whatever its material, as Material Glass is", function()
	check(f32(CLEAR.transparency) ~= CLEAR.transparency, "the finish's transparency is one float32 rounds")
	check(stored(CLEAR.color).r ~= CLEAR.color.r, "the stored colour differs from the finish's as a double")
	local m = SkyMaskPlan.glassMatch(GLASS, { CLEAR, GUARD }, READS)
	check(SkyMaskPlan.isGlass(m, part(PLASTIC, CLEAR.color, CLEAR.transparency)), "J's pane finish counts as glass")
	check(SkyMaskPlan.isGlass(m, part(GLASS, byte(1, 2, 3), 0)), "any Material Glass part counts")
	check(SkyMaskPlan.isGlass(m, part(GLASS, GUARD.color, GUARD.transparency)), "the guard finish counts")
	check(not SkyMaskPlan.isGlass(m, part(PLASTIC, byte(101, 150, 204), CLEAR.transparency)), "a colour a step off")
	check(not SkyMaskPlan.isGlass(m, part(METAL, CLEAR.color, CLEAR.transparency)), "another material")
	check(not SkyMaskPlan.isGlass(m, part(PLASTIC, CLEAR.color, GUARD.transparency)), "another finish's transparency")
	check(not SkyMaskPlan.isGlass(m, part(PLASTIC, CLEAR.color, 0)), "an opaque part in the finish's colour")
	local none = SkyMaskPlan.glassMatch(GLASS, {}, READS)
	check(not SkyMaskPlan.isGlass(none, part(PLASTIC, CLEAR.color, CLEAR.transparency)), "no glazing: only Glass")
end)

test("glass: the colour is read only once the material and transparency match", function()
	local m = SkyMaskPlan.glassMatch(GLASS, { CLEAR }, READS)
	colourReads = 0
	SkyMaskPlan.isGlass(m, part(METAL, CLEAR.color, CLEAR.transparency))
	SkyMaskPlan.isGlass(m, part(PLASTIC, CLEAR.color, 0))
	SkyMaskPlan.isGlass(m, part(GLASS, CLEAR.color, 0))
	eq(colourReads, 0, "no colour read for a near miss or Material Glass")
	SkyMaskPlan.isGlass(m, part(PLASTIC, CLEAR.color, CLEAR.transparency))
	eq(colourReads, 1, "one colour read for a candidate")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skymaskplan: " .. table.concat(failed, ", "))
end
