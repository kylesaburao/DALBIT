--!strict
-- Offline test of the hall DJ line's turn cap as the server wires it (DalbitMix/MixLine.luau over the real MixLineRules and
-- MixConfig, with stub decks, a stub shift book and a stub clock): the cap is (songs per turn x the longest analysed hall track)
-- + the blend allowance, read from the real HallTrackData, not the fallback; and MixLineRules.longestTrack picks the longest
-- length among the listed keys. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line_cap.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local HallTrackData = require("../../../../club/client/HallTrackData")
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineRules = require("../../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixLine = require("../MixLine")

local Turns, Deck = MixConfig.Turn, MixNames.Deck
local CHIP = "ChipId"
local OUTCOMES = { Completed = "Completed", Forfeit = "Forfeit", Left = "Left" }
local SHORT_SECONDS = 1 -- how far short of the cap the first check stands
local DJ, NEXT = 1, 2

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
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
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

type Rig = { line: MixLine.MixLine, clock: { now: number }, capLocked: { [number]: boolean } }

-- a line over stub seams: every seat is granted, nobody stands at the spot, and the cap locks last applied are kept
local function newRig(longestTrackSeconds: number?): Rig
	local clock = { now = 1000 }
	local capLocked: { [number]: boolean } = {}
	local decks: MixLine.Decks = {
		take = function(_self, _owner)
			return true
		end,
		apply = function(_self, holds)
			table.clear(capLocked)
			for id, capped in holds.capLocked do
				capLocked[id] = capped
			end
		end,
		fadeToHouse = function(_self) end,
		release = function(_self, _endsAt) end,
		endsAt = function(_self, _deckId)
			return nil
		end,
		louder = function(_self)
			return Deck.A
		end,
		heldDeck = function(_self)
			return Deck.A
		end,
		airDeck = function(_self)
			return Deck.A
		end,
		trackOf = function(_self, _deckId)
			return nil
		end,
		destroy = function(_self) end,
	}
	local line = MixLine.new({
		decks = decks,
		hooks = {
			seat = function(_id, _chipId, _retireNpc)
				return true
			end,
			unseat = function(_id, _lineWord, _outcome) end,
			job = function(_id)
				return true
			end,
			busy = function(_id)
				return true
			end,
			may = function(_id)
				return true
			end,
		},
		outcomes = OUTCOMES,
		chipId = CHIP,
		lineWord = nil,
		now = function()
			return clock.now
		end,
		nameOf = function(id)
			return "P" .. id
		end,
		bump = function(_id, _stat)
			return true
		end,
		setRated = function(_id, _word) end,
		crowd = function(_rating) end,
		distanceToSpot = function(_id)
			return MixConfig.Afk.StandRadiusStuds + 1
		end,
		publish = function(_strip, _mine) end,
		say = function(_reason, _message) end,
		longestTrackSeconds = longestTrackSeconds,
	})
	return { line = line, clock = clock, capLocked = capLocked }
end

-- the analysis' longest track, read straight from the data
local function analysedLongest(): number
	local longest = 0
	for _, analysis in HallTrackData do
		longest = math.max(longest, analysis.duration)
	end
	return longest
end

-- a DJ on the decks with a player waiting in line, the clock moved `seconds` on, then one tick: how many are cap locked
local function capLocksAfter(rig: Rig, seconds: number): number
	rig.line.setInHall(DJ, true)
	rig.line.join(DJ)
	rig.line.takeDecks(DJ)
	rig.line.setInHall(NEXT, true)
	rig.line.join(NEXT)
	rig.clock.now += seconds
	rig.line.setInHall(DJ, true)
	rig.line.setInHall(NEXT, true)
	rig.line.tick()
	local n = 0
	for _ in rig.capLocked do
		n += 1
	end
	return n
end

test("the turn cap is songs x the analysis' longest hall track + the blend allowance, not the fallback", function()
	local longest = analysedLongest()
	local cap = Turns.Songs * longest + Turns.CapExtraSeconds
	if cap == MixLineRules.capSeconds(MixLineRules.new()) then
		error("the analysis' cap equals the fallback's, so this test cannot tell them apart")
	end
	eq(capLocksAfter(newRig(longest), cap - SHORT_SECONDS), 0, "no cap lock short of the analysis' cap")
	eq(capLocksAfter(newRig(longest), cap), 1, "the cap lock at the analysis' cap")
end)

test("longestTrack picks the longest listed key with a length, skipping keys without one", function()
	local lengths: { [string]: number } = { short = 10, long = 30, unlisted = 99 }
	local function lengthOf(key: string): number?
		return lengths[key]
	end
	eq(MixLineRules.longestTrack({ "short", "long", "unknown" }, lengthOf), 30, "the longest listed length")
	eq(MixLineRules.longestTrack({ "unknown" }, lengthOf), nil, "no listed key has a length")
	eq(MixLineRules.longestTrack({}, lengthOf), nil, "no keys")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
