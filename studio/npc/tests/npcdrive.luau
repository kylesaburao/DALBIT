-- Offline tests for NpcDrive (the NPC efficiency review's A2): a walker's track rate, WalkSpeed and MoveTo target are
-- written only on a change past a tolerance, and an unchanged MoveTo again once Refresh has passed. Run from the repo
-- root:
--     luau studio/npc/tests/npcdrive.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tolerances
-- below are the tests' own (not Kit's), and every expected value is worked by hand, so the expectations don't move
-- when Kit is tuned. The humanoid and track are stand-in tables that count the writes.
local NpcDrive = require("../NpcDrive")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local DRIVE = { Rate = 0.05, Speed = 0.1, Move = 0.25, Refresh = 2 }

local function point(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

-- a stand-in Humanoid: WalkSpeed, and MoveTo counting its calls
local function humanoid()
	local h = { WalkSpeed = 8, moves = 0, to = nil }
	function h:MoveTo(p)
		self.moves += 1
		self.to = p
	end
	return h
end

-- ---------------------------------------------------------------- changed
test("changed: only past the tolerance, either way", function()
	eq(NpcDrive.changed(1, 1.04, 0.05), false, "0.04 off at a 0.05 tolerance")
	eq(NpcDrive.changed(1, 1.06, 0.05), true, "0.06 off")
	eq(NpcDrive.changed(1, 0.94, 0.05), true, "0.06 under")
	eq(NpcDrive.changed(8, 8, 0.1), false, "equal")
end)

-- ---------------------------------------------------------------- reissue
test("reissue: the first MoveTo (none in force) is always issued", function()
	eq(NpcDrive.reissue(nil, point(0, 0, 0), 0, 0.25, 2), true)
end)

test("reissue: a target within Move of the one in force is not issued again until Refresh", function()
	-- 0.2 off along x and 0.1 along y: sqrt(0.05) = 0.224 < 0.25
	eq(NpcDrive.reissue(point(0, 0, 0), point(0.2, 0.1, 0), 0.4, 0.25, 2), false, "a small move, 0.4 s on")
	eq(NpcDrive.reissue(point(0, 0, 0), point(0, 0, 0), 1.99, 0.25, 2), false, "unchanged, under Refresh")
	eq(NpcDrive.reissue(point(0, 0, 0), point(0, 0, 0), 2, 0.25, 2), true, "unchanged, at Refresh")
end)

test("reissue: a target past Move (a new waypoint, a sidestep) is issued at once", function()
	-- 0.2 along x and 0.2 along z: sqrt(0.08) = 0.283 > 0.25
	eq(NpcDrive.reissue(point(0, 0, 0), point(0.2, 0, 0.2), 0, 0.25, 2), true)
	eq(NpcDrive.reissue(point(0, 0, 0), point(0, 3, 0), 0, 0.25, 2), true, "a change of height counts")
end)

-- ---------------------------------------------------------------- moveTo, speed, rate over stand-ins
test("moveTo: one MoveTo for a steady target over a second of updates, one more after Refresh", function()
	local h, move = humanoid(), NpcDrive.newMove()
	local t = 0
	for _ = 1, 5 do -- five 0.2 s updates toward the same waypoint
		NpcDrive.moveTo(h :: any, move, point(10, 0, 0) :: any, DRIVE, t)
		t += 0.2
	end
	eq(h.moves, 1, "issued once")
	NpcDrive.moveTo(h :: any, move, point(10, 0, 0) :: any, DRIVE, 2)
	eq(h.moves, 2, "issued again at Refresh")
	NpcDrive.moveTo(h :: any, move, point(10, 0, 1) :: any, DRIVE, 2.2)
	eq(h.moves, 3, "a stud off: issued")
	eq(h.to.Z, 1, "to the new target")
end)

test("moveTo: a fresh record (a new plan) issues its first MoveTo whatever the last plan issued", function()
	local h = humanoid()
	NpcDrive.moveTo(h :: any, NpcDrive.newMove(), point(1, 0, 0) :: any, DRIVE, 0)
	NpcDrive.moveTo(h :: any, NpcDrive.newMove(), point(1, 0, 0) :: any, DRIVE, 0.1)
	eq(h.moves, 2)
end)

test("speed: WalkSpeed written only past Speed", function()
	local h = humanoid()
	NpcDrive.speed(h :: any, 8.05, DRIVE)
	eq(h.WalkSpeed, 8, "0.05 off: kept")
	NpcDrive.speed(h :: any, 6, DRIVE)
	eq(h.WalkSpeed, 6, "2 off: written")
end)

test("rate: AdjustSpeed only past Rate, and after a new track's Play (Speed 1)", function()
	local adjusted = 0
	local track = { Speed = 1 }
	function track:AdjustSpeed(r)
		adjusted += 1
		self.Speed = r
	end
	NpcDrive.rate(track :: any, 1.03, DRIVE)
	eq(adjusted, 0, "0.03 off: kept")
	NpcDrive.rate(track :: any, 1.2, DRIVE)
	eq(adjusted, 1, "0.2 off: adjusted")
	eq(track.Speed, 1.2)
	NpcDrive.rate(track :: any, 1.22, DRIVE)
	eq(adjusted, 1, "0.02 off the new rate: kept")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
