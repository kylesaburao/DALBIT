--!strict
-- A walking party's formation (brief 24 item 7): where each member walks relative to its leader, as pure rules over
-- plain numbers, so the offline tests drive them. NpcWalk measures the free width at the leader and moves the members;
-- this module only lays the slots out. It knows no place or Kit: the values come from F (Kit.Npc.Manners.Formation,
-- passed in).
--
-- A slot is { side, back, lag }: side studs to the leader's right (negative: its left), back studs behind it along its
-- heading, lag seconds a member's moves trail the leader's. Slot 1 is the leader's own, { 0, 0, 0 }. The party fills
-- leftward and backward from the leader, so with the leader in the keep-right lane (NpcManners.lane's span) the whole
-- party keeps right.
--
--   NpcFormation.rows(n, cols)          -- the members per row: ceil(n / cols) rows, as even as they go, fuller first
--   NpcFormation.layout(n, width, F)    -- the bare slots (no jitter) for n members in a way width wide, and its kind:
--                                       -- "rows" (cols abreast) or "file" (a stagger, or single file when even that
--                                       -- does not fit), and how many walk abreast in its widest row
--   NpcFormation.span(slots)            -- how far the slots reach to the leader's left (studs, >= 0)
--   NpcFormation.slots(n, width, seed, F) -- layout's slots with each member's seeded jitter and lag (the leader none),
--                                       -- and the layout's kind and cols
--
-- The layout, widest first: rows of up to Cols (3) abreast, Pair apart, rows RowGap behind one another (2 side by
-- side; 3 abreast; 4 two pairs; 5 and more rows of 2-3). A row with fewer members than the widest is centred under
-- it (3 in a 2-wide way: a pair and the third a step behind, between them), and from Staggered members on the full
-- rows alternate half a Pair to the left, so every row is staggered. A row set fits when its width (its lateral reach
-- and a body's width, Body) and Margin each side fit in width; else one fewer abreast. With one abreast it is a file:
-- each member Step behind the last, alternately shifted left by what the width leaves (up to Pair: a stagger), or
-- in single file when that is under StaggerMin. The open width (NpcWalk: both sides' probes) holds 3 abreast.
--
-- Jitter: each member past the leader moves Jitter[1] to Jitter[2] studs in a seeded direction, turned (in sixteenths
-- of a turn) to the first direction that keeps it at least Body from every member before it, else the one that keeps
-- it furthest; its lag is LagMax times a seeded share. The same seed gives the same slots (a party's id, so a test
-- or a run repeats).
--
-- F: Cols, Pair, RowGap, Step, Body, Margin, StaggerMin, Staggered, Jitter ({ min, max }), LagMax.
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcFormation. Mirror of studio/npc/NpcFormation.luau in the project
-- folder.
local NpcFormation = {}

-- the Kit.Npc.Formation values the rules read
export type Values = {
	Cols: number,
	Pair: number,
	RowGap: number,
	Step: number,
	Margin: number,
	StaggerMin: number,
	Staggered: number,
	Jitter: { number },
	LagMax: number,
	Body: number,
}

function NpcFormation.rows(n: number, cols: number): { number }
	local count = math.ceil(n / cols)
	local out = {}
	for k = 1, count do
		-- the rows left share what is left, fuller first
		local left = n
		for j = 1, k - 1 do
			left -= out[j]
		end
		out[k] = math.ceil(left / (count - k + 1))
	end
	return out
end

-- the row layout for cols abreast: its slots and lateral reach (studs from the rightmost to the leftmost centre)
local function rowsLayout(n: number, cols: number, F: Values)
	local sizes = NpcFormation.rows(n, cols)
	local widest = sizes[1]
	local staggered = n >= F.Staggered
	local slots, reach = {}, 0
	for k, m in sizes do
		local shift = if m < widest
			then -(widest - m) * F.Pair / 2
			elseif staggered and k % 2 == 0 then -F.Pair / 2
			else 0
		for j = 0, m - 1 do
			local side = shift - j * F.Pair
			table.insert(slots, { side = side, back = (k - 1) * F.RowGap, lag = 0 })
			reach = math.max(reach, -side)
		end
	end
	return slots, reach, widest
end

function NpcFormation.layout(n: number, width: number, F: Values)
	for cols = math.min(F.Cols, n), 2, -1 do
		local slots, reach, widest = rowsLayout(n, cols, F)
		if reach + F.Body + 2 * F.Margin <= width then
			return slots, "rows", widest
		end
	end
	local shift = math.min(F.Pair, width - F.Body - 2 * F.Margin)
	if shift < F.StaggerMin then
		shift = 0
	end
	local slots = {}
	for i = 1, n do
		table.insert(slots, { side = if i % 2 == 0 then -shift else 0, back = (i - 1) * F.Step, lag = 0 })
	end
	return slots, "file", 1
end

function NpcFormation.span(slots): number
	local reach = 0
	for _, s in slots do
		reach = math.max(reach, -s.side)
	end
	return reach
end

-- a seeded unit stream (a 31-bit Lehmer generator): deterministic, Roblox's Random not needed offline
local function stream(seed: number)
	local state = math.floor(math.abs(seed)) % 2147483647
	if state == 0 then
		state = 1
	end
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- the directions a member's jitter tries, a sixteenth of a turn apart: fine enough that one keeps it Body clear of
-- every member before it at the formation's spacings (Pair, Step and RowGap over Body)
local DIRS = 16

function NpcFormation.slots(n: number, width: number, seed: number, F: Values)
	local slots, kind, cols = NpcFormation.layout(n, width, F)
	local unit = stream(seed)
	for i = 2, #slots do
		local s = slots[i]
		local size = F.Jitter[1] + (F.Jitter[2] - F.Jitter[1]) * unit()
		local turn = math.floor(unit() * DIRS)
		local lag = F.LagMax * unit()
		local bestSide, bestBack, bestGap = s.side, s.back, -math.huge
		for k = 0, DIRS - 1 do
			local a = 2 * math.pi * ((turn + k) % DIRS) / DIRS
			local side, back = s.side + size * math.cos(a), s.back + size * math.sin(a)
			local gap = math.huge
			for j = 1, i - 1 do
				local o = slots[j]
				gap = math.min(gap, math.sqrt((side - o.side) ^ 2 + (back - o.back) ^ 2))
			end
			if gap > bestGap then
				bestSide, bestBack, bestGap = side, back, gap
			end
			if gap >= F.Body then
				break
			end
		end
		slots[i] = { side = bestSide, back = bestBack, lag = lag }
	end
	return slots, kind, cols
end

return NpcFormation
