-- Offline tests for the B2B DJs' early arrivals (the pure module studio/club/EarlyDjs.luau): the draw inside the
-- window, the lead, a server starting inside it, a jump of the sky clock, a held sky, the dark night, a cancelled
-- night, early arrivals off, the VIP inlay's cap for lounging, and the waiting spots at an event starting mid-guest-set
-- (GuestSet.freeSide). Run from the repo root:
--     luau studio/club/tests/early.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cfg and the
-- random numbers are the tests' own, so the expectations don't move when Kit is tuned.
local EarlyDjs = require("../EarlyDjs")
local GuestSet = require("../GuestSet")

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

local CFG = { EarlyChance = 0.4, EarlyWindow = { 100, 300 } }

-- a scripted rng: NextNumber() takes the next of `draws`; NextNumber(a, b) maps it into [a, b]
local function rng(draws: { number })
	local i = 0
	return {
		NextNumber = function(_, a: number?, b: number?)
			i += 1
			local u = draws[(i - 1) % #draws + 1]
			return if a and b then a + (b - a) * u else u
		end,
	}
end

local function both(w)
	return tostring(w[1]) .. "," .. tostring(w[2])
end

test("outside the window nobody is early, and nothing is drawn", function()
	local s = EarlyDjs.new()
	eq(both(EarlyDjs.step(s, 1000, false, rng({ 0 }), CFG, 2)), "false,false", "far off")
	eq(s.leads, nil, "no draw")
end)

test("inside the window: a DJ drawn early comes at its lead, one drawn not stays away", function()
	local s = EarlyDjs.new()
	-- DJ 1: 0.1 < 0.4, early, lead 100 + 200 * 0.5 = 200; DJ 2: 0.9, not early
	local r = rng({ 0.1, 0.5, 0.9 })
	eq(both(EarlyDjs.step(s, 290, false, r, CFG, 2)), "false,false", "before the lead")
	eq(both(EarlyDjs.step(s, 200, false, r, CFG, 2)), "true,false", "at the lead")
	eq(both(EarlyDjs.step(s, 50, false, r, CFG, 2)), "true,false", "after")
end)

test("the draw is made once a night: a held sky or a long wait changes nothing", function()
	local s = EarlyDjs.new()
	local r = rng({ 0.1, 0.5, 0.1, 0.5 })
	EarlyDjs.step(s, 250, false, r, CFG, 2)
	local first = s.leads
	for _ = 1, 5 do
		EarlyDjs.step(s, 250, false, rng({ 0.99 }), CFG, 2) -- frozen while the sky is held
	end
	eq(s.leads, first, "kept")
end)

test("a server starting inside the window brings an early DJ at once when its lead has passed", function()
	local s = EarlyDjs.new()
	eq(both(EarlyDjs.step(s, 120, false, rng({ 0.1, 0.5, 0.1, 0.9 }), CFG, 2)), "true,true", "both due at once")
end)

test("a jump of the sky clock: past the lead brings it, back out of the window sends it away and redraws", function()
	local s = EarlyDjs.new()
	local r = rng({ 0.1, 0.5, 0.9 })
	eq(both(EarlyDjs.step(s, 290, false, r, CFG, 2)), "false,false", "drawn")
	eq(both(EarlyDjs.step(s, 10, false, r, CFG, 2)), "true,false", "jumped past the lead")
	eq(both(EarlyDjs.step(s, 5000, false, r, CFG, 2)), "false,false", "jumped back out")
	eq(s.leads, nil, "forgotten")
end)

test("through the dark night an early DJ stays; a cancelled night sends it away", function()
	local s = EarlyDjs.new()
	local r = rng({ 0.1, 0.5, 0.9 })
	EarlyDjs.step(s, 150, false, r, CFG, 2)
	eq(both(EarlyDjs.step(s, 0, false, r, CFG, 2)), "true,false", "dark, the event on")
	eq(both(EarlyDjs.step(s, 0, true, r, CFG, 2)), "false,false", "cancelled")
end)

test("unknown (no night clock): early arrivals off", function()
	local s = EarlyDjs.new()
	EarlyDjs.step(s, 150, false, rng({ 0.1, 0.5 }), CFG, 2)
	eq(both(EarlyDjs.step(s, nil, false, rng({ 0.1 }), CFG, 2)), "false,false", "off")
	eq(s.leads, nil, "forgotten")
end)

test("about EarlyChance of the DJs are early over many nights", function()
	-- a seeded generator (the command line has no Random): a linear congruential one
	local seed = 7
	local r = {
		NextNumber = function(_, a: number?, b: number?)
			seed = (seed * 1103515245 + 12345) % 2147483648
			local u = seed / 2147483648
			return if a and b then a + (b - a) * u else u
		end,
	}
	local early, nights = 0, 2000
	for _ = 1, nights do
		local s = EarlyDjs.new()
		local w = EarlyDjs.step(s, 0, false, r, CFG, 2)
		early += (if w[1] then 1 else 0) + (if w[2] then 1 else 0)
	end
	local share = early / (2 * nights)
	eq(math.abs(share - CFG.EarlyChance) < 0.05, true, "share " .. share)
end)

test("the VIP inlay's cap: a lounging DJ only below VipMax and off the event", function()
	local vipMax, dancers = 6, 5 -- the tests' own numbers (the user's 4 to 6; Kit's dancers)
	eq(EarlyDjs.mayLounge(dancers, false, vipMax), true, "5 dancers: a first DJ lounges")
	eq(EarlyDjs.mayLounge(dancers + 1, false, vipMax), false, "5 dancers and a DJ: a second DJ waits")
	-- the event's dancers go past the cap (all the tiles) and no DJ lounges: they are in the booth
	eq(EarlyDjs.mayLounge(dancers, true, vipMax), false, "event on, below the cap: no lounging")
	eq(EarlyDjs.mayLounge(dancers + 3, true, vipMax), false, "event on, past the cap: no lounging")
end)

-- the guest set (GuestSet): early DJs lounging when the event starts mid-set head for the booth's free waiting spots;
-- with Hina and the guest holding the deck and one spot, the DJ due on the held one stays out for the set
test("the event starting mid-guest-set: an early DJ takes a free waiting spot, or stays out", function()
	-- the guest at the deck, Hina on the south spot (1): the first early DJ (its own side 1) takes the north one
	local held = { [1] = true }
	local first = GuestSet.freeSide(held, 1, 2)
	eq(first, 2, "the first early DJ: the free north spot")
	held[first :: number] = true
	eq(GuestSet.freeSide(held, 2, 2), nil, "the second: no spot, it stays out (benched) for the set")
	-- the set over: Hina back at the deck, the guest gone, her spot free; the second walks in to it
	held[1] = nil
	eq(GuestSet.freeSide(held, 2, 2), 1, "after the set: the spot Hina left")
	-- the rail members stand on their own rail spots, not the inlay: the cap counts only the inlay's bodies
	eq(EarlyDjs.mayLounge(5, false, 6), true, "rail members never fill the inlay's cap")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " early arrival test(s) failed: " .. table.concat(failed, "; "))
end
