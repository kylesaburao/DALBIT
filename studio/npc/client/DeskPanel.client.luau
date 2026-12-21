--!strict
-- DESK toggles the private-room window. Room ownership comes from HostDesk.
-- Observe the triggering prompt only for this opening, including release confirmation.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the shared modules, required by path below, are in the place's first snapshot
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Page = require(ReplicatedStorage.DalbitFood.DiningPage)
local Window = require(ReplicatedStorage.DalbitFood.DiningWindow)
local GuestPages = require("./GuestPages")
local DeskRows = require("./DeskRows")
local PartyNames = require("./PartyNames")

local player = Players.LocalPlayer
local P = Kit.Party
local V, INST = P.Verbs, PartyNames.Inst
local CLASS = PartyNames.Class
local food = ReplicatedStorage.DalbitFood
local remote = food:WaitForChild(Kit.Food.Eat.RemotesName):WaitForChild(P.Remote) :: RemoteEvent
local rooms = food:WaitForChild(P.RoomsConfig) :: Configuration
local playerGui = player:WaitForChild(INST.PlayerGui)

local session = Scope.new()

local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = INST.Desk,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = Kit.Food.Place.DisplayOrder,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
}) :: ScreenGui

-- the desk point nearest the player (HostDesks' tagged Attachments, one per desk; with no body, the first)
local function deskPoint(): Attachment?
	local character = player.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	local best: Attachment?, bestDistance = nil, math.huge
	for _, at in CollectionService:GetTagged(P.DeskTag) do
		if at:IsA(CLASS.Attachment) and at:IsDescendantOf(workspace) then
			local point = at :: Attachment
			local distance = if root ~= nil then (root.Position - point.WorldPosition).Magnitude else 0
			if distance < bestDistance then
				best, bestDistance = point, distance
			end
		end
	end
	return best
end
-- whether the player is past the prompt's reach of the desk point (or has no body, or there is no desk)
local function walkedOff(at: Attachment?): boolean
	local character = player.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	return root == nil or at == nil or (root.Position - at.WorldPosition).Magnitude > P.PromptDistance + P.PromptReach
end

-- the open panel's watch on the walk away: the DESK prompt hiding closes it (ended when the panel closes)
local openScope = Scope.new()
session:add(function()
	openScope:clean()
end)
local state = GuestPages.new()
local window = Window.new(scope, gui, player, P.EdgeSelf, function()
	GuestPages.clear(state)
	openScope:clean()
end)

local function snapshot(): { GuestPages.Room }
	local list: { GuestPages.Room } = {}
	for _, room in P.Rooms do
		local by = rooms:GetAttribute(string.format(P.ByAttribute, room.id))
		table.insert(list, { id = room.id, name = room.name, by = if type(by) == "number" then by else nil })
	end
	return list
end

local function send(action: string, id: string)
	if not window.isOpen() then
		return
	end
	local at = deskPoint()
	if walkedOff(at) then
		window.close()
		return
	end
	if not GuestPages.allowed(snapshot(), player.UserId, action, id) then
		return
	end
	if action == DeskRows.Action.Book then
		remote:FireServer(V.Book, id)
	elseif action == DeskRows.Action.Release then
		remote:FireServer(V.Release)
	end
end

local function render()
	local adapter: GuestPages.Adapter = { pages = Page, words = P, refresh = render, close = window.close }
	window.show(GuestPages.desk(state, adapter, snapshot(), player.UserId, send))
end

local function watchWalk()
	openScope:clean()
	local at = deskPoint()
	if at == nil then
		warn("DeskPanel: no desk point in the Workspace; the panel closes")
	end
	if walkedOff(at) then
		return
	end
	render()
	local found = if at ~= nil then at:FindFirstChild(P.DeskPrompt) else nil
	if found == nil or not found:IsA(CLASS.ProximityPrompt) then
		warn("DeskPanel: the desk point has no DESK prompt; the panel closes only by DESK or another edge panel")
		return
	end
	local prompt = found :: ProximityPrompt
	openScope:add(prompt.PromptHidden:Connect(function()
		window.close()
	end))
end
session:add(rooms.AttributeChanged:Connect(function()
	if window.isOpen() then
		render()
	end
end))
session:add(remote.OnClientEvent:Connect(function(verb: unknown)
	if verb == V.Desk then
		if window.isOpen() then
			window.close()
		else
			watchWalk()
		end
	end
end))
session:add(gui.Destroying:Connect(function()
	window.close()
	session:clean()
	Fusion.doCleanup(scope)
end))
