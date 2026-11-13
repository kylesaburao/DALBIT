--!strict
-- The Sky Garden ceiling's night glow (phase 5g; brief 16), on each client: a Script with RunContext Client, its
-- template stays for the park's glow model, which gets Kit.SkyArt's values as attributes (the lists joined by
-- ListSeparator) and a clone of the recolour queue module (QueueModule, SkyCeilingQueue) beside it. Nothing in the place
-- clones it yet.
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
-- NightScale (Neon's emissive calibration), the moon's times MoonScale and its halo's times HaloScale. The spill
-- lights are tinted with the night paper and run at their built Brightness times the wake.
-- The garden's own lights (the Lights named in GardenLights anywhere in the Sky Garden outside this model) run at
-- their built Brightness eased to GardenDim of it with the wake, so the ceiling leads; asleep, exactly their built
-- Brightness. DayNight switches the same lights on and off (Enabled) and never sets their Brightness, so the two
-- scripts never write the same property.
-- Cheap: the colours are computed per role (14 of them) each frame into tables made once, and a role is recoloured
-- only when its colour has moved Recolour (of 255) on some channel since it was last set, its material changes, or a
-- ramp ends (so the day colours come back exactly); then its parts, and the parts that stream in, join the recolour
-- queue (SkyCeilingQueue: first in, first out by an explicit head and tail, each part in it at most once) and at most
-- Batch of them are updated a frame, each setting a part's material and colour in one pass. Parts are found by the
-- Tag as they stream in and dropped as they stream out (a dropped part still in the queue is skipped when it comes
-- up). Only this client's copies change, so nothing replicates. A tile whose name is no Kit.SkyArt role, or a material
-- name Enum.Material doesn't know, is warned once; with an unknown material the ceiling stays as built.
-- Every connection is disconnected when the script is destroyed.
-- Mirror of studio/context/SkyCeilingGlow.client.luau in the project folder (the template:
-- ServerStorage.DalbitContext.SkyCeilingGlow, disabled).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- the one place this script spells them: the sky's folder and its names table, which names the rest
local SKY_FOLDER = "DalbitSky"
local SKY_NAMES = "SkyNames"
-- the prefix of Kit.SkyArt's ink keys, Ink1 (darkest) up to the last it names
local INK_PREFIX = "Ink"
-- a Color3 channel's steps: Kit.SkyArt.Recolour is counted in them
local RGB_STEPS = 255
-- Deep's place in the night, from Dusk at its start (0) to Predawn at its end (1)
local DEEP_AT = 1 / 2

type SkyNamesT = typeof(require(ReplicatedStorage.DalbitSky.SkyNames))
type SkyReadT = typeof(require(ReplicatedStorage.DalbitSky.SkyRead))
type SkyLitT = typeof(require(ReplicatedStorage.DalbitSky.SkyLit))
type RainLevelT = typeof(require(ReplicatedStorage.DalbitSky.RainLevel))
type QueueT = typeof(require("./SkyCeilingQueue"))

-- the Kit.SkyArt values this script reads, from the model's attributes (the materials by name, the lists joined)
type Art = {
	WakeAt: number,
	RampS: number,
	Recolour: number,
	Batch: number,
	NightGain: number,
	RainDim: number,
	RainSoft: number,
	NightScale: number,
	MoonScale: number,
	HaloScale: number,
	GardenDim: number,
	Halo: number,
	Seam: number,
	Paper: Color3,
	K: Color3,
	Indigo: Color3,
	Ochre: Color3,
	Pavilion: Color3,
	Moon: Color3,
	Seal: Color3,
	Dusk: Color3,
	Deep: Color3,
	Predawn: Color3,
	MoonNight: Color3,
	SealNight: Color3,
	DayMaterial: string,
	NightMaterial: string,
	NightNeon: string,
	GardenLights: string,
	ListSeparator: string,
	Tag: string,
	QueueModule: string,
}

local model = script.Parent :: Instance
local garden = model.Parent :: Instance
local A = model:GetAttributes()

-- an attribute's value as its type; a missing or mistyped one stops the script, naming the model
local function bad(kind: string): never
	error("SkyCeilingGlow: a Kit.SkyArt " .. kind .. " attribute on " .. model:GetFullName() .. " is missing")
end
local function number(v: unknown): number
	if type(v) == "number" then
		return v
	end
	return bad("number")
end
local function colour(v: unknown): Color3
	if typeof(v) == "Color3" then
		return v
	end
	return bad("Color3")
end
local function text(v: unknown): string
	if type(v) == "string" then
		return v
	end
	return bad("string")
end

local ART: Art = {
	WakeAt = number(A.WakeAt),
	RampS = number(A.RampS),
	Recolour = number(A.Recolour),
	Batch = number(A.Batch),
	NightGain = number(A.NightGain),
	RainDim = number(A.RainDim),
	RainSoft = number(A.RainSoft),
	NightScale = number(A.NightScale),
	MoonScale = number(A.MoonScale),
	HaloScale = number(A.HaloScale),
	GardenDim = number(A.GardenDim),
	Halo = number(A.Halo),
	Seam = number(A.Seam),
	Paper = colour(A.Paper),
	K = colour(A.K),
	Indigo = colour(A.Indigo),
	Ochre = colour(A.Ochre),
	Pavilion = colour(A.Pavilion),
	Moon = colour(A.Moon),
	Seal = colour(A.Seal),
	Dusk = colour(A.Dusk),
	Deep = colour(A.Deep),
	Predawn = colour(A.Predawn),
	MoonNight = colour(A.MoonNight),
	SealNight = colour(A.SealNight),
	DayMaterial = text(A.DayMaterial),
	NightMaterial = text(A.NightMaterial),
	NightNeon = text(A.NightNeon),
	GardenLights = text(A.GardenLights),
	ListSeparator = text(A.ListSeparator),
	Tag = text(A.Tag),
	QueueModule = text(A.QueueModule),
}
-- the inks, Ink1 (darkest) up to the last Kit.SkyArt names, each with its coverage over the paper
type Ink = { role: string, cover: number }
local INKS: { Ink } = {}
while A[INK_PREFIX .. #INKS + 1] ~= nil do
	local role = INK_PREFIX .. #INKS + 1
	table.insert(INKS, { role = role, cover = number(A[role]) })
end

local sky = ReplicatedStorage:WaitForChild(SKY_FOLDER)
local N = require(sky:WaitForChild(SKY_NAMES)) :: SkyNamesT
local read = require(sky:WaitForChild(N.Module.SkyRead)) :: SkyReadT
local SkyLit = require(sky:WaitForChild(N.Module.SkyLit)) :: SkyLitT
local rainLevel = require(sky:WaitForChild(N.Module.RainLevel)) :: RainLevelT
local Queue = require(model:WaitForChild(ART.QueueModule)) :: QueueT
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local sun = read(sync).Sun
local hours = SkyLit(sun)
local DAY_LENGTH = sun.day -- hours in the sky's day
if type(DAY_LENGTH) ~= "number" then
	error("SkyCeilingGlow: SkySync's Sun has no day length")
end
local WAKE = ART.WakeAt
local NIGHT_H = (hours.mirror(WAKE) - WAKE) % DAY_LENGTH -- the night's length in hours, WakeAt to its mirror
local STEP = ART.Recolour / RGB_STEPS
local DAY_MATERIAL = Enum.Material:FromName(ART.DayMaterial)
local NIGHT_MATERIAL = Enum.Material:FromName(ART.NightMaterial)
if DAY_MATERIAL == nil or NIGHT_MATERIAL == nil then
	warn("SkyCeilingGlow: no Enum.Material named " .. ART.DayMaterial .. " or " .. ART.NightMaterial .. ", so no glow")
	return
end

-- the members of a list attribute, as a set
local function listSet(list: string): { [string]: boolean }
	local set = {}
	for _, item in string.split(list, ART.ListSeparator) do
		set[item] = true
	end
	return set
end
local NIGHT_NEON = listSet(ART.NightNeon) -- the roles that glow at night
local GARDEN_LIGHT = listSet(ART.GardenLights) -- the garden's own light kinds, dimmed while the ceiling is awake
-- each role's night scale: the moon MoonScale, its halo HaloScale (a band between the paper and the disc), the rest
-- NightScale
local NIGHT_SCALE: { [string]: number } = { Moon = ART.MoonScale, Halo = ART.HaloScale }
local function nightScale(role: string): number
	local k = NIGHT_SCALE[role]
	if k ~= nil then
		return k
	end
	return ART.NightScale
end

-- every warning once, by its key
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] == nil then
		warned[key] = true
		warn("SkyCeilingGlow: " .. message)
	end
end

-- ---------------------------------------------------------------- colours
local BLACK = Color3.new(0, 0, 0)

local function mix(a: Color3, b: Color3, s: number): Color3
	return a:Lerp(b, s)
end

-- c times k on each channel, clamped
local function scale(c: Color3, k: number): Color3
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end

-- c times a per-channel ratio, clamped
local function scaleBy(c: Color3, k: Color3): Color3
	return Color3.new(math.min(c.R * k.R, 1), math.min(c.G * k.G, 1), math.min(c.B * k.B, 1))
end

-- smoothstep on s clamped to 0..1
local function ease(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

local PAPER, INDIGO = ART.Paper, ART.Indigo
local INDIGO_RATIO = Color3.new(INDIGO.R / PAPER.R, INDIGO.G / PAPER.G, INDIGO.B / PAPER.B)

-- every role's colour over a paper, the moon's and seal's given, into c
local function colours(c: { [string]: Color3 }, paper: Color3, moon: Color3, seal: Color3)
	c.Paper = paper
	c.Indigo = scaleBy(paper, INDIGO_RATIO)
	c.Ochre = ART.Ochre
	c.Pavilion = ART.Pavilion
	c.Moon = moon
	c.Seal = seal
	c.Halo = mix(paper, moon, ART.Halo)
	c.Seam = mix(paper, BLACK, ART.Seam)
	for _, ink in INKS do
		c[ink.role] = mix(paper, ART.K, ink.cover)
	end
end

local DAY: { [string]: Color3 } = {}
colours(DAY, PAPER, ART.Moon, ART.Seal)
local night: { [string]: Color3 } = {} -- this frame's night colours, refilled each frame

-- the night paper at ClockTime t: the drift keys over the night, times NightGain
local function nightPaper(t: number): Color3
	local f = math.clamp(((t - WAKE) % DAY_LENGTH) / NIGHT_H, 0, 1)
	local key
	if f < DEEP_AT then
		key = mix(ART.Dusk, ART.Deep, ease(f / DEEP_AT))
	else
		key = mix(ART.Deep, ART.Predawn, ease((f - DEEP_AT) / (1 - DEEP_AT)))
	end
	return scale(key, ART.NightGain)
end

-- ---------------------------------------------------------------- the parts
type Spill = {
	light: Light,
	level: number, -- its built Brightness
	shown: number?, -- the level set
	color: Color3, -- the tint set
}

local members: { [string]: { [BasePart]: boolean } } = {} -- role -> its parts
local roleOf: { [BasePart]: string } = {} -- part -> role
local spills: { [BasePart]: Spill } = {} -- carrier -> its light
local gardenLights: { [Light]: number } = {} -- garden light -> its built Brightness
local gardenShown: number? = nil -- the share of the built Brightness the garden's lights are set to
local target: { [string]: Color3 } = {} -- role -> the colour its parts are set to (committed)
local material: { [string]: Enum.Material } = {} -- role -> the material its parts are set to (committed)
local queue = Queue.new()
local queued: { [BasePart]: boolean } = {} -- the parts waiting in the queue

local function enqueue(part: BasePart)
	if queued[part] == nil then
		queued[part] = true
		Queue.push(queue, part)
	end
end

local function add(inst: Instance)
	if not inst:IsA("BasePart") then
		warnOnce(inst.ClassName, "a tagged " .. inst.ClassName .. " is no part, so it is never recoloured")
		return
	end
	if roleOf[inst] ~= nil or spills[inst] ~= nil then
		return
	end
	local light = inst:FindFirstChildWhichIsA("Light")
	if light ~= nil then
		spills[inst] = { light = light, level = light.Brightness, shown = nil, color = light.Color }
		return
	end
	local role = inst.Name
	local day: Color3? = DAY[role]
	if day == nil then
		warnOnce(role, "a tile named " .. role .. " has no role in Kit.SkyArt, so it keeps its built colour")
		return
	end
	roleOf[inst] = role
	local set = members[role]
	if set == nil then
		set = {}
		members[role] = set
	end
	set[inst] = true
	enqueue(inst)
end

local function remove(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local role = roleOf[inst]
	if role ~= nil then
		members[role][inst] = nil
		roleOf[inst] = nil
	end
	queued[inst] = nil
	spills[inst] = nil
end

local function moved(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) >= STEP or math.abs(a.G - b.G) >= STEP or math.abs(a.B - b.B) >= STEP
end

-- ---------------------------------------------------------------- each frame
local wake = if hours.lit(WAKE, Lighting.ClockTime) then 1 else 0

-- the roles' colours and materials at wake e: commit and queue a role whose colour has moved or whose material
-- changed, or every role when settle (the frame a ramp ends, so the day colours come back as built)
local function stepRoles(e: number, rain: number, dim: number, settle: boolean)
	for role, day in DAY do
		local k = nightScale(role)
		local c = scale(scale(mix(night[role], night.Paper, ART.RainSoft * rain), dim), k)
		local mat = DAY_MATERIAL
		if NIGHT_NEON[role] == true and e > 0 then
			mat = NIGHT_MATERIAL
			c = mix(scale(day, k), c, e)
		else
			c = mix(day, c, e)
		end
		local was: Color3? = target[role]
		if settle or was == nil or mat ~= material[role] or moved(c, was) then
			target[role], material[role] = c, mat
			local set = members[role]
			if set ~= nil then
				for part in set do
					enqueue(part)
				end
			end
		end
	end
end

-- at most Batch recolours a frame, each part to its role's latest material and colour
local function stepQueue()
	local n = 0
	while n < ART.Batch do
		local part = Queue.pop(queue)
		if part == nil then
			return
		end
		if queued[part] == true then
			queued[part] = nil
			local role = roleOf[part]
			if part.Material ~= material[role] then
				part.Material = material[role]
			end
			part.Color = target[role]
			n += 1
		end
	end
end

-- the spill, tinted with the night paper, on at level (the wake, rain-dimmed)
local function stepSpill(level: number, paper: Color3)
	for _, s in spills do
		if s.shown ~= level or moved(paper, s.color) then
			s.shown, s.color = level, paper
			s.light.Enabled = level > 0
			s.light.Brightness = s.level * level
			s.light.Color = paper
		end
	end
end

-- the garden's own lights, eased down to GardenDim with the wake e
local function stepGarden(e: number)
	local share = 1 - (1 - ART.GardenDim) * e
	if share ~= gardenShown then
		gardenShown = share
		for light, built in gardenLights do
			light.Brightness = built * share
		end
	end
end

local function step(dt: number)
	local t = Lighting.ClockTime
	local goal = if hours.lit(WAKE, t) then 1 else 0
	local settle = wake ~= goal
	if wake < goal then
		wake = math.min(goal, wake + dt / ART.RampS)
	elseif wake > goal then
		wake = math.max(goal, wake - dt / ART.RampS)
	end
	settle = settle and wake == goal
	local e = ease(wake)
	local rain = if e > 0 then rainLevel(sync, workspace:GetServerTimeNow()) else 0
	local dim = 1 - ART.RainDim * rain
	local paper = nightPaper(t)
	colours(night, paper, ART.MoonNight, ART.SealNight)
	stepRoles(e, rain, dim, settle)
	stepQueue()
	stepSpill(e * dim, paper)
	stepGarden(e)
end

-- a garden light as it streams in: its built Brightness, then the current share
local function addGardenLight(inst: Instance)
	if not inst:IsA("Light") or GARDEN_LIGHT[inst.Name] ~= true or gardenLights[inst] ~= nil then
		return
	end
	if inst:IsDescendantOf(model) then
		return
	end
	gardenLights[inst] = inst.Brightness
	if gardenShown ~= nil then
		inst.Brightness *= gardenShown
	end
end

local function addTagged(inst: Instance)
	if inst:IsDescendantOf(model) then
		add(inst)
	end
end

-- every connection this script makes, disconnected when it is destroyed
local connections: { RBXScriptConnection } = {}

for _, inst in garden:GetDescendants() do
	addGardenLight(inst)
end
table.insert(connections, garden.DescendantAdded:Connect(addGardenLight))
table.insert(
	connections,
	garden.DescendantRemoving:Connect(function(inst: Instance)
		if inst:IsA("Light") then
			gardenLights[inst] = nil
		end
	end)
)

for _, inst in CollectionService:GetTagged(ART.Tag) do
	addTagged(inst)
end
table.insert(connections, CollectionService:GetInstanceAddedSignal(ART.Tag):Connect(addTagged))
table.insert(connections, CollectionService:GetInstanceRemovedSignal(ART.Tag):Connect(remove))
table.insert(connections, RunService.Heartbeat:Connect(step))
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)
)
