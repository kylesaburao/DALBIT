--!strict
-- GUST interior construction. Decks owns the finished pans, cradle and outer
-- guards. Each local furniture group uses the plan's window or console frame.
local N = require("./DataCentreNative")
local Fixture = require("./DataCentreLight").Fixture
local K = require("./DataCentreKitRooms")
local Circulation = require("./Circulation")
local Appliances = require("./DataCentreAppliances")
local Union = require("./DataCentreUnion")
local Joinery = require("./DataCentreJoinery")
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

local function cup(m: Model, moulds: Joinery.Stock, x: number, y: number, z: number, glaze: N.Finish)
	N.cylinder(m, "Saucer", x, y, z, z + 0.014, 0.09, P.Ceramic, DECOR)
	N.cylinder(m, "Celadon", x, y, z + 0.014, z + 0.096, 0.055, glaze, DECOR)
	local ear = moulds.handle:Clone()
	ear:PivotTo(N.cf(x, y, z, if glaze == P.Celadon then 180 else 0))
	ear.Parent = m
	N.cylinder(m, "Tea", x, y, z + 0.096, z + 0.101, 0.045, P.Walnut, DECOR)
end

local function hanji(m: Model, moulds: Joinery.Stock, x: number, y: number, low: number, r: number)
	local top = low + 2 * r
	N.cylinder(m, "Cord", x, y, top, K.SoffitBottom, 0.009, P.Grate, DECOR)
	local globe = N.boxAt(m, Fixture.Hanji, x, y, low + r, 2 * r, 2 * r, 2 * r, 0, P.Glow, DECOR) :: Part
	globe.Shape = Enum.PartType.Ball
	Joinery.binding(m, moulds, globe)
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

local function lowTable(m: Model, moulds: Joinery.Stock, at: K.Point, r: number, hasTea: boolean)
	local z = H + 0.1
	local tray = z + 0.014
	N.cylinder(m, "ServingBoard", at.x, at.y, z, tray, r * 0.76, if hasTea then P.Oak else P.Walnut, DECOR)
	for _, side in BOTH do
		cup(m, moulds, at.x + side * r / 3, at.y, tray, if side < 0 then P.Celadon else P.Ceramic)
	end
	if hasTea then
		local y = at.y - r * 0.42
		N.cylinder(m, "TeaCaddy", at.x, y, tray, tray + 0.115, 0.067, P.Celadon, DECOR)
		N.cylinder(m, "TeaLid", at.x, y, tray + 0.115, tray + 0.133, 0.071, P.Walnut, DECOR)
		N.cylinder(m, "FinialPin", at.x, y, tray + 0.133, tray + 0.155, 0.019, P.Brass, DECOR)
	end
	pedestal(m, at.x, at.y, z - 0.085, r / 2)
	N.cylinder(m, "Lip", at.x, at.y, z - 0.085, z - 0.025, r, P.Brass)
	N.cylinder(m, "Inlay", at.x, at.y, z - 0.025, z, r - 0.018, P.BlackStone)
end

local function bench(m: Model, moulds: Joinery.Stock, b: K.Bench)
	local width = b.count * b.pitch
	local deck = H - CUSHION
	local back = K.SeatDepth / 2 + K.BackDepth / 2
	local side = if b.yaw == 0 then -1 else 1
	Joinery.base(m, moulds, b, width, deck)
	local board = b.y + side * (back + (K.BackDepth - K.BackBoard) / 2)
	N.boxAt(m, "BackRail", b.x, b.y + side * back, (H + 0.1) / 2, width, K.BackDepth, H - 0.1, 0, P.Walnut, DECOR)
	N.boxAt(m, LABEL.back, b.x, board, (K.BackTop + H) / 2, width, K.BackBoard, K.BackTop - H, 0, P.Walnut)
	N.boxAt(m, LABEL.cap, b.x, b.y + side * back, K.BackTop + K.Cap / 2, width, K.BackDepth, K.Cap, 0, P.Oak, DECOR)
	if b.x == 0 then
		local flutes = b.count * K.FlutesPerSeat
		local parts: { BasePart } = {}
		for i = 1, flutes do
			local x = b.x + (i - (flutes + 1) / 2) * (width - 2 * (K.BaseInset + K.PlinthRadius)) / flutes
			table.insert(
				parts,
				N.boxAt(
					m,
					"SeatFlute",
					x,
					b.y - side * (K.BaseDepth + K.FluteDepth) / 2,
					(K.Toe + K.ToeLight + deck - K.SeatRail) / 2,
					0.052,
					K.FluteDepth,
					deck - K.SeatRail - K.Toe - K.ToeLight,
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
		N.boxAt(m, SEAT, x, b.y, H - CUSHION / 2, b.pitch - K.Seam, K.SeatDepth, CUSHION, b.yaw, P.Invisible, SEATED)
		local y = b.y + side * (back - K.BackBoard / 2)
		Joinery.seat(m, moulds, b, x, y, H, CUSHION)
	end
end

local function crescent(m: Model, moulds: Joinery.Stock, at: K.Point)
	lowTable(m, moulds, at, 0.51, false)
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
	local rear, back = K.CrescentRadius + 0.35, 0.095
	local core = back - 2 * K.FluteDepth
	arc("BoothShell", rear, core, H - CUSHION, K.BackTop, P.Walnut)
	Joinery.clad(m, at, rear, core, H - CUSHION)
	arc("BoothCap", rear, 0.11, K.BackTop, K.BackTop + K.Cap, P.Oak)
	for i = 1, K.CrescentCount do
		local angle = 90 - (i - 1) * K.CrescentPitch
		local dx, dy = mirror * math.cos(math.rad(angle)), math.sin(math.rad(angle))
		local x, y = at.x + dx * K.CrescentRadius, at.y + dy * K.CrescentRadius
		local yaw = mirror * (90 + angle)
		N.boxAt(
			m,
			"WalnutStay",
			at.x + rear * dx,
			at.y + rear * dy,
			K.BackTop / 2,
			0.105,
			back,
			K.BackTop,
			yaw,
			P.Walnut,
			DECOR
		)
		N.cylinder(m, "RoundPad", x, y, H - CUSHION, H, K.RoundSeat, P.OatmealLinen)
		N.boxAt(m, SEAT, x, y, H - CUSHION / 2, 0.45, 0.45, CUSHION, yaw, P.Invisible, SEATED)
	end
end

local function counter(m: Model, x: number, y: number, z: number, w: number, d: number)
	local edge = 0.055
	N.boxAt(m, LABEL.top, x, y, z - 0.04, w, d, 0.08, 0, P.BlackStone)
	for _, s in BOTH do
		N.boxAt(m, LABEL.edge, x, y + s * (d + edge) / 2, z - 0.04, w, edge, 0.08, 0, P.Oak)
		N.boxAt(m, LABEL.post, x + s * (w / 2 - 0.23), y, (z - 0.08) / 2, 0.115, d * 0.73, z - 0.08, 0, P.Stainless)
	end
end

local function bar(m: Model, moulds: Joinery.Stock, bay: K.Cafe)
	local top = Kit.Plan.COUNTER_Z * SCALE
	for _, s in BOTH do
		local x = s * K.BarX
		for _, side in BOTH do
			hanji(m, moulds, x + side * 1.051, K.BarY, 2.389, 0.207)
		end
		Joinery.counter(m, moulds, x, top)
	end
	local z = Kit.Plan.BAR_SEAT_Z * SCALE
	local stock = footring()
	for _, p in bay.stools do
		perch(m, p.x, p.y, z, stock)
		cup(m, moulds, p.x, K.BarY + 0.105, top, if math.abs(p.x) > K.BarX then P.Ceramic else P.Celadon)
		pedestal(m, p.x, p.y, z - CUSHION, 0.19)
		N.cylinder(m, "Stool", p.x, p.y, z - CUSHION, z, 0.24, P.CognacLeather)
		N.boxAt(m, SEAT, p.x, p.y, z - CUSHION / 2, 0.33, 0.33, CUSHION, 180, P.Invisible, SEATED)
	end
	stock:Destroy()
end

local function library(m: Model, moulds: Joinery.Stock)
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
			hanji(m, moulds, x + s * 0.958, y, 2.225, 0.219)
			cup(m, moulds, x + s * 1.422, y + 0.335 * s, WORK + 0.012, P.Celadon)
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
	local top = K.SoffitCentre + K.SoffitDepth / 2
	local shell = N.model(m, "Canopy")
	N.boxAt(shell, LABEL.ceiling, cx, cy, K.SoffitCentre, w, d, K.SoffitDepth, 0, P.Grate)
	for _, pin in K.canopyPins(dimensions) do
		N.cylinder(shell, "Suspender", pin.x, pin.y, top, Plan.heights.trusses[1] - FLOOR, 0.023, P.Fin, DECOR)
	end
	local slats = math.floor(w / K.BafflePitch)
	local pitch = w / slats
	local baffles: { BasePart } = {}
	local diffusers: { BasePart } = {}
	local channels: { BasePart } = {}
	local length = d - K.DiffuserInset
	local lip = K.DiffuserCentre + K.DiffuserDrop / 2
	for _, side in BOTH do
		N.boxAt(
			shell,
			"RaftRail",
			cx,
			cy + side * (d / 2 - K.RailInset),
			K.RailCentre,
			w - K.RailTrim,
			K.RailDepth,
			K.RailDrop,
			0,
			P.Oak,
			DECOR
		)
	end
	for i = 1, slats do
		local x = cx - w / 2 + (i - 0.5) * pitch
		table.insert(
			baffles,
			N.boxAt(
				shell,
				"Baffle",
				x,
				cy,
				K.BaffleCentre,
				pitch - K.BaffleGap,
				d - K.BaffleInset,
				K.BaffleDrop,
				0,
				P.Oak,
				DECOR
			)
		)
	end
	for i = K.FirstGap, slats - 1, K.GapStep do
		local x = cx - w / 2 + i * pitch
		table.insert(
			channels,
			N.boxAt(
				shell,
				"Channel",
				x,
				cy,
				(lip + K.SoffitBottom) / 2,
				K.DiffuserWidth,
				length,
				K.SoffitBottom - lip,
				0,
				P.Grate,
				DECOR
			)
		)
		table.insert(
			diffusers,
			N.boxAt(
				shell,
				"Diffuser",
				x,
				cy,
				K.DiffuserCentre,
				K.DiffuserWidth,
				length,
				K.DiffuserDrop,
				0,
				P.Glow,
				DECOR
			)
		)
	end
	for _, parts in { baffles, diffusers, channels } do
		parts[1].CanQuery = false
		Union.join(parts).Parent = shell
	end
	Kit.structural(shell)
end

local function lounge(parent: Instance, index: number, moulds: Joinery.Stock)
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
		bench(m, moulds, bSeat)
	end
	for _, at in bay.tables do
		lowTable(m, moulds, at, 0.4, index == 5)
		if index == 4 then
			hanji(m, moulds, at.x, at.y, 2.193, 0.231)
		elseif index == 5 then
			hanji(m, moulds, at.x, at.y, 2.186, 0.256)
		end
	end
	for _, at in bay.crescents do
		crescent(m, moulds, at)
		hanji(m, moulds, at.x, at.y, 2.216, 0.251)
		if at.x > 0 then
			hanji(m, moulds, at.x + 0.46, at.y + 0.226, 2.512, 0.181)
		end
	end
	if #bay.stools > 0 then
		bar(m, moulds, bay)
	elseif index == 3 then
		library(m, moulds)
	end
	for _, at in K.Plants[index] do
		plant(m, at)
	end
	Appliances.build(m, index, moulds)
	m:PivotTo(N.cf(data.anchor[1], data.anchor[2], data.anchor[3], data.yaw))
	m.Parent = parent
end

local Ops = require("./DataCentreOperations")
local Rounded = require("./DataCentreRounded")
local O = require("./DataCentreKitOperations")
local S = require("./DataCentreKitSuspension")
local TRIM = table.freeze({ decor = true, CastShadow = false })
local function patch(m: Model, x: number, face: number, die: Model)
	N.boxAt(m, "PatchCabinet", x, face - O.PatchDepth / 2, WORK / 2, O.PatchWidth, O.PatchDepth, WORK, 0, P.Grate)
	Ops.stamp(m, die, x, face, 0)
	Ops.patchBase(m, x, face)
	local z = O.jackZ(K.PatchRows)
	local y, elbow = face + O.LeadPlane, z - O.LeadDrop
	for i = 1, K.PatchColumns do
		local u = x + O.jackX(i)
		local finish = if i % 3 == 0 then P.Brass else P.CharcoalWool
		N.tube(m, "Drop", u, face + O.JackFace, z, u, y, elbow, O.LeadRadius, finish, DECOR)
		N.tube(m, "Tail", u, y, elbow, u, y, O.TrunkTop, O.LeadRadius, finish, DECOR)
	end
end

local function mixer(m: Model, x: number, y: number)
	N.boxAt(m, "InputWell", x, y, WORK + O.WellRise / 2, O.WellWidth, O.WellDepth, O.WellRise, 0, P.Hood, DECOR)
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
				if i == j then (if x < 0 then P.Brass else P.Celadon) else P.Stainless,
				DECOR
			)
		end
	end
	Ops.dials(m, x, y)
end

local function keyboard(m: Model, x: number, y: number, die: Model)
	N.boxAt(m, "Keybed", x, y, WORK + O.Keybed / 2, O.KeyboardWidth, O.KeyboardDepth, O.Keybed, 0, P.Hood, DECOR)
	Ops.stamp(m, die, x, y, WORK + O.Keybed)
	N.boxAt(m, "TouchPad", x + 0.35, y, WORK + 0.011, 0.165, 0.164, 0.022, 0, P.Fin, DECOR)
	N.cylinder(m, "Jog", x - 0.36, y, WORK, WORK + 0.035, 0.059, P.Brass, DECOR)
	N.cylinder(m, "Knurl", x - 0.36, y, WORK + 0.035, WORK + O.KnurlHeight, 0.056, P.Grate, DECOR)
	N.boxAt(m, "JogIndex", x - 0.36, y + 0.031, WORK + O.KnurlHeight + 0.004, 0.01, 0.029, 0.008, 0, P.Ceramic, TRIM)
end

local function chair(m: Model, x: number, dies: Ops.Dies)
	pedestal(m, x, 0, H - CUSHION - O.ChairSkirt, 0.26)
	Ops.place(m, dies.chair, x, 0, H - CUSHION - O.ChairSkirt / 2)
	Ops.place(m, dies.seat, x, 0, H - CUSHION / 2)
	N.boxAt(m, SEAT, x, 0, H - CUSHION / 2, K.ChairWidth, K.ChairDepth, CUSHION, 0, P.Invisible, SEATED)
	Ops.back(m, x, H)
	Ops.stamp(m, dies.arms, x, 0, H)
end

local function dispatch(m: Model, x: number, d: number, dies: Ops.Dies)
	keyboard(m, x, d - 0.31, dies.keys)
	local y, z = d + O.MonitorOffset, WORK + O.MonitorLift
	local w = O.MonitorWidth
	local stem = O.MonitorLift - O.MonitorHeight / 2 - O.MonitorFoot
	N.boxAt(m, "MonitorFoot", x, y, WORK + O.MonitorFoot / 2, 0.48, 0.26, O.MonitorFoot, 0, P.Fin, DECOR)
	N.boxAt(m, "Upright", x, y, WORK + O.MonitorFoot + stem / 2, 0.12, 0.08, stem, 0, P.Stainless, DECOR)
	N.boxAt(m, "Monitor", x, y, z, w, O.MonitorDepth, O.MonitorHeight, 0, P.Fin, DECOR)
	local face = y - (O.MonitorDepth + O.ScreenDepth) / 2
	N.boxAt(m, LABEL.screen, x, face, z, w - 2 * O.ScreenBorder, O.ScreenDepth, O.ScreenHeight, 0, P.Black, DECOR)
	N.boxAt(
		m,
		"Chin",
		x,
		face,
		z - (O.ScreenHeight + O.Piping) / 2,
		w - 2 * O.ScreenBorder,
		O.ScreenDepth,
		O.Piping,
		0,
		P.Brass,
		TRIM
	)
	chair(m, x, dies)
end

-- Recess the front of the low control spine to pitch its touch plate towards the seat.
local function instrument(parent: Model, x: number, d: number, dies: Ops.Dies)
	local m = N.model(parent, "ControlSpine")
	local v, top, side = d + O.TerminalY, WORK + O.TerminalHeight, math.sign(x)
	local w, depth, rise = O.TerminalWidth, O.TerminalDepth, O.TerminalHeight
	N.boxAt(m, "Mount", x, v, top - rise / 2, w, depth, rise, 0, P.Grate)
	N.boxAt(m, "Terminal", x, v, top + O.Cuff / 2, 1.327, 0.395, O.Cuff, 0, P.Fin, DECOR)
	local face = top + O.Cuff
	N.boxAt(m, LABEL.screen, x + side * 0.152, v, face + O.Inlay / 2, 0.933, 0.352, O.Inlay, 0, P.Black, DECOR)
	for _, s in BOTH do
		local u, y = x - side * 0.475, v + s * 0.09
		N.cylinder(m, "DialSleeve", u, y, face, face + 0.054, 0.069, P.Grate, TRIM)
		N.cylinder(m, "Knurl", u, y, face + 0.054, face + 0.1, O.DialRadius, P.Brass, TRIM)
		N.boxAt(m, "Index", u, y + 0.03, face + 0.104, 0.012, 0.038, 0.008, 0, P.Black, TRIM)
	end
	local hinge = N.cf(x, v + depth / 2, WORK)
	m.WorldPivot = hinge
	m:PivotTo(hinge * CFrame.Angles(math.rad(O.TerminalAngle), 0, 0))
	mixer(parent, x, d + O.MixerY)
	chair(parent, x, dies)
end

-- The rim and writing surface nest within the same counter height.
local function desktop(folder: Folder, p: O.Top): Model
	local m = localGroup(folder, "Desk")
	local z = WORK - O.Worktop
	local function layer(name: string, w: number, d: number, h: number, r: number, finish: N.Finish, opts: N.Options?)
		local piece = Rounded.stock(name, w, d, h, r, finish, opts)
		piece.CFrame = N.cf(0, p.offset, z + h / 2)
		piece.Parent = m
		z += h
	end
	local r = p.radius - (p.depth - p.inset) / 2
	local oak = O.Worktop - O.Inlay - O.WritingPad - O.Steel - O.UnderEdge
	layer("SteelCourse", p.width - 0.09, p.depth - 0.091, O.Steel, r, P.Grate, nil)
	layer("UnderEdge", p.width - 0.071, p.depth - 0.059, O.UnderEdge, r + 0.01, P.Glow, TRIM)
	layer(LABEL.edge, p.width, p.depth, oak, p.radius, P.Oak, nil)
	layer("WristInlay", p.pad + 0.024, p.inset + 0.022, O.Inlay, r + 0.011, P.Brass, TRIM)
	-- The matched dark pads flank a narrow flush bridge. The cable fitting
	-- seats directly on the exposed brass below their working plane.
	local span = (p.pad - O.ExitWidth) / 2
	local pad = Rounded.stock(LABEL.top, span, p.inset, O.WritingPad, r, P.BlackStone, DECOR)
	for _, side in BOTH do
		Ops.place(m, pad, side * (span + O.ExitWidth) / 2, p.offset, z + O.WritingPad / 2)
	end
	pad:Destroy()
	local u, front, back = O.ExitWidth / 2, O.ExitFront, O.ExitBack
	N.box(m, "Bridge", -u, p.offset - p.inset / 2 + r, z, u, front, WORK, P.BlackStone, TRIM)
	N.box(m, "CableExit", -u, front, z, u, back, z + O.WritingPad / 2, P.Hood, TRIM)
	N.box(m, "Bridge", -u, back, z, u, p.offset + p.inset / 2 - r, WORK, P.BlackStone, TRIM)
	return m
end

local function console(parent: Instance, dies: Ops.Dies, d: number, top: Model): Model
	local m = localGroup(parent, "Console")
	Ops.stamp(m, top, 0, d, 0)
	local w = K.DeskWidth
	for _, side in BOTH do
		local u = side * (w / 2 - O.PostSetback)
		local face = d - O.HatchFace
		local seat = Kit.Detail.COPLANAR_SET * SCALE
		local width, depth = O.PedestalWidth, O.PedestalDepth
		local h, t = WORK - O.Worktop, O.Cuff
		N.boxAt(m, "Plinth", u, d, (t - seat) / 2, width, depth, t + seat, 0, P.Grate, TRIM)
		local v = face + O.HatchDepth + depth / 2
		N.boxAt(m, "Pedestal", u, v, (h + t) / 2, width, depth, h - t, 0, P.Walnut)
		local front, height = face + O.HatchDepth / 2, O.HatchTop - t
		N.boxAt(m, "ServiceHatch", u, front, t + height / 2, 0.21, O.HatchDepth, height, 0, P.Black, DECOR)
		Ops.stamp(m, dies.vents, u, face, 0)
		N.boxAt(m, "Latch", u, face - O.Bead / 2, O.HatchTop - O.Cuff, 0.075, O.Bead, O.Bead, 0, P.Brass, TRIM)
	end
	N.boxAt(m, "Apron", 0, d - 0.4, WORK - O.Worktop - 0.05, 2.93, 0.08, 0.1, 0, P.Hood, TRIM)
	return m
end

local function dispatchPair(room: Model, dies: Ops.Dies, x: number, y: number, top: Model)
	local d = O.DispatchX - x
	local m = console(room, dies, d, top)
	for _, s in BOTH do
		dispatch(m, s * K.DispatchSeat, d, dies)
	end
	m:PivotTo(N.cf(x, y, FLOOR, -90))
end

local function engineering(parent: Model, dies: Ops.Dies, index: number, top: Model)
	local m = console(parent, dies, K.ConsoleOffset, top)
	local w, d = K.DeskWidth, K.ConsoleOffset
	N.boxAt(m, "RearSpine", 0, d + 0.64, (WORK - O.Worktop) / 2, w - 0.12, 0.26, WORK - O.Worktop, 0, P.Walnut)
	N.boxAt(m, "ServicePod", 0, d + 0.29, (WORK - O.Worktop) / 2, 0.4, 0.25, WORK - O.Worktop, 0, P.Grate)
	for _, s in BOTH do
		patch(m, s * O.PatchOffset, d + O.PatchRear, dies.patch)
		instrument(m, s * OPERATOR_OFFSET, d, dies)
		Ops.risers(m, d, s)
		local p, feet, post = s * O.BridgePost, O.HoodBase, O.PostWidth
		N.boxAt(m, "BridgePost", p, d + 0.31, WORK + feet / 2, post, post, feet, 0, P.Stainless, DECOR)
		local edge = s * O.BridgeWidth / 2
		N.box(m, "Hinge", edge, d + 0.26, WORK + 0.8, p - s * post / 2, d + 0.36, WORK + 1.2, P.Fin, TRIM)
		local u, v = s * O.FeedOffset, d + (O.ExitFront + O.ExitBack) / 2
		N.tube(
			m,
			"Feed",
			u,
			v,
			WORK - O.WritingPad / 2,
			u,
			v,
			WORK + O.BridgeLift - O.BridgeHeight / 2,
			O.FeedRadius,
			P.Fin,
			DECOR
		)
	end
	local rear, eye = d + O.BridgeRear, WORK + O.BridgeLift
	N.boxAt(
		m,
		LABEL.frame,
		0,
		rear - O.BridgeThickness / 2,
		eye,
		O.BridgeWidth,
		O.BridgeThickness,
		O.BridgeHeight,
		0,
		P.Grate,
		DECOR
	)
	N.boxAt(
		m,
		LABEL.screen,
		0,
		rear - O.BridgeThickness - O.GlassDepth / 2,
		eye,
		O.GlassWidth,
		O.GlassDepth,
		O.GlassHeight,
		0,
		P.Black,
		DECOR
	)
	N.boxAt(
		m,
		"Hood",
		0,
		d + O.HoodFront + O.HoodDepth / 2,
		WORK + O.HoodBase + O.HoodHeight / 2,
		O.HoodWidth,
		O.HoodDepth,
		O.HoodHeight,
		0,
		P.Hood,
		DECOR
	)
	N.boxAt(m, LABEL.lamp, 0, d, WORK + 1.45, 2.7, 0.09, 0.02, 0, P.Glow, DECOR)
	Ops.bridge(m, d, index, dies)
	local access = Plan.engineeringAccess[index]
	m:PivotTo(N.cf(access.x, access.seat_back_y + K.ChairDepth / 2 + O.BackDepth, O.Mat))
end

local Suspension = require("./DataCentreSuspension")
local MID = Plan.gallery_origin[2]
local CEILING = Suspension.Ceiling
local T = S.PortalDepth

local function portal(m: Model, side: number, clear: number)
	local y = MID + side * S.GlassEnd
	local jamb = S.jamb(side)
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

	local trim = N.model(m, "EntryLight")
	trim.WorldPivot = CFrame.identity
	local half = (clear + jamb) / (2 * SCALE)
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
		local start = clear / 2 + jamb
		N.boxAt(m, "Jamb", s * (start - jamb / 2), y, (FLOOR + CEILING) / 2, jamb, T, CEILING - FLOOR, 0, P.Stainless)
		local plate = y + side * (T / 2 + O.Bead)
		N.boxAt(m, "Strike", s * (start + O.Bead), plate, FLOOR + 1.15, 0.16, 2 * O.Bead, 0.319, 0, P.Grate, TRIM)
		N.boxAt(
			m,
			"SightLine",
			s * (start + O.Bead),
			plate + side * (O.Bead + O.Piping / 2),
			FLOOR + 1.217,
			0.109,
			O.Piping,
			0.023,
			0,
			P.Ceramic,
			TRIM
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
		Ops.leaf(m, side, s * (start + clear / 4), lane, FLOOR, clear / 2)
		N.boxAt(
			m,
			"Pull",
			s * (start + jamb),
			lane - side * ((K.Glass + K.Mullion) / 2 + O.Bead),
			FLOOR + O.PullLift,
			0.055,
			K.Mullion,
			0.55,
			0,
			P.Brass,
			DECOR
		)
	end
end

local function envelope(parent: Instance)
	local m = N.model(parent, "Suspension")
	Suspension.build(m)
	portal(m, -1, Plan.gallery.portal)
	portal(m, 1, Plan.gallery.north_portal)
	N.boxAt(m, "Lining", O.WallX, MID, FLOOR + O.WallHeight / 2, O.WallDepth, O.WallSpan, O.WallHeight, 0, P.Oak)
	Ops.wainscot(m, O.WallX + O.WallDepth / 2, MID, FLOOR)
	for _, batch in O.acoustic(CEILING) do
		local parts: { BasePart } = {}
		for _, b in batch.blocks do
			local p = N.boxAt(m, batch.name, b.x, MID + b.y, b.z, b.w, b.d, b.h, 0, P[batch.finish], TRIM)
			p.CanQuery = false
			table.insert(parts, p)
		end
		Union.join(parts).Parent = m
	end
	Kit.structural(m)
end

local function settee(parent: Model, y: number, dies: Ops.Dies)
	local m = localGroup(parent, "Settee")
	local w, d = K.SetteeWidth, K.SetteeDepth
	local deck = H - CUSHION
	Ops.place(m, dies.toe, 0, 0, O.Toe / 2)
	Ops.place(m, dies.line, 0, 0, O.Toe + O.ToeLine / 2)
	Ops.place(m, dies.base, 0, 0, (O.Toe + O.ToeLine + deck - O.ChairSkirt) / 2)
	Ops.place(m, dies.oak, 0, 0, deck - O.ChairSkirt / 2)
	local pitch = w / K.SetteeSeats
	for i = 1, K.SetteeSeats do
		local x = (i - (K.SetteeSeats + 1) / 2) * pitch
		local z = H - CUSHION / 2
		Ops.place(m, dies.bench, x, 0, z)
		N.boxAt(m, SEAT, x, 0, z, pitch - K.Seam, d, CUSHION, 0, P.Invisible, SEATED)
		for _, s in BOTH do
			N.boxAt(
				m,
				"Welt",
				x,
				s * (d + O.Piping) / 2,
				deck + O.Piping / 2,
				pitch - K.Seam - 2 * O.SeatRadius,
				O.Piping,
				O.Piping,
				0,
				P.CognacLeather,
				TRIM
			)
		end
	end
	Ops.stamp(m, dies.flutes, 0, 0, 0)
	m:PivotTo(N.cf(K.SetteeX, y, FLOOR, -90))
end

local function pendants(m: Model, y: number)
	for _, s in BOTH do
		local v = y + s * 1.24
		local x = O.DispatchX + O.MonitorOffset
		N.cylinder(m, "PendantRod", x, v, FLOOR + O.PendantHead, CEILING, 0.026, P.Stainless, DECOR)
		N.cylinder(m, "Ferrule", x, v, FLOOR + O.PendantHead, FLOOR + O.PendantHead + O.Cuff, O.Cuff * 2, P.Brass, TRIM)
		N.cylinder(m, "Shade", x, v, FLOOR + 2.5, FLOOR + O.PendantHead, 0.203, P.Grate, DECOR)
		N.cylinder(m, "Band", x, v, FLOOR + 2.466, FLOOR + 2.5, 0.202, P.Brass, DECOR)
		N.cylinder(
			m,
			"Baffle",
			x,
			v,
			FLOOR + O.PendantBase - O.BaffleDrop,
			FLOOR + O.PendantBase,
			O.BaffleRadius,
			P.Grate,
			TRIM
		)
		N.cylinder(m, Fixture.Opal, x, v, FLOOR + O.PendantBase, FLOOR + 2.466, 0.183, P.Glow, DECOR)
	end
end

local function boards(m: Model)
	local x = O.WallX + O.WallDepth / 2 + O.WallRelief
	local height, center = O.CaseHeight, FLOOR + O.CaseLift
	local back, face, rim = O.CaseDepth, O.DisplayDepth, O.DisplayRim
	local plane = x + back + face / 2
	local function panel(name: string, y: number, width: number, columns: number, rows: number)
		N.boxAt(m, name, x + back / 2, y, center, back, width, height, 0, P.Fin)
		local bezel = N.model(m, "Bezel")
		bezel.WorldPivot = CFrame.identity
		local w, h = width / (2 * SCALE), height / (2 * SCALE)
		Kit.trimFrame(bezel, "Rim", "y", -w, w, 0, -h, h, rim / SCALE, face / SCALE, P.Grate, DECOR)
		bezel:PivotTo(N.cf(plane, y, center))
		local pitch, step = (width - rim) / columns, (height - rim) / rows
		for i = 1, columns do
			local u = y + (i - (columns + 1) / 2) * pitch
			if i < columns then
				N.boxAt(m, "Mullion", plane, u + pitch / 2, center, face, rim, height - 2 * rim, 0, P.Grate, TRIM)
			end
			for j = 1, rows do
				local z = center + (j - (rows + 1) / 2) * step
				N.boxAt(m, LABEL.screen, plane, u, z, face, pitch - rim, step - rim, 0, P.Black, DECOR)
				if j < rows then
					N.boxAt(m, "Divider", plane, u, z + step / 2, face, pitch - rim, rim, 0, P.Grate, DECOR)
				end
			end
		end
	end
	local span = O.CaseSpan
	local south, north = MID - O.CaseOffset, MID + O.CaseOffset
	panel("Overview", south, span, 2, 1)
	panel("Site", north - span / 4, span / 2, 2, 2)
	panel("Event", north + span / 4, span / 2, 1, 1)
	Ops.cornice(m, x, south, center + height / 2, span, "운영   OPERATIONS")
	Ops.cornice(m, x, north, center + height / 2, span, "현장   SITE VIEWS")
	Ops.crest(m, MID, center)
end

local Rooms = {}
function Rooms.build(parent: Instance)
	local stock = Instance.new("Folder")
	local dies = Ops.dies(stock)
	local desk, island = desktop(stock, O.Dispatch), desktop(stock, O.Engineering)
	local room = N.model(parent, "Operations")
	envelope(room)
	boards(room)
	for _, s in BOTH do
		settee(room, MID + s * K.SetteeOffset, dies)
	end
	local x = Plan.gallery.passage / 2 + K.ChairDepth / 2 + O.BackDepth
	for i = 1, K.DeskCount do
		local y = MID + (i - (K.DeskCount + 1) / 2) * K.DispatchPitch
		dispatchPair(room, dies, x, y, desk)
		pendants(room, y)
	end
	for i in Plan.engineeringAccess do
		local m = N.model(parent, "Engineering" .. i)
		local r = Plan.engineeringInstalled[i].bounds
		local mat = O.Mat
		N.box(m, "Mat", r[1], r[2], 0, r[3], r[4], mat, P.CharcoalWool, DECOR)
		engineering(m, dies, i, island)
	end
	stock:Destroy()
	local blanks = Instance.new("Folder")
	local moulds = Joinery.new(blanks)
	for index in Plan.cafes do
		lounge(parent, index, moulds)
	end
	blanks:Destroy()
end
return table.freeze(Rooms)
