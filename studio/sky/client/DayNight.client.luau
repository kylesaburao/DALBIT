--!strict
-- The outdoor lights and the Sky Garden's day and night sounds on the day (phase 5o; docs/detail-notes/5o-atmos/
-- design.md), on each client, by the sky's ClockTime (set on this client by SkyCycle, so a staff cue and its ease carry
-- them), with the lit rule CityLights uses (SkyLit).
-- Lights: every part tagged DayNight.tag (Kit.dayNight; the district's street lamps, shelter and stalls, the Sky
-- Garden's lanterns, step lights, bollards and uplights, and the shops, signs, lobbies and canopy at an hour that is
-- lit all day) is lit from its hour to that hour's dawn mirror: its
-- DayNight.attribute when set, else the hour of its light's kind (a child named in DayNight.kinds). Lit, its lights
-- are on and a Neon part shows its own finish, read when it is found; off, its lights are off and a Neon part shows
-- DayNight.Off (the dark lens). Sounds: every AudioFader tagged DayNight.tag (SkyGardenSound) whose DayNight.sound
-- attribute is "day" or "night" runs at its own volume, read when it is found, while the sun is up (day) or from
-- sunset to sunrise (night), else 0, easing over its DayNight.fade attribute's seconds when the hour crosses Sun.set or
-- its mirror. Parts and faders are
-- found as they stream in (the district and the garden stream) and dropped as they stream out. Only this client's
-- copies change, so nothing replicates and no snapshot changes.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.DayNight. Mirror of studio/sky/client/DayNight.client.luau in
-- the project folder.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local N = require("./SkyNames")
local read = require("./SkyRead")
local SkyLit = require("./SkyLit")

local v = read(ReplicatedStorage:WaitForChild(N.Inst.SkySync))
local DN = v.DayNight
local hours = SkyLit(v.Sun)
local sunset: number = v.Sun.set
local OFF_MATERIAL = Enum.Material:FromName(DN.Off.Material) :: Enum.Material
local NEON = Enum.Material.Neon

-- ---------------------------------------------------------------- lights
type Neon = { material: Enum.Material, color: Color3, reflectance: number }
type PartItem = { at: number, lights: { Light }, neon: Neon?, on: boolean? }
local parts: { [BasePart]: PartItem } = {}

local function showPart(part: BasePart, item: PartItem, on: boolean)
	item.on = on
	for _, l in item.lights do
		l.Enabled = on
	end
	local neon = item.neon
	if neon ~= nil then
		part.Material = if on then neon.material else OFF_MATERIAL
		part.Color = if on then neon.color else DN.Off.Color
		part.Reflectance = if on then neon.reflectance else DN.Off.Reflectance
	end
end

local function addPart(part: BasePart)
	if parts[part] ~= nil then
		return
	end
	local at = part:GetAttribute(DN.attribute)
	local lights: { Light } = {}
	for _, c in part:GetChildren() do
		if c:IsA("Light") then
			table.insert(lights, c)
			if at == nil then
				at = DN.kinds[c.Name]
			end
		end
	end
	if type(at) ~= "number" then
		warn("DayNight: " .. part:GetFullName() .. " has no " .. DN.attribute .. " and no light of a known kind")
		return
	end
	local item: PartItem = { at = at, lights = lights, on = nil }
	if part.Material == NEON then
		item.neon = { material = part.Material, color = part.Color, reflectance = part.Reflectance }
	end
	parts[part] = item
	showPart(part, item, hours.lit(at, Lighting.ClockTime))
end

-- ---------------------------------------------------------------- sounds
type FaderItem = { day: boolean, level: number, fadeS: number, on: boolean?, tween: Tween? }
local faders: { [AudioFader]: FaderItem } = {}

local function setFader(fader: AudioFader, item: FaderItem, on: boolean, ease: boolean)
	item.on = on
	local running = item.tween
	if running ~= nil then
		running:Cancel()
		item.tween = nil
	end
	local target = if on then item.level else 0
	if ease then
		local tween = TweenService:Create(fader, TweenInfo.new(item.fadeS), { Volume = target })
		item.tween = tween
		tween:Play()
	else
		fader.Volume = target
	end
end

local function addFader(fader: AudioFader)
	if faders[fader] ~= nil then
		return
	end
	local sound = fader:GetAttribute(DN.sound)
	if sound ~= N.DaySound.day and sound ~= N.DaySound.night then
		return -- a tagged fader for neither time: not the day's to play
	end
	local fadeS = fader:GetAttribute(DN.fade)
	local item: FaderItem = {
		day = sound == N.DaySound.day,
		level = fader.Volume,
		fadeS = if type(fadeS) == "number" then fadeS else 0,
		on = nil,
	}
	faders[fader] = item
	-- night is lit from sunset to its mirror, the sunrise
	setFader(fader, item, hours.lit(sunset, Lighting.ClockTime) ~= item.day, false)
end

-- ---------------------------------------------------------------- both
local function add(inst: Instance)
	if inst:IsA("BasePart") then
		addPart(inst)
	elseif inst:IsA("AudioFader") then
		addFader(inst)
	end
end

local function remove(inst: Instance)
	if inst:IsA("BasePart") then
		parts[inst] = nil
	elseif inst:IsA("AudioFader") then
		local item = faders[inst]
		if item ~= nil and item.tween ~= nil then
			item.tween:Cancel()
		end
		faders[inst] = nil
	end
end

local function update()
	local t = Lighting.ClockTime
	for part, item in parts do
		local on = hours.lit(item.at, t)
		if on ~= item.on then
			showPart(part, item, on)
		end
	end
	local night = hours.lit(sunset, t)
	for fader, item in faders do
		local on = night ~= item.day
		if on ~= item.on then
			setFader(fader, item, on, true)
		end
	end
end

for _, inst in CollectionService:GetTagged(DN.tag) do
	add(inst)
end
local connections: { RBXScriptConnection } = {
	CollectionService:GetInstanceAddedSignal(DN.tag):Connect(add),
	CollectionService:GetInstanceRemovedSignal(DN.tag):Connect(remove),
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update),
}
-- this script's connections end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)
)
