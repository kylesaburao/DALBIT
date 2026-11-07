--!strict
-- The repo's Kit, loaded offline for the tests that take its source as text (the luau_bundle.py `kit` source, the
-- chunk studio/gates/kit_source.py writes), each test its own copy in memory: nothing is written to disk and no test
-- reads another suite's files. Kit runs with the Roblox stubs of studio/npc/tests/kit.luau in front of it (their one
-- source, between that file's BEGIN STUBS and END STUBS marker lines; its header says why Kit needs them offline), so
-- it loads exactly as it would from a stubbed copy on disk. Its `require(script.Parent.Plan)` gets the Plan the test
-- passes in (studio/build/Plan.luau, required directly).
--
--     local KitLoad = require("<relative path>/npc/tests/kitload")
--     local Plan = require("<relative path>/build/Plan")
--     local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
--
-- `stubsHostSrc` is studio/npc/tests/kit.luau's text, passed to the test as a luau_bundle.py source. A test helper,
-- not a suite: the tests that require it run it.

local STUBS_OPEN = "-- BEGIN STUBS"
local STUBS_CLOSE = "-- END STUBS"
local NEWLINE = "\n"
local KIT_CHUNK = "Kit"
local MODULE = "kitload"

local KitLoad = {}

-- The stub block of the host's text: from its BEGIN STUBS line to its END STUBS line, both included.
function KitLoad.stubs(hostSrc: string): string
	local first = string.find(hostSrc, NEWLINE .. STUBS_OPEN, 1, true)
	assert(first ~= nil, MODULE .. ": no " .. STUBS_OPEN .. " line in the stubs' host")
	local close = string.find(hostSrc, NEWLINE .. STUBS_CLOSE, first, true)
	assert(close ~= nil, MODULE .. ": no " .. STUBS_CLOSE .. " line in the stubs' host")
	local lineEnd = string.find(hostSrc, NEWLINE, close + 1, true)
	local last = if lineEnd ~= nil then lineEnd - 1 else #hostSrc
	return string.sub(hostSrc, first + 1, last)
end

-- Kit, from its source with the host's stubs in front; Kit's require of Plan returns `plan`. `globals`, when given,
-- are extra globals Kit loads with (studio/club/tests/KitReads.luau's stand-in `table` library).
function KitLoad.load(kitSrc: string, stubsHostSrc: string, plan: any, globals: { [string]: any }?): any
	local env: { [string]: any } = setmetatable({}, { __index = getfenv(1) }) :: any
	if globals ~= nil then
		for name, value in globals do
			env[name] = value
		end
	end
	env.require = function(m: any): any
		local stubScript = rawget(env, "script")
		assert(stubScript ~= nil and m == stubScript.Parent.Plan, MODULE .. ": Kit requires only Plan offline")
		return plan
	end
	local chunk, err = loadstring(KitLoad.stubs(stubsHostSrc) .. NEWLINE .. kitSrc, KIT_CHUNK)
	assert(chunk ~= nil, MODULE .. ": Kit does not compile: " .. tostring(err))
	setfenv(chunk, env)
	return chunk()
end

return table.freeze(KitLoad)
