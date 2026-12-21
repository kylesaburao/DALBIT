--!strict
-- The house text tiers' strength rule and one-line fit (step down, then cut whole words; brief 61 items 179 and 186.3;
-- docs/ui-spec/moonlight-hud/components.md section 1.2 and 2 "Text"): the one owner of how a text fits a width. Pure
-- Luau, no Roblox API: HudType reads a tier's full look from Kit.Display (HudLook.tier) and applies a strength and the
-- fit here, MoonType applies its own tiers' strengths here, MixPanelText fits the DJ panel's rows here, and the offline
-- test (studio/player/tests/hud_type.luau) drives it on Kit.Display's tiers.
--   HudTypeRules.screenSizes(screen) -> tier px lookup for a density from HudLook.screen.
--   HudTypeRules.look(full, strength?) -> HudTypes.TierLook   a tier at a strength (HudNames.Strength): Full (default)
--       the tier's own look, Rest its size in the Secondary role, Dim its size in the Disabled role. An unknown
--       strength is the caller's error and raises
--   HudTypeRules.fit(tier, words, width, widthOf, pxOf) -> (HudNames.Tier, string)   one line of text in `width` px, as
--       it shows (item 186.3: a text steps down one tier before it cuts; it never wraps and the engine never truncates
--       it): the tier is `tier` when `words` (as shown, in their case) fit it, else the next tier down (Title to Value,
--       Value to Heading) whether or not they fit there; a tier with no step down stays. The words are `words` whole
--       when they fit at that tier, else HudTypeRules.cut's. Words fit a width when their box (HudTypeRules.box) does.
--       widthOf(text, px) measures a one-row text (HudFontMetrics.width), pxOf(tier) is a tier's text size
--   HudTypeRules.cut(words, width, widthOf, px) -> string   `words` whole when they fit `width` at text size `px`, else
--       their longest start of whole words with Ellipsis after it that fits; where not even the first word does, the
--       longest start of whole characters with Ellipsis that fits; "" when not even Ellipsis fits. So the words a label
--       is given fit it whole and its TextFits holds (the in-Studio overlap gate's TextOverflow)
--   HudTypeRules.Ellipsis   the mark a cut text ends in (three full stops, inside HudFontMetrics' measured characters)
--   HudTypeRules.atScale(widthOf, scale) -> widthOf   a text's width as shown at the HUD scale `scale` (a panel that sizes
--       its texts by its own scale, the DJ panel): its width at the text size scaled up to a whole px, so a rounded size
--       never overruns the width
--   HudTypeRules.stepDown(tier) -> HudNames.Tier?   the tier a tier steps down to (Title to Value, Value to Heading;
--       nil for the rest)
--   HudTypeRules.box(words, px, widthOf) -> number   a label's own box width for one row of `words` (as shown) at px:
--       HudTypeRules.boxOf their width
--   HudTypeRules.boxOf(width) -> number   the one whole-px rule for a text's box: a measured width `width` up to the
--       whole px and BOX_SLACK more, so the engine never finds the text a sub-pixel wider than its box (a box exactly
--       its width, as AutomaticSize or a bare round-up gives, can read as not fitting: the in-Studio overlap gate's
--       TextOverflow on the rail discs' labels, the MOON lists' headings and the phone slot strip's words, 68 in 68).
--       Every word box sized from a measure takes it: the MOON amounts' words (AmountRules), the MOON tab track's and
--       slot strip's words
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudTypeRules. Mirror of studio/player/client/HudTypeRules.luau in the
-- project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

local Strength, TextRole = HudNames.Strength, HudNames.TextRole

local HudTypeRules = {}

function HudTypeRules.look(full: HudTypes.TierLook, strength: HudNames.Strength?): HudTypes.TierLook
	local s: HudNames.Strength = if strength ~= nil then strength else Strength.Full
	if s == Strength.Full then
		return full
	elseif s == Strength.Rest then
		return { size = full.size, role = TextRole.Secondary }
	elseif s == Strength.Dim then
		return { size = full.size, role = TextRole.Disabled }
	end
	error("HudTypeRules.look: no strength " .. tostring(strength), 2)
end

local Tier = HudNames.Tier

export type ScreenSizes = {
	Title: number,
	Feature: number,
	Name: number,
	Figure: number,
	Action: number,
	Support: number,
	Meta: number,
}

function HudTypeRules.screenSizes(screen: ScreenSizes): (HudNames.Tier) -> number
	local sizes: { [HudNames.Tier]: number } = table.freeze({
		[Tier.Title] = screen.Title,
		[Tier.Figure] = screen.Feature,
		[Tier.Heading] = screen.Name,
		[Tier.Value] = screen.Figure,
		[Tier.Action] = screen.Action,
		[Tier.Control] = screen.Support,
		[Tier.Meta] = screen.Meta,
	})
	return function(tier: HudNames.Tier): number
		return sizes[tier]
	end
end

local function stepDown(tier: HudNames.Tier): HudNames.Tier?
	if tier == Tier.Title then
		return Tier.Value
	elseif tier == Tier.Value then
		return Tier.Heading
	end
	return nil
end
HudTypeRules.stepDown = stepDown

export type WidthOf = (text: string, px: number) -> number

-- px past a label's rounded-up width: one device px, the engine's sub-pixel rounding of a text's advances
local BOX_SLACK = 1
local ELLIPSIS = "..."
local TRAILING_SPACE = "%s+$"
local WORD = "%S+" -- a word: a run of characters other than spaces

HudTypeRules.Ellipsis = ELLIPSIS

local function boxOf(width: number): number
	return math.ceil(width) + BOX_SLACK
end
HudTypeRules.boxOf = boxOf

local function box(words: string, px: number, widthOf: WidthOf): number
	return boxOf(widthOf(words, px))
end
HudTypeRules.box = box

local function fits(words: string, width: number, widthOf: WidthOf, px: number): boolean
	return box(words, px, widthOf) <= width
end

function HudTypeRules.atScale(widthOf: WidthOf, scale: number): WidthOf
	return function(text: string, px: number): number
		return widthOf(text, px) * math.ceil(px * scale) / px
	end
end

-- the byte index each character of `words` ends at, in order (bytes when `words` is not valid UTF-8)
local function charEnds(words: string): { number }
	local out: { number } = {}
	if utf8.len(words) == nil then
		for i = 1, #words do
			table.insert(out, i)
		end
		return out
	end
	for at in utf8.codes(words) do
		if at > 1 then
			table.insert(out, at - 1)
		end
	end
	table.insert(out, #words)
	return out
end

-- `words` up to byte `stop` with Ellipsis after it, its trailing spaces dropped
local function cutAt(words: string, stop: number): string
	return (string.gsub(string.sub(words, 1, stop), TRAILING_SPACE, "")) .. ELLIPSIS
end

-- the longest start of whole characters with Ellipsis that fits: widths grow with each character, so a binary search
local function cutChars(words: string, width: number, widthOf: WidthOf, px: number): string
	local stops = charEnds(words)
	local low, high = 0, #stops - 1
	while low < high do
		local mid = (low + high + 1) // 2
		if fits(cutAt(words, stops[mid]), width, widthOf, px) then
			low = mid
		else
			high = mid - 1
		end
	end
	return cutAt(words, if low > 0 then stops[low] else 0)
end

function HudTypeRules.cut(words: string, width: number, widthOf: WidthOf, px: number): string
	if fits(words, width, widthOf, px) then
		return words
	end
	if not fits(ELLIPSIS, width, widthOf, px) then
		return ""
	end
	local wordEnds: { number } = {} -- the byte each word ends at, in order
	local from = 1
	while true do
		local _, stop = string.find(words, WORD, from)
		if stop == nil then
			break
		end
		table.insert(wordEnds, stop)
		from = stop + 1
	end
	-- the longest start of whole words first; the whole text doesn't fit, so its last word is never kept
	for count = #wordEnds - 1, 1, -1 do
		local cut = cutAt(words, wordEnds[count])
		if fits(cut, width, widthOf, px) then
			return cut
		end
	end
	return cutChars(words, width, widthOf, px)
end

function HudTypeRules.fit(
	tier: HudNames.Tier,
	words: string,
	width: number,
	widthOf: WidthOf,
	pxOf: (tier: HudNames.Tier) -> number
): (HudNames.Tier, string)
	local down: HudNames.Tier? = stepDown(tier)
	local shown: HudNames.Tier = if down == nil or fits(words, width, widthOf, pxOf(tier)) then tier else down
	return shown, HudTypeRules.cut(words, width, widthOf, pxOf(shown))
end

return table.freeze(HudTypeRules)
