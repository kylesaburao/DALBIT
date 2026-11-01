--!strict
-- The emote wheel's geometry (the HUD spec's panel 06, its calculations section 5; EmoteWheel.client.luau draws with
-- it): pure Luau on plain numbers, so the offline tests (studio/player/tests/wheel.luau) drive it. A wheel has n slots
-- (Kit.Emotes.MaxSlices), slot 1 centred straight up and the rest clockwise, 2 pi / n apart; each slot's wedge reaches
-- half a step either side of its centre, and a spoke runs between neighbours. Offsets are screen offsets from the
-- wheel's centre: x right, y down, in the units passed in (px at Kit.Display.ReferenceHeight for the drawing).
-- API:
--   Wheel.angle(dx, dy) -> radians clockwise from straight up, in [0, 2 pi)
--   Wheel.index(dx, dy, n, inner, outer) -> the slot an offset points at, or nil in the hub, outside or with no slots
--   Wheel.direction(i, n) -> the unit offset to slot i's centre
--   Wheel.slot(i, n, radius) -> the offset of slot i's centre on a ring of that radius
--   Wheel.spoke(i, n, hub, diameter, inset) -> Bar: the spoke after slot i (between it and slot i + 1), from inset past
--     the hub's edge to inset inside the rim
--   Wheel.dashes(diameter, count, share, width) -> { Bar }: a dashed ring that diameter across (its outer edge), count
--     arcs each share of its step, width thick, drawn as short straight bars on the ring's middle line
--   Wheel.fit(geometry, n) -> Fit: the clearances calculations section 5 tabulates
-- A Bar is a straight piece to draw as a Frame with AnchorPoint (0.5, 0.5): its centre offset (x, y), its length along
-- it, and its Rotation in degrees (clockwise, Roblox's; 0 lies along x).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.Wheel. Mirror of studio/player/client/Wheel.luau in the project folder.
local Wheel = {}

local TAU = 2 * math.pi

-- a wheel's sizes (Kit.Emotes.Wheel and ShopWheel): the disc, the hub and a slot's chip across, and the slots' ring
export type Geometry = { Diameter: number, Hub: number, Slot: number, Radius: number }
export type Bar = { x: number, y: number, length: number, rotation: number }
-- chord: between neighbouring slot centres; gap: between neighbouring chips' circles; clearance: from a chip to the
-- rim; hubGap: from the hub's edge to a chip
export type Fit = { chord: number, gap: number, clearance: number, hubGap: number }

-- the angle of offset (dx, dy), clockwise from straight up, in [0, 2 pi)
function Wheel.angle(dx: number, dy: number): number
	return math.atan2(dx, -dy) % TAU
end

-- the slot an offset points at, or nil in the hub (closer than inner), outside the wheel (farther than outer) or with
-- no slots; the same units as the offset
function Wheel.index(dx: number, dy: number, n: number, inner: number, outer: number): number?
	local r = math.sqrt(dx * dx + dy * dy)
	if n < 1 or r < inner or r > outer then
		return nil
	end
	local step = TAU / n
	return math.floor(((Wheel.angle(dx, dy) + step / 2) % TAU) / step) + 1
end

-- the unit offset from the centre to slot i's centre
function Wheel.direction(i: number, n: number): (number, number)
	local a = (i - 1) * TAU / n
	return math.sin(a), -math.cos(a)
end

function Wheel.slot(i: number, n: number, radius: number): (number, number)
	local x, y = Wheel.direction(i, n)
	return radius * x, radius * y
end

-- a bar from radius r0 to r1 along the angle a (clockwise from straight up)
local function radial(a: number, r0: number, r1: number): Bar
	local mid = (r0 + r1) / 2
	return {
		x = mid * math.sin(a),
		y = -mid * math.cos(a),
		length = r1 - r0,
		rotation = math.deg(a) - 90,
	}
end

function Wheel.spoke(i: number, n: number, hub: number, diameter: number, inset: number): Bar
	return radial((i - 0.5) * TAU / n, hub / 2 + inset, diameter / 2 - inset)
end

function Wheel.dashes(diameter: number, count: number, share: number, width: number): { Bar }
	local r = (diameter - width) / 2
	local step = TAU / count
	local bars: { Bar } = table.create(count)
	for k = 0, count - 1 do
		local a = k * step
		table.insert(
			bars,
			{ x = r * math.sin(a), y = -r * math.cos(a), length = share * step * r, rotation = math.deg(a) }
		)
	end
	return bars
end

function Wheel.fit(g: Geometry, n: number): Fit
	local chord = 2 * g.Radius * math.sin(math.pi / n)
	return {
		chord = chord,
		gap = chord - g.Slot,
		clearance = g.Diameter / 2 - g.Radius - g.Slot / 2,
		hubGap = g.Radius - g.Slot / 2 - g.Hub / 2,
	}
end

return Wheel
