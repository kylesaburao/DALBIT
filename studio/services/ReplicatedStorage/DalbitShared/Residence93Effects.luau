--!strict
-- Local water, heat and moving machine details. Output and power are the
-- server's. Effects exist only while their source is streamed in. Steam,
-- flame and moving parts sleep beyond the house's ambient motion range.
local Kit = require("./Kit")
local Scope = require("./Scope")
local N = require("./Residence93Names")
local Rules = require("./Residence93Rules")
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

-- The shoreline stays fixed for every slab, union and circular face.
-- Vary only a small share of its authored reflection on the house clock.
local SHEEN = 0.06
local function wet(part: BasePart, scope: Scope.Scope, watch: Watch)
	local rest = part.Reflectance
	local phase = part.Position.X
	local function reset()
		part.Reflectance = rest
	end
	scope:add(reset)
	watch(scope, part, function(near)
		if not near then
			reset()
		end
	end, function(now)
		local ripple = math.clamp(math.noise(now / M.RipplePeriod, phase), -1, 1)
		part.Reflectance = math.clamp(rest * (1 + SHEEN * ripple), 0, 1)
	end)
	if part:GetAttribute(A.Steam) == true then
		steam(part, scope, watch, true)
	end
end

local function water(): ParticleEmitter
	local drops = Instance.new("ParticleEmitter")
	drops.Name = EFFECT.Water
	drops.Enabled = false
	drops.Color = ColorSequence.new(RAIN.Color)
	drops.LightInfluence = RAIN.LightInfluence
	return drops
end

local function jet(part: BasePart, scope: Scope.Scope, watch: Watch)
	local source = scope:add(Instance.new("Attachment"))
	source.CFrame = part.CFrame.Rotation:Inverse()
	source.Parent = part
	local drops = water()
	drops.Texture = M.SteamTexture
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Size = NumberSequence.new(EXTENT, EXTENT * 3)
	drops.Speed = NumberRange.new(2, 3)
	drops.SpreadAngle = Vector2.new(18, 18)
	drops.Lifetime = NumberRange.new(0.6)
	drops.Rate = 36
	drops.Transparency = NumberSequence.new(0.15, 0.9)
	drops.Parent = source
	watch(scope, part, function(near)
		drops.Enabled = near
	end, nil)
end

-- A faint, straight stream joins the nozzle to the tray. Bright drops
-- use an unstretched square, so its full visible length is known. Both
-- ends of the centre path stop half a drop inside the stream.
local DROP = 0.04 -- studs, narrower than a single port
local FLOW = 140 -- drops per second shared by all ports on one plate

local function spray(part: BasePart, scope: Scope.Scope, watch: Watch)
	local streams: { Beam } = {}
	local particles: { ParticleEmitter } = {}
	local function point(frame: CFrame): Attachment
		local source = scope:add(Instance.new("Attachment"))
		source.CFrame = frame
		source.Parent = part
		return source
	end
	local function stream(port: Attachment, distance: number)
		local face = port.CFrame
		local thread = scope:add(Instance.new("Beam"))
		thread.Name = EFFECT.Water
		thread.Enabled = false
		thread.Attachment0 = port
		thread.Attachment1 = point(face * CFrame.new(-distance, 0, 0))
		thread.Segments = 1
		thread.Width0, thread.Width1 = DROP / 2, DROP / 4
		thread.FaceCamera = true
		thread.Color = ColorSequence.new(RAIN.Color)
		thread.Transparency = NumberSequence.new(RAIN.Transparency, 1)
		thread.Parent = part
		table.insert(streams, thread)
		local drops = water()
		drops.Texture = RAIN.Texture
		drops.EmissionDirection = Enum.NormalId.Left -- cylinder X points up
		drops.Orientation = Enum.ParticleOrientation.VelocityParallel
		drops.Size = NumberSequence.new(DROP)
		drops.Speed = NumberRange.new(RAIN_SPEED)
		drops.Lifetime = NumberRange.new((distance - DROP) / RAIN_SPEED)
		drops.Transparency = NumberSequence.new(RAIN.Transparency / 2, RAIN.Transparency)
		drops.Parent = point(face * CFrame.new(-DROP / 2, 0, 0))
		table.insert(particles, drops)
	end
	for _, child in part:GetChildren() do
		local distance = child:GetAttribute(A.Fall)
		if child:IsA("Attachment") and type(distance) == "number" and distance > DROP then
			stream(child, distance)
		end
	end
	if #particles == 0 then
		-- Plain saved plates have no inset ports. Fit a ring to the
		-- underside, leaving a radial margin inside the circular face.
		local x = -part.Size.X / 2
		local radius = math.min(part.Size.Y, part.Size.Z) / 3
		local tray = Kit.Residence.GroundY + N.ShowerTray / Kit.DataCentre.MetresPerStud
		local distance = part.Position.Y + x - tray
		if distance <= DROP then
			return
		end
		local ports = 8
		for i = 1, ports do
			local angle = i * 2 * math.pi / ports
			stream(point(CFrame.new(x, radius * math.cos(angle), radius * math.sin(angle))), distance)
		end
	end
	for _, drops in particles do
		drops.Rate = FLOW / #particles
	end
	watch(scope, part, function(near)
		for i, thread in streams do
			thread.Enabled = near
			particles[i].Enabled = near
		end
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
	if type(kind) ~= "string" or Rules.Kinds.device[kind] == nil then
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
		elseif kind == D.Shower then
			spray(part, running, watch)
		elseif kind == D.Jet then
			jet(part, running, watch)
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
