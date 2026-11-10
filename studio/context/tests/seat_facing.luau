-- Offline sign check (brief 52 item 2) that every outside seat built from code faces the way a sitter expects: its
-- LookVector dotted with the way to its back is negative, and a cafe chair's (and a Sky Garden tea cushion's) dotted with
-- the way to its table is positive. No distance, height or angle threshold: only signs. On build_mock_test's mock of the
-- Roblox API (real CFrame.Angles and LookVector), with the real Kit and every DalbitContext module, it builds:
--   StreetKit.bench and StreetKit.cafe alone at HEADINGS facings, where a bench's Seat also looks along its f (positive dot);
--   District.build (the streets, decks, cafe sets and the transit stop), SkyGarden.build and SeoulSite.build (the Seoul
--   2100 site's ring benches, from SeoulPlan).
-- A Seat's back and table come from the Seat's own model (its Parent): the back is the part named in BACKS in that model
-- nearest the Seat's centre, the table the TableTop (cafe chair) or TeaTable (a Seat with no back) nearest it. The model
-- holds several pieces, so the nearest one is the pick; it is a ranking, with no reach limit. A Seat whose model holds no
-- back is backless (counted, its facing checked only against a tea table). Each root is then rebuilt in memory with every
-- Seat turned 180 degrees: all of its sign checks must fail, which proves the checks bite. Prints the Seats per root and
-- per back kind, a FAIL line per wrong Seat (the first few per kind), then "ALL PASS" or errors. Run by its driver from
-- the repo root:
--     python3 studio/context/tests/seat_facing_test.py
-- The driver bundles build_mock_test's sources with this chunk; its arguments are the mock's context table and a
-- chunk returning { sources = { [module name] = source }, templates = { [name] = source } } for DalbitContext.

-- build_mock_test's context (its stand-in Instances, methods and require) and the module sources: dynamic by nature
local ctx: any, SRC: string = ...
local env, m, req = ctx.env, ctx.methods, ctx.requireModule
local args = assert(loadstring(SRC))()
local new = env.Instance.new
local Vector3 = env.Vector3

-- ServerStorage as Studio holds it: a fresh DalbitBuild (cloned from the mock's) beside DalbitContext, as
-- mock_snapshot.py lays it out, so Kit reads its sibling ContextPlan
local tree = new("Folder")
local kitFolder = m.Clone(ctx.kit)
kitFolder.Parent = tree
local dc = new("Folder")
dc.Name = "DalbitContext"
dc.Parent = tree
for name, src in args.sources do
	local mod = new("ModuleScript")
	mod.Name = name
	rawset(mod, "__source", src)
	mod.Parent = dc
end
for name, src in args.templates do
	local s = new("Script")
	s.Name = name
	rawset(s, "__source", src)
	s.Parent = dc
end
local function ctxModule(name: string): any
	return req(m.FindFirstChild(dc, name))
end
local Kit = req(m.FindFirstChild(kitFolder, "Kit"))
local Build = m.FindFirstChild(kitFolder, "Build")
local StreetKit = ctxModule("StreetKit")
local Context = ctxModule("Context")
local SN = StreetKit.Names

-- the backrests' part names: StreetKit's own, Fitout's and Furniture's seat backs ("Back") and the transit stop's
-- glass (District's ShelterGlass), which those constructors name inline
local BACKS = {
	[SN.BenchBack] = true,
	[SN.BenchUpright] = true,
	[SN.ChairBack] = true,
	Back = true,
	ShelterGlass = true,
}
local CAFE_TABLE = SN.TableTop
local TEA_TABLE = "TeaTable" -- SkyGarden's tea table top, named inline there
local HEADINGS = 8 -- facings StreetKit's pieces are built at, a full turn evenly
local SHOW = 5 -- FAIL lines printed per kind, the rest counted

local failures = 0
local shown: { [string]: number } = {}
local function fail(kind: string, what: string)
	failures += 1
	shown[kind] = (shown[kind] or 0) + 1
	if shown[kind] <= SHOW then
		print("FAIL " .. kind .. ": " .. what)
	end
end
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local function seatsAndParts(root: any): ({ any }, { any }, { any })
	local seats, backs, tables = {}, {}, {}
	for _, d in m.GetDescendants(root) do
		if d.ClassName == SN.Seat then
			table.insert(seats, d)
		elseif ctx.BASEPART[d.ClassName] and BACKS[d.Name] then
			table.insert(backs, d)
		elseif ctx.BASEPART[d.ClassName] and (d.Name == CAFE_TABLE or d.Name == TEA_TABLE) then
			table.insert(tables, d)
		end
	end
	return seats, backs, tables
end

-- the part (any, when names is nil) named in names, among the Seat's own model (its Parent), nearest the point
local function nearestInModel(model: any, parts: { any }, names: { [string]: boolean }?, at: any): any
	local best, bestD = nil, math.huge
	for _, p in parts do
		if p.Parent == model and (names == nil or names[p.Name]) then
			local d = (p.Position - at).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

-- the Seat's back: the nearest back in its own model, when that back's nearest Seat in the model is this one (a model
-- can hold one shared back, such as the transit stop's glass, beside Seats that have none)
local function backOf(seat: any, seats: { any }, backs: { any }): any
	local back = nearestInModel(seat.Parent, backs, BACKS, seat.Position)
	if back == nil then
		return nil
	end
	local owner = nearestInModel(seat.Parent, seats, nil, back.Position)
	return if owner == seat then back else nil
end

local function where(seat: any): string
	local p = seat.Position
	return string.format("the Seat in %s at world (%.1f, %.1f, %.1f)", seat.Parent.Name, p.X, p.Y, p.Z)
end

-- checks every Seat under root, each turned half a turn when flip; returns the count per kind and the sign checks made
local function checkRoot(label: string, root: any, flip: boolean): ({ [string]: number }, number, number)
	local seats, backs, tables = seatsAndParts(root)
	local counts: { [string]: number } = {}
	local atTables, checks, wrong = 0, 0, 0
	local turn = if flip then -1 else 1
	local function verdict(kind: string, bad: boolean, what: string)
		checks += 1
		if bad then
			wrong += 1
			if not flip then
				fail(label .. " " .. kind, what)
			end
		end
	end
	for _, seat in seats do
		local look = seat.CFrame.LookVector * turn
		local back = backOf(seat, seats, backs)
		local kind = if back ~= nil then back.Name else "backless"
		counts[kind] = (counts[kind] or 0) + 1
		if back ~= nil then
			verdict(kind, look:Dot(back.Position - seat.Position) >= 0, where(seat) .. " looks toward its back")
		end
		local tableNames = if kind == SN.ChairBack
			then { [CAFE_TABLE] = true }
			elseif back == nil then { [TEA_TABLE] = true }
			else nil
		local t = if tableNames ~= nil then nearestInModel(seat.Parent, tables, tableNames, seat.Position) else nil
		if kind == SN.ChairBack and t == nil then
			verdict(kind, true, where(seat) .. " has no cafe table in its model")
		elseif t ~= nil then
			atTables += 1
			verdict(kind, look:Dot(t.Position - seat.Position) <= 0, where(seat) .. " doesn't face its table")
		end
	end
	if not flip then
		local line = {}
		for kind, n in counts do
			table.insert(line, kind .. " " .. n)
		end
		table.sort(line)
		print(string.format("%s: %d Seats (%s), %d at a table", label, #seats, table.concat(line, ", "), atTables))
	end
	return counts, checks, wrong
end

-- checks root as built, then with every Seat turned half a turn: each of its sign checks must then fail
local function checkBoth(label: string, root: any): { [string]: number }
	local counts, checks = checkRoot(label, root, false)
	local _, flippedChecks, flippedWrong = checkRoot(label, root, true)
	check(
		flippedChecks == checks and flippedWrong == checks,
		string.format("%s: %d of %d sign checks fail with every Seat turned 180 degrees", label, flippedWrong, checks)
	)
	return counts
end

-- ---------------------------------------------------------------- StreetKit's pieces at every heading
local turn = 2 * math.pi
for k = 0, HEADINGS - 1 do
	local a = k * turn / HEADINGS
	local f = { math.cos(a), math.sin(a) }
	local bench = new("Model")
	StreetKit.bench(bench, 0, 0, 0, f)
	local counts = checkBoth(string.format("StreetKit.bench f (%.2f, %.2f)", f[1], f[2]), bench)
	check(counts[SN.BenchBack] == 1, "the bench has one Seat, paired with its back slats")
	for _, d in m.GetDescendants(bench) do
		if d.ClassName == SN.Seat then
			-- f in plan is world (f1, 0, -f2)
			local along = d.CFrame.LookVector:Dot(Vector3.new(f[1], 0, -f[2]))
			check(along > 0, "the bench's Seat looks along f")
		end
	end
	local cafe = new("Model")
	StreetKit.cafe(cafe, 0, 0, 0, f)
	counts = checkBoth(string.format("StreetKit.cafe f (%.2f, %.2f)", f[1], f[2]), cafe)
	check(counts[SN.ChairBack] == 2, "the cafe set has two Seats, each paired with its chair back")
end

-- ---------------------------------------------------------------- the district, the Sky Garden and the Seoul site
local function built(label: string, fn: () -> ())
	local trace = ""
	local ok = xpcall(fn, function(e: unknown)
		trace = debug.traceback(tostring(e))
	end)
	check(ok, label .. " builds" .. (if ok then "" else ": " .. trace))
end

local district = new("Folder")
built("District.build", function()
	ctxModule("District").build(district)
end)
checkBoth("District", district)

local holder = new("Folder")
built("SkyGarden.build", function()
	ctxModule("SkyGarden").build(holder)
end)
checkBoth("SkyGarden", holder)

local site = new("Model")
built("SeoulSite.build", function()
	local kit = { Kit = Kit, Finish = Context.Finish, Walls = req(m.FindFirstChild(Build, "Walls")) }
	ctxModule("SeoulSite").build(site, ctxModule("SeoulPlan"), kit)
end)
checkBoth("SeoulSite", site)

for kind, n in shown do
	if n > SHOW then
		print(string.format("     %s: %d more", kind, n - SHOW))
	end
end
if failures > 0 then
	error(string.format("seat_facing: %d failures", failures))
end
print("ALL PASS")
