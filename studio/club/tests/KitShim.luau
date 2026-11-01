--!strict
-- Kit and Plan for the club's offline tests: a thin wrapper over studio/npc/tests/kitload.luau, which loads Kit's
-- source behind the Roblox stubs of studio/npc/tests/kit.luau (their one source). A test run through
-- studio/gates/luau_bundle.py with the sources `kit studio/npc/tests/kit.luau` reads Kit's text and the stubs' host
-- as its `...` and hands both here:
--     local kitSrc, stubsHostSrc = ...
--     local Kit, Plan = require("./KitShim")(kitSrc, stubsHostSrc)
-- Plan is studio/build/Plan.luau, the table Kit's `require(script.Parent.Plan)` returns, so a test and Kit hold one
-- Plan. Not a suite: the tests that require it name their own run commands.
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../../build/Plan")

local MODULE = "KitShim"

local function load(kitSrc: string, stubsHostSrc: string): (any, any)
	assert(type(kitSrc) == "string", MODULE .. ": pass Kit's source (luau_bundle.py's `kit`; see the test's header)")
	assert(
		type(stubsHostSrc) == "string",
		MODULE .. ": pass studio/npc/tests/kit.luau's text (a luau_bundle.py source; see the test's header)"
	)
	return KitLoad.load(kitSrc, stubsHostSrc, Plan), Plan
end

return load
