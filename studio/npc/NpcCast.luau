--!strict
-- NPC walking's queries against the place (NpcWalk's raycasts and box checks): the floor under a point, whether a body
-- has room at a point, whether a way is in sight, each against the fixed geometry, so what they answer does not depend
-- on who stands by. NpcWalk re-exports the public names (its header lists them); NpcSense, NpcApproach and NpcParty
-- build on them. It knows no place or Kit: values come from cfg (NpcWalk's cfg).
--
--   NpcCast.playerRoots()                -- every player character's HumanoidRootPart
--   NpcCast.floorAt(hit)                 -- a floor raycast's hit as a floor point, or nil (a Seat is not a floor)
--   NpcCast.floorUnder(p, above, cfg)    -- the floor under a point (cfg.FloorExclude ignored, a Seat not a floor), or nil
--   NpcCast.castFixed(from, dir, cfg, respectCanCollide) -- a raycast past cfg.FloorExclude, every player's character
--                                        -- and any other body it meets (cast again without it), or nil
--   NpcCast.castBlock(cf, size, dir, cfg) -- castFixed's rule for a box swept along dir, respecting CanCollide
--   NpcCast.clear(p, cfg, room, pastPlayers) -- whether a body can stand at p (a floor point): no collidable part but
--                                        -- the caller's NPCs (and players' characters when pastPlayers) in a box room
--                                        -- wide (StandRoom when nil) from StandStep over the floor to AgentHeight
--   NpcCast.sees(seat, p, cfg)           -- whether nothing tall stands between seat and p, at a standing body's middle
--   NpcCast.fits(p, refY, cfg)           -- whether a steered target p has room on a floor within StandStep of refY
--   NpcCast.fitsWith(p, refY, cfg, floorOf, roomAt) -- fits' rule over its floor and room queries (pure)
--
-- Each raycast counts as raycasts and each box query as overlaps (WalkStats). Outside Roblox (the offline tests) only
-- fitsWith runs: the services are got when a query runs, never at load.
-- Mirror of studio/npc/NpcCast.luau in the project folder.
local NpcBody = require("./NpcBody")
local WalkStats = require("./WalkStats")

local NpcCast = {}

type Cfg = NpcBody.Cfg

-- a point with X, Y and Z: a Vector3, or a plain table in the offline tests
export type Point = Vector3 | { X: number, Y: number, Z: number }

-- the instance names and classes these queries read
local NAMES = table.freeze({
	Players = "Players",
	Root = "HumanoidRootPart",
	Seat = "Seat", -- a class name (IsA)
	Part = "BasePart", -- a class name (IsA)
	Model = "Model", -- a class name (FindFirstAncestorWhichIsA)
	Humanoid = "Humanoid", -- a class name (FindFirstChildOfClass)
})

local function players(): Players
	return game:GetService(NAMES.Players) :: Players
end

function NpcCast.playerRoots(): { BasePart }
	local out: { BasePart } = {}
	for _, p in players():GetPlayers() do
		local character = p.Character
		local root = if character ~= nil then character:FindFirstChild(NAMES.Root) else nil
		if root ~= nil and root:IsA(NAMES.Part) then
			table.insert(out, root :: BasePart)
		end
	end
	return out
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

-- cfg.FloorExclude and every player's character
local function pastPlayers(cfg: Cfg): { Instance }
	local skip = table.clone(cfg.FloorExclude) :: { Instance }
	for _, player in players():GetPlayers() do
		if player.Character ~= nil then
			table.insert(skip, player.Character)
		end
	end
	return skip
end

-- a cast that sees the fixed geometry alone: past cfg.FloorExclude, every player's character and any other body it
-- meets (cast again without it), so what floorBy keeps does not depend on who was by the seat when it was found
local function castPast(cfg: Cfg, respectCanCollide: boolean, cast: (RaycastParams) -> RaycastResult?): RaycastResult?
	local skip = pastPlayers(cfg)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = respectCanCollide
	while true do
		params.FilterDescendantsInstances = skip
		WalkStats.stats.raycasts += 1
		local hit = cast(params)
		local body = if hit ~= nil then bodyOf(hit.Instance) else nil
		if body == nil then
			return hit
		end
		table.insert(skip, body)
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

function NpcCast.clear(p: Vector3, cfg: Cfg, room: number?, isPastPlayers: boolean?): boolean
	local side: number = if room ~= nil then room else cfg.StandRoom
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if isPastPlayers then pastPlayers(cfg) else cfg.FloorExclude
	params.RespectCanCollide = true
	local h = cfg.AgentHeight - cfg.StandStep
	local box = CFrame.new(p + Vector3.new(0, cfg.StandStep + h / 2, 0))
	WalkStats.stats.overlaps += 1
	return #workspace:GetPartBoundsInBox(box, Vector3.new(side, h, side), params) == 0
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
