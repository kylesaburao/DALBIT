--!strict
-- The rain's fades (phase 5d; docs/detail-notes/5d/time-of-day.md section 6): pure Luau, no Roblox API, every value
-- passed in, so the level every reader shows (ReplicatedStorage.DalbitSky.RainLevel), the server's rewrites of
-- RainStart and RainEnd (ServerScriptService.DalbitSky.Sky) and the offline tests (studio/sky/tests/storm.luau) share
-- one rule. inS and outS are Kit.Atmosphere.Rain's (the Rain Configuration on SkySync).
--   RainFade.level(start, finish, now, inS, outS) -- the level 0..1 at server time `now`: up linearly over inS from
--                                                -- `start` (RainStart), down linearly over outS from `finish`
--                                                -- (RainEnd), the lower of the two; 0 with no start, and with no
--                                                -- finish it never falls
--   RainFade.stop(level, now, inS, outS)         -- the start and finish that show `level` at `now` and fade it out
--                                                -- from there over outS's pace
--   RainFade.rise(level, now, inS)               -- the start that shows `level` at `now` and rises from there
-- ModuleScript at ReplicatedStorage.DalbitSky.RainFade. Mirror of studio/sky/client/RainFade.luau in the project
-- folder.
local RainFade = {}

function RainFade.level(start: number?, finish: number?, now: number, inS: number, outS: number): number
	if start == nil then
		return 0
	end
	local level = (now - start) / inS
	if finish ~= nil then
		level = math.min(level, (finish + outS - now) / outS)
	end
	return math.clamp(level, 0, 1)
end

function RainFade.stop(level: number, now: number, inS: number, outS: number): (number, number)
	return now - level * inS, now - (1 - level) * outS
end

function RainFade.rise(level: number, now: number, inS: number): number
	return now - level * inS
end

return table.freeze(RainFade)
