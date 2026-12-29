--!strict
-- GUST interior construction. Decks owns the finished pans, cradle and outer
-- guards. Each local furniture group uses the plan's window or console frame.
local N = require("./DataCentreNative")
local Fixture = require("./DataCentreLight").Fixture
local K = require("./DataCentreKitRooms")
local Circulation = require("./Circulation")
local Appliances = require("./DataCentreAppliances")
local Union = require("./DataCentreUnion")
local P, Kit, Plan = N.P, N.Kit, N.Plan
local DECOR = table.freeze({ decor = true })
local SEAT = "Seat"
local SEATED = table.freeze({ className = SEAT })
local SCALE = N.MetresPerStud
local H = Kit.Plan.SEAT_Z * SCALE
local CUSHION = Kit.Detail.CUSHION_T * SCALE
local WORK = Kit.Plan.TABLE_TOP_Z * SCALE
local FLOOR = Plan.walkwayLevels.top
local TARGETS = Plan.engineeringAccess[1].seat_targets
local OPERATOR_OFFSET = (TARGETS[2][1] - TARGETS[1][1]) / 2
local BOTH = table.freeze({ -1, 1 })
local LABEL = table.freeze({
	frame = "Frame",
	back = "Back",
	base = "Base",
	foot = "Foot",
	stem = "Stem",
	top = "Worktop",
	edge = "WristEdge",
	screen = "Screen",
	lamp = Fixture.TaskLight,
	cap = "Cap",
	post = "Post",
	glass = "Glass",
	ceiling = "Soffit",
})

local function localGroup(parent: Instance, name: string): Model
	local m = N.model(parent, name)
	m.WorldPivot = N.cf(0, 0, 0)
	return m
end

local function pedestal(m: Model, x: number, y: number, z: number, r: number)
	local shoe = 0.045
	N.cylinder(m, LABEL.foot, x, y, 0, shoe, r, P.Grate, DECOR)
	N.cylinder(m, LABEL.stem, x, y, shoe, z, r / 3, P.Stainless, DECOR)
end

local function cup(m: Model, x: number, y: number, z: number, glaze: N.Finish)
	N.cylinder(m, "Saucer", x, y, z, z + 0.014, 0.09, P.Ceramic, DECOR)
	N.cylinder(m, "Celadon", x, y, z + 0.014, z + 0.096, 0.055, glaze, DECOR)
	N.cylinder(m, "Tea", x, y, z + 0.096, z + 0.101, 0.045, P.Walnut, DECOR)
end

local function hanji(m: Model, x: number, y: number, low: number, r: number)
	local top = low + 2 * r
	N.cylinder(m, "Cord", x, y, top, K.Canopy, 0.009, P.Grate, DECOR)
	local globe = N.boxAt(m, Fixture.Hanji, x, y, low + r, 2 * r, 2 * r, 2 * r, 0, P.Glow, DECOR) :: Part
	globe.Shape = Enum.PartType.Ball
	-- Size each binding to its own latitude on the paper shade.
	for _, fraction in { -0.48, 0, 0.48 } do
		local z = low + r * (1 + fraction)
		local hoop = r * math.sqrt(1 - fraction * fraction)
		N.cylinder(m, "Binding", x, y, z - 0.005, z + 0.005, hoop + 0.003, P.Walnut, DECOR)
	end
	N.cylinder(m, "Finial", x, y, low - 0.02, low + 0.012, r / 4, P.Brass, DECOR)
	N.cylinder(m, "Lampholder", x, y, top - 0.012, top + 0.04, r / 4, P.Fin, DECOR)
end

local function plant(m: Model, at: { number })
	local x, y, r = at[1], at[2], at[3]
	local h = r * 1.9
	N.cylinder(m, "Planter", x, y, 0, h, r, P.TealVelvet)
	N.cylinder(m, "RolledRim", x, y, h - 0.046, h - 0.012, r + 0.009, P.Brass, DECOR)
	N.cylinder(m, "Soil", x, y, h, h + 0.012, r * 0.86, P.Bark, DECOR)
	for i = 1, 9 do
		local a = i * math.pi * 2 / 9
		local dx, dy = r * math.cos(a), r * math.sin(a)
		local z = h + r * (1.3 + (i % 3) * 0.42)
		N.tube(m, "Stalk", x, y, h, x + dx, y + dy, z, 0.012, P.Greens, DECOR)
		-- Turn a taper into the plane of the stem. The broad leaves face away
		-- from the centre at three alternating heights.
		local start = N.cf(x + dx * 0.48, y + dy * 0.48, h + (z - h) * 0.48).Position
		local tip = N.cf(x + dx * 1.3, y + dy * 1.3, z + 0.03).Position
		local leaf = N.boxAt(
			m,
			"Frond",
			x,
			y,
			z,
			r * 0.45,
			(tip - start).Magnitude * SCALE,
			0.045,
			0,
			if i % 3 == 0 then P.Greens else P.Foliage,
			{ className = "WedgePart", decor = true, CastShadow = false }
		)
		leaf.CFrame = CFrame.lookAt((start + tip) / 2, tip)
	end
end

local function footring(): Model
	local radius, segments = K.FootringRadius, K.FootringSides
	local m = Instance.new("Model")
	m.Name = "Footrest"
	m.WorldPivot = N.cf(0, 0, 0)
	local parts: { BasePart } = {}
	for i = 1, segments do
		local a, b = 2 * math.pi * (i - 1) / segments, 2 * math.pi * i / segments
		table.insert(
			parts,
			N.tube(
				m,
				"Footring",
				radius * math.cos(a),
				radius * math.sin(a),
				0,
				radius * math.cos(b),
				radius * math.sin(b),
				0,
				0.016,
				P.Brass,
				DECOR
			)
		)
	end
	parts[1].CanQuery = false
	Union.join(parts).Parent = m
	N.tube(m, "Spoke", -radius, 0, 0, radius, 0, 0, 0.012, P.Fin, DECOR)
	return m
end

local function perch(m: Model, x: number, y: number, z: number, stock: Model)
	local ring = stock:Clone()
	ring:PivotTo(N.cf(x, y, z / 2))
	ring.Parent = m
	for _, s in BOTH do
		N.cylinder(m, "BackPin", x + s * 0.16, y + 0.16, z - 0.08, z + 0.23, 0.018, P.Brass, DECOR)
	end
	N.boxAt(m, "Bentwood", x, y + 0.17, z + 0.25, 0.41, 0.065, 0.16, 0, P.Walnut, DECOR)
	N.boxAt(m, "Saddle", x, y + 0.124, z + 0.25, 0.364, 0.027, 0.123, 0, P.TealVelvet, DECOR)
end

local function lowTable(m: Model, at: K.Point, r: number, hasTea: boolean)
	local z = H + 0.1
	local tray = z + 0.014
	N.cylinder(m, "ServingBoard", at.x, at.y, z, tray, r * 0.76, if hasTea then P.Oak else P.BlackStone, DECOR)
	for _, side in BOTH do
		cup(m, at.x + side * r / 3, at.y, tray, if side < 0 then P.Celadon else P.Ceramic)
	end
	if hasTea then
		local y = at.y - r * 0.42
		N.cylinder(m, "TeaCaddy", at.x, y, tray, tray + 0.115, 0.067, P.Celadon, DECOR)
		N.cylinder(m, "TeaLid", at.x, y, tray + 0.115, tray + 0.133, 0.071, P.Walnut, DECOR)
		N.cylinder(m, "FinialPin", at.x, y, tray + 0.133, tray + 0.155, 0.019, P.Brass, DECOR)
	end
	pedestal(m, at.x, at.y, z - 0.085, r / 2)
	N.cylinder(m, "Lip", at.x, at.y, z - 0.085, z - 0.025, r, P.Brass)
	N.cylinder(m, "Inlay", at.x, at.y, z - 0.025, z, r - 0.018, P.Walnut)
end

local function bench(m: Model, b: K.Bench)
	local width = b.count * b.pitch
	local deck = H - CUSHION
	local back = K.SeatDepth / 2 + K.BackDepth / 2
	local side = if b.yaw == 0 then -1 else 1
	N.boxAt(m, LABEL.base, b.x, b.y, (deck - 0.05) / 2, width - 0.14, K.SeatDepth - 0.12, deck - 0.05, 0, P.Grate)
	N.boxAt(m, "SeatRail", b.x, b.y, deck - 0.025, width, K.SeatDepth, 0.05, 0, P.Oak, DECOR)
	local board = b.y + side * (back + (K.BackDepth - K.BackBoard) / 2)
	N.boxAt(m, "BackRail", b.x, b.y + side * back, (H + 0.1) / 2, width, K.BackDepth, H - 0.1, 0, P.Walnut, DECOR)
	N.boxAt(m, LABEL.back, b.x, board, (K.BackTop + H) / 2, width, K.BackBoard, K.BackTop - H, 0, P.Walnut)
	N.boxAt(m, LABEL.cap, b.x, b.y + side * back, K.BackTop + K.Cap / 2, width, K.BackDepth, K.Cap, 0, P.Oak, DECOR)
	if b.x == 0 then
		local flutes = b.count * K.FlutesPerSeat
		local parts: { BasePart } = {}
		for i = 1, flutes do
			local x = b.x + (i - (flutes + 1) / 2) * (width - 0.2) / flutes
			table.insert(
				parts,
				N.boxAt(
					m,
					"SeatFlute",
					x,
					b.y - side * (K.SeatDepth - 0.1) / 2,
					0.085,
					0.052,
					0.02,
					0.12,
					0,
					P.Oak,
					DECOR
				)
			)
		end
		parts[1].CanQuery = false
		Union.join(parts).Parent = m
	end
	for i = 1, b.count do
		local x = b.x + (i - (b.count + 1) / 2) * b.pitch
		N.boxAt(m, SEAT, x, b.y, H - CUSHION / 2, b.pitch - K.Seam, K.SeatDepth, CUSHION, b.yaw, P.OatmealLinen, SEATED)
		local y = b.y + side * (back - K.BackBoard / 2)
		N.boxAt(
			m,
			"BackPad",
			x,
			y,
			(H + K.BackTop) / 2,
			b.pitch - K.Seam,
			K.BackDepth - K.BackBoard,
			K.BackTop - H - K.Seam,
			0,
			P.TealVelvet,
			DECOR
		)
	end
end

local function crescent(m: Model, at: K.Point)
	lowTable(m, at, 0.51, false)
	local mirror = math.sign(at.x)
	local function arc(name: string, r: number, width: number, z0: number, z1: number, finish: N.Finish)
		local pts = {}
		for i = 0, K.CrescentCount * 2 do
			local angle = math.rad(90 + (1 - i) * K.CrescentPitch / 2)
			local u, v = N.xyz(at.x + r * mirror * math.cos(angle), at.y + r * math.sin(angle), 0)
			table.insert(pts, { u, v })
		end
		local _, _, base = N.xyz(0, 0, 0)
		Kit.run(m, name, pts, { across = width / SCALE, z0 = base + z0 / SCALE, z1 = base + z1 / SCALE }, finish, DECOR)
	end
	arc("Booth", K.CrescentRadius, 0.62, 0, H - CUSHION, P.Walnut)
	arc("BentBack", K.CrescentRadius + 0.35, 0.095, H - CUSHION, K.BackTop, P.TealVelvet)
	arc("BoothCap", K.CrescentRadius + 0.35, 0.11, K.BackTop, K.BackTop + K.Cap, P.Oak)
	for i = 1, K.CrescentCount do
		local angle = 90 - (i - 1) * K.CrescentPitch
		local dx, dy = mirror * math.cos(math.rad(angle)), math.sin(math.rad(angle))
		local x, y = at.x + dx * K.CrescentRadius, at.y + dy * K.CrescentRadius
		local yaw = mirror * (90 + angle)
		local rear = K.CrescentRadius + 0.35
		N.boxAt(
			m,
			"WalnutStay",
			at.x + rear * dx,
			at.y + rear * dy,
			K.BackTop / 2,
			0.105,
			0.13,
			K.BackTop,
			yaw,
			P.Walnut,
			DECOR
		)
		N.cylinder(m, "RoundPad", x, y, H - CUSHION, H, K.RoundSeat, P.OatmealLinen)
		N.boxAt(m, SEAT, x, y, H - CUSHION / 2, 0.45, 0.45, CUSHION, yaw, P.Invisible, SEATED)
	end
end

local function counter(m: Model, x: number, y: number, z: number, w: number, d: number, cable: boolean?)
	local edge = 0.055
	if cable then
		local throat = 0.19
		local front = y + 0.175
		local back = y + d / 2
		N.box(m, LABEL.top, x - w / 2, y - d / 2, z - 0.08, x + w / 2, front, z, P.BlackStone)
		for _, s in BOTH do
			N.box(m, LABEL.top, x + s * throat, front, z - 0.08, x + s * w / 2, back, z, P.BlackStone)
		end
		N.box(m, "CableExit", x - throat, front, z - 0.08, x + throat, back, z - 0.035, P.Hood, DECOR)
	else
		N.boxAt(m, LABEL.top, x, y, z - 0.04, w, d, 0.08, 0, P.BlackStone)
	end

	for _, s in BOTH do
		N.boxAt(m, LABEL.edge, x, y + s * (d + edge) / 2, z - 0.04, w, edge, 0.08, 0, P.Oak)
		N.boxAt(m, LABEL.post, x + s * (w / 2 - 0.23), y, (z - 0.08) / 2, 0.115, d * 0.73, z - 0.08, 0, P.Stainless)
	end
end

local function bar(m: Model, bay: K.Cafe)
	local top = Kit.Plan.COUNTER_Z * SCALE
	for _, s in BOTH do
		local x = s * K.BarX
		for _, side in BOTH do
			hanji(m, x + side * 1.051, K.BarY, 2.389, 0.207)
		end
		counter(m, x, K.BarY, top, 4.56, 0.56)
		N.boxAt(m, "BarApron", x, K.BarY, top / 2, 3.98, 0.17, top - 0.16, 0, P.Walnut, DECOR)
		N.boxAt(m, "KickTrim", x, K.BarY, 0.04, 3.97, 0.16, 0.08, 0, P.Grate, DECOR)
		N.boxAt(m, "BarFascia", x, K.BarY + 0.105, top - 0.19, 3.93, 0.04, 0.22, 0, P.Oak, DECOR)
		N.tube(m, "FootRail", x - 2.1, K.BarY + 0.17, 0.21, x + 2.1, K.BarY + 0.17, 0.21, 0.025, P.Brass, DECOR)
	end
	local z = Kit.Plan.BAR_SEAT_Z * SCALE
	local stock = footring()
	for _, p in bay.stools do
		perch(m, p.x, p.y, z, stock)
		cup(m, p.x, K.BarY + 0.105, top, if math.abs(p.x) > K.BarX then P.Ceramic else P.Celadon)
		pedestal(m, p.x, p.y, z - CUSHION, 0.19)
		N.cylinder(m, "Stool", p.x, p.y, z - CUSHION, z, 0.24, P.CognacLeather)
		N.boxAt(m, SEAT, p.x, p.y, z - CUSHION / 2, 0.33, 0.33, CUSHION, 180, P.Invisible, SEATED)
	end
	stock:Destroy()
end

local function library(m: Model)
	for _, side in BOTH do
		local x, y = side * K.LibraryX, K.LibraryY
		counter(m, x, y, WORK, 3.9, K.LibraryDepth - 0.11)
		N.boxAt(m, "Blotter", x, y, WORK + 0.006, 3.74, 1.09, 0.012, 0, P.TealVelvet, DECOR)
		N.boxAt(m, "Divider", x, y, WORK + 0.097, 2.67, 0.032, 0.17, 0, P.Brass, DECOR)
		for _, bookSide in BOTH do
			for i, finish in { P.Fin, P.Walnut, P.Ceramic } do
				N.boxAt(
					m,
					"Book",
					x + bookSide * 0.765,
					y + bookSide * 0.312,
					WORK + 0.012 + (i - 0.5) * 0.036,
					0.249,
					0.323,
					0.036,
					0,
					finish,
					DECOR
				)
			end
		end

		for _, s in BOTH do
			hanji(m, x + s * 0.958, y, 2.225, 0.219)
			cup(m, x + s * 1.422, y + 0.335 * s, WORK + 0.012, P.Celadon)
			-- A ribbon crosses the closed stack and hangs beyond its fore edge.
			N.boxAt(m, "Bookmark", x + s * 0.82, y + s * 0.35, WORK + 0.124, 0.026, 0.274, 0.008, 0, P.Brass, DECOR)
			N.cylinder(m, "LampStem", x + s * 1.4, y, WORK, WORK + 0.47, 0.02, P.Brass, DECOR)
		end
		N.boxAt(m, "Shade", x, y, WORK + 0.51, 3.25, 0.19, 0.08, 0, P.Fin, DECOR)
		N.boxAt(m, LABEL.lamp, x, y, WORK + 0.46, 2.68, 0.14, 0.02, 0, P.Glow, DECOR)
	end
	local x, y = K.LibraryX, K.ShelfY
	for _, s in BOTH do
		N.boxAt(m, "Gable", x + s * 2.16, y, 0.8, 0.08, 0.4, 1.6, 0, P.Oak)
	end
	local finishes = { P.Walnut, P.TealVelvet, P.OatmealLinen, P.CharcoalWool }
	for tier = 0, 3 do
		local z = tier * 0.5
		N.boxAt(m, "Shelf", x, y, z + 0.05, 4.24, 0.4, 0.1, 0, P.Oak)
		if tier < 3 then
			for _, s in BOTH do
				N.boxAt(m, "Bookend", x + s * 2.047, y, z + 0.244, 0.026, 0.345, 0.288, 0, P.Brass, DECOR)
			end
			for i = 1, 36 do
				local h = 0.25 + 0.025 * ((i + tier) % 5)
				N.boxAt(
					m,
					"Volume",
					x + (i - 18.5) * 0.113,
					y,
					z + 0.1 + h / 2,
					0.105,
					0.31,
					h,
					0,
					finishes[(i + tier) % #finishes + 1],
					DECOR
				)
			end
		end
	end
end

local function canopy(m: Model, dimensions: { number })
	local cx, cy, w, d = dimensions[1], dimensions[2], dimensions[3], dimensions[4]
	local h = K.Canopy
	local shell = N.model(m, "Canopy")
	N.boxAt(shell, LABEL.ceiling, cx, cy, h + 0.1, w, d, 0.2, 0, P.CharcoalWool)
	for _, side in BOTH do
		for _, endSign in BOTH do
			N.cylinder(
				shell,
				"Suspender",
				cx + side * (w / 2 - 0.12),
				cy + endSign * (d / 2 - 0.12),
				h + 0.2,
				Plan.heights.trusses[1] - FLOOR,
				0.023,
				P.Fin,
				DECOR
			)
		end
	end
	local slats = math.floor(w / K.BafflePitch)
	local baffles: { BasePart } = {}
	local diffusers: { BasePart } = {}
	local length = d - 2 * K.EndRail
	for _, side in BOTH do
		N.boxAt(
			shell,
			"RaftRail",
			cx,
			cy + side * (d - K.EndRail) / 2,
			h - K.BaffleDrop / 2,
			w,
			K.EndRail,
			K.BaffleDrop,
			0,
			P.Fin,
			DECOR
		)
	end
	for i = 1, slats do
		local x = w * ((i - 0.5) / slats - 0.5)
		table.insert(
			baffles,
			N.boxAt(
				shell,
				"Baffle",
				cx + x,
				cy,
				h - K.BaffleDrop / 2,
				K.BaffleWidth,
				length,
				K.BaffleDrop,
				0,
				P.Walnut,
				DECOR
			)
		)
		table.insert(
			diffusers,
			N.boxAt(
				shell,
				"Diffuser",
				cx + x,
				cy,
				h - K.BaffleDrop - 0.01,
				K.DiffuserWidth,
				length - 2 * K.EndRail,
				0.02,
				0,
				P.Glow,
				DECOR
			)
		)
	end
	for _, parts in { baffles, diffusers } do
		parts[1].CanQuery = false
		Union.join(parts).Parent = shell
	end
	Kit.structural(shell)
end

local function lounge(parent: Instance, index: number)
	local data = Plan.cafes[index]
	local bay = K.Lounges[index]
	-- Keep stock detached through all union calls and the final orientation.
	local m = Instance.new("Model")
	m.Name = "W" .. index
	m.WorldPivot = N.cf(0, 0, 0)
	for _, raft in K.Rafts[index] do
		canopy(m, raft)
	end
	for _, bSeat in bay.benches do
		bench(m, bSeat)
	end
	for _, at in bay.tables do
		lowTable(m, at, 0.4, index == 5)
		if index == 4 then
			hanji(m, at.x, at.y, 2.193, 0.231)
		elseif index == 5 then
			hanji(m, at.x, at.y, 2.186, 0.256)
		end
	end
	for _, at in bay.crescents do
		crescent(m, at)
		hanji(m, at.x, at.y, 2.216, 0.251)
		if at.x > 0 then
			hanji(m, at.x + 0.46, at.y + 0.226, 2.512, 0.181)
		end
	end
	if #bay.stools > 0 then
		bar(m, bay)
	elseif index == 3 then
		library(m)
	end
	for _, at in K.Plants[index] do
		plant(m, at)
	end
	Appliances.build(m, index)
	m:PivotTo(N.cf(data.anchor[1], data.anchor[2], data.anchor[3], data.yaw))
	m.Parent = parent
end

local function patch(m: Model, x: number, y: number)
	N.boxAt(m, "PatchCabinet", x, y, WORK / 2, 1.37, 0.42, WORK, 0, P.Grate)
	local face = y + 0.21
	for j = 1, K.PatchRows do
		local z = 0.12 + j * 0.1
		N.boxAt(m, "StrainRelief", x, face + 0.02, z, 1.22, 0.04, 0.075, 0, P.Fin, DECOR)
		for i = 1, K.PatchColumns do
			local u = x + (i - (K.PatchColumns + 1) / 2) * 0.118
			N.boxAt(m, "Jack", u, face + 0.052, z, 0.073, 0.024, 0.039, 0, P.Stainless, DECOR)
			N.boxAt(m, "Socket", u, face + 0.07, z, 0.057, 0.012, 0.029, 0, P.Black, DECOR)
			if j == K.PatchRows then
				local finish = if i % 3 == 0 then P.Brass else P.CharcoalWool
				N.tube(m, "Drop", u, face + 0.076, z, u, face + 0.19, z - 0.08, 0.011, finish, DECOR)
				N.tube(m, "Tail", u, face + 0.19, z - 0.08, u, face + 0.19, 0.065, 0.011, finish, DECOR)
			end
		end
	end
	for _, h in { 0.08, 0.25 } do
		N.boxAt(m, "Comb", x, face + 0.16, h, 1.13, 0.09, 0.035, 0, P.Fin, DECOR)
	end
end

local function mixer(m: Model, x: number, y: number)
	N.boxAt(m, "InputWell", x, y, WORK + 0.012, 1.25, 0.4, 0.024, 0, P.Hood, DECOR)
	for i = 1, K.Faders do
		local u = x - 0.54 + (i - 1) * 0.112
		local v = y + 0.074 * math.sin(i * 4 + x)
		N.boxAt(m, "Slide", u, y, WORK + 0.031, 0.017, 0.29, 0.014, 0, P.Fin, DECOR)
		N.boxAt(m, "Fader", u, v, WORK + 0.059, 0.076, 0.055, 0.042, 0, P.Stainless, DECOR)
		N.boxAt(m, "Select", u, y + 0.164, WORK + 0.032, 0.048, 0.032, 0.016, 0, P.Glow, DECOR)
	end
	for i = 1, 3 do
		for j = -1, 1 do
			N.boxAt(
				m,
				"Key",
				x + 0.06 + i * 0.087,
				y + j * 0.11,
				WORK + 0.044,
				0.077,
				0.078,
				0.04,
				0,
				if i == j then P.Brass else P.Stainless,
				DECOR
			)
		end
	end
	for _, s in BOTH do
		N.cylinder(m, "Selector", x + 0.49, y + s * 0.09, WORK + 0.024, WORK + 0.09, 0.062, P.Brass, DECOR)
	end
end

local function keyboard(m: Model, x: number, y: number)
	N.boxAt(m, "Keybed", x, y, WORK + 0.012, 0.451, 0.166, 0.024, 0, P.Hood, DECOR)
	for row = 0, 4 do
		for i = 0, 13 do
			if row ~= 0 or i < 4 or i > 9 then
				N.boxAt(
					m,
					"Keycap",
					x + (i - 6.5) * 0.0305,
					y + (row - 2) * 0.029,
					WORK + 0.032,
					0.027,
					0.024,
					0.016,
					0,
					if row % 3 == 0 then P.Fin else P.Grate,
					DECOR
				)
			end
		end
	end
	N.boxAt(m, "Space", x, y - 0.058, WORK + 0.032, 0.178, 0.024, 0.016, 0, P.Fin, DECOR)
	N.boxAt(m, "TouchPad", x + 0.35, y, WORK + 0.011, 0.165, 0.164, 0.022, 0, P.Fin, DECOR)
	N.cylinder(m, "Jog", x - 0.36, y, WORK, WORK + 0.035, 0.059, P.Brass, DECOR)
	N.cylinder(m, "Knurl", x - 0.36, y, WORK + 0.035, WORK + 0.06, 0.056, P.Grate, DECOR)
end

local function chair(m: Model, x: number)
	pedestal(m, x, 0, H - CUSHION - 0.04, 0.26)
	N.boxAt(m, "Shell", x, 0, H - CUSHION - 0.02, K.ChairWidth, K.ChairDepth, 0.04, 0, P.Walnut)
	N.boxAt(m, SEAT, x, 0, H - CUSHION / 2, K.ChairWidth, K.ChairDepth, CUSHION, 0, P.OatmealLinen, SEATED)
	N.boxAt(m, LABEL.back, x, -K.ChairDepth / 2 - 0.05, H + 0.2, K.ChairWidth, 0.1, 0.66, 0, P.Walnut)
	N.boxAt(
		m,
		"Pad",
		x,
		-K.ChairDepth / 2 + 0.022,
		H + 0.31,
		K.ChairWidth - 0.08,
		0.044,
		0.33,
		0,
		P.OatmealLinen,
		DECOR
	)
	for _, s in BOTH do
		N.boxAt(m, "Arm", x + s * K.ChairWidth / 2, -0.11, H + 0.18, 0.052, 0.5, 0.06, 0, P.Oak, DECOR)
	end
end

local function dispatch(m: Model, x: number, d: number)
	keyboard(m, x, d - 0.31)
	N.boxAt(m, "MonitorFoot", x, d + 0.15, WORK + 0.024, 0.48, 0.26, 0.048, 0, P.Fin, DECOR)
	N.boxAt(m, "Upright", x, d + 0.15, WORK + 0.16, 0.12, 0.08, 0.224, 0, P.Stainless, DECOR)
	N.boxAt(m, "Monitor", x, d + 0.15, WORK + 0.57, 2 * K.DispatchSeat, 0.078, 0.596, 0, P.Fin, DECOR)
	N.boxAt(m, LABEL.screen, x, d + 0.101, WORK + 0.57, 2 * K.DispatchSeat - 0.05, 0.02, 0.54, 0, P.Water, DECOR)
	chair(m, x)
end

-- A common power/cooling console. Instruments face the seats on its -y side.
local function instrument(m: Model, x: number, y: number)
	local panel = N.boxAt(m, "Terminal", x, y, WORK + 0.32, 0.76, 0.08, 0.39, 0, P.Fin, DECOR)
	panel.CFrame *= CFrame.Angles(math.rad(-18), 0, 0)
	local display = N.boxAt(m, LABEL.screen, x, y, WORK + 0.32, 0.71, 0.025, 0.34, 0, P.Water, DECOR)
	display.CFrame = panel.CFrame * CFrame.new(0, 0, 0.0525 / SCALE)
	N.boxAt(m, "Mount", x, y + 0.09, WORK + 0.11, 0.24, 0.15, 0.22, 0, P.Stainless, DECOR)
	mixer(m, x, y - 0.22)
	chair(m, x)
end

local function console(parent: Instance, x: number, y: number, z: number, yaw: number, engineering: boolean)
	local m = localGroup(parent, "Console")
	local w, d = K.DeskWidth, K.ConsoleOffset
	counter(m, 0, d, WORK, w, 0.91, true)
	for _, side in BOTH do
		N.boxAt(m, "ServiceHatch", side * (w / 2 - 0.23), d - 0.335, 0.275, 0.21, 0.008, 0.53, 0, P.Fin, DECOR)
		for i = 1, 10 do
			N.boxAt(
				m,
				"Vent",
				side * (w / 2 - 0.23),
				d - 0.347,
				0.09 + i * 0.038,
				0.11,
				0.016,
				0.016,
				0,
				P.Grate,
				DECOR
			)
		end
	end
	if not engineering then
		N.boxAt(m, "MonitorBridge", 0, d + 0.101, WORK + 0.57, 0.05, 0.02, 0.54, 0, P.Fin, DECOR)
		for _, s in BOTH do
			dispatch(m, s * K.DispatchSeat, d)
		end
		m:PivotTo(N.cf(x, y, z, yaw))
		return
	end
	N.boxAt(m, "RearSpine", 0, d + 0.64, (WORK - 0.08) / 2, w - 0.12, 0.26, WORK - 0.08, 0, P.Walnut)
	N.boxAt(m, "ServicePod", 0, d + 0.29, (WORK - 0.08) / 2, 0.4, 0.25, WORK - 0.08, 0, P.Grate)
	for _, s in BOTH do
		patch(m, s * 0.759, d + 0.98)
		instrument(m, s * OPERATOR_OFFSET, d)
		N.boxAt(m, "BridgePost", s * 1.34, d + 0.31, WORK + 0.73, 0.08, 0.08, 1.46, 0, P.Stainless, DECOR)
		N.tube(m, "Feed", s * 0.08, d + 0.29, WORK - 0.035, s * 0.08, d + 0.29, WORK + 0.75, 0.026, P.Fin, DECOR)
	end
	N.boxAt(m, LABEL.frame, 0, d + 0.31, WORK + 1, 2.6, 0.14, 0.67, 0, P.Grate, DECOR)
	N.boxAt(m, LABEL.screen, 0, d + 0.23, WORK + 1, 2.51, 0.02, 0.58, 0, P.Water, DECOR)
	N.boxAt(m, "Hood", 0, d + 0.12, WORK + 1.5, 2.96, 0.52, 0.08, 0, P.Hood, DECOR)
	N.boxAt(m, LABEL.lamp, 0, d, WORK + 1.45, 2.7, 0.09, 0.02, 0, P.Glow, DECOR)
	m:PivotTo(N.cf(x, y, z, yaw))
end

local ROOM = Plan.room
local WIDTH, LENGTH = ROOM[3] - ROOM[1], ROOM[4] - ROOM[2]
local MID = (ROOM[2] + ROOM[4]) / 2
local ROOF = Plan.heights.room[2]
local CEILING = ROOF - K.Roof
local T = K.Mullion

local function suspension(m: Model)
	local low, high = Plan.heights.hangers[1], Plan.heights.hangers[2]
	local cradle = Plan.heights.room[1]
	for _, r in Plan.hangers do
		local x, y = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		N.box(m, "Shoe", r[1], r[2], low, r[3], r[4], cradle, P.Grate)
		N.cylinder(m, "Hanger", x, y, cradle, high, K.HangerRadius, P.Stainless)
		for _, h in { FLOOR, ROOF, high - 0.32 } do
			N.cylinder(m, "Sleeve", x, y, h, h + 0.28, 0.14, P.Fin)
			N.cylinder(m, "LockRing", x, y, h + 0.28, h + 0.32, 0.15, P.Brass)
		end
		for _, s in BOTH do
			N.cylinder(m, "Bolt", x + s * 0.21, y, cradle, cradle + 0.045, 0.043, P.Stainless, DECOR)
		end
	end
end

local function portal(m: Model, side: number, clear: number)
	local y = MID + side * (LENGTH - T) / 2
	local head = FLOOR + K.Lintel
	N.boxAt(m, "Transom", 0, y, (CEILING + head) / 2, clear, T, CEILING - head, 0, P.Grate)
	for _, face in BOTH do
		local sign = Circulation.sign(
			m,
			"Header",
			"x",
			0,
			0,
			1,
			0,
			clear / SCALE,
			"나래   N A R A E",
			0.26 / SCALE,
			{ plate = P.Hood, color = P.Ceramic, light = Kit.Detail.WORDMARK_LIGHT }
		)
		sign.CFrame =
			N.cf(0, y + face * (T + Kit.Detail.SIGN_T * SCALE) / 2, (head + CEILING) / 2, if face > 0 then 0 else 180)
	end
	N.boxAt(m, "Fascia", 0, y + side * (T + 0.06) / 2, CEILING - 0.056, WIDTH, 0.06, 0.112, 0, P.Oak, DECOR)
	local trim = N.model(m, "EntryLight")
	trim.WorldPivot = CFrame.identity
	local half = (clear + T) / (2 * SCALE)
	Kit.trimRun(
		trim,
		"EntryTrim",
		{ { -half, 0, 0 }, { -half, 0, K.Lintel / SCALE }, { half, 0, K.Lintel / SCALE }, { half, 0, 0 } },
		{ 0, 1, 0 },
		0.04 / SCALE,
		0.024 / SCALE,
		P.Glow,
		DECOR
	)
	trim:PivotTo(N.cf(0, y + side * (T + 0.024) / 2, FLOOR))
	for _, s in BOTH do
		local start = clear / 2 + T
		local span = WIDTH / 2 - T - start
		N.boxAt(m, LABEL.post, s * (WIDTH - T) / 2, y, (FLOOR + CEILING) / 2, T, T, CEILING - FLOOR, 0, P.Fin)
		N.boxAt(m, "Jamb", s * (start - T / 2), y, (FLOOR + CEILING) / 2, T, T, CEILING - FLOOR, 0, P.Stainless)
		N.boxAt(
			m,
			LABEL.glass,
			s * (start + span / 2),
			y,
			(FLOOR + CEILING) / 2,
			span,
			K.Glass,
			CEILING - FLOOR,
			0,
			P.Glass
		)
		-- Park each leaf and its pull inboard of the fixed pane, fully clear.
		local lane = y - side * (T + K.Glass) / 2
		N.boxAt(
			m,
			"RetractedLeaf",
			s * (start + clear / 4),
			lane,
			(FLOOR + head) / 2,
			clear / 2,
			K.Glass,
			head - FLOOR,
			0,
			P.SmokedBronze
		)
		N.boxAt(
			m,
			"Pull",
			s * (start + T),
			lane - side * (K.Glass + T) / 2,
			FLOOR + 1.07,
			0.055,
			T,
			0.55,
			0,
			P.Brass,
			DECOR
		)
	end
end

local function envelope(parent: Instance)
	local m = N.model(parent, "Suspension")
	suspension(m)
	portal(m, -1, Plan.gallery.portal)
	portal(m, 1, Plan.gallery.north_portal)
	local z = (FLOOR + CEILING) / 2
	local h = CEILING - FLOOR
	N.boxAt(m, LABEL.ceiling, 0, MID, CEILING + K.Roof / 2, WIDTH, LENGTH, K.Roof, 0, P.Grate)
	N.boxAt(m, "Lining", ROOM[1] + T / 2, MID, z, T, LENGTH - 2 * T, h, 0, P.Oak)
	for i = 1, 84 do
		N.boxAt(
			m,
			"WallFlute",
			ROOM[1] + T + 0.018,
			MID + (i - 42.5) * 0.18,
			FLOOR + 0.29,
			0.036,
			0.045,
			0.58,
			0,
			P.Walnut,
			DECOR
		)
	end
	local panes = K.DeskCount * 2
	local pitch = (LENGTH - 3 * T) / panes
	for i = 0, panes do
		local y = ROOM[2] + 1.5 * T + i * pitch
		N.boxAt(m, "Mullion", ROOM[3] - T / 2, y, z, T, T, h, 0, P.Fin)
		if i < panes then
			N.boxAt(m, LABEL.glass, ROOM[3] - T / 2, y + pitch / 2, z, K.Glass, pitch - T, h, 0, P.Glass)
		end
	end
	for i = 1, panes * 2 do
		local y = ROOM[2] + T + (i - 0.5) * (LENGTH - 2 * T) / (panes * 2)
		N.boxAt(m, "Raft", 0, y, CEILING - 0.08, WIDTH - 2 * T, 0.24, 0.16, 0, P.Oak, DECOR)
		N.boxAt(m, "Slot", 0, y, CEILING - 0.175, WIDTH - 4 * T, 0.09, 0.03, 0, P.Glow, DECOR)
	end
	Kit.structural(m)
end

local function settee(parent: Model, y: number)
	local m = localGroup(parent, "Settee")
	local w, d = K.SetteeWidth, K.SetteeDepth
	local deck = H - CUSHION
	N.boxAt(m, "Kick", 0, 0, deck / 2, w - 0.1, d - 0.1, deck, 0, P.Grate)
	N.boxAt(m, "OakFrame", 0, 0, deck - 0.02, w, d, 0.04, 0, P.Oak)
	local pitch = w / K.SetteeSeats
	for i = 1, K.SetteeSeats do
		N.boxAt(
			m,
			SEAT,
			(i - (K.SetteeSeats + 1) / 2) * pitch,
			0,
			H - CUSHION / 2,
			pitch - K.Seam,
			d,
			CUSHION,
			0,
			P.CognacLeather,
			SEATED
		)
	end
	for i = 1, 16 do
		N.boxAt(m, "Flute", (i - 8.5) * 0.133, (d - 0.08) / 2, deck * 0.46, 0.072, 0.02, 0.11, 0, P.Oak, DECOR)
	end
	m:PivotTo(N.cf(K.SetteeX, y, FLOOR, -90))
end

local function pendants(m: Model, y: number)
	for _, s in BOTH do
		local v = y + s * 1.24
		local x = 3.27
		N.cylinder(m, "PendantRod", x, v, FLOOR + 2.69, CEILING, 0.026, P.Stainless, DECOR)
		N.cylinder(m, "Shade", x, v, FLOOR + 2.5, FLOOR + 2.69, 0.203, P.Grate, DECOR)
		N.cylinder(m, "Band", x, v, FLOOR + 2.466, FLOOR + 2.5, 0.202, P.Brass, DECOR)
		N.cylinder(m, Fixture.Opal, x, v, FLOOR + 2.45, FLOOR + 2.466, 0.183, P.Glow, DECOR)
	end
end

local function boards(m: Model)
	local x = ROOM[1] + T
	local height, center = 2.08, FLOOR + 1.82
	local back, face, rim = 0.12, 0.03, 0.055
	local function panel(name: string, y: number, width: number, rows: number)
		N.boxAt(m, name, x + back / 2, y, center, back, width, height, 0, P.Fin)
		local plane = x + back + face / 2
		-- Kit.trimFrame runs in local plate studs. The bezel and divider
		-- share a single opening, with one continuous rail between site panes.
		local bezel = N.model(m, "Bezel")
		bezel.WorldPivot = CFrame.identity
		local w, h = width / (2 * SCALE), height / (2 * SCALE)
		Kit.trimFrame(bezel, "Rim", "y", -w, w, 0, -h, h, rim / SCALE, face / SCALE, P.Grate, DECOR)
		bezel:PivotTo(N.cf(plane, y, center))
		local inner = width - 2 * rim
		local pitch = (height - rim) / rows
		for i = 1, rows do
			local z = center + (i - (rows + 1) / 2) * pitch
			N.boxAt(m, LABEL.screen, plane, y, z, face, inner, pitch - rim, 0, P.Water, DECOR)
			if i < rows then
				N.boxAt(m, "Divider", plane, y, z + pitch / 2, face, inner, rim, 0, P.Grate, DECOR)
			end
		end
	end
	panel("Event", MID, 3.6, 1)
	for _, s in BOTH do
		panel("Overview", MID + s * 5.48, 4.04, 1)
		panel("Site", MID + s * 2.63, 1.48, 2)
	end
end

local Rooms = {}
function Rooms.build(parent: Instance)
	local room = N.model(parent, "Operations")
	envelope(room)
	boards(room)
	for _, s in BOTH do
		settee(room, MID + s * K.SetteeOffset)
	end
	local x = Plan.gallery.passage / 2 + K.ChairDepth / 2 + 0.1
	for i = 1, K.DeskCount do
		local y = MID + (i - (K.DeskCount + 1) / 2) * K.DispatchPitch
		console(room, x, y, FLOOR, -90, false)
		pendants(room, y)
	end
	for i, access in Plan.engineeringAccess do
		local m = N.model(parent, "Engineering" .. i)
		local r = Plan.engineeringInstalled[i].bounds
		local mat = 0.015
		N.box(m, "Mat", r[1], r[2], 0, r[3], r[4], mat, P.CharcoalWool, DECOR)
		console(m, access.x, access.seat_back_y + K.ChairDepth / 2 + 0.1, mat, 0, true)
	end
	for index in Plan.cafes do
		lounge(parent, index)
	end
end
return table.freeze(Rooms)
