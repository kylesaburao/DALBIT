--!strict
-- What NPC walking's queries (NpcCast) see past: one snapshot of the players' characters and roots, shared by every
-- walker, and each cfg's filter lists and query params built from it, so a walker's sight rays, side probes and room
-- checks gather no players and build no filter of their own. NpcCast reads it; it knows no place or Kit: values come
-- from cfg (NpcBody's Cfg with NpcCast's fields).
--
--   CastFilter.ageOf(cfg)                 -- how old a snapshot cfg's queries take (pure): Manners.SenseTick for a cfg
--                                         -- with manners, else Tick, else 0 (one built for each query)
--   CastFilter.fresh(at, now, age)        -- whether a snapshot taken at at still serves at now (pure)
--   CastFilter.join(lists)                -- the lists' items in order, as one new list (pure)
--   CastFilter.playerRoots(age)           -- every player character's HumanoidRootPart, from a snapshot at most age old
--   CastFilter.pastBodies(cfg)            -- cfg.FloorExclude, every NPC body folder (cfg.BodyFolders, the Workspace
--                                         -- folders found by name; none when nil) and every player's character
--   CastFilter.pastPlayers(cfg)           -- cfg.FloorExclude and every player's character
--   CastFilter.rayParams(cfg, respectCanCollide) -- RaycastParams excluding pastBodies(cfg)
--   CastFilter.overlapParams(cfg)         -- OverlapParams excluding pastPlayers(cfg), respecting CanCollide
--
-- The players' snapshot is taken again when a query wants one younger than it holds (ageOf), and a cfg's lists and
-- params are built again with each new snapshot, so cfg.FloorExclude and the body folders are read at most a snapshot
-- old. A query taking no snapshot age (0: playerRoots without a cfg, a bare sight cfg) builds its own and leaves the
-- shared one as it was, so it never makes the walkers' filters rebuild. The lists and params are shared: a caller
-- copies a list before it adds to it, and never changes the params.
-- A character or folder newer than the snapshot is not in it; NpcCast.castFixed casts again past any body its ray
-- meets, so it still sees the fixed geometry alone. Roots are kept as parts: a caller reads their live Position.
-- Shared state (owner: this module): the players' snapshot, and each cfg's lists and params (weak-keyed by cfg).
-- Outside Roblox (the offline tests) ageOf, fresh and join run as they are, and rayParams only over stand-ins for the
-- Roblox API (studio/npc/tests/castturn.luau's): the services are got when a query runs.
local NpcBody = require("./NpcBody")

local CastFilter = {}

type Cfg = NpcBody.Cfg

-- the players' snapshot: when it was taken (os.clock), their characters and those characters' root parts
export type Snapshot = { at: number, characters: { Instance }, roots: { BasePart } }

-- a cfg's lists and params, built from the snapshot taken at at
type Filters = {
	at: number,
	bodies: { Instance },
	players: { Instance },
	ray: { [boolean]: RaycastParams },
	overlap: OverlapParams?,
}

local NAMES = table.freeze({
	Players = "Players",
	Root = "HumanoidRootPart",
	Part = "BasePart", -- a class name (IsA)
})

local snapshot: Snapshot = { at = -math.huge, characters = {}, roots = {} }
local byCfg: { [Cfg]: Filters } = {}
setmetatable(byCfg, { __mode = "k" })

function CastFilter.ageOf(cfg: { [string]: any }): number
	local manners = cfg.Manners
	if manners ~= nil and manners.SenseTick ~= nil then
		return manners.SenseTick
	elseif cfg.Tick ~= nil then
		return cfg.Tick
	end
	return 0
end

function CastFilter.fresh(at: number, now: number, age: number): boolean
	return now - at < age
end

function CastFilter.join<T>(lists: { { T } }): { T }
	local out: { T } = {}
	for _, list in lists do
		for _, item in list do
			table.insert(out, item)
		end
	end
	return out
end

-- the players' snapshot, taken again when the one held is age old or more; kept as the shared one unless age is 0
local function players(age: number): Snapshot
	local now = os.clock()
	if CastFilter.fresh(snapshot.at, now, age) then
		return snapshot
	end
	local characters: { Instance }, roots: { BasePart } = {}, {}
	for _, player in (game:GetService(NAMES.Players) :: Players):GetPlayers() do
		local character = player.Character
		if character ~= nil then
			table.insert(characters, character)
			local root = character:FindFirstChild(NAMES.Root)
			if root ~= nil and root:IsA(NAMES.Part) then
				table.insert(roots, root :: BasePart)
			end
		end
	end
	local taken = { at = now, characters = characters, roots = roots }
	if age > 0 then
		snapshot = taken
	end
	return taken
end

function CastFilter.playerRoots(age: number): { BasePart }
	return players(age).roots
end

-- the NPC body folders cfg names that stand in the Workspace now
local function folders(cfg: Cfg): { Instance }
	local out: { Instance } = {}
	local names: { string }? = cfg.BodyFolders
	if names ~= nil then
		for _, name in names do
			local folder = workspace:FindFirstChild(name)
			if folder ~= nil then
				table.insert(out, folder)
			end
		end
	end
	return out
end

-- cfg's lists and params for the current snapshot, built again with each new one
local function filtersOf(cfg: Cfg): Filters
	local s = players(CastFilter.ageOf(cfg))
	local f = byCfg[cfg]
	if f ~= nil and f.at == s.at then
		return f
	end
	local exclude: { Instance } = cfg.FloorExclude
	f = {
		at = s.at,
		bodies = CastFilter.join({ exclude, folders(cfg), s.characters }),
		players = CastFilter.join({ exclude, s.characters }),
		ray = {},
		overlap = nil,
	}
	byCfg[cfg] = f
	return f
end

function CastFilter.pastBodies(cfg: Cfg): { Instance }
	return filtersOf(cfg).bodies
end

function CastFilter.pastPlayers(cfg: Cfg): { Instance }
	return filtersOf(cfg).players
end

function CastFilter.rayParams(cfg: Cfg, respectCanCollide: boolean): RaycastParams
	local f = filtersOf(cfg)
	local kept: RaycastParams? = f.ray[respectCanCollide]
	if kept ~= nil then
		return kept
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = respectCanCollide
	params.FilterDescendantsInstances = f.bodies
	f.ray[respectCanCollide] = params
	return params
end

function CastFilter.overlapParams(cfg: Cfg): OverlapParams
	local f = filtersOf(cfg)
	local kept = f.overlap
	if kept ~= nil then
		return kept
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = f.players
	f.overlap = params
	return params
end

return table.freeze(CastFilter)
