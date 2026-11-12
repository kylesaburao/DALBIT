--!strict
-- Offline test of the mix's state a venue's clients read (studio/club/DjMix.luau), the mix's end at a player DJ's deck speed
-- through DalbitMix's DeckPlaying. Run from the repo root:
--     luau studio/club/tests/djmix.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ClubLifeNames = require("../ClubLifeNames")
local DeckMath = require("../../services/ReplicatedStorage/DalbitMix/DeckMath")
local DeckPlaying = require("../../services/ReplicatedStorage/DalbitMix/DeckPlaying")
local DjMix = require("../DjMix")
local MixConfig = require("../../services/ReplicatedStorage/DalbitMix/MixConfig")
local MixNames = require("../../services/ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../services/ReplicatedStorage/DalbitMix/MixState")

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": got " .. tostring(a) .. ", wanted " .. tostring(b), 2)
	end
end

local NEW = ClubLifeNames.Change.New
local NAMES = { OnAir = "On", MixEnd = "End" }
local function fresh(): (DjMix.Mix, { [string]: string | number })
	local written: { [string]: string | number } = {}
	local mix = DjMix.new({
		players = { "A", "B" },
		onAir = "A",
		names = NAMES,
		set = function(name: string, value: string | number)
			written[name] = value
		end,
	})
	return mix, written
end

test("the first player on air is published at once", function()
	local _, written = fresh()
	eq(written.On, "A", "on air")
	eq(written.End, nil, "no mix's end yet")
end)

test("each new track puts the other player on air; a join or no change does not", function()
	local mix, written = fresh()
	DjMix.step(mix, "join", 0, false)
	eq(written.On, "A", "a join")
	DjMix.step(mix, nil, 0, false)
	eq(written.On, "A", "no change")
	DjMix.step(mix, NEW, 100, false)
	eq(written.On, "B", "a new track")
	DjMix.step(mix, NEW, 200, false)
	eq(written.On, "A", "and back")
end)

test("the mix's end is due once a start, never while paused", function()
	local mix, written = fresh()
	eq(DjMix.step(mix, nil, 100, true), false, "paused")
	eq(DjMix.step(mix, nil, 100, false), true, "due")
	DjMix.publishEnd(mix, 100, 32)
	eq(written.End, 132, "the start plus the seconds")
	eq(DjMix.step(mix, nil, 100, false), false, "published for this start")
	eq(DjMix.step(mix, NEW, 300, false), true, "due again at a new start")
end)

test(
	"a deck at the top of its tempo range publishes the mix's end when the deck reaches it (catches speed 1 assumed)",
	function()
		local d = MixState.empty().decks[MixNames.Deck.A]
		d.track, d.pos, d.anchor, d.tempo, d.playing = "TestTrack", 30, 100, MixConfig.Tempo.Range, true
		local p = assert(
			DeckPlaying.of(d, 110, function()
				return 200
			end),
			"a Playing"
		)
		local mix, written = fresh()
		DjMix.publishEnd(mix, p.start, 64, p.speed)
		local reaches = d.anchor + (64 - d.pos) / DeckMath.speed(d) -- the server time the deck plays song second 64
		if math.abs((written.End :: number) - reaches) > 1e-9 then
			error("the end is at " .. tostring(written.End) .. ", the deck reaches it at " .. reaches)
		end
	end
)

test(
	"a handed deck's mix's end is due once a track, however its start moves (catches a hot cue republishing it)",
	function()
		local mix, written = fresh()
		eq(DjMix.step(mix, nil, 100, true, true), false, "paused: not due")
		eq(DjMix.step(mix, nil, 100, false, true), true, "due on the first unpaused tick")
		DjMix.publishEnd(mix, 100, 32)
		eq(written.End, 132, "the start plus the seconds")
		eq(DjMix.step(mix, nil, 140, false, true), false, "a jump, a nudge or a tempo change moves the start: not due")
		eq(written.End, 132, "the end kept")
		eq(DjMix.step(mix, NEW, 300, false, true), true, "due again on a new track")
		DjMix.publishEnd(mix, 300, 32)
		eq(DjMix.step(mix, nil, 300, false, true), false, "and once")
	end
)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("djmix: " .. failed .. " failed")
end
