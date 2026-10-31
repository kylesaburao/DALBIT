-- The EVENTS dialog (phase 5q, brief 18 §5 item 19; README section 30), on each client, for every player: what the
-- server's event is doing, when the next event nights fall, and how this server stands.
-- The disc. EVENTS on the right edge, black glass with a ring, its word through HudText in the Secondary role at
-- LabelTextSize times the HUD scale (HudText.scale) as the other discs' (Primary while the panel is open). Its place is
-- ReplicatedStorage.DalbitPlayer.EdgeSlot's: EdgeSlot.place puts Kit.Events.EdgeSelf (Kit.Display.EdgeButtons'
-- Events, the top of the column) among the discs present by Kit.Display.EdgePresence (EdgeSlot.shown), at AnchorPoint
-- (1, 0.5), Position (1, -inset, 0.5, -rise) and the slot's size; re-placed on every rescale (the screen or the
-- viewport changing) and, through EdgeSlot.watch, whenever a disc comes or goes. EVENTS itself is always present. Its
-- ring (EventsRules.ring), in Kit.Display's ring roles: Lit while the panel is open; while an event is on (SkySync's
-- Event) Lit and breathing, its transparency easing from RingLitTransparency to PulseDepth and back over PulsePeriod on
-- a sine (a looping tween, so it never flickers), or Lit and still with the player's reduce motion on (Kit.Settings'
-- ReduceMotion attribute); Rest otherwise.
-- The panel. The disc toggles it (an edge disc's panel has no close key), and it is one of the edge panels of which
-- one is open at a time (EdgeSlot.panel, by Kit.Display.EdgeOpenAttribute): another disc's panel opening closes it. One
-- glass plate in the Panel plate role (HudText.plate: Glass, its GlassEdge line; CornerRadius), PanelWidth wide, its
-- right edge ButtonGap left of the disc and centred on it within the screen's margins (SettingsRules.panel, as the
-- settings panel's), scrolling when the screen is shorter than it; its scroll bar is drawn only then, so it never
-- stands as a second line inside the panel's right edge. In it, PanelPadding inside, sections apart by SectionGap with
-- an edge line across (the STAFF panel's rule): the title EVENTS; EVENT, its heading naming the state on its right (ON
-- or OFF), and while on STARTED BY (AUTOMATIC or STAFF) over when it ends (ENDS AT DAWN or UNTIL STAFF END IT, a value
-- alone on its row); SCHEDULE, its heading naming the cadence (EVERY 3 NIGHTS), then one row per event night (its
-- number, and TONIGHT, TOMORROW or IN n NIGHTS; EventsRules.schedule) once the night count has arrived; SERVER:
-- PLAYERS, TIME (from Lighting.ClockTime, which SkyCycle sets), WEATHER (CLEAR or RAIN by RainLevel) and CROWD
-- (Kit.Npc.Crowd's Level). Headings and the title Primary, a row's label Secondary, every value Primary (a heading's
-- on its right too). No label is made without words. Every text through HudText (LabelFont, capitals, a role and
-- size). While open it updates every Refresh seconds and at once when SkySync's Event, EventLocked or night count
-- changes.
-- The schedule is this server's own night count, which the server keeps by the sky's own dusks and publishes on
-- SkySync (Kit.Atmosphere.EventNights' CountAttribute, the nights the sky has entered, and DarkAttribute): "tonight" is
-- the night under way while dark, the next one by day (EventsRules.tonight), so a plain staff hold freezes the schedule,
-- a staff event's own hold runs it on the clock (the server counts the clock's nights beneath it), and a jump forward
-- through a dusk moves it on, as it does the event nights themselves.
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
-- Kit.Events read by name: EventsRules' words and formats, and the spacing EdgeSlot (ScreenMargin, ButtonSize,
-- ButtonGap, RowGap) and SettingsRules read
local V = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

local EVENT, LOCK = cfg("EventAttribute"), cfg("LockAttribute")
local COUNT_ATTR, DARK = cfg("CountAttribute"), cfg("DarkAttribute")
local REDUCE = cfg("ReduceMotion")
local COUNT: number = cfg("ScheduleCount")
local EDGE: string, PRESENCE: string, SELF: string = look("EdgeButtons"), look("EdgePresence"), cfg("EdgeSelf")
local EDGE_OPEN: string = look("EdgeOpenAttribute")

-- ---------------------------------------------------------------- the look (Kit.Display)
local RING_WIDTH: number = look("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: the disc
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number = cfg("LabelHeight")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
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
local discRing = HudText.ring(disc, "Rest")
disc.Parent = gui

-- the panel beside it, at the HUD scale
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(cfg("PanelWidth"), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.Visible = false
HudText.plate(panel, "Panel")
corner(panel, UDim.new(0, cfg("CornerRadius")))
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
list.ScrollBarThickness = 0 -- RingWidth only while the screen cuts the panel short (place)
list.ScrollBarImageColor3 = look("RingRest")
list.ScrollBarImageTransparency = look("RingRestTransparency")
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

-- A row of `parent`, LabelHeight tall.
local function row(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	return f
end
-- A label across row `f`, aligned to its left or right side, at LabelTextSize in `role`, with `text`.
local function label(f: Frame, side: Enum.TextXAlignment, role: string, text: string): TextLabel
	local t = HudText.new("TextLabel", f, { text = text, size = "Label", role = role })
	t.Size = UDim2.fromScale(1, 1)
	t.TextXAlignment = side
	return t
end
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
-- a heading or a fact: its words at the left in `role`, and its value (Primary) at the right with `value`'s words
local function line(parent: Instance, text: string, role: string, value: string): (Frame, TextLabel)
	local f = row(parent)
	label(f, LEFT, role, text)
	return f, label(f, RIGHT, "Primary", value)
end

-- the title
label(row(list), LEFT, "Primary", cfg("Title"))

-- the EVENT, SCHEDULE and SERVER values as they stand now
local function status()
	return EventsRules.status(sync:GetAttribute(EVENT) == true, sync:GetAttribute(LOCK) == true, V)
end
local function scheduled(): { { night: string, when: string } }?
	local nightCount = sync:GetAttribute(COUNT_ATTR)
	if type(nightCount) ~= "number" then
		return nil
	end
	return EventsRules.schedule(nightCount, sync:GetAttribute(DARK) == true, cfg("Cadence"), COUNT, V)
end

-- EVENT: the state on the heading; STARTED BY over when it ends (a value alone on its row), both only while on
rule()
local eventBox = section()
local first = status()
-- while off, the two rows hold the event night's own words, hidden until an event is on (refresh)
local whileOn = EventsRules.status(true, true, V)
local _, eventState = line(eventBox, cfg("EventHeading"), "Primary", first.state)
local sourceRow, sourceValue = line(eventBox, cfg("SourceLabel"), "Secondary", first.source or whileOn.source)
local endsRow = row(eventBox)
local endsValue = label(endsRow, RIGHT, "Primary", first.ends or whileOn.ends)

-- SCHEDULE: the cadence on the heading; one row per event night, made with its words once the night count arrives
rule()
local scheduleBox = section()
line(scheduleBox, cfg("ScheduleHeading"), "Primary", string.format(cfg("Every"), cfg("Cadence")))
local nights, whens = {}, {}

-- SERVER: the players, the time, the weather and the crowd as they stand now
local function crowdLevel(): any -- Kit.Npc.Crowd's attribute (written by the server), nil while absent
	local f = ReplicatedStorage:FindFirstChild(cfg("CrowdFolder"))
	local c = f and f:FindFirstChild(cfg("CrowdName"))
	return c and c:GetAttribute(cfg("CrowdAttribute"))
end
local function players(): string
	return string.format(cfg("PlayersFormat"), #Players:GetPlayers())
end
local function clock(): string
	return EventsRules.clock(Lighting.ClockTime, V)
end
local function weather(): string
	return EventsRules.weather(rainLevel(sync, workspace:GetServerTimeNow()), V)
end
local function crowd(): string
	return EventsRules.crowd(crowdLevel(), cfg("CrowdLevels"), cfg("CrowdDefault"))
end
rule()
local serverBox = section()
label(row(serverBox), LEFT, "Primary", cfg("ServerHeading"))
local _, playersValue = line(serverBox, cfg("PlayersLabel"), "Secondary", players())
local _, timeValue = line(serverBox, cfg("TimeLabel"), "Secondary", clock())
local _, weatherValue = line(serverBox, cfg("WeatherLabel"), "Secondary", weather())
local _, crowdValue = line(serverBox, cfg("CrowdLabel"), "Secondary", crowd())

gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- the words

local function refresh()
	local now = status()
	HudText.text(eventState, now.state)
	sourceRow.Visible, endsRow.Visible = now.source ~= nil, now.ends ~= nil
	if now.source then
		HudText.text(sourceValue, now.source)
	end
	if now.ends then
		HudText.text(endsValue, now.ends)
	end
	local rows = scheduled()
	if rows then
		for i, r in rows do
			if nights[i] then
				HudText.text(nights[i], r.night)
				HudText.text(whens[i], r.when)
			else
				local f = row(scheduleBox)
				nights[i] = label(f, LEFT, "Secondary", r.night)
				whens[i] = label(f, RIGHT, "Primary", r.when)
			end
		end
	end
	HudText.text(playersValue, players())
	HudText.text(timeValue, clock())
	HudText.text(weatherValue, weather())
	HudText.text(crowdValue, crowd())
end
refresh()

-- ---------------------------------------------------------------- the ring
local open = false
local pulse: Tween? = nil
local ringShown: string? = nil
local BREATH = TweenInfo.new(cfg("PulsePeriod") / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

-- the ring's state (EventsRules.ring): Rest and Lit are Kit.Display's ring roles; Pulse is Lit, breathing to
-- PulseDepth (Kit.Events' own depth, between the Lit and Rest roles' transparencies)
local function ring()
	local state = EventsRules.ring(open, sync:GetAttribute(EVENT) == true, player:GetAttribute(REDUCE) == true)
	if state == ringShown then
		return
	end
	ringShown = state
	if pulse then
		pulse:Cancel()
		pulse = nil
	end
	HudText.ringRole(discRing, if state == "Rest" then "Rest" else "Lit")
	if state == "Pulse" then
		pulse = TweenService:Create(discRing, BREATH, { Transparency = cfg("PulseDepth") })
		pulse:Play()
	end
end
ring()

-- ---------------------------------------------------------------- the layout
local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else cfg("ReferenceHeight"), V)
	local slot = EdgeSlot.place(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), screen.Y, s, V)
	disc.Visible = slot ~= nil
	if not slot then
		return
	end
	disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	disc.Size = UDim2.fromOffset(slot.size, slot.size)
	HudText.scale(discWord, s)
	-- the list as tall as its content and its padding, at most the screen less its margins; the scroll bar only when
	-- that cuts it short
	local right, centre = screen.X - slot.inset, screen.Y / 2 - slot.rise
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	local pRight, top, h, cut = SettingsRules.panel(right, centre, slot.size, content, screen.Y, s, V)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
	list.ScrollBarThickness = if cut then RING_WIDTH else 0
end
EdgeSlot.watch(player, PRESENCE, place)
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
-- shows or hides the panel and lights the disc (EdgeSlot.panel calls it on each change of its state)
local function showPanel(on: boolean)
	open = on
	if on then
		refresh()
	end
	panel.Visible = on
	HudText.role(discWord, if on then "Primary" else "Secondary")
	ring()
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)
disc.Activated:Connect(edge.toggle)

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
