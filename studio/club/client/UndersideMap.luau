--!strict
-- Which side strip each of the rings' underside lines shows with (brief 46 item 47): each line takes the sample of the
-- nearest side strip seen so far, by horizontal distance. Pure Luau, no Roblox API: StadiumStrips passes positions in and
-- seats the parts. The strips' world places never change, so a strip seen once counts after it streams out, and the
-- final choice doesn't depend on the order lines and strips arrive in.
--   UndersideMap.new(moved) -> Map
--     moved(line, key, col): the line's sample is now column col of the wall named key. Called only on a change
--   UndersideMap.addSide(m, key, col, x, z)
--     a side strip at world (x, z): a sample already seen is ignored (a strip streaming back), else every line it is
--     nearer to than that line's current sample moves to it. A line with no sample yet takes the first it hears
--   UndersideMap.addLine(m, line, x, z): the line at world (x, z) takes its nearest seen strip, if there is one yet
--   UndersideMap.removeLine(m, line): the line left; it hears nothing more
--   UndersideMap.lineCount(m) -> the lines held
-- Allocates only when a strip or line is first added. State: each Map's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.UndersideMap. Mirror of studio/club/client/UndersideMap.luau.
-- Test: studio/club/tests/stadium_render_leds.luau (its header has the run command).

type Side = { key: string, col: number, x: number, z: number }
type Line = { x: number, z: number, best: number }
export type Map<L> = {
	sides: { Side },
	seen: { [string]: { [number]: boolean } },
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

-- the line moves to the side if the side is nearer than its sample
local function offer<L>(m: Map<L>, id: L, line: Line, side: Side)
	local d = distance(line, side.x, side.z)
	if d < line.best then
		line.best = d
		m.moved(id, side.key, side.col)
	end
end

function UndersideMap.addSide<L>(m: Map<L>, key: string, col: number, x: number, z: number)
	local cols = m.seen[key]
	if cols == nil then
		cols = {}
		m.seen[key] = cols
	end
	if cols[col] == true then
		return
	end
	cols[col] = true
	local side: Side = { key = key, col = col, x = x, z = z }
	table.insert(m.sides, side)
	for id, line in m.lines do
		offer(m, id, line, side)
	end
end

function UndersideMap.addLine<L>(m: Map<L>, id: L, x: number, z: number)
	if m.lines[id] ~= nil then
		return
	end
	local line: Line = { x = x, z = z, best = math.huge }
	m.lines[id] = line
	local nearest: Side? = nil
	for _, side in m.sides do
		local d = distance(line, side.x, side.z)
		if d < line.best then
			line.best, nearest = d, side
		end
	end
	if nearest ~= nil then
		m.moved(id, nearest.key, nearest.col)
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
