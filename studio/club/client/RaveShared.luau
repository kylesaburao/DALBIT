--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the helpers the lasers, the cones and the moments share: the hash every client
-- draws the same from, the grouping, the look schedule, the density cap and the flash cap's step.
--   RaveShared.hash(a, b)       -- a hash of two integers to 0 .. 2^31 - 1, the same on every client
--   RaveShared.partition(g, n, key, gmin, gmax, draw)
--                               -- splits a unit's n beams into runs of gmin..gmax beams (fills g.start, g.size; the
--                               -- split drawn from key, by draw or the hash's low bits), returns how many
-- and share, tri, pulse, lookAt, capGroups and capStep (below). The lasers and the cones share the grouping (partition,
-- each its own group sizes), the look schedule (one look list in turn a look period), the density cap and the look
-- names; the room runs LooksAtOnce laser looks and one cone look. ClubRave re-exports hash and partition.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveShared. Mirror of studio/club/client/RaveShared.luau in the project
-- folder.
local RaveShared = {}

-- the hash's multipliers (three large primes) and its ranges
local HASH_A, HASH_B, HASH_OUT = 73856093, 19349663, 83492791
local WORD, HASH_RANGE = 2 ^ 32, 2 ^ 31

-- a run of beams (or cone places): start and size by group, the rest of the group's arrays as the caller keeps them
export type Groups = { start: { number }, size: { number } }
-- the groups the density cap works on: on (lit) and size by group
export type CapGroups = { on: { boolean }, size: { number } }
-- draw(key, count, span): a run's size over gmin, 0..span - 1
export type Draw = (number, number, number) -> number

-- a hash of two integers to 0 .. 2^31 - 1, the same on every client
function RaveShared.hash(a: number, b: number): number
	local x = bit32.bxor((a * HASH_A) % WORD, (b * HASH_B) % WORD)
	return (x * HASH_OUT) % HASH_RANGE
end

-- a share 0..1 from two integers
function RaveShared.share(a: number, b: number): number
	return RaveShared.hash(a, b) / HASH_RANGE
end

-- a triangle wave, -1..1, turning where x is a whole or a half
function RaveShared.tri(x: number): number
	local f = x % 1
	return if f < 1 / 2 then 4 * f - 1 else 3 - 4 * f
end

-- a step's pulse at level values L (a level's, of which it reads PulseBeats): full on the step, falling over PulseBeats
-- beats
function RaveShared.pulse(L: { PulseBeats: number }, since: number): number
	return math.exp(-since / L.PulseBeats)
end

-- draw(key, count, span): a run's size over gmin, 0..span - 1; by default the hash's low bits (the lasers')
function RaveShared.partition(g: Groups, n: number, key: number, gmin: number, gmax: number, draw: Draw?): number
	local count, at = 0, 1
	while at <= n do
		local left = n - at + 1
		local span = gmax - gmin + 1
		local size = gmin + (if draw ~= nil then draw(key, count, span) else RaveShared.hash(key, count) % span)
		if left <= gmax and (left < gmin * 2 or size >= left) then
			size = left
		elseif left - size < gmin then
			size = left - gmin
		end
		count += 1
		g.start[count], g.size[count] = at, size
		at += size
	end
	return count
end

-- the look a set of groups runs in look period `period`: the j-th (from 0) of the `atOnce` looks it runs together, the
-- list's looks taken in turn
function RaveShared.lookAt(looks: { string }, period: number, atOnce: number, j: number): string
	return looks[(period * atOnce + j) % #looks + 1]
end

-- the density cap on groups G (count of them, `lit` members lit): while more than `cap` are lit, the lit group the
-- key ranks first goes dark; returns the members left lit
function RaveShared.capGroups(G: CapGroups, count: number, lit: number, cap: number, key: number): number
	while lit > cap do
		local worst: number?, rank = nil, -1
		for gi = 1, count do
			local h = RaveShared.share(gi, key)
			if G.on[gi] and h > rank then
				worst, rank = gi, h
			end
		end
		assert(worst ~= nil, "RaveShared.capGroups: more members lit than the lit groups hold")
		G.on[worst] = false
		lit -= G.size[worst]
	end
	return lit
end

-- a step of `step` beats doubled until it lasts `fastest` seconds at a beat of beatLen: the flash cap on the whole rig
function RaveShared.capStep(step: number, beatLen: number, fastest: number): number
	while step * beatLen < fastest do
		step *= 2
	end
	return step
end

return table.freeze(RaveShared)
