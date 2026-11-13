--!strict
-- An NPC's walking manners (brief 24 item 5): keep right, a wall buffer, and avoidance of other bodies, as pure rules
-- over plain numbers, so the offline tests drive them. NpcWalk measures (raycasts, the nearby bodies) and moves; this
-- module only decides. It knows no place or Kit: the values come from M (Kit.Npc.Manners, passed in).
--
-- Lateral values are studs across the walker's heading, positive to its own right (NpcManners.right), measured from
-- the path's line (the segment it walks toward its current waypoint), so a lane is held relative to the path and not
-- to where the walker happens to stand. s is the walker's own lateral place on that line; left and right are the free
-- distances from the walker to the first solid on each side (a wall, furniture, a railing), nil when a side is open
-- (nothing within the probe).
--
--   NpcManners.right(dx, dz)          -- the right of a heading (x, z, flat): (-dz, dx); facing world -Z (plan north),
--                                     -- right is world +X (plan east)
--   NpcManners.buffer(width, M, body) -- the wall buffer a way width wide leaves: WallBuffer, shrunk so a body of
--                                     -- half-width body (M.Body when nil) still fits between the walls, never below 0
--   NpcManners.band(s, left, right, M, buffered, body) -- the lateral range (lo, hi) for a body's centre between the
--                                     -- walls, WallBuffer (shrunk by buffer) off each when buffered, else only the
--                                     -- body's half-width; a side without a wall is unbounded; a way narrower than the
--                                     -- body gives its middle
--   NpcManners.lane(s, left, right, M, crowd, span) -- where the walker keeps (lateral): KeepRight right of the way's
--                                     -- centre (both walls seen) or of the path's line (else), plus half of span (a
--                                     -- party's width to the leader's left, so the whole party keeps right), inside
--                                     -- the buffered band with span's room on its left; in crowd mode the path's line
--                                     -- itself, inside the body's band (no keep-right, no buffer)
--   NpcManners.avoid(me, others, M, crowd) -- how the walker gives way to the bodies near it: { side (lateral, added to
--                                     -- the lane), slow (a share of its pace, 1 none), kind ("sidestep", "yield",
--                                     -- "follow" or nil), oncoming (a walker coming the other way within Look), round
--                                     -- (when the nearest give-way is a still body: { lat (its lateral place from the
--                                     -- walker), ahead (how far ahead), standing (others' still: it does not walk) },
--                                     -- else nil) }
--   NpcManners.steer(lane, side, lo, hi) -- the lateral target: lane + side inside lo..hi (the body's band); when the
--                                     -- band cut off more than half of a sidestep, it is blocked: the path's line (0)
--                                     -- and true, so the walker follows its plain path
--   NpcManners.pass(s, lane, avoid, lo, hi, M) -- the lateral target and the share of its pace (slow) for avoid's
--                                     -- answer, the walker at s, inside lo..hi (the band a steered target has room in):
--                                     -- round a still body by its place (below), else lane + side (steer)
--
-- pass round a still body standing at b (s + round.lat): the lane where it keeps Pass from b; else Pass to b's right
-- when it stands on the walker's left or dead ahead (keep right), else to its left, whichever of the two the band holds
-- first; else the side the band leaves the more room on, when that keeps the two Contact apart (two half-widths and
-- CrowdGap: they brush past); else, for a body that does not walk (standing) within Pass ahead, the walker's own place
-- at a standstill (slow 0): it waits rather than presses into it; else the path's line (the plain path, as steer's
-- blocked sidestep).
--   NpcManners.inZone(zones, at, plate) -- the name of the first crowd zone (each { name, frame, min, max }, corners
--                                     -- with X, Y, Z) holding the point, or nil: a zone with a frame (a plate box on
--                                     -- it) holds the point's plate terms in that frame (plate(frame): plan x, y, z),
--                                     -- one without a frame (a world box) its world point (at)
--
-- avoid's rules (outside crowd mode), for the bodies ahead (forward of the walker, within Look) whose lateral distance
-- is under Pass (two bodies and a passing gap: their shoulders would touch):
--   a still body (seated, busy (Kit.Npc.BusyAttribute), not walking (NpcSense.isStill), or under Moving): a sidestep
--     round it, to its right when it stands on the walker's left or dead ahead (keep right), else to its left, and its
--     place as round (pass rounds it by its place, on the side with room); carriers do this too.
--   an oncoming walker: each steps right by half of what clears it (both follow the rule, so they pass left shoulder
--     to left shoulder); a carrier (Kit.Npc.CarryAttribute) keeps its lane and pace while the other steps the whole way
--     and slows to YieldSlow (a yield); two carriers share it as two walkers do.
--   a walker ahead going the same way, slower: the walker slows to its pace (a follow) and never shoves; a carrier
--     does not slow (it has right of way, and the one ahead steps aside, below).
--   a walker crossing (neither way): as a still body.
-- And for a carrier coming up from behind within Look on the walker's line: the walker steps right to let it pass
-- on its left, without slowing (a yield). The nearest of these sets side; slow is the least asked. Crowd mode keeps
-- only bodies apart: a sidestep for a body ahead closer than Contact (two half-widths and CrowdGap), no slowing.
--
-- me: { x, z, dx, dz (unit heading), speed, carry }; others: { x, z, vx, vz, still, carry } each.
-- M: Body, WallBuffer, KeepRight, Pass, Look, Moving, Cone, YieldSlow, Contact (Kit.Npc.Manners).
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcManners. Mirror of studio/npc/NpcManners.luau in the project folder.
local NpcManners = {}

-- a still body the walker rounds (avoid's round): its lateral place from the walker, how far ahead, and whether it is a
-- body that does not walk (NpcSense.isStill)
export type Round = { lat: number, ahead: number, standing: boolean }
-- the manners' values (Kit.Npc.Manners)
type Manners = { [string]: any }
-- the walker: where it stands, its heading (unit, flat), its pace and whether it carries
export type Me = { x: number, z: number, dx: number, dz: number, speed: number, carry: boolean? }
-- how the walker gives way (avoid's answer)
export type Avoid = { side: number, slow: number, kind: string?, oncoming: boolean, round: Round? }
-- a crowd zone's box (NpcSense.Zone's shape): corners in plate terms on frame when it has one, else in world terms
type Zone = { name: string, frame: any, min: Point?, max: Point? }

function NpcManners.right(dx: number, dz: number): (number, number)
	return -dz, dx
end

function NpcManners.buffer(width: number, M: Manners, body: number?): number
	local r = body or M.Body
	return math.min(M.WallBuffer, math.max(0, width / 2 - r))
end

function NpcManners.band(
	s: number,
	left: number?,
	right: number?,
	M: Manners,
	buffered: boolean,
	body: number?
): (number, number)
	local r = body or M.Body
	local wl = if left then s - left else nil
	local wr = if right then s + right else nil
	local b = 0
	if buffered then
		b = if wl and wr then NpcManners.buffer(wr - wl, M, r) else M.WallBuffer
	end
	local lo = if wl then wl + r + b else -math.huge
	local hi = if wr then wr - r - b else math.huge
	if lo > hi and wl ~= nil and wr ~= nil then
		-- narrower than the body: its middle
		local mid = (wl + wr) / 2
		return mid, mid
	end
	return lo, hi
end

local function clamp(v: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, v))
end

function NpcManners.lane(s: number, left: number?, right: number?, M: Manners, crowd: boolean?, span: number?): number
	if crowd then
		local lo, hi = NpcManners.band(s, left, right, M, false)
		return clamp(0, lo, hi)
	end
	local width: number = if span ~= nil then span else 0
	local base = if left and right then s + (right - left) / 2 else 0
	local lo, hi = NpcManners.band(s, left, right, M, true)
	return clamp(base + M.KeepRight + width / 2, math.min(lo + width, hi), hi)
end

-- others: records with x, z, vx, vz, still and carry (the header's; NpcSense.Body has more fields), so its type is
-- inferred from the reads
function NpcManners.avoid(me: Me, others, M: Manners, crowd: boolean?): Avoid
	local rx, rz = NpcManners.right(me.dx, me.dz)
	local out: Avoid = { side = 0, slow = 1, kind = nil, oncoming = false, round = nil }
	local nearest = math.huge
	-- the nearest give-way sets side and kind, and round only for a still body (else nil)
	local function take(dist: number, side: number, kind: string, round: Round?)
		if dist < nearest then
			nearest, out.side, out.kind, out.round = dist, side, kind, round
		end
	end
	for _, o in others do
		local ox, oz = o.x - me.x, o.z - me.z
		local fwd = ox * me.dx + oz * me.dz
		local lat = ox * rx + oz * rz
		if crowd then
			if fwd > 0 and fwd < M.Contact and math.abs(lat) < M.Contact then
				take(fwd, if lat > 0 then lat - M.Contact else lat + M.Contact, "sidestep")
			end
			continue
		end
		local vx, vz = o.vx or 0, o.vz or 0
		local ospeed = math.sqrt(vx * vx + vz * vz)
		local along = vx * me.dx + vz * me.dz
		if fwd <= 0 then
			-- a carrier coming up from behind on the walker's line: step right, it passes on the left
			if
				o.carry
				and not me.carry
				and fwd > -M.Look
				and math.abs(lat) < M.Pass
				and ospeed >= M.Moving
				and along > M.Cone * ospeed
			then
				take(-fwd, lat + M.Pass, "yield")
			end
			continue
		end
		if fwd >= M.Look or math.abs(lat) >= M.Pass then
			continue
		end
		local still = o.still or ospeed < M.Moving
		if not still and along < -M.Cone * ospeed then
			out.oncoming = true
			if me.carry and not o.carry then
				-- right of way: the other yields
				continue
			elseif o.carry and not me.carry then
				take(fwd, lat + M.Pass, "yield")
				out.slow = math.min(out.slow, M.YieldSlow)
			else
				take(fwd, (lat + M.Pass) / 2, "sidestep")
			end
		elseif not still and along > M.Cone * ospeed then
			if not me.carry and me.speed > 0 and ospeed < me.speed then
				out.slow = math.min(out.slow, ospeed / me.speed)
				if not out.kind then
					out.kind = "follow"
				end
			end
		elseif still then
			-- still: round it, keeping right unless it stands on the right; pass rounds it by its place
			take(
				fwd,
				if lat > 0 then lat - M.Pass else lat + M.Pass,
				"sidestep",
				{ lat = lat, ahead = fwd, standing = o.still == true }
			)
		else
			-- crossing: round it, keeping right unless it stands on the right
			take(fwd, if lat > 0 then lat - M.Pass else lat + M.Pass, "sidestep")
		end
	end
	return out
end

function NpcManners.steer(lane: number, side: number, lo: number, hi: number): (number, boolean)
	local want = lane + side
	local t = clamp(want, lo, hi)
	if side ~= 0 and math.abs(want - t) > math.abs(side) / 2 then
		return 0, true
	end
	return t, false
end

function NpcManners.pass(s: number, lane: number, avoid: Avoid, lo: number, hi: number, M: Manners): (number, number)
	local round: Round? = avoid.round
	if round == nil then
		return (NpcManners.steer(lane, avoid.side, lo, hi)), avoid.slow
	end
	local b = s + round.lat
	if math.abs(lane - b) >= M.Pass and lane >= lo and lane <= hi then
		return lane, avoid.slow
	end
	local right, left = b + M.Pass, b - M.Pass
	local first, second = right, left
	if round.lat > 0 then
		first, second = left, right
	end
	for _, want in { first, second } do
		if want >= lo and want <= hi then
			return want, avoid.slow
		end
	end
	-- no full pass either side: the side the band leaves the more room on, when they brush past
	local a, c = clamp(first, lo, hi), clamp(second, lo, hi)
	local best = if math.abs(c - b) > math.abs(a - b) then c else a
	if math.abs(best - b) >= M.Contact then
		return best, avoid.slow
	end
	if round.standing and round.ahead < M.Pass then
		return s, 0
	end
	return 0, avoid.slow
end

-- a point with X, Y and Z: a world point, or a plate point (plan x, y, z)
export type Point = { X: number, Y: number, Z: number }

function NpcManners.inZone(zones: { Zone }, at: Point, plate: (frame: any) -> Point): string?
	for _, zone in zones do
		local a, b = zone.min, zone.max
		local p = if zone.frame ~= nil then plate(zone.frame) else at
		if a and b and p.X >= a.X and p.X <= b.X and p.Y >= a.Y and p.Y <= b.Y and p.Z >= a.Z and p.Z <= b.Z then
			return zone.name
		end
	end
	return nil
end

return NpcManners
