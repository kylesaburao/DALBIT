--!strict
-- The build mock's sources for a test that runs studio/gates/tests/build_mock_test.luau with a harness, read from the
-- test's own run command (its header's `python3 studio/gates/luau_bundle.py <test> ...` line), so that command is the
-- one list of them. The paths after `kit` are keyed as build_mock_test.py keys them: by their path under studio/build,
-- or `../` and their path under studio/ for any other (`../services/...`, `../npc/...`); `kit`, Kit's chunk with its
-- siblings inlined, is Kit.luau. A last `ls:studio/build/Build` source lists the Build folder, so a Build module the
-- command doesn't pass yet fails by name.
--
--     local MockSources = require("<relative path>/build/tests/mock_sources")
--     local sources = MockSources.read(selfSrc, "studio/build/tests/x.luau", kitSrc, { select(n, ...) })
--
-- A test helper, not a suite: the tests that require it run it.

local MODULE = "mock_sources: "
local RUNNER = "python3 studio/gates/luau_bundle.py "
local KIT_TOKEN = "kit"
local LS_PREFIX = "ls:"
local BUILD_DIR = "studio/build/"
local STUDIO_DIR = "studio/"
local UP = "../"
local KIT_KEY = "Kit.luau"
local BUILD_KEY = "Build/"
local LUAU = "%.luau$"

local MockSources = {}

-- the sources by key: `rest` is every source after `kit`, in the command's order, its last the Build folder's listing
function MockSources.read(selfSrc: string, test: string, kitSrc: string, rest: { string }): { [string]: string }
	local command = RUNNER .. test .. " "
	local line = string.match(selfSrc, "\n%-%-%s+" .. string.gsub(command, "%p", "%%%0") .. "([^\n]*)")
	assert(line ~= nil, MODULE .. "no run command in " .. test .. "'s header")
	local paths: { string } = {}
	local afterKit = false
	for token in string.gmatch(line, "%S+") do
		if afterKit and string.sub(token, 1, #LS_PREFIX) ~= LS_PREFIX then
			table.insert(paths, token)
		end
		afterKit = afterKit or token == KIT_TOKEN
	end
	assert(#paths + 1 == #rest, string.format("%s%d paths in the header, %d sources passed", MODULE, #paths, #rest - 1))
	local sources: { [string]: string } = { [KIT_KEY] = kitSrc }
	for i, path in paths do
		local key = if string.sub(path, 1, #BUILD_DIR) == BUILD_DIR
			then string.sub(path, #BUILD_DIR + 1)
			else UP .. string.sub(path, #STUDIO_DIR + 1)
		sources[key] = rest[i]
	end
	local missing: { string } = {}
	for name in string.gmatch(rest[#rest], "[^\n]+") do
		if string.match(name, LUAU) and sources[BUILD_KEY .. name] == nil then
			table.insert(missing, name)
		end
	end
	assert(#missing == 0, MODULE .. "add to " .. test .. "'s command: " .. table.concat(missing, ", "))
	return sources
end

return table.freeze(MockSources)
