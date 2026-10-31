-- JOIN MY TABLE's entry point on the client (brief 29; agreed with builder2): the MENU panel shows its JOIN chip, beside
-- CHECK at grill and trench tables, only while this module exists, and a press calls require(PartyClient).openJoin().
-- openJoin opens the picker of the players in the server (ReplicatedStorage.DalbitNpcs.PartyHud draws it through
-- HudText and binds itself here); a pick sends ("invite", userId) over the invite remote ReplicatedStorage.DalbitFood.
-- <Kit.Food.Eat.RemotesName>.<Kit.Party.Remote>, which HostDesk makes. A press before PartyHud has bound waits for it.
--   PartyClient.openJoin()   -- opens the picker (a second press closes it)
--   PartyClient.bind(fn)     -- PartyHud's: fn() opens or closes the picker
-- ModuleScript at ReplicatedStorage.DalbitFood.PartyClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/PartyClient.luau in the project folder.
local PartyClient = {}

local opener: (() -> ())? = nil
local waiting = false

function PartyClient.openJoin()
	if opener then
		opener()
	else
		waiting = true
	end
end

function PartyClient.bind(fn: () -> ())
	opener = fn
	if waiting then
		waiting = false
		fn()
	end
end

return PartyClient
