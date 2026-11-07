--!strict
-- Offline tests for VenueHeadLimits, the Beams fields the show compile reads. Run from the repo root:
--     luau studio/club/tests/show/venue_head_limits.luau
-- Each test names the failure it catches. It prints one line per test and ends with the totals; it exits with an error
-- when a test fails.
local VenueBeams = require("../../client/VenueBeams")
local VenueHeadLimits = require("../../client/VenueHeadLimits")

local ID = "testVenue"
local NOT_A_TABLE = "the venue's Beams is not a table; its heads and lasers keep today's limits (" .. ID .. ")"
local HEAD_RANGE, HEAD_TILT, MAX_TILT = 300, 120, 180 -- valid values for the tests' Beams; MAX_TILT is the range's top
local BAD = -1 -- out of every range the tests' fields have
local QUARTER = math.pi / 2

local passed = 0
local function test(name: string, body: () -> ())
	body()
	passed += 1
	print("ok " .. name)
end

-- the warner the show compile passes: any warning aborts
local function fail(reason: string, _detail: string?)
	error(reason)
end

-- a warner that collects its lines as ClubWarn's would write them
local function collector(): ((string, string?) -> (), { string })
	local lines: { string } = {}
	return function(reason: string, detail: string?)
		table.insert(lines, reason .. (if detail ~= nil then " (" .. detail .. ")" else ""))
	end,
		lines
end

test("reads only its two fields", function()
	-- Catches a read of any other Beams field, which would stale the saved numerics on every cone or laser edit.
	local reads: { string } = {}
	local beams = setmetatable({}, {
		__index = function(_: unknown, key: string): number
			table.insert(reads, key)
			return 1
		end,
	})
	VenueHeadLimits.of({ Id = ID, Beams = beams }, fail)
	table.sort(reads)
	assert(table.concat(reads, ",") == "HeadRange,HeadTiltMax", "read " .. table.concat(reads, ","))
end)

test("no Beams and a non-table Beams", function()
	-- Catches a venue with no Beams warning, and a bad Beams passing or no longer aborting the compile, whose warner errors.
	local warn, lines = collector()
	assert(rawequal(VenueHeadLimits.of({ Id = ID }, warn), VenueHeadLimits.NONE), "no Beams: not NONE")
	assert(#lines == 0, "no Beams warned")
	assert(rawequal(VenueHeadLimits.of({ Id = ID, Beams = BAD }, warn), VenueHeadLimits.NONE), "bad Beams: not NONE")
	assert(lines[1] == NOT_A_TABLE, "bad Beams warned: " .. tostring(lines[1]))
	assert(not pcall(VenueHeadLimits.of, { Id = ID, Beams = BAD }, fail), "a non-table Beams did not abort")
end)

test("the ranges and the tilt's conversion", function()
	-- Catches a limit out of range reaching the show, or the tilt left in degrees.
	local warn, lines = collector()
	local good = VenueHeadLimits.of({ Id = ID, Beams = { HeadRange = HEAD_RANGE, HeadTiltMax = MAX_TILT } }, warn)
	assert(good.headRange == HEAD_RANGE, "headRange")
	assert(good.headTiltMax == math.rad(MAX_TILT) - QUARTER, "headTiltMax")
	assert(#lines == 0, "good values warned")
	for _, bad in { BAD, 0, math.huge, 0 / 0 } do
		assert(VenueHeadLimits.of({ Id = ID, Beams = { HeadRange = bad } }, warn).headRange == nil, "bad range kept")
		assert(VenueHeadLimits.of({ Id = ID, Beams = { HeadTiltMax = bad } }, warn).headTiltMax == nil, "bad tilt kept")
	end
	local over = VenueHeadLimits.of({ Id = ID, Beams = { HeadTiltMax = MAX_TILT + 1 } }, warn)
	assert(over.headTiltMax == nil, "a tilt over the top kept")
	assert(not pcall(VenueHeadLimits.of, { Id = ID, Beams = { HeadRange = BAD } }, fail), "a bad range did not abort")
	assert(not pcall(VenueHeadLimits.of, { Id = ID, Beams = { HeadTiltMax = BAD } }, fail), "a bad tilt did not abort")
end)

test("VenueBeams delegates, with its warnings in order", function()
	-- Catches the delegation moving the head limits' warnings against the other fields', or its values differing.
	local beams = { LaserPitchCurve = BAD, HeadTiltMax = BAD, HeadRange = BAD, LaserRange = BAD }
	local warn, lines = collector()
	VenueBeams.of({ Id = ID, Beams = beams }, warn)
	local order = { "LaserPitchCurve", "HeadTiltMax", "HeadRange", "LaserRange" }
	assert(#lines == #order, "warning count " .. #lines)
	for i, name in order do
		assert(string.find(lines[i], "Beams." .. name, 1, true) ~= nil, "warning " .. i .. ": " .. lines[i])
	end
	local good = { HeadRange = HEAD_RANGE, HeadTiltMax = HEAD_TILT }
	local viaBeams = VenueBeams.of({ Id = ID, Beams = good }, fail)
	local viaLimits = VenueHeadLimits.of({ Id = ID, Beams = good }, fail)
	assert(viaBeams.headRange == viaLimits.headRange, "headRange differs")
	assert(viaBeams.headTiltMax == viaLimits.headTiltMax, "headTiltMax differs")
	assert(rawequal(VenueBeams.kit, VenueHeadLimits.kit), "VenueBeams.kit does not delegate")
	assert(rawequal(VenueBeams.manifest, VenueHeadLimits.manifest), "VenueBeams.manifest does not delegate")
end)

print(passed .. " passed")
