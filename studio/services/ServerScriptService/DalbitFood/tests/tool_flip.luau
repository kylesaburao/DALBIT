--!strict
-- Offline tests for a carried item's Tool flips (ServerScriptService/DalbitFood/ToolFlip.luau, X15-01): the first flip
-- applies at once, a flip inside the gap waits out the rest of it, a burst ends in the Tool's real state with one look,
-- and a flip back to the applied state does nothing. A small stand-in of ToolWorld.watch's record replays bursts on a
-- fake clock. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/tool_flip.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local ToolFlip = require("../ToolFlip")

local STEP = ToolFlip.STEP
local GAP = 0.25 -- the tests' own gap

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- a stand-in of ToolWorld.watch's record on a fake clock: the Tool's real state (inHand), the state applied (told, at
-- toldAt), the one look due (dueAt) and every state applied, in order (applied)
type Rec = {
	inHand: boolean,
	told: boolean,
	toldAt: number?,
	dueAt: number?,
	applied: { boolean },
}

local function newRec(): Rec
	return { inHand = false, told = false, toldAt = nil, dueAt = nil, applied = {} }
end

local function sync(rec: Rec, now: number)
	local step, wait = ToolFlip.flip(rec.inHand, rec.told, rec.toldAt, now, GAP, rec.dueAt ~= nil)
	if step == STEP.Apply then
		rec.told, rec.toldAt = rec.inHand, now
		table.insert(rec.applied, rec.inHand)
	elseif step == STEP.Wait then
		rec.dueAt = now + wait
	end
end

-- the Tool flips to `on` at `now` (an Equipped or Unequipped), after any look due by then has run
local function flipAt(rec: Rec, on: boolean, now: number)
	local due = rec.dueAt
	if due ~= nil and due <= now then
		rec.dueAt = nil
		sync(rec, due)
	end
	rec.inHand = on
	sync(rec, now)
end

-- the look due, if any, runs
local function settle(rec: Rec)
	local due = rec.dueAt
	if due ~= nil then
		rec.dueAt = nil
		sync(rec, due)
	end
end

test("the first flip applies at once", function()
	local step, wait = ToolFlip.flip(true, false, nil, 10, GAP, false)
	eq(step, STEP.Apply)
	eq(wait, 0)
end)

test("a flip a gap or more after the last applied one applies at once", function()
	eq((ToolFlip.flip(false, true, 10, 10 + GAP, GAP, false)), STEP.Apply)
	eq((ToolFlip.flip(true, false, 10, 11, GAP, false)), STEP.Apply)
end)

test("a flip inside the gap waits out the rest of it", function()
	local step, wait = ToolFlip.flip(false, true, 10, 10.1, GAP, false)
	eq(step, STEP.Wait)
	eq(math.abs(wait - (GAP - 0.1)) < 1e-9, true, "the seconds left")
end)

test("a flip inside the gap with a look already due adds no second look", function()
	eq((ToolFlip.flip(false, true, 10, 10.1, GAP, true)), STEP.None)
end)

test("a flip to the state applied does nothing, inside the gap or not", function()
	eq((ToolFlip.flip(true, true, 10, 10.01, GAP, false)), STEP.None)
	eq((ToolFlip.flip(false, false, nil, 10, GAP, false)), STEP.None)
end)

test("a burst of flips applies at most once per gap and ends in the Tool's real state", function()
	local rec = newRec()
	local t = 0
	for i = 1, 40 do
		flipAt(rec, i % 2 == 1, t)
		t += 0.01
	end
	settle(rec)
	-- 40 flips over 0.4 s: the first applies, the rest wait; each look applies the state it finds
	eq(rec.told, rec.inHand, "ends in the real state")
	eq(rec.inHand, false, "the last flip was an unequip")
	eq(#rec.applied <= math.ceil(0.4 / GAP) + 1, true, "at most once per gap, plus the trailing look")
end)

test("a burst that ends equipped leaves the held copy out", function()
	local rec = newRec()
	flipAt(rec, true, 0)
	flipAt(rec, false, 0.05)
	flipAt(rec, true, 0.1)
	flipAt(rec, false, 0.15)
	flipAt(rec, true, 0.2)
	eq(#rec.applied, 1, "only the first applied inside the gap")
	settle(rec)
	eq(rec.told, true, "the look applies the Tool's state then")
	eq(#rec.applied, 1, "the look found the state applied already: nothing more")
end)

test("a flip that the server undoes inside the gap (a stowed or ungrippable equip) settles out of the hand", function()
	local rec = newRec()
	flipAt(rec, true, 0) -- applied: the equip, which put the Tool straight back (ToolHold's world.unequip)
	flipAt(rec, false, 0.001) -- its Unequipped, inside the gap: waits
	eq(rec.dueAt ~= nil, true, "a look is due")
	settle(rec)
	eq(rec.told, false, "out of the hand")
	eq(#rec.applied, 2)
end)

test("a flip after the gap, with no look due, applies at once", function()
	local rec = newRec()
	flipAt(rec, true, 0)
	flipAt(rec, false, 1)
	eq(rec.told, false)
	eq(rec.dueAt, nil)
	eq(#rec.applied, 2)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_flip: " .. #failed .. " failed")
end
