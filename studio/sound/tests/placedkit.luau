-- Offline tests for Kit's placed zone, the stadium's Hanmadang (Kit.Sound.Placed, PlacedTag, PlacedZoneAttribute,
-- PlacedWait; brief 42 answers 25, 30, 35, 40, 49, 50), in the real Kit: its lists derived from ECLIPSE's (the
-- festival list then ECLIPSE's club set; the hard set then ECLIPSE's), every list key an asset at its own volume
-- (PlaylistRules.volumeKey) and ECLIPSE's tracks at their own Kit volume, kept out of the Building's Kit.Sound.Zones,
-- its staff label, and its draw (studio/sound/Shuffle.luau) on its own bags at its share. Kit's source is passed in as
-- text and loaded by studio/npc/tests/kitload.luau. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sound/tests/placedkit.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The seed, draw count
-- and tolerance are the tests' own.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../build/Plan"))
local Shuffle = require("../Shuffle")
local PlaylistRules = require("../PlaylistRules")
local Transport = require("../client/Transport")
local SoundNames = require("../client/SoundNames")

local S = Kit.Sound
local ZONE = "Hanmadang"
local CLUB = "Eclipse"
-- the festival list's and hard set's counts: what Kit lists ahead of ECLIPSE's tracks
local FESTIVAL = #S.Playlists[ZONE] - #S.Playlists[CLUB]
local HARD = #S.Party[ZONE] - #S.Party[CLUB]
local SEED, DRAWS, TOLERANCE = 42, 20000, 0.02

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function eq(a, b, what: string)
	if a ~= b then
		error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

-- whether `list` ends with every key of `tail`, in order, after `head` keys of its own
local function endsWith(list: { string }, head: number, tail: { string }): boolean
	if #list ~= head + #tail then
		return false
	end
	for i, key in tail do
		if list[head + i] ~= key then
			return false
		end
	end
	return true
end

test("the stadium is a placed zone, not a Building zone", function()
	local placed = S.Placed[ZONE]
	truthy(placed ~= nil, "no Kit.Sound.Placed." .. ZONE)
	eq(placed.sounds[1], S.Playlists[ZONE][1], "its player's key")
	eq(placed.players, 1, "players")
	eq(S.Zones[ZONE], nil, "Kit.Sound.Zones." .. ZONE)
	eq(type(S.PlacedTag), "string", "PlacedTag")
	truthy(S.PlacedTag ~= S.Sync.tag, "the placed tag is the playlist tag")
	eq(S.PlacedZoneAttribute, SoundNames.Attr.Zone, "the zone attribute is the Building players' Zone")
	truthy(type(S.PlacedWait) == "number" and S.PlacedWait > 0, "PlacedWait")
end)

test("its lists are its own tracks and then ECLIPSE's", function()
	truthy(FESTIVAL > 0, "no festival list ahead of ECLIPSE's")
	truthy(HARD > 0, "no hard set ahead of ECLIPSE's")
	truthy(endsWith(S.Playlists[ZONE], FESTIVAL, S.Playlists[CLUB]), "Playlists: the festival list, then ECLIPSE's")
	truthy(endsWith(S.Party[ZONE], HARD, S.Party[CLUB]), "Party: the hard set, then ECLIPSE's")
	eq(#S.Rotation[ZONE], #S.Playlists[ZONE] + #S.Party[ZONE], "Rotation: the playlist and the party list")
	for _, key in S.Party[ZONE] do
		truthy(table.find(S.Rotation[ZONE], key), key .. ": not on the normal list")
		truthy(table.find(S.Playlists[ZONE], key) == nil, key .. ": on the playlist and the party list")
	end
	local own = {}
	for i = 1, FESTIVAL do
		table.insert(own, S.Playlists[ZONE][i])
	end
	for i = 1, HARD do
		table.insert(own, S.Party[ZONE][i])
	end
	for _, key in own do
		eq(string.find(key, "Stadium", 1, true), 1, key .. ": the stadium's prefix")
		truthy(string.find(key, "StadiumStadium", 1, true) == nil, key .. ": the prefix twice")
		eq(S.Assets[key].volume, S.Assets[S.Playlists[CLUB][1]].volume, key .. ": ECLIPSE's volume")
	end
end)

test("every key of its lists is an asset, played at its own Kit volume", function()
	local rules = PlaylistRules.new(Transport)
	for _, list in { S.Playlists[ZONE], S.Party[ZONE], S.Rotation[ZONE] } do
		for _, key in list do
			local a = S.Assets[key]
			truthy(a ~= nil and type(a.id) == "number" and type(a.name) == "string", key .. ": no asset")
			truthy(type(a.why) == "string" and a.why ~= "", key .. ": no why")
			eq(rules.volumeKey(S.Rotation[ZONE], key), key, key .. ": the volume it plays at")
			truthy(not string.find(a.name, "\u{B7}", 1, true), key .. ": a middle dot")
		end
	end
end)

test("the staff control it as HANMADANG, with every track pickable", function()
	truthy(table.find(S.Staff.zones, ZONE), "not a staff zone")
	eq(S.Staff.labels[ZONE], "HANMADANG", "its label")
	for _, list in { S.Playlists[ZONE], S.Party[ZONE] } do
		for _, key in list do
			truthy(Kit.Atmosphere.Panel.TrackTitles[key] ~= nil, key .. ": no pick title")
		end
	end
end)

test("it draws on its own bags at its share, apart from ECLIPSE's", function()
	math.randomseed(SEED)
	local function random(): number
		return math.random()
	end
	local mine, club = Shuffle.bags(), Shuffle.bags()
	local list, party, share = S.Rotation[ZONE], S.Party[ZONE], S.PartyShare[ZONE]
	truthy(share ~= nil, "no party share")
	local last: string? = nil
	local hard, previousHard = 0, false
	for _ = 1, DRAWS do
		local key = Shuffle.draw(list, party, share, last, mine, random) :: string
		truthy(table.find(list, key), key .. ": off its list")
		local isHard = table.find(party, key) ~= nil
		truthy(not (isHard and previousHard), "two party tracks running")
		if isHard then
			hard += 1
		end
		previousHard, last = isHard, key
	end
	truthy(math.abs(hard / DRAWS - share) < TOLERANCE, "the party share: " .. hard / DRAWS)
	eq(#club.own + #club.party, 0, "ECLIPSE's bags touched")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
