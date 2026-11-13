--!strict
-- What a walker with manners senses (NpcWalk's header, Manners): the bodies near it, the crowd zones it may stand in,
-- the free width either side of it and whether a straight way is clear. NpcWalk's steering and NpcParty's formation
-- read it; NpcManners decides from what it measures. It knows no place or Kit: values come from cfg and M (cfg.Manners,
-- Kit.Npc.Manners).
--
--   NpcSense.setWalking(model, on)       -- model is (on true) or is no longer (false) a walker in a walkTo: walkers are
--                                        -- seen beside the tagged bodies
--   NpcSense.nearBodies(cfg, M, self, p) -- the bodies (NpcSense.Body) within Look of p on its level (within
--                                        -- AgentHeight), but self
--   NpcSense.bodies(npc)                 -- where every other body stands: the tagged bodies and walkers (for a cfg with
--                                        -- Manners), else the bodies in cfg.CrowdFolders (for a cfg that names them: a
--                                        -- show venue's), and the players' characters, npc's own model left out
--   NpcSense.folderBodies(folders, self) -- where each model with a root in folders stands, self left out
--   NpcSense.crowdZones(M)               -- the crowd zones' boxes (NpcSense.Zone), at most ZoneRefresh old
--   NpcSense.crowdAt(M, p) -> string?    -- the first crowd zone holding world point p (NpcManners.inZone), p taken
--                                        -- into each plate box's frame once (BuildingFrame.toPlate)
--   NpcSense.probe(feet, dir, cfg, M)    -- the free distance from feet along dir (flat, unit) to the first solid
--                                        -- within Probe, past bodies, its box NpcCast.bodyBox's; nil when none
--   NpcSense.clearLine(a, b, cfg, M)     -- whether a body's straight way from feet a to b is clear at Low over them
--   NpcSense.feetOf(npc)                 -- the walker's feet (its floor point)
--   NpcSense.isStill(sat, busy, walking) -- whether a body stands still for the manners (pure): seated, busy, or not a
--                                        -- walker in a walkTo
--
-- The bodies: every model tagged cfg.Tag and every walker in a walkTo, bucketed by Cell once per SenseTick for all
-- walkers, so each walker reads its own cell and the eight round it. Seated bodies (Humanoid.Sit), those with
-- cfg.BusyAttribute set and every body not in a walkTo (a queuer, staff idle on their slots) stand still: such a body
-- does not walk away from a walker, so the manners round it or wait for it, and never follow it when a shove moves it
-- (isStill); cfg.CarryAttribute marks a carrier. The crowd zones (Manners.Crowd) are a box
-- function's box (a plate box on the zone's frame, the Building's, a lift floor's landing frame) or a lift lobby's
-- model's world box (found under Dalbit.Building first, as Lifts.start finds it, else under Workspace), re-read every
-- ZoneRefresh; a zone not built yet is left out until the next read. The building frame's module is required at the
-- first crowdAt (FrameLazy), so this module loads offline.
-- Shared state (owner: this module): the walkers in a walkTo, and the last read of the bodies and of the zones.
-- Mirror of studio/npc/NpcSense.luau in the project folder.
local FrameLazy = require("./FrameLazy")
local NpcBody = require("./NpcBody")
local NpcCast = require("./NpcCast")
local NpcManners = require("./NpcManners")

local NpcSense = {}

type Cfg = NpcBody.Cfg
type Npc = NpcBody.Npc
-- the manners' values (Kit.Npc.Manners)
type Manners = { [string]: any }

-- a body near walkers, as it stood at the last read
export type Body = {
	model: Model,
	x: number,
	y: number,
	z: number,
	vx: number,
	vz: number,
	still: boolean,
	carry: boolean,
}

-- a crowd zone's box: its corners { X, Y, Z } in plate terms (plan x, y, z) on frame (a BuildingFrame.Frame) when it
-- has one, else in world terms
export type Corner = { X: number, Y: number, Z: number }
export type Zone = { name: string, frame: FrameLazy.Frame?, min: Corner, max: Corner }

local NAMES = table.freeze({
	CollectionService = "CollectionService",
	Root = "HumanoidRootPart",
	Model = "Model", -- a class name (IsA)
	Part = "BasePart", -- a class name (IsA)
	Humanoid = "Humanoid", -- a class name (FindFirstChildOfClass)
	PathSep = ".",
})

-- where Lifts.start finds a lift lobby first (Kit.Lifts.Floors' paths are relative to it), else under Workspace
local BUILDING = table.freeze({ "Dalbit", "Building" })

-- the models of the walkers in a walkTo now: seen by every walker's manners beside the tagged bodies
local walking: { [Model]: boolean } = {}
-- the bodies near walkers, in cells Manners.Cell wide; read once per SenseTick for every walker
local near: { at: number, cells: { [string]: { Body } } } = { at = -math.huge, cells = {} }
-- the crowd zones' world boxes; read once per ZoneRefresh
local zones: { at: number, list: { Zone } } = { at = -math.huge, list = {} }
-- an empty cell, read where a cell has no bodies
local NONE: { Body } = table.freeze({})

local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

function NpcSense.setWalking(model: Model, on: boolean)
	if on then
		walking[model] = true
	else
		walking[model] = nil
	end
end

function NpcSense.isStill(sat: boolean, busy: boolean, isWalking: boolean): boolean
	return sat or busy or not isWalking
end

local function cellKey(cx: number, cz: number): string
	return cx .. "," .. cz
end

-- one body into cells, once (seen), when it is a model with a root and a Humanoid
local function addBody(
	cells: { [string]: { Body } },
	seen: { [Instance]: boolean },
	model: Instance,
	cfg: Cfg,
	M: Manners
)
	if seen[model] or not model:IsA(NAMES.Model) then
		return
	end
	seen[model] = true
	local root = model:FindFirstChild(NAMES.Root)
	local h = model:FindFirstChildOfClass(NAMES.Humanoid)
	if root == nil or h == nil or not root:IsA(NAMES.Part) then
		return
	end
	local part = root :: BasePart
	local p, v = part.Position, part.AssemblyLinearVelocity
	local key = cellKey(math.floor(p.X / M.Cell), math.floor(p.Z / M.Cell))
	local list = cells[key]
	if list == nil then
		list = {}
		cells[key] = list
	end
	table.insert(list, {
		model = model :: Model,
		x = p.X,
		y = p.Y,
		z = p.Z,
		vx = v.X,
		vz = v.Z,
		still = NpcSense.isStill(
			(h :: Humanoid).Sit,
			model:GetAttribute(cfg.BusyAttribute) == true,
			walking[model :: Model] == true
		),
		carry = model:GetAttribute(cfg.CarryAttribute) == true,
	})
end

-- every tagged body and walker by cell, as they stood at the last read (at most SenseTick old)
local function bodyCells(cfg: Cfg, M: Manners): { [string]: { Body } }
	local now = os.clock()
	if now - near.at < M.SenseTick then
		return near.cells
	end
	near.at = now
	local cells: { [string]: { Body } } = {}
	local seen: { [Instance]: boolean } = {}
	if cfg.Tag ~= nil then
		local tagged = game:GetService(NAMES.CollectionService) :: CollectionService
		for _, model in tagged:GetTagged(cfg.Tag) do
			addBody(cells, seen, model, cfg, M)
		end
	end
	for model in walking do
		addBody(cells, seen, model, cfg, M)
	end
	near.cells = cells
	return cells
end

function NpcSense.nearBodies(cfg: Cfg, M: Manners, self: Model, p: Vector3): { Body }
	local cells = bodyCells(cfg, M)
	local cx, cz = math.floor(p.X / M.Cell), math.floor(p.Z / M.Cell)
	local out = {}
	for i = -1, 1 do
		for j = -1, 1 do
			local list = cells[cellKey(cx + i, cz + j)]
			local here: { Body } = if list ~= nil then list else NONE
			for _, b in here do
				local dx, dz = b.x - p.X, b.z - p.Z
				if
					b.model ~= self
					and math.abs(b.y - p.Y) < cfg.AgentHeight
					and dx * dx + dz * dz < M.Look * M.Look
				then
					table.insert(out, b)
				end
			end
		end
	end
	return out
end

function NpcSense.folderBodies(folders: { Instance }, self: Instance): { Vector3 }
	local out = {}
	for _, folder in folders do
		for _, model in folder:GetChildren() do
			local root = if model ~= self then model:FindFirstChild(NAMES.Root) else nil
			if root ~= nil and root:IsA(NAMES.Part) then
				table.insert(out, (root :: BasePart).Position)
			end
		end
	end
	return out
end

function NpcSense.bodies(npc: Npc): { Vector3 }
	local cfg = npc.cfg
	local out = {}
	if cfg.Manners ~= nil then
		for _, list in bodyCells(cfg, cfg.Manners) do
			for _, b in list do
				if b.model ~= npc.model then
					table.insert(out, Vector3.new(b.x, b.y, b.z))
				end
			end
		end
	elseif cfg.CrowdFolders ~= nil then
		out = NpcSense.folderBodies(cfg.CrowdFolders, npc.model)
	end
	for _, root in NpcCast.playerRoots(cfg) do
		table.insert(out, root.Position)
	end
	return out
end

local function findPath(root: Instance?, names: { string }): Instance?
	local node = root
	for _, name in names do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	return node
end

-- a model's world box (min, max): the corners of its bounding box
local function boxOf(model: Model): (Vector3, Vector3)
	local cf, size = model:GetBoundingBox()
	local lo, hi = cf.Position, cf.Position
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local c = cf:PointToWorldSpace(Vector3.new(sx * size.X, sy * size.Y, sz * size.Z) / 2)
				lo, hi = lo:Min(c), hi:Max(c)
			end
		end
	end
	return lo, hi
end

-- a world point as a box corner
local function corner(v: Vector3): Corner
	return { X = v.X, Y = v.Y, Z = v.Z }
end

-- one crowd zone's box (a box function's, or its lift lobby's model's), or nil when it is not built yet
local function zoneBox(z: { [string]: any }): (Corner?, Corner?)
	if z.box ~= nil then
		return z.box()
	end
	local names = string.split(z.lobby, NAMES.PathSep)
	local model = findPath(findPath(workspace, BUILDING), names)
	if model == nil then
		model = findPath(workspace, names)
	end
	if model ~= nil and model:IsA(NAMES.Model) then
		local lo, hi = boxOf(model :: Model)
		return corner(lo), corner(hi)
	end
	return nil, nil
end

function NpcSense.crowdZones(M: Manners): { Zone }
	local now = os.clock()
	if now - zones.at < M.ZoneRefresh then
		return zones.list
	end
	zones.at = now
	local list = {}
	for _, z in M.Crowd do
		local ok, lo, hi = pcall(zoneBox, z)
		if ok and lo ~= nil and hi ~= nil then
			table.insert(list, { name = z.name, frame = if z.box ~= nil then z.frame else nil, min = lo, max = hi })
		end
	end
	zones.list = list
	return list
end

function NpcSense.crowdAt(M: Manners, p: Vector3): string?
	local frames = FrameLazy.get()
	local plates: { [FrameLazy.Frame]: Corner } = {}
	return NpcManners.inZone(NpcSense.crowdZones(M), corner(p), function(frame: FrameLazy.Frame): Corner
		local c = plates[frame]
		if c == nil then
			local x, y, z = frames.toPlate(frame, p)
			c = { X = x, Y = y, Z = z }
			plates[frame] = c
		end
		return c
	end)
end

-- the free distance from feet (a body's floor point) along dir (flat, unit) to the first solid within Probe, past
-- bodies: a column ProbeWidth across, from StandStep over the feet to AgentHeight (NpcCast.bodyBox's box, square to the
-- frame the feet stand on), swept sideways, so the low furniture a body's middle passes over (table tops, the hall's
-- vase plinths, benches) counts as well as walls; nil when none
function NpcSense.probe(feet: Vector3, dir: Vector3, cfg: Cfg, M: Manners): number?
	local h = cfg.AgentHeight - cfg.StandStep
	local box = NpcCast.bodyBox(feet, cfg)
	local hit = NpcCast.castBlock(box, Vector3.new(M.ProbeWidth, h, M.ProbeWidth), dir * M.Probe, cfg)
	return if hit ~= nil then (flat(hit.Position) - flat(feet)).Magnitude else nil
end

-- whether a body's straight way from feet a to b (floor points) is clear at Low over them (a table top's middle: the
-- tables, plinths and benches a body's middle passes over, which a ray at its root's height clears), past bodies,
-- respecting CanCollide
function NpcSense.clearLine(a: Vector3, b: Vector3, cfg: Cfg, M: Manners): boolean
	local up = Vector3.new(0, M.Low, 0)
	return NpcCast.castFixed(a + up, b - a, cfg, true) == nil
end

function NpcSense.feetOf(npc: Npc): Vector3
	return npc.root.Position - Vector3.new(0, NpcBody.rootHeight(npc), 0)
end

return table.freeze(NpcSense)
