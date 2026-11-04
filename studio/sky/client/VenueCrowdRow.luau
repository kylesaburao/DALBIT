--!strict
-- The STAFF panel's CROWD row of a show venue (brief 42 answers 37 and 49; README section 15): what it shows, as pure
-- Luau on plain values, so PanelVenueCrowd draws from it and the offline test (studio/sky/tests/venuecrowd.luau)
-- drives it.
--   VenueCrowdRow.state(order, setting, level, auto, format) -> State
--     order: the tabs' settings (Kit.ShowCrowd.order); setting: the venue's Setting_<id> (nil before it is known);
--     level: its Level_<id> (nil before it is known); auto: the Auto setting; format: Auto's state with its level
--     (Kit.ShowCrowd.autoFormat). lit: the tab lit, the setting when it is one of order, else nil. text: the heading's
--     state, the setting, or Auto with the level it resolves to (format), "" while nothing is known.
--   VenueCrowdRow.event(on, onWord, offWord) -> Event
--     a venue with its own event: its EVENT action lit while the event is on (on: its Event_<id> is true), and the
--     request's word for a press: offWord while it is on, else onWord.
-- Types: State, Event.
-- ModuleScript at ReplicatedStorage.DalbitSky.VenueCrowdRow. Mirror of studio/sky/client/VenueCrowdRow.luau in the
-- project folder.
local VenueCrowdRow = {}

export type State = { lit: string?, text: string }
export type Event = { lit: boolean, word: string }

function VenueCrowdRow.state(order: { string }, setting: unknown, level: unknown, auto: string, format: string): State
	local lit = if type(setting) == "string" and table.find(order, setting) ~= nil then setting else nil
	if lit == nil then
		return { lit = nil, text = "" }
	elseif lit == auto and type(level) == "string" then
		return { lit = lit, text = string.format(format, lit, level) }
	end
	return { lit = lit, text = lit }
end

function VenueCrowdRow.event(on: boolean, onWord: string, offWord: string): Event
	return { lit = on, word = if on then offWord else onWord }
end

return table.freeze(VenueCrowdRow)
