-- The Sky Garden ceiling's night glow (phase 5g; brief 16), on each client: a Script with RunContext Client, cloned
-- into the SkyCeiling model by SkyCeiling.build, which puts Kit.SkyArt's values on the model as attributes.
-- By day the tiles show their day colours in DayMaterial (as built: an unlit ink painting) and the spill lights are
-- off. From WakeAt (the garden's lights' hour, DayNight's) the ceiling wakes over RampS seconds, eased: the NightNeon
-- roles turn NightMaterial (Neon) as it starts and the rest (the darkest inks, near-black) stay DayMaterial, every
-- colour ramps to its night colour, and the spill lights come on; from WakeAt's dawn mirror (SkyLit) it sleeps back
-- the same way, the Neon roles back to DayMaterial and their day colours as the ramp ends. A Neon role ramps from its
-- day colour times its scale (below), never from the full day colour, which would flash white. A ClockTime jump (a
-- staff cue) ramps too, never cuts.
-- The night colours, from the sky's ClockTime: the paper is the drift key for the hour, Dusk at the night's start,
-- Deep at its middle, Predawn at its end (WakeAt to its mirror), eased between them, times NightGain with each
-- channel clamped; ink k is K over that paper at Ink<k>; the indigo keeps its day ratio to the paper; the ochre and
-- the pavilion hold; the moon and the seal take MoonNight and SealNight; the halo is MoonNight over the paper at Halo;
-- a seam is the paper darkened by Seam. Night rain (RainLevel, the sky's shower) dims them by RainDim and draws them
-- RainSoft of the way to the paper at a full shower, and dims the spill with them. Then every night colour is times
-- NightScale (Neon's emissive calibration), the moon's times MoonScale and its halo's times HaloScale. The spill lights are tinted
-- with the night paper and run at their built Brightness times the wake.
-- The garden's own lights (the Lights named in GardenLights anywhere in the Sky Garden outside this model) run at
-- their built Brightness eased to GardenDim of it with the wake, so the ceiling leads; asleep, exactly their built
-- Brightness. DayNight switches the same lights on and off (Enabled) and never sets their Brightness, so the two
-- scripts never write the same property.
-- Cheap: the colours are computed per role (14 of them) each frame, and a role is recoloured only when its colour
-- has moved Recolour (of 255) on some channel since it was last set, its material changes, or a ramp ends (so the
-- day colours come back exactly); then its parts, and the parts that stream in, queue for at most Batch updates a
-- frame, each setting a part's material and colour in one pass. Parts are found by the Tag as they stream in and
-- dropped as they stream out. Only this client's copies change, so nothing replicates.
-- Mirror of studio/context/SkyCeilingGlow.client.luau in the project folder (the template:
-- ServerStorage.DalbitContext.SkyCeilingGlow, disabled).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local model = script.Parent
local garden = model.Parent
local A = model:GetAttributes()
local sky = ReplicatedStorage:WaitForChild("DalbitSky")
local read = require(sky:WaitForChild("SkyRead"))
local SkyLit = require(sky:WaitForChild("SkyLit"))
local rainLevel = require(sky:WaitForChild("RainLevel"))
local sync = ReplicatedStorage:WaitForChild("SkySync")
local sun = read(sync).Sun
local hours = SkyLit(sun)
local WAKE = A.WakeAt
local NIGHT_H = (hours.mirror(WAKE) - WAKE) % sun.day -- the night's length in hours, WakeAt to its mirror
local STEP = A.Recolour / 255
local DAY_MATERIAL = Enum.Material[A.DayMaterial]
local NIGHT_MATERIAL = Enum.Material[A.NightMaterial]
local NIGHT_NEON = {} -- the roles that glow at night
for role in string.gmatch(A.NightNeon, "[^,]+") do
	NIGHT_NEON[role] = true
end
local GARDEN_LIGHT = {} -- the garden's own light kinds, dimmed while the ceiling is awake
for kind in string.gmatch(A.GardenLights, "[^,]+") do
	GARDEN_LIGHT[kind] = true
end
-- each role's night scale: the moon MoonScale, its halo HaloScale (a band between the paper and the disc), the rest
-- NightScale
local NIGHT_SCALE = { Moon = A.MoonScale, Halo = A.HaloScale }
local function nightScale(role)
	return NIGHT_SCALE[role] or A.NightScale
end

-- ---------------------------------------------------------------- colours
local BLACK = Color3.new(0, 0, 0)

local function mix(a, b, s)
	return a:Lerp(b, s)
end

-- c times k on each channel (k a number or a per-channel Color3 ratio), clamped
local function scale(c, k)
	local kr, kg, kb = k, k, k
	if typeof(k) == "Color3" then
		kr, kg, kb = k.R, k.G, k.B
	end
	return Color3.new(math.min(c.R * kr, 1), math.min(c.G * kg, 1), math.min(c.B * kb, 1))
end

local function ease(s)
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

-- the inks, Ink1 (darkest) up to the last Kit.SkyArt names
local INKS = {}
while A["Ink" .. (#INKS + 1)] do
	table.insert(INKS, "Ink" .. (#INKS + 1))
end
local INDIGO_RATIO = Color3.new(A.Indigo.R / A.Paper.R, A.Indigo.G / A.Paper.G, A.Indigo.B / A.Paper.B)

-- every role's colour over a paper, the moon's and seal's given
local function colours(paper, moon, seal)
	local c = {
		Paper = paper, Indigo = scale(paper, INDIGO_RATIO), Ochre = A.Ochre, Pavilion = A.Pavilion, Moon = moon,
		Seal = seal, Halo = mix(paper, moon, A.Halo), Seam = mix(paper, BLACK, A.Seam),
	}
	for _, ink in INKS do
		c[ink] = mix(paper, A.K, A[ink])
	end
	return c
end

local DAY = colours(A.Paper, A.Moon, A.Seal)

-- the night paper at ClockTime t: the drift keys over the night, times NightGain
local function nightPaper(t)
	local f = math.clamp(((t - WAKE) % sun.day) / NIGHT_H, 0, 1)
	local key
	if f < 1 / 2 then
		key = mix(A.Dusk, A.Deep, ease(2 * f))
	else
		key = mix(A.Deep, A.Predawn, ease(2 * f - 1))
	end
	return scale(key, A.NightGain)
end

-- ---------------------------------------------------------------- the parts
local members = {} -- role -> {part = true}
local roleOf = {} -- part -> role
local spills = {} -- carrier -> {light, level (its built Brightness), shown (the level set), color (the tint set)}
local gardenLights = {} -- garden light -> its built Brightness
local gardenShown = nil -- the share of the built Brightness the garden's lights are set to
local target = {} -- role -> the colour its parts are set to (committed)
local material = {} -- role -> the material its parts are set to (committed)
local queue, head, queued = {}, 1, {}

local function enqueue(part)
	if not queued[part] then
		queued[part] = true
		table.insert(queue, part)
	end
end

local function add(inst)
	if not inst:IsA("BasePart") or roleOf[inst] or spills[inst] then
		return
	end
	local light = inst:FindFirstChildWhichIsA("Light")
	if light then
		spills[inst] = { light = light, level = light.Brightness, shown = nil, color = light.Color }
		return
	end
	local role = inst.Name
	if not DAY[role] then
		warn("SkyCeilingGlow: " .. inst:GetFullName() .. " has no role named in Kit.SkyArt")
		return
	end
	roleOf[inst] = role
	members[role] = members[role] or {}
	members[role][inst] = true
	enqueue(inst)
end

local function remove(inst)
	local role = roleOf[inst]
	if role then
		members[role][inst] = nil
		roleOf[inst] = nil
	end
	queued[inst] = nil
	spills[inst] = nil
end

local function moved(a, b)
	return math.abs(a.R - b.R) >= STEP or math.abs(a.G - b.G) >= STEP or math.abs(a.B - b.B) >= STEP
end

-- ---------------------------------------------------------------- each frame
local wake = if hours.lit(WAKE, Lighting.ClockTime) then 1 else 0

local function step(dt)
	local t = Lighting.ClockTime
	local goal = if hours.lit(WAKE, t) then 1 else 0
	-- the frame a ramp ends commits every role exactly, so the day colours come back as built
	local settle = wake ~= goal
	if wake < goal then
		wake = math.min(goal, wake + dt / A.RampS)
	elseif wake > goal then
		wake = math.max(goal, wake - dt / A.RampS)
	end
	settle = settle and wake == goal
	local e = ease(wake)
	local rain = if e > 0 then rainLevel(sync, workspace:GetServerTimeNow()) else 0
	local dim = 1 - A.RainDim * rain
	local paper = nightPaper(t)
	local night = colours(paper, A.MoonNight, A.SealNight)
	-- the roles' colours and materials: commit and queue a role whose colour has moved or whose material changed
	for role, day in DAY do
		local k = nightScale(role)
		local c = scale(scale(mix(night[role], night.Paper, A.RainSoft * rain), dim), k)
		local mat = DAY_MATERIAL
		if NIGHT_NEON[role] and e > 0 then
			mat = NIGHT_MATERIAL
			c = mix(scale(day, k), c, e)
		else
			c = mix(day, c, e)
		end
		if settle or not target[role] or mat ~= material[role] or moved(c, target[role]) then
			target[role], material[role] = c, mat
			for part in members[role] or {} do
				enqueue(part)
			end
		end
	end
	-- at most Batch recolours a frame, each part to its role's latest material and colour
	local n = 0
	while head <= #queue and n < A.Batch do
		local part = queue[head]
		queue[head] = nil
		head += 1
		if queued[part] then
			queued[part] = nil
			local role = roleOf[part]
			if part.Material ~= material[role] then
				part.Material = material[role]
			end
			part.Color = target[role]
			n += 1
		end
	end
	if head > #queue then
		queue, head = {}, 1
	end
	-- the spill: tinted with the night paper, on while the ceiling is awake
	local level = e * dim
	for _, s in spills do
		if s.shown ~= level or moved(paper, s.color) then
			s.shown, s.color = level, paper
			s.light.Enabled = level > 0
			s.light.Brightness = s.level * level
			s.light.Color = paper
		end
	end
	-- the garden's own lights: eased down to GardenDim with the wake
	local share = 1 - (1 - A.GardenDim) * e
	if share ~= gardenShown then
		gardenShown = share
		for light, built in gardenLights do
			light.Brightness = built * share
		end
	end
end

-- a garden light as it streams in: its built Brightness, then the current share
local function addGardenLight(inst)
	if inst:IsA("Light") and GARDEN_LIGHT[inst.Name] and not gardenLights[inst] and not inst:IsDescendantOf(model) then
		gardenLights[inst] = inst.Brightness
		inst.Brightness = inst.Brightness * (gardenShown or 1)
	end
end

for _, inst in garden:GetDescendants() do
	addGardenLight(inst)
end
garden.DescendantAdded:Connect(addGardenLight)
garden.DescendantRemoving:Connect(function(inst)
	gardenLights[inst] = nil
end)

for _, inst in CollectionService:GetTagged(A.Tag) do
	if inst:IsDescendantOf(model) then
		add(inst)
	end
end
CollectionService:GetInstanceAddedSignal(A.Tag):Connect(function(inst)
	if inst:IsDescendantOf(model) then
		add(inst)
	end
end)
CollectionService:GetInstanceRemovedSignal(A.Tag):Connect(remove)
RunService.Heartbeat:Connect(step)
