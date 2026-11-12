--!strict
-- The MOON panel's GOALS tab as a model (brief 61 items 45, 176, 177 and 185; the Tabs board's GOALS and PhoneGoals):
-- which column group each section stands in, each section's HudList action rows and each group's size. Pure Luau on
-- plain values, no Roblox API, so the offline tests (studio/player/tests/moon_content.luau, moon_tab_fit.luau) drive it;
-- MoonGoalsTab draws from it and MoonTabFit stands the groups in the panel's room. Sizes are px at ReferenceHeight.
-- A section is its heading (LabelHeight) over a HudList of its rows (HudListRules.listHeight: the GOALS boards' pitch,
-- a row with a button ButtonHeight and every other ListLineHeight, no gap between them, padded RowGap all round). A row
-- is HudList's action row, every goal with its count and reward: RowGap list padding and ChipPaddingX inside each side,
-- the goal's words (HEADING, as the boards draw them; the part that gives way when the group is narrowed), its count
-- (META) and its reward (a VALUE Amount) RowGap apart, then the list's action column (RowActionWidth: a Row SWAP or INVITE, or a DONE tag). A
-- heading has the same insets, its words (HEADING) and its bonus (META words and Amount) GoalsHeadingGap apart, the
-- bonus on the rows' right edge.
--   MoonGoalsGrid.Tier.<part>   each part's text tier: Words, Count, Reward, Heading, Bonus
--   MoonGoalsGrid.split(ids, wide, timed) -> { { number } }   the sections (their ids, in the payload's order) as column
--       groups of their indices: the timed ones (TONIGHT and THIS WEEK) in one group, the rest (and BRING A FRIEND) in
--       the other, a group with no section dropped; wide, the rest first (the Tabs board); compact, the timed group
--       first (PhoneGoals)
--   MoonGoalsGrid.rows(section, words, invite) -> { HudTypes.ListRowSpec }   a section's HudList rows: each goal its
--       words, count, reward Amount and DONE tag or SWAP button (while its swap is left; its press is the caller's, by
--       the row's slot), BRING A FRIEND with INVITE last when `invite`
--   MoonGoalsGrid.rowWidth(row, amounts, measure, T) -> (width, fixed)   a row's natural width and the part of it that never
--       gives way (all but its words)
--   MoonGoalsGrid.headingWidth(heading, measure, T) -> number   a heading's natural width
--   MoonGoalsGrid.sectionHeight(rows, H) -> number   a section's height: its heading and its list of `rows` (its
--       HudList rows)
--   MoonGoalsGrid.groupHeight(sectionRows, H) -> number   a group's sections (each its HudList rows) SectionGap apart
--   MoonGoalsGrid.groups(sections, wide, P) -> { Group }   the payload's sections as the column groups the tab draws:
--       split's groups, BRING A FRIEND last in the group of the untimed sections (its last section's, or the last group's
--       when every section is timed), each with its sections' rows, width, fixed width and height
-- Types: Heading (words, bonus text?), Tokens (the row and heading insets and gaps), Heights, Section and Row
-- (GoalsStore's), Words (GoalsConfig.Words as far as the model reads them), Measure (a text's width on a tier), Plan
-- (what groups reads), Group.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGoalsGrid. Mirror of studio/player/client/MoonGoalsGrid.luau in
-- the project folder.
local AmountRules = require("./AmountRules")
local GoalsRowText = require("./GoalsRowText")
local HudAmountRules = require("./HudAmountRules")
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

export type Heading = { words: string, bonus: string? }
-- Kit.MoonPanel's row and heading insets and gaps (HudList's anatomy, components.md "ListRow")
export type Tokens = { RowGap: number, ChipPaddingX: number, RowActionWidth: number, GoalsHeadingGap: number }
-- Kit.Display's heights and gaps a group's height reads
export type Heights = {
	ButtonHeight: number,
	RowGap: number,
	LabelHeight: number,
	ListLineHeight: number,
	SectionGap: number,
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
	amounts: HudAmountRules.Words,
	measure: Measure,
	T: Tokens,
	H: Heights,
}
-- a column group: its sections (indices into the payload's), each section's rows, whether BRING A FRIEND ends it, its
-- natural width, the width it never goes under (its widest fixed parts) and its height
export type Group = {
	sections: { number },
	rows: { { HudTypes.ListRowSpec } },
	invite: boolean,
	width: number,
	fixed: number,
	height: number,
}

local MoonGoalsGrid = {}

-- each part's text tier (components.md 1.2; HudList's action row): a goal's words HEADING (the GOALS boards' rows), its
-- count META, its reward a VALUE Amount; a heading HEADING with its bonus META
MoonGoalsGrid.Tier = table.freeze({
	Words = HudNames.Tier.Heading,
	Count = HudNames.Tier.Meta,
	Reward = HudNames.Tier.Value,
	Heading = HudNames.Tier.Heading,
	Bonus = HudNames.Tier.Meta,
})
local TIER = MoonGoalsGrid.Tier

function MoonGoalsGrid.split(ids: { string }, wide: boolean, timed: { string }): { { number } }
	local rest: { number }, timedGroup: { number } = {}, {}
	for i, id in ids do
		table.insert(if table.find(timed, id) ~= nil then timedGroup else rest, i)
	end
	local order: { { number } } = if wide then { rest, timedGroup } else { timedGroup, rest }
	local groups: { { number } } = {}
	for _, g in order do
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

-- the insets of a row or heading: the list's RowGap padding and the row's ChipPaddingX, each side
local function insets(T: Tokens): number
	return 2 * (T.RowGap + T.ChipPaddingX)
end

function MoonGoalsGrid.rowWidth(
	row: HudTypes.ListRowSpec,
	amounts: HudAmountRules.Words,
	measure: Measure,
	T: Tokens
): (number, number)
	local fixed = insets(T) + T.RowGap + T.RowActionWidth
	local count = row.count
	if count ~= nil then
		fixed += T.RowGap + measure(count, TIER.Count)
	end
	local amount = row.amount
	if amount ~= nil then
		fixed += T.RowGap + measure(AmountRules.plain(HudAmountRules.words(amount, amounts)), TIER.Reward)
	end
	return math.ceil(fixed + measure(row.name, TIER.Words)), math.ceil(fixed)
end

function MoonGoalsGrid.headingWidth(heading: Heading, measure: Measure, T: Tokens): number
	local bonus = heading.bonus
	local w = insets(T) + measure(heading.words, TIER.Heading)
	if bonus ~= nil then
		w += T.GoalsHeadingGap + measure(bonus, TIER.Bonus)
	end
	return math.ceil(w)
end

function MoonGoalsGrid.sectionHeight(rows: { HudTypes.ListRowSpec }, H: Heights): number
	return H.LabelHeight + HudListRules.listHeight(rows, H)
end

function MoonGoalsGrid.groupHeight(sectionRows: { { HudTypes.ListRowSpec } }, H: Heights): number
	local h = math.max(#sectionRows - 1, 0) * H.SectionGap
	for _, rows in sectionRows do
		h += MoonGoalsGrid.sectionHeight(rows, H)
	end
	return h
end

local function groupOf(sections: { Section }, indices: { number }, invite: boolean, P: Plan): Group
	local W = P.words
	local group: Group = { sections = indices, rows = {}, invite = invite, width = 0, fixed = 0, height = 0 }
	for k, i in indices do
		local section = sections[i]
		local bonusWords, bonus = GoalsRowText.bonusWords(W, section), GoalsRowText.bonus(section)
		local heading: Heading = { words = section.words }
		if bonusWords ~= nil and bonus ~= nil then
			heading.bonus = bonusWords .. " " .. AmountRules.plain(HudAmountRules.words(bonus, P.amounts))
		end
		group.width = math.max(group.width, MoonGoalsGrid.headingWidth(heading, P.measure, P.T))
		local rows = MoonGoalsGrid.rows(section, W, invite and k == #indices)
		for _, row in rows do
			local w, fixed = MoonGoalsGrid.rowWidth(row, P.amounts, P.measure, P.T)
			group.width, group.fixed = math.max(group.width, w), math.max(group.fixed, fixed)
		end
		group.rows[k] = rows
	end
	group.height = MoonGoalsGrid.groupHeight(group.rows, P.H)
	return group
end

function MoonGoalsGrid.groups(sections: { Section }, wide: boolean, P: Plan): { Group }
	local ids: { string } = {}
	for _, section in sections do
		table.insert(ids, section.id)
	end
	local split = MoonGoalsGrid.split(ids, wide, P.timed)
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
