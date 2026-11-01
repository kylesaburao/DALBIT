--!strict
-- The busker's and the market vendor's rules (brief 34; design note items 14 to 16): when the busker plays, who stops
-- to watch, where the vendor stands at its stall's griddle, when it flips next and what it calls out. Pure Luau over
-- plain values (Kit.Atmosphere's segments, DistrictPlan's stall data, StreetLifeConfig's values, passed in), so the
-- offline tests (studio/streets/tests/streetlife.luau) drive it; StreetPerformers applies it to the bodies.
--
--   StreetActs.lateSpan(segments, dawnKey)  -- the seconds of late night: the length of the sky's segment that ends at
--                                           -- dawn (its `to` is dawnKey, Kit.Atmosphere.Night.to): the moonset
--   StreetActs.plays(left, lateSpan)        -- whether the busker plays: it is the sky's night with more than lateSpan
--                                           -- seconds of it left (left: Clubbers.nightLeft's, nil by day), so from
--                                           -- dusk to late night
--   StreetActs.watches(distance, roll, cfg) -- whether a walker distance studs from the playing busker stops to watch,
--                                           -- for a roll in [0, 1): within cfg.WatchReach, one time in cfg.WatchShare
--   StreetActs.between(range, roll)         -- a time between range[1] and range[2] for a roll in [0, 1]
--   StreetActs.griddle(stall, dims, south)  -- the plan point { x, y, z } on the centre of a stall's griddle (its top),
--                                           -- and the plan y of the counter's back face: District.tent's counter
--                                           -- along the stall's front edge (south: the stall faces DistrictPlan's
--                                           -- south letter, else north), the griddle the first of its three fittings
--                                           -- spread along it. stall: plan { x0, y0, x1, y1 }; dims: { post (the
--                                           -- tent's), counterD, counterH (the market's), topT (Kit.Detail.TOP_T),
--                                           -- floor (the pit's level) }
--   StreetActs.stand(cook, backY, south, side, back, floor) -- the vendor's spot { x, y, floor } behind the counter,
--                                           -- its right hand side studs to the right of the spot over cook, back studs
--                                           -- behind the counter's back face, and the point it faces (straight across
--                                           -- the counter)
--   StreetActs.nextAt(now, gap, jitter, roll) -- the time of the next flip: gap seconds on, plus or minus jitter
--   StreetActs.line(n, lines)               -- the n-th line called out, round again past the list
-- Mirror of studio/streets/StreetActs.luau in the project folder.
local StreetActs = {}

export type Segment = { from: string, to: string, seconds: number }
export type WatchCfg = { WatchReach: number, WatchShare: number }
export type Dims = { post: number, counterD: number, counterH: number, topT: number, floor: number }

-- the fittings District.tent spreads along a stall's counter (griddle, pot, food tray); the griddle is the first
local FITTINGS = 3

function StreetActs.lateSpan(segments: { Segment }, dawnKey: string): number
	for _, seg in segments do
		if seg.to == dawnKey then
			return seg.seconds
		end
	end
	return 0
end

function StreetActs.plays(left: number?, lateSpan: number): boolean
	return left ~= nil and left > lateSpan
end

function StreetActs.watches(distance: number, roll: number, cfg: WatchCfg): boolean
	return distance <= cfg.WatchReach and roll < cfg.WatchShare
end

function StreetActs.between(range: { number }, roll: number): number
	return range[1] + (range[2] - range[1]) * roll
end

function StreetActs.griddle(stall: { number }, dims: Dims, south: boolean): ({ number }, number)
	local sg = if south then 1 else -1
	local front = if south then stall[2] else stall[4]
	local p0, p1 = stall[1] + dims.post, stall[3] - dims.post
	local x = p0 + (p1 - p0) / FITTINGS / 2
	local y = front + sg * (dims.post + dims.counterD / 2)
	local backY = front + sg * (dims.post + dims.counterD)
	return { x, y, dims.floor + dims.counterH + dims.topT }, backY
end

function StreetActs.stand(
	cook: { number },
	backY: number,
	south: boolean,
	side: number,
	back: number,
	floor: number
): ({ number }, { number })
	-- facing north (toward +y), the right hand is to +x; facing south, to -x
	local dir = if south then -1 else 1
	local x = cook[1] - dir * side
	local y = backY - dir * back
	return { x, y, floor }, { x, cook[2], floor }
end

function StreetActs.nextAt(now: number, gap: number, jitter: number, roll: number): number
	return now + gap + jitter * (2 * roll - 1)
end

function StreetActs.line(n: number, lines: { string }): string
	return lines[(n - 1) % #lines + 1]
end

return table.freeze(StreetActs)
