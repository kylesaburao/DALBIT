--!strict
-- Fixed plant and rack takeoffs. The hall network hands off each drop at
-- its socket centre and each plant feed at the hall end of the transit.
local N = require("./DataCentreNative")
local R = require("./DataCentreKitRacks")
local Layout = require("./DataCentreNetworkLayout")
local Union = require("./DataCentreUnion")
local S = Layout.Service
local P, K, M = N.P, N.Kit, N.MetresPerStud
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local L, B = R.End, R.Plant
local Terminals = {}
export type Profile = { bus: number, depth: number, ladder: number, pipe: number, vertical: number, socket: number }
type Cache = { [string]: BasePart }

-- A pair of stand-offs seats the riser on the end louvres. The short boot
-- picks up the 45-degree station of the existing swept floor connection.
-- Local stock keeps the first cylinder's pivot when the union is cloned.
local function riser(landing: Layout.Landing, index: number, radius: number): BasePart
	local row, side, at = landing.row, landing.side, landing.at
	local run = R.run(N.Plan.rows[row], N.Plan.counts[row])
	local edge = if side == 1 then run.stop else run.start
	local skin = edge + side * (run.cheek - L.PlateDepth)
	local front = skin + side * L.Tongue - at.u
	local elbow = L.Elbow / math.sqrt(2)
	local foot = R.Mains[index].height - L.Elbow + elbow
	local knee = L.Heel + L.Ring
	local parts: { BasePart } = {}
	local tube = K.cylinder(nil, "Riser", 0, 0, knee / M, at.h / M, radius / M, P.Stainless, DETAIL)
	tube.CanQuery = false
	table.insert(parts, tube)
	table.insert(
		parts,
		K.tube(
			nil,
			"Boot",
			(front + side * elbow) / M,
			0,
			foot / M,
			0,
			0,
			(knee + radius) / M,
			radius / M,
			P.Stainless,
			DETAIL
		)
	)
	for _, h in { L.Heel + R.Step, R.Height - L.PlateHeight - R.Step } do
		local seat = K.box(
			nil,
			"Clamp",
			front / M,
			-L.Tongue / M,
			(h - L.Tongue) / M,
			side * radius / (2 * M),
			L.Tongue / M,
			(h + L.Tongue) / M,
			P.Stainless,
			DETAIL
		)
		table.insert(parts, seat)
	end
	return Union.join(parts)
end

local function waterDrop(parent: Instance, landing: Layout.Landing, radius: number, cache: Cache)
	local index = if landing.id == S.Supply then 1 else 2
	local key = landing.id .. tostring(landing.side)
	local die = cache[key]
	if not die then
		die = riser(landing, index, radius)
		cache[key] = die
	end
	local p = landing.at
	local drop = die:Clone()
	drop.Name = landing.id .. "Riser"
	drop.CFrame = N.cf(p.u, p.v, 0) * die.CFrame
	drop.Parent = parent
	-- Recess the keyed cap towards the cabinet to stay inside its cheek.
	local x = p.u - landing.side * (L.Jacket - radius)
	local band = P[R.Insulators[index]]
	N.boxAt(parent, landing.id .. "Union", x, p.v, p.h, 2 * L.Jacket, 2 * L.Jacket, L.Ring, 0, band, DETAIL)
end

local function fibreDrop(parent: Instance, at: Layout.Point, jacket: number)
	local cap = R.LadderHeight + L.Ring + R.Rail / 2
	local size = math.min(L.Tube, jacket)
	N.boxAt(parent, "OpticalBoot", at.u, at.v, cap + L.Tongue / 2, L.Ring, L.Ring, L.Tongue, 0, P.Fin, DETAIL)
	N.boxAt(
		parent,
		"OpticalTail",
		at.u,
		at.v,
		(at.h + cap) / 2,
		size,
		size,
		at.h - cap - 2 * L.Tongue,
		0,
		P.Ceramic,
		DETAIL
	)
	N.boxAt(parent, "OpticalUnion", at.u, at.v, at.h, L.Ring, L.Ring, L.Ring, 0, P.Grate, DETAIL)
end

-- A removable through-wall cassette fills the actual square in the solid
-- transom. External and internal ends clamp the feed on opposite faces.
local function transit(parent: Instance, at: Layout.Point, wall: number, side: number, finish: N.Finish): number
	local inner = wall + side * R.Utility.Wall
	local r = R.PortSize
	N.boxAt(parent, "Transit", (inner + wall) / 2, at.v, at.h, R.Utility.Wall, r, r, 0, P.Grate, DETAIL)
	for _, face in R.Sides do
		local u = if face == side then inner else wall
		N.boxAt(
			parent,
			"Gasket",
			u + face * R.Rim,
			at.v,
			at.h,
			2 * R.Rim,
			r + 2 * R.Rim,
			r + 2 * R.Rim,
			0,
			finish,
			DETAIL
		)
	end
	return inner
end

-- Tie both headers of one electrical plant together. The front header
-- carries the step down to the sealed service outlet above its own door.
local function feed(parent: Instance, landing: Layout.Landing, main: Profile)
	local p, side = landing.at, landing.side
	local area = if landing.id == S.A then N.Plan.plant.A else N.Plan.plant.B
	local metal = if landing.id == S.A then P.Grate else P.Fin
	local key = if landing.id == S.A then P.Stainless else P.Brass
	local wall = area[if side < 0 then 3 else 1][1]
	local inner = transit(parent, p, wall, side, key)
	local back, front = R.bank(area, side).axis, R.bank(area, -side).axis
	local h = B.BusHeight
	local step = (front + inner) / 2
	local function trunk(x: number, y: number, z: number)
		N.boxAt(parent, "Collector", (x + y) / 2, p.v, z, math.abs(y - x), main.bus, main.depth, 0, metal, DETAIL)
	end
	trunk(back, step, h)
	trunk(step, inner, p.h)
	trunk(wall, p.u, p.h)
	for _, axis in { back, front } do
		N.tube(parent, "Takeoff", axis, p.v - B.Skin, h, axis, p.v + B.Skin, h, B.ReturnPipe, key, DETAIL)
	end
	N.boxAt(parent, "Crank", step, p.v, (p.h + h) / 2, main.vertical, main.vertical, h - p.h, 0, metal, DETAIL)
	for _, z in { p.h, h } do
		N.boxAt(parent, "Mitre", step, p.v, z, main.socket, main.socket, B.Skin, 0, key, DETAIL)
	end
end

-- Rise from the exchanger body, cross above the tank header, and descend
-- between the inspection face and the tanks. Both ends support each link.
local function cooling(parent: Instance, landing: Layout.Landing, main: Profile)
	local p = landing.at
	local area = N.Plan.plant.Cooling
	local bank = R.bank(area, 1)
	local key = if landing.id == S.Supply then P.Ceramic else P.Brass
	local wall = area[3][1]
	local inner = transit(parent, p, wall, landing.side, key)
	local pickup = bank.centre - B.Panel / 2
	local drop = (bank.axis + inner) / 2
	local high = B.BusHeight + B.Wheel + B.ReturnPipe
	local function pipe(x: number, z: number, u: number, h: number)
		N.tube(parent, "Coolant", x, p.v, z, u, p.v, h, main.pipe, P.Stainless, DETAIL)
	end
	pipe(pickup, R.PlantTop, pickup, high)
	pipe(pickup, high, drop, high)
	pipe(drop, high, drop, p.h)
	pipe(drop, p.h, inner, p.h)
	pipe(wall, p.h, p.u, p.h)
	N.cylinder(parent, "HXPort", pickup, p.v, R.PlantTop, R.PlantTop + L.Ring, B.Skin / 2, key, DETAIL)
	for _, point in { { pickup, high }, { drop, high }, { drop, p.h } } do
		local bend = N.boxAt(parent, "Bend", point[1], p.v, point[2], B.Skin, B.Skin, B.Skin, 0, P.Fin, DETAIL) :: Part
		bend.Shape = Enum.PartType.Ball
	end
end

function Terminals.build(parent: Instance, graph: Layout.Graph, main: Profile, branch: Profile, jacket: number)
	local stock: Cache = {}
	local group = N.model(parent, "Terminals")
	for _, landing in graph.landings do
		local id, p = landing.id, landing.at
		local power = id == S.A or id == S.B
		if landing.row == 0 then
			local plant = N.model(group, id)
			if power then
				feed(plant, landing, main)
			else
				cooling(plant, landing, main)
			end
		elseif power then
			local key = if id == S.A then P.Stainless else P.Brass
			N.boxAt(group, "Tap" .. id, p.u, p.v, p.h + L.Tongue / 2, R.Rail, branch.socket, L.Tongue, 0, key, DETAIL)
		elseif id == S.Fibre then
			fibreDrop(group, p, jacket)
		else
			waterDrop(group, landing, branch.pipe, stock)
		end
	end
	for _, die in stock do
		die:Destroy()
	end
end

return table.freeze(Terminals)
