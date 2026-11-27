--!strict
-- Offline test of MixLineAbsence (DalbitMix/MixLineAbsence.luau; brief 86 item 7.5): who has no character to place. Each test names
-- the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_absence.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLineAbsence = require("../MixLineAbsence")

local ID = 7
local HALL, ECLIPSE = "hall", "eclipse" -- venue ids; the module treats them as opaque
local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

test("died, then respawned outside: absent until the new character is in an area", function()
	-- catches: a respawn at the lobby spawn counted present and out, ending the role at once
	local absence = MixLineAbsence.new()
	local old, new = { name = "old" }, { name = "new" }
	expect(not absence.absent(ID, old, HALL), "alive in the area: present")
	absence.died(ID, old)
	expect(absence.absent(ID, old, nil) == true, "the body stands outside the areas: absent")
	expect(absence.absent(ID, nil, nil) == true, "no character: absent")
	expect(absence.absent(ID, new, nil) == true, "the respawned character is outside: still absent")
	expect(absence.absent(ID, new, nil) == true, "and every tick after")
end)

test("died in an area: the body in it keeps the player present, the respawn outside is absent", function()
	-- catches: the body's own death clearing the absence, so the respawn outside would end the role at once
	local absence = MixLineAbsence.new()
	local old, new = { name = "old" }, { name = "new" }
	absence.died(ID, old)
	expect(absence.absent(ID, old, HALL) == false, "the body in the area places them: present")
	expect(absence.absent(ID, new, nil) == true, "the new character at the lobby: absent")
end)

test("respawned, then walked into an area: the absence ends and stays ended", function()
	-- catches: absence that never clears, so a later teleport out would keep the grace
	local absence = MixLineAbsence.new()
	local old, new = { name = "old" }, { name = "new" }
	absence.died(ID, old)
	expect(absence.absent(ID, new, nil) == true, "respawned outside: absent")
	expect(absence.absent(ID, new, HALL) == false, "walked in: present")
	expect(absence.absent(ID, new, nil) == false, "teleported out later: present and out")
end)

test("alive and teleported out: never absent", function()
	-- catches: a living character outside the area keeping the grace
	local absence = MixLineAbsence.new()
	local character = { name = "alive" }
	expect(absence.absent(ID, character, HALL) == false, "in the area")
	expect(absence.absent(ID, character, nil) == false, "teleported out: present, so the line ends the role at once")
end)

test("no character: an area that holds them anyway is not absence", function()
	-- catches: absent true inside a Room venue's everyone-is-in fallback, which would grace a player the area holds
	local absence = MixLineAbsence.new()
	expect(absence.absent(ID, nil, HALL) == false, "held in with no character: not absent")
	expect(absence.absent(ID, nil, nil) == true, "held by none: absent")
end)

test("a respawned holder is absent until inside the venue whose line holds the role", function()
	-- catches: a respawned ECLIPSE DJ crossing the hall's music rooms ending the grace (any venue's area cleared it)
	local absence = MixLineAbsence.new()
	local old, new = { name = "old" }, { name = "new" }
	absence.died(ID, old)
	expect(absence.absent(ID, new, HALL, ECLIPSE) == true, "inside the hall's area, holding ECLIPSE: still absent")
	expect(absence.absent(ID, new, nil, ECLIPSE) == true, "outside every area: still absent")
	expect(absence.absent(ID, new, ECLIPSE, ECLIPSE) == false, "inside ECLIPSE's area: cleared")
	expect(absence.absent(ID, new, HALL, ECLIPSE) == false, "and stays cleared")
end)

test("players are independent, and forget drops a player's record", function()
	-- catches: one player's death marking another absent, or a record that outlives the player
	local absence = MixLineAbsence.new()
	local a, b = { name = "a" }, { name = "b" }
	absence.died(1, a)
	expect(absence.absent(2, b, nil) == false, "another player, alive outside: present")
	absence.forget(1)
	expect(absence.absent(1, a, nil) == false, "after forget the old record is gone")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_line_absence: " .. table.concat(failed, "; "))
end
