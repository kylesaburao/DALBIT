--!strict
-- GUST interior construction. Decks owns the finished pans, cradle and outer
-- guards. Each local furniture group uses the plan's window or console frame.
local N = require("./DataCentreNative")
local K = require("./DataCentreKitRooms")
local Appliances = require("./DataCentreAppliances")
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
	lamp = "TaskLight",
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

local function lowTable(m: Model, at: K.Point, r: number)
	local z = H + 0.1
	pedestal(m, at.x, at.y, z - 0.085, r / 2)
	N.cylinder(m, "Lip", at.x, at.y, z - 0.085, z - 0.025, r, P.Brass)
	N.cylinder(m, "Inlay", at.x, at.y, z - 0.025, z, r - 0.018, P.Walnut)
end

local function bench(m: Model, b: K.Bench)
	local width = b.count * b.pitch
	local deck = H - CUSHION
	local back = K.SeatDepth / 2 + 0.04
	local side = if b.yaw == 0 then -1 else 1
	N.boxAt(m, LABEL.base, b.x, b.y, deck / 2, width - 0.14, K.SeatDepth - 0.12, deck, 0, P.Grate)
	N.boxAt(m, LABEL.back, b.x, b.y + side * back, 0.49, width, 0.08, 0.78, 0, P.CognacLeather)
	N.boxAt(m, LABEL.cap, b.x, b.y + side * back, 0.9, width, 0.08, 0.04, 0, P.Oak, DECOR)
	for i = 1, b.count do
		local x = b.x + (i - (b.count + 1) / 2) * b.pitch
		N.boxAt(m, SEAT, x, b.y, H - CUSHION / 2, b.pitch - K.Seam, K.SeatDepth, CUSHION, b.yaw, P.TealVelvet, SEATED)
	end
end

local function crescent(m: Model, at: K.Point)
	lowTable(m, at, 0.51)
	local mirror = math.sign(at.x)
	for i = 1, K.CrescentCount do
		local angle = 90 - (i - 1) * K.CrescentPitch
		local dx, dy = mirror * math.cos(math.rad(angle)), math.sin(math.rad(angle))
		local x, y = at.x + dx * K.CrescentRadius, at.y + dy * K.CrescentRadius
		local yaw = mirror * (90 + angle)
		pedestal(m, x, y, H - CUSHION, 0.24)
		N.cylinder(m, "RoundPad", x, y, H - CUSHION, H, K.RoundSeat, P.TealVelvet)
		N.boxAt(m, SEAT, x, y, H - CUSHION / 2, 0.45, 0.45, CUSHION, yaw, P.Invisible, SEATED)
		N.boxAt(m, LABEL.back, x + dx * 0.31, y + dy * 0.31, 0.61, 0.63, 0.12, 0.55, yaw, P.CognacLeather)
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

local function bar(m: Model, bay: K.Cafe)
	for _, s in BOTH do
		local x = s * K.BarX
		counter(m, x, K.BarY, Kit.Plan.COUNTER_Z * SCALE, 4.56, 0.56)
		N.tube(m, "FootRail", x - 2.1, K.BarY + 0.17, 0.21, x + 2.1, K.BarY + 0.17, 0.21, 0.025, P.Brass, DECOR)
	end
	local z = Kit.Plan.BAR_SEAT_Z * SCALE
	for _, p in bay.stools do
		pedestal(m, p.x, p.y, z - CUSHION, 0.19)
		N.cylinder(m, "Stool", p.x, p.y, z - CUSHION, z, 0.24, P.CognacLeather)
		N.boxAt(m, SEAT, p.x, p.y, z - CUSHION / 2, 0.33, 0.33, CUSHION, 180, P.Invisible, SEATED)
	end
end

local function library(m: Model)
	for _, side in BOTH do
		local x, y = side * K.LibraryX, K.LibraryY
		counter(m, x, y, WORK, 3.9, K.LibraryDepth - 0.11)
		for _, s in BOTH do
			N.cylinder(m, "LampStem", x + s * 1.4, y, WORK, WORK + 0.47, 0.02, P.Brass, DECOR)
		end
		N.boxAt(m, "Shade", x, y, WORK + 0.51, 3.25, 0.19, 0.08, 0, P.Fin, DECOR)
		N.boxAt(m, LABEL.lamp, x, y, WORK + 0.46, 2.68, 0.14, 0.02, 0, P.Glow, DECOR)
	end
	local x, y = -K.LibraryX, K.ShelfY
	for _, s in BOTH do
		N.boxAt(m, "Gable", x + s * 2.16, y, 0.8, 0.08, 0.4, 1.6, 0, P.Oak)
	end
	local finishes = { P.Walnut, P.TealVelvet, P.OatmealLinen, P.CharcoalWool }
	for tier = 0, 3 do
		local z = tier * 0.5
		N.boxAt(m, "Shelf", x, y, z + 0.05, 4.24, 0.4, 0.1, 0, P.Oak)
		if tier < 3 then
			for i = 1, 16 do
				local h = 0.25 + 0.025 * ((i + tier) % 5)
				N.boxAt(
					m,
					"Volume",
					x + (i - 8.5) * 0.22,
					y,
					z + 0.1 + h / 2,
					0.19,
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

local function canopy(m: Model, width: number, depth: number)
	local inset, h = K.CanopyInset, K.Canopy
	local w, d = width - 2 * inset, depth - 2 * inset
	local shell = N.model(m, "Canopy")
	N.boxAt(shell, LABEL.ceiling, 0, depth / 2, h + 0.1, w, d, 0.2, 0, P.CharcoalWool)
	for _, side in BOTH do
		local x = side * (w / 2 - 0.06)
		for _, y in { inset + 0.06, depth - inset - 0.06 } do
			N.boxAt(shell, LABEL.post, x, y, h / 2, 0.12, 0.12, h, 0, P.Fin)
		end
	end
	local slats = math.floor(w / 0.65)
	for i = 1, slats do
		local x = w * ((i - 0.5) / slats - 0.5)
		N.boxAt(shell, "Baffle", x, depth / 2, h - 0.05, 0.13, d, 0.1, 0, P.Oak, DECOR)
		N.boxAt(shell, "Diffuser", x, depth / 2, h - 0.11, 0.06, d - 0.32, 0.02, 0, P.Glow, DECOR)
	end
	Kit.structural(shell)
end

local function lounge(parent: Instance, index: number)
	local data = Plan.cafes[index]
	local bay = K.Lounges[index]
	local m = localGroup(parent, "W" .. index)
	local a, b, c = data.footprint[1], data.footprint[2], data.footprint[3]
	local function span(p: { number }, q: { number }): number
		return math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
	end
	canopy(m, span(a, b), span(b, c))
	for _, bSeat in bay.benches do
		bench(m, bSeat)
	end
	for _, at in bay.tables do
		lowTable(m, at, 0.4)
	end
	for _, at in bay.crescents do
		crescent(m, at)
	end
	if #bay.stools > 0 then
		bar(m, bay)
	elseif index == 3 then
		library(m)
	end
	Appliances.build(m, index)
	m:PivotTo(N.cf(data.anchor[1], data.anchor[2], data.anchor[3], data.yaw))
end

-- A common power/cooling console. Instruments face the seats on its -y side.
local function instrument(m: Model, x: number, y: number)
	local panel = N.boxAt(m, "Terminal", x, y, WORK + 0.32, 0.76, 0.08, 0.39, 0, P.Fin, DECOR)
	panel.CFrame *= CFrame.Angles(math.rad(-18), 0, 0)
	local display = N.boxAt(m, LABEL.screen, x, y, WORK + 0.32, 0.71, 0.025, 0.34, 0, P.Water, DECOR)
	display.CFrame = panel.CFrame * CFrame.new(0, 0, 0.0525 / SCALE)
	N.boxAt(m, "Mount", x, y + 0.09, WORK + 0.11, 0.24, 0.15, 0.22, 0, P.Stainless, DECOR)
	N.boxAt(m, "KeyBank", x, y - 0.27, WORK + 0.012, 0.58, 0.2, 0.024, 0, P.Hood, DECOR)
	for i = -2, 2 do
		N.boxAt(
			m,
			"Key",
			x + i * 0.105,
			y - 0.27,
			WORK + 0.034,
			0.086,
			0.11,
			0.02,
			0,
			if i == 0 then P.Brass else P.Stainless,
			DECOR
		)
	end
	for _, side in BOTH do
		N.cylinder(m, "Selector", x + side * 0.42, y - 0.24, WORK, WORK + 0.062, 0.055, P.Brass, DECOR)
	end
	pedestal(m, x, 0, H - CUSHION, 0.26)
	N.boxAt(m, SEAT, x, 0, H - CUSHION / 2, K.ChairWidth, K.ChairDepth, CUSHION, 0, P.CognacLeather, SEATED)
	N.boxAt(m, LABEL.back, x, -K.ChairDepth / 2 - 0.05, H + 0.2, K.ChairWidth, 0.1, 0.66, 0, P.CharcoalWool)
end

local function console(parent: Instance, x: number, y: number, z: number, yaw: number)
	local m = localGroup(parent, "Console")
	local w, d = K.DeskWidth, K.ConsoleOffset
	counter(m, 0, d, WORK, w, 0.91)
	N.boxAt(m, "ServicePod", 0, d + 0.29, (WORK - 0.08) / 2, 0.4, 0.25, WORK - 0.08, 0, P.Grate)
	N.boxAt(m, "CableExit", 0, d + 0.29, WORK + 0.03, 0.38, 0.23, 0.06, 0, P.Hood, DECOR)
	for _, s in BOTH do
		instrument(m, s * OPERATOR_OFFSET, d)
		N.boxAt(m, "BridgePost", s * 1.34, d + 0.31, WORK + 0.73, 0.08, 0.08, 1.46, 0, P.Stainless, DECOR)
		N.tube(m, "Feed", s * 0.08, d + 0.29, WORK + 0.06, s * 0.08, d + 0.29, WORK + 0.75, 0.026, P.Fin, DECOR)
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
	local pitch = LENGTH / K.DeskCount
	local x = Plan.gallery.passage / 2 + K.ChairDepth / 2 + 0.1
	for i = 1, K.DeskCount do
		console(room, x, ROOM[2] + (i - 0.5) * pitch, FLOOR, -90)
	end
	for i, access in Plan.engineeringAccess do
		local m = N.model(parent, "Engineering" .. i)
		local r = Plan.engineeringInstalled[i].bounds
		local mat = 0.015
		N.box(m, "Mat", r[1], r[2], 0, r[3], r[4], mat, P.CharcoalWool, DECOR)
		console(m, access.x, access.seat_back_y + K.ChairDepth / 2 + 0.1, mat, 0)
	end
	for index in Plan.cafes do
		lounge(parent, index)
	end
end
return table.freeze(Rooms)
