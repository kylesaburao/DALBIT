--!strict
-- Kit for the player folder's offline tests: a thin wrapper over studio/npc/tests/kitload.luau, the one source of the
-- Roblox stubs Kit loads with offline. A test's header runs it through luau_bundle.py with two sources, Kit's (`kit`,
-- the chunk studio/gates/kit_source.py writes) and the stubs' host (studio/npc/tests/kit.luau), and passes them on:
--
--     python3 studio/gates/luau_bundle.py <test> kit studio/npc/tests/kit.luau
--     local Kit = require("./kit_arg").load(...)
--
-- load(kitSrc, stubsHostSrc) returns Kit loaded by KitLoad.load with studio/build/Plan.luau as its Plan (plain data
-- that requires nothing). Nothing is written to disk. A missing source raises an error that names this module and the
-- header command.
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../../build/Plan")

local MODULE = "kit_arg"
local USAGE = "python3 studio/gates/luau_bundle.py <test> kit studio/npc/tests/kit.luau"

export type Kit = { [string]: any }

local function load(kitSrc: string?, stubsHostSrc: string?): Kit
	if kitSrc == nil or kitSrc == "" or stubsHostSrc == nil or stubsHostSrc == "" then
		error(MODULE .. ": pass Kit's source and studio/npc/tests/kit.luau's; run the test as: " .. USAGE, 2)
	end
	return KitLoad.load(kitSrc, stubsHostSrc, Plan)
end

return table.freeze({ load = load })
