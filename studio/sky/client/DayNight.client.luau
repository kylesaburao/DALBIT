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

local read = require(script.Parent:WaitForChild("SkyRead"))
local SkyLit = require(script.Parent:WaitForChild("SkyLit"))

local v = read(ReplicatedStorage:WaitForChild("SkySync"))
local DN = v.DayNight
local hours = SkyLit(v.Sun)
local sunset = v.Sun.set
local OFF_MATERIAL = Enum.Material[DN.Off.Material]
local NEON = Enum.Material.Neon
local DAY, NIGHT = "day", "night" -- a fader's DayNight.sound attribute (Kit.Atmosphere.DayNight)

-- ---------------------------------------------------------------- lights
local parts = {} -- part -> {at, lights = {Light}, neon = {material, color, reflectance} or nil, on}

local function showPart(part, item, on)
	item.on = on
	for _, l in item.lights do
		l.Enabled = on
	end
	if item.neon then
		part.Material = if on then item.neon.material else OFF_MATERIAL
		part.Color = if on then item.neon.color else DN.Off.Color
		part.Reflectance = if on then item.neon.reflectance else DN.Off.Reflectance
	end
end

local function addPart(part)
	if parts[part] or not part:IsA("BasePart") then
		return
	end
	local at = part:GetAttribute(DN.attribute)
	local lights = {}
	for _, c in part:GetChildren() do
		if c:IsA("Light") then
			table.insert(lights, c)
			at = at or DN.kinds[c.Name]
		end
	end
	if type(at) ~= "number" then
		warn("DayNight: " .. part:GetFullName() .. " has no " .. DN.attribute .. " and no light of a known kind")
		return
	end
	local item = { at = at, lights = lights, on = nil }
	if part.Material == NEON then
		item.neon = { material = part.Material, color = part.Color, reflectance = part.Reflectance }
	end
	parts[part] = item
	showPart(part, item, hours.lit(at, Lighting.ClockTime))
end

-- ---------------------------------------------------------------- sounds
local faders = {} -- fader -> {day = whether it plays by day, level = its own volume, on, tween}

local function setFader(fader, item, on, ease)
	item.on = on
	if item.tween then
		item.tween:Cancel()
		item.tween = nil
	end
	local target = if on then item.level else 0
	if ease then
		item.tween = TweenService:Create(fader, TweenInfo.new(item.fadeS), { Volume = target })
		item.tween:Play()
	else
		fader.Volume = target
	end
end

local function addFader(fader)
	if faders[fader] or not fader:IsA("AudioFader") then
		return
	end
	local sound = fader:GetAttribute(DN.sound)
	if sound ~= DAY and sound ~= NIGHT then
		return
	end
	local item = { day = sound == DAY, level = fader.Volume, fadeS = fader:GetAttribute(DN.fade) or 0, on = nil }
	faders[fader] = item
	-- night is lit from sunset to its mirror, the sunrise
	setFader(fader, item, hours.lit(sunset, Lighting.ClockTime) ~= item.day, false)
end

-- ---------------------------------------------------------------- both
local function add(inst)
	if inst:IsA("BasePart") then
		addPart(inst)
	else
		addFader(inst)
	end
end

local function remove(inst)
	parts[inst] = nil
	local item = faders[inst]
	if item and item.tween then
		item.tween:Cancel()
	end
	faders[inst] = nil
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
CollectionService:GetInstanceAddedSignal(DN.tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(DN.tag):Connect(remove)
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update)
