--!strict
-- Offline tests of ECLIPSE's player deck seam (studio/club/ClubDeck.luau over ClubDeckNames): who may take the deck and
-- when, the release, the club's clear and publish, and HYPE's time. The carrier is a fake with attributes.
-- Run from the repo root:
--     luau studio/club/tests/clubdeck.luau
local ClubDeck = require("../ClubDeck")
local Names = require("../client/ClubDeckNames")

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

local function fake(): (ClubDeck.Access, { [string]: unknown }, { writes: number })
	local attrs: { [string]: unknown } = {}
	local count = { writes = 0 }
	local carrier = {
		get = function(name: string): unknown
			return attrs[name]
		end,
		set = function(name: string, value: unknown)
			count.writes += 1
			attrs[name] = value
		end,
	}
	return carrier, attrs, count
end

local ALICE, BOB = 101, 202

test("a closed deck is refused", function()
	local carrier = fake()
	local deck = ClubDeck.new(Names, carrier)
	local ok, why = deck.hold(ALICE)
	eq(ok, false, "refused")
	eq(why, Names.Refusal.Closed, "why")
	eq(deck.held(), false, "not held")
end)

test("an open deck is taken and held", function()
	local carrier, attrs = fake()
	local deck = ClubDeck.new(Names, carrier)
	deck.setOpen(true)
	local ok = deck.hold(ALICE)
	eq(ok, true, "taken")
	eq(deck.held(), true, "held")
	eq(deck.holder(), ALICE, "holder")
	eq(attrs[Names.Attr.Holder], ALICE, "attribute")
end)

test("a second player is refused while it is held, the same player again is not", function()
	local carrier = fake()
	local deck = ClubDeck.new(Names, carrier)
	deck.setOpen(true)
	deck.hold(ALICE)
	local ok, why = deck.hold(BOB)
	eq(ok, false, "bob refused")
	eq(why, Names.Refusal.Held, "why")
	eq(deck.hold(ALICE), true, "alice again")
end)

test("only the holder releases", function()
	local carrier = fake()
	local deck = ClubDeck.new(Names, carrier)
	deck.setOpen(true)
	deck.hold(ALICE)
	eq(deck.release(BOB), false, "bob can't")
	eq(deck.held(), true, "still held")
	eq(deck.release(ALICE), true, "alice can")
	eq(deck.held(), false, "free")
	eq(deck.hold(BOB), true, "bob now")
end)

test("the club clears the holder when the deck closes", function()
	local carrier = fake()
	local deck = ClubDeck.new(Names, carrier)
	deck.setOpen(true)
	deck.hold(ALICE)
	deck.setOpen(false)
	deck.clear()
	eq(deck.held(), false, "cleared")
	eq(deck.hold(BOB), false, "closed")
end)

test("setOpen writes only a change", function()
	local carrier, _, count = fake()
	local deck = ClubDeck.new(Names, carrier)
	deck.setOpen(true)
	deck.setOpen(true)
	eq(count.writes, 1, "one write")
	deck.setOpen(false)
	eq(count.writes, 2, "a change writes")
end)

test("a holder that is not a number reads as nobody", function()
	local carrier, attrs = fake()
	attrs[Names.Attr.Holder] = "someone"
	local deck = ClubDeck.new(Names, carrier)
	eq(deck.holder(), nil, "no holder")
	eq(deck.held(), false, "not held")
end)

test("HYPE publishes its time", function()
	local carrier, attrs = fake()
	local deck = ClubDeck.new(Names, carrier)
	deck.hype(12.5)
	eq(attrs[Names.Attr.HypeAt], 12.5, "time")
end)

test("hypeAt reads the published time, nothing before one", function()
	local carrier = fake()
	local deck = ClubDeck.new(Names, carrier)
	eq(deck.hypeAt(), nil, "none yet")
	deck.hype(33)
	eq(deck.hypeAt(), 33, "the time")
end)

test("the names are distinct", function()
	local seen: { [string]: boolean } = {}
	for _, v in Names.Attr :: { [string]: string } do
		eq(seen[v], nil, "duplicate " .. v)
		seen[v] = true
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, "; "))
end
