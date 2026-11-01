--!strict
-- The party marker's own drawing (PartyHud): the two pieces the shared HUD components (docs/detail-notes/36/
-- hud-components.md) have no counterpart for. The chips, icons and rule the party HUD and the DESK panel show are
-- HudChips', HudIcons' and HudLines'.
--   PartyLook.brassLabel(parent, words, icon, height) -> Frame   the in-world label (design-system 5.17): glass at
--       LabelGlassTransparency in a Hairline brass frame (LabelFrame), CornerRadius, the HudIcons glyph `icon` at
--       IconSize.S then the words in the world face (HudText.Face.World), centred; height design px tall, as wide as
--       its parent
--   PartyLook.chevron(parent, colour) -> Frame    the marker's chevron pointing down (the spec's icon set has none),
--       Kit.Party.ChevronWidth by ChevronHeight design px, its line ChevronStroke, round ended
-- Values: Kit.Display (LabelGlassTransparency, LabelFrame, Hairline, CornerRadius and the spacing system); Kit.Party
-- (the chevron).
-- ModuleScript at ReplicatedStorage.DalbitNpcs.PartyLook. Mirror of studio/npc/client/PartyLook.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local HudLayout = require(ReplicatedStorage.DalbitShared.HudLayout)
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)
local HudIcons = require(ReplicatedStorage.DalbitPlayer.HudIcons)
local HudNames = require(ReplicatedStorage.DalbitPlayer.HudNames)
local PartyNames = require("./PartyNames")
local PartyLayout = require("./PartyLayout")

local D, P = Kit.Display, Kit.Party
local INST = PartyNames.Inst

local PartyLook = {}

-- the chevron: two strokes on its own ChevronWidth by ChevronHeight grid, a stroke's half in from its edges
local CHEVRON: { { number } } = {
	{ P.ChevronStroke, P.ChevronStroke, P.ChevronWidth / 2, P.ChevronHeight - P.ChevronStroke },
	{ P.ChevronWidth / 2, P.ChevronHeight - P.ChevronStroke, P.ChevronWidth - P.ChevronStroke, P.ChevronStroke },
}

local function clear(parent: Instance, name: string, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Parent = parent
	return f
end

-- one straight stroke from (x1, y1) to (x2, y2) in px, `width` thick, round ended
local function bar(parent: Instance, l: { number }, width: number, colour: Color3)
	local seg = PartyLayout.segment(l[1], l[2], l[3], l[4], 1)
	local f = Instance.new("Frame")
	f.Name = INST.Bar
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(seg.x, seg.y)
	f.Size = UDim2.fromOffset(seg.length + width, width)
	f.Rotation = seg.rotation
	f.BackgroundColor3 = colour
	f.BackgroundTransparency = 0
	f.BorderSizePixel = 0
	HudLayout.corner(f, UDim.new(0.5, 0))
	f.Parent = parent
end

function PartyLook.chevron(parent: Instance, colour: Color3): Frame
	local root = clear(parent, INST.Chevron, UDim2.fromOffset(P.ChevronWidth, P.ChevronHeight))
	for _, l in CHEVRON do
		bar(root, l, P.ChevronStroke, colour)
	end
	return root
end

function PartyLook.brassLabel(parent: Instance, words: string, icon: string, height: number): Frame
	local box = clear(parent, INST.Canvas, UDim2.new(1, 0, 0, height))
	local edge = HudText.plate(box, HudText.PlateRole.Panel)
	box.BackgroundTransparency = D.LabelGlassTransparency
	edge.Color = D.LabelFrame
	edge.Transparency = 0
	edge.Thickness = D.Hairline
	HudLayout.corner(box, UDim.new(0, D.CornerRadius))
	HudLayout.pad(box, D.SectionGap, 0)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, D.RowGap)
	row.Parent = box
	HudIcons.new(box, icon, { size = HudNames.IconSize.S, role = HudText.Role.Primary }).LayoutOrder = 1
	local face: HudText.Face = HudText.Face.World
	local text: TextLabel = HudText.new("TextLabel", box, { text = words, size = HudText.Size.Chip, face = face })
	text.LayoutOrder = 2
	text.Size = UDim2.new(0, math.ceil(HudText.width(words, HudText.Size.Chip, nil, face)), 1, 0)
	return box
end

return table.freeze(PartyLook)
