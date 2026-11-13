-- Offline tests for where the street floor's lift hall stands (Kit.Arrival, Kit.GroundHall; FloorLanding): Kit loaded
-- as it is (Gust, the move's switch: G stands on Kit.GroundHall at its plate z 0 with its lobby under Workspace.Dalbit's
-- G hall, at the same world height as on the site, since Kit.GroundHall's y0 is G's finished floor, and stays a live
-- floor and a staff TELEPORT chip) and again with Kit.Arrival at Site in its source (G on the site at its z, its lobby
-- the district's). Plan.luau and Kit.luau are passed in as source text and loaded in a
-- shim environment (LiftFixture's, as studio/lifts/tests/towerbanks.luau does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/arrival.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local FloorLanding = require("../../build/FloorLanding")
local LiftFixture = require("./LiftFixture")

local planSrc, kitSrc = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")

local TOL = 1e-9 -- studs: double rounding on heights of about 2,000

-- Kit's source with Kit.Arrival at Site in place of the switch's Gust
local SITE = "Kit.Arrival = Kit.ARRIVAL.Site\n"
local GUST = "Kit.Arrival = Kit.ARRIVAL.Gust\n"
local at = string.find(kitSrc, GUST, 1, true)
assert(at ~= nil and string.find(kitSrc, GUST, at + 1, true) == nil, "Kit holds one Kit.Arrival line at Gust")
local siteSrc = string.sub(kitSrc, 1, at - 1) .. SITE .. string.sub(kitSrc, at + #GUST)

local gust = LiftFixture.new(planSrc, kitSrc)
local site = LiftFixture.new(planSrc, siteSrc)
local test, eq = gust.test, gust.eq

test("Kit holds the switch's arrival, Gust; the swapped source holds Site", function()
	eq(gust.KIT.Arrival, gust.KIT.ARRIVAL.Gust, "Kit as it is")
	eq(site.KIT.Arrival, site.KIT.ARRIVAL.Site, "the swapped source")
end)

test("site: G stands on the site at its z, its lobby the district's", function()
	local K = site.KIT
	local g = K.Lifts.Floors[K.Lifts.STREET]
	eq(g.frame, K.FRAME.Site, "frame")
	eq(g.level, g.z, "level")
	eq(string.find(g.lobby, K.GroundHallNames.Root, 1, true), nil, "lobby not the G hall's")
end)

test("gust: G stands on Kit.GroundHall at plate z 0, its lobby the G hall's", function()
	local K = gust.KIT
	local g = K.Lifts.Floors[K.Lifts.STREET]
	eq(g.frame, K.FRAME.GroundHall, "frame")
	eq(g.level, 0, "level")
	local steps = string.split(g.lobby, ".")
	eq(steps[2], K.GroundHallNames.Root, "the G hall's root")
	eq(steps[3], K.GroundHallNames.Core, "its core")
	local l = FloorLanding.of(K, K.Lifts.STREET)
	eq(l.frame, K.GroundHall, "the landing's frame")
end)

test("gust: G's world height is the site's (Kit.GroundHall's y0 is G's finished floor)", function()
	local hs = FloorLanding.height(FloorLanding.of(site.KIT, site.KIT.Lifts.STREET))
	local hg = FloorLanding.height(FloorLanding.of(gust.KIT, gust.KIT.Lifts.STREET))
	assert(math.abs(hs - hg) <= TOL, string.format("site %.9f, gust %.9f", hs, hg))
	eq(gust.KIT.Lifts.Floors[gust.KIT.Lifts.STREET].z, site.KIT.Lifts.Floors[site.KIT.Lifts.STREET].z, "z unchanged")
end)

test("gust: G stays a staff TELEPORT chip", function()
	local keys = string.split(gust.KIT.Atmosphere.Panel.Teleports, ",")
	eq(table.find(keys, gust.KIT.Lifts.STREET) ~= nil, true, "G's chip")
end)

gust.finish()
