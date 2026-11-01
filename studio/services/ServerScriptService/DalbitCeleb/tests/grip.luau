--!strict
-- Offline tests for the photocard in the hand (CelebGrip, brief 23 item 14) with the real Kit.Celeb: on block, slim
-- and mid-sized R15 arms and on R6's arm, at rest (the arm hanging) and in the card hold (Kit.Celeb.Card.hold: the hand
-- turned as HoldFoodChest's rest key turns it), the card's front faces ahead of the holder and turns up a little, the
-- card stands upright, every point of it stays at least Kit.Celeb.Card.grip.gap outside the hand and the forearm (and
-- no corner of theirs is inside it), and it is held at the fingers, not pushed off them. The checks work in the
-- character's frame (x right, y up, z back: the character faces -z) from the hand's centre, with their own turn and
-- box maths, not CelebGrip's. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads
-- it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitCeleb/tests/grip.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local CelebGrip = require("../CelebGrip")

local C = Kit.Celeb
local K = C.Card

type Vec = { number }
type Mat = { Vec } -- rows

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function dot(a: Vec, b: Vec): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function plus(a: Vec, b: Vec, s: number): Vec
	return { a[1] + b[1] * s, a[2] + b[2] * s, a[3] + b[3] * s }
end
local function apply(m: Mat, v: Vec): Vec
	return { dot(m[1], v), dot(m[2], v), dot(m[3], v) }
end
local function column(m: Mat, j: number): Vec
	return { m[1][j], m[2][j], m[3][j] }
end
local function times(a: Mat, b: Mat): Mat
	local out = {}
	for i = 1, 3 do
		out[i] = { dot(a[i], column(b, 1)), dot(a[i], column(b, 2)), dot(a[i], column(b, 3)) }
	end
	return out
end
-- CFrame.Angles(x, y, z) in degrees: Rx * Ry * Rz
local function angles(d: Vec): Mat
	local x, y, z = math.rad(d[1]), math.rad(d[2]), math.rad(d[3])
	local rx = { { 1, 0, 0 }, { 0, math.cos(x), -math.sin(x) }, { 0, math.sin(x), math.cos(x) } }
	local ry = { { math.cos(y), 0, math.sin(y) }, { 0, 1, 0 }, { -math.sin(y), 0, math.cos(y) } }
	local rz = { { math.cos(z), -math.sin(z), 0 }, { math.sin(z), math.cos(z), 0 }, { 0, 0, 1 } }
	return times(times(rx, ry), rz)
end
local IDENTITY: Mat = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }

-- a box: its centre, its turn (columns its axes) and its half sizes
type Box = { centre: Vec, turn: Mat, half: Vec }

-- p's distance outside the box (0 inside or on it)
local function outside(box: Box, p: Vec): number
	local d = plus(p, box.centre, -1)
	local sum = 0
	for i = 1, 3 do
		local along = math.abs(dot(d, column(box.turn, i))) - box.half[i]
		if along > 0 then
			sum += along * along
		end
	end
	return math.sqrt(sum)
end

-- points over the box: its corners, its edges' and faces' points, steps a side
local function points(box: Box, steps: number): { Vec }
	local out = {}
	for i = 0, steps do
		for j = 0, steps do
			for k = 0, steps do
				local s = { 2 * i / steps - 1, 2 * j / steps - 1, 2 * k / steps - 1 }
				local onFace = math.abs(s[1]) == 1 or math.abs(s[2]) == 1 or math.abs(s[3]) == 1
				if onFace then
					local p = box.centre
					for a = 1, 3 do
						p = plus(p, column(box.turn, a), s[a] * box.half[a])
					end
					table.insert(out, p)
				end
			end
		end
	end
	return out
end

-- the arms the card must clear, part sizes in studs (x across, y along the arm, z front to back): Roblox's block R15
-- arm, a slim one and one between, and R6's one-piece arm (no forearm; the grip attachment at its foot)
type Body = { name: string, hand: Vec, forearm: Vec?, pinch: Vec? }
local BODIES: { Body } = {
	{ name = "block R15", hand = { 1, 0.3, 1 }, forearm = { 1, 1.05, 1 } },
	{ name = "slim R15", hand = { 0.3, 0.3, 0.3 }, forearm = { 0.3, 1, 0.3 } },
	{ name = "mid R15", hand = { 0.5, 0.4, 0.5 }, forearm = { 0.5, 1.1, 0.5 } },
	{ name = "R6", hand = { 1, 2, 1 }, pinch = { 0, -1, 0 } },
}
local SAMPLES = 8 -- points a side over the card's and the arm's boxes

-- the card and the arm's boxes in the character's frame from the hand's centre, for a body at rest or in the hold
local function place(body: Body, posed: boolean): (Box, { Box }, Vec)
	local f = CelebGrip.frame(C, { hand = body.hand, forearm = body.forearm, pinch = body.pinch, posed = posed })
	local hand = if posed then angles(K.hold.hand) else IDENTITY
	local inHand = { { f.right[1], f.up[1], f.back[1] }, { f.right[2], f.up[2], f.back[2] } }
	table.insert(inHand, { f.right[3], f.up[3], f.back[3] })
	local cardTurn = times(hand, inHand)
	local card = { centre = apply(hand, f.pos), turn = cardTurn, half = { K.size[1] / 2, K.size[2] / 2, K.thick / 2 } }
	local arm: { Box } = { { centre = { 0, 0, 0 }, turn = hand, half = plus({ 0, 0, 0 }, body.hand, 0.5) } }
	local forearm = body.forearm
	if forearm ~= nil then
		-- the forearm from the wrist (the hand's top) up, turned back from the hand by the hold's wrist bend
		local turn = if posed then times(hand, angles({ -K.hold.wrist, 0, 0 })) else IDENTITY
		local wrist = apply(hand, { 0, body.hand[2] / 2, 0 })
		local centre = plus(wrist, column(turn, 2), forearm[2] / 2)
		table.insert(arm, { centre = centre, turn = turn, half = plus({ 0, 0, 0 }, forearm, 0.5) })
	end
	local pinch = apply(hand, body.pinch or { 0, -body.hand[2] / 2, 0 })
	return card, arm, pinch
end

local function each(fn: (body: Body, posed: boolean, label: string) -> ())
	for _, body in BODIES do
		for _, posed in { false, true } do
			if posed and body.forearm == nil then
				continue -- the hold is R15's (HoldFoodChest keys an R15 arm)
			end
			fn(body, posed, body.name .. (if posed then " in the hold" else " at rest"))
		end
	end
end

test("the card's front faces ahead of the holder, turned up a little, the card upright", function()
	each(function(body, posed, label)
		local card = place(body, posed)
		local front = plus({ 0, 0, 0 }, column(card.turn, 3), -1) -- the Front face's normal, the card's -z
		local up = column(card.turn, 2)
		check(-front[3] > math.cos(math.rad(K.grip.tilt)) - 1e-6, label .. ": the front faces ahead")
		check(front[2] > 0, label .. ": the front turned up toward a standing viewer, not down to the floor")
		check(up[2] > math.cos(math.rad(K.grip.tilt)) - 1e-6, label .. ": the card upright")
	end)
end)

test("the card clear of the hand and the forearm by the grip's gap", function()
	each(function(body, posed, label)
		local card, arm = place(body, posed)
		local gap = K.grip.gap - 1e-3 -- a thousandth of a stud of the search's slack
		for b, box in arm do
			for _, p in points(card, SAMPLES) do
				check(
					outside(box, p) >= gap,
					string.format("%s: the card %.3f into arm box %d", label, gap - outside(box, p), b)
				)
			end
			for _, p in points(box, SAMPLES) do
				check(outside(card, p) > 0, string.format("%s: arm box %d's point inside the card", label, b))
			end
		end
	end)
end)

test("the card held at the fingers: pushed out no further than it must go, its centre below them", function()
	each(function(body, posed, label)
		local card, arm, pinch = place(body, posed)
		local nearest = math.huge
		for _, box in arm do
			for _, p in points(card, SAMPLES) do
				nearest = math.min(nearest, outside(box, p))
			end
		end
		-- the sampled points miss the true nearest by at most half a sample step across the card
		local slack = math.max(K.size[1], K.size[2]) / SAMPLES / 2
		check(nearest <= K.grip.gap + slack, string.format("%s: the card %.3f off the hand", label, nearest))
		check(card.centre[2] < pinch[2], label .. ": its centre below the fingers")
	end)
end)

test("the hold pose: an R15 hand only, and only with the hold's animation uploaded", function()
	check(CelebGrip.posed(C, true) == (K.hold.anim ~= 0), "an R15 hand holds the pose with the animation's id")
	check(not CelebGrip.posed(C, false), "R6's arm never takes the hold pose")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
