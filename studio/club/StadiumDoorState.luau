--!strict
-- The stadium's sliding doors on the server (brief 65 answer 1): one door per entrance, its motion replicated, as the
-- lifts' doors are (Dispatch's DoorsOpening and DoorsClosing, read by every client). Runtime glue over the pure
-- StadiumDoorRules and StadiumDoorLeaves; values Kit.StadiumDoors.
--
--   StadiumDoorState.start(owner)
--       -- for the door Script owner, until it goes (its Destroying: every connection cut, the folder destroyed):
--       --   the leaves: every model tagged StadiumDoorNames.Tag now and as each arrives or goes (CollectionService),
--       --   read by StadiumDoorLeaves.read and grouped by its Entrance (a leaf with a missing or mistyped attribute is
--       --   warned once and left out); the server never moves a leaf, so its built open pose is what the server's
--       --   NPCs and navmesh meet, and each client slides it (StadiumDoorClient);
--       --   the state: ReplicatedStorage.<StadiumDoorNames.Folder>, one Configuration per entrance named by its Entrance,
--       --   with the door's Motion, From and Start (workspace:GetServerTimeNow()) and the entrance's Centre
--       --   (StadiumDoorNames.State), set when the entrance is first found (shut) and whenever its motion turns;
--       --   the approach: every Kit.StadiumDoors.Scan seconds each entrance's door steps (StadiumDoorRules.step) with the
--       --   distance of the nearest player's character (its PrimaryPart) from the entrance's centre, the server's own
--       --   reading, and whether a crowd NPC holds it (StadiumDoorHolds.held); a hold turning steps the door at once.
--       -- With no leaves yet (they come with the Rust Stadium) it warns once and idles until they arrive.
-- ModuleScript at ServerScriptService.DalbitClub.StadiumDoorState, started by the Script StadiumDoors beside it. Mirror
-- of studio/club/StadiumDoorState.luau in the project folder. Its rule and discovery are tested by
-- studio/club/tests/stadiumdoors.luau.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ClubLifeNames = require("./ClubLifeNames")
local Holds = require("./StadiumDoorHolds")

local M = ClubLifeNames.Module

-- the other folders' modules: each one's type from its fixed location (never run), found by name and cast to it
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type DoorNames = typeof(require(ReplicatedStorage.DalbitClub.StadiumDoorNames))
type DoorRules = typeof(require(ReplicatedStorage.DalbitClub.StadiumDoorRules))
type DoorLeaves = typeof(require(ReplicatedStorage.DalbitClub.StadiumDoorLeaves))
type ClubWarn = typeof(require(ReplicatedStorage.DalbitClub.ClubWarn))

local Kit = require(ServerStorage:WaitForChild(M.DalbitBuild):WaitForChild(M.Kit)) :: Kit
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local Names = require(Shared:WaitForChild(M.StadiumDoorNames)) :: DoorNames
local Rules = require(Shared:WaitForChild(M.StadiumDoorRules)) :: DoorRules
local Leaves = require(Shared:WaitForChild(M.StadiumDoorLeaves)) :: DoorLeaves
local ClubWarn = require(Shared:WaitForChild(M.ClubWarn)) :: ClubWarn

local STATE, CLASS = Names.State, Names.Class
local V = Kit.StadiumDoors
local MODULE = "StadiumDoorState"
local CFRAME = "CFrame" -- a pivot attribute's typeof

local REASON = table.freeze({
	NoLeaves = "no stadium door leaves yet (the Rust Stadium builds them): the doors wait for them",
})

type Point = { x: number, y: number, z: number }
type Door = typeof(Rules.new())

local StadiumDoorState = {}

-- one running door server's parts
type Server = {
	registry: Registry,
	doors: { [string]: Door },
	configs: { [string]: Configuration },
	centres: { [string]: Vector3 },
	nearest: { [string]: number? }, -- each entrance's nearest player at the last scan
	folder: Folder,
	warn: (reason: string, detail: string?) -> (), -- ClubWarn's Warner
}

local function asPivot(v: unknown): CFrame?
	return if typeof(v) == CFRAME then v :: CFrame else nil
end

local function position(pivot: CFrame): Point
	local p = pivot.Position
	return { x = p.X, y = p.Y, z = p.Z }
end

-- the leaves found, by entrance (StadiumDoorLeaves' registry over Instances and CFrames)
local function newRegistry()
	return Leaves.new(position)
end
type Registry = typeof(newRegistry())

-- the entrance's Configuration, made under the folder the first time
local function configOf(s: Server, name: string): Configuration
	local config: Configuration? = s.configs[name]
	if config ~= nil then
		return config
	end
	local made = Instance.new(CLASS.Configuration) :: Configuration
	made.Name = name
	made.Parent = s.folder
	s.configs[name] = made
	return made
end

-- the entrance's door and centre on its Configuration
local function publish(s: Server, name: string)
	local door = s.doors[name]
	local config = configOf(s, name)
	config:SetAttribute(STATE.Motion, door.motion)
	config:SetAttribute(STATE.From, door.from)
	config:SetAttribute(STATE.Start, door.start)
	local centre: Vector3? = s.centres[name]
	if centre ~= nil then
		config:SetAttribute(STATE.Centre, centre)
	end
end

-- the entrance's door at now, published when its motion turns
local function step(s: Server, name: string, now: number)
	local door = s.doors[name]
	if door ~= nil and Rules.step(door, now, s.nearest[name], Holds.held(name), V) then
		publish(s, name)
	end
end

-- the entrance's centre again from the registry (kept when its last leaf has gone)
local function recentre(s: Server, name: string)
	local e = s.registry.entrance(name)
	if e ~= nil then
		s.centres[name] = Vector3.new(e.centre.x, e.centre.y, e.centre.z)
	end
end

local function added(s: Server, leaf: Instance)
	local data, why = Leaves.read(function(key: string): unknown
		return leaf:GetAttribute(key)
	end, asPivot)
	if data == nil then
		s.warn(tostring(why), leaf:GetFullName())
		return
	end
	local name = s.registry.add(leaf, data)
	recentre(s, name)
	if s.doors[name] == nil then
		s.doors[name] = Rules.new()
	end
	publish(s, name)
end

local function removed(s: Server, leaf: Instance)
	local name = s.registry.remove(leaf)
	if name ~= nil and s.doors[name] ~= nil then
		recentre(s, name)
		publish(s, name)
	end
end

-- the players' character roots now, into roots (cleared first)
local function playerRoots(roots: { Vector3 })
	table.clear(roots)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil then
			table.insert(roots, root.Position)
		end
	end
end

-- every entrance's nearest player and door at now
local function scan(s: Server, roots: { Vector3 }, now: number)
	playerRoots(roots)
	for name, centre in s.centres do
		local nearest: number? = nil
		for _, p in roots do
			local d = (p - centre).Magnitude
			if nearest == nil or d < nearest then
				nearest = d
			end
		end
		s.nearest[name] = nearest
		step(s, name, now)
	end
end

function StadiumDoorState.start(owner: Script)
	local folder = Instance.new(CLASS.Folder) :: Folder
	folder.Name = Names.Folder
	folder.Parent = ReplicatedStorage
	local s: Server = {
		registry = newRegistry(),
		doors = {},
		configs = {},
		centres = {},
		nearest = {},
		folder = folder,
		warn = ClubWarn.new(MODULE, warn),
	}
	local connections: { RBXScriptConnection } = {}
	local unlisten = Holds.listen(function(name: string)
		step(s, name, workspace:GetServerTimeNow())
	end)
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(Names.Tag):Connect(function(leaf: Instance)
			added(s, leaf)
		end)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(Names.Tag):Connect(function(leaf: Instance)
			removed(s, leaf)
		end)
	)
	local tagged = CollectionService:GetTagged(Names.Tag)
	if #tagged == 0 then
		s.warn(REASON.NoLeaves)
	end
	for _, leaf in tagged do
		added(s, leaf)
	end
	local roots: { Vector3 } = {}
	local since = 0
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			since += dt
			if since < V.Scan then
				return
			end
			since = 0
			if next(s.centres) ~= nil then
				scan(s, roots, workspace:GetServerTimeNow())
			end
		end)
	)
	table.insert(
		connections,
		owner.Destroying:Connect(function()
			unlisten()
			for _, c in connections do
				c:Disconnect()
			end
			folder:Destroy()
		end)
	)
end

return table.freeze(StadiumDoorState)
