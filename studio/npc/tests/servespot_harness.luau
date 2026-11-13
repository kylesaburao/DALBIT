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
-- (c) no seat in the Building loses its stand: every seat whose Seat-face stand a body could take has a stand under
--     ServeSpot.reaches' rule (the first reach whose stand a body can take), LoungeGroup_<first LOUNGE_Y>.Sofa_W's
--     seats included (their chair-back stand runs into the west glass; the failure this catches is a stand the
--     chair-back rule lost). A body can take a stand as LifeStaff checks it, stood in for on the mock: floorBy (the
--     highest collidable top under the point, from the seat's top height down Kit.Npc.FloorProbe under the seat, at or
--     below the seat's bottom; nothing collidable on the line from the seat to it, Kit.Npc.AgentHeight / 2 up) and
--     clear (no collidable part in a Kit.Npc.StandRoom box from StandStep over that floor to AgentHeight, square to
--     the building's frame); a stand with the path agent's room too (2 * AgentRadius) is roomy, else tight.
-- It prints how far the table chairs' stands move against the Seat-face rule (one line per distance) and, by the name
-- of the model each seat sits in, how many seats' stands went from what to what. Returns how many checks passed;
-- errors on the first failure.
local ctx: any, ServeSpot: any = ...
local m: any, req: any = ctx.methods, ctx.requireModule

local Kit = req(ctx.kit.Kit)
local BuildingFrame = req(ctx.kit.BuildingFrame)
local Plan = Kit.Plan
local GAP, RADIUS, STEP = Kit.Npc.ServeGap, Kit.House.AgentRadius, Kit.Npc.StandStep
local HEIGHT, ROOM, PROBE = Kit.Npc.AgentHeight, Kit.Npc.StandRoom, Kit.Npc.FloorProbe
local TOL = 1e-6 -- studs: the frame's float error on the plate
local CELL = Plan.SEAT_PITCH -- studs: the plan cells the collidable parts are filed by (a query tests a handful)
local SAMPLE = 0.05 -- studs: the steps the floor and the sight line are sampled at

local CLASS = table.freeze({ Seat = "Seat", Model = "Model" })
local CHAIR_PREFIX = "Chair_" -- Furniture.chair's chairs at a table (Furniture.grillTable's and the dining tables')
local TABLE_PREFIX = "GrillTable_" -- Furniture.grillTable's chunk names, GrillTable_<x>_<y>
local E1 = CHAIR_PREFIX .. "E1" -- a north-south table's first chair on its east side (Furniture.tableGeometry's label)
local NAME_TAIL = "[_%d%.%-]+.*$" -- a model name's place suffix (_<x>_<y>, _<label>), cut to group seats by kind
local LOUNGE = "LoungeGroup_" .. Plan.LOUNGE_Y[1] -- Build's main-floor lounge group (Zones.Main.Lounge's chunk name)
local SOFA_W = "Sofa_W" -- its sofa with its back on the west, against the glass
local VERDICT = table.freeze({ Roomy = "roomy", Tight = "tight", Blocked = "blocked", NoFloor = "no floor" })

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
local seats = {}
for _, d in m.GetDescendants(ctx.root) do
	if d.ClassName == CLASS.Seat then
		table.insert(seats, d)
		local at, back, across = frameOf(d)
		local model = d.Parent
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
local short, crowded = {}, {}
for _, c in chairs do
	if clearOf(c.new, c) < GAP - TOL then
		table.insert(short, c.model.Parent.Name .. "." .. c.model.Name)
	end
	for _, o in chairs do
		if o ~= c and math.abs(o.y - c.y) <= STEP and clearOf(c.new, o) < RADIUS - TOL then
			table.insert(
				crowded,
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
	#crowded == 0,
	"(b) every stand is the agent's radius clear of every other chair on its floor"
		.. (if #crowded > 0 then ": not " .. table.concat(crowded, "; ") else "")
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

-- ---------------------------------------------------------------- (c) no seat loses its stand
type V = { number }
type Obb = { part: any, c: V, u: { V }, h: V, lo: V, hi: V }
local function v3(x: number, y: number, z: number): V
	return { x, y, z }
end
local function sub(a: V, b: V): V
	return v3(a[1] - b[1], a[2] - b[2], a[3] - b[3])
end
local function dot3(a: V, b: V): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function cross(a: V, b: V): V
	return v3(a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1])
end
local function vec(p: any): V
	return v3(p.X, p.Y, p.Z)
end
local function obb(part: any, c: V, u: { V }, h: V): Obb
	local ex = {}
	for k = 1, 3 do
		ex[k] = 0
		for i = 1, 3 do
			ex[k] += math.abs(u[i][k]) * h[i]
		end
	end
	return { part = part, c = c, u = u, h = h, lo = sub(c, ex), hi = v3(c[1] + ex[1], c[2] + ex[2], c[3] + ex[3]) }
end

-- every collidable part, filed by the plan cells its box covers
local cells: { [string]: { Obb } } = {}
for _, d in m.GetDescendants(ctx.root) do
	if ctx.BASEPART[d.ClassName] and d.CanCollide then
		local cf, s = d.CFrame, d.Size
		local o = obb(
			d,
			vec(cf.Position),
			{ vec(cf.RightVector), vec(cf.UpVector), vec(cf.LookVector) },
			v3(s.X / 2, s.Y / 2, s.Z / 2)
		)
		for i = math.floor(o.lo[1] / CELL), math.floor(o.hi[1] / CELL) do
			for j = math.floor(o.lo[3] / CELL), math.floor(o.hi[3] / CELL) do
				local key = i .. "," .. j
				cells[key] = cells[key] or {}
				table.insert(cells[key], o)
			end
		end
	end
end
local function near(x: number, z: number, r: number): { Obb }
	local seen, out = {}, {}
	for i = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
		for j = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
			local filed: { Obb } = cells[i .. "," .. j] or {}
			for _, o in filed do
				if not seen[o] then
					seen[o] = true
					table.insert(out, o)
				end
			end
		end
	end
	return out
end
local function inside(o: Obb, q: V): boolean
	local d = sub(q, o.c)
	for i = 1, 3 do
		if math.abs(dot3(d, o.u[i])) > o.h[i] then
			return false
		end
	end
	return true
end
-- whether two boxes overlap (separating axes: each one's three, and their nine cross products)
local function overlap(a: Obb, b: Obb): boolean
	local axes = {}
	for i = 1, 3 do
		table.insert(axes, a.u[i])
		table.insert(axes, b.u[i])
		for j = 1, 3 do
			local c = cross(a.u[i], b.u[j])
			if dot3(c, c) > TOL then
				table.insert(axes, c)
			end
		end
	end
	local d = sub(b.c, a.c)
	for _, ax in axes do
		local ra, rb = 0, 0
		for i = 1, 3 do
			ra += math.abs(dot3(a.u[i], ax)) * a.h[i]
			rb += math.abs(dot3(b.u[i], ax)) * b.h[i]
		end
		if math.abs(dot3(d, ax)) > ra + rb - TOL then
			return false
		end
	end
	return true
end
local yaw = BuildingFrame.yawRadians(Kit.Building)
local frameX, frameZ = v3(math.cos(yaw), 0, -math.sin(yaw)), v3(math.sin(yaw), 0, math.cos(yaw))
-- NpcWalk.clear's box at floor point f, side wide
local function roomAt(f: V, side: number): boolean
	local hh = (HEIGHT - STEP) / 2
	local box = obb(nil, v3(f[1], f[2] + STEP + hh, f[3]), { frameX, v3(0, 1, 0), frameZ }, v3(side / 2, hh, side / 2))
	for _, o in near(f[1], f[3], side) do
		if overlap(box, o) then
			return false
		end
	end
	return true
end
-- NpcWalk.floorBy's point at flat (x, z) off seat, or nil
local function floorBy(seat: any, x: number, z: number): V?
	local top, bottom = seat.Position.Y + seat.Size.Y, seat.Position.Y - PROBE
	local best: number? = nil
	for _, o in near(x, z, 0) do
		local y = math.min(o.hi[2], top)
		while y >= math.max(o.lo[2], bottom) do
			if inside(o, v3(x, y, z)) then
				best = if best == nil then y else math.max(best, y)
				break
			end
			y -= SAMPLE
		end
	end
	if best == nil or best > seat.Position.Y - seat.Size.Y / 2 + TOL then
		return nil
	end
	local a, b = v3(seat.Position.X, seat.Position.Y + HEIGHT / 2, seat.Position.Z), v3(x, best + HEIGHT / 2, z)
	local n = math.ceil(math.sqrt(dot3(sub(b, a), sub(b, a))) / SAMPLE)
	for k = 1, n do
		local t = k / n
		local q = v3(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t)
		for _, o in near(q[1], q[3], 0) do
			if inside(o, q) then
				return nil
			end
		end
	end
	return v3(x, best, z)
end
-- what a body finds at the stand reach + ServeGap behind seat
local function verdict(seat: any, reach: number): string
	local at, back = frameOf(seat)
	local p = stand(at, back, reach)
	local f = floorBy(seat, p.x, p.z)
	if f == nil then
		return VERDICT.NoFloor
	elseif not roomAt(f, ROOM) then
		return VERDICT.Blocked
	end
	return if roomAt(f, 2 * RADIUS) then VERDICT.Roomy else VERDICT.Tight
end
local function usable(x: string): boolean
	return x == VERDICT.Roomy or x == VERDICT.Tight
end
local lost, sofaW, tally = {}, 0, {}
for _, seat in seats do
	local look = seat.CFrame.LookVector
	if look.X * look.X + look.Z * look.Z > TOL then
		local before = verdict(seat, seat.Size.Z / 2)
		local after = VERDICT.NoFloor
		for _, reach in ServeSpot.reaches(seat) do
			after = verdict(seat, reach)
			if usable(after) then
				break
			end
		end
		local name = seat.Parent.Name
		if usable(before) and not usable(after) then
			table.insert(lost, seat.Parent.Parent.Name .. "." .. name)
		end
		if name == SOFA_W and seat.Parent.Parent.Name == LOUNGE and usable(after) then
			sofaW += 1
		end
		local k = string.gsub(name, NAME_TAIL, "") .. ": " .. before .. " to " .. after
		tally[k] = (tally[k] or 0) + 1
	end
end
check(#lost == 0, "(c) no seat loses its stand" .. (if #lost > 0 then ": " .. table.concat(lost, ", ") else ""))
check(sofaW > 0, string.format("(c) %s.%s keeps its stands (%d seats)", LOUNGE, SOFA_W, sofaW))
local kinds = {}
for k in tally do
	table.insert(kinds, k)
end
table.sort(kinds)
for _, k in kinds do
	print(string.format("      %s, %d seats", k, tally[k]))
end
return passed
