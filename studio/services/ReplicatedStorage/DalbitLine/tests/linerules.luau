--!strict
-- Offline test of THE LINE's grading and rush rule (DalbitLine/LineRules.luau, LineRush.luau). Every band and count is
-- read from LineConfig, so the expectations move with it. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitLine/tests/linerules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local LineConfig = require("../LineConfig")
local LineNames = require("../LineNames")
local LineRules = require("../LineRules")
local LineRush = require("../LineRush")

local Mark, Step = LineNames.Mark, LineNames.Step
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

local COOK = 45 -- a dish's cook seconds: the test's own number
local FRY_AT = 100
local function flipAfter(share: number): string
	return LineRules.flipMark(FRY_AT, FRY_AT + share * COOK, COOK)
end
local S = LineConfig.FlipShares

for _, step in { Step.Simmer, Step.Steam, Step.Brew } do
	local b = LineConfig.Holds[step]
	test(step .. " hold: before the green band cancels, not a PLAIN dish", function()
		eq(LineRules.holdMark(step, b.greenFrom - 0.01), nil, "early release")
	end)
	test(step .. " hold: green is PERFECT at both ends", function()
		eq(LineRules.holdMark(step, b.greenFrom), Mark.Perfect, "from")
		eq(LineRules.holdMark(step, b.greenTo), Mark.Perfect, "to")
	end)
	test(step .. " hold: amber is GOOD, past amber PLAIN", function()
		eq(LineRules.holdMark(step, b.greenTo + 0.01), Mark.Good, "amber start")
		eq(LineRules.holdMark(step, b.amberTo), Mark.Good, "amber end")
		eq(LineRules.holdMark(step, b.amberTo + 0.01), Mark.Plain, "red")
	end)
end

test("a hold of an untimed step errors instead of grading silently", function()
	eq(pcall(LineRules.holdMark, "Slice", 3), false, "slice")
end)

test("flip: raw is PLAIN", function()
	eq(flipAfter(S.BrowningAt / 2), Mark.Plain, "raw")
end)
test("flip: early browning PLAIN, late browning GOOD", function()
	eq(flipAfter(S.BrowningAt + (S.DoneAt - S.BrowningAt) * S.BrowningGoodFrom / 2), Mark.Plain, "early")
	eq(flipAfter(S.DoneAt - 0.01), Mark.Good, "late")
end)
test("flip: the DONE window is PERFECT, from its start to its end", function()
	eq(flipAfter(S.DoneAt), Mark.Perfect, "start")
	eq(flipAfter(S.DoneAt + S.DoneWindow), Mark.Perfect, "end")
end)
test("flip: charring is GOOD, burnt PLAIN", function()
	eq(flipAfter(S.DoneAt + S.DoneWindow + S.CharDelay / 2), Mark.Good, "char")
	eq(flipAfter(S.DoneAt + S.DoneWindow + S.CharDelay + 0.01), Mark.Plain, "burnt")
end)
test("flip: a flip stamped before the fry is read as no time gone", function()
	eq(LineRules.flipMark(FRY_AT, FRY_AT - 5, COOK), Mark.Plain, "clamped")
end)
test("flip: a longer kitchen class stretches the stages", function()
	local at = FRY_AT + S.DoneAt * COOK
	eq(LineRules.flipMark(FRY_AT, at, COOK), Mark.Perfect, "own class")
	eq(LineRules.flipMark(FRY_AT, at, COOK * 3), Mark.Plain, "slower class: still raw")
end)

-- a grill piece (the one-sided class) put down at FRY_AT and judged `share` of a cook's seconds later; and a flipping
-- class piece with its second side put down at the flip
local function pieceAfter(share: number): string
	local cfg = LineRules.flipConfig(COOK)
	local piece = {
		id = 1,
		cut = LineConfig.FlipClass,
		cls = LineConfig.FlipClass,
		down = 1,
		downAt = FRY_AT,
		secs = { 0, 0 },
		frozen = false,
		strip = 0,
		cutIndex = 0,
		len = 1,
		slots = 1,
	}
	return LineRules.pieceMark(piece, FRY_AT + share * COOK, cfg)
end
test("pieceMark: DONE inside its window is PERFECT, charring GOOD, anything else PLAIN", function()
	eq(pieceAfter(S.BrowningAt / 2), Mark.Plain, "raw")
	eq(pieceAfter(S.DoneAt - 0.01), Mark.Plain, "still browning")
	eq(pieceAfter(S.DoneAt), Mark.Perfect, "window start")
	eq(pieceAfter(S.DoneAt + S.DoneWindow), Mark.Perfect, "window end")
	eq(pieceAfter(S.DoneAt + S.DoneWindow + S.CharDelay / 2), Mark.Good, "charring")
	eq(pieceAfter(S.DoneAt + S.DoneWindow + S.CharDelay + 0.01), Mark.Plain, "burnt")
end)
test("pieceMark: a two-sided piece is PERFECT only with both sides done, GOOD when either side chars", function()
	local cfg = LineRules.flipConfig(COOK)
	local class = cfg.Classes[LineConfig.FlipClass]
	class.Flip = true
	local done, window = class.DoneAt, class.DoneWindow
	local piece = {
		id = 1,
		cut = LineConfig.FlipClass,
		cls = LineConfig.FlipClass,
		down = 2,
		downAt = FRY_AT + done + 1,
		secs = { done + window + 1, 0 }, -- the first side has charred a little (past its window), the second just went down
		frozen = false,
		strip = 0,
		cutIndex = 0,
		len = 1,
		slots = 1,
	}
	eq(LineRules.pieceMark(piece, piece.downAt + 1, cfg), Mark.Plain, "the second side is still raw")
	eq(LineRules.pieceMark(piece, piece.downAt + done, cfg), Mark.Good, "both done, the first charring")
	piece.secs[1] = done
	eq(LineRules.pieceMark(piece, piece.downAt + done, cfg), Mark.Perfect, "both done inside their windows")
end)

test("ring phase is a pure function of time and wraps each period", function()
	local p = LineConfig.Rings[Step.Plate].period
	eq(LineRules.ringPhase(7, 7, p), 0, "start")
	eq(math.abs(LineRules.ringPhase(7 + p * 3.25, 7, p) - 0.25) < 1e-9, true, "wrapped")
end)
for _, step in { Step.Plate, Step.Assemble, Step.Scoop } do
	local b = LineConfig.Rings[step]
	test(step .. " ring: green PERFECT, amber GOOD, earlier PLAIN", function()
		eq(LineRules.ringMark(step, b.greenFrom), Mark.Perfect, "green from")
		eq(LineRules.ringMark(step, b.greenTo), Mark.Perfect, "green to")
		eq(LineRules.ringMark(step, b.amberFrom), Mark.Good, "amber")
		eq(LineRules.ringMark(step, b.amberFrom - 0.01), Mark.Plain, "early")
		eq(LineRules.ringMark(step, 0), Mark.Plain, "just opened")
	end)
end

test("a dish is PERFECT only if every timed step is", function()
	eq(LineRules.dishMark({ Mark.Perfect, Mark.Perfect }), Mark.Perfect, "all")
	eq(LineRules.dishMark({ Mark.Perfect, Mark.Good }), Mark.Good, "one good")
end)
test("a dish with any PLAIN step is PLAIN, even beside PERFECT", function()
	eq(LineRules.dishMark({ Mark.Perfect, Mark.Plain, Mark.Good }), Mark.Plain, "plain")
end)
test("a dish with no timed step has no mark", function()
	eq(LineRules.dishMark({}), nil, "none")
end)

test("plain taps are untimed and timed steps all have a kind", function()
	for _, tap in { "Slice", "Add", "Ladle", "Fry", "Whisk" } do
		eq(LineRules.isTimed(tap), false, tap)
	end
	for step in LineConfig.Kinds do
		eq(LineRules.isTimed(step), true, step)
	end
end)
test("points rank PERFECT over GOOD over PLAIN; the payload key is named once", function()
	eq(LineRules.points(Mark.Perfect) > LineRules.points(Mark.Good), true, "perfect")
	eq(LineRules.points(Mark.Good) > LineRules.points(Mark.Plain), true, "good")
	eq(LineRules.payloadKey(), LineNames.PayloadKey, "key")
end)

local R = LineConfig.Rush
test("rush: on at the on count, not one below", function()
	eq(LineRush.next(false, R.On), true, "on")
	eq(LineRush.next(false, R.On - 1), false, "below")
end)
test("rush: stays on above the off count, off at it (hysteresis)", function()
	eq(LineRush.next(true, R.Off + 1), true, "stays")
	eq(LineRush.next(true, R.Off), false, "off")
	eq(LineRush.next(true, 0), false, "empty")
end)
test("rush: between the counts an off light stays off", function()
	eq(LineRush.next(false, R.Off + 1), false, "off")
end)
test("rush update reads the rail through the dep and chimes only on the rise", function()
	local rail: { unknown } = {}
	local deps: LineRush.Deps<string> = {
		rail = function(_: string)
			return rail
		end,
	}
	for i = 1, R.On do
		rail[i] = i
	end
	local on, rose = LineRush.update(false, "k", deps)
	eq(on, true, "on")
	eq(rose, true, "chime")
	on, rose = LineRush.update(on, "k", deps)
	eq(rose, false, "no second chime")
	for i = #rail, R.Off + 1, -1 do
		rail[i] = nil
	end
	on, rose = LineRush.update(on, "k", deps)
	eq(on, false, "off")
	eq(rose, false, "no chime on fall")
end)

test("holdOf and holdCap: held steps give their band, others nil", function()
	for step, band in LineConfig.Holds do
		eq(LineRules.holdOf(step), band, "holdOf " .. step)
		eq(LineRules.holdCap(step), band.capTo, "holdCap " .. step)
	end
	local PLAIN_TAP = "PlainTap" -- a step the config does not list: this test's own name
	for _, step in { Step.Flip, Step.Plate, PLAIN_TAP } do
		eq(LineRules.holdOf(step), nil, "holdOf " .. step)
		eq(LineRules.holdCap(step), nil, "holdCap " .. step)
	end
end)

test("every hold's capTo is past amberTo so PLAIN is reachable", function()
	for step, band in LineConfig.Holds do
		eq(band.capTo > band.amberTo, true, "capTo past amberTo " .. step)
	end
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
