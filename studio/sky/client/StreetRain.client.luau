--!strict
-- The rain at the street (brief 34; docs/detail-notes/b5-features-design.md item 11), on each client: while it rains
-- (RainLevel, the one level) and the camera is below the cloud deck (Outdoors.street on SkySync's WeatherWorld
-- StreetTop), rain falls round the camera and splashes on the ground. Two carriers (RainParts) under a folder of this
-- script's name in the current camera, so nothing replicates: StreetDrop, a WeatherConfig.Street.width square
-- Street.above studs over the camera, its streaks (Kit.Atmosphere.Rain.Streak's look) falling at Street.speed to the
-- ground (WeatherWorld's Ground); StreetSplash, a Street.splashWidth square at the ground under the camera, its small
-- drops (Rain.Drop's texture) rising Street.splashSpeed and fading over Street.splashLife. Each emits its rate per
-- square stud times the level and the street's share, times WeatherConfig.Storm.rainScale while SkySync's Storm is
-- true, and times the rain's share at the camera under the Seoul stadium roof's dry zone (DryZone.cover with
-- Street.dryFade: none under the roof, fading back in past its mouths). The zone is read once, on the first rain, from
-- ReplicatedStorage.DalbitShared's SeoulShowPlan (DryZone.fromPlan; waiting Street.sharedWait seconds for DalbitShared);
-- with no zone in the plan it rains everywhere. The street's grey sky is SkyCycle's. It updates every UpdateInterval
-- seconds.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.StreetRain. Mirror of
-- studio/sky/client/StreetRain.client.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./SkyNames")
local read = require("./SkyRead")
local rainLevel = require("./RainLevel")
local RainParts = require("./RainParts")
local Outdoors = require("./Outdoors")
local WeatherConfig = require("./WeatherConfig")
local DryZone = require("./DryZone")

local STREET, STORM = WeatherConfig.Street, WeatherConfig.Storm
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local v = read(sync)
local world, rain = v[N.Inst.WeatherWorld], v.Rain
local connections: { RBXScriptConnection } = {}

local folder = Instance.new("Folder")
folder.Name = script.Name
folder.Parent = workspace.CurrentCamera
table.insert(
	connections,
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		folder.Parent = workspace.CurrentCamera
	end)
)

-- a carrier at `at` facing `dir` (its emitter flies along it), w square and `depth` thick
local function frame(at: Vector3, dir: Vector3, w: number, depth: number): RainParts.Frame
	return { CFrame = CFrame.lookAt(at, at + dir, Vector3.zAxis), Size = Vector3.new(w, w, depth) }
end

local dropPart, drops =
	RainParts.carrier(folder, frame(Vector3.zero, -Vector3.yAxis, STREET.width, 1), N.Inst.StreetDrop)
RainParts.streaks(drops, rain.Streak)
drops.Speed = NumberRange.new(STREET.speed)

local splashPart, splashes =
	RainParts.carrier(folder, frame(Vector3.zero, Vector3.yAxis, STREET.splashWidth, 0), N.Inst.StreetSplash)
local St = rain.Streak
splashes.Texture = rain.Drop.Texture
splashes.Lifetime = RainParts.range(STREET.splashLife)
splashes.Speed = NumberRange.new(STREET.splashSpeed)
local splashSize = STREET.splashSize
splashes.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, splashSize.min),
	NumberSequenceKeypoint.new(1, splashSize.max),
})
splashes.Transparency = NumberSequence.new(St.Transparency, 1)
splashes.LightInfluence = St.LightInfluence
splashes.Color = ColorSequence.new(St.Color)

-- the Seoul roof's dry zone, once loadDry has read it; nil (rain everywhere) before then or when the plan has none
local dry: DryZone.Zone? = nil
local dryLooked = false

local function loadDry()
	local shared = ReplicatedStorage:WaitForChild(N.Other.DalbitShared, STREET.sharedWait)
	local module = if shared ~= nil then shared:FindFirstChild(N.Other.SeoulShowPlan) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		warn("StreetRain: no " .. N.Other.SeoulShowPlan .. " in " .. N.Other.DalbitShared .. "; rain everywhere")
		return
	end
	local ok, plan = pcall(require, module :: ModuleScript)
	if not ok then
		warn("StreetRain: " .. N.Other.SeoulShowPlan .. " failed to load, so rain everywhere: " .. tostring(plan))
		return
	end
	local zone, why = DryZone.fromPlan(plan)
	if why ~= nil then
		warn("StreetRain: the Seoul roof's dry zone is unusable, so rain everywhere: " .. why)
	end
	dry = zone
end

-- the rain's share at eye under the roof's dry zone; the first call reads the zone (in its own thread, as it may wait)
local function dryShare(eye: Vector3): number
	if not dryLooked then
		dryLooked = true
		task.spawn(loadDry)
	end
	return DryZone.cover(dry, eye.X, eye.Y, eye.Z, STREET.dryFade)
end

local dropArea, splashArea = STREET.width * STREET.width, STREET.splashWidth * STREET.splashWidth
local lastAt = -math.huge
local shown = 0 -- the level times the street's share last shown
local function update()
	if os.clock() - lastAt < v.UpdateInterval then
		return
	end
	lastAt = os.clock()
	local camera = workspace.CurrentCamera
	local r = 0
	if camera ~= nil then
		local eye = camera.CFrame.Position
		local heavy = if sync:GetAttribute(N.Attr.Storm) == true then STORM.rainScale else 1
		r = rainLevel(sync, workspace:GetServerTimeNow()) * Outdoors.street(eye.Y, world.StreetTop, STREET.band) * heavy
		if r > 0 then
			r *= dryShare(eye)
		end
		if r > 0 then
			local top = eye + Vector3.yAxis * STREET.above
			dropPart.CFrame = frame(top, -Vector3.yAxis, STREET.width, 1).CFrame
			drops.Lifetime = NumberRange.new(math.max(0, top.Y - world.Ground) / STREET.speed)
			local ground = Vector3.new(eye.X, world.Ground + STREET.splashLift, eye.Z)
			splashPart.CFrame = frame(ground, Vector3.yAxis, STREET.splashWidth, 0).CFrame
		end
	end
	if r ~= shown then
		shown = r
		drops.Rate = STREET.rate * dropArea * r
		splashes.Rate = STREET.splashRate * splashArea * r
	end
end

if world == nil then
	warn("StreetRain: SkySync has no " .. N.Inst.WeatherWorld .. "; no rain at the street")
else
	table.insert(connections, RunService.Heartbeat:Connect(update))
end

-- this script's connections and carriers end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
		folder:Destroy()
	end)
)
