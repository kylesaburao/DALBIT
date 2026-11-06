--!strict
-- Offline tests for the venue a staff press stands in (studio/club/client/VenueAt.luau, brief 46 item 37) on the real
-- generated data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau, and the house Kit's ShowVenues: inside
-- the Zone box is the stadium, at its corners too, and past any face is nowhere; the plan's venue is a Kit.ShowVenues key;
-- a venue's Plan module read (a missing one warned and not holding the point); the Configurations (the stadium's own,
-- ECLIPSE's the default, each once with the default first). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venue_at.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local VenueAt = require("../../client/VenueAt")
local VenueNames = require("../../client/VenueNames")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local OVER = 1 -- studs past a face
local DEFAULT = "ClubLifeForTest"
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local Z = SeoulPlan.Production.Spots.Zone
local ROOT = SeoulPlan.Root.z
local VENUE = SeoulPlan.Production.Names.Venue

-- a plan point as the world's
local function point(x: number, y: number, z: number): VenueAt.Point
	return { X = x, Y = ROOT + z, Z = -y }
end

test("the plan's venue is a Kit.ShowVenues key", function()
	eq(Kit.ShowVenues[VENUE] ~= nil, true, VENUE)
	eq(Kit.ShowVenues[VENUE].Plan ~= nil, true, "its Plan")
end)

test("inside the Zone, corners included, is the venue; past any face is nowhere", function()
	local midX, midY, midZ = (Z.Min.x + Z.Max.x) / 2, (Z.Min.y + Z.Max.y) / 2, (Z.Min.z + Z.Max.z) / 2
	eq(VenueAt.of(point(midX, midY, midZ), SeoulPlan), VENUE, "the middle")
	eq(VenueAt.of(point(Z.Min.x, Z.Min.y, Z.Min.z), SeoulPlan), VENUE, "the low corner")
	eq(VenueAt.of(point(Z.Max.x, Z.Max.y, Z.Max.z), SeoulPlan), VENUE, "the high corner")
	eq(VenueAt.of(point(Z.Min.x - OVER, midY, midZ), SeoulPlan), nil, "west")
	eq(VenueAt.of(point(Z.Max.x + OVER, midY, midZ), SeoulPlan), nil, "east")
	eq(VenueAt.of(point(midX, Z.Min.y - OVER, midZ), SeoulPlan), nil, "south")
	eq(VenueAt.of(point(midX, Z.Max.y + OVER, midZ), SeoulPlan), nil, "north")
	eq(VenueAt.of(point(midX, midY, Z.Min.z - OVER), SeoulPlan), nil, "under")
	eq(VenueAt.of(point(midX, midY, Z.Max.z + OVER), SeoulPlan), nil, "over")
end)

test("the Zone holds the stage's centre", function()
	local c = SeoulPlan.Production.Spots.Floor.Centre
	eq(VenueAt.of(point(c.x, c.y, c.z), SeoulPlan), VENUE, "the stage")
end)

test("find reads each venue's Plan; a missing one warns and holds nothing", function()
	local inside = point(Z.Min.x, Z.Min.y, Z.Min.z)
	local warned: { string } = {}
	local function plans(name: string): (unknown?, string?)
		if name == Kit.ShowVenues[VENUE].Plan then
			return SeoulPlan, nil
		end
		return nil, "none"
	end
	local function warn(id: string, _why: string?)
		table.insert(warned, id)
	end
	eq(VenueAt.find(inside, Kit.ShowVenues, plans, warn), VENUE, "in the stadium")
	eq(VenueAt.find(point(Z.Min.x - OVER, 0, 0), Kit.ShowVenues, plans, warn), nil, "nowhere")
	eq(#warned, 0, "nothing missing")
	local function none(_name: string): (unknown?, string?)
		return nil, "none"
	end
	eq(VenueAt.find(inside, Kit.ShowVenues, none, warn), nil, "no module")
	eq(warned[1], VENUE, "the missing module's venue warned")
end)

test("the Configurations: the stadium's its own, ECLIPSE's the default, each once with the default first", function()
	eq(VenueAt.configOf(Kit.ShowVenues[VENUE], DEFAULT), Kit.ShowVenues[VENUE].Names.Config, "the stadium's")
	eq(VenueAt.configOf(Kit.ShowVenues[VenueNames.Default], DEFAULT), DEFAULT, "ECLIPSE's")
	eq(VenueAt.configFor(Kit.ShowVenues, VENUE, DEFAULT), Kit.ShowVenues[VENUE].Names.Config, "by id")
	eq(VenueAt.configFor(Kit.ShowVenues, "nowhere", DEFAULT), nil, "no such venue")
	eq(VenueAt.namedConfig(Kit.ShowVenues[VENUE]), Kit.ShowVenues[VENUE].Names.Config, "the stadium names its own")
	eq(VenueAt.namedConfig(Kit.ShowVenues[VenueNames.Default]), nil, "ECLIPSE names none")
	local channels = VenueAt.channels(Kit.ShowVenues, DEFAULT)
	eq(channels[1], DEFAULT, "default first")
	eq(#channels, 2, "two Configurations")
	eq(channels[2], Kit.ShowVenues[VENUE].Names.Config, "the stadium's")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venue_at: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
