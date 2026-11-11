--!strict
-- THE LINE's cook HUD, on each client (brief 61 items 52 and 88; mech-design.md section 3, "THE LINE's timing in the
-- world"): the server fires LineNames.Remote (a RemoteEvent in ReplicatedStorage.<LineNames.Folder>) to the cook only, with
-- a LineNames.State while a timed step is current and nil when none is. This script draws its guide rim (LineHudView) on
-- the cook's dish: the pick box under workspace[WorkGearNames.Folder] whose target is the State's step's Step offer's
-- (WorkView's stepTarget, from WorkState). The box is found again, once per frame at most (task.defer), when WorkProps
-- rebuilds the dish or adds to it (the folder's DescendantAdded and DescendantRemoving), and at once when the offers
-- change its key (WorkState.changed), with no polling; while none is found the rim hides, warned once per reason, as for
-- a malformed State. FLIP (a Gap State) has no rim. A hold's rim fills from
-- WorkTools' Holding, a held use on this dish's key, on the client's os.clock(): the server measures the mark, this is the
-- rim's look only. It also starts LineGlint, the sheen on a laid Perfect dish. The remote and the folders may not exist
-- yet: the script waits for them by ChildAdded, with no yield and no polling. Its connections last the script's life.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.LineHud. Mirror of
-- studio/player/client/LineHud.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local LineNames = require("../DalbitLine/LineNames")
local whenChild = require("./LineWhenChild")
local LineGlint = require("./LineGlint")
local LineHudRules = require("../DalbitLine/LineHudRules")
local LineHudView = require("./LineHudView")
local PlayerNames = require("./PlayerNames")
local Scope = require("../DalbitShared/Scope")
local WorkGearNames = require("../DalbitWork/WorkGearNames")
local WorkGearRules = require("../DalbitWork/WorkGearRules")
local WorkState = require("./WorkState")
local WorkTools = require("./WorkTools")

local MODULE = "LineHud"
local SHARED = PlayerNames.Shared
local ATTR = WorkGearNames.Attr

local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local player = Players.LocalPlayer
local scope = Scope.new()
local view = LineHudView.new(player:WaitForChild(PlayerNames.Roblox.PlayerGui), Kit, scope)
local work = WorkState.get()
local tools = WorkTools.get()
local warned: { [string]: boolean } = {}

local current: LineNames.State? = nil -- the State on show (a Hold or a Ring)
local key: string? = nil -- its dish's target key
local box: BasePart? = nil -- its dish's pick box, while found
local props: Instance? = nil -- workspace[WorkGearNames.Folder], once there

local function warnOnce(reason: string)
	if not warned[reason] then
		warned[reason] = true
		warn(MODULE .. ": " .. reason)
	end
end

-- the pick box of a target key under the props' folder, or nil
local function boxOf(k: string): BasePart?
	local kind, id = WorkGearRules.parseTarget(k)
	if props == nil or kind == nil then
		return nil
	end
	for _, d in (props :: Instance):GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute(ATTR.TargetKind) == kind and d:GetAttribute(ATTR.TargetId) == id then
			return d
		end
	end
	return nil
end

local function held()
	local k, startedAt = tools.Holding.get()
	view.hold(if key ~= nil and k == key then startedAt else nil)
end

-- the current State drawn on its dish, found again; hidden while its dish is not found
local function draw()
	local state = current
	if state == nil then
		key, box = nil, nil
		view.hide()
		return
	end
	key = work.rules.stepTarget(work.view(), state.step)
	box = if key ~= nil then boxOf(key :: string) else nil
	if box == nil then
		view.hide()
		warnOnce(state.step .. " has no dish to draw its rim on (no Step offer target or no pick box yet): no rim")
		return
	end
	view.show(state, box :: BasePart)
	held()
end

local function onState(state: any)
	current = nil
	if state ~= nil and not LineHudRules.accepts(state) then
		warnOnce("a malformed " .. LineNames.Remote .. " state was dropped")
	elseif state ~= nil and state.kind ~= LineNames.Kind.Gap then
		current = state :: LineNames.State
	end
	draw()
end

local function connectRemote(remote: Instance)
	if not remote:IsA("RemoteEvent") then
		warnOnce(LineNames.Remote .. " is a " .. remote.ClassName .. ", not a RemoteEvent: the cook's HUD is off")
		return
	end
	scope:add((remote :: RemoteEvent).OnClientEvent:Connect(onState))
end

whenChild(ReplicatedStorage, LineNames.Folder, scope, function(folder)
	whenChild(folder, LineNames.Remote, scope, connectRemote)
end)

-- one draw after the props' changes in this frame have all arrived: a rebuilt dish's parts land after its pick box, and
-- a new box may land before the old one goes
local pending = false
local function drawSoon()
	if not pending then
		pending = true
		task.defer(function()
			pending = false
			draw()
		end)
	end
end

whenChild(Workspace, WorkGearNames.Folder, scope, function(folder)
	props = folder
	scope:add(folder.DescendantAdded:Connect(function(d: Instance)
		if current == nil then
			return
		end
		local dish = if box ~= nil then (box :: BasePart).Parent else nil
		if box == nil or (dish ~= nil and d:IsDescendantOf(dish)) then
			drawSoon()
		end
	end))
	scope:add(folder.DescendantRemoving:Connect(function(d: Instance)
		if d == box then
			box = nil
			view.hide()
			drawSoon()
		end
	end))
	draw()
end)
scope:add(work.changed:Connect(function()
	if current ~= nil and work.rules.stepTarget(work.view(), (current :: LineNames.State).step) ~= key then
		draw()
	end
end))
scope:add(tools.Holding.changed:Connect(held))

LineGlint.new(Kit, scope)
