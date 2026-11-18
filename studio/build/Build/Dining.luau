--!strict
-- Main-floor dining (phase 5c3): the four dining zones' grill tables, 2-tops, booths, banquettes, the
-- floor-seating platform, window ledges with bar stools and the service stations, from Plan's DINING_* tuples.
-- Every size comes from Kit.Detail, every finish from Kit.Finish, positions from Plan.
-- Dining.zone(folder, wing) builds a zone's pieces (the main floor west of the portal, or the east wing) and
-- Dining.props(folder, wing) its settings and the stations' tableware; Build.luau's Main/Dining and EastWing/Dining
-- call them after their rafts.
-- Mirror of studio/build/Build/Dining.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Dining = {}

-- A plan rect {x0, y0, x1, y1}; a Plan tuple may carry more after it (a ledge's or a station's yaw).
type Rect = { number }
-- A main-floor grill place (Dining.places): sides {high, low} (chaired) and booster for a table only.
export type Place = {
	kind: string,
	x: number,
	y: number,
	seats: number,
	rot: boolean,
	sides: { boolean }?,
	booster: boolean?,
}
-- A place on a grill table (Furniture.tableGeometry's places) as Dining and Props read it: a along the axis and
-- its side's sign.
type GeometryPlace = { a: number, sign: number }
-- A grill table's geometry (Furniture.tableGeometry), as Dining reads it.
type Geometry = {
	cx: number,
	cy: number,
	along: { number },
	depth: number,
	length: number,
	zTop: number,
	zU: number,
	hoodR: number,
	grillR: number,
	size: (a: number, b: number) -> (number, number),
	places: { GeometryPlace },
}
-- A bench seating the zone's grill places (benches).
type Bench = { r: Rect, back: string, backH: number, spans: { { number } }, holders: { Model } }
-- A long side's seating builder for Furniture.grillTable's opts.sides (beside true or false: a chair or not).
type SideFn = (m: Instance, label: string, x: number, y: number, yaw: number) -> ()

-- The sibling constructor modules (Furniture, Fitout, Props) are required where they are first used, inside the
-- functions that build with them, so the offline joints test (studio/gates/tests/dining_joints_test.luau) loads this
-- module without them.

local PROP = { decor = true, CastShadow = false }

-- The main floor's grill tables (item 7, the very rich tier), shared with the terrace's: the Korean modern chair's
-- finishes (Furniture.chair f), the detailed table's (Furniture.grillTable opts.detail) and the full setting, an empty
-- table's cutlery set (Props.tableSetting opts: B1, B4, B6-B8, L2).
Dining.CHAIR = {
	frame = F.DiningFrame,
	seat = F.MainSeat,
	piping = F.DiningPiping,
	trim = F.DiningTrim,
	joinery = F.DiningJoinery,
	wear = F.DiningWear,
}
Dining.TABLE = {
	field = F.DiningTop,
	border = F.DiningTop,
	inlay = F.DiningTrim,
	well = F.GrillWell,
	cabinet = F.DiningShadow,
	trim = F.DiningTrim,
}
Dining.SETTING = { spread = true }

-- The built-in benches (Fitout.loungeBanquette: A10-A12): oak frames and shelves, oatmeal cushions.
local BENCH =
	{ frame = F.DiningBench, seat = F.MainSeat, piping = F.DiningPiping, top = F.DiningBench, trim = F.DiningTrim }
-- The window ledges (Fitout.ledge), their counter stools (Furniture.stool, A15 with C8's backs) and the stools'
-- options.
local LEDGE = { top = F.DiningWood, frame = F.DiningWood, trim = F.DiningTrim }
local STOOL = { seat = F.MainSeat, piping = F.DiningPiping, frame = F.DiningFrame, trim = F.DiningTrim }
local STOOL_OPTS = { back = true, swivel = true, joinery = F.DiningJoinery, wear = F.DiningWear }
-- The floor-seating platform (Fitout.platform), its sobans (Fitout.soban), cushions (Fitout.floorCushion) and
-- byeongpung (Fitout.byeongpung).
local PLATFORM = { kick = F.DiningShadow, riser = F.DiningBench, deck = F.DiningBench, nosing = F.DiningTrim }
local SOBAN =
	{ field = F.DiningWood, border = F.DiningWood, inlay = F.DiningTrim, well = F.GrillWell, frame = F.DiningWood }
local CUSHION = { seat = F.MainSeat, piping = F.DiningPiping, tassel = F.DiningTrim }
local SCREEN = { frame = F.DiningWood, panel = F.DiningPanel }
-- The service stations' sideboard (Fitout.sideboard): walnut, a dark stone top.
local STATION = { body = F.DiningWood, top = F.DiningTop, trim = F.DiningTrim, pull = F.DiningTrim }

-- the plan yaw of a seat (or a part's front) facing toward a side, and the side across from each
local FACING: { [string]: number } = { N = 0, S = 180, W = 90, E = -90 }
local OPPOSITE: { [string]: string } = { S = "N", N = "S", W = "E", E = "W" }

-- Whether plan x lies in the east wing (east of the portal).
local function inWing(x: number): boolean
	return x >= Plan.PORTAL_X1
end

-- Plan rect r stopped at the main facade mullions' inner faces (the plan runs the ledges and the north banquette to the
-- glass line; the mullions stand half their depth inside it).
local function insideMullions(r: Rect): Rect
	local lo = Plan.GLASS_IN + D.MULLION_D / 2
	local hi = Plan.PLATE - lo
	return { math.max(r[1], lo), math.max(r[2], lo), math.min(r[3], hi), math.min(r[4], hi) }
end

-- Whether a piece's edge at c across plan `axis` ("x": an edge at plan x = c) stands on a glass line: a facade line
-- or the portal's glass, within the plan's setback off the glass (GLASS_FURNITURE_SET).
local function onGlass(axis: string, c: number): boolean
	local lines: { number } = if axis == "x"
		then { Plan.GLASS_IN, Plan.INT_X, Plan.PORTAL_X1, Plan.PLATE - Plan.GLASS_IN }
		else { Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN }
	for _, l in lines do
		if math.abs(c - l) <= Plan.GLASS_FURNITURE_SET + D.JOINT_TOL then
			return true
		end
	end
	return false
end

-- Every main-floor grill place in number order (L2), each {kind ("table", "booth" or "soban"), x, y, seats, rot
-- (long axis north-south)}; a table's also sides {high, low} (chairs on its +y (+x when rot) and -y (-x) long sides,
-- the other side a bench's) and booster (A2: on the first 6-seat table with chairs in each tuple list).
function Dining.places(): { Place }
	local out: { Place } = {}
	local function add(kind: string, list: { { number } })
		local boosted = false
		for _, t in list do
			local p: Place = { kind = kind, x = t[1], y = t[2], seats = t[3], rot = t[4] == 1 }
			if kind == "table" then
				local sides = { bit32.band(t[5], Plan.SIDES_HIGH) ~= 0, bit32.band(t[5], Plan.SIDES_LOW) ~= 0 }
				p.sides = sides
				if not boosted and p.seats == 6 and (sides[1] or sides[2]) then
					p.booster, boosted = true, true
				end
			end
			table.insert(out, p)
		end
	end
	add("table", Plan.DINING_SOUTH)
	add("booth", Plan.BOOTHS_SOUTH)
	add("table", Plan.DINING_CORE)
	add("booth", Plan.BOOTHS_CORE)
	add("soban", Plan.DINING_SOBANS)
	add("table", Plan.DINING_NORTH)
	add("booth", Plan.BOOTHS_NORTH)
	add("table", Plan.DINING_NORTH_BANQUETTE)
	add("table", Plan.DINING_WING)
	add("booth", Plan.BOOTHS_WING)
	return out
end

-- How many main-floor grill places carry a number (the terrace's continue after them, then the lower floor's).
function Dining.placeCount(): number
	return #Dining.places()
end

-- Grill place p's geometry (Furniture.tableGeometry) on the floor zFloor.
local function geometry(p: Place, zFloor: number): Geometry
	return require(script.Parent.Furniture).tableGeometry(p.x, p.y, zFloor, { rot = p.rot, seats = p.seats })
end

-- The plan rect of soban place p: a p.seats grill table's top.
local function sobanRect(p: Place): Rect
	local g = geometry(p, 0)
	local sx, sy = g.size(g.length, g.depth)
	return { p.x - sx / 2, p.y - sy / 2, p.x + sx / 2, p.y + sy / 2 }
end

-- The benches seating the zone's grill places, each {r (its rect), back (the side its back stands on), backH (the
-- back's top over the floor), spans ({a0, a1} along it, one per table it seats, from the low end), holders (a model
-- per span, taking that span's Seats)}; and seatedBy[place][side] = the holder of the Seats on that long side (1 high,
-- 2 low). The glass banquettes (DINING_BENCHES) seat the unchaired sides of the tables BANQUETTE_GAP off them, their
-- backs low (DINING_BANQUETTE_BACK_H); every booth has a bench along each long side BANQUETTE_DEPTH deep, its back over
-- a seated head (BOOTH_BACK_H).
-- Whether table place p's long side s (1 high, 2 low) is chaired; false for a booth or a soban.
local function sideChaired(p: Place, s: number): boolean
	if p.kind ~= "table" then
		return false
	end
	local sides = p.sides
	assert(sides ~= nil, "Dining: a table place has its sides")
	return sides[s]
end

local function benches(places: { Place }, wing: boolean): ({ Bench }, { [Place]: { [number]: Model } })
	local out: { Bench }, seatedBy: { [Place]: { [number]: Model } } = {}, {}
	local tol = D.JOINT_TOL
	local function holder(p: Place, s: number): Model
		local h = Instance.new("Model")
		h.Name = "BenchSeats"
		local bySide = seatedBy[p]
		if bySide == nil then
			bySide = {}
			seatedBy[p] = bySide
		end
		bySide[s] = h
		return h
	end
	for _, b in Plan.DINING_BENCHES do
		if inWing(b[1]) == wing then
			local back: string? = nil
			local found: { { a0: number, a1: number, holder: Model } } = {}
			for _, p in places do
				if p.kind == "table" then
					local g = geometry(p, 0)
					local c, a = if p.rot then p.x else p.y, if p.rot then p.y else p.x
					local b0, b1 = if p.rot then b[2] else b[1], if p.rot then b[4] else b[3]
					for s, sign in { 1, -1 } do
						local near = if sign > 0 then (if p.rot then b[1] else b[2]) else (if p.rot then b[3] else b[4])
						local edge = c + sign * (g.depth / 2 + Plan.BANQUETTE_GAP)
						if
							not sideChaired(p, s)
							and math.abs(near - edge) <= tol
							and a - g.length / 2 >= b0 - tol
							and a + g.length / 2 <= b1 + tol
						then
							back = if p.rot then (if sign > 0 then "E" else "W") else (if sign > 0 then "N" else "S")
							table.insert(found, { a0 = a - g.length / 2, a1 = a + g.length / 2, holder = holder(p, s) })
						end
					end
				end
			end
			table.sort(found, function(u, v)
				return u.a0 < v.a0
			end)
			local spans: { { number } }, holders: { Model } = {}, {}
			for i, sp in found do
				spans[i] = { sp.a0, sp.a1 }
				holders[i] = sp.holder
			end
			if #found > 0 then
				assert(back ~= nil, "Dining: a bench that seats a table has its back")
				table.insert(out, {
					r = insideMullions(b),
					back = back,
					backH = D.DINING_BANQUETTE_BACK_H,
					spans = spans,
					holders = holders,
				})
			end
		end
	end
	for _, p in places do
		if p.kind == "booth" and inWing(p.x) == wing then
			local g = geometry(p, 0)
			local c, a = if p.rot then p.x else p.y, if p.rot then p.y else p.x
			local half = g.depth / 2 + Plan.BANQUETTE_GAP + Plan.BANQUETTE_DEPTH
			local a0, a1 = a - g.length / 2, a + g.length / 2
			for s, sign in { 1, -1 } do
				local c0 = if sign > 0 then c + half - Plan.BANQUETTE_DEPTH else c - half
				local c1 = c0 + Plan.BANQUETTE_DEPTH
				table.insert(out, {
					r = if p.rot then { c0, a0, c1, a1 } else { a0, c0, a1, c1 },
					back = if p.rot then (if sign > 0 then "E" else "W") else (if sign > 0 then "N" else "S"),
					backH = D.BOOTH_BACK_H,
					spans = { { a0, a1 } },
					holders = { holder(p, s) },
				})
			end
		end
	end
	return out, seatedBy
end

-- Grill place p (a table or a booth) on zFloor, as Furniture.grillTable with the main floor's opts: its chaired sides'
-- Korean modern chairs (A1; on a 2-top the two armchairs, A2), the bench sides' Seats moved in from their holders
-- (`seats`, seatedBy's), the detailed table (A7-A10), the detailed hood from the raft, the grill's ember flicker and
-- smoke (K1), the seating response; with p.booster, a child booster (A2) on its first chair's seat cushion, its Seat
-- that place's one Seat (the chair's seat a plain part).
local function grillPlace(folder: Instance, p: Place, zFloor: number, seats: { [number]: Model }?)
	local Furniture = require(script.Parent.Furniture)
	local kind = if p.seats == 2 then "korean_arm" else "korean"
	local zTop = zFloor + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	local sides: { [number]: boolean | SideFn } = {}
	local boosted = p.booster ~= true
	for s = 1, 2 do
		local h = if seats ~= nil then seats[s] else nil
		if h ~= nil then
			sides[s] = function(m: Instance)
				h.Parent = m
			end
		elseif sideChaired(p, s) and not boosted then
			boosted = true
			local first = true
			sides[s] = function(m: Instance, label: string, x: number, y: number, yaw: number)
				-- the booster stands on the first chair: its Seat is that place's one Seat, the chair's seat a plain part
				Furniture.chair(
					m,
					"Chair_" .. label,
					x,
					y,
					yaw,
					zFloor,
					zFloor + Plan.SEAT_Z,
					zTop,
					nil,
					kind,
					Dining.CHAIR,
					{ seat = not first }
				)
				if first then
					first = false
					-- the seat cushion's centre, STOOL_LEG / 2 forward of the chair's (Furniture's Korean chair)
					local v = D.STOOL_LEG / 2
					local bx, by = x - v * math.sin(math.rad(yaw)), y + v * math.cos(math.rad(yaw))
					Furniture.booster(
						m,
						"Booster_" .. label,
						bx,
						by,
						yaw,
						zFloor + Plan.SEAT_Z,
						Dining.CHAIR,
						{ joinery = F.DiningJoinery }
					)
				end
			end
		else
			sides[s] = sideChaired(p, s)
		end
	end
	return Furniture.grillTable(folder, "GrillTable_" .. p.x .. "_" .. p.y, p.x, p.y, zFloor, {
		rot = p.rot,
		seats = p.seats,
		sides = sides,
		cover = "hood",
		zRaft = Plan.Z_RAFT,
		seatResponse = true,
		chairKind = kind,
		chairF = Dining.CHAIR,
		detail = Dining.TABLE,
		hood = "detailed",
		motion = true,
	})
end

-- The floor-seating platform (G4, A16, A17) on zFloor: DINING_PLATFORM one riser high (structure, locked by
-- Fitout.platform), stepped with a nosing on every side off the glass; on it each of DINING_SOBANS as a soban of its
-- seats with its grill (Fitout.soban, with its flicker and smoke), a floor cushion facing it at each place, CHAIR_GAP
-- off its long sides (the plan's soban_seats), its detailed hood hung as over a table, from the soban's own floor (as
-- b1's west room 2: the same height over its top), and the seating response, all in one model; and a byeongpung
-- across the cushion rows' reach against each glass end of the platform's long axis and between each two sobans
-- along it.
local function platform(folder: Instance, zFloor: number)
	local r = Plan.DINING_PLATFORM
	if #r == 0 then
		return
	end
	local Fitout, Furniture = require(script.Parent.Fitout), require(script.Parent.Furniture)
	local open: { [string]: boolean } = {}
	local edges: { [string]: { axis: string, c: number } } = {
		W = { axis = "x", c = r[1] },
		E = { axis = "x", c = r[3] },
		S = { axis = "y", c = r[2] },
		N = { axis = "y", c = r[4] },
	}
	for side, e in edges do
		if not onGlass(e.axis, e.c) then
			open[side] = true
		end
	end
	local m, flush = Kit.chunk("Platform")
	local zP = Fitout.platform(m, r, zFloor, D.DINING_PLATFORM_RISE, PLATFORM, { open = open })
	flush(folder)
	local alongX = r[3] - r[1] >= r[4] - r[2]
	local c0, c1 = math.huge, -math.huge -- the cushion rows' reach across the platform
	local ends: { { number } } = {} -- each soban's span along the platform's long axis
	for _, s in Plan.DINING_SOBANS do
		local p: Place = { kind = "soban", x = s[1], y = s[2], seats = s[3], rot = s[4] == 1 }
		m, flush = Kit.chunk("Soban_" .. p.x .. "_" .. p.y)
		local g = Fitout.soban(m, sobanRect(p), zP, SOBAN, { grill = true, seats = p.seats, motion = true })
		local ux, uy = g.along[1], g.along[2]
		local off = g.depth / 2 + Plan.CHAIR_GAP + Plan.FLOOR_CUSHION / 2
		for _, q in g.places do
			Fitout.floorCushion(
				m,
				g.cx + ux * q.a + uy * q.sign * off,
				g.cy + uy * q.a + ux * q.sign * off,
				q.yaw,
				zP,
				CUSHION
			)
		end
		Furniture.hood(m, g.cx, g.cy, g.hoodR, g.zU - Plan.TABLE_TOP_Z, Plan.Z_RAFT, true)
		Furniture.seatResponse(m, g)
		flush(folder)
		local reach = g.depth / 2 + Plan.CHAIR_GAP + Plan.FLOOR_CUSHION
		local across, along = if alongX then p.y else p.x, if alongX then p.x else p.y
		local sx, sy = g.size(g.length, g.depth)
		local half = (if alongX then sx else sy) / 2
		c0, c1 = math.min(c0, across - reach), math.max(c1, across + reach)
		table.insert(ends, { along - half, along + half })
	end
	table.sort(ends, function(u, v)
		return u[1] < v[1]
	end)
	local bd = Plan.BYEONGPUNG_D
	local function screen(a0: number, a1: number, back: string)
		local q = if alongX then { a0, c0, a1, c1 } else { c0, a0, c1, a1 }
		local sm, sflush = Kit.chunk("Byeongpung_" .. q[1] .. "_" .. q[2])
		Fitout.byeongpung(sm, q, back, zP, SCREEN)
		sflush(folder)
	end
	local lo, hi = if alongX then "W" else "S", if alongX then "E" else "N"
	local r0, r1 = if alongX then r[1] else r[2], if alongX then r[3] else r[4]
	if open[lo] ~= true then
		screen(r0, r0 + bd, lo)
	end
	for i = 1, #ends - 1 do
		local mid = (ends[i][2] + ends[i + 1][1]) / 2
		screen(mid - bd / 2, mid + bd / 2, hi)
	end
	if open[hi] ~= true then
		screen(r1 - bd, r1, hi)
	end
end

-- Window bar ledge r (DINING_LEDGES: {x0, y0, x1, y1, the plan yaw its front faces}) on zFloor, with its counter stools
-- at `stools` (positions along it), one chunk: a walnut counter at COUNTER_Z (Fitout.ledge, on posts at the glass,
-- with its brass foot rail) from the mullions' inner face out LEDGE_D; counter stools (A15, C8: square, with backs,
-- swivels, A3 joinery and A6 sit-zones, the front stretcher brass) with their seats at BAR_SEAT_Z, COMMUNAL_STOOL_SET
-- off the plan's front, facing the glass. The runs are straight, each between two columns: no corner to join.
local function windowLedge(folder: Instance, r: Rect, stools: { number }, zFloor: number)
	local Fitout, Furniture = require(script.Parent.Fitout), require(script.Parent.Furniture)
	local side = Fitout.facingSide(r[5])
	local q = insideMullions(r)
	local m, flush = Kit.chunk("WindowLedge_" .. r[1] .. "_" .. r[2])
	local set = Plan.COMMUNAL_STOOL_SET
	-- the line on the glass {x0, y0, x1, y1} and the stools' line across it
	local lines: { [string]: { number } } = {
		N = { q[1], q[2], q[3], q[2], r[4] + set },
		S = { q[1], q[4], q[3], q[4], r[2] - set },
		E = { q[1], q[2], q[1], q[4], r[3] + set },
		W = { q[3], q[2], q[3], q[4], r[1] - set },
	}
	local line = lines[side]
	Fitout.ledge(m, line[1], line[2], line[3], line[4], r[5], zFloor, LEDGE, { posts = true })
	local alongX = side == "N" or side == "S"
	for i, a in stools do
		local x, y = if alongX then a else line[5], if alongX then line[5] else a
		Furniture.stool(
			m,
			"Stool_" .. i,
			x,
			y,
			FACING[OPPOSITE[side]],
			zFloor,
			zFloor + Plan.BAR_SEAT_Z,
			"counter",
			STOOL,
			STOOL_OPTS
		)
	end
	flush(folder)
end

-- The gallery rail round the top of a service station over rect r (its back on the `back` side), the top at zTop: the
-- points Kit.run takes (the members' centre lines, GALLERY_T / 2 in from the top's edges) from the low end's return
-- along the back to the high end's, each return's free end GALLERY_RETURN out from the back, and the section
-- (GALLERY_T across, GALLERY_H up from the top). Its two corners are right angles: Kit.run butts them.
function Dining.gallery(r: Rect, back: string, zTop: number): { points: { { number } }, section: { [string]: number } }
	local h = D.GALLERY_T / 2
	local ret = D.GALLERY_RETURN
	local pts: { { number } }
	if back == "N" or back == "S" then
		local yb = if back == "N" then r[4] - h else r[2] + h
		local ye = if back == "N" then r[4] - ret else r[2] + ret
		pts = { { r[1] + h, ye }, { r[1] + h, yb }, { r[3] - h, yb }, { r[3] - h, ye } }
	else
		local xb = if back == "E" then r[3] - h else r[1] + h
		local xe = if back == "E" then r[3] - ret else r[1] + ret
		pts = { { xe, r[2] + h }, { xb, r[2] + h }, { xb, r[4] - h }, { xe, r[4] - h } }
	end
	return { points = pts, section = { across = D.GALLERY_T, z0 = zTop, z1 = zTop + D.GALLERY_H } }
end

-- A walnut service station (item 8) over STATIONS rect r ({x0, y0, x1, y1, the plan yaw its front faces}) on zFloor:
-- a sideboard (Fitout.sideboard) with its top at STATION_H, STATION_DRAWERS drawers over STATION_DOORS doors with brass
-- pulls, on a kick, its back on the glass or the core; and its gallery rail (Dining.gallery, Kit.run) in walnut.
local function station(folder: Instance, r: Rect, zFloor: number)
	local Fitout = require(script.Parent.Fitout)
	local back = OPPOSITE[Fitout.facingSide(r[5])]
	local q = { r[1], r[2], r[3], r[4] }
	local zTop = zFloor + D.STATION_H
	local m, flush = Kit.chunk("Station_" .. r[1] .. "_" .. r[2])
	Fitout.sideboard(m, q, back, zFloor, zTop, STATION, { drawers = D.STATION_DRAWERS, doors = D.STATION_DOORS })
	local g = Dining.gallery(q, back, zTop)
	Kit.run(m, "Gallery", g.points, g.section, F.DiningWood)
	flush(folder)
end

-- One dining zone's pieces on the main floor (wing false: west of the portal; true: the east wing): the benches and
-- the grill places they seat (each place's Seats in its table's model, so its seating response sees them), the other
-- grill tables, the floor-seating platform, the window ledges and the service stations.
function Dining.zone(folder: Instance, wing: boolean)
	local zM = Plan.Z_MAIN
	local places = Dining.places()
	local jobs, seatedBy = benches(places, wing)
	local Fitout = require(script.Parent.Fitout)
	-- the benches first, unparented, so the tables take their Seats; parented after the tables
	local built: { (Instance) -> Model } = {}
	for _, job in jobs do
		local m, flush = Kit.chunk("Bench_" .. job.r[1] .. "_" .. job.r[2])
		Fitout.loungeBanquette(m, job.r, FACING[OPPOSITE[job.back]], zM, #job.spans, BENCH, {
			backD = D.DINING_BENCH_BACK_D,
			backH = job.backH,
			spans = job.spans,
			spanModels = job.holders,
			tuft = true,
			shelf = true,
			liftSeat = F.DiningTrim,
		})
		table.insert(built, flush)
	end
	for _, p in places do
		if p.kind ~= "soban" and inWing(p.x) == wing then
			grillPlace(folder, p, zM, seatedBy[p])
		end
	end
	for _, flush in built do
		flush(folder)
	end
	if not wing then
		platform(folder, zM)
	end
	for i, r in Plan.DINING_LEDGES do
		if inWing(r[1]) == wing then
			windowLedge(folder, r, Plan.DINING_LEDGE_STOOLS[i], zM)
		end
	end
	for _, r in Plan.STATIONS do
		if inWing(r[1]) == wing then
			station(folder, r, zM)
		end
	end
end

-- ---------------------------------------------------------------- props
-- A bud vase (B10) on z at plan (x, y): a celadon body and neck (Kit.Finish.Vase), a stem STEM_H over the neck and
-- one white bloom on it. Returns the bloom's top.
function Dining.budVase(m: Instance, x: number, y: number, z: number): number
	local Props = require(script.Parent.Props)
	local zn = Props.disc(m, "Vase", x, y, z, D.VASE_R, D.VASE_H, F.Vase)
	local zs = Props.disc(m, "VaseNeck", x, y, zn, D.VASE_NECK_R, D.VASE_NECK_H, F.Vase)
	local zb = Props.block(m, "Stem", x, y, zs, D.STEM_W, D.STEM_W, D.STEM_H, 0, F.DiningStem)
	return Props.disc(m, "Bloom", x, y, zb, D.BLOOM_R, D.BLOOM_H, F.DiningBloom)
end

-- The table-number digits (L2) on the number plate (Props.tableNumber's NumberPlate) in m: `n` on both its faces in
-- the house's sign type (SIGN_FONT, as the wordmark), dark stone on the brass. No parts.
function Dining.numberPlate(m: Instance, n: number)
	local plate = m:FindFirstChild(Kit.Food.Table.NumberPlate, true)
	if plate == nil then
		return
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "TableNumber"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = D.WORDMARK_PPS
		gui.LightInfluence = D.WORDMARK_LIGHT
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = P.Invisible.Transparency
		label.Text = tostring(n)
		label.Font = D.SIGN_FONT
		label.TextSize = D.TABLE_NUMBER_TEXT * D.WORDMARK_PPS
		label.TextColor3 = F.DiningTop[2]
		label.Parent = gui
		gui.Parent = plate
	end
end

-- The setting of a 2-top with geometry g (B1, B4-B8, B10, L2), an empty table's (no food or drink: the diners' centre
-- and their orders bring those): its places (Props.places: plate, chopsticks on a rest, spoon, rice bowl, water cup);
-- in the corner past each diner's rice bowl (Props.placeReach), half way to the top's end, on the plate line: the bud
-- vase (the high side's diner), the table number with the call button beside it (the low side's).
local function pairSetting(m: Instance, g: Geometry): Instance
	local Props = require(script.Parent.Props)
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local z = g.zTop
	local function at(a: number, c: number): (number, number)
		return cx + ux * a + uy * c, cy + uy * a + ux * c
	end
	local alongYaw = if ux ~= 0 then 0 else 90
	Props.places(m, g)
	local across = g.depth / 2 - D.PLATE_EDGE - D.PLATE_R
	local flip = uy * uy - ux * ux
	local corner = (Props.placeReach().left + g.length / 2) / 2
	for _, p in g.places do
		local r = p.sign * flip -- the diner's right hand, along the axis
		local c = p.sign * across
		local a = p.a - r * corner
		local x, y = at(a, c)
		if p.sign > 0 then
			Dining.budVase(m, x, y, z)
		else
			Props.tableNumber(m, x, y, z, alongYaw)
			x, y = at(a, c - p.sign * (D.NUMBER_BASE_R + D.SETTING_GAP + D.CALL_R))
			Props.callButton(m, x, y, z)
		end
	end
	return m
end

-- A water pitcher on z at plan (x, y), its spout along plan yaw `yaw`: a stainless body, its handle on the far side,
-- the spout at the rim.
function Dining.pitcher(m: Instance, x: number, y: number, z: number, yaw: number): number
	local Props = require(script.Parent.Props)
	local top = Props.disc(m, "Pitcher", x, y, z, D.PITCHER_R, D.PITCHER_H, F.DiningSteel)
	local dx, dy = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	local hr = D.PITCHER_R + D.PITCHER_HANDLE / 2
	Props.block(
		m,
		"PitcherHandle",
		x - dx * hr,
		y - dy * hr,
		z + D.PITCHER_H / 2 / 2,
		D.PITCHER_HANDLE,
		D.PITCHER_HANDLE,
		D.PITCHER_H / 2,
		yaw,
		F.DiningSteel
	)
	local sr = D.PITCHER_R + D.PITCHER_SPOUT / 2
	Props.block(
		m,
		"PitcherSpout",
		x + dx * sr,
		y + dy * sr,
		top - D.PITCHER_HANDLE,
		D.PITCHER_SPOUT,
		D.PITCHER_HANDLE,
		D.PITCHER_HANDLE,
		yaw,
		F.DiningSteel
	)
	return top
end

-- A POS screen on z at plan (x, y), its display facing plan yaw `yaw` (toward the server): a base and a stem in matte
-- black, the screen on it leaning back POS_TILT, its display (the low-value glow) POS_BEZEL in from its edges and
-- INLAY_STEP proud of its face.
function Dining.pos(m: Instance, x: number, y: number, z: number, yaw: number): number
	local Props = require(script.Parent.Props)
	local zb = Props.disc(m, "PosBase", x, y, z, D.POS_BASE_R, D.STAND_BASE_T / 2, F.DiningShadow)
	local zs = Props.disc(m, "PosStem", x, y, zb, D.POS_BASE_R / 2 / 2, D.POS_STEM_H, F.DiningShadow)
	local screen =
		Kit.boxAt(m, "PosScreen", x, y, zs + D.POS_H / 2, D.POS_W, D.POS_T, D.POS_H, yaw, F.DiningShadow, PROP)
	-- leaning back: the top turns away from the display's face (the part's Front)
	screen.CFrame = screen.CFrame * CFrame.Angles(math.rad(D.POS_TILT), 0, 0)
	local display = Kit.boxAt(
		m,
		"PosDisplay",
		x,
		y,
		zs + D.POS_H / 2,
		D.POS_W - 2 * D.POS_BEZEL,
		D.POS_T,
		D.POS_H - 2 * D.POS_BEZEL,
		yaw,
		F.DiningScreen,
		PROP
	)
	display.CFrame = screen.CFrame * CFrame.new(0, 0, -D.INLAY_STEP)
	return zs + D.POS_H
end

-- A service station's tableware on its top (STATIONS rect r on zFloor), in a row of STATION_ITEMS cells along it inside
-- the gallery, each piece's centre PLATE_R + SETTING_GAP in front of the gallery: the POS facing the front, two plate
-- stacks, a bowl stack, two pitchers (STATION_CUPS water cups in front of each), the utensil box (a napkin box in front
-- of it).
local function stationWare(folder: Instance, r: Rect, zFloor: number)
	local Props, Fitout = require(script.Parent.Props), require(script.Parent.Fitout)
	local side = Fitout.facingSide(r[5])
	local back = OPPOSITE[side]
	local alongX = back == "N" or back == "S"
	local zTop = zFloor + D.STATION_H
	local backFaces: { [string]: number } = { S = r[2], N = r[4], W = r[1], E = r[3] }
	local bc = backFaces[back] -- the back face
	local out = if back == "S" or back == "W" then 1 else -1
	local function at(a: number, o: number): (number, number)
		local c = bc + out * o
		if alongX then
			return a, c
		end
		return c, a
	end
	local a0 = (if alongX then r[1] else r[2]) + D.GALLERY_T
	local a1 = (if alongX then r[3] else r[4]) - D.GALLERY_T
	local cells = Props.spread(a0, a1, D.STATION_ITEMS)
	local w = (a1 - a0) / D.STATION_ITEMS
	local mid = D.GALLERY_T + D.PLATE_R + D.SETTING_GAP
	local front = Plan.STATION_D - D.PLATE_EDGE - D.CUP_R
	local alongYaw = if alongX then 0 else 90
	local m, flush = Kit.chunk("StationWare_" .. r[1] .. "_" .. r[2])
	local x, y = at(cells[1], mid)
	Dining.pos(m, x, y, zTop, FACING[side])
	for i = 2, 3 do
		x, y = at(cells[i], mid)
		Props.plateStack(m, x, y, zTop)
	end
	x, y = at(cells[4], mid)
	Props.bowlStack(m, x, y, zTop)
	for i = 5, 6 do
		x, y = at(cells[i], mid)
		Dining.pitcher(m, x, y, zTop, alongYaw)
		for _, a in Props.spread(cells[i] - w / 2, cells[i] + w / 2, D.STATION_CUPS) do
			x, y = at(a, front)
			Props.waterCup(m, x, y, zTop)
		end
	end
	x, y = at(cells[7], mid)
	Props.utensilBox(m, x, y, zTop, alongYaw)
	x, y = at(cells[7], front)
	Props.napkinBox(m, x, y, zTop, alongYaw)
	flush(folder)
end

-- One dining zone's props (wing as Dining.zone): on every grill place its setting (the full setting, Dining.SETTING; a
-- 2-top's pairSetting; a soban's on its platform) with its table number's digits, and each service station's
-- tableware.
function Dining.props(folder: Instance, wing: boolean)
	local Props, Fitout = require(script.Parent.Props), require(script.Parent.Fitout)
	local zM = Plan.Z_MAIN
	for n, p in Dining.places() do
		if inWing(p.x) == wing then
			local m, flush = Kit.chunk("TableSetting_" .. p.x .. "_" .. p.y)
			local g: Geometry = if p.kind == "soban"
				then Fitout.sobanGeometry(sobanRect(p), zM + D.DINING_PLATFORM_RISE, p.seats)
				else geometry(p, zM)
			if p.seats == 2 then
				pairSetting(m, g)
			else
				Props.tableSetting(m, g, Dining.SETTING)
			end
			Dining.numberPlate(m, n)
			flush(folder)
		end
	end
	for _, r in Plan.STATIONS do
		if inWing(r[1]) == wing then
			stationWare(folder, r, zM)
		end
	end
end

return Dining
