--!strict
-- The tools' hotbar on each client (brief 37 answers 9, 16, 26, 34 to 45, 49, 56 to 58, 90, 92): thin wiring over the
-- pure HotbarRules (slots, keys, layout), HotbarRing (each slot's ring) and HotbarItem (a Tool's attributes as a ring
-- item), and the draw modules HotbarSlot (one slot) and HotbarModel (its turning model). Every value is
-- Kit.Food.Tools.Hotbar's or Kit.Display's; every name Kit's, ToolNames' or a table below.
--   The bar lists every Tool the player carries, in the Backpack or in hand: food and drink (Kit.Food.Tools.ToolAttr) and
-- gear (Kit.Food.Tools.GearAttribute: glowsticks, and a role kit's work tools in the WORK tone), one slot each, a new
-- one in the first free slot from the left (HotbarRules.sync, on a deferred resync so a Tool moving between the Backpack and the hand keeps its slot).
-- Roblox's own backpack is off (StarterGui:SetCoreGuiEnabled(Backpack, false), again whenever photo mode ends, since
-- photo mode puts back the core UI it found). The bar shows while anything is carried, not in photo mode
-- (Kit.PhotoMode.Attribute on the LocalPlayer) and not while the hall DJ panel shows (its published box, EdgeBox under
-- Kit.Display.EdgeDecks, is there: the panel fills the screen's lower part); its frame hides, so photo mode's own hold on
-- the ScreenGui is untouched.
--   Equipping: the keys 1 to 0, a click or tap on a slot (the same slot again puts it away), the gamepad's D-pad steps
-- and B puts away (HotbarRules.action, press, step), all through Humanoid:EquipTool and UnequipTools; a key typed into
-- a text box, or any key in photo mode or while the hall DJ panel shows, is ignored. The gamepad's trigger (a bite or sip) is ToolIntent's, not the
-- bar's; the mouse wheel is no action. Dragging a slot onto another swaps them (not on a touch screen while the bar
-- scrolls: a drag there scrolls).
--   Drawing: HotbarRing.ring per slot, lit when equipped; the key numbers on the keyboard only; the model (HotbarModel:
-- the Tool's copy, or a portion tool's MENU model, built by MenuCardFood as the MENU's cards build it) turns while
-- hovered; the name pill (HudChips' small pill, the Tool's ToolTip or Name) above the hovered slot, and above the
-- equipped one for V.NameSeconds after a switch; HANDS FULL (Kit.Food.Tools.HandsFullWord, HudChips' large pill) above
-- the bar with the soft refusal tick (Kit.Food.Hand.Sounds.Spot) when Remotes.ToolsResult reports
-- ToolNames.REASON.HandsFull, shown as long as a switch's name (V.NameSeconds), the name pill hidden meanwhile.
--   The screen and its touch are HudViewport's (Studio's phone override, Kit.Display.ViewportOverrideAttribute).
--   Remotes.ToolsResult (seq, ok, reason) is the tools' server's; until it exists the bar listens for it (a warning,
-- once) and nothing errors.
--   An open edge panel: the bar keeps clear of it (answer 56). The panel the LocalPlayer's Kit.Display.EdgeOpenAttribute
-- names publishes its box (ReplicatedStorage.DalbitPlayer.EdgeBox, whose header is the contract and lists who does), and
-- that box (with, on touch, the jump button's box Sprint publishes: HotbarRules.obstacles) is HotbarRules.layout's
-- obstacle: the bar sits above it, or beside it when it is as tall as the screen, never over the jump button. An
-- open panel with no box published leaves the bar at the bottom (a warning, once per panel); a box with no room beside
-- it hides the bar until the room comes back (HotbarRules' covered, as the compact MOON panel on a phone: a warning,
-- once; board-check R3-7). The hall DJ panel (an edge panel too) hides the bar instead.
--   The right-edge discs: the bar keeps clear of their column too (HotbarRules.rail of the discs standing, each where
-- every disc's client places it: EdgeSlot.place on this GUI, which keeps to the same insets, with the presence
-- (Kit.Display.EdgePresence), the rail's cover (EdgeCoverAttribute) and the jump button's top), so beside a full-height
-- panel it hides rather than stand under the discs; a change of a disc's presence or the cover lays it out again.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.Hotbar. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/Hotbar.client.luau.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local HotbarSlot = require("./HotbarSlot")
local MenuCardFood = require("./MenuCardFood")
local MenuData = require("./MenuData")
local Scope = require("./Scope")
local ToolNames = require("./ToolNames")

-- the shared Kit and the player system's HUD modules, by name (their one definition here), and their types from their
-- fixed locations (types only, never run)
local SHARED = table.freeze({ Folder = "DalbitShared", Kit = "Kit" })
local PLAYER = table.freeze({
	Folder = "DalbitPlayer",
	HudText = "HudText",
	HudLook = "HudLook",
	HudChips = "HudChips",
	HudIcons = "HudIcons",
	HudNames = "HudNames",
	SettingsRules = "SettingsRules",
	EdgeBox = "EdgeBox",
	EdgeSlot = "EdgeSlot",
	HudViewport = "HudViewport",
})
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type HudTextT = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type HudLookT = typeof(require(ReplicatedStorage.DalbitPlayer.HudLook))
type HudChipsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
type HudIconsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
type HudNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.HudNames))
type SettingsRulesT = typeof(require(ReplicatedStorage.DalbitPlayer.SettingsRules))
type EdgeBoxT = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeBox))
type EdgeSlotT = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeSlot))
type HudViewportT = typeof(require(ReplicatedStorage.DalbitPlayer.HudViewport))
local Kit = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.Kit)) :: KitT
local playerFolder = ReplicatedStorage:WaitForChild(PLAYER.Folder)
local HudText = require(playerFolder:WaitForChild(PLAYER.HudText)) :: HudTextT
local HudLook = require(playerFolder:WaitForChild(PLAYER.HudLook)) :: HudLookT
local HudChips = require(playerFolder:WaitForChild(PLAYER.HudChips)) :: HudChipsT
local HudIcons = require(playerFolder:WaitForChild(PLAYER.HudIcons)) :: HudIconsT
local HudNames = require(playerFolder:WaitForChild(PLAYER.HudNames)) :: HudNamesT
local SettingsRules = require(playerFolder:WaitForChild(PLAYER.SettingsRules)) :: SettingsRulesT
local EdgeBox = require(playerFolder:WaitForChild(PLAYER.EdgeBox)) :: EdgeBoxT
local EdgeSlot = require(playerFolder:WaitForChild(PLAYER.EdgeSlot)) :: EdgeSlotT
local HudViewport = require(playerFolder:WaitForChild(PLAYER.HudViewport)) :: HudViewportT

local T = Kit.Food.Tools
local V = T.Hotbar
local D = Kit.Display
local player = Players.LocalPlayer
local folder = script.Parent

-- the instances made here, Roblox's own names, and the properties watched
local NAMES = table.freeze({ Gui = "DalbitHotbar", Root = "Hotbar", Bar = "Bar", Name = "Name", Full = "HandsFull" })
local ROBLOX = table.freeze({ PlayerGui = "PlayerGui", Backpack = "Backpack", Humanoid = "Humanoid", Tool = "Tool" })
local PROPS = table.freeze({ AbsoluteSize = "AbsoluteSize", CanvasPosition = "CanvasPosition" })
local REMOTE_EVENT = ToolNames.REMOTE_CLASS[ToolNames.REMOTE.ToolsResult]
local CENTRE, BOTTOM = 0.5, 1 -- anchor shares
local CLEAR = 1 -- a transparency: nothing drawn
local LIST_SEP = "," -- between the disc names in Kit.Display.EdgeButtons
local HIDDEN_BAR = 0 -- the bar's scrollbar: none (the bar scrolls by drag, swipe or wheel over it)

local ITEM_NAMES: HotbarItem.Names = table.freeze({
	Kind = T.ToolAttr.Kind,
	BitesLeft = T.ToolAttr.BitesLeft,
	BitesTotal = T.ToolAttr.BitesTotal,
	Empty = T.ToolAttr.Empty,
	Gear = T.GearAttribute,
	GearDance = T.GearDance,
	GearWork = ToolNames.GEAR.Work,
})
local ICONS: HotbarItem.Icons =
	table.freeze({ gear = HudIcons.Name.glow, vessel = HudIcons.Name.glass, food = HudIcons.Name.chopsticks })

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

-- ---------------------------------------------------------------- the GUI

local gui = Instance.new("ScreenGui")
gui.Name = NAMES.Gui
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = Kit.House.HudDisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
-- the HUD's frame: the screen in HUD px under the HUD's UIScale
local root = Instance.new("Frame")
root.Name = NAMES.Root
root.BackgroundTransparency = CLEAR
root.BorderSizePixel = 0
root.Visible = false
root.Parent = gui
local uiScale = Instance.new("UIScale")
uiScale.Parent = root
local bar = Instance.new("ScrollingFrame")
bar.Name = NAMES.Bar
bar.BackgroundTransparency = CLEAR
bar.BorderSizePixel = 0
bar.ScrollingDirection = Enum.ScrollingDirection.X
bar.ScrollBarThickness = HIDDEN_BAR
bar.Parent = root
local namePill = HudChips.pill(root, { text = "", size = HudNames.PillSize.Small }) -- its words come with each name
namePill.root.Name = NAMES.Name
namePill.root.AnchorPoint = Vector2.new(CENTRE, BOTTOM)
namePill.root.Visible = false
local fullPill = HudChips.pill(root, { text = T.HandsFullWord, size = HudNames.PillSize.Large })
fullPill.root.Name = NAMES.Full
fullPill.root.AnchorPoint = Vector2.new(CENTRE, BOTTOM)
fullPill.root.Visible = false
gui.Parent = player:WaitForChild(ROBLOX.PlayerGui)
session:add(gui)
HudViewport.confine(gui)

-- ---------------------------------------------------------------- state

-- a carried Tool's slot; clean() ends its signals and removes its slot and model
type View = { tool: Tool, slot: HotbarSlot.Slot, model: HotbarModel.Picture, clean: () -> () }

local slots: HotbarRules.Slots<Tool> = {}
local views: { [Tool]: View } = {}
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
local pressing: { tool: Tool, kind: Enum.UserInputType }? = nil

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

local slotDeps: HotbarSlot.Deps = {
	V = V,
	inset = D.Unit,
	led = HudLook.color(HudLook.Name.Led),
	work = Kit.Food.Hand.GlowColor,
	HudText = HudText,
	HudIcons = HudIcons,
	HudLook = HudLook,
}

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

local function drawSlot(view: View)
	local item = itemOf(view.tool)
	local isEquipped = view.tool == equipped
	local ring = HotbarRing.ring(V, item, isEquipped, if isEquipped then currentMoment() else nil)
	view.slot.ring(ring)
	view.model.strength(ring.model)
	local index = HotbarRules.indexOf(slots, view.tool)
	local key = if index ~= nil and HotbarRules.showKeys(shownDevice()) then HotbarRules.keyLabel(V, index) else nil
	view.slot.key(key)
end

local function drawAll()
	for _, view in views do
		drawSlot(view)
	end
end

local function endMoment()
	momentKind = nil
	if momentStep ~= nil then
		momentStep:Disconnect()
		momentStep = nil
	end
	drawAll()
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
			for _, view in views do
				if view.tool == equipped then
					drawSlot(view)
				end
			end
		end)
	end
end

-- a slot's centre in HUD px from the screen's left, the bar scrolled as it is now
local function slotCentre(l: HotbarRules.Layout, index: number): number
	return l.x + (index - 1) * (V.Slot + V.Gap) + V.Slot / 2 - bar.CanvasPosition.X
end

-- a pill's centre held so the pill stays V.Margin inside the screen's sides
local function heldX(pill: Frame, x: number): number
	local half = pill.AbsoluteSize.X / scale / 2
	local width = root.Size.X.Offset
	return math.clamp(x, math.min(V.Margin + half, width / 2), math.max(width - V.Margin - half, width / 2))
end

-- the name pill: over the hovered slot, else over the equipped one for V.NameSeconds after a switch
local function names()
	local l = layout
	local now = os.clock()
	local shown: Tool? = nil
	if hovered ~= nil and HotbarRules.indexOf(slots, hovered) ~= nil then
		shown = hovered
	elseif equipped ~= nil and HotbarRules.nameShown(V, false, true, switchedAt, now) then
		shown = equipped
	end
	local index = if shown ~= nil then HotbarRules.indexOf(slots, shown) else nil
	if l == nil or shown == nil or index == nil or fullPill.root.Visible then
		namePill.root.Visible = false
		return
	end
	HudChips.text(namePill, HotbarItem.name(shown.ToolTip, shown.Name))
	namePill.root.Position = UDim2.fromOffset(heldX(namePill.root, slotCentre(l, index)), l.y - V.Gap)
	namePill.root.Visible = true
end

-- the right-edge discs' column in the GUI's px (HotbarRules.rail): each disc standing where its own client places it
local function railBox(size: Vector2, jump: HotbarRules.Rect?): HotbarRules.Rect?
	local s = SettingsRules.scale(HudViewport.height(D.ReferenceHeight), D)
	local jumpTop = if jump ~= nil then jump.y else nil
	local shown = EdgeSlot.shown(player, D.EdgePresence)
	local keep = player:GetAttribute(D.EdgeCoverAttribute)
	local safeRight = HudViewport.safeRight(gui)
	local discs: { HotbarRules.Disc } = {}
	for _, name in string.split(D.EdgeButtons, LIST_SEP) do
		if EdgeSlot.shows(name, keep) then
			local standing = EdgeSlot.standing(D.EdgeButtons, name, shown, keep)
			local slot = EdgeSlot.place(D.EdgeButtons, name, standing, size.Y, s, D, jumpTop, safeRight)
			if slot ~= nil then
				table.insert(discs, slot)
			end
		end
	end
	return HotbarRules.rail(discs, size.X, size.Y)
end

-- what the bar keeps clear of, in the GUI's px (HotbarRules.obstacles): the disc column; the open edge panel's published
-- box (EdgeBox) and, on touch, the jump button's; nothing in photo mode or under the hall DJ panel (each hides the bar)
local function obstacles(size: Vector2): { HotbarRules.Rect }
	if photo or under then
		return {}
	end
	local jump = EdgeBox.read(player, D.EdgeJumpAttribute, gui.AbsolutePosition)
	local rail = railBox(size, jump)
	local open = player:GetAttribute(D.EdgeOpenAttribute)
	if type(open) ~= "string" then
		return HotbarRules.obstacles(nil, nil, rail)
	end
	local box = EdgeBox.read(player, EdgeBox.name(D.EdgeBoxAttribute, open), gui.AbsolutePosition)
	if box == nil then
		warnOnce(open, "the open " .. open .. " panel publishes no box (EdgeBox): the bar stays at the screen's bottom")
	end
	-- on touch the jump button too (Sprint's published box), so the bar never stands beside the panel over it
	return HotbarRules.obstacles(box, jump, rail)
end

local function place()
	local size = HudViewport.area(gui)
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	under = EdgeBox.read(player, DECKS_BOX, gui.AbsolutePosition) ~= nil
	scale = HotbarRules.scale(SettingsRules.scale(size.Y, D), D.PanelMinScale)
	uiScale.Scale = scale
	root.Size = UDim2.fromOffset(size.X / scale, size.Y / scale)
	local span = HotbarRules.span(slots)
	local l = HotbarRules.layout(V, span, size.X, size.Y, scale, obstacles(size))
	if l.covered then
		warnOnce(NAMES.Bar, "no room clear of the open panel and the edge discs: the bar hides until there is")
	end
	layout = l
	bar.Position = UDim2.fromOffset(l.x, l.y)
	bar.Size = UDim2.fromOffset(l.width, l.height)
	bar.CanvasSize = UDim2.fromOffset(l.contentWidth, l.height)
	bar.ScrollingEnabled = l.scrolls
	for i, tool in slots do
		local view = views[tool]
		if view ~= nil then
			view.slot.root.Position = UDim2.fromOffset((i - 1) * (V.Slot + V.Gap), 0)
		end
	end
	fullPill.root.Position = UDim2.fromOffset(l.x + l.width / 2, l.y - V.Gap)
	root.Visible = HotbarRules.visible(HotbarRules.count(slots), photo, under, l.covered)
	names()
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
	local l = layout
	if l == nil then
		return nil
	end
	local y = (at.Y - root.AbsolutePosition.Y) / scale
	if y < l.y or y > l.y + l.height then
		return nil
	end
	return HotbarRules.slotAt(V, l, (at.X - root.AbsolutePosition.X) / scale, bar.CanvasPosition.X)
end

-- a press released: on its own slot a click (equip or put away), on another a swap
local function release(input: InputObject)
	local p = pressing
	if p == nil or input.UserInputType ~= p.kind then
		return
	end
	pressing = nil
	local from = HotbarRules.indexOf(slots, p.tool)
	local to = slotUnder(input.Position)
	if from == nil or to == nil then
		return
	elseif to == from then
		equip(HotbarRules.press(slots, equippedIndex(), from))
	elseif not (p.kind == Enum.UserInputType.Touch and layout ~= nil and layout.scrolls) then
		slots = HotbarRules.swap(slots, from, to)
		place()
		drawAll()
	end
end

-- ---------------------------------------------------------------- the carried tools

local function hover(view: View, on: boolean)
	view.model.turn(on)
	if on then
		hovered = view.tool
	elseif hovered == view.tool then
		hovered = nil
	end
	names()
end

local function watchSlot(view: View, s: Scope.Scope)
	local root_ = view.slot.root
	s:add(view.tool.AttributeChanged:Connect(function()
		drawSlot(view)
	end))
	s:add(root_.MouseEnter:Connect(function()
		hover(view, true)
	end))
	s:add(root_.MouseLeave:Connect(function()
		hover(view, false)
	end))
	s:add(root_.InputBegan:Connect(function(input: InputObject)
		if PRESS_INPUT[input.UserInputType] == true then
			pressing = { tool = view.tool, kind = input.UserInputType }
			if input.UserInputType == Enum.UserInputType.Touch then
				hover(view, true)
			end
		end
	end))
	s:add(root_.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			hover(view, false)
		end
	end))
end

local function makeView(tool: Tool): View
	local slot = HotbarSlot.new(bar, slotDeps)
	local scope = Scope.new()
	local model = HotbarModel.new(slot.picture, {
		view = Kit.Food.Menu.Card,
		player = player,
		reduceMotion = Kit.Motion.ReduceMotion,
		utensil = T.UtensilAttribute,
		held = Kit.Food.Eat.HeldName,
		stage = Kit.Food.Mesh.StageAttribute,
		menu = menuModel,
		onBuilt = function(has: boolean)
			local item = itemOf(tool)
			if not has and not item.gear then
				warnOnce(tool.Name, tool.Name .. " has no visible parts to show: its slot shows a glyph")
			end
			slot.glyph(if has then nil else HotbarItem.icon(item, ICONS))
		end,
	})
	scope:add(model.destroy)
	scope:add(slot.destroy)
	local view: View = {
		tool = tool,
		slot = slot,
		model = model,
		clean = function()
			scope:clean()
		end,
	}
	watchSlot(view, scope)
	model.show(tool)
	return view
end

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
	for tool, view in views do
		if HotbarRules.indexOf(slots, tool) == nil then
			view.clean()
			views[tool] = nil
			if hovered == tool then
				hovered = nil
			end
		end
	end
	for _, tool in slots do
		if views[tool] == nil then
			views[tool] = makeView(tool)
		end
	end
	local held = heldTool()
	if held ~= equipped then
		equipped = held
		switchedAt = if held ~= nil then os.clock() else nil
		task.delay(V.NameSeconds, names)
	end
	place()
	drawAll()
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
	fullPill.root.Visible = true
	names()
	playTick()
	task.delay(V.NameSeconds, function()
		if fullShown == mine then
			fullPill.root.Visible = false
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
		drawAll()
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
	place()
end))
-- the presence attributes of the discs that come and go (Kit.Display.EdgePresence), by attribute
local presence: { [string]: string } = {}
for disc, attribute in EdgeSlot.presence(D.EdgePresence) do
	presence[attribute] = disc
end
session:add(player.AttributeChanged:Connect(function(name: string)
	local edge = name == D.EdgeOpenAttribute or name == D.EdgeJumpAttribute or name == D.EdgeCoverAttribute
	if edge or presence[name] ~= nil or EdgeBox.isName(D.EdgeBoxAttribute, name) then
		place()
	end
end))
session:add(gui:GetPropertyChangedSignal(PROPS.AbsoluteSize):Connect(place))
for _, connection in
	HudViewport.watch(function()
		place()
		drawAll()
	end)
do
	session:add(connection)
end
session:add(bar:GetPropertyChangedSignal(PROPS.CanvasPosition):Connect(names))
session:add(namePill.root:GetPropertyChangedSignal(PROPS.AbsoluteSize):Connect(names))
session:add(UserInputService.InputBegan:Connect(onInput))
session:add(UserInputService.InputEnded:Connect(release))
session:add(UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
	local d = DEVICE_OF[kind]
	if d ~= nil and d ~= device then
		device = d
		drawAll()
	end
end))
listenResult()
listenMoment()
watchHolders()
