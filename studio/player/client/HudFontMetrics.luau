--!strict
-- The HUD face's real text metrics (brief 61 item 186.2): the one owner of how wide a screen text is in
-- Kit.Display.HudFont at HudFontWeight when TextService can't say (offline, or a measure that failed), so every width
-- estimate reads the engine's own advances rather than a copied share of the font.
-- Measured 2026-11-11 in MOONLIGHT (placeId 104997607967276), Edit mode, Roblox Studio 0.747.0.7471481, with
-- TextService:GetTextBoundsAsync on a GetTextBoundsParams of Font.new(HudFont, Enum.FontWeight.Medium,
-- Enum.FontStyle.Normal) at each size, Width 100000: a character's advance is the width of ten of it in a row over
-- ten, to one decimal; a size's line height is the height of "H". Every printable ASCII character (codes FIRST to
-- LAST) at each Kit text size and at REFERENCE.
-- Keyed to Kit.Display at the read (Key): HudFont rbxasset://fonts/families/Montserrat.json, HudFontWeight Medium,
-- TitleTextSize 56, MessageTextSize 18, ChipTextSize 14, LabelTextSize 12, ControlTextSize 24 (every tier's size,
-- TextTiers -> Tier<Name>Size -> <Size>TextSize). This module is data: a change to the font, its weight or a text size
-- needs a new Studio read of the same kind, written over the rows and Key (studio/player/tests/hud_font_metrics.luau
-- fails until it is).
-- API:
--   HudFontMetrics.FIRST, HudFontMetrics.LAST   the character codes the rows hold (printable ASCII)
--   HudFontMetrics.REFERENCE                    the size whose row a size without its own row scales from
--   HudFontMetrics.Key                          { HudFont, HudFontWeight, Sizes = { [size name]: px } }: the
--                                               Kit.Display values the rows were read at
--   HudFontMetrics.Sizes[px]                    a Row: Height (its line height, px), Advance (px, by character:
--                                               Advance[code - FIRST + 1]) and Widest (its widest capital's advance)
--   HudFontMetrics.width(text, px) -> number    `text`'s one-row width at text size `px`: the sum of its characters'
--     advances in px's row, or in REFERENCE's scaled by px / REFERENCE when px has no row. A character outside FIRST to
--     LAST (an accent, a symbol, a Hangul syllable) counts as the row's widest capital, an allowance on the wide side.
--     `text` as written (pass it in the case it shows in); UTF-8, read byte by byte when it isn't valid UTF-8. Never
--     raises.
-- Pure: no Roblox API. ModuleScript at ReplicatedStorage.DalbitPlayer.HudFontMetrics. Mirror of
-- studio/player/client/HudFontMetrics.luau in the project folder.
local HudFontMetrics = {}
-- Shared with HudText so preflight uses the exact default display case.
HudFontMetrics.upper = string.upper

export type Row = { Height: number, Advance: { number }, Widest: number }
export type Key = { HudFont: string, HudFontWeight: string, Sizes: { [string]: number } }

HudFontMetrics.FIRST = string.byte(" ")
HudFontMetrics.LAST = string.byte("~")
HudFontMetrics.REFERENCE = 100

local CAPITAL_FIRST, CAPITAL_LAST = string.byte("A"), string.byte("Z")

HudFontMetrics.Key = table.freeze({
	HudFont = "rbxasset://fonts/families/Montserrat.json",
	HudFontWeight = "Medium",
	Sizes = table.freeze({ Title = 56, Message = 18, Chip = 14, Label = 12, Control = 24 }),
}) :: Key

-- a size's row from its line height and its advances in runs of sixteen codes
local function row(lineHeight: number, runs: { { number } }): Row
	local advance: { number } = {}
	for _, run in runs do
		table.move(run, 1, #run, #advance + 1, advance)
	end
	assert(#advance == HudFontMetrics.LAST - HudFontMetrics.FIRST + 1, "HudFontMetrics: a row holds every code")
	local widest = 0
	for code = CAPITAL_FIRST, CAPITAL_LAST do
		widest = math.max(widest, advance[code - HudFontMetrics.FIRST + 1])
	end
	return table.freeze({ Height = lineHeight, Advance = table.freeze(advance), Widest = widest })
end

HudFontMetrics.Sizes = table.freeze({
	[12] = row(12, {
		{ 2.8, 2.8, 4.4, 7.2, 6.3, 7.5, 7, 2.5, 3.5, 3.5, 4.3, 6, 2.4, 4, 2.4, 3 }, -- from 32 (space)
		{ 6.8, 3.8, 5.9, 5.8, 6.8, 5.8, 6.3, 6.2, 6.6, 6.3, 2.4, 2.4, 6, 6, 6, 5.6 }, -- from 48 (0)
		{ 10.6, 7.7, 7.8, 7.2, 8.4, 6.8, 6.5, 7.9, 8.3, 3.2, 5.2, 7.4, 6.1, 9.8, 8.3, 8.6 }, -- from 64 (@)
		{ 7.3, 8.6, 7.5, 6.3, 6.1, 8.1, 7.3, 11.6, 6.7, 6.7, 6.8, 3.4, 3, 3.4, 6, 5.2 }, -- from 80 (P)
		{ 6.2, 6.2, 7, 5.8, 7, 6.2, 3.6, 7.1, 7, 2.9, 2.9, 6.3, 2.9, 10.8, 7, 6.5 }, -- from 96 (`)
		{ 7, 7, 4.2, 5.2, 4.1, 7, 5.7, 9.2, 5.7, 5.7, 5.3, 3.6, 3, 3.6, 6 }, -- from 112 (p)
	}),
	[14] = row(14, {
		{ 3.2, 3.2, 5.2, 8.3, 7.4, 8.8, 8.1, 3, 4, 4, 5, 6.9, 2.7, 4.5, 2.7, 3.5 }, -- from 32 (space)
		{ 8, 4.4, 6.8, 6.8, 8, 6.8, 7.3, 7.1, 7.7, 7.3, 2.7, 2.7, 6.9, 6.9, 6.9, 6.5 }, -- from 48 (0)
		{ 12.3, 8.8, 9, 8.4, 9.8, 8, 7.5, 9.2, 9.7, 3.7, 6.1, 8.6, 7, 11.3, 9.7, 10 }, -- from 64 (@)
		{ 8.4, 10, 8.7, 7.4, 7.1, 9.4, 8.4, 13.4, 7.8, 7.7, 7.8, 4, 3.5, 4, 7, 6 }, -- from 80 (P)
		{ 7.2, 7.1, 8.1, 6.7, 8.1, 7.3, 4.2, 8.2, 8.1, 3.3, 3.4, 7.3, 3.3, 12.6, 8.1, 7.5 }, -- from 96 (`)
		{ 8.1, 8.1, 4.8, 6, 4.8, 8.1, 6.5, 10.6, 6.5, 6.5, 6.2, 4.2, 3.5, 4.2, 6.9 }, -- from 112 (p)
	}),
	[18] = row(18, {
		{ 4.1, 4, 6.5, 10.7, 9.4, 11.2, 10.3, 3.8, 5.1, 5.2, 6.3, 8.8, 3.5, 5.8, 3.5, 4.4 }, -- from 32 (space)
		{ 10.2, 5.6, 8.7, 8.6, 10.2, 8.7, 9.3, 9.1, 9.8, 9.3, 3.5, 3.5, 8.8, 8.8, 8.8, 8.3 }, -- from 48 (0)
		{ 15.7, 11.3, 11.5, 10.8, 12.6, 10.2, 9.7, 11.7, 12.3, 4.7, 7.8, 10.9, 9, 14.5, 12.3, 12.8 }, -- from 64 (@)
		{ 10.8, 12.8, 11.1, 9.4, 9.1, 12, 10.8, 17.1, 9.9, 9.8, 9.9, 5, 4.4, 5, 8.8, 7.6 }, -- from 80 (P)
		{ 9.1, 9.1, 10.3, 8.6, 10.3, 9.3, 5.3, 10.4, 10.3, 4.2, 4.3, 9.3, 4.2, 16.1, 10.3, 9.7 }, -- from 96 (`)
		{ 10.3, 10.3, 6.1, 7.6, 6.1, 10.2, 8.3, 13.6, 8.4, 8.3, 7.9, 5.3, 4.5, 5.3, 8.8 }, -- from 112 (p)
	}),
	[24] = row(24, {
		{ 5.4, 5.4, 8.7, 14.2, 12.5, 14.8, 13.7, 5, 6.8, 6.8, 8.4, 11.7, 4.5, 7.7, 4.5, 5.8 }, -- from 32 (space)
		{ 13.4, 7.5, 11.6, 11.4, 13.4, 11.4, 12.4, 12, 12.9, 12.4, 4.5, 4.5, 11.7, 11.7, 11.7, 11 }, -- from 48 (0)
		{ 20.8, 14.9, 15.2, 14.2, 16.6, 13.4, 12.8, 15.5, 16.3, 6.2, 10.3, 14.4, 11.9, 19.2, 16.3, 16.9 }, -- from 64 (@)
		{ 14.3, 16.9, 14.6, 12.5, 11.9, 15.9, 14.3, 22.6, 13.2, 13, 13.2, 6.7, 5.8, 6.7, 11.7, 10.1 }, -- from 80 (P)
		{ 12.1, 12, 13.7, 11.3, 13.7, 12.3, 7.1, 13.8, 13.7, 5.6, 5.7, 12.4, 5.6, 21.2, 13.7, 12.8 }, -- from 96 (`)
		{ 13.7, 13.7, 8.1, 10.1, 8.1, 13.6, 11.1, 17.9, 11.1, 11.1, 10.4, 7, 6, 7, 11.7 }, -- from 112 (p)
	}),
	[56] = row(56, {
		{ 12.4, 12.4, 20, 32.6, 28.8, 34, 31.5, 11.6, 15.6, 15.7, 19.4, 27, 10.5, 17.8, 10.5, 13.4 }, -- from 32 (space)
		{ 30.9, 17.1, 26.6, 26.3, 31, 26.4, 28.6, 27.7, 29.9, 28.6, 10.5, 10.5, 27, 27, 27, 25.4 }, -- from 48 (0)
		{ 47.9, 34.5, 35.1, 32.9, 38.3, 31.1, 29.4, 35.8, 37.6, 14.3, 23.8, 33.4, 27.6, 44.2, 37.6, 39 }, -- from 64 (@)
		{ 33, 39, 33.7, 28.8, 27.6, 36.6, 33, 52.2, 30.4, 30, 30.4, 15.4, 13.4, 15.4, 27, 23.1 }, -- from 80 (P)
		{ 27.8, 27.7, 31.6, 26.1, 31.6, 28.4, 16.4, 32, 31.6, 12.9, 13.2, 28.6, 12.9, 49, 31.6, 29.4 }, -- from 96 (`)
		{ 31.6, 31.6, 18.7, 23.2, 18.6, 31.4, 25.6, 41.4, 25.6, 25.6, 24.1, 16.2, 13.8, 16.2, 27 }, -- from 112 (p)
	}),
	[100] = row(100, {
		{ 22.2, 22.1, 35.5, 58, 51.2, 60.5, 56, 20.6, 27.8, 27.9, 34.5, 48, 18.7, 31.6, 18.7, 24 }, -- from 32 (space)
		{ 55, 30.5, 47.3, 46.8, 55.1, 47, 50.9, 49.3, 53.1, 50.9, 18.7, 18.7, 48, 48, 48, 45.2 }, -- from 48 (0)
		{ 85.2, 61.3, 62.4, 58.5, 68.1, 55.2, 52.4, 63.6, 67, 25.6, 42.3, 59.3, 49, 78.8, 67, 69.2 }, -- from 64 (@)
		{ 58.8, 69.2, 60, 51.2, 49.1, 65.2, 58.7, 92.8, 54, 53.4, 54.1, 27.4, 24, 27.4, 48, 41.2 }, -- from 80 (P)
		{ 49.5, 49.3, 56.2, 46.5, 56.2, 50.5, 29.1, 56.9, 56.1, 23, 23.4, 50.8, 23, 87.2, 56.1, 52.4 }, -- from 96 (`)
		{ 56.2, 56.2, 33.3, 41.3, 33.1, 55.8, 45.5, 73.5, 45.5, 45.5, 43, 28.9, 24.6, 28.9, 48 }, -- from 112 (p)
	}),
}) :: { [number]: Row }

local function advanceOf(r: Row, code: number): number
	if code >= HudFontMetrics.FIRST and code <= HudFontMetrics.LAST then
		return r.Advance[code - HudFontMetrics.FIRST + 1]
	end
	return r.Widest
end

function HudFontMetrics.width(text: string, px: number): number
	local own = HudFontMetrics.Sizes[px]
	local r = if own ~= nil then own else HudFontMetrics.Sizes[HudFontMetrics.REFERENCE]
	local scale = if own ~= nil then 1 else px / HudFontMetrics.REFERENCE
	local sum = 0
	if utf8.len(text) ~= nil then
		for _, code in utf8.codes(text) do
			sum += advanceOf(r, code)
		end
	else
		for i = 1, #text do
			sum += advanceOf(r, string.byte(text, i))
		end
	end
	return sum * scale
end

return table.freeze(HudFontMetrics)
