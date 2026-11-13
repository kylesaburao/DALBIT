--!strict
-- The weather sounds' places, published for the clients (brief 34 items 4 to 6; README section 14). The clients'
-- thunder reach, wet footsteps and drone hum need SKY GATE's park's and the street's places, whose plans
-- (ServerStorage.DalbitContext's ContextPlan and SkyGateParkPlan, the park page) only the server reaches, so at start
-- this script publishes ReplicatedStorage.SoundSync.Weather, a Configuration:
--   Areas  ProfileAreas' boxes (the profile's place helper, built from Kit, Plan, ContextPlan, SeoulShowPlan and the
--          park page as the profile server builds them, on the building frame Kit.Building): a Configuration per area,
--          named by the area, with its Order (ProfileAreas tries the boxes in that order, the first holding a point
--          naming it), its Min and Max, and for a framed box its frame (DalbitShared.FrameAttributes: one number
--          attribute per field, so the client tests a point in that frame's plate terms exactly as the server does; no
--          frame attributes: a world box on the site)
--   Hum    the drone hum's points (WeatherSoundRules.humPoints), a Configuration each (WeatherSoundNames.Hum) with its
--          world At: the portal's two open ends, an ear's height (Kit.Detail.SOUND_Z) over the main floor, and the park
--          page's two HUM points on its frame
-- An area ProfileAreas names that WeatherSoundNames.Area doesn't warns: the clients would treat it as outside. With no
-- park page in the context it warns once: no SkyGarden box and no park hum points.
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
type RulesT = typeof(require(ReplicatedStorage.DalbitSound.WeatherSoundRules))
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
local shared = ReplicatedStorage:WaitForChild(P.Shared)
local SeoulShowPlan = require(shared:WaitForChild(Kit.ShowVenues.hanmadang.Plan)) :: SeoulShowPlanT
local profile = ReplicatedStorage:WaitForChild(N.Profile.Folder)
local ProfileAreas = require(profile:WaitForChild(N.Profile.Areas)) :: ProfileAreasT
local Rules = require(sound:WaitForChild(N.Module.Rules)) :: RulesT
local Plan = Kit.Plan
-- the shared frame attributes, by its static path (the server has the place's tree at start), keeping its types
local FrameAttributes = require(ReplicatedStorage.DalbitShared.FrameAttributes)

type Frame = typeof(Kit.Building)
type Point = { X: number, Y: number, Z: number }
-- the park page's part read here: its frame, its visit box and its hum points, in park-local studs
type ParkT = {
	FRAME: Frame,
	BOX: { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number },
	HUM: { { x: number, y: number, z: number } },
}

-- SKY GATE's park page, when the context holds one
local parkPage = context:FindFirstChild(P.SkyGateParkPlan)
local park: ParkT? = if parkPage ~= nil and parkPage:IsA("ModuleScript") then require(parkPage) :: ParkT else nil
if park == nil then
	warn(
		"DalbitSound.WeatherSound: no "
			.. P.SkyGateParkPlan
			.. " in "
			.. P.Context
			.. ", so the SkyGarden area has no box and the park no hum"
	)
end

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
		SeoulShowPlan = SeoulShowPlan,
		park = park,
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
		local f = b.frame
		if f ~= nil then
			FrameAttributes.write(c, f)
		end
		c.Parent = parent
	end
end

-- the drone hum's points, each a Configuration in `parent`
local function publishHum(parent: Instance)
	local points = Rules.humPoints({
		building = Kit.Building,
		Plan = Plan,
		ear = Kit.Detail.SOUND_Z,
		park = park,
		toWorld = BuildingFrame.plateToWorld,
	})
	for name, at in points do
		local c = Instance.new("Configuration")
		c.Name = name
		c:SetAttribute(N.Attr.At, Vector3.new(at[1], at[2], at[3]))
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
