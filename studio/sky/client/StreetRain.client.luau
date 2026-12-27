--!strict
-- The rain (brief 34; brief 66 answers 21.5 and 21.15; docs/builders/sky-rain.md "The plan" item 3), on each client: one
-- rain everywhere, where the build-time sky mask (SkyMaskLive) says the sky is open, and drops on the glass whose
-- outside faces open sky. Every UpdateInterval seconds, while it rains (RainLevel, the one level) and the mask is read:
--   when the camera has moved (RainPlan.moved), it plans the rain round the camera (RainPlan.plan over the mask's
--   live.maxIn, with WeatherConfig.Street and the fall: straight down leaning Kit.Atmosphere.Rain.Streak.lean toward
--   Kit.windToward, RainPool.fall), takes the wet glass faces within Rain.range of it (live.glassNear, at most
--   Street.glassCap) and puts the streaks, splashes and drops on its pool of carriers (RainPool.reconcile): it reuses
--   each carrier part, setting CFrame, Size and Lifetime only on a show, makes one only past the most it has needed, and hides the
--   rest (Rate 0). Streaks take Rain.Streak's look falling at Street.speed, splashes Rain.Drop's texture rising
--   Street.splashSpeed (RainParts.splashes), drops Rain.Drop's look sliding down the glass (RainParts.drops);
--   each carrier emits its rate at full rain times the level, times WeatherConfig.Storm.rainScale while SkySync's
--   Storm is true.
-- With no mask (the mask's look settled and not ready) no rain falls, warned once; a plan past Street.maxBoxes warns
-- once with how many it dropped. The carriers are parts of their look's name (RainPool.Look) under a folder of this
-- script's name in the current camera, so nothing replicates. The street's grey sky is SkyCycle's.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.StreetRain. Mirror of
-- studio/sky/client/StreetRain.client.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require("../DalbitShared/Kit")
local N = require("./SkyNames")
local RainParts = require("./RainParts")
local RainPlan = require("./RainPlan")
local RainPool = require("./RainPool")
local SkyMaskLive = require("./SkyMaskLive")
local WeatherConfig = require("./WeatherConfig")
local rainLevel = require("./RainLevel")
local read = require("./SkyRead")

local WHO = script.Name
local STREET, STORM = WeatherConfig.Street, WeatherConfig.Storm
local LOOK = RainPool.Look
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local v = read(sync)
local rain = v[N.Inst.Rain]
local St, Dr = rain.Streak, rain.Drop
local live = SkyMaskLive.get()
local connections: { RBXScriptConnection } = {}

local folder = Instance.new("Folder")
folder.Name = WHO
folder.Parent = workspace.CurrentCamera
table.insert(
	connections,
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		folder.Parent = workspace.CurrentCamera
	end)
)

-- the fall: straight down leaning toward the wind's world direction (Kit.windToward)
local function fallOf(): RainPool.Vec3
	local wind: Vector3 = Kit.windToward()
	return RainPool.fall({ X = wind.X, Y = wind.Y, Z = wind.Z }, Kit.Atmosphere.Rain.Streak.lean)
end
local FALL = fallOf()

local SPLASH: RainParts.Splash = { Texture = Dr.Texture, speed = STREET.splashSpeed, size = STREET.splashSize }
local DROP: RainPool.DropFit = { off = Dr.off, depth = Dr.depth, rate = Dr.rate, life = Dr.life }
local NONE: { RainPool.Carrier } = table.freeze({})
-- a made carrier's frame until its show sets its own, in the same update
local PARKED: RainParts.Frame = { CFrame = CFrame.identity, Size = Vector3.one }

-- a pooled carrier: its part, its emitter and the rate at full rain of the carrier it shows (0 while hidden)
type Slot = { part: Part, emitter: ParticleEmitter, rate: number, requested: number? }
local pool = RainPool.new()
local slots: { [RainPool.Look]: { Slot } } = { [LOOK.Streak] = {}, [LOOK.Splash] = {}, [LOOK.Drop] = {} }

local function newSlot(look: RainPool.Look): Slot
	local part, e = RainParts.carrier(folder, PARKED, look)
	if look == LOOK.Streak then
		RainParts.streaks(e, St)
		e.Speed = NumberRange.new(STREET.speed)
	elseif look == LOOK.Splash then
		RainParts.splashes(e, SPLASH, St)
	else
		RainParts.drops(e, Dr)
	end
	return { part = part, emitter = e, rate = 0, requested = nil }
end

local function vector(p: RainPool.Vec3): Vector3
	return Vector3.new(p.X, p.Y, p.Z)
end

local function apply(changes: RainPool.Changes)
	for _, s in changes.make do
		slots[s.look][s.index] = newSlot(s.look)
	end
	for _, s in changes.show do
		local slot, c = slots[s.look][s.index], s.carrier
		slot.part.CFrame = CFrame.fromMatrix(vector(c.center), vector(c.right), vector(c.up))
		slot.part.Size = vector(c.size)
		slot.emitter.Lifetime = NumberRange.new(c.life.min, c.life.max)
		slot.rate = c.rate
	end
	for _, s in changes.hide do
		local slot = slots[s.look][s.index]
		slot.rate = 0
		slot.emitter.Rate = 0
		slot.requested = nil
	end
end

-- every shown carrier's emitter at its rate times f
local function setRates(f: number)
	for look, list in slots do
		for index = 1, pool.shown[look] do
			local slot = list[index]
			local rate = RainPool.changedRate(slot.rate, f, slot.requested)
			if rate ~= nil then
				slot.emitter.Rate = rate
				slot.requested = rate
			end
		end
	end
end

-- SkyMaskLive reads a single immutable mask. Discard geometry when it is unavailable.
local geometry: RainPlan.Cache = {}
local prefix: RainPool.Prefix? = nil
local function discardGeometry()
	geometry.last = nil
	prefix = nil
end
local warnedNoMask, warnedDropped = false, false
-- the rain round camera onto the pool; false when the mask broke during the plan (nothing applied)
local function replan(camera: RainPlan.Vec3): boolean
	local boxes, dropped = RainPlan.plan(camera, live.maxIn, FALL, STREET, geometry)
	if dropped > 0 and not warnedDropped then
		warnedDropped = true
		warn(`{WHO}: the rain's plan dropped {dropped} boxes past WeatherConfig.Street.maxBoxes, the farthest first`)
	end
	local faces = live.glassNear(camera.X, camera.Y, camera.Z, rain.range, STREET.glassCap)
	if not live.ready() then
		discardGeometry()
		return false
	end
	local current = RainPool.prefix(boxes, STREET, prefix)
	prefix = current
	local carriers = if #faces == 0 then current.carriers else table.clone(current.carriers)
	for _, face in faces do
		table.insert(carriers, RainPool.fromFace(face, DROP))
	end
	apply(RainPool.reconcile(pool, carriers))
	return true
end

local lastAt = -math.huge
local lastCamera: RainPlan.Vec3? = nil -- where the shown plan was made; nil while nothing shows
local shown = 0 -- the level times the storm last applied
local function update()
	if os.clock() - lastAt < v.UpdateInterval then
		return
	end
	lastAt = os.clock()
	local camera = workspace.CurrentCamera
	local heavy = if sync:GetAttribute(N.Attr.Storm) == true then STORM.rainScale else 1
	local f = rainLevel(sync, workspace:GetServerTimeNow()) * heavy
	local isReady = live.ready()
	if f > 0 and not isReady and live.settled() and not warnedNoMask then
		warnedNoMask = true
		warn(`{WHO}: no sky mask (SkyMaskLive is not ready), so no rain falls`)
	end
	if camera == nil or f <= 0 or not isReady then
		discardGeometry()
		if lastCamera ~= nil then
			apply(RainPool.reconcile(pool, NONE))
			lastCamera, shown = nil, 0
		end
		return
	end
	local eye = camera.CFrame.Position
	local at: RainPlan.Vec3 = { X = eye.X, Y = eye.Y, Z = eye.Z }
	local planned = false
	if RainPlan.moved(lastCamera, at, STREET) then
		planned = replan(at)
		if planned then
			lastCamera = at
		end
	end
	if planned or f ~= shown then
		shown = f
		setRates(f)
	end
end
table.insert(connections, RunService.Heartbeat:Connect(update))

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
