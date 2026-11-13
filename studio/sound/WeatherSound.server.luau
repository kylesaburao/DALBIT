--!strict
-- The weather sounds' places, published for the clients (brief 34 items 4 to 6; README section 14). The clients'
-- thunder reach, wet footsteps and drone hum need the Sky Garden's and the street's places, whose plans
-- (ServerStorage.DalbitContext's ContextPlan and SkyGardenPlan) only the server reaches, so at start this script
-- publishes ReplicatedStorage.SoundSync.Weather, a Configuration:
--   Areas  ProfileAreas' boxes (the profile's place helper, built from Kit, Plan, ContextPlan, SkyGardenPlan and
--          SeoulShowPlan as the profile server builds them, on the building frame Kit.Building): a Configuration per
--          area, named by the area, with its Order (ProfileAreas tries the boxes in that order, the first holding a
--          point naming it), its Min and Max and Building (true: a plate box, Min and Max in plan x, y, z, which the
--          client tests a point against in the plate's terms; false: a world box on the site)
--   Hum    the drone hum's points, a Configuration each (WeatherSoundNames.Hum) with its world At, an ear's height
--          (Kit.Detail.SOUND_Z) over its floor: the portal's two open ends (the City zone's points, plan x midway
--          from Plan.INT_X to Plan.PORTAL_X1, plan y 0 and Plan.PLATE, at Plan.Z_MAIN, through the building frame)
--          and the Sky Garden's south and north guard lines (SkyGardenPlan.GUARD.rect's x middle, its y0 and y1, at
--          SkyGardenPlan.Z, on Kit.world: the site)
-- An area ProfileAreas names that WeatherSoundNames.Area doesn't warns: the clients would treat it as outside.
-- Nothing here changes while the place runs. Script at ServerScriptService.DalbitSound.WeatherSound. Mirror of
-- studio/sound/WeatherSound.server.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type BuildingFrameT = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
type PlaceNamesT = typeof(require(ServerStorage.DalbitBuild.PlaceNames))
type SoundNamesT = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))
type NamesT = typeof(require(ReplicatedStorage.DalbitSound.WeatherSoundNames))
type ProfileAreasT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileAreas))
type ContextPlanT = typeof(require(ServerStorage.DalbitContext.ContextPlan))
type SkyGardenPlanT = typeof(require(ServerStorage.DalbitContext.SkyGardenPlan))
type SeoulShowPlanT = typeof(require(ReplicatedStorage.DalbitShared.SeoulShowPlan))

-- the names this script needs before it has the names tables: the kit's folder and PlaceNames in it (PlaceNames.Build
-- owns the first), and the sound system's client folder with its two names modules (SoundNames.Module.Folder and
-- .Names, WeatherSoundNames.Module.Names)
local BOOT = table.freeze({
	Build = "DalbitBuild",
	PlaceNames = "PlaceNames",
	Sound = "DalbitSound",
	SoundNames = "SoundNames",
	Names = "WeatherSoundNames",
})

local build = ServerStorage:WaitForChild(BOOT.Build)
local P = require(build:WaitForChild(BOOT.PlaceNames)) :: PlaceNamesT
local Kit = require(build:WaitForChild(P.Kit)) :: KitT
local BuildingFrame = require(build:WaitForChild(P.BuildingFrame)) :: BuildingFrameT
local sound = ReplicatedStorage:WaitForChild(BOOT.Sound)
local SN = require(sound:WaitForChild(BOOT.SoundNames)) :: SoundNamesT
local N = require(sound:WaitForChild(BOOT.Names)) :: NamesT
local context = ServerStorage:WaitForChild(P.Context)
local ContextPlan = require(context:WaitForChild(N.ContextPlan)) :: ContextPlanT
local SkyGardenPlan = require(context:WaitForChild(P.SkyGardenPlan)) :: SkyGardenPlanT
local shared = ReplicatedStorage:WaitForChild(P.Shared)
local SeoulShowPlan = require(shared:WaitForChild(Kit.ShowVenues.hanmadang.Plan)) :: SeoulShowPlanT
local profile = ReplicatedStorage:WaitForChild(N.Profile.Folder)
local ProfileAreas = require(profile:WaitForChild(N.Profile.Areas)) :: ProfileAreasT
local Plan = Kit.Plan

type Point = { X: number, Y: number, Z: number }

local function vector(p: Point): Vector3
	return Vector3.new(p.X, p.Y, p.Z)
end

local function configuration(name: string, parent: Instance?): Configuration
	local c = Instance.new("Configuration")
	c.Name = name
	c.Parent = parent
	return c
end

-- ProfileAreas' boxes, each a Configuration in `parent`
local function publishAreas(parent: Instance)
	local clubMin, clubMax = Kit.clubPlate()
	local umbraMin, umbraMax = Kit.umbraPlate()
	local boxes = ProfileAreas.boxes({
		frame = Kit.Building,
		world = Kit.world,
		club = { min = clubMin, max = clubMax },
		umbra = { min = umbraMin, max = umbraMax },
		Plan = Plan,
		ContextPlan = ContextPlan,
		SkyGardenPlan = SkyGardenPlan,
		SeoulShowPlan = SeoulShowPlan,
	})
	local known: { [string]: boolean } = {}
	for _, area in N.Area do
		known[tostring(area)] = true
	end
	for i, b in boxes do
		local area = tostring(b.area)
		if known[area] == nil then
			warn(
				"DalbitSound.WeatherSound: ProfileAreas' area "
					.. area
					.. " isn't in WeatherSoundNames.Area; the weather sounds treat it as outside"
			)
		end
		local c = Instance.new("Configuration")
		c.Name = area
		c:SetAttribute(N.Attr.Order, i)
		c:SetAttribute(N.Attr.Min, vector(b.min))
		c:SetAttribute(N.Attr.Max, vector(b.max))
		c:SetAttribute(N.Attr.Building, b.building)
		c.Parent = parent
	end
end

-- the drone hum's points, each a Configuration in `parent`
local function publishHum(parent: Instance)
	local ear = Kit.Detail.SOUND_Z
	local portalX = (Plan.INT_X + Plan.PORTAL_X1) / 2
	local guard = SkyGardenPlan.GUARD.rect
	local gardenX = (guard[1] + guard[3]) / 2
	local points: { [string]: Vector3 } = {
		[N.Hum.PortalSouth] = BuildingFrame.toWorld(Kit.Building, portalX, 0, Plan.Z_MAIN + ear),
		[N.Hum.PortalNorth] = BuildingFrame.toWorld(Kit.Building, portalX, Plan.PLATE, Plan.Z_MAIN + ear),
		[N.Hum.GardenSouth] = Kit.world(gardenX, guard[2], SkyGardenPlan.Z + ear),
		[N.Hum.GardenNorth] = Kit.world(gardenX, guard[4], SkyGardenPlan.Z + ear),
	}
	for name, at in points do
		local c = Instance.new("Configuration")
		c.Name = name
		c:SetAttribute(N.Attr.At, at)
		c.Parent = parent
	end
end

local sync = ReplicatedStorage:WaitForChild(SN.Inst.SoundSync)
local old = sync:FindFirstChild(N.Inst.Weather)
if old ~= nil then
	old:Destroy()
end
local weather = configuration(N.Inst.Weather, nil)
publishAreas(configuration(N.Inst.Areas, weather))
publishHum(configuration(N.Inst.Hum, weather))
weather.Parent = sync
