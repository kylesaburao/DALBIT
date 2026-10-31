-- The lower bars' and the tablet places' pure rules (phase 6b2, decisions 19, 24, 34, 73; Kit.Bars): where on the top
-- in front of a seat a delivered tray's pieces stand (builder2's FoodRules.layPieces says what it lays), and the
-- champagne tower's coupes. Plain Luau on plan numbers (x east, y north, z up, Kit.world's), no game access, so the
-- offline tests drive it (studio/services/ServerScriptService/DalbitBars/tests).
--
--   BarRules.trayOf(tray, towerItem) -> tray', towers
--       a delivered tray (FoodBus.Delivered's: items { [class] = n }, payload? { basket }) without the champagne tower
--       (towerItem, Kit.Bars.Tower.Item), which Tower lays apart: tray' is the tray for FoodRules.layPieces (a copy
--       whose basket leaves the tower out; the tray itself when it has none), towers how many the basket brought. An
--       NPC party's tray (no basket) brings none
--   BarRules.spots(seat, radii, cast, taken, L) -> { { x, y, z, yaw } | false }
--       a place per item (footprint radius radii[i]) on the top in front of a diner at `seat` { x, y, z (its top), lx,
--       ly (the way the sitter faces, a unit plan vector) }; cast(x, y) -> the z of the first surface straight down
--       from seat.z + L.Over at (x, y), or nil. The top along a way from the seat: every L.Step out to L.Reach, over the
--       first thing above the seat's top, its highest surface and the run along the way it covers. The way: the facing where it has a
--       top (a counter, a table squarely ahead); else, of the ways turned from it by L.FanStep, then twice that, ... up
--       to L.Fan either side (the sitter's left first), the one whose first place (as below) for the widest item is
--       nearest the seat with that item wholly on the top (a booth's corner seat, a banquette's seat between two
--       tables: its own table, not a rail's cap or a table's edge band), the first on a tie. Each place: along the way
--       past the top's near edge by the item's width (2 r), at most at the run's middle; the first of L.Slots places
--       side by side across the way (0, +w, -w, +2w, ..., w the item's width) that is on the same top and clear of
--       everything in `taken` ({ x, y, r }, which grows with each place given); false where none is (every item false
--       with no top in front: the pieces builder2's SeatServe.lay places). yaw: the way's (Kit.yaw's degrees; the
--       facing's FACE_* yaw when the way is the facing)
--   BarRules.yawOf(lx, ly) -> degrees: the plan yaw (0 north, 90 west) of a facing
--   BarRules.tower(C, Tiers, Gap) -> { coupes = { { x, y, z } }, trayR, height }
--       the tower's coupes from the top down (so a pour takes the top ones first), relative to the tray's top at its
--       centre: square tiers Tiers, Tiers - 1, ... 1 coupes a side, each a coupe's height over the one below (its foot
--       on the rims), its coupes 2 BowlR + Gap apart and over the gaps below; trayR reaches the foot tier's corner
--       coupes' rims; C: Kit.Bars.Coupe
local BarRules = {}

function BarRules.trayOf(tray, towerItem: string)
	local payload = tray.payload
	local basket = type(payload) == "table" and payload.basket
	local towers = if type(basket) == "table" then basket[towerItem] or 0 else 0
	if towers == 0 then
		return tray, 0
	end
	local rest = table.clone(basket)
	rest[towerItem] = nil
	local out = table.clone(tray)
	out.payload = table.clone(payload)
	out.payload.basket = rest
	return out, towers
end

function BarRules.yawOf(lx: number, ly: number): number
	return math.deg(math.atan2(-lx, ly))
end

local EPS = 1e-3 -- two casts this close in z hit the same top

-- the top along the plan way (dx, dy) from the seat (spots', the header): its z and the run d0..d1 along it, or nil
local function topAlong(seat, dx: number, dy: number, cast, L): (number?, number?, number?)
	local best, d0, d1
	local n = math.floor(L.Reach / L.Step + EPS)
	for k = 1, n do
		local d = k * L.Step
		local z = cast(seat.x + dx * d, seat.y + dy * d)
		if z and z > seat.z + EPS then
			if best == nil or z > best + EPS then
				best, d0, d1 = z, d, d
			elseif math.abs(z - best) <= EPS and d1 and math.abs(d - (d1 + L.Step)) <= EPS then
				d1 = d
			end
		elseif best then
			break -- past the first thing above the seat: what stands beyond (a chair across the table) is no top
		end
	end
	return best, d0, d1
end

-- whether an item of radius r, d along the plan way (dx, dy) from the seat, stands wholly on the top at z: its centre
-- and its footprint's four ends along and across the way
local function fits(seat, dx: number, dy: number, d: number, r: number, z: number, cast): boolean
	local x, y = seat.x + dx * d, seat.y + dy * d
	for _, o in { { 0, 0 }, { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
		local zz = cast(x + dx * o[1] + dy * o[2], y + dy * o[1] - dx * o[2])
		if zz == nil or math.abs(zz - z) > EPS then
			return false
		end
	end
	return true
end

-- the way to the top in front of the seat (spots', the header) for items up to radius r: its plan direction, the top's
-- z and its run d0..d1 along it, or nil
local function wayOf(seat, r: number, cast, L): (number?, number?, number?, number?, number?)
	local z, d0, d1 = topAlong(seat, seat.lx, seat.ly, cast, L)
	if z then
		return seat.lx, seat.ly, z, d0, d1
	end
	local best, bestD
	for k = 1, math.floor(L.Fan / L.FanStep + EPS) do
		for _, side in { 1, -1 } do
			-- turned counter-clockwise (toward the sitter's left) for side 1
			local a = math.rad(side * k * L.FanStep)
			local c, s = math.cos(a), math.sin(a)
			local dx, dy = seat.lx * c - seat.ly * s, seat.lx * s + seat.ly * c
			local tz, t0, t1 = topAlong(seat, dx, dy, cast, L)
			if tz then
				local d = math.min(t0 + 2 * r, (t0 + t1) / 2)
				if (bestD == nil or d < bestD - EPS) and fits(seat, dx, dy, d, r, tz, cast) then
					best, bestD = { dx = dx, dy = dy, z = tz, d0 = t0, d1 = t1 }, d
				end
			end
		end
	end
	if not best then
		return nil
	end
	return best.dx, best.dy, best.z, best.d0, best.d1
end

function BarRules.spots(seat, radii: { number }, cast, taken, L)
	local out = {}
	for i in radii do
		out[i] = false
	end
	local widest = 0
	for _, r in radii do
		widest = math.max(widest, r)
	end
	local dx, dy, z, d0, d1 = wayOf(seat, widest, cast, L)
	if not dx then
		return out
	end
	local yaw = BarRules.yawOf(dx, dy)
	local rx, ry = dy, -dx -- the way's right
	for i, r in radii do
		local d = math.min(d0 + 2 * r, (d0 + d1) / 2)
		local bx, by = seat.x + dx * d, seat.y + dy * d
		for k = 0, L.Slots - 1 do
			-- 0, +1, -1, +2, -2, ... widths along the top
			local m = math.ceil(k / 2) * (if k % 2 == 1 then 1 else -1)
			local x, y = bx + rx * m * 2 * r, by + ry * m * 2 * r
			local zz = cast(x, y)
			local clear = zz ~= nil and math.abs(zz - z) <= EPS
			for _, t in taken do
				if clear and (t.x - x) ^ 2 + (t.y - y) ^ 2 < (t.r + r) ^ 2 then
					clear = false
				end
			end
			if clear then
				out[i] = { x = x, y = y, z = z, yaw = yaw }
				table.insert(taken, { x = x, y = y, r = r })
				break
			end
		end
	end
	return out
end

function BarRules.tower(C, tiers: number, gap: number)
	local pitch = 2 * C.BowlR + gap
	local h = C.FootH + C.StemH + C.BowlH
	local coupes = {}
	for k = tiers - 1, 0, -1 do
		local n = tiers - k
		for i = 1, n do
			for j = 1, n do
				table.insert(coupes, { x = (i - (n + 1) / 2) * pitch, y = (j - (n + 1) / 2) * pitch, z = k * h })
			end
		end
	end
	local corner = (tiers - 1) * pitch / 2 * math.sqrt(2)
	return { coupes = coupes, trayR = corner + C.BowlR, height = tiers * h, pitch = pitch }
end

return BarRules
