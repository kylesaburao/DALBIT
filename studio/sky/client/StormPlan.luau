--!strict
-- The storm's plan (brief 34; docs/detail-notes/b5-features-design.md items 7 and 8): pure Luau, no Roblox API, every
-- value passed in, so the server (ServerScriptService.DalbitSky.SkyStorm), the clients (SkyCycle, Lightning) and the
-- offline tests (studio/sky/tests/storm.luau) agree. Each choice is a hash of fixed numbers, never a Random, so the
-- same inputs give the same storm, flash and bolt on every machine.
--   StormPlan.hash(a, b, salt)              -- a number in [0, 1) from two numbers (each taken to the millisecond) and
--                                           -- a salt
--   StormPlan.isStorm(seed, cycle, chance)  -- whether cycle `cycle`'s shower is a storm: seed is the server's first
--                                           -- CycleStart
--   StormPlan.flashes(seed, from, to, cfg)  -- the flashes in server times [from, to), in order: { at, strength }.
--                                           -- Time is cut into cfg.slot-second slots from 0; each slot has a flash
--                                           -- with cfg.slotChance, somewhere in it, of a strength in cfg.strength
--   StormPlan.envelope(dt, flash)           -- a flash's light dt seconds after it, 0..1: a rise over flash.rise, a
--                                           -- fall by flash.decay and a restrike at flash.second; 0 outside
--                                           -- [0, flash.duration)
--   StormPlan.bolt(at, bolt, height)        -- the bolt of the flash at server time `at`: its pieces as { a, b } plan
--                                           -- offsets (x east, y north, z up) from the plate's centre at the cloud
--                                           -- deck's top, the main stroke from z 0 down to -height in bolt.segments
--                                           -- pieces at a spot in bolt.ring, then a branch of bolt.branchSegments
--                                           -- leaving the joint bolt.branchFrom outward and down
-- ModuleScript at ReplicatedStorage.DalbitSky.StormPlan. Mirror of studio/sky/client/StormPlan.luau in the project
-- folder.
local StormPlan = {}

export type Range = { min: number, max: number }
export type Flash = { at: number, strength: number }
export type PlanCfg = { slot: number, slotChance: number, strength: Range }
export type EnvelopeCfg = { rise: number, decay: number, second: number, secondShare: number, duration: number }
export type BoltCfg = {
	ring: Range,
	segments: number,
	jitter: number,
	branchFrom: number,
	branchSegments: number,
	branchLength: number,
}
export type Point = { x: number, y: number, z: number }
export type Piece = { a: Point, b: Point }

-- the 32-bit hash's constants (MurmurHash3's finaliser and the golden ratio's), not game values
local WORD = 2 ^ 32
local HALF = 2 ^ 16
local MIX1, MIX2, GOLDEN = 0x85ebca6b, 0xc2b2ae35, 0x9e3779b9
local MILLI = 1000 -- numbers are hashed to the millisecond
-- the salts: one per kind of choice, so the choices from the same numbers don't repeat each other
local SALT = table.freeze({ storm = 1, slot = 2, at = 3, strength = 4, angle = 5, radius = 6, joint = 7, branch = 8 })

-- a * b modulo 2^32, exact in doubles (each partial product stays under 2^53)
local function mul32(a: number, b: number): number
	local lo = bit32.band(a, HALF - 1) * b
	local hi = bit32.rshift(a, 16) * b
	return (lo + (hi % HALF) * HALF) % WORD
end

local function mix(h: number): number
	h = bit32.bxor(h, bit32.rshift(h, 16))
	h = mul32(h, MIX1)
	h = bit32.bxor(h, bit32.rshift(h, 13))
	h = mul32(h, MIX2)
	return bit32.bxor(h, bit32.rshift(h, 16))
end

local function word(x: number): number
	return math.floor(x * MILLI) % WORD
end

function StormPlan.hash(a: number, b: number, salt: number): number
	local h = mix((word(a) + GOLDEN * salt) % WORD)
	h = mix(bit32.bxor(h, word(b)))
	return mix((h + salt) % WORD) / WORD
end

function StormPlan.isStorm(seed: number, cycle: number, chance: number): boolean
	return StormPlan.hash(seed, cycle, SALT.storm) < chance
end

function StormPlan.flashes(seed: number, from: number, to: number, cfg: PlanCfg): { Flash }
	local out: { Flash } = {}
	local s = cfg.strength
	for k = math.floor(from / cfg.slot), math.floor(to / cfg.slot) do
		if StormPlan.hash(seed, k, SALT.slot) < cfg.slotChance then
			local at = (k + StormPlan.hash(seed, k, SALT.at)) * cfg.slot
			if at >= from and at < to then
				local strength = s.min + (s.max - s.min) * StormPlan.hash(seed, k, SALT.strength)
				table.insert(out, { at = at, strength = strength })
			end
		end
	end
	return out
end

-- one pulse dt seconds after its start: a linear rise, then an exponential fall
local function pulse(dt: number, rise: number, decay: number): number
	if dt < 0 then
		return 0
	elseif dt < rise then
		return dt / rise
	end
	return math.exp(-(dt - rise) / decay)
end

function StormPlan.envelope(dt: number, flash: EnvelopeCfg): number
	if dt < 0 or dt >= flash.duration then
		return 0
	end
	local first = pulse(dt, flash.rise, flash.decay)
	local second = flash.secondShare * pulse(dt - flash.second, flash.rise, flash.decay)
	return math.min(1, math.max(first, second))
end

function StormPlan.bolt(at: number, bolt: BoltCfg, height: number): { Piece }
	local angle = 2 * math.pi * StormPlan.hash(at, 0, SALT.angle)
	local radius = bolt.ring.min + (bolt.ring.max - bolt.ring.min) * StormPlan.hash(at, 0, SALT.radius)
	local cx, cy = radius * math.cos(angle), radius * math.sin(angle)
	local joints: { Point } = {}
	for i = 0, bolt.segments do
		local free = i > 0 and i < bolt.segments -- the ends sit on the column, the joints step aside
		local jx = if free then bolt.jitter * (2 * StormPlan.hash(at, i, SALT.joint) - 1) else 0
		local jy = if free then bolt.jitter * (2 * StormPlan.hash(at, -i, SALT.joint) - 1) else 0
		table.insert(joints, { x = cx + jx, y = cy + jy, z = -height * i / bolt.segments })
	end
	local pieces: { Piece } = {}
	for i = 1, bolt.segments do
		table.insert(pieces, { a = joints[i], b = joints[i + 1] })
	end
	-- the branch: outward from the column, falling as it goes
	local out = { x = math.cos(angle), y = math.sin(angle) }
	local from = joints[bolt.branchFrom + 1]
	local drop = height / bolt.segments
	for i = 1, bolt.branchSegments do
		local turn = bolt.jitter * (2 * StormPlan.hash(at, i, SALT.branch) - 1)
		local to = {
			x = from.x + out.x * bolt.branchLength - out.y * turn,
			y = from.y + out.y * bolt.branchLength + out.x * turn,
			z = from.z - drop,
		}
		table.insert(pieces, { a = from, b = to })
		from = to
	end
	return pieces
end

return table.freeze(StormPlan)
