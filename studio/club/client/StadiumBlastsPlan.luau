--!strict
-- The Seoul 2100 stadium's (한마당 CONVERGENCE) CO2 jets, fog and confetti as plain data (brief 46 item 37): where they
-- stand and how they differ from ECLIPSE's. Pure Luau, no Roblox API and no state: the venue's generated client data
-- (SeoulShowPlan), its Kit values (Kit.ShowVenues.hanmadang.Blasts) and ECLIPSE's ClubBlastsConfig come in; SeoulRoom
-- reads the ids and StadiumBlasts, the runtime glue, the rest. Positions are world studs (SeoulManifest's `world`:
-- X = plan x, Y = Root.z + plan z, Z = -plan y).
--   StadiumBlastsPlan.Names: the folder StadiumBlasts makes and the confetti's one emitter id
--   StadiumBlastsPlan.jetIds(plan) -> { string }
--     every jet's id, a row's BindingKey: the 10 Reveal rows (the stage's rim) and the 8 Haze rows (the pylons' feet),
--     in Azimuth order round the bowl, so a left_right sequence sweeps round it and a mirrored one closes on the far side
--   StadiumBlastsPlan.emitters(plan) -> RoomTypes.EventEmitters
--     SeoulRoom's event rows: Jets the jetIds, Confetti the one id
--   StadiumBlastsPlan.jets(plan, blasts, lift) -> { Nozzle }
--     each jet's id and point in jetIds' order, lift studs over its base: a stage jet on the parapet (blasts.ParapetR
--     from the floor's Centre at its Reveal row's Azimuth, on blasts.ParapetTop), a pylon jet on its Haze row's Position
--     (the cabinet's top). Fog stands at the same points
--   StadiumBlastsPlan.rings(plan) -> { Ring }
--     the Head rows of Names.Group.Ring by radius round the Centre, inside out: each ring's radius and the rows' height
--   StadiumBlastsPlan.co2(config, blasts) -> ClubBlastsConfig.Co2
--     ECLIPSE's jet values with blasts.Co2's Speed, Size, Brightness and LightInfluence
--     (Rate stays ClubBlastsConfig.Co2.Rate)
--   StadiumBlastsPlan.confetti(plan, config, blasts) -> ClubBlastsConfig.Confetti
--     ECLIPSE's confetti values with blasts.Confetti's Size and Fade, and Speed the middle speed (the fall from the
--     lowest ring's emit plane to the floor, over Land seconds) less and plus SpeedSpread of it
--   StadiumBlastsPlan.falls(plan, config, blasts) -> { Fall }
--     the confetti's emit boxes: blasts.Confetti.Wedges wedges (StadiumHazePlan.ring) of BandWidth centred on each ring's
--     radius, config.Depth thick with their underside BelowRing under the ring's height; life Land, and rate Density
--     times the wedge's floor area
--   StadiumBlastsPlan.puffCount(burst, peakBurst, peak, share, puffShare) -> number
--     the puffs one point blows: burst, peakBurst times it on a peak, at share (reduce motion's) and puffShare
--     (blasts.Fog.PuffShare) of that, rounded, at least 1
-- Types: PlanInput, Values, Nozzle, Ring, Fall. Test: studio/club/tests/show/stadium_blasts.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumBlastsPlan. Mirror of studio/club/client/StadiumBlastsPlan.luau.
local ClubBlastsConfig = require("./ClubBlastsConfig")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local StadiumHazePlan = require("./StadiumHazePlan")

export type PlanInput = StadiumHazePlan.PlanInput
export type Vec3 = StadiumHazePlan.Vec3

-- Kit.ShowVenues.hanmadang.Blasts
export type Values = {
	ParapetR: number,
	ParapetTop: number,
	Co2: { Speed: { number }, Size: { number }, Brightness: number, LightInfluence: number },
	Confetti: {
		BandWidth: number,
		Wedges: number,
		BelowRing: number,
		Land: number,
		SpeedSpread: number,
		Size: number,
		Fade: number,
		Density: number,
	},
	Fog: { Size: number, Rate: number, PuffShare: number },
}
export type Nozzle = { id: string, at: Vec3 }
export type Ring = { radius: number, z: number }
export type Fall = { centre: Vec3, size: Vec3, yaw: number, rate: number, life: number }

local HALF = 1 / 2
local MIN_PUFFS = 1

local StadiumBlastsPlan = {}

StadiumBlastsPlan.Names = table.freeze({ Folder = "StadiumBlasts", Confetti = "StadiumConfetti" })

type Row = { BindingKey: string, Azimuth: number, Family: string, Position: Vec3 }

-- the jets' rows in Azimuth order (the binding key settles a tie, so the order is the same on every client)
local function jetRows(plan: PlanInput): { Row }
	local P = plan.Production
	local F = P.Names.Family
	local rows: { Row } = {}
	for _, row in P.Fixtures do
		if row.Family == F.Reveal or row.Family == F.Haze then
			table.insert(rows, row)
		end
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.Azimuth ~= b.Azimuth then
			return a.Azimuth < b.Azimuth
		end
		return a.BindingKey < b.BindingKey
	end)
	return rows
end

function StadiumBlastsPlan.jetIds(plan: PlanInput): { string }
	local ids: { string } = {}
	for _, row in jetRows(plan) do
		table.insert(ids, row.BindingKey)
	end
	return ids
end

function StadiumBlastsPlan.emitters(plan: PlanInput): RoomTypes.EventEmitters
	local F = RoomNames.EventFamily
	return {
		[F.Jets] = StadiumBlastsPlan.jetIds(plan),
		[F.Confetti] = { StadiumBlastsPlan.Names.Confetti },
	}
end

function StadiumBlastsPlan.jets(plan: PlanInput, blasts: Values, lift: number): { Nozzle }
	local P = plan.Production
	local c = P.Spots.Floor.Centre
	local out: { Nozzle } = {}
	for _, row in jetRows(plan) do
		local x, y, z = row.Position.x, row.Position.y, row.Position.z
		if row.Family == P.Names.Family.Reveal then
			local a = math.rad(row.Azimuth)
			x, y = c.x + blasts.ParapetR * math.cos(a), c.y + blasts.ParapetR * math.sin(a)
			z = blasts.ParapetTop
		end
		table.insert(out, { id = row.BindingKey, at = { x = x, y = plan.Root.z + z + lift, z = -y } })
	end
	return out
end

function StadiumBlastsPlan.rings(plan: PlanInput): { Ring }
	local P = plan.Production
	local c = P.Spots.Floor.Centre
	local byStud: { [number]: Ring } = {}
	local out: { Ring } = {}
	for _, row in P.Fixtures do
		if row.Family == P.Names.Family.Head and row.Group == P.Names.Group.Ring then
			local radius = math.sqrt((row.Position.x - c.x) ^ 2 + (row.Position.y - c.y) ^ 2)
			local stud = math.round(radius)
			if byStud[stud] == nil then
				local ring: Ring = { radius = radius, z = row.Position.z }
				byStud[stud] = ring
				table.insert(out, ring)
			end
		end
	end
	table.sort(out, function(a: Ring, b: Ring): boolean
		return a.radius < b.radius
	end)
	return out
end

function StadiumBlastsPlan.co2(config: ClubBlastsConfig.Co2, blasts: Values): ClubBlastsConfig.Co2
	local c = table.clone(config)
	c.Speed, c.Size = blasts.Co2.Speed, blasts.Co2.Size
	c.Brightness = blasts.Co2.Brightness
	c.LightInfluence = blasts.Co2.LightInfluence
	return table.freeze(c)
end

-- the height of a ring's emit plane over the floor
local function fallHeight(plan: PlanInput, ring: Ring, blasts: Values): number
	return ring.z - blasts.Confetti.BelowRing - plan.Production.Spots.Floor.Z
end

function StadiumBlastsPlan.confetti(
	plan: PlanInput,
	config: ClubBlastsConfig.Confetti,
	blasts: Values
): ClubBlastsConfig.Confetti
	local C = blasts.Confetti
	local lowest = math.huge
	for _, ring in StadiumBlastsPlan.rings(plan) do
		lowest = math.min(lowest, fallHeight(plan, ring, blasts))
	end
	local middle = if lowest < math.huge then lowest / C.Land else 0
	local c = table.clone(config)
	c.Size, c.Fade = C.Size, C.Fade
	c.Speed = table.freeze({ middle * (1 - C.SpeedSpread), middle * (1 + C.SpeedSpread) })
	return table.freeze(c)
end

function StadiumBlastsPlan.falls(plan: PlanInput, config: ClubBlastsConfig.Confetti, blasts: Values): { Fall }
	local C = blasts.Confetti
	local out: { Fall } = {}
	for _, ring in StadiumBlastsPlan.rings(plan) do
		local bottom = ring.z - C.BelowRing
		local y = plan.Root.z + bottom + config.Depth * HALF
		local half = C.BandWidth * HALF
		local cells: { StadiumHazePlan.Cell } = {}
		StadiumHazePlan.ring(cells, plan, C.Wedges, ring.radius - half, ring.radius + half, y, config.Depth)
		for _, cell in cells do
			table.insert(
				out,
				{ centre = cell.centre, size = cell.size, yaw = cell.yaw, rate = C.Density * cell.area, life = C.Land }
			)
		end
	end
	return out
end

function StadiumBlastsPlan.puffCount(
	burst: number,
	peakBurst: number,
	peak: boolean,
	share: number,
	puffShare: number
): number
	local count = burst * (if peak then peakBurst else 1) * share * puffShare
	return math.max(MIN_PUFFS, math.round(count))
end

return table.freeze(StadiumBlastsPlan)
