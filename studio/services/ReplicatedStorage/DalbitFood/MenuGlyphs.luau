--!strict
-- The MENU panel's item glyphs and tags (README section 15 "House UI kit"; MenuRows draws them in an item's row): a
-- vector shape per name of MenuData.glyphs, drawn in a GlyphSize box from Frames (never an icon), at rest as a Secondary
-- text is (Kit.Display's Led at LedDim), and an item's tag as a small ringed wordmark.
-- Each part of a shape is { x, y (its centre), w, h (its size), both shares of the box }, rot (degrees), round (UICorner's
-- share of its shorter side; 0.5 a pill or a circle) and ring (an outline GlyphWeight wide instead of a solid). `bar` is
-- GlyphWeight's share of the box. The crescent is two rings offset so they meet at one side (Frames cannot cut a moon out
-- of a disc). A name without a shape gets the plain square.
--
--   MenuGlyphs.new(deps) -> Glyphs   deps: chrome (MenuChrome), HudText, V (Kit.Food.Menu), look (Kit.Display by name),
--                                    L (MenuLayout's boxes)
--   glyphs.glyph(parent, name)       the shape `name` in a GlyphSize box at parent's left, centred on its height
--   glyphs.tag(parent, text) -> Frame   a ringed wordmark as wide as its text and RowGap either side (MenuLayout tagW)
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuGlyphs. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuGlyphs.luau in the project folder.
local MenuChrome = require("./MenuChrome")
local MenuLayout = require("./MenuLayout")

local MenuGlyphs = {}

local GLYPH_NAME, TAG_NAME = "Glyph", "Tag"

type Part = { x: number, y: number, w: number, h: number, round: number, rot: number?, ring: boolean? }

export type Deps = {
	chrome: MenuChrome.Chrome,
	HudText: MenuChrome.HudText,
	V: any,
	look: (name: string) -> any,
	L: MenuLayout.Layout,
}

export type Glyphs = {
	glyph: (parent: Instance, name: string) -> (),
	tag: (parent: Instance, text: string) -> Frame,
}

-- every shape, with `bar` GlyphWeight's share of the box
local function shapes(bar: number): { [string]: { Part } }
	return {
		grate = { -- three bars
			{ x = 0.5, y = 0.2, w = 1, h = bar, round = 0.5 },
			{ x = 0.5, y = 0.5, w = 1, h = bar, round = 0.5 },
			{ x = 0.5, y = 0.8, w = 1, h = bar, round = 0.5 },
		},
		board = { -- a serving board: a rounded slab with its hanging hole
			{ x = 0.5, y = 0.5, w = 0.95, h = 0.62, round = 0.25, ring = true },
			{ x = 0.2, y = 0.5, w = 0.14, h = 0.14, round = 0.5, ring = true },
		},
		plate = { -- a plate: a rim and a well
			{ x = 0.5, y = 0.5, w = 0.95, h = 0.95, round = 0.5, ring = true },
			{ x = 0.5, y = 0.5, w = 0.5, h = 0.5, round = 0.5, ring = true },
		},
		glass = { -- a glass and its straw
			{ x = 0.4, y = 0.58, w = 0.5, h = 0.8, round = 0.2, ring = true },
			{ x = 0.72, y = 0.3, w = bar, h = 0.55, round = 0.5, rot = 25 },
		},
		scoop = { -- a scoop: a diamond on a rest
			{ x = 0.5, y = 0.4, w = 0.55, h = 0.55, round = 0.15, rot = 45 },
			{ x = 0.5, y = 0.92, w = 0.5, h = bar, round = 0.5 },
		},
		crescent = { -- a moon: a ring and a smaller one inside it, shifted away from the horn side
			{ x = 0.5, y = 0.5, w = 0.9, h = 0.9, round = 0.5, ring = true },
			{ x = 0.64, y = 0.44, w = 0.7, h = 0.7, round = 0.5, ring = true },
		},
		bottle = { -- a soju bottle: a round-shouldered body, a neck and a cap
			{ x = 0.5, y = 0.68, w = 0.46, h = 0.58, round = 0.3, ring = true },
			{ x = 0.5, y = 0.28, w = 0.2, h = 0.34, round = 0.2, ring = true },
			{ x = 0.5, y = 0.06, w = 0.28, h = bar, round = 0.5 },
		},
		coupe = { -- a champagne coupe: a shallow bowl, a stem and a foot
			{ x = 0.5, y = 0.3, w = 0.9, h = 0.44, round = 0.5, ring = true },
			{ x = 0.5, y = 0.66, w = bar, h = 0.4, round = 0.5 },
			{ x = 0.5, y = 0.93, w = 0.5, h = bar, round = 0.5 },
		},
		lightstick = { -- a fan's lightstick: a lit head on a handle and its guard
			{ x = 0.5, y = 0.2, w = 0.5, h = 0.5, round = 0.5, ring = true },
			{ x = 0.5, y = 0.5, w = 0.5, h = bar, round = 0.5 },
			{ x = 0.5, y = 0.76, w = 0.16, h = 0.46, round = 0.5 },
		},
		pot = { -- a ttukbaegi: a wide bowl under its lid and knob
			{ x = 0.5, y = 0.62, w = 0.85, h = 0.5, round = 0.4, ring = true },
			{ x = 0.5, y = 0.34, w = 0.95, h = bar, round = 0.5 },
			{ x = 0.5, y = 0.22, w = 0.16, h = 0.16, round = 0.5 },
		},
	}
end
local SQUARE: { Part } = { { x = 0.5, y = 0.5, w = 0.6, h = 0.6, round = 0.2, ring = true } }

function MenuGlyphs.new(deps: Deps): Glyphs
	local chrome, HudText, V, L = deps.chrome, deps.HudText, deps.V, deps.L
	local glyphSize: number, glyphWeight: number, labelH: number = V.GlyphSize, V.GlyphWeight, V.LabelHeight
	local glyphColor: Color3, glyphAlpha: number = deps.look("Led"), deps.look("LedDim")
	local SHAPES = shapes(glyphWeight / glyphSize)

	local function part(box: Frame, p: Part)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(p.x, p.y)
		f.Size = UDim2.fromScale(p.w, p.h)
		f.Rotation = if p.rot ~= nil then p.rot else 0
		f.BorderSizePixel = 0
		if p.ring == true then
			f.BackgroundTransparency = 1
			local line = Instance.new("UIStroke")
			line.Thickness = glyphWeight
			line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			line.Color = glyphColor
			line.Transparency = glyphAlpha
			line.Parent = f
		else
			f.BackgroundColor3 = glyphColor
			f.BackgroundTransparency = glyphAlpha
		end
		chrome.corner(f, UDim.new(p.round, 0))
		f.Parent = box
	end

	local function glyph(parent: Instance, name: string)
		local box = chrome.frame(parent, UDim2.fromOffset(glyphSize, glyphSize), GLYPH_NAME)
		box.AnchorPoint = Vector2.new(0, 0.5)
		box.Position = UDim2.fromScale(0, 0.5)
		local found = SHAPES[name]
		local shape: { Part } = if found ~= nil then found else SQUARE
		for _, p in shape do
			part(box, p)
		end
	end

	local function tag(parent: Instance, text: string): Frame
		local f = chrome.frame(parent, UDim2.fromOffset(L.tagW(text), labelH), TAG_NAME)
		chrome.corner(f, chrome.round)
		HudText.ring(f, MenuChrome.Ring.Rest)
		chrome.label(f, text, MenuChrome.Size.Label, MenuChrome.Role.Secondary, Enum.TextXAlignment.Center)
		return f
	end

	return { glyph = glyph, tag = tag }
end

return table.freeze(MenuGlyphs)
