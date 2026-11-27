--!strict
-- Offline test of who steps back at a handover (DalbitMix/MixLineApply.luau through MixLine, brief 61 item 167): before the incoming
-- DJ is stood at DJ_SPOT, the outgoing DJ steps to the booth's rear (MixLineSpot.Side.Rear) and an outgoing back to back guest to
-- the rear on the side of the deck not on air (RearLeft for deck A, RearRight for deck B), so two players never share the spot.
-- When the handover is called off (IncomingLeft, HandoverCancelled) the pair at the rear, still the turn's DJ and guest, go back to
-- DJ_SPOT and the guest's deck side (item 167.5); a pair never sent to the rear is not moved.
-- Over the real rules and MixConfig with stub decks, a stub shift book and a stub clock. Each test names the failure it catches.
-- Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line_rear.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineSpot = require("../../../ReplicatedStorage/DalbitMix/MixLineSpot")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixLineNames = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLine = require("../MixLine")
local SeatEnd = MixLineNames.SeatEnd

local Deck, Side = MixNames.Deck, MixLineSpot.Side
local Turns = MixConfig.Turn

-- the stubs the tests turn: the deck on air, the clock, takes and seats refused, and every placement made
type Rig = {
	line: MixLine.MixLine,
	clock: { now: number },
	onAir: { deck: string? },
	refuseTake: { [number]: boolean },
	refuseSeat: { [number]: boolean },
	placed: { string },
}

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
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local DJ, NEXT, GUEST = 1, 2, 5

local function placement(id: number, side: MixLineSpot.SideName): string
	return id .. ":" .. side
end

local function newRig(): Rig
	local clock = { now = 1000 }
	local onAir: { deck: string? } = { deck = nil }
	local refuseTake: { [number]: boolean } = {}
	local refuseSeat: { [number]: boolean } = {}
	local placed: { string } = {}
	local decks: MixLine.Decks = {
		take = function(_self, owner)
			return refuseTake[owner] ~= true
		end,
		apply = function() end,
		fadeToHouse = function() end,
		release = function() end,
		endsAt = function()
			return nil
		end,
		louder = function()
			return onAir.deck
		end,
		heldDeck = function()
			return onAir.deck
		end,
		airDeck = function()
			return if onAir.deck ~= nil then onAir.deck else Deck.A
		end,
		trackOf = function()
			return nil
		end,
		destroy = function() end,
	}
	local line = MixLine.new({
		decks = decks,
		hooks = {
			seat = function(id)
				return refuseSeat[id] ~= true
			end,
			unseat = function() end,
			job = function()
				return true
			end,
			busy = function()
				return true
			end,
			may = function()
				return true
			end,
		},
		outcomes = { Completed = "Completed", Forfeit = "Forfeit", Left = "Left" },
		chipId = "ChipId",
		lineWord = "ChipWord",
		now = function()
			return clock.now
		end,
		nameOf = tostring,
		bump = function()
			return true
		end,
		setRated = function() end,
		crowd = function() end,
		distanceToSpot = function()
			return 0
		end,
		publish = function() end,
		say = function() end,
		place = function(id, side)
			table.insert(placed, placement(id, side))
		end,
	})
	return {
		line = line,
		clock = clock,
		onAir = onAir,
		refuseTake = refuseTake,
		refuseSeat = refuseSeat,
		placed = placed,
	}
end

local function take(rig: Rig, id: number)
	rig.line.setInHall(id, true)
	rig.line.join(id)
	rig.line.takeDecks(id)
end

-- the turn plays out its songs on `deck` with NEXT waiting, so NEXT is called up for a handover
local function playOut(rig: Rig, deck: string)
	rig.line.setInHall(NEXT, true)
	rig.line.join(NEXT)
	for _ = 1, Turns.Songs do
		rig.onAir.deck = deck
		rig.line.onLouder(deck)
		rig.clock.now += Turns.OnAirSeconds
		rig.line.tick()
	end
end

-- the placements made from `from` on
local function since(rig: Rig, from: number): { string }
	local out: { string } = {}
	for i = from, #rig.placed do
		table.insert(out, rig.placed[i])
	end
	return out
end

local function same(got: { string }, want: { string }): boolean
	if #got ~= #want then
		return false
	end
	for i, entry in want do
		if got[i] ~= entry then
			return false
		end
	end
	return true
end

test(
	"a handover steps the outgoing DJ to the rear before the incoming DJ stands at DJ_SPOT (they shared the spot)",
	function()
		local rig = newRig()
		take(rig, DJ)
		playOut(rig, Deck.A)
		local from = #rig.placed + 1
		rig.line.takeDecks(NEXT)
		local got = since(rig, from)
		expect(
			same(got, { placement(DJ, Side.Rear), placement(NEXT, Side.Spot) }),
			"placements were " .. table.concat(got, " ")
		)
	end
)

test(
	"with deck A on air an outgoing guest steps to the rear of deck B's side, after the DJ and before the incoming DJ",
	function()
		local rig = newRig()
		rig.onAir.deck = Deck.A
		take(rig, DJ)
		rig.line.setInHall(GUEST, true)
		rig.line.invite(DJ, GUEST)
		rig.line.accept(GUEST)
		expect(rig.placed[#rig.placed] == placement(GUEST, Side.Right), "the guest did not stand on deck B's side")
		playOut(rig, Deck.A)
		local from = #rig.placed + 1
		rig.line.takeDecks(NEXT)
		local got = since(rig, from)
		expect(
			same(got, { placement(DJ, Side.Rear), placement(GUEST, Side.RearRight), placement(NEXT, Side.Spot) }),
			"placements were " .. table.concat(got, " ")
		)
	end
)

test("with deck B on air an outgoing guest steps to the rear of deck A's side", function()
	local rig = newRig()
	rig.onAir.deck = Deck.B
	take(rig, DJ)
	rig.line.setInHall(GUEST, true)
	rig.line.invite(DJ, GUEST)
	rig.line.accept(GUEST)
	playOut(rig, Deck.B)
	local from = #rig.placed + 1
	rig.line.takeDecks(NEXT)
	local got = since(rig, from)
	expect(
		same(got, { placement(DJ, Side.Rear), placement(GUEST, Side.RearLeft), placement(NEXT, Side.Spot) }),
		"placements were " .. table.concat(got, " ")
	)
end)

test(
	"a guest who joined on deck B's side steps to deck A's rear when deck B is on air at the handover (the side follows the air)",
	function()
		local rig = newRig()
		rig.onAir.deck = Deck.A
		take(rig, DJ)
		rig.line.setInHall(GUEST, true)
		rig.line.invite(DJ, GUEST)
		rig.line.accept(GUEST)
		expect(rig.placed[#rig.placed] == placement(GUEST, Side.Right), "the guest did not stand on deck B's side")
		playOut(rig, Deck.B)
		local from = #rig.placed + 1
		rig.line.takeDecks(NEXT)
		local got = since(rig, from)
		expect(
			same(got, { placement(DJ, Side.Rear), placement(GUEST, Side.RearLeft), placement(NEXT, Side.Spot) }),
			"placements were " .. table.concat(got, " ")
		)
	end
)

test("a first take steps nobody back (a DJ with nobody to hand over to was moved)", function()
	local rig = newRig()
	take(rig, DJ)
	expect(same(rig.placed, { placement(DJ, Side.Spot) }), "placements were " .. table.concat(rig.placed, " "))
end)

test("a handover take the decks refuse moves nobody, the outgoing DJ included", function()
	local rig = newRig()
	take(rig, DJ)
	playOut(rig, Deck.A)
	local from = #rig.placed + 1
	rig.refuseTake[NEXT] = true
	rig.line.takeDecks(NEXT)
	local got = since(rig, from)
	expect(#got == 0, "placements were " .. table.concat(got, " "))
end)

test("a handover take whose seat the shift book refuses moves nobody, the outgoing DJ included", function()
	local rig = newRig()
	take(rig, DJ)
	playOut(rig, Deck.A)
	local from = #rig.placed + 1
	rig.refuseSeat[NEXT] = true
	rig.line.takeDecks(NEXT)
	local got = since(rig, from)
	expect(#got == 0, "placements were " .. table.concat(got, " "))
end)

-- the pair has taken over from NEXT: the turn plays out with NEXT waiting, then NEXT takes the decks
local function handOver(rig: Rig, deck: string): number
	playOut(rig, deck)
	rig.line.takeDecks(NEXT)
	return #rig.placed + 1
end

local function withGuest(rig: Rig)
	take(rig, DJ)
	rig.line.setInHall(GUEST, true)
	rig.line.invite(DJ, GUEST)
	rig.line.accept(GUEST)
end

test("an incoming DJ who leaves puts the outgoing DJ back on DJ_SPOT (the DJ was left at the rear)", function()
	local rig = newRig()
	take(rig, DJ)
	local from = handOver(rig, Deck.A)
	rig.line.seatEnded(NEXT, SeatEnd.Asked)
	local got = since(rig, from)
	expect(same(got, { placement(DJ, Side.Spot) }), "placements were " .. table.concat(got, " "))
end)

test("an incoming DJ who leaves puts the outgoing guest back on their deck's side", function()
	local rig = newRig()
	rig.onAir.deck = Deck.A
	withGuest(rig)
	local from = handOver(rig, Deck.A)
	rig.line.seatEnded(NEXT, SeatEnd.Asked)
	local got = since(rig, from)
	expect(
		same(got, { placement(DJ, Side.Spot), placement(GUEST, Side.Right) }),
		"placements were " .. table.concat(got, " ")
	)
end)

test("the handover called off after the incoming DJ left moves nobody again (the pair was stood twice)", function()
	local rig = newRig()
	take(rig, DJ)
	handOver(rig, Deck.A)
	rig.line.seatEnded(NEXT, SeatEnd.Asked)
	local from = #rig.placed + 1
	rig.line.leaveLine(NEXT)
	rig.line.tick()
	local got = since(rig, from)
	expect(#got == 0, "placements were " .. table.concat(got, " "))
end)

test("a handover called off before anyone took the decks moves nobody (a DJ who walked off was pulled back)", function()
	local rig = newRig()
	take(rig, DJ)
	playOut(rig, Deck.A)
	local from = #rig.placed + 1
	rig.line.leaveLine(NEXT)
	rig.line.tick()
	local got = since(rig, from)
	expect(#got == 0, "placements were " .. table.concat(got, " "))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_line_rear: " .. #failed .. " failed")
end
