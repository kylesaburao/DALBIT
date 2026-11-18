--!strict
-- A walk's kept plan (the NPC efficiency review's B2): the points a walk found from a spot to a goal, kept once the walk
-- arrived on them, so the next walk from that spot to that goal follows them instead of planning afresh (a path, the
-- pocket scan over its waypoints, a wider plan, a final leg's search). The house's common legs (a lift hall's spot to
-- the host desk, a waiting spot to a table's approach) are walked again and again from the same places. Pure Luau: no
-- Roblox API, so it runs in the offline tests; NpcWalk owns the one memo and says when a Building's change drops it.
--
-- A plan is kept per cfg (a table of values: the path agent's radius is the cfg's, so another cfg is another plan),
-- one per goal cell (cfg.VoxelSize square, one floor deep), so the memo is bounded by the floor's cells. A kept plan
-- is read only for the same goal, reach and kind of plan (wide: planned with a pocket's wider retry, as a walk with
-- manners does) and a start within cfg.WaypointReach (flat) and cfg.StandStep (up) of the start it was found from; any
-- other walk plans afresh. A plan is never read by a re-plan, and one that was read and then failed to arrive is
-- dropped (settle), so a navmesh that changed since is planned afresh by the walk's own no-progress rule.
--
--   PlanMemo.new()                         -- an empty memo
--   PlanMemo.lookup(memo, cfg, q)          -- the kept plan's points for q (PlanMemo.Query: the walk's kind, start, goal and
--                                          -- reach), a copy, or nil
--   PlanMemo.record(memo, cfg, q, points)  -- keep points (a copy of them) as q's plan, replacing the goal cell's
--   PlanMemo.retire(memo, cfg, q)          -- drop q's goal cell's plan when it is q's goal's
--   PlanMemo.settle(memo, cfg, q, trial, outcome) -- what a walk's end does to the memo (PlanMemo.Trial, PlanMemo.Outcome):
--                                          -- a plan read that did not arrive is dropped; a plan found afresh that arrived,
--                                          -- without a re-plan, is kept
--   PlanMemo.memoable(optedIn, planned, member) -- whether a walk uses the memo: optedIn (the walk's opts.memo == true: only
--                                          -- the house's walks, LifeWalk.go, ask; club, stadium and street walks never do),
--                                          -- planned (the walk plans its own path: no kept points, not legacy, not direct),
--                                          -- member (the walk is a formation member's own)
--   PlanMemo.clear(memo)                   -- nothing kept (the Building changed)
--   PlanMemo.size(memo)                    -- how many plans are kept
--   PlanMemo.Outcome                       -- how a walk ended: Arrived, Replanned (no progress, planned again), Stuck,
--                                          -- Other (halted, no path, a party's formation)
-- Kit values: none; cfg carries VoxelSize, WaypointReach and StandStep (Kit.Npc's).
-- Mirror of studio/npc/PlanMemo.luau in the project folder. Tested offline by studio/npc/tests/planmemo.luau.

-- a point with X, Y and Z: a Vector3, or a plain table in the offline tests
export type Point = Vector3 | { X: number, Y: number, Z: number }

-- the values read from a walk's cfg
export type Cfg = { [string]: any }

-- a walk's plan: wide (a walk with manners plans a wider retry round a pocket), start and goal (floor points) and reach
export type Query = { wide: boolean, start: Point, goal: Point, reach: number }

-- the plan of one walk: its points (kept when it was found afresh), whether it was read from the memo, and how many
-- plans the walk made (a re-plan makes another)
export type Trial = { points: { Point }, read: boolean, plans: number }

type Entry = { wide: boolean, start: Point, goal: Point, reach: number, points: { Point } }
type Floors = { [number]: Entry }
type Rows = { [number]: Floors }
type Cells = { [number]: Rows }
-- the cfgs are weak keys, so a replaced cfg's plans go with it
local WEAK = { __mode = "k" }
type Memo = { byCfg: { [Cfg]: Cells }, count: number }

local function weaken(t: { [Cfg]: Cells })
	setmetatable(t, WEAK)
end

local function weakCfgs(): { [Cfg]: Cells }
	local byCfg: { [Cfg]: Cells } = {}
	weaken(byCfg)
	return byCfg
end

local PlanMemo = {}

local OUTCOME = table.freeze({ Arrived = "Arrived", Replanned = "Replanned", Stuck = "Stuck", Other = "Other" })
PlanMemo.Outcome = OUTCOME

function PlanMemo.new(): Memo
	return { byCfg = weakCfgs(), count = 0 }
end

local function flatGap(a: Point, b: Point): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function copy(points: { Point }): { Point }
	local out = {}
	for i, p in points do
		out[i] = p
	end
	return out
end

-- the goal's cell: its column and row of cfg.VoxelSize squares, and its floor (a cell deep)
local function cellOf(cfg: Cfg, goal: Point): (number, number, number)
	local size: number = cfg.VoxelSize
	return math.floor(goal.X / size), math.floor(goal.Z / size), math.floor(goal.Y / size)
end

local function sameGoal(e: Entry, q: Query): boolean
	return e.wide == q.wide
		and e.reach == q.reach
		and e.goal.X == q.goal.X
		and e.goal.Y == q.goal.Y
		and e.goal.Z == q.goal.Z
end

-- q's goal cell's entry, when it is q's goal's own plan
local function entryOf(memo: Memo, cfg: Cfg, q: Query): Entry?
	local cells = memo.byCfg[cfg]
	if cells == nil then
		return nil
	end
	local cx, cz, cy = cellOf(cfg, q.goal)
	local rows = cells[cx]
	local floors = if rows ~= nil then rows[cz] else nil
	local e = if floors ~= nil then floors[cy] else nil
	if e ~= nil and sameGoal(e, q) then
		return e
	end
	return nil
end

function PlanMemo.lookup(memo: Memo, cfg: Cfg, q: Query): { Point }?
	local e = entryOf(memo, cfg, q)
	if e == nil then
		return nil
	end
	if flatGap(e.start, q.start) > cfg.WaypointReach or math.abs(e.start.Y - q.start.Y) > cfg.StandStep then
		return nil
	end
	return copy(e.points)
end

-- the goal's cell's floors table, made when it is not there yet
local function floorsOf(memo: Memo, cfg: Cfg, goal: Point): (Floors, number)
	local cells = memo.byCfg[cfg]
	if cells == nil then
		cells = {}
		memo.byCfg[cfg] = cells
	end
	local cx, cz, cy = cellOf(cfg, goal)
	local rows = cells[cx]
	if rows == nil then
		rows = {}
		cells[cx] = rows
	end
	local floors = rows[cz]
	if floors == nil then
		floors = {}
		rows[cz] = floors
	end
	return floors, cy
end

function PlanMemo.record(memo: Memo, cfg: Cfg, q: Query, points: { Point })
	local floors, cy = floorsOf(memo, cfg, q.goal)
	if floors[cy] == nil then
		memo.count += 1
	end
	floors[cy] = { wide = q.wide, start = q.start, goal = q.goal, reach = q.reach, points = copy(points) }
end

function PlanMemo.retire(memo: Memo, cfg: Cfg, q: Query)
	if entryOf(memo, cfg, q) == nil then
		return
	end
	local floors, cy = floorsOf(memo, cfg, q.goal)
	floors[cy] = nil
	memo.count -= 1
end

function PlanMemo.settle(memo: Memo, cfg: Cfg, q: Query, trial: Trial, outcome: string)
	if trial.read then
		if outcome == OUTCOME.Replanned or outcome == OUTCOME.Stuck then
			PlanMemo.retire(memo, cfg, q)
		end
	elseif outcome == OUTCOME.Arrived and trial.plans == 1 then
		PlanMemo.record(memo, cfg, q, trial.points)
	end
end

function PlanMemo.memoable(optedIn: boolean, planned: boolean, member: boolean): boolean
	return optedIn and planned and not member
end

function PlanMemo.clear(memo: Memo)
	memo.byCfg = weakCfgs()
	memo.count = 0
end

function PlanMemo.size(memo: Memo): number
	return memo.count
end

return table.freeze(PlanMemo)
