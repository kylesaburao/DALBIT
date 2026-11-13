-- Offline tests for the club's small client modules: ClubClientNames (its Kit names against the real Kit), ClubZone
-- (the club box less the vestibule), ClubWarn (a warning once per reason and detail) and ShakeMath (the camera shake's
-- numbers). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/clubclient.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside this test) loads Kit behind those stubs.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Boxes, points and
-- shake values are the tests' own (Kit's shape, not its numbers); points are plain tables with X, Y and Z.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local N = require("../client/ClubClientNames")
local ClubZone = require("../client/ClubZone")
local ClubWarn = require("../client/ClubWarn")
local ShakeMath = require("../client/ShakeMath")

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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local CLOSE = 1e-9 -- float rounding
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > CLOSE then
		error(string.format("%s: expected %.9f, got %.9f", what, expected, actual), 2)
	end
end

local function vec(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

-- ---------------------------------------------------------------- the names
test("names: every Config name is a Kit.ClubLife.Client key, named as itself", function()
	for key, name in N.Config do
		eq(key, name, "Config." .. key)
		eq(Kit.ClubLife.Client[name] ~= nil, true, "Kit.ClubLife.Client." .. name)
	end
end)

test("names: the hands-up animations are Kit.ClubLife.Anim keys", function()
	for key, name in N.Anim do
		eq(key, name, "Anim." .. key)
		eq(Kit.ClubLife.Anim[name] ~= nil, true, "Kit.ClubLife.Anim." .. name)
	end
end)

test("names: the Emotes names are Kit.Emotes keys", function()
	for key, name in N.Emotes do
		eq(key, name, "Emotes." .. key)
		eq(Kit.Emotes[name] ~= nil, true, "Kit.Emotes." .. name)
	end
end)

test("names: every table is frozen", function()
	eq(table.isfrozen(N), true, "ClubClientNames")
	for key, value in N do
		if type(value) == "table" then
			eq(table.isfrozen(value), true, key)
		end
	end
end)

-- ---------------------------------------------------------------- the zone
local CLUB_LO, CLUB_HI = vec(-10, 0, -20), vec(10, 8, 20)
local VEST_LO, VEST_HI = vec(-10, 0, 16), vec(-4, 8, 20)

test("inside: the faces count as in, a hair past them does not", function()
	eq(ClubZone.inside(vec(0, 4, 0), CLUB_LO, CLUB_HI), true, "middle")
	eq(ClubZone.inside(vec(10, 8, 20), CLUB_LO, CLUB_HI), true, "max corner")
	eq(ClubZone.inside(vec(-10, 0, -20), CLUB_LO, CLUB_HI), true, "min corner")
	eq(ClubZone.inside(vec(10.001, 4, 0), CLUB_LO, CLUB_HI), false, "past max X")
	eq(ClubZone.inside(vec(0, -0.001, 0), CLUB_LO, CLUB_HI), false, "under min Y")
	eq(ClubZone.inside(vec(0, 4, 20.001), CLUB_LO, CLUB_HI), false, "past max Z")
end)

test("inClub: in the club box and out of the vestibule", function()
	eq(ClubZone.inClub(vec(0, 4, 0), CLUB_LO, CLUB_HI, VEST_LO, VEST_HI), true, "the floor")
	eq(ClubZone.inClub(vec(-6, 4, 18), CLUB_LO, CLUB_HI, VEST_LO, VEST_HI), false, "the vestibule")
	eq(ClubZone.inClub(vec(-4, 4, 16), CLUB_LO, CLUB_HI, VEST_LO, VEST_HI), false, "the vestibule's corner")
	eq(ClubZone.inClub(vec(-3.999, 4, 18), CLUB_LO, CLUB_HI, VEST_LO, VEST_HI), true, "just past the vestibule")
	eq(ClubZone.inClub(vec(30, 4, 0), CLUB_LO, CLUB_HI, VEST_LO, VEST_HI), false, "outside the club")
end)

test("insideAt and inClubAt: a point's three numbers answer as the point does", function()
	for _, p in { vec(0, 4, 0), vec(10, 8, 20), vec(10.001, 4, 0), vec(-6, 4, 18), vec(-3.999, 4, 18), vec(30, 4, 0) } do
		eq(ClubZone.insideAt(p.X, p.Y, p.Z, CLUB_LO, CLUB_HI), ClubZone.inside(p, CLUB_LO, CLUB_HI), "insideAt")
		eq(
			ClubZone.inClubAt(p.X, p.Y, p.Z, CLUB_LO, CLUB_HI, VEST_LO, VEST_HI),
			ClubZone.inClub(p, CLUB_LO, CLUB_HI, VEST_LO, VEST_HI),
			"inClubAt"
		)
	end
end)

-- ---------------------------------------------------------------- the warnings
test("warn: once per reason and detail, named by the module", function()
	local said = {}
	local w = ClubWarn.new("Mod", function(line)
		table.insert(said, line)
	end)
	w("no thing")
	w("no thing")
	w("no tempo", "A")
	w("no tempo", "A")
	w("no tempo", "B")
	w("no thing", "A")
	eq(#said, 4, "lines said")
	eq(said[1], "Mod: no thing", "first")
	eq(said[2], "Mod: no tempo (A)", "with a detail")
	eq(said[3], "Mod: no tempo (B)", "another detail")
	eq(said[4], "Mod: no thing (A)", "a detail on a reason said bare")
end)

-- ---------------------------------------------------------------- the shake
local CENTRE, RADII = vec(0, 0, 0), { X = 4, Y = 2 }
local CLUB, PIT, RIM = 0.25, 1, 0.5

test("strength: the pit's strength inside the oval, the club's past its rim, the club's seated", function()
	near(ShakeMath.strength(0, 0, false, CENTRE, RADII, CLUB, PIT, RIM), PIT, "the centre")
	near(ShakeMath.strength(4, 0, false, CENTRE, RADII, CLUB, PIT, RIM), PIT, "on the oval's x edge")
	near(ShakeMath.strength(0, 2, false, CENTRE, RADII, CLUB, PIT, RIM), PIT, "on its plan y edge")
	near(ShakeMath.strength(6, 0, false, CENTRE, RADII, CLUB, PIT, RIM), CLUB, "rim past the x edge")
	near(ShakeMath.strength(40, 0, false, CENTRE, RADII, CLUB, PIT, RIM), CLUB, "far off")
	near(ShakeMath.strength(0, 0, true, CENTRE, RADII, CLUB, PIT, RIM), CLUB, "seated in the pit")
end)

test("strength: half way across the rim is half way between (smoothstep)", function()
	near(ShakeMath.strength(5, 0, false, CENTRE, RADII, CLUB, PIT, RIM), (CLUB + PIT) / 2, "half the rim")
	-- a quarter of the rim: smoothstep(0.25) = 0.15625, so the weight on the pit is 0.84375
	near(ShakeMath.strength(4.5, 0, false, CENTRE, RADII, CLUB, PIT, RIM), CLUB + (PIT - CLUB) * 0.84375, "a quarter")
end)

test("pulse: the beat scaled by the swell from swellMin, plus the drop's jolt", function()
	near(ShakeMath.pulse(1, 0, 0, 0.4, 2), 0.4, "a beat in a quiet passage")
	near(ShakeMath.pulse(1, 1, 0, 0.4, 2), 1, "a beat at full swell")
	near(ShakeMath.pulse(1, 0.5, 0, 0.4, 2), 0.7, "half swell")
	near(ShakeMath.pulse(0, 0, 1, 0.4, 2), 2, "a fresh drop alone")
	near(ShakeMath.pulse(0.5, 1, 0.5, 0.4, 2), 1.5, "both")
end)

test("decay: falls by e every `seconds`, none at dt 0", function()
	near(ShakeMath.decay(1, 0.6, 0.6), math.exp(-1), "one decay")
	near(ShakeMath.decay(1, 1.2, 0.6), math.exp(-2), "two")
	near(ShakeMath.decay(0.5, 0, 0.6), 0.5, "no time")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
