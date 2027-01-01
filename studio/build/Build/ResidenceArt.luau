--!strict
-- A04 glass collection, planting and A05 promenade. Build into the Art
-- folder in residence metres. Frame owns the floor, ceilings and piers.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local Furniture = require("./ResidenceFurniture")
local Figures = require("./ResidenceArtFigures")
local Trees = require("./ResidenceArtTrees")
local K, P, L, M = N.Kit, N.P, N.Plan, N.MetresPerStud
local D, H, G = K.Detail, L.Hall, L.Gallery
local LINE = D.SEAM_W * M
local SKIN = D.FINISH_T * M
local EDGE = D.GLASS_T * M
local CEILING = Rooms.galleryCeiling
local DECOR = table.freeze({ decor = true })
local SIDES = table.freeze({ -1, 1 })
local LIGHT = table.freeze({ art = "Panel", down = "RestroomDown", shelf = "CaseGlow", wall = "Shaft" })
local NAMES = table.freeze({ jamb = "Jamb", trim = "Stile", bracket = "Anchor", hatch = "Fastener" })
-- Keep the full return behind each light box clear for servicing the back panels.
local MOUNT = Figures.mount
local ART_FOOT = L.Core.baseTop
local ART_HEAD = L.ArtTop - EDGE

local function artwork(parent: Instance, su: number, sv: number, index: number)
	local m, flush = K.chunk(Figures.titles[index])
	local mount = N.model(m, "Mount")
	local u = su * (MOUNT.innerU + MOUNT.outerU) / 2
	local v = sv * (MOUNT.innerV + MOUNT.outerV) / 2
	local yaw = math.deg(math.atan2(su, -sv))
	local d, w = MOUNT.halfDepth, MOUNT.halfWidth
	local function stock(
		node: Instance,
		name: string,
		x: number,
		y: number,
		width: number,
		depth: number,
		lo: number,
		hi: number,
		finish: N.Finish
	)
		local a, b = Furniture.offset(u, v, yaw, x, y)
		return N.boxAt(
			node,
			name,
			a,
			b,
			(lo + hi) / 2,
			width,
			depth,
			hi - lo,
			yaw,
			finish,
			if node == mount then nil else DECOR
		)
	end
	-- Stepped plinth, full-height bronze clamps and a captured glass face.
	stock(mount, "Shoe", 0, 0, 2 * w, 2 * d, 0, ART_FOOT - EDGE, P.BlackStone)
	stock(mount, "Bed", 0, 0, 2 * w, 2 * d, ART_FOOT - EDGE, ART_FOOT, P.Fin)
	stock(mount, "Crown", 0, 0, 2 * w, 2 * d, ART_HEAD, L.ArtTop, P.Fin)
	for _, side in SIDES do
		local x = side * (w - EDGE / 2)
		stock(mount, NAMES.jamb, x, 0, EDGE, 2 * d, ART_FOOT, ART_HEAD, P.Fin)
		stock(m, NAMES.trim, x, d + LINE / 2, LINE, LINE, ART_FOOT, ART_HEAD, P.Brass)
		stock(mount, NAMES.bracket, side * (w - d), d + LINE / 2, d, LINE, 0, EDGE, P.Brass)
	end
	w -= EDGE
	stock(mount, "ChampagneGlass", 0, d - EDGE / 2, w * 2, EDGE, ART_FOOT, ART_HEAD, P.Crystal)
	stock(mount, "RearPanel", 0, -d + LINE / 2, w * 2, LINE, ART_FOOT, ART_HEAD, P.Fin)
	K.structural(mount)
	local diffuser = stock(m, Figures.names.opal, 0, -d + LINE + SKIN / 2, w * 2, SKIN, ART_FOOT, ART_HEAD, P.Glow)
	K.light(diffuser, LIGHT.art, Enum.NormalId.Front)
	local a, b = Furniture.offset(u, v, yaw, 0, -d + LINE + SKIN + LINE / 2)
	Figures.build(N.model(m, Figures.names.portrait), N.cf(a, b, 0, yaw), index)
	local hatch = ART_FOOT / 2
	stock(m, "DriverAccess", 0, -d - LINE / 2, w, LINE, EDGE, ART_FOOT - 2 * EDGE, P.Fin)
	for _, side in SIDES do
		for _, row in SIDES do
			local at = hatch - EDGE / 2 + row * (hatch - 2 * EDGE)
			stock(
				m,
				NAMES.hatch,
				side * (w / 2 - EDGE),
				-d - LINE * 1.5,
				LINE,
				LINE,
				at - LINE / 2,
				at + LINE / 2,
				P.Brass
			)
		end
	end
	flush(parent)
end

-- Recessed seating faces the stairs from the straight returns. A row of
-- tapering oak fins contains each bay without advancing into the axes.
local function bay(m: Model, su: number, sv: number)
	local along = (L.AxisWidth / 2 + MOUNT.innerV) / 2
	local wall = H[3][1] - L.HallWall
	local width = L.AxisWidth / 2
	local depth = K.Plan.LOBBY_BENCH_D * M
	local yaw = su * 90
	local x, y = su * (wall - depth / 2 - EDGE), sv * along
	Furniture.bench(m, x, y, yaw, width, depth, 3, P.CharcoalWool)
	local count = math.floor(width / L.Core.stripPitch)
	for i = 1, count do
		local at = y + width * ((i - 0.5) / count - 0.5)
		local top = L.AxisHead - SKIN - EDGE * math.abs(i - (count + 1) / 2)
		N.boxAt(m, "Fluting", su * (wall - SKIN / 2), at, top / 2, width / count - LINE, SKIN, top, yaw, P.Oak, DECOR)
	end
	local tube =
		N.boxAt(m, "Pelmet", su * (wall - EDGE / 2), y, L.AxisHead - LINE / 2, width, EDGE, LINE, yaw, P.Glow, DECOR)
	K.light(tube, LIGHT.wall, Enum.NormalId.Front)
end

local ART, PROMENADE, FLUTE = "Art", "Promenade", "Flute"
local SEASONS = table.freeze({ "Spring", "Summer", "Autumn", "Winter" })
local SPAN = L.AxisWidth / 2
local MID = (Rooms.doorHead + ART_FOOT) / 2
local LEAF = LINE / 4
local PAINT = table.freeze({ decor = true, CastShadow = false })

local function centre(su: number, sv: number): (number, number)
	return su * H[2][1] / 2, sv * H[5][2]
end

local function painting(parent: Model, su: number, sv: number, index: number, transform: CFrame): number
	local u, v = centre(su, sv)
	local face = transform * N.cf(u, v + sv * SKIN, MID, if sv > 0 then 0 else 180)
	local model = N.model(parent, SEASONS[index])
	local function mark(p: BasePart, name: string, size: Vector3, pose: CFrame, finish: N.Finish)
		p.Name = name
		p.Size = size / M
		p.CFrame = face * pose
		K.finish(p, finish, PAINT)
		p.Parent = model
	end
	local function disc(x: number, y: number, r: number, layer: number, color: N.Finish)
		local d = layer * LEAF
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		mark(
			part,
			"Roundel",
			Vector3.new(d, 2 * r, 2 * r),
			CFrame.new(x / M, y / M, -d / (2 * M)) * CFrame.Angles(0, math.pi / 2, 0),
			color
		)
	end
	local function brush(x: number, y: number, a: number, b: number, w: number, layer: number, color: N.Finish)
		local d = layer * LEAF
		local length = math.sqrt((a - x) ^ 2 + (b - y) ^ 2)
		local pose = CFrame.new((x + a) / (2 * M), (y + b) / (2 * M), -d / (2 * M))
			* CFrame.Angles(0, 0, math.atan2(b - y, a - x))
		mark(Instance.new("Part"), "Brush", Vector3.new(length, w, d), pose, color)
	end
	local function leaf(
		x: number,
		y: number,
		length: number,
		width: number,
		angle: number,
		layer: number,
		color: N.Finish
	)
		local d = layer * LEAF
		local base = CFrame.new(x / M, y / M, -d / (2 * M)) * CFrame.Angles(0, 0, angle)
		for _, side in SIDES do
			local pose = base
				* CFrame.new(length / (2 * M), side * width / (4 * M), 0)
				* CFrame.Angles(0, -math.pi / 2, if side < 0 then math.pi else 0)
			mark(Instance.new("WedgePart"), "Leaf", Vector3.new(d, width / 2, length), pose, color)
		end
	end
	local function plum(x: number, y: number, r: number, color: N.Finish)
		for i = 1, 5 do
			local a = i * math.pi * 2 / 5 + y
			disc(x + 0.59 * r * math.cos(a), y + 0.59 * r * math.sin(a), r * 0.42, 9 + i % 3, color)
		end
		disc(x, y, r * 0.27, 12, P.Brass)
	end
	local paper = if index == 4 then P.TealVelvet else P.OatmealLinen
	brush(-SPAN / 2 + SKIN, 0, SPAN / 2 - SKIN, 0, Rooms.doorHead - ART_FOOT - 2 * SKIN, 1, paper)
	if index == 1 then
		disc(0.77, 0.39, 0.4, 2, P.Brass)
		brush(-1.34, -0.67, -0.35, -0.19, 0.117, 3, P.Bark)
		brush(-0.4, -0.21, 0.44, 0.55, 0.064, 4, P.Bark)
		brush(-0.18, -0.03, 0.95, 0.14, 0.042, 5, P.Bark)
		brush(-0.81, -0.45, -0.94, 0.5, 0.049, 5, P.Bark)
		for i, point in
			{
				{ -0.95, 0.49 },
				{ -0.9, 0.1 },
				{ -0.65, -0.36 },
				{ -0.2, -0.02 },
				{ 0.11, 0.27 },
				{ 0.47, 0.57 },
				{
					0.46,
					0.07,
				},
				{
					0.94,
					0.14,
				},
			}
		do
			plum(point[1], point[2], if i % 2 == 0 then 0.158 else 0.212, if i % 3 == 0 then P.Oxblood else P.Ceramic)
		end
	elseif index == 2 then
		disc(-0.83, 0.44, 0.29, 2, P.Ceramic)
		for i, x in { -0.65, 0.38 } do
			local y = if i == 1 then -0.34 else -0.06
			brush(x - 0.11, -0.84, x, y, 0.052, 3, P.TealVelvet)
			for j = -3, 3 do
				leaf(
					x,
					y,
					0.78 - 0.06 * math.abs(j),
					0.33,
					math.pi / 2 + j * 0.37,
					9 - math.abs(j),
					if j % 2 == 0 then P.Ceramic else P.Oxblood
				)
			end
			disc(x, y + 0.035, 0.104, 11, P.Brass)
		end
		leaf(-0.21, -0.79, 1.17, 0.33, 0.34, 12, P.TealVelvet)
		leaf(-0.3, -0.78, 0.96, 0.23, 2.91, 13, P.Celadon)
	elseif index == 3 then
		disc(0.93, 0.51, 0.24, 2, P.Oxblood)
		for i, point in { { -0.78, 0.06 }, { -0.02, 0.42 }, { 0.67, -0.27 } } do
			local x, y = point[1], point[2]
			brush(x * 0.6, -0.86, x, y, 0.049, 3, P.TealVelvet)
			leaf(x * 0.7, -0.72, 0.43, 0.21, if i == 2 then 0.56 else 2.54, 4, P.TealVelvet)
			for j = 1, 14 do
				local angle = j * math.pi / 7 + i
				leaf(x, y, 0.39, 0.113, angle, 5 + j % 2, if i == 2 then P.Oxblood else P.Brass)
				leaf(x, y, 0.28, 0.094, angle + 0.22, 7 + j % 2, if i == 2 then P.Brass else P.Ceramic)
			end
			disc(x, y, 0.089, 10, P.Walnut)
		end
	else
		disc(-0.75, 0.34, 0.43, 2, P.Ceramic)
		brush(1.34, -0.75, 0.47, -0.16, 0.145, 3, P.Walnut)
		brush(0.51, -0.2, -0.86, -0.04, 0.096, 4, P.Walnut)
		brush(0.54, -0.18, 0.34, 0.58, 0.074, 5, P.Walnut)
		for _, point in { { -0.83, -0.04 }, { -0.29, -0.11 }, { 0.34, 0.51 }, { 0.87, -0.45 } } do
			local x, y = point[1], point[2]
			for j = -3, 3 do
				leaf(x, y, 0.37, 0.113, math.pi / 2 + j * 0.52, 6 + j % 2, P.Bark)
			end
			for j = -1, 1 do
				disc(x + 0.144 * j, y + 0.19 - 0.043 * j * j, 0.095, 10 + j % 2, P.Ceramic)
			end
			disc(x, y, 0.071, 12, P.Oxblood)
		end
	end
	return #model:GetChildren()
end

local function niche(m: Model, su: number, sv: number, index: number)
	local u, v = centre(su, sv)
	local base, head = ART_FOOT, Rooms.doorHead
	local span = SPAN
	N.box(m, "Felt", u - span / 2, v, base, u + span / 2, v + sv * SKIN, head, P.CharcoalWool, DECOR)
	painting(m, su, sv, index, CFrame.new(0, 0, 0))
	local lip = v + sv * EDGE * 2
	N.box(m, "Shelf", u - span / 2, v, base - SKIN, u + span / 2, lip, base, P.BlackStone, DECOR)
	local wash = N.box(m, "NicheLamp", u - span / 2, v, head, u + span / 2, lip, head + SKIN, P.Glow, DECOR)
	K.light(wash, LIGHT.shelf)
end

local function paintings(residence: Instance, archive: Instance, frame: CFrame): (number, number)
	local art = assert(residence:FindFirstChild(ART), "ResidenceArt: missing art")
	local m = art:FindFirstChild(PROMENADE)
	assert(m ~= nil and m:IsA("Model") and #archive:GetChildren() == 0, "ResidenceArt: check target and archive")
	for _, name in SEASONS do
		assert(m:FindFirstChild(name) == nil, name .. " already present")
	end
	local count = math.floor(SPAN / EDGE)
	local removed: { BasePart } = {}
	for _, p in m:GetChildren() do
		if p.Name == FLUTE then
			assert(
				p:IsA("BasePart") and p.Anchored and not p.CanCollide and not p.Locked,
				"ResidenceArt: altered flute"
			)
			table.insert(removed, p)
		end
	end
	assert(#removed == #SEASONS * count, "ResidenceArt: check flute count")
	for _, part in removed do
		part.Parent = archive
	end
	local index, added = 0, 0
	for _, su in SIDES do
		for _, sv in SIDES do
			index += 1
			added += painting(m, su, sv, index, frame)
		end
	end
	return #removed, added
end

local function cassette(m: Model, u: number, v: number, yaw: number)
	local length = L.AxisWidth / 2
	local drop = CEILING - SKIN
	N.boxAt(m, "Housing", u, v, (CEILING + drop) / 2, length, L.HallWall, SKIN, yaw, P.Fin, DECOR)
	local light =
		N.boxAt(m, "Silk", u, v, drop - LINE / 2, length - EDGE * 2, L.HallWall - EDGE * 2, LINE, yaw, P.Glow, DECOR)
	K.light(light, LIGHT.down)
end

-- The oak course and continuous diffuser share a mitred octagon. Divide
-- each face at fixture stations without opening a seam between lights.
local function promenade(m: Model)
	local path, slots = {}, {}
	for i, point in H do
		local u, v = (point[1] + G[i][1]) / 2, (point[2] + G[i][2]) / 2
		local x, y = N.xyz(u, v, CEILING)
		table.insert(path, { x, y })
		local j = i % #H + 1
		local du, dv = (H[j][1] + G[j][1]) / 2 - u, (H[j][2] + G[j][2]) / 2 - v
		local n = math.ceil(math.sqrt(du * du + dv * dv) / L.AxisWidth)
		for k = 0, n - 1 do
			local a, b = N.xyz(u + du * k / n, v + dv * k / n, CEILING)
			table.insert(slots, { a, b })
		end
	end
	local _, _, top = N.xyz(0, 0, CEILING)
	local underside = top - SKIN / M
	local closed = { closed = true, decor = true }
	K.run(m, "OakSpine", path, { across = L.HallWall / M, z0 = underside, z1 = top }, P.Oak, closed)
	local lamps =
		K.run(m, "Slot", slots, { across = EDGE / M, z0 = underside - LINE / M, z1 = underside }, P.Glow, closed)
	-- Kit.run returns the straight members first, then the mitre wedges.
	for i = 1, #slots do
		K.light(lamps[i], LIGHT.down)
	end
end

local function galleries(m: Model)
	promenade(m)
	for _, pier in L.Piers do
		-- The southwest pier belongs to the pool volume. All other A/D
		-- piers have a clear gallery aisle at each side of the collar.
		local pool = Rooms.byId.W01
		if math.abs(pier.u) < G[3][1] or (pier.u < pool.u1 and pier.v < pool.v1) then
			continue
		end
		local offset = (L.CourtWidth / 2 + pier.r) / 2
		for _, side in SIDES do
			cassette(m, pier.u + side * offset, pier.v, 90)
		end
	end
	for _, side in SIDES do
		local x = side * G[3][1]
		local y = side * G[5][2]
		local step = L.AxisWidth
		for i = 1, 3 do
			cassette(m, x + side * step * i, 0, 0)
			cassette(m, 0, y + side * step * i, 90)
		end
	end
end

local function collection(parent: Instance, m: Model)
	local index = 0
	for _, su in SIDES do
		for _, sv in SIDES do
			index += 1
			artwork(parent, su, sv, index)
			Trees.build(parent, su, sv, index)
			bay(m, su, sv)
			niche(m, su, sv, index)
		end
	end
end

local function hall(parent: Instance)
	local m, flush = K.chunk(PROMENADE)
	collection(parent, m)
	flush(parent)
end

local function build(parent: Instance)
	local m, flush = K.chunk(PROMENADE)
	collection(parent, m)
	galleries(m)
	flush(parent)
end
return table.freeze({ build = build, hall = hall, paintings = paintings, seasons = SEASONS, promenade = PROMENADE })
