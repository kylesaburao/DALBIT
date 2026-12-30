--!strict
-- Edit-only. Fit the empty Private.Ensuite group in construction space.
-- The shell and door package own the pierced diagonal to the bedroom.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Wet = require("./ResidencePlumbing")
local Private = require("./ResidencePrivatePlan")
local Plan = require("./ResidenceEnsuitePlan")
local Floors = require("./ResidenceFloorsPlan")
local Rooms = require("./ResidenceRooms")
local Kit, P, S = N.Kit, N.P, N.MetresPerStud
local D = Kit.Detail
local BOARD, BRASS = D.BOARD_T * S, D.BRASS_LINE_D * S
local REVEAL = D.PANELLING_REVEAL * S
local FLOOR, TOP = Plan.top, Private.vanityTop
local DECOR = table.freeze({ decor = true })
local BOTH = table.freeze({ -1, 1 })
local TASK = "CaseGlow"
local NAME =
	table.freeze({ lens = "Diffuser", glass = "Mirror", frame = "Bezel", channel = "Channel", binding = "Binding" })
type Drawing = Plan.Drawing
type Polygon = Rooms.Polygon

-- Use the same oblique end cut on the porcelain courses, the north wall
-- lining and the screen toe. All distances are to the finished face.
local function cut(slope: number)
	local x, y = N.xyz(0, 0, 0)
	local a, b = N.xyz(slope, 1, 0)
	return { abut = 0, across = { a - x, b - y, 0 } }
end

local function run(
	m: Instance,
	key: string,
	points: Polygon,
	width: number,
	lo: number,
	hi: number,
	finish: N.Finish,
	closed: boolean
)
	local path = {}
	for _, p in points do
		local x, y = N.xyz(p[1], p[2], 0)
		table.insert(path, { x, y })
	end
	local _, _, z0 = N.xyz(0, 0, lo)
	local _, _, z1 = N.xyz(0, 0, hi)
	local endCut = if closed then nil else cut(1)
	Kit.run(
		m,
		key,
		path,
		{ across = width / S, z0 = z0, z1 = z1 },
		finish,
		{ closed = closed, start = endCut, finish = endCut, decor = true }
	)
end

local function floor(parent: Instance, plan: Drawing)
	local m = N.model(parent, "PorcelainFloor")
	run(m, "SlateBorder", plan.border, Plan.border, Floors.top, FLOOR, P.BlackStone, true)
	for index, tile in plan.tiles do
		local x, y, lo = N.xyz(tile.u, tile.v, Floors.top)
		local a, b, hi = N.xyz(tile.endU, tile.v, FLOOR)
		local tone = math.round(math.sin(index) * D.TILE_TONE)
		Kit.run(m, "Porcelain", { { x, y }, { a, b } }, { across = tile.depth / S, z0 = lo, z1 = hi }, P.Ceramic, {
			finish = if tile.slope == 0 then nil else cut(tile.slope),
			color = Kit.tone(P.Ceramic[2], tone),
			decor = true,
			CastShadow = false,
		})
	end
	Kit.structural(m)
end

local function walls(parent: Instance, plan: Drawing)
	local m = N.model(parent, "WetLining")
	local base = D.SKIRTING_H * S
	local top = Rooms.byId.P05.ceiling - BRASS
	local band = Rooms.doorHead
	run(m, "Skirt", plan.lining, REVEAL, FLOOR, base, P.BlackStone, false)
	run(m, "Wainscot", plan.lining, REVEAL, base, TOP, P.Stone, false)
	run(m, "Pencil", plan.lining, REVEAL, TOP, TOP + BRASS, P.Brass, false)
	run(m, "Glaze", plan.lining, REVEAL, TOP + BRASS, band, P.Ceramic, false)
	run(m, "Cornice", plan.lining, REVEAL, band, band + BRASS, P.Walnut, false)
	run(m, "UpperTile", plan.lining, REVEAL, band + BRASS, top, P.Ceramic, false)
	-- Flush-height flutes separate the tall slabs above the worktop.
	for i = 2, #plan.faces do
		local p, q = plan.faces[i], plan.faces[i % #plan.faces + 1]
		local dx, dy = q[1] - p[1], q[2] - p[2]
		local n = math.round(math.sqrt(dx * dx + dy * dy) / (3 * Floors.stave))
		local yaw = math.deg(math.atan2(dy, dx))
		for j = 1, n - 1 do
			local u, v = F.offset(p[1] + dx * j / n, p[2] + dy * j / n, yaw, 0, REVEAL / 4)
			N.boxAt(
				m,
				"Flute",
				u,
				v,
				(TOP + BRASS + band) / 2,
				REVEAL,
				REVEAL / 2,
				band - TOP - BRASS,
				yaw,
				P.Stone,
				DECOR
			)
		end
	end
	Kit.structural(m)
end

-- The lip and lid meet the glazed pot on separate levels. Both the
-- vanity and the shower have a pair of short and tall lidded vessels.
local function pots(m: Instance, u: number, v: number, yaw: number, h: number)
	local r = D.BOTTLE_R * S
	for _, sign in BOTH do
		local x, y = F.offset(u, v, yaw, sign * (r + REVEAL), 0)
		local shoulder = h + D.BOTTLE_H * S + sign * BRASS
		local glaze = if sign < 0 then P.Celadon else P.Ceramic
		N.cylinder(m, "Jar", x, y, h, shoulder, r, glaze, DECOR)
		N.cylinder(m, "Lip", x, y, shoulder, shoulder + REVEAL, r, P.Brass, DECOR)
		N.cylinder(m, "Lid", x, y, shoulder + REVEAL, shoulder + BOARD, r - REVEAL, P.Walnut, DECOR)
	end
end

local function vanity(parent: Instance, plan: Drawing)
	local m = N.model(parent, "TwinVanity")
	local t = plan.vanity
	local function at(x: number, y: number): (number, number)
		return F.offset(t.u, t.v, t.yaw, x, y)
	end
	local u, v = at(0, (t.depth - BRASS) / 2)
	F.cabinet(m, u, v, t.yaw, t.width - 2 * BRASS, t.depth - BRASS, TOP - BOARD)
	u, v = at(0, t.depth / 2)
	F.surface(m, u, v, t.yaw, t.width, t.depth, TOP - BOARD, TOP, P.Stone)
	local mat = TOP + REVEAL
	F.surface(m, u, v, t.yaw, 0.42, 0.24, TOP, mat, P.Walnut)
	pots(m, u, v, t.yaw, mat)
	for _, side in BOTH do
		local x = side * t.width / 4
		u, v = at(x, t.depth / 2)
		Wet.basin(m, u, v, TOP, t.yaw)
		-- Bronze shadow box, continuous luminous halo and a polished face.
		local width = t.width / 2 - 4 * BOARD
		local lo = TOP + (D.SPOUT_H + D.RR_MIRROR_GAP) * S
		local hi = Rooms.doorHead - 4 * BRASS
		u, v = at(x, BOARD / 2)
		F.surface(m, u, v, t.yaw, width, BOARD, lo, hi, P.Fin).Name = NAME.frame
		u, v = at(x, BOARD + BRASS / 2)
		local light = F.surface(m, u, v, t.yaw, width - BRASS, BRASS, lo + REVEAL, hi - REVEAL, P.Glow)
		light.Name = NAME.lens
		Kit.light(light, TASK, Enum.NormalId.Front)
		u, v = at(x, BOARD + BRASS + REVEAL)
		F.surface(m, u, v, t.yaw, width - 4 * BRASS, 2 * REVEAL, lo + 2 * BRASS, hi - 2 * BRASS, P.Stainless).Name =
			NAME.glass
		u, v = at(x + side * 0.51, t.depth / 2)
		N.cylinder(m, "Flannel", u, v, TOP, TOP + 0.13, 0.074, P.OatmealLinen, DECOR)
		N.cylinder(m, NAME.binding, u, v, TOP + 0.13, TOP + 0.15, 0.074, P.TealVelvet, DECOR)
	end
end

local function shower(parent: Instance, plan: Drawing)
	local m = N.model(parent, "RainShower")
	local west, north = plan.faces[4][1], plan.faces[4][2]
	local s = plan.shower
	Wet.shower(m, s.head, north, 180)
	local x, v = s.u, s.v
	local high = Rooms.doorHead - 0.36
	local screen = N.model(m, "Screen")
	N.box(screen, NAME.channel, x - BRASS, v, FLOOR, x + BRASS, north, FLOOR + BOARD, P.Brass)
	N.box(screen, "BronzeGlass", x - REVEAL, v, FLOOR + BOARD, x + REVEAL, north, high, P.SmokedBronze)
	N.box(screen, NAME.channel, x - BRASS, v, high, x + BRASS, north, high + BOARD, P.Brass)
	N.box(screen, "Nose", x - BRASS, v - BRASS, FLOOR, x + BRASS, v, high + BOARD, P.Fin)
	Kit.structural(screen)
	local drain = north - 0.27
	N.box(m, "LinearDrain", s.head - 0.54, drain, FLOOR, s.head + 0.54, drain + 0.09, FLOOR + REVEAL, P.Grate, DECOR)
	-- The towel ledge and bench run along the dry edge of the spray.
	local shelfV = v + 0.82
	local seat = Kit.Plan.SEAT_Z * S
	for _, side in BOTH do
		local y = shelfV + side * 0.46
		N.box(m, "Shoe", west, y - BOARD, FLOOR, west + 0.38, y + BOARD, seat - BOARD, P.Fin)
	end
	for i = 0, 4 do
		local u = west + i * 0.09
		N.box(m, "Slat", u, shelfV - 0.62, seat - BOARD, u + 0.09 - REVEAL, shelfV + 0.62, seat, P.Oak)
	end
	local h = Private.counter + 0.24
	N.box(m, "Ledge", west, shelfV - 0.5, h - BOARD, west + 0.23, shelfV + 0.5, h, P.Stone, DECOR)
	pots(m, west + 0.12, shelfV, -90, h)
	local led =
		N.box(m, NAME.lens, x - REVEAL, v, high + BOARD, x + REVEAL, north, high + BOARD + REVEAL, P.Glow, DECOR)
	Kit.light(led, TASK, Enum.NormalId.Left)
end

local function alcove(parent: Instance, plan: Drawing)
	local m = N.model(parent, "PrivacyReturn")
	local w = plan.wc
	local west, x = plan.faces[4][1], w.screenU
	local y, high = w.back, Rooms.doorHead
	local a, b, lo = N.xyz(x, w.startV, FLOOR)
	local c, d, hi = N.xyz(x, w.endV, high)
	Kit.run(
		m,
		"WalnutReturn",
		{ { a, b }, { c, d } },
		{ across = 2 * BOARD / S, z0 = lo, z1 = hi },
		P.Walnut,
		{ start = cut(1) }
	)
	-- Fill the blind end through to the oblique wall, including the top.
	local width = x - BOARD - west
	local mid = west + width / 2
	local su, sv = N.xyz(mid, w.startV - (x - mid), FLOOR)
	local eu, ev = N.xyz(mid, y, FLOOR)
	Kit.run(
		m,
		"CisternWall",
		{ { su, sv }, { eu, ev } },
		{ across = width / S, z0 = lo, z1 = hi },
		P.Ceramic,
		{ start = cut(1) }
	)
	local count = math.floor((w.endV - y) / (2 * BOARD))
	for i = 1, count do
		local v = y + (i - 0.5) * (w.endV - y) / count
		N.box(m, "Reed", x + BOARD, v - REVEAL, FLOOR, x + BOARD + REVEAL, v + REVEAL, high, P.Oak, DECOR)
	end
	N.box(m, "EdgePull", x - BOARD, w.endV, FLOOR, x + BOARD, w.endV + REVEAL, high, P.Brass)
	Kit.structural(m)
	-- Centre the porcelain on its full depth from the finished back face.
	Wet.WC(m, w.u, w.v, 0)
	local h, r = D.RR_ROLL_Z * S, D.RR_ROLL * S / 2
	local v = y + 0.75
	N.box(m, "Spindle", west, v - r, h - REVEAL, west + 2 * r, v - r + REVEAL, h + REVEAL, P.Brass, DECOR)
	N.tube(m, "Roll", west + 2 * r, v - r + REVEAL, h, west + 2 * r, v + r, h, r, P.Ceramic, DECOR)
	local light = N.box(m, "Wash", west, y, high - BRASS, x - BOARD, y + 0.12, high, P.Glow, DECOR)
	Kit.light(light, "Trough")
end

local function linen(parent: Instance, plan: Drawing)
	local m = N.model(parent, "LinenPress")
	local west, p = plan.faces[4][1], plan.press
	local u, v = west + p.depth / 2, (p.start + p.stop) / 2
	local width = p.stop - p.start
	local h = Private.counter
	F.cabinet(m, u, v, -90, width, p.depth, h, P.Oak)
	local r = D.LOUNGER_TOWEL_R * S
	for row = 1, 2 do
		for col = 1, 5 - row do
			local y = v + (2 * col - 6 + row) * r
			local z = h + r + (row - 1) * r * math.sqrt(3)
			local cloth = if row == 1 then P.OatmealLinen else P.CharcoalWool
			N.tube(m, "BathSheet", west + BOARD, y, z, west + p.depth - 2 * BOARD, y, z, r, cloth, DECOR)
			N.tube(
				m,
				NAME.binding,
				west + p.depth - 2 * BOARD,
				y,
				z,
				west + p.depth - BOARD,
				y,
				z,
				r,
				P.TealVelvet,
				DECOR
			)
		end
	end
	local rail = h + 1.08
	for _, side in BOTH do
		local y = v + side * width * 0.42
		N.tube(m, "Bracket", west, y, rail, west + 0.12, y, rail, REVEAL, P.Fin, DECOR)
		local mid = v + side * width / 5
		local z = rail - 0.66
		N.box(
			m,
			"Drape",
			west + 0.12,
			mid - 0.22,
			z,
			west + 0.12 + BRASS,
			mid + 0.22,
			rail + BRASS,
			P.OatmealLinen,
			DECOR
		)
		N.box(
			m,
			"Selvedge",
			west + 0.12,
			mid - 0.22,
			z - BRASS,
			west + 0.12 + BRASS,
			mid + 0.22,
			z,
			P.TealVelvet,
			DECOR
		)
	end
	N.tube(m, "TowelRail", west + 0.12, p.start, rail, west + 0.12, p.stop, rail, REVEAL, P.Brass, DECOR)
end

local function build(parent: Instance)
	local plan = Plan.make(REVEAL)
	floor(parent, plan)
	walls(parent, plan)
	alcove(parent, plan)
	vanity(parent, plan)
	shower(parent, plan)
	linen(parent, plan)
end

return table.freeze({ build = build })
