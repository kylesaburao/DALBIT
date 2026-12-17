--!strict
-- Staff banner delivery. The text and optional panel sequence travel together across filtering.
-- Chat and legacy clients omit the sequence. The verdict stays first after the reply verb.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local StaffRules = require("./StaffRules")
local SkyBanner = {}
-- The banner (request's entry point for "Banner"): the sender's text filtered for broadcast (TextService), then set on
-- SkySync with the time, for every client's Banner. A filter that fails refuses it. The sender is answered with
-- ("BannerAnswer", Taken or Refused), so their panel clears the field only for a banner that is up. Yields.
function SkyBanner.sender(
	remote: RemoteEvent,
	max: number,
	publishBanner: (string) -> ()
): (string, Player, number?) -> ()
	return function(text: string, player: Player, sequence: number?)
		local line = StaffRules.banner(text, max)
		if line == nil then
			remote:FireClient(player, N.Request.BannerAnswer, N.BannerAnswer.Refused, sequence)
			return -- not one line of at most Banner.Max characters: request's `ok` already refused it
		end
		local ok, shown = pcall(function(): string
			local result = TextService:FilterStringAsync(line, player.UserId, Enum.TextFilterContext.PublicChat)
			return result:GetNonChatStringForBroadcastAsync()
		end)
		if not ok or type(shown) ~= "string" or shown == "" then
			warn("DalbitSky: the banner from " .. player.Name .. " could not be filtered; not shown")
			remote:FireClient(player, N.Request.BannerAnswer, N.BannerAnswer.Refused, sequence)
			return
		end
		publishBanner(shown)
		remote:FireClient(player, N.Request.BannerAnswer, N.BannerAnswer.Taken, sequence)
	end
end
return table.freeze(SkyBanner)
