--!strict
-- Rail-only silhouettes traced from the approved board (docs/ui-spec/88/index.dc.html,
-- paths). Keep existing icon names for clients and other uses of HudIcons.
local Shapes = require("./HudIconShapes")
local Name = Shapes.Name

local function glyph(lines: { Shapes.Line }, rings: { Shapes.Ring }?): Shapes.Glyph
	return table.freeze({ lines = lines, rings = rings or {}, dots = {}, rects = {} })
end

local art: { [string]: Shapes.Glyph } = {
	[Name.gear] = glyph({
		{ 3, 6, 6, 6 },
		{ 10, 6, 21, 6 },
		{ 3, 12, 14, 12 },
		{ 18, 12, 21, 12 },
		{ 3, 18, 8, 18 },
		{ 12, 18, 21, 18 },
	}, { { 8, 6, 2 }, { 16, 12, 2 }, { 10, 18, 2 } }),
	[Name.note] = glyph({
		{ 2, 10, 2, 14 },
		{ 6, 6, 6, 18 },
		{ 10, 9, 10, 15 },
		{ 14, 3, 14, 21 },
		{ 18, 7, 18, 17 },
		{ 22, 10, 22, 14 },
	}),
	[Name.wave] = glyph({
		{ 8, 14, 10, 16 },
		{ 10, 16, 12, 16.5 },
		{ 12, 16.5, 14, 16 },
		{ 14, 16, 16, 14 },
		{ 9, 9, 9, 10 },
		{ 15, 9, 15, 10 },
	}, { { 12, 12, 9 } }),
	-- Equal steps along the shield's mirrored quadratic curves. The check is a separate path.
	[Name.badge] = glyph({
		{ 12, 2, 20, 6 },
		{ 20, 6, 20, 12 },
		{ 20, 12, 19.5, 14.875 },
		{ 19.5, 14.875, 18, 17.5 },
		{ 18, 17.5, 15.5, 19.875 },
		{ 15.5, 19.875, 12, 22 },
		{ 12, 22, 8.5, 19.875 },
		{ 8.5, 19.875, 6, 17.5 },
		{ 6, 17.5, 4.5, 14.875 },
		{ 4.5, 14.875, 4, 12 },
		{ 4, 12, 4, 6 },
		{ 4, 6, 12, 2 },
		{ 8, 12, 11, 15 },
		{ 11, 15, 16, 9 },
	}),
	-- Equal-angle samples of the board's two circular arcs, sharing both crescent tips.
	[Name.moon] = glyph({
		{ 20.7, 14.8, 17.38, 15.32 },
		{ 17.38, 15.32, 14.09, 14.58 },
		{ 14.09, 14.58, 11.31, 12.69 },
		{ 11.31, 12.69, 9.42, 9.91 },
		{ 9.42, 9.91, 8.68, 6.62 },
		{ 8.68, 6.62, 9.2, 3.3 },
		{ 9.2, 3.3, 6.12, 5.16 },
		{ 6.12, 5.16, 4.02, 8.08 },
		{ 4.02, 8.08, 3.22, 11.6 },
		{ 3.22, 11.6, 3.87, 15.14 },
		{ 3.87, 15.14, 5.86, 18.14 },
		{ 5.86, 18.14, 8.86, 20.13 },
		{ 8.86, 20.13, 12.4, 20.78 },
		{ 12.4, 20.78, 15.92, 19.98 },
		{ 15.92, 19.98, 18.84, 17.88 },
		{ 18.84, 17.88, 20.7, 14.8 },
		{ 17, 2, 17, 8 },
		{ 14, 5, 20, 5 },
	}),
}
return table.freeze({ Decks = Name.deck, Dance = Name.note, Art = table.freeze(art) })
