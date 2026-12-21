--!strict
-- HostDesk's TABLE FOR N prompts and world markers stay local. JOIN uses the open
-- menu's navigation lifetime. An incoming invitation owns its own expiring window.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the shared modules, required by path below, are in the place's first snapshot
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local HudLayout = require(ReplicatedStorage.DalbitShared.HudLayout)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Page = require(ReplicatedStorage.DalbitFood.DiningPage)
local Window = require(ReplicatedStorage.DalbitFood.DiningWindow)
local GuestPages = require("./GuestPages")
local HudViewport = require(ReplicatedStorage.DalbitPlayer.HudViewport)
local HudIcons = require(ReplicatedStorage.DalbitPlayer.HudIcons)
local PartyClient = require(ReplicatedStorage.DalbitFood.PartyClient)
local PartyNames = require("./PartyNames")
local PartyLayout = require("./PartyLayout")
local PartyMarker = require("./PartyMarker")

local player = Players.LocalPlayer
local P, PL, D = Kit.Party, Kit.Food.Place, Kit.Display
local V, INST, ICON = P.Verbs, PartyNames.Inst, HudIcons.Name
local PHOTO = Kit.PhotoMode.Attribute -- true on the LocalPlayer while photo mode is on
local remotes = ReplicatedStorage.DalbitFood:WaitForChild(Kit.Food.Eat.RemotesName)
local remote = remotes:WaitForChild(P.Remote) :: RemoteEvent
local playerGui = player:WaitForChild(INST.PlayerGui)

local session = Scope.new()

-- ---------------------------------------------------------------- TABLE FOR N
-- by desk point: the prompt's own Attachment there and the prompt
type Offer = { point: Attachment, prompt: ProximityPrompt }
local prompts: { [Attachment]: Offer } = {}
-- the prompt's keys by their Kit names; a name Roblox doesn't know leaves Roblox's default key, with a warning
local function keyCode(name: string): Enum.KeyCode?
	local code = Enum.KeyCode:FromName(name)
	if code == nil then
		warn("PartyHud: Kit.Party names no KeyCode " .. name .. "; TABLE FOR N keeps the default key")
	end
	return code
end
local TABLE_KEY, TABLE_PAD = keyCode(P.TableKey), keyCode(P.TableGamepad)
local function offer(): number?
	local n = player:GetAttribute(P.OfferAttribute)
	return if type(n) == "number" then n else nil
end
-- the TABLE FOR N pill's lift over the DESK pill at the same point: px at the HUD scale now (HousePrompts' scale)
local function lift(): Vector2
	local s = HudLayout.scale(HudViewport.height(D.ReferenceHeight), D)
	return Vector2.new(0, PartyLayout.promptRise(D.KeyCapSize, D.RowGap, D.RingWidth) * s)
end
local function liftPrompts()
	local offset = lift()
	for _, o in prompts do
		o.prompt.UIOffset = offset
	end
end
-- a desk point gone: its prompt's Attachment (and the prompt in it) goes with it
local function dropPrompt(at: Attachment)
	local o = prompts[at]
	if o ~= nil then
		prompts[at] = nil
		o.point:Destroy()
	end
end
local function refreshPrompts()
	local n = offer()
	for at, o in prompts do
		local prompt = o.prompt
		if at.Parent == nil then
			dropPrompt(at)
		else
			prompt.Enabled = n ~= nil
			if n ~= nil then
				prompt.ActionText = string.format(P.TableFormat, n)
			end
		end
	end
end
local function addPrompt(at: Instance)
	if not at:IsA("Attachment") then
		return
	end
	local existing: Offer? = prompts[at]
	if existing ~= nil then
		return
	end
	local point = Instance.new("Attachment")
	point.Name = P.TablePoint
	point.CFrame = at.CFrame -- the desk point's place: the two share a parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = P.TablePrompt
	prompt.HoldDuration = Kit.Seats.HoldDuration
	prompt.MaxActivationDistance = P.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	if TABLE_KEY ~= nil then
		prompt.KeyboardKeyCode = TABLE_KEY
	end
	if TABLE_PAD ~= nil then
		prompt.GamepadKeyCode = TABLE_PAD
	end
	prompt.UIOffset = lift()
	session:add(prompt.Triggered:Connect(function()
		if offer() ~= nil then
			remote:FireServer(V.Table)
		end
	end))
	session:add(at.Destroying:Connect(function()
		dropPrompt(at)
	end))
	prompt.Parent = point
	point.Parent = at.Parent
	prompts[at] = { point = point, prompt = prompt }
	refreshPrompts()
end
session:add(CollectionService:GetInstanceAddedSignal(P.DeskTag):Connect(addPrompt))
for _, at in CollectionService:GetTagged(P.DeskTag) do
	addPrompt(at)
end
session:add(player:GetAttributeChangedSignal(P.OfferAttribute):Connect(refreshPrompts))

-- ---------------------------------------------------------------- the marker
-- a PartyMarker (the house world marker) on a client Attachment at the point
local markerScope = Scope.new()
session:add(function()
	markerScope:clean()
end)
local markerKey: string? = nil
local function dropMarker()
	markerKey = nil
	markerScope:clean()
end
-- the place is at the marked table: the marker has done its work
local function checkArrived()
	local dine = player:FindFirstChild(PL.DineFolder)
	if markerKey ~= nil and dine ~= nil and dine:GetAttribute(PL.KeyAttribute) == markerKey then
		dropMarker()
	end
end
local function showMarker(key: string, at: Vector3, words: string)
	dropMarker()
	local anchor = markerScope:add(Instance.new("Attachment"))
	anchor.Name = INST.Marker
	anchor.WorldPosition = at
	anchor.Parent = workspace.Terrain
	PartyMarker.show(
		markerScope,
		{ player = player, gui = playerGui, adornee = anchor, words = words, icon = ICON.table, photo = PHOTO }
	)
	markerKey = key
	checkArrived()
end
local dineScope = Scope.new()
session:add(function()
	dineScope:clean()
end)
local function watchDine(dine: Instance)
	dineScope:clean()
	dineScope:add(dine:GetAttributeChangedSignal(PL.KeyAttribute):Connect(checkArrived))
	checkArrived()
end
session:add(player.ChildAdded:Connect(function(child: Instance)
	if child.Name == PL.DineFolder then
		watchDine(child)
	end
end))
local dine = player:FindFirstChild(PL.DineFolder)
if dine ~= nil then
	watchDine(dine)
end

local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = INST.PartyCard,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = PL.DisplayOrder,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
}) :: ScreenGui
session:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(liftPrompts))
for _, connection in HudViewport.watch(liftPrompts) do
	session:add(connection)
end

local invitation = GuestPages.new()
local window = Window.new(scope, gui, player, INST.PartyCard, function()
	GuestPages.clear(invitation)
end)
local function showInvite(id: number, words: string)
	local adapter: GuestPages.Adapter = { pages = Page, words = P, close = window.close, refresh = function() end }
	local page, expire = GuestPages.offer(invitation, adapter, id, words, function(request, join)
		remote:FireServer(if join then V.Join else V.Decline, request)
	end)
	window.show(page)
	task.delay(P.CardTimeout, expire)
end

local picker = GuestPages.new()
local host: PartyClient.Host? = nil
local function refreshPicker(leaving: Player?)
	local owner = host
	if owner == nil then
		return
	end
	if not owner.live() then
		GuestPages.clear(picker)
		host = nil
		return
	end
	local guests: { GuestPages.Guest } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other ~= leaving then
			table.insert(guests, { id = other.UserId, name = other.DisplayName })
		end
	end
	table.sort(guests, function(a, b)
		return string.upper(a.name) < string.upper(b.name)
	end)
	local adapter: GuestPages.Adapter = {
		pages = Page,
		words = P,
		live = owner.live,
		refresh = function()
			refreshPicker(nil)
		end,
		close = function()
			host = nil
			owner.back()
		end,
	}
	owner.show(GuestPages.picker(picker, adapter, guests, owner.location, function(id)
		if Players:GetPlayerByUserId(id) ~= nil then
			remote:FireServer(V.Invite, id)
		end
	end))
end
session:add(PartyClient.bind(function(owner: PartyClient.Host)
	GuestPages.clear(picker)
	host = owner
	refreshPicker(nil)
end))
session:add(Players.PlayerAdded:Connect(function()
	refreshPicker(nil)
end))
session:add(Players.PlayerRemoving:Connect(refreshPicker))

-- ---------------------------------------------------------------- the server's word
session:add(remote.OnClientEvent:Connect(function(verb: unknown, a: unknown, b: unknown, c: unknown)
	if verb == V.Lead then
		if type(a) == "string" and typeof(b) == "Vector3" and type(c) == "string" then
			showMarker(a, b, c)
		else
			dropMarker()
		end
	elseif verb == V.Invite and type(a) == "number" and type(b) == "string" then
		showInvite(a, b)
	end
end))

session:add(gui.Destroying:Connect(function()
	GuestPages.clear(picker)
	window.close()
	session:clean()
	Fusion.doCleanup(scope)
	for at in prompts do
		dropPrompt(at)
	end
end))
liftPrompts()
