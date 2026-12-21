--!strict
-- Run from the repo root: luau studio/club/tests/club_rig_locator.luau
local Locator = require("../client/ClubRigLocator")
local root: string? = "first"
local scans, connections = 0, 0
local active: { [string]: string } = {}
local added: { [string]: (string) -> () } = {}
local acquire = Locator.new(function()
	return root
end, function(building: string, found: (string) -> ())
	scans += 1
	connections += 1
	added[building] = found
	if active[building] ~= nil then
		found(active[building])
	end
	return function()
		connections -= 1
		added[building] = nil
	end
end, function(rig: string, building: string)
	return active[building] == rig
end)
active.first = "A"
local blasts, stopBlasts = acquire()
local shake, stopShake = acquire()
local music, stopMusic = acquire()
local arrivals: { string } = {}
local function arrived(candidate: string)
	table.insert(arrivals, candidate)
end
local _, stopRave = acquire(arrived)
assert(table.concat(arrivals) == "A", "current rig missed by late subscriber")
assert(scans == 1 and connections == 1 and blasts() == "A" and shake() == "A" and music() == "A", "duplicate scan")
table.clear(active)
assert(shake() == nil and blasts() == nil, "removed rig retained")
active.first = "B"
added.first("B")
assert(music() == "B" and scans == 1, "stream-in missed")
assert(table.concat(arrivals) == "AB", "stream-in not delivered once")
local stale = added.first
root = nil
assert(music() == nil and connections == 0, "stale Building")
root = "second"
active.second = "C"
assert(shake() == "C" and blasts() == "C" and music() == "C" and scans == 2, "replacement scan")
stale("B")
assert(table.concat(arrivals) == "ABC", "replacement missed or stale arrival delivered")
stopRave()
stopRave()
active.second = "D"
added.second("D")
assert(table.concat(arrivals) == "ABC" and music() == "D", "released observer notified or reader dropped")
stopShake()
stopBlasts()
assert(music() == "D" and connections == 1, "other readers lost subscription")
stopMusic()
stopMusic()
assert(connections == 0 and music() == nil and scans == 2, "last release leaked")
local _, release = acquire(arrived)
assert(table.concat(arrivals) == "ABCD" and connections == 1 and scans == 3, "first subscriber did not get one arrival")
release()
assert(connections == 0, "observer left Building connected")
-- A music reader can populate the cache before RaveRig starts. Each venue
-- needs its own arrival even when the last script scanned belongs elsewhere.
local present: { [string]: boolean } = { club = true, second = true }
local stream: (string) -> () = function(_candidate)
	error("no subscription")
end
local multi = Locator.new(function()
	return "building"
end, function(_building: string, found: (string) -> ())
	stream = found
	found("club")
	found("second")
	return function() end
end, function(candidate: string, _building: string)
	return present[candidate] == true
end, function(candidate: string)
	return candidate == "club"
end)
local readClub, releaseClub = multi()
table.clear(arrivals)
local _, releaseAll = multi(arrived)
assert(table.concat(arrivals, ",") == "club,second", "late observer missed a venue")
assert(readClub() == "club", "other venue displaced club")
present.club = false
assert(readClub() == nil, "other venue supplied missing club beat")
present.club = true
stream("club")
present.second = false
present.third = true
stream("third")
assert(table.concat(arrivals, ",") == "club,second,club,third" and readClub() == "club", "streamed venues lost")
releaseAll()
table.clear(arrivals)
local _, releaseAgain = multi(arrived)
assert(table.concat(arrivals, ",") == "club,third", "replay retained departed venue")
releaseAgain()
releaseClub()
print("2 passed, 0 failed")
