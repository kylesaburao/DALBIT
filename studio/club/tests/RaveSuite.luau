--!strict
-- The rave tests' shared start (studio/club/tests/rave.luau's header names the set): the sources rave.sh hands every
-- part as its `...`, the test runner and its checks, and Kit and Plan loaded from their sources. Not a suite: each part
-- (rave.luau, rave_hook.luau, rave_bus.luau, rave_room.luau, rave_runner.luau) requires it and names its
-- own command.
--   RaveSuite.new(...) -> Suite, from the part's `...` (rave.sh's sources, in its order):
--     planSrc, kitSrc, rigSrc (ClubRig), baseSrc (ClubRig at rave.sh's BASE, its hook lines stripped: the template),
--     raveSrc (RaveRig), partSrcs (RaveRig's parts, in RAVE_PARTS' order), clubPartSrcs (ClubRig's parts, in
--     CLUB_PARTS' order), clubPart(name) (one of them by name);
--     BASE keeps its own flash gate (a flash at least a flash gap after the last, which then moves to it), the strict
--     gap each of today's lamps keeps on its own (FlashGuard.emitter);
--     test(name, fn) runs fn and prints its PASS or FAIL line; truthy(v, what) and near(a, b, what) fail the test;
--     IMPORT_CHECK, the name of the one test `rave.sh --imports-only` runs (rave_room's; a last source "imports-only"
--     asks for it, and test then skips every other name);
--     finish() prints the totals and ALL PASS, or errors naming the failed tests;
--     Kit, Plan and CLIENT (Kit.ClubLife.Client), from their sources, Kit viewed with Kit.ShowCoord's Pattern.Enabled
--     and Landing.Enabled off (the rave parts are the flags-off regression set; the coord harness suites
--     coord_harness_eclipse* and coord_harness_stadium* run the same rigs flags on); enumProxy(path), the stand-in Enum;
--     GLOBALS, the Luau built-ins a script run in a stand-in environment reads (the mock's and Kit's).
-- The runner's counts are the Suite's own.
local RaveRoblox = require("./RaveRoblox")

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
}

-- RaveRig's parts (its strict siblings, rave.sh's sources after RaveRig, in this order): each runs in the mock's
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
	"RigSight",
	"RigSession",
	"RigClub",
	"RaveRigVenue",
	"ClubAir",
	"PlayerOnAir",
})
-- ClubRig's parts after them (its strict ClubRig* modules, in this order), each run in the mock's globals on its first require, as RaveRig's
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
-- the sources before RaveRig's parts: Plan, Kit, ClubRig, BASE's and RaveRig
local LEAD_SOURCES = 5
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
-- Enum.RenderPriority's item paths' start, whose Value is RaveRoblox.renderPriority's
local RENDER_PRIORITY_PATH = "Enum.RenderPriority."
local VALUE = "Value"
local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(t: any, k: any)
			if k == VALUE and string.sub(path, 1, #RENDER_PRIORITY_PATH) == RENDER_PRIORITY_PATH then
				return RaveRoblox.renderPriority(string.sub(path, #RENDER_PRIORITY_PATH + 1))
			end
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
-- Kit with both pattern-slot flags off (Kit.ShowCoord.Pattern.Enabled and Landing.Enabled), every other value the
-- repo's: the rave parts are the flags-off regression set, and the coord harness suites
-- (club/tests/show/coord_harness_eclipse* and coord_harness_stadium*) cover the same rigs with the flags on
local function flagsOff(Kit: any): any
	local coord = table.clone(Kit.ShowCoord)
	local pattern = table.clone(Kit.ShowCoord.Pattern)
	pattern.Enabled = false
	local landing = table.clone(Kit.ShowCoord.Landing)
	landing.Enabled = false
	coord.Pattern, coord.Landing = pattern, landing
	return setmetatable({ ShowCoord = coord }, { __index = Kit })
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
	local planSrc, kitSrc, rigSrc, baseSrc, raveSrc = ...
	assert(
		planSrc and kitSrc and rigSrc and baseSrc and raveSrc,
		"run through studio/club/tests/rave.sh (see rave.luau's header)"
	)
	local sources = table.pack(...)
	local expectedSources = LEAD_SOURCES + #RAVE_PARTS + #CLUB_PARTS
	local importsOnly = sources.n == expectedSources + 1 and sources[sources.n] == IMPORTS_ONLY
	if importsOnly then
		print("RAVE IMPORT CALIBRATION ONLY (the complete Rave suite is not running)")
	end
	assert(sources.n == expectedSources or importsOnly, "rave.sh passes RaveRig's parts and ClubRig's parts in order")
	local partSrcs = table.move(sources, LEAD_SOURCES + 1, LEAD_SOURCES + #RAVE_PARTS, 1, {})
	local clubPartSrcs = table.move(sources, LEAD_SOURCES + 1 + #RAVE_PARTS, expectedSources, 1, {})
	-- ClubRig's part by name, for the pins on its source
	local function clubPart(name: string): string
		return assert(clubPartSrcs[table.find(CLUB_PARTS, name) :: number], name)
	end
	local kitModules = {}
	kitModules.Plan = loadKit(planSrc, "Plan", kitModules)
	local Kit = flagsOff(loadKit(kitSrc, "Kit", kitModules))
	local test, finish = runner(importsOnly)
	return table.freeze({
		planSrc = planSrc,
		kitSrc = kitSrc,
		rigSrc = rigSrc,
		baseSrc = withoutHook(baseSrc),
		raveSrc = raveSrc,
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
	})
end

return table.freeze(RaveSuite)
