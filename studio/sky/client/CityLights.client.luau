--!strict
-- The city's lights through the day (phase 5d; DECISIONS 5d-5, 5d-28; docs/detail-notes/5d/time-of-day.md section
-- 3), on each client: from ReplicatedStorage.SkySync's City (ContextPlan.CITY, published by
-- ServerScriptService.DalbitSky.Sky) it switches the lit window panels, their people and the feature glows under
-- each of the city's roots by the sky's ClockTime, which SkyCycle sets on this client (so a staff cue and its ease
-- carry the lights). Only Transparency changes, and only here: an off part is fully transparent and shows what is
-- behind it (an off panel its tower's own curtain wall), an on part its own value, read when it is found. The
-- server's parts never change, so the context's snapshot doesn't.
-- Roots (Kit.Atmosphere.Client, on SkySync): Workspace[ContextRoot] (the context) and
-- Workspace[SeoulRoot][SeoulTowers] (the Seoul district's towers, brief 42). CityRoots finds each one on its own,
-- never waiting on it: a root absent at start is warned once and picked up when it appears; a place without it has
-- one idle listener and nothing else. Each root keeps its own floor lines.
-- Floor lines: every panel and person under a root belongs to one, in its tower (the outermost model under the root:
-- a skyline slot, the own tower or a Seoul tower): a panel and its people share the bottom up to float error, so a
-- part joins the tower's line whose bottom is within City.key_step of its own (floor lines are a floor-to-floor
-- apart), whichever way its bottom rounds. A line's key is its tower and its first part's bottom in City.key_step
-- steps; the key's FNV-1a hash, h in 0..1, is the same on every client, so all players see the same floors (a bottom
-- within float error of a half step could key differently on two clients: that line comes on at another time there,
-- its panel and people still together). A line with h below City.on_at_start is lit from golden hour; the rest come
-- on at a ClockTime spread linearly by h across its tower's tier's window (City.Towers; a tower not there, the own
-- tower and every Seoul tower, takes the own window), and go off again at that hour's dawn mirror (SkyLit, from
-- SkySync's Sun), so at sunrise the city goes dark floor by floor in the reverse order, down to the lines lit all
-- day. A panel or person in no tower model is skipped, warned once per root.
-- Features: a part named in City.features is on from that ClockTime to its dawn mirror. Parts are found when their
-- root is found and as they stream in.
-- The night glow (DECISIONS 5d-24): every lit panel's Color blends from its own (Kit.Palette.Glow, read when it is
-- found) toward City.Glow.Color (Context.Finish.NightGlow) as the ClockTime runs from Glow.from to Glow.to (the Blue
-- and Night keys), and back over their dawn mirrors, in Glow.steps steps, so the panels are recoloured only when the
-- step changes. Like Transparency, only on this client.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.CityLights. Mirror of studio/sky/client/CityLights.client.luau
-- in the project folder.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local read = require("./SkyRead")
local SkyLit = require("./SkyLit")
local CityRoots = require("./CityRoots")
local O = N.Other

type ScopeApi = typeof(require(ReplicatedStorage.DalbitShared.Scope))
local Scope = require(ReplicatedStorage:WaitForChild(O.DalbitShared):WaitForChild(O.Scope)) :: ScopeApi

local v = read(ReplicatedStorage:WaitForChild(N.Inst.SkySync))
local city = v.City
local hours = SkyLit(v.Sun)
local mirror, lit, noon = hours.mirror, hours.lit, hours.noon
local PATH_SEPARATOR = "." -- between a root path's names in a warning

-- a root's path from SkySync's names, leaving out (with a warning) a root whose names SkySync lacks, so a missing name
-- never makes a shorter path that would light the wrong folder
local function rootPath(...: string?): CityRoots.Path?
	local path: CityRoots.Path = {}
	for i = 1, select("#", ...) do
		local name = select(i, ...)
		if name == nil then
			warn("CityLights: SkySync lacks a root's name (Kit.Atmosphere.Client); that root's lights stay as built")
			return nil
		end
		table.insert(path, name)
	end
	return table.freeze(path)
end

-- the roots, each a path of child names from Workspace (Kit.Atmosphere.Client's names, on SkySync)
local ROOTS: { CityRoots.Path } = {}
local contextPath, towersPath = rootPath(v.ContextRoot), rootPath(v.SeoulRoot, v.SeoulTowers)
if contextPath ~= nil then
	table.insert(ROOTS, contextPath)
end
if towersPath ~= nil then
	table.insert(ROOTS, towersPath)
end
table.freeze(ROOTS)
local OWN = "own" -- the own tower's window in City.windows (ContextPlan.CITY)
local OFF = 1 -- an off part's Transparency: fully transparent
local LINE_SEPARATOR = "|" -- between a tower's name and its line's bucket in a line key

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
-- a feature or a floor line: the ClockTime it is on from (to its mirror), its parts, whether it is shown on
type Item = { at: number, parts: { BasePart }, on: boolean }
type Line = { bottom: number, item: Item }
-- a root found: its instance, its path's names joined for warnings, and its own floor lines (a tower's name,
-- LINE_SEPARATOR and a City.key_step bucket of the bottom)
type Root = { inst: Instance, label: string, lines: { [string]: { Line } } }
local items: { Item } = {}
local rest: { [BasePart]: number } = {} -- part -> its own Transparency, weak keys
setmetatable(rest, { __mode = "k" })
local glow = city.Glow
local own: { [BasePart]: Color3 } = {} -- lit panel -> its own Color, weak keys
setmetatable(own, { __mode = "k" })
local glowStep: number? = nil -- the night glow's step last applied, 0..glow.steps

-- the night glow's step at ClockTime t (a morning hour by its dusk mirror)
local function stepAt(t: number): number
	local dusk = if t < noon then mirror(t) else t
	return math.round(math.clamp((dusk - glow.from) / (glow.to - glow.from), 0, 1) * glow.steps)
end

local function tint(part: BasePart, step: number)
	part.Color = own[part]:Lerp(glow.Color, step / glow.steps)
end

local function show(part: BasePart, on: boolean)
	part.Transparency = if on then rest[part] else OFF
end

-- a warning said once per reason: the first time a reason comes its message is warned, then it stays quiet
local function sayOnce(): (reason: string, message: string) -> ()
	local said: { [string]: boolean } = {}
	return function(reason: string, message: string)
		if said[reason] == nil then
			said[reason] = true
			warn(message)
		end
	end
end
local sayTowerless = sayOnce() -- by root
local sayWaiting = sayOnce() -- by root

-- the tower a part belongs to: the outermost model under its root
local function towerOf(part: BasePart, root: Instance): Model?
	local tower: Model? = nil
	local node = part.Parent
	while node ~= nil and node ~= root do
		if node:IsA("Model") then
			tower = node
		end
		node = node.Parent
	end
	return tower
end

-- the ClockTime a floor line comes on from
local function lineAt(key: string, tower: Model): number
	local h = hash(key)
	if h < city.on_at_start then
		return -math.huge -- lit from golden hour
	end
	local towerTier = city.Towers[tower.Name]
	local w = city.windows[if towerTier ~= nil then towerTier.tier else OWN]
	if w == nil then
		return -math.huge -- a tier with no window has no lit floors (context_plan.py checks it)
	end
	return w.first + (h - city.on_at_start) / (1 - city.on_at_start) * (w.last - w.first)
end

-- the floor line a panel or a person of `tower` (under root r) with its bottom at `bottom` belongs to, made if it is
-- the first
local function lineItem(r: Root, tower: Model, bottom: number): Item
	local lines = r.lines
	local bucket = math.floor(bottom / city.key_step)
	-- a line within key_step is in this bucket or a neighbour
	local found: Item? = nil
	for b = bucket - 1, bucket + 1 do
		local near = lines[tower.Name .. LINE_SEPARATOR .. b]
		if near ~= nil then
			for _, line in near do
				if math.abs(line.bottom - bottom) <= city.key_step then
					found = line.item
				end
			end
		end
	end
	if found ~= nil then
		return found
	end
	local at = lineAt(tower.Name .. LINE_SEPARATOR .. math.round(bottom / city.key_step), tower)
	local item: Item = { at = at, parts = {}, on = lit(at, Lighting.ClockTime) }
	table.insert(items, item)
	local here = tower.Name .. LINE_SEPARATOR .. bucket
	local list = lines[here]
	if list == nil then
		list = {}
		lines[here] = list
	end
	table.insert(list, { bottom = bottom, item = item })
	return item
end

-- the item a part under root r belongs to, nil for a part that is neither a feature, a panel nor a person
local function itemOf(part: BasePart, r: Root): Item?
	local feature = city.features[part.Name]
	if feature ~= nil then
		local item: Item = { at = feature, parts = {}, on = lit(feature, Lighting.ClockTime) }
		table.insert(items, item)
		return item
	elseif part.Name == city.panel or part.Name == city.person then
		local tower = towerOf(part, r.inst)
		if tower == nil then
			sayTowerless(
				r.label,
				"CityLights: a " .. part.Name .. " part under " .. r.label .. " is in no tower model, left as built"
			)
			return nil
		end
		return lineItem(r, tower, part.Position.Y - part.Size.Y / 2)
	end
	return nil
end

local function add(r: Root, inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local part = inst :: BasePart
	local item = itemOf(part, r)
	if item == nil then
		return
	end
	rest[part] = part.Transparency
	table.insert(item.parts, part)
	show(part, item.on)
	if part.Name == city.panel then
		own[part] = part.Color
		tint(part, if glowStep ~= nil then glowStep else stepAt(Lighting.ClockTime))
	end
end

local function update()
	local t = Lighting.ClockTime
	local step = stepAt(t)
	if step ~= glowStep then
		glowStep = step
		for part in pairs(own) do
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

-- this script's connections end with it
local scope = Scope.new()

-- a root found: its parts now and as they stream in
local function found(inst: Instance, path: CityRoots.Path)
	local r: Root = { inst = inst, label = table.concat(path, PATH_SEPARATOR), lines = {} }
	for _, d in inst:GetDescendants() do
		add(r, d)
	end
	scope:add(inst.DescendantAdded:Connect(function(d: Instance)
		add(r, d)
	end))
end

scope:add(Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update))
CityRoots.watch(workspace :: Instance, ROOTS, {
	find = function(parent: Instance, name: string): Instance?
		return parent:FindFirstChild(name)
	end,
	onChild = function(parent: Instance, fn: (child: Instance) -> ()): () -> ()
		local c = parent.ChildAdded:Connect(fn)
		return function()
			c:Disconnect()
		end
	end,
	nameOf = function(node: Instance): string
		return node.Name
	end,
	found = found,
	waiting = function(path: CityRoots.Path, segment: string)
		sayWaiting(
			table.concat(path, PATH_SEPARATOR),
			"CityLights: no "
				.. segment
				.. " yet for "
				.. table.concat(path, PATH_SEPARATOR)
				.. "; its lights switch when it appears"
		)
	end,
	keep = function(disconnect: () -> ())
		scope:add(disconnect)
	end,
})
scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
