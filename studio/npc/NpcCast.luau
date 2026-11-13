--!strict
-- NPC walking's queries against the place (NpcWalk's raycasts and box checks): the floor under a point, whether a body
-- has room at a point, whether a way is in sight, each against the fixed geometry, so what they answer does not depend
-- on who stands by. NpcWalk re-exports the public names (its header lists them); NpcSense, NpcApproach and NpcParty
-- build on them. It knows no place or Kit: values come from cfg (NpcWalk's cfg).
--
--   NpcCast.playerRoots(cfg)             -- every player character's HumanoidRootPart, from the players' snapshot
--                                        -- (CastFilter) at most CastFilter.ageOf(cfg) old; taken now when cfg is nil
--   NpcCast.floorAt(hit)                 -- a floor raycast's hit as a floor point, or nil (a Seat is not a floor)
--   NpcCast.floorUnder(p, above, cfg)    -- the floor under a point (cfg.FloorExclude ignored, a Seat not a floor), or nil
--   NpcCast.castFixed(from, dir, cfg, respectCanCollide) -- a raycast past cfg.FloorExclude, every NPC body folder
--                                        -- (cfg.BodyFolders), every player's character and any other body it meets
--                                        -- (cast again without it), or nil
--   NpcCast.castBlock(cf, size, dir, cfg) -- castFixed's rule for a box swept along dir, respecting CanCollide
--   NpcCast.clear(p, cfg, room, pastPlayers) -- whether a body can stand at p (a floor point): no collidable part but
--                                        -- the caller's NPCs (and players' characters when pastPlayers) in a box room
--                                        -- wide (StandRoom when nil) from StandStep over the floor to AgentHeight,
--                                        -- square to the frame p stands on (bodyBox)
--   NpcCast.turnAt(p, cfg) -> number     -- the turn (radians about world +Y) of the frame floor point p stands on:
--                                        -- turnWith over cfg.StandFrames and the building frame's module (FrameLazy)
--   NpcCast.turnWith(p, sfs, frames)     -- turnAt's rule (pure): the yaw (frames.yawRadians) of the first StandFrame
--                                        -- sf of sfs where p's height is within sf.Low to sf.High (a landing frame's
--                                        -- floors) and its plate point (frames.worldToPlate) inside sf.Plate
--                                        -- { x0, y0, x1, y1 }; else 0 (the site's, unturned), and 0 for a nil sfs
--                                        -- (a cfg without StandFrames)
--   NpcCast.bodyBox(p, cfg) -> CFrame    -- the box of a body standing at floor point p, its middle from StandStep over
--                                        -- the floor to AgentHeight, turned by turnAt(p, cfg): square to the Building's
--                                        -- walls on its floors; at turn 0 exactly CFrame.new(that middle)
--   NpcCast.legClear(from, goal, cfg)   -- whether a body walks straight from floor point from to goal: castBlock of
--                                        -- bodyBox(from) 2 * AgentRadius wide, StandStep over the floor to AgentHeight,
--                                        -- along the flat way to goal
--   NpcCast.stepClear(from, points, cfg) -- whether a body walks straight from floor point from through points in turn
--                                        -- (a lift car's step: Lifts' stepOut, stepIn): castBlock of a body's box
--                                        -- (bodyBox at each leg's start, StandRoom wide, as stageFor's way in) along
--                                        -- each leg's flat way, against the fixed geometry
--   NpcCast.legQueries(cfg, pathTo)      -- NpcPlan.finalLeg's queries: floorUnder from AgentHeight / 2 over a point,
--                                        -- legClear, and the caller's pathTo
--   NpcCast.sees(seat, p, cfg)           -- whether nothing tall stands between seat and p, at a standing body's middle
--   NpcCast.fits(p, refY, cfg)           -- whether a steered target p has room on a floor within StandStep of refY
--   NpcCast.fitsWith(p, refY, cfg, floorOf, roomAt) -- fits' rule over its floor and room queries (pure)
--
-- What the casts and a box query past players see past is CastFilter's: one players' snapshot shared by every walker
-- and one filter per cfg and snapshot, so a cast builds no filter of its own and, with the body folders excluded up
-- front, a cast past bodies is one cast unless it meets a body outside them (a character newer than the snapshot).
-- Each raycast counts as raycasts and each box query as overlaps (WalkStats). Outside Roblox (the offline tests)
-- fitsWith and turnWith run as they are, and bodyBox and castBlock only over stand-ins for the Roblox API
-- (studio/npc/tests/castturn.luau's): the services are got when a query runs, and the building frame's module at the
-- first turnAt with StandFrames (FrameLazy), never at load.
-- Mirror of studio/npc/NpcCast.luau in the project folder.
local CastFilter = require("./CastFilter")
local FrameLazy = require("./FrameLazy")
local NpcBody = require("./NpcBody")
local NpcPlan = require("./NpcPlan")
local WalkStats = require("./WalkStats")

local NpcCast = {}

type Cfg = NpcBody.Cfg

-- a point with X, Y and Z: a Vector3, or a plain table in the offline tests (NpcPlan's)
export type Point = NpcPlan.Point

-- a frame a body's box stands square to on its floors (one of cfg.StandFrames: Kit.Npc.StandFrames, a lift floor
-- frame's): Frame (a BuildingFrame.Frame); Low and High, the world heights its floors' places lie between; Plate, the
-- extent { x0, y0, x1, y1 } in its plan terms that it turns
export type StandFrame = {
	Frame: { plateX: number, plateY: number, siteX: number, siteY: number, yaw: number, y0: number },
	Low: number,
	High: number,
	Plate: { number },
}

-- the building frame's conversions turnWith reads (the BuildingFrame module)
export type Frames = FrameLazy.BuildingFrameApi

-- the instance names and classes these queries read
local NAMES = table.freeze({
	Seat = "Seat", -- a class name (IsA)
	Model = "Model", -- a class name (FindFirstAncestorWhichIsA)
	Humanoid = "Humanoid", -- a class name (FindFirstChildOfClass)
})

function NpcCast.playerRoots(cfg: Cfg?): { BasePart }
	return CastFilter.playerRoots(if cfg ~= nil then CastFilter.ageOf(cfg) else 0)
end

-- a floor raycast's hit as a floor point: a Seat is not a floor
local function floorAt(hit: RaycastResult?): Vector3?
	if hit ~= nil and not hit.Instance:IsA(NAMES.Seat) then
		return hit.Position
	end
	return nil
end
NpcCast.floorAt = floorAt

function NpcCast.floorUnder(p: Vector3, above: number, cfg: Cfg): Vector3?
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = cfg.FloorExclude
	WalkStats.stats.raycasts += 1
	local down = Vector3.new(0, -(above + cfg.FloorProbe), 0)
	return floorAt(workspace:Raycast(p + Vector3.new(0, above, 0), down, rayParams))
end

-- the body (a model with a Humanoid: a player's character or an NPC) a part belongs to, or nil
local function bodyOf(part: Instance): Model?
	local m = part:FindFirstAncestorWhichIsA(NAMES.Model)
	while m ~= nil do
		if m:FindFirstChildOfClass(NAMES.Humanoid) ~= nil then
			return m :: Model
		end
		m = m:FindFirstAncestorWhichIsA(NAMES.Model)
	end
	return nil
end

-- a cast that sees the fixed geometry alone: past cfg.FloorExclude, every NPC body folder, every player's character
-- (CastFilter.rayParams) and any other body it meets (cast again without it, on a copy of the shared filter), so what
-- floorBy keeps does not depend on who was by the seat when it was found
local function castPast(cfg: Cfg, respectCanCollide: boolean, cast: (RaycastParams) -> RaycastResult?): RaycastResult?
	WalkStats.stats.raycasts += 1
	local hit = cast(CastFilter.rayParams(cfg, respectCanCollide))
	local body = if hit ~= nil then bodyOf(hit.Instance) else nil
	if body == nil then
		return hit
	end
	local skip = table.clone(CastFilter.pastBodies(cfg))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = respectCanCollide
	local met: Model = body
	while true do
		table.insert(skip, met)
		params.FilterDescendantsInstances = skip
		WalkStats.stats.raycasts += 1
		local again = cast(params)
		local other = if again ~= nil then bodyOf(again.Instance) else nil
		if other == nil then
			return again
		end
		met = other
	end
end

function NpcCast.castFixed(from: Vector3, dir: Vector3, cfg: Cfg, respectCanCollide: boolean): RaycastResult?
	return castPast(cfg, respectCanCollide, function(params: RaycastParams): RaycastResult?
		return workspace:Raycast(from, dir, params)
	end)
end

function NpcCast.castBlock(cf: CFrame, size: Vector3, dir: Vector3, cfg: Cfg): RaycastResult?
	return castPast(cfg, true, function(params: RaycastParams): RaycastResult?
		return workspace:Blockcast(cf, size, dir, params)
	end)
end

-- a box query's params: past cfg.FloorExclude, and every player's character when isPastPlayers (CastFilter's, shared)
local function boxParams(cfg: Cfg, isPastPlayers: boolean?): OverlapParams
	if isPastPlayers == true then
		return CastFilter.overlapParams(cfg)
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = cfg.FloorExclude
	params.RespectCanCollide = true
	return params
end

function NpcCast.turnWith(p: Point, sfs: { StandFrame }?, frames: Frames): number
	if sfs == nil then
		return 0
	end
	for _, sf in sfs do
		if p.Y >= sf.Low and p.Y <= sf.High then
			local x, y = frames.worldToPlate(sf.Frame, p.X, p.Y, p.Z)
			local r = sf.Plate
			if x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] then
				return frames.yawRadians(sf.Frame)
			end
		end
	end
	return 0
end

function NpcCast.turnAt(p: Point, cfg: Cfg): number
	local sfs: { StandFrame }? = cfg.StandFrames
	if sfs == nil then
		return 0
	end
	return NpcCast.turnWith(p, sfs, FrameLazy.get())
end

function NpcCast.bodyBox(p: Vector3, cfg: Cfg): CFrame
	local h = cfg.AgentHeight - cfg.StandStep
	local box = CFrame.new(p + Vector3.new(0, cfg.StandStep + h / 2, 0))
	local turn = NpcCast.turnAt(p, cfg)
	return if turn == 0 then box else box * CFrame.Angles(0, turn, 0)
end

function NpcCast.clear(p: Vector3, cfg: Cfg, room: number?, isPastPlayers: boolean?): boolean
	local side: number = if room ~= nil then room else cfg.StandRoom
	local params = boxParams(cfg, isPastPlayers)
	local h = cfg.AgentHeight - cfg.StandStep
	WalkStats.stats.overlaps += 1
	return #workspace:GetPartBoundsInBox(NpcCast.bodyBox(p, cfg), Vector3.new(side, h, side), params) == 0
end

function NpcCast.legClear(from: Point, goal: Point, cfg: Cfg): boolean
	local a, b = from :: Vector3, goal :: Vector3
	local w = 2 * cfg.AgentRadius
	local size = Vector3.new(w, cfg.AgentHeight - cfg.StandStep, w)
	return NpcCast.castBlock(NpcCast.bodyBox(a, cfg), size, Vector3.new(b.X - a.X, 0, b.Z - a.Z), cfg) == nil
end

function NpcCast.stepClear(from: Point, points: { Point }, cfg: Cfg): boolean
	local size = Vector3.new(cfg.StandRoom, cfg.AgentHeight - cfg.StandStep, cfg.StandRoom)
	local a = from :: Vector3
	for _, p in points do
		local b = p :: Vector3
		if NpcCast.castBlock(NpcCast.bodyBox(a, cfg), size, Vector3.new(b.X - a.X, 0, b.Z - a.Z), cfg) ~= nil then
			return false
		end
		a = b
	end
	return true
end

function NpcCast.legQueries<W, P>(cfg: Cfg, pathTo: (Point) -> ({ W }?, P?)): NpcPlan.LegQueries<W, P>
	return {
		floorOf = function(x: number, y: number, z: number): Point?
			return NpcCast.floorUnder(Vector3.new(x, y, z), cfg.AgentHeight / 2, cfg)
		end,
		legClear = function(from: Point, goal: Point): boolean
			return NpcCast.legClear(from, goal, cfg)
		end,
		pathTo = pathTo,
	}
end

-- whether nothing tall (a wall, glass, a column) stands between seat and p (a floor point), at the height of a standing
-- body's middle: a point behind a booth against the glass is outside the building
function NpcCast.sees(seat: BasePart, p: Vector3, cfg: Cfg): boolean
	local up = Vector3.new(0, cfg.AgentHeight / 2, 0)
	local from = seat.Position + up
	return NpcCast.castFixed(from, p + up - from, cfg, true) == nil
end

-- whether a steered target p has room on a floor near refY (the plain point's floor height): the floor under it (cast
-- from AgentHeight / 2 over refY: not a Seat), within StandStep of refY (not a table top or the next level), with a
-- box clear of the fixed geometry there (players' characters passed: they move): Manners.Room wide with manners (a
-- body's width and a margin: a step aside lasts a moment, and a walk that finds no path from a pocket steps out of
-- it), else the path agent's 2 * AgentRadius (a player sidestep in a cfg without manners). A sidestep or a lane into a
-- gap narrower than that (between the hall's vase plinths, the strip behind them, behind a guard) is refused
function NpcCast.fits(p: Vector3, refY: number, cfg: Cfg): boolean
	return NpcCast.fitsWith(p, refY, cfg, function(x: number, y: number, z: number): Point?
		return NpcCast.floorUnder(Vector3.new(x, y, z), cfg.AgentHeight / 2, cfg)
	end, function(f: Point, room: number): boolean
		return NpcCast.clear(f :: Vector3, cfg, room, true)
	end)
end

-- fits' rule over its two queries (pure, for the offline tests): floorOf(x, y, z), the floor point under (x, z) cast
-- from over height y, or nil; roomAt(f, room), whether a box room wide at floor point f is clear
function NpcCast.fitsWith(
	p: Point,
	refY: number,
	cfg: Cfg,
	floorOf: (number, number, number) -> Point?,
	roomAt: (Point, number) -> boolean
): boolean
	local f = floorOf(p.X, refY, p.Z)
	local room = if cfg.Manners ~= nil then cfg.Manners.Room else 2 * cfg.AgentRadius
	return f ~= nil and math.abs(f.Y - refY) <= cfg.StandStep and roomAt(f, room)
end

return table.freeze(NpcCast)
