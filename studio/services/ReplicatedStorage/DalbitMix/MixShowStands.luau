--!strict
-- MixShowStands: the ShowStands attribute's one encoding (brief 61 item 148: while a player holds HANMADANG's decks at Set01, both
-- of its stands 2 and 3 light). The server writes the stands a player plays at as one string on the show venue's Configuration,
-- beside Kit.ShowVenueAttr's DjSet; the stadium's DJ front lights read it. Pure Luau, no Roblox API; requires MixVenueNames.
--   MixShowStands.Attr                       the attribute's name (MixVenueNames.Attr.ShowStands)
--   MixShowStands.encode(stands) -> string   the stand indexes joined by MixVenueNames.Encoding.StandSeparator, in their
--       order
--   MixShowStands.decode(value) -> ({ number }?, boolean)   the stand indexes the value names, and whether it was readable: nil
--       and true for nil or an empty string (no player holds the decks); nil and false for any other value that isn't whole
--       positive indexes joined by the separator (the caller warns)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixShowStands. Tested by tests/mix_show_stands.luau.
local MixVenueNames = require("./MixVenueNames")

local SEPARATOR = MixVenueNames.Encoding.StandSeparator

local MixShowStands = {}

MixShowStands.Attr = MixVenueNames.Attr.ShowStands

function MixShowStands.encode(stands: { number }): string
	local parts: { string } = {}
	for _, stand in stands do
		table.insert(parts, tostring(stand))
	end
	return table.concat(parts, SEPARATOR)
end

function MixShowStands.decode(value: unknown): ({ number }?, boolean)
	if value == nil or value == "" then
		return nil, true
	end
	if type(value) ~= "string" then
		return nil, false
	end
	local stands: { number } = {}
	for _, part in string.split(value, SEPARATOR) do
		local stand = tonumber(part)
		if stand == nil or stand < 1 or stand % 1 ~= 0 then
			return nil, false
		end
		table.insert(stands, stand)
	end
	return stands, true
end

return table.freeze(MixShowStands)
