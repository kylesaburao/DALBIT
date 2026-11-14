--!strict
-- A sky car's destinations as its Dests attribute carries them (brief 68; SkyCarNames.Attr.Dests, written by the server's
-- glue): each destination's bay key, SkyCarNames.Dests.Pair, its upper-case name, the destinations
-- SkyCarNames.Dests.Entry apart. Pure Luau, no Roblox API.
--   SkyCarDests.decode(text) -> ({ Dest }, number)   the destinations in the text's order, and how many pieces were
--                                                    malformed (no Pair, or an empty key or name) and left out; the
--                                                    caller warns on any. An empty text gives none and no fault
-- Dest is SkyCarRide's.
-- Test: tests/skycar_dests.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarDests. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarDests.luau.
local SkyCarNames = require("./SkyCarNames")
local SkyCarRide = require("./SkyCarRide")

type Dest = SkyCarRide.Dest

local SEP = SkyCarNames.Dests

local SkyCarDests = {}

function SkyCarDests.decode(text: string): ({ Dest }, number)
	local dests: { Dest } = {}
	local bad = 0
	if text == "" then
		return dests, bad
	end
	for _, piece in string.split(text, SEP.Entry) do
		local at = string.find(piece, SEP.Pair, 1, true)
		local key = if at ~= nil then string.sub(piece, 1, at - 1) else ""
		local name = if at ~= nil then string.sub(piece, at + #SEP.Pair) else ""
		if key == "" or name == "" then
			bad += 1
		else
			table.insert(dests, { key = key, name = name })
		end
	end
	return dests, bad
end

return table.freeze(SkyCarDests)
