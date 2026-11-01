--!strict
-- The photocards' paint (phase 6b2; the living photocards): a face's nodes (CelebCardFaces.faces) made into Frames and
-- TextLabels under a parent, the thin Roblox side of the card's design, shared by the server's card (CelebCard.model's
-- SurfaceGuis) and the clients' living card (LivingCard, in the MOON album).
--
--   CelebCardPaint.paint(parent, nodes, width) -> { [string]: GuiObject }   each node as a GuiObject under parent, in
--       painting order (its ZIndex its place in the list, from `base` + 1), sized and placed in shares of the parent;
--       width is the face's width in px (a ring's thickness is a share of it). Returns the made objects by node name
--       (the last of a name), so a caller finds the screen (CelebNames.Node.Screen)
--   CelebCardPaint.enum                    Enum lookups by name (Font, TextXAlignment, NormalId), made once
-- ModuleScript at ReplicatedStorage.DalbitCeleb.CelebCardPaint. Mirror of
-- studio/services/ReplicatedStorage/DalbitCeleb/CelebCardPaint.luau in the project folder.
local CelebCardFaces = require("./CelebCardFaces")

local CelebCardPaint = {}

type Node = CelebCardFaces.Node

local function byName<T>(items: { T }, name: (T) -> string): { [string]: T }
	local out: { [string]: T } = {}
	for _, item in items do
		out[name(item)] = item
	end
	return table.freeze(out)
end

CelebCardPaint.enum = table.freeze({
	Font = byName(Enum.Font:GetEnumItems(), function(e: Enum.Font): string
		return e.Name
	end),
	TextXAlignment = byName(Enum.TextXAlignment:GetEnumItems(), function(e: Enum.TextXAlignment): string
		return e.Name
	end),
	NormalId = byName(Enum.NormalId:GetEnumItems(), function(e: Enum.NormalId): string
		return e.Name
	end),
})

local ENUM = CelebCardPaint.enum
local CLASS = CelebCardFaces.Class

local function label(n: Node): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text = if n.text ~= nil then n.text else ""
	local font = if n.font ~= nil then ENUM.Font[n.font] else nil
	if font ~= nil then
		t.Font = font
	else
		warn("CelebCardPaint: no font " .. tostring(n.font) .. " for " .. n.name .. "; the default font shows")
	end
	if n.ink ~= nil then
		t.TextColor3 = n.ink
	end
	t.TextTransparency = if n.alpha ~= nil then n.alpha else 0
	t.TextScaled = true
	local align = if n.align ~= nil then ENUM.TextXAlignment[n.align] else nil
	if align ~= nil then
		t.TextXAlignment = align
	end
	return t
end

local function frame(n: Node): Frame
	local f = Instance.new("Frame")
	if n.color ~= nil then
		f.BackgroundColor3 = n.color
	end
	f.BackgroundTransparency = if n.alpha ~= nil then n.alpha else 0
	if n.corner ~= nil then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(n.corner, 0)
		c.Parent = f
	end
	local g = n.gradient
	if g ~= nil then
		local stops = {}
		for k, colour in g.stops do
			table.insert(stops, ColorSequenceKeypoint.new((k - 1) / (#g.stops - 1), colour))
		end
		local u = Instance.new("UIGradient")
		u.Color = ColorSequence.new(stops)
		u.Rotation = g.rotation
		u.Parent = f
	end
	return f
end

function CelebCardPaint.paint(parent: Instance, nodes: { Node }, width: number, base: number?): { [string]: GuiObject }
	local made: { [string]: GuiObject } = {}
	local z0 = if base ~= nil then base else 0
	for i, n in nodes do
		local g: GuiObject = if n.class == CLASS.Text then label(n) else frame(n)
		local ring = n.ring
		if ring ~= nil then
			local s = Instance.new("UIStroke")
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Color = ring.color
			s.Thickness = ring.width * width
			s.Parent = g
		end
		g.Name = n.name
		g.BorderSizePixel = 0
		g.Position = UDim2.fromScale(n.pos[1], n.pos[2])
		g.Size = UDim2.fromScale(n.size[1], n.size[2])
		local anchor = n.anchor
		if anchor ~= nil then
			g.AnchorPoint = Vector2.new(anchor[1], anchor[2])
		end
		g.Rotation = if n.rotation ~= nil then n.rotation else 0
		g.ZIndex = z0 + i
		g.Parent = parent
		made[n.name] = g
	end
	return made
end

return table.freeze(CelebCardPaint)
