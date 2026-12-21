--!strict
-- The HUD's drawn icons (docs/detail-notes/36/hud-components.md, "HudIcons"; brief 36, answer 4: GUI shapes, no images):
-- each of the spec's glyphs (HudIconShapes, generated from its ICONS) drawn as child Frames of one square Frame, its
-- strokes Kit.Display.IconStroke on the glyph's grid, scaled to the icon's size, never thinner than Kit.Display.Hairline.
--   - a line segment: a Frame as long as the segment plus one stroke and one stroke thick, turned about its centre,
--     fully round (round caps; consecutive segments overlap at their ends, so joins are round too);
--   - a dot: a round Frame one stroke across;
--   - a ring or a rect: a clear Frame one stroke smaller than the shape with a UIStroke one stroke wide drawn outside
--     its border (UIStroke's default), so the stroke lies centred on the shape's line as the spec's SVG strokes do;
--     fully round or at the rect's corner radius less half a stroke, a rect turned about its centre.
-- A look is a text role (HudText.Role: Kit.Display's Text<Role> colour and Text<Role>Transparency) or a colour and a
-- transparency; segments and dots take it as their background, rings and rects on their UIStroke.
-- API:
--   HudIcons.Name.<glyph>: the glyph names (HudIconShapes.Name).
--   HudIcons.new(parent, name, opts?) -> Frame: the icon, its Name the glyph's, its Size the icon's px square (you set
--     Position, AnchorPoint and LayoutOrder). opts (all optional): size (a HudNames.IconSize or a px number; default
--     HudNames.IconSize.Default), role (a HudText.Role; default Primary), or color with transparency (both together,
--     in place of role). An unknown glyph, size or role, or a color without a transparency (or the reverse), is an error.
--   HudIcons.tint(icon, look, transparencyOrTween?, tween?): a new look on an icon HudIcons.new made, faded over a
--     TweenInfo when given: tint(icon, role, tween?) or tint(icon, color, transparency, tween?).
-- Shapes are data only (HudIconShapes, never hand-edited: tools/rs/bin/hudicons regenerates it from the spec).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudIcons. Mirror of studio/player/client/HudIcons.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local HudIconShapes = require("./HudIconShapes")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")

local HudIcons = {}

HudIcons.Name = HudIconShapes.Name

-- the child Frames' names (tint finds its pieces by them) and a ring's or rect's UIStroke
HudIcons.Child = table.freeze({
	Segment = "Segment",
	Dot = "Dot",
	Ring = "Ring",
	Rect = "Rect",
	Stroke = "Stroke",
})
local CHILD = HudIcons.Child

export type Options = {
	glyph: HudIconShapes.Glyph?, -- component-specific art on the same optical grid
	size: (HudNames.IconSize | number)?,
	role: string?,
	color: Color3?,
	transparency: number?,
}

local ROLES: { [string]: boolean } = {}
for _, role in HudText.Role do
	ROLES[role] = true
end
table.freeze(ROLES)

local CENTRE = Vector2.new(0.5, 0.5)

local function roleLook(role: string): (Color3, number)
	if ROLES[role] ~= true then
		error("HudIcons: no text role " .. tostring(role))
	end
	return HudLook.textLook(role)
end

-- opts' look: its colour and transparency, or its role's (Primary when it names neither)
local function optsLook(opts: Options): (Color3, number)
	if opts.color ~= nil or opts.transparency ~= nil then
		if opts.color == nil or opts.transparency == nil then
			error("HudIcons: color and transparency go together")
		end
		return opts.color, opts.transparency
	end
	return roleLook(if opts.role ~= nil then opts.role else HudText.Role.Primary)
end

-- a clear or filled Frame centred at (x, y) px, w x h px, turned rot degrees
local function piece(
	parent: Frame,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	rot: number,
	side: number?
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = CENTRE
	if side ~= nil and side > 0 then
		f.Position = UDim2.fromScale(x / side, y / side)
		f.Size = UDim2.fromScale(w / side, h / side)
	else
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, h)
	end
	f.Rotation = rot
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Parent = parent
	return f
end

local function fill(f: Frame, colour: Color3, transparency: number)
	f.BackgroundColor3 = colour
	f.BackgroundTransparency = transparency
end

local function outline(f: Frame, colour: Color3, transparency: number, stroke: number)
	local s = HudLook.stroke(f, colour, transparency, stroke)
	s.Name = CHILD.Stroke
end

local function draw(
	root: Frame,
	glyph: HudIconShapes.Glyph,
	scale: number,
	colour: Color3,
	transparency: number,
	optical: boolean
)
	local stroke = math.max(HudLook.number(HudLook.Name.Hairline), HudLook.number(HudLook.Name.IconStroke) * scale)
	-- Rail and header paths have fractional centres. Use relative dimensions so integer
	-- offsets cannot shorten a diagonal or shift a join. Give each line a whole-pixel weight.
	local weight = if optical then math.ceil(stroke) else stroke
	local side = if optical then HudIconShapes.Grid * scale else nil
	for _, l in glyph.lines do
		local dx, dy = (l[3] - l[1]) * scale, (l[4] - l[2]) * scale
		local x, y = (l[1] + l[3]) / 2 * scale, (l[2] + l[4]) / 2 * scale
		local len = math.sqrt(dx * dx + dy * dy)
		local f = piece(root, CHILD.Segment, x, y, len + weight, weight, math.deg(math.atan2(dy, dx)), side)
		fill(f, colour, transparency)
		HudLook.corner(f)
	end
	for _, d in glyph.dots do
		local f = piece(root, CHILD.Dot, d[1] * scale, d[2] * scale, stroke, stroke, 0)
		fill(f, colour, transparency)
		HudLook.corner(f)
	end
	for _, r in glyph.rings do
		local across = math.max(0, 2 * r[3] * scale - stroke)
		local f = piece(root, CHILD.Ring, r[1] * scale, r[2] * scale, across, across, 0)
		outline(f, colour, transparency, stroke)
		HudLook.corner(f)
	end
	for _, r in glyph.rects do
		local x, y = (r[1] + r[3] / 2) * scale, (r[2] + r[4] / 2) * scale
		local w, h = math.max(0, r[3] * scale - stroke), math.max(0, r[4] * scale - stroke)
		local f = piece(root, CHILD.Rect, x, y, w, h, r[6])
		outline(f, colour, transparency, stroke)
		HudLook.corner(f, math.max(0, r[5] * scale - stroke / 2))
	end
end

function HudIcons.new(parent: Instance, name: string, opts: Options?): Frame
	local o: Options = if opts ~= nil then opts else {}
	local glyph = if o.glyph ~= nil then o.glyph else HudIconShapes.Glyphs[name]
	if glyph == nil then
		error("HudIcons: no glyph " .. tostring(name))
	end
	local px = HudLook.iconPx(if o.size ~= nil then o.size else HudNames.IconSize.Default)
	local colour, transparency = optsLook(o)
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = UDim2.fromOffset(px, px)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	draw(root, glyph, px / HudIconShapes.Grid, colour, transparency, o.glyph ~= nil)
	root.Parent = parent
	return root
end

-- a look from tint's arguments: a colour and its transparency, or a role's, and the TweenInfo to fade over
local function tintLook(
	look: string | Color3,
	transparencyOrTween: (number | TweenInfo)?,
	tween: TweenInfo?
): (Color3, number, TweenInfo?)
	if typeof(look) == "Color3" then
		if typeof(transparencyOrTween) ~= "number" then
			error("HudIcons.tint: a colour needs a transparency")
		end
		return look, transparencyOrTween, tween
	end
	if typeof(transparencyOrTween) == "number" then
		error("HudIcons.tint: a role takes no transparency")
	end
	local colour, transparency = roleLook(look)
	return colour, transparency, if typeof(transparencyOrTween) == "TweenInfo" then transparencyOrTween else tween
end

local function tintFill(f: Frame, colour: Color3, transparency: number, fade: TweenInfo?)
	if fade ~= nil then
		TweenService:Create(f, fade, { BackgroundColor3 = colour, BackgroundTransparency = transparency }):Play()
	else
		fill(f, colour, transparency)
	end
end

local function tintStroke(s: UIStroke, colour: Color3, transparency: number, fade: TweenInfo?)
	if fade ~= nil then
		TweenService:Create(s, fade, { Color = colour, Transparency = transparency }):Play()
	else
		s.Color = colour
		s.Transparency = transparency
	end
end

function HudIcons.tint(
	icon: Frame,
	look: string | Color3,
	transparencyOrTween: (number | TweenInfo)?,
	tween: TweenInfo?
)
	local colour, transparency, fade = tintLook(look, transparencyOrTween, tween)
	for _, child in icon:GetChildren() do
		if not child:IsA("Frame") then
			continue
		end
		if child.Name == CHILD.Segment or child.Name == CHILD.Dot then
			tintFill(child, colour, transparency, fade)
		elseif child.Name == CHILD.Ring or child.Name == CHILD.Rect then
			local s = child:FindFirstChild(CHILD.Stroke)
			if s ~= nil and s:IsA("UIStroke") then
				tintStroke(s, colour, transparency, fade)
			end
		end
	end
end

return table.freeze(HudIcons)
