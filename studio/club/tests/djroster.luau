--!strict
-- Offline tests of DjRoster (studio/club/DjRoster.luau): who is on stage at a play, who swaps, and a DJ's move.
-- Run from the repo root:
--     luau studio/club/tests/djroster.luau
local DjRoster = require("../DjRoster")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local HYPE, ON = 6, 3
local LAPS = 2

local function castsOn(track: number): { number }
	local out = {}
	for _, seat in DjRoster.at(track, HYPE, ON).on do
		table.insert(out, seat.cast)
	end
	return out
end

test("two laps of six hype DJs with three on stage", function()
	local expected = {
		{ 2, 3, 4 },
		{ 3, 4, 5 },
		{ 4, 5, 6 },
		{ 5, 6, 7 },
		{ 6, 7, 2 },
		{ 7, 2, 3 },
	}
	for track = 1, LAPS * HYPE do
		local want = expected[(track - 1) % HYPE + 1]
		eq(table.concat(castsOn(track), ","), table.concat(want, ","), "play " .. track)
	end
end)

test("every play's stage and waiters are the whole hype list, once each", function()
	for track = 1, LAPS * HYPE do
		local r = DjRoster.at(track, HYPE, ON)
		local seen: { [number]: boolean } = {}
		for _, seat in r.on do
			seen[seat.cast] = true
		end
		for _, waiter in r.off do
			eq(seen[waiter.cast], nil, "a waiter is not on stage")
			seen[waiter.cast] = true
		end
		for cast = 2, HYPE + 1 do
			eq(seen[cast], true, "cast " .. cast .. " at play " .. track)
		end
	end
end)

test("replay: the roster stepped change by change is the one at any play", function()
	local slots: { [number]: number } = {}
	local spots: { [number]: number } = {}
	local first = DjRoster.at(1, HYPE, ON)
	for _, seat in first.on do
		slots[seat.slot] = seat.cast
	end
	for _, waiter in first.off do
		spots[waiter.spot] = waiter.cast
	end
	for track = 2, LAPS * HYPE + 1 do
		local c = DjRoster.change(track, HYPE, ON)
		eq(slots[c.slot], c.going, "the DJ going holds the slot")
		eq(spots[c.spot], c.coming, "the DJ coming holds the spot")
		slots[c.slot], spots[c.spot] = c.coming, c.going
		local r = DjRoster.at(track, HYPE, ON)
		for _, seat in r.on do
			eq(slots[seat.slot], seat.cast, "slot " .. seat.slot .. " at play " .. track)
		end
		for _, waiter in r.off do
			eq(spots[waiter.spot], waiter.cast, "spot " .. waiter.spot .. " at play " .. track)
		end
	end
end)

test("the DJ going has been on longest and the DJ coming off longest", function()
	for track = ON + HYPE, LAPS * HYPE do
		local c = DjRoster.change(track, HYPE, ON)
		eq(DjRoster.at(track - 1, HYPE, ON).on[1].cast, c.going, "first on stage goes")
		eq(DjRoster.at(track - 1, HYPE, ON).off[1].cast, c.coming, "first waiting comes")
	end
end)

test("swaps needs someone on stage and someone off", function()
	eq(DjRoster.swaps(HYPE, ON), true, "six and three")
	eq(DjRoster.swaps(HYPE, HYPE), false, "all on stage")
	eq(DjRoster.swaps(HYPE, 0), false, "none on stage")
end)

test("pickMove keeps a free move, takes a free one, and shares only when none is free", function()
	local names = { "a", "b", "c" }
	eq(DjRoster.pickMove(names, { b = true }, "a", 0), "a", "its own is free")
	eq(DjRoster.pickMove(names, { a = true }, "a", 0), "b", "its own is used")
	eq(DjRoster.pickMove(names, { a = true, b = true }, nil, 0.99), "c", "the one free")
	eq(DjRoster.pickMove(names, { a = true, b = true, c = true }, nil, 0), "a", "none free")
	eq(DjRoster.pickMove({}, {}, nil, 0), nil, "no names")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
