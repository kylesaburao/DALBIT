--!strict
-- Offline tests for the show venues' key list (studio/club/client/VenueLists.luau): the default venue's club set and
-- then its hard set come first, the other venues follow by id, a key already listed is not listed again, a venue with
-- no hard set gives its club set only, and a venue naming a list that doesn't exist errors. Live Kit's list starts with
-- ECLIPSE's two lists exactly, in order. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venuelists.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs. It prints one line per test and ends with the totals; it exits with an error when a test
-- fails. The synthetic venues and keys are the tests' own.
local VenueLists = require("../../client/VenueLists")
local VenueNames = require("../../client/VenueNames")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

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

local function same(got: { string }, want: { string }, what: string)
	assert(#got == #want, string.format("%s: %d keys, expected %d", what, #got, #want))
	for i, key in want do
		assert(got[i] == key, string.format("%s: key %d is %s, expected %s", what, i, tostring(got[i]), key))
	end
end

type Venue = VenueLists.Venue
type KeyLists = VenueLists.KeyLists

local VENUES: { [string]: Venue } = {
	main = { Id = "main", Lists = { Club = "Main", Hard = "Main" } },
	zeta = { Id = "zeta", Lists = { Club = "Zeta" } },
	beta = { Id = "beta", Lists = { Club = "Beta", Hard = "Beta" } },
}
local PLAYLISTS: KeyLists = { Main = { "m1", "m2" }, Beta = { "b1", "m1" }, Zeta = { "z1", "b2" } }
local PARTY: KeyLists = { Main = { "h1" }, Beta = { "b2", "h1", "b3" } }

test("the default venue first, then the others by id, each club then hard, no key twice", function()
	same(VenueLists.keys(VENUES, PLAYLISTS, PARTY, "main"), { "m1", "m2", "h1", "b1", "b2", "b3", "z1" }, "main first")
	same(VenueLists.keys(VENUES, PLAYLISTS, PARTY, "zeta"), { "z1", "b2", "b1", "m1", "h1", "b3", "m2" }, "zeta first")
end)

test("a venue naming a missing list, or a default that is no venue, errors", function()
	local broken: { [string]: Venue } = { main = { Id = "main", Lists = { Club = "Main", Hard = "None" } } }
	assert(not pcall(VenueLists.keys, broken, PLAYLISTS, PARTY, "main"), "a missing hard set did not error")
	assert(not pcall(VenueLists.keys, VENUES, PLAYLISTS, PARTY, "none"), "a missing default venue did not error")
end)

test("live Kit: ECLIPSE's playlist and party list first, in order, and every venue's keys listed once", function()
	local keys = VenueLists.keys(Kit.ShowVenues, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default)
	local eclipse = Kit.ShowVenues[VenueNames.Default].Lists
	local want = table.clone(Kit.Sound.Playlists[eclipse.Club])
	local hard = Kit.Sound.Party[eclipse.Hard]
	table.move(hard, 1, #hard, #want + 1, want)
	for i, key in want do
		assert(keys[i] == key, string.format("key %d is %s, expected ECLIPSE's %s", i, tostring(keys[i]), key))
	end
	local listed: { [string]: boolean } = {}
	for _, key in keys do
		assert(listed[key] == nil, key .. " listed twice")
		listed[key] = true
	end
	for id, venue in Kit.ShowVenues do
		for _, key in Kit.Sound.Playlists[venue.Lists.Club] do
			assert(listed[key], id .. "'s club key " .. key .. " not listed")
		end
		if venue.Lists.Hard ~= nil then
			for _, key in Kit.Sound.Party[venue.Lists.Hard] do
				assert(listed[key], id .. "'s hard key " .. key .. " not listed")
			end
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venuelists: " .. table.concat(failed, ", "))
end
