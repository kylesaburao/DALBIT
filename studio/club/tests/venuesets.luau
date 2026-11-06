--!strict
-- Offline tests for a client script's per-venue pieces (studio/club/client/VenueSets.luau): one set per venue built once
-- and lazily, nil while its build waits, a failed build warned once and not tried again; which crossing starts a venue
-- afresh; whose bodies a scan takes; a venue's hard set; a venue's own event. Run from the repo root:
--     luau studio/club/tests/venuesets.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Venue ids and lists are
-- the tests' own.
local VenueSets = require("../client/VenueSets")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local HOME, OTHER = "home", "other"
local REASON = "no set"

local function runNow(fn: () -> ())
	fn()
end

local function noWarn(reason: string, detail: string?)
	error("unexpected warning: " .. reason .. " " .. tostring(detail))
end

test("a venue's set is built once, on the first get, and each venue has its own", function()
	local builds = 0
	local sets = VenueSets.new(function(id: string): { id: string }
		builds += 1
		return { id = id }
	end, runNow, noWarn, REASON)
	eq(builds, 0, "nothing built before a get")
	local home = sets.get(HOME)
	eq(builds, 1, "one build")
	eq(sets.get(HOME), home, "the same set again")
	eq(builds, 1, "still one build")
	local other = sets.get(OTHER)
	eq(builds, 2, "the other venue's build")
	eq(other ~= nil and other.id, OTHER, "the other venue's own set")
	eq(home ~= nil and home.id, HOME, "the first venue's own set")
end)

test("a build runs off the caller's thread: nil until it finishes, and asked for once while it waits", function()
	local pending: { () -> () } = {}
	local builds = 0
	local sets = VenueSets.new(function(_: string): boolean
		builds += 1
		return true
	end, function(fn: () -> ())
		table.insert(pending, fn)
	end, noWarn, REASON)
	eq(sets.get(HOME), nil, "not built yet")
	eq(sets.get(HOME), nil, "still not built")
	eq(#pending, 1, "one build asked for")
	pending[1]()
	eq(builds, 1, "built")
	eq(sets.get(HOME), true, "there now")
end)

test("a failed build warns once, stays nil and is not tried again", function()
	local builds = 0
	local warned: { string } = {}
	local sets = VenueSets.new(
		function(_: string): boolean
			builds += 1
			error("no source", 0)
		end,
		runNow,
		function(reason: string, detail: string?)
			table.insert(warned, reason .. " " .. tostring(detail))
		end,
		REASON
	)
	eq(sets.get(HOME), nil, "failed")
	eq(sets.get(HOME), nil, "still failed")
	eq(builds, 1, "not tried again")
	eq(#warned, 1, "warned once")
	eq(warned[1], REASON .. " " .. HOME .. ": no source", "the reason and the venue")
end)

test("entered: only on the crossing into a venue other than the default", function()
	eq(VenueSets.entered(nil, OTHER, HOME), true, "from outside")
	eq(VenueSets.entered(HOME, OTHER, HOME), true, "straight from the default")
	eq(VenueSets.entered(OTHER, OTHER, HOME), false, "staying")
	eq(VenueSets.entered(OTHER, nil, HOME), false, "leaving")
	eq(VenueSets.entered(nil, nil, HOME), false, "outside")
	eq(VenueSets.entered(nil, HOME, HOME), false, "the default's pieces never rest")
	eq(VenueSets.entered(OTHER, HOME, HOME), false, "back to the default")
end)

test("scanVenue: the venue the player is in, the default outside them all", function()
	eq(VenueSets.scanVenue(OTHER, HOME), OTHER, "in the other venue")
	eq(VenueSets.scanVenue(HOME, HOME), HOME, "in the default")
	eq(VenueSets.scanVenue(nil, HOME), HOME, "outside: the default")
end)

test("scanned: only bodies in that venue", function()
	eq(VenueSets.scanned(HOME, HOME), true, "same venue")
	eq(VenueSets.scanned(OTHER, OTHER), true, "same other venue")
	eq(VenueSets.scanned(HOME, OTHER), false, "another venue")
	eq(VenueSets.scanned(HOME, nil), false, "a body outside")
end)

test("hardOf: the list the entry names, empty with none", function()
	local list = { "a", "b" }
	local party = { [HOME] = list }
	eq(VenueSets.hardOf({ Lists = { Hard = HOME } }, party), list, "the named list")
	eq(#VenueSets.hardOf({ Lists = { Hard = OTHER } }, party), 0, "a name with no list")
	eq(#VenueSets.hardOf({ Lists = { Hard = nil } }, party), 0, "no name")
end)

test("eventOf: the Configuration's attribute, off and warned once it can't be found", function()
	local crowd = { folder = "Folder", name = "Config" }
	local attributes: { [string]: unknown } = { On = true, Off = false, Odd = "yes" }
	local config = {
		GetAttribute = function(_: any, name: string): unknown
			return attributes[name]
		end,
	}
	local function holder(name: string, child: any): any
		return {
			FindFirstChild = function(_: any, asked: string): any
				return if asked == name then child else nil
			end,
		}
	end
	local warned = 0
	local function warnOnce(_reason: string, _detail: string?)
		warned += 1
	end
	local storage = holder("Folder", holder("Config", config))
	local function eventOf(attribute: string): boolean
		return VenueSets.eventOf(storage, crowd, attribute, warnOnce)
	end
	eq(eventOf("On"), true, "on")
	eq(eventOf("Off"), false, "off")
	eq(eventOf("Odd"), false, "not a boolean")
	eq(eventOf("Absent"), false, "no attribute")
	eq(warned, 0, "no warning with the Configuration there")
	eq(VenueSets.eventOf(holder("Folder", holder("Other", config)), crowd, "On", warnOnce), false, "no Configuration")
	eq(VenueSets.eventOf(holder("Other", nil), crowd, "On", warnOnce), false, "no folder")
	eq(warned, 2, "each warned")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(table.concat(failed, ", "))
end
