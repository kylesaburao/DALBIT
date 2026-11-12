--!strict
-- The content-sized MOON tabs' shape as data (brief 61 S6; the Tabs board's STATS and EVENTS, PhoneStats and
-- PhoneEvents): groups of heading and facts side by side, each group as wide as its longest label, LabelValueGap and its
-- longest value, the groups ContentGroupGap apart (the divider centred in the gap). Pure Luau on plain values, no
-- Roblox API, so the offline tests (studio/player/tests/moon_content.luau) drive it; MoonContentView draws from it and
-- the engine's automatic sizes reproduce its widths and heights. Sizes are px at ReferenceHeight. `S` is Kit.MoonPanel's
-- spacing (LabelHeight, RowGap), `V` its content tokens (LabelValueGap, ContentGroupGap, HeaderMinWidth).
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
--   MoonContentRules.factWidth(group, measure, gap) -> number   a group drawn as a heading over a HudList of fact rows:
--       the list's `gap` (RowGap) padding each side, then its widest of the heading (with its state `gap` after) and a
--       row's label, `gap`, value; `measure(text, tier)` a text's width on its tier (labels META, values and the heading
--       HEADING)
--   MoonContentRules.factHeight(group, H) -> number   that group's height: the heading (LabelHeight) over the list
--       (HudListRules.listHeight)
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
	local Tier = HudNames.Tier
	local w = measure(group.heading, Tier.Heading)
	local state = group.state
	if state ~= nil then
		w += gap + measure(state, Tier.Meta)
	end
	for _, fact in group.facts do
		w = math.max(w, measure(fact.label, Tier.Meta) + gap + measure(fact.value, Tier.Heading))
	end
	return math.ceil(w + 2 * gap)
end

function MoonContentRules.factHeight(group: Group, H: HudListRules.Heights): number
	return H.LabelHeight + HudListRules.listHeight(MoonContentRules.factRows(group), H)
end

function MoonContentRules.panelWidth(contentW: number, figureExtra: number, V: Tokens): number
	return math.max(V.HeaderMinWidth + figureExtra, contentW)
end

return table.freeze(MoonContentRules)
