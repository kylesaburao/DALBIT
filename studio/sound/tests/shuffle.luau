-- Offline tests for the zone playlists' draw (the pure module studio/sound/Shuffle.luau): the plain shuffle, a party
-- list mixed into a normal night at its share of the plays with never two party tracks running, the event mode's
-- party list alone and back with the rounds carried across, a staff pick ruling the draw after it, and a staff SKIP
-- walking the list in its own order with the shuffle carrying on after it. Run from the repo root:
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
	-- the zone's one pair of bags through both lists, as Playlists.setList keeps them
	local bags = Shuffle.bags()
	local on = run(PARTY, PARTY, 0.3, 50, "ClubB", bags)
	-- off: the normal list again, from the party track playing
	local keys = run(ROTATION, PARTY, 0.3, DRAWS, on[#on], bags)
	truthy(table.find(OWN, keys[1]), "a party track right after the event's last: " .. keys[1])
	local got = count(keys, PARTY) / DRAWS
	truthy(math.abs(got - 0.3) <= TOLERANCE, string.format("party plays %.4f after the event", got))
	truthy(not runs(keys, PARTY), tostring(runs(keys, PARTY)))
end)

-- the keys of `set` not in `played`
local function rest(set, played)
	local out = {}
	for _, key in set do
		if not table.find(played, key) then
			table.insert(out, key)
		end
	end
	return out
end

test("event on and off: the party round carries across, so a track played in the event waits for the rest", function()
	for k = 1, #PARTY - 1 do
		for _ = 1, 50 do
			local bags = Shuffle.bags()
			-- a normal night first, so the event can start inside a party round
			local before = run(ROTATION, PARTY, 0.3, 7, nil, bags)
			local on = run(PARTY, PARTY, 0.3, k, before[#before], bags)
			local keys = run(ROTATION, PARTY, 0.3, 10 * #ROTATION, on[#on], bags)
			-- the round in force when the event ended: its party plays since the last full round, before and in it
			local round = {}
			for _, key in before do
				if table.find(PARTY, key) then
					table.insert(round, key)
					if #round == #PARTY then
						round = {}
					end
				end
			end
			for _, key in on do
				table.insert(round, key)
				if #round == #PARTY then
					round = {}
				end
			end
			local left = rest(PARTY, round)
			local after = {}
			for _, key in keys do
				if table.find(PARTY, key) and #after < #left then
					table.insert(after, key)
				end
			end
			truthy(#after == #left, "too few party tracks after the event: " .. table.concat(keys, ","))
			table.sort(left)
			table.sort(after)
			truthy(table.concat(after, ",") == table.concat(left, ","), string.format(
				"%d in the event (%s, after %s): the next party tracks %s, not the round's rest %s", k,
				table.concat(on, ","), table.concat(before, ","), table.concat(after, ","), table.concat(left, ",")))
			truthy(not runs(keys, PARTY), tostring(runs(keys, PARTY)))
		end
	end
	-- no share (the hall): one bag serves both lists, and the normal round carries on after the event
	local bags = Shuffle.bags()
	local before = run(OWN, PARTY, nil, 2, nil, bags)
	local on = run(PARTY, PARTY, nil, 3, before[#before], bags)
	truthy(count(on, PARTY) == #on, "an own track in the hall's event")
	local after = run(OWN, PARTY, nil, #OWN - #before, on[#on], bags)
	local left, got = rest(OWN, before), table.clone(after)
	table.sort(left)
	table.sort(got)
	truthy(table.concat(got, ",") == table.concat(left, ","), "after the hall's event: " .. table.concat(after, ",")
		.. ", not the round's rest " .. table.concat(left, ","))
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

-- with none playing or one off the list, a SKIP plays the list's first
test("a SKIP: from track n the list's n + 1, wrapping at the end", function()
	for n, key in ROTATION do
		local want = ROTATION[if n == #ROTATION then 1 else n + 1]
		local got = Shuffle.after(ROTATION, key)
		truthy(got == want, string.format("after %s (%d): %s, not %s", key, n, tostring(got), want))
	end
	truthy(Shuffle.after(ROTATION, nil) == ROTATION[1], "none playing: not the list's first")
	truthy(Shuffle.after(OWN, PARTY[1]) == OWN[1], "one off the list: not the list's first")
	truthy(Shuffle.after({}, OWN[1]) == nil, "a key from an empty list")
end)

test("SKIPs in a row walk the list in order, round and back", function()
	for start = 1, #ROTATION do
		local key = ROTATION[start]
		for step = 1, 2 * #ROTATION do
			key = Shuffle.after(ROTATION, key) :: string
			local want = ROTATION[(start + step - 1) % #ROTATION + 1]
			truthy(key == want, string.format("from %d, SKIP %d: %s, not %s", start, step, key, want))
		end
	end
end)

-- the key the bag `bag` deals next from `pool`: its first on the pool, or nil when it would deal a new round
local function dealsNext(bag, pool)
	for _, key in bag do
		if table.find(pool, key) then
			return key
		end
	end
	return nil
end

test("after a SKIP the shuffle carries on: never the SKIP's track straight again, never two party tracks", function()
	for _, share in { 0.3, 0.5 } do
		for _ = 1, 200 do
			local bags = Shuffle.bags()
			local played = run(ROTATION, PARTY, share, 1 + math.random(12), nil, bags)
			-- SKIP straight to the key the draw would deal next, of either kind, the hardest case for a repeat
			for _, kind in { { bags.own, OWN }, { bags.party, PARTY } } do
				local copy = { own = table.clone(bags.own), party = table.clone(bags.party) }
				local skipped = dealsNext(if kind[2] == OWN then copy.own else copy.party, kind[2])
				if skipped ~= nil then
					Shuffle.played(copy, skipped)
					local keys = run(ROTATION, PARTY, share, 3 * #ROTATION, skipped, copy)
					local what = "share %.1f: %s again straight after its SKIP (%s)"
					truthy(keys[1] ~= skipped, string.format(what, share, skipped, table.concat(played, ",")))
					table.insert(keys, 1, skipped)
					truthy(not runs(keys, PARTY), tostring(runs(keys, PARTY)))
				end
			end
		end
	end
end)

test("SKIPs and draws mixed: the list's order on each SKIP, a shuffle between, no track twice running", function()
	for _, case in { { ROTATION, PARTY, 0.3 }, { ROTATION, PARTY, nil }, { PARTY, PARTY, 0.3 } } do
		local list, party, share = case[1], case[2], case[3]
		local bags, last = Shuffle.bags(), nil
		for _ = 1, DRAWS // 10 do
			local key
			if math.random() < 0.3 then
				key = Shuffle.after(list, last) :: string
				local i = if last ~= nil then table.find(list, last) else nil
				truthy(key == list[if i == nil or i == #list then 1 else i + 1], "a SKIP off the list's order")
				Shuffle.played(bags, key)
			else
				key = Shuffle.draw(list, party, share, last, bags, random) :: string
				truthy(key ~= last, "the same track twice running after " .. tostring(last))
			end
			last = key
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
