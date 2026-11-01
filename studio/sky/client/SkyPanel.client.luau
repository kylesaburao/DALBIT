-- The staff's sky panel (phase 5d; docs/detail-notes/5d/time-of-day.md sections 7 and 9): a disc that opens a
-- panel of chips cueing the sky and the rain, shown only while the local player's staff attribute
-- (Kit.Atmosphere.Staff.attribute) is true, which ServerScriptService.DalbitSky.Sky sets for the place's owner and the
-- members of the staff community. Nothing is built for anyone else. The server checks every request again; this
-- panel only asks.
-- The heading STAFF (the Panel's Title) alone, then one list that scrolls when the screen is short: TIME, the jumps in
-- the day's order (Kit.Atmosphere.Jumps: Sunrise, Noon, Golden, Sunset, Blue, Night, three to a row: go to that time
-- and hold it), then Cycle across the full row (the automatic day on the shared clock); RAIN, On, Off and Auto in one
-- row; the staff tools (phase 5q): MUSIC HALL, MUSIC HWA and MUSIC ECLIPSE (Kit.Sound.Staff), each SKIP and PAUSE
-- (RESUME, lit, while paused) and a chip per track of the zone's list in force, the playing one lit; CROWD, one
-- choice in one row: LOW, NORMAL, BUSY and EVENT, one lit (EVENT while the event mode is on, else the level in force;
-- a level while the event is on ends it first, on the server); BANNER, a text box and SEND; VISIT (phase 6b2,
-- decision 70), RANDOM then a chip per named act (the Panel's VisitKeys and VisitLabels, Kit.Celeb.StaffChips), three
-- to a row, a visiting act's chip lit (ReplicatedStorage.DalbitCeleb.State's Visiting, Kit.Celeb.State): a chip asks
-- for ("Visit", its key), which starts that visit, or sends the one in home; then TELEPORT, a chip per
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

local player = Players.LocalPlayer
local sync = ReplicatedStorage:WaitForChild("SkySync")
local panelCfg = sync:WaitForChild("Panel")
local function cfg(name: string): any
	return panelCfg:GetAttribute(name)
end
local STAFF: string = cfg("StaffAttribute") -- Kit.Atmosphere.Staff.attribute

-- nothing until this player is staff
while player:GetAttribute(STAFF) ~= true do
	player:GetAttributeChangedSignal(STAFF):Wait()
end

local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local remote = sync:WaitForChild(cfg("Remote"))
local function kit(name: string): any
	return look:GetAttribute(name)
end

-- the chips: the cues' own names, in the Panel's orders
local KEYS = string.split(panelCfg:GetAttribute("Keys"), ",")
local CUES = string.split(panelCfg:GetAttribute("Cues"), ",")
local RAIN_CUES = string.split(panelCfg:GetAttribute("RainCues"), ",")
local TELEPORTS = string.split(panelCfg:GetAttribute("Teleports"), ",") -- floor keys
local TELEPORT_LABELS = string.split(panelCfg:GetAttribute("TeleportLabels"), ",") -- their chips' labels, in order
local TITLE: string = panelCfg:GetAttribute("Title") -- the disc's label and the first heading
-- the staff tools (Kit.Sound.Staff, Kit.Atmosphere.Event and Banner, Kit.Npc.Crowd, published on the Panel)
local MUSIC_ZONES = string.split(cfg("MusicZones"), ",")
local MUSIC_LABELS = string.split(cfg("MusicLabels"), ",")
local TITLES = panelCfg:WaitForChild("TrackTitles") -- each track's pick chip label, by key
local SKIP: string, PAUSE: string, RESUME: string, PICK: string =
	cfg("MusicSkip"), cfg("MusicPause"), cfg("MusicResume"), cfg("MusicPick")
local CROWD_LEVELS = string.split(cfg("CrowdLevels"), ",")
local EVENT_ON: string = cfg("EventOn")
local LOCK: string, LOCK_REASON: string = cfg("LockAttribute"), cfg("LockReason") -- an automatic event night's lock
local CrowdRow = require(script.Parent:WaitForChild("CrowdRow"))
local BANNER_MAX: number = cfg("BannerMax")
-- the VISIT row (Kit.Celeb.StaffChips, published on the Panel): each chip's key and label, and where the acts in are
local VISIT_KEYS = string.split(cfg("VisitKeys"), ",")
local VISIT_LABELS = string.split(cfg("VisitLabels"), ",")
local VISIT_ATTRIBUTE: string = cfg("VisitAttribute")
-- the words of the tools' own chips and box
local EVENT_CHIP, SEND_CHIP, BANNER_HINT, PAUSED = "Event", "Send", "Message for everyone", "Paused"
local maxShare: number = panelCfg:GetAttribute("MaxHeight")

local glass, glassAlpha = kit("Glass"), kit("GlassTransparency")
local ringColor, ringAlpha, ringLit = kit("Ring"), kit("RingTransparency"), kit("RingLit")
local edgeColor, edgeAlpha = kit("GlassEdge"), kit("GlassEdgeTransparency")
local stroke: number = kit("RingWidth")
local margin: number, buttonSize: number, buttonGap: number = cfg("ScreenMargin"), cfg("ButtonSize"), cfg("ButtonGap")
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local chipH: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipPaddingX")
local labelH: number = cfg("LabelHeight")
local fade = TweenInfo.new(cfg("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HudText = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("HudText")) -- every word
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills
-- The disc's place among the right-edge discs (EdgeSlot), in the GUI's own units (the scale 1 under the UIScale),
-- among the discs present by Kit.Display.EdgePresence.
local EdgeSlot = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("EdgeSlot"))
local EDGE: string, DISC: string, PRESENCE: string = kit("EdgeButtons"), cfg("EdgeName"), kit("EdgePresence")
local SPACING = { ScreenMargin = margin, ButtonSize = buttonSize, ButtonGap = buttonGap, RowGap = rowGap }

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "SkyPanel"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = player:WaitForChild("PlayerGui")

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local function corner(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- A line round inst's border, RingWidth wide: a ring at rest (Ring) or a panel's edge (GlassEdge).
local function hairline(inst, color: Color3, transparency: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = stroke
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- A heading-sized label (LabelTextSize) in `role`, `size` its box.
local function label(parent, text: string, size, role: string)
	local l = HudText.new("TextLabel", parent, { text = text, size = "Label", role = role })
	l.Size = size
	return l
end

-- A pill: a flush black-glass button with its ring at rest, its label at rest (Secondary), ChipPaddingX clear of each
-- end; `keep` a HudText.Keep reason for a label in its own case.
local function pill(parent, text: string, keep: string?)
	local b = HudText.new("TextButton", nil, { text = text, role = "Secondary", keep = keep })
	b.BackgroundColor3 = kit("Button")
	b.BackgroundTransparency = kit("ButtonTransparency")
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = b
	b.Parent = parent
	return b, hairline(b, ringColor, ringAlpha)
end

local function tween(inst, goal)
	TweenService:Create(inst, fade, goal):Play()
end

-- The disc: the dance disc's form at its EdgeSlot place (set by rescale), in black glass. Its label is the panel's
-- first heading (TITLE), one line; as every edge disc, its ring and its word rest (the ring Ring, the word Secondary)
-- and light while the panel is open (RingLit, Primary; brief 27 item 4).
local toggle = HudText.new("TextButton", nil)
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.BackgroundColor3 = glass
toggle.BackgroundTransparency = glassAlpha
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = hairline(toggle, ringColor, ringAlpha)
local toggleWord = label(toggle, TITLE, UDim2.fromScale(1, 1), "Secondary")

-- Each set's columns: the jumps and the teleports KeyColumns to a row; the other sky cues one row, as the rain cues.
local keyCols: number = panelCfg:GetAttribute("KeyColumns")
local cueCols, rainCols = #CUES, #RAIN_CUES
-- The panel's content width: the widest set, each its columns of chips as wide as its longest label at ChipTextSize
-- plus ChipPaddingX each side (rounded up to the Unit), RowGap between. The crowd row's segments are the levels and
-- EVENT.
local fineStep: number = cfg("Unit")
local contentW = 0
local crowdSegments = table.clone(CROWD_LEVELS)
table.insert(crowdSegments, EVENT_CHIP)
local titleList = {}
for _, title in TITLES:GetAttributes() do
	table.insert(titleList, title)
end
for _, set in {
	{ KEYS, keyCols }, { CUES, cueCols }, { RAIN_CUES, rainCols }, { TELEPORT_LABELS, keyCols },
	{ VISIT_LABELS, keyCols },
	{ { SKIP, PAUSE, RESUME }, 2 }, { titleList, 1 }, { crowdSegments, #crowdSegments }, { { SEND_CHIP, LOCK_REASON }, 1 },
} do
	local labels, columns = set[1], set[2]
	local chipW = 0
	for _, text in labels do
		chipW = math.max(chipW, HudText.width(text, "Chip"))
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
corner(sheet, UDim.new(0, cfg("CornerRadius")))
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
local function section(parent)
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
local function rule(parent)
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
local function row(parent, left: string, right: string?)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local l = label(f, left, UDim2.fromScale(0.5, 1), "Primary")
	l.TextXAlignment = Enum.TextXAlignment.Left
	if right == nil then
		return nil
	end
	local r = label(f, right, UDim2.fromScale(0.5, 1), "Secondary")
	r.Position = UDim2.fromScale(0.5, 0)
	r.TextXAlignment = Enum.TextXAlignment.Right
	return r
end

-- A row of chips in `parent`: a horizontal list, chipH tall.
local function chipRow(parent)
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
local function chips(parent, cues: { string }, columns: number, attribute: string | (string) -> (string, string),
	labels: { string }?)
	local cellW = (contentW - rowGap * (columns - 1)) / columns
	local out = {}
	local line = nil
	for i, cue in cues do
		if (i - 1) % columns == 0 then
			line = chipRow(parent)
		end
		local b, s = pill(line, if labels then labels[i] else cue)
		b.Size = UDim2.fromOffset(cellW, chipH)
		b.LayoutOrder = i
		b.Activated:Connect(function()
			if type(attribute) == "function" then
				local name, value = attribute(cue)
				if name then
					remote:FireServer(name, value)
				end
			else
				remote:FireServer(attribute, cue)
			end
		end)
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
local timeNow = row(timeBox, "Time", "")
local skyChips = chips(timeBox, KEYS, keyCols, "Cue")
for cue, chip in chips(timeBox, CUES, cueCols, "Cue") do
	skyChips[cue] = chip
end
rule(list)
local rainBox = section(list)
local rainNow = row(rainBox, "Rain", "")
local rainChips = chips(rainBox, RAIN_CUES, rainCols, "RainCue")
rule(list)

-- MUSIC: a section per staff zone (Kit.Sound.Staff), its heading the zone's label with PAUSED on the right while it
-- is paused; SKIP and PAUSE (RESUME while paused, lit) in one row; then a chip per track of the zone's list in force
-- (ReplicatedStorage.SoundSync's List_<zone>, rebuilt as it changes: the event mode swaps it), one to a row, the
-- playing one (Track_<zone>) lit. Each asks for ("Music", "<zone> <verb>"), a pick ("Music", "<zone> Pick <key>").
local musicRows = {}
for i, zone in MUSIC_ZONES do
	local box = section(list)
	local m = { picks = {} }
	m.now = row(box, "Music " .. MUSIC_LABELS[i], "")
	local line = chipRow(box)
	local cellW = (contentW - rowGap) / 2
	local skip = pill(line, SKIP)
	skip.Size = UDim2.fromOffset(cellW, chipH)
	skip.Activated:Connect(function()
		remote:FireServer("Music", zone .. " " .. SKIP)
	end)
	local hold, holdRing = pill(line, PAUSE)
	hold.Size = UDim2.fromOffset(cellW, chipH)
	hold.LayoutOrder = 1
	m.hold = { button = hold, stroke = holdRing }
	hold.Activated:Connect(function()
		remote:FireServer("Music", zone .. " " .. (if m.paused then RESUME else PAUSE))
	end)
	m.pickBox = section(box)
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
local crowdNow = row(crowdBox, "Crowd", "")
local crowdReason = label(crowdBox, LOCK_REASON, UDim2.new(1, 0, 0, labelH), "Disabled")
crowdReason.TextXAlignment = Enum.TextXAlignment.Left
crowdReason.LayoutOrder = nextOrder()
crowdReason.Visible = false
local crowdOpen = {} -- each segment: whether it takes a press now
local crowdChips = chips(crowdBox, crowdSegments, #crowdSegments, function(segment: string)
	if not crowdOpen[segment] then
		return nil
	end
	if segment == EVENT_CHIP then
		return "Event", EVENT_ON
	end
	return "Crowd", segment
end)
rule(list)

-- BANNER: a black-glass box with its ring, for at most BannerMax characters, and SEND below it; SEND or Enter asks
-- for ("Banner", the text) and clears the box (the server filters it and shows it to everyone)
local bannerBox = section(list)
row(bannerBox, "Banner")
local box = HudText.new("TextBox", nil, { keep = HudText.Keep.Typed }) -- the staff's own words, in their case
box.Size = UDim2.fromOffset(contentW, chipH)
box.LayoutOrder = nextOrder()
box.BackgroundColor3 = kit("Button")
box.BackgroundTransparency = kit("ButtonTransparency")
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
box:GetPropertyChangedSignal("Text"):Connect(function()
	local n = utf8.len(box.Text)
	if n and n > BANNER_MAX then
		HudText.text(box, string.sub(box.Text, 1, (utf8.offset(box.Text, BANNER_MAX + 1) :: number) - 1))
	end
end)
local function sendBanner()
	if string.match(box.Text, "%S") then
		remote:FireServer("Banner", box.Text)
		HudText.text(box, "")
	end
end
box.FocusLost:Connect(function(enter)
	if enter then
		sendBanner()
	end
end)
do
	local line = chipRow(bannerBox)
	local send = pill(line, SEND_CHIP)
	send.Size = UDim2.fromOffset(contentW, chipH)
	send.Activated:Connect(sendBanner)
end
rule(list)

-- VISIT: RANDOM then a chip per named act, KeyColumns to a row; each asks for ("Visit", its key), the acts in lit
local visitBox = section(list)
row(visitBox, "Visit")
local visitChips = chips(visitBox, VISIT_KEYS, keyCols, "Visit", VISIT_LABELS)
rule(list)

local teleportBox = section(list)
row(teleportBox, "Teleport")
chips(teleportBox, TELEPORTS, keyCols, "Teleport", TELEPORT_LABELS)

-- The panel round the list: the hairline inset and PanelPadding top and bottom, the heading and its rule.
local chrome = (stroke + panelPad) * 2 + labelH + sectionGap
-- The UIScale by the viewport's height, and the list's height: its content's, at most MaxHeight of the screen less
-- the chrome, and at most the screen less ScreenMargin over and under the panel. The disc stands where EdgeSlot puts
-- it on this screen; the panel beside it, centred on it, moved to stay ScreenMargin inside the screen's top and
-- bottom. All in the GUI's own units (screen pixels over the scale).
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local screenH = gui.AbsoluteSize.Y / uiScale.Scale
	local slot = EdgeSlot.place(EDGE, DISC, EdgeSlot.shown(player, PRESENCE), screenH, 1, SPACING) :: EdgeSlot.Slot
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
listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
EdgeSlot.watch(player, PRESENCE, rescale)

-- The teleport's fade: a black sheet over the whole screen, above the panel, clear until the server fires it.
local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = "TeleportFade"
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
local fadeTime = { Out = panelCfg:GetAttribute("TeleportFadeOut"), In = panelCfg:GetAttribute("TeleportFadeIn") }
remote.OnClientEvent:Connect(function(verb, way)
	if verb == "Fade" and fadeTime[way] then
		TweenService:Create(black, TweenInfo.new(fadeTime[way], Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = if way == "Out" then 0 else 1,
		}):Play()
	end
end)

-- State ----------------------------------------------------------------------------------------

-- Lit (the ring RingLit, the label Primary) or at rest (the ring Ring, the label Secondary) look for a pill.
local function pillState(chip, active: boolean)
	tween(chip.stroke, { Color = if active then ringLit else ringColor, Transparency = if active then 0 else ringAlpha })
	HudText.role(chip.button, if active then "Primary" else "Secondary", fade)
end

-- the playlists' state (ReplicatedStorage.SoundSync, the server's Playlists) and the crowd level's Configuration,
-- once each is here
local soundSync: Instance? = nil
local crowdCfg: Instance? = nil
local CROWD_ATTRIBUTE: string = cfg("CrowdAttribute")
local visitCfg: Instance? = nil -- the celebrity visits' state, once it is here

-- the zone's pick chips, from its list in force
local function buildPicks(zone: string)
	local m = musicRows[zone]
	for _, chip in m.picks do
		chip.button.Parent:Destroy()
	end
	m.picks = {}
	local keys = soundSync and soundSync:GetAttribute("List_" .. zone)
	if type(keys) ~= "string" or keys == "" then
		return
	end
	for _, key in string.split(keys, ",") do
		local line = chipRow(m.pickBox)
		local b, ring = pill(line, TITLES:GetAttribute(key) or key, HudText.Keep.Track) -- a track's title, its own case
		b.Size = UDim2.fromOffset(contentW, chipH)
		b.Activated:Connect(function()
			remote:FireServer("Music", zone .. " " .. PICK .. " " .. key)
		end)
		m.picks[key] = { button = b, stroke = ring }
	end
end

-- light the chips of the cues in force and show them on the headings
local function refresh()
	local cue, rainCue = sync:GetAttribute("Cue"), sync:GetAttribute("RainCue")
	for c, chip in skyChips do
		pillState(chip, c == cue)
	end
	for c, chip in rainChips do
		pillState(chip, c == rainCue)
	end
	HudText.text(timeNow, tostring(cue or ""))
	HudText.text(rainNow, tostring(rainCue or ""))
	for zone, m in musicRows do
		m.paused = soundSync ~= nil and soundSync:GetAttribute("Paused_" .. zone) == true
		local track = soundSync and soundSync:GetAttribute("Track_" .. zone)
		HudText.text(m.now, if m.paused then PAUSED else "")
		HudText.text(m.hold.button, if m.paused then RESUME else PAUSE)
		pillState(m.hold, m.paused)
		for key, chip in m.picks do
			pillState(chip, key == track)
		end
	end
	-- the crowd row (CrowdRow.state): its one lit segment, each segment's role and whether it takes a press, the reason
	local crowd = CrowdRow.state(CROWD_LEVELS, EVENT_CHIP, crowdCfg and crowdCfg:GetAttribute(CROWD_ATTRIBUTE),
		sync:GetAttribute("Event") == true, sync:GetAttribute(LOCK) == true)
	for c, chip in crowdChips do
		pillState(chip, c == crowd.lit)
		HudText.role(chip.button, crowd.roles[c], fade)
		chip.button.Interactable = crowd.open[c]
		crowdOpen[c] = crowd.open[c]
	end
	crowdReason.Visible = crowd.reason
	local visiting = string.split(tostring(visitCfg and visitCfg:GetAttribute(VISIT_ATTRIBUTE) or ""), ",")
	for key, chip in visitChips do
		pillState(chip, table.find(visiting, key) ~= nil)
	end
	HudText.text(crowdNow, tostring(crowd.lit or ""))
	rim.Color = if panel.Visible then ringLit else ringColor
	rim.Transparency = if panel.Visible then 0 else ringAlpha
	HudText.role(toggleWord, if panel.Visible then "Primary" else "Secondary", fade)
end
sync:GetAttributeChangedSignal("Cue"):Connect(refresh)
sync:GetAttributeChangedSignal("RainCue"):Connect(refresh)
sync:GetAttributeChangedSignal("Event"):Connect(refresh)
sync:GetAttributeChangedSignal(LOCK):Connect(refresh)
task.spawn(function()
	soundSync = ReplicatedStorage:WaitForChild("SoundSync")
	for _, zone in MUSIC_ZONES do
		buildPicks(zone)
	end
	soundSync.AttributeChanged:Connect(function(name)
		for _, zone in MUSIC_ZONES do
			if name == "List_" .. zone then
				buildPicks(zone)
			end
		end
		refresh()
	end)
	refresh()
end)
task.spawn(function()
	crowdCfg = ReplicatedStorage:WaitForChild(cfg("CrowdFolder")):WaitForChild(cfg("CrowdName"))
	crowdCfg:GetAttributeChangedSignal(CROWD_ATTRIBUTE):Connect(refresh)
	refresh()
end)

task.spawn(function()
	visitCfg = ReplicatedStorage:WaitForChild(cfg("VisitFolder")):WaitForChild(cfg("VisitName"))
	visitCfg:GetAttributeChangedSignal(VISIT_ATTRIBUTE):Connect(refresh)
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
local edge = EdgeSlot.panel(player, kit("EdgeOpenAttribute"), PRESENCE, DISC, showPanel)
toggle.Activated:Connect(edge.toggle)

-- Presence -------------------------------------------------------------------------------------

rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
-- shown while this player is staff; closed if they stop being
local function present()
	gui.Enabled = player:GetAttribute(STAFF) == true
	if not gui.Enabled then
		edge.close()
	end
end
player:GetAttributeChangedSignal(STAFF):Connect(present)
present()
refresh()
