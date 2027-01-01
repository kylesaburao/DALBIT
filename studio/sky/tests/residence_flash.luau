--!strict
-- python3 studio/gates/luau_bundle.py studio/sky/tests/residence_flash.luau kit studio/npc/tests/kit.luau studio/services/ReplicatedStorage/DalbitShared/TowerSound.luau studio/sky/client/SkyProps.luau studio/sky/client/SkyCycle.client.luau
-- Step the actual client through one strike under a held sky and full rain.
local kitSource, kitStubs, towerSource, propsSource, cycleSource = ...
local KitLoad = require("../../npc/tests/kitload")
local Roblox = require("../../club/tests/show/CoordHarnessStadiumRoblox")
local N = require("../client/SkyNames")
local Weather = require("../client/WeatherConfig")
local StormPlan = require("../client/StormPlan")
local Kit = KitLoad.load(kitSource, kitStubs, require("../../build/Plan"))
local env = Roblox.new()
local TowerSound = env.load(towerSource, "TowerSound", {
	Kit = Kit,
	BuildingFrame = require("../../build/BuildingFrame"),
	ResidenceLayout = require("../../build/Build/ResidenceLayout"),
	ResidenceRooms = require("../../build/Build/ResidenceRooms"),
	DataCentreLayout = require("../../build/Build/DataCentreLayout"),
})

local lighting, run = env.service("Lighting"), env.service("RunService")
local camera = env.new("Camera", "Viewer")
env.workspace.CurrentCamera = camera
-- The harness represents Color3s with tagged tables. Keep them atomic in the sky interpolator.
env.globals.type = env.globals.typeof
local now = 0
local function clock(): number
	return now
end
env.workspace.GetServerTimeNow = clock
env.globals.os = { clock = clock }

local A, F = Kit.Atmosphere, Weather.Flash
local golden = A.Keys.Golden
local base = golden.Lighting
local ambient = base.OutdoorAmbient
local tint = env.color(ambient.R, ambient.G, ambient.B)
lighting.Ambient = tint
local sync = env.new("Configuration", N.Inst.SkySync, env.service("ReplicatedStorage"))
local rain = env.new("Configuration", N.Inst.Rain, sync)
rain:SetAttribute(N.Attr.inS, A.Rain.inS)
rain:SetAttribute(N.Attr.outS, A.Rain.outS)
sync:SetAttribute(N.Attr.RainStart, -A.Rain.inS)
local sky: { [string]: any } = table.clone(A.Client)
sky.Sun, sky.Interiors, sky.Rain = A.Sun, A.Interiors, A.Rain
sky.Segments, sky.Keys = {}, {}
for i, segment in A.Segments do
	sky.Segments[tostring(i)] = segment
	sky.Keys[segment.from] = {
		ClockTime = golden.ClockTime,
		Lighting = {
			Brightness = base.Brightness,
			OutdoorAmbient = tint,
			ExposureCompensation = base.ExposureCompensation,
		},
	}
end
sky[N.Attr.CycleStart], sky[N.Attr.HoldAt] = 0, 0
sky[N.Attr.LowerTop] = Kit.Building.y0 + Kit.Plan.Z_LOWER_CEIL
sky[N.Attr.MainEye] = Kit.Building.y0 + Kit.Plan.Z_MAIN + Kit.Plan.AVATAR_H
sky[N.Inst.WeatherWorld] = { StreetTop = Kit.Y0, ReduceMotion = Kit.Motion.ReduceMotion }
sky[N.Attr.FlashAt], sky[N.Attr.FlashStrength] = 0, Weather.Storm.strength.min
local function absent()
	return false
end
env.load('script.Destroying = require("./Destroying")\n' .. cycleSource, "SkyCycle", {
	Destroying = sync.Destroying,
	["../DalbitShared/TowerSound"] = TowerSound,
	SkyNames = N,
	SkyRead = function()
		return sky
	end,
	RainLevel = require("../client/RainLevel"),
	Interior = require("../client/Interior"),
	DryZoneLive = {
		new = function()
			return { bowl = absent }
		end,
	},
	SkyProps = env.load(propsSource, "SkyProps", {}),
	WeatherConfig = Weather,
	StormPlan = StormPlan,
	DawnMist = require("../client/DawnMist"),
	IndoorHaze = require("../client/IndoorHaze"),
	SkyMaskLive = {
		get = function()
			return { ready = absent }
		end,
	},
	Outdoors = require("../client/Outdoors"),
	SkyClock = require("../client/SkyClock"),
})

local home = env.cframe(Kit.GroundHall.siteX, Kit.Residence.GroundY, -Kit.GroundHall.siteY)
local data = env.cframe(Kit.GroundHall.siteX, Kit.DataCentre.WalkY, -Kit.GroundHall.siteY)
local outside = env.cframe(Kit.GroundHall.siteX + Kit.Plan.PLATE, Kit.Residence.GroundY, -Kit.GroundHall.siteY)
local toward = F.Toward.Lighting.OutdoorAmbient
local blue = env.globals.Color3.fromRGB(toward[1], toward[2], toward[3])
local function check(at: number, view: typeof(home), scale: number, label: string)
	local dt = at - now
	now = at
	camera.CFrame = view
	env.fire(run.Heartbeat, dt)
	local weight = StormPlan.envelope(at, F) * sky[N.Attr.FlashStrength] * scale
	local wet = base.Brightness * A.Rain.Scale.Lighting.Brightness
	assert(lighting.Brightness == wet + F.Shift.Lighting.Brightness * weight, label .. " brightness")
	assert(lighting.ExposureCompensation == base.ExposureCompensation + F.exposure * weight, label .. " exposure")
	assert(lighting.OutdoorAmbient == tint:Lerp(blue, weight), label .. " outdoor ambient")
	assert(lighting.Ambient == tint and lighting.ClockTime == golden.ClockTime, label .. " held look")
end
check(F.rise / 2, home, 0, "join inside")
check(F.rise, outside, 1, "peak outside")
check((F.rise + F.second) / 2, home, 0, "enter during decay")
check(F.second + F.rise, data, 1, "restrike in thunder-silent data centre")
env.service("Players").LocalPlayer:SetAttribute(Kit.Motion.ReduceMotion, true)
check(F.second + F.rise * 2, home, 0, "re-enter with reduced motion")
check(F.duration - A.Client.UpdateInterval / 2, outside, F.calmScale, "exit into reduced tail")
check(F.duration, home, 0, "clear immediately at expiry")
print("PASS camera-local residence flashes, rain, data centre, reduced motion, exit and expiry")
