--!strict
-- Offline check (brief 52 item 2) that every outside seat built from code faces the way a sitter expects: its
-- LookVector points away from its backrest, and a cafe chair's (and a Sky Garden tea cushion's) toward its table. On
-- build_mock_test's mock of the Roblox API (real CFrame.Angles and LookVector), with the real Kit and every
-- DalbitContext module, it builds:
--   StreetKit.bench and StreetKit.cafe alone at HEADINGS facings, where a bench's Seat also looks along its f;
--   District.build (the streets, decks, cafe sets and the transit stop), SkyGarden.build and SeoulSite.build (the Seoul
--   2100 site's ring benches, from SeoulPlan).
-- A Seat's back is the nearest part named in BACKS whose top rises above the Seat's and whose plan footprint comes
-- within BACK_REACH of the Seat's centre; a Seat with none is backless (counted, its facing checked only against a tea
-- table). Prints the Seats per root and per back kind, a FAIL line per wrong Seat (the first few per kind), then
-- "ALL PASS" or errors. Run by its driver from the repo root:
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
local BACK_REACH = 3 -- studs: a back's footprint within this of its Seat's centre (a street bench is 2 deep)
local TABLE_REACH = 4 -- studs: a cafe table's or tea table's centre within this of its Seat's
local AWAY = -0.5 -- the most a unit LookVector may point at its back (cos 120 degrees)
local TOWARD = 0.5 -- the least it points at its table (cos 60 degrees)
local ALONG_F = 0.99 -- the least a StreetKit bench's Seat looks along its f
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

-- a vector's plan part (world X and Z), unit
local function flat(v: any): any
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0 then f.Unit else f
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

-- the point of a back's plan footprint nearest p, at p's height
local function nearestOn(back: any, p: any): any
	local o = back.CFrame:PointToObjectSpace(p)
	local hx, hz = back.Size.X / 2, back.Size.Z / 2
	return back.CFrame * Vector3.new(math.clamp(o.X, -hx, hx), o.Y, math.clamp(o.Z, -hz, hz))
end

local function backOf(seat: any, backs: { any }): (any, any)
	local top = seat.Position.Y + seat.Size.Y / 2
	local best, bestTo, bestD = nil, nil, BACK_REACH
	for _, b in backs do
		if b.Position.Y + b.Size.Y / 2 > top then
			local to = nearestOn(b, seat.Position) - seat.Position
			local d = Vector3.new(to.X, 0, to.Z).Magnitude
			if d <= bestD then
				best, bestTo, bestD = b, to, d
			end
		end
	end
	return best, bestTo
end

local function tableOf(seat: any, tables: { any }, name: string): any
	local best, bestD = nil, TABLE_REACH
	for _, t in tables do
		local d = Vector3.new(t.Position.X - seat.Position.X, 0, t.Position.Z - seat.Position.Z).Magnitude
		if t.Name == name and d <= bestD then
			best, bestD = t, d
		end
	end
	return best
end

local function where(seat: any): string
	local p = seat.Position
	return string.format("the Seat in %s at world (%.1f, %.1f, %.1f)", seat.Parent.Name, p.X, p.Y, p.Z)
end

-- checks every Seat under root; returns the count per kind (its back's name, or backless)
local function checkRoot(label: string, root: any): { [string]: number }
	local seats, backs, tables = seatsAndParts(root)
	local counts: { [string]: number } = {}
	local atTables = 0
	for _, seat in seats do
		local look = flat(seat.CFrame.LookVector)
		local back, to = backOf(seat, backs)
		local kind = if back ~= nil then back.Name else "backless"
		counts[kind] = (counts[kind] or 0) + 1
		if back ~= nil and look:Dot(flat(to)) > AWAY then
			fail(
				label .. " " .. kind,
				where(seat) .. string.format(" looks toward its back (%.2f)", look:Dot(flat(to)))
			)
		end
		local tableName = if kind == SN.ChairBack then CAFE_TABLE elseif back == nil then TEA_TABLE else nil
		local t = if tableName ~= nil then tableOf(seat, tables, tableName) else nil
		if kind == SN.ChairBack and t == nil then
			fail(label .. " " .. kind, where(seat) .. " has no cafe table within reach")
		elseif t ~= nil then
			atTables += 1
			if look:Dot(flat(t.Position - seat.Position)) < TOWARD then
				fail(label .. " " .. kind, where(seat) .. " doesn't face its table")
			end
		end
	end
	local line = {}
	for kind, n in counts do
		table.insert(line, kind .. " " .. n)
	end
	table.sort(line)
	print(string.format("%s: %d Seats (%s), %d at a table", label, #seats, table.concat(line, ", "), atTables))
	return counts
end

-- ---------------------------------------------------------------- StreetKit's pieces at every heading
local turn = 2 * math.pi
for k = 0, HEADINGS - 1 do
	local a = k * turn / HEADINGS
	local f = { math.cos(a), math.sin(a) }
	local bench = new("Model")
	StreetKit.bench(bench, 0, 0, 0, f)
	local counts = checkRoot(string.format("StreetKit.bench f (%.2f, %.2f)", f[1], f[2]), bench)
	check(counts[SN.BenchBack] == 1, "the bench has one Seat, paired with its back slats")
	for _, d in m.GetDescendants(bench) do
		if d.ClassName == SN.Seat then
			-- f in plan is world (f1, 0, -f2)
			local along = flat(d.CFrame.LookVector):Dot(Vector3.new(f[1], 0, -f[2]))
			check(along >= ALONG_F, string.format("the bench's Seat looks along f (%.2f)", along))
		end
	end
	local cafe = new("Model")
	StreetKit.cafe(cafe, 0, 0, 0, f)
	counts = checkRoot(string.format("StreetKit.cafe f (%.2f, %.2f)", f[1], f[2]), cafe)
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
checkRoot("District", district)

local holder = new("Folder")
built("SkyGarden.build", function()
	ctxModule("SkyGarden").build(holder)
end)
checkRoot("SkyGarden", holder)

local site = new("Model")
built("SeoulSite.build", function()
	local kit = { Kit = Kit, Finish = Context.Finish, Walls = req(m.FindFirstChild(Build, "Walls")) }
	ctxModule("SeoulSite").build(site, ctxModule("SeoulPlan"), kit)
end)
checkRoot("SeoulSite", site)

for kind, n in shown do
	if n > SHOW then
		print(string.format("     %s: %d more", kind, n - SHOW))
	end
end
if failures > 0 then
	error(string.format("seat_facing: %d failures", failures))
end
print("ALL PASS")
