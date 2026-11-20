--!strict
-- TipGrip: how the chopsticks' tips hold an item that keeps its own size (a grill strip or piece, a leaf, a wrap;
-- EatHeldModel's mount): lengthwise, as a hand holds a strip with chopsticks. The item's longest side runs along the
-- sticks, out past the tips; its thinnest side lies across the gap between the two sticks, so its near end sits
-- pinched between the tips; the tips hold it a share of its length in from that end. Pure Luau with no Roblox API
-- (boxes and axes come in as { x, y, z } lists), so tests/tip_grip.luau drives it offline.
--   The tips' frame is the held pair's: the sticks run from the hand along its -z to the tips at its origin.
--
--   TipGrip.across(lo, hi) -> Vec        the axis of the tips' frame the pair's two sticks lie apart along: x or y,
--                                        whichever the pair's box (its corners lo and hi in the tips' frame) is wider on
--   TipGrip.lay(lo, hi, share, across) -> Lay   the item's box (corners lo and hi in its pivot's axes) laid on the
--                                        tips: grip, the point of the item (in its pivot's axes) the tips pinch, on its
--                                        longest axis `share` of that side in from its low end and centred on the
--                                        others; right, up and back, the item's x, y and z axes in the tips' frame (a
--                                        turn: the longest along -z, the thinnest along `across`, the third making it
--                                        right-handed). A part at rel from the item's pivot goes to tips * turn * (rel
--                                        moved by -grip), turn the frame of right, up and back
--   TipGrip.place(lay, point) -> Vec     that point of the item (its pivot's axes) in the tips' frame, laid by `lay`
-- Types: Vec, Lay.
-- ModuleScript at ServerScriptService.DalbitFood.TipGrip. Mirror of
-- studio/services/ServerScriptService/DalbitFood/TipGrip.luau.

export type Vec = { number }
export type Lay = { grip: Vec, right: Vec, up: Vec, back: Vec }

local TipGrip = {}

local AXES = 3
-- the tips' frame's x and y: the two axes across the sticks
local X, Y = 1, 2
-- the sticks' direction from the hand out to the tips, in the tips' frame
local OUT: Vec = table.freeze({ 0, 0, -1 })

local function unit(i: number): Vec
	local v = { 0, 0, 0 }
	v[i] = 1
	return v
end

local function cross(a: Vec, b: Vec): Vec
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

function TipGrip.across(lo: Vec, hi: Vec): Vec
	return unit(if hi[Y] - lo[Y] > hi[X] - lo[X] then Y else X)
end

function TipGrip.lay(lo: Vec, hi: Vec, share: number, across: Vec): Lay
	local long, thin = 1, 1
	for i = 2, AXES do
		long = if hi[i] - lo[i] > hi[long] - lo[long] then i else long
		thin = if hi[i] - lo[i] < hi[thin] - lo[thin] then i else thin
	end
	if thin == long then
		-- a cube: any other axis is the thin one
		thin = long % AXES + 1
	end
	local grip: Vec = {}
	for i = 1, AXES do
		grip[i] = if i == long then lo[i] + (hi[i] - lo[i]) * share else (lo[i] + hi[i]) / 2
	end
	-- each item axis's direction in the tips' frame; the third is the cross of the two after it, so the turn is proper
	local dir: { Vec } = {}
	dir[long], dir[thin] = table.clone(OUT), table.clone(across)
	local third = 6 - long - thin
	dir[third] = cross(dir[third % AXES + 1], dir[(third + 1) % AXES + 1])
	return { grip = grip, right = dir[1], up = dir[2], back = dir[3] }
end

function TipGrip.place(lay: Lay, point: Vec): Vec
	local d = { point[1] - lay.grip[1], point[2] - lay.grip[2], point[3] - lay.grip[3] }
	local out: Vec = {}
	for i = 1, AXES do
		out[i] = lay.right[i] * d[1] + lay.up[i] * d[2] + lay.back[i] * d[3]
	end
	return out
end

return table.freeze(TipGrip)
