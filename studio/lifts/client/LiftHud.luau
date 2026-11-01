--!strict
-- The lift car HUD on each client (a part of LiftClient, over LiftWorld).
-- While the player's attribute PlayerAttribute names a car: a panel ScreenMargin in from the screen's edge
-- Kit.Lifts.Hud.Side names, in the house UI kit's look (ReplicatedStorage.DalbitDisplay, Kit.Display): black glass
-- with a faint LED edge and CornerRadius corners; the title, the current floor (TitleTextSize; while the car's Loading,
-- LoadingText at ChipTextSize in its place) and the arrow, LiftGui's triangle in a CanvasGroup (faded as one by its
-- GroupTransparency, as the frames overlap), which glides in the car's direction, fading in and out, while it rides
-- and rests full otherwise or with reduce motion on (LiftGui.glide, on the shared clock); a pill button per floor the
-- car serves (its state's Floors: the service car's are its own; highest first, in FloorColumns columns filled row by
-- row: its number and its English name; re-laid when the player is in a car serving other floors); and door open and
-- door close, each a centre bar with a chevron each side pointing out from it or in to it. Every word goes through
-- ReplicatedStorage.DalbitPlayer.HudText (LabelFont, capitals, a text role); a glyph takes its role's colour. Every
-- button is flush black glass with a ring; a floor that is one of the car's calls is lit (its ring RingLit, its labels
-- Primary), the rest at rest (the ring Ring, the labels and the door symbols Secondary). The buttons fire LiftRequest
-- (car, "Floor", floor), (car, "Open") and (car, "Close"). Sized by Kit.Display's spacing system in GUI units under a
-- UIScale (the house HUDs' scale by the viewport's height), laid out by LiftGui.place: centred in the usable height
-- (the ScreenGui's, under the topbar's inset), or, while that height is under Kit.Lifts.Hud.SmallBelow, the small
-- layout (SmallColumns columns, its bottom SmallBottom of the height up from the screen's bottom), re-laid whenever the
-- viewport or the usable screen changes. Buttons take touch, mouse and gamepad (Activated).
--
--   LiftHud.new(world) -> Hud   builds the HUD (ResetOnSpawn off) into the player's PlayerGui
--   hud.step(current, s, t, still)   each frame: current, the car PlayerAttribute names (the buttons' car); s, its
--       state (nil hides the HUD); server time t; still, reduce motion on
-- State: the car the buttons send for, the floors served and the last layout's key, held in the Hud it was made for and
--   written only here. The buttons' connections are the session's (world.own).
-- Types: Hud.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftHud. Mirror of studio/lifts/client/LiftHud.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./LiftNames")
local LiftGui = require("./LiftGui")
local LiftRead = require("./LiftRead")
local LiftWorld = require("./LiftWorld")

-- HudText's type from its static path; the runtime require waits for it by name
type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))

local ATTR, CONFIG, ACTION, LOOK = N.Attr, N.Config, N.Action, N.Look

local LiftHud = {}

export type Hud = { step: (current: string?, s: Instance?, t: number, still: boolean) -> () }
type World = LiftWorld.World

-- a floor button: its button, ring and labels (its number and English name), whether it is lit, and its slot (from 1,
-- the highest shown; 0 while hidden)
type FloorButton = { button: TextButton, ring: UIStroke, labels: { TextLabel }, lit: boolean, slot: number }
type DoorButton = { button: TextButton, open: boolean }
-- the HUD's instances and its state: the car the buttons send for (current), the floors served (served: the list as
-- given; shownCount, numberW and nameW of its floors), the last layout's key (laidFor), the title's arrows (glyphs:
-- 1 up, -1 down) and their transparency at full (lit)
type Parts = {
	w: World,
	text: HudTextApi,
	gui: ScreenGui,
	uiScale: UIScale,
	panel: Frame,
	title: Frame,
	titleFloor: TextLabel,
	titleLoading: TextLabel,
	arrowCell: CanvasGroup,
	glyphs: { [number]: Frame },
	floors: Frame,
	floorButtons: { [string]: FloorButton },
	doorRow: Frame,
	doorButtons: { DoorButton },
	hud: LiftGui.Hud,
	titleText: number,
	lit: number,
	current: string?,
	served: string?,
	shownCount: number,
	numberW: number,
	nameW: number,
	laidFor: string?,
}

local NO_TEXT = ""
local ROUND = UDim.new(0.5, 0) -- a full round: buttons and the glyphs' bars
-- the layout's key format: the viewport's height, the usable height and width, the served floors
local FIT_KEY = "%g %g %g %s"

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

-- a line round `parent`'s border in `color` at `transparency`, RingWidth wide
local function ring(w: World, parent: Instance, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = w.kit(LOOK.RingWidth)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- a glyph's bars (LiftGui's) in a frame width by h named `name`, centred in `parent`, in text role `role`'s colour (a glyph
-- reads as text)
local function glyph(
	w: World,
	parent: Instance,
	name: string,
	bars: { LiftGui.Bar },
	width: number,
	h: number,
	role: string
)
	local g = Instance.new("Frame")
	g.Name = name
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale(0.5, 0.5)
	g.Size = UDim2.fromOffset(width, h)
	g.BackgroundTransparency = 1
	local weight = w.kit(LOOK.GlyphWeight)
	for _, b in bars do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(0.5, b.x, 0.5, b.y)
		bar.Size = UDim2.fromOffset(b.length, weight)
		bar.Rotation = b.rotation
		bar.BackgroundColor3 = w.kit(N.Prefix.TextRole .. role)
		bar.BackgroundTransparency = w.kit(N.Prefix.TextRole .. role .. N.Suffix.Transparency)
		bar.BorderSizePixel = 0
		corner(bar, ROUND)
		bar.Parent = g
	end
	g.Parent = parent
end

-- a flush black-glass pill button with its ring at rest
local function button(w: World, text: HudTextApi, name: string, parent: Instance): (TextButton, UIStroke)
	local b = text.new(N.Class.TextButton, nil) :: TextButton
	b.Name = name
	b.BackgroundColor3 = w.kit(LOOK.Button)
	b.BackgroundTransparency = w.kit(LOOK.ButtonTransparency)
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local r = ring(w, b, w.kit(LOOK.Ring), w.kit(LOOK.RingTransparency))
	b.Parent = parent
	return b, r
end

-- a transparent frame named name in parent
local function frame(name: string, parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Parent = parent
	return f
end

-- the ScreenGui, its UIScale (the house HUDs' scale, LiftGui.scale; every size below is in GUI units) and the
-- black-glass panel with its edge line
local function screen(w: World): (ScreenGui, UIScale, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = N.Inst.Hud
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = w.cfg(CONFIG.DisplayOrder)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local panel = Instance.new("Frame")
	panel.Name = N.Inst.Panel
	panel.BackgroundColor3 = w.kit(LOOK.Glass)
	panel.BackgroundTransparency = w.kit(LOOK.GlassTransparency)
	panel.BorderSizePixel = 0
	panel.Parent = gui
	corner(panel, UDim.new(0, w.kit(LOOK.CornerRadius)))
	ring(w, panel, w.kit(LOOK.GlassEdge), w.kit(LOOK.GlassEdgeTransparency))
	return gui, uiScale, panel
end

-- the title: the current floor at TitleTextSize, the LOADING word in its place (LoadingText at the chips' size, so the
-- word fits where the floor's few digits stand) and the arrow's cell (a CanvasGroup, so the arrow's overlapping frames
-- fade as one by its GroupTransparency)
local function titleOf(w: World, text: HudTextApi, panel: Frame): (Frame, TextLabel, TextLabel, CanvasGroup)
	local title = frame(N.Inst.Title, panel)
	local titleFloor = text.new(N.Class.TextLabel, title, { size = N.Size.Title }) :: TextLabel
	titleFloor.Name = N.Inst.Floor
	titleFloor.TextXAlignment = Enum.TextXAlignment.Left
	local titleLoading = text.new(N.Class.TextLabel, title, { text = w.cfg(CONFIG.LoadingText) }) :: TextLabel
	titleLoading.Name = N.Inst.Loading
	titleLoading.TextXAlignment = Enum.TextXAlignment.Left
	titleLoading.Visible = false
	local arrowCell = Instance.new("CanvasGroup")
	arrowCell.Name = N.Inst.Arrow
	arrowCell.BackgroundTransparency = 1
	arrowCell.Parent = title
	return title, titleFloor, titleLoading, arrowCell
end

-- every live floor's button (shown for the cars serving it), each sending its floor for the current car
local function floorButtonsOf(p: Parts)
	local w, text = p.w, p.text
	for _, key in w.floors do
		local b, r = button(w, text, N.Prefix.FloorButton .. key, p.floors)
		local _, en = w.names(key) -- screen UI is English only (docs/ops/rules.md "Screen UI")
		local labels: { TextLabel } = {
			text.new(N.Class.TextLabel, b, { text = key, role = N.Role.Secondary }),
			text.new(N.Class.TextLabel, b, { text = en, role = N.Role.Secondary }),
		}
		labels[1].Name, labels[2].Name = N.Inst.Number, N.Inst.En
		for _, label in labels do
			label.TextXAlignment = Enum.TextXAlignment.Left
		end
		w.own(b.Activated:Connect(function()
			local current = p.current
			if current ~= nil then
				w.request:FireServer(current, ACTION.Floor, key)
			end
		end))
		p.floorButtons[key] = { button = b, ring = r, labels = labels, lit = false, slot = 0 }
	end
end

-- door open and door close, each with its symbol centred in it at rest (Secondary), sending for the current car
local function doorButtonsOf(p: Parts)
	local w = p.w
	for _, d in
		{
			{ name = N.Inst.Open, action = ACTION.Open, open = true },
			{ name = N.Inst.Close, action = ACTION.Close, open = false },
		}
	do
		local b = button(w, p.text, d.name, p.doorRow)
		w.own(b.Activated:Connect(function()
			local current = p.current
			if current ~= nil then
				w.request:FireServer(current, d.action)
			end
		end))
		table.insert(p.doorButtons, { button = b, open = d.open })
	end
end

-- the floors list serves (its keys shown, highest first: slot 1 is the highest, as on a lift's panel; the others
-- hidden) and the widest number and English name among them at ChipTextSize, which size every floor button
local function serve(p: Parts, list: string)
	if list == p.served then
		return
	end
	p.served = list
	local keys = {}
	for _, key in p.w.floors do
		if p.w.listed(list, key) then
			table.insert(keys, key)
		end
	end
	p.numberW, p.nameW = 0, 0
	for _, key in keys do
		local _, en = p.w.names(key)
		p.numberW = math.max(p.numberW, p.text.width(key, N.Size.Chip))
		p.nameW = math.max(p.nameW, p.text.width(en, N.Size.Chip))
	end
	for key, entry in p.floorButtons do
		local at = table.find(keys, key)
		entry.slot = if at ~= nil then #keys - at + 1 else 0
		entry.button.Visible = at ~= nil
	end
	p.shownCount = #keys
	p.laidFor = nil
end

-- the title's arrows drawn anew at the layout's arrow size, in the Primary role's colour (a glyph reads as text; its
-- transparency is the group's)
local function drawArrows(p: Parts, l: LiftGui.Layout)
	for dir, g in p.glyphs do
		g:Destroy()
		p.glyphs[dir] = nil
	end
	for _, dir in { 1, -1 } do
		local g = Instance.new("Frame")
		g.Name = if dir > 0 then N.Inst.Up else N.Inst.Down
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
		g.Size = UDim2.fromOffset(l.arrowW, l.arrow)
		g.BackgroundTransparency = 1
		g.Visible = false
		LiftGui.draw(g, LiftGui.triangle(l.arrow, dir, p.w.look), p.w.kit(LOOK.TextPrimary))
		g.Parent = p.arrowCell
		p.glyphs[dir] = g
	end
end

-- the floor and door buttons placed for layout l (each door's symbol drawn anew at its size)
local function placeButtons(p: Parts, l: LiftGui.Layout)
	local D = p.w.look
	local chipH, chipPad, gap = D.ChipHeight, D.ChipPaddingX, D.RowGap
	for _, entry in p.floorButtons do
		local x, y, bw, bh = LiftGui.slot(l, math.max(entry.slot, 1), D)
		entry.button.Position = UDim2.fromOffset(x, y)
		entry.button.Size = UDim2.fromOffset(bw, bh)
		entry.labels[1].Position = UDim2.fromOffset(chipPad, 0)
		entry.labels[1].Size = UDim2.new(0, p.numberW, 1, 0)
		entry.labels[2].Position = UDim2.fromOffset(chipPad + p.numberW + gap, 0)
		entry.labels[2].Size = UDim2.new(1, -(2 * chipPad + p.numberW + gap), 1, 0)
	end
	for i, entry in p.doorButtons do
		entry.button.Position = UDim2.fromOffset((i - 1) * (l.doorW + gap), 0)
		entry.button.Size = UDim2.fromOffset(l.doorW, chipH)
		local old = entry.button:FindFirstChild(N.Inst.Symbol)
		if old ~= nil then
			old:Destroy()
		end
		local weight = p.w.kit(LOOK.GlyphWeight)
		local bars, bw = LiftGui.door(l.door, weight, entry.open)
		glyph(p.w, entry.button, N.Inst.Symbol, bars, bw, l.door, N.Role.Secondary)
	end
end

-- Lays the HUD out for the viewport's height (its scale), the usable screen (the ScreenGui's size, under the topbar's
-- inset) and the served floors (serve), by LiftGui.place; only when one of them changes.
local function fit(p: Parts)
	local D = p.w.look
	local camera = workspace.CurrentCamera
	local viewH = if camera ~= nil then camera.ViewportSize.Y else D.ReferenceHeight
	local size = p.gui.AbsoluteSize
	local key = string.format(FIT_KEY, viewH, size.Y, size.X, tostring(p.served))
	if key == p.laidFor then
		return
	end
	p.laidFor = key
	local at = LiftGui.place(viewH, size.Y, size.X, p.shownCount, p.numberW, p.nameW, p.titleText, p.hud, D)
	local l = at.layout
	local pad, chipH, chipPad = D.PanelPadding, D.ChipHeight, D.ChipPaddingX
	p.uiScale.Scale = at.scale
	p.panel.Position = UDim2.fromOffset(at.left, at.top)
	p.panel.Size = UDim2.fromOffset(l.panelW, l.panelH)
	p.title.Position = UDim2.fromOffset(pad, pad)
	p.title.Size = UDim2.fromOffset(l.gridW, l.titleH)
	p.titleFloor.Position = UDim2.fromOffset(chipPad, 0)
	p.titleFloor.Size = UDim2.new(1, -2 * chipPad - l.arrowW, 1, 0)
	p.titleLoading.Position = p.titleFloor.Position
	p.titleLoading.Size = p.titleFloor.Size
	p.arrowCell.Position = UDim2.new(1, -chipPad - l.arrowW, 0, 0)
	p.arrowCell.Size = UDim2.new(0, l.arrowW, 1, 0)
	drawArrows(p, l)
	p.floors.Position = UDim2.fromOffset(pad, pad + l.titleH + D.SectionGap)
	p.floors.Size = UDim2.fromOffset(l.gridW, l.floorsH)
	p.doorRow.Position = UDim2.fromOffset(pad, pad + l.titleH + D.SectionGap + l.floorsH + D.SectionGap)
	p.doorRow.Size = UDim2.fromOffset(l.gridW, chipH)
	placeButtons(p, l)
end

-- the title's arrow for car state s at server time t: its direction's triangle, gliding while the car rides
-- (LiftGui.glide, on the shared clock), resting in place and full otherwise or when still (reduce motion); faded by the
-- group
local function arrow(p: Parts, s: Instance, t: number, still: boolean)
	local w = p.w
	local dir = w.attr(s, ATTR.Dir) or 0
	for d, g in p.glyphs do
		g.Visible = d == math.sign(dir)
	end
	local g = p.glyphs[math.sign(dir)] :: Frame?
	if g ~= nil then
		local offset, lit = LiftGui.glide(t, dir, w.attr(s, ATTR.Riding) == true and not still, w.period, w.glide)
		g.Position = UDim2.new(0.5, 0, 0.5, offset * g.Size.Y.Offset)
		p.arrowCell.GroupTransparency = 1 - lit * (1 - p.lit)
	end
end

-- a floor button lit (its ring RingLit, its labels Primary) or at rest (its ring Ring, its labels Secondary)
local function light(p: Parts, entry: FloorButton, lit: boolean)
	if entry.lit == lit then
		return
	end
	entry.lit = lit
	local w = p.w
	entry.ring.Color = if lit then w.kit(LOOK.RingLit) else w.kit(LOOK.Ring)
	entry.ring.Transparency = if lit then 0 else w.kit(LOOK.RingTransparency)
	for _, label in entry.labels do
		p.text.role(label, if lit then N.Role.Primary else N.Role.Secondary)
	end
end

-- the HUD for car state s at time t: its floors served and laid out, the title (the floor, or LOADING), the arrow and
-- the lit calls
local function show(p: Parts, s: Instance, t: number, still: boolean)
	local w = p.w
	local list = w.attr(s, ATTR.Floors)
	serve(p, if list ~= nil then list else w.cfg(CONFIG.Floors))
	fit(p)
	local label = w.shown(s, t)
	p.text.text(p.titleFloor, label)
	local loading = w.attr(s, ATTR.Loading) == true
	p.titleFloor.Visible = not loading
	p.titleLoading.Visible = loading
	arrow(p, s, t, still)
	local called = w.attr(s, ATTR.Calls)
	local calls = LiftRead.set(if called ~= nil then called else NO_TEXT, N.Separator)
	for key, entry in p.floorButtons do
		light(p, entry, calls[key] == true)
	end
end

function LiftHud.new(w: World): Hud
	local text = require(ReplicatedStorage:WaitForChild(N.Module.Player):WaitForChild(N.Module.HudText)) :: HudTextApi
	local gui, uiScale, panel = screen(w)
	local title, titleFloor, titleLoading, arrowCell = titleOf(w, text, panel)
	local p: Parts = {
		w = w,
		text = text,
		gui = gui,
		uiScale = uiScale,
		panel = panel,
		title = title,
		titleFloor = titleFloor,
		titleLoading = titleLoading,
		arrowCell = arrowCell,
		glyphs = {},
		floors = frame(N.Inst.Floors, panel),
		floorButtons = {},
		doorRow = frame(N.Inst.DoorRow, panel),
		doorButtons = {},
		-- Kit.Lifts.Hud's values, read from Config by name, for LiftGui
		hud = {
			SmallBelow = w.cfg(CONFIG.SmallBelow),
			SmallColumns = w.cfg(CONFIG.SmallColumns),
			FloorColumns = w.cfg(CONFIG.FloorColumns),
			SmallBottom = w.cfg(CONFIG.SmallBottom),
			Side = w.cfg(CONFIG.Side),
		},
		titleText = w.kit(LOOK.TitleTextSize), -- the title row's height follows it (LiftGui.layout)
		lit = w.kit(LOOK.TextPrimaryTransparency), -- the title arrow's transparency at full (the Primary role's)
		current = nil,
		served = nil,
		shownCount = 0,
		numberW = 0,
		nameW = 0,
		laidFor = nil,
	}
	floorButtonsOf(p)
	serve(p, w.cfg(CONFIG.Floors))
	doorButtonsOf(p)
	gui.Parent = w.player:WaitForChild(N.Inst.PlayerGui)
	return {
		step = function(current: string?, s: Instance?, t: number, still: boolean)
			p.current = current
			gui.Enabled = s ~= nil
			if s ~= nil then
				show(p, s, t, still)
			end
		end,
	}
end

return table.freeze(LiftHud)
