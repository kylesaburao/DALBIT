-- The EVENTS dialog (phase 5q, brief 18 §5 item 19; README section 30), on each client, for every player: what the
-- server's event is doing, when the next event nights fall, and how this server stands.
-- The disc. EVENTS on the right edge, black glass with a ring, its word through HudText in the Secondary role at
-- LabelTextSize as the other discs' (Primary while the panel is open); its place among the discs this player has from
-- ReplicatedStorage.DalbitPlayer.EdgeSlot (Kit.Display.EdgeButtons' Events, the top of the column), re-placed when the
-- screen, the staff attribute or DanceShown changes. Its ring (EventsRules.ring): lit (RingLit) while the panel is
-- open; while an event is on (SkySync's Event) lit and breathing, its transparency easing 0 to PulseDepth and back
-- over PulsePeriod on a sine (a looping tween, so it never flickers), or lit and still with the player's reduce motion
-- on (Kit.Settings' ReduceMotion attribute); at rest (Ring at RingTransparency) otherwise.
-- The panel. A press on the disc opens it; the disc again or its CLOSE key closes it. One panel of Kit.Display's black
-- glass (Glass at GlassTransparency, CornerRadius, its GlassEdge line), PanelWidth wide, its right edge ButtonGap left
-- of the disc and centred on it within the screen's margins (SettingsRules.panel, as the settings panel's), scrolling
-- when the screen is shorter than it. In it, PanelPadding inside, sections apart by SectionGap with an edge line across
-- (the STAFF panel's rule): the title EVENTS (Primary) with CLOSE on its right (a flush pill, ringed at rest); EVENT,
-- its heading naming the state on its right (ON or OFF), and while on STARTED BY (AUTOMATIC or STAFF) over when it ends
-- (ENDS AT DAWN or UNTIL STAFF END IT); SCHEDULE, its heading naming the cadence (EVERY 3 NIGHTS), then one row per
-- event night (its number, and TONIGHT, TOMORROW or IN n NIGHTS; EventsRules.schedule); SERVER: PLAYERS, TIME (from
-- Lighting.ClockTime, which SkyCycle sets), WEATHER (CLEAR or RAIN by RainLevel) and CROWD (Kit.Npc.Crowd's Level).
-- Headings Primary with what is in force Secondary on their right; a row's label Secondary, its value Primary. Every
-- text through HudText (LabelFont, capitals, a role and size). While open it updates every Refresh seconds and at once
-- when SkySync's Event, EventLocked or night count changes.
-- The schedule is this server's own night count, which the server keeps by the sky's own dusks and publishes on
-- SkySync (Kit.Atmosphere.EventNights' CountAttribute, the nights the sky has entered, and DarkAttribute): "tonight" is
-- the night under way while dark, the next one by day (EventsRules.tonight), so a staff hold freezes the schedule and
-- a jump forward through a dusk moves it on, as it does the event nights themselves.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped
-- to MinScale..MaxScale).
-- Values: ReplicatedStorage.DalbitPlayer.Events (Kit.Events); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.EventsHud. Mirror of
-- studio/player/client/EventsHud.client.luau in the project folder.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local folder = script.Parent
local config = folder:WaitForChild("Events")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local skyFolder = ReplicatedStorage:WaitForChild("DalbitSky")
local sync = ReplicatedStorage:WaitForChild("SkySync")
local EventsRules = require(folder:WaitForChild("EventsRules"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local HudText = require(folder:WaitForChild("HudText"))
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
local rainLevel = require(skyFolder:WaitForChild("RainLevel"))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- Kit.Events read by name: EventsRules' words and formats, EdgeSlot's and SettingsRules' spacing
local V = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

local EVENT, LOCK = cfg("EventAttribute"), cfg("LockAttribute")
local COUNT_ATTR, DARK = cfg("CountAttribute"), cfg("DarkAttribute")
local STAFF, DANCE_SHOWN, REDUCE = cfg("StaffAttribute"), cfg("DanceShown"), cfg("ReduceMotion")
local COUNT: number = cfg("ScheduleCount")

-- ---------------------------------------------------------------- the look (Kit.Display)
local RING_WIDTH: number = look("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: the disc and the pill
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number, chipH: number, chipPadX: number = cfg("LabelHeight"), cfg("ChipHeight"), cfg("ChipPaddingX")
local unit: number = cfg("Unit")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- A line round inst's border, RingWidth wide: a ring or a panel's edge.
local function line(inst: GuiObject, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = RING_WIDTH
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitEvents"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the EVENTS disc
local disc = HudText.new("TextButton") :: TextButton
disc.Name = "Disc"
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.BackgroundColor3 = look("Glass")
disc.BackgroundTransparency = look("GlassTransparency")
disc.BorderSizePixel = 0
corner(disc, ROUND)
local discWord = HudText.new("TextLabel", disc, { text = cfg("ButtonText"), role = "Secondary", size = "Label" })
discWord.Size = UDim2.fromScale(1, 1)
local discRing = line(disc, look("Ring"), look("RingTransparency"))
disc.Parent = gui

-- the panel beside it, at the HUD scale
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(cfg("PanelWidth"), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = look("Glass")
panel.BackgroundTransparency = look("GlassTransparency")
panel.BorderSizePixel = 0
panel.Visible = false
corner(panel, UDim.new(0, cfg("CornerRadius")))
line(panel, look("GlassEdge"), look("GlassEdgeTransparency"))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 0)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = RING_WIDTH
list.ScrollBarImageColor3 = look("Ring")
list.ScrollBarImageTransparency = look("RingTransparency")
list.Parent = panel
do
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, panelPad)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = list
end
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A section: its rows RowGap apart.
local function section(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = f
	f.Parent = list
	return f
end

-- The SectionGap between two sections, with an edge line across its middle.
local function rule()
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = list
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0, 0.5)
	r.Position = UDim2.fromScale(0, 0.5)
	r.Size = UDim2.new(1, 0, 0, RING_WIDTH)
	r.BackgroundColor3 = look("GlassEdge")
	r.BackgroundTransparency = look("GlassEdgeTransparency")
	r.BorderSizePixel = 0
	r.Parent = g
end

-- A row of `parent`, LabelHeight tall: a label at its left and one at its right (each across the row, aligned to its
-- side), at LabelTextSize in their roles. Returns the row and both labels.
local function row(parent: Instance, left: string, leftRole: string, rightRole: string): (Frame, TextLabel, TextLabel)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local l = HudText.new("TextLabel", f, { text = left, size = "Label", role = leftRole })
	l.Size = UDim2.fromScale(1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local r = HudText.new("TextLabel", f, { size = "Label", role = rightRole })
	r.Size = UDim2.fromScale(1, 1)
	r.TextXAlignment = Enum.TextXAlignment.Right
	return f, l, r
end
-- a heading: Primary, with what is in force Secondary on its right
local function heading(parent: Instance, text: string): TextLabel
	local _, _, r = row(parent, text, "Primary", "Secondary")
	return r
end
-- a fact: its label Secondary, its value Primary on the right
local function fact(parent: Instance, text: string): (Frame, TextLabel)
	local f, _, r = row(parent, text, "Secondary", "Primary")
	return f, r
end

-- the title, with CLOSE on its right: a flush pill as wide as its word, ringed at rest
local closeKey: TextButton
do
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, chipH)
	f.LayoutOrder = nextOrder()
	f.Parent = list
	local title = HudText.new("TextLabel", f, { text = cfg("Title"), size = "Label" })
	title.Size = UDim2.fromScale(1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	closeKey = HudText.new("TextButton", nil, { text = cfg("CloseText"), role = "Secondary" })
	closeKey.Name = "Close"
	closeKey.AnchorPoint = Vector2.new(1, 0)
	closeKey.Position = UDim2.fromScale(1, 0)
	local w = math.ceil((HudText.width(cfg("CloseText"), "Chip") + 2 * chipPadX) / unit) * unit
	closeKey.Size = UDim2.fromOffset(w, chipH)
	closeKey.BackgroundColor3 = look("Button")
	closeKey.BackgroundTransparency = look("ButtonTransparency")
	closeKey.BorderSizePixel = 0
	corner(closeKey, ROUND)
	line(closeKey, look("Ring"), look("RingTransparency"))
	closeKey.Parent = f
end

-- EVENT
rule()
local eventBox = section()
local eventState = heading(eventBox, cfg("EventHeading"))
local sourceRow, sourceValue = fact(eventBox, cfg("SourceLabel"))
local endsRow, endsValue = fact(eventBox, "")

-- SCHEDULE
rule()
local scheduleBox = section()
HudText.text(heading(scheduleBox, cfg("ScheduleHeading")), string.format(cfg("Every"), cfg("Cadence")))
local nights, whens = {}, {}
for i = 1, COUNT do
	local _, l, r = row(scheduleBox, "", "Secondary", "Primary")
	nights[i], whens[i] = l, r
end

-- SERVER
rule()
local serverBox = section()
heading(serverBox, cfg("ServerHeading"))
local _, playersValue = fact(serverBox, cfg("PlayersLabel"))
local _, timeValue = fact(serverBox, cfg("TimeLabel"))
local _, weatherValue = fact(serverBox, cfg("WeatherLabel"))
local _, crowdValue = fact(serverBox, cfg("CrowdLabel"))

gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- the words
local function eventOn(): boolean
	return sync:GetAttribute(EVENT) == true
end

-- the crowd level's attribute (Kit.Npc.Crowd: written by the server, kept by the NPCs' server), nil while absent
local function crowdLevel(): any
	local f = ReplicatedStorage:FindFirstChild(cfg("CrowdFolder"))
	local c = f and f:FindFirstChild(cfg("CrowdName"))
	return c and c:GetAttribute(cfg("CrowdAttribute"))
end

local function refresh()
	local status = EventsRules.status(eventOn(), sync:GetAttribute(LOCK) == true, V)
	HudText.text(eventState, status.state)
	sourceRow.Visible, endsRow.Visible = status.source ~= nil, status.ends ~= nil
	HudText.text(sourceValue, status.source or "")
	HudText.text(endsValue, status.ends or "")
	local now = workspace:GetServerTimeNow()
	local nightCount = sync:GetAttribute(COUNT_ATTR)
	if type(nightCount) == "number" then
		for i, r in EventsRules.schedule(nightCount, sync:GetAttribute(DARK) == true, cfg("Cadence"), COUNT, V) do
			HudText.text(nights[i], r.night)
			HudText.text(whens[i], r.when)
		end
	end
	HudText.text(playersValue, string.format(cfg("PlayersFormat"), #Players:GetPlayers()))
	HudText.text(timeValue, EventsRules.clock(Lighting.ClockTime, V))
	HudText.text(weatherValue, EventsRules.weather(rainLevel(sync, now), V))
	HudText.text(crowdValue, EventsRules.crowd(crowdLevel(), cfg("CrowdLevels"), cfg("CrowdDefault")))
end

-- ---------------------------------------------------------------- the ring
local open = false
local pulse: Tween? = nil
local ringShown: string? = nil
local BREATH = TweenInfo.new(cfg("PulsePeriod") / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local function ring()
	local state = EventsRules.ring(open, eventOn(), player:GetAttribute(REDUCE) == true)
	if state == ringShown then
		return
	end
	ringShown = state
	if pulse then
		pulse:Cancel()
		pulse = nil
	end
	if state == "Rest" then
		discRing.Color, discRing.Transparency = look("Ring"), look("RingTransparency")
		return
	end
	discRing.Color, discRing.Transparency = look("RingLit"), 0
	if state == "Pulse" then
		pulse = TweenService:Create(discRing, BREATH, { Transparency = cfg("PulseDepth") })
		pulse:Play()
	end
end
ring()

-- ---------------------------------------------------------------- the layout
-- TODO(b3, hud-space item 18): EdgeSlot.shown(player, presence) and EdgeSlot.watch(player, presence, callback) replace
-- `shown` and `watchShown` below once they land on this branch; the place call stays EdgeSlot.place(order, name,
-- shown, screenH, s, spacing). Until then: STAFF only for staff, DANCE only while it shows, every other disc always.
local function shown(): { [string]: boolean }
	return {
		[cfg("EdgeStaff")] = player:GetAttribute(STAFF) == true,
		[cfg("EdgeDance")] = player:GetAttribute(DANCE_SHOWN) == true,
	}
end
local function watchShown(callback: () -> ())
	player:GetAttributeChangedSignal(STAFF):Connect(callback)
	player:GetAttributeChangedSignal(DANCE_SHOWN):Connect(callback)
end

local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else cfg("ReferenceHeight"), V)
	local slot = EdgeSlot.place(look("EdgeButtons"), cfg("EdgeSelf"), shown(), screen.Y, s, V)
	disc.Visible = slot ~= nil
	if not slot then
		return
	end
	local right, centre = screen.X - slot.inset, screen.Y / 2 - slot.rise
	disc.Position = UDim2.fromOffset(right, centre)
	disc.Size = UDim2.fromOffset(slot.size, slot.size)
	discWord.TextSize = cfg("LabelTextSize") * s
	-- the list as tall as its content and its padding, at most the screen less its margins
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	local pRight, top, h = SettingsRules.panel(right, centre, slot.size, content, screen.Y, s, V)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
end
watchShown(place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- open and close
local function show(on: boolean)
	open = on
	if on then
		refresh()
	end
	panel.Visible = on
	HudText.role(discWord, if on then "Primary" else "Secondary")
	ring()
end
disc.Activated:Connect(function()
	show(not open)
end)
closeKey.Activated:Connect(function()
	show(false)
end)

-- the event's state and the night count at once; the ring with the event and with reduce motion
for _, name in { EVENT, LOCK, COUNT_ATTR, DARK } do
	sync:GetAttributeChangedSignal(name):Connect(function()
		ring()
		if open then
			refresh()
		end
	end)
end
player:GetAttributeChangedSignal(REDUCE):Connect(ring)

-- the clock, the players, the weather and the crowd while open
task.spawn(function()
	while gui.Parent do
		task.wait(cfg("Refresh"))
		if open then
			refresh()
		end
	end
end)
