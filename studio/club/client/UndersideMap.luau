--!strict
-- Which side strip each of the rings' underside lines shows with (brief 46 item 47): each line takes the sample of the
-- nearest side strip seen so far, by horizontal distance. Pure Luau, no Roblox API: StadiumStrips passes positions in and
-- seats the parts. The strips' world places never change, so a strip seen once counts after it streams out, and the
-- final choice doesn't depend on the order lines and strips arrive in.
--   UndersideMap.new(moved) -> Map
--     moved(line, key, col): the line's sample is now column col of the wall named key. Called only on a change
--   UndersideMap.addSide(m, key, col, x, z)
--     a side strip at world (x, z): a sample already seen at that place is ignored (a strip streaming back), else every
--     line it is nearer to than that line's current strip moves to it. A sample may stand at several places (a strip
--     broken in parts, each a side at its own place). A line with no sample yet takes the first it hears
--   UndersideMap.addLine(m, line, x, z): the line at world (x, z) takes its nearest seen strip, if there is one yet
--   UndersideMap.removeLine(m, line): the line left; it hears nothing more
--   UndersideMap.lineCount(m) -> the lines held
-- Allocates only when a strip or line is first added. State: each Map's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.UndersideMap. Mirror of studio/club/client/UndersideMap.luau.
-- Test: studio/club/tests/stadium_render_leds.luau (its header has the run command).

type Side = { key: string, col: number, x: number, z: number }
type Line = { x: number, z: number, best: number, key: string?, col: number? }
export type Map<L> = {
	sides: { Side },
	seen: { [string]: { [number]: { Side } } },
	lines: { [L]: Line },
	moved: (line: L, key: string, col: number) -> (),
}

local UndersideMap = {}

function UndersideMap.new<L>(moved: (line: L, key: string, col: number) -> ()): Map<L>
	return { sides = {}, seen = {}, lines = {}, moved = moved }
end

-- the squared horizontal distance from the line to (x, z)
local function distance(line: Line, x: number, z: number): number
	local dx, dz = line.x - x, line.z - z
	return dx * dx + dz * dz
end

-- the line is on the side's sample, told only if that changes its sample
local function seat<L>(m: Map<L>, id: L, line: Line, side: Side, d: number)
	line.best = d
	if line.key ~= side.key or line.col ~= side.col then
		line.key, line.col = side.key, side.col
		m.moved(id, side.key, side.col)
	end
end

-- the line moves to the side if the side is nearer than its current one
local function offer<L>(m: Map<L>, id: L, line: Line, side: Side)
	local d = distance(line, side.x, side.z)
	if d < line.best then
		seat(m, id, line, side, d)
	end
end

function UndersideMap.addSide<L>(m: Map<L>, key: string, col: number, x: number, z: number)
	local cols = m.seen[key]
	if cols == nil then
		cols = {}
		m.seen[key] = cols
	end
	local places = cols[col]
	if places == nil then
		places = {}
		cols[col] = places
	end
	for _, seen in places do
		if seen.x == x and seen.z == z then
			return
		end
	end
	local side: Side = { key = key, col = col, x = x, z = z }
	table.insert(places, side)
	table.insert(m.sides, side)
	for id, line in m.lines do
		offer(m, id, line, side)
	end
end

function UndersideMap.addLine<L>(m: Map<L>, id: L, x: number, z: number)
	if m.lines[id] ~= nil then
		return
	end
	local line: Line = { x = x, z = z, best = math.huge, key = nil, col = nil }
	m.lines[id] = line
	local nearest: Side? = nil
	local best = line.best
	for _, side in m.sides do
		local d = distance(line, side.x, side.z)
		if d < best then
			best, nearest = d, side
		end
	end
	if nearest ~= nil then
		seat(m, id, line, nearest, best)
	end
end

function UndersideMap.removeLine<L>(m: Map<L>, id: L)
	m.lines[id] = nil
end

function UndersideMap.lineCount<L>(m: Map<L>): number
	local n = 0
	for _ in m.lines do
		n += 1
	end
	return n
end

return table.freeze(UndersideMap)
