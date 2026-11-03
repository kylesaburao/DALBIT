--!strict
-- Offline tests for a food or drink Tool's copy in the hand (ToolGrip, brief 40 items 2, 5 and 8) with the real Kit:
-- every kind's Kit.Food.Tools.Grip row, on block, slim and mid-sized R15 arms in the hold pose (Kit.Food.Tools.HoldPose
-- for the right hand, its mirror for a LEFT-HANDED player's left) and at rest (the arm hanging, R6's too). A copy with no
-- utensil stands upright with a bottle's label facing ahead of the holder; food on its utensil points it ahead, level,
-- the food at the tips in front of the hand; every copy stays its rule's gap clear of the hand and the forearm; an
-- upright one is pushed out no further than it must go; the left hand's grip is the right's reflected through the
-- body's midline. The checks work in the character's frame (x right, y up, z back: the character faces -z) from the
-- hand's centre, with their own turn and box maths, not ToolGrip's. With a grip attachment (the fist: block R15's, and a
-- custom avatar whose hand and forearm boxes are far larger than its fist) an upright copy stands with the fist at its
-- hold and its back its gap ahead, food has its utensil's foot at the fist, no box moves either, and the left is the
-- right reflected; without one the seat is the box-clear one (ToolGrip.offset too). Kit comes in as source text with
-- the stubs' host (studio/npc/tests/kitload.luau loads it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/tool_seat.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local ToolGrip = require("../ToolGrip")
local ToolNames = require("../../../ReplicatedStorage/DalbitFood/ToolNames")
local ToolRules = require("../../../ReplicatedStorage/DalbitFood/ToolRules")

local T = Kit.Food.Tools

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
local FLIP: Mat = { { -1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } } -- the reflection through the body's midline
local UP: Vec, AHEAD: Vec = { 0, 1, 0 }, { 0, 0, -1 }
local TOL = 1e-6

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

-- points over the box's faces, steps a side
local function points(box: Box, steps: number): { Vec }
	local out = {}
	for i = 0, steps do
		for j = 0, steps do
			for k = 0, steps do
				local s = { 2 * i / steps - 1, 2 * j / steps - 1, 2 * k / steps - 1 }
				if math.abs(s[1]) == 1 or math.abs(s[2]) == 1 or math.abs(s[3]) == 1 then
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

-- the arms a copy must clear (x across, y along the arm, z front to back): Roblox's block R15 arm, a slim one, one
-- between, and R6's one-piece arm (no forearm, never posed)
type Body = { name: string, hand: Vec, forearm: Vec? }
local BODIES: { Body } = {
	{ name = "block R15", hand = { 1, 0.3, 1 }, forearm = { 1, 1.05, 1 } },
	{ name = "slim R15", hand = { 0.3, 0.3, 0.3 }, forearm = { 0.3, 1, 0.3 } },
	{ name = "mid R15", hand = { 0.5, 0.4, 0.5 }, forearm = { 0.5, 1.1, 0.5 } },
	{ name = "R6", hand = { 1, 2, 1 } },
}
local SAMPLES = 8

-- the copies held, at HeldScale (the tests' own table sizes): a vessel's grip box stands on its pivot (its foot); food
-- on a utensil is a morsel at the chopsticks' tip, the box round the food ahead of the utensil's foot along its -z
local S = T.HeldScale
local E = Kit.Food.Eat
local VESSEL: ToolGrip.Item =
	{ form = ToolGrip.FORM.Upright, centre = { 0, 0.6 * S, 0 }, size = { 0.4 * S, 1.2 * S, 0.4 * S } }
local FOOD: ToolGrip.Item = {
	form = ToolGrip.FORM.Utensil,
	centre = { 0, 0, -E.Chopsticks.L },
	size = { E.Morsel.W * S, E.Morsel.H * S, E.Morsel.L * S },
}
local function itemFor(kind: string): ToolGrip.Item
	return if ToolRules.isDrink(kind) then VESSEL else FOOD
end

-- the hand's turn in the character's frame for each grip: the right hand's hold, the left's (the right's reflected:
-- M R M, the tests' own), and none at rest
type Grip = { name: string, pose: ToolGrip.Pose?, hand: Mat, left: boolean }
local RIGHT = angles(T.HoldPose.hand)
local GRIPS: { Grip } = {
	{ name = "right hold", pose = T.HoldPose, hand = RIGHT, left = false },
	{ name = "left hold", pose = ToolGrip.mirror(T.HoldPose), hand = times(times(FLIP, RIGHT), FLIP), left = true },
	{ name = "at rest", pose = nil, hand = IDENTITY, left = false },
}

-- the copy and the arm's boxes in the character's frame from the hand's centre
type Placed = { pivot: Vec, turn: Mat, box: Box, arm: { Box } }
local function place(kind: string, item: ToolGrip.Item, body: Body, grip: Grip): Placed
	local rule = T.Grip[kind]
	local f = ToolGrip.seat(rule, item, { hand = body.hand, forearm = body.forearm, pose = grip.pose })
	local hand = grip.hand
	local inHand = { { f.right[1], f.up[1], f.back[1] }, { f.right[2], f.up[2], f.back[2] } }
	table.insert(inHand, { f.right[3], f.up[3], f.back[3] })
	local turn = times(hand, inHand)
	local pivot = apply(hand, f.pos)
	local box =
		{ centre = plus(pivot, apply(turn, item.centre), 1), turn = turn, half = plus({ 0, 0, 0 }, item.size, 0.5) }
	local arm: { Box } = { { centre = { 0, 0, 0 }, turn = hand, half = plus({ 0, 0, 0 }, body.hand, 0.5) } }
	local forearm, pose = body.forearm, grip.pose
	if forearm ~= nil then
		local wrist = if pose ~= nil then pose.wrist else 0
		local fturn = if pose ~= nil then times(hand, angles({ -wrist, 0, 0 })) else IDENTITY
		local top = apply(hand, { 0, body.hand[2] / 2, 0 })
		table.insert(arm, {
			centre = plus(top, column(fturn, 2), forearm[2] / 2),
			turn = fturn,
			half = plus({ 0, 0, 0 }, forearm, 0.5),
		})
	end
	return { pivot = pivot, turn = turn, box = box, arm = arm }
end

local function each(fn: (kind: string, body: Body, grip: Grip, label: string) -> ())
	for kind in T.Grip do
		for _, body in BODIES do
			for _, grip in GRIPS do
				if grip.pose ~= nil and body.forearm == nil then
					continue -- the hold is R15's
				end
				fn(kind, body, grip, kind .. ", " .. body.name .. ", " .. grip.name)
			end
		end
	end
end

test("every tool kind has a grip row", function()
	for kind in ToolNames.KINDS do
		check(T.Grip[kind] ~= nil, kind .. " has a Kit.Food.Tools.Grip row")
	end
end)

test("the left hold is the right hold reflected through the body's midline (M R M)", function()
	local mirrored = angles(ToolGrip.mirror(T.HoldPose).hand)
	local want = times(times(FLIP, RIGHT), FLIP)
	for i = 1, 3 do
		for j = 1, 3 do
			check(math.abs(mirrored[i][j] - want[i][j]) < TOL, string.format("entry %d,%d", i, j))
		end
	end
	check(ToolGrip.mirror(T.HoldPose).wrist == T.HoldPose.wrist, "the wrist's pitch is unchanged")
end)

test("a glass, cup or bottle stands upright; a bottle's label faces ahead of the holder", function()
	each(function(kind, body, grip, label)
		if not ToolRules.isDrink(kind) then
			return
		end
		local p = place(kind, VESSEL, body, grip)
		check(dot(column(p.turn, 2), UP) > 1 - TOL, label .. ": upright")
		if ToolRules.isBottle(kind) then
			-- the label's name strip is on the bottle's pivot +x (FoodDrinks' LabelName at yaw 0)
			check(dot(column(p.turn, 1), AHEAD) > 1 - TOL, label .. ": the label faces ahead")
		end
	end)
end)

test("food on its utensil: the utensil points ahead, level, the food at its tips in front of the hand", function()
	each(function(kind, body, grip, label)
		if ToolRules.isDrink(kind) then
			return
		end
		local p = place(kind, FOOD, body, grip)
		local pitch = math.rad(T.Grip[kind].pitch)
		local forward = plus({ 0, 0, 0 }, column(p.turn, 3), -1)
		check(dot(forward, AHEAD) > math.cos(pitch) - TOL, label .. ": the utensil points ahead")
		check(dot(column(p.turn, 2), UP) > math.cos(pitch) - TOL, label .. ": the food level")
		local tip = plus(p.pivot, forward, E.Chopsticks.L)
		check(math.abs(dot(plus(p.box.centre, tip, -1), plus(p.box.centre, tip, -1))) < TOL, label .. ": at the tips")
		check(dot(p.box.centre, AHEAD) > 0, label .. ": in front of the hand")
	end)
end)

test("every copy stays its rule's gap clear of the hand and the forearm", function()
	each(function(kind, body, grip, label)
		local p = place(kind, itemFor(kind), body, grip)
		local gap = T.Grip[kind].gap - 1e-3 -- a thousandth of a stud of the search's slack
		for b, box in p.arm do
			for _, q in points(p.box, SAMPLES) do
				check(
					outside(box, q) >= gap,
					string.format("%s: %.3f into arm box %d", label, gap - outside(box, q), b)
				)
			end
			for _, q in points(box, SAMPLES) do
				check(outside(p.box, q) > 0, string.format("%s: arm box %d's point inside the copy", label, b))
			end
		end
	end)
end)

test("an upright copy is held at the fist: pushed out no further than it must go", function()
	each(function(kind, body, grip, label)
		if not ToolRules.isDrink(kind) then
			return
		end
		local p = place(kind, VESSEL, body, grip)
		local nearest = math.huge
		for _, box in p.arm do
			for _, q in points(p.box, SAMPLES) do
				nearest = math.min(nearest, outside(box, q))
			end
		end
		local slack = math.max(VESSEL.size[1], VESSEL.size[2], VESSEL.size[3]) / SAMPLES / 2
		check(nearest <= T.Grip[kind].gap + slack, string.format("%s: %.3f off the hand", label, nearest))
	end)
end)

test("the left hand's grip is the right's reflected: the same turn, the place mirrored", function()
	for kind in T.Grip do
		for _, body in BODIES do
			if body.forearm ~= nil then
				local item = itemFor(kind)
				local r, l = place(kind, item, body, GRIPS[1]), place(kind, item, body, GRIPS[2])
				local mirrored = apply(FLIP, r.box.centre)
				for i = 1, 3 do
					check(math.abs(l.box.centre[i] - mirrored[i]) < 1e-4, kind .. ", " .. body.name .. ": place " .. i)
					check(
						dot(column(l.turn, i), column(r.turn, i)) > 1 - TOL,
						kind .. ", " .. body.name .. ": axis " .. i
					)
				end
			end
		end
	end
end)

test("the hold pose: an R15 hand only, and only with the hold's animation uploaded", function()
	local id = Kit.Npc.Anim[T.Anims.Hold]
	check(ToolGrip.posed(true, id) == (id ~= nil and id ~= 0), "an R15 hand holds the pose with the animation's id")
	check(not ToolGrip.posed(false, id), "R6's arm never takes the hold pose")
	check(not ToolGrip.posed(true, 0), "an id not uploaded leaves the arm hanging")
	check(not ToolGrip.posed(true, nil), "no id leaves the arm hanging")
end)

-- ---------------------------------------------------------------- the fist: a hand's grip attachment
-- Roblox's block R15 hand with its RightGripAttachment's place (the hand's foot, centred), and a custom avatar whose
-- hand and forearm boxes are far larger than its visible fist, the fist low and off the box's centre
local FIST_BODIES = {
	{ name = "block R15", hand = { 1, 0.3, 1 }, forearm = { 1, 1.05, 1 }, grip = { 0, -0.15, 0 } },
	{ name = "custom avatar", hand = { 2.6, 2.2, 2.4 }, forearm = { 3, 3.4, 2.8 }, grip = { 0.25, -0.9, 0.3 } },
}

-- the copy placed from the fist, in the character's frame from the hand's centre; and the fist there
local function placeFist(kind: string, item: ToolGrip.Item, body: any, grip: Grip, fist: Vec): (Placed, Vec)
	local rule = T.Grip[kind]
	local f = ToolGrip.seat(rule, item, { hand = body.hand, forearm = body.forearm, pose = grip.pose, grip = fist })
	local hand = grip.hand
	local inHand = { { f.right[1], f.up[1], f.back[1] }, { f.right[2], f.up[2], f.back[2] } }
	table.insert(inHand, { f.right[3], f.up[3], f.back[3] })
	local turn = times(hand, inHand)
	local pivot = apply(hand, f.pos)
	local box =
		{ centre = plus(pivot, apply(turn, item.centre), 1), turn = turn, half = plus({ 0, 0, 0 }, item.size, 0.5) }
	return { pivot = pivot, turn = turn, box = box, arm = {} }, apply(hand, fist)
end

-- the box's reach from its centre along the unit axis
local function reach(box: Box, axis: Vec): number
	local r = 0
	for i = 1, 3 do
		r += math.abs(dot(column(box.turn, i), axis)) * box.half[i]
	end
	return r
end

local function eachFist(fn: (kind: string, body: any, grip: Grip, label: string) -> ())
	for kind in T.Grip do
		for _, body in FIST_BODIES do
			for _, grip in GRIPS do
				fn(kind, body, grip, kind .. ", " .. body.name .. ", " .. grip.name)
			end
		end
	end
end

test("with a grip attachment an upright copy stands at the fist: the fist at its hold, its back gap ahead", function()
	eachFist(function(kind, body, grip, label)
		if not ToolRules.isDrink(kind) then
			return
		end
		local rule = T.Grip[kind]
		local p, fist = placeFist(kind, VESSEL, body, grip, body.grip)
		check(dot(column(p.turn, 2), UP) > 1 - TOL, label .. ": upright")
		local rel = plus(p.box.centre, fist, -1)
		local back = dot(rel, AHEAD) - reach(p.box, AHEAD)
		check(math.abs(back - rule.gap) < TOL, string.format("%s: its back %.4f ahead of the fist", label, back))
		local height = (0.5 - rule.hold) * VESSEL.size[2]
		check(math.abs(dot(rel, UP) - height) < TOL, label .. ": the fist at its hold of the height")
		check(math.abs(dot(rel, { 1, 0, 0 })) < TOL, label .. ": in line with the fist")
	end)
end)

test("with a grip attachment food on its utensil has its foot at the fist, the food gap clear of it", function()
	eachFist(function(kind, body, grip, label)
		if ToolRules.isDrink(kind) then
			return
		end
		local p, fist = placeFist(kind, FOOD, body, grip, body.grip)
		local d = plus(p.pivot, fist, -1)
		check(dot(d, d) < TOL, label .. ": the utensil's foot at the fist")
		local forward = plus({ 0, 0, 0 }, column(p.turn, 3), -1)
		check(dot(forward, AHEAD) > math.cos(math.rad(T.Grip[kind].pitch)) - TOL, label .. ": pointing ahead")
		local near = dot(plus(p.box.centre, fist, -1), forward) - reach(p.box, forward)
		check(near >= T.Grip[kind].gap - TOL, string.format("%s: the food %.4f from the fist", label, near))
	end)
end)

test("with a grip attachment the hand's and forearm's boxes never move the copy", function()
	for kind in T.Grip do
		local item = itemFor(kind)
		for _, grip in GRIPS do
			local fist = FIST_BODIES[2].grip
			local small = { hand = { 0.2, 0.2, 0.2 }, forearm = { 0.2, 0.2, 0.2 } }
			local a = placeFist(kind, item, small, grip, fist)
			local b = placeFist(kind, item, FIST_BODIES[2], grip, fist)
			for i = 1, 3 do
				check(math.abs(a.pivot[i] - b.pivot[i]) < TOL, kind .. ", " .. grip.name .. ": the same place " .. i)
			end
		end
	end
end)

test("a custom avatar's big hand box: the copy at its fist, not pushed out as the box-clear seat is", function()
	local body = FIST_BODIES[2]
	for kind in T.Grip do
		if ToolRules.isDrink(kind) then
			for _, grip in GRIPS do
				local label = kind .. ", " .. grip.name
				local p, fist = placeFist(kind, VESSEL, body, grip, body.grip)
				local boxed = place(kind, VESSEL, { name = body.name, hand = body.hand, forearm = body.forearm }, grip)
				local fromFist = dot(plus(p.box.centre, fist, -1), AHEAD) - reach(p.box, AHEAD)
				local boxedFromFist = dot(plus(boxed.box.centre, fist, -1), AHEAD) - reach(boxed.box, AHEAD)
				check(math.abs(fromFist - T.Grip[kind].gap) < TOL, label .. ": its back gap from the fist")
				-- the box-clear seat stands it off the box's front, over half a stud out into the air off this fist
				check(
					boxedFromFist > fromFist + 0.5,
					string.format("%s: the box-clear seat %.3f out", label, boxedFromFist)
				)
			end
		end
	end
end)

test("without a grip attachment the seat is the box-clear one (the tests above with no grip)", function()
	for kind in T.Grip do
		for _, body in BODIES do
			for _, grip in GRIPS do
				local rule, item = T.Grip[kind], itemFor(kind)
				local a = ToolGrip.seat(rule, item, { hand = body.hand, forearm = body.forearm, pose = grip.pose })
				local b = ToolGrip.seat(
					rule,
					item,
					{ hand = body.hand, forearm = body.forearm, pose = grip.pose, grip = nil }
				)
				for i = 1, 3 do
					local same = a.pos[i] == b.pos[i] and a.right[i] == b.right[i]
					check(same and a.up[i] == b.up[i] and a.back[i] == b.back[i], kind .. ", " .. body.name)
				end
			end
		end
	end
end)

test("the left hand's fist grip is the right's reflected, its attachment the right's mirror", function()
	local fist = FIST_BODIES[2].grip
	local mirrored = { -fist[1], fist[2], fist[3] }
	for kind in T.Grip do
		local item = itemFor(kind)
		local r = placeFist(kind, item, FIST_BODIES[2], GRIPS[1], fist)
		local l = placeFist(kind, item, FIST_BODIES[2], GRIPS[2], mirrored)
		local want = apply(FLIP, r.box.centre)
		for i = 1, 3 do
			check(math.abs(l.box.centre[i] - want[i]) < 1e-6, kind .. ": place " .. i)
			check(dot(column(l.turn, i), column(r.turn, i)) > 1 - TOL, kind .. ": axis " .. i)
		end
	end
end)

test("a hand hold's offset (ToolGrip.offset): from the fist, else the offset itself", function()
	local by = { 0, -0.6, -0.15 }
	local none = ToolGrip.offset(nil, by)
	for i = 1, 3 do
		check(none[i] == by[i], "no fist: the offset from the hand's centre, " .. i)
	end
	local at = ToolGrip.offset({ 0.1, -0.15, 0.2 }, by)
	local want = { 0.1, -0.75, 0.05 }
	for i = 1, 3 do
		check(math.abs(at[i] - want[i]) < TOL, "from the fist, " .. i)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
