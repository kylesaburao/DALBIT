--!strict
-- Lap pool rules in studs, relative to the top of the fitted water sheet.
-- The liner plan owns the depth. Roblox Terrain's world-aligned grid cannot
-- clip the water to the rotated tank. No other water tag implies immersion.
local Lap = require("./Residence93StructurePlan").basins.lap
local Pool = {}

export type Basin = { halfX: number, halfZ: number, depth: number }

function Pool.basin(length: number, width: number, metresPerStud: number): Basin
	return { halfX = length / 2, halfZ = width / 2, depth = (Lap.water + Lap.depth) / metresPerStud }
end

function Pool.inside(basin: Basin, x: number, y: number, z: number): boolean
	return math.abs(x) < basin.halfX and math.abs(z) < basin.halfZ and y <= 0 and y > -basin.depth
end

-- The first strip of deck around this tank only. A heel or toe must
-- clear the coping, including at the two approaches from the stairs.
local DECK = 1.8 -- metres out from the liner
local function outside(basin: Basin, x: number, z: number): number
	local du = math.max(0, math.abs(x) - basin.halfX)
	local dv = math.max(0, math.abs(z) - basin.halfZ)
	return math.sqrt(du * du + dv * dv)
end
function Pool.near(basin: Basin, x: number, z: number, metresPerStud: number): boolean
	return outside(basin, x, z) * metresPerStud <= DECK
end
function Pool.deck(basin: Basin, x: number, z: number, margin: number, metresPerStud: number): boolean
	local radius = outside(basin, x, z) * metresPerStud
	return radius >= Lap.coping + margin and radius <= DECK
end

-- At rest the lift balances gravity. A full water column adds one
-- weight of restoring force. This keeps a small object released on
-- the bottom from being launched clear of the pool. Implicit damping
-- accounts for the next simulation step.
local MAX_LIFT = 3 -- weights, including drag when entering at speed
function Pool.lift(basin: Basin, depth: number, draft: number, vy: number, gravity: number, dt: number): number
	local k = gravity / basin.depth
	local damping = 2 * math.sqrt(k) + k * dt
	local correction = (k * (depth - draft) - damping * vy) / (1 + damping * dt)
	return math.clamp(gravity + correction, 0, MAX_LIFT * gravity)
end

-- A launch leaves the swim controller immediately. Don't retake control
-- during ascent if the root still has water overhead.
export type Mode = "Dry" | "Swimming" | "Leaving"
export type Event = "Exit" | "Immerse" | "Jump" | "Rise"
Pool.Mode =
	table.freeze({ Dry = "Dry" :: "Dry", Swimming = "Swimming" :: "Swimming", Leaving = "Leaving" :: "Leaving" })
local M = Pool.Mode
local NEXT: { [Mode]: { [Event]: Mode } } = {
	[M.Dry] = { Exit = M.Dry, Immerse = M.Swimming, Jump = M.Swimming, Rise = M.Dry },
	[M.Swimming] = { Exit = M.Dry, Immerse = M.Swimming, Jump = M.Leaving, Rise = M.Swimming },
	[M.Leaving] = { Exit = M.Dry, Immerse = M.Swimming, Jump = M.Swimming, Rise = M.Leaving },
}
for _, row in NEXT do
	table.freeze(row)
end
table.freeze(NEXT)

function Pool.transition(mode: Mode, wet: boolean, jumping: boolean, rising: boolean): Mode
	local event: Event = if not wet
		then "Exit"
		elseif rising and not (mode == M.Swimming and jumping) then "Rise"
		elseif jumping then "Jump"
		else "Immerse"
	return NEXT[mode][event]
end

return table.freeze(Pool)
