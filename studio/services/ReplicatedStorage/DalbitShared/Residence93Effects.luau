--!strict
-- Local water, heat and moving machine details. Output and power are the
-- server's. Effects exist only while their source is streamed in. Steam,
-- flame and moving parts sleep beyond the house's ambient motion range.
local Kit = require("./Kit")
local Scope = require("./Scope")
local N = require("./Residence93Names")
local M, A, D = Kit.Motion, N.Attr, N.Device
local RAIN = Kit.Atmosphere.Rain.Streak
local FIRE = "Fireplace"
local EFFECT = table.freeze({ Steam = "Mist", Water = "Spray", Flame = "Flame" })
local TURNTABLE = 100 / 3 -- revolutions a minute on a twelve-inch record
local DRUM = 48 -- wash cycle revolutions per minute
local CDJ = TURNTABLE
local RAIN_SPEED = 18 -- studs per second at the rain head
local EXTENT = 0.06 -- studs across a jet bubble at the nozzle

type Step = (time: number) -> ()
export type Watch = (scope: Scope.Scope, part: BasePart, wake: (active: boolean) -> (), step: Step?) -> ()

local function steam(part: BasePart, scope: Scope.Scope, watch: Watch, surface: boolean)
	local mist = scope:add(Instance.new("ParticleEmitter"))
	mist.Name = EFFECT.Steam
	mist.Texture = M.SteamTexture
	mist.Speed = NumberRange.new(M.SteamSpeed)
	mist.Lifetime = NumberRange.new(M.SteamLife)
	mist.Size = NumberSequence.new(M.SteamSize, M.SteamSize * 2)
	mist.Transparency = NumberSequence.new(M.SteamTransparency, 1)
	mist.Rate = M.SteamRate * (if surface then math.max(1, part.Size.X) else 1)
	mist.EmissionDirection = if math.abs(part.CFrame.RightVector.Y) > 0.5
		then Enum.NormalId.Right
		else Enum.NormalId.Top
	mist.Enabled = false
	mist.Parent = part
	watch(scope, part, function(near)
		mist.Enabled = near
	end, nil)
end

local function wet(part: BasePart, scope: Scope.Scope, watch: Watch)
	local rest = part.CFrame
	local swell = part.Size.Y / 4
	local phase = rest.Position.X
	local function reset()
		part.CFrame = rest
	end
	scope:add(reset)
	watch(scope, part, function(near)
		if not near then
			reset()
		end
	end, function(now)
		local ripple = math.sin(now * 2 + phase) + math.sin(now * 3 - phase) / 2
		part.CFrame = rest + Vector3.yAxis * (swell * ripple)
	end)
	if part:GetAttribute(A.Steam) == true then
		steam(part, scope, watch, true)
	end
end

local function spray(part: BasePart, scope: Scope.Scope, watch: Watch, kind: string)
	local rain = kind == D.Shower
	local source = scope:add(Instance.new("Attachment"))
	source.CFrame = part.CFrame.Rotation:Inverse()
	source.Parent = part
	local drops = Instance.new("ParticleEmitter")
	drops.Name = EFFECT.Water
	drops.Enabled = false
	drops.Color = ColorSequence.new(RAIN.Color)
	drops.LightInfluence = RAIN.LightInfluence
	if rain then
		drops.Texture = RAIN.Texture
		drops.EmissionDirection = Enum.NormalId.Left -- Kit shower plate's local X is up
		drops.Orientation = Enum.ParticleOrientation.VelocityParallel
		drops.Squash = NumberSequence.new(RAIN.squash)
		drops.Size = NumberSequence.new(RAIN.size.min / 2)
		drops.Speed = NumberRange.new(RAIN_SPEED)
		drops.Lifetime = NumberRange.new((part.Position.Y - Kit.Residence.GroundY) / RAIN_SPEED)
		drops.Rate = 140
		drops.Transparency = NumberSequence.new(RAIN.Transparency / 2, RAIN.Transparency)
		drops.Parent = part
		scope:add(drops)
	else
		local jet = kind == D.Jet
		drops.Texture = M.SteamTexture
		drops.EmissionDirection = Enum.NormalId.Top
		drops.Size = NumberSequence.new(EXTENT, if jet then EXTENT * 3 else EXTENT)
		drops.Speed = NumberRange.new(2, 3)
		drops.SpreadAngle = Vector2.new(18, 18)
		drops.Lifetime = NumberRange.new(if jet then 0.6 else 0.15)
		drops.Rate = if jet then 36 else 12
		drops.Transparency = NumberSequence.new(0.15, 0.9)
		drops.Parent = source
	end
	watch(scope, part, function(near)
		drops.Enabled = near
	end, nil)
end

local function fire(part: BasePart, scope: Scope.Scope, watch: Watch)
	local light = scope:add(Kit.light(part, FIRE)) :: PointLight
	local flames: { Fire } = {}
	local count = math.max(1, math.ceil(part.Size.X / 2))
	for i = 1, count do
		local source = scope:add(Instance.new("Attachment"))
		source.Name = EFFECT.Flame
		source.Position = Vector3.xAxis * ((i - 0.5) / count - 0.5) * part.Size.X
		source.Parent = part
		local flame = Instance.new("Fire")
		flame.Color = Kit.LightColorEmber
		flame.SecondaryColor = Kit.LightColor
		flame.Heat = 2
		flame.Size = 2
		flame.Parent = source
		table.insert(flames, flame)
	end
	local base = light.Brightness
	local function level()
		local amount = part:GetAttribute(A.Level)
		if type(amount) == "number" then
			base = Kit.Light[FIRE].Brightness * amount
			light.Brightness = base
			for _, flame in flames do
				flame.Size = 2 * amount
			end
		end
	end
	scope:add(part:GetAttributeChangedSignal(A.Level):Connect(level))
	level()
	watch(scope, part, function(near)
		light.Enabled = near
		for _, flame in flames do
			flame.Enabled = near
		end
	end, function(time)
		light.Brightness = base * (1 - M.EmberLightDip * math.abs(math.noise(time * M.EmberLightRate)))
	end)
end

local function spin(part: BasePart, scope: Scope.Scope, watch: Watch, kind: string)
	-- A radial cue on the exposed cylinder cap makes a circular drum's
	-- rotation legible without moving the fixed bezel or dial.
	local radius = math.min(part.Size.Y, part.Size.Z) / 2
	local x = part.Size.X / 2 + Kit.Detail.SEAM_W
	for _, side in { -1, 1 } do
		local a = scope:add(Instance.new("Attachment"))
		local b = scope:add(Instance.new("Attachment"))
		a.Position = Vector3.new(x * side, radius * 0.6, 0)
		b.Position = Vector3.new(x * side, radius * 0.92, 0)
		a.Parent = part
		b.Parent = part
		local line = scope:add(Instance.new("Beam"))
		line.Attachment0, line.Attachment1 = a, b
		line.Color = ColorSequence.new(Kit.LightColor)
		line.Width0, line.Width1 = radius / 16, radius / 16
		line.FaceCamera = true
		line.Parent = part
	end
	local rest = part.CFrame
	local rpm = if kind == D.Laundry then DRUM elseif kind == D.Deck then CDJ else TURNTABLE
	local rate = rpm * 2 * math.pi / 60
	scope:add(function()
		part.CFrame = rest
	end)
	watch(scope, part, function() end, function(time)
		part.CFrame = rest * CFrame.Angles(time * rate, 0, 0)
	end)
end

local function device(part: BasePart, scope: Scope.Scope, watch: Watch)
	local kind = part:GetAttribute(A.Kind)
	if type(kind) ~= "string" then
		return
	end
	local running = Scope.new()
	scope:add(function()
		running:clean()
	end)
	local function power()
		running:clean()
		if part:GetAttribute(A.Active) ~= true then
			return
		end
		if kind == D.Fire then
			fire(part, running, watch)
		elseif kind == D.Jet or kind == D.Bidet or kind == D.Shower then
			spray(part, running, watch, kind)
		elseif kind == D.Wok then
			steam(part, running, watch, false)
			running:add(Kit.light(part, "EmberLight"))
		elseif kind == D.Vinyl or kind == D.Deck or kind == D.Laundry then
			spin(part, running, watch, kind)
		end
	end
	scope:add(part:GetAttributeChangedSignal(A.Active):Connect(power))
	power()
end
return table.freeze({ device = device, water = wet })
