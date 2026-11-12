--!strict
-- The content-sized MOON tabs' shape as data (brief 61 S6 and item 189; the Tabs board's STATS and EVENTS, PhoneStats
-- and PhoneEvents): STATS' groups (a title over fact rows, factWidth and factHeight, which MoonStatsTab stands in
-- MoonTabFit's room) and a content tab's panel width. Pure Luau on plain values, no Roblox API, so the offline tests
-- (studio/player/tests/moon_content.luau, moon_tab_fit.luau) drive it. Sizes are px at ReferenceHeight. `S` is
-- Kit.MoonPanel's spacing (LabelHeight, RowGap), `V` its content tokens (LabelValueGap, ContentGroupGap,
-- HeaderMinWidth). rowsHeight, groupHeight, contentHeight, columnWidth, groupWidth and contentWidth are a packed
-- side-by-side shape's arithmetic (LabelHeight rows) that no tab draws; only its tests read them.
--   MoonContentRules.groups(lines) -> { Group }   MoonRules.stats' lines as groups: each heading starts one
--   MoonContentRules.rowsHeight(rows, S) -> number   `rows` rows LabelHeight tall, RowGap apart (0 for none)
--   MoonContentRules.groupHeight(group, S) -> number   the heading's row over the facts' rows
--   MoonContentRules.contentHeight(groups, S) -> number   the tallest group's
--   MoonContentRules.columnWidth(labelWs, valueWs, V) -> number   the longest label (the heading's words among them),
--       LabelValueGap, the longest value (the heading's state among them)
--   MoonContentRules.groupWidth(group, measure, V) -> number   columnWidth over the group's own words, `measure` giving
--       each text's width
--   MoonContentRules.contentWidth(groupWs, V) -> number   the groups' widths and ContentGroupGap between them
--   MoonContentRules.factRows(group) -> { HudTypes.ListRowSpec }   a group's facts as HudList fact rows (STATS)
--   MoonContentRules.factWidth(group, measure, gap) -> number   a group drawn as a title over a HudList of fact rows: the
--       list's `gap` (RowGap) padding each side, then its widest of the title (with its state `gap` after) and a row's
--       label, `gap`, number; `measure(text, tier)` a text's width on its tier (HudListRules.Tier: the title Title, its
--       state and the labels META, the numbers FactValue)
--   MoonContentRules.titleGap(H) -> number   the spacer under a group's title: SectionGap from the title to its first
--       row, less the list's RowGap padding (the Tabs board)
--   MoonContentRules.factHeight(group, H) -> number   that group's height: its title row (HudListRules.titleHeight),
--       titleGap, then the list (HudListRules.listHeight)
--   MoonContentRules.panelWidth(contentW, figureExtra, V) -> number   a content tab's panel width: the content's, never
--       under HeaderMinWidth plus the figure's extra width (MoonLayout.tabSize's "Content" rule)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonContentRules. Mirror of
-- studio/player/client/MoonContentRules.luau in the project folder.
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")
local MoonRules = require("./MoonRules")

export type Fact = { label: string, value: string }
export type Group = { heading: string, state: string?, facts: { Fact } }
export type Spacing = { LabelHeight: number, RowGap: number }
export type Tokens = { LabelValueGap: number, ContentGroupGap: number, HeaderMinWidth: number }
-- Kit.Display's heights and gaps a fact group's height reads
export type Heights = {
	ButtonHeight: number,
	ValueRowHeight: number,
	ListLineHeight: number,
	RowGap: number,
	SectionGap: number,
}

local MoonContentRules = {}

function MoonContentRules.groups(lines: { MoonRules.StatLine }): { Group }
	local out: { Group } = {}
	local into: Group? = nil
	for _, line in lines do
		local heading = (line :: { heading: string }).heading
		if heading ~= nil then
			into = { heading = heading, facts = {} }
			table.insert(out, into :: Group)
		elseif into ~= nil then
			local fact = line :: Fact
			table.insert((into :: Group).facts, { label = fact.label, value = fact.value })
		else
			warn("MoonContentRules.groups: a fact before any heading is left out: " .. tostring((line :: Fact).label))
		end
	end
	return out
end

function MoonContentRules.rowsHeight(rows: number, S: Spacing): number
	if rows <= 0 then
		return 0
	end
	return rows * S.LabelHeight + (rows - 1) * S.RowGap
end

function MoonContentRules.groupHeight(group: Group, S: Spacing): number
	return MoonContentRules.rowsHeight(1 + #group.facts, S)
end

function MoonContentRules.contentHeight(groups: { Group }, S: Spacing): number
	local tallest = 0
	for _, g in groups do
		tallest = math.max(tallest, MoonContentRules.groupHeight(g, S))
	end
	return tallest
end

local function widest(widths: { number }): number
	local w = 0
	for _, n in widths do
		w = math.max(w, n)
	end
	return w
end

function MoonContentRules.columnWidth(labelWs: { number }, valueWs: { number }, V: Tokens): number
	return widest(labelWs) + V.LabelValueGap + widest(valueWs)
end

function MoonContentRules.groupWidth(group: Group, measure: (text: string) -> number, V: Tokens): number
	local labels: { number }, values: { number } = { measure(group.heading) }, {}
	if group.state ~= nil then
		table.insert(values, measure(group.state))
	end
	for _, fact in group.facts do
		table.insert(labels, measure(fact.label))
		table.insert(values, measure(fact.value))
	end
	return MoonContentRules.columnWidth(labels, values, V)
end

function MoonContentRules.contentWidth(groupWs: { number }, V: Tokens): number
	local sum = 0
	for _, w in groupWs do
		sum += w
	end
	return sum + math.max(#groupWs - 1, 0) * V.ContentGroupGap
end

function MoonContentRules.factRows(group: Group): { HudTypes.ListRowSpec }
	local out: { HudTypes.ListRowSpec } = {}
	for _, fact in group.facts do
		table.insert(out, { name = fact.label, value = fact.value, state = HudNames.PickState.Rest })
	end
	return out
end

function MoonContentRules.factWidth(
	group: Group,
	measure: (text: string, tier: HudNames.Tier) -> number,
	gap: number
): number
	local Tier = HudListRules.Tier
	local w = measure(group.heading, Tier.Title)
	local state = group.state
	if state ~= nil then
		w += gap + measure(state, Tier.Count)
	end
	for _, fact in group.facts do
		w = math.max(w, measure(fact.label, Tier.FactName) + gap + measure(fact.value, Tier.FactValue))
	end
	return math.ceil(w + 2 * gap)
end

function MoonContentRules.titleGap(H: Heights): number
	return H.SectionGap - H.RowGap
end

function MoonContentRules.factHeight(group: Group, H: Heights): number
	return HudListRules.titleHeight(H)
		+ MoonContentRules.titleGap(H)
		+ HudListRules.listHeight(MoonContentRules.factRows(group), H)
end

function MoonContentRules.panelWidth(contentW: number, figureExtra: number, V: Tokens): number
	return math.max(V.HeaderMinWidth + figureExtra, contentW)
end

return table.freeze(MoonContentRules)
