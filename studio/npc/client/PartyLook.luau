--!strict
-- The party HUD's and the DESK panel's drawing kit (PartyHud, DeskPanel): the HUD spec's components they use
-- (docs/ui-spec/moonlight-hud/docs/design-system.md section 5), every text through HudText. It is the one seam to the
-- shared HUD components (docs/detail-notes/36/hud-components.md): each function has the shape of its HudChips, HudIcons
-- or HudLines counterpart and PartyNames keys its names as HudNames does, so moving onto them is one change here per
-- function. The chevron has no shared counterpart (the spec's icon set has none) and stays here.
--   PartyLook.chip(parent, opts) -> Chip         HudChips.chip: opts text?, icon? (a PartyNames.Icon name, drawn S
--       before the words), kind? (PartyNames.ChipKind; default Chip), state? (PartyNames.State; default Rest), width?
--       (px the words may take with the icon, for a Footer or Cancel chip whose width its parent sets). Chip: a pill
--       ChipHeight tall, its words centred; RowAction is RowActionWidth wide, Footer and Cancel fill their parent's
--       width, Chip fits its words. Cancel is the grey fill (Led at CancelFillTransparency, its ring the same) with
--       its words at full strength. Rest: ring and words at rest; Lit: both full; Unavailable: both Disabled, and the
--       chip takes no press (Active off). The caller connects chip.root.Activated, in its own lifetime's Scope.
--   PartyLook.state(chip, state)                  HudChips.state
--   PartyLook.text(chip, text)                    HudChips.text
--   PartyLook.pair(parent, a, b, width) -> (Chip, Chip, Frame)   HudChips.pair: two chips in equal halves RowGap apart
--       across width px (a row ChipHeight tall)
--   PartyLook.icon(parent, name, size, role) -> Frame   HudIcons.new: a square Frame of the size (PartyNames.IconSize)
--       holding the glyph's strokes (IconStroke on the spec's 24 grid, scaled) in a HudText role's colour
--   PartyLook.tint(icon, role)                    HudIcons.tint
--   PartyLook.rule(parent, width) -> Frame        HudLines.rule: a Hairline at RuleTransparency
--   PartyLook.brassLabel(parent, words, icon, height) -> Frame   the in-world label (design-system 5.17): glass at
--       LabelGlassTransparency in a Hairline brass frame (Kit.Food.Place.FrameColor), CornerRadius, the icon S then
--       the words, centred; height design px tall, as wide as its parent
--   PartyLook.chevron(parent, colour) -> Frame    the marker's chevron pointing down, Kit.Party.ChevronWidth by
--       ChevronHeight design px, its line ChevronStroke
--   PartyLook.LOOK                                the Kit.Display values this kit reads by name (below)
-- Values: Kit.Display; Kit.Party (the chevron); Kit.Food.Place.FrameColor (the brass). Values the spec draws that
-- Kit.Display doesn't name yet sit in PENDING under b5's names, the one place that names them.
-- Types: Chip.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.PartyLook. Mirror of studio/npc/client/PartyLook.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local HudLayout = require(ReplicatedStorage.DalbitShared.HudLayout)
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)
local PartyNames = require("./PartyNames")
local PartyLayout = require("./PartyLayout")

local D, P = Kit.Display, Kit.Party
local STATE, KIND, ICON, SIZE, INST =
	PartyNames.State, PartyNames.ChipKind, PartyNames.Icon, PartyNames.IconSize, PartyNames.Inst
local ROLE, RING = HudText.Role, HudText.RingRole

-- pending Kit.Display names from b5 (brief 36 order of work 1): the HUD spec's values under the names b5 settled,
-- read from Kit.Display once they land there
local PENDING = table.freeze({
	RowActionWidth = 120, -- pending Kit.Display name from b5: a row action's width
	CancelFillTransparency = 0.84, -- pending Kit.Display name from b5: the cancel fill and border (Led at 16%)
	RuleTransparency = 0.82, -- pending Kit.Display name from b5: a divider (Led at 18%)
	Hairline = 1, -- pending Kit.Display name from b5: a divider's and a brass frame's line
	LabelGlassTransparency = 0.1, -- pending Kit.Display name from b5: an in-world label's glass (90%)
	IconSmall = 18, -- pending Kit.Display name from b5: the small icon
	IconMedium = 22, -- pending Kit.Display name from b5: the medium icon
	IconStroke = 1.6, -- pending Kit.Display name from b5: an icon's line on its grid
})

local PartyLook = {}
PartyLook.LOOK = PENDING

-- the spec's icon grid: every glyph's coordinates are on a 24 unit square
local ICON_GRID = 24

-- a glyph: straight strokes (x1, y1, x2, y2; a zero-length one is a dot) and rings (cx, cy, rx, ry, top: only the
-- upper half drawn), on the icon grid; the spec's ICONS (source/generator/kit.py)
type Ring = { cx: number, cy: number, rx: number, ry: number, top: boolean }
type Shape = { lines: { { number } }, rings: { Ring } }
local SHAPES: { [string]: Shape } = {
	[ICON.user] = {
		lines = {},
		rings = {
			{ cx = 12, cy = 8.2, rx = 3.6, ry = 3.6, top = false },
			{ cx = 12, cy = 20, rx = 7, ry = 7, top = true },
		},
	},
	[ICON.table] = {
		lines = { { 5, 12, 5, 19 }, { 19, 12, 19, 19 }, { 12, 13.5, 12, 19.5 } },
		rings = { { cx = 12, cy = 10, rx = 8.5, ry = 3.5, top = false } },
	},
	[ICON.door] = {
		lines = {
			{ 6.5, 21, 6.5, 3.5 },
			{ 6.5, 3.5, 17.5, 3.5 },
			{ 17.5, 3.5, 17.5, 21 },
			{ 4, 21, 20, 21 },
			{ 14.4, 12.2, 14.4, 12.2 },
		},
		rings = {},
	},
}
local SIZES: { [string]: number } = { [SIZE.S] = PENDING.IconSmall, [SIZE.M] = PENDING.IconMedium }
-- the chevron: two strokes on its own ChevronWidth by ChevronHeight grid, a stroke's half in from its edges
local CHEVRON: { { number } } = {
	{ P.ChevronStroke, P.ChevronStroke, P.ChevronWidth / 2, P.ChevronHeight - P.ChevronStroke },
	{ P.ChevronWidth / 2, P.ChevronHeight - P.ChevronStroke, P.ChevronWidth - P.ChevronStroke, P.ChevronStroke },
}

-- a HudText role's colour and transparency
local function roleLook(role: string): (Color3, number)
	if role == ROLE.Secondary then
		return D.TextSecondary, D.TextSecondaryTransparency
	elseif role == ROLE.Disabled then
		return D.TextDisabled, D.TextDisabledTransparency
	end
	return D.TextPrimary, D.TextPrimaryTransparency
end

local function clear(parent: Instance, name: string, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Parent = parent
	return f
end

-- a line round a frame's border (never round text)
local function stroke(parent: Instance, thickness: number, colour: Color3, alpha: number): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Thickness = thickness
	s.Color = colour
	s.Transparency = alpha
	s.Parent = parent
	return s
end

-- one straight stroke, round ended, `scale` px per grid unit
local function bar(parent: Instance, l: { number }, scale: number, width: number, colour: Color3, alpha: number)
	local seg = PartyLayout.segment(l[1], l[2], l[3], l[4], scale)
	local f = Instance.new("Frame")
	f.Name = INST.Bar
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(seg.x, seg.y)
	f.Size = UDim2.fromOffset(seg.length + width, width)
	f.Rotation = seg.rotation
	f.BackgroundColor3 = colour
	f.BackgroundTransparency = alpha
	f.BorderSizePixel = 0
	HudLayout.corner(f, UDim.new(0.5, 0))
	f.Parent = parent
end

-- one ring (an ellipse drawn as a rounded frame), its line centred on the path; its upper half only when `top`
local function ring(parent: Instance, r: Ring, scale: number, width: number, colour: Color3, alpha: number)
	local holder: Instance = parent
	local cx, cy = r.cx * scale, r.cy * scale
	if r.top then
		local clip = clear(parent, INST.Clip, UDim2.fromOffset(2 * r.rx * scale + 2 * width, r.ry * scale + width))
		clip.Position = UDim2.fromOffset(cx - r.rx * scale - width, cy - r.ry * scale - width)
		clip.ClipsDescendants = true
		holder = clip
		cx, cy = r.rx * scale + width, r.ry * scale + width
	end
	local f = clear(holder, INST.Ring, UDim2.fromOffset(2 * r.rx * scale - width, 2 * r.ry * scale - width))
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(cx, cy)
	HudLayout.corner(f, UDim.new(0.5, 0))
	stroke(f, width, colour, alpha)
end

function PartyLook.icon(parent: Instance, name: string, size: string, role: string): Frame
	local shape, px = SHAPES[name], SIZES[size]
	assert(shape ~= nil and px ~= nil, "PartyLook.icon: no icon " .. tostring(name) .. " at " .. tostring(size))
	local colour, alpha = roleLook(role)
	local scale = px / ICON_GRID
	local width = PENDING.IconStroke * scale
	local root = clear(parent, INST.Glyph, UDim2.fromOffset(px, px))
	for _, l in shape.lines do
		bar(root, l, scale, width, colour, alpha)
	end
	for _, r in shape.rings do
		ring(root, r, scale, width, colour, alpha)
	end
	return root
end

function PartyLook.tint(icon: Frame, role: string)
	local colour, alpha = roleLook(role)
	for _, d in icon:GetDescendants() do
		if d:IsA("UIStroke") then
			d.Color = colour
			d.Transparency = alpha
		elseif d:IsA("Frame") and d.Name == INST.Bar then
			d.BackgroundColor3 = colour
			d.BackgroundTransparency = alpha
		end
	end
end

function PartyLook.chevron(parent: Instance, colour: Color3): Frame
	local root = clear(parent, INST.Chevron, UDim2.fromOffset(P.ChevronWidth, P.ChevronHeight))
	for _, l in CHEVRON do
		bar(root, l, 1, P.ChevronStroke, colour, 0)
	end
	return root
end

function PartyLook.rule(parent: Instance, width: number): Frame
	local f = Instance.new("Frame")
	f.Name = INST.Rule
	f.Size = UDim2.fromOffset(width, PENDING.Hairline)
	f.BackgroundColor3 = D.Led
	f.BackgroundTransparency = PENDING.RuleTransparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- ---------------------------------------------------------------- chips
export type Chip = {
	root: TextButton,
	ring: UIStroke,
	words: TextLabel,
	icon: Frame?,
	kind: string,
	room: number?, -- px the words may take beside the icon (nil: their own width)
}

-- the words' and the icon's width in the chip: the words as measured, cut to the room left
local function fitWords(chip: Chip, text: string)
	local w = HudText.width(text, HudText.Size.Chip)
	if chip.room ~= nil then
		w = math.min(w, chip.room)
	end
	chip.words.Size = UDim2.new(0, math.ceil(w), 1, 0)
	HudText.text(chip.words, text)
end

function PartyLook.state(chip: Chip, state: string)
	local cancel = chip.kind == KIND.Cancel
	local text = if state == STATE.Unavailable
		then ROLE.Disabled
		elseif state == STATE.Lit or cancel then ROLE.Primary
		else ROLE.Secondary
	HudText.role(chip.words, text)
	if chip.icon ~= nil then
		PartyLook.tint(chip.icon, text)
	end
	if cancel then
		chip.ring.Color = D.Led
		chip.ring.Transparency = PENDING.CancelFillTransparency
	else
		HudText.ringRole(
			chip.ring,
			if state == STATE.Unavailable then RING.Disabled elseif state == STATE.Lit then RING.Lit else RING.Rest
		)
	end
	chip.root.Active = state ~= STATE.Unavailable
end

function PartyLook.text(chip: Chip, text: string)
	fitWords(chip, text)
	if chip.kind == KIND.Chip then
		local iconW = if chip.icon ~= nil then chip.icon.Size.X.Offset + D.RowGap else 0
		chip.root.Size = UDim2.fromOffset(
			PartyLayout.units(chip.words.Size.X.Offset + iconW + 2 * D.ChipPaddingX, D.Unit),
			D.ChipHeight
		)
	end
end

export type ChipOptions = { text: string?, icon: string?, kind: string?, state: string?, width: number? }

function PartyLook.chip(parent: Instance, opts: ChipOptions): Chip
	local kind = if opts.kind ~= nil then opts.kind else KIND.Chip
	local button: TextButton = HudText.new("TextButton", nil, { text = "" })
	button.Size = if kind == KIND.RowAction
		then UDim2.fromOffset(PENDING.RowActionWidth, D.ChipHeight)
		else UDim2.new(1, 0, 0, D.ChipHeight)
	button.BorderSizePixel = 0
	if kind == KIND.Cancel then
		button.BackgroundColor3 = D.Led
		button.BackgroundTransparency = PENDING.CancelFillTransparency
	else
		button.BackgroundColor3 = D.Button
		button.BackgroundTransparency = D.ButtonTransparency
	end
	HudLayout.corner(button, UDim.new(0.5, 0))
	local inset = if kind == KIND.Chip then D.ChipPaddingX else D.SectionGap
	HudLayout.pad(button, inset, 0)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, D.RowGap)
	row.Parent = button
	local icon: Frame? = nil
	if opts.icon ~= nil then
		local glyph = PartyLook.icon(button, opts.icon, SIZE.S, ROLE.Secondary)
		glyph.LayoutOrder = 1
		icon = glyph
	end
	local words: TextLabel = HudText.new("TextLabel", button, { text = "", size = HudText.Size.Chip })
	words.LayoutOrder = 2
	words.TextTruncate = Enum.TextTruncate.AtEnd
	local width = if kind == KIND.RowAction then PENDING.RowActionWidth else opts.width
	local room = if width ~= nil then width - 2 * inset - (if icon ~= nil then SIZES[SIZE.S] + D.RowGap else 0) else nil
	local chip: Chip =
		{ root = button, ring = HudText.ring(button, RING.Rest), words = words, icon = icon, kind = kind, room = room }
	PartyLook.text(chip, if opts.text ~= nil then opts.text else "")
	PartyLook.state(chip, if opts.state ~= nil then opts.state else STATE.Rest)
	button.Parent = parent
	return chip
end

function PartyLook.pair(parent: Instance, a: ChipOptions, b: ChipOptions, width: number): (Chip, Chip, Frame)
	local row = clear(parent, INST.Buttons, UDim2.fromOffset(width, D.ChipHeight))
	local half = PartyLayout.halves(width, D.RowGap)
	local function place(opts: ChipOptions, x: number): Chip
		local chip = PartyLook.chip(row, {
			text = opts.text,
			icon = opts.icon,
			kind = opts.kind,
			state = opts.state,
			width = half,
		})
		chip.root.Size = UDim2.fromOffset(half, D.ChipHeight)
		chip.root.Position = UDim2.fromOffset(x, 0)
		return chip
	end
	return place(a, 0), place(b, half + D.RowGap), row
end

-- ---------------------------------------------------------------- the in-world label
function PartyLook.brassLabel(parent: Instance, words: string, icon: string, height: number): Frame
	local box = clear(parent, INST.Canvas, UDim2.new(1, 0, 0, height))
	local edge = HudText.plate(box, HudText.PlateRole.Panel)
	box.BackgroundTransparency = PENDING.LabelGlassTransparency
	edge.Color = Kit.Food.Place.FrameColor
	edge.Transparency = 0
	edge.Thickness = PENDING.Hairline
	HudLayout.corner(box, UDim.new(0, D.CornerRadius))
	HudLayout.pad(box, D.SectionGap, 0)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, D.RowGap)
	row.Parent = box
	PartyLook.icon(box, icon, SIZE.S, ROLE.Primary).LayoutOrder = 1
	local text: TextLabel = HudText.new("TextLabel", box, { text = words, size = HudText.Size.Chip })
	text.LayoutOrder = 2
	text.Size = UDim2.new(0, math.ceil(HudText.width(words, HudText.Size.Chip)), 1, 0)
	return box
end

return table.freeze(PartyLook)
