--!strict
-- Offline tests for the grill piece's colour memo (ReplicatedStorage/DalbitFood/ColourMemo.luau): a memo that skips
-- repaints must leave every part showing what a repaint on every frame would. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/colourmemo.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The grill values
-- are the tests' own (not Kit's), so the expectations don't move when Kit is tuned.
local ColourMemo = require("../ColourMemo")
local Grill = require("../Grill")

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local err = ""
	local ok = xpcall(fn, function(e: any)
		err = tostring(e)
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. err)
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local CFG: Grill.Config = {
	Classes = {
		Beef = { Kind = "meat", Fatty = true, BrowningAt = 5, DoneAt = 20, DoneWindow = 10 },
		Garlic = { Kind = "side", Fatty = false, BrowningAt = 4, DoneAt = 12, DoneWindow = 6 },
	},
	CharDelay = 8,
	BurntDeepen = 6,
	Capacity = { Large = 8 },
	SmokeDone = 0.3,
	SizzleRaw = 0.6,
	SizzleDone = 0.4,
	SizzleBurnt = 0.1,
	NpcReact = { 1, 2 },
	NpcDistractChance = 0,
	NpcLateReact = { 1, 2 },
	HelpAfter = 10,
	Strip = { Pieces = 4, BiteMax = 1, MinPiece = 0.2, NpcCutAt = 0.5 },
	Flare = { Every = { 10, 20 }, Lasts = 3, Radius = 2, Rate = 2 },
	Dirt = { PerBurnt = 1, SwapAt = 5, RetryAfter = 5 },
}

-- a part's paint: what a side's parts show for a stage and fraction (any pure function of the two stands in for the tone)
local function paintOf(stage: string, fraction: number?): string
	return stage .. "@" .. tostring(fraction)
end

-- the face up (FoodSide 2) shows the look's top, the face down (1) its edge, as FoodClient asks the memo
local function sides(piece: Grill.Piece, now: number): { [number]: { stage: string, fraction: number } }
	local look = Grill.look(piece, now, CFG)
	return {
		[1] = { stage = look.edge, fraction = look.edgeFraction },
		[2] = { stage = look.top, fraction = look.topFraction },
	}
end

-- one step of the client: ask the memo per side and paint only what it says changed
local function frame(memo: ColourMemo.Memo, shown: { [number]: string }, piece: Grill.Piece, now: number): number
	ColourMemo.begin(memo, 1, "meat", "list")
	local writes = 0
	for side, s in sides(piece, now) do
		if ColourMemo.changed(memo, side, s.stage, s.fraction) then
			shown[side] = paintOf(s.stage, s.fraction)
			writes += 1
		end
	end
	return writes
end

-- what every side would show if repainted this frame
local function expected(piece: Grill.Piece, now: number): { [number]: string }
	local out = {}
	for side, s in sides(piece, now) do
		out[side] = paintOf(s.stage, s.fraction)
	end
	return out
end

local function sameShown(shown: { [number]: string }, piece: Grill.Piece, now: number, what: string)
	local want = expected(piece, now)
	for side = 1, 2 do
		eq(shown[side], want[side], string.format("%s: side %d at %.2f", what, side, now))
	end
end

local function placed(cls: string): Grill.Piece
	local grill = Grill.new("Large", CFG)
	local piece = Grill.place(grill, "Short", cls, 0)
	assert(piece ~= nil, "the test grill takes a piece")
	return piece
end

test("skipped repaints match a repaint every frame, through a re-place, boost and take", function()
	local grill = Grill.new("Large", CFG)
	local piece = Grill.place(grill, "Short", "Beef", 0)
	assert(piece ~= nil, "the test grill takes a piece")
	local memo, shown = ColourMemo.new(), {}
	local moved, boosted, taken = false, false, false
	local frames, writes = 0, 0
	for step = 0, 3000 do
		local now = step * 0.02
		if not moved and now >= 12 then
			moved = true
			piece = Grill.adopt(grill, Grill.take(grill, piece.id, now) :: Grill.Piece, now) :: Grill.Piece
			ColourMemo.reset(memo) -- the slab's attributes changed
		elseif not boosted and now >= 30 then
			boosted = true
			piece.boost = { from = now, untilAt = now + 5, rate = 3 }
			ColourMemo.reset(memo)
		elseif not taken and now >= 50 then
			taken = true
			piece = Grill.take(grill, piece.id, now) :: Grill.Piece
			ColourMemo.reset(memo)
		end
		writes += frame(memo, shown, piece, now)
		frames += 1
		sameShown(shown, piece, now, "step " .. step)
	end
	assert(writes < frames * 2, "the memo skipped some writes")
end)

test("a done piece inside its window, and a frozen piece, write nothing after the first paint", function()
	local grill = Grill.new("Large", CFG)
	local piece = Grill.place(grill, "Short", "Beef", 0)
	assert(piece ~= nil, "the test grill takes a piece")
	local memo, shown = ColourMemo.new(), {}
	frame(memo, shown, piece, 21) -- done: the window is 10 s with no fraction
	eq(frame(memo, shown, piece, 22), 0, "the window")
	eq(frame(memo, shown, piece, 26), 0, "later in the window")
	local frozen = Grill.take(grill, piece.id, 40) :: Grill.Piece
	ColourMemo.reset(memo)
	frame(memo, shown, frozen, 40)
	eq(frame(memo, shown, frozen, 60), 0, "a taken piece")
	sameShown(shown, frozen, 60, "frozen")
end)

-- catches the faces disagreeing on a piece that cooks through as one
test("both faces of a cooking piece move together", function()
	local piece = placed("Beef")
	local memo, shown = ColourMemo.new(), {}
	eq(frame(memo, shown, piece, 1), 2, "first frame paints both faces")
	eq(frame(memo, shown, piece, 2), 2, "both moved")
	eq(shown[1], shown[2], "the faces show alike")
end)

test("a grill side shows its stage on both faces", function()
	local piece = placed("Garlic")
	local memo, shown = ColourMemo.new(), {}
	for step = 0, 800 do
		frame(memo, shown, piece, step * 0.05)
		sameShown(shown, piece, step * 0.05, "garlic")
	end
end)

test("a new identity or a new epoch forgets every side", function()
	local memo = ColourMemo.new()
	ColourMemo.begin(memo, 1, "meatA", "listA")
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), true, "first")
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), false, "same")
	ColourMemo.begin(memo, 1, "meatA", "listA")
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), false, "same identities, same epoch")
	ColourMemo.begin(memo, 1, "meatB", "listA")
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), true, "a new meat model")
	ColourMemo.begin(memo, 1, "meatB", "listB")
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), true, "a new parts list")
	ColourMemo.begin(memo, 2, "meatB", "listB")
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), true, "a reloaded ramp")
	ColourMemo.begin(memo, 2, "meatB")
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), true, "fewer identities")
	ColourMemo.begin(memo, 2, "meatB", nil)
	eq(ColourMemo.changed(memo, 1, "raw", 0.5), true, "an identity that went")
end)

test("reset forgets what was painted; a stage change alone repaints", function()
	local memo = ColourMemo.new()
	ColourMemo.begin(memo, 1)
	eq(ColourMemo.changed(memo, 2, "done", 0), true)
	eq(ColourMemo.changed(memo, 2, "done", 0), false)
	eq(ColourMemo.changed(memo, 2, "burnt", 0), true, "same fraction, a new stage")
	ColourMemo.reset(memo)
	ColourMemo.begin(memo, 1)
	eq(ColourMemo.changed(memo, 2, "burnt", 0), true, "after reset")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
