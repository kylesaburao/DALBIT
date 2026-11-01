--!strict
-- The booking trail on each client (brief 38; the user's answers 1-3; Kit.Party.Trail): the server (HostDesk's
-- HostTrail) sends this player alone their own path from their feet to their booked room, and this script draws it as
-- small brass chevrons on the floor (TrailRules.chevrons: First along, then every Spacing, each pointing the way the
-- path runs, toward the room). Each chevron is two thin strokes, Parts in the house brass (Color, Material), anchored,
-- with CanCollide, CanQuery and CanTouch off and no shadow, Lift over the floor found by a ray down (ProbeUp over
-- the path point, ProbeDown under it; the path point itself where the ray finds nothing), in this client's own
-- Workspace Folder (Folder). They flow toward the room in a slow wave (TrailRules.transparency, on Heartbeat, set only
-- while drawn and in motion) and hold still at StillTransparency under the player's REDUCE MOTION (ReduceMotion).
--   (Verbs.Path, points) draws the trail again; (Verbs.Hide) takes it away until the next path; (Verbs.End) takes it
--   away and destroys its parts. The folder is out of the Workspace while there is nothing to draw and while photo mode
--   is on (PhotoMode, on the LocalPlayer), so a photo never shows it. A path longer than MaxChevrons chevrons draws the
--   first MaxChevrons, with a warning once per path.
-- Lifetimes: the script's connections and its folder are in `session`; the wave's Heartbeat connection is held alone,
-- made while the trail shows in motion and disconnected otherwise.
-- Values: Kit.Party.Trail, Kit.Food (the remote's folder names). Names: PartyNames.Class, NpcNames.Inst.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.TrailClient. Mirror of
-- studio/npc/client/TrailClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- the shared modules, required by path below, are in the place's first snapshot
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local TrailRules = require("./TrailRules")
local PartyNames = require("./PartyNames")
local NpcNames = require("./NpcNames")

local T = Kit.Party.Trail
local V, CLASS = T.Verbs, PartyNames.Class
local CFG: TrailRules.Cfg = T
local player = Players.LocalPlayer
local session = Scope.new()

local remotes = ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder):WaitForChild(Kit.Food.Eat.RemotesName)
local remote = remotes:WaitForChild(T.Remote) :: RemoteEvent

local MATERIAL = Enum.Material:FromName(T.Material)
if MATERIAL == nil then
	warn("TrailClient: Kit.Party.Trail.Material names no Enum.Material; the chevrons are plastic")
end
local UP = Vector3.yAxis

local folder = Instance.new(CLASS.Folder)
folder.Name = T.Folder
session:add(folder)

-- the drawn chevrons: their strokes (two each, in order) and each one's distance along the path
local bars: { BasePart } = {}
local alongs: { number } = {}
local drawn = 0
local wave: RBXScriptConnection? = nil

local function photo(): boolean
	return player:GetAttribute(T.PhotoMode) == true
end

local function still(): boolean
	return player:GetAttribute(T.ReduceMotion) == true
end

local function bar(): BasePart
	local p = Instance.new(CLASS.Part) :: Part
	p.Name = T.BarName
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = T.Color
	if MATERIAL ~= nil then
		p.Material = MATERIAL
	end
	p.Transparency = T.StillTransparency
	p.Parent = folder
	return p
end

-- the floor under a path point, or the point itself where the ray finds none
local function floorAt(c: TrailRules.Chevron, params: RaycastParams): number
	local origin = Vector3.new(c.x, c.y + T.ProbeUp, c.z)
	local hit = workspace:Raycast(origin, -UP * (T.ProbeUp + T.ProbeDown), params)
	return if hit ~= nil then hit.Position.Y else c.y
end

-- the stroke from `from` to `to` (the floor's height plus Lift under them)
local function lay(p: BasePart, from: Vector3, to: Vector3)
	p.Size = Vector3.new(T.Stroke, T.Thickness, (to - from).Magnitude)
	p.CFrame = CFrame.lookAt((from + to) / 2, to)
end

local function placeChevron(i: number, c: TrailRules.Chevron, params: RaycastParams)
	local y = floorAt(c, params) + T.Lift + T.Thickness / 2
	local base = Vector3.new(c.x, y, c.z)
	local fwd = Vector3.new(c.dx, 0, c.dz)
	local right = fwd:Cross(UP)
	local tip = base + fwd * (T.ChevronDepth / 2)
	local back = base - fwd * (T.ChevronDepth / 2)
	lay(bars[2 * i - 1], back - right * (T.ChevronWidth / 2), tip)
	lay(bars[2 * i], back + right * (T.ChevronWidth / 2), tip)
	alongs[i] = c.along
end

local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local skip: { Instance } = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character ~= nil then
			table.insert(skip, p.Character)
		end
	end
	local house = workspace:FindFirstChild(NpcNames.Inst.DalbitHouse)
	if house ~= nil then
		table.insert(skip, house)
	end
	params.FilterDescendantsInstances = skip
	return params
end

local function setAll(transparency: number)
	for i = 1, 2 * drawn do
		bars[i].Transparency = transparency
	end
end

local function flow()
	local t = os.clock()
	for i = 1, drawn do
		local tr = TrailRules.transparency(alongs[i], t, CFG, false)
		bars[2 * i - 1].Transparency = tr
		bars[2 * i].Transparency = tr
	end
end

local function stopWave()
	local w = wave
	wave = nil
	if w ~= nil then
		w:Disconnect()
	end
end

-- the folder in the Workspace while there is a trail and no photo; the wave runs while shown and in motion
local function refresh()
	local shown = drawn > 0 and not photo()
	folder.Parent = if shown then workspace else nil
	if not shown or still() then
		stopWave()
		setAll(T.StillTransparency)
	elseif wave == nil then
		wave = RunService.Heartbeat:Connect(flow)
	end
end

local function draw(points: { Vector3 })
	local list: { TrailRules.Point } = {}
	for _, v in points do
		table.insert(list, { x = v.X, y = v.Y, z = v.Z })
	end
	local chevrons, cut = TrailRules.chevrons(list, CFG)
	if cut then
		warn("TrailClient: the path to the room is longer than " .. T.MaxChevrons .. " chevrons; the first are drawn")
	end
	while #bars < 2 * #chevrons do
		table.insert(bars, bar())
	end
	local params = rayParams()
	for i, c in chevrons do
		placeChevron(i, c, params)
	end
	for i = 2 * #chevrons + 1, #bars do
		bars[i].Parent = nil
	end
	for i = 1, 2 * #chevrons do
		bars[i].Parent = folder
	end
	drawn = #chevrons
	refresh()
end

local function clear(destroy: boolean)
	drawn = 0
	if destroy then
		for _, p in bars do
			p:Destroy()
		end
		table.clear(bars)
		table.clear(alongs)
	end
	refresh()
end

-- the server's messages; anything malformed is dropped with a warning
local function pathOf(arg: unknown): { Vector3 }?
	if type(arg) ~= "table" then
		return nil
	end
	local out: { Vector3 } = {}
	for _, v in arg :: { unknown } do
		if typeof(v) ~= "Vector3" then
			return nil
		end
		table.insert(out, v :: Vector3)
	end
	return out
end

session:add(remote.OnClientEvent:Connect(function(verb: unknown, arg: unknown)
	if verb == V.Path then
		local list = pathOf(arg)
		if list == nil then
			warn("TrailClient: a path that is not a list of points; the trail stays as it was")
			return
		end
		draw(list)
	elseif verb == V.Hide then
		clear(false)
	elseif verb == V.End then
		clear(true)
	end
end))
session:add(player:GetAttributeChangedSignal(T.PhotoMode):Connect(refresh))
session:add(player:GetAttributeChangedSignal(T.ReduceMotion):Connect(refresh))
session:add(stopWave)
