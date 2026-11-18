--!strict
-- The player's settings panel (phase 5q, README section 29; docs/ui-spec/moonlight-hud/docs/panels/03-settings.md), on
-- each client: the gear disc on the screen's right edge opens a panel to its left, drawn with the shared HUD components
-- (docs/detail-notes/36/hud-components.md): the heading SETTINGS, a HudInputs.slider per volume (MUSIC, AMBIENCE,
-- EFFECTS: drag or tap anywhere along it, by mouse or touch, snapping to Step; its readout the percent, as "80%"), a
-- HudLines.rule, then a switch row per toggle (REDUCE MOTION, LEFT-HANDED: its label at the left, HudInputs.switch at
-- the right), then SHOW HINTS AGAIN (a Footer chip; Kit.Settings.Hints). The disc toggles the panel and is lit while it
-- is open. While the panel shows it publishes its box (EdgeBox), so the tools' hotbar keeps clear of it, and holds the free mouse (HudModal.shared, under its EdgeSelf), so
-- first person can click it.
-- Place: the edge discs' form (ButtonSize), at its step among the right-edge discs this player has (Kit.Display.
-- EdgeButtons, the column centred on the edge's middle or on touch standing over the jump button, the discs present by
-- Kit.Display.EdgePresence; EdgeSlot.place):
-- first in the list, so lowest in the column, clear of the lift HUD on the left. The panel (PanelWidth, a glass plate
-- in the Panel plate role) stands beside it, ButtonGap clear of it between the panel's edge line and the disc's ring as
-- drawn (SettingsRules.panel with the panel's edge line, which draws outside its frame; the disc's ring stands inside
-- the disc's ButtonSize, EdgeDisc), centred on it inside the
-- screen's margins, and scrolls when the screen is shorter than it, so on a phone every control stays in reach.
-- Everything at the house HUDs' scale (its share of ReferenceHeight by the viewport's height), on HudViewport's screen.
-- Values and sizes: ReplicatedStorage.DalbitPlayer.Config.Settings (Kit.Settings.Client, with Kit.Display's spacing
-- system copied in); the look: ReplicatedStorage.DalbitDisplay (Kit.Display) through HudText, HudLook and the
-- components; the disc is an EdgeDisc (HudIcons' gear, its hover label Title, which it hides while the panel is open:
-- EdgeDiscRules.look), sized in screen px by its place.
-- State: the server sets the player attributes Prefix .. name once it has loaded them; until then the disc is
-- Unavailable (dimmed, no press) and a control moved meanwhile goes back. Then a change applies here at once (the
-- attribute set locally, which the Mixer, LiftClient, ClubShake and ClubRig read) and goes to the server through the
-- RemoteEvent Remote, at most once each ChangeGap seconds per setting and always ending on the last value. The panel is
-- the truth for its own settings from then on: an attribute the server sets to an older value on its way to the latest
-- is set back locally.
-- Names: SettingsNames (Attr the Configuration's attributes), Kit.Display's HudLook.Name.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Settings. Mirror of
-- studio/player/client/Settings.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local WARN = "DalbitPlayer.Settings: " -- this script's warnings start with its name

local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local Names = require("./SettingsNames")
local SettingsRules = require("./SettingsRules")
local HudText = require("./HudText")
local HudLook = require("./HudLook")
local HudViewport = require("./HudViewport")
local HudInputs = require("./HudInputs")
local HudLines = require("./HudLines")
local HudChips = require("./HudChips")
local EdgeSlot = require("./EdgeSlot")
local EdgeBox = require("./EdgeBox")
local EdgeDisc = require("./EdgeDisc")
local HudIcons = require("./HudIcons")
local HudNames = require("./HudNames")
local HudModal = require("./HudModal")
local CONFIG, SHARED = PlayerNames.Config, PlayerNames.Shared
local A, LOOK = Names.Attr, HudLook.Name
local PLACE = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(PLACE.Shared):WaitForChild(PLACE.Kit)) :: KitT
local settings = folder:WaitForChild(CONFIG.Player):WaitForChild(CONFIG.Settings)
local look = ReplicatedStorage:WaitForChild(PLACE.Display) -- Kit.Display, the house UI kit
local function cfg(name: string): any
	return settings:GetAttribute(name)
end
local function kit(name: string): any
	return look:GetAttribute(name)
end
-- the sizes SettingsRules' and EdgeSlot's layout read (Sprint.server publishes them once, before the Configuration's
-- Parent)
local P: SettingsRules.Sizes & EdgeSlot.Spacing = table.freeze({
	ReferenceHeight = cfg(A.ReferenceHeight),
	MinScale = cfg(A.MinScale),
	MaxScale = cfg(A.MaxScale),
	ScreenMargin = cfg(A.ScreenMargin),
	ButtonSize = cfg(A.ButtonSize),
	ButtonGap = cfg(A.ButtonGap),
	RowGap = cfg(A.RowGap),
	TargetSpacing = cfg(A.TargetSpacing),
})

local player = Players.LocalPlayer
local rules = SettingsRules.fromConfig(cfg)
local PREFIX: string = cfg(A.Prefix)
local remote = folder:WaitForChild(cfg(A.Remote)) :: RemoteEvent
local gap: number = cfg(A.ChangeGap)

local ringColor, ringAlpha = kit(LOOK.Ring), kit(LOOK.RingTransparency)
local stroke: number = kit(LOOK.RingWidth)

local panelPad: number, sectionGap: number, rowGap: number = cfg(A.PanelPadding), cfg(A.SectionGap), cfg(A.RowGap)
local labelH: number = cfg(A.LabelHeight)
local READOUT: string = cfg(A.ReadoutFormat)
local SNAPS = SettingsRules.snaps(rules) -- a slider's steps as shares of its rail

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = Names.Inst.Gui
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
gui.DisplayOrder = cfg(A.DisplayOrder)
gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
HudViewport.confine(gui)

-- the panel, under the gear, at the HUD scale: a glass plate in the Panel plate role, CornerRadius corners
local panel = Instance.new("Frame")
panel.Name = Names.Inst.Panel
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(cfg(A.PanelWidth), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.Visible = false
local panelEdge = HudText.plate(panel, HudText.PlateRole.Panel) -- its edge line, drawn outside the panel's frame
HudLook.corner(panel, cfg(A.CornerRadius))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

-- the list: PanelPadding inside, SectionGap between the heading, each slider, the rule and each switch row
local list = Instance.new("ScrollingFrame")
list.Name = Names.Inst.List
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 0)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 0 -- place() shows it when the panel is cut short
list.ScrollBarImageColor3 = ringColor
list.ScrollBarImageTransparency = ringAlpha
list.Parent = panel
local pad = Instance.new("UIPadding")
local p = UDim.new(0, panelPad)
pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
pad.Parent = list
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, sectionGap)
layout.Parent = list

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local heading = HudText.new("TextLabel", list, { text = cfg(A.Title), size = HudText.Size.Label })
heading.Size = UDim2.new(1, 0, 0, labelH)
heading.TextXAlignment = Enum.TextXAlignment.Left
heading.LayoutOrder = nextOrder()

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

-- ---------------------------------------------------------------- the controls
-- Each control is a shared component (HudInputs) whose connections end with its own GUI, which lives for the whole
-- session (ResetOnSpawn off).

-- A volume: HudInputs.slider (its label and readout over the rail), snapping to Step, its readout the percent.
local function slider(name: string)
	local s = HudInputs.slider(list, {
		label = SettingsRules.labelOf(rules, name),
		value = SettingsRules.share(rules, want[name]),
		readout = function(v: number): string
			return SettingsRules.readout(rules, SettingsRules.fromShare(rules, v), READOUT)
		end,
		snaps = SNAPS,
		onChange = function(v: number)
			set(name, SettingsRules.fromShare(rules, v))
		end,
	})
	s.root.LayoutOrder = nextOrder()
	shows[name] = function(v: number)
		HudInputs.setValue(s, SettingsRules.share(rules, v))
	end
end

-- A switch row: its label at the left in the Secondary role, HudInputs.switch at the right, RowGap clear of it.
local function toggle(name: string)
	local switchW: number = HudLook.number(LOOK.SwitchWidth)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, HudLook.number(LOOK.SwitchHeight))
	row.LayoutOrder = nextOrder()
	local l = HudText.new(
		"TextLabel",
		row,
		{ text = SettingsRules.labelOf(rules, name), size = HudText.Size.Label, role = HudText.Role.Secondary }
	)
	l.Size = UDim2.new(1, -(switchW + rowGap), 1, 0)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local sw = HudInputs.switch(row, {
		on = want[name] == true,
		onChange = function(on: boolean)
			set(name, on)
		end,
	})
	sw.root.AnchorPoint = Vector2.new(1, 0.5)
	sw.root.Position = UDim2.fromScale(1, 0.5)
	row.Parent = list
	shows[name] = function(on: boolean)
		HudInputs.setOn(sw, on)
	end
end

local ruled = false -- the rule stands once, between the sliders and the switches
for _, name in rules.order do
	want[name] = rules.defaults[name]
	if rules.kinds[name] == SettingsRules.KIND.Slider then
		slider(name)
	else
		if not ruled then
			ruled = true
			HudLines.rule(list).LayoutOrder = nextOrder()
		end
		toggle(name)
	end
	shows[name](want[name])
end

-- SHOW HINTS AGAIN (brief 74 item 14): a Footer chip under the switches that asks the server to forget which eating hints
-- this player has seen (the reset command Client.Reset, with true); the server clears the hint flags and the hints show
-- again. Like the volumes it is sent only once the server's values have arrived.
do
	local command: string = cfg(A.Reset)
	local chip = HudChips.chip(list, {
		kind = HudNames.ChipKind.Footer,
		text = Kit.Settings.Hints.ResetLabel,
		onActivated = function()
			if ready then
				remote:FireServer(command, true)
			else
				warnOnce("SHOW HINTS AGAIN before the server's values arrived is not sent")
			end
		end,
	})
	chip.root.LayoutOrder = nextOrder()
end

-- ---------------------------------------------------------------- open and close
local EDGE: string, PRESENCE: string, SELF: string = kit(LOOK.EdgeButtons), kit(LOOK.EdgePresence), cfg(A.EdgeSelf)
local JUMP: string = kit(LOOK.EdgeJumpAttribute) -- the touch jump button's box, which the discs stand over
local OPEN: string = kit(LOOK.EdgeOpenAttribute) -- the open edge panel's name
local COVER: string = kit(LOOK.EdgeCoverAttribute) -- the disc a panel covering the rail keeps (EdgeSlot.shows)
local PHONE_SHORT: number = kit(LOOK.PhoneShortSide) -- a phone's short side, px (EdgeSlot.phone)
local STATE = HudNames.State
-- the one edge panel open at a time (EdgeSlot.panel, set below): the disc toggles it, another disc's panel closes it
local edge: EdgeSlot.Panel
-- the gear disc (EdgeDisc), sized in screen px by place; its hover label the panel's heading
local disc = EdgeDisc.new(gui, {
	name = SELF,
	icon = HudIcons.Name.gear,
	label = cfg(A.Title),
	onActivated = function()
		if ready then
			edge.toggle()
		else
			warnOnce("the gear opens once the server's values arrive")
		end
	end,
})
disc.root.AnchorPoint = Vector2.new(1, 0.5)
-- the disc lit while the panel is open, unavailable until the server's values arrive, at rest otherwise
local function discState()
	EdgeDisc.state(disc, if panel.Visible then STATE.Lit elseif ready then STATE.Rest else STATE.Unavailable)
end
discState()
local function show(open: boolean)
	panel.Visible = open
	HudModal.shared().hold(SELF, open)
	discState()
end
edge = EdgeSlot.panel(player, OPEN, PRESENCE, SELF, show)
-- its box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar); script-lifetime, as the
-- panel's own GUI
EdgeBox.publish(player, panel, EdgeBox.name(Kit.Display.EdgeBoxAttribute, SELF))

-- ---------------------------------------------------------------- the layout

local function place()
	local screen = HudViewport.area(gui)
	local s = SettingsRules.scale(HudViewport.height(P.ReferenceHeight), P)
	local jump = EdgeBox.read(player, JUMP, gui.AbsolutePosition)
	local jumpTop = if jump ~= nil then jump.y else nil
	-- on a phone the open panel takes the rail's room: its cover leaves the gear alone in the edge column (EdgeSlot.cover,
	-- standing), so no other column runs under the panel
	EdgeSlot.coverOpen(player, OPEN, COVER, SELF, EdgeSlot.phone(screen.X, screen.Y, PHONE_SHORT))
	local keep = player:GetAttribute(COVER)
	local shown = EdgeSlot.standing(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), keep)
	local slot = EdgeSlot.place(EDGE, SELF, shown, screen.Y, s, P, jumpTop, HudViewport.safeRight(gui))
	if slot == nil then
		warnOnce("the gear has no place: EdgeSelf " .. SELF .. " is not in EdgeButtons")
		return
	end
	disc.root.Visible = EdgeSlot.shows(SELF, keep)
	local right, centre, size = screen.X - slot.inset, screen.Y / 2 - slot.rise, slot.size
	disc.root.Position = UDim2.fromOffset(right, centre)
	disc.root.Size = UDim2.fromOffset(size, size)
	-- the list as tall as its content and its padding, at most the screen less its margins
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	-- the panel's edge line draws outside its frame (the disc's ring stands inside the disc's)
	local pRight, top, h, cut = SettingsRules.panel(right, centre, size, content, screen.Y, s, P, panelEdge.Thickness)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
	list.ScrollBarThickness = if cut then stroke else 0
end
-- script-lifetime: the presence attributes and the panel's own GUI live for the whole session
EdgeSlot.watch(player, PRESENCE, place, JUMP, COVER)
player:GetAttributeChangedSignal(OPEN):Connect(place) -- the panel opening or closing sets or clears its cover
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(place)
HudViewport.watch(place) -- script-lifetime: Studio's screen override
local viewportWatch: RBXScriptConnection? = nil -- the current camera's, replaced with the camera
local function watchCamera()
	if viewportWatch ~= nil then
		viewportWatch:Disconnect()
		viewportWatch = nil
	end
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		viewportWatch = camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera) -- script-lifetime
watchCamera()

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
	player:GetAttributeChangedSignal(PREFIX .. name):Connect(function()
		follow(name)
	end)
end
for name in rules.kinds do
	follow(name)
end
