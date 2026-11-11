--!strict
-- The stadium's sliding doors on each client (brief 65 answer 1): every leaf model tagged StadiumDoorNames.Tag slides
-- between its ClosedPivot and OpenPivot by its entrance's replicated motion (the door server's Configuration
-- ReplicatedStorage.<StadiumDoorNames.Folder>.<Entrance>: Motion, From and Start on workspace:GetServerTimeNow()), its
-- pivot ClosedPivot:Lerp(OpenPivot, StadiumDoorRules.ease(the fraction open)). Client-side CFrames only (no tween on the
-- server, no constraint), so nothing replicates and each leaf stays anchored where the server built it, open.
--   A leaf that streams in (the tag's instance-added) takes its entrance's pose at once; a leaf whose attributes are
--   missing or mistyped (StadiumDoorLeaves.read) is warned once and left as built. An entrance with no Configuration
--   yet (no door server) is left as built, open.
--   The frame step runs only while an entrance is mid-motion: a motion's change wakes it, and it stops once every
--   entrance has settled (StadiumDoorRules.settled).
-- Values: Kit.StadiumDoors.Duration. Every connection is this script's Scope's, cleaned when it goes.
-- LocalScript (RunContext Client) at ReplicatedStorage.DalbitClub.StadiumDoorClient. Mirror of
-- studio/club/client/StadiumDoorClient.client.luau in the project folder. Its rule and discovery are tested by
-- studio/club/tests/stadiumdoors.luau.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Names = require("./StadiumDoorNames")
local Rules = require("./StadiumDoorRules")
local Leaves = require("./StadiumDoorLeaves")
local ClubWarn = require("./ClubWarn")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local STATE, CLASS = Names.State, Names.Class
local DURATION = Kit.StadiumDoors.Duration
local MODULE = "StadiumDoorClient"
local CFRAME = "CFrame" -- a pivot attribute's typeof

local REASON = table.freeze({
	NotModel = "a tagged stadium door leaf is not a Model: it does not move",
})

local scope = Scope.new()
local warnOnce = ClubWarn.new(MODULE, warn)
local registry = Leaves.new(function(pivot: CFrame): Leaves.Point
	local p = pivot.Position
	return { x = p.X, y = p.Y, z = p.Z }
end) :: Leaves.Registry<Model, CFrame>
local configs: { [string]: Configuration } = {} -- entrance -> its door's Configuration
local followers: { [Instance]: RBXScriptConnection } = {} -- each followed Configuration's change connection
local moving: { [string]: boolean } = {} -- the entrances mid-motion
local render: RBXScriptConnection? = nil

-- poses the entrance's leaves at now; whether its motion has settled (or it has no motion to follow)
local function pose(name: string, now: number): boolean
	local config: Configuration? = configs[name]
	local e = registry.entrance(name)
	if config == nil or e == nil then
		return true
	end
	local motion, from, start =
		config:GetAttribute(STATE.Motion), config:GetAttribute(STATE.From), config:GetAttribute(STATE.Start)
	local m = if type(motion) == "string" then motion else nil
	local f0 = if type(from) == "number" then from else nil
	local t0 = if type(start) == "number" then start else nil
	local f = Rules.frac(m, f0, t0, now, DURATION)
	if f == nil then
		return true
	end
	local k = Rules.ease(f)
	for leaf, data in e.leaves do
		leaf:PivotTo(data.closed:Lerp(data.open, k))
	end
	return Rules.settled(m, f0, t0, now, DURATION)
end

local function frame()
	local now = workspace:GetServerTimeNow()
	for name in moving do
		if pose(name, now) then
			moving[name] = nil
		end
	end
	if next(moving) == nil and render ~= nil then
		render:Disconnect()
		render = nil
	end
end

-- the entrance posed now, and followed each frame until it settles
local function wake(name: string)
	if pose(name, workspace:GetServerTimeNow()) then
		return
	end
	moving[name] = true
	if render == nil then
		render = RunService.RenderStepped:Connect(frame)
	end
end

local function added(inst: Instance)
	if not inst:IsA(CLASS.Model) then
		warnOnce(REASON.NotModel, inst:GetFullName())
		return
	end
	local data, why = Leaves.read(function(key: string): unknown
		return inst:GetAttribute(key)
	end, function(v: unknown): CFrame?
		return if typeof(v) == CFRAME then v :: CFrame else nil
	end)
	if data == nil then
		warnOnce(tostring(why), inst:GetFullName())
		return
	end
	wake(registry.add(inst :: Model, data))
end

local function removed(inst: Instance)
	if inst:IsA(CLASS.Model) then
		registry.remove(inst :: Model)
	end
end

-- an entrance's Configuration followed: each change of its motion wakes its leaves
local function follow(config: Instance)
	if not config:IsA(CLASS.Configuration) then
		return
	end
	local name = config.Name
	configs[name] = config :: Configuration
	followers[config] = config.AttributeChanged:Connect(function()
		wake(name)
	end)
	wake(name)
end

local function unfollow(config: Instance)
	local follower: RBXScriptConnection? = followers[config]
	if follower ~= nil then
		follower:Disconnect()
		followers[config] = nil
	end
	if configs[config.Name] == config then
		configs[config.Name] = nil
		moving[config.Name] = nil
	end
end

-- the door server's folder, followed once it is there
local function watchFolder(folder: Instance)
	scope:add(folder.ChildAdded:Connect(follow))
	scope:add(folder.ChildRemoved:Connect(unfollow))
	for _, config in folder:GetChildren() do
		follow(config)
	end
end

scope:add(CollectionService:GetInstanceAddedSignal(Names.Tag):Connect(added))
scope:add(CollectionService:GetInstanceRemovedSignal(Names.Tag):Connect(removed))
for _, leaf in CollectionService:GetTagged(Names.Tag) do
	added(leaf)
end

local folder = ReplicatedStorage:FindFirstChild(Names.Folder)
if folder ~= nil then
	watchFolder(folder)
else
	local arrival: RBXScriptConnection? = nil
	arrival = ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
		if child.Name == Names.Folder and arrival ~= nil then
			arrival:Disconnect()
			arrival = nil
			watchFolder(child)
		end
	end)
	scope:add(function()
		if arrival ~= nil then
			arrival:Disconnect()
		end
	end)
end

scope:add(function()
	for _, follower in followers do
		follower:Disconnect()
	end
	table.clear(followers)
	if render ~= nil then
		render:Disconnect()
		render = nil
	end
end)
scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
