-- The Sky Garden ceiling's night glow (phase 5g; brief 16), on each client: a Script with RunContext Client, cloned
-- into the SkyCeiling model by SkyCeiling.build, which puts Kit.SkyArt's values on the model as attributes.
-- By day the tiles show their day colours (as built) and the spill lights are off; Neon glows a little regardless, so
-- by day the ceiling reads as a lit painting. From WakeAt (the garden's lights' hour, DayNight's) the ceiling wakes
-- over RampS seconds, eased, to its night colours, and the spill lights come on; from WakeAt's dawn mirror (SkyLit)
-- it sleeps back the same way. A ClockTime jump (a staff cue) ramps too, never cuts.
-- The night colours, from the sky's ClockTime: the paper is the drift key for the hour, Dusk at the night's start,
-- Deep at its middle, Predawn at its end (WakeAt to its mirror), eased between them, times NightGain with each
-- channel clamped; ink k is K over that paper at Ink<k>; the indigo keeps its day ratio to the paper; the ochre and
-- the pavilion hold; the moon and the seal take MoonNight and SealNight; the halo is MoonNight over the paper at Halo;
-- a seam is the paper darkened by Seam. Night rain (RainLevel, the sky's shower) dims them by RainDim and draws them
-- RainSoft of the way to the paper at a full shower, and dims the spill with them. The spill lights are tinted with
-- the night paper and run at their built Brightness times the wake.
-- Cheap: the colours are computed per role (14 of them) each frame, and a role is recoloured only when its colour
-- has moved Recolour (of 255) on some channel since it was last set, or when a ramp ends (so the day colours come
-- back exactly); then its parts, and the parts that stream in, queue for at most Batch recolours a frame. Parts are
-- found by the Tag as they stream in and dropped as they stream out. Only this client's copies change, so nothing
-- replicates.
-- Mirror of studio/context/SkyCeilingGlow.client.luau in the project folder (the template:
-- ServerStorage.DalbitContext.SkyCeilingGlow, disabled).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local model = script.Parent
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
local target = {} -- role -> the colour its parts are set to (committed)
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
	-- the roles' colours: commit and queue a role whose colour has moved
	for role, day in DAY do
		local c = scale(mix(night[role], night.Paper, A.RainSoft * rain), dim)
		c = mix(day, c, e)
		if settle or not target[role] or moved(c, target[role]) then
			target[role] = c
			for part in members[role] or {} do
				enqueue(part)
			end
		end
	end
	-- at most Batch recolours a frame, each part to its role's latest colour
	local n = 0
	while head <= #queue and n < A.Batch do
		local part = queue[head]
		queue[head] = nil
		head += 1
		if queued[part] then
			queued[part] = nil
			part.Color = target[roleOf[part]]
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
end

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
