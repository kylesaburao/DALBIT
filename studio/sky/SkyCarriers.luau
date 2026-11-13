--!strict
-- The cloud deck's carriers (phase 5d; docs/detail-notes/5d/time-of-day.md section 5), for
-- ServerScriptService.DalbitSky.Sky to publish on SkySync's Clouds: each bank's world CFrame (its look vector the way
-- its puffs drift, so a Front emitter's particles fly that way), Size and Rate, which
-- ReplicatedStorage.DalbitSky.Weather turns into invisible emitter parts on each client. Works on Kit, Plan and
-- ContextPlan as passed in; Roblox datatypes only (CFrame, Vector3, Random), no instances.
--   SkyCarriers.clouds(Kit, Plan, CP) -> { Carrier }
--     the cloud deck's banks: a CP.CLOUDS.grid square of cells round the plate's centre, each a box from the deck's
--     base to its top (half the largest puff inside both), its look vector along Kit.Atmosphere.Wind (the puffs'
--     drift, the site's: Kit.world's, the wind a compass bearing), its Rate jittered by CP.CLOUDS.rate_jitter with a
--     Random seeded by CP.CLOUDS.seed.
-- ModuleScript at ServerScriptService.DalbitSky.SkyCarriers. Mirror of studio/sky/SkyCarriers.luau in the project
-- folder. Tested offline by studio/sky/tests/carriers.luau.
local ServerStorage = game:GetService("ServerStorage")

-- the modules passed in, typed from their fixed places (types only; Sky requires them)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanApi = typeof(require(ServerStorage.DalbitBuild.Plan))
type ContextPlanApi = typeof(require(ServerStorage.DalbitContext.ContextPlan))

local SkyCarriers = {}

export type Carrier = {
	CFrame: CFrame,
	Size: Vector3,
	Rate: number,
}

-- the site's frame (Kit.world's): the way the wind blows, level, and straight down
type Frames = { wind: Vector3, down: Vector3 }

local function frames(Kit: KitApi): Frames
	local origin: Vector3 = Kit.world(0, 0, 0)
	local function siteDir(x: number, y: number, z: number): Vector3
		return (Kit.world(x, y, z) - origin).Unit
	end
	local toward = math.rad(Kit.Atmosphere.Wind.toward)
	return {
		wind = siteDir(math.sin(toward), math.cos(toward), 0), -- the way the wind blows, level
		down = siteDir(0, 0, -1),
	}
end

-- a carrier's frame at world `pos`: its look vector along `dir` (so a Front emitter's particles fly that way), its
-- right vector along `along` made square to it; a carrier's Size is (along, square to both, along dir)
local function frame(pos: Vector3, dir: Vector3, along: Vector3): CFrame
	local right = (along - dir * along:Dot(dir)).Unit
	return CFrame.fromMatrix(pos, right, (-dir):Cross(right), -dir)
end

function SkyCarriers.clouds(Kit: KitApi, Plan: PlanApi, CP: ContextPlanApi): { Carrier }
	local f = frames(Kit)
	local C = CP.CLOUDS
	local out: { Carrier } = {}
	-- the puffs' centres stay half the largest puff inside the deck as seen
	local zTop, zBase = C.top - C.size.max / 2, C.base + C.size.max / 2
	local rng = Random.new(C.seed)
	local half = Plan.PLATE / 2
	for i = 1, C.grid do
		for j = 1, C.grid do
			local x = half + (i - (C.grid + 1) / 2) * C.cell
			local y = half + (j - (C.grid + 1) / 2) * C.cell
			table.insert(out, {
				CFrame = frame(Kit.world(x, y, (zTop + zBase) / 2), f.wind, f.down:Cross(f.wind)),
				Size = Vector3.new(C.cell, zTop - zBase, C.cell),
				Rate = C.rate * (1 + C.rate_jitter * (2 * rng:NextNumber() - 1)),
			})
		end
	end
	return out
end

return table.freeze(SkyCarriers)
