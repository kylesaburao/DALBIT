--!strict
-- Offline test of the DJ panel's text rows fitted to their rows (studio/player/client/MixPanelText.luau over
-- HudTypeRules.fit) on Kit's own Kit.Display and the layout's own rows (DalbitMix/MixPanelLayout.luau), with every
-- venue's track titles (MixVenues' zones, Kit.Sound.Playlists and Party, MixPanelNames.displayTitle) and panel titles.
-- It fails when a title shown in a deck's track row or the panel's title row is wider than its row at the panel's
-- scale, when a cut title doesn't end in HudTypeRules.Ellipsis or keeps part of a word, when a title that fits is
-- changed, when the widest venue title no longer needs the cut (the test then proves nothing), when a venue's panel
-- title laid out with its measure (text.width, as MixPanel.client passes it) doesn't show whole, when text.width leaves
-- words cut at some panel scale, when a label or value row (laid out with the measure) shows other than whole on its own
-- tier, or when an open layout (the one MixPanel.client builds hidden before the first take)
-- has no Panel of real size. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_text.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one
-- line per test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local HudFontMetrics = require("../../../../player/client/HudFontMetrics")
local HudNames = require("../../../../player/client/HudNames")
local HudTypeRules = require("../../../../player/client/HudTypeRules")
local MixNames = require("../MixNames")
local MixPanelLayout = require("../MixPanelLayout")
local MixPanelNames = require("../MixPanelNames")
local MixPanelText = require("../../../../player/client/MixPanelText")
local MixVenues = require("../MixVenues")

local Element, DeckPart, Tab, Mode, InputKind =
	MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind
local Deck = MixNames.Deck
local D = Kit.Display
local E = HudTypeRules.Ellipsis
local ROW_TEXT = MixPanelText.new(MixPanelNames.Tone)

type Case = { name: string, w: number, h: number, kind: string }

local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local CASES: { Case } = {
	{ name = "1920x1080", w = 1920, h = 1080, kind = InputKind.Mouse },
	{ name = "1366x768", w = 1366, h = 768, kind = InputKind.Mouse },
	{ name = "1280x640 lowest full", w = 1280, h = 640, kind = InputKind.Mouse },
	{ name = "1280x600 tabs", w = 1280, h = 600, kind = InputKind.Mouse },
	{ name = "1024x768 Tablet", w = 1024, h = 768, kind = InputKind.Mouse },
	{ name = "844x390 Phone", w = 844, h = 390, kind = InputKind.Touch },
	{ name = "667x375 PhoneCompact", w = 667, h = 375, kind = InputKind.Touch },
	{ name = "1510x855 capture", w = 1510, h = 855, kind = InputKind.Mouse },
	{ name = "1920x1080 pad", w = 1920, h = 1080, kind = InputKind.Gamepad },
	{ name = "1115x658 capture 4", w = 1115, h = 658, kind = InputKind.Mouse },
}
local TABS = { Tab.DeckA, Tab.Mixer, Tab.DeckB }

local function layout(case: Case, tab: string, title: MixPanelLayout.Title?): MixPanelLayout.Result
	return MixPanelLayout.compute({
		viewport = { w = case.w, h = case.h },
		kind = case.kind,
		display = D,
		open = true,
		tab = tab,
		moreOpen = false,
		title = title,
		measure = MixPanelText.rowWidth, -- every word's width, as MixPanel.client passes it
	})
end

-- every state a case shows: the full mode once, the tabs mode once per tab
local function states(case: Case, title: MixPanelLayout.Title?): { MixPanelLayout.Result }
	local first = layout(case, Tab.DeckA, title)
	if first.mode ~= Mode.Tabs then
		return { first }
	end
	local out: { MixPanelLayout.Result } = {}
	for _, tab in TABS do
		table.insert(out, layout(case, tab, title))
	end
	return out
end

local function label(case: Case, result: MixPanelLayout.Result): string
	return `{case.name} {result.mode}{if result.tab ~= nil then " " .. result.tab else ""}`
end

-- a tier's text size at scale 1: Kit.Display's Tier<Name>Size and its <size>TextSize
local function pxOf(tier: HudNames.Tier): number
	return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
end

-- the layout's title input for `words`, measured as MixPanel.client measures it (the Title row's tone, a Value)
local function titleOf(words: string): MixPanelLayout.Title
	return { words = words, width = ROW_TEXT.width(MixPanelNames.Tone.Value, words, pxOf) }
end

-- every venue's track titles as the deck rows show them: its zone's playlist and party keys' names, credit dropped
local function venueTitles(): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, entry in MixVenues.build(Kit :: MixVenues.KitView) do
		for _, list in { Kit.Sound.Playlists, Kit.Sound.Party } do
			local keys = list[entry.zone]
			for _, key in if keys ~= nil then keys else {} do
				local asset = Kit.Sound.Assets[key]
				local title = if asset ~= nil then string.upper(MixPanelNames.displayTitle(asset.name)) else nil
				if title ~= nil and not seen[title] then
					seen[title] = true
					table.insert(out, title)
				end
			end
		end
	end
	return out
end

-- `title` fitted in `entry` at `scale`, checked: its box at the shown tier's px, scaled as shown, within the row;
-- whole when it fits, else a start of whole words (or of the first word's characters) before the ellipsis
local function check(where: string, title: string, entry: MixPanelLayout.Entry, scale: number): string
	local tier: HudNames.Tier, shown = ROW_TEXT.fit(entry.tone, title, entry.rect.w, scale, pxOf)
	local widthOf = HudTypeRules.atScale(HudFontMetrics.width, scale)
	local box = HudTypeRules.box(shown, pxOf(tier), widthOf)
	expect(box <= entry.rect.w, `{where}: "{shown}" is {box} px in a {entry.rect.w} px row`)
	if shown == title then
		return shown
	end
	expect(string.sub(shown, -#E) == E, `{where}: "{shown}" is cut with no ellipsis`)
	local kept = string.sub(shown, 1, #shown - #E)
	expect(string.sub(title, 1, #kept) == kept, `{where}: "{shown}" is not a start of "{title}"`)
	local nextChar = string.sub(title, #kept + 1, #kept + 1)
	local firstWord = string.match(title, "^%S+") or title
	expect(nextChar == " " or #kept < #firstWord, `{where}: "{shown}" keeps part of a word of "{title}"`)
	return shown
end

local TITLES = venueTitles()

test("the widest venue title needs the cut: wider at the Value tier than the narrowest track row", function()
	expect(#TITLES > 0, "no venue titles")
	local widest, narrowest = 0, math.huge
	for _, title in TITLES do
		widest = math.max(widest, HudFontMetrics.width(title, pxOf(HudNames.Tier.Value)))
	end
	for _, case in CASES do
		for _, result in states(case) do
			for _, id in Deck.Ids do
				local row = result.elements[MixPanelNames.deck(id, DeckPart.TrackRow)]
				if row ~= nil then
					narrowest = math.min(narrowest, row.rect.w / result.scale)
				end
			end
		end
	end
	expect(narrowest < math.huge, "no track rows laid out")
	expect(widest > narrowest, `the widest title is {widest} px, the narrowest row {narrowest} px: nothing is cut`)
	print(string.format("      widest title %.0f px at Value, narrowest track row %.0f px", widest, narrowest))
end)

test("every venue title fits each deck's track row: whole, or cut to whole words before the ellipsis", function()
	local cuts = 0
	for _, case in CASES do
		for _, result in states(case) do
			for _, id in Deck.Ids do
				local row = result.elements[MixPanelNames.deck(id, DeckPart.TrackRow)]
				if row ~= nil then
					for _, title in TITLES do
						local where = `{label(case, result)} deck {id}`
						if check(where, title, row, result.scale) ~= title then
							cuts += 1
						end
					end
				end
			end
		end
	end
	expect(cuts > 0, "no title was cut on any row")
end)

test("each venue's panel title, laid out with its measure, shows whole in the title row at every size", function()
	local titles = { MixNames.Words.PanelTitle }
	for _, entry in MixVenues.build(Kit :: MixVenues.KitView) do
		table.insert(titles, entry.panelTitle)
	end
	for _, title in titles do
		for _, case in CASES do
			for _, result in states(case, titleOf(title)) do
				local row = result.elements[Element.Title]
				if row ~= nil then
					local shown = check(label(case, result), title, row, result.scale)
					expect(shown == title, `{label(case, result)}: "{title}" shows as "{shown}"`)
				end
			end
		end
	end
end)

test("text.width: a row that wide, at any panel scale of 1 or more, shows its words whole", function()
	local tones: { string? } = { MixPanelNames.Tone.Value, MixPanelNames.Tone.Label, nil }
	for _, words in { "HALL DECKS", "HANMADANG DECKS", TITLES[1] } do
		for i = 1, 3 do
			local tone = tones[i]
			local width = ROW_TEXT.width(tone, words, pxOf)
			for step = 0, 80 do
				local scale = 1 + step / 40 -- 1 to 3 in steps of 0.025
				local tier, shown = ROW_TEXT.fit(tone, words, width * scale, scale, pxOf)
				expect(shown == words, `"{words}" at {scale} shows as "{shown}"`)
				expect(tier == ROW_TEXT.tier(tone), `"{words}" at {scale} stepped down`)
			end
		end
	end
end)

test("labels and values show whole on their own tier at every size: only titles are ever cut", function()
	local seen = 0
	for _, case in CASES do
		for _, result in states(case) do
			for name, entry in result.elements do
				local words = entry.text
				local title = string.match(name, DeckPart.TrackRow .. "$") ~= nil or name == Element.Title
				if entry.kind == MixPanelNames.Kind.Text and words ~= nil and entry.tone ~= nil and not title then
					local tier, shown = ROW_TEXT.fit(entry.tone, words, entry.rect.w, result.scale, pxOf)
					local where = `{label(case, result)} {name}`
					expect(
						shown == words and tier == ROW_TEXT.tier(entry.tone),
						`{where}: "{words}" shows as "{shown}"`
					)
					local widthOf = HudTypeRules.atScale(HudFontMetrics.width, result.scale)
					local box = HudTypeRules.box(words, pxOf(tier), widthOf)
					expect(box <= entry.rect.w, `{where}: "{words}" is {box} px in a {entry.rect.w} px row`)
					seen += 1
				end
			end
		end
	end
	expect(seen > 0, "no label or value rows laid out")
	-- failure caught: BPM and SONG cut to "BP..." and "SON..." (capture run 4), a readout stepped down a tier
end)

test("an open layout has a Panel of real size at every case (the board built hidden before the first take)", function()
	for _, case in CASES do
		for _, result in states(case) do
			local panel = result.elements[Element.Panel]
			expect(panel ~= nil, `{label(case, result)}: no Panel`)
			expect(panel.rect.w > 0 and panel.rect.h > 0, `{label(case, result)}: the Panel is empty`)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_panel_text: " .. table.concat(failed, "; "))
end
