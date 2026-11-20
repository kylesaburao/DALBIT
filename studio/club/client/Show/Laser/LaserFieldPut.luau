--!strict
-- LaserFieldPut: every beam a shape writes, its contract LaserField's header (put, putPair, fits, dark, Reason, and the
-- window and mirror geometry they hold a target by: wrap, held, ahead, fanAim, reaches, mirrorPoint, mirrorBeam). put
-- and putPair hold a target to LaserHeadroom's rule and its laser's window and light it only in front of its laser.
-- LaserField re-exports each one, so callers name them LaserField.x.
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none beyond the layout a caller holds.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserFieldPut. Mirror of
-- studio/club/client/Show/Laser/LaserFieldPut.luau. Test: studio/club/tests/show/laser_headroom.luau.
local LaserFieldTiming = require("./LaserFieldTiming")
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserHeadroom = require("./LaserHeadroom")
local RigTypes = require("../../RigTypes")

type Point = RigTypes.Point
type Beam = LaserFieldTypes.Beam
type Layout = LaserFieldTypes.Layout
type Window = LaserFieldTypes.Window

local TURN = 2 * math.pi

local LaserFieldPut = {}

-- the reasons put and putPair warn with when a beam is left dark
LaserFieldPut.Reason = table.freeze({
	Dark = "a beam's target can't keep both the clearance and its laser's window; it is left dark",
	PairDark = "a mirrored pair's targets can't both keep the clearance and their lasers' windows; they are left dark",
})

-- the heights a window's Low and High give at the plan point (x, y), seen from the lens at from
local function windowHeights(w: Window, from: Point, x: number, y: number): (number, number)
	local run = math.sqrt((x - from.x) ^ 2 + (y - from.y) ^ 2)
	return from.z + math.tan(w.low) * run, from.z + math.tan(w.high) * run
end

local function write(b: Beam, x: number, y: number, z: number, lit: boolean, hit: boolean)
	b.x, b.y, b.z, b.lit, b.hit, b.level = x, y, z, lit, hit, nil
end

function LaserFieldPut.ahead(layout: Layout, i: number, x: number, y: number): boolean
	local p = layout.emitters[i].position
	return (x - p.x) * layout.facingX[i] + (y - p.y) * layout.facingY[i] >= 0
end

function LaserFieldPut.fanAim(layout: Layout, i: number, meet: Point): (number, number, number)
	local _, pitch, reach = LaserFieldTiming.toward(layout.emitters[i].position, meet.x, meet.y, meet.z)
	return layout.facing[i], pitch, reach
end

function LaserFieldPut.reaches(layout: Layout, i: number, x: number, y: number, z: number): boolean
	local e = layout.emitters[i]
	if not LaserHeadroom.holds(layout.bounds, e.position, x, y, z, e.stage, false) then
		return false
	end
	local w = layout.windows[i]
	if w == nil then
		return true
	end
	-- the window's hold (target) leaves a point inside its pan and between its Low and High where it is
	local hx, hy = LaserFieldPut.held(w, e.position, x, y)
	if hx ~= x or hy ~= y then
		return false
	end
	local wLow, wHigh = windowHeights(w, e.position, x, y)
	return z >= wLow and z <= wHigh
end

function LaserFieldPut.wrap(a: number): number
	local w = a % TURN
	return if w > math.pi then w - TURN else w
end

function LaserFieldPut.held(window: Window, from: Point, x: number, y: number): (number, number)
	local dx, dy = x - from.x, y - from.y
	local offset = LaserFieldPut.wrap(math.atan2(dy, dx) - window.centre)
	local inside = math.clamp(offset, -window.pan, window.pan)
	if inside == offset then
		return x, y
	end
	local run, yaw = math.sqrt(dx * dx + dy * dy), window.centre + inside
	return from.x + run * math.cos(yaw), from.y + run * math.sin(yaw)
end

-- the heights emitter i's beam to the plan point (x, y) may end at: LaserHeadroom's range met with the heights its
-- window's Low and High give there (wLow, wHigh, also returned); ok false when none
local function heights(
	layout: Layout,
	i: number,
	x: number,
	y: number,
	roof: boolean
): (number, number, boolean, number, number)
	local e = layout.emitters[i]
	local low, high, ok = LaserHeadroom.range(layout.bounds, e.position, x, y, e.stage, roof)
	local w = layout.windows[i]
	local wLow, wHigh = -math.huge, math.huge
	if w ~= nil then
		wLow, wHigh = windowHeights(w, e.position, x, y)
		low, high = math.max(low, wLow), math.min(high, wHigh)
	end
	return low, high, ok and low <= high, wLow, wHigh
end

-- the slide of a held beam along its window's edge at the frame's hold step (brief 55 item 31): the hold step's shift
-- (layout.shift, LaserField.holdShift) times the fan's beam gap, radians; sign -1 turns it the mirror's way
local function slideAngle(layout: Layout, sign: number): number
	local t = layout.tuning
	return sign * layout.shift * math.rad(t.Fan.Spread) / math.max(t.FanBeams - 1, 1)
end

-- a non-roof target no height holds (brief 55 item 31, the rule's "non-roof beams end at or under the rig"): moved
-- along its plan line to the run where its window's edge meets the ring rig's lowest underside, pulled in where the
-- Low rises over it before the target, pushed out where the High stays under it past the target, with that edge's
-- height taken as the underside itself, so the beam ends on the ring steel (item 8); as given (no move) otherwise
local function toRig(layout: Layout, i: number, x: number, y: number): (number, number, number, number, boolean)
	local e, w, rigLow = layout.emitters[i], layout.windows[i], layout.bounds.rigLow
	local p = e.position
	local run = math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2)
	if w ~= nil and rigLow ~= nil and p.z < rigLow and run > 0 then
		local tanLow, tanHigh = math.tan(w.low), math.tan(w.high)
		local edge = if tanLow > 0 and p.z + tanLow * run > rigLow then tanLow else nil
		if edge == nil and tanHigh > 0 and p.z + tanHigh * run < rigLow then
			edge = tanHigh
		end
		if edge ~= nil then
			local share = (rigLow - p.z) / edge / run
			local px, py = p.x + (x - p.x) * share, p.y + (y - p.y) * share
			local low, high, ok = LaserHeadroom.range(layout.bounds, p, px, py, e.stage, false)
			local wLow = if edge == tanLow then rigLow else p.z + tanLow * run * share
			local wHigh = if edge == tanHigh then rigLow else p.z + tanHigh * run * share
			low, high = math.max(low, wLow), math.min(high, wHigh)
			return px, py, low, high, ok and low <= high
		end
	end
	local low, high, ok = heights(layout, i, x, y, false)
	return x, y, low, high, ok
end

-- emitter i's target held to its window's nearest edge (brief 55 items 30 and 31): its plan point into the pan
-- (held); a target held by the window (past the pan, Low or High, or no height holding it) turned along the Low or
-- High edge by the slide, and one held past the pan raised along that edge (rise: the height may slide), so a held
-- beam steps at each hold; a non-roof target no height holds moved to the rig (toRig); returns the plan point, its
-- height (z, slid) and the heights it may take
local function target(
	layout: Layout,
	i: number,
	x: number,
	y: number,
	z: number,
	roof: boolean,
	sign: number,
	rise: boolean
): (number, number, number, number, number, boolean)
	local w = layout.windows[i]
	if w == nil then
		local low, high, ok = heights(layout, i, x, y, roof)
		return x, y, z, low, high, ok
	end
	local p = layout.emitters[i].position
	local hx, hy = LaserFieldPut.held(w, p, x, y)
	local panHeld = hx ~= x or hy ~= y
	local low, high, ok, wLow, wHigh = heights(layout, i, hx, hy, roof)
	-- a roof beam threads a gap window (LaserHeadroom.threads), which a slide could leave, so it doesn't slide
	local slide = if roof then 0 else slideAngle(layout, sign)
	if slide ~= 0 and (panHeld or not ok or z < wLow or z > wHigh) then
		local yaw = math.atan2(hy - p.y, hx - p.x) + slide
		local run = math.sqrt((hx - p.x) ^ 2 + (hy - p.y) ^ 2)
		local sx, sy = LaserFieldPut.held(w, p, p.x + run * math.cos(yaw), p.y + run * math.sin(yaw))
		local sLow, sHigh, sOk = heights(layout, i, sx, sy, roof)
		-- the slide never darkens a beam the edge alone holds lit
		if sOk or not ok then
			hx, hy, low, high, ok = sx, sy, sLow, sHigh, sOk
		end
	end
	local run = math.sqrt((hx - p.x) ^ 2 + (hy - p.y) ^ 2)
	if slide ~= 0 and rise and panHeld and run > 0 then
		z = p.z + run * math.tan(math.atan2(z - p.z, run) + slide)
	end
	if not ok and not roof then
		hx, hy, low, high, ok = toRig(layout, i, hx, hy)
	end
	return hx, hy, z, low, high, ok
end

-- whether a target no height holds is only too near its lens: where its plan line reaches the stands' wall a height
-- holds, so the line is one the laser may fire along and only the target sits short of where the clearance lets a beam
-- on it end (the line past a target at the lens's foot dives onto the crowd). Such a beam is dark by the shape's own
-- geometry, a point of its figure at the laser itself, and no fault; false without stands, where no line runs past
local function near(layout: Layout, i: number, x: number, y: number, roof: boolean): boolean
	local p = layout.emitters[i].position
	local t = LaserHeadroom.wall(layout.bounds, p, x, y)
	if t == nil or t <= 1 then
		return false
	end
	local _, _, ok = heights(layout, i, p.x + (x - p.x) * t, p.y + (y - p.y) * t, roof)
	return ok
end

function LaserFieldPut.fits(layout: Layout, i: number, x: number, y: number, z: number, roof: boolean): boolean
	local _, _, _, _, _, ok = target(layout, i, x, y, z, roof, 1, true)
	return ok
end

function LaserFieldPut.put(
	layout: Layout,
	i: number,
	k: number,
	x: number,
	y: number,
	z: number,
	lit: boolean,
	hit: boolean,
	roof: boolean
)
	local e = layout.emitters[i]
	local b = layout.beams[i][k]
	if b == nil then
		return
	end
	local hx, hy, slid, low, high, ok = target(layout, i, x, y, z, roof, 1, true)
	if not ok and not near(layout, i, hx, hy, roof) then
		layout.warn(LaserFieldPut.Reason.Dark, e.id)
	end
	local fitted = if ok then math.clamp(slid, low, high) else z
	local front = LaserFieldPut.ahead(layout, i, x, y)
	write(b, hx, hy, fitted, lit and ok and front and layout.live[i], hit and ok and front)
end

function LaserFieldPut.mirrorPoint(layout: Layout, x: number, y: number, z: number): (number, number, number)
	local c = layout.anchors.floorCentre
	local dx, dy = x - c.x, y - c.y
	if not layout.across then
		return c.x - dx, c.y - dy, z
	end
	local along = dx * layout.axisX + dy * layout.axisY
	return c.x + 2 * along * layout.axisX - dx, c.y + 2 * along * layout.axisY - dy, z
end

function LaserFieldPut.mirrorBeam(layout: Layout, k: number, n: number): number
	return if layout.across then n + 1 - k else k
end

function LaserFieldPut.putPair(
	layout: Layout,
	i: number,
	k: number,
	x: number,
	y: number,
	z: number,
	lit: boolean,
	hit: boolean
)
	local j = layout.partner[i]
	if j == nil or not layout.member[j] then
		LaserFieldPut.put(layout, i, k, x, y, z, lit, hit, false)
		return
	end
	local e = layout.emitters[i]
	local mx, my = LaserFieldPut.mirrorPoint(layout, x, y, z)
	-- a reflection (Across) turns the partner's slide the other way, a half turn (Round) keeps it; the pair shares one
	-- height, so the partner raises it only when the primary's didn't
	local hx1, hy1, z1, low1, high1, ok1 = target(layout, i, x, y, z, false, 1, true)
	local hx2, hy2, z2, low2, high2, ok2 =
		target(layout, j, mx, my, z1, false, if layout.across then -1 else 1, z1 == z)
	local low, high = math.max(low1, low2), math.min(high1, high2)
	local ok = ok1 and ok2 and low <= high
	-- a pair one of whose targets is only too near its lens is dark by the shape's geometry (near)
	local stub = (not ok1 and near(layout, i, hx1, hy1, false)) or (not ok2 and near(layout, j, hx2, hy2, false))
	if not ok and not stub then
		layout.warn(LaserFieldPut.Reason.PairDark, e.id)
	end
	local fitted = if ok then math.clamp(z2, low, high) else z
	ok = ok and LaserFieldPut.ahead(layout, i, x, y) and LaserFieldPut.ahead(layout, j, mx, my)
	local mine, theirs = layout.beams[i][k], layout.beams[j][LaserFieldPut.mirrorBeam(layout, k, e.beams)]
	if mine ~= nil then
		write(mine, hx1, hy1, fitted, lit and ok, hit and ok)
	end
	if theirs ~= nil then
		write(theirs, hx2, hy2, fitted, lit and ok, hit and ok)
	end
end

function LaserFieldPut.dark(layout: Layout, i: number, k: number)
	local b = layout.beams[i][k]
	if b ~= nil then
		b.lit, b.hit, b.level = false, false, nil
	end
	local j = layout.partner[i]
	if j ~= nil and layout.member[j] then
		local other = layout.beams[j][LaserFieldPut.mirrorBeam(layout, k, #layout.beams[i])]
		if other ~= nil then
			other.lit, other.hit, other.level = false, false, nil
		end
	end
end

return table.freeze(LaserFieldPut)
