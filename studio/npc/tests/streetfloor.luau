--!strict
-- Offline tests for the NPCs' places on the street floor (G) under both of Kit.Arrival's halls: Kit loaded as it is and
-- again with its Arrival line swapped (Site: G on the site at its z, as today; Gust: G on Kit.GroundHall at plate z 0,
-- the G elevator hall in GUST's ground hall). Each place is checked at Site against today's site mapping and at Gust on
-- the G hall's frame:
-- (a) Kit.Npc.FloorLevels: every floor's world height is its landing's (FloorLanding.height), at Site today's (the
--     Building's floors on Kit.Building's y0, the rest on Kit.Y0);
-- (b) a floor's plan point (LifeGeo.floorWorld's mapping: the landing's frame at its level): at Site today's (Kit.Building
--     for the Building's floors, the upper grid for the residence, Kit.world otherwise), at Gust G's through Kit.GroundHall, the lobby's middle on
--     GUST's axis;
-- (c) the lift halls' crowd zones (Kit.Npc.Manners.Crowd's Lobby zones): a plate box on the floor's landing frame, at
--     Site G's the world box Kit.world gave, at Gust G's on the G hall, holding a point of its strip there and not the
--     site's;
-- (d) where the leaving guests leave G (StreetRoute.hallRelease): at Site no release (the district's exit), at
--     Gust the release point on the G hall's frame, on gust-lobby's landing in front of the core door.
-- Plan.luau and Kit.luau are passed in as source text and loaded in LiftFixture's shim environment (with the context
-- plan, so Kit has its street floor). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/streetfloor.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BuildingFrame = require("../../build/BuildingFrame")
local FloorLanding = require("../../build/FloorLanding")
local LiftFixture = require("../../lifts/tests/LiftFixture")
local NpcManners = require("../NpcManners")
local StreetRoute = require("../../streets/StreetRoute")

local planSrc: string, kitSrc: string = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")

local TOL = 1e-9 -- studs: double rounding on heights of about 2,000
local LOBBY_ZONE = "Lobby" -- the lift halls' crowd zones' name prefix (Kit's Manners block)
-- gust-lobby's landing in front of the core door, along GUST.Lobby's local x (the design notes' numbers)
local LANDING_X = { -30, -18 }
-- plan points the mapping is checked at: the lobby's middle and a point off it
local POINTS = { { 68, 134 }, { 52.5, 147.25 } }

-- Kit's source with Kit.Arrival at `to`, from whichever arrival its line holds
local LINE = "Kit.Arrival = Kit.ARRIVAL.%s\n"
local function arrivalSrc(to: string): string
	for _, from in { "Site", "Gust" } do
		local line = string.format(LINE, from)
		local at = string.find(kitSrc, line, 1, true)
		if at ~= nil then
			assert(string.find(kitSrc, line, at + 1, true) == nil, "Kit holds one Kit.Arrival line")
			return string.sub(kitSrc, 1, at - 1) .. string.format(LINE, to) .. string.sub(kitSrc, at + #line)
		end
	end
	error("Kit holds no Kit.Arrival line")
end

local site = LiftFixture.new(planSrc, arrivalSrc("Site"))
local gust = LiftFixture.new(planSrc, arrivalSrc("Gust"))
local test, eq = site.test, site.eq
local SK, GK = site.KIT, gust.KIT

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.9f, got %.9f", what, b, a), 2)
	end
end

-- a plan point on a floor as LifeGeo.floorWorld gives it: its landing's frame at its level
local function floorWorld(K: any, x: number, y: number, key: string): (number, number, number)
	local l = FloorLanding.of(K, key)
	return BuildingFrame.plateToWorld(l.frame, x, y, l.z)
end

-- the Lobby crowd zones of floor key
local function lobbyZones(K: any, key: string): { any }
	local out = {}
	for _, z in K.Npc.Manners.Crowd do
		if string.sub(z.name, 1, #LOBBY_ZONE + #key + 1) == LOBBY_ZONE .. key .. "_" then
			table.insert(out, z)
		end
	end
	return out
end

-- a Kit crowd zone as NpcSense.crowdZones reads it: its box function's corners, with its frame
local function read(z: any): { any }
	local lo, hi = z.box()
	return { { name = z.name, frame = z.frame, min = lo, max = hi } }
end

-- a world point's plate terms in each zone's frame, as NpcSense.crowdAt gives them
local function plateIn(wx: number, wy: number, wz: number)
	return function(frame: any)
		local x, y, z = BuildingFrame.worldToPlate(frame, wx, wy, wz)
		return { X = x, Y = y, Z = z }
	end
end

-- ---------------------------------------------------------------- (a) FloorLevels
test("(a) both: every floor's FloorLevels height is its landing's (FloorLanding.height)", function()
	for _, K in { SK, GK } do
		for key in K.Lifts.Floors do
			near(K.Npc.FloorLevels[key].z, FloorLanding.height(FloorLanding.of(K, key)), key)
		end
		eq(K.Npc.WalkFail.Levels, K.Npc.FloorLevels, "the walk-failure line's levels")
	end
end)

test("(a) site: today's heights (the Building's floors on its y0, the rest on Kit.Y0)", function()
	for key, f in SK.Lifts.Floors do
		local y0 = if SK.Lifts.BuildingFloors[key] then SK.Building.y0 else SK.Y0
		near(SK.Npc.FloorLevels[key].z, y0 + f.z, key)
	end
end)

-- ---------------------------------------------------------------- (b) a floor's plan point
test("(b) site: each floor uses its own bearing", function()
	for key, f in SK.Lifts.Floors do
		for _, p in POINTS do
			local wx, wy, wz = floorWorld(SK, p[1], p[2], key)
			local ex, ey, ez
			if SK.Lifts.BuildingFloors[key] then
				ex, ey, ez = BuildingFrame.plateToWorld(SK.Building, p[1], p[2], f.z)
			elseif key == SK.Lifts.Residence then
				local r = SK.Residence
				local dx, _, dz = BuildingFrame.plateVectorToWorld(SK.GroundHall, p[2] - r.OriginY, r.OriginX - p[1], 0)
				ex, ey, ez = SK.GroundHall.siteX + dx, f.z, -SK.GroundHall.siteY + dz
			else
				local v = SK.world(p[1], p[2], f.z)
				ex, ey, ez = v.X, v.Y, v.Z
			end
			near(wx, ex, key .. " x")
			near(wy, ey, key .. " y")
			near(wz, ez, key .. " z")
		end
	end
end)

test("(b) gust: G's plan points stand on the G hall (Kit.GroundHall), the lobby's middle on GUST's axis", function()
	local G = GK.Lifts.STREET
	for _, p in POINTS do
		local wx, wy, wz = floorWorld(GK, p[1], p[2], G)
		local ex, ey, ez = BuildingFrame.plateToWorld(GK.GroundHall, p[1], p[2], 0)
		near(wx, ex, "x")
		near(wy, ey, "y")
		near(wz, ez, "z")
	end
	local wx, wy, wz = floorWorld(GK, GK.GroundHall.plateX, GK.GroundHall.plateY, G)
	near(wx, GK.GroundHall.siteX, "the middle's world x")
	near(wz, -GK.GroundHall.siteY, "the middle's world z")
	near(wy, GK.GroundHall.y0, "the middle's world y")
	-- the Building's floors are the site arrival's
	for key in GK.Lifts.BuildingFloors do
		local gx = floorWorld(GK, 52.5, 147.25, key)
		local sx = floorWorld(SK, 52.5, 147.25, key)
		near(gx, sx, key .. " unchanged")
	end
end)

-- ---------------------------------------------------------------- (c) the lift halls' crowd zones
test("(c) both: every floor's Lobby zones stand on its landing's frame, from its level", function()
	for _, K in { SK, GK } do
		for key, f in K.Lifts.Floors do
			local zones = lobbyZones(K, key)
			eq(#zones, #K.Npc.Waiting.Zones, key .. " zones")
			for _, z in zones do
				eq(z.frame, K.Frames[f.frame], key .. " frame")
				local lo, hi = z.box()
				near(lo.Z, f.level, key .. " floor")
				near(hi.Z, f.level + K.Plan.LOBBY_H, key .. " ceiling")
			end
		end
	end
end)

test("(c) site: G's zones are the world boxes Kit.world gave", function()
	local G = SK.Lifts.STREET
	local f = SK.Lifts.Floors[G]
	for i, z in lobbyZones(SK, G) do
		local r = SK.Npc.Waiting.Zones[i]
		local lo, hi = z.box()
		-- the plate box through the site's frame is the world box Kit.world's corners gave (their min and max)
		local a, b = SK.world(r[1], r[2], f.z), SK.world(r[3], r[4], f.z + SK.Plan.LOBBY_H)
		local ax, ay, az = BuildingFrame.plateToWorld(z.frame, lo.X, lo.Y, lo.Z)
		local bx, by, bz = BuildingFrame.plateToWorld(z.frame, hi.X, hi.Y, hi.Z)
		near(math.min(ax, bx), math.min(a.X, b.X), "min x")
		near(math.min(ay, by), math.min(a.Y, b.Y), "min y")
		near(math.min(az, bz), math.min(a.Z, b.Z), "min z")
		near(math.max(ax, bx), math.max(a.X, b.X), "max x")
		near(math.max(ay, by), math.max(a.Y, b.Y), "max y")
		near(math.max(az, bz), math.max(a.Z, b.Z), "max z")
		-- a point inside today's world box is inside the zone, one outside it is not
		local mx, my = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		local v = SK.world(mx, my, f.z + 1)
		eq(NpcManners.inZone(read(z), v, plateIn(v.X, v.Y, v.Z)), z.name, "its middle")
		local out = SK.world(mx, my, f.z + SK.Plan.LOBBY_H + 1)
		eq(NpcManners.inZone(read(z), out, plateIn(out.X, out.Y, out.Z)), nil, "over it")
	end
end)

test("(c) gust: G's zones hold their strip's middle in the G hall and not on the site", function()
	local G = GK.Lifts.STREET
	for i, z in lobbyZones(GK, G) do
		eq(z.frame, GK.GroundHall, "the G hall's frame")
		local r = GK.Npc.Waiting.Zones[i]
		local mx, my = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		local wx, wy, wz = BuildingFrame.plateToWorld(GK.GroundHall, mx, my, 1)
		eq(NpcManners.inZone(read(z), { X = wx, Y = wy, Z = wz }, plateIn(wx, wy, wz)), z.name, "in the G hall")
		local v = GK.world(mx, my, GK.Lifts.Floors[G].z + 1)
		eq(NpcManners.inZone(read(z), v, plateIn(v.X, v.Y, v.Z)), nil, "not at the site's G lobby")
	end
end)

-- ---------------------------------------------------------------- (d) where the leaving guests leave G
local function releaseOf(K: any)
	return StreetRoute.hallRelease(K.Lifts.Floors[K.Lifts.STREET], K.FRAME.Site, K.Frames, K.Streets.HallRelease)
end

test("(d) site: no release; the guests leave by the district's exit (StreetRoute.exit, as today)", function()
	eq(releaseOf(SK), nil, "release")
end)

test("(d) gust: released on the G hall's frame, on gust-lobby's landing in front of the core door", function()
	local r = releaseOf(GK)
	assert(r ~= nil, "a release point")
	eq(r.frame, GK.GroundHall, "frame")
	eq(r.z, 0, "the hall's finished floor")
	eq(r.x, GK.GroundHall.plateX, "on GUST's axis (local z 0)")
	local localX = r.y - GK.GroundHall.plateY
	eq(localX > LANDING_X[1] and localX < LANDING_X[2], true, "within the landing's local x")
	-- past the house's run-out through the core door's reveal (its brass line, local x -18 less the reveal)
	eq(localX < LANDING_X[2] - GK.GroundHallReveal, true, "past the run-out")
end)

site.finish()
