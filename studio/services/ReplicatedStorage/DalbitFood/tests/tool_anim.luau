--!strict
-- Offline tests for a tool use's gesture, pace and sounds (ReplicatedStorage/DalbitFood/ToolAnim.luau): a bite, a sip,
-- the burnt piece's grimace, the bottle's swig and the toast, LEFT-HANDED, one use per gesture and the bite, sip,
-- clink and tap sounds (brief 37 answers 5, 25, 28, 33, 54, 82).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/tool_anim.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Hand = require("../Hand")
local ToolAnim = require("../ToolAnim")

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

local I, U = Hand.ITEM, ToolAnim.USE
local ANIMS: ToolAnim.Anims = {
	Bite = "Eat",
	Sip = "Drink",
	Grimace = "BurnLaugh",
	Swig = "Swig",
	SwigLeft = "SwigL",
	Toast = "ToastRaise",
	ToastLeft = "ToastRaiseL",
}
local SOUNDS: ToolAnim.Sounds = { Bite = "Bite", Sip = "Sip", Clink = "GlassDown", Tap = "PlateDown" }
local GAPS: ToolAnim.Gaps = { bite = 1.2, sip = 1.1 }

test("a glass or cup sips, food bites, a burnt piece grimaces (answers 5, 28)", function()
	eq(ToolAnim.useFor(I.Glass, false), U.Sip)
	eq(ToolAnim.useFor(I.Cup, false), U.Sip)
	eq(ToolAnim.useFor(I.Rice, false), U.Bite)
	eq(ToolAnim.useFor(I.Piece, false), U.Bite)
	eq(ToolAnim.useFor(I.Piece, true), U.Grimace)
	eq(ToolAnim.useFor(I.Wrap, true), U.Bite, "only a piece burns")
	eq(ToolAnim.useFor(I.Bottle, false), U.Swig, "a soju or beer bottle swigs (answer 148)")
end)

test("each use's animation, the LEFT-HANDED one where it is uploaded (answers 5, 82)", function()
	eq(ToolAnim.animKey(U.Bite, false, ANIMS), ANIMS.Bite)
	eq(ToolAnim.animKey(U.Sip, true, ANIMS), ANIMS.Sip, "no left sip: the one sip")
	eq(ToolAnim.animKey(U.Grimace, false, ANIMS), ANIMS.Grimace)
	eq(ToolAnim.animKey(U.Swig, false, ANIMS), ANIMS.Swig)
	eq(ToolAnim.animKey(U.Swig, true, ANIMS), ANIMS.SwigLeft)
	eq(ToolAnim.animKey(U.Toast, true, ANIMS), ANIMS.ToastLeft)
	local noLeft = table.clone(ANIMS)
	noLeft.ToastLeft = nil
	eq(ToolAnim.animKey(U.Toast, true, noLeft), ANIMS.Toast, "no left toast: the right one")
end)

test("one use per gesture: a press waits out the gesture or the server's gap, the longer (answer 25)", function()
	eq(ToolAnim.gapFor(U.Bite, GAPS), GAPS.bite)
	eq(ToolAnim.gapFor(U.Grimace, GAPS), GAPS.bite)
	eq(ToolAnim.gapFor(U.Sip, GAPS), GAPS.sip)
	eq(ToolAnim.window(2, GAPS.bite), 2, "a long gesture")
	eq(ToolAnim.window(0, GAPS.bite), GAPS.bite, "a gesture not loaded")
end)

test(
	"bites and sips sound their own; put back clinks a glass and taps food; the toast is silent (answers 33, 54)",
	function()
		eq(ToolAnim.soundFor(U.Bite, SOUNDS), SOUNDS.Bite)
		eq(ToolAnim.soundFor(U.Grimace, SOUNDS), SOUNDS.Bite)
		eq(ToolAnim.soundFor(U.Sip, SOUNDS), SOUNDS.Sip)
		eq(ToolAnim.soundFor(U.Swig, SOUNDS), SOUNDS.Sip)
		eq(ToolAnim.soundFor(U.Toast, SOUNDS), nil)
		eq(ToolAnim.placeSound(I.Glass, SOUNDS), SOUNDS.Clink)
		eq(ToolAnim.placeSound(I.Cup, SOUNDS), SOUNDS.Clink)
		eq(ToolAnim.placeSound(I.Bottle, SOUNDS), SOUNDS.Clink, "a bottle clinks")
		eq(ToolAnim.placeSound(I.Side, SOUNDS), SOUNDS.Tap)
	end
)

test("the toast cue: a player raises with ToastRaise for the house toast, a visit's own gesture as sent", function()
	local house = 112
	eq(ToolAnim.raisesOwn(house, house), true, "the house toast's cue: the player's own raise")
	eq(ToolAnim.raisesOwn(nil, house), true, "a cue naming no gesture: the player's own raise")
	eq(ToolAnim.raisesOwn(999, house), false, "a visit's or the tower's own gesture plays as sent")
	eq(ToolAnim.animKey(U.Toast, false, ANIMS), "ToastRaise")
	eq(ToolAnim.animKey(U.Toast, true, ANIMS), "ToastRaiseL", "LEFT-HANDED")
end)

-- catches: a LEFT-HANDED player's blow playing the right arm, or a key Kit does not list erroring
test("a clip played by key takes its LEFT-HANDED key, else the key as given", function()
	local clips = { Blow = { Key = "BlowCool", Left = "BlowCoolL" }, Nod = { Key = "Nod", Left = "Nod" } }
	eq(ToolAnim.clipKey("BlowCool", false, clips), "BlowCool", "right-handed")
	eq(ToolAnim.clipKey("BlowCool", true, clips), "BlowCoolL", "LEFT-HANDED")
	eq(ToolAnim.clipKey("Nod", true, clips), "Nod", "a clip that is not an arm's")
	eq(ToolAnim.clipKey("Unlisted", true, clips), "Unlisted", "a key the clips don't name")
end)

test("the uses' names are frozen", function()
	eq(table.isfrozen(ToolAnim.USE), true)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_anim: " .. table.concat(failed, ", "))
end
