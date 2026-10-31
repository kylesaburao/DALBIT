-- The B2B DJs' early arrivals (brief 18 item 24, the user: "Occasionally, a DJ should already have entered earlier and
-- is just lounging in the club waiting for the event to start"): before an auto event night's dusk, each B2B DJ, with
-- chance cfg.EarlyChance, comes in early and lounges in the club until the event starts. Pure Luau, so ClubLife runs
-- it and the offline tests (studio/club/tests/early.luau) drive it. cfg is Kit.ClubLife.B2B (EarlyChance, EarlyWindow:
-- { least, most } seconds of running sky before the dusk).
--
--   EarlyDjs.new()                                       -- a state with no night drawn
--   EarlyDjs.step(state, untilDusk, cancelled, rng, cfg, n)
--       -- whether each of the n DJs should be in the club early now: { [i] = boolean }. untilDusk is the seconds of
--       -- running sky until the next event night's dusk (NightCount.untilEvent: 0 while one is dark, frozen while the
--       -- sky is held), nil when unknown (early arrivals off); cancelled is true while the event night is dark but
--       -- its own event is not on (staff ended it).
-- The draw: once untilDusk is inside the window (at most EarlyWindow[2]), each DJ is drawn once for that night: early
-- with chance EarlyChance, at a lead uniform in the window; outside the window the draw is forgotten, so each night
-- draws afresh. A DJ drawn early is due once untilDusk is at or under its lead: a server starting inside the window, or
-- a jump of the sky clock past the lead, brings it at once; a jump back out of the window sends it away. Through the
-- dark night it stays (the event takes it to the booth) unless the night is cancelled.
-- ModuleScript at ServerScriptService.DalbitClub.EarlyDjs. Mirror of studio/club/EarlyDjs.luau in the project folder.
local EarlyDjs = {}

export type State = { leads: { [number]: number | false }? }
export type Rng = { NextNumber: (any, number?, number?) -> number }

function EarlyDjs.new(): State
	return { leads = nil }
end

function EarlyDjs.step(state: State, untilDusk: number?, cancelled: boolean, rng: Rng, cfg, n: number): { boolean }
	local out = {}
	for i = 1, n do
		out[i] = false
	end
	local least, most = cfg.EarlyWindow[1], cfg.EarlyWindow[2]
	if untilDusk == nil or untilDusk > most then
		state.leads = nil
		return out
	end
	if not state.leads then
		local leads = {}
		for i = 1, n do
			leads[i] = if rng:NextNumber() < cfg.EarlyChance then rng:NextNumber(least, most) else false
		end
		state.leads = leads
	end
	if cancelled then
		return out
	end
	for i = 1, n do
		local lead = (state.leads :: { [number]: number | false })[i]
		out[i] = lead ~= false and lead ~= nil and untilDusk <= lead
	end
	return out
end

return table.freeze(EarlyDjs)
