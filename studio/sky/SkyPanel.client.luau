-- The staff's sky panel (phase 5d; docs/detail-notes/5d/time-of-day.md sections 7 and 9): a disc that opens a
-- panel of chips cueing the sky and the rain, shown only while the local player's SkyStaff attribute
-- (Kit.Atmosphere.Staff.attribute) is true, which ServerScriptService.DalbitSky.Sky sets for the place's owner and the
-- members of the staff community. Nothing is built for anyone else. The server checks every request again; this
-- panel only asks.
-- Chips: TIME, the jumps in the day's order (Kit.Atmosphere.Jumps: Sunrise, Noon, Golden, Sunset, Blue, Night, three
-- to a row: go to that time and hold it), then Cycle across the full row (the automatic day on the shared clock);
-- RAIN, On, Off and Auto in one row. A chip fires SkySync's RemoteEvent Request (Kit.Atmosphere.Staff.remote) with
-- ("Cue", its cue) or ("RainCue", its cue). The chip of the cue in force (SkySync's Cue and RainCue attributes) is
-- lit, and each heading shows that cue on its right (TIME: the held key's name, or Cycle); both follow the
-- attributes, never the tap.
-- Look: the dance HUD's own (studio/club/DanceHud.client.luau, docs/detail-notes/6e-hud-design.md), every number,
-- colour and the font read from ReplicatedStorage.ClubLife (Kit.ClubLife.Client): a dark disc with a thin LED rim
-- ("하늘" over "SKY"), a near-black glass panel with an LED hairline, tracked-capital headings, pill chips with the
-- violet accent for the cue in force only, the same 8-px grid, fade and UIScale by viewport height. The chips'
-- order and the jumps' columns come from SkySync's Panel Configuration (Kit.Atmosphere.Panel); the other sky cues
-- share one row, as do the rain cues. The panel is as wide as its widest set, each chip there as wide as that
-- set's longest cue plus ChipPaddingX each side, and every row's chips fill that width (rows are horizontal lists,
-- which never wrap), so no column is empty.
-- Placement: the dance disc's spot one ButtonSize + ButtonGap higher (right edge, clear of the thumbstick and the
-- jump button), so it sits directly above the dance disc in ECLIPSE and alone above the screen's middle elsewhere;
-- its panel opens to its left, centred on it, as the dance panel does on the dance disc. It shows everywhere.
-- The GUI is built in code (ResetOnSpawn false). Mirror of studio/sky/SkyPanel.client.luau in the project folder;
-- Rojo maps it to ReplicatedStorage.DalbitSky.SkyPanel (a Script, RunContext Client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local STAFF = "SkyStaff" -- Kit.Atmosphere.Staff.attribute
local REMOTE = "Request" -- Kit.Atmosphere.Staff.remote

-- nothing until this player is staff
while player:GetAttribute(STAFF) ~= true do
	player:GetAttributeChangedSignal(STAFF):Wait()
end

local life = ReplicatedStorage:WaitForChild("ClubLife")
local sync = ReplicatedStorage:WaitForChild("SkySync")
local panelCfg = sync:WaitForChild("Panel")
local remote = sync:WaitForChild(REMOTE)
local function cfg(name: string): any
	return life:GetAttribute(name)
end

-- the chips: the cues' own names, in the Panel's orders
local KEYS = string.split(panelCfg:GetAttribute("Keys"), ",")
local CUES = string.split(panelCfg:GetAttribute("Cues"), ",")
local RAIN_CUES = string.split(panelCfg:GetAttribute("RainCues"), ",")

local panelColor, ledColor, accent = cfg("PanelColor"), cfg("LedColor"), cfg("AccentColor")
local stroke: number = cfg("StrokeThickness")
local margin: number, buttonSize: number, buttonGap: number = cfg("ScreenMargin"), cfg("ButtonSize"), cfg("ButtonGap")
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local chipH: number, chipPadX: number, chipText: number = cfg("ChipHeight"), cfg("ChipPaddingX"), cfg("ChipTextSize")
local labelText: number, labelH: number = cfg("LabelTextSize"), cfg("LabelHeight")
local hairAlpha: number = cfg("HairlineTransparency")
local activeFill: number = cfg("ActiveFillTransparency")
local fade = TweenInfo.new(cfg("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FONT = cfg("Font")
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills
local lift = buttonSize + buttonGap -- the disc's height above the dance disc's spot

local function tracked(text: string): string
	return table.concat(string.split(string.upper(text), ""), cfg("Tracking"))
end

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "SkyPanel"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = player:WaitForChild("PlayerGui")

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
end

local function corner(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- An LED hairline round inst (resting at HairlineTransparency).
local function hairline(inst)
	local s = Instance.new("UIStroke")
	s.Color = ledColor
	s.Thickness = stroke
	s.Transparency = hairAlpha
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- LED text at a fixed size on one line.
local function styled(inst, size: number)
	inst.TextColor3 = ledColor
	inst.Font = FONT
	inst.TextSize = size
	inst.TextScaled = false
	inst.TextWrapped = false
end

local function label(parent, text: string, size, textSize: number)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Text = text
	styled(l, textSize)
	l.Parent = parent
	return l
end

-- A pill: clear glass with an LED hairline, its text in quiet capitals, ChipPaddingX clear of each end.
local function pill(parent, text: string)
	local b = Instance.new("TextButton")
	b.Text = string.upper(text)
	b.AutoButtonColor = false
	b.BackgroundColor3 = accent
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	styled(b, chipText)
	corner(b, ROUND)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = b
	b.Parent = parent
	return b, hairline(b)
end

local function tween(inst, goal)
	TweenService:Create(inst, fade, goal):Play()
end

-- The disc: the dance disc's form, one ButtonSize + ButtonGap above its spot. "하늘" over "SKY", a thin rim.
local toggle = Instance.new("TextButton")
toggle.Text = ""
toggle.AutoButtonColor = false
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.Position = UDim2.new(1, -margin, 0.5, -lift)
toggle.BackgroundColor3 = panelColor
toggle.BackgroundTransparency = cfg("PanelTransparency")
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = hairline(toggle)
rim.Transparency = 0
local toggleList = Instance.new("UIListLayout")
toggleList.HorizontalAlignment = Enum.HorizontalAlignment.Center
toggleList.VerticalAlignment = Enum.VerticalAlignment.Center
toggleList.SortOrder = Enum.SortOrder.LayoutOrder
toggleList.Parent = toggle
local toggleKo = label(toggle, "하늘", UDim2.new(), cfg("ToggleTextSize"))
toggleKo.AutomaticSize = Enum.AutomaticSize.XY
toggleKo.LayoutOrder = 1
local toggleEn = label(toggle, "SKY", UDim2.new(), labelText)
toggleEn.AutomaticSize = Enum.AutomaticSize.XY
toggleEn.LayoutOrder = 2

-- Each set's columns: the jumps KeyColumns to a row; the other sky cues one row, as the rain cues.
local keyCols: number = panelCfg:GetAttribute("KeyColumns")
local cueCols, rainCols = #CUES, #RAIN_CUES
-- The panel's content width: the widest set, each its columns of chips as wide as its longest cue at ChipTextSize
-- plus ChipPaddingX each side (rounded up to the Grid), RowGap between.
local fineStep: number = cfg("Grid")
local contentW = 0
for _, set in { { KEYS, keyCols }, { CUES, cueCols }, { RAIN_CUES, rainCols } } do
	local cues, columns = set[1], set[2]
	local chipW = 0
	for _, cue in cues do
		local w = TextService:GetTextSize(string.upper(cue), chipText, FONT, Vector2.new(math.huge, math.huge)).X
		chipW = math.max(chipW, w)
	end
	chipW = math.ceil((chipW + chipPadX * 2) / fineStep) * fineStep
	contentW = math.max(contentW, chipW * columns + rowGap * (columns - 1))
end

-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness;
-- left of the disc and centred on it.
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(contentW + (panelPad + stroke) * 2, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.Position = UDim2.new(1, -(margin + buttonSize + buttonGap), 0.5, -lift)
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
sheet.BackgroundColor3 = panelColor
sheet.BackgroundTransparency = cfg("PanelTransparency")
sheet.BorderSizePixel = 0
corner(sheet, UDim.new(0, cfg("CornerRadius")))
hairline(sheet)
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

-- A section of the sheet: its rows stacked RowGap apart, its height following them.
local function section()
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = sheet
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, rowGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	return f
end

-- The SectionGap between two sections, with an LED hairline across its middle.
local function rule()
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = sheet
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0, 0.5)
	r.Position = UDim2.fromScale(0, 0.5)
	r.Size = UDim2.new(1, 0, 0, stroke)
	r.BackgroundColor3 = ledColor
	r.BackgroundTransparency = hairAlpha
	r.BorderSizePixel = 0
	r.Parent = g
end

-- A row of two labels at one size: the left one tracked capitals, the right one quieter. Returns the right one.
local function row(parent, left: string, right: string)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local l = label(f, tracked(left), UDim2.fromScale(0.5, 1), labelText)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local r = label(f, right, UDim2.fromScale(0.5, 1), labelText)
	r.Position = UDim2.fromScale(0.5, 0)
	r.TextXAlignment = Enum.TextXAlignment.Right
	r.TextTransparency = hairAlpha
	return r
end

-- Rows of chips in `parent`, `columns` to a row. Each row is a horizontal list, which never wraps (a grid layout
-- whose cells fill its width exactly may put one fewer on a row), and each chip is (content width less the RowGaps)
-- / columns wide, so every row fills the content width. Each chip asks for (attribute, its cue). Returns the chips by
-- cue.
local function chips(parent, cues: { string }, columns: number, attribute: string)
	local cellW = (contentW - rowGap * (columns - 1)) / columns
	local out = {}
	local line = nil
	for i, cue in cues do
		if (i - 1) % columns == 0 then
			line = Instance.new("Frame")
			line.BackgroundTransparency = 1
			line.Size = UDim2.new(1, 0, 0, chipH)
			line.LayoutOrder = nextOrder()
			line.Parent = parent
			local layout = Instance.new("UIListLayout")
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.Padding = UDim.new(0, rowGap)
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = line
		end
		local b, s = pill(line, cue)
		b.Size = UDim2.fromOffset(cellW, chipH)
		b.LayoutOrder = i
		b.Activated:Connect(function()
			remote:FireServer(attribute, cue)
		end)
		out[cue] = { button = b, stroke = s }
	end
	return out
end

row(section(), "Staff", "하늘 SKY")
rule()
local timeBox = section()
local timeNow = row(timeBox, "Time", "")
local skyChips = chips(timeBox, KEYS, keyCols, "Cue")
for cue, chip in chips(timeBox, CUES, cueCols, "Cue") do
	skyChips[cue] = chip
end
rule()
local rainBox = section()
local rainNow = row(rainBox, "Rain", "")
local rainChips = chips(rainBox, RAIN_CUES, rainCols, "RainCue")

-- State ----------------------------------------------------------------------------------------

-- Active (violet) or resting (LED hairline) look for a pill.
local function pillState(chip, active: boolean)
	tween(chip.stroke, { Color = active and accent or ledColor, Transparency = active and 0 or hairAlpha })
	tween(chip.button, { BackgroundTransparency = active and activeFill or 1 })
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
	timeNow.Text = tostring(cue or "")
	rainNow.Text = tostring(rainCue or "")
	rim.Color = panel.Visible and accent or ledColor
end
sync:GetAttributeChangedSignal("Cue"):Connect(refresh)
sync:GetAttributeChangedSignal("RainCue"):Connect(refresh)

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
toggle.Activated:Connect(function()
	showPanel(not panel.Visible)
end)

-- Presence -------------------------------------------------------------------------------------

rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
-- shown while this player is staff; closed if they stop being
local function present()
	gui.Enabled = player:GetAttribute(STAFF) == true
	if not gui.Enabled then
		showPanel(false)
	end
end
player:GetAttributeChangedSignal(STAFF):Connect(present)
present()
refresh()
