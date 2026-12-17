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
assert(scans == 1 and connections == 1 and blasts() == "A" and shake() == "A" and music() == "A", "duplicate scan")
table.clear(active)
assert(shake() == nil and blasts() == nil, "removed rig retained")
active.first = "B"
added.first("B")
assert(music() == "B" and scans == 1, "stream-in missed")
root = nil
assert(music() == nil and connections == 0, "stale Building")
root = "second"
active.second = "C"
assert(shake() == "C" and blasts() == "C" and music() == "C" and scans == 2, "replacement scan")
stopShake()
stopBlasts()
assert(music() == "C" and connections == 1, "other readers lost subscription")
stopMusic()
stopMusic()
assert(connections == 0 and music() == nil and scans == 2, "last release leaked")
print("1 passed, 0 failed")
