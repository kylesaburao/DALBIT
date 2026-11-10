--!strict
-- The Seoul 2100 stadium's (한마당 CONVERGENCE) haze as plain data and maths (brief 44 answers 6 and 8: a thin haze
-- always hangs in the bowl and thickens with the set's energy, thickest at drops and loud passages). Pure Luau, no
-- Roblox API and no state: StadiumHaze, the runtime glue, passes the venue's generated client data (SeoulShowPlan) and
-- its Kit values (Kit.ShowVenues.hanmadang.Haze) in and keeps the level record.
--   StadiumHazePlan.cells(plan, haze) -> { Cell }
--     the emitter boxes tiling the floor annulus (Production.Spots.Floor: Centre, InnerR, OuterR, Z) from the floor up
--     haze.Height studs: haze.Bands rings across the annulus, each cut into haze.Cells wedges round it, in band order
--     from the inside, each band's wedges counter-clockwise from plan +x. A cell's box spans its band's depth along its
--     wedge's middle (local X, outward), the chord at its band's outer radius across (local Z, so neighbours meet at
--     the rim) and haze.Height up (local Y). Each cell:
--       centre  world studs (SeoulManifest's `world`: X = plan x, Y = Root.z + plan z, Z = -plan y), at the band's
--               middle radius and half of haze.Height over the floor's Z
--       size    { x = band depth, y = haze.Height, z = chord }
--       yaw     radians about world +Y (CFrame.Angles(0, yaw, 0)): the wedge's middle azimuth counter-clockwise from
--               plan +x, so local +X points out of the centre
--       area    the wedge's true floor area, square studs: the cells' areas sum to the annulus's, so the rates sum to
--               density times the floor (the overlap of neighbouring boxes moves puffs, never adds them)
--     none when the floor isn't an annulus (OuterR not above InnerR, InnerR below 0) or Cells, Bands or Height isn't
--     positive; the caller warns
--   StadiumHazePlan.ring(out, plan, n, r0, r1, y, height)
--     appends one ring's n wedges between radii r0 and r1 round the floor's Centre to out: the Cell shape above, centred
--     at world height y, height studs tall (the haze's bands and StadiumBlastsPlan's confetti bands)
--   StadiumHazePlan.target(energy) -> number
--     the level the haze heads for: energy held to 0..1 (VenueShow.Frame.energy, 0..1); nil (no track, no music) is 0
--   StadiumHazePlan.tone(out, base, wash, share, steps) -> boolean
--     base toned toward wash by share (wash nil: base), each channel in 1 / steps steps, into out; whether out changed
--   StadiumHazePlan.newLevel() -> Level
--     a caller-owned level record at the thin haze: level 0, step 0
--   StadiumHazePlan.advance(state, haze, energy, dt, swell) -> boolean
--     eases state.level toward target(energy) with time constant haze.Fade seconds (1 - exp(-dt / Fade) of the way,
--     never past it; a Fade not above 0 goes straight there, a dt not above 0 holds it), then keeps the larger of it and
--     swell (HazeSwell.level's, 0..1, held to 0..1; nil or not a number is 0) in haze.Steps steps (state.step, 0..Steps,
--     rounded), so a drop's swell shows on its own timing and never passes the thick haze; true when the step changed.
--     Allocates nothing
--   StadiumHazePlan.density(haze, step) -> number
--     puffs a second per square stud at a step: haze.ThinDensity at 0 to haze.ThickDensity at Steps, linear; a cell's
--     rate is this times its area
--   StadiumHazePlan.transparency(haze, step) -> number
--     a puff's transparency at a step: haze.ThinT at 0 to haze.ThickT at Steps, linear
-- Types: Input (the Kit values read here), PlanInput, Vec3, Cell, Level. Test: studio/club/tests/show/stadium_haze.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumHazePlan. Mirror of studio/club/client/StadiumHazePlan.luau.

-- the generated data's type (ReplicatedStorage.DalbitShared.SeoulShowPlan's), named through typeof so the type is read
-- and the module is never loaded here
export type PlanInput = typeof(require("../DalbitShared/SeoulShowPlan"))

-- the venue's Haze values read here (Kit.ShowVenues.hanmadang.Haze; StadiumHaze reads the rest)
export type Input = {
	Height: number,
	Cells: number,
	Bands: number,
	ThinDensity: number,
	ThickDensity: number,
	ThinT: number,
	ThickT: number,
	Fade: number,
	Steps: number,
}

export type Vec3 = { x: number, y: number, z: number }
export type Cell = { centre: Vec3, size: Vec3, yaw: number, area: number }
export type Level = { level: number, step: number }

local TURN = 2 * math.pi -- radians in a turn
local HALF = 1 / 2 -- the middle of a span

local StadiumHazePlan = {}

function StadiumHazePlan.ring(
	out: { Cell },
	plan: PlanInput,
	n: number,
	r0: number,
	r1: number,
	y: number,
	height: number
)
	local c = plan.Production.Spots.Floor.Centre
	local wedge = TURN / n
	local mid = (r0 + r1) * HALF
	local chord = 2 * r1 * math.sin(wedge * HALF)
	local area = wedge * HALF * (r1 * r1 - r0 * r0)
	for k = 1, n do
		local yaw = (k - HALF) * wedge
		table.insert(out, {
			centre = { x = c.x + mid * math.cos(yaw), y = y, z = -(c.y + mid * math.sin(yaw)) },
			size = { x = r1 - r0, y = height, z = chord },
			yaw = yaw,
			area = area,
		})
	end
end

-- one band's wedges, appended to out
local function band(out: { Cell }, plan: PlanInput, haze: Input, r0: number, r1: number)
	local y = plan.Root.z + plan.Production.Spots.Floor.Z + haze.Height * HALF
	StadiumHazePlan.ring(out, plan, math.floor(haze.Cells), r0, r1, y, haze.Height)
end

function StadiumHazePlan.cells(plan: PlanInput, haze: Input): { Cell }
	local floor = plan.Production.Spots.Floor
	local inner, outer = floor.InnerR, floor.OuterR
	local out: { Cell } = {}
	if not (outer > inner and inner >= 0 and haze.Cells >= 1 and haze.Bands >= 1 and haze.Height > 0) then
		return out
	end
	local bands = math.floor(haze.Bands)
	local depth = (outer - inner) / bands
	for b = 1, bands do
		band(out, plan, haze, inner + (b - 1) * depth, inner + b * depth)
	end
	return out
end

function StadiumHazePlan.target(energy: number?): number
	if energy == nil or energy ~= energy then
		return 0
	end
	return math.clamp(energy, 0, 1)
end

function StadiumHazePlan.tone(out: Vec3, base: Vec3, wash: Vec3?, share: number, steps: number): boolean
	local x, y, z = base.x, base.y, base.z
	if wash ~= nil then
		x, y, z = x + (wash.x - x) * share, y + (wash.y - y) * share, z + (wash.z - z) * share
	end
	x, y, z = math.round(x * steps) / steps, math.round(y * steps) / steps, math.round(z * steps) / steps
	if x == out.x and y == out.y and z == out.z then
		return false
	end
	out.x, out.y, out.z = x, y, z
	return true
end

function StadiumHazePlan.newLevel(): Level
	return { level = 0, step = 0 }
end

function StadiumHazePlan.advance(state: Level, haze: Input, energy: number?, dt: number, swell: number?): boolean
	local goal = StadiumHazePlan.target(energy)
	if haze.Fade <= 0 then
		state.level = goal
	elseif dt > 0 then
		state.level += (goal - state.level) * (1 - math.exp(-dt / haze.Fade))
	end
	local shown = math.max(state.level, StadiumHazePlan.target(swell))
	local step = math.clamp(math.floor(shown * haze.Steps + HALF), 0, haze.Steps)
	if step == state.step then
		return false
	end
	state.step = step
	return true
end

-- a step's share of the way from thin to thick, 0..1
local function share(haze: Input, step: number): number
	return if haze.Steps > 0 then math.clamp(step / haze.Steps, 0, 1) else 0
end

function StadiumHazePlan.density(haze: Input, step: number): number
	local s = share(haze, step)
	return haze.ThinDensity + (haze.ThickDensity - haze.ThinDensity) * s
end

function StadiumHazePlan.transparency(haze: Input, step: number): number
	local s = share(haze, step)
	return haze.ThinT + (haze.ThickT - haze.ThinT) * s
end

return table.freeze(StadiumHazePlan)
