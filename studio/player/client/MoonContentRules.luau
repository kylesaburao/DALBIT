--!strict
-- The data tabs' groups as data (brief 61 S6 and items 189 and 192.1; the accepted Tabs board's STATS and EVENTS,
-- PhoneStats and PhoneEvents): each group a title (its words, and a state at its right: META words, or a Tag pill) over
-- fact rows (a label and its number), as MoonFactTab draws them and stands them in MoonTabFit's room, and a content
-- tab's panel width. Pure Luau on plain values, no Roblox API, so the offline tests
-- (studio/player/tests/moon_content.luau, moon_tab_fit.luau) drive it. Sizes are px at ReferenceHeight.
--   MoonContentRules.groups(lines) -> { Group }   MoonRules.stats' lines as groups: each heading starts one, its group
--       name the group's id
--   MoonContentRules.events(facts, E, ids) -> { Group }   EVENTS' groups from what stands now (EventFacts): EVENT (its
--       state as a Tag; STARTED BY and ENDS while the event gives them, then each venue's own event that is on),
--       SCHEDULE (EVERY n NIGHTS; a row per event night once the night count is known, tonight's current) and SERVER
--       (PLAYERS, TIME, WEATHER, CROWD), on Kit.Events' words (`E`) with MoonNames.EventGroup's ids (`ids`)
--   MoonContentRules.Compact.<tab>   each data tab's declared compact columns, of its group ids (MoonNames'): Stats
--       PhoneStats' (AT THE TABLE over OUT AND ABOUT, then ON SHIFT), Events PhoneEvents' (EVENT over SCHEDULE, then
--       SERVER)
--   MoonContentRules.factRows(group) -> { HudTypes.ListRowSpec }   a group's facts as HudList fact rows (a current fact
--       Selected, its label at full)
--   MoonContentRules.factWidth(group, measure, W) -> number   a group's content width: the widest of its title (with
--       its state RowGap after: META words, or a Tag pill TagPaddingX inside each end) and a row's label, RowGap, number;
--       `measure(text, tier)` a text's width on its tier (HudListRules.Tier: the title Title, its state and the labels
--       META, the numbers FactValue). Its rows are a flush list, with no inset
--   MoonContentRules.titleGap(H) -> number   from a group's title to its first row: SectionGap (the Tabs board)
--   MoonContentRules.factHeight(group, H) -> number   a group's height: its title row (HudListRules.titleHeight),
--       titleGap, then its rows (HudListRules.listHeight)
--   MoonContentRules.panelWidth(contentW, figureExtra, V) -> number   a content tab's panel width: the content's, never
--       under HeaderMinWidth plus the figure's extra width (MoonLayout.tabSize's "Content" rule)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonContentRules. Mirror of
-- studio/player/client/MoonContentRules.luau in the project folder.
local EventsRules = require("./EventsRules")
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")

export type Fact = { label: string, value: string, current: boolean? }
export type Group = { id: string?, heading: string, state: string?, tag: boolean?, facts: { Fact } }
export type Tokens = { HeaderMinWidth: number }
-- Kit.Display's widths a group's width reads
export type Widths = { RowGap: number, TagPaddingX: number }
-- Kit.Display's heights and gaps a fact group's height reads
export type Heights = {
	ButtonHeight: number,
	ValueRowHeight: number,
	ListLineHeight: number,
	RowGap: number,
	SectionGap: number,
}
-- what EVENTS shows now: the event's status, the venues' own events that are on (their labels), the schedule's rows
-- (nil until the night count is known) and the server's words
export type EventFacts = {
	status: EventsRules.Status,
	venues: { string },
	schedule: { EventsRules.Row }?,
	players: string,
	clock: string,
	weather: string,
	crowd: string,
}
-- MoonNames.EventGroup, as far as events reads it
export type EventIds = { Event: string, Schedule: string, Server: string }

local MoonContentRules = {}

local SG, EG = MoonNames.StatGroup, MoonNames.EventGroup
MoonContentRules.Compact = table.freeze({
	Stats = table.freeze({ table.freeze({ SG.Table, SG.Night }), table.freeze({ SG.Work }) }),
	Events = table.freeze({ table.freeze({ EG.Event, EG.Schedule }), table.freeze({ EG.Server }) }),
})

function MoonContentRules.groups(lines: { MoonRules.StatLine }): { Group }
	local out: { Group } = {}
	local into: Group? = nil
	for _, line in lines do
		local head = line :: { heading: string, group: string? }
		if head.heading ~= nil then
			into = { id = head.group, heading = head.heading, facts = {} }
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

function MoonContentRules.events(facts: EventFacts, E: EventsRules.Words, ids: EventIds): { Group }
	local status = facts.status
	local event: Group = { id = ids.Event, heading = E.EventHeading, state = status.state, tag = true, facts = {} }
	if status.source ~= nil then
		table.insert(event.facts, { label = E.SourceLabel, value = status.source })
	end
	if status.ends ~= nil then
		table.insert(event.facts, { label = E.EndsLabel, value = status.ends })
	end
	for _, label in facts.venues do
		table.insert(event.facts, { label = label, value = E.On })
	end
	local schedule: Group = {
		id = ids.Schedule,
		heading = E.ScheduleHeading,
		state = string.format(E.Every, E.Cadence),
		facts = {},
	}
	local nights = facts.schedule
	if nights ~= nil then
		for _, r in nights do
			table.insert(schedule.facts, { label = r.night, value = r.when, current = r.ahead == 0 })
		end
	end
	local server: Group = {
		id = ids.Server,
		heading = E.ServerHeading,
		facts = {
			{ label = E.PlayersLabel, value = facts.players },
			{ label = E.TimeLabel, value = facts.clock },
			{ label = E.WeatherLabel, value = facts.weather },
			{ label = E.CrowdLabel, value = facts.crowd },
		},
	}
	return { event, schedule, server }
end

function MoonContentRules.factRows(group: Group): { HudTypes.ListRowSpec }
	local out: { HudTypes.ListRowSpec } = {}
	for _, fact in group.facts do
		local state: HudNames.PickState = if fact.current == true
			then HudNames.PickState.Selected
			else HudNames.PickState.Rest
		table.insert(out, { name = fact.label, value = fact.value, state = state })
	end
	return out
end

function MoonContentRules.factWidth(
	group: Group,
	measure: (text: string, tier: HudNames.Tier) -> number,
	W: Widths
): number
	local Tier = HudListRules.Tier
	local w = measure(group.heading, Tier.Title)
	local state = group.state
	if state ~= nil then
		w += W.RowGap + measure(state, Tier.Count) + (if group.tag == true then 2 * W.TagPaddingX else 0)
	end
	for _, fact in group.facts do
		w = math.max(w, measure(fact.label, Tier.FactName) + W.RowGap + measure(fact.value, Tier.FactValue))
	end
	return math.ceil(w)
end

function MoonContentRules.titleGap(H: Heights): number
	return H.SectionGap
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
