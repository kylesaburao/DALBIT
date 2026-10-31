-- Offline tests for the zone playlists' draw (the pure module studio/sound/Shuffle.luau): the plain shuffle, a party
-- list mixed into a normal night at its share of the plays with never two party tracks running, the event mode's
-- party list alone and back, and a staff pick ruling the draw after it. Run from the repo root:
--     luau studio/sound/tests/shuffle.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The lists, shares,
-- seed, draw count and tolerance are the tests' own (Kit's shape, not its tracks); Kit's own ECLIPSE mix is checked in
-- studio/sky/tests/staff.luau.
local Shuffle = require("../Shuffle")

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local SEED, DRAWS, TOLERANCE = 18, 20000, 0.02
local OWN = { "ClubA", "ClubB", "ClubC", "ClubD", "ClubE" }
local PARTY = { "HardA", "HardB", "HardC", "HardD", "HardE" }
local ROTATION = table.clone(OWN)
table.move(PARTY, 1, #PARTY, #ROTATION + 1, ROTATION)

local function random()
	return math.random()
end

-- `n` draws from `list` (party list `party` at `share`), each after the last, from `last` on: the keys in order
local function run(list, party, share, n, last, bags)
	bags = bags or Shuffle.bags()
	local keys = {}
	for i = 1, n do
		last = Shuffle.draw(list, party, share, last, bags, random)
		keys[i] = last
	end
	return keys
end

local function count(keys, set)
	local c = 0
	for _, key in keys do
		if table.find(set, key) then
			c += 1
		end
	end
	return c
end

-- the first failure among: the same key twice running, a party key right after a party key
local function runs(keys, party)
	for i = 2, #keys do
		if keys[i] == keys[i - 1] then
			return "the same track twice running at draw " .. i .. ": " .. keys[i]
		end
		if party and table.find(party, keys[i]) and table.find(party, keys[i - 1]) then
			return "two party tracks running at draw " .. i .. ": " .. keys[i - 1] .. ", " .. keys[i]
		end
	end
	return nil
end

math.randomseed(SEED)

test("a normal night: the party tracks take the share of the plays, never two running", function()
	for _, share in { 0.3, 0.2, 0.5 } do
		local keys = run(ROTATION, PARTY, share, DRAWS)
		local got = count(keys, PARTY) / DRAWS
		truthy(math.abs(got - share) <= TOLERANCE, string.format("share %.2f: party plays %.4f", share, got))
		local bad = runs(keys, PARTY)
		truthy(not bad, string.format("share %.2f: %s", share, tostring(bad)))
	end
end)

test("a normal night: every track of each kind plays once before any of its kind repeats", function()
	local keys = run(ROTATION, PARTY, 0.3, DRAWS)
	for _, kind in { OWN, PARTY } do
		local round = {}
		for _, key in keys do
			if table.find(kind, key) then
				truthy(not round[key], key .. " again before its round ended")
				round[key] = true
				local n = 0
				for _ in round do
					n += 1
				end
				if n == #kind then
					round = {}
				end
			end
		end
	end
end)

test("the event mode: the party list alone plays only party tracks, never one twice running", function()
	local keys = run(PARTY, PARTY, 0.3, DRAWS, "ClubA")
	truthy(count(keys, PARTY) == DRAWS, "an own track in the event mode")
	local bad = runs(keys, nil)
	truthy(not bad, tostring(bad))
end)

test("event on and off: the mix comes back with the normal list", function()
	local on = run(PARTY, PARTY, 0.3, 50, "ClubB")
	-- off: the normal list again (new bags, as Playlists.setList makes), from the party track playing
	local keys = run(ROTATION, PARTY, 0.3, DRAWS, on[#on])
	truthy(table.find(OWN, keys[1]), "a party track right after the event's last: " .. keys[1])
	local got = count(keys, PARTY) / DRAWS
	truthy(math.abs(got - 0.3) <= TOLERANCE, string.format("party plays %.4f after the event", got))
	truthy(not runs(keys, PARTY), tostring(runs(keys, PARTY)))
end)

test("a staff pick: a picked party track is followed by an own one, a picked own track carries on the draw", function()
	local bags = Shuffle.bags()
	for _, picked in PARTY do
		for _ = 1, 20 do
			local key = Shuffle.draw(ROTATION, PARTY, 0.5, picked, bags, random)
			truthy(table.find(OWN, key), "after the pick " .. picked .. ": " .. tostring(key))
		end
	end
	-- the share at its most: after an own track the next is always a party one
	for _, picked in OWN do
		local key = Shuffle.draw(ROTATION, PARTY, 0.5, picked, bags, random)
		truthy(table.find(PARTY, key), "after the pick " .. picked .. " at share 0.5: " .. tostring(key))
	end
end)

test("no share, or no party track on the list: a plain shuffle of the list", function()
	local keys = run(ROTATION, PARTY, nil, DRAWS)
	truthy(not runs(keys, nil), tostring(runs(keys, nil)))
	local got = count(keys, PARTY) / DRAWS
	local even = #PARTY / #ROTATION
	truthy(math.abs(got - even) <= TOLERANCE, string.format("no share: party plays %.4f, not %.2f", got, even))
	keys = run(OWN, PARTY, 0.3, DRAWS)
	truthy(count(keys, OWN) == DRAWS, "a party track drawn from a list without one")
	truthy(not runs(keys, nil), tostring(runs(keys, nil)))
end)

test("an empty list draws nothing", function()
	truthy(Shuffle.draw({}, PARTY, 0.3, nil, Shuffle.bags(), random) == nil, "a key from an empty list")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
