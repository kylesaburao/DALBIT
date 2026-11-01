--!strict
-- The city screens' words (brief 34, docs/detail-notes/b5-features-design.md section 7, items 17 and 18): pure Luau, no
-- Roblox API, the values passed in (a ScreenConfig and the sky's state as Facts), so the client
-- (ReplicatedStorage.DalbitSky.CityScreens) and the offline tests (studio/sky/tests/screens.luau) share one rule. Every
-- result follows from the slot number, so every screen on every client shows the same slot at once.
--   ScreenContent.slot(now, period)        -- the rotation's slot number at server time `now`: whole periods since 0
--   ScreenContent.kind(config, n, facts)   -- what slot n shows (SkyNames.Slot): its place in config.Rotation, or Ad
--                                          -- for a Drones slot while no show is live and an Event slot while the
--                                          -- countdown is unknown
--   ScreenContent.ad(config, n)            -- the ad slot n shows: the slots that can show one (Ad, Drones and Event)
--                                          -- take config.Ads in turn, pass after pass of the rotation
--   ScreenContent.countdown(seconds)       -- whole minutes and seconds left, rounded up to the second
--   ScreenContent.line(config, n, facts)   -- a landscape screen's one row in slot n
--   ScreenContent.word(config, n, facts)   -- the portrait screen's word in slot n
--   ScreenContent.stack(word)              -- a word's characters one per line, top to bottom (a Korean vertical sign)
-- Facts: clock and weather, the words for the time and the weather (the EVENTS tab's: EventsRules.clock and
-- EventsRules.weather on Kit.Events); eventIn, the seconds of running sky to the next event night's dusk
-- (NightCount.untilEvent; nil when the night count is unknown); eventOn, whether an event is on (SkySync's Event);
-- drones, whether a drone show is live (DroneShow.live).
-- ModuleScript at ReplicatedStorage.DalbitSky.ScreenContent. Mirror of studio/sky/client/ScreenContent.luau in the
-- project folder.
local N = require("./SkyNames")
local S = N.Slot

local ScreenConfig = require("./ScreenConfig")

type Config = typeof(ScreenConfig)
type Ad = ScreenConfig.Ad

export type Facts = {
	clock: string,
	weather: string,
	eventIn: number?,
	eventOn: boolean,
	drones: boolean,
}

local ScreenContent = {}

local MINUTE = 60 -- seconds in a minute
local NEWLINE = "\n"

function ScreenContent.slot(now: number, period: number): number
	return math.floor(now / period)
end

-- slot n's place in the rotation (1-based) and the passes of the rotation before it
local function place(config: Config, n: number): (number, number)
	local count = #config.Rotation
	return n % count + 1, n // count
end

-- whether a slot of this kind can show an ad in its place
local function canAd(kind: string): boolean
	return kind == S.Ad or kind == S.Drones or kind == S.Event
end

function ScreenContent.kind(config: Config, n: number, facts: Facts): string
	local kind = config.Rotation[place(config, n)]
	if kind == S.Drones and not facts.drones then
		return S.Ad
	elseif kind == S.Event and facts.eventIn == nil and not facts.eventOn then
		return S.Ad
	end
	return kind
end

function ScreenContent.ad(config: Config, n: number): Ad
	local at, pass = place(config, n)
	local perPass, before = 0, 0
	for i, kind in config.Rotation do
		if canAd(kind) then
			perPass += 1
			if i < at then
				before += 1
			end
		end
	end
	local ads = config.Ads
	return ads[(pass * perPass + before) % #ads + 1]
end

function ScreenContent.countdown(seconds: number): (number, number)
	local whole = math.max(0, math.ceil(seconds))
	return whole // MINUTE, whole % MINUTE
end

-- whether the Event slot shows the event as on: an event running, or the event night's dark already here
local function eventNow(facts: Facts): boolean
	return facts.eventOn or facts.eventIn == 0
end

function ScreenContent.line(config: Config, n: number, facts: Facts): string
	local kind, lines = ScreenContent.kind(config, n, facts), config.Lines
	if kind == S.Clock then
		return string.format(lines.Clock, facts.clock, facts.weather)
	elseif kind == S.Event then
		local left = facts.eventIn
		if eventNow(facts) or left == nil then
			return lines.EventOn
		end
		return string.format(lines.Event, ScreenContent.countdown(left))
	elseif kind == S.Drones then
		return lines.Drones
	end
	return ScreenContent.ad(config, n).line
end

function ScreenContent.word(config: Config, n: number, facts: Facts): string
	local kind, words = ScreenContent.kind(config, n, facts), config.Words
	if kind == S.Clock then
		return facts.weather
	elseif kind == S.Event then
		return words.Event
	elseif kind == S.Drones then
		return words.Drones
	end
	return ScreenContent.ad(config, n).word
end

function ScreenContent.stack(word: string): string
	local chars: { string } = {}
	for _, code in utf8.codes(word) do
		table.insert(chars, utf8.char(code))
	end
	return table.concat(chars, NEWLINE)
end

return table.freeze(ScreenContent)
