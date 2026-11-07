--!strict
-- Offline tests for the stadium's tower shapes (studio/club/client/TowerShapes.luau): the target round the ring, the nearest
-- column, the fan's heights and the direct aim; the plan's Pylons (the ring's order, every laser row's tower); and, by
-- segment against box over SeoulPlan's own part rows with StadiumLaserStops' excludes, each shape on every Wall and Speaker
-- laser at the real Kit's values: the first thing each beam meets is the target tower's lattice and no beam crosses its
-- own truss. Cylinders count as their boxes and every part as solid, so this is the plan's geometry and not a Studio cast.
-- Each shape's share prints as a PASS line.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/tower_shapes.luau kit studio/npc/tests/kit.luau
local kitSrc, stubsHostSrc = ...
local BuildNames = require("../../../build/BuildNames")
local SeoulNames = require("../../../context/SeoulNames")
local SeoulPlan = require("../../../context/SeoulPlan")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local StadiumRigNames = require("../../client/StadiumRigNames")
local TowerShapes = require("../../client/TowerShapes")
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end
local NEAR = 1e-3
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= NEAR
end

-- ---------------------------------------------------------------- the pure rules
local VALUES: TowerShapes.Values = { lowZ = 20, fanShare = 0.5, past = 1, perTower = 1 }
check(TowerShapes.target(1, 1, 8) == 2 and TowerShapes.target(8, 1, 8) == 1, "the next tower, round the ring")
check(TowerShapes.target(7, 4, 8) == 3 and TowerShapes.target(4, 4, 8) == 8, "the tower opposite, round the ring")

local PYLONS: { TowerShapes.Pylon } = {
	{ Index = 1, Columns = { { x = 0, y = 0, z = 80 } } },
	{ Index = 2, Columns = { { x = 10, y = 0, z = 80 }, { x = 20, y = 0, z = 80 } } },
	{ Index = 3, Columns = {} },
}
local nearest = TowerShapes.column(PYLONS, 1, 1, 18, 3)
check(nearest ~= nil and nearest.x == 20, "the target's column nearest the lens")
check(TowerShapes.column(PYLONS, 2, 1, 0, 0) == nil, "a target with no columns has none")

local TOP = 100
check(
	TowerShapes.low(VALUES, nil) == VALUES.lowZ and TowerShapes.low(VALUES, { Z = 30 }) == 30,
	"the wall's Z, else lowZ"
)
local LOW = VALUES.lowZ
check(TowerShapes.height(VALUES, LOW, TOP, 0, 1, 5) == LOW, "at scan 0 the first beam stands at the low end")
check(near(TowerShapes.height(VALUES, LOW, TOP, 0, 5, 5), 60), "at scan 0 the last beam spans the fan's share")
check(near(TowerShapes.height(VALUES, LOW, TOP, 1, 5, 5), TOP), "at scan 1 the last beam stands at the top")
check(near(TowerShapes.height(VALUES, LOW, TOP, 1, 1, 5), 60), "at scan 1 the first beam a fan's share under it")
check(near(TowerShapes.height(VALUES, LOW, TOP, 0.5, 3, 5), 60), "at scan 0.5 the fan's middle is the middle")
check(
	near(TowerShapes.height(VALUES, LOW, TOP, 2, 5, 5), TOP) and TowerShapes.height(VALUES, LOW, TOP, -1, 1, 5) == LOW,
	"the scan holds to 0..1"
)

-- plan (13, 4), world Z -4, from the world's origin at level: a 3-4-5 run, and 12 up makes 13
local dx, dy, dz, reach = TowerShapes.aim(10, 5, 0, { x = 13, y = 4, z = 80 }, 17, 1)
check(near(dx, 3 / 13) and near(dy, 12 / 13) and near(dz, -4 / 13), "the aim's world direction: plan y is world -Z")
check(near(reach, 14), "the reach is the distance and past")

-- ---------------------------------------------------------------- the plan's table
local PROD = SeoulShowPlan.Production
local ACTUAL: TowerShapes.Values = Kit.ShowVenues.hanmadang.Show.TowerShapes
local ACTUAL_LOW = TowerShapes.low(ACTUAL, (PROD :: any).LaserWall)
local AIMS = PROD.Names.LaserAim
local COMPOUNDS = #SeoulPlan.Production.Compounds
check(#PROD.Pylons == COMPOUNDS, "Pylons has every tower")
local centre = PROD.Spots.Floor.Centre
local turn = 0
for i, pylon in PROD.Pylons do
	local nextOne = PROD.Pylons[i % #PROD.Pylons + 1]
	local function azimuth(p: TowerShapes.Pylon): number
		local c = p.Columns[1]
		return math.atan2(c.y - centre.y, c.x - centre.x)
	end
	turn += (azimuth(nextOne) - azimuth(pylon)) % (2 * math.pi)
	check(pylon.Index == i, "tower " .. i .. "'s row is its Index")
	for _, column in pylon.Columns do
		check(column.z > ACTUAL_LOW, "tower " .. i .. "'s column tops the low end")
	end
end
check(near(turn, 2 * math.pi), "Pylons runs once round the ring, counter-clockwise")

-- ---------------------------------------------------------------- a beam against the plan's boxes
type Box = {
	cx: number,
	cy: number,
	cz: number,
	-- half sizes along the part's axes, and its axes' world directions as columns
	hx: number,
	hy: number,
	hz: number,
	r: { number },
	-- the farthest a corner stands from the centre
	bound: number,
	-- what stops a beam: every part, but for the laser's own (StadiumLaserStops' list)
	rig: boolean,
	speaker: number,
	compound: number,
	lattice: boolean,
}
-- the generator's model names under Production (seoul_production_compounds.py, seoul_production_fixtures.py)
local RIG_MODEL, LATTICE_MODELS = "Rig", table.freeze({ Pylon = true, Ladder = true })
local COLS = SeoulNames.Rows.Columns
local PC, MC, AC = COLS.Parts, COLS.Models, COLS.Attachments
local SHAPE_CYL, LEAST = "cyl", 0.05 -- the rows' cylinder and the engine's least part size

-- the part's world axes (SeoulRows' transform): yaw about Y, then pitch about Z, then roll about X
local function axes(yaw: number, pitch: number, roll: number): { number }
	local a, b, c = math.rad(yaw), math.rad(pitch), math.rad(roll)
	local ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
	return {
		ca * cb,
		-ca * sb * cc + sa * sc,
		ca * sb * sc + sa * cc,
		sb,
		cb * cc,
		-cb * sc,
		-sa * cb,
		sa * sb * cc + ca * sc,
		-sa * sb * sc + ca * cc,
	}
end

-- each model's path of names from its section, top first
local function pathOf(section: any, model: number): { string }
	local out: { string } = {}
	local at = model
	while at ~= 0 do
		local row = section.Models[at]
		table.insert(out, 1, section.Strings[row[MC.name]])
		at = row[MC.parent]
	end
	return out
end

local fixtures: { [string]: any } = {}
for _, row in SeoulPlan.Production.Fixtures do
	fixtures[row.BindingKey] = row
end

local function classify(box: Box, path: { string })
	local top = path[1]
	if top == RIG_MODEL then
		box.rig = true
		for _, name in path do
			local row = fixtures[name]
			if row ~= nil and row.Family == PROD.Names.Family.Speaker then
				box.rig, box.speaker = false, row.Pylon
			end
		end
	elseif top ~= nil and string.sub(top, 1, #StadiumRigNames.CompoundPrefix) == StadiumRigNames.CompoundPrefix then
		box.compound = assert(tonumber(string.sub(top, #StadiumRigNames.CompoundPrefix + 1)))
		box.lattice = LATTICE_MODELS[path[2]] == true
	end
end

local boxes: { Box } = {}
local function addSection(section: any, production: boolean)
	local paths: { [number]: { string } } = {}
	for _, row in section.Parts do
		local size = { x = row[PC.sx], y = row[PC.sz], z = row[PC.sy] }
		if section.Strings[row[PC.shape]] == SHAPE_CYL then
			local d = math.min(size.y, size.z)
			size.y, size.z = d, d
		end
		local hx, hy, hz = math.max(size.x, LEAST) / 2, math.max(size.y, LEAST) / 2, math.max(size.z, LEAST) / 2
		local box: Box = {
			cx = row[PC.cx],
			cy = row[PC.cz],
			cz = -row[PC.cy],
			hx = hx,
			hy = hy,
			hz = hz,
			r = axes(row[PC.yaw], row[PC.pitch], row[PC.roll]),
			bound = math.sqrt(hx * hx + hy * hy + hz * hz),
			rig = false,
			speaker = 0,
			compound = 0,
			lattice = false,
		}
		if production then
			local model = row[PC.model]
			local path = paths[model]
			if path == nil then
				path = pathOf(section, model)
				paths[model] = path
			end
			classify(box, path)
		end
		table.insert(boxes, box)
	end
end
for _, key in { "Site", "Stadium", "Production", "Towers", "Below", "Roof" } do
	local section = (SeoulPlan :: any)[key]
	if section ~= nil and section.Parts ~= nil then
		addSection(section, key == SeoulNames.Models.Production)
	end
end

-- where the ray enters and leaves the box; entry past exit is a miss
local function enters(b: Box, ox: number, oy: number, oz: number, ux: number, uy: number, uz: number): (number, number)
	local r = b.r
	local px, py, pz = ox - b.cx, oy - b.cy, oz - b.cz
	local lo, hi = -math.huge, math.huge
	for axis = 1, 3 do
		local ax, ay, az = r[axis], r[axis + 3], r[axis + 6]
		local half = if axis == 1 then b.hx elseif axis == 2 then b.hy else b.hz
		local p, d = px * ax + py * ay + pz * az, ux * ax + uy * ay + uz * az
		if d == 0 then
			if math.abs(p) > half then
				return 1, 0
			end
		else
			local t0, t1 = (-half - p) / d, (half - p) / d
			lo, hi = math.max(lo, math.min(t0, t1)), math.min(hi, math.max(t0, t1))
		end
	end
	return lo, hi
end

-- the boxes whose bound touches the world line from (ox, oz) to (ex, ez) in plan: a shape's beams share their plan line
local function nearLine(ox: number, oz: number, ex: number, ez: number): { Box }
	local vx, vz = ex - ox, ez - oz
	local len2 = vx * vx + vz * vz
	local out: { Box } = {}
	for _, b in boxes do
		local t = math.clamp(((b.cx - ox) * vx + (b.cz - oz) * vz) / len2, 0, 1)
		local gx, gz = ox + vx * t - b.cx, oz + vz * t - b.cz
		if gx * gx + gz * gz <= b.bound * b.bound then
			table.insert(out, b)
		end
	end
	return out
end

-- every Wall and Speaker laser's lens in plan-height world terms (Y the plan's z), and its row
type Lens = { key: string, tower: number, x: number, y: number, z: number }
local function lensesOf(): { Lens }
	local out: { Lens } = {}
	local P = SeoulPlan.Production
	for _, a in P.Attachments do
		if P.Strings[a[AC.name]] == BuildNames.Rig.Origin then
			local part = P.Parts[a[AC.part]]
			local path = pathOf(P, part[PC.model])
			for _, name in path do
				local row = fixtures[name]
				if row ~= nil and (row.Aim == AIMS.Wall or row.Aim == AIMS.Speaker) and row.Pylon > 0 then
					local r = axes(part[PC.yaw], part[PC.pitch], part[PC.roll])
					local lx, ly, lz = a[AC.ox], a[AC.oz], -a[AC.oy]
					table.insert(out, {
						key = name,
						tower = row.Pylon,
						x = part[PC.cx] + r[1] * lx + r[2] * ly + r[3] * lz,
						y = part[PC.cz] + r[4] * lx + r[5] * ly + r[6] * lz,
						z = -part[PC.cy] + r[7] * lx + r[8] * ly + r[9] * lz,
					})
				end
			end
		end
	end
	return out
end
local lenses = lensesOf()
local TOWERS = #PROD.Pylons
check(#lenses == 4 * TOWERS, "every Wall and Speaker laser has a lens: " .. #lenses)

local SHAPE_NAMES = table.freeze({ "octagon", "squares", "star", "cross" })
local SCANS = table.freeze({ 0, 0.25, 0.5, 0.75, 1 })

-- one shape over every lens: beams on target, beams in all, beams that cross their own truss
local function runShape(offset: number): (number, number, number)
	local onTarget, total, crossed = 0, 0, 0
	for _, lens in lenses do
		local target = TowerShapes.target(lens.tower, offset, TOWERS)
		local column = assert(TowerShapes.column(PROD.Pylons, lens.tower, offset, lens.x, -lens.z))
		local list = nearLine(lens.x, lens.z, column.x, -column.y)
		for _, scan in SCANS do
			for k = 1, PROD.LaserBeams do
				local z = TowerShapes.height(ACTUAL, ACTUAL_LOW, column.z, scan, k, PROD.LaserBeams)
				local ux, uy, uz, far = TowerShapes.aim(lens.x, lens.y, lens.z, column, z, ACTUAL.past)
				local first: Box? = nil
				local at = far
				local crosses = false
				for _, b in list do
					local own = b.compound == lens.tower or b.speaker == lens.tower
					if not b.rig then
						local lo, hi = enters(b, lens.x, lens.y, lens.z, ux, uy, uz)
						if lo <= hi and lo > 0 and lo < far then
							if own then
								crosses = crosses or b.lattice or b.speaker == lens.tower
							elseif lo < at then
								first, at = b, lo
							end
						end
					end
				end
				total += 1
				if first ~= nil and first.compound == target and first.lattice then
					onTarget += 1
				end
				if crosses then
					crossed += 1
				end
			end
		end
	end
	return onTarget, total, crossed
end

for offset, name in SHAPE_NAMES do
	local onTarget, total, crossed = runShape(offset)
	check(onTarget == total, `{name}: {onTarget} of {total} beams land on the target's lattice`)
	check(crossed == 0, `{name}: {crossed} beams cross their own truss`)
end

if failures > 0 then
	error(`{failures} check(s) failed`)
end
print("DONE ALL PASS")
