--!strict
-- LaserHeadroom: the one clearance rule every laser shape's beam obeys (brief 51 items 19, 26, 46 and 69). A beam is
-- the straight segment from its emitter's lens to its target. The shapes give a target; this module moves only its
-- height, so the beam keeps its plan line and its shape.
--
-- The rule:
--   - over the crowd: wherever the beam's plan line lies over the crowd's floor (the halo's ellipse in plan, the floor
--     the halo rings), it stays at or above the clearance plane (Anchors.ceiling: Clearance.OverFloor over the floor)
--     and, where the venue sets Clearance.Under (ECLIPSE), at or under Under over the floor (the overhead rig's
--     underside). A straight beam's height is linear along it, so the two ends of its stretch over the floor bound it;
--   - a stage emitter (a stage set's, low on the deck, aiming only upward: Kit's named exception) rises to the plane
--     before the crowd, so only the end of its stretch over the floor is held;
--   - past the target (item 79, Anchors.stands, the stadium's): a beam carries on to its first hit, so where the line
--     past a target inside the stands' inner radius crosses the floor, the line is held at or over the plane where it
--     reaches that radius (the bowl's first inner wall) as well: it ends on the wall's face at or over the plane or on
--     the terraces past it, never on the floor or under the plane over the crowd. A beam that can't is the dark case as
--     above. Without stands (ECLIPSE) the segment alone is held;
--   - over the stands (Anchors.stands, the stadium's): a target in the terraces' band stays OverFloor over the terrace,
--     taken as rising evenly from ZMin at the band's inner radius to ZMax at its outer;
--   - the ring rig (Anchors.ringGaps, the stadium's): a roof beam (sunburst, vortex: item 40) threads one gap window:
--     at every height from the rig's lowest (the lowest gap's zLowest) to its highest (the highest gap's zBuilt) its
--     plan point lies in that window's radial band and azimuths. Every other beam ends at or under the rig's lowest
--     underside. Without gaps (ECLIPSE) every beam keeps under Under as above.
--
-- API:
--   LaserHeadroom.bounds(anchors, clearance) -> Bounds
--   LaserHeadroom.over(bounds, from, tx, ty) -> (ta, tb, crosses)
--     the stretch [ta, tb] of the beam (0 the lens, 1 the target) over the crowd's floor; crosses false when none
--   LaserHeadroom.wall(bounds, from, tx, ty) -> number?
--     where the beam's plan line leaves the stands' inner radius, ahead of the lens (0 the lens, 1 the target; past 1
--     on the line beyond the target); nil without stands or when the line meets no wall ahead
--   LaserHeadroom.range(bounds, from, tx, ty, stage, roof) -> (low, high, ok)
--     the heights a target at (tx, ty) may take, the line past it included; ok false when none (a lens under the plane
--     over the crowd, or bounds that cross)
--   LaserHeadroom.fit(bounds, from, tx, ty, tz, stage, roof) -> (z, ok)
--     tz moved into range; ok as range's
--   LaserHeadroom.holds(bounds, from, tx, ty, tz, stage, roof) -> boolean
--     whether the beam keeps the rule, within HOLD_EPS; a roof beam must also thread a gap where gaps exist
--   LaserHeadroom.dips(bounds, from, tx, ty, tz, stage) -> boolean
--     whether the segment from the lens to (tx, ty, tz) dips under the clearance plane over the crowd's floor (by more than
--     HOLD_EPS): either end of its stretch over the floor under it, a stage emitter's only at the stretch's end. The
--     renderer's hit test reads it on a drawn beam, the lens to its end (brief 51 item 92)
--   LaserHeadroom.threads(bounds, from, tx, ty, tz) -> boolean
--     whether the beam passes the ring rig's heights inside one gap window; true without gaps or when the beam stays
--     under the rig
--   LaserHeadroom.roofTarget(bounds, from, azimuth, lift) -> (x, y, z, threaded)
--     a roof beam's end near the azimuth about the floor's centre: through the gap window there that the beam threads,
--     lift over the rig's highest, on the line from the lens through the window's middle (of the windows the beam
--     threads, the one nearest the azimuth); threaded false when none threads (the nearest window's middle at the
--     rig's lowest underside) or the venue has no gaps (the halo's point at the azimuth, at Under, else the plane)
--   LaserHeadroom.rigUnder(bounds) -> number?   the rig's lowest underside; nil without gaps
-- Pure: no Roblox API, no Kit. Allocation: bounds builds its record; the rest none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserHeadroom. Mirror of studio/club/client/Show/Laser/LaserHeadroom.luau.
-- Test: studio/club/tests/show/laser_headroom.luau.
local RigTypes = require("../../RigTypes")

type Point = RigTypes.Point
type Gap = RigTypes.Gap

export type Bounds = {
	cx: number,
	cy: number,
	rx: number,
	ry: number,
	low: number,
	high: number?,
	over: number,
	stands: RigTypes.Stands?,
	gaps: { Gap }?,
	rigLow: number?,
	rigHigh: number?,
}

local TURN = 2 * math.pi
-- studs: the slack holds allows for floating-point rounding in a fitted height
local HOLD_EPS = 1e-6
-- a stretch shorter than this share of the beam is a touch at its lens, not a crossing
local T_EPS = 1e-9
-- heights a threading check samples across the rig, ends included: a beam's plan point moves linearly with height and
-- a window's band is near straight across its width, so a few samples bound it
local THREAD_SAMPLES = 5

local LaserHeadroom = {}

function LaserHeadroom.bounds(anchors: RigTypes.Anchors, clearance: { OverFloor: number, Under: number? }): Bounds
	local floorZ = anchors.ceiling - clearance.OverFloor
	local rigLow, rigHigh = math.huge, -math.huge
	local gaps = anchors.ringGaps
	if gaps ~= nil then
		for _, g in gaps do
			rigLow, rigHigh = math.min(rigLow, g.zLowest), math.max(rigHigh, g.zBuilt)
		end
	end
	local hasGaps = gaps ~= nil and #gaps > 0
	return table.freeze({
		cx = anchors.halo.centre.x,
		cy = anchors.halo.centre.y,
		rx = anchors.halo.rx,
		ry = anchors.halo.ry,
		low = anchors.ceiling,
		high = if clearance.Under ~= nil then floorZ + clearance.Under else nil,
		over = clearance.OverFloor,
		stands = anchors.stands,
		gaps = if hasGaps then gaps else nil,
		rigLow = if hasGaps then rigLow else nil,
		rigHigh = if hasGaps then rigHigh else nil,
	})
end

function LaserHeadroom.rigUnder(b: Bounds): number?
	return b.rigLow
end

function LaserHeadroom.over(b: Bounds, from: Point, tx: number, ty: number): (number, number, boolean)
	local x0, y0 = (from.x - b.cx) / b.rx, (from.y - b.cy) / b.ry
	local dx, dy = (tx - from.x) / b.rx, (ty - from.y) / b.ry
	local a = dx * dx + dy * dy
	local c = x0 * x0 + y0 * y0 - 1
	if a <= 0 then
		return 0, 1, c <= 0
	end
	local half = x0 * dx + y0 * dy
	local disc = half * half - a * c
	if disc < 0 then
		return 0, 0, false
	end
	local root = math.sqrt(disc)
	local ta, tb = math.max(0, (-half - root) / a), math.min(1, (-half + root) / a)
	return ta, tb, ta <= tb
end

-- the terrace's height under a plan point, or nil off the stands' band
local function terrace(b: Bounds, x: number, y: number): number?
	local s = b.stands
	if s == nil then
		return nil
	end
	local r = math.sqrt((x - b.cx) ^ 2 + (y - b.cy) ^ 2)
	if r < s.innerR or r > s.outerR then
		return nil
	end
	return s.zMin + (r - s.innerR) / (s.outerR - s.innerR) * (s.zMax - s.zMin)
end

-- the low and high bounds the crowd's floor sets on a target's height, for a beam crossing it over [ta, tb]
local function floorRange(b: Bounds, oz: number, ta: number, tb: number, stage: boolean): (number, number, boolean)
	local low, high, ok = -math.huge, math.huge, true
	if tb <= T_EPS then
		-- the stretch is the lens itself
		ok = oz >= b.low or stage
	elseif oz >= b.low or stage then
		low = oz + (b.low - oz) / tb
	elseif ta > T_EPS then
		low = oz + (b.low - oz) / ta
	else
		ok = false
	end
	local under = b.high
	if under ~= nil and tb > T_EPS then
		if oz <= under then
			high = oz + (under - oz) / tb
		elseif ta > T_EPS then
			high = oz + (under - oz) / ta
		else
			ok = false
		end
	end
	return low, high, ok
end

function LaserHeadroom.wall(b: Bounds, from: Point, tx: number, ty: number): number?
	local s = b.stands
	if s == nil then
		return nil
	end
	local x0, y0 = from.x - b.cx, from.y - b.cy
	local dx, dy = tx - from.x, ty - from.y
	local a = dx * dx + dy * dy
	if a <= 0 then
		return nil
	end
	local half = x0 * dx + y0 * dy
	local disc = half * half - a * (x0 * x0 + y0 * y0 - s.innerR * s.innerR)
	if disc < 0 then
		return nil
	end
	local t = (-half + math.sqrt(disc)) / a
	return if t > T_EPS then t else nil
end

-- the low bound the line past the target sets (item 79): where it carries on across the floor to the stands' wall, it
-- meets the wall at or over the plane; nil when the line past the target doesn't cross the floor
local function onwardLow(b: Bounds, from: Point, tx: number, ty: number): number?
	local reach = LaserHeadroom.wall(b, from, tx, ty)
	if reach == nil or reach <= 1 then
		return nil
	end
	local _, _, onward = LaserHeadroom.over(b, from, from.x + reach * (tx - from.x), from.y + reach * (ty - from.y))
	if not onward then
		return nil
	end
	return from.z + (b.low - from.z) / reach
end

function LaserHeadroom.range(
	b: Bounds,
	from: Point,
	tx: number,
	ty: number,
	stage: boolean,
	roof: boolean
): (number, number, boolean)
	local low, high, ok = -math.huge, math.huge, true
	local ta, tb, crosses = LaserHeadroom.over(b, from, tx, ty)
	if crosses then
		low, high, ok = floorRange(b, from.z, ta, tb, stage)
	end
	local onward = onwardLow(b, from, tx, ty)
	if onward ~= nil then
		low = math.max(low, onward)
	end
	local ground = terrace(b, tx, ty)
	if ground ~= nil then
		low = math.max(low, ground + b.over)
	end
	local rigLow = b.rigLow
	if not roof and rigLow ~= nil then
		high = math.min(high, rigLow)
	end
	return low, high, ok and low <= high
end

function LaserHeadroom.fit(
	b: Bounds,
	from: Point,
	tx: number,
	ty: number,
	tz: number,
	stage: boolean,
	roof: boolean
): (number, boolean)
	local low, high, ok = LaserHeadroom.range(b, from, tx, ty, stage, roof)
	if not ok then
		return tz, false
	end
	return math.clamp(tz, low, high), true
end

function LaserHeadroom.dips(b: Bounds, from: Point, tx: number, ty: number, tz: number, stage: boolean): boolean
	local ta, tb, crosses = LaserHeadroom.over(b, from, tx, ty)
	if not crosses then
		return false
	end
	local floor = b.low - HOLD_EPS
	if from.z + tb * (tz - from.z) < floor then
		return true
	end
	return not stage and from.z + ta * (tz - from.z) < floor
end

-- whether a plan point lies in a gap window
local function inWindow(b: Bounds, g: Gap, x: number, y: number): boolean
	local dx, dy = x - b.cx, y - b.cy
	local r = math.sqrt(dx * dx + dy * dy)
	if r < g.innerR or r > g.outerR then
		return false
	end
	local a = math.atan2(dy, dx) % TURN
	local from = g.from % TURN
	return (a - from) % TURN <= g.to - g.from
end

-- the beam's plan point at a height (the beam not level)
local function atHeight(from: Point, tx: number, ty: number, tz: number, z: number): (number, number)
	local t = (z - from.z) / (tz - from.z)
	return from.x + t * (tx - from.x), from.y + t * (ty - from.y)
end

-- whether the beam crosses the rig's heights inside the one window g
local function threadsGap(b: Bounds, g: Gap, from: Point, tx: number, ty: number, tz: number): boolean
	local zLow, zHigh = b.rigLow :: number, b.rigHigh :: number
	local bottom, top = math.max(zLow, math.min(from.z, tz)), math.min(zHigh, math.max(from.z, tz))
	if math.abs(tz - from.z) <= HOLD_EPS then
		return inWindow(b, g, tx, ty) and inWindow(b, g, from.x, from.y)
	end
	for s = 0, THREAD_SAMPLES - 1 do
		local z = bottom + (top - bottom) * s / (THREAD_SAMPLES - 1)
		local x, y = atHeight(from, tx, ty, tz, z)
		if not inWindow(b, g, x, y) then
			return false
		end
	end
	return true
end

function LaserHeadroom.threads(b: Bounds, from: Point, tx: number, ty: number, tz: number): boolean
	local gaps, rigLow, rigHigh = b.gaps, b.rigLow, b.rigHigh
	if gaps == nil or rigLow == nil or rigHigh == nil then
		return true
	end
	if math.max(from.z, tz) <= rigLow or math.min(from.z, tz) >= rigHigh then
		return true
	end
	for _, g in gaps do
		if threadsGap(b, g, from, tx, ty, tz) then
			return true
		end
	end
	return false
end

function LaserHeadroom.holds(
	b: Bounds,
	from: Point,
	tx: number,
	ty: number,
	tz: number,
	stage: boolean,
	roof: boolean
): boolean
	local low, high, ok = LaserHeadroom.range(b, from, tx, ty, stage, roof)
	if not ok or tz < low - HOLD_EPS or tz > high + HOLD_EPS then
		return false
	end
	if roof then
		return LaserHeadroom.threads(b, from, tx, ty, tz)
	end
	return true
end

-- the gap window's angle nearest an azimuth, held inside the window, and how far it lies from the azimuth
local function windowAngle(g: Gap, azimuth: number): (number, number)
	local from = g.from % TURN
	local into = (azimuth - from) % TURN
	local width = g.to - g.from
	if into <= width then
		return from + into, 0
	end
	-- past the window's end: the nearer of its two edges
	local pastEnd, beforeStart = into - width, TURN - into
	return if pastEnd < beforeStart then from + width else from, math.min(pastEnd, beforeStart)
end

-- a roof beam's end through window g: the line from the lens through the window's middle at the rig's middle height,
-- carried on to the top; a lens at or over the middle height aims straight at the window's middle at the top
local function throughWindow(b: Bounds, g: Gap, from: Point, angle: number, top: number): (number, number)
	local mid = ((b.rigLow :: number) + (b.rigHigh :: number)) / 2
	local r = (g.innerR + g.outerR) / 2
	local wx, wy = b.cx + r * math.cos(angle), b.cy + r * math.sin(angle)
	if from.z >= mid then
		return wx, wy
	end
	local t = (top - from.z) / (mid - from.z)
	return from.x + t * (wx - from.x), from.y + t * (wy - from.y)
end

function LaserHeadroom.roofTarget(
	b: Bounds,
	from: Point,
	azimuth: number,
	lift: number
): (number, number, number, boolean)
	local gaps, rigLow, rigHigh = b.gaps, b.rigLow, b.rigHigh
	if gaps == nil or rigLow == nil or rigHigh == nil then
		local under = if b.high ~= nil then b.high else b.low
		return b.cx + b.rx * math.cos(azimuth), b.cy + b.ry * math.sin(azimuth), under, false
	end
	local top = rigHigh + lift
	local bestX, bestY, bestOff = 0, 0, math.huge
	local nearX, nearY, nearOff = b.cx, b.cy, math.huge
	for _, g in gaps do
		local angle, off = windowAngle(g, azimuth)
		local x, y = throughWindow(b, g, from, angle, top)
		if off < bestOff and threadsGap(b, g, from, x, y, top) then
			bestX, bestY, bestOff = x, y, off
		end
		if off < nearOff then
			local r = (g.innerR + g.outerR) / 2
			nearX, nearY, nearOff = b.cx + r * math.cos(angle), b.cy + r * math.sin(angle), off
		end
	end
	if bestOff < math.huge then
		return bestX, bestY, top, true
	end
	return nearX, nearY, rigLow, false
end

return table.freeze(LaserHeadroom)
