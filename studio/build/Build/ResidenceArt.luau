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

-- A shallow bronze niche on the promenade side of the hall. The individual
-- fins suggest the ridge line carried on the taller illuminated glass.
local function niche(m: Model, su: number, sv: number)
	local u, v = su * H[2][1] / 2, sv * H[5][2]
	local base, head = L.Core.baseTop, Rooms.doorHead
	local span = L.AxisWidth / 2
	N.box(m, "Felt", u - span / 2, v, base, u + span / 2, v + sv * SKIN, head, P.CharcoalWool, DECOR)
	local count = math.floor(span / EDGE)
	for i = 1, count do
		local phase = i / count
		local x = u + span * (phase - 0.5) - EDGE / 2
		local crest = (head - base)
			* (0.55 + math.sin(phase * math.pi * 3) / 4 + su * math.sin(phase * math.pi * 7) / 8)
		N.box(m, "Flute", x - LINE / 2, v + sv * SKIN, base, x + LINE / 2, v + sv * EDGE, base + crest, P.Brass, DECOR)
	end
	local lip = v + sv * EDGE * 2
	N.box(m, "Shelf", u - span / 2, v, base - SKIN, u + span / 2, lip, base, P.BlackStone, DECOR)
	local wash = N.box(m, "NicheLamp", u - span / 2, v, head, u + span / 2, lip, head + SKIN, P.Glow, DECOR)
	K.light(wash, LIGHT.shelf)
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

local function build(parent: Instance)
	local index = 0
	local m, flush = K.chunk("Promenade")
	for _, su in SIDES do
		for _, sv in SIDES do
			index += 1
			artwork(parent, su, sv, index)
			Trees.build(parent, su, sv, index)
			bay(m, su, sv)
			niche(m, su, sv)
		end
	end
	galleries(m)
	flush(parent)
end
return table.freeze({ build = build })
