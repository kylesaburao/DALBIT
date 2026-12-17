-- Offline tests for the club's fixed cast (the pure module studio/club/ClubLifeCast.luau, with the real HouseRules and
-- Clubbers from studio/npc): Hina and the dancer pool by role, the clubber and rave slots within the fixed cast, every
-- slot filled, the shuffle and the dancing count; then the cast at the real Kit.ClubLife's shares over the real looks
-- (ClubLookData's dancers, ClubberLookData, RaveLookData's crowd). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/clublifecast.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim
-- (beside this test) loads Kit behind those stubs. It prints one line per test and ends with the totals; it exits with
-- an error when a test fails. The slot tests' looks and cfg are their own (Kit.ClubLife's shape, not its numbers), so
-- their expectations don't move when Kit is tuned; the Kit test reads every share from Kit.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Cast = require("../ClubLifeCast")
local HouseRules = require("../../npc/HouseRules")
local Clubbers = require("../../npc/Clubbers")
local ClubLookData = require("../ClubLookData")
local ClubberLookData = require("../ClubberLookData")
local RaveLookData = require("../RaveLookData")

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

-- the tests' own heads, one per presentation (only their ids are read)
local WOMAN_HEAD, MAN_HEAD = { id = 1, name = "Woman Head" }, { id = 2, name = "Man Head" }

local function looks(n: number, role: string, prefix: string)
	local out = {}
	for i = 1, n do
		table.insert(out, {
			name = prefix .. i,
			role = role,
			head = if i % 3 == 0 then MAN_HEAD else WOMAN_HEAD,
			gender = if i % 3 == 0 then "M" else "F",
		})
	end
	return out
end

local RULES = { HouseRules = HouseRules, Clubbers = Clubbers }

test("a return wave supersedes an older loop without rebuilding its in-flight slot", function()
	local waves = Cast.waves()
	local first = Cast.wave(waves)
	local count = 0
	local function build()
		count += 1
		return count
	end
	local function start()
		local body = Cast.build(waves, "pit", 1, function()
			coroutine.yield()
			return build()
		end)
		assert(body == 1, "reservation lost")
		if first() then
			Cast.build(waves, "pit", 2, build)
		end
	end
	local pending = coroutine.create(start)
	assert(coroutine.resume(pending))
	local second = Cast.wave(waves)
	assert(Cast.build(waves, "pit", 1, build) == nil, "duplicate slot")
	assert(coroutine.resume(pending))
	assert(second() and not first() and count == 1, "old wave resumed")
	assert(Cast.build(waves, "pit", 2, build) == 2, "new wave missed next slot")
end)

test("split: the dancer pool in order, and the DJ's look", function()
	local all = looks(3, "dancer", "D")
	table.insert(all, 2, { name = "Hina", role = "dj" })
	local pool, hina = Cast.split(all, "dj", "dancer")
	eq(#pool, 3, "pool")
	eq(pool[1].name, "D1", "order")
	eq(hina and hina.name, "Hina", "Hina")
end)

-- each kind's count in a cast, by its looks' first letter (D a dancer's, C a clubber's, R a rave dancer's)
local function kinds(cast): { [string]: number }
	local out = { D = 0, C = 0, R = 0 }
	for _, e in cast do
		local kind = string.sub(e.look.name, 1, 1)
		out[kind] += 1
		eq(e.clubber, kind == "C", e.look.name .. "'s clubber flag")
	end
	return out
end

test("dancers: every slot filled, clubbers within the cast", function()
	local cfg = { Dancers = 9, ClubberShare = 1 / 3, ClubberDancerLooks = 3, RaveShare = 1 / 3 }
	local cast = Cast.dancers(looks(6, "dancer", "D"), looks(6, "clubber", "C"), {}, cfg, RULES, RNG)
	eq(#cast, 9, "slots")
	for k, e in cast do
		eq(e.clubber, Clubbers.isClubber(k, cfg.ClubberShare), "slot " .. k .. " kind")
	end
	local n = kinds(cast)
	eq(n.C, Clubbers.count(cfg.Dancers, cfg.ClubberShare), "clubbers")
	eq(n.R, 0, "no rave looks, no rave dancers")
end)

test("dancers: no clubber looks, no clubbers", function()
	local cfg = { Dancers = 4, ClubberShare = 1 / 3, ClubberDancerLooks = 3, RaveShare = 1 / 3 }
	local cast = Cast.dancers(looks(4, "dancer", "D"), {}, {}, cfg, RULES, RNG)
	eq(#cast, 4, "slots")
	for _, e in cast do
		eq(e.clubber, false, "plain")
	end
end)

test("dancers: the rave dancers' share out of the plain looks', on slots no clubber holds, each look once", function()
	local cfg = { Dancers = 12, ClubberShare = 1 / 4, ClubberDancerLooks = 3, RaveShare = 1 / 3 }
	local raves = looks(6, "event", "R")
	local cast = Cast.dancers(looks(9, "dancer", "D"), looks(6, "clubber", "C"), raves, cfg, RULES, RNG)
	eq(#cast, cfg.Dancers, "slots")
	local n = kinds(cast)
	eq(n.C, Clubbers.count(cfg.Dancers, cfg.ClubberShare), "clubbers")
	eq(n.R, Clubbers.count(cfg.Dancers, cfg.RaveShare), "rave dancers")
	eq(n.D, cfg.Dancers - n.C - n.R, "plain dancers")
	for k, e in cast do
		eq(e.clubber, Clubbers.isClubber(k, cfg.ClubberShare), "slot " .. k .. ": a clubber's where isClubber says")
	end
	local worn = {}
	for _, e in cast do
		if string.sub(e.look.name, 1, 1) == "R" then
			eq(worn[e.look], nil, e.look.name .. " worn twice with looks to spare")
			worn[e.look] = true
		end
	end
end)

test("dancers: the rave dancers spread evenly over the slots no clubber holds", function()
	local cfg = { Dancers = 16, ClubberShare = 1 / 3, ClubberDancerLooks = 5, RaveShare = 1 / 3 }
	local cast =
		Cast.dancers(looks(16, "dancer", "D"), looks(15, "clubber", "C"), looks(8, "event", "R"), cfg, RULES, RNG)
	local seen, j, rest = 0, 0, cfg.Dancers - Clubbers.count(cfg.Dancers, cfg.ClubberShare)
	local raves = Clubbers.count(cfg.Dancers, cfg.RaveShare)
	for _, e in cast do
		if not e.clubber then
			j += 1
			seen += if string.sub(e.look.name, 1, 1) == "R" then 1 else 0
			eq(seen, Clubbers.count(j, raves / rest), "the rave dancers among the first " .. j .. " other slots")
		end
	end
	eq(seen, raves, "rave dancers")
end)

-- the cast's kind of each look of the real pools: { [look]: kind }, the upscale dancers' pool beside it
local function realPools(): ({ [any]: string }, { any })
	local kindOf, plainPool = {}, {}
	for _, l in ClubLookData.LOOKS do
		if l.role == ClubLookData.DANCER then
			table.insert(plainPool, l)
			kindOf[l] = "plain"
		end
	end
	for _, l in ClubberLookData.LOOKS do
		kindOf[l] = "clubber"
	end
	for _, l in RaveLookData.CROWD_LOOKS do
		kindOf[l] = "rave"
	end
	return kindOf, plainPool
end

test(
	"Kit's shares over the real looks: clubbers, rave dancers and upscale looks counted, the pit's 2:1 kept",
	function()
		local CL = Kit.ClubLife
		assert(
			type(CL.RaveShare) == "number" and CL.RaveShare > 0 and CL.ClubberShare + CL.RaveShare < 1,
			`Kit.ClubLife.RaveShare {CL.RaveShare}: a share of the pit beside ClubberShare {CL.ClubberShare}`
		)
		local kindOf, plainPool = realPools()
		local cast = Cast.dancers(plainPool, ClubberLookData.LOOKS, RaveLookData.CROWD_LOOKS, CL, RULES, RNG)
		eq(#cast, CL.Dancers, "the cast fills every Dancers slot")
		local n, worn, women = { plain = 0, clubber = 0, rave = 0 }, {}, 0
		for _, e in cast do
			local kind = kindOf[e.look]
			assert(kind ~= nil, `{e.look.name}: in none of the cast's pools`)
			eq(e.clubber, kind == "clubber", `{e.look.name}'s clubber flag`)
			n[kind] += 1
			assert(kind ~= "rave" or worn[e.look] == nil, `{e.look.name}: a rave look worn twice with looks to spare`)
			worn[e.look] = true
			women += if e.look.head.name == "Woman Head" then 1 else 0
		end
		eq(n.rave, Clubbers.count(CL.Dancers, CL.RaveShare), "the rave dancers: RaveShare of Dancers")
		eq(n.clubber, Clubbers.count(CL.Dancers, CL.ClubberShare), "the clubbers: ClubberShare of Dancers")
		eq(n.plain, CL.Dancers - n.rave - n.clubber, "the upscale looks: the rest")
		assert(#RaveLookData.CROWD_LOOKS >= n.rave, `{#RaveLookData.CROWD_LOOKS} rave looks for {n.rave} rave dancers`)
		-- the whole cast keeps the upscale pool's two women to each man: as many women as its roster over every slot
		local poolWomen = 0
		for _, l in HouseRules.roster(plainPool, CL.Dancers, Cast.presentation, nil) do
			poolWomen += if l.head.name == "Woman Head" then 1 else 0
		end
		eq(women, poolWomen, `women of {CL.Dancers} dancers, the upscale pool's share`)
	end
)

test("shuffle and the dancing count", function()
	local t = { 1, 2, 3, 4 }
	Cast.shuffle(t, function(lo: number, _: number): number
		return lo
	end)
	eq(table.concat(t, ","), "2,3,4,1", "each swapped with the first")
	eq(Cast.dancingCount(16, 2 / 3), 11, "two thirds of 16")
	eq(Cast.presentation({ head = WOMAN_HEAD }), WOMAN_HEAD.id, "presentation: the head's catalogue id")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " cast test(s) failed: " .. table.concat(failed, "; "))
end
