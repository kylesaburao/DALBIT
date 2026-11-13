--!strict
-- Where a body stands by a seat (NpcWalk's seats): the floor point to stand on to reach a seat, the approaches to take
-- it or step off it, and where to step out to from a pocket narrower than the path agent. NpcWalk re-exports the names
-- (its header lists them); its stepOff walks onto them. It knows no place or Kit: values come from cfg (NpcWalk's cfg).
--
--   NpcApproach.floorBy(seat, off, cfg)  -- the floor point off (a flat offset) from seat where a body could stand to
--                                        -- reach it: below the seat's bottom, the way to the seat open; or nil
--   NpcApproach.approaches(seat, cfg, extra) -- where a body stands to take seat or after getting up from it (below);
--                                        -- empty when there is none
--   NpcApproach.choose(sides, rings, ring, fit) -- approaches' choice, pure: fit(c) is a candidate's point and its room
--                                        -- (2 the path agent's, 1 a body's, 0 none); the sides' points with room, the
--                                        -- path agent's first, else the first ring's (ring(i), i = 1 to rings) with
--                                        -- any, its first with the path agent's room or else its first with a body's
--   NpcApproach.wayOut(x, z, radius)     -- where the path agent's box stands for an approach at flat offset x, z from its
--                                        -- seat: radius further out along the offset (pure; below)
--   NpcApproach.roomNear(npc)            -- where to step out to when npc stands in a pocket narrower than the path agent
--                                        -- (a stool's side), or nil (below)
--   NpcApproach.stageFor(goal, cfg, hasPath) -- the open floor to walk to for a goal the navmesh does not reach (a slot
--                                        -- between two chairs), for a straight walk in from there, or nil (below)
--
-- A seat's floorBy points come from its furniture, floor and walls, which stay put, so each is found once (SeatMemo, per
-- seat, offset and cfg) and kept while the seat's CFrame and Size are unchanged; a moved seat's are found again, and a
-- new Building's seats are new instances, found afresh. Their raycasts see the fixed geometry alone (NpcCast.castFixed):
-- they pass cfg.FloorExclude, every player's character and any other body they meet, so nothing that moves is kept.
-- Bodies are checked live, by NpcCast.clear, each time. The rings round a seat or a point start along the +X of the
-- frame their centre stands on, and the boxes stand square to it (NpcCast.turnAt and bodyBox: the Building's frame on
-- its floors, else unturned), so on a turned Building they sample and measure as on an unturned one.
--
-- An approach point with room for the path agent is preferred to one with room for a body alone (StandRoom). The agent's
-- 2 * AgentRadius box is measured from the point outward (wayOut), away from the seat, since a point ApproachGap off the
-- seat's edge always has the seat inside a box centred on it: a walk ends on such a point from the navmesh just past it,
-- while a pocket narrower than the agent (a stool's side against a rail) has no navmesh near and finds no path, to it or
-- from it. A walker that found none from such a pocket steps out of it to roomNear's point. A goal in such a pocket is
-- walked into from stageFor's point.
-- Counts (WalkStats): approaches (calls), floorHits (floorBy calls answered from what was kept).
-- Mirror of studio/npc/NpcApproach.luau in the project folder.
local NpcBody = require("./NpcBody")
local NpcCast = require("./NpcCast")
local SeatMemo = require("./SeatMemo")
local WalkStats = require("./WalkStats")

local NpcApproach = {}

type Cfg = NpcBody.Cfg
type Npc = NpcBody.Npc

-- a candidate's room: none, a body's (StandRoom) or the path agent's (2 * AgentRadius)
local ROOM = table.freeze({ None = 0, Body = 1, Agent = 2 })

-- every seat's floorBy points, as found (owner: this module)
local nearby = SeatMemo.new()

local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

-- the floor point off (a flat offset) from seat where a body could stand to reach it: the floor there, below the seat's
-- bottom (a hit higher up is a table, counter or chair top, not a place to stand), with nothing tall between it and the
-- seat (a point behind a booth against the glass is outside the building); nil otherwise. Found once per seat, offset
-- and cfg, against the fixed geometry alone (SeatMemo, NpcCast.castFixed)
function NpcApproach.floorBy(seat: BasePart, off: Vector3, cfg: Cfg): Vector3?
	local key = off.X .. "," .. off.Y .. "," .. off.Z
	local p, kept = SeatMemo.get(nearby, seat, cfg, key, function(): Vector3?
		local above = seat.Size.Y
		local at = seat.Position + off
		local down = Vector3.new(0, -(above + cfg.FloorProbe), 0)
		local f = NpcCast.floorAt(NpcCast.castFixed(at + Vector3.new(0, above, 0), down, cfg, false))
		if f ~= nil and f.Y <= seat.Position.Y - seat.Size.Y / 2 and NpcCast.sees(seat, f, cfg) then
			return f
		end
		return nil
	end)
	if kept then
		WalkStats.stats.floorHits += 1
	end
	return p
end

function NpcApproach.wayOut(x: number, z: number, radius: number): (number, number)
	local len = math.sqrt(x * x + z * z)
	if len <= 0 then
		return 0, 0
	end
	return x / len * radius, z / len * radius
end

function NpcApproach.choose<C, P>(sides: { C }, rings: number, ring: (number) -> { C }, fit: (C) -> (P?, number)): { P }
	local roomy, tight = {}, {}
	for _, c in sides do
		local p, room = fit(c)
		if p ~= nil and room == ROOM.Agent then
			table.insert(roomy, p)
		elseif p ~= nil and room == ROOM.Body then
			table.insert(tight, p)
		end
	end
	if #roomy + #tight > 0 then
		table.move(tight, 1, #tight, #roomy + 1, roomy)
		return roomy
	end
	for i = 1, rings do
		local first: P? = nil
		for _, c in ring(i) do
			local p, room = fit(c)
			if p ~= nil and room == ROOM.Agent then
				return { p }
			elseif p ~= nil and room == ROOM.Body and first == nil then
				first = p
			end
		end
		if first ~= nil then
			return { first }
		end
	end
	return {}
end

-- StandDirs points round a centre, radius out (flat offsets), the first along the +X of the frame the centre stands
-- on (turn, NpcCast.turnAt: radians about world +Y; world +X at 0), so on the Building's floors they run along its walls
local function ringAt(cfg: Cfg, radius: number, turn: number): { Vector3 }
	local out = {}
	for k = 0, cfg.StandDirs - 1 do
		local angle = 2 * math.pi * k / cfg.StandDirs - turn
		out[k + 1] = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
	end
	return out
end

-- where a body stands to take a seat, or to step off it: the floorBy points where a body fits (NpcCast.clear), at the
-- offsets extra (the caller's: a curved bench's opening, SeatGroups.mouth) and ApproachGap past its front edge (its
-- LookVector, the way a sitter faces), either side and its back, in that order (a front under a table, a side against
-- the next chair or a back against the bench's own back has no room), those with room for the path agent (a
-- 2 * AgentRadius box from the point outward, wayOut) first; with none of those, the nearest ring round it with one (StandRings of them, the first
-- ApproachGap past its longest half-side, each next StandRoom further out, StandDirs points each: a seat inside a bench
-- or booth is reached from its open end), its first point with room for the path agent, else its first with room for a
-- body (choose). Empty when there is none. Its floorBy points are kept; the room is checked on every call
-- (typed as optional points, so a caller reading [1] checks it: the list may be empty)
function NpcApproach.approaches(seat: BasePart, cfg: Cfg, extra: { Vector3 }?): { Vector3? }
	WalkStats.stats.approaches += 1
	local cf, size = seat.CFrame, seat.Size
	local wide = 2 * cfg.AgentRadius
	local function fit(off: Vector3): (Vector3?, number)
		local p = NpcApproach.floorBy(seat, off, cfg)
		if p == nil or not NpcCast.clear(p, cfg) then
			return nil, ROOM.None
		end
		local ox, oz = NpcApproach.wayOut(off.X, off.Z, cfg.AgentRadius)
		return p, if NpcCast.clear(p + Vector3.new(ox, 0, oz), cfg, wide) then ROOM.Agent else ROOM.Body
	end
	local sides: { Vector3 } = if extra ~= nil then table.clone(extra) else {}
	-- each face's way out and its half-depth: front, either side, back
	local faces: { { dir: Vector3, half: number } } = {
		{ dir = cf.LookVector, half = size.Z / 2 },
		{ dir = cf.RightVector, half = size.X / 2 },
		{ dir = -cf.RightVector, half = size.X / 2 },
		{ dir = -cf.LookVector, half = size.Z / 2 },
	}
	for _, q in faces do
		local dir = flat(q.dir)
		if dir.Magnitude > 0 then
			table.insert(sides, dir.Unit * (q.half + cfg.ApproachGap))
		end
	end
	local reach = math.max(size.X, size.Z) / 2 + cfg.ApproachGap
	local turn = NpcCast.turnAt(seat.Position, cfg)
	return NpcApproach.choose(sides, cfg.StandRings, function(i: number): { Vector3 }
		return ringAt(cfg, reach + (i - 1) * cfg.StandRoom, turn)
	end, fit)
end

-- where to step out to from a pocket narrower than the path agent, where a walk finds no path (a stool's side against
-- a rail or the next stool): nil when npc has room for the path agent (a 2 * AgentRadius box clear) where it stands, so
-- the pocket is not why; else the nearest floor point round it with that room, no higher than StandStep over its feet
-- and nothing tall between, on StandRings rings StandRoom apart from StandRoom out, StandDirs points each
-- (choose: the first ring's first with that room), or nil when there is none
function NpcApproach.roomNear(npc: Npc): Vector3?
	local cfg = npc.cfg
	local at = npc.root.Position
	local feet = at - Vector3.new(0, NpcBody.rootHeight(npc), 0)
	local wide = 2 * cfg.AgentRadius
	if NpcCast.clear(feet, cfg, wide) then
		return nil
	end
	local up = Vector3.new(0, cfg.AgentHeight / 2, 0)
	local function fit(off: Vector3): (Vector3?, number)
		local p = NpcCast.floorUnder(feet + off, cfg.AgentHeight / 2, cfg)
		if
			p ~= nil
			and p.Y <= feet.Y + cfg.StandStep
			and NpcCast.clear(p, cfg, wide)
			and NpcCast.castFixed(at, p + up - at, cfg, true) == nil
		then
			return p, ROOM.Agent
		end
		return nil, ROOM.None
	end
	local turn = NpcCast.turnAt(feet, cfg)
	return NpcApproach.choose({}, cfg.StandRings, function(i: number): { Vector3 }
		return ringAt(cfg, i * cfg.StandRoom, turn)
	end, fit)[1]
end

-- where to walk to for goal (a floor point) when no path reaches it, as in a slot between two chairs narrower than the
-- navmesh's voxels can pass: the nearest floor point round it on StandRings rings VoxelSize apart from VoxelSize out,
-- StandDirs points each, on goal's level, with room for the path agent and half a voxel more (so it is no slot itself),
-- a body's box clear all the way straight to goal, and hasPath(point) true, asked of StandRings points at most (each a
-- planned path); nil when none is
function NpcApproach.stageFor(goal: Vector3, cfg: Cfg, hasPath: (Vector3) -> boolean): Vector3?
	local room = 2 * cfg.AgentRadius + cfg.VoxelSize / 2
	local above = cfg.AgentHeight / 2
	local h = cfg.AgentHeight - cfg.StandStep
	local body = Vector3.new(cfg.StandRoom, h, cfg.StandRoom)
	local turn = NpcCast.turnAt(goal, cfg)
	local asked = 0
	for i = 1, cfg.StandRings do
		for _, off in ringAt(cfg, i * cfg.VoxelSize, turn) do
			local p = NpcCast.floorUnder(goal + off, above, cfg)
			if
				p ~= nil
				and math.abs(p.Y - goal.Y) <= cfg.StandStep
				and NpcCast.clear(p, cfg, room)
				and NpcCast.castBlock(
						NpcCast.bodyBox(p, cfg),
						body,
						goal - p - Vector3.new(0, goal.Y - p.Y, 0),
						cfg
					)
					== nil
			then
				if hasPath(p) then
					return p
				end
				asked += 1
				if asked >= cfg.StandRings then
					return nil
				end
			end
		end
	end
	return nil
end

return table.freeze(NpcApproach)
