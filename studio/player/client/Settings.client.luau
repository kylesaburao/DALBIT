--!strict
-- The Settings disc and its single EdgePanel. SettingsView orders Sound and Controls,
-- HudHost solves the panel beside the rail, and EdgeSlot owns replacement and close.
-- Controls and the PlayKit SettingsHook use the same local change path. Settings remain
-- unavailable until the server has supplied all values. Each change applies immediately,
-- with a trailing send per setting so a drag ends on its last value.
local Players = game:GetService("Players")
local Fusion = require("../Packages/Fusion")
local EdgeDisc = require("./EdgeDisc")
local EdgeSlot = require("./EdgeSlot")
local HudEdgePanel = require("./HudEdgePanel")
local HudFocus = require("./HudFocus")
local HudHost = require("./HudHost")
local HudIcons = require("./HudIcons")
local HudLayout = require("./HudLayout")
local HudLines = require("./HudLines")
local HudLook = require("./HudLook")
local HudModal = require("./HudModal")
local HudNames = require("./HudNames")
local HudPaneHeader = require("./HudPaneHeader")
local HudRail = require("./HudRail")
local HudRegions = require("./HudRegions")
local HudSlider = require("./HudSlider")
local HudText = require("./HudText")
local HudToggle = require("./HudToggle")
local HudTrack = require("./HudTrack")
local HudTypes = require("./HudTypes")
local HudViewport = require("./HudViewport")
local Names = require("./SettingsNames")
local SettingsRules = require("./SettingsRules")
local SettingsView = require("./SettingsView")

local WARN = "DalbitPlayer.Settings: "
local folder = script.Parent
local player = Players.LocalPlayer
local A, LOOK = Names.Attr, HudLook.Name
local settings = folder:WaitForChild(Names.Config.Player):WaitForChild(Names.Config.Settings)
local function cfg(name: string): any
	return settings:GetAttribute(name)
end

local rules = SettingsRules.fromConfig(cfg)
local PREFIX: string = cfg(A.Prefix)
local remote = folder:WaitForChild(cfg(A.Remote)) :: RemoteEvent
local gap: number = cfg(A.ChangeGap)
local READOUT: string = cfg(A.ReadoutFormat)
local SELF: string = cfg(A.EdgeSelf)
local TITLE: string = cfg(A.Title)
local EDGE = HudLook.text(LOOK.EdgeButtons)
local PRESENCE = HudLook.text(LOOK.EdgePresence)
local COVER = HudLook.text(LOOK.EdgeCoverAttribute)
local P = table.freeze({
	ScreenDisc = HudLook.screen(false).Disc,
	ScreenCompactDisc = HudLook.screen(true).Disc,
	ScreenGap = HudLook.screen(false).Gap,
	ScreenMargin = cfg(A.ScreenMargin),
	ButtonSize = cfg(A.ButtonSize),
	ButtonGap = cfg(A.ButtonGap),
	RowGap = cfg(A.RowGap),
	TargetSpacing = cfg(A.TargetSpacing),
})

-- The settings session and the hook survive character respawns.
local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = Names.Inst.Gui,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = cfg(A.DisplayOrder),
	Parent = player:WaitForChild(Names.Roblox.PlayerGui),
}) :: ScreenGui
local compact = scope:Value(false)
local selected = scope:Value(SettingsView.Tab.Sound)
local opened = scope:Value(false)
local activePanel = scope:Value(false)
local switchWidth = HudLook.number(LOOK.SwitchWidth)
local page = scope:Computed(function(use): SettingsView.Page
	local phone = use(compact)
	return SettingsView.page(rules, phone, use(selected), HudLook.screen(phone), switchWidth)
end)

-- ---------------------------------------------------------------- the state
local want = {} -- a setting's value here: what the panel shows and the attribute holds
local ready = false -- the server's values have arrived
local shows: { [string]: (any) -> () } = {} -- a setting's name -> its control's show(value)
-- per setting: when it was last sent, and whether a send waits for the gap
local sentAt: { [string]: number }, trailing: { [string]: boolean } = {}, {}
local warned: { [string]: boolean } = {} -- the reasons already warned about, once each

local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn(WARN .. reason)
	end
end

local function send(name: string)
	if trailing[name] == true then
		return -- a send already waits for the gap's end, and it sends the latest value
	end
	local last = sentAt[name]
	local due = SettingsRules.wait(if last ~= nil then last else -math.huge, os.clock(), gap)
	if due == 0 then
		sentAt[name] = os.clock()
		remote:FireServer(name, want[name])
		return
	end
	trailing[name] = true
	task.delay(due, function()
		trailing[name] = false
		send(name)
	end)
end

-- a setting changes here: shown, applied locally at once, and sent
local function set(name: string, v: any)
	if not ready then
		warnOnce("a change before the server's values arrived is not applied")
		shows[name](want[name]) -- the control back on the value it holds
		return
	end
	if want[name] == v then
		return
	end
	want[name] = v
	shows[name](v)
	player:SetAttribute(PREFIX .. name, v)
	send(name)
end

-- The client keeps the controls mounted so a switch of section never discards a value.
local function control(name: string, active: Fusion.UsedAs<boolean>): TextButton
	local label = SettingsRules.labelOf(rules, name)
	if rules.kinds[name] == SettingsRules.KIND.Slider then
		local value = scope:Value(want[name] :: number)
		shows[name] = function(v: number)
			value:set(v)
		end
		local function format(v: number): string
			return SettingsRules.readout(rules, v, READOUT)
		end
		local function change(v: number)
			set(name, SettingsRules.snap(rules, v))
		end
		return HudSlider.Slider(scope, {
			compact = compact,
			active = active,
			spec = scope:Computed(function(use): HudTypes.SliderSpec
				return {
					label = label,
					value = use(value),
					min = rules.min,
					max = rules.max,
					step = rules.step,
					format = format,
					onChange = change,
				}
			end),
		})
	end
	local on = scope:Value(want[name] == true)
	shows[name] = function(v: boolean)
		on:set(v)
	end
	local function change(v: boolean)
		set(name, v)
	end
	return HudToggle.Toggle(scope, {
		compact = compact,
		spec = scope:Computed(function(use): HudTypes.ToggleSpec
			local checked = use(on)
			return { label = label, on = checked, detail = SettingsView.detail(checked), onChange = change }
		end),
	})
end

local body = scope:New("Frame")({
	Name = Names.Inst.List,
	BackgroundTransparency = 1,
	Size = scope:Computed(function(use)
		return UDim2.new(1, 0, 0, use(page).body)
	end),
}) :: Frame

local desktop = HudLook.screen(false)
for index, label in SettingsView.Labels do
	local heading: TextLabel =
		HudText.new("TextLabel", body, { text = label, pixels = desktop.Meta, role = HudText.Role.Secondary })
	heading.Size = UDim2.new(1, 0, 0, SettingsView.headingHeight(desktop))
	heading.TextXAlignment = Enum.TextXAlignment.Left
	scope:Hydrate(heading)({
		Visible = scope:Computed(function(use)
			return use(page).headings[index] ~= nil
		end),
		Position = scope:Computed(function(use)
			return UDim2.fromOffset(0, use(page).headings[index] or 0)
		end),
	})
	if index == SettingsView.Tab.Controls then
		HudLines.rule(heading).Position = UDim2.fromOffset(0, -desktop.SectionGap / 2)
	end
end

local buttons: { [string]: TextButton } = {}
for _, name in rules.order do
	want[name] = rules.defaults[name]
	local visible = scope:Computed(function(use)
		return use(page).rows[name] ~= nil
	end)
	local button = control(
		name,
		scope:Computed(function(use)
			return use(activePanel) and use(visible)
		end)
	)
	buttons[name] = button
	scope:Hydrate(button)({
		Name = name,
		Visible = visible,
		Position = scope:Computed(function(use)
			return UDim2.fromOffset(0, use(page).rows[name] or 0)
		end),
		Parent = body,
	})
end

-- Capture the outgoing canvas before Fusion changes its height. Restore once
-- the host has applied the new viewport, without touching the fixed heading.
local scroller: ScrollingFrame
local offsets: { [number]: number } = {}
local restoreScroll = false
local function scrollKey(): number
	return SettingsView.scrollKey(Fusion.peek(compact), Fusion.peek(selected))
end
local function saveScroll()
	if restoreScroll then
		return -- the hidden page has not been laid out yet, so keep its saved position
	end
	scroller:ResetScrollVelocity()
	offsets[scrollKey()] =
		SettingsView.scrollY(scroller.CanvasPosition.Y, scroller.CanvasSize.Y.Offset, scroller.Size.Y.Offset)
	restoreScroll = true
end

local track, tabs = HudTrack.Track(scope, {
	compact = compact,
	labels = SettingsView.Labels,
	selected = selected,
	onPick = function(index)
		if index ~= Fusion.peek(selected) then
			saveScroll()
			selected:set(index)
			HudHost.flush()
		end
	end,
})
local header =
	HudPaneHeader.PaneHeader(scope, { compact = compact, spec = { title = TITLE, icon = HudIcons.Name.gear } })
local edge: EdgeSlot.Panel
local panel: Frame
local disc = EdgeDisc.new(gui, {
	name = SELF,
	icon = HudIcons.Name.gear,
	label = TITLE,
	onActivated = function()
		if ready then
			edge.toggle()
		else
			warnOnce("the disc opens once the server's values arrive")
		end
	end,
})
local function discState()
	local state = HudNames.State
	EdgeDisc.state(disc, if Fusion.peek(opened) then state.Lit elseif ready then state.Rest else state.Unavailable)
end
discState()

local width = scope:Value(desktop.Inner + 2 * desktop.Pad)
local height = scope:Value(Fusion.peek(page).height)
local anchor = HudLayout.anchor()
local function show(open: boolean)
	if open then
		anchor = HudLayout.anchor()
	end
	opened:set(open)
	discState()
	HudHost.flush()
end
panel, edge = HudEdgePanel.EdgePanel(scope, {
	player = player,
	name = SELF,
	width = width,
	height = height,
	scale = 1,
	compact = compact,
	header = header,
	tabs = scope:Computed(function(use)
		return if use(compact) then track else nil
	end),
	body = body,
	bodyHeight = scope:Computed(function(use)
		return use(page).body
	end),
	onScrollFrame = function(frame)
		scroller = frame
	end,
	onOpen = show,
})
panel.Name = Names.Inst.Panel
panel.Parent = gui

local function measure(screen: HudViewport.Snapshot): HudRegions.Claim?
	local phone = screen.phone == true
	if phone ~= Fusion.peek(compact) then
		saveScroll()
		compact:set(phone)
	end
	local open = Fusion.peek(opened)
	-- Read the visible stack before the phone cover moves the return disc.
	local center = if open and anchor.top == nil then HudRail.midpoint(screen.origin) else nil
	local present = EdgeSlot.shown(player, PRESENCE)
	if not open then
		return nil
	end
	-- Measure the intended rail independently of the last solve. Only an
	-- actually visible panel may cover the other discs or suppress jumping.
	local shown = if phone then EdgeSlot.alone(EDGE, SELF) else present
	local slot, right = SettingsView.rail(screen, EDGE, SELF, shown, P)
	if slot == nil then
		warnOnce("Settings is absent from EdgeButtons")
		return nil
	end
	if anchor.top ~= nil and (anchor.w ~= screen.w or anchor.h ~= screen.h) then
		center = SettingsView.midpoint(screen, EDGE, shown, P)
	end
	local metrics = HudLook.screen(phone)
	local current = Fusion.peek(page)
	local at =
		HudLayout.panel(screen, right, current.width, current.height, metrics.Gap, anchor, center, current.minimum)
	if at.w == 0 or at.h == 0 then
		return nil
	end
	return {
		region = HudRegions.Region.Panel,
		at = at,
		size = { w = at.w, h = at.h },
		visible = true,
		priority = HudHost.Priority.Panel,
		disc = SELF,
	}
end

local function apply(box: HudRegions.Rect?)
	panel.Visible = box ~= nil
	if box ~= nil then
		width:set(box.w)
		height:set(box.h)
		panel.Position = UDim2.fromOffset(box.x, box.y)
		if restoreScroll then
			local y = SettingsView.scrollY(offsets[scrollKey()], scroller.CanvasSize.Y.Offset, scroller.Size.Y.Offset)
			scroller.CanvasPosition = Vector2.new(0, y)
			restoreScroll = false
		end
	elseif Fusion.peek(opened) then
		warnOnce("Settings has no room in the safe area")
	end
	local visible = box ~= nil
	EdgeSlot.cover(player, COVER, SELF, visible and Fusion.peek(compact))
	if Fusion.peek(activePanel) == visible then
		return
	end
	activePanel:set(visible)
	HudModal.shared().hold(SELF, visible)
	if visible then
		local first = if Fusion.peek(compact) then tabs[Fusion.peek(selected)] else buttons[rules.order[1]]
		HudFocus.enter(panel, disc.root, edge.close, first)
	else
		HudFocus.leave(panel)
	end
end

table.insert(scope, HudHost.claim(Names.Inst.Gui, measure, apply))
for _, connection in EdgeSlot.watch(player, PRESENCE, HudHost.invalidate, nil, COVER) do
	table.insert(scope, connection)
end

-- ---------------------------------------------------------------- the server's values
local function arrived(): boolean
	for name, kind in rules.kinds do
		if type(player:GetAttribute(PREFIX .. name)) ~= kind then
			return false
		end
	end
	return true
end

local function follow(name: string)
	local v = player:GetAttribute(PREFIX .. name)
	if not ready then
		if arrived() then
			ready = true
			for n in rules.kinds do
				want[n] = player:GetAttribute(PREFIX .. n)
				shows[n](want[n])
			end
			discState()
		end
	elseif v ~= want[name] then
		-- the server on its way to this panel's latest, or a stray: the panel's value stands
		player:SetAttribute(PREFIX .. name, want[name])
	end
end
for name in rules.kinds do
	-- script-lifetime: the player's settings for as long as they play
	table.insert(
		scope,
		player:GetAttributeChangedSignal(PREFIX .. name):Connect(function()
			follow(name)
		end)
	)
end
for name in rules.kinds do
	follow(name)
end

-- the test entry (the header's): a change asked through it goes the panel's own way
local hook = Instance.new("BindableFunction")
hook.Name = Names.Inst.Hook
hook.OnInvoke = function(name: any, value: any): boolean
	local ok, v = SettingsRules.hookChange(rules, ready, name, value)
	if ok then
		set(name, v)
	end
	return ok
end
hook.Parent = gui
