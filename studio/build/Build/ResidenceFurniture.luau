--!strict
-- R031 loose furnishings in residence metres. The footprint centre stands on
-- G. Local +V is the front at yaw zero, yaw turns counterclockwise in degrees.
-- Heights are finished tops. Lamp height is measured from its supporting top.
local N = require("./ResidenceNative")
local P, D, Plan, S = N.P, N.Kit.Detail, N.Kit.Plan, N.MetresPerStud
type Finish = N.Finish
local F = {}
local BOTH = table.freeze({ -1, 1 })
local SEAT = table.freeze({ className = "Seat" })
local DECOR = table.freeze({ decor = true })
local SEAT_TOP = Plan.SEAT_Z * S
local SEAM = D.SEAM_W * S
local BOARD = D.BOARD_T * S
local BRASS = D.BRASS_LINE_D * S
local INSET = D.BASE_INSET * S

function F.offset(u: number, v: number, yaw: number, du: number, dv: number): (number, number)
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return u + du * c - dv * s, v + du * s + dv * c
end

function F.surface(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	h0: number,
	h1: number,
	finish: Finish
): BasePart
	return N.boxAt(parent, "Surface", u, v, (h0 + h1) / 2, width, depth, h1 - h0, yaw, finish, DECOR)
end

-- Draw around a local origin without moving a completed model or converting
-- metres to construction studs in individual fittings.
local function piece(parent: Instance, name: string, u: number, v: number, yaw: number)
	local model = N.model(parent, name)
	local function panel(
		label: string,
		x: number,
		y: number,
		w: number,
		d: number,
		bottom: number,
		top: number,
		finish: Finish,
		opts: N.Options?
	): BasePart
		local a, b = F.offset(u, v, yaw, x, y)
		return N.boxAt(model, label, a, b, (bottom + top) / 2, w, d, top - bottom, yaw, finish, opts)
	end
	return model, panel
end
type Panel = (string, number, number, number, number, number, number, Finish, N.Options?) -> BasePart

-- Continuous rail below individually upholstered seat cushions. The projecting
-- welt separates the cushion from its load-bearing Seat panel.
local function pads(panel: Panel, width: number, depth: number, y: number, places: number, top: number, finish: Finish)
	local pitch = width / places
	local panelBase = top - D.PANEL_T * S
	local welt = panelBase - D.WELT_H * S
	local joint = D.WELT_D * S
	local bottom = top - D.CUSHION_T * S
	for i = 1, places do
		local x = (i - (places + 1) / 2) * pitch
		local w = pitch - SEAM
		panel("Cushion", x, y, w - 2 * joint, depth - 2 * joint, bottom, welt, finish, DECOR)
		panel("Piping", x, y, w, depth, welt, panelBase, finish, DECOR)
		panel("Seat", x, y, w - 2 * joint, depth - 2 * joint, panelBase, top, finish, SEAT)
	end
	return bottom
end

local function legs(panel: Panel, width: number, depth: number, top: number, section: number)
	local x, y = (width - section) / 2 - INSET, (depth - section) / 2 - INSET
	local foot = D.SABOT_H * S
	for _, i in BOTH do
		for _, j in BOTH do
			panel("Sabot", x * i, y * j, section, section, 0, foot, P.Brass, DECOR)
			panel("Leg", x * i, y * j, section, section, foot, top, P.Walnut)
		end
	end
end

function F.chair(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number?,
	depth: number?,
	finish: Finish?
): Model
	local model, panel = piece(parent, "Chair", u, v, yaw)
	local w, d = width or Plan.CHAIR_W * S, depth or Plan.CHAIR_DEPTH * S
	local cloth = finish or P.OatmealLinen
	local back = D.BACK_T * S
	local y = -d / 2
	local top = SEAT_TOP + D.STOOL_BACK_H * S
	local rail = pads(panel, w, d - back, back / 2, 1, SEAT_TOP, cloth)
	local base = rail - BOARD
	legs(panel, w, d, base, D.STOOL_LEG * S)
	panel("SeatRail", 0, 0, w, d, base, rail, P.Oak)
	for _, sign in BOTH do
		panel("Stile", sign * (w / 2 - INSET), y + BOARD / 2, BOARD, BOARD, rail, top - BOARD, P.Walnut)
	end
	panel("BackPad", 0, y + (back + BOARD) / 2, w - SEAM, back - BOARD, SEAT_TOP + SEAM, top - BOARD, cloth, DECOR)
	panel("Crest", 0, y + back / 2, w, back, top - BOARD, top, P.Oak)
	return model
end

function F.stool(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	top: number,
	finish: Finish?
): Model
	local model, panel = piece(parent, "Stool", u, v, yaw)
	local seat = pads(panel, width, depth, 0, 1, top, finish or P.CharcoalWool)
	local rail = seat - BOARD
	panel("Pan", 0, 0, width - SEAM, depth - SEAM, rail, seat, P.Walnut)
	local section = D.STOOL_LEG * S
	legs(panel, width, depth, rail, section)
	local rest = D.STRETCHER * S
	panel(
		"Footrest",
		0,
		(depth - section) / 2 - INSET,
		width - 2 * (INSET + section),
		rest,
		rail / 2,
		rail / 2 + rest,
		P.Brass,
		DECOR
	)
	return model
end

function F.bench(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	places: number,
	finish: Finish?
): Model
	local model, panel = piece(parent, "Bench", u, v, yaw)
	local rail = pads(panel, width, depth, 0, places, SEAT_TOP, finish or P.CharcoalWool)
	local base = rail - BOARD
	panel("Cap", 0, 0, width, depth, base, rail, P.Oak)
	local foot = math.min(width / 4, N.Kit.LiftHall.BENCH_PLINTH_W * S)
	for _, sign in BOTH do
		panel("Plinth", sign * (width / 2 - foot), 0, foot, depth - 2 * INSET, 0, base, P.BlackStone)
	end
	return model
end

function F.sofaArm(width: number, places: number): number
	return math.min(D.SOFA_ARM_W * S, width / (places + 2) / 2)
end

function F.sofa(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	places: number,
	finish: Finish?
): Model
	local model, panel = piece(parent, "Sofa", u, v, yaw)
	local cloth = finish or P.OatmealLinen
	local arm = F.sofaArm(width, places)
	local clear = width - 2 * arm
	local back = D.SOFA_BACK_T * S
	local deck = pads(panel, clear, depth - back, back / 2, places, SEAT_TOP, cloth)
	local base = deck - BOARD
	panel("Toe", 0, 0, width - 2 * INSET, depth - 2 * INSET, 0, base, P.Fin)
	panel("OakDeck", 0, 0, width, depth, base, deck, P.Oak)
	local high = D.LOUNGE_BACK_H * S
	panel("Spine", 0, (BOARD - depth) / 2, width, BOARD, deck, high, P.Walnut)
	for i = 1, places do
		local pitch = clear / places
		panel(
			"Bolster",
			(i - (places + 1) / 2) * pitch,
			(back + BOARD - depth) / 2,
			pitch - SEAM,
			back - BOARD,
			deck,
			high - D.CUSHION_TOP_GAP * S,
			cloth
		)
	end
	for _, sign in BOTH do
		panel("Arm", sign * (width - arm) / 2, BOARD / 2, arm, depth - BOARD, deck, D.SOFA_ARM_H * S, cloth)
	end
	return model
end

function F.desk(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	height: number,
	finish: Finish?
): Model
	local model, panel = piece(parent, "Table", u, v, yaw)
	local top = height - BOARD
	local trim = D.INLAY_W * S
	local rail = top - trim
	local base = rail - BOARD
	legs(panel, width, depth, base, D.TABLE_LEG * S)
	panel("Underside", 0, 0, width - INSET, depth - INSET, base, rail, P.Walnut)
	panel("Edge", 0, 0, width - SEAM, depth - SEAM, rail, top, P.Brass, DECOR)
	panel("Worktop", 0, 0, width, depth, top, height, finish or P.Oak)
	return model
end

-- The veneer and applied joinery share the door pitch, kick and top of the pull.
function F.cabinetLayout(width: number, height: number): (number, number, number, number)
	local doors = math.max(1, math.round(width / (D.PANEL_W * S / 2)))
	local kick = math.min(D.KICK_H * S, height / 4)
	local grip = math.min(height - BOARD - INSET, Plan.COUNTER_Z * S)
	return doors, width / doors, kick, grip
end

function F.cabinet(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	height: number,
	finish: Finish?
): Model
	local model, panel = piece(parent, "Cabinet", u, v, yaw)
	local doors, bay, kick, grip = F.cabinetLayout(width, height)
	local inset = math.min(D.KICK_D * S, depth / 4)
	local front = depth / 2 - BRASS
	local top = height - BOARD
	panel("Kick", 0, 0, width - 2 * inset, depth - 2 * inset, 0, kick, P.Fin)
	panel("Case", 0, -(BRASS + BOARD) / 2, width, depth - BRASS - BOARD, kick, top, P.Walnut)
	panel("Counter", 0, 0, width, depth, top, height, finish or P.Stone)
	local pull = math.min(D.LIFT_PULL_W * S, bay / 2)
	for i = 1, doors do
		local x = (i - (doors + 1) / 2) * bay
		panel("Veneer", x, front - BOARD / 2, bay - SEAM, BOARD, kick + SEAM, top - SEAM, finish or P.Oak)
		panel("Pull", x, front + BRASS / 2, pull, BRASS, grip - BRASS, grip, P.Brass, DECOR)
	end
	return model
end

-- Centres of uprights and shelf boards repeat on bay and rise. Books
-- stand one board above the lower edge of each course.
function F.shelfLayout(width: number, height: number): (number, number, number, number)
	local bays = math.max(1, math.round(width / (D.SHELF_BAY * S)))
	local rows = math.max(1, math.floor((height - BOARD) / ((D.BOOK_H + D.BOARD_T) * S)))
	return bays, rows, (width - BOARD) / bays, (height - BOARD) / rows
end

function F.shelf(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	height: number,
	finish: Finish?
): Model
	local model, panel = piece(parent, "Shelving", u, v, yaw)
	local stock = finish or P.Oak
	local bays, rows, bay, rise = F.shelfLayout(width, height)
	panel("Backing", 0, (BOARD - depth) / 2, width, BOARD, 0, height, P.Walnut)
	for i = 0, bays do
		panel("Upright", (i - bays / 2) * bay, BOARD / 2, BOARD, depth - BOARD, 0, height, stock)
	end
	for i = 1, bays do
		local x = (i - (bays + 1) / 2) * bay
		for j = 0, rows do
			panel("Shelf", x, BOARD / 2, bay - BOARD, depth - BOARD, j * rise, j * rise + BOARD, stock)
		end
	end
	return model
end

function F.planter(parent: Instance, u: number, v: number, yaw: number, radius: number, height: number): Model
	local model = N.model(parent, "Planter")
	local rim = math.min(D.HEAD_RIM * S, radius / 4)
	local pot = math.min(D.HWA_PLANTER_H * S, height / 3)
	local soil = pot + rim / 2
	N.cylinder(model, "Foot", u, v, 0, rim, radius - rim, P.Fin)
	N.cylinder(model, "Pot", u, v, rim, pot - rim / 2, radius, P.Stone)
	N.cylinder(model, "Lip", u, v, pot - rim / 2, pot, radius, P.Brass, DECOR)
	N.cylinder(model, "Moss", u, v, pot, soil, radius - rim, P.Lawn, DECOR)
	local crown = height - radius / 2
	N.cylinder(model, "Trunk", u, v, soil, crown, rim / 2, P.Bark, DECOR)
	local count = D.PLANTER_TREE_STEMS
	for i = 1, count do
		local angle = yaw + i * 360 / count
		local x, y = F.offset(u, v, angle, radius / 2, 0)
		local branch = soil + (crown - soil) * i / (count + 1)
		local tip = branch + (crown - branch) / 2
		N.tube(model, "Branch", u, v, branch, x, y, tip, rim / 3, P.Bark, DECOR)
		N.boxAt(model, "Spray", x, y, tip, radius, radius / 2, radius / 2, angle, P.Foliage, DECOR)
	end
	N.boxAt(model, "Crown", u, v, crown, radius, radius, radius, yaw, P.Foliage, DECOR)
	return model
end

function F.lamp(parent: Instance, u: number, v: number, _yaw: number, height: number, baseH: number?): Model
	local model = N.model(parent, "Lantern")
	local bottom = baseH or 0
	local top = bottom + height
	local stem = bottom + D.LAMP_FOOT_T * S
	local cap = D.LAMP_CAP_T * S
	local shade = top - D.LAMP_SHADE_H * S
	local r = D.LAMP_SHADE * S / 2
	N.cylinder(model, "LampFoot", u, v, bottom, stem, D.LAMP_BASE * S / 2, P.Fin, DECOR)
	N.cylinder(model, "Stem", u, v, stem, shade, D.LAMP_STEM * S / 2, P.Brass, DECOR)
	N.cylinder(model, "LowerRing", u, v, shade, shade + cap, r, P.Brass, DECOR)
	local silk = N.cylinder(
		model,
		"Shade",
		u,
		v,
		shade + cap,
		top - cap,
		r,
		N.Kit.Finish.Screen,
		{ decor = true, CastShadow = false }
	)
	N.cylinder(model, "UpperRing", u, v, top - cap, top, r, P.Brass, DECOR)
	N.Kit.light(silk, "Lamp")
	return model
end
return table.freeze(F)
