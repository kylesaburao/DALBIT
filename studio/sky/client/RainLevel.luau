-- The rain level (phase 5d; docs/detail-notes/5d/time-of-day.md section 6), 0 (dry) to 1 (a full shower), at
-- server time `now`, from ReplicatedStorage.SkySync: its RainStart and RainEnd (the shower the server plans,
-- ServerScriptService.DalbitSky.Sky) and its Rain Configuration's inS and outS (Kit.Atmosphere.Rain). The level
-- rises linearly over inS from RainStart and falls linearly over outS from RainEnd, the lower of the two; with no
-- RainStart it is 0, and with no RainEnd (a staff shower) it never falls. The server rewrites the two so the level
-- never jumps. The one formula for every reader: the clients' rain (Weather), SkyCycle's rain look and the rain
-- sounds.
-- ModuleScript at ReplicatedStorage.DalbitSky.RainLevel. Mirror of studio/sky/client/RainLevel.luau in the project folder.
return function(sync, now: number): number
	local start = sync:GetAttribute("RainStart")
	if type(start) ~= "number" then
		return 0
	end
	local rain = sync:FindFirstChild("Rain")
	if not rain then
		return 0
	end
	local level = (now - start) / rain:GetAttribute("inS")
	local finish = sync:GetAttribute("RainEnd")
	if type(finish) == "number" then
		local outS = rain:GetAttribute("outS")
		level = math.min(level, (finish + outS - now) / outS)
	end
	return math.clamp(level, 0, 1)
end
