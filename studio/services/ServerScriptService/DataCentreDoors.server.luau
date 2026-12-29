--!strict
-- GUST doors. Publish one motion token on each tagged portal. All
-- hardware remains parked open on the server, as in Edit and on the navmesh.
-- The portals share a scan, which sleeps when none are in the world.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

type Motion = typeof(require(ReplicatedStorage.DalbitShared.DataCentreDoor))
type Names = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))
type ScopeApi = typeof(require(ReplicatedStorage.DalbitShared.Scope))
local MODULE =
	table.freeze({ Shared = "DalbitShared", Rules = "DataCentreDoor", Names = "BuildNames", Scope = "Scope" })
local shared = ReplicatedStorage:WaitForChild(MODULE.Shared)
local Door = require(shared:WaitForChild(MODULE.Rules)) :: Motion
local Names = (require(shared:WaitForChild(MODULE.Names)) :: Names).OperationsDoor
local Scope = require(shared:WaitForChild(MODULE.Scope)) :: ScopeApi
local Kit = require(game:GetService("ServerStorage").DalbitBuild.Kit)

local A = Names.Attr
type Portal = {
	motion: typeof(Door.new(0)),
	clear: number,
	travel: number,
	enclosed: boolean,
	single: boolean,
	stair: typeof(Door.stair(nil, nil)),
	turnDepth: number?,
}
local portals: { [Model]: Portal } = {}
local scope = Scope.new()
local timer: thread? = nil

local function occupied(frame: CFrame, state: Portal, players: { Player }, speed: number): boolean
	for _, player in players do
		local avatar = player.Character
		local root = if avatar ~= nil then avatar.PrimaryPart else nil
		if root ~= nil then
			local p = frame:PointToObjectSpace(root.Position)
			local v = frame:VectorToObjectSpace(root.AssemblyLinearVelocity)
			if Door.approach(state, p.X, p.Y, p.Z, v.X, v.Z, speed) then
				return true
			end
		end
	end
	return false
end

local function scan()
	timer = nil
	if next(portals) == nil then
		return
	end
	local players = Players:GetPlayers()
	local now = workspace:GetServerTimeNow()
	local speed = StarterPlayer.CharacterWalkSpeed * Kit.Player.SprintScale
	for portal, state in portals do
		local token = Door.step(state.motion, now, occupied(portal:GetPivot(), state, players, speed))
		if token ~= nil then
			portal:SetAttribute(A.Motion, token)
		end
	end
	timer = task.delay(Door.Scan, scan)
end

local function stopScan()
	if timer ~= nil then
		task.cancel(timer)
		timer = nil
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or not inst:IsDescendantOf(workspace) or portals[inst] ~= nil then
		return
	end
	local clear, travel = inst:GetAttribute(A.Clear), inst:GetAttribute(A.Travel)
	local lengths, rise = inst:GetAttribute(A.Stair), inst:GetAttribute(A.Rise)
	local depth = inst:GetAttribute(A.TurnDepth)
	local stair = if typeof(lengths) == "Vector3" then Door.stair(lengths, rise) else nil
	if
		type(clear) ~= "number"
		or clear <= 0
		or type(travel) ~= "number"
		or travel <= 0
		or ((lengths ~= nil or rise ~= nil) and stair == nil)
		or (depth ~= nil and (type(depth) ~= "number" or depth <= 0))
	then
		warn("DataCentreDoors: missing portal dimensions", inst:GetFullName())
		return
	end
	portals[inst] = {
		motion = Door.new(workspace:GetServerTimeNow()),
		clear = clear,
		travel = travel,
		enclosed = inst:GetAttribute(A.Enclosed) == true,
		single = inst:GetAttribute(A.Single) == true,
		stair = stair,
		turnDepth = if type(depth) == "number" then depth else nil,
	}
	if timer == nil then
		scan()
	end
end

local function remove(inst: Instance)
	if inst:IsA("Model") and portals[inst] ~= nil then
		portals[inst] = nil
		inst:SetAttribute(A.Motion, nil)
		if next(portals) == nil then
			stopScan()
		end
	end
end

scope:add(function()
	stopScan()
	for portal in portals do
		portal:SetAttribute(A.Motion, nil)
	end
	table.clear(portals)
end)
scope:add(CollectionService:GetInstanceAddedSignal(Names.Tag):Connect(add))
scope:add(CollectionService:GetInstanceRemovedSignal(Names.Tag):Connect(remove))
scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
for _, inst in CollectionService:GetTagged(Names.Tag) do
	add(inst)
end
