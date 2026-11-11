--!strict
-- LineRim: THE LINE's guide rims on the cook's dish as numbers (brief 61 items 52 and 88; mech-design.md section 3,
-- "THE LINE's timing in the world"). Pure Luau on plain values, no Roblox API, so the offline test drives it
-- (studio/player/tests/line_rim.luau). LineHudView draws what it returns.
--   The rim lies on the dish's top face: the world box round the dish's parts (the pick box left out), its side the
-- wider of the box's two level spans. A hold's rim is the rim itself (the canvas is one rim across). A ring step's canvas
-- is Spread.Start rims across: its closing circle starts at the canvas's edge and closes to the rim once per period, and
-- the green share of the period is the lit annulus it crosses on the way in.
--
--   LineRim.Spread.Start                       how many rims across a ring step's closing circle starts (proposed)
--   LineRim.halfExtent(right, up, look, size) -> Vec   a part's world half extents from its CFrame's RightVector,
--                                              UpVector and LookVector (their signs do not matter) and its Size
--   LineRim.bounds(boxes) -> Bounds?           the world box round { { centre, half } } (nil for none)
--   LineRim.rim(bounds) -> Rim                 where the rim lies: { x, z, top, side }
--   LineRim.closing(phase, start) -> number    the closing circle's diameter at a ring's phase (0..1), as a share of a
--                                              canvas `start` rims across: 1 at phase 0, 1 / start at phase 1
--   LineRim.annulus(fromPhase, toPhase, start) -> (outer, inner)   the shares of the canvas the circle crosses between
--                                              two phases (the green share: the ring's greenFrom and greenTo)
--   LineRim.px(share, canvasPx) -> number      a share of the canvas in whole pixels (the frame redraws on a change)
-- Vectors are { x, y, z } lists. Types: Vec, Box, Bounds, Rim.
export type Vec = { number }
export type Box = { centre: Vec, half: Vec }
export type Bounds = { min: Vec, max: Vec }
export type Rim = { x: number, z: number, top: number, side: number }

local LineRim = {}

-- proposed for LineConfig.Hud, which this task leaves unchanged: the closing circle starts this many rims across, wide
-- enough that its green share (the period's last part) is a band the eye can follow closing on the rim
LineRim.Spread = table.freeze({ Start = 2 })

local HALF = 0.5

function LineRim.halfExtent(right: Vec, up: Vec, look: Vec, size: Vec): Vec
	local out: Vec = {}
	for axis = 1, 3 do
		out[axis] = HALF
			* (math.abs(right[axis]) * size[1] + math.abs(up[axis]) * size[2] + math.abs(look[axis]) * size[3])
	end
	return out
end

function LineRim.bounds(boxes: { Box }): Bounds?
	if #boxes == 0 then
		return nil
	end
	local lo: Vec = { math.huge, math.huge, math.huge }
	local hi: Vec = { -math.huge, -math.huge, -math.huge }
	for _, b in boxes do
		for axis = 1, 3 do
			lo[axis] = math.min(lo[axis], b.centre[axis] - b.half[axis])
			hi[axis] = math.max(hi[axis], b.centre[axis] + b.half[axis])
		end
	end
	return { min = lo, max = hi }
end

function LineRim.rim(b: Bounds): Rim
	return {
		x = HALF * (b.min[1] + b.max[1]),
		z = HALF * (b.min[3] + b.max[3]),
		top = b.max[2],
		side = math.max(b.max[1] - b.min[1], b.max[3] - b.min[3]),
	}
end

function LineRim.closing(phase: number, start: number): number
	local p = math.clamp(phase, 0, 1)
	return (1 + (start - 1) * (1 - p)) / start
end

function LineRim.annulus(fromPhase: number, toPhase: number, start: number): (number, number)
	return LineRim.closing(fromPhase, start), LineRim.closing(toPhase, start)
end

function LineRim.px(share: number, canvasPx: number): number
	return math.floor(share * canvasPx + HALF)
end

return LineRim
