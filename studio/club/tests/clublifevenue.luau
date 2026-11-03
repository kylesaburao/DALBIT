-- Offline tests for the club crowd's per-venue context (studio/club/ClubLifeVenue.luau and ClubLifeState.new, brief 41
-- item 21): ECLIPSE's venue from its Kit.ShowVenues entry carries today's names, lists and the venue-prefixed Claims
-- keys; two synthetic venues made side by side share no table, keep their own state and never share a Claims key; an
-- entry missing what the crowd needs is refused with its reason. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/clublifevenue.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside
-- this test) loads Kit behind those stubs. It prints one line per test and ends with the totals; it exits with an error
-- when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Venue = require("../ClubLifeVenue")
local State = require("../ClubLifeState")
local ClubNames = require("../client/ClubNames")
local VenueNames = require("../client/VenueNames")
local ClubLifeNames = require("../ClubLifeNames")
local ClubSpots = require("../../npc/ClubSpots")
local VenueCrowd = require("../VenueCrowd")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a, b, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local ECLIPSE_SEATS = { ClubLifeNames.Inst.Lower, ClubLifeNames.Inst.Eclipse }

local function opts(entry, seatZone)
	return {
		entry = entry,
		sound = Kit.Sound,
		defaultVenue = VenueNames.Default,
		defaultConfig = ClubNames.Inst.ClubLife,
		seatZone = seatZone,
		claimKey = ClubSpots.claimKey,
		kinds = ClubSpots.KIND,
	}
end

-- a synthetic venue entry: ECLIPSE's music and beat values under its own id and names
local function synthetic(id: string)
	local e = Kit.ShowVenues[VenueNames.Default]
	return {
		Id = id,
		Zone = e.Zone,
		Lists = e.Lists,
		Beat = e.Beat,
		Names = {
			Crowd = "Crowd_" .. id,
			Config = "Config_" .. id,
			Event = { folder = "Event_" .. id, event = e.Names.Event.event, count = e.Names.Event.count },
			InVenue = "In_" .. id,
		},
	}
end

-- a stand-in for the Random and RaycastParams the place passes
local function rng()
	return {}
end
local function sight()
	return {}
end

test("ECLIPSE's venue keeps today's names, lists and beat values", function()
	local entry = Kit.ShowVenues[VenueNames.Default]
	local v, why = Venue.new(opts(entry, ECLIPSE_SEATS))
	assert(v ~= nil, tostring(why))
	eq(v.id, VenueNames.Default, "id")
	eq(v.names.crowd, Kit.ClubLife.CrowdFolder, "the crowd folder")
	eq(v.names.config, ClubNames.Inst.ClubLife, "the client values' Configuration")
	assert(rawequal(v.names.event, Kit.ClubLife.Event), "the event folder's names are Kit.ClubLife.Event")
	eq(v.names.inVenue, Kit.ClubLife.Client.InClubAttribute, "the in-venue attribute")
	eq(table.concat(v.names.seatZone, "."), table.concat(ECLIPSE_SEATS, "."), "the seat zone")
	eq(v.zone, Kit.ClubLife.SoundZone, "the music zone")
	eq(v.player, Kit.Sound.Playlists[Kit.ClubLife.SoundZone][1], "the zone player's name")
	assert(rawequal(v.lists[1], Kit.Sound.Playlists[Kit.ClubLife.SoundZone]), "the club set is the zone's playlist")
	assert(rawequal(v.lists[2], Kit.Sound.Party[Kit.ClubLife.SoundZone]), "the hard set is the zone's party list")
	eq(v.beat.energyStep, Kit.ClubLife.ShowBeat.EnergyStep, "EnergyStep")
	eq(v.beat.maxLate, Kit.ClubLife.ShowBeat.MaxLate, "MaxLate")
end)

test("ECLIPSE's Claims keys carry its venue id, and agree with the house's and the rail's", function()
	local v = assert(Venue.new(opts(Kit.ShowVenues[VenueNames.Default], ECLIPSE_SEATS)))
	eq(v.keys.pit(1), VenueNames.Default .. ":Pit:1", "a pit key")
	eq(v.keys.vip(3), VenueNames.Default .. ":Vip:3", "a VIP key")
	eq(v.keys.pit(12), ClubSpots.key(Kit.ClubLife.Venue, 12), "the house's pit key (Kit.ClubLife.Venue)")
	eq(v.keys.vip(7), ClubSpots.vipKey(Kit.ClubLife.Venue, 7), "the house's VIP key")
	eq(Kit.ClubLife.GuestSet.RailKey .. 2, ClubSpots.railKey(VenueNames.Default, 2), "the rail key")
end)

test("ECLIPSE's crowd fields are references to Kit.ClubLife's values", function()
	local e = Kit.ShowVenues[VenueNames.Default]
	local CL = Kit.ClubLife
	eq(e.Crowd.Counts.Low, CL.Dancers, "Counts.Low")
	eq(e.Crowd.Counts.Night, CL.Dancers + math.floor(CL.EventDancers * CL.NightShare), "Counts.Night")
	eq(e.Crowd.Counts.Full, CL.Dancers + CL.EventDancers, "Counts.Full")
	local cast = VenueCrowd.castCounts(CL.Dancers, CL.EventDancers, CL.NightShare)
	for _, level in { "Low", "Night", "Full" } do
		eq(e.Crowd.Counts[level], cast[level], "Counts." .. level .. " is VenueCrowd.castCounts'")
	end
	eq(e.Djs.DropMove, CL.B2B.DropMove, "Djs.DropMove")
	eq(e.Djs.Runner, false, "ECLIPSE keeps the B2B")
	eq(
		Kit.Npc.EventDancers,
		if e.Crowd.Runner then 0 else CL.EventDancers,
		"the house brings no pit extras under the runner"
	)
	eq(Kit.Celeb.ClubStands.key, Kit.ClubLife.Venue .. ":VipStand:", "the VIP stands' key carries the venue")
	eq(e.Crowd.StartDancing, CL.StartDancing, "StartDancing")
	eq(e.Crowd.Shake.Pit, CL.Client.ShakePit, "Shake.Pit")
	eq(e.Djs.Count, CL.B2B.Djs, "Djs.Count")
	eq(e.Djs.Rotation.Kind, Kit.ShowVenueRotation.Handover, "Rotation.Kind")
	eq(e.Djs.Rotation.Every, CL.B2B.HandoverPhrases, "Rotation.Every")
	assert(rawequal(e.Vip.Preferred, CL.VipPreferred), "Vip.Preferred")
	assert(rawequal(e.GuestSet, CL.GuestSet), "GuestSet is Kit.ClubLife.GuestSet")
end)

test("two venues made side by side share no state and no Claims key", function()
	local a = assert(Venue.new(opts(synthetic("a"), { "A" })))
	local b = assert(Venue.new(opts(synthetic("b"), { "B" })))
	local sa = State.new(a, {} :: any, rng() :: any, sight() :: any)
	local sb = State.new(b, {} :: any, rng() :: any, sight() :: any)
	truthy(not rawequal(sa, sb), "one state")
	for _, field in { "npcs", "seats", "djs", "trips", "bodies", "tripSide", "kinds", "benched", "gapLegs", "early" } do
		truthy(not rawequal(sa[field], sb[field]), "the two share " .. field)
	end
	for _, field in { "djDownbeats", "cues", "connections", "warned", "speech" } do
		truthy(not rawequal(sa[field], sb[field]), "the two share " .. field)
	end
	sa.eventOn, sa.primary, sa.vipDancing = true, 2, 4
	table.insert(sa.djs, "dj")
	sa.warned.x = true
	sa.speech.failed = true
	eq(sb.eventOn, false, "b's event")
	eq(sb.primary, 1, "b's primary")
	eq(sb.vipDancing, 0, "b's VIP dancers")
	eq(#sb.djs, 0, "b's booth")
	eq(sb.warned.x, nil, "b's warnings")
	eq(sb.speech.failed, false, "b's staff speech lookup")
	for i = 1, 3 do
		truthy(a.keys.pit(i) ~= b.keys.pit(i), "pit key " .. i .. " shared")
		truthy(a.keys.vip(i) ~= b.keys.vip(i), "VIP key " .. i .. " shared")
		truthy(a.keys.pit(i) ~= a.keys.vip(i), "a's pit and VIP key " .. i .. " the same")
	end
	truthy(a.names.crowd ~= b.names.crowd and a.names.config ~= b.names.config, "the two share a name")
	truthy(a.names.event.folder ~= b.names.event.folder, "the two share an event folder")
	eq(sa.venue, a, "a's state names a")
	eq(sb.venue, b, "b's state names b")
end)

test("an entry lacking what the crowd needs is refused, with its reason", function()
	local noNames = synthetic("c")
	noNames.Names = nil
	local v, why = Venue.new(opts(noNames, {}))
	eq(v, nil, "no Names")
	truthy(type(why) == "string" and string.find(why, "Names", 1, true) ~= nil, "the reason names Names")
	local noConfig = synthetic("d")
	noConfig.Names.Config = nil
	v, why = Venue.new(opts(noConfig, {}))
	eq(v, nil, "no Config off the default venue")
	truthy(type(why) == "string" and string.find(why, "Config", 1, true) ~= nil, "the reason names Config")
	local badList = synthetic("e")
	badList.Lists = { Club = "NoSuchPlaylist" }
	v, why = Venue.new(opts(badList, {}))
	eq(v, nil, "an unknown club list")
	truthy(type(why) == "string" and string.find(why, "Lists.Club", 1, true) ~= nil, "the reason names Lists.Club")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("clublifevenue: " .. #failed .. " failed")
end
