-- The emote wheel's slice geometry (phase 5q; studio/player/EmoteWheel.client.luau): pure Luau on plain numbers, so the
-- client draws with it and the offline tests (studio/player/tests/wheel.luau) drive it. A wheel of n slices has slice 1
-- centred straight up and the rest clockwise, 2 pi / n apart; each slice's wedge reaches half a step either side of its
-- centre. Offsets are screen offsets from the wheel's centre: x right, y down. It also places the on-screen button among
-- the right-edge discs.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.Wheel. Mirror of studio/player/client/Wheel.luau in the project folder.
local Wheel = {}

local TAU = 2 * math.pi

-- the angle of offset (dx, dy), clockwise from straight up, in [0, 2 pi)
function Wheel.angle(dx: number, dy: number): number
	return math.atan2(dx, -dy) % TAU
end

-- the slice an offset points at, or nil in the hub (closer than inner), outside the wheel (farther than outer) or with
-- no slices; the same units as the offset
function Wheel.index(dx: number, dy: number, n: number, inner: number, outer: number): number?
	local r = math.sqrt(dx * dx + dy * dy)
	if n < 1 or r < inner or r > outer then
		return nil
	end
	local step = TAU / n
	return math.floor(((Wheel.angle(dx, dy) + step / 2) % TAU) / step) + 1
end

-- the unit offset from the centre to slice i's centre
function Wheel.direction(i: number, n: number): (number, number)
	local a = (i - 1) * TAU / n
	return math.sin(a), -math.cos(a)
end

-- the index (from 0) of disc `mine` among the right-edge discs `order` (Kit.Display.EdgeButtons, split, top to bottom)
-- that this player has: has[name] == false takes a disc out, any other name counts. nil when `mine` isn't listed
function Wheel.slot(order: { string }, mine: string, has: { [string]: boolean }): number?
	local count = 0
	for _, name in order do
		if name == mine then
			return count
		end
		if has[name] ~= false then
			count += 1
		end
	end
	return nil
end

return Wheel
