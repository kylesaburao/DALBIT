-- Offline tests for the club's fixed cast (the pure module studio/club/ClubLifeCast.luau, with the real HouseRules and
-- Clubbers from studio/npc): Hina and the dancer pool by role, the clubber slots within the fixed cast, every slot
-- filled, the shuffle and the dancing count. Run from the repo root:
--     luau studio/club/tests/clublifecast.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The looks and cfg
-- are the tests' own (Kit.ClubLife's shape, not its numbers), so the expectations don't move when Kit is tuned.
local Cast = require("../ClubLifeCast")
local HouseRules = require("../../npc/HouseRules")
local Clubbers = require("../../npc/Clubbers")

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

-- a stand-in for Roblox's Random: a fixed draw, the lowest each time
local RNG = {
	NextInteger = function(_, lo: number, _: number): number
		return lo
	end,
	NextNumber = function(_, lo: number?, _: number?): number
		return lo or 0
	end,
}

local function looks(n: number, role: string, prefix: string)
	local out = {}
	for i = 1, n do
		table.insert(
			out,
			{
				name = prefix .. i,
				role = role,
				head = if i % 3 == 0 then "M" else "F",
				gender = if i % 3 == 0 then "M" else "F",
			}
		)
	end
	return out
end

local RULES = { HouseRules = HouseRules, Clubbers = Clubbers }

test("split: the dancer pool in order, and the DJ's look", function()
	local all = looks(3, "dancer", "D")
	table.insert(all, 2, { name = "Hina", role = "dj" })
	local pool, hina = Cast.split(all, "dj", "dancer")
	eq(#pool, 3, "pool")
	eq(pool[1].name, "D1", "order")
	eq(hina and hina.name, "Hina", "Hina")
end)

test("dancers: every slot filled, clubbers within the cast", function()
	local cfg = { Dancers = 9, ClubberShare = 1 / 3, ClubberDancerLooks = 3 }
	local cast = Cast.dancers(looks(6, "dancer", "D"), looks(6, "clubber", "C"), cfg, RULES, RNG)
	eq(#cast, 9, "slots")
	local clubbers = 0
	for k, e in cast do
		eq(e.clubber, Clubbers.isClubber(k, cfg.ClubberShare), "slot " .. k .. " kind")
		if e.clubber then
			clubbers += 1
			eq(string.sub(e.look.name, 1, 1), "C", "a clubber's look")
		else
			eq(string.sub(e.look.name, 1, 1), "D", "a dancer's look")
		end
	end
	eq(clubbers, Clubbers.count(cfg.Dancers, cfg.ClubberShare), "clubbers")
end)

test("dancers: no clubber looks, no clubbers", function()
	local cfg = { Dancers = 4, ClubberShare = 1 / 3, ClubberDancerLooks = 3 }
	local cast = Cast.dancers(looks(4, "dancer", "D"), {}, cfg, RULES, RNG)
	eq(#cast, 4, "slots")
	for _, e in cast do
		eq(e.clubber, false, "plain")
	end
end)

test("shuffle and the dancing count", function()
	local t = { 1, 2, 3, 4 }
	Cast.shuffle(t, function(lo: number, _: number): number
		return lo
	end)
	eq(table.concat(t, ","), "2,3,4,1", "each swapped with the first")
	eq(Cast.dancingCount(16, 2 / 3), 11, "two thirds of 16")
	eq(Cast.presentation({ head = "F" }), "F", "presentation")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " cast test(s) failed: " .. table.concat(failed, "; "))
end
