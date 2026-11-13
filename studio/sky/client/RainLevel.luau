--!strict
-- The rain level (phase 5d; docs/detail-notes/5d/time-of-day.md section 6), 0 (dry) to 1 (a full shower), at
-- server time `now`, from ReplicatedStorage.SkySync: its RainStart and RainEnd (the shower the server plans,
-- ServerScriptService.DalbitSky.Sky) and its Rain Configuration's inS and outS (Kit.Atmosphere.Rain), by
-- RainFade.level: the level rises linearly over inS from RainStart and falls linearly over outS from RainEnd, the
-- lower of the two; with no RainStart it is 0, and with no RainEnd (a staff shower) it never falls. The server
-- rewrites the two so the level never jumps. The one formula for every reader: the clients' rain (StreetRain) and overcast (Weather), SkyCycle's
-- rain look and the rain sounds.
-- ModuleScript at ReplicatedStorage.DalbitSky.RainLevel. Mirror of studio/sky/client/RainLevel.luau in the project folder.
local N = require("./SkyNames")
local RainFade = require("./RainFade")

return function(sync: Instance, now: number): number
	local start = sync:GetAttribute(N.Attr.RainStart)
	if type(start) ~= "number" then
		return 0
	end
	local rain = sync:FindFirstChild(N.Inst.Rain)
	if rain == nil then
		return 0
	end
	local inS = rain:GetAttribute(N.Attr.inS)
	local outS = rain:GetAttribute(N.Attr.outS)
	if type(inS) ~= "number" or type(outS) ~= "number" then
		return 0
	end
	local finish = sync:GetAttribute(N.Attr.RainEnd)
	return RainFade.level(start, if type(finish) == "number" then finish else nil, now, inS, outS)
end
