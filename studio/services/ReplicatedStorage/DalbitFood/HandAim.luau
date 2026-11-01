--!strict
-- HandAim: where the hand is, frame by frame (phase 6b3-A, sub-task A1; brief 22 item 43's hand round). Pure Luau with no
-- Roblox API: every value is passed in, in the table's frame (the surface's own axes, studs, y up from the table top),
-- so the offline tests drive it. HandClient converts the mouse ray into that frame and back.
--   The target is where the mouse ray meets the table top, clamped into the table's area: off the table the hand waits
-- at the edge, holding what it has. Its height is HoverLift over what is under it (the probe's top, at most MaxLift),
-- less a dip of DipDepth over DipTime to pick or place. Over UI the hand freezes where it was. The hand closes on its
-- target with a frame-rate-free ease (EaseLeft of the gap left after EaseTime), and leans 0..1 for far reaches
-- (LeanStart to LeanFull from the shoulder). step writes into the State it is given: nothing is made per frame.
--
--   HandAim.new() -> State
--   HandAim.planeHit(ox, oy, oz, dx, dy, dz) -> hit, x, z     the ray's point on the table top (y = 0), ahead only
--   HandAim.area(own, spots, margin, reach) -> Rect           the table's area: its own extent (own: its width x and
--                                                             depth z, centred on the frame) EdgeMargin wider; else its
--                                                             spots' union, EdgeMargin wider; else (a table with
--                                                             neither: a tablet place's seat) the arm's reach round the
--                                                             frame's origin
--   HandAim.clamp(rect, x, z) -> x, z, inside                 the point clamped into the table's area
--   HandAim.clip(rect, bound) -> Rect?                        rect cut to bound (a long counter's top to the reach round
--                                                             the seat); nil when they don't meet
--   HandAim.onTop(top, x, z) -> boolean                       the point lies on the table top (Top: the area a tool's
--                                                             click counts as the table and the top's glow covers: its
--                                                             rect, and a round top's circle too); false with no top
--   HandAim.alpha(dt, t) -> number                            the share of the gap one step of dt closes
--   HandAim.dipOffset(left, t) -> number                      the dip's depth with `left` seconds of it to go
--   HandAim.hoverY(under, dipLeft, t) -> number               the hand's height over what is under it
--   HandAim.leanOf(reach, t) -> number                        0..1: the lean for a reach (studs, flat, from the shoulder)
--   HandAim.dip(state, t)                                     a dip starts (a pick or place)
--   HandAim.jump(state, x, y, z)                              the hand is there at once (a phone tap)
--   HandAim.step(state, input, rect, dt, t)                   one frame
-- t is Kit.Food.Hand (EaseTime, EaseLeft, HoverLift, MaxLift, DipDepth, DipTime, LeanStart, LeanFull).
-- ModuleScript at ReplicatedStorage.DalbitFood.HandAim. Mirror of studio/services/ReplicatedStorage/DalbitFood/HandAim.luau.

local Spots = require("./Spots")

local HandAim = {}

-- The table's area in its frame: centre (cx, cz) and half extents (hx, hz).
export type Rect = { cx: number, cz: number, hx: number, hz: number }

export type Tuning = {
	EaseTime: number,
	EaseLeft: number,
	HoverLift: number,
	MaxLift: number,
	DipDepth: number,
	DipTime: number,
	LeanStart: number,
	LeanFull: number,
}

-- One frame's facts: whether the mouse ray met the table top (hit) and where (x, z); whether the pointer is over UI;
-- the top of what is under the hand (under, over the table top); the shoulder (sx, sz) the reach is measured from.
export type Input = {
	hit: boolean,
	x: number,
	z: number,
	overUi: boolean,
	under: number,
	sx: number,
	sz: number,
}

-- The hand: where it is (x, y, z), where it is going (tx, ty, tz), its lean, whether its target is over the table
-- (onTable: false while it waits at the edge), whether it is frozen (over UI), whether it has a place yet (placed), and
-- the dip's seconds to go.
export type State = {
	x: number,
	y: number,
	z: number,
	tx: number,
	ty: number,
	tz: number,
	lean: number,
	onTable: boolean,
	frozen: boolean,
	placed: boolean,
	dipLeft: number,
}

function HandAim.new(): State
	return {
		x = 0,
		y = 0,
		z = 0,
		tx = 0,
		ty = 0,
		tz = 0,
		lean = 0,
		onTable = false,
		frozen = false,
		placed = false,
		dipLeft = 0,
	}
end

function HandAim.planeHit(
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number
): (boolean, number, number)
	if dy == 0 then
		return false, 0, 0
	end
	local along = -oy / dy
	if along < 0 then
		return false, 0, 0
	end
	return true, ox + dx * along, oz + dz * along
end

-- a width (x) and depth (z) on the frame's axes
export type Size2 = { x: number, z: number }

function HandAim.area(own: Size2?, spots: { Spots.Spot }, margin: number, reach: number): Rect
	if own ~= nil then
		return { cx = 0, cz = 0, hx = own.x / 2 + margin, hz = own.z / 2 + margin }
	end
	if #spots == 0 then
		return { cx = 0, cz = 0, hx = reach, hz = reach }
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, s in spots do
		x0, x1 = math.min(x0, s.centre.x - s.size.x / 2), math.max(x1, s.centre.x + s.size.x / 2)
		z0, z1 = math.min(z0, s.centre.z - s.size.z / 2), math.max(z1, s.centre.z + s.size.z / 2)
	end
	return { cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, hx = (x1 - x0) / 2 + margin, hz = (z1 - z0) / 2 + margin }
end

function HandAim.clamp(rect: Rect, x: number, z: number): (number, number, boolean)
	local cx = math.clamp(x, rect.cx - rect.hx, rect.cx + rect.hx)
	local cz = math.clamp(z, rect.cz - rect.hz, rect.cz + rect.hz)
	return cx, cz, cx == x and cz == z
end

-- A circle in the frame: a round top's centre (cx, cz) and radius r.
export type Circle = { cx: number, cz: number, r: number }

-- The table top: its rect, and for a round top its circle.
export type Top = { rect: Rect, round: Circle? }

function HandAim.clip(rect: Rect, bound: Rect): Rect?
	local x0, x1 = math.max(rect.cx - rect.hx, bound.cx - bound.hx), math.min(rect.cx + rect.hx, bound.cx + bound.hx)
	local z0, z1 = math.max(rect.cz - rect.hz, bound.cz - bound.hz), math.min(rect.cz + rect.hz, bound.cz + bound.hz)
	if x0 > x1 or z0 > z1 then
		return nil
	end
	return { cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, hx = (x1 - x0) / 2, hz = (z1 - z0) / 2 }
end

function HandAim.onTop(top: Top?, x: number, z: number): boolean
	if top == nil then
		return false
	end
	local _, _, inside = HandAim.clamp(top.rect, x, z)
	local round = top.round
	if not inside or round == nil then
		return inside
	end
	local dx, dz = x - round.cx, z - round.cz
	return dx * dx + dz * dz <= round.r * round.r
end

function HandAim.alpha(dt: number, t: Tuning): number
	if dt <= 0 then
		return 0
	end
	return 1 - t.EaseLeft ^ (dt / t.EaseTime)
end

function HandAim.dipOffset(left: number, t: Tuning): number
	if left <= 0 or t.DipTime <= 0 then
		return 0
	end
	local done = 1 - math.min(left, t.DipTime) / t.DipTime
	return t.DipDepth * math.sin(math.pi * done)
end

function HandAim.hoverY(under: number, dipLeft: number, t: Tuning): number
	return math.clamp(under, 0, t.MaxLift) + t.HoverLift - HandAim.dipOffset(dipLeft, t)
end

function HandAim.leanOf(reach: number, t: Tuning): number
	if t.LeanFull <= t.LeanStart then
		return if reach >= t.LeanStart then 1 else 0
	end
	return math.clamp((reach - t.LeanStart) / (t.LeanFull - t.LeanStart), 0, 1)
end

function HandAim.dip(state: State, t: Tuning)
	state.dipLeft = t.DipTime
end

function HandAim.jump(state: State, x: number, y: number, z: number)
	state.x, state.y, state.z = x, y, z
	state.tx, state.ty, state.tz = x, y, z
	state.placed = true
end

function HandAim.step(state: State, input: Input, rect: Rect, dt: number, t: Tuning)
	if input.overUi then
		state.frozen = true
		return
	end
	state.frozen = false
	if input.hit then
		local x, z, inside = HandAim.clamp(rect, input.x, input.z)
		state.tx, state.tz, state.onTable = x, z, inside
	end
	state.dipLeft = math.max(0, state.dipLeft - dt)
	state.ty = HandAim.hoverY(input.under, state.dipLeft, t)
	if not state.placed then
		state.x, state.y, state.z = state.tx, state.ty, state.tz
		state.placed = true
	else
		local a = HandAim.alpha(dt, t)
		state.x += (state.tx - state.x) * a
		state.y += (state.ty - state.y) * a
		state.z += (state.tz - state.z) * a
	end
	local rx, rz = state.x - input.sx, state.z - input.sz
	state.lean = HandAim.leanOf(math.sqrt(rx * rx + rz * rz), t)
end

return table.freeze(HandAim)
