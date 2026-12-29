--!strict
-- Rack shop drawings in metres. Origin on the floor under the cabinet, service side +V.
-- Each batch has one finish and makes one reusable native part. The connecting pipework
-- seats inside its ferrules. Leave all fittings inside the row rectangle.
local R = {}
R.Pitch = 0.9
R.Depth = 1.25
R.Height = 2.5
R.Drawers = 10
R.Header = 0.25
R.Step = (R.Height - 2 * R.Header) / R.Drawers
R.Rail = 0.11
R.Shoulder = 0.39
R.Tray = 0.52
R.PlantTop = 3.8
R.Family = table.freeze({ Compute = "Compute", Network = "Network", Storage = "Storage" })
R.Kinds = table.freeze({ R.Family.Compute, R.Family.Network, R.Family.Storage })
R.Sides = table.freeze({ -1, 1 })
R.Feed = table.freeze({ "A", "B" })
R.OpticalRadius = 0.022
R.End = table.freeze({
	Border = 0.045,
	Slats = 9,
	Louver = 0.045,
	PlateHeight = 0.45,
	PlateDepth = 0.028,
	Tube = 0.04,
	Tongue = 0.03,
	Ring = 0.06,
})
R.RoofLength = 0.54
R.StoragePeriod = 8
R.NetworkPeriod = 16
R.Ink = table.freeze({ UnitCount = 12, Padding = 2 })
R.Plant = table.freeze({
	Vents = 5,
	Cabinets = 5,
	Pitch = 1.8,
	Width = 1.5,
	Skin = 0.12,
	Panel = 0.5,
	StandOff = 2,
	BusHeight = 3.38,
	BayWidth = 2.6,
	Pumps = 4,
	PumpPitch = 2.3,
	Pipe = 0.13,
	ReturnPipe = 0.18,
	Flange = 0.23,
	Wheel = 0.3,
	Plates = 18,
	PlatePitch = 0.18,
	CartHeight = 0.85,
	CartWidth = 0.9,
	CartLength = 1.5,
})
export type Piece = { u: number, v: number, h: number, du: number, dv: number, dh: number, r: number? }
export type Group = { name: string, finish: string, parts: { Piece } }
local function batch(groups: { Group }, name: string, finish: string): Group
	local group: Group = { name = name, finish = finish, parts = {} }
	table.insert(groups, group)
	return group
end
local function box(g: Group, u: number, v: number, h: number, du: number, dv: number, dh: number)
	table.insert(g.parts, { u = u, v = v, h = h, du = du, dv = dv, dh = dh })
end
local function pipe(g: Group, x: number, y: number, z: number, x1: number, y1: number, z1: number, r: number)
	table.insert(g.parts, { u = x, v = y, h = z, du = x1 - x, dv = y1 - y, dh = z1 - z, r = r })
end

-- One set of power drops, paired quick disconnects and exposed fibres for each drawer.
local function service(groups: { Group }, railTop: number)
	local hood, steel, brass = "Hood", "Stainless", "Brass"
	local sockets = batch(groups, "OpticalPorts", hood)
	local comb = batch(groups, "Combs", steel)
	local tags = batch(groups, "Collars", brass)
	local fibres: { Group } = {}
	local hoses = batch(groups, "Hoses", hood)
	local manifold = batch(groups, "Manifolds", steel)
	local drops = batch(groups, "TapBoxes", "Fin")
	local bundleU, bundleV, bend = 0.36, 0.579, 0.09
	local trayBase = railTop - R.Rail
	for _, side in R.Sides do
		local shoulder = side * R.Shoulder
		box(drops, 0, shoulder, trayBase - 0.05, 0.19, 0.15, 0.10)
		pipe(hoses, 0, shoulder, R.Height, 0, shoulder, trayBase - 0.1, 0.037)
		local u = -0.36 + side * 0.04
		pipe(manifold, u, bundleV, 0.06, u, bundleV, R.Height - 0.09, 0.027)
		pipe(manifold, u, bundleV, 0.06, u, 0.45, 0.06, 0.027)
	end
	for strand = 0, 2 do
		local loom = batch(groups, "OpticalBundle" .. strand, "Ceramic")
		table.insert(fibres, loom)
		local y = bundleV + (strand - 1) * 0.022
		pipe(loom, bundleU, y, R.Header + R.Step / 2 + bend, bundleU, y, trayBase - 0.08, 0.009)
		pipe(loom, bundleU, y, trayBase - 0.08, bundleU, R.Tray, trayBase, 0.009)
	end
	for i = 1, R.Drawers do
		local h = R.Header + (i - 0.5) * R.Step
		box(sockets, 0.129, 0.53, h, 0.145, 0.04, 0.083)
		box(comb, 0.252, bundleV, h, 0.022, 0.073, 0.084)
		box(tags, 0.252, 0.62, h, 0.024, 0.009, 0.036)
		for strand = -1, 1 do
			local loom = fibres[strand + 2]
			local y = bundleV + strand * 0.022
			local x = 0.13 + strand * 0.026
			pipe(loom, x, 0.54, h, x, y, h, 0.009)
			pipe(loom, x, y, h, bundleU - bend, y, h, 0.009)
			-- Chorded quarter-turn from the horizontal comb to the vertical riser.
			local x0, z0 = bundleU - bend, h
			local chords = 4
			for j = 1, chords do
				local theta = j * math.pi / 2 / chords
				local x1, z1 = bundleU - bend + bend * math.sin(theta), h + bend * (1 - math.cos(theta))
				pipe(loom, x0, y, z0, x1, y, z1, 0.009)
				x0, z0 = x1, z1
			end
		end
		for _, side in R.Sides do
			local z = h + side * 0.048
			local u = -0.36 + side * 0.04
			pipe(tags, -0.21, 0.50, z, -0.21, 0.56, z, 0.031)
			pipe(hoses, -0.21, 0.56, z, -0.21, bundleV, z, 0.019)
			pipe(hoses, -0.21, bundleV, z, u, bundleV, z, 0.019)
			pipe(tags, -0.26, bundleV, z, -0.283, bundleV, z, 0.023)
		end
	end
end

function R.cabinet(family: string, railTop: number): { Group }
	local groups: { Group } = {}
	local steel, fin, grate = "Stainless", "Fin", "Grate"
	-- The chassis is the only collider. Both skins stop short of the service envelope.
	box(batch(groups, "Chassis", grate), 0, -0.06, R.Height / 2, R.Pitch - 0.012, 1.08, R.Height)
	local face = batch(groups, "DrawerFaces", fin)
	local back = batch(groups, "Intake", fin)
	local pulls = batch(groups, "Handles", steel)
	local vents = batch(groups, "Grilles", "Black")
	local locks = batch(groups, "Latches", "Brass")
	local fans = batch(groups, "PowerPacks", "Hood")
	for _, side in R.Sides do
		box(back, side * 0.411, -0.612, R.Height / 2, 0.03, 0.024, R.Height - 0.04)
		box(face, side * 0.42, 0.494, R.Height / 2, 0.028, 0.028, R.Height - 0.04)
	end
	for i = 1, 6 do
		local x = (i - 3.5) * 0.118
		box(fans, x, 0.508, R.Header / 2, 0.105, 0.056, 0.17)
		box(locks, x, 0.54, R.Header / 2, 0.056, 0.008, 0.018)
	end
	for i = 1, R.Drawers do
		local h = R.Header + (i - 0.5) * R.Step
		box(face, 0, 0.495, h, 0.59, 0.03, R.Step - 0.018)
		box(back, 0, -0.61, h, 0.75, 0.02, R.Step - 0.032)
		for _, side in R.Sides do
			local x = side * 0.278
			for _, endSide in R.Sides do
				box(pulls, x, 0.534, h + endSide * 0.065, 0.021, 0.048, 0.02)
			end
			box(pulls, x, 0.558, h, 0.021, 0.018, 0.15)
		end
		if family == R.Family.Storage then
			for col = 1, 4 do
				local x = (col - 4) * 0.056 + 0.019
				box(vents, x, 0.522, h, 0.049, 0.024, 0.158)
				box(locks, x, 0.54, h - 0.03, 0.029, 0.012, 0.056)
			end
		elseif family == R.Family.Network then
			for col = 1, 6 do
				local x = (col - 6) * 0.034 + 0.02
				for _, side in R.Sides do
					box(vents, x, 0.52, h + side * 0.036, 0.028, 0.02, 0.047)
				end
				box(locks, x, 0.514, h, 0.018, 0.008, 0.012)
			end
		else
			for slat = 1, 12 do
				box(vents, 0.035 - (slat - 1) * 0.018, 0.518, h + 0.02, 0.011, 0.016, 0.103)
			end
			box(locks, -0.07, 0.519, h - 0.055, 0.116, 0.018, 0.02)
		end
	end
	service(groups, railTop)
	return groups
end

function R.run(rect: { number }, count: number)
	local length = rect[3] - rect[1]
	local cheek = (length - count * R.Pitch) / 2
	assert(cheek > 0 and cheek < R.Pitch / 2, "Rack count disagrees with run length")
	assert(math.abs(rect[4] - rect[2] - R.Depth) < 1e-6, "Rack depth disagrees with run")
	return { start = rect[1] + cheek, stop = rect[3] - cheek, middle = (rect[2] + rect[4]) / 2, cheek = cheek }
end

return table.freeze(R)
