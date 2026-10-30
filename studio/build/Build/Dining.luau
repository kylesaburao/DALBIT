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

-- A sibling constructor module, required when first used, so the offline joints test
-- (studio/gates/tests/dining_joints_test.luau) loads this module without them.
local function sibling(name)
	return require(script.Parent[name])
end

local PROP = { decor = true, CastShadow = false }

-- The main floor's grill tables (item 7, the very rich tier), shared with the terrace's: the Korean modern chair's
-- finishes (Furniture.chair f), the detailed table's (Furniture.grillTable opts.detail) and the full spread
-- (Props.tableSetting opts: B1, B4, B6-B8, L2).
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
	well = F.DiningSteel,
	cabinet = F.DiningShadow,
	trim = F.DiningTrim,
}
Dining.SETTING = { spread = true }

-- The built-in benches (Fitout.loungeBanquette: A10-A12): oak frames and shelves, oatmeal cushions.
local BENCH =
	{ frame = F.DiningBench, seat = F.MainSeat, piping = F.DiningPiping, top = F.DiningBench, trim = F.DiningTrim }
-- The window ledges (Fitout.ledge), their counter stools (Furniture.stool, A15 with C8's backs) and the stools' options.
local LEDGE = { top = F.DiningWood, frame = F.DiningWood, trim = F.DiningTrim }
local STOOL = { seat = F.MainSeat, piping = F.DiningPiping, frame = F.DiningFrame, trim = F.DiningTrim }
local STOOL_OPTS = { back = true, swivel = true, joinery = F.DiningJoinery, wear = F.DiningWear }
-- The floor-seating platform (Fitout.platform), its sobans (Fitout.soban), cushions (Fitout.floorCushion) and
-- byeongpung (Fitout.byeongpung).
local PLATFORM = { kick = F.DiningShadow, riser = F.DiningBench, deck = F.DiningBench, nosing = F.DiningTrim }
local SOBAN =
	{ field = F.DiningWood, border = F.DiningWood, inlay = F.DiningTrim, well = F.DiningSteel, frame = F.DiningWood }
local CUSHION = { seat = F.MainSeat, piping = F.DiningPiping, tassel = F.DiningTrim }
local SCREEN = { frame = F.DiningWood, panel = F.DiningPanel }
-- The service stations' sideboard (Fitout.sideboard): walnut, a dark stone top.
local STATION = { body = F.DiningWood, top = F.DiningTop, trim = F.DiningTrim, pull = F.DiningTrim }

-- the plan yaw of a seat (or a part's front) facing toward a side, and the side across from each
local FACING = { N = 0, S = 180, W = 90, E = -90 }
local OPPOSITE = { S = "N", N = "S", W = "E", E = "W" }

-- Whether plan x lies in the east wing (east of the portal).
local function inWing(x)
	return x >= Plan.PORTAL_X1
end

-- Plan rect r stopped at the main facade mullions' inner faces (the plan runs the ledges and the north banquette to the
-- glass line; the mullions stand half their depth inside it).
local function insideMullions(r)
	local lo = Plan.GLASS_IN + D.MULLION_D / 2
	local hi = Plan.PLATE - lo
	return { math.max(r[1], lo), math.max(r[2], lo), math.min(r[3], hi), math.min(r[4], hi) }
end

-- Whether a piece's edge at c across plan `axis` ("x": an edge at plan x = c) stands on a glass line: a facade line
-- or the portal's glass, within the plan's setback off the glass (GLASS_FURNITURE_SET).
local function onGlass(axis, c)
	local lines = axis == "x" and { Plan.GLASS_IN, Plan.INT_X, Plan.PORTAL_X1, Plan.PLATE - Plan.GLASS_IN }
		or { Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN }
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
function Dining.places()
	local out = {}
	local function add(kind, list)
		local boosted = false
		for _, t in list do
			local p = { kind = kind, x = t[1], y = t[2], seats = t[3], rot = t[4] == 1 }
			if kind == "table" then
				p.sides = { bit32.band(t[5], Plan.SIDES_HIGH) ~= 0, bit32.band(t[5], Plan.SIDES_LOW) ~= 0 }
				if not boosted and p.seats == 6 and (p.sides[1] or p.sides[2]) then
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

-- How many main-floor grill places carry a number (the terrace's continue after them).
function Dining.placeCount()
	return #Dining.places()
end

-- Grill place p's geometry (Furniture.tableGeometry) on the floor zFloor.
local function geometry(p, zFloor)
	return sibling("Furniture").tableGeometry(p.x, p.y, zFloor, { rot = p.rot, seats = p.seats })
end

-- The plan rect of soban place p: a p.seats grill table's top.
local function sobanRect(p)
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
local function benches(places, wing)
	local out, seatedBy = {}, {}
	local tol = D.JOINT_TOL
	local function holder(p, s)
		local h = Instance.new("Model")
		h.Name = "BenchSeats"
		seatedBy[p] = seatedBy[p] or {}
		seatedBy[p][s] = h
		return h
	end
	for _, b in Plan.DINING_BENCHES do
		if inWing(b[1]) == wing then
			local job = { r = insideMullions(b), backH = D.DINING_BANQUETTE_BACK_H, spans = {}, holders = {} }
			local found = {}
			for _, p in places do
				if p.kind == "table" then
					local g = geometry(p, 0)
					local c, a = p.rot and p.x or p.y, p.rot and p.y or p.x
					local b0, b1 = p.rot and b[2] or b[1], p.rot and b[4] or b[3]
					for s, sign in { 1, -1 } do
						local near = sign > 0 and (p.rot and b[1] or b[2]) or (p.rot and b[3] or b[4])
						local edge = c + sign * (g.depth / 2 + Plan.BANQUETTE_GAP)
						if
							not p.sides[s]
							and math.abs(near - edge) <= tol
							and a - g.length / 2 >= b0 - tol
							and a + g.length / 2 <= b1 + tol
						then
							job.back = p.rot and (sign > 0 and "E" or "W") or (sign > 0 and "N" or "S")
							table.insert(found, { a - g.length / 2, a + g.length / 2, holder(p, s) })
						end
					end
				end
			end
			table.sort(found, function(u, v)
				return u[1] < v[1]
			end)
			for i, sp in found do
				job.spans[i] = { sp[1], sp[2] }
				job.holders[i] = sp[3]
			end
			if #found > 0 then
				table.insert(out, job)
			end
		end
	end
	for _, p in places do
		if p.kind == "booth" and inWing(p.x) == wing then
			local g = geometry(p, 0)
			local c, a = p.rot and p.x or p.y, p.rot and p.y or p.x
			local half = g.depth / 2 + Plan.BANQUETTE_GAP + Plan.BANQUETTE_DEPTH
			local a0, a1 = a - g.length / 2, a + g.length / 2
			for s, sign in { 1, -1 } do
				local c0 = sign > 0 and c + half - Plan.BANQUETTE_DEPTH or c - half
				local c1 = c0 + Plan.BANQUETTE_DEPTH
				table.insert(out, {
					r = p.rot and { c0, a0, c1, a1 } or { a0, c0, a1, c1 },
					back = p.rot and (sign > 0 and "E" or "W") or (sign > 0 and "N" or "S"),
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
-- (`seats`, seatedBy's), the detailed table (A7-A10), the detailed hood from the raft, the seating response; with
-- p.booster, a child booster (A2) on its first chair's seat cushion.
local function grillPlace(folder, p, zFloor, seats)
	local Furniture = sibling("Furniture")
	local kind = p.seats == 2 and "korean_arm" or "korean"
	local zTop = zFloor + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	local sides = {}
	local boosted = not p.booster
	for s = 1, 2 do
		local h = seats and seats[s]
		if h then
			sides[s] = function(m)
				h.Parent = m
			end
		elseif p.kind == "table" and p.sides[s] and not boosted then
			boosted = true
			local first = true
			sides[s] = function(m, label, x, y, yaw)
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
					Dining.CHAIR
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
			sides[s] = p.kind == "table" and p.sides[s]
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
	})
end

-- The floor-seating platform (G4, A16, A17) on zFloor: DINING_PLATFORM one riser high (structure, locked by
-- Fitout.platform), stepped with a nosing on every side off the glass; on it each of DINING_SOBANS as a soban of its
-- seats with its grill (Fitout.soban), a floor cushion facing it at each place, CHAIR_GAP off its long sides (the
-- plan's soban_seats), its detailed hood hung as over a table, from the soban's own floor (as b1's west room 2: the
-- same height over its top), and the seating response, all in one model; and a byeongpung across the cushion rows'
-- reach against each glass end of the platform's long axis and between each two sobans along it.
local function platform(folder, zFloor)
	local r = Plan.DINING_PLATFORM
	if #r == 0 then
		return
	end
	local Fitout, Furniture = sibling("Fitout"), sibling("Furniture")
	local open = {}
	for side, e in { W = { "x", r[1] }, E = { "x", r[3] }, S = { "y", r[2] }, N = { "y", r[4] } } do
		if not onGlass(e[1], e[2]) then
			open[side] = true
		end
	end
	local m, flush = Kit.chunk("Platform")
	local zP = Fitout.platform(m, r, zFloor, D.DINING_PLATFORM_RISE, PLATFORM, { open = open })
	flush(folder)
	local alongX = r[3] - r[1] >= r[4] - r[2]
	local c0, c1 = math.huge, -math.huge -- the cushion rows' reach across the platform
	local ends = {} -- each soban's span along the platform's long axis
	for _, s in Plan.DINING_SOBANS do
		local p = { x = s[1], y = s[2], seats = s[3], rot = s[4] == 1 }
		m, flush = Kit.chunk("Soban_" .. p.x .. "_" .. p.y)
		local g = Fitout.soban(m, sobanRect(p), zP, SOBAN, { grill = true, seats = p.seats })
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
		Furniture.seatResponse(m)
		flush(folder)
		local reach = g.depth / 2 + Plan.CHAIR_GAP + Plan.FLOOR_CUSHION
		local across, along = alongX and p.y or p.x, alongX and p.x or p.y
		local sx, sy = g.size(g.length, g.depth)
		local half = (alongX and sx or sy) / 2
		c0, c1 = math.min(c0, across - reach), math.max(c1, across + reach)
		table.insert(ends, { along - half, along + half })
	end
	table.sort(ends, function(u, v)
		return u[1] < v[1]
	end)
	local bd = Plan.BYEONGPUNG_D
	local function screen(a0, a1, back)
		local q = alongX and { a0, c0, a1, c1 } or { c0, a0, c1, a1 }
		local sm, sflush = Kit.chunk("Byeongpung_" .. q[1] .. "_" .. q[2])
		Fitout.byeongpung(sm, q, back, zP, SCREEN)
		sflush(folder)
	end
	local lo, hi = alongX and "W" or "S", alongX and "E" or "N"
	local r0, r1 = alongX and r[1] or r[2], alongX and r[3] or r[4]
	if not open[lo] then
		screen(r0, r0 + bd, lo)
	end
	for i = 1, #ends - 1 do
		local mid = (ends[i][2] + ends[i + 1][1]) / 2
		screen(mid - bd / 2, mid + bd / 2, hi)
	end
	if not open[hi] then
		screen(r1 - bd, r1, hi)
	end
end

-- Window bar ledge r (DINING_LEDGES: {x0, y0, x1, y1, the plan yaw its front faces}) on zFloor, with its counter stools
-- at `stools` (positions along it), one chunk: a walnut counter at COUNTER_Z (Fitout.ledge, on posts at the glass,
-- with its brass foot rail) from the mullions' inner face out LEDGE_D; counter stools (A15, C8: square, with backs,
-- swivels, A3 joinery and A6 sit-zones, the front stretcher brass) with their seats at BAR_SEAT_Z, COMMUNAL_STOOL_SET
-- off the plan's front, facing the glass. The runs are straight, each between two columns: no corner to join.
local function windowLedge(folder, r, stools, zFloor)
	local Fitout, Furniture = sibling("Fitout"), sibling("Furniture")
	local side = Fitout.facingSide(r[5])
	local q = insideMullions(r)
	local m, flush = Kit.chunk("WindowLedge_" .. r[1] .. "_" .. r[2])
	local set = Plan.COMMUNAL_STOOL_SET
	-- the line on the glass {x0, y0, x1, y1} and the stools' line across it
	local line = ({
		N = { q[1], q[2], q[3], q[2], r[4] + set },
		S = { q[1], q[4], q[3], q[4], r[2] - set },
		E = { q[1], q[2], q[1], q[4], r[3] + set },
		W = { q[3], q[2], q[3], q[4], r[1] - set },
	})[side]
	Fitout.ledge(m, line[1], line[2], line[3], line[4], r[5], zFloor, LEDGE, { posts = true })
	local alongX = side == "N" or side == "S"
	for i, a in stools do
		local x, y = alongX and a or line[5], alongX and line[5] or a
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
function Dining.gallery(r, back, zTop)
	local h = D.GALLERY_T / 2
	local ret = D.GALLERY_RETURN
	local pts
	if back == "N" or back == "S" then
		local yb = back == "N" and r[4] - h or r[2] + h
		local ye = back == "N" and r[4] - ret or r[2] + ret
		pts = { { r[1] + h, ye }, { r[1] + h, yb }, { r[3] - h, yb }, { r[3] - h, ye } }
	else
		local xb = back == "E" and r[3] - h or r[1] + h
		local xe = back == "E" and r[3] - ret or r[1] + ret
		pts = { { xe, r[2] + h }, { xb, r[2] + h }, { xb, r[4] - h }, { xe, r[4] - h } }
	end
	return { points = pts, section = { across = D.GALLERY_T, z0 = zTop, z1 = zTop + D.GALLERY_H } }
end

-- A walnut service station (item 8) over STATIONS rect r ({x0, y0, x1, y1, the plan yaw its front faces}) on zFloor:
-- a sideboard (Fitout.sideboard) with its top at STATION_H, STATION_DRAWERS drawers over STATION_DOORS doors with brass
-- pulls, on a kick, its back on the glass or the core; and its gallery rail (Dining.gallery, Kit.run) in walnut.
local function station(folder, r, zFloor)
	local Fitout = sibling("Fitout")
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
function Dining.zone(folder, wing)
	local zM = Plan.Z_MAIN
	local places = Dining.places()
	local jobs, seatedBy = benches(places, wing)
	local Fitout = sibling("Fitout")
	-- the benches first, unparented, so the tables take their Seats; parented after the tables
	local built = {}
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
function Dining.budVase(m, x, y, z)
	local Props = sibling("Props")
	local zn = Props.disc(m, "Vase", x, y, z, D.VASE_R, D.VASE_H, F.Vase)
	local zs = Props.disc(m, "VaseNeck", x, y, zn, D.VASE_NECK_R, D.VASE_NECK_H, F.Vase)
	local zb = Props.block(m, "Stem", x, y, zs, D.STEM_W, D.STEM_W, D.STEM_H, 0, F.DiningStem)
	return Props.disc(m, "Bloom", x, y, zb, D.BLOOM_R, D.BLOOM_H, F.DiningBloom)
end

-- The table-number digits (L2) on the number plate (Props.tableNumber's NumberPlate) in m: `n` on both its faces in
-- the house's sign type (SIGN_FONT, as the wordmark), dark stone on the brass. No parts.
function Dining.numberPlate(m, n)
	local plate = m:FindFirstChild("NumberPlate", true)
	if not plate then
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

-- The setting of a 2-top with geometry g (B1, B4-B8, B10, L2): at each place the full spread's place (as
-- Props.spreadSetting's: the plate PLATE_EDGE in from the long edge, the chopsticks on a rest and the spoon on the
-- diner's right, the rice bowl on the left, the water cup past the spoon; repeated here, as Props takes additions only);
-- in the corner past each diner's rice bowl, on the plate line: the bud vase with the soju bottle beside it (the high
-- side's diner), the table number with the call button beside it (the low side's); one banchan on the axis at each end,
-- centred between the grill's rim and the top's end.
local function pairSetting(m, g)
	local Props = sibling("Props")
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local z = g.zTop
	local function at(a, c)
		return cx + ux * a + uy * c, cy + uy * a + ux * c
	end
	local function yawOf(dx, dy)
		return math.deg(math.atan2(dy, dx))
	end
	local alongYaw = ux ~= 0 and 0 or 90
	local acrossYaw = ux ~= 0 and 90 or 0
	local across = g.depth / 2 - D.PLATE_EDGE - D.PLATE_R
	local flip = uy * uy - ux * ux
	local beside = D.PLATE_R + D.CHOPSTICK_GAP + D.CHOPSTICK_W / 2
	local spoonAt = beside + D.CHOPSTICK_W / 2 + D.CHOPSTICK_GAP + D.SPOON_BOWL_R
	local cupAt = spoonAt + D.SPOON_BOWL_R + D.CHOPSTICK_GAP + D.CUP_R
	local bowlAt = D.PLATE_R + D.CHOPSTICK_GAP + D.RICE_BOWL_R
	-- the corner past the rice bowl, half way to the top's end
	local corner = (bowlAt + D.RICE_BOWL_R + g.length / 2) / 2
	for _, p in g.places do
		local r = p.sign * flip -- the diner's right hand, along the axis
		local c = p.sign * across
		local x, y = at(p.a, c)
		Props.plate(m, x, y, z)
		x, y = at(p.a + r * beside, c - p.sign * (D.CHOPSTICK_L / 2 - D.REST_W))
		local zr = Props.chopstickRest(m, x, y, z, alongYaw)
		x, y = at(p.a + r * beside, c)
		Props.chopsticks(m, x, y, zr, acrossYaw)
		x, y = at(p.a + r * spoonAt, c)
		Props.spoon(m, x, y, z, yawOf(-p.sign * uy, -p.sign * ux))
		x, y = at(p.a - r * bowlAt, c)
		Props.riceBowl(m, x, y, z)
		x, y = at(p.a + r * cupAt, c)
		Props.waterCup(m, x, y, z)
		local a = p.a - r * corner
		x, y = at(a, c)
		if p.sign > 0 then
			Dining.budVase(m, x, y, z)
			x, y = at(a, c - p.sign * (D.VASE_R + D.SETTING_GAP + D.BOTTLE_R))
			Props.bottle(m, x, y, z, P.SojuGlass)
		else
			Props.tableNumber(m, x, y, z, alongYaw)
			x, y = at(a, c - p.sign * (D.NUMBER_BASE_R + D.SETTING_GAP + D.CALL_R))
			Props.callButton(m, x, y, z)
		end
	end
	-- a banchan at each end on the axis, between the grill's rim and the top's end
	local ab = (g.grillR + g.length / 2) / 2
	assert(
		D.BANCHAN_R <= (g.length / 2 - g.grillR) / 2,
		"Dining: a 2-top's banchan would overhang its grill or its end"
	)
	local foods = Kit.Finish.Banchan
	for i, s in { -1, 1 } do
		local x, y = at(s * ab, 0)
		local zd = Props.disc(m, "Banchan", x, y, z, D.BANCHAN_R, D.BANCHAN_H / 2, P.Ceramic)
		Props.disc(m, "BanchanFood", x, y, zd, D.BANCHAN_R - D.FOOT_INSET, D.BANCHAN_H / 2, foods[(i - 1) % #foods + 1])
	end
	return m
end

-- A water pitcher on z at plan (x, y), its spout along plan yaw `yaw`: a stainless body, its handle on the far side,
-- the spout at the rim.
function Dining.pitcher(m, x, y, z, yaw)
	local Props = sibling("Props")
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
function Dining.pos(m, x, y, z, yaw)
	local Props = sibling("Props")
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
local function stationWare(folder, r, zFloor)
	local Props, Fitout = sibling("Props"), sibling("Fitout")
	local side = Fitout.facingSide(r[5])
	local back = OPPOSITE[side]
	local alongX = back == "N" or back == "S"
	local zTop = zFloor + D.STATION_H
	local bc = ({ S = r[2], N = r[4], W = r[1], E = r[3] })[back] -- the back face
	local out = (back == "S" or back == "W") and 1 or -1
	local function at(a, o)
		local c = bc + out * o
		if alongX then
			return a, c
		end
		return c, a
	end
	local a0 = (alongX and r[1] or r[2]) + D.GALLERY_T
	local a1 = (alongX and r[3] or r[4]) - D.GALLERY_T
	local cells = Props.spread(a0, a1, D.STATION_ITEMS)
	local w = (a1 - a0) / D.STATION_ITEMS
	local mid = D.GALLERY_T + D.PLATE_R + D.SETTING_GAP
	local front = Plan.STATION_D - D.PLATE_EDGE - D.CUP_R
	local alongYaw = alongX and 0 or 90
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

-- One dining zone's props (wing as Dining.zone): on every grill place its setting (the full spread, Dining.SETTING; a
-- 2-top's pairSetting; a soban's on its platform) with its table number's digits, and each service station's
-- tableware.
function Dining.props(folder, wing)
	local Props, Fitout = sibling("Props"), sibling("Fitout")
	local zM = Plan.Z_MAIN
	for n, p in Dining.places() do
		if inWing(p.x) == wing then
			local m, flush = Kit.chunk("TableSetting_" .. p.x .. "_" .. p.y)
			local g = p.kind == "soban" and Fitout.sobanGeometry(sobanRect(p), zM + D.DINING_PLATFORM_RISE, p.seats)
				or geometry(p, zM)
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
