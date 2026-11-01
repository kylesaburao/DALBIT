--!strict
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
--       -- sky is held, on the clock during a staff event's own hold), nil when unknown (early arrivals off); cancelled is true while the event night is dark but
--       -- its own event is not on (staff ended it).
--   EarlyDjs.mayLounge(onTiles, eventOn, vipMax)
--       -- whether an early DJ may take a VIP inlay tile to lounge: only while the event is off and the tiles hold
--       -- fewer than vipMax (Kit.ClubLife.VipMax) bodies, onTiles being the VIP dancers plus the DJs lounging there.
--       -- The cap is the inlay's outside events; the event's own dancers fill it past vipMax and the DJs go to the
--       -- booth then. Refused, the DJ waits in the vestibule.
-- The draw: once untilDusk is inside the window (at most EarlyWindow[2]), each DJ is drawn once for that night: early
-- with chance EarlyChance, at a lead uniform in the window; outside the window the draw is forgotten, so each night
-- draws afresh. A DJ drawn early is due once untilDusk is at or under its lead: a server starting inside the window, or
-- a jump of the sky clock past the lead, brings it at once; a jump back out of the window sends it away. Through the
-- dark night it stays (the event takes it to the booth) unless the night is cancelled.
-- ModuleScript at ServerScriptService.DalbitClub.EarlyDjs. Mirror of studio/club/EarlyDjs.luau in the project folder.
local EarlyDjs = {}

-- each DJ's lead (seconds before the dusk it comes in), or false when it isn't early that night
export type Leads = { [number]: number | false }
export type State = { leads: Leads? }
export type Rng = { NextNumber: (self: Rng, min: number?, max: number?) -> number }
-- Kit.ClubLife.B2B's early values: EarlyChance, EarlyWindow { least, most }
export type Cfg = { EarlyChance: number, EarlyWindow: { number } }

function EarlyDjs.new(): State
	return { leads = nil }
end

function EarlyDjs.step(state: State, untilDusk: number?, cancelled: boolean, rng: Rng, cfg: Cfg, n: number): { boolean }
	local out = {}
	for i = 1, n do
		out[i] = false
	end
	local least, most = cfg.EarlyWindow[1], cfg.EarlyWindow[2]
	if untilDusk == nil or untilDusk > most then
		state.leads = nil
		return out
	end
	local leads: Leads
	local held = state.leads
	if held ~= nil then
		leads = held
	else
		leads = {}
		for i = 1, n do
			leads[i] = if rng:NextNumber() < cfg.EarlyChance then rng:NextNumber(least, most) else false
		end
		state.leads = leads
	end
	if cancelled then
		return out
	end
	for i = 1, n do
		local lead = leads[i]
		out[i] = type(lead) == "number" and untilDusk <= lead
	end
	return out
end

function EarlyDjs.mayLounge(onTiles: number, eventOn: boolean, vipMax: number): boolean
	return not eventOn and onTiles < vipMax
end

return table.freeze(EarlyDjs)
