--!strict
-- Offline tests for the hand client's pure helpers (phase 6b3-A: HandAim, HandTarget, HandGlow, HandInterp, HandTap,
-- HandIntent, HandArm) and the cleanup helper Scope. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hand.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tuning below is
-- the tests' own (Kit.Food.Hand's shape, not its numbers), so a Kit change never breaks a rule's test.
local Hand = require("../Hand")
local Spots = require("../Spots")
local HandAim = require("../HandAim")
local HandTarget = require("../HandTarget")
local HandGlow = require("../HandGlow")
local HandInterp = require("../HandInterp")
local HandTap = require("../HandTap")
local HandIntent = require("../HandIntent")
local ToolNames = require("../ToolNames")
local HandArm = require("../HandArm")
local Scope = require("../Scope")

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
local function near(actual: number, expected: number, tol: number, what: string)
	if math.abs(actual - expected) > tol then
		error(
			string.format(
				"%s: expected %s (within %s), got %s",
				what,
				tostring(expected),
				tostring(tol),
				tostring(actual)
			),
			2
		)
	end
end
local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local T = {
	EaseTime = 0.1,
	EaseLeft = 0.05,
	HoverLift = 0.25,
	MaxLift = 3,
	DipDepth = 0.2,
	DipTime = 0.2,
	LeanStart = 2,
	LeanFull = 4,
	MouthRadius = 1,
	MouthBand = 0.5,
	GlowDim = 0.35,
	GlowBright = 1,
	GlowFade = 0.15,
	TapHead = 1,
	TapBody = 1.3,
}
local RECT: HandAim.Rect = { cx = 0, cz = 0, hx = 3, hz = 2 }
local FRAME = 1 / 60
local K, I, A = Spots.KIND, Hand.ITEM, Hand.ACT

local function input(x: number, z: number): HandAim.Input
	return { hit = true, x = x, z = z, overUi = false, under = 0, sx = 0, sz = 0 }
end

-- ---------------------------------------------------------------- HandAim
test("aim: the ray meets the table top ahead only", function()
	local hit, x, z = HandAim.planeHit(0, 10, 0, 0.6, -0.8, 0)
	truthy(hit, "a downward ray hits")
	near(x, 7.5, 1e-9, "x")
	near(z, 0, 1e-9, "z")
	truthy(not (HandAim.planeHit(0, 10, 0, 0, 1, 0)), "an upward ray misses")
	truthy(not (HandAim.planeHit(0, 10, 0, 1, 0, 0)), "a level ray misses")
end)

test("aim: the ease converges on the cursor in about EaseTime, frame-rate free", function()
	local s = HandAim.new()
	HandAim.step(s, input(0, 0), RECT, FRAME, T)
	eq(s.x, 0, "the first frame places the hand")
	local inp = input(2, 1)
	local t = 0
	while t < T.EaseTime - 1e-9 do
		HandAim.step(s, inp, RECT, FRAME, T)
		t += FRAME
	end
	near(s.x, 2 * (1 - T.EaseLeft), 0.02, "EaseLeft of the gap left at EaseTime")
	for _ = 1, 60 do
		HandAim.step(s, inp, RECT, FRAME, T)
	end
	near(s.x, 2, 1e-3, "converged x")
	near(s.z, 1, 1e-3, "converged z")
	-- one 0.1 s step lands where six frames do
	local a1 = HandAim.alpha(T.EaseTime, T)
	local left = 1
	for _ = 1, 6 do
		left *= 1 - HandAim.alpha(T.EaseTime / 6, T)
	end
	near(1 - a1, left, 1e-9, "frame-rate free")
	eq(HandAim.alpha(0, T), 0, "no time, no move")
end)

test("aim: off the table the hand waits at the edge", function()
	local s = HandAim.new()
	HandAim.step(s, input(10, 0.5), RECT, FRAME, T)
	eq(s.tx, 3, "clamped to the edge")
	eq(s.tz, 0.5, "along it")
	truthy(not s.onTable, "waiting off the table")
	local x, z, inside = HandAim.clamp(RECT, 1, -1)
	truthy(inside and x == 1 and z == -1, "inside is unchanged")
	HandAim.step(s, input(1, 1), RECT, FRAME, T)
	truthy(s.onTable, "back over the table")
	-- a ray that misses the plane leaves the target where it was
	local miss = input(0, 0)
	miss.hit = false
	HandAim.step(s, miss, RECT, FRAME, T)
	eq(s.tx, 1, "kept")
end)

test("aim: over UI the hand freezes where it was", function()
	local s = HandAim.new()
	HandAim.step(s, input(1, 1), RECT, FRAME, T)
	local x, y, z = s.x, s.y, s.z
	local ui = input(-2, -1)
	ui.overUi = true
	for _ = 1, 30 do
		HandAim.step(s, ui, RECT, FRAME, T)
	end
	truthy(s.frozen, "frozen")
	truthy(s.x == x and s.y == y and s.z == z, "not moved")
	eq(s.tx, 1, "target kept")
	HandAim.step(s, input(-2, -1), RECT, FRAME, T)
	truthy(not s.frozen, "thawed")
	truthy(s.x < x, "moving again")
end)

test("aim: hovers over what is under it, lifts at most MaxLift, dips to pick", function()
	near(HandAim.hoverY(0, 0, T), T.HoverLift, 1e-9, "over the bare top")
	near(HandAim.hoverY(1.2, 0, T), 1.2 + T.HoverLift, 1e-9, "over a bottle")
	near(HandAim.hoverY(9, 0, T), T.MaxLift + T.HoverLift, 1e-9, "never over a lamp")
	near(HandAim.hoverY(-1, 0, T), T.HoverLift, 1e-9, "never under the top")
	near(HandAim.dipOffset(T.DipTime / 2, T), T.DipDepth, 1e-9, "deepest halfway")
	eq(HandAim.dipOffset(0, T), 0, "done")
	local s = HandAim.new()
	HandAim.step(s, input(0, 0), RECT, FRAME, T)
	HandAim.dip(s, T)
	local low = math.huge
	for _ = 1, 30 do
		HandAim.step(s, input(0, 0), RECT, FRAME, T)
		low = math.min(low, s.ty)
	end
	truthy(low < T.HoverLift - T.DipDepth * 0.9, "the target dips")
	near(s.ty, T.HoverLift, 1e-9, "and comes back")
end)

test("aim: the lean grows with the reach", function()
	eq(HandAim.leanOf(1, T), 0, "a near reach")
	near(HandAim.leanOf(3, T), 0.5, 1e-9, "halfway")
	eq(HandAim.leanOf(9, T), 1, "full")
	local s = HandAim.new()
	HandAim.step(s, input(3, 0), RECT, FRAME, T)
	near(s.lean, 0.5, 1e-9, "from the shoulder")
end)

-- ---------------------------------------------------------------- HandTarget
local function pk(id: string, x: number, z: number, top: number, radius: number): HandTarget.Pickable
	return { key = "G1", id = id, x = x, z = z, top = top, radius = radius, ownPlate = false }
end

test("target: the topmost under the hand first", function()
	local plate, piece = pk("plate", 0, 0, 0.1, 1), pk("piece", 0.2, 0, 0.3, 0.3)
	eq(HandTarget.pick({ plate, piece }, 0.1, 0, 0.5), piece, "the piece on the plate")
	eq(HandTarget.pick({ piece, plate }, 0.1, 0, 0.5), piece, "in either order")
	eq(HandTarget.pick({ plate, piece }, -0.8, 0, 0.5), plate, "the plate's rim, clear of the piece")
end)

test("target: a near miss snaps to the nearest within the radius", function()
	local a, b = pk("a", 0, 0, 0.1, 0.2), pk("b", 1, 0, 0.1, 0.2)
	eq(HandTarget.pick({ a, b }, 0.6, 0, 0.5), b, "nearer b's edge")
	eq(HandTarget.pick({ a, b }, 0.3, 0, 0.5), a, "nearer a's edge")
	eq(HandTarget.pick({ a, b }, 5, 0, 0.5), nil, "nothing past the snap")
	local low, high = pk("low", 0, 0, 0.1, 0.2), pk("high", 1, 0, 0.5, 0.2)
	eq(HandTarget.pick({ low, high }, 0.5, 0, 0.5), high, "a tie goes to the topmost")
end)

test("target: the spot under the hand", function()
	local spots: { Spots.Spot } = {
		{ id = "p1", kind = K.Plate, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 2 },
		{ id = "g", kind = K.Grill, centre = { x = 3, z = 0 }, size = { x = 2, z = 2 }, capacity = 8 },
	}
	local s, landing = HandTarget.spotUnder(spots, { x = 0.3, z = 0 }, I.Piece, {}, 1)
	eq(s and s.id, "p1", "the plate")
	eq(landing and landing.x, 0, "a point spot lands at its centre")
	s, landing = HandTarget.spotUnder(spots, { x = 3.5, z = 0.4 }, I.Strip, {}, 1)
	eq(s and s.id, "g", "the grill takes a strip")
	eq(landing and landing.x, 3.5, "an area spot lands at the hand")
	s = HandTarget.spotUnder(spots, { x = 1.6, z = 1.8 }, I.Piece, {}, 0.5)
	eq(s, nil, "too far from any landing")
	s = HandTarget.spotUnder(spots, { x = 0, z = 0 }, I.Piece, { { spot = "p1" }, { spot = "p1" } }, 2.5)
	eq(s and s.id, "g", "a full plate is passed over")
end)

test("target: the mouth is your head, or the table's near edge", function()
	local head = { x = 0, y = 2, z = 4 }
	-- the diner sits beyond the +z edge (hz 2)
	truthy(HandTarget.mouth({ x = 0, y = 1.5, z = 3.5 }, head, RECT, 0, 3, T), "at the head")
	truthy(HandTarget.mouth({ x = 1, y = 0.25, z = 1.7 }, head, RECT, 0, 3, T), "at the near edge")
	truthy(not HandTarget.mouth({ x = 1, y = 0.25, z = 0 }, head, RECT, 0, 3, T), "mid-table")
	truthy(not HandTarget.mouth({ x = 1, y = 0.25, z = -1.8 }, head, RECT, 0, 3, T), "the far edge")
	local acrossX, sign = HandTarget.nearEdge(RECT, -5, 0.5)
	truthy(acrossX and sign == -1, "a diner at the -x end")
	truthy(HandTarget.atNearEdge(RECT, -5, 0.5, -2.8, 0, 0.5), "that end's edge counts")
end)

test("target: a cut's place along the strip", function()
	eq(HandTarget.along(0, 2), 0.5, "the middle")
	eq(HandTarget.along(-1, 2), 0, "one end")
	eq(HandTarget.along(5, 2), 1, "clamped")
	eq(HandTarget.along(1, 0), 0.5, "no length")
end)

-- ---------------------------------------------------------------- HandGlow
test("glow: empty-handed, only the pick target", function()
	local out: HandGlow.Levels = { stale = 1 }
	local spots: { Spots.Spot } =
		{ { id = "p1", kind = K.Plate, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 } }
	HandGlow.spots(out, nil, spots, nil, {}, T)
	eq(next(out), nil, "no spot glows, the old ones cleared")
	eq(HandGlow.pickLevel(nil, true, T), T.GlowBright, "the pick target bright")
	eq(HandGlow.pickLevel(nil, false, T), 0, "no target, no glow")
	eq(HandGlow.pickLevel(I.Piece, true, T), 0, "holding food: no pick glow")
	eq(HandGlow.pickLevel(I.Water, true, T), T.GlowBright, "holding the water bottle: the glass to pour into bright")
	eq(HandGlow.pickLevel(I.Water, false, T), 0, "a pourer with no glass under it: no glow")
end)

test("glow: a tabletop ring only for held food or drink without a visible preview", function()
	eq(HandGlow.ring(I.Strip, false), true, "hand-held food")
	eq(HandGlow.ring(I.Glass, false), true, "drink tool")
	eq(HandGlow.ring(I.Glass, true), false, "placement ghost replaces ring")
	eq(HandGlow.ring(nil, false), false, "empty hand")
	eq(HandGlow.ring(I.Card, false), false, "photocard")
end)

test("glow: holding, every valid spot dim and the hovered bright; full spots dark", function()
	local spots: { Spots.Spot } = {
		{ id = "p1", kind = K.Plate, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 },
		{ id = "p2", kind = K.Plate, centre = { x = 2, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 },
		{ id = "d1", kind = K.Drink, centre = { x = 4, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 },
		{ id = "p3", kind = K.Plate, centre = { x = 6, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 },
	}
	local out: HandGlow.Levels = {}
	HandGlow.spots(out, I.Piece, spots, spots[2], { { spot = "p3" } }, T)
	eq(out.p1, T.GlowDim, "a valid spot dim")
	eq(out.p2, T.GlowBright, "the hovered bright")
	eq(out.d1, nil, "a drink spot takes no piece")
	eq(out.p3, nil, "a full plate stops glowing")
	eq(HandGlow.mouthLevel(true, true, T), T.GlowBright, "the head at the mouth")
	eq(HandGlow.mouthLevel(false, true, T), 0, "nothing held, no mouth")
end)

test("glow: fades in over GlowFade, then holds with no pulse", function()
	local v, t = 0, 0
	while v < T.GlowBright do
		v = HandGlow.fade(v, T.GlowBright, FRAME, T)
		t += FRAME
		truthy(t < 1, "never arrives")
	end
	near(t, T.GlowFade, FRAME + 1e-9, "in about GlowFade")
	for _ = 1, 120 do
		eq(HandGlow.fade(v, T.GlowBright, FRAME, T), T.GlowBright, "holds")
	end
	near(
		HandGlow.fade(T.GlowBright, T.GlowDim, FRAME, T),
		T.GlowBright - T.GlowBright / T.GlowFade * FRAME,
		1e-9,
		"dims"
	)
	eq(HandGlow.fade(0.5, 0.35, 1, T), 0.35, "never past its level")
	eq(HandGlow.transparency(T.GlowBright), 0, "bright is opaque")
	eq(HandGlow.transparency(0), 1, "off is clear")
end)

-- ---------------------------------------------------------------- HandInterp
test("interp: the sender keeps to the rate and sends only when moved", function()
	local s = HandInterp.newSender()
	local rate, move = 10, 0.05
	truthy(HandInterp.shouldSend(s, 0, 0, 0, 0, 0, rate, move), "the first")
	truthy(not HandInterp.shouldSend(s, 0.05, 1, 0, 0, 0, rate, move), "within the period")
	truthy(HandInterp.shouldSend(s, 0.1, 1, 0, 0, 0, rate, move), "moved, after the period")
	truthy(not HandInterp.shouldSend(s, 0.5, 1.01, 0, 0, 0, rate, move), "still: nothing")
	truthy(HandInterp.shouldSend(s, 0.6, 1.01, 0, 0, 0.5, rate, move), "a lean change")
	local sent = 0
	for f = 1, 60 do
		if HandInterp.shouldSend(s, 1 + f * FRAME, f, 0, 0, 0, rate, move) then
			sent += 1
		end
	end
	truthy(sent >= 9 and sent <= 10, "about SendRate in a second of moving frames: " .. sent)
end)

test("interp: plays Delay behind, between samples, holding at the ends", function()
	local b = HandInterp.newBuffer(4)
	local ok = HandInterp.sample(b, 0, 0.15)
	truthy(not ok, "nothing yet")
	HandInterp.push(b, 1.0, 0, 0, 0, 0)
	HandInterp.push(b, 1.1, 1, 0, 0, 1)
	local _, x, _, _, lean = HandInterp.sample(b, 1.2, 0.15)
	near(x, 0.5, 1e-9, "halfway between")
	near(lean, 0.5, 1e-9, "the lean too")
	_, x = HandInterp.sample(b, 0.5, 0.15)
	eq(x, 0, "before the first: the oldest")
	_, x = HandInterp.sample(b, 9, 0.15)
	eq(x, 1, "past the last: the newest")
	for k = 2, 6 do
		HandInterp.push(b, 1 + k * 0.1, k, 0, 0, 0)
	end
	eq(b.n, 4, "the ring holds its capacity")
	_, x = HandInterp.sample(b, 1.55 + 0.15, 0.15)
	near(x, 5.5, 1e-9, "after wrapping")
	_, x = HandInterp.sample(b, 0, 0.15)
	eq(x, 3, "the oldest kept")
	HandInterp.clear(b)
	truthy(not (HandInterp.sample(b, 2, 0.15)), "cleared")
end)

-- ---------------------------------------------------------------- HandTap and HandIntent
test("tap: on yourself is the head or upper body", function()
	local head, torso = { x = 0, y = 5, z = 0 }, { x = 0, y = 3.5, z = 0 }
	local ray = { ox = 0, oy = 5, oz = 10, dx = 0, dy = 0, dz = -1 }
	truthy(HandTap.onSelf(ray, head, torso, T), "through the head")
	ray.oy = 3.2
	truthy(HandTap.onSelf(ray, head, torso, T), "through the chest")
	ray.oy = 1
	truthy(not HandTap.onSelf(ray, head, torso, T), "the legs don't count")
	ray.oy, ray.dz = 5, 1
	truthy(not HandTap.onSelf(ray, head, torso, T), "behind the camera")
	truthy(not HandTap.onSelf(ray, nil, nil, T), "no character")
end)

test("tap: the hand jumps to the tap", function()
	local s = HandAim.new()
	HandAim.step(s, input(-2, -1), RECT, FRAME, T)
	HandTap.land(s, 1, 1, 0.5, T)
	truthy(s.x == 1 and s.z == 1, "there at once")
	near(s.y, 0.5 + T.HoverLift, 1e-9, "at its hover")
	truthy(s.onTable, "over the table")
	HandAim.step(s, input(1, 1), RECT, FRAME, T)
	near(s.x, 1, 1e-9, "no ease back")
end)

local function hitOn(item: HandTarget.Pickable?, spot: Spots.Spot?): HandIntent.Hit
	local h = HandIntent.emptyHit()
	h.key, h.item, h.spot = "G1", item, spot
	return h
end

test("intent: the phone flow, tap an item, tap a spot, tap yourself", function()
	local beef = pk("beef", 0, 0, 0.1, 0.5)
	local plate: Spots.Spot =
		{ id = "p1", kind = K.Plate, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 6 }
	local i = HandIntent.press({ kind = nil }, hitOn(beef, nil))
	truthy(i.act == A.Pick and i.key == "G1" and i.id == "beef", "tap an item: pick")
	i = HandIntent.press({ kind = I.Piece }, hitOn(nil, plate))
	truthy(i.act == A.Place and i.id == "p1" and i.at == nil, "tap a spot: place, no landing for a point spot")
	local me = HandIntent.emptyHit()
	me.mouth = true
	eq(HandIntent.press({ kind = I.Piece }, me).act, A.Eat, "tap yourself: eat")
	eq(HandIntent.press({ kind = I.Water }, me).act, A.Eat, "a drink at the mouth: no swig act")
	local miss = HandIntent.press({ kind = I.Glass }, hitOn(nil, plate))
	truthy(miss.act == nil and miss.tick, "a glass on a plate: nothing, the tick")
	local nothing = HandIntent.press({ kind = nil }, hitOn(nil, nil))
	truthy(nothing.act == nil and not nothing.tick, "empty on nothing: silent")
end)

test(
	"intent: a held glass or bottle onto a full spot does nothing; food onto a full spot ticks (answer 138)",
	function()
		local drink: Spots.Spot =
			{ id = "d1", kind = K.Drink, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 }
		local full = hitOn(nil, drink)
		full.full = true
		local glass = HandIntent.press({ kind = I.Glass }, full)
		truthy(glass.act == nil and not glass.tick, "a glass onto a full drink spot: nothing, silent")
		local bottle = HandIntent.press({ kind = I.Water }, full)
		truthy(bottle.act == nil and not bottle.tick, "the water bottle onto a full drink spot: nothing, silent")
		local free = HandIntent.press({ kind = I.Glass }, hitOn(nil, drink))
		truthy(free.act == A.Place and free.id == "d1", "with room: the place")
		local plate: Spots.Spot =
			{ id = "p1", kind = K.Plate, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 }
		local fullPlate = hitOn(nil, plate)
		fullPlate.full = true
		local miss = HandIntent.press({ kind = I.Glass }, fullPlate)
		truthy(miss.act == nil and miss.tick, "a spot that never takes it still ticks")
		local piece = HandIntent.press({ kind = I.Piece }, fullPlate)
		truthy(
			piece.act == A.Place,
			"food onto a full plate: the Place as before, the server's Spot refusal ticks (138 is drinks)"
		)
		local grill: Spots.Spot =
			{ id = "g", kind = K.Grill, centre = { x = 0, z = 0 }, size = { x = 2, z = 2 }, capacity = 1 }
		local fullGrill = hitOn(nil, grill)
		fullGrill.full = true
		local strip = HandIntent.press({ kind = I.Strip }, fullGrill)
		truthy(strip.act == A.Place, "a strip onto a full grill: the Place as before, its refusal ticks")
	end
)

test("intent: grill, pour, feed, dip, cut, wrap and return", function()
	local grill: Spots.Spot =
		{ id = "g", kind = K.Grill, centre = { x = 0, z = 0 }, size = { x = 2, z = 2 }, capacity = 8 }
	local h = hitOn(nil, grill)
	h.at = { x = 0.4, z = -0.2 }
	local i = HandIntent.press({ kind = I.Strip }, h)
	truthy(i.act == A.Place and i.at ~= nil and i.at.x == 0.4, "an area spot takes the landing")
	local glass = pk("shot", 0, 0, 0.2, 0.2)
	local g = hitOn(glass, nil)
	g.glass = true
	i = HandIntent.press({ kind = I.Water }, g)
	truthy(i.act == A.PourBegin and i.id == "shot" and i.pour, "the water bottle on a glass: pour")
	eq(HandIntent.release(true).act, A.PourEnd, "the release ends it")
	eq(HandIntent.release(false).act, nil, "no pour, no end")
	local other = HandIntent.emptyHit()
	other.diner, other.dinerName, other.dinerGlass = {}, "Mina", true
	i = HandIntent.press({ kind = I.Water }, other)
	truthy(i.act == A.PourBegin and i.key == Hand.TARGET.Held and i.id == "Mina", "into a diner's held glass")
	i = HandIntent.press({ kind = I.Piece }, other)
	truthy(i.act == A.Feed and i.diner == other.diner, "food on a diner: feed")
	other.dinerGlass = false
	eq(HandIntent.press({ kind = I.Glass }, other).tick, true, "a glass on a diner: nothing")
	local dip: Spots.Spot =
		{ id = "dip1", kind = K.Dip, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 }
	i = HandIntent.press({ kind = I.Wrap }, hitOn(nil, dip))
	truthy(i.act == A.Dip and i.id == "dip1", "a wrap in the dip")
	eq(HandIntent.press({ kind = I.Rice }, hitOn(nil, dip)).tick, true, "rice can't dip")
	local strip = pk("Piece_1", 0, 0, 0.1, 1)
	strip.pieceId = "1"
	local c = hitOn(strip, nil)
	c.cut = 0.25
	local SEAT = ToolNames.GEAR
	i = HandIntent.press({ kind = nil, tool = SEAT.Scissors }, c)
	truthy(i.act == A.Cut and i.pieceId == "1" and i.cut == 0.25, "scissors on a strip: cut there")
	eq(HandIntent.press({ kind = nil, tool = SEAT.Chopsticks }, c).act, A.Pick, "chopsticks on a strip: load it")
	eq(HandIntent.press({ kind = nil }, c).act, A.Pick, "no tool on a strip: load it")
	eq(
		HandIntent.press({ kind = nil, tool = SEAT.Scissors }, hitOn(glass, nil)).act,
		A.Pick,
		"scissors on a glass: pick"
	)
	local leaf = pk("leaf", 0, 0, 0.05, 0.5)
	leaf.kind, leaf.ownPlate = I.Leaf, true
	eq(HandIntent.press({ kind = nil }, hitOn(leaf, nil)).act, A.Wrap, "own plate's leaf: wrap")
	eq(HandIntent.press({ kind = nil, tool = SEAT.Chopsticks }, hitOn(leaf, nil)).act, A.Wrap, "with the chopsticks")
	eq(HandIntent.press({ kind = nil, tool = SEAT.Scissors }, hitOn(leaf, nil)).act, A.Pick, "the scissors load it")
	leaf.ownPlate = false
	eq(HandIntent.press({ kind = nil }, hitOn(leaf, nil)).act, A.Pick, "the basket's: pick")
	eq(HandIntent.back({ kind = I.Piece }).act, A.Return, "right click returns")
	eq(HandIntent.back({ kind = nil, tool = SEAT.Scissors }).act, nil, "the seated scissors: nothing")
	eq(HandIntent.back({ kind = nil }).act, nil, "nothing to return")
	eq(HandIntent.toast().act, A.Toast, "the toast key")
end)

test("target: the cursor decides, never the arm", function()
	local plate, piece = pk("plate", 0, 0, 0.1, 1), pk("piece", 0.2, 0, 0.3, 0.3)
	local bottle, far = pk("bottle", -1.5, 1, 2, 0.3), pk("far", 2, -1.5, 0.1, 0.4)
	local list = { plate, piece, bottle, far }
	-- the arm eased to far's place while the cursor is over the piece on the plate
	local s = HandAim.new()
	HandAim.step(s, input(2, -1.5), RECT, FRAME, T)
	truthy(s.x == 2 and s.z == -1.5, "the arm sits over far")
	local hovered = HandTarget.under(list, nil, 0.1, 0, true)
	eq(hovered, piece, "the hovered item is the one under the cursor")
	local i = HandIntent.press({ kind = nil }, hitOn(hovered, nil))
	truthy(i.act == A.Pick and i.id == "piece", "and the click picks it")
	eq(HandTarget.under(list, bottle, 0.1, 0, true), bottle, "a ray hit on a tall bottle's side wins over the plate")
	eq(HandTarget.under(list, bottle, 4, 0, false), bottle, "even with the cursor's point off the table behind it")
end)

test("target: over empty table or off it, nothing (no snap)", function()
	local a = pk("a", 0, 0, 0.1, 0.2)
	eq(HandTarget.under({ a }, nil, 0.4, 0, true), nil, "a near miss is not on it")
	eq(HandTarget.under({ a }, nil, 1.5, 1, true), nil, "empty table")
	eq(HandTarget.under({ a }, nil, 0, 0, false), nil, "a point off the table counts for nothing")
	local none = HandTarget.under({ a }, nil, 1.5, 1, true)
	local i = HandIntent.press({ kind = nil }, hitOn(none, nil))
	eq(i.act, nil, "a click on nothing sends nothing")
	local held = HandIntent.press({ kind = I.Piece }, HandIntent.emptyHit())
	eq(held.act, nil, "holding something, a click on nothing sends nothing")
	eq(held.tick, false, "and plays no tick")
	local water = HandIntent.press({ kind = I.Water }, hitOn(nil, nil))
	truthy(water.act == nil and not water.tick, "the water bottle on nothing: silent too")
	local plate: Spots.Spot =
		{ id = "p1", kind = K.Plate, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 6 }
	eq(HandIntent.press({ kind = I.Glass }, hitOn(nil, plate)).tick, true, "a wrong spot still ticks")
end)

test("intent: no hand-held swig (brief 37 answer 148: a soju or beer bottle's swig is its tool's)", function()
	local water = { kind = I.Water }
	local nothing = HandIntent.press(water, hitOn(nil, nil))
	truthy(nothing.act == nil and not nothing.tick, "the water bottle on nothing: silent, no swig")
	local glass = pk("shot", 0, 0, 0.2, 0.2)
	local g = hitOn(glass, nil)
	g.glass = true
	eq(HandIntent.press(water, g).act, A.PourBegin, "the water bottle on a glass: pour")
	local other = HandIntent.emptyHit()
	other.diner, other.dinerName, other.dinerGlass = {}, "Mina", false
	local refused = HandIntent.press(water, other)
	truthy(refused.act == nil and refused.tick, "a diner with no glass: the tick")
	local plate = pk("plate", 0, 0, 0.1, 1)
	local onItem = HandIntent.press(water, hitOn(plate, nil))
	truthy(onItem.act == nil and not onItem.tick, "the water bottle on a plate: silent")
	local cup = HandIntent.press({ kind = I.Glass }, HandIntent.emptyHit())
	truthy(cup.act == nil and not cup.tick, "a glass on nothing: silent")
	local food = HandIntent.press({ kind = I.Piece }, HandIntent.emptyHit())
	truthy(food.act == nil and not food.tick, "food on nothing: silent")
end)

-- a table for heldUnder: a plate spot and a drink spot, a glass standing on the table, a plate entry
local function pourTable()
	local spots: { Spots.Spot } = {
		{ id = "p1", kind = K.Plate, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 6 },
		{ id = "d1", kind = K.Drink, centre = { x = 2, z = 0 }, size = { x = 1, z = 1 }, capacity = 2 },
		{ id = "b1", kind = K.Bottle, centre = { x = -2, z = 1 }, size = { x = 1, z = 1 }, capacity = 2 },
	}
	local glass, dish = pk("glass", 2, 0, 0.5, 0.2), pk("dish", 0, 0, 0.1, 0.5)
	glass.kind, dish.kind = I.Glass, I.Side
	return spots, glass, dish, { glass, dish }
end

local function hitFrom(item: HandTarget.Pickable?, spot: Spots.Spot?, at: Spots.Point?): HandIntent.Hit
	local h = hitOn(item, spot)
	h.at = at
	if item ~= nil then
		local kind = item.kind
		h.glass = kind ~= nil and HandTarget.GLASSES[kind] == true
	end
	return h
end

test("target: holding the water bottle, a table glass under the cursor pours, with the arm far away", function()
	local spots, glass, _, list = pourTable()
	local s = HandAim.new()
	HandAim.step(s, input(-2, -1.5), RECT, FRAME, T)
	truthy(s.x == -2 and s.z == -1.5, "the arm sits far from the glass")
	local item, spot, at = HandTarget.heldUnder(list, nil, 2.05, 0, true, spots, {}, I.Water, 1)
	truthy(item == glass and spot == nil and at == nil, "the glass beats the drink spot under it")
	local i = HandIntent.press({ kind = I.Water }, hitFrom(item, spot, at))
	truthy(i.act == A.PourBegin and i.key == "G1" and i.id == "glass" and i.pour, "a PourBegin on that glass")
	item = HandTarget.heldUnder(list, glass, 9, 9, false, spots, {}, I.Water, 1)
	eq(item, glass, "the ray on the glass, the point off the table: still the glass")
end)

test("target: holding the water bottle, only glasses count", function()
	local spots, glass, dish, list = pourTable()
	local item, spot = HandTarget.heldUnder(list, dish, 2, 0, true, spots, {}, I.Water, 1)
	eq(item, glass, "a ray on a dish falls through to the glass's footprint")
	item, spot = HandTarget.heldUnder(list, dish, 0, 0, true, spots, {}, I.Water, 1)
	truthy(item == nil and spot == nil, "over the dish: no item, and a plate spot doesn't take the water bottle")
	local over = hitFrom(item, spot, nil)
	local i0 = HandIntent.press({ kind = I.Water }, over)
	truthy(
		i0.act == nil and not i0.tick,
		"a pourer that misses its glass stays in hand, silent (no table-top fallback)"
	)
	item, spot = HandTarget.heldUnder(list, nil, -2, 1, true, spots, {}, I.Water, 1)
	truthy(item == nil and spot ~= nil and spot.id == "b1", "a spot with no glass: the spot")
	local i = HandIntent.press({ kind = I.Water }, hitFrom(item, spot, nil))
	truthy(i.act == A.Place and i.id == "b1", "and the click places the water bottle")
end)

test("target: holding a non-pourer over a glass, no pour", function()
	local spots, glass, _, list = pourTable()
	local item, spot = HandTarget.heldUnder(list, glass, 2, 0, true, spots, {}, I.Glass, 1)
	truthy(item == nil and spot ~= nil and spot.id == "d1", "a held glass sees the drink spot, not the glass")
	local i = HandIntent.press({ kind = I.Glass }, hitFrom(item, spot, nil))
	truthy(i.act == A.Place and i.id == "d1", "and places there")
	item, spot = HandTarget.heldUnder(list, glass, 2, 0, true, spots, {}, I.Piece, 1)
	truthy(item == nil and spot ~= nil and spot.id == "p1", "food over the glass: no glass, the nearest plate takes it")
	i = HandIntent.press({ kind = I.Piece }, hitFrom(item, spot, nil))
	truthy(i.act == A.Place and i.id == "p1", "no pour: a Place on the plate")
end)

test(
	"target: holding food, a click on the table top far from any plate lands on the nearest plate with room",
	function()
		local spots, _, _, list = pourTable()
		local far: Spots.Spot =
			{ id = "p2", kind = K.Plate, centre = { x = 6, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 }
		table.insert(spots, far)
		local item, spot, at = HandTarget.heldUnder(list, nil, 2.5, 3, true, spots, {}, I.Morsel, 1)
		truthy(item == nil and spot ~= nil and spot.id == "p1", "the nearer plate, beyond the spot radius")
		truthy(at ~= nil and at.x == 0 and at.z == 0, "landing at its centre")
		local i = HandIntent.press({ kind = I.Morsel }, hitFrom(item, spot, at))
		truthy(i.act == A.Place and i.key == "G1" and i.id == "p1", "the click places the morsel there")
		local standing: { Spots.Standing } = {}
		for _ = 1, spots[1].capacity do
			table.insert(standing, { spot = "p1" })
		end
		_, spot = HandTarget.heldUnder(list, nil, 2.5, 3, true, spots, standing, I.Wrap, 1)
		eq(spot and spot.id, "p2", "a full plate is passed over for one with room")
		_, spot = HandTarget.heldUnder(list, nil, 2.5, 3, true, spots, {}, I.Glass, 1)
		eq(spot and spot.id, "d1", "a glass falls back to the drink spot, never a plate")
		item, spot, at = HandTarget.heldUnder(list, nil, 2.5, 3, false, spots, {}, I.Morsel, 1)
		truthy(item == nil and spot == nil and at == nil, "off the table: nothing")
		i = HandIntent.press({ kind = I.Morsel }, hitFrom(item, spot, at))
		truthy(i.act == nil and not i.tick, "a click off the table while holding is silent")
	end
)

test("target: a glass under the cursor beats the near edge's mouth band", function()
	local spots, glass, _, list = pourTable()
	-- the root beyond the +x edge: the band is the strip along x = RECT.hx
	local x = RECT.hx - T.MouthBand / 2
	glass.x = x
	truthy(HandTarget.atNearEdge(RECT, 10, 0, x, 0, T.MouthBand), "the point is in the band")
	local item = HandTarget.heldUnder(list, nil, x, 0, true, spots, {}, I.Water, 1)
	eq(item, glass, "the glass is targeted there")
	local h = hitFrom(item, nil, nil)
	h.mouth = item == nil
	eq(HandIntent.press({ kind = I.Water }, h).act, A.PourBegin, "so the click pours, not a swig")
end)

-- a table for a held raw strip: a Small grill (one strip fills it; the grill's room is its slots, one Standing per slot,
-- HandScene.readStanding) and a plate spot
local STRIP_SLOTS = 4
local function stripTable(): ({ Spots.Spot }, { Spots.Standing })
	local spots: { Spots.Spot } = {
		{ id = "g1", kind = K.Grill, centre = { x = 0, z = 0 }, size = { x = 2, z = 2 }, capacity = STRIP_SLOTS },
		{ id = "p1", kind = K.Plate, centre = { x = 3, z = 0 }, size = { x = 0.5, z = 0.5 }, capacity = 6 },
	}
	local full: { Spots.Standing } = {}
	for _ = 1, STRIP_SLOTS do
		table.insert(full, { spot = "g1" })
	end
	return spots, full
end

test("target: a held strip over a full grill gives the grill spot, no landing; the press is a Place", function()
	local spots, full = stripTable()
	local held = { kind = I.Strip }
	local item, spot, at = HandTarget.heldUnder({}, nil, 0.3, 0.2, true, spots, full, I.Strip, 1)
	truthy(item == nil and spot ~= nil and spot.id == "g1", "the full grill under the point")
	eq(at, nil, "no landing, so no ghost")
	eq(Spots.room(spots[1], full), 0, "the client's hit.full")
	local h = hitFrom(item, spot, at)
	h.full = true
	local i = HandIntent.press(held, h)
	truthy(i.act == A.Place and i.key == "G1" and i.id == "g1", "the Place is sent, so the server's Spot refusal ticks")
	item, spot, at = HandTarget.heldUnder({}, nil, 3, 0, true, spots, full, I.Strip, 1)
	truthy(item == nil and spot == nil and at == nil, "over the plate: nothing takes a strip there")
	i = HandIntent.press(held, hitFrom(item, spot, at))
	truthy(i.act == nil and not i.tick, "silent, as before")
	_, spot, at = HandTarget.heldUnder({}, nil, 0.3, 0.2, false, spots, full, I.Strip, 1)
	truthy(spot == nil and at == nil, "off the table: nothing")
end)

test(
	"target: a held strip over a grill with room places with a landing; a drink over a full spot stays silent",
	function()
		local spots, full = stripTable()
		local _, spot, at = HandTarget.heldUnder({}, nil, 0.3, 0.2, true, spots, {}, I.Strip, 1)
		truthy(spot ~= nil and spot.id == "g1" and at ~= nil and at.x == 0.3 and at.z == 0.2, "an empty grill")
		_, spot, at = HandTarget.heldUnder({}, nil, 0.3, 0.2, true, spots, { full[1] }, I.Strip, 1)
		truthy(
			spot ~= nil and spot.id == "g1" and at ~= nil,
			"one quarter on: room 3 (the server judges a whole strip)"
		)
		local drinks: { Spots.Spot } =
			{ { id = "d1", kind = K.Drink, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = 1 } }
		local item
		item, spot, at = HandTarget.heldUnder({}, nil, 0, 0, true, drinks, { { spot = "d1" } }, I.Glass, 1)
		truthy(spot ~= nil and spot.id == "d1" and at == nil, "the full drink spot under it")
		local h = hitFrom(item, spot, at)
		h.full = true
		local i = HandIntent.press({ kind = I.Glass }, h)
		truthy(i.act == nil and not i.tick, "a drink onto a full spot: nothing (answer 138)")
	end
)

-- ---------------------------------------------------------------- HandArm and Scope
-- ---------------------------------------------------------------- the table's area, per serving path
-- HandScene's area (HandAim.area): the table's own extent where it has one, else its spots' union, else the arm's reach
-- round the frame's origin (the seat, at a table with neither). Each serving path's item must fall in it, so the cursor
-- on the item's footprint targets it even where its ray misses (HandTarget.under's footprint rule needs `inside`).
local MARGIN, REACH = 0.25, 6

local function onTable(rect: HandAim.Rect, item: HandTarget.Pickable): HandTarget.Pickable?
	local _, _, inside = HandAim.clamp(rect, item.x, item.z)
	return HandTarget.under({ item }, nil, item.x, item.z, inside)
end

test("area: a laid grill table: its own extent, EdgeMargin wider, its spots inside", function()
	local plate: Spots.Spot =
		{ id = "Plate_1", kind = K.Plate, centre = { x = 1, z = 1 }, size = { x = 1, z = 1 }, capacity = 6 }
	local rect = HandAim.area({ x = 6, z = 4 }, { plate }, MARGIN, REACH)
	eq(rect.cx, 0, "centred on the extent")
	eq(rect.hx, 3 + MARGIN, "half its width")
	eq(rect.hz, 2 + MARGIN, "half its depth")
	truthy(onTable(rect, pk("dessert", 1, 1, 0.2, 0.4)) ~= nil, "a dessert on the table is the target")
end)

test("area: a spotted table with no extent: its spots' union, EdgeMargin wider", function()
	local a: Spots.Spot =
		{ id = "a", kind = K.Plate, centre = { x = -1, z = 0 }, size = { x = 1, z = 2 }, capacity = 6 }
	local b: Spots.Spot =
		{ id = "b", kind = K.Drink, centre = { x = 2, z = 0.5 }, size = { x = 1, z = 1 }, capacity = 1 }
	local rect = HandAim.area(nil, { a, b }, MARGIN, REACH)
	near(rect.cx, 0.5, 1e-9, "centre x")
	near(rect.hx, 2 + MARGIN, 1e-9, "half width")
	near(rect.hz, 1 + MARGIN, 1e-9, "half depth")
end)

test("area: an Open table (its extent, no spots): a drink on its top is the target", function()
	local rect = HandAim.area({ x = 4, z = 3 }, {}, MARGIN, REACH)
	eq(rect.hx, 2 + MARGIN, "the top's half width")
	truthy(onTable(rect, pk("glass", -1.5, 1, 0.5, 0.2)) ~= nil, "the glass")
end)

test(
	"area: a tablet place with no extent and no spots (a bar stool, ECLIPSE, the cart): the reach round the seat",
	function()
		local rect = HandAim.area(nil, {}, MARGIN, REACH)
		eq(rect.cx, 0, "round the seat")
		eq(rect.cz, 0, "round the seat")
		eq(rect.hx, REACH, "the arm's reach across")
		eq(rect.hz, REACH, "the arm's reach along")
		-- what SeatServe and DalbitBars lay: the top in front, the tablet's top, the floor beside the seat
		truthy(onTable(rect, pk("bingsu", 0, -2, 0.3, 0.5)) ~= nil, "a dessert on the top in front")
		truthy(onTable(rect, pk("cocktail", 1.5, -2.5, 0.6, 0.2)) ~= nil, "a drink on the counter")
		truthy(onTable(rect, pk("bottle", 2, 0.5, 1, 0.2)) ~= nil, "a bottle on the floor beside the seat")
	end
)

-- HandScene's top (HandAim.Top): the area a tool's click counts as the table and the top's glow covers; at a tablet
-- place the top found in front of the seat (its extent, clipped to the reach round the seat; a round top's radius too)
test("onTop: a round top: inside its radius, not its square's corners; no top: never", function()
	local top: HandAim.Top = { rect = { cx = 0, cz = -3, hx = 3, hz = 3 }, round = { cx = 0, cz = -3, r = 3 } }
	eq(HandAim.onTop(top, 0, -3), true, "the centre")
	eq(HandAim.onTop(top, 2, -1), true, "within the radius")
	eq(HandAim.onTop(top, 2.8, -0.2), false, "the square's corner, off the round top")
	eq(HandAim.onTop(top, 0, 1), false, "beyond the edge")
	eq(HandAim.onTop(nil, 0, -3), false, "no top found: every click eats")
	local square: HandAim.Top = { rect = { cx = 0, cz = 0, hx = 2, hz = 1 } }
	eq(HandAim.onTop(square, 1.9, 0.9), true, "a square top's corner")
	eq(HandAim.onTop(square, 2.1, 0), false, "past its side")
end)

test("clip: a long counter's top is only its part within the reach round the seat", function()
	local counter: HandAim.Rect = { cx = 10, cz = -2, hx = 20, hz = 1 }
	local reach: HandAim.Rect = { cx = 0, cz = 0, hx = REACH, hz = REACH }
	local c = HandAim.clip(counter, reach)
	assert(c ~= nil, "a clipped top")
	eq(c.cx, 0, "the reach's span along the counter")
	eq(c.hx, REACH)
	eq(c.cz, -2, "the counter's own depth")
	eq(c.hz, 1)
	eq(HandAim.clip({ cx = 20, cz = 0, hx = 1, hz = 1 }, reach), nil, "a top wholly beyond the reach")
end)

test("area: a seat group with no tablet (a lounger, the hall lounge): a dish on the low table is the target", function()
	local rect = HandAim.area(nil, {}, MARGIN, REACH)
	truthy(onTable(rect, pk("hotteok", -1, -3, 0.2, 0.5)) ~= nil, "the dish")
	local glass = pk("glass", 0.5, -2, 0.6, 0.2)
	eq(HandTarget.under({ glass }, glass, 9, 9, false), glass, "the ray's hit is the target wherever the point is")
end)

test("arm: LEFT-HANDED swaps the chain", function()
	local arms = {
		Right = { Upper = "RU", Lower = "RL", Hand = "RH" },
		Left = { Upper = "LU", Lower = "LL", Hand = "LH" },
	}
	eq(HandArm.chain(arms, nil).Hand, "RH", "unset: the right")
	eq(HandArm.chain(arms, false).Upper, "RU", "off: the right")
	eq(HandArm.chain(arms, true).Hand, "LH", "on: the left")
	local released = {}
	local arm = HandArm.observe(arms, function(chain: HandArm.Chain): string?
		return chain.Hand
	end, function(hand: string)
		table.insert(released, hand)
	end)
	arm.update(false)
	eq(arm.rig, "RH", "observer rig")
	arm.update(true)
	eq(released[1], "RH", "old arm released")
	eq(arm.rig, "LH", "left arm without losing the hand")
	eq(arm.side, -1, "carry left")
	arm.stop()
	eq(released[2], "LH", "new rig cleaned")
	near(HandArm.leanAngle(0.5, 20), math.rad(10), 1e-9, "half the lean")
	near(HandArm.leanAngle(3, 20), math.rad(20), 1e-9, "clamped")
	eq(HandArm.pauseWeight(10, nil, 0.2), 1, "no pause: the IK on")
	eq(HandArm.pauseWeight(10, 11, 0.2), 0, "paused: the animation has the arm")
	near(HandArm.pauseWeight(11.1, 11, 0.2), 0.5, 1e-9, "easing back in")
	eq(HandArm.pauseWeight(12, 11, 0.2), 1, "back")
end)

test("scope: everything released once, newest first", function()
	local order = {}
	local s = Scope.new()
	local conn = s:add({
		Disconnect = function(_self)
			table.insert(order, "conn")
		end,
	})
	s:add({
		Destroy = function(_self)
			table.insert(order, "inst")
		end,
	})
	s:add(function()
		table.insert(order, "fn")
	end)
	truthy(conn ~= nil, "add hands the item back")
	eq(s:size(), 3, "three held")
	s:clean()
	eq(table.concat(order, ","), "fn,inst,conn", "newest first")
	s:clean()
	eq(#order, 3, "only once")
	eq(s:size(), 0, "empty after")
end)

test("splash: the water bottle on the grill douses and on the stew pot thins it, at your own table only", function()
	local spots, _ = stripTable()
	local pot = pk("pot", 3, 0, 0.2, 0.4)
	pot.food = Hand.FOOD.Stew
	local piece = pk("slab", 0, 0, 0.1, 0.3)
	piece.pieceId = "7"
	eq(HandTarget.splashAt("G1", nil, spots, 0.3, 0.2, true), A.Douse, "the point inside the grill's area")
	eq(HandTarget.splashAt("G1", nil, spots, 3, 0, true), nil, "the table top off the grill")
	eq(HandTarget.splashAt("G1", nil, spots, 0.3, 0.2, false), nil, "off the table")
	eq(HandTarget.splashAt("G1", piece, spots, 9, 9, false), A.Douse, "a grill piece the ray hits")
	eq(HandTarget.splashAt("G1", pot, spots, 9, 9, false), A.StewWater, "the stew pot the ray hits")
	eq(HandTarget.splashAt("G2", pot, spots, 9, 9, false), nil, "another table's pot")
	eq(HandTarget.splashAt(nil, pot, spots, 0.3, 0.2, true), nil, "on foot: no table of your own")
	local held = { kind = I.Water }
	local hit = hitOn(nil, nil)
	hit.splash = A.StewWater
	local i = HandIntent.press(held, hit)
	truthy(i.act == A.StewWater and i.key == "G1" and not i.pour, "the pot: StewWater at the table's key, no pour")
	hit.splash = A.Douse
	i = HandIntent.press(held, hit)
	truthy(i.act == A.Douse and i.key == "G1" and not i.pour, "the grill: Douse")
	local glass = hitOn(pk("shot", 0, 0, 0.2, 0.2), nil)
	glass.glass, glass.splash = true, A.Douse
	eq(HandIntent.press(held, glass).act, A.PourBegin, "a glass under the cursor is still a pour")
	hit.splash = nil
	eq(HandIntent.press(held, hit).act, nil, "over nothing: nothing")
	hit.splash = A.Douse
	eq(HandIntent.press({ kind = I.Piece }, hit).act, nil, "only a pourer splashes")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hand tests failed: " .. table.concat(failed, ", "))
end
