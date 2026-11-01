--!strict
-- The photocard in the hand (brief 23 item 14; ModuleScript ServerScriptService.DalbitCeleb.CelebGrip): where the card
-- sits against the hand that holds it, as a frame in the hand's own axes, so Celeb's attach welds it there. Pure Luau
-- with no Roblox API (sizes and offsets come in as { x, y, z } lists), so the offline tests drive it.
--
--   CelebGrip.posed(cfg, r15) -> boolean   the hand is in the card hold (Kit.Celeb.Card.hold): an R15 hand, with the
--                                         hold's animation uploaded (its id not 0)
--   CelebGrip.frame(cfg, body) -> Frame    the card's centre (pos) and axes (right, up, back: its Front face is its
--                                         -z) in the hand's axes (x right, y up the forearm, z back). body: the hand's
--                                         size, the forearm's (nil without one: R6's arm), the pinch (the grip
--                                         attachment's position on the hand; nil: the hand's foot) and posed
-- In the character's frame (the hand's turn there is Kit.Celeb.Card.hold.hand when posed, none at rest, the arm
-- hanging) the card hangs from the pinch with its front ahead, its top leaning back by grip.tilt, its centre
-- grip.down of its height below the pinch, then is pushed straight out ahead only as far as it must go to stand
-- grip.gap clear of the hand's and the forearm's boxes. cfg is Kit.Celeb. Offline tests: tests/grip.luau.
local CelebGrip = {}

export type Vec = { number }
export type Frame = { pos: Vec, right: Vec, up: Vec, back: Vec }
export type Body = { hand: Vec, forearm: Vec?, pinch: Vec?, posed: boolean }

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

-- a CFrame.Angles turn (Rx * Ry * Rz) from degrees
local function angles(d: Vec): Mat
	local x, y, z = math.rad(d[1]), math.rad(d[2]), math.rad(d[3])
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	local rx = { { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }
	local ry = { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }
	local rz = { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }
	return times(times(rx, ry), rz)
end

local IDENTITY: Mat = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }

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

function CelebGrip.posed(cfg: any, r15: boolean): boolean
	return r15 and cfg.Card.hold.anim ~= 0
end

-- the hand's and the forearm's boxes in the character's frame from the hand's centre
local function arm(cfg: any, body: Body, hand: Mat): { Box }
	local boxes: { Box } = { { centre = { 0, 0, 0 }, turn = hand, half = plus({ 0, 0, 0 }, body.hand, 0.5) } }
	local forearm = body.forearm
	if forearm ~= nil then
		-- the forearm from the wrist (the hand's top) up, the hold's wrist bend undone
		local turn = if body.posed then times(hand, angles({ -cfg.Card.hold.wrist, 0, 0 })) else IDENTITY
		local wrist = apply(hand, { 0, body.hand[2] / 2, 0 })
		table.insert(boxes, {
			centre = plus(wrist, column(turn, 2), forearm[2] / 2),
			turn = turn,
			half = plus({ 0, 0, 0 }, forearm, 0.5),
		})
	end
	return boxes
end

function CelebGrip.frame(cfg: any, body: Body): Frame
	local K, g = cfg.Card, cfg.Card.grip
	local hand = if body.posed then angles(K.hold.hand) else IDENTITY
	local turn = angles({ g.tilt, 0, 0 }) -- the card in the character's frame: its top leaning back
	local ahead = plus({ 0, 0, 0 }, column(turn, 3), -1) -- its front's normal
	local pinch = apply(hand, body.pinch or { 0, -body.hand[2] / 2, 0 })
	local start = plus(pinch, column(turn, 2), -K.size[2] * g.down)
	local half = { K.size[1] / 2, K.size[2] / 2, K.thick / 2 }
	local boxes = arm(cfg, body, hand)
	local function clear(push: number): boolean
		local card = { centre = plus(start, ahead, push), turn = turn, half = half }
		for _, box in boxes do
			if not apart(card, box, g.gap) then
				return false
			end
		end
		return true
	end
	-- out to where the card's back stands gap ahead of every box's front, which surely clears; then back in to the
	-- least push that still clears
	local high = 0
	for _, box in boxes do
		high = math.max(high, dot(box.centre, ahead) + reach(box, ahead) + half[3] + g.gap - dot(start, ahead))
	end
	local low = 0
	if clear(0) then
		high = 0
	end
	for _ = 1, SEARCH_STEPS do
		if high - low <= 0 then
			break
		end
		local mid = (low + high) / 2
		if clear(mid) then
			high = mid
		else
			low = mid
		end
	end
	local back = transpose(hand) -- the character's frame to the hand's
	local inHand = times(back, turn)
	return {
		pos = apply(back, plus(start, ahead, high)),
		right = column(inHand, 1),
		up = column(inHand, 2),
		back = column(inHand, 3),
	}
end

return CelebGrip
