--!strict
-- Offline test of the state Mix.server's venues share (DalbitMix/MixVenueShare.luau, brief 61 items 140 and 146 to 148): the
-- counted claim takes once for its first holder and gives back once at its last release, a release counts once and a later
-- holder takes again; the owner sync releases the old owning venue once when the owner changes, never on a stay or from none,
-- and forgets a player who left with no release. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_venue_share.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixVenueNames = require("../../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenueShare = require("../MixVenueShare")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

type VenueId = MixVenueNames.VenueId
local HALL, STADIUM = MixVenueNames.Id.Hall, MixVenueNames.Id.Hanmadang
local PLAYER, OTHER = 1, 2

-- a counted claim over a stub resource, with its takes and give backs counted
local function countedRig(): (() -> () -> (), { takes: number, gives: number })
	local log = { takes = 0, gives = 0 }
	local claim = MixVenueShare.counted(function(): () -> ()
		log.takes += 1
		return function()
			log.gives += 1
		end
	end)
	return claim, log
end

test("one holder takes and gives back once (catches a chip left claimed after a turn)", function()
	local claim, log = countedRig()
	local release = claim()
	expect(log.takes == 1 and log.gives == 0, "taken once, held")
	release()
	expect(log.takes == 1 and log.gives == 1, "given back once")
end)

test("two holders: the first takes, the last gives back (catches the chip freed under a stadium DJ)", function()
	local claim, log = countedRig()
	local hall = claim()
	local stadium = claim()
	expect(log.takes == 1, "the second holder takes nothing")
	hall()
	expect(log.gives == 0, "still held by the stadium")
	stadium()
	expect(log.gives == 1, "given back with the last")
end)

test("a release called twice counts once (catches a double release freeing another venue's hold)", function()
	local claim, log = countedRig()
	local hall = claim()
	local stadium = claim()
	hall()
	hall()
	expect(log.gives == 0, "the stadium's hold kept")
	stadium()
	stadium()
	expect(log.gives == 1, "one give back")
end)

test("a holder after the last release takes again (catches a claim lost for the next turn)", function()
	local claim, log = countedRig()
	claim()()
	local again = claim()
	expect(log.takes == 2 and log.gives == 1, "taken again")
	again()
	expect(log.gives == 2, "given back again")
end)

-- an owner sync with its releases logged
local function ownersRig(): (MixVenueShare.Owners, { { venue: VenueId, id: number } })
	local released: { { venue: VenueId, id: number } } = {}
	local owners = MixVenueShare.owners(function(venue: VenueId, id: number)
		table.insert(released, { venue = venue, id = id })
	end)
	return owners, released
end

test("a first owner and a stay release nothing (catches attributes cleared on every tick)", function()
	local owners, released = ownersRig()
	owners.sync(PLAYER, nil)
	owners.sync(PLAYER, HALL)
	owners.sync(PLAYER, HALL)
	expect(#released == 0, "nothing released")
	expect(owners.of(PLAYER) == HALL, "the hall owns the player")
end)

test("a change of owner releases the old one once, for that player (catches stale Mine attributes)", function()
	local owners, released = ownersRig()
	owners.sync(PLAYER, HALL)
	owners.sync(OTHER, HALL)
	owners.sync(PLAYER, STADIUM)
	expect(#released == 1, "one release")
	expect(released[1].venue == HALL and released[1].id == PLAYER, "the hall releases the player")
	owners.sync(PLAYER, STADIUM)
	expect(#released == 1, "the stay releases nothing")
	expect(owners.of(OTHER) == HALL, "the other player is left alone")
end)

test("no owner releases the last one; a later owner releases nothing (catches a double release)", function()
	local owners, released = ownersRig()
	owners.sync(PLAYER, STADIUM)
	owners.sync(PLAYER, nil)
	expect(#released == 1 and released[1].venue == STADIUM, "the stadium releases")
	expect(owners.of(PLAYER) == nil, "none owns the player")
	owners.sync(PLAYER, HALL)
	expect(#released == 1, "nothing more released")
end)

test("a player who left is forgotten with no release (catches writes to a player who is gone)", function()
	local owners, released = ownersRig()
	owners.sync(PLAYER, HALL)
	owners.forget(PLAYER)
	expect(owners.of(PLAYER) == nil, "forgotten")
	owners.sync(PLAYER, STADIUM)
	expect(#released == 0, "nothing released")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_venue_share: " .. table.concat(failed, ", "))
end
