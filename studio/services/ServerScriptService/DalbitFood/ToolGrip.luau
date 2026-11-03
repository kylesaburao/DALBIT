--!strict
-- A food or drink Tool's copy in the hand (brief 40 items 2 and 8; ModuleScript ServerScriptService.DalbitFood.ToolGrip):
-- where the copy's pivot sits on the hand that holds it, as a frame in the hand's own axes, so EatHeldModel.gripModel
-- welds it there. Pure Luau with no Roblox API (sizes and offsets come in as { x, y, z } lists), so the offline tests
-- (tests/tool_seat.luau) drive it.
--
--   ToolGrip.FORM                          how a copy is held: Upright (a glass, cup, bottle or a whole dish, standing in
--                                          the fist) or Utensil (food at the tips of its chopsticks or spoon)
--   ToolGrip.mirror(pose) -> Pose          the hold pose of the other hand: HoldFoodChestLeft is HoldFoodChest reflected
--                                          through the body's midline (studio/anim/anims/sets/dining.py mirror_upper,
--                                          M R M with M the x flip), so the hand's turn in CFrame.Angles order (x, y, z)
--                                          becomes (x, -y, -z); the wrist's pitch is unchanged
--   ToolGrip.posed(r15, animId) -> boolean the hand is in the hold pose: an R15 hand, with the hold's animation uploaded
--                                          (its id neither nil nor 0)
--   ToolGrip.seat(rule, item, body) -> Frame   the copy's pivot (pos) and axes (right, up, back) in the hand's axes
--                                          (x right, y up the forearm, z back)
--   ToolGrip.offset(grip, by) -> Vec       a hand hold's pivot (EatHeldModel's hold and holdFood, the bars' coupe) in
--                                          the hand's axes: by from the fist (grip, the grip attachment's position),
--                                          else by itself (from the hand's centre)
-- The fist is the hand's grip attachment (Kit.Food.Eat.GripAttachment, GripAttachmentLeft), where each avatar's body
-- puts its grip: a Roblox Tool's Handle sits at Hand.CFrame * attachment.CFrame * Tool.Grip:Inverse() (the RightGrip
-- weld's C0 is the attachment's CFrame), so a held copy's grip point is the attachment's position, as a Tool handle's
-- is. Its axes are not taken: they run the handle along the hand's front, flat ahead with the arm hanging, so the copy
-- keeps the turn below. A hand part's box can be far larger than the visible fist (a custom avatar's mesh), so with an
-- attachment no box pushes the copy: body.grip set, an upright copy stands with the fist at rule.hold of its grip
-- box's height and the box's back rule.gap straight ahead of the fist; a utensil's foot is at the fist, pushed along
-- it only while its food is nearer the fist than rule.gap. Without one (body.grip nil) the seat clears the boxes below.
-- In the character's frame (x right, y up, z back: the character faces -z) the copy is turned by the rule's yaw about
-- the vertical after its pitch about x (Kit.Food.Tools.Grip by kind). Upright: its grip box (the box round its parts in
-- its pivot's axes) stands with the hand's centre at rule.hold of the box's height from its foot, then is pushed
-- straight ahead (the character's -z) only as far as it must go to stand rule.gap clear of the hand's and the forearm's
-- boxes. Utensil: its pivot (the utensil's foot) at the hand's centre, the utensil pointing ahead along its own -z, then
-- pushed along it until its grip box (the food at the tips) stands rule.gap clear of the same boxes. The hand's turn in
-- the character's frame is the hold pose's when posed (body.pose), else none: the arm hanging. The forearm runs from
-- the wrist (the hand's top) up, the hold's wrist bend undone, as DalbitCeleb.CelebGrip places it.
-- Types: Vec, Frame, Form, Rule, Pose, Item, Body.
-- Values: Kit.Food.Tools.Grip (rule), Kit.Food.Tools.HoldPose (pose).
local ToolGrip = {}

export type Vec = { number }
export type Frame = { pos: Vec, right: Vec, up: Vec, back: Vec }
export type Form = "Upright" | "Utensil"
-- a kind's grip (Kit.Food.Tools.Grip): yaw and pitch in degrees, hold a share of the grip box's height, gap in studs
export type Rule = { yaw: number, pitch: number, hold: number, gap: number }
-- a hold pose (Kit.Food.Tools.HoldPose): the hand's turn in the character's frame, degrees in CFrame.Angles order, and
-- its pitch at the wrist from the forearm, degrees
export type Pose = { hand: Vec, wrist: number }
-- the copy: its form and its grip box's centre and size in its pivot's axes
export type Item = { form: Form, centre: Vec, size: Vec }
-- the hand's size, the forearm's (nil without one: R6's arm), the hold pose the hand is in (nil: the arm hanging) and
-- the fist (the grip attachment's position in the hand's axes; nil: the hand has none)
export type Body = { hand: Vec, forearm: Vec?, pose: Pose?, grip: Vec? }

ToolGrip.FORM = table.freeze({
	Upright = "Upright" :: Form,
	Utensil = "Utensil" :: Form,
})

type Mat = { Vec } -- rows
type Box = { centre: Vec, turn: Mat, half: Vec } -- turn's columns are the box's axes

-- halvings of the push between none and the push that surely clears: a hundred-millionth of it at the end
local SEARCH_STEPS = 24
-- a cross product shorter than this is two parallel axes, no axis of its own
local PARALLEL = 1e-9

local function dot(a: Vec, b: Vec): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

local function plus(a: Vec, b: Vec, s: number): Vec
	return { a[1] + b[1] * s, a[2] + b[2] * s, a[3] + b[3] * s }
end

local function cross(a: Vec, b: Vec): Vec
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

local function column(m: Mat, j: number): Vec
	return { m[1][j], m[2][j], m[3][j] }
end

local function apply(m: Mat, v: Vec): Vec
	return { dot(m[1], v), dot(m[2], v), dot(m[3], v) }
end

local function times(a: Mat, b: Mat): Mat
	local c1, c2, c3 = column(b, 1), column(b, 2), column(b, 3)
	return {
		{ dot(a[1], c1), dot(a[1], c2), dot(a[1], c3) },
		{ dot(a[2], c1), dot(a[2], c2), dot(a[2], c3) },
		{ dot(a[3], c1), dot(a[3], c2), dot(a[3], c3) },
	}
end

local function transpose(m: Mat): Mat
	return { column(m, 1), column(m, 2), column(m, 3) }
end

local function rx(deg: number): Mat
	local r = math.rad(deg)
	local c, s = math.cos(r), math.sin(r)
	return { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } }
end

local function ry(deg: number): Mat
	local r = math.rad(deg)
	local c, s = math.cos(r), math.sin(r)
	return { { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } }
end

local function rz(deg: number): Mat
	local r = math.rad(deg)
	local c, s = math.cos(r), math.sin(r)
	return { { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } }
end

-- a CFrame.Angles turn (Rx * Ry * Rz) from degrees
local function angles(d: Vec): Mat
	return times(times(rx(d[1]), ry(d[2])), rz(d[3]))
end

local IDENTITY: Mat = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
local ORIGIN: Vec = { 0, 0, 0 }
local AHEAD: Vec = { 0, 0, -1 } -- the character's forward

-- the box's reach from its centre along the unit axis
local function reach(box: Box, axis: Vec): number
	local r = 0
	for i = 1, 3 do
		r += math.abs(dot(column(box.turn, i), axis)) * box.half[i]
	end
	return r
end

-- the two boxes are at least gap apart along one of their separating axes (each box's three, and their crosses)
local function apart(a: Box, b: Box, gap: number): boolean
	local axes = {}
	for i = 1, 3 do
		table.insert(axes, column(a.turn, i))
		table.insert(axes, column(b.turn, i))
		for j = 1, 3 do
			local c = cross(column(a.turn, i), column(b.turn, j))
			local length = math.sqrt(dot(c, c))
			if length > PARALLEL then
				table.insert(axes, { c[1] / length, c[2] / length, c[3] / length })
			end
		end
	end
	local between = plus(b.centre, a.centre, -1)
	for _, axis in axes do
		if math.abs(dot(between, axis)) >= reach(a, axis) + reach(b, axis) + gap then
			return true
		end
	end
	return false
end

function ToolGrip.mirror(pose: Pose): Pose
	return { hand = { pose.hand[1], -pose.hand[2], -pose.hand[3] }, wrist = pose.wrist }
end

function ToolGrip.posed(r15: boolean, animId: number?): boolean
	return r15 and animId ~= nil and animId ~= 0
end

-- the hand's and the forearm's boxes in the character's frame from the hand's centre
local function arm(body: Body, hand: Mat): { Box }
	local boxes: { Box } = { { centre = ORIGIN, turn = hand, half = plus(ORIGIN, body.hand, 0.5) } }
	local forearm, pose = body.forearm, body.pose
	if forearm ~= nil then
		local turn = if pose ~= nil then times(hand, rx(-pose.wrist)) else IDENTITY
		local wrist = apply(hand, { 0, body.hand[2] / 2, 0 })
		table.insert(boxes, {
			centre = plus(wrist, column(turn, 2), forearm[2] / 2),
			turn = turn,
			half = plus(ORIGIN, forearm, 0.5),
		})
	end
	return boxes
end

-- the least push of `box` along `dir` (unit) that stands it gap clear of every box in `boxes`
local function push(box: Box, dir: Vec, boxes: { Box }, gap: number): number
	local function clear(by: number): boolean
		local moved = { centre = plus(box.centre, dir, by), turn = box.turn, half = box.half }
		for _, other in boxes do
			if not apart(moved, other, gap) then
				return false
			end
		end
		return true
	end
	if clear(0) then
		return 0
	end
	-- out to where the box's back stands gap ahead of every box's front, which surely clears; then back in to the least
	-- push that still clears
	local high = 0
	for _, other in boxes do
		local far = dot(other.centre, dir) + reach(other, dir) + reach(box, dir) + gap - dot(box.centre, dir)
		high = math.max(high, far)
	end
	local low = 0
	for _ = 1, SEARCH_STEPS do
		local mid = (low + high) / 2
		if clear(mid) then
			high = mid
		else
			low = mid
		end
	end
	return high
end

-- how far along dir (unit) the box goes from where it stands so its back is gap clear of the fist: exactly that for an
-- upright copy, at least that (else none) for food on its utensil
local function fromFist(box: Box, dir: Vec, fist: Vec, gap: number, exact: boolean): number
	local by = gap + reach(box, dir) - dot(plus(box.centre, fist, -1), dir)
	return if exact then by else math.max(0, by)
end

function ToolGrip.seat(rule: Rule, item: Item, body: Body): Frame
	local pose, grip = body.pose, body.grip
	local hand = if pose ~= nil then angles(pose.hand) else IDENTITY
	local turn = times(ry(rule.yaw), rx(rule.pitch)) -- the copy in the character's frame
	local half = plus(ORIGIN, item.size, 0.5)
	local utensil = item.form == ToolGrip.FORM.Utensil
	local start, dir
	if utensil then
		start, dir = apply(turn, item.centre), plus(ORIGIN, column(turn, 3), -1)
	else
		start, dir = apply(turn, { 0, (0.5 - rule.hold) * item.size[2], 0 }), AHEAD
	end
	local by
	if grip ~= nil then
		local fist = apply(hand, grip) -- from the hand's centre, in the character's frame
		start = plus(fist, start, 1)
		by = fromFist({ centre = start, turn = turn, half = half }, dir, fist, rule.gap, not utensil)
	else
		by = push({ centre = start, turn = turn, half = half }, dir, arm(body, hand), rule.gap)
	end
	local pivot = plus(plus(start, dir, by), apply(turn, item.centre), -1)
	local back = transpose(hand) -- the character's frame to the hand's
	local inHand = times(back, turn)
	return {
		pos = apply(back, pivot),
		right = column(inHand, 1),
		up = column(inHand, 2),
		back = column(inHand, 3),
	}
end

function ToolGrip.offset(grip: Vec?, by: Vec): Vec
	return if grip ~= nil then plus(grip, by, 1) else by
end

return table.freeze(ToolGrip)
