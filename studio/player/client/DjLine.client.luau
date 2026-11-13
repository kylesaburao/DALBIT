--!strict
-- The DJ LINE disc and its edge panel on each client (brief 61 items 159, 165 and 169.2; docs/detail-notes/61/dj-ui/
-- DjLine.dc.html and PhoneDjLine.dc.html; docs/detail-notes/61/dj-workflow.md section 2). Thin glue: the flow is
-- MixLineDiscFlow's state machine (this script turns signals into its events and applies its effects), the panel's content
-- MixLinePanel.model's, its look DjLinePanelView's and its place on the screen DjLineScreen.rail's and MixLinePanelLayout's.
-- The disc (EdgeDisc, the queue glyph, DJ LINE its hover label) stands among the right-edge discs by EdgeSlot as
-- Kit.DjLine.EdgeName, present while the server keeps Kit.DjLine.MusicAreaAttribute set to the player's venue's id
-- (Kit.Display.EdgePresence, EdgeSlot.present; its changes are the flow's AreaEntered and AreaLeft, however the player left). Its ring pulses (EdgeDisc Pulse; still under
-- reduce motion) while the line has news the player hasn't seen (MixLineDisc.pending of MixLineNames.PanelMine's MarkAt and
-- MarkEndsAt against the flow's seenAt): it stays until the panel is opened (item 169.2). The panel is one of the edge panels
-- (EdgeSlot.panel: its open and shut are the flow's Opened and Closed; the disc's press is Toggle, the gamepad's B is Back).
-- It reads the Strip and PanelHall attributes of the line Configuration (MixVenues names.line, HallMixLine for the hall) of
-- the venue it is bound to (MixBound; a change of venue drops the last venue's and is an Answer) and the player's Mine and
-- PanelMine attributes; any change is the flow's Answer and draws again. On a phone, while it is the open edge panel, it covers the rail
-- (Kit.Display.EdgeCoverAttribute names the DJ LINE disc, so the other discs hide and Sprint hides the jump button and RUN;
-- MixLineDisc.phoneHides, item 165.4). While it shows it publishes its box (EdgeBox, under its disc's name) and holds
-- the free mouse (HudModal.shared, under Kit.DjLine.EdgeName), so first person can click it. The flow's sends
-- go to MixNames.Remote.Request (the server checks them); UNLOCK's CONFIRM and DJ PASS go through the profile server as the
-- WORK chip's do (WorkState.profile: UnlockRole, BuyRobux of the Dj pass). A waiting press pulses its button
-- (MixLinePress). The gamepad's focus goes to the state's default control (MixLinePanel.focus) when the flow says. It
-- redraws when an attribute changes (coalesced to once a frame) and at the model's next clock second; nothing runs per
-- frame. The screen's size and whether it is touch are read through HudViewport (Studio's phone override), its GUI
-- confined to it; the disc re-places when the camera or its ViewportSize changes (HudViewport.watchCamera). Every connection and instance is the script's scope's.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.DjLine. Mirror of studio/player/client/DjLine.client.luau in
-- the project folder.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MixLineDisc = require("../DalbitMix/MixLineDisc")
local MixLineDiscFlow = require("../DalbitMix/MixLineDiscFlow")
local MixLineNames = require("../DalbitMix/MixLineNames")
local MixLinePanel = require("../DalbitMix/MixLinePanel")
local MixLinePanelLayout = require("../DalbitMix/MixLinePanelLayout")
local MixLinePress = require("../DalbitMix/MixLinePress")
local MixLineView = require("../DalbitMix/MixLineView")
local MixNames = require("../DalbitMix/MixNames")
local WorkNames = require("../DalbitWork/WorkNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local DjLinePanelView = require("./DjLinePanelView")
local DjLineScreen = require("./DjLineScreen")
local HudViewport = require("./HudViewport")
local EdgeBox = require("./EdgeBox")
local EdgeDisc = require("./EdgeDisc")
local EdgeSlot = require("./EdgeSlot")
local HudIcons = require("./HudIcons")
local HudModal = require("./HudModal")
local HudNames = require("./HudNames")
local LineWhenChild = require("./LineWhenChild")
local MixBound = require("./MixBound")
local PlayerNames = require("./PlayerNames")
local ProfileState = require("./ProfileState")
local SettingsRules = require("./SettingsRules")
local WorkState = require("./WorkState")

local MODULE = "DjLine: "
local NAME = Kit.DjLine.EdgeName
local D, LOOK = Kit.Display, Kit.DjLine.Look
local GUI_NAME = "DjLine"
local BACK_ACTION = "DjLineBack" -- the ContextActionService action of the panel's B
-- B: one step over Roblox's High priority, as every open edge panel's B (MoonInput's), over the cards' B
local BACK_PRIORITY = Enum.ContextActionPriority.High.Value + 1
local BACK_KEY = Enum.KeyCode.ButtonB
local ABSOLUTE_SIZE = "AbsoluteSize"
local HALF = 0.5
local GAMEPAD = Enum.UserInputType.Gamepad1.Name -- the last input's name starts with it while a gamepad is in use
-- the DJ role's key in Kit.Profile.RoleLocks and Kit.Store.Passes: the roster role the line seats
local DJ_LOCK = WorkNames.Role.Dj
local Act = MixLinePanel.Act
local Phase, Kind, PanelAction = MixLineDiscFlow.Phase, MixLineDiscFlow.Kind, MixLineDiscFlow.PanelAction
local Motion = HudNames.Motion
assert(
	Kit.Profile.RoleLocks[DJ_LOCK] ~= nil and Kit.Store.Passes[DJ_LOCK] ~= nil,
	MODULE .. "no DJ lock or pass in Kit"
)

local player = Players.LocalPlayer
local scope = Scope.new()
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string, message: string)
	if not warned[reason] then
		warned[reason] = true
		warn(MODULE .. message)
	end
end

-- ---------------------------------------------------------------- the screen, through HudViewport
local gui = Instance.new("ScreenGui")
-- the screen the panel lays out for, px: the GUI's width and the screen's height (Studio's phone override, else the real)
local function screenSize(): Vector2
	return Vector2.new(HudViewport.area(gui).X, HudViewport.height(D.ReferenceHeight))
end
local function touch(): boolean
	return HudViewport.touch(UserInputService.TouchEnabled)
end
local SPACING: SettingsRules.Sizes & EdgeSlot.Spacing = table.freeze({
	ReferenceHeight = D.ReferenceHeight,
	MinScale = D.MinScale,
	MaxScale = D.MaxScale,
	ScreenMargin = D.ScreenMargin,
	ButtonSize = D.ButtonSize,
	ButtonGap = D.ButtonGap,
	RowGap = D.RowGap,
	TargetSpacing = D.TargetSpacing,
})
local function hudScale(): number
	return SettingsRules.scale(screenSize().Y, SPACING)
end

-- ---------------------------------------------------------------- presses
local request: RemoteEvent? = nil
local function send(verb: string)
	local remote = request
	if remote == nil then
		warnOnce("remote", MixNames.Remote.Request .. " is not there yet: a press is dropped")
		return
	end
	remote:FireServer({ [MixNames.Field.Verb] = verb })
end
LineWhenChild(ReplicatedStorage, MixNames.Remote.Parent, scope, function(folder)
	LineWhenChild(folder, MixNames.Remote.Request, scope, function(remote)
		if remote:IsA("RemoteEvent") then
			request = remote
		else
			warnOnce("remoteclass", MixNames.Remote.Request .. " is not a RemoteEvent: DJ LINE presses are off")
		end
	end)
end)

-- the role's prices as numbers (the MOON unlock; the pass's Robux while it can be bought: it has an Id and the player's
-- policy allows Robux purchases, ProfileState.canBuy; else no DJ PASS) and the MOON balance around the price from the
-- profile's State as the MOON panel reads it (ProfileState, the one listener; nil until a State arrives)
local function unlockOf(): MixLinePanel.Unlock
	local lock, pass = Kit.Profile.RoleLocks[DJ_LOCK], Kit.Store.Passes[DJ_LOCK]
	local view = ProfileState.view()
	local b = MixLinePanel.balance(if view ~= nil then view.balance else nil, lock.Moon)
	return {
		moon = lock.Moon,
		robux = if pass.Id ~= nil and ProfileState.canBuy() then pass.Robux else nil,
		passName = pass.Name,
		now = b.now,
		after = b.after,
		short = b.short,
	}
end

-- ---------------------------------------------------------------- the GUI: the disc and the panel
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = Kit.House.HudDisplayOrder
gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
scope:add(gui)
HudViewport.confine(gui)

local config: Instance? = nil
local flow = MixLineDiscFlow.new()
local lastModel: MixLinePanel.Model? = nil
local schedule: () -> ()
local feed: (event: MixLineDiscFlow.Event) -> ()

local function event(kind: string): MixLineDiscFlow.Event
	return { kind = kind, verb = nil, act = nil, enabled = nil, row = nil, part = nil }
end

local panel: EdgeSlot.Panel
local disc = EdgeDisc.new(gui, {
	name = NAME,
	icon = HudIcons.Name.queue,
	label = MixNames.Words.DjLine,
	onActivated = function()
		feed(event(Kind.Toggle))
	end,
})
disc.root.AnchorPoint = Vector2.new(1, HALF)
disc.root.Visible = false

-- a panel button pressed: the flow decides what it does
local function onPress(row: number, part: number)
	local model = lastModel
	local p = if model ~= nil and model.rows[row] ~= nil then model.rows[row].parts[part] else nil
	if p == nil then
		warnOnce("press", "a press on a part the panel no longer draws is dropped")
		return
	end
	feed({ kind = Kind.Press, verb = p.verb, act = p.act, enabled = p.enabled, row = row, part = part })
end
local view = DjLinePanelView.new(gui, { press = onPress })
scope:add(function()
	view.destroy()
end)
for _, connection in EdgeBox.publish(player, view.frame, EdgeBox.name(D.EdgeBoxAttribute, NAME)) do
	scope:add(connection)
end

-- ---------------------------------------------------------------- the rail (DjLineScreen) and the disc
local function rail(phone: boolean): DjLineScreen.Rail
	local size = HudViewport.area(gui)
	return DjLineScreen.rail({
		order = D.EdgeButtons,
		name = NAME,
		present = EdgeSlot.shown(player, D.EdgePresence),
		keep = player:GetAttribute(D.EdgeCoverAttribute),
		w = size.X,
		h = size.Y,
		s = hudScale(),
		spacing = SPACING,
		jump = if touch() then EdgeBox.read(player, D.EdgeJumpAttribute, gui.AbsolutePosition) else nil,
		safeRight = HudViewport.safeRight(gui),
		phone = phone,
		runGap = Kit.Player.SprintDiscGap,
	})
end

local function isPhone(): boolean
	local size = screenSize()
	return MixLinePanelLayout.isPhone(size.X, size.Y, LOOK)
end

local function placeDisc()
	local r = rail(isPhone())
	local slot = r.slot
	disc.root.Visible = slot ~= nil and r.shown
	if slot ~= nil then
		disc.root.Size = UDim2.fromOffset(slot.size, slot.size)
		disc.root.Position = UDim2.new(1, -slot.inset, HALF, -slot.rise)
	end
end

-- ---------------------------------------------------------------- the model and the draw
local function playerGet(name: string): unknown
	return player:GetAttribute(name)
end
local function configGet(name: string): unknown
	local source = config
	return if source ~= nil then source:GetAttribute(name) else nil
end

local function gamepadInUse(): boolean
	return string.find(UserInputService:GetLastInputType().Name, GAMEPAD, 1, true) == 1
end

local function focusDefault()
	local model = lastModel
	if model == nil or not gamepadInUse() then
		return
	end
	local row, part = MixLinePanel.focus(model)
	local target = if row ~= nil and part ~= nil then view.button(row, part) else nil
	if target ~= nil then
		GuiService.SelectedObject = target
	end
end

-- the rail's cover on a phone while this panel is the open one (item 165.4): only its own cover is set or cleared
local function cover(phone: boolean)
	local want = if MixLineDisc.phoneHides(phone, player:GetAttribute(D.EdgeOpenAttribute) :: string?, NAME)
		then NAME
		else nil
	local current = player:GetAttribute(D.EdgeCoverAttribute)
	if want ~= nil and current ~= want then
		player:SetAttribute(D.EdgeCoverAttribute, want)
	elseif want == nil and current == NAME then
		player:SetAttribute(D.EdgeCoverAttribute, nil)
	end
end

local function draw(model: MixLinePanel.Model, now: number)
	local phone = isPhone()
	cover(phone)
	local open = flow.phase == Phase.Open or flow.phase == Phase.Asking
	local r = rail(phone)
	view.frame.Visible = open and r.slot ~= nil
	HudModal.shared().hold(NAME, view.frame.Visible)
	if not view.frame.Visible then
		return
	end
	local display = DjLinePanelView.display()
	local p = MixLinePanelLayout.scale(screenSize().Y, display)
	local laid = MixLinePanelLayout.panel(model.rows, display, LOOK, DjLinePanelView.measure)
	local box = MixLinePanelLayout.box(laid, display)
	local rect = MixLinePanelLayout.place({
		viewH = HudViewport.area(gui).Y,
		hud = hudScale(),
		panel = { w = box.w * p, h = box.h * p },
		right = r.right,
		discTop = r.discTop,
		topbar = 0,
		safeBottom = 0,
		controls = r.controls,
	}, display)
	local selected = GuiService.SelectedObject
	local hadFocus = selected ~= nil and selected:IsDescendantOf(view.frame)
	view.render(model.rows, laid, rect, p)
	local pressed = flow.pressed
	if MixLinePress.look(flow.press, now) == MixLinePress.Look.Waiting and pressed ~= nil then
		view.pending(pressed.row, pressed.part)
	else
		view.pending(nil, nil)
	end
	if hadFocus and GuiService.SelectedObject == nil then
		focusDefault()
	end
end

local timed: thread? = nil
local function refresh()
	if timed ~= nil then
		task.cancel(timed)
		timed = nil
	end
	local now = Workspace:GetServerTimeNow()
	local open = flow.phase == Phase.Open or flow.phase == Phase.Asking
	local model = MixLinePanel.model({
		strip = MixLineView.stripOf(configGet),
		mine = MixLineView.mineOf(playerGet),
		hall = MixLinePanel.hallOf(configGet),
		extra = MixLinePanel.extraOf(playerGet),
		now = now,
		ask = flow.ask,
		unlock = unlockOf(),
		loading = config == nil,
		refused = MixLinePress.look(flow.press, now) == MixLinePress.Look.Refused,
	})
	lastModel = model
	if flow.ask ~= nil and model.ask == nil then
		feed(event(Kind.AskLapsed)) -- the confirm's moment passed; the feed draws again
		return
	end
	local markAt, markEndsAt = MixLinePanel.markOf(playerGet)
	local news = MixLineDisc.pending(markAt, markEndsAt, flow.seenAt, open, now)
	EdgeDisc.motion(disc, if news then Motion.Pulse else Motion.Still)
	EdgeDisc.lit(disc, open)
	draw(model, now)
	local wake: number? = model.refreshAt
	for _, at in { MixLinePress.nextChange(flow.press, now), if news then markEndsAt else nil } do
		if at ~= nil and (wake == nil or at < wake) then
			wake = at
		end
	end
	if wake ~= nil then
		timed = task.delay(math.max(0, wake - now), function()
			timed = nil
			refresh()
		end)
	end
end

local deferred: thread? = nil
function schedule()
	if deferred ~= nil then
		return
	end
	deferred = task.defer(function()
		deferred = nil
		refresh()
	end)
end

-- ---------------------------------------------------------------- the flow's effects
local function onBack(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		feed(event(Kind.Back))
	end
	return Enum.ContextActionResult.Sink
end

local function apply(effects: MixLineDiscFlow.Effects)
	if effects.send ~= nil then
		send(effects.send)
	end
	if effects.profile == Act.Unlock then
		WorkState.get().profile(Kit.Profile.Actions.UnlockRole, DJ_LOCK)
	elseif effects.profile == Act.Pass then
		WorkState.get().profile(Kit.Profile.Actions.BuyRobux, Kit.Store.Kinds.Pass, DJ_LOCK)
	end
	if effects.panel == PanelAction.Open then
		panel.open()
	elseif effects.panel == PanelAction.Close then
		panel.close()
	end
end

function feed(e: MixLineDiscFlow.Event)
	local was = flow.phase
	local effects
	flow, effects = MixLineDiscFlow.step(flow, e, Workspace:GetServerTimeNow())
	local open = flow.phase == Phase.Open or flow.phase == Phase.Asking
	local wasOpen = was == Phase.Open or was == Phase.Asking
	if open and not wasOpen then
		ContextActionService:BindActionAtPriority(BACK_ACTION, onBack, false, BACK_PRIORITY, BACK_KEY)
	elseif wasOpen and not open then
		ContextActionService:UnbindAction(BACK_ACTION)
		local selected = GuiService.SelectedObject
		if selected ~= nil and selected:IsDescendantOf(view.frame) then
			GuiService.SelectedObject = if disc.root.Visible then disc.root else nil
		end
	end
	apply(effects)
	refresh()
	if effects.focus then
		focusDefault()
	end
end

panel = EdgeSlot.panel(player, D.EdgeOpenAttribute, D.EdgePresence, NAME, function(isOpen: boolean)
	feed(event(if isOpen then Kind.Opened else Kind.Closed))
end)
scope:add(function()
	ContextActionService:UnbindAction(BACK_ACTION)
	HudModal.shared().hold(NAME, false)
	if player:GetAttribute(D.EdgeCoverAttribute) == NAME then
		player:SetAttribute(D.EdgeCoverAttribute, nil)
	end
	if player:GetAttribute(D.EdgeOpenAttribute) == NAME then
		player:SetAttribute(D.EdgeOpenAttribute, nil)
	end
end)

-- ---------------------------------------------------------------- what it follows
-- the disc's presence attribute: one event for entering the music area and one for leaving it, however the player left
local presence = EdgeSlot.presence(D.EdgePresence)[NAME]
local inArea = false
local function followArea()
	local now = EdgeSlot.present(player:GetAttribute(presence))
	if now ~= inArea then
		inArea = now
		feed(event(if now then Kind.AreaEntered else Kind.AreaLeft))
	end
end
for _, connection in
	EdgeSlot.watch(player, D.EdgePresence, function()
		followArea()
		placeDisc()
		schedule()
	end, D.EdgeJumpAttribute, D.EdgeCoverAttribute)
do
	scope:add(connection)
end
scope:add(gui:GetPropertyChangedSignal(ABSOLUTE_SIZE):Connect(function()
	placeDisc()
	schedule()
end))
for _, connection in
	HudViewport.watch(function()
		placeDisc()
		schedule()
	end)
do
	scope:add(connection)
end
for _, connection in
	HudViewport.watchCamera(function()
		placeDisc()
		schedule()
	end)
do
	scope:add(connection)
end

-- an attribute the panel reads changed: the line answered any press out, and the panel draws again
local function changed()
	feed(event(Kind.Answer))
end
local function watch(target: Instance, names: { [string]: string }, within: Scope.Scope)
	for _, name in names do
		within:add(target:GetAttributeChangedSignal(name):Connect(changed))
	end
end
watch(player, MixLineNames.Mine, scope)
watch(player, MixLineNames.PanelMine, scope)
scope:add(ProfileState.changed:Connect(schedule)) -- the balance on the UNLOCK confirm and the DJ PASS offer (canBuy)
-- the bound venue's line Configuration (MixBound), dropped on a change of venue
local rebinding = false -- a venue was bound before: the change is an Answer
MixBound.watch(scope, function(entry: MixBound.Entry, bound: Scope.Scope)
	config = nil
	if rebinding then
		changed()
	end
	rebinding = true
	LineWhenChild(ReplicatedStorage, entry.names.line, bound, function(found)
		config = found
		watch(found, MixLineNames.Strip, bound)
		watch(found, MixLineNames.PanelHall, bound)
		schedule()
	end)
end)
scope:add(function()
	if deferred ~= nil then
		task.cancel(deferred)
	end
	if timed ~= nil then
		task.cancel(timed)
	end
end)
followArea()
placeDisc()
schedule()
