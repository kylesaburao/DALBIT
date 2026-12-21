--!strict
-- Own the carried tools and their input. HudHost places the scrolling CarryBar,
-- including the strip reserved above it for tool names and HANDS FULL.
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local BiteMomentLink = require("./BiteMomentLink")
local EatFxRules = require("./EatFxRules")
local HotbarItem = require("./HotbarItem")
local HotbarMoment = require("./HotbarMoment")
local HotbarModel = require("./HotbarModel")
local HotbarRing = require("./HotbarRing")
local HotbarRules = require("./HotbarRules")
local Carry = require("./CarryBar")
local View = require("./CarryView")
local MenuCardFood = require("./MenuCardFood")
local MenuData = require("./MenuData")
local Scope = require("./Scope")
local ToolNames = require("./ToolNames")

local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local HudHost = require("../DalbitPlayer/HudHost")
local HudProps = require("../DalbitPlayer/HudProps")
local HudRegions = require("../DalbitPlayer/HudRegions")
local EdgeBox = require("../DalbitPlayer/EdgeBox")
local HudViewport = require("../DalbitPlayer/HudViewport")
local T = Kit.Food.Tools
local V = T.Hotbar
local D = Kit.Display
local player = Players.LocalPlayer
local folder = script.Parent

-- the instances made here, Roblox's own names, and the properties watched
local GUI_NAME = "DalbitHotbar"
local ROBLOX = table.freeze({ PlayerGui = "PlayerGui", Backpack = "Backpack", Humanoid = "Humanoid", Tool = "Tool" })
local REMOTE_EVENT = ToolNames.REMOTE_CLASS[ToolNames.REMOTE.ToolsResult]
local ITEM_NAMES: HotbarItem.Names = table.freeze({
	Kind = T.ToolAttr.Kind,
	BitesLeft = T.ToolAttr.BitesLeft,
	BitesTotal = T.ToolAttr.BitesTotal,
	Empty = T.ToolAttr.Empty,
	Gear = T.GearAttribute,
	GearDance = T.GearDance,
	GearWork = ToolNames.GEAR.Work,
})
-- each input type's device (HotbarRules.DEVICE); any other leaves the device as it was
local DEVICE_OF: { [Enum.UserInputType]: string } = {
	[Enum.UserInputType.Keyboard] = HotbarRules.DEVICE.Keyboard,
	[Enum.UserInputType.MouseButton1] = HotbarRules.DEVICE.Keyboard,
	[Enum.UserInputType.MouseButton2] = HotbarRules.DEVICE.Keyboard,
	[Enum.UserInputType.MouseMovement] = HotbarRules.DEVICE.Keyboard,
	[Enum.UserInputType.MouseWheel] = HotbarRules.DEVICE.Keyboard,
	[Enum.UserInputType.Touch] = HotbarRules.DEVICE.Touch,
	[Enum.UserInputType.Gamepad1] = HotbarRules.DEVICE.Gamepad,
}
table.freeze(DEVICE_OF)
local PRESS_INPUT: { [Enum.UserInputType]: boolean } =
	table.freeze({ [Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.Touch] = true })

local session = Scope.new() -- the script's own lifetime
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, why: string)
	if warned[key] ~= true then
		warned[key] = true
		warn("Hotbar: " .. why)
	end
end

local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = GUI_NAME,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = Kit.House.HudDisplayOrder,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild(ROBLOX.PlayerGui),
}) :: ScreenGui
local content: HudProps.Scope? = nil
local bar: Carry.Bar? = nil
local dirty = true
local limit = 0
local full = false
local compact = false
local scroll = 0
local slots: HotbarRules.Slots<Tool> = {}
local equipped: Tool? = nil
-- the equipped ring's moment in progress (a bite's flash or pulse, HotbarMoment), its kind and start, and the frame
-- connection that lives only while it runs
local momentKind: HotbarRing.MomentKind? = nil
local momentStart = 0
local momentStep: RBXScriptConnection? = nil
local switchedAt: number? = nil
local hovered: Tool? = nil
local layout: HotbarRules.Layout? = nil
local scale = 1
local device: string = HotbarRules.DEVICE.Keyboard
local photo = player:GetAttribute(Kit.PhotoMode.Attribute) == true

-- the device the bar draws for: touch while HudViewport's screen is touch first, else the last input's
local function shownDevice(): string
	local touch = HotbarRules.DEVICE.Touch
	return if HudViewport.touch(device == touch) then touch else device
end
local under = false -- the hall DJ panel shows (its box is published): the bar hides and takes no keys
local DECKS_BOX = EdgeBox.name(D.EdgeBoxAttribute, D.EdgeDecks)
local fullShown = 0 -- counts HANDS FULL showings; a hide only ends the latest
local pressing: { tool: Tool, kind: Enum.UserInputType, scroll: number, input: InputObject }? = nil

-- a portion tool's MENU model by its item key (answer 146): built once per key, as the MENU's card builds it, and a
-- new copy handed out each time; nil for a key that is no menu item (a wrap) or whose model can't be built (MenuCardFood
-- warns)
local menuCard = MenuCardFood.new(Kit)
local menuModels: { [string]: Model } = {}
local function menuModel(key: string): Model?
	local cached: Model? = menuModels[key]
	if cached ~= nil then
		return cached:Clone()
	end
	local item = MenuData.find(MenuData.items, key)
	local built: Model? = if item ~= nil then menuCard(item) else nil
	if built == nil then
		return nil
	end
	menuModels[key] = built
	return built:Clone()
end

local function itemOf(tool: Tool): HotbarRing.Item
	local item, problem = HotbarItem.of(function(name: string): any
		return tool:GetAttribute(name)
	end, ITEM_NAMES)
	if problem ~= nil then
		warnOnce(tool.Name .. problem, tool.Name .. ": " .. problem)
	end
	return item
end

local function equippedIndex(): number?
	return if equipped ~= nil then HotbarRules.indexOf(slots, equipped) else nil
end

local function humanoid(): Humanoid?
	local character = player.Character
	local h = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	return if h ~= nil and h:IsA(ROBLOX.Humanoid) then h :: Humanoid else nil
end

-- ---------------------------------------------------------------- drawing

-- the moment the equipped ring shows now, nil when none runs or Reduce Motion holds the lit strength
local function currentMoment(): HotbarRing.Moment?
	local kind: HotbarRing.MomentKind? = momentKind
	if kind == nil then
		return nil
	end
	local level = HotbarMoment.level(
		kind,
		os.clock() - momentStart,
		Kit.Food.Eat,
		player:GetAttribute(Kit.House.ReduceMotion) == true
	)
	return if level ~= nil then { kind = kind, level = level } else nil
end

local function pulse()
	if bar ~= nil then
		bar.moment(currentMoment())
	end
end
local function invalidate()
	dirty = true
	HudHost.invalidate()
end
local function snapshot(): View.Snapshot<Tool>
	return {
		slots = slots,
		equipped = equipped,
		hovered = hovered,
		device = shownDevice(),
		photo = photo,
		decks = under,
		switchedAt = switchedAt,
		now = os.clock(),
		full = full,
		covered = false,
		compact = compact,
	}
end
local function names()
	if bar ~= nil and not dirty then
		bar.update(snapshot())
	end
end
local function endMoment()
	momentKind = nil
	if momentStep ~= nil then
		momentStep:Disconnect()
		momentStep = nil
	end
	pulse()
end

-- a bite of the player's own: its flash or pulse on the equipped ring, drawn each frame until it is over
local function startMoment(moment: EatFxRules.Moment)
	if player:GetAttribute(Kit.House.ReduceMotion) == true then
		return
	end
	momentKind = HotbarMoment.kindOf(moment.kind)
	momentStart = os.clock()
	if momentStep == nil then
		momentStep = RunService.Heartbeat:Connect(function()
			if currentMoment() == nil then
				endMoment()
				return
			end
			pulse()
		end)
	end
end

-- ---------------------------------------------------------------- equipping

local function equip(index: number?)
	local h = humanoid()
	if h == nil then
		warnOnce(ROBLOX.Humanoid, "no Humanoid on the character: the bar can't equip")
		return
	end
	if index == equippedIndex() then
		return
	end
	local tool = if index ~= nil then slots[index] else nil
	if tool ~= nil then
		h:EquipTool(tool)
	else
		h:UnequipTools()
	end
end

local function act(action: HotbarRules.Action)
	local A = HotbarRules.ACTION
	if action.kind == A.Select and action.slot ~= nil then
		equip(HotbarRules.press(slots, equippedIndex(), action.slot))
	elseif action.kind == A.Prev or action.kind == A.Next then
		equip(HotbarRules.step(slots, equippedIndex(), if action.kind == A.Next then 1 else -1))
	elseif action.kind == A.PutAway then
		equip(nil)
	end
	-- A.Use, the gamepad's trigger, is the tool's bite or sip: ToolIntent's
end

-- the slot under a screen point (an InputObject's Position), nil off the bar
local function slotUnder(at: Vector3): number?
	local l, current = layout, bar
	if l == nil or current == nil then
		return nil
	end
	local origin = current.track.AbsolutePosition
	return View.hit(V, l, at.X - origin.X, at.Y - origin.Y, scale, current.track.CanvasPosition.X)
end

-- a press released: on its own slot a click (equip or put away), on another a swap
local function release(input: InputObject)
	local p = pressing
	if p == nil or input.UserInputType ~= p.kind or (p.kind == Enum.UserInputType.Touch and p.input ~= input) then
		return
	end
	pressing = nil
	if p.kind == Enum.UserInputType.Touch then
		hovered = nil
		names()
		if bar == nil or bar.track.CanvasPosition.X ~= p.scroll then
			return
		end
	end
	local from = HotbarRules.indexOf(slots, p.tool)
	local to = slotUnder(input.Position)
	if from == nil or to == nil then
		return
	elseif to == from then
		equip(HotbarRules.press(slots, equippedIndex(), from))
	elseif not (p.kind == Enum.UserInputType.Touch and layout ~= nil and layout.scrolls) then
		slots = HotbarRules.swap(slots, from, to)
		invalidate()
	end
end

-- ---------------------------------------------------------------- the carried tools

local function bind(life: HudProps.Scope, tool: Tool, slot: ImageButton)
	table.insert(life, tool.AttributeChanged:Connect(invalidate))
	table.insert(life, tool:GetPropertyChangedSignal("ToolTip"):Connect(invalidate))
	table.insert(
		life,
		slot.MouseEnter:Connect(function()
			if hovered ~= tool then
				hovered = tool
				names()
			end
		end)
	)
	table.insert(
		life,
		slot.MouseLeave:Connect(function()
			if hovered == tool then
				hovered = nil
				names()
			end
		end)
	)
	table.insert(
		life,
		slot.InputBegan:Connect(function(input: InputObject)
			if PRESS_INPUT[input.UserInputType] and bar ~= nil and pressing == nil then
				pressing =
					{ tool = tool, kind = input.UserInputType, scroll = bar.track.CanvasPosition.X, input = input }
				if input.UserInputType == Enum.UserInputType.Touch then
					hovered = tool
					names()
				end
			end
		end)
	)
end
local model: HotbarModel.Deps = {
	view = Kit.Food.Menu.Card,
	player = player,
	reduceMotion = Kit.Motion.ReduceMotion,
	utensil = T.UtensilAttribute,
	held = Kit.Food.Eat.HeldName,
	stage = Kit.Food.Mesh.StageAttribute,
	menu = menuModel,
	onBuilt = function(has)
		if not has then
			warnOnce(GUI_NAME, "preview unavailable, using static art")
		end
	end,
}
local function clear()
	if bar ~= nil then
		scroll = bar.track.CanvasPosition.X
		bar = nil
	end
	if content ~= nil then
		Fusion.doCleanup(content)
		content = nil
	end
end
local function measure(screen: HudViewport.Snapshot): HudRegions.Claim?
	under = EdgeBox.read(player, DECKS_BOX, screen.origin) ~= nil
	if not HotbarRules.visible(HotbarRules.count(slots), photo, under) then
		return nil
	end
	local area = HudRegions.area(screen, D)
	local phone = screen.phone == true
	local nextScale = HotbarRules.scale(screen.scale, D.PanelMinScale)
	local l = HotbarRules.layout(V, HotbarRules.span(slots), area.w, area.h, nextScale, {})
	if layout == nil or l.width ~= layout.width or compact ~= phone or scale ~= nextScale then
		dirty = true
	end
	layout, compact, scale = l, phone, nextScale
	local w, h = Carry.reserve(compact, slots)
	return {
		region = HudRegions.Region.Hotbar,
		priority = HudHost.Priority.Status,
		visible = true,
		size = { w = math.min(area.w, math.max(w, l.width) * scale), h = (h + l.height) * scale },
	}
end
local function apply(box: HudRegions.Rect?)
	local l = layout
	if box == nil or l == nil then
		clear()
		pressing = nil
		hovered = nil
		return
	end
	local mounted = bar
	local current: Carry.Bar
	if mounted == nil or dirty or limit ~= box.w then
		limit = box.w
		clear()
		local life = Fusion.scoped(Fusion)
		content = life
		current = Carry.mount(life, {
			inventory = snapshot(),
			limit = box.w / scale,
			layout = l,
			scroll = math.clamp(scroll, 0, l.contentWidth - l.width),
			bind = bind,
			model = model,
			read = itemOf,
		})
		life:New("UIScale")({ Scale = scale, Parent = current.root })
		current.root.Parent = gui
		bar = current
		dirty = false
		pulse()
	else
		current = mounted
	end
	current.root.Position = UDim2.fromOffset(box.x + (box.w - l.width * scale) / 2, box.y + box.h - l.height * scale)
end
session:add(HudHost.claim(GUI_NAME, measure, apply))

-- every Tool carried now: the Backpack's, then the one in hand
local function carried(): { Tool }
	local out: { Tool } = {}
	for _, holder in { player:FindFirstChildOfClass(ROBLOX.Backpack), player.Character } do
		for _, child in (holder :: Instance):GetChildren() do
			if child:IsA(ROBLOX.Tool) then
				table.insert(out, child :: Tool)
			end
		end
	end
	return out
end

local function heldTool(): Tool?
	local character = player.Character
	local t = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Tool) else nil
	return if t ~= nil and t:IsA(ROBLOX.Tool) then t :: Tool else nil
end

local function resync()
	slots = HotbarRules.sync(slots, carried())
	if hovered ~= nil and HotbarRules.indexOf(slots, hovered) == nil then
		hovered = nil
	end
	local held = heldTool()
	if held ~= equipped then
		endMoment()
		equipped = held
		switchedAt = if held ~= nil then os.clock() else nil
		task.delay(V.NameSeconds, names)
	end
	invalidate()
end

local queued = false
local function queue()
	if not queued then
		queued = true
		task.defer(function()
			queued = false
			resync()
		end)
	end
end

-- ---------------------------------------------------------------- HANDS FULL

local tick: Sound? = nil
local function playTick()
	local key = Kit.Food.Hand.Sounds.Spot
	local asset = Kit.Sound.Assets[key]
	if asset == nil then
		warnOnce(key, "no Kit.Sound.Assets." .. key .. ": HANDS FULL is silent")
		return
	end
	if tick == nil then
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. asset.id
		s.Volume = asset.volume
		s.Parent = SoundService
		tick = session:add(s)
	end
	SoundService:PlayLocalSound(tick :: Sound)
end

local function handsFull()
	fullShown += 1
	local mine = fullShown
	full = true
	names()
	playTick()
	task.delay(V.NameSeconds, function()
		if fullShown == mine then
			full = false
			names()
		end
	end)
end

-- the player's own bites: Remotes.BiteMoment's character is theirs
local function listenMoment()
	BiteMomentLink.listen(folder, Kit, session, function(character: Model, moment: EatFxRules.Moment)
		if character == player.Character then
			startMoment(moment)
		end
	end)
end

-- connects to Remotes.ToolsResult once it is there (now, or when the server makes it)
local function listenResult()
	local name = ToolNames.REMOTE.ToolsResult
	local function try(): boolean
		local remotes = folder:FindFirstChild(Kit.Food.Eat.RemotesName)
		local r = if remotes ~= nil then remotes:FindFirstChild(name) else nil
		if r == nil or not r:IsA(REMOTE_EVENT) then
			return false
		end
		session:add((r :: RemoteEvent).OnClientEvent:Connect(function(_seq: any, _ok: any, reason: any)
			if reason == ToolNames.REASON.HandsFull then
				handsFull()
			end
		end))
		return true
	end
	if try() then
		return
	end
	warnOnce(name, "no Remotes." .. name .. " (" .. REMOTE_EVENT .. ") yet: listening for it; no HANDS FULL until then")
	local watch: RBXScriptConnection? = nil
	watch = session:add(folder.DescendantAdded:Connect(function(d: Instance)
		if d.Name == name and try() and watch ~= nil then
			watch:Disconnect()
		end
	end))
end

-- ---------------------------------------------------------------- wiring

local function backpackOff()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end

local holders = Scope.new() -- the current character's and Backpack's signals
local function watchHolders()
	holders:clean()
	for _, holder in { player.Character, player:FindFirstChildOfClass(ROBLOX.Backpack) } do
		if holder ~= nil then
			holders:add(holder.ChildAdded:Connect(queue))
			holders:add(holder.ChildRemoved:Connect(queue))
		end
	end
	queue()
end
session:add(function()
	holders:clean()
end)

local function onInput(input: InputObject, processed: boolean)
	local kind = DEVICE_OF[input.UserInputType]
	if kind ~= nil and kind ~= device then
		device = kind
		invalidate()
	end
	if processed or photo or under then
		return -- typed into a box, or photo mode or the hall DJ panel has the keys
	end
	local action = HotbarRules.action(V, input.KeyCode.Name)
	if action ~= nil then
		act(action)
	end
end

backpackOff()
session:add(player.CharacterAdded:Connect(watchHolders))
session:add(player.ChildAdded:Connect(function(child: Instance)
	if child:IsA(ROBLOX.Backpack) then
		watchHolders()
	end
end))
session:add(player:GetAttributeChangedSignal(Kit.PhotoMode.Attribute):Connect(function()
	photo = player:GetAttribute(Kit.PhotoMode.Attribute) == true
	if not photo then
		backpackOff()
	end
	invalidate()
end))
session:add(UserInputService.InputBegan:Connect(onInput))
session:add(UserInputService.InputEnded:Connect(release))
session:add(UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
	local d = DEVICE_OF[kind]
	if d ~= nil and d ~= device then
		device = d
		invalidate()
	end
end))
listenResult()
listenMoment()
watchHolders()
session:add(gui.Destroying:Connect(function()
	endMoment()
	session:clean()
	clear()
	Fusion.doCleanup(scope)
	for _, modelCopy in menuModels do
		modelCopy:Destroy()
	end
end))
