-- The city's lights through the day (phase 5d; DECISIONS 5d-5, 5d-28; docs/detail-notes/5d/time-of-day.md section
-- 3), on each client: from ReplicatedStorage.SkySync's City (ContextPlan.CITY, published by
-- ServerScriptService.DalbitSky.Sky) it switches the context's lit window panels, their people and the feature
-- glows by the sky's ClockTime, which SkyCycle sets on this client (so a staff cue and its ease carry the lights).
-- Only Transparency changes, and only here: an off part is fully transparent and shows what is behind it (an off
-- panel its tower's own curtain wall), an on part its own value, read when it is found. The server's parts never
-- change, so the context's snapshot doesn't.
-- Floor lines: every panel and person under Workspace[ContextRoot] belongs to one, in its tower (the outermost model
-- under the context folder: a skyline slot or the own tower): a panel and its people share the bottom up to float
-- error, so a part joins the tower's line whose bottom is within City.key_step of its own (floor lines are a
-- floor-to-floor apart), whichever way its bottom rounds. A line's key is its tower and its first part's bottom in
-- City.key_step steps; the key's FNV-1a hash, h in 0..1, is the same on every client, so all players see the same
-- floors (a bottom within float error of a half step could key differently on two clients: that line comes on at
-- another time there, its panel and people still together). A line with h below City.on_at_start is lit from golden
-- hour; the rest come on at a ClockTime spread linearly by h across its tower's tier's window (City.Towers; a tower
-- not there is the own tower), and go off again at that hour's dawn mirror (SkySync's Sun: rise + set - it), so at
-- sunrise the city goes dark floor by floor in the reverse order, down to the lines lit all day.
-- Features: a part named in City.features is on from that ClockTime to its dawn mirror. Parts are found at start and
-- as they stream in.
-- The night glow (DECISIONS 5d-24): every lit panel's Color blends from its own (Kit.Palette.Glow, read when it is
-- found) toward City.Glow.Color (Context.Finish.NightGlow) as the ClockTime runs from Glow.from to Glow.to (the Blue
-- and Night keys), and back over their dawn mirrors, in Glow.steps steps, so the panels are recoloured only when the
-- step changes. Like Transparency, only on this client.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.CityLights. Mirror of studio/sky/CityLights.client.luau
-- in the project folder.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local read = require(script.Parent:WaitForChild("SkyRead"))

local v = read(ReplicatedStorage:WaitForChild("SkySync"))
local city = v.City
local sun = v.Sun
-- the dawn hour matching dusk hour t (an always-lit line's -inf mirrors to +inf: lit all day)
local function mirror(t)
	return sun.rise + sun.set - t
end
local noon = (sun.rise + sun.set) / 2
local root = workspace:WaitForChild(v.ContextRoot)
local OWN = "own" -- the own tower's window in City.windows (ContextPlan.CITY)
local OFF = 1 -- an off part's Transparency: fully transparent

-- ---------------------------------------------------------------- the hash
local FNV_BASIS = 2166136261 -- the 32-bit FNV-1a offset basis (the hash's definition)
-- its prime, 16777619, is 2^24 + 403: multiplied in two parts so every step stays exact in a double
local FNV_SHIFT, FNV_LOW = 24, 403
local RANGE = 2 ^ 32 -- the hash's range: 32 bits

local function hash(s: string): number
	local h = FNV_BASIS
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		h = (bit32.lshift(h, FNV_SHIFT) + h * FNV_LOW) % RANGE
	end
	return h / RANGE
end

-- ---------------------------------------------------------------- the parts
local items = {} -- {at = the ClockTime it is on from (to its mirror), parts = {part}, on = whether it is shown on}
local lines = {} -- tower name .. "|" .. a City.key_step bucket of the bottom -> {{bottom, item}} of its floor lines
local rest = setmetatable({}, { __mode = "k" }) -- part -> its own Transparency
local glow = city.Glow
local own = setmetatable({}, { __mode = "k" }) -- lit panel -> its own Color
local glowStep = nil -- the night glow's step last applied, 0..glow.steps

-- whether something on from dusk hour `at` is lit at ClockTime t: from `at` through midnight to its dawn mirror
local function lit(at, t)
	return t >= at or t < mirror(at)
end

-- the night glow's step at ClockTime t (a morning hour by its dusk mirror)
local function stepAt(t)
	local dusk = if t < noon then mirror(t) else t
	return math.round(math.clamp((dusk - glow.from) / (glow.to - glow.from), 0, 1) * glow.steps)
end

local function tint(part, step)
	part.Color = own[part]:Lerp(glow.Color, step / glow.steps)
end

local function show(part, on)
	part.Transparency = if on then rest[part] else OFF
end

-- the tower a part belongs to: the outermost model under the context folder
local function towerOf(part)
	local tower, node = nil, part.Parent
	while node and node ~= root do
		if node:IsA("Model") then
			tower = node
		end
		node = node.Parent
	end
	return tower
end

-- the ClockTime a floor line comes on from
local function lineAt(key, tower)
	local h = hash(key)
	if h < city.on_at_start then
		return -math.huge -- lit from golden hour
	end
	local towerTier = city.Towers[tower.Name]
	local w = city.windows[if towerTier then towerTier.tier else OWN]
	if not w then
		return -math.huge -- a tier with no window has no lit floors (context_plan.py checks it)
	end
	return w.first + (h - city.on_at_start) / (1 - city.on_at_start) * (w.last - w.first)
end

local function add(part)
	if not part:IsA("BasePart") then
		return
	end
	local item
	local feature = city.features[part.Name]
	if feature then
		item = { at = feature, parts = {}, on = lit(feature, Lighting.ClockTime) }
		table.insert(items, item)
	elseif part.Name == city.panel or part.Name == city.person then
		local tower = towerOf(part)
		if not tower then
			return
		end
		local bottom = part.Position.Y - part.Size.Y / 2
		local bucket = math.floor(bottom / city.key_step)
		-- a line within key_step is in this bucket or a neighbour
		for b = bucket - 1, bucket + 1 do
			for _, line in lines[tower.Name .. "|" .. b] or {} do
				if math.abs(line.bottom - bottom) <= city.key_step then
					item = line.item
				end
			end
		end
		if not item then
			local at = lineAt(tower.Name .. "|" .. math.round(bottom / city.key_step), tower)
			item = { at = at, parts = {}, on = lit(at, Lighting.ClockTime) }
			table.insert(items, item)
			local here = tower.Name .. "|" .. bucket
			lines[here] = lines[here] or {}
			table.insert(lines[here], { bottom = bottom, item = item })
		end
	else
		return
	end
	rest[part] = part.Transparency
	table.insert(item.parts, part)
	show(part, item.on)
	if part.Name == city.panel then
		own[part] = part.Color
		tint(part, glowStep or stepAt(Lighting.ClockTime))
	end
end

local function update()
	local t = Lighting.ClockTime
	local step = stepAt(t)
	if step ~= glowStep then
		glowStep = step
		for part in own do
			tint(part, step)
		end
	end
	for _, item in items do
		local on = lit(item.at, t)
		if on ~= item.on then
			item.on = on
			for _, part in item.parts do
				show(part, on)
			end
		end
	end
end

for _, d in root:GetDescendants() do
	add(d)
end
root.DescendantAdded:Connect(add)
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update)
