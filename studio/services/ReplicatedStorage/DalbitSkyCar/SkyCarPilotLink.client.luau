--!strict
-- The pilot's link to the server on each client (brief 69 items 13, 18, 35, 38 and 44). Script (RunContext Client by
-- its meta file) at ReplicatedStorage.DalbitSkyCar.SkyCarPilotLink, thin wiring:
--   - SkyCarPilotState's actions wired to the pilot remote (SkyCarPilotNames.Remote; protocol in the server's
--     SkyCarPilotRemotes header): LOCK sends Unlock while the readout is locked and Lock otherwise; EXIT (which
--     SkyCarPilotState sends only when low) sends Exit; its flew and touchdown edges send Flew and Touchdown(roof);
--   - SkyCarPilotState.setLocked follows the Locked attribute (SkyCarPilotNames.Attr.Locked) of the car the local
--     player pilots (the car whose SkyCarNames.Attr.Piloted is the local UserId), false with none;
--   - FLY's visibility (item 35: VIP and staff see FLY): each FLY prompt (SkyCarPilotNames.Prompt.Fly) in the cars'
--     folder is enabled on this client exactly while the server enables it and the local player may fly
--     (SkyCarPilotRules.access over the Player's VIP and staff attributes) and its car is no other player's
--     (SkyCarPilotNames.Attr.Owner nil or the local UserId). The server's own Enabled is learned from each change this
--     script did not write; the server checks every press again either way;
--   - FLY's place (item 68): FLY and RIDE share each boarding point's Attachment, so each FLY prompt's UIOffset stands
--     its house pill under RIDE's, RIDE on top (SkyCarPilotRules.flyDrop of the two pills' heights by
--     HousePromptRules.size at this client's house prompt scale and row floor: HousePromptRules.fit over the screen as
--     HousePrompts reads it, through HudViewport and SettingsRules.scale; each cap a key cap, Kit.Display.KeyCapSize,
--     the tallest a cap is; RIDE with a sub-line when a prompt beside FLY has ObjectText). It is set when a FLY prompt is
--     found, again when any prompt joins a car and when the screen changes (HudViewport.watchCamera and watch).
-- With no cars' folder or no pilot remote (no pads in the place: the server makes neither) it waits for them and says
-- nothing; the actions are wired once the remote arrives. Every connection is in this script's scope, a car's or a
-- prompt's, and ends with it.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudViewport = require("../DalbitPlayer/HudViewport")
local Kit = require("../DalbitShared/Kit")
local SettingsRules = require("../DalbitPlayer/SettingsRules")
local Scope = require("../DalbitShared/Scope")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPilotNames = require("./SkyCarPilotNames")
local SkyCarPilotRules = require("./SkyCarPilotRules")
local SkyCarPilotState = require("./SkyCarPilotState")

local player = Players.LocalPlayer
local CAR_FOLDER = Kit.SkyCar.Names.CarFolder
local VERB, PATTR, PROMPT = SkyCarPilotNames.Verb, SkyCarPilotNames.Attr, SkyCarPilotNames.Prompt
local NAMES = SkyCarPilotRules.accessNames(Kit.Store, Kit.Atmosphere.Staff)
-- the prompt property this script and the server both write (the engine's name)
local ENABLED = "Enabled"

local scope = Scope.new()
local remoteFolder = script.Parent :: Instance

-- ---------------------------------------------------------------- the pilot's actions and edges, once the remote exists
local wired = false
local function watchRemote(inst: Instance)
	if wired or inst.Name ~= SkyCarPilotNames.Remote or not inst:IsA("RemoteEvent") then
		return
	end
	wired = true
	local remote = inst :: RemoteEvent
	local function send(verb: SkyCarPilotNames.Verb, arg: unknown?)
		remote:FireServer(verb, arg)
	end
	SkyCarPilotState.wire({
		lock = function()
			send(if SkyCarPilotState.readout.locked then VERB.Unlock else VERB.Lock)
		end,
		exit = function()
			send(VERB.Exit)
		end,
	})
	scope:add(SkyCarPilotState.onFlew(function()
		send(VERB.Flew)
	end))
	scope:add(SkyCarPilotState.onTouchdown(function(roof: boolean)
		send(VERB.Touchdown, roof)
	end))
end
scope:add(remoteFolder.ChildAdded:Connect(watchRemote))
for _, child in remoteFolder:GetChildren() do
	watchRemote(child)
end

-- ---------------------------------------------------------------- the cars
local cars: { [Model]: boolean } = {}
-- each FLY prompt: the server's last Enabled and the one this script last wrote
local flies: { [ProximityPrompt]: { server: boolean, mine: boolean? } } = {}

local function mayFly(): boolean
	return SkyCarPilotRules.mayFly(SkyCarPilotRules.access(NAMES, function(name: string): unknown
		return player:GetAttribute(name)
	end))
end

local function carOf(inst: Instance): Model?
	local at: Instance? = inst
	while at ~= nil and not cars[at :: Model] do
		at = at.Parent
	end
	return if at ~= nil then at :: Model else nil
end

local function settleFly(prompt: ProximityPrompt)
	local entry = flies[prompt]
	if entry == nil then
		return
	end
	local car = carOf(prompt)
	local owner = if car ~= nil then car:GetAttribute(PATTR.Owner) else nil
	local want = entry.server and mayFly() and (owner == nil or owner == player.UserId)
	if prompt.Enabled ~= want then
		entry.mine = want
		prompt.Enabled = want
	end
end

-- a house prompt pill's px height at scale with the row floor minH: a key cap beside the action, over the sub-line
-- when sub
local function pillHeight(scale: number, minH: number, sub: boolean): number
	local D = Kit.Display
	local _, h = HousePromptRules.size({
		capW = D.KeyCapSize,
		capH = D.KeyCapSize,
		actionW = 0,
		actionH = D.ChipTextSize,
		subW = if sub then 0 else nil,
		subH = if sub then D.LabelTextSize else nil,
		padLeft = D.RowGap,
		gap = D.RowGap,
		padRight = D.PillLargePaddingX,
		unit = D.Unit,
		minH = minH,
		scale = scale,
	})
	return h
end

-- FLY's pill under RIDE's at this client's house prompt scale (SkyCarPilotRules.flyDrop)
local function placeFly(prompt: ProximityPrompt)
	local D = Kit.Display
	local camera = workspace.CurrentCamera
	local viewH = HudViewport.height(D.ReferenceHeight)
	local viewW: number = if camera ~= nil then camera.ViewportSize.X else viewH -- no camera yet: a square screen
	local touch = HudViewport.touch(UserInputService.TouchEnabled)
	local scale, minH = HousePromptRules.fit(viewW, viewH, touch, SettingsRules.scale(viewH, D), D.LabelTextSize, D)
	local rideSub = false
	local at = prompt.Parent
	if at ~= nil then
		for _, other in at:GetChildren() do
			if other ~= prompt and other:IsA("ProximityPrompt") and other.ObjectText ~= "" then
				rideSub = true
			end
		end
	end
	local drop = SkyCarPilotRules.flyDrop(pillHeight(scale, minH, rideSub), pillHeight(scale, minH, false), D, scale)
	local offset = Vector2.new(0, drop)
	if prompt.UIOffset ~= offset then
		prompt.UIOffset = offset
	end
end

local function placeFlies()
	for prompt in flies do
		placeFly(prompt)
	end
end

local function settleAll()
	for prompt in flies do
		settleFly(prompt)
	end
	local locked = false
	for car in cars do
		if car:GetAttribute(SkyCarNames.Attr.Piloted) == player.UserId then
			locked = car:GetAttribute(PATTR.Locked) == true
		end
	end
	SkyCarPilotState.setLocked(locked)
end

local function watchPrompt(inst: Instance, carScope: Scope.Scope)
	if not inst:IsA("ProximityPrompt") then
		return
	end
	if inst.Name ~= PROMPT.Fly then
		placeFlies()
		return
	end
	local prompt = inst :: ProximityPrompt
	flies[prompt] = { server = prompt.Enabled, mine = nil }
	carScope:add(prompt:GetPropertyChangedSignal(ENABLED):Connect(function()
		local entry = flies[prompt]
		if entry ~= nil and prompt.Enabled ~= entry.mine then
			entry.server = prompt.Enabled
			entry.mine = nil
		end
		settleFly(prompt)
	end))
	carScope:add(prompt.Destroying:Connect(function()
		flies[prompt] = nil
	end))
	placeFly(prompt)
	settleFly(prompt)
end

local function addCar(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local car = inst :: Model
	cars[car] = true
	local carScope = scope:add(Scope.new())
	for _, name in { PATTR.Owner, PATTR.Locked, SkyCarNames.Attr.Piloted } do
		carScope:add(car:GetAttributeChangedSignal(name):Connect(settleAll))
	end
	carScope:add(car.DescendantAdded:Connect(function(d: Instance)
		watchPrompt(d, carScope)
	end))
	for _, d in car:GetDescendants() do
		watchPrompt(d, carScope)
	end
	carScope:add(car.Destroying:Connect(function()
		cars[car] = nil
		carScope:clean()
		settleAll()
	end))
	settleAll()
end

local folder: Instance? = nil
local function watchFolder(inst: Instance)
	if folder ~= nil or inst.Name ~= CAR_FOLDER then
		return
	end
	folder = inst
	scope:add(inst.ChildAdded:Connect(addCar))
	for _, child in inst:GetChildren() do
		addCar(child)
	end
end

for _, name in { NAMES.vip, NAMES.staff } do
	scope:add(player:GetAttributeChangedSignal(name):Connect(settleAll))
end
for _, c in HudViewport.watchCamera(placeFlies) do
	scope:add(c)
end
for _, c in HudViewport.watch(placeFlies) do
	scope:add(c)
end
scope:add(workspace.ChildAdded:Connect(watchFolder))
local existing = workspace:FindFirstChild(CAR_FOLDER)
if existing ~= nil then
	watchFolder(existing)
end

scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
