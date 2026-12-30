--!strict
-- Applied work on the saved service furniture. All components are decorative,
-- built once under Joinery.Amenities in the residence construction frame.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Rooms = require("./ResidenceRooms")
local Plan = require("./ResidenceAmenitiesPlan")
local Utility = require("./ResidenceUtilityPlan")
local Decor = require("./ResidenceSocialDecor")
local FLOOR = require("./ResidenceFloorsPlan").top
local R, P = Rooms.byId, N.P
local D, S = N.Kit.Detail, N.MetresPerStud
local BOARD, LINE, SEAM = D.BOARD_T * S, D.BRASS_LINE_D * S, D.SEAM_W * S
local SEAT, PAD = N.Kit.Plan.SEAT_Z * S, D.CUSHION_T * S
local BOTH = table.freeze({ -1, 1 })
local TRIM = table.freeze({ decor = true })

-- Applied relief in the pull recess. Hardwood and metal stiles
-- run through, with the recessed field below the grip and vents above.
local function casework(parent: Instance, c: Plan.Cabinet)
	local m = N.model(parent, "DoorInserts")
	local count, bay, kick, grip = F.cabinetLayout(c.width, c.top)
	local front = c.depth / 2 - LINE
	local width = bay - 3 * SEAM
	local low, high = kick + 2 * SEAM, grip - LINE - SEAM
	local edge = if c.room.group == R.W01.group then P.Walnut else P.Fin
	local field = if c.room.group == R.W01.group then P.OatmealLinen else P.Grate
	local function panel(name: string, x: number, w: number, a: number, b: number, d: number, finish: N.Finish)
		local u, v = F.offset(c.u, c.v, c.yaw, x, front + d / 2)
		N.boxAt(m, name, u, v, (a + b) / 2, w, d, b - a, c.yaw, finish, TRIM)
	end
	for i = 1, count do
		local x = (i - (count + 1) / 2) * bay
		for _, side in BOTH do
			panel("Stile", x + side * (width - SEAM) / 2, SEAM, low, high, LINE, edge)
		end
		local inside = width - 2 * SEAM
		panel("Apron", x, inside, low, low + SEAM, LINE, edge)
		panel("Field", x, inside, low + SEAM, high - SEAM, LINE / 3, field)
		panel("Fillet", x, inside, high - SEAM, high, LINE, P.Brass)
		if c.top > N.Kit.Plan.COUNTER_Z * S then
			local top = c.top - BOARD - 2 * SEAM
			local sill = grip + 3 * SEAM
			for _, side in BOTH do
				panel("Reed", x + side * (width - SEAM) / 2, SEAM, sill, top, LINE, edge)
			end
			for j = 1, 4 do
				local z = top - (j - 1) * 2 * SEAM
				panel("Vent", x, inside, z - SEAM, z, LINE / 2, P.Grate)
			end
		end
	end
end

-- The runner wraps only the fixed ottoman. The far half of the pad carries
-- the folded bath sheet. End caps meet the cylinder faces of the bolster.
local function chaise(parent: Instance, c: Plan.Chaise)
	local m = N.model(parent, "Daybed")
	local p = Plan.daybed
	local u, v, sign = c.u, c.v, c.front
	local h = SEAT + PAD / 2
	local deck = h - PAD - LINE
	local cloth = if c.room == R.W01 then P.TealVelvet else P.CognacLeather
	local y, z = v - sign * p.bolsterV, h + p.bolsterRise
	for _, side in BOTH do
		local x = u + side * p.bolsterEnd
		local cap = x + side * LINE
		N.tube(m, "EndSeam", x, y, z, cap, y, z, 0.125, cloth, TRIM)
		N.tube(m, "Cord", cap, y, z, cap + side * SEAM, y, z, 0.095, P.OatmealLinen, TRIM)
		local a = u + side * p.foot
		local b = u + side * (p.tray - SEAM)
		N.box(m, "Stringer", a, v - p.footV, deck - BOARD, b, v + p.footV, deck, P.Walnut, TRIM)
		for _, endSign in BOTH do
			local centre = v + endSign * (p.footV - BOARD)
			N.box(m, "Strap", a, centre - SEAM, LINE, b, centre + SEAM, deck - BOARD, P.Oak, TRIM)
			N.box(m, "Shoe", a, centre - SEAM, FLOOR, b, centre + SEAM, LINE, P.Brass, TRIM)
		end
		local toe = v + side * p.footV
		for i = -3, 3 do
			x = u + i * 0.118
			N.box(m, "Batten", x - BOARD, toe, LINE, x + BOARD, toe + side * BOARD, deck, P.Oak, TRIM)
		end
	end
	local a = v + sign * p.runnerStart
	for i, w in p.bands do
		local b = a + sign * w
		local finish = if i % 2 == 0 then P.OatmealLinen else cloth
		local edge = p.cushion + SEAM / 2
		N.box(m, "Runner", u - edge, a, h, u + edge, b, h + SEAM / 2, finish, TRIM)
		for _, side in BOTH do
			N.box(m, "Turn", u + side * p.cushion, a, h - PAD, u + side * edge, b, h, finish, TRIM)
		end
		a = b
	end
end

local function tea(parent: Instance)
	local m = N.model(parent, "TeaService")
	local t = Plan.tea
	local u, v, h = t.u, t.v + t.potOffset, t.top
	N.cylinder(m, "Foot", u, v, h, h + 0.018, 0.087, P.Walnut, TRIM)
	N.cylinder(m, "Pot", u, v, h + 0.018, h + 0.141, t.potRadius, P.Celadon, TRIM)
	N.cylinder(m, "Cover", u, v, h + 0.141, h + 0.158, 0.084, P.Celadon, TRIM)
	N.cylinder(m, "Finial", u, v, h + 0.158, h + 0.184, 0.023, P.Walnut, TRIM)
	N.tube(m, "Spout", u - 0.08, v, h + 0.07, u - 0.174, v, h + 0.153, 0.024, P.Celadon, TRIM)
	N.tube(m, "SideHandle", u + 0.095, v, h + 0.104, u + 0.224, v, h + 0.128, 0.025, P.Walnut, TRIM)
	for _, side in BOTH do
		N.cylinder(m, "Infusion", u + side * t.cupX, t.v, t.cupTop, t.cupTop + 0.01, 0.054, P.BrownGlass, TRIM)
	end
end

local function cardio(parent: Instance)
	local p = Plan.treads
	for row, v in p.rows do
		local m = N.model(parent, "Cardio")
		local u = p.u
		local head = u - p.halfLength
		N.box(m, "MotorCover", head, v - 0.345, 0.18, head + 0.175, v + 0.345, 0.284, P.Fin, TRIM)
		for i = -2, 2 do
			N.boxAt(m, "Slot", head + 0.0875, v + i * 0.119, 0.291, 0.105, 0.048, 0.014, 0, P.Grate, TRIM)
		end
		for _, side in BOTH do
			local y = v + side * 0.41
			N.boxAt(m, "RailInlay", u + 0.16, y, 0.248, 1.72, 0.076, 0.016, 0, P.Oak, TRIM)
			N.tube(m, "Grip", u - 0.52, y, 1.06, u - 0.21, y, 1.06, 0.05, P.CognacLeather, TRIM)
			N.tube(m, "Ferrule", u - 0.21, y, 1.06, u - 0.17, y, 1.06, 0.051, P.Stainless, TRIM)
			y = v + side * 0.39
			N.tube(m, "Dial", u - 0.62, y, 1.24, u - 0.586, y, 1.24, 0.052, P.Stainless, TRIM)
			N.tube(m, "Knob", u - 0.586, y, 1.24, u - 0.564, y, 1.24, 0.039, P.Grate, TRIM)
		end
		for i = -4, 4 do
			local rise = 0.076 + 0.045 * math.cos(row + i)
			N.boxAt(m, "Pulse", u - 0.594, v + i * 0.052, 1.22 + rise / 2, 0.012, 0.032, rise, 0, P.Glow, TRIM)
		end
	end
end

-- Walnut rails sit over the valet pegs. The hanging towel
-- passes between them, leaving the folded linen board above it untouched.
local function changing(parent: Instance)
	local m = N.model(parent, "Valets")
	local p, v = Plan.valet, Plan.valet.v
	for i, u in Plan.lockers do
		local x = u + p.x
		local finish = if i == 1 then P.TealVelvet else P.OatmealLinen
		N.tube(m, "Rail", x - p.reach, v, 1.6, x + p.reach, v, 1.6, 0.034, P.Walnut, TRIM)
		N.tube(m, "Roll", x - 0.135, v, 1.6, x + 0.135, v, 1.6, p.roll, finish, TRIM)
		for _, side in BOTH do
			local y = v + side * (p.roll - 0.01)
			local low = 0.83 + side * 0.1
			N.box(m, "Terry", x - 0.135, y - 0.01, low, x + 0.135, y + 0.01, 1.6, finish, TRIM)
			N.box(m, "Hem", x - 0.135, y - 0.01, low - BOARD, x + 0.135, y + 0.01, low, P.CharcoalWool, TRIM)
		end
	end
	local b = Plan.bench
	local h = SEAT - PAD - BOARD
	local face = b.depth / 2 - D.BASE_INSET * S
	for _, side in BOTH do
		local x = b.u + side * face
		N.box(m, "Stretcher", x, b.v - b.width / 2, h - BOARD, x + side * BOARD, b.v + b.width / 2, h, P.Walnut, TRIM)
	end
end

-- A sliding hand shower beside the wall mixer. Keep the riser and hose
-- between the two dispenser shelves and below the overhead arm.
local function handsets(parent: Instance)
	local p = Plan.handset
	for _, u in Plan.showerU do
		local m = N.model(parent, "HandShower")
		local x, y = u + p.riser, p.wall + p.line
		for _, h in { 1.12, 1.93 } do
			N.tube(m, "Mount", x, p.wall, h, x, y, h, p.mount, P.Fin, TRIM)
		end
		N.cylinder(m, "Riser", x, y, 1.08, 1.97, 0.021, P.Brass, TRIM)
		N.tube(m, "Slider", x, y, 1.52, x - p.grip, y, 1.52, 0.039, P.Fin, TRIM)
		local a = x - p.grip
		N.cylinder(m, "Wand", a, y, 1.392, 1.685, 0.028, P.Brass, TRIM)
		N.tube(m, "Sprayer", a, y - 0.02, 1.685, a, y + 0.041, 1.685, p.head, P.Brass, TRIM)
		N.tube(m, "Nozzles", a, y + 0.041, 1.685, a, y + 0.054, 1.685, 0.062, P.Grate, TRIM)
		N.tube(m, "Outlet", u, p.wall + 0.026, 1.052, u, y, 1.052, 0.022, P.Fin, TRIM)
		local r = (a - u) / 2
		local low = 0.73
		N.cylinder(m, "Supply", u, y, low, 1.052, 0.013, P.Stainless, TRIM)
		N.cylinder(m, "Return", a, y, low, 1.392, 0.013, P.Stainless, TRIM)
		local lastU, lastH = u, low
		for i = 1, 8 do
			local angle = math.pi * i / 8
			local nextU, nextH = u + r * (1 - math.cos(angle)), low - r * math.sin(angle)
			N.tube(m, "Bend", lastU, y, lastH, nextU, y, nextH, 0.013, P.Stainless, TRIM)
			lastU, lastH = nextU, nextH
		end
	end
end

local function sauna(parent: Instance)
	local p = Plan.hot
	local rail = p.face + p.frame
	for i = 1, p.count do
		local m = N.model(parent, "SaunaBench")
		local x = p.start + (i - 0.5) * p.pitch
		local w = p.pitch - 2 * SEAM
		local gap = (w - SEAM) / 8
		for j = -3, 3 do
			local a = x + j * gap
			N.box(m, "Slat", a - gap / 3, rail, SEAM, a + gap / 3, rail + BOARD, SEAT, P.Oak, TRIM)
		end
		local front = rail + BOARD
		N.box(m, "Skirt", x - w / 2, front, SEAT - BOARD, x + w / 2, p.face + p.cap, SEAT, P.Walnut, TRIM)
		-- The original lining courses support each strip above the glow rail.
		local back = p.face + 0.07
		for j = -2, 2 do
			local a = x + j * w / 5
			N.boxAt(m, "Spindle", a, back + LINE / 2, 1.12, w / 5 - SEAM, LINE, 0.76, 0, P.Walnut, TRIM)
		end
	end
end

local function build(parent: Instance)
	local function room(r: Rooms.Room): Folder
		return N.Kit.folder(parent, r.id)
	end
	local pool = N.Plan.Pool
	local deck = Utility.deck(pool.u0, pool.u1)
	for _, c in Plan.cabinets(deck.press) do
		casework(room(c.room), c)
	end
	for _, c in Plan.chaises(deck) do
		chaise(room(c.room), c)
	end
	local gym, couch = room(R.W02), Plan.gymSeat
	cardio(gym)
	Decor.dress(gym, couch.u, couch.v, 180, couch.width, couch.depth, couch.places, P.CharcoalWool)
	changing(room(R.W03))
	handsets(room(R.W04))
	sauna(room(R.W05))
	tea(room(R.W06))
end

return table.freeze({ build = build })
