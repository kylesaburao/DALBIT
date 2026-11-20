-- Offline tests for where grill pieces with no point of their own lie (brief 73: GrillLay, on FoodRules.grillLattices):
-- at Kit's numbers a full grill of each size class (a Small pan, a Large pan, the trench's first and last sections) lays
-- 2 or 4 strips, its bites (a strip's share of the length), its sides (the thin cut's footprint, a side's slots) and
-- every mix of them that its capacity allows, in a sample of orders (one and its reverse), with no two pieces
-- overlapping and every piece on the grate. The pans' radii and the trench's sections come from Plan and Kit as Furniture and Build derive them. Plan.luau and Kit.luau are passed in as
-- source text and loaded in a shim environment (as grill_v2.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/grill_lay.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local GrillLay = require("../GrillLay")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
-- a colour with the methods Kit's other sections call while loading
local function colour(r, g, b)
	return {
		R = r,
		G = g,
		B = b,
		Lerp = function(self)
			return self
		end,
	}
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
-- the standard globals Plan and Kit use while loading
local GLOBALS = {
	assert = assert,
	bit32 = bit32,
	error = error,
	ipairs = ipairs,
	math = math,
	next = next,
	os = os,
	pairs = pairs,
	pcall = pcall,
	print = print,
	select = select,
	setmetatable = setmetatable,
	string = string,
	table = table,
	tonumber = tonumber,
	tostring = tostring,
	type = type,
	typeof = typeof,
	unpack = table.unpack,
	utf8 = utf8,
	warn = warn,
}
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = GLOBALS })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

local Plan = modules.Plan

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- the grates, from Plan and Kit
local G, T, CUTS = Kit.Food.Grill, Kit.Food.Table, Kit.Food.Models.Cuts
local GAP = T.GrillGap
local P = G.Strip.Pieces
-- the largest cut's footprint: one cell of the grate (FoodGrill lays a grill's pieces on cells of it)
local CELL = { L = 0, W = 0 }
for _, cut in CUTS do
	CELL.L, CELL.W = math.max(CELL.L, cut.L), math.max(CELL.W, cut.W)
end

-- a pan's radius as Furniture.tableGeometry gives it: the grill hole's less the rim
local function pan(hoodR: number): GrillLay.Shape
	return { round = true, r = hoodR * Plan.GRILL_R - Kit.Detail.RIM_T, hx = 0, hz = 0 }
end

-- the trench's sections as Build.communalSections cuts them: Kit.Npc.CommunalRun stools a section, a section's span
-- running half way to its neighbours' stools and the first and last to the trench's ends
local function trenchSections(): { GrillLay.Shape }
	local duct = Plan.HWA_DUCT
	local stools = Plan.COMMUNAL_STOOLS
	local groups = {}
	for i = 1, #stools, Kit.Npc.CommunalRun do
		table.insert(groups, { lo = stools[i], hi = stools[math.min(#stools, i + Kit.Npc.CommunalRun - 1)] })
	end
	local out = {}
	for k, g in groups do
		local x0 = if k == 1 then duct[1] else (groups[k - 1].hi + g.lo) / 2
		local x1 = if k == #groups then duct[3] else (g.hi + groups[k + 1].lo) / 2
		table.insert(out, { round = false, r = 0, hx = (x1 - x0) / 2, hz = (duct[4] - duct[2]) / 2 })
	end
	return out
end

local GRATES: { { name: string, size: string, shape: GrillLay.Shape } } = {
	{ name = "a Small pan", size = "Small", shape = pan(Plan.HOOD_R_SMALL) },
	{ name = "a Large pan", size = "Large", shape = pan(Plan.HOOD_R) },
}
-- the trench's first and last sections stand for them all (the ends differ from the middle's)
local SECTIONS = trenchSections()
for _, k in { 1, #SECTIONS } do
	table.insert(GRATES, { name = "trench section " .. k, size = "Trench", shape = SECTIONS[k] })
end

-- a piece: its share of its cut's length, its cut and its slots
type Kind = { name: string, len: number, cut: GrillLay.Cut, slots: number }
local function kinds(cutKind: string): { Kind }
	local side = T.CutKind.Garlic
	return {
		{ name = "strip", len = 1, cut = CUTS[cutKind], slots = P },
		{ name = "side", len = 1, cut = CUTS[side], slots = G.Classes.Garlic.Slots },
		{ name = "bite", len = 1 / P, cut = CUTS[cutKind], slots = 1 },
	}
end

local function onGrate(shape: GrillLay.Shape, at: GrillLay.Pos, w: number, d: number): boolean
	local ax, az = math.abs(at.x) + w / 2, math.abs(at.z) + d / 2
	if shape.round then
		return ax * ax + az * az <= shape.r * shape.r + 1e-9
	end
	return ax <= shape.hx + 1e-9 and az <= shape.hz + 1e-9
end

-- lays pieces in the given order (a list of kinds), failing on the first with no place or one overlapping or off the grate
local function lay(shape: GrillLay.Shape, order: { Kind }): { GrillLay.Rect }
	local taken: { GrillLay.Rect } = {}
	for i, k in order do
		local at = GrillLay.free(shape, k.len, k.cut, taken, GAP, CELL)
		if at == nil then
			error(string.format("no place for piece %d of %d (a %s)", i, #order, k.name), 2)
		end
		local rect = GrillLay.rectOf(at, k.len, k.cut)
		truthy(onGrate(shape, at, rect.w, rect.d), "piece " .. i .. " (a " .. k.name .. ") is off the grate")
		for j, other in taken do
			truthy(not GrillLay.overlap(rect, other, GAP), "piece " .. i .. " overlaps piece " .. j)
		end
		table.insert(taken, rect)
	end
	return taken
end

-- every full mix of strips, sides and bites that the capacity holds, as piece counts
local function mixes(cap: number, k: { Kind }): { { number } }
	local out = {}
	for s = 0, cap // k[1].slots do
		for d = 0, (cap - s * k[1].slots) // k[2].slots do
			table.insert(out, { s, d, cap - s * k[1].slots - d * k[2].slots })
		end
	end
	return out
end

local function sequence(counts: { number }, k: { Kind }, first: { number }): { Kind }
	local order = {}
	for _, i in first do
		for _ = 1, counts[i] do
			table.insert(order, k[i])
		end
	end
	return order
end

-- a sample of the six orders: one and its reverse
local ORDERS = { { 1, 2, 3 }, { 3, 2, 1 } }

test("a side takes more slots than a bite, a strip its bites'", function()
	truthy(G.Classes.Garlic.Slots > 1, "garlic")
	eq(G.Classes.Mushroom.Slots, G.Classes.Garlic.Slots, "mushroom")
	eq(G.Classes.Kimchi.Slots, nil, "kimchi takes the whole-piece default")
	eq(G.Classes.Thin.Slots, nil, "meat takes the whole-piece default")
end)

for _, cutKind in { "thick", "thin" } do
	for _, grate in GRATES do
		test(
			grate.name .. ": a full grill of " .. cutKind .. " strips, bites and sides, every mix and order, lays clear",
			function()
				local cap = G.Capacity[grate.size]
				local k = kinds(cutKind)
				local n = 0
				for _, counts in mixes(cap, k) do
					for _, first in ORDERS do
						local ok, err = pcall(lay, grate.shape, sequence(counts, k, first))
						if not ok then
							error(
								string.format(
									"strips %d, sides %d, bites %d, order %s: %s",
									counts[1],
									counts[2],
									counts[3],
									table.concat(first, ""),
									tostring(err)
								),
								0
							)
						end
						n += 1
					end
				end
				truthy(n > 0, "mixes were tried")
			end
		)
	end
end

test("the doubled counts: 2 strips or 8 bites on a small grate, 4 strips or 16 bites on a Large pan", function()
	local k = kinds("thick")
	local small, large = G.Capacity.Small, G.Capacity.Large
	eq(small, 2 * P, "a Small grill holds 2 strips")
	eq(large, 4 * P, "a Large grill holds 4 strips")
	eq(#lay(pan(Plan.HOOD_R_SMALL), sequence({ small // P, 0, 0 }, k, { 1, 2, 3 })), 2)
	eq(#lay(pan(Plan.HOOD_R), sequence({ 0, 0, large }, k, { 1, 2, 3 })), 16)
end)

test("a grate with no room left has no place", function()
	local k = kinds("thick")
	local shape = pan(Plan.HOOD_R_SMALL)
	local taken: { GrillLay.Rect } = {}
	for _ = 1, 100 do
		local at = GrillLay.free(shape, k[1].len, k[1].cut, taken, GAP, CELL)
		if at == nil then
			return
		end
		table.insert(taken, GrillLay.rectOf(at, k[1].len, k[1].cut))
	end
	error("a Small pan never filled")
end)

-- ---------------------------------------------------------------- churn: the runtime's sequence of acts
-- strips go on, are cut into their bites where they lie, bites are taken one by one, sides go on and come off, in a
-- seeded random order, on the real Grill record at Kit's numbers: no two pieces ever overlap, and a piece goes on only
-- where GrillLay found it a place
local Grill = require("../../../ReplicatedStorage/DalbitFood/Grill")

local function rngOf(seed: number)
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function(n: number): number
		state = (state * 48271) % 2147483647
		return 1 + state % n
	end
end

local function rects(g: any, cuts: { [string]: GrillLay.Cut }, classCut: { [string]: string }): { GrillLay.Rect }
	local out = {}
	for _, p in g.pieces do
		table.insert(out, GrillLay.rectOf(p.pos, p.len, cuts[classCut[p.cls]]))
	end
	return out
end

local function churn(grate: { name: string, size: string, shape: GrillLay.Shape }, seed: number): (number, number)
	local pick = rngOf(seed)
	local g = Grill.new(grate.size, G)
	local classCut = { Thick = "thick", Thin = "thin", Garlic = T.CutKind.Garlic }
	local placed, refused = 0, 0
	local function freeFor(cls: string, len: number): GrillLay.Pos?
		return GrillLay.free(grate.shape, len, CUTS[classCut[cls]], rects(g, CUTS, classCut), GAP, CELL)
	end
	for step = 1, 400 do
		local act = pick(5)
		if act <= 2 then
			-- a strip, or a side, goes on where there is a place
			local cls = if act == 1 then "Thick" else "Garlic"
			local slots = if act == 1 then P else G.Classes.Garlic.Slots
			if Grill.fits(g, slots) then
				local at = freeFor(cls, 1)
				if at == nil then
					refused += 1
				else
					if act == 1 then
						Grill.placeStrip(g, "x", cls, step, nil, at, { x = 1, z = 0, length = CUTS.thick.L })
					else
						Grill.place(g, "x", cls, step, nil, at)
					end
					placed += 1
				end
			end
		elseif act == 3 then
			-- a strip is cut where it lies, in parts of a share each
			for _, piece in g.pieces do
				if piece.strip ~= 0 and piece.len > 1 / P + 1e-9 then
					Grill.cut(g, piece.id, 1 / P / piece.len, step)
					break
				end
			end
		else
			-- a part is taken off
			if #g.pieces > 0 then
				local piece = g.pieces[pick(#g.pieces)]
				if piece.len < 1 or piece.slots <= 1 or act == 5 then
					Grill.take(g, piece.id, step)
				end
			end
		end
		local laid = rects(g, CUTS, classCut)
		for i = 1, #laid do
			for j = i + 1, #laid do
				if GrillLay.overlap(laid[i], laid[j], 0) then
					error(string.format("%s, seed %d, step %d: pieces %d and %d overlap", grate.name, seed, step, i, j))
				end
			end
		end
	end
	return placed, refused
end

for _, grate in GRATES do
	test(
		grate.name .. ": strips cut in place, bites taken one by one and sides coming and going never overlap",
		function()
			local placed, refused = 0, 0
			for seed = 1, 20 do
				local p, r = churn(grate, seed)
				placed += p
				refused += r
			end
			print(string.format("      placed %d, no place found %d", placed, refused))
			truthy(placed > 0, "pieces were placed")
		end
	)
end

-- ---------------------------------------------------------------- NPC diners with every piece at a point
test(
	"NPC diners lay strips on free places of a Large pan, flare-ups reach them, and the grill fills and clears",
	function()
		local cfg = table.clone(G)
		cfg.NpcDistractChance = 0 -- attentive diners
		local large = GRATES[2]
		local g = Grill.new(large.size, cfg)
		local classCut = { Thick = "thick", Thin = "thin" }
		local state = 11
		local rng = {}
		function rng:NextNumber(lo: number?, hi: number?): number
			state = (state * 48271) % 2147483647
			local a, b = lo or 0, hi or 1
			return a + (b - a) * (state / 2147483647)
		end
		local strips = 3 * (G.Capacity.Large // P)
		local placed, taken, fullest, flares, boosted = 0, 0, 0, 0, 0
		for t = 0, 3000 do
			if placed < strips and Grill.fits(g, P) then
				local at = GrillLay.free(large.shape, 1, CUTS.thick, rects(g, CUTS, classCut), GAP, CELL)
				if at ~= nil then
					Grill.placeStrip(g, "x", "Thick", t, nil, at, { x = 1, z = 0, length = CUTS.thick.L })
					placed += 1
				end
			end
			fullest = math.max(fullest, Grill.used(g))
			for _, e in Grill.step(g, t, rng) do
				if e.kind == Grill.EVENT.FlareStart then
					flares += 1
				end
			end
			for _, piece in g.pieces do
				if piece.boost ~= nil then
					boosted += 1
				end
			end
			for _, a in Grill.npcStep(g, t, rng, cfg) do
				if a.kind == Grill.ACTION.Cut then
					Grill.cut(g, a.id, a.at or G.Strip.NpcCutAt, t)
				elseif a.kind == Grill.ACTION.Take then
					Grill.take(g, a.id, t)
					taken += 1
				end
			end
		end
		eq(placed, strips, "every strip found a place")
		eq(fullest, G.Capacity.Large, "the grill filled")
		truthy(flares > 0, "flare-ups started")
		truthy(boosted > 0, "a flare-up reached pieces lying at their points")
		eq(#g.pieces, 0, "the grill cleared")
		eq(taken, strips * P, "every bite was taken")
	end
)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
