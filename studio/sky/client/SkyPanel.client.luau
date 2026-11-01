--!strict
-- The staff's sky panel (phase 5d; docs/detail-notes/5d/time-of-day.md sections 7 and 9): a disc that opens a
-- panel of chips cueing the sky and the rain, shown only while the local player's staff attribute
-- (Kit.Atmosphere.Staff.attribute) is true, which ServerScriptService.DalbitSky.Sky sets for the place's owner and the
-- members of the staff community. Nothing is built for anyone else. The server checks every request again; this
-- panel only asks.
-- The heading STAFF (the Panel's Title) alone, then one list that scrolls when the screen is short: TIME, the jumps in
-- the day's order (Kit.Atmosphere.Jumps: Sunrise, Noon, Golden, Sunset, Blue, Night, three to a row: go to that time
-- and hold it), then Cycle across the full row (the automatic day on the shared clock); RAIN, On, Off and Auto in one
-- row; DRONES (brief 34), START across the row, lit while a drone light show is live (its heading LIVE), asking for
-- ("Drones", On); the staff tools (phase 5q): MUSIC HALL, MUSIC HWA and MUSIC ECLIPSE (Kit.Sound.Staff), each SKIP and PAUSE
-- (RESUME, lit, while paused) and a chip per track of the zone's list in force, the playing one lit; CROWD, one
-- choice in one row: LOW, NORMAL, BUSY and EVENT, one lit (EVENT while the event mode is on, else the level in force;
-- a level while the event is on ends it first, on the server); BANNER, a text box and SEND; VISIT (phase 6b2,
-- decision 70), RANDOM then a chip per named act (the Panel's VisitKeys and VisitLabels, Kit.Celeb.StaffChips), three
-- to a row, a visiting act's chip lit (ReplicatedStorage.DalbitCeleb.State's Visiting, Kit.Celeb.State) and a chip
-- whose visit waits for a table half lit, its ring lit and its label at rest (State's WaitingTable, the Panel's
-- WaitingAttribute; RANDOM's for a VIP's; VisitRow.state): a chip asks for ("Visit", its key), which starts that
-- visit, or sends the one in home. The server answers each press with ("VisitAnswer", text): a refusal's reason
-- (Kit.Celeb.ReasonText) stands on one line under the heading in the Disabled role, as CROWD's lock reason does,
-- until the next VISIT press or the next change of the visits' state; "" (a press it took) clears it. Then TELEPORT,
-- a chip per
-- lift floor lowest first (the Panel's Teleports, labelled by its TeleportLabels: the key and the English name, as the
-- lift HUD shows them: "181 SKY GARDEN"), three to a row. A chip fires SkySync's RemoteEvent
-- Request (Kit.Atmosphere.Staff.remote) with ("Cue", its cue), ("RainCue", its cue), ("Music", "<zone> <verb>" or
-- "<zone> Pick <key>"), ("Crowd", its level), ("Event", On), ("Banner", the box's text) or ("Teleport", its
-- floor key). The chip of what is in force is lit (SkySync's Cue, RainCue and Event; ReplicatedStorage.SoundSync's
-- Track_<zone> and Paused_<zone>; the crowd level's Configuration, Kit.Npc.Crowd; the visits in), and the headings
-- show it on their
-- right (TIME: the held key's name, or CYCLE; a music zone: PAUSED; CROWD: BUSY, EVENT and so on); all follow the
-- state, never the tap. Teleport, SKIP, SEND and RANDOM chips light for nothing. Every word is English (docs/ops/rules.md,
-- "Screen UI") and goes through ReplicatedStorage.DalbitPlayer.HudText: LabelFont, capitals (a track's title and the
-- banner box's typed words keep their own case), a text role.
-- The teleport's fade: the server fires Request back with ("Fade", "Out") once it takes a teleport (from a chip or
-- /tp in chat) and ("Fade", "In") once the character stands on the new floor; a full-screen black sheet in its own
-- ScreenGui (TeleportFade, over the whole screen and above the panel) fades in over the Panel's TeleportFadeOut and
-- out over its TeleportFadeIn.
-- Look: the house UI kit's (ReplicatedStorage.DalbitDisplay, Kit.Display): a black-glass disc with a ring (its label
-- Kit.Atmosphere.Panel.Title, the panel's first heading too), lit while the panel is open; a black-glass panel with a
-- faint LED edge and LED rules; headings Primary with what is in force Secondary on their right; flush black-glass
-- pill chips with thin rings, the cue in force lit (its ring RingLit, its label Primary), the rest at rest (the ring
-- Ring, the label Secondary). Its spacing and UIScale by viewport height are Kit.Display's spacing system, its fade the
-- dance HUD's, published with the chips' order and the jumps' columns in SkySync's Panel Configuration
-- (Kit.Atmosphere.Panel); the other sky cues share one row, as do the rain cues and the crowd row; the teleports fill
-- KeyColumns to a row, a music zone's SKIP and PAUSE two to a row, and its tracks and SEND one. The panel is as wide as its widest set,
-- each chip there as wide as that set's longest label plus ChipPaddingX each side, and every row's chips are a
-- column's width (rows are horizontal lists, which never wrap). The list stands as tall as its content, at most the
-- Panel's MaxHeight of the screen and never past the screen's top or bottom ScreenMargin clear of them, and scrolls
-- beyond that.
-- Placement: on the right edge (clear of the thumbstick and the jump button), at its place in Kit.Display.EdgeButtons
-- (the Panel's EdgeName), from ReplicatedStorage.DalbitPlayer.EdgeSlot as every edge disc is placed; its panel opens to
-- its left, centred on it as far as the screen's margins allow, as the dance panel does on the dance disc. It shows
-- everywhere.
-- The GUI is built in code (ResetOnSpawn false). Mirror of studio/sky/client/SkyPanel.client.luau in the project folder;
-- Rojo maps it to ReplicatedStorage.DalbitSky.SkyPanel (a Script, RunContext Client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local N = require("./SkyNames")
local CrowdRow = require("./CrowdRow")
local VisitRow = require("./VisitRow")
local DroneConfig = require("./DroneConfig")
local DroneShow = require("./DroneShow")
local O, R, ROLE = N.Other, N.Request, N.Role

local player = Players.LocalPlayer :: Player
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local panelCfg = sync:WaitForChild(N.Inst.Panel)

-- the Panel Configuration's values (Kit.Atmosphere.Panel with the staff tools', the dance HUD's spacing and the
-- EventNights lock's, published once by the server)
type PanelValues = {
	StaffAttribute: string,
	Remote: string,
	Keys: string,
	Cues: string,
	RainCues: string,
	Teleports: string,
	TeleportLabels: string,
	Title: string,
	MusicZones: string,
	MusicLabels: string,
	MusicSkip: string,
	MusicPause: string,
	MusicResume: string,
	MusicPick: string,
	CrowdLevels: string,
	CrowdAttribute: string,
	CrowdFolder: string,
	CrowdName: string,
	EventOn: string,
	LockAttribute: string,
	LockReason: string,
	BannerMax: number,
	VisitKeys: string,
	VisitLabels: string,
	VisitAttribute: string,
	WaitingAttribute: string,
	VisitFolder: string,
	VisitName: string,
	MaxHeight: number,
	KeyColumns: number,
	EdgeName: string,
	DisplayOrder: number,
	ScreenMargin: number,
	ButtonSize: number,
	ButtonGap: number,
	PanelPadding: number,
	SectionGap: number,
	RowGap: number,
	ChipHeight: number,
	ChipPaddingX: number,
	LabelHeight: number,
	FadeTime: number,
	Unit: number,
	CornerRadius: number,
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	TeleportFadeOut: number,
	TeleportFadeIn: number,
}
local P = panelCfg:GetAttributes() :: PanelValues
local STAFF = P.StaffAttribute -- Kit.Atmosphere.Staff.attribute

-- nothing until this player is staff
while player:GetAttribute(STAFF) ~= true do
	player:GetAttributeChangedSignal(STAFF):Wait()
end

-- the house UI kit's values (Kit.Display, ReplicatedStorage.DalbitDisplay), published once
type Look = {
	Glass: Color3,
	GlassTransparency: number,
	Ring: Color3,
	RingTransparency: number,
	RingLit: Color3,
	GlassEdge: Color3,
	GlassEdgeTransparency: number,
	RingWidth: number,
	Button: Color3,
	ButtonTransparency: number,
	EdgeButtons: string,
	EdgePresence: string,
	EdgeOpenAttribute: string,
}
local K = ReplicatedStorage:WaitForChild(O.DalbitDisplay):GetAttributes() :: Look
local remote = sync:WaitForChild(P.Remote) :: RemoteEvent
local connections: { RBXScriptConnection } = {}
local function connect(c: RBXScriptConnection)
	table.insert(connections, c)
end

local LIST_SEPARATOR = "," -- between the entries of a list the server publishes as one attribute
local WORD_SEPARATOR = " " -- between the words of a music request
local function split(list: string): { string }
	return string.split(list, LIST_SEPARATOR)
end

-- the chips: the cues' own names, in the Panel's orders
local KEYS = split(P.Keys)
local CUES = split(P.Cues)
local RAIN_CUES = split(P.RainCues)
local TELEPORTS = split(P.Teleports) -- floor keys
local TELEPORT_LABELS = split(P.TeleportLabels) -- their chips' labels, in order
local TITLE = P.Title -- the disc's label and the first heading
-- the staff tools (Kit.Sound.Staff, Kit.Atmosphere.Event and Banner, Kit.Npc.Crowd, published on the Panel)
local MUSIC_ZONES = split(P.MusicZones)
local MUSIC_LABELS = split(P.MusicLabels)
local TITLES = panelCfg:WaitForChild(N.Inst.TrackTitles) -- each track's pick chip label, by key
local SKIP, PAUSE, RESUME, PICK = P.MusicSkip, P.MusicPause, P.MusicResume, P.MusicPick
local CROWD_LEVELS = split(P.CrowdLevels)
local EVENT_ON = P.EventOn
local LOCK, LOCK_REASON = P.LockAttribute, P.LockReason -- an automatic event night's lock
local BANNER_MAX = P.BannerMax
-- the VISIT row (Kit.Celeb.StaffChips, published on the Panel): each chip's key and label, and where the acts in are
local VISIT_KEYS = split(P.VisitKeys)
local VISIT_LABELS = split(P.VisitLabels)
local VISIT_ATTRIBUTE, WAITING_ATTRIBUTE = P.VisitAttribute, P.WaitingAttribute
-- the panel's own words: its headings, the tools' own chips and box, and a paused zone's state
local WORDS = table.freeze({
	Time = "Time",
	Rain = "Rain",
	Music = "Music",
	Crowd = "Crowd",
	Banner = "Banner",
	Visit = "Visit",
	Teleport = "Teleport",
	Event = "Event",
	Send = "Send",
	BannerHint = "Message for everyone",
	Paused = "Paused",
	Drones = "Drones",
	Start = "Start",
	Live = "Live",
})
local EVENT_CHIP, SEND_CHIP, BANNER_HINT, PAUSED = WORDS.Event, WORDS.Send, WORDS.BannerHint, WORDS.Paused
local maxShare = P.MaxHeight

local glass, glassAlpha = K.Glass, K.GlassTransparency
local ringColor, ringAlpha, ringLit = K.Ring, K.RingTransparency, K.RingLit
local edgeColor, edgeAlpha = K.GlassEdge, K.GlassEdgeTransparency
local stroke = K.RingWidth
local margin, buttonSize, buttonGap = P.ScreenMargin, P.ButtonSize, P.ButtonGap
local panelPad, sectionGap, rowGap = P.PanelPadding, P.SectionGap, P.RowGap
local chipH, chipPadX = P.ChipHeight, P.ChipPaddingX
local labelH = P.LabelHeight
local fade = TweenInfo.new(P.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local playerFolder = ReplicatedStorage:WaitForChild(O.DalbitPlayer)
type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type EdgeSlotApi = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeSlot))
type SoundNamesApi = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))
local HudText = require(playerFolder:WaitForChild(O.HudText)) :: HudTextApi -- every word
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills
-- The disc's place among the right-edge discs (EdgeSlot), in the GUI's own units (the scale 1 under the UIScale),
-- among the discs present by Kit.Display.EdgePresence.
local EdgeSlot = require(playerFolder:WaitForChild(O.EdgeSlot)) :: EdgeSlotApi
local EDGE, DISC, PRESENCE = K.EdgeButtons, P.EdgeName, K.EdgePresence
local SPACING = { ScreenMargin = margin, ButtonSize = buttonSize, ButtonGap = buttonGap, RowGap = rowGap }

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = N.Inst.SkyPanel
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = P.DisplayOrder
gui.Parent = player:WaitForChild(O.PlayerGui)

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local function corner(inst: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- A line round inst's border, RingWidth wide: a ring at rest (Ring) or a panel's edge (GlassEdge).
local function hairline(inst: Instance, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = stroke
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- A heading-sized label (LabelTextSize) in `role`, `size` its box.
local function label(parent: Instance, text: string, size: UDim2, role: string): TextLabel
	local l = HudText.new(N.Class.TextLabel, parent, { text = text, size = N.Size.Label, role = role })
	l.Size = size
	return l
end

-- A pill: a flush black-glass button with its ring at rest, its label at rest (Secondary), ChipPaddingX clear of each
-- end; `keep` a HudText.Keep reason for a label in its own case.
local function pill(parent: Instance, text: string, keep: string?): (TextButton, UIStroke)
	local b: TextButton = HudText.new(N.Class.TextButton, nil, { text = text, role = ROLE.Secondary, keep = keep })
	b.BackgroundColor3 = K.Button
	b.BackgroundTransparency = K.ButtonTransparency
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = b
	b.Parent = parent
	return b, hairline(b, ringColor, ringAlpha)
end

local function tween(inst: Instance, goal: { [string]: any })
	TweenService:Create(inst, fade, goal):Play()
end

-- The disc: the dance disc's form at its EdgeSlot place (set by rescale), in black glass. Its label is the panel's
-- first heading (TITLE), one line; as every edge disc, its ring and its word rest (the ring Ring, the word Secondary)
-- and light while the panel is open (RingLit, Primary; brief 27 item 4).
local toggle: TextButton = HudText.new(N.Class.TextButton, nil)
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.BackgroundColor3 = glass
toggle.BackgroundTransparency = glassAlpha
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = hairline(toggle, ringColor, ringAlpha)
local toggleWord = label(toggle, TITLE, UDim2.fromScale(1, 1), ROLE.Secondary)

-- Each set's columns: the jumps and the teleports KeyColumns to a row; the other sky cues one row, as the rain cues.
local keyCols = P.KeyColumns
local cueCols, rainCols = #CUES, #RAIN_CUES
-- The panel's content width: the widest set, each its columns of chips as wide as its longest label at ChipTextSize
-- plus ChipPaddingX each side (rounded up to the Unit), RowGap between. The crowd row's segments are the levels and
-- EVENT.
local fineStep = P.Unit
local contentW = 0
local crowdSegments = table.clone(CROWD_LEVELS)
table.insert(crowdSegments, EVENT_CHIP)
local titleList: { string } = {}
for _, title in TITLES:GetAttributes() do
	table.insert(titleList, tostring(title))
end
type ChipSet = { labels: { string }, columns: number }
local chipSets: { ChipSet } = {
	{ labels = KEYS, columns = keyCols },
	{ labels = CUES, columns = cueCols },
	{ labels = RAIN_CUES, columns = rainCols },
	{ labels = TELEPORT_LABELS, columns = keyCols },
	{ labels = VISIT_LABELS, columns = keyCols },
	{ labels = { SKIP, PAUSE, RESUME }, columns = 2 },
	{ labels = titleList, columns = 1 },
	{ labels = crowdSegments, columns = #crowdSegments },
	{ labels = { SEND_CHIP, LOCK_REASON }, columns = 1 },
	{ labels = { WORDS.Start }, columns = 1 },
}
for _, set in chipSets do
	local labels, columns = set.labels, set.columns
	local chipW = 0
	for _, text in labels do
		chipW = math.max(chipW, HudText.width(text, N.Size.Chip))
	end
	chipW = math.ceil((chipW + chipPadX * 2) / fineStep) * fineStep
	contentW = math.max(contentW, chipW * columns + rowGap * (columns - 1))
end

-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness;
-- left of the disc and centred on it as far as the screen's margins allow.
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(contentW + (panelPad + stroke) * 2, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui
local inset = Instance.new("UIPadding")
inset.PaddingLeft, inset.PaddingRight = UDim.new(0, stroke), UDim.new(0, stroke)
inset.PaddingTop, inset.PaddingBottom = UDim.new(0, stroke), UDim.new(0, stroke)
inset.Parent = panel

local sheet = Instance.new("Frame")
sheet.Size = UDim2.fromScale(1, 0)
sheet.AutomaticSize = Enum.AutomaticSize.Y
sheet.BackgroundColor3 = glass
sheet.BackgroundTransparency = glassAlpha
sheet.BorderSizePixel = 0
corner(sheet, UDim.new(0, P.CornerRadius))
hairline(sheet, edgeColor, edgeAlpha)
sheet.Parent = panel
local sheetPad = Instance.new("UIPadding")
sheetPad.PaddingLeft, sheetPad.PaddingRight = UDim.new(0, panelPad), UDim.new(0, panelPad)
sheetPad.PaddingTop, sheetPad.PaddingBottom = UDim.new(0, panelPad), UDim.new(0, panelPad)
sheetPad.Parent = sheet
local sheetList = Instance.new("UIListLayout")
sheetList.SortOrder = Enum.SortOrder.LayoutOrder
sheetList.Parent = sheet

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A section of `parent` (the sheet or the list): its rows stacked RowGap apart, its height following them.
local function section(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, rowGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	return f
end

-- The SectionGap between two sections of `parent`, with an edge line across its middle.
local function rule(parent: Instance)
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = parent
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0, 0.5)
	r.Position = UDim2.fromScale(0, 0.5)
	r.Size = UDim2.new(1, 0, 0, stroke)
	r.BackgroundColor3 = edgeColor
	r.BackgroundTransparency = edgeAlpha
	r.BorderSizePixel = 0
	r.Parent = g
end

-- A heading row: the left label (Primary), with a quieter one on the right (Secondary) when `right` is given
-- (returned): what is in force.
local function row(parent: Instance, left: string, right: string?): TextLabel?
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local l = label(f, left, UDim2.fromScale(0.5, 1), ROLE.Primary)
	l.TextXAlignment = Enum.TextXAlignment.Left
	if right == nil then
		return nil
	end
	local r = label(f, right, UDim2.fromScale(0.5, 1), ROLE.Secondary)
	r.Position = UDim2.fromScale(0.5, 0)
	r.TextXAlignment = Enum.TextXAlignment.Right
	return r
end

-- A row of chips in `parent`: a horizontal list, chipH tall.
local function chipRow(parent: Instance): Frame
	local line = Instance.new("Frame")
	line.BackgroundTransparency = 1
	line.Size = UDim2.new(1, 0, 0, chipH)
	line.LayoutOrder = nextOrder()
	line.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, rowGap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = line
	return line
end

-- Rows of chips in `parent`, `columns` to a row. Each row is a horizontal list, which never wraps (a grid layout
-- whose cells fill its width exactly may put one fewer on a row), and each chip is (content width less the RowGaps)
-- / columns wide, so every full row fills the content width. Each chip shows its label (labels[i], else the cue) and
-- asks for (attribute, its cue), or, when `attribute` is a function, for what it returns for the cue (nothing when it
-- returns nil). Returns the chips by cue.
type Chip = { button: TextButton, stroke: UIStroke }
type Ask = (string) -> (string?, string?)
local function chips(
	parent: Instance,
	cues: { string },
	columns: number,
	attribute: string | Ask,
	labels: { string }?
): { [string]: Chip }
	local cellW = (contentW - rowGap * (columns - 1)) / columns
	local out: { [string]: Chip } = {}
	local line: Instance = parent -- the chips' row, made at each row's first chip
	for i, cue in cues do
		if (i - 1) % columns == 0 then
			line = chipRow(parent)
		end
		local b, s = pill(line, if labels ~= nil then labels[i] else cue)
		b.Size = UDim2.fromOffset(cellW, chipH)
		b.LayoutOrder = i
		connect(b.Activated:Connect(function()
			if type(attribute) == "function" then
				local name, value = attribute(cue)
				if name ~= nil then
					remote:FireServer(name, value)
				end
			else
				remote:FireServer(attribute, cue)
			end
		end))
		out[cue] = { button = b, stroke = s }
	end
	return out
end

row(section(sheet), TITLE)
rule(sheet)

-- The list: TIME, RAIN, the staff tools and TELEPORT in one ScrollingFrame, its canvas as tall as they are. Its scroll bar, Unit wide,
-- stands in the sheet's right padding (the frame reaches that far past the content width), so the chips keep the
-- content width whether it shows or not. The frame clips what it holds, and a chip's hairline is drawn outside the
-- chip, so the frame reaches clip px past the content on every side (into the sheet's padding) and pads it back in:
-- the hairline's thickness, whole pixels, and one more for its antialiased edge. The sheet's list layout places
-- `holder` (the content's width), and the frame stands in it clip px to the left.
local barW = fineStep
local clip = math.ceil(stroke) + 1
local list = Instance.new("ScrollingFrame")
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.VerticalScrollBarInset = Enum.ScrollBarInset.Always
list.ScrollBarThickness = barW
list.ScrollBarImageColor3 = ringColor
list.ScrollBarImageTransparency = ringAlpha
list.Position = UDim2.fromOffset(-clip, 0)
local holder = Instance.new("Frame")
holder.BackgroundTransparency = 1
holder.LayoutOrder = nextOrder()
holder.Parent = sheet
list.Parent = holder
local listPad = Instance.new("UIPadding")
listPad.PaddingLeft, listPad.PaddingRight = UDim.new(0, clip), UDim.new(0, clip)
listPad.PaddingTop, listPad.PaddingBottom = UDim.new(0, clip), UDim.new(0, clip)
listPad.Parent = list
local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list

local timeBox = section(list)
local timeNow = row(timeBox, WORDS.Time, "") :: TextLabel
local skyChips = chips(timeBox, KEYS, keyCols, R.Cue)
for cue, chip in chips(timeBox, CUES, cueCols, R.Cue) do
	skyChips[cue] = chip
end
rule(list)
local rainBox = section(list)
local rainNow = row(rainBox, WORDS.Rain, "") :: TextLabel
local rainChips = chips(rainBox, RAIN_CUES, rainCols, R.RainCue)
rule(list)

-- DRONES (brief 34): START across the row asks for ("Drones", On), a drone light show from now; while one is live
-- (SkySync's DronesStart and DronesEnd, DroneShow.live) the chip is lit and the heading shows LIVE
local dronesBox = section(list)
local dronesNow = row(dronesBox, WORDS.Drones, "") :: TextLabel
local droneChips = chips(dronesBox, { DroneConfig.On }, 1, R.Drones, { WORDS.Start })
rule(list)

-- MUSIC: a section per staff zone (Kit.Sound.Staff), its heading the zone's label with PAUSED on the right while it
-- is paused; SKIP and PAUSE (RESUME while paused, lit) in one row; then a chip per track of the zone's list in force
-- (ReplicatedStorage.SoundSync's List_<zone>, rebuilt as it changes: the event mode swaps it), one to a row, the
-- playing one (Track_<zone>) lit. Each asks for ("Music", "<zone> <verb>"), a pick ("Music", "<zone> Pick <key>").
type MusicRow = { now: TextLabel, hold: Chip, pickBox: Frame, picks: { [string]: Chip }, paused: boolean }
local musicRows: { [string]: MusicRow } = {}
local function musicAsk(zone: string, ...: string)
	remote:FireServer(R.Music, table.concat({ zone, ... }, WORD_SEPARATOR))
end
for i, zone in MUSIC_ZONES do
	local box = section(list)
	local now = row(box, WORDS.Music .. WORD_SEPARATOR .. MUSIC_LABELS[i], "") :: TextLabel
	local line = chipRow(box)
	local cellW = (contentW - rowGap) / 2
	local skip = pill(line, SKIP)
	skip.Size = UDim2.fromOffset(cellW, chipH)
	connect(skip.Activated:Connect(function()
		musicAsk(zone, SKIP)
	end))
	local hold, holdRing = pill(line, PAUSE)
	hold.Size = UDim2.fromOffset(cellW, chipH)
	hold.LayoutOrder = 1
	local m: MusicRow =
		{ now = now, hold = { button = hold, stroke = holdRing }, pickBox = section(box), picks = {}, paused = false }
	connect(hold.Activated:Connect(function()
		musicAsk(zone, if m.paused then RESUME else PAUSE)
	end))
	musicRows[zone] = m
	rule(list)
end

-- CROWD: one choice in one row, the crowd levels and EVENT. A level asks for ("Crowd", it), which ends the event mode
-- first while it is on (the server's StaffRules.crowd); EVENT asks for ("Event", On): the night, the party music and
-- the full club. One segment is lit: EVENT while the event mode is on (SkySync's Event), else the level in force
-- (Kit.Npc.Crowd's Level), and the heading names it on the right (CrowdRow.state). While SkySync's lock is true (an
-- automatic event night, which staff can't end) EVENT is lit, the levels are Disabled and take no press, and the
-- lock's reason stands under the heading in the Disabled role.
local crowdBox = section(list)
local crowdNow = row(crowdBox, WORDS.Crowd, "") :: TextLabel
local crowdReason = label(crowdBox, LOCK_REASON, UDim2.new(1, 0, 0, labelH), ROLE.Disabled)
crowdReason.TextXAlignment = Enum.TextXAlignment.Left
crowdReason.LayoutOrder = nextOrder()
crowdReason.Visible = false
local crowdOpen: { [string]: boolean } = {} -- each segment: whether it takes a press now
local crowdChips = chips(crowdBox, crowdSegments, #crowdSegments, function(segment: string): (string?, string?)
	if crowdOpen[segment] ~= true then
		return nil, nil
	end
	if segment == EVENT_CHIP then
		return R.Event, EVENT_ON
	end
	return R.Crowd, segment
end)
rule(list)

-- BANNER: a black-glass box with its ring, for at most BannerMax characters, and SEND below it; SEND or Enter asks
-- for ("Banner", the text) and clears the box (the server filters it and shows it to everyone)
local bannerBox = section(list)
row(bannerBox, WORDS.Banner)
local box: TextBox = HudText.new(N.Class.TextBox, nil, { keep = HudText.Keep.Typed }) -- the staff's own words
box.Size = UDim2.fromOffset(contentW, chipH)
box.LayoutOrder = nextOrder()
box.BackgroundColor3 = K.Button
box.BackgroundTransparency = K.ButtonTransparency
box.BorderSizePixel = 0
HudText.placeholder(box, BANNER_HINT)
box.ClearTextOnFocus = false
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextTruncate = Enum.TextTruncate.AtEnd
corner(box, ROUND)
do
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = box
end
hairline(box, ringColor, ringAlpha)
box.Parent = bannerBox
connect(box:GetPropertyChangedSignal("Text"):Connect(function()
	local n = utf8.len(box.Text)
	if n ~= nil and n > BANNER_MAX then
		HudText.text(box, string.sub(box.Text, 1, (utf8.offset(box.Text, BANNER_MAX + 1) :: number) - 1))
	end
end))
local function sendBanner()
	if string.match(box.Text, "%S") ~= nil then
		remote:FireServer(R.Banner, box.Text)
		HudText.text(box, "")
	end
end
connect(box.FocusLost:Connect(function(enter: boolean)
	if enter then
		sendBanner()
	end
end))
do
	local line = chipRow(bannerBox)
	local send = pill(line, SEND_CHIP)
	send.Size = UDim2.fromOffset(contentW, chipH)
	connect(send.Activated:Connect(sendBanner))
end
rule(list)

-- VISIT: RANDOM then a chip per named act, KeyColumns to a row; each asks for ("Visit", its key), clearing the last
-- answer's reason line under the heading; the acts in lit, the visits waiting for a table half lit
local visitBox = section(list)
row(visitBox, WORDS.Visit)
local visitReason = label(visitBox, "", UDim2.new(1, 0, 0, labelH), ROLE.Disabled)
visitReason.TextXAlignment = Enum.TextXAlignment.Left
visitReason.LayoutOrder = nextOrder()
visitReason.Visible = false
-- the VISIT heading's reason line: a refused press's reason, or hidden ("")
local function visitAnswer(text: string)
	HudText.text(visitReason, text)
	visitReason.Visible = text ~= ""
end
local visitChips = chips(visitBox, VISIT_KEYS, keyCols, function(key: string): (string?, string?)
	visitAnswer("")
	return R.Visit, key
end, VISIT_LABELS)
rule(list)

local teleportBox = section(list)
row(teleportBox, WORDS.Teleport)
chips(teleportBox, TELEPORTS, keyCols, R.Teleport, TELEPORT_LABELS)

-- The panel round the list: the hairline inset and PanelPadding top and bottom, the heading and its rule.
local chrome = (stroke + panelPad) * 2 + labelH + sectionGap
-- The UIScale by the viewport's height, and the list's height: its content's, at most MaxHeight of the screen less
-- the chrome, and at most the screen less ScreenMargin over and under the panel. The disc stands where EdgeSlot puts
-- it on this screen; the panel beside it, centred on it, moved to stay ScreenMargin inside the screen's top and
-- bottom. All in the GUI's own units (screen pixels over the scale).
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = if camera ~= nil then camera.ViewportSize.Y else P.ReferenceHeight
	uiScale.Scale = math.clamp(viewH / P.ReferenceHeight, P.MinScale, P.MaxScale)
	local screenH = gui.AbsoluteSize.Y / uiScale.Scale
	local slot = EdgeSlot.place(EDGE, DISC, EdgeSlot.shown(player, PRESENCE), screenH, 1, SPACING)
	if slot == nil then
		return -- the disc isn't present (STAFF revoked): the GUI is off and has nothing to place
	end
	toggle.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	local panelMax = math.min(maxShare * screenH, screenH - 2 * margin)
	local contentH = listLayout.AbsoluteContentSize.Y / uiScale.Scale + clip * 2
	local h = math.max(0, math.min(contentH, panelMax - chrome))
	holder.Size = UDim2.new(1, 0, 0, h)
	list.Size = UDim2.new(1, barW + clip * 2, 0, h)
	local room = math.max(0, screenH / 2 - margin - (h + chrome) / 2) -- how far the panel's centre may stand off
	-- the middle
	panel.Position = UDim2.new(1, -(slot.inset + slot.size + buttonGap), 0.5, -math.clamp(slot.rise, -room, room))
end
connect(listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale))
connect(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
for _, c in EdgeSlot.watch(player, PRESENCE, rescale) do
	connect(c)
end

-- The teleport's fade: a black sheet over the whole screen, above the panel, clear until the server fires it.
local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = N.Inst.TeleportFade
fadeGui.ResetOnSpawn = false
fadeGui.IgnoreGuiInset = true
fadeGui.DisplayOrder = gui.DisplayOrder + 1
fadeGui.Parent = gui.Parent
local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new() -- black
black.BackgroundTransparency = 1
black.BorderSizePixel = 0
black.Parent = fadeGui
local fadeTime: { [string]: number } = { [N.Fade.Out] = P.TeleportFadeOut, [N.Fade.In] = P.TeleportFadeIn }
connect(remote.OnClientEvent:Connect(function(verb: unknown, value: unknown)
	if type(value) ~= "string" then
		return
	elseif verb == R.VisitAnswer then
		visitAnswer(value)
	elseif verb == R.Fade and fadeTime[value] ~= nil then
		TweenService:Create(black, TweenInfo.new(fadeTime[value], Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = if value == N.Fade.Out then 0 else 1,
		}):Play()
	end
end))

-- State ----------------------------------------------------------------------------------------

-- Lit (the ring RingLit, the label Primary) or at rest (the ring Ring, the label Secondary) look for a pill.
local function pillState(chip: Chip, active: boolean)
	tween(
		chip.stroke,
		{ Color = if active then ringLit else ringColor, Transparency = if active then 0 else ringAlpha }
	)
	HudText.role(chip.button, if active then ROLE.Primary else ROLE.Secondary, fade)
end

-- A VISIT chip's look (VisitRow.LOOK): Lit as a lit pill, Rest at rest, Waiting half lit (the ring RingLit, the label
-- Secondary)
local function visitLook(chip: Chip, look: VisitRow.Look)
	local ringOn = look ~= VisitRow.LOOK.Rest
	tween(
		chip.stroke,
		{ Color = if ringOn then ringLit else ringColor, Transparency = if ringOn then 0 else ringAlpha }
	)
	HudText.role(chip.button, if look == VisitRow.LOOK.Lit then ROLE.Primary else ROLE.Secondary, fade)
end

-- the playlists' state (ReplicatedStorage.SoundSync, the server's Playlists) and the crowd level's Configuration,
-- once each is here
local soundSync: Instance? = nil
local crowdCfg: Instance? = nil
local CROWD_ATTRIBUTE = P.CrowdAttribute
local visitCfg: Instance? = nil -- the celebrity visits' state, once it is here

-- the playlists' names (ReplicatedStorage.DalbitSound.SoundNames): SoundSync and its per-zone attributes
local SoundNames = require(ReplicatedStorage:WaitForChild(O.DalbitSound):WaitForChild(O.SoundNames)) :: SoundNamesApi
local LIST, TRACK, PAUSED_OF = SoundNames.Prefix.List, SoundNames.Prefix.Track, SoundNames.Prefix.Paused
local pickClicks: { [TextButton]: RBXScriptConnection } = {} -- each pick chip's press, ended with the chip

-- the zone's pick chips, from its list in force
local function buildPicks(zone: string)
	local m = musicRows[zone]
	for _, chip in m.picks do
		local click: RBXScriptConnection? = pickClicks[chip.button]
		if click ~= nil then
			click:Disconnect()
			pickClicks[chip.button] = nil
		end
		local line = chip.button.Parent
		if line ~= nil then
			line:Destroy()
		end
	end
	m.picks = {}
	local keys = if soundSync ~= nil then soundSync:GetAttribute(LIST .. zone) else nil
	if type(keys) ~= "string" or keys == "" then
		return -- no list in force for this zone (yet): no pick chips
	end
	for _, key in string.split(keys, SoundNames.ListSeparator) do
		local line = chipRow(m.pickBox)
		local title = TITLES:GetAttribute(key)
		-- a track's title, in its own case
		local b, ring = pill(line, if type(title) == "string" then title else key, HudText.Keep.Track)
		b.Size = UDim2.fromOffset(contentW, chipH)
		pickClicks[b] = b.Activated:Connect(function()
			musicAsk(zone, PICK, key)
		end)
		m.picks[key] = { button = b, stroke = ring }
	end
end

-- light the music rows' chips: PAUSED and RESUME while a zone is paused, the playing track's pick
local function refreshMusic()
	for zone, m in musicRows do
		m.paused = soundSync ~= nil and soundSync:GetAttribute(PAUSED_OF .. zone) == true
		local track = if soundSync ~= nil then soundSync:GetAttribute(TRACK .. zone) else nil
		HudText.text(m.now, if m.paused then PAUSED else "")
		HudText.text(m.hold.button, if m.paused then RESUME else PAUSE)
		pillState(m.hold, m.paused)
		for key, chip in m.picks do
			pillState(chip, key == track)
		end
	end
end

-- light the crowd row (CrowdRow.state): its one lit segment, each segment's role and whether it takes a press, the
-- reason
local function refreshCrowd()
	local level = if crowdCfg ~= nil then crowdCfg:GetAttribute(CROWD_ATTRIBUTE) else nil
	local crowd = CrowdRow.state(
		CROWD_LEVELS,
		EVENT_CHIP,
		if type(level) == "string" then level else nil,
		sync:GetAttribute(N.Attr.Event) == true,
		sync:GetAttribute(LOCK) == true
	)
	for c, chip in crowdChips do
		pillState(chip, c == crowd.lit)
		HudText.role(chip.button, crowd.roles[c], fade)
		chip.button.Interactable = crowd.open[c]
		crowdOpen[c] = crowd.open[c]
	end
	crowdReason.Visible = crowd.reason
	HudText.text(crowdNow, if crowd.lit ~= nil then crowd.lit else "")
end

-- light the chips of the cues in force and show them on the headings
local function refresh()
	local cue, rainCue = sync:GetAttribute(N.Attr.Cue), sync:GetAttribute(N.Attr.RainCue)
	for c, chip in skyChips do
		pillState(chip, c == cue)
	end
	for c, chip in rainChips do
		pillState(chip, c == rainCue)
	end
	HudText.text(timeNow, if cue ~= nil then tostring(cue) else "")
	HudText.text(rainNow, if rainCue ~= nil then tostring(rainCue) else "")
	local live = DroneShow.live(
		workspace:GetServerTimeNow(),
		sync:GetAttribute(N.Attr.DronesStart),
		sync:GetAttribute(N.Attr.DronesEnd)
	)
	for _, chip in droneChips do
		pillState(chip, live)
	end
	HudText.text(dronesNow, if live then WORDS.Live else "")
	refreshMusic()
	refreshCrowd()
	local visiting = if visitCfg ~= nil then visitCfg:GetAttribute(VISIT_ATTRIBUTE) else nil
	local waiting = if visitCfg ~= nil then visitCfg:GetAttribute(WAITING_ATTRIBUTE) else nil
	local looks = VisitRow.state(
		VISIT_KEYS,
		if type(visiting) == "string" then visiting else nil,
		if type(waiting) == "string" then waiting else nil
	)
	for key, chip in visitChips do
		visitLook(chip, looks[key])
	end
	rim.Color = if panel.Visible then ringLit else ringColor
	rim.Transparency = if panel.Visible then 0 else ringAlpha
	HudText.role(toggleWord, if panel.Visible then ROLE.Primary else ROLE.Secondary, fade)
end
connect(sync:GetAttributeChangedSignal(N.Attr.Cue):Connect(refresh))
connect(sync:GetAttributeChangedSignal(N.Attr.RainCue):Connect(refresh))
connect(sync:GetAttributeChangedSignal(N.Attr.Event):Connect(refresh))
connect(sync:GetAttributeChangedSignal(LOCK):Connect(refresh))
-- a show's start lights DRONES, and its end (a wake at DronesEnd) puts it out
local droneEnd: thread? = nil
local function droneChanged()
	if droneEnd ~= nil then
		task.cancel(droneEnd)
		droneEnd = nil
	end
	local finish = sync:GetAttribute(N.Attr.DronesEnd)
	local left = if type(finish) == "number" then finish - workspace:GetServerTimeNow() else 0
	if left > 0 then
		droneEnd = task.delay(left, function()
			droneEnd = nil
			refresh()
		end)
	end
	refresh()
end
connect(sync:GetAttributeChangedSignal(N.Attr.DronesStart):Connect(droneChanged))
connect(sync:GetAttributeChangedSignal(N.Attr.DronesEnd):Connect(droneChanged))
droneChanged()
task.spawn(function()
	local found = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync)
	soundSync = found
	for _, zone in MUSIC_ZONES do
		buildPicks(zone)
	end
	connect(found.AttributeChanged:Connect(function(name: string)
		for _, zone in MUSIC_ZONES do
			if name == LIST .. zone then
				buildPicks(zone)
			end
		end
		refresh()
	end))
	refresh()
end)
task.spawn(function()
	local found = ReplicatedStorage:WaitForChild(P.CrowdFolder):WaitForChild(P.CrowdName)
	crowdCfg = found
	connect(found:GetAttributeChangedSignal(CROWD_ATTRIBUTE):Connect(refresh))
	refresh()
end)

task.spawn(function()
	local found = ReplicatedStorage:WaitForChild(P.VisitFolder):WaitForChild(P.VisitName)
	visitCfg = found
	-- a change of the visits' state lights the chips and clears the last answer's reason
	local function visitsChanged()
		visitAnswer("")
		refresh()
	end
	connect(found:GetAttributeChangedSignal(VISIT_ATTRIBUTE):Connect(visitsChanged))
	connect(found:GetAttributeChangedSignal(WAITING_ATTRIBUTE):Connect(visitsChanged))
	refresh()
end)

local function showPanel(show: boolean)
	if show then
		panel.GroupTransparency = 1
		panel.Visible = true
		tween(panel, { GroupTransparency = 0 })
	else
		panel.Visible = false
	end
	refresh()
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, K.EdgeOpenAttribute, PRESENCE, DISC, showPanel)
for _, c in edge.connections do
	connect(c)
end
connect(toggle.Activated:Connect(edge.toggle))

-- Presence -------------------------------------------------------------------------------------

rescale()
if workspace.CurrentCamera ~= nil then
	connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
end
-- shown while this player is staff; closed if they stop being
local function present()
	gui.Enabled = player:GetAttribute(STAFF) == true
	if not gui.Enabled then
		edge.close()
	end
end
connect(player:GetAttributeChangedSignal(STAFF):Connect(present))
present()
refresh()

-- this script's connections and its GUIs end with it
connect(script.Destroying:Connect(function()
	for _, c in connections do
		c:Disconnect()
	end
	for _, c in pickClicks do
		c:Disconnect()
	end
	if droneEnd ~= nil then
		task.cancel(droneEnd)
	end
	gui:Destroy()
	fadeGui:Destroy()
end))
