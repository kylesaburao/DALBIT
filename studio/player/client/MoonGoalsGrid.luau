--!strict
-- The MOON panel's GOALS tab as a model (brief 61 items 45, 176, 177, 185 and 189; the Tabs board's GOALS and
-- PhoneGoals): which column group each section stands in, each section's HudList action rows, each group's shared
-- columns and its size. Pure Luau on plain values, no Roblox API, so the offline tests
-- (studio/player/tests/moon_content.luau, moon_tab_fit.luau) drive it; MoonGoalsTab draws from it and MoonTabFit stands
-- the groups in the panel's room. Sizes are px at ReferenceHeight.
-- A section is its title row (HudListRules.titleHeight), RowGap, then a flush HudList of its rows (HudListRules.listHeight:
-- every row ButtonHeight, RowGap apart, no inset); a group's sections stand sectionGap (BlockGap) apart. A row is
-- HudList's action row, every goal with its count and reward: the goal's words (HudListRules.Tier.Name, the part that
-- gives way when the group is narrowed), then the group's columns (HudListRules.columns over all its sections' rows,
-- merged, so every value in the group ends on one edge) columnGap apart: its count, its reward Amount (measured as
-- drawn: Plan.amount, HudAmountRules.width) and the action column (a Row SWAP or INVITE, or DONE). A title has no inset
-- either: its words (Tier.Title), then columnGap and its bonus (META words and Amount RowGap apart) ending at the action
-- column's left edge.
--   MoonGoalsGrid.Tier.<part>   each part's text tier (HudListRules.Tier's): Words, Count, Reward, Heading, Bonus
--   MoonGoalsGrid.split(ids, timed) -> { { number } }   the sections (their ids, in the payload's order) as column groups
--       of their indices: the timed ones (TONIGHT and THIS WEEK) first, the rest (and BRING A FRIEND) in the other, a
--       group with no section dropped (the Tabs board and PhoneGoals)
--   MoonGoalsGrid.rows(section, words, invite) -> { HudTypes.ListRowSpec }   a section's HudList rows: each goal its
--       words, count, reward Amount and DONE or SWAP button (while its swap is left; its press is the caller's, by the
--       row's slot), BRING A FRIEND with INVITE last when `invite`
--   MoonGoalsGrid.columns(rows, P) -> HudTypes.ListColumns   rows' columns at the model's measure (HudListRules.columns)
--   MoonGoalsGrid.rowWidth(row, columns, measure, T) -> (width, fixed)   a row's natural width in a list of those
--       columns and the part of it that never gives way (all but its words)
--   MoonGoalsGrid.headingWidth(heading, columns, measure, T) -> number   a title's natural width over those columns
--   MoonGoalsGrid.sectionGap(H) -> number   the spacer between two sections: BlockGap
--   MoonGoalsGrid.titleGap(H) -> number   from a section's title to its first row: RowGap (the Tabs board)
--   MoonGoalsGrid.sectionHeight(rows, H) -> number   a section's height: its title row, titleGap and its list of `rows`
--   MoonGoalsGrid.groupHeight(sectionRows, H) -> number   a group's sections (each its HudList rows) sectionGap apart,
--       and HudListRules.outset under the last (its last button's focus ring)
--   MoonGoalsGrid.Compact   the compact columns of its groups (indices: the timed group, then the rest), side by side
--       where both fit their share, else one column (MoonTabFit's fallback: every phone, item 191.6)
--   MoonGoalsGrid.groups(sections, P) -> { Group }   the payload's sections as the column groups the tab draws: split's
--       groups, BRING A FRIEND last in the group of the untimed sections (its last section's, or the last group's when
--       every section is timed), each with its sections' rows, columns, width, fixed width and height
-- Types: Heading (words, the bonus's drawn width?), Tokens (the columns' widths and gap: HudListRules.Widths), Heights, Section and
-- Row (GoalsStore's), Words (GoalsConfig.Words as far as the model reads them), Measure (a text's width on a tier),
-- Plan (what groups reads: the words, the timed ids, the measures of a text and of an amount as drawn, the tokens),
-- Group.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGoalsGrid. Mirror of studio/player/client/MoonGoalsGrid.luau in
-- the project folder.
local GoalsRowText = require("./GoalsRowText")
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

-- a title: its words, and its bonus's drawn width (its META words, RowGap and its Amount), px
export type Heading = { words: string, bonus: number? }
-- Kit.MoonPanel's column widths and gap (HudList's anatomy, components.md "ListRow")
export type Tokens = HudListRules.Widths
-- Kit.Display's heights and gaps a group's height reads
export type Heights = {
	ButtonHeight: number,
	ValueRowHeight: number,
	ListLineHeight: number,
	RowGap: number,
	BlockGap: number,
}
export type Row = {
	words: string,
	have: number,
	need: number,
	points: number,
	done: boolean,
	slot: string?,
	swap: boolean?,
}
export type Section = { id: string, words: string, rows: { Row }, bonus: number? }
export type Words = {
	Count: string,
	Moon: string,
	Bonus: { [string]: string },
	Done: string,
	Swap: string,
	Invite: string,
	InviteRow: string,
}
-- a text's width on a tier (the view's HudText.width at the tier's size; offline, Montserrat's advances)
export type Measure = (text: string, tier: HudNames.Tier) -> number
export type Plan = {
	words: Words,
	timed: { string },
	measure: Measure,
	amount: (spec: HudTypes.AmountSpec) -> number,
	T: Tokens,
	H: Heights,
}
-- a column group: its sections (indices into the payload's), each section's rows, the columns its lists share, whether
-- BRING A FRIEND ends it, its natural width, the width it never goes under (its widest fixed parts) and its height
export type Group = {
	sections: { number },
	rows: { { HudTypes.ListRowSpec } },
	columns: HudTypes.ListColumns,
	invite: boolean,
	width: number,
	fixed: number,
	height: number,
}

local MoonGoalsGrid = {}

-- each part's text tier, HudListRules.Tier's (components.md 1.2; HudList's action row)
local LIST_TIER = HudListRules.Tier
MoonGoalsGrid.Tier = table.freeze({
	Words = LIST_TIER.Name,
	Count = LIST_TIER.Count,
	Reward = LIST_TIER.Amount,
	Heading = LIST_TIER.Title,
	Bonus = LIST_TIER.Count,
})
local TIER = MoonGoalsGrid.Tier
MoonGoalsGrid.Compact = table.freeze({ table.freeze({ 1 }), table.freeze({ 2 }) })

function MoonGoalsGrid.split(ids: { string }, timed: { string }): { { number } }
	local rest: { number }, timedGroup: { number } = {}, {}
	for i, id in ids do
		table.insert(if table.find(timed, id) ~= nil then timedGroup else rest, i)
	end
	local groups: { { number } } = {}
	for _, g in { timedGroup, rest } do
		if #g > 0 then
			table.insert(groups, g)
		end
	end
	return groups
end

-- a goal's HudList row
local function rowOf(W: Words, row: Row): HudTypes.ListRowSpec
	local spec: HudTypes.ListRowSpec = {
		name = row.words,
		state = HudNames.PickState.Rest,
		count = GoalsRowText.count(W, row),
		amount = GoalsRowText.reward(row),
	}
	if row.done then
		spec.tag = W.Done
	elseif row.swap == true and row.slot ~= nil then
		-- the press is the caller's (MoonGoalsTab, by the row's slot); the model's is a placeholder
		spec.action = { role = HudNames.Role.Secondary, text = W.Swap, onActivated = function() end }
	end
	return spec
end

function MoonGoalsGrid.rows(section: Section, words: Words, invite: boolean): { HudTypes.ListRowSpec }
	local out: { HudTypes.ListRowSpec } = {}
	for _, row in section.rows do
		table.insert(out, rowOf(words, row))
	end
	if invite then
		table.insert(out, {
			name = words.InviteRow,
			state = HudNames.PickState.Rest,
			action = { role = HudNames.Role.Secondary, text = words.Invite, onActivated = function() end },
		})
	end
	return out
end

function MoonGoalsGrid.columns(rows: { HudTypes.ListRowSpec }, P: Plan): HudTypes.ListColumns
	local measure: HudListRules.Measure = {
		count = function(text: string): number
			return P.measure(text, TIER.Count)
		end,
		amount = P.amount,
	}
	return HudListRules.columns(rows, measure, P.T)
end

function MoonGoalsGrid.rowWidth(
	row: HudTypes.ListRowSpec,
	columns: HudTypes.ListColumns,
	measure: Measure,
	T: Tokens
): (number, number)
	local fixed = HudListRules.fixedWidth(columns, T)
	return math.ceil(fixed + measure(row.name, TIER.Words)), math.ceil(fixed)
end

function MoonGoalsGrid.headingWidth(
	heading: Heading,
	columns: HudTypes.ListColumns,
	measure: Measure,
	T: Tokens
): number
	local gap = HudListRules.columnGap(T)
	local w = measure(heading.words, TIER.Heading)
	local bonus = heading.bonus
	if bonus ~= nil then
		w += gap + bonus
	end
	if columns.action > 0 then
		w += gap + columns.action
	end
	return math.ceil(w)
end

function MoonGoalsGrid.sectionGap(H: Heights): number
	return H.BlockGap
end

function MoonGoalsGrid.titleGap(H: Heights): number
	return H.RowGap
end

function MoonGoalsGrid.sectionHeight(rows: { HudTypes.ListRowSpec }, H: Heights): number
	return HudListRules.titleHeight(H) + MoonGoalsGrid.titleGap(H) + HudListRules.listHeight(rows, H)
end

function MoonGoalsGrid.groupHeight(sectionRows: { { HudTypes.ListRowSpec } }, H: Heights): number
	-- the last list's flush scroller reaches outset below the group: room for its last button's focus ring
	local h = math.max(#sectionRows - 1, 0) * MoonGoalsGrid.sectionGap(H) + HudListRules.outset(H)
	for _, rows in sectionRows do
		h += MoonGoalsGrid.sectionHeight(rows, H)
	end
	return h
end

local function groupOf(sections: { Section }, indices: { number }, invite: boolean, P: Plan): Group
	local W = P.words
	local group: Group = {
		sections = indices,
		rows = {},
		columns = { count = 0, amount = 0, action = 0 },
		invite = invite,
		width = 0,
		fixed = 0,
		height = 0,
	}
	local headings: { Heading } = {}
	for k, i in indices do
		local section = sections[i]
		local bonusWords, bonus = GoalsRowText.bonusWords(W, section), GoalsRowText.bonus(section)
		local heading: Heading = { words = section.words }
		if bonusWords ~= nil and bonus ~= nil then
			heading.bonus = P.measure(bonusWords, TIER.Bonus) + P.H.RowGap + P.amount(bonus)
		end
		headings[k] = heading
		local rows = MoonGoalsGrid.rows(section, W, invite and k == #indices)
		group.columns = HudListRules.merge(group.columns, MoonGoalsGrid.columns(rows, P))
		group.rows[k] = rows
	end
	for k, rows in group.rows do
		group.width = math.max(group.width, MoonGoalsGrid.headingWidth(headings[k], group.columns, P.measure, P.T))
		for _, row in rows do
			local w, fixed = MoonGoalsGrid.rowWidth(row, group.columns, P.measure, P.T)
			group.width, group.fixed = math.max(group.width, w), math.max(group.fixed, fixed)
		end
	end
	group.height = MoonGoalsGrid.groupHeight(group.rows, P.H)
	return group
end

function MoonGoalsGrid.groups(sections: { Section }, P: Plan): { Group }
	local ids: { string } = {}
	for _, section in sections do
		table.insert(ids, section.id)
	end
	local split = MoonGoalsGrid.split(ids, P.timed)
	-- BRING A FRIEND's group: the untimed sections', else the last
	local inviteAt = #split
	for g, indices in split do
		if table.find(P.timed, ids[indices[1]]) == nil then
			inviteAt = g
		end
	end
	local out: { Group } = {}
	for g, indices in split do
		table.insert(out, groupOf(sections, indices, g == inviteAt, P))
	end
	return out
end

return table.freeze(MoonGoalsGrid)
