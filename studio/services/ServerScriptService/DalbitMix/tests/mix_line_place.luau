--!strict
-- Offline test of who the DJ line stands where (DalbitMix/MixLineApply.luau through MixLine, brief 61 item 153.4): a take stands the
-- DJ at DJ_SPOT and a back to back accept stands the guest beside it on their deck's side (deps.place with a MixLineSpot.Side), over
-- the real rules with stub decks and a stub shift book. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line_place.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineSpot = require("../../../ReplicatedStorage/DalbitMix/MixLineSpot")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixLineNames = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLine = require("../MixLine")
local SeatEnd = MixLineNames.SeatEnd

local Deck, Side = MixNames.Deck, MixLineSpot.Side

-- the stubs the tests turn: the deck the decks report on air, takes and seats refused, and every placement made
type Rig = {
	line: MixLine.MixLine,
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
local NOW = 1000

local function placement(id: number, side: MixLineSpot.SideName): string
	return id .. ":" .. side
end

local function newRig(): Rig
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
			return NOW
		end,
		nameOf = tostring,
		bump = function()
			return true
		end,
		setRated = function() end,
		crowd = function() end,
		distanceToSpot = function()
			return MixConfig.Afk.StandRadiusStuds + 1
		end,
		publish = function() end,
		say = function() end,
		place = function(id, side)
			table.insert(placed, placement(id, side))
		end,
	})
	return { line = line, onAir = onAir, refuseTake = refuseTake, refuseSeat = refuseSeat, placed = placed }
end

local function take(rig: Rig, id: number)
	rig.line.setInHall(id, true)
	rig.line.join(id)
	rig.line.takeDecks(id)
end

local function backToBack(rig: Rig)
	take(rig, DJ)
	rig.line.setInHall(GUEST, true)
	rig.line.invite(DJ, GUEST)
	rig.line.accept(GUEST)
end

test("taking the decks stands the DJ at DJ_SPOT (a DJ who took from across the hall stayed there)", function()
	local rig = newRig()
	take(rig, DJ)
	expect(#rig.placed == 1 and rig.placed[1] == placement(DJ, Side.Spot), "the DJ was not stood at DJ_SPOT")
end)

test("a take the decks refuse stands nobody (a player with no decks was moved behind the console)", function()
	local rig = newRig()
	rig.refuseTake[DJ] = true
	take(rig, DJ)
	expect(#rig.placed == 0, "a refused take moved the player")
end)

test("a take whose seat the shift book refuses stands nobody", function()
	local rig = newRig()
	rig.refuseSeat[DJ] = true
	take(rig, DJ)
	expect(#rig.placed == 0, "a refused seat moved the player")
end)

test("the next DJ's take at a handover stands them at DJ_SPOT", function()
	local rig = newRig()
	take(rig, DJ)
	rig.line.setInHall(NEXT, true)
	rig.line.join(NEXT)
	rig.line.seatEnded(DJ, SeatEnd.Asked)
	rig.line.takeDecks(NEXT)
	expect(rig.placed[#rig.placed] == placement(NEXT, Side.Spot), "the next DJ was not stood at DJ_SPOT")
end)

test(
	"a guest who accepts while deck A is on air takes deck B and stands on the DJ's right (the guest stayed away)",
	function()
		local rig = newRig()
		rig.onAir.deck = Deck.A
		backToBack(rig)
		expect(rig.placed[#rig.placed] == placement(GUEST, Side.Right), "the guest was not stood on deck B's side")
	end
)

test("a guest who accepts while deck B is on air takes deck A and stands on the DJ's left", function()
	local rig = newRig()
	rig.onAir.deck = Deck.B
	backToBack(rig)
	expect(rig.placed[#rig.placed] == placement(GUEST, Side.Left), "the guest was not stood on deck A's side")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_line_place: " .. #failed .. " failed")
end
