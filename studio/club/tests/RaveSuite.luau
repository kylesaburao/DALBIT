--!strict
-- The rave tests' shared start (studio/club/tests/rave.luau's header names the set): the sources rave.sh hands every
-- part as its `...`, the test runner and its checks, and Kit and Plan loaded from their sources. Not a suite: each part
-- (rave.luau, rave_hook.luau, rave_bus.luau, rave_room.luau, rave_runner.luau) requires it and names its
-- own command.
--   RaveSuite.new(...) -> Suite, from the part's `...` (rave.sh's sources, in its order):
--     planSrc, kitSrc, rigSrc (ClubRig), baseSrc (ClubRig at rave.sh's BASE, its hook lines stripped: the template),
--     raveSrc (RaveRig), prevSrc (ClubRig at PREV), splitSrc (ClubRig at SPLIT), partSrcs (RaveRig's parts, in
--     RAVE_PARTS' order), clubPartSrcs (ClubRig's parts, in CLUB_PARTS' order), clubPart(name) (one of them by name);
--     BASE, PREV and SPLIT each take today's carried flash gate (withCarriedGate), so they differ from it only as written;
--     test(name, fn) runs fn and prints its PASS or FAIL line; truthy(v, what) and near(a, b, what) fail the test;
--     IMPORT_CHECK, the name of the one test `rave.sh --imports-only` runs (rave_room's; a last source "imports-only"
--     asks for it, and test then skips every other name);
--     finish() prints the totals and ALL PASS, or errors naming the failed tests;
--     Kit, Plan and CLIENT (Kit.ClubLife.Client), from their sources; enumProxy(path), the stand-in Enum;
--     GLOBALS, the Luau built-ins a script run in a stand-in environment reads (the mock's and Kit's);
--     sourceChunk(src, name, env) -> a source's main chunk under the globals env, ready to call, its source compiled once in
--     the process.
-- The runner's counts are the Suite's own.
local RaveSuite = {}

-- a helper over the fake world, whose values are dynamic (RaveRoblox.Fake)
export type Helper = (...any) -> ...any
-- the suite one part runs on; Kit, Plan and CLIENT are loaded from their sources with loadstring, so any
export type Suite = {
	planSrc: string,
	kitSrc: string,
	rigSrc: string,
	baseSrc: string,
	raveSrc: string,
	prevSrc: string,
	splitSrc: string,
	partSrcs: { string },
	clubPartSrcs: { string },
	clubPart: (name: string) -> string,
	RAVE_PARTS: { string },
	CLUB_PARTS: { string },
	test: (name: string, fn: Helper) -> (),
	truthy: (v: any, what: string) -> (),
	near: (a: any, b: any, what: string) -> (),
	finish: () -> (),
	IMPORT_CHECK: string,
	enumProxy: (path: string) -> any,
	Kit: any,
	Plan: any,
	CLIENT: any,
	GLOBALS: { [string]: any },
	sourceChunk: (src: string, name: string, env: any) -> Helper,
}

-- RaveRig's parts (its strict siblings, rave.sh's sources after PREV's ClubRig, in this order): each runs in the mock's
-- globals, as RaveRig does, on its first require in a world
local RAVE_PARTS = table.freeze({
	"RaveRigState",
	"RaveRigBeat",
	"RaveRigCones",
	"BeamCast",
	"LaserSystem",
	"LaserAims",
	"RaveRigLoop",
	"RaveRigHaze",
	"DjLight",
	"RaveRigDj",
	"RigSession",
	"RigClub",
	"RaveRigVenue",
})
-- ClubRig at rave.sh's SPLIT (the last one-file ClubRig) after them, then ClubRig's parts (its strict ClubRig* modules,
-- in this order), each run in the mock's globals on its first require, as RaveRig's
local CLUB_PARTS = table.freeze({
	"ClubRigNames",
	"ClubRigBus",
	"ClubRigConfig",
	"ClubRigFixtures",
	"ClubRigState",
	"ClubRigLevels",
	"ClubRigHook",
	"ClubRigDrops",
	"ClubRigLook",
	"ClubRigHeads",
	"ClubRigHaze",
	"ClubRigPars",
	"ClubRigLed",
	"ClubRigLasers",
	"ClubRigHalo",
	"ClubRigInlay",
})
-- the sources before RaveRig's parts: Plan, Kit, ClubRig, BASE's, RaveRig and PREV's
local LEAD_SOURCES = 6
-- the extra last source of `rave.sh --imports-only`, and the one test that mode runs
local IMPORTS_ONLY = "imports-only"
local IMPORT_CHECK = "adapter: real published numerics load through mock RaveRigVenue dependencies"

-- the Luau built-ins a stand-in environment falls back to (its own fields first)
local GLOBALS = table.freeze({
	assert = assert,
	error = error,
	getmetatable = getmetatable,
	setmetatable = setmetatable,
	ipairs = ipairs,
	pairs = pairs,
	next = next,
	pcall = pcall,
	xpcall = xpcall,
	print = print,
	rawequal = rawequal,
	rawget = rawget,
	rawlen = rawlen,
	rawset = rawset,
	select = select,
	tonumber = tonumber,
	tostring = tostring,
	type = type,
	typeof = typeof,
	unpack = unpack,
	newproxy = newproxy,
	math = math,
	string = string,
	table = table,
	coroutine = coroutine,
	os = os,
	utf8 = utf8,
	bit32 = bit32,
	buffer = buffer,
	debug = debug,
})

-- ClubRig without its rave hook lines: the (begin)...(end) blocks and the lines ending "-- rave hook" or "-- stick wash".
-- the lines that set lastFlash in each reference ClubRig (rave.sh's BASE, PREV and SPLIT): the strobes', and SPLIT's heads'
local BASE_GATES, PREV_GATES, SPLIT_GATES = 1, 1, 2

-- The reference ClubRigs' flash gate, carried as ClubRigLook.flashes carries today's, so a comparison beside one holds on
-- every other write. It errors unless it finds count lines that set lastFlash.
local function withCarriedGate(src: string, name: string, count: number): string
	local carried, found = string.gsub(
		src,
		"%f[%w]lastFlash = clock",
		"lastFlash = if clock - lastFlash - flashGap < dt and clock - lastFlash - flashGap < flashGap "
			.. "then lastFlash + flashGap else clock"
	)
	if found ~= count then
		error(name .. "'s flash gate: " .. found .. " lines set lastFlash, not " .. count)
	end
	return carried
end

-- The template (baseSrc) is ClubRig at BASE through this.
local function withoutHook(src: string): string
	local stripped = string.gsub(
		src,
		"\t%-%- %-%-%-%- rave hook %(begin%) %-%-%-%-\n.-\t%-%- %-%-%-%- rave hook %(end%) %-%-%-%-\n",
		""
	)
	local lines = {}
	for line in string.gmatch(stripped .. "\n", "(.-)\n") do
		if not (string.find(line, "%-%- rave hook$") or string.find(line, "%-%- stick wash$")) then
			table.insert(lines, line)
		end
	end
	return table.concat(lines, "\n")
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: any, b: any, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- ---------------------------------------------------------------- Kit
local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(t: any, k: any)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		-- its path, so a logged enum reads the same in every process
		__tostring = function()
			return path
		end,
	})
end
-- a Kit-side source run behind the Roblox stand-ins Kit reads, its requires from modules
local function loadKit(src: any, name: any, modules: any)
	local env: any = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m: any)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r: any, g: any, b: any)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r: any, g: any, b: any)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = {
			new = function(x: any, y: any, z: any)
				return { X = x or 0, Y = y or 0, Z = z or 0 }
			end,
		},
	}, { __index = GLOBALS })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end

-- sourceChunk, its factories its own. A source's factory wraps it in one function on the source's own first and last
-- lines, so its line numbers, errors and tracebacks read as the source's. A call under new globals makes a new function
-- over the one compiled code, whose top-level locals are its own, so nothing a chunk holds crosses to the next. The globals
-- go on the factory, not its result: a call under the factory's compiled globals hands back one shared function. They're
-- parked after the call so no factory keeps a world.
local FACTORY_HEAD, FACTORY_TAIL = "return function(...) ", "\nend"
local PARKED_GLOBALS = table.freeze({})
local function chunkMaker(): (src: string, name: string, env: any) -> Helper
	local factories: { [string]: { [string]: any } } = {}
	return function(src: string, name: string, env: any): Helper
		local byName = factories[name]
		if byName == nil then
			byName = {}
			factories[name] = byName
		end
		local factory = byName[src]
		if factory == nil then
			local compiled, problem = loadstring(FACTORY_HEAD .. src .. FACTORY_TAIL, name)
			if compiled == nil then
				-- a source that can't compile reports as itself
				assert(loadstring(src, name))
				error(problem, 0)
			end
			factory = compiled
			byName[src] = factory
		end
		setfenv(factory, env)
		local chunk = factory()
		setfenv(factory, PARKED_GLOBALS)
		return chunk
	end
end

-- the runner: test, its counts and finish
local function runner(importsOnly: boolean)
	local passed, failed = 0, {}
	local function test(name: string, fn: Helper)
		if importsOnly and name ~= IMPORT_CHECK then
			return
		end
		local ok, err = pcall(fn)
		if ok then
			passed += 1
			print("PASS  " .. name)
		else
			table.insert(failed, name)
			print("FAIL  " .. name .. ": " .. tostring(err))
		end
	end
	local function finish()
		print(string.format("%d passed, %d failed", passed, #failed))
		if #failed > 0 then
			error("FAILED: " .. table.concat(failed, ", "))
		end
		print("ALL PASS")
	end
	return test, finish
end

function RaveSuite.new(...: string): Suite
	-- prevSrc: ClubRig at rave.sh's PREV, the hook before the bus's headDown (the headDown tests run it beside today's)
	local planSrc, kitSrc, rigSrc, baseSrc, raveSrc, prevSrc = ...
	assert(
		planSrc and kitSrc and rigSrc and baseSrc and raveSrc and prevSrc,
		"run through studio/club/tests/rave.sh (see rave.luau's header)"
	)
	local sources = table.pack(...)
	local expectedSources = LEAD_SOURCES + #RAVE_PARTS + 1 + #CLUB_PARTS
	local importsOnly = sources.n == expectedSources + 1 and sources[sources.n] == IMPORTS_ONLY
	if importsOnly then
		print("RAVE IMPORT CALIBRATION ONLY (the complete Rave suite is not running)")
	end
	assert(
		sources.n == expectedSources or importsOnly,
		"rave.sh passes RaveRig's parts, SPLIT and ClubRig's parts in order"
	)
	local partSrcs = table.move(sources, LEAD_SOURCES + 1, LEAD_SOURCES + #RAVE_PARTS, 1, {})
	local splitSrc = sources[LEAD_SOURCES + 1 + #RAVE_PARTS]
	local clubPartSrcs = table.move(sources, LEAD_SOURCES + 2 + #RAVE_PARTS, expectedSources, 1, {})
	-- ClubRig's part by name, for the pins on its source
	local function clubPart(name: string): string
		return assert(clubPartSrcs[table.find(CLUB_PARTS, name) :: number], name)
	end
	local kitModules = {}
	kitModules.Plan = loadKit(planSrc, "Plan", kitModules)
	local Kit = loadKit(kitSrc, "Kit", kitModules)
	local test, finish = runner(importsOnly)
	return table.freeze({
		planSrc = planSrc,
		kitSrc = kitSrc,
		rigSrc = rigSrc,
		baseSrc = withoutHook(withCarriedGate(baseSrc, "BASE", BASE_GATES)),
		raveSrc = raveSrc,
		prevSrc = withCarriedGate(prevSrc, "PREV", PREV_GATES),
		splitSrc = withCarriedGate(splitSrc, "SPLIT", SPLIT_GATES),
		partSrcs = partSrcs,
		clubPartSrcs = clubPartSrcs,
		clubPart = clubPart,
		RAVE_PARTS = RAVE_PARTS,
		CLUB_PARTS = CLUB_PARTS,
		test = test,
		truthy = truthy,
		near = near,
		finish = finish,
		IMPORT_CHECK = IMPORT_CHECK,
		enumProxy = enumProxy,
		Kit = Kit,
		Plan = kitModules.Plan,
		CLIENT = Kit.ClubLife.Client,
		GLOBALS = GLOBALS,
		sourceChunk = chunkMaker(),
	})
end

return table.freeze(RaveSuite)
