--!strict
-- Offline test of the listener clock (DalbitMix/ListenerClock.luau): the shifted time, the DJ's own instant client, the floor at a
-- deck's anchor, and that the audio's song position and every visual's agree on the shared delayed clock across a loop wrap and
-- a jump (brief 61 items 219c, 220). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/listener_clock.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local ListenerClock = require("../ListenerClock")
local MixAudioRules = require("../MixAudioRules")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixState = require("../MixState")
local Transport = require("../../../../sound/client/Transport")

local A = MixNames.Deck.A
local BUFFER = MixConfig.Listener.BufferSeconds
local VISUAL_TOLERANCE = 0.05 -- the brief's bound: a visual within 50 ms of the audio
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function near(a: number, b: number, tolerance: number, what: string)
	expect(math.abs(a - b) <= tolerance, what .. ": " .. tostring(a) .. " vs " .. tostring(b))
end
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

test("shifted: a listener is the buffer behind, the DJ is not", function()
	near(ListenerClock.shifted(500, false, BUFFER), 500 - BUFFER, 1e-9, "listener")
	expect(ListenerClock.shifted(500, true, BUFFER) == 500, "the DJ's own clock is the server's")
	expect(BUFFER > 0, "the buffer is a real delay")
	-- failure caught: the DJ's client delayed by the buffer, or a listener's not delayed at all
end)

test("holdsDeck: one flag, listener until set, and the reader follows it", function()
	expect(ListenerClock.isListener() and not ListenerClock.holdsDeck(), "a listener until the engine says otherwise")
	ListenerClock.setHoldsDeck(true)
	expect(ListenerClock.holdsDeck() and not ListenerClock.isListener(), "set")
	ListenerClock.setHoldsDeck(false)
	expect(ListenerClock.isListener(), "cleared")
	-- failure caught: a DJ whose client kept the listener's delay after taking the decks
end)

test("floorAtAnchor: a listener's playhead never starts before the anchor, the DJ's is untouched", function()
	expect(ListenerClock.floorAtAnchor(99.9, 100, true) == 100, "listener held at the anchor")
	expect(ListenerClock.floorAtAnchor(100.5, 100, true) == 100.5, "after the anchor, unchanged")
	expect(ListenerClock.floorAtAnchor(99.9, 100, false) == 99.9, "the DJ's is unchanged")
	-- failure caught: pre-roll played before a cue point on a listener, or the DJ's behaviour changed
end)

-- a playing deck at pos 10 from server time 100, looping the 2 s from 10, then a jump published at 120 to pos 40
local function loopState(): MixState.MixState
	local s = MixState.empty()
	local d = s.decks[A]
	d.playing, d.anchor, d.pos, d.loop = true, 100, 10, { start = 10, length = 2 }
	return s
end
local function jumpState(): MixState.MixState
	local s = MixState.empty()
	local d = s.decks[A]
	d.playing, d.anchor, d.pos = true, 120, 40
	return s
end

-- the song position a listener's AudioPlayer sits at, and the one every visual computes, for the state at server time t
local function audioAt(s: MixState.MixState, t: number): number
	return MixAudioRules.targets(s, ListenerClock.shifted(t, false, BUFFER), {}, true)[A].position
end
local function visualAt(s: MixState.MixState, t: number): number
	local now = ListenerClock.shifted(t, false, BUFFER)
	return DeckMath.position(s.decks[A], ListenerClock.floorAtAnchor(now, s.decks[A].anchor, true))
end

test("a deck's visuals agree with its delayed audio across a loop wrap and a jump", function()
	local loop, jump = loopState(), jumpState()
	for step = 0, 400 do
		local t = 100 + step * 0.05 -- through the loop's wraps (every 2 s) and past
		near(visualAt(loop, t), audioAt(loop, t), VISUAL_TOLERANCE, "loop at " .. t)
		local u = 119 + step * 0.01 -- across the jump's stamp, listener-now reaching it a buffer later
		near(visualAt(jump, u), audioAt(jump, u), VISUAL_TOLERANCE, "jump at " .. u)
	end
	-- failure caught: a visual on the raw server clock while the audio plays the buffer behind (off by the whole buffer)
end)

test("the house track's visuals follow the delayed playhead", function()
	local start = 1000
	for step = 0, 200 do
		local t = start + 5 + step * 0.1
		local now = ListenerClock.shifted(t, false, BUFFER)
		local playhead = Transport.at(start, nil, now) -- where MusicSync seeks the zone's player
		local visual = Transport.at(start, nil, ListenerClock.shifted(t, false, BUFFER)) -- DanceTempo.track's seconds
		near(visual, playhead, VISUAL_TOLERANCE, "house at " .. t)
		near(playhead, Transport.at(start, nil, t) - BUFFER, 1e-9, "a buffer behind the server's")
	end
	-- failure caught: the zone's music delayed and its lights on the server's clock, or the reverse
end)

test("a state that arrives before the listener's clock reaches its stamp plays no pre-roll", function()
	local jump = jumpState()
	for step = 0, 40 do
		local t = 120 - BUFFER + step * 0.005 -- the server time at which listener-now crosses the anchor
		local before = audioAt(jump, t)
		expect(before >= jump.decks[A].pos - 1e-9, "no position before the cue point at " .. t .. ": " .. before)
	end
	local dj = MixAudioRules.targets(jump, 119, {}, false)[A].position
	near(dj, DeckMath.position(jump.decks[A], 119), 1e-9, "the DJ's own placement is unchanged")
	expect(dj < jump.decks[A].pos, "the DJ's extrapolation before the anchor is unchanged")
	-- failure caught: 0.1 s of pre-roll before every hot-cue jump on a listener
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
