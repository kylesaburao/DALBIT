--!strict
-- The harness studio/npc/tests/servespot.luau hands to build_mock_test.luau's mock (its EXTRA.harness, with
-- ServeSpot as EXTRA.gate), run once the mock has built the Building on Kit.Building's frame. Not a suite: servespot.luau
-- runs it. A table chair is a Model named Chair_<label> (Furniture.chair at a table) holding a Seat; its footprint is
-- the flat rectangle, square to its seat's facing, round its collidable parts; a stand is where LifeStaff.serverWant
-- has a server stand behind a seat, Kit.Npc.ServeGap past ServeSpot.backOf along the seat's back. It checks:
-- (a) lower west room 4's south table's chair E1 (MOONLIGHT's Play: its stand at plan (27.4, 171.0) had no path):
--     measured from the Seat's own back face, the stand stands nearer the chair than ServeGap, so the path agent
--     (Kit.House.AgentRadius) there clears the chair by less than ServeGap less its radius (the failure this test
--     catches); measured from the chair's back (ServeSpot.backOf) it stands ServeGap clear of it;
-- (b) every table chair's stand on both floors stands at least ServeGap clear of its own chair's footprint and at least
--     the path agent's radius clear of every other chair's on its floor (seats within Kit.Npc.StandStep in height).
-- It prints how far the stands move against the Seat-face rule, by chair (one line per distance) and, for the
-- Building's other seats (stools, benches, booths, loungers), by the name of the model each sits in. Returns how many
-- checks passed; errors on the first failure.
local ctx: any, ServeSpot: any = ...
local m: any, req: any = ctx.methods, ctx.requireModule

local Kit = req(ctx.kit.Kit)
local BuildingFrame = req(ctx.kit.BuildingFrame)
local Plan = Kit.Plan
local GAP, RADIUS, STEP = Kit.Npc.ServeGap, Kit.House.AgentRadius, Kit.Npc.StandStep
local TOL = 1e-6 -- studs: the frame's float error on the plate
local SHOWN = 0.01 -- studs: moves are shown to this

local CLASS = table.freeze({ Seat = "Seat", Model = "Model" })
local CHAIR_PREFIX = "Chair_" -- Furniture.chair's chairs at a table (Furniture.grillTable's and the dining tables')
local TABLE_PREFIX = "GrillTable_" -- Furniture.grillTable's chunk names, GrillTable_<x>_<y>
local E1 = CHAIR_PREFIX .. "E1" -- a north-south table's first chair on its east side (Furniture.tableGeometry's label)
local NAME_TAIL = "[_%d%.%-]+.*$" -- a model name's place suffix (_<x>_<y>, _<label>), cut to group seats by kind

local passed = 0
local function check(ok: boolean, what: string)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end

type Flat = { x: number, z: number }
type Chair = {
	seat: any,
	model: any,
	at: Flat,
	y: number,
	back: Flat,
	across: Flat,
	foot: { a0: number, a1: number, b0: number, b1: number },
	old: Flat,
	new: Flat,
}

local function dot(a: Flat, b: Flat): number
	return a.x * b.x + a.z * b.z
end

-- a seat's flat place and the unit behind it (its LookVector flattened, reversed), and the unit across it
local function frameOf(seat: any): (Flat, Flat, Flat)
	local look = seat.CFrame.LookVector
	local len = math.sqrt(look.X * look.X + look.Z * look.Z)
	local back = { x = -look.X / len, z = -look.Z / len }
	return { x = seat.Position.X, z = seat.Position.Z }, back, { x = -back.z, z = back.x }
end

-- the stand gap past a reach behind a seat
local function stand(at: Flat, back: Flat, reach: number): Flat
	return { x = at.x + back.x * (reach + GAP), z = at.z + back.z * (reach + GAP) }
end

-- the flat footprint of a model's collidable parts, square to back and across, relative to at
local function footprint(model: any, at: Flat, back: Flat, across: Flat)
	local f = { a0 = math.huge, a1 = -math.huge, b0 = math.huge, b1 = -math.huge }
	for _, d in m.GetDescendants(model) do
		if ctx.BASEPART[d.ClassName] and d.CanCollide then
			local b = ServeSpot.boxOf(d)
			local rel = { x = b.x - at.x, z = b.z - at.z }
			local ea, eb = ServeSpot.extent(b, across), ServeSpot.extent(b, back)
			f.a0, f.a1 = math.min(f.a0, dot(rel, across) - ea), math.max(f.a1, dot(rel, across) + ea)
			f.b0, f.b1 = math.min(f.b0, dot(rel, back) - eb), math.max(f.b1, dot(rel, back) + eb)
		end
	end
	return f
end

-- how far flat point p stands from chair c's footprint (0 inside it)
local function clearOf(p: Flat, c: Chair): number
	local rel = { x = p.x - c.at.x, z = p.z - c.at.z }
	local a, b = dot(rel, c.across), dot(rel, c.back)
	local da = math.max(c.foot.a0 - a, a - c.foot.a1, 0)
	local db = math.max(c.foot.b0 - b, b - c.foot.b1, 0)
	return math.sqrt(da * da + db * db)
end

local function plate(p: Flat, y: number): string
	local x, py = BuildingFrame.toPlate(Kit.Building, ctx.env.Vector3.new(p.x, y, p.z))
	return string.format("(%.2f, %.2f)", x, py)
end

-- ---------------------------------------------------------------- every seat
local chairs: { Chair } = {}
type Moved = { n: number, most: number }
local others: { [string]: Moved } = {}
for _, d in m.GetDescendants(ctx.root) do
	if d.ClassName == CLASS.Seat then
		local at, back, across = frameOf(d)
		local model = d.Parent
		local move = ServeSpot.backOf(d) - d.Size.Z / 2
		if model.ClassName == CLASS.Model and string.sub(model.Name, 1, #CHAIR_PREFIX) == CHAIR_PREFIX then
			table.insert(chairs, {
				seat = d,
				model = model,
				at = at,
				y = d.Position.Y,
				back = back,
				across = across,
				foot = footprint(model, at, back, across),
				old = stand(at, back, d.Size.Z / 2),
				new = stand(at, back, ServeSpot.backOf(d)),
			})
		elseif move > SHOWN / 2 then
			local kind = string.gsub(model.Name, NAME_TAIL, "")
			local o: Moved = others[kind] or { n = 0, most = 0 }
			o.n, o.most = o.n + 1, math.max(o.most, move)
			others[kind] = o
		end
	end
end
check(#chairs > 0, string.format("the Building holds %d table chairs", #chairs))

-- ---------------------------------------------------------------- (a) lower west room 4's chair E1
local ys = Plan.WEST_ROOM_TABLES[#Plan.WEST_ROOM_TABLES]
local tableName = TABLE_PREFIX .. Plan.WEST_ROOM_TABLE_X .. "_" .. ys[1]
local e1: Chair? = nil
for _, c in chairs do
	if c.model.Name == E1 and c.model.Parent.Name == tableName then
		e1 = c
	end
end
assert(e1 ~= nil, "(a) no " .. tableName .. "." .. E1)
local oldClear, newClear = clearOf(e1.old, e1), clearOf(e1.new, e1)
print(
	string.format(
		"      %s.%s: the Seat-face stand %s is %.2f from the chair, the chair-back stand %s %.2f",
		tableName,
		E1,
		plate(e1.old, e1.y),
		oldClear,
		plate(e1.new, e1.y),
		newClear
	)
)
check(
	oldClear < GAP - TOL,
	string.format(
		"(a) from the Seat's face, the stand is %.2f from the chair, under ServeGap (the agent clears it by %.2f)",
		oldClear,
		oldClear - RADIUS
	)
)
check(
	newClear >= GAP - TOL,
	string.format("(a) from the chair's back, the stand is ServeGap (%.2f) clear of it", newClear)
)

-- ---------------------------------------------------------------- (b) every table chair's stand
local short, near = {}, {}
for _, c in chairs do
	if clearOf(c.new, c) < GAP - TOL then
		table.insert(short, c.model.Parent.Name .. "." .. c.model.Name)
	end
	for _, o in chairs do
		if o ~= c and math.abs(o.y - c.y) <= STEP and clearOf(c.new, o) < RADIUS - TOL then
			table.insert(
				near,
				string.format(
					"%s.%s by %s.%s (%.2f)",
					c.model.Parent.Name,
					c.model.Name,
					o.model.Parent.Name,
					o.model.Name,
					clearOf(c.new, o)
				)
			)
		end
	end
end
check(
	#short == 0,
	"(b) every stand is ServeGap clear of its own chair"
		.. (if #short > 0 then ": not " .. table.concat(short, ", ") else "")
)
check(
	#near == 0,
	"(b) every stand is the agent's radius clear of every other chair on its floor"
		.. (if #near > 0 then ": not " .. table.concat(near, "; ") else "")
)

-- ---------------------------------------------------------------- the moves
local byMove: { [string]: number } = {}
for _, c in chairs do
	local dx, dz = c.new.x - c.old.x, c.new.z - c.old.z
	local key = string.format("%.2f", math.sqrt(dx * dx + dz * dz))
	byMove[key] = (byMove[key] or 0) + 1
end
local keys = {}
for k in byMove do
	table.insert(keys, k)
end
table.sort(keys)
for _, k in keys do
	print(string.format("      %d table chairs' stands move %s further back", byMove[k], k))
end
local kinds = {}
for k in others do
	table.insert(kinds, k)
end
table.sort(kinds)
for _, k in kinds do
	print(string.format("      other seats in %s: %d move, at most %.2f", k, others[k].n, others[k].most))
end
return passed
