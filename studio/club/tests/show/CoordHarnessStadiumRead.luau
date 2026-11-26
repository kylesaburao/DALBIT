--!strict
-- The stadium coordination harness's reader (brief 85 round 2; not a suite): what a player sees on the world's
-- instances each frame, and nothing else (never the resolved frame, the bus or a module's state).
--   CoordHarnessStadiumRead.census(world) -> Census, after the world's first frame (the cones exist once heads bind):
--     the fixtures read, per family in a fixed order (the recipe sampler's census, PlayKitRecipeCoordRules' Census):
--       lasers  each laser model's beams by number, id "<model name>/<k>" (k from its Attachment1's TargetPrefix); each
--               carries its laser (the model's name, the spec's laser id) and ring (its plan Mount is a ring's Id). A lit
--               beam is one Beam instance Enabled, so a laser's lit beams are its beams in the engine's figure
--       heads   each head's drawn cone (StadiumCones' carrier under workspace's ConesFolder), id the carrier's name (the
--               head's BindingKey); each carries fixture (its manifest fixture id, the spec's head id: SeoulManifest.build)
--               and ring (a ring head: the manifest gives it a ringPhase, the heads StadiumHeadCap counts)
--       strobes each LED bar's lens SurfaceLight, id the bar's model name
--       led     each LED strip run the slot's Led layer holds (CoordVenueLamps.stadiumIndex over the slot's bound ids), one
--               panel per column, id the panel's name
--     and the other LED walls (every built wall the Led and LedBars layers don't hold), the landing light's folder name
--   CoordHarnessStadiumRead.frame(census, world, t) -> Frame: this frame's reading:
--     t the song time; pattern, stage, lead, variant the rig model's CoordVenue.Attr attributes; reduce the local player's
--     reduce motion; per family a lit list (true lit) and a white list (lit in the venue's white: Kit.LightColorLed, for a
--     head as StadiumHeads quantises it to Kit.Detail.BEAM_FADE_STEPS); each lit laser beam's aim (unit, Attachment0 to
--     Attachment1 in its lens's frame: StadiumRings lowers a ring's riders without turning them and the lens never turns,
--     so this is the aim in its ring's frame, brief 85 item 28) and its lens's world position; each lit head's
--     opacity at the lens (1 - its core beam's first Transparency keypoint) and heading (its cone's world direction);
--     each LED panel's level (1 - Transparency / Kit.Detail.LED_DIM); the other walls' mean level each; lights (the
--     landing SpotLights on), pools (cone pools whose quad is on), cones (heads lit), owned 0 (the stadium's)
--   Frame counts: count(list) the trues in a list
local CoordVenueLamps = require("../../client/CoordVenueLamps")
local LandingLights = require("../../client/Show/Coord/LandingLights")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulRoom = require("../../client/SeoulRoom")
local StadiumRigNames = require("../../client/StadiumRigNames")
local BuildNames = require("../../../build/BuildNames")
local CoordHarnessStadiumRoblox = require("./CoordHarnessStadiumRoblox")
local CoordHarnessStadiumWorld = require("./CoordHarnessStadiumWorld")

type Fake = CoordHarnessStadiumRoblox.Fake
type World = CoordHarnessStadiumWorld.World

local R = BuildNames.Rig
local CLASS = table.freeze({ Beam = "Beam", SurfaceLight = "SurfaceLight", SpotLight = "SpotLight" })
-- a colour channel's match to the white (the beams' colours are made from the same numbers, so only rounding differs)
local WHITE_SLACK = 1e-3

export type Family = "lasers" | "heads" | "strobes" | "led"
export type LaserBeam = { id: string, laser: string, beam: Fake, a0: Fake, a1: Fake, lens: Fake, ring: boolean }
export type Head = { id: string, fixture: string, ring: boolean, core: Fake, carrier: Fake, pool: Fake? }
export type Census = {
	venue: string,
	ids: { [string]: { string } },
	lasers: { LaserBeam },
	heads: { Head },
	strobes: { Fake },
	led: { Fake },
	others: { [string]: { Fake } },
	landingFolder: string,
	white: { number },
	headWhite: { number },
	dim: number,
}
export type Frame = {
	t: number,
	pattern: string?,
	stage: number,
	lead: string?,
	variant: string?,
	reduce: boolean,
	lit: { [string]: { boolean } },
	white: { [string]: { boolean } },
	aims: { [number]: { number } },
	lensAt: { [number]: { number } },
	opacity: { [number]: number },
	heading: { [number]: { number } },
	ledLevel: { number },
	others: { [string]: number },
	lights: number,
	pools: number,
	cones: number,
	owned: number,
}

local CoordHarnessStadiumRead = {}

CoordHarnessStadiumRead.Family = table.freeze({
	Lasers = "lasers" :: Family,
	Heads = "heads" :: Family,
	Strobes = "strobes" :: Family,
	Led = "led" :: Family,
})
local FAM = CoordHarnessStadiumRead.Family

local function sortedKeys<T>(t: { [string]: T }): { string }
	local out: { string } = {}
	for k in t do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

local function childrenOf(x: Fake, class: string): { Fake }
	local out: { Fake } = {}
	for _, c in x:GetChildren() do
		if c.ClassName == class then
			table.insert(out, c)
		end
	end
	return out
end

-- the ring Ids the plan's rings carry, for a laser row's Mount
local function ringIds(plan: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, ring in plan.Production.Rings do
		out[ring.Id] = true
	end
	return out
end

local function lasersOf(world: World, ids: { string }): { LaserBeam }
	local rings = ringIds(world.plan)
	local mounts: { [string]: string } = {}
	for _, row in world.plan.Production.Fixtures do
		mounts[row.BindingKey] = row.Mount
	end
	local out: { LaserBeam } = {}
	for _, name in sortedKeys(world.rig.lasers) do
		local lens = world.rig.lasers[name]:FindFirstChild(R.Lens)
		local byK: { [number]: Fake } = {}
		for _, b in childrenOf(lens, CLASS.Beam) do
			local k = tonumber(string.sub(b.Attachment1.Name, #StadiumRigNames.TargetPrefix + 1))
			if k ~= nil then
				byK[k] = b
			end
		end
		for k = 1, world.plan.Production.LaserBeams do
			local b = byK[k]
			if b ~= nil then
				local id = name .. "/" .. k
				table.insert(ids, id)
				table.insert(out, {
					id = id,
					laser = name,
					beam = b,
					a0 = b.Attachment0,
					a1 = b.Attachment1,
					lens = lens,
					ring = rings[mounts[name]] == true,
				})
			end
		end
	end
	return out
end

function CoordHarnessStadiumRead.census(world: World): Census
	local Kit = world.kit
	local ids: { [string]: { string } } = { [FAM.Lasers] = {}, [FAM.Heads] = {}, [FAM.Strobes] = {}, [FAM.Led] = {} }
	local lasers = lasersOf(world, ids[FAM.Lasers])
	local heads: { Head } = {}
	local byKey: { [string]: { id: string, ring: boolean } } = {}
	for _, f in SeoulManifest.build(world.plan, Kit).fixtures do
		byKey[f.bindingKey] = { id = f.id, ring = f.coordinate.ringPhase ~= nil }
	end
	local folder = world.env.workspace:FindFirstChild(StadiumRigNames.ConesFolder)
	assert(folder ~= nil, "CoordHarnessStadiumRead: the cones' folder (the census reads after the first frame)")
	local carriers: { [string]: Fake } = {}
	for _, c in folder:GetChildren() do
		carriers[c.Name] = c
	end
	for _, name in sortedKeys(carriers) do
		local carrier = carriers[name]
		local beams = childrenOf(carrier, CLASS.Beam)
		table.sort(beams, function(a: Fake, b: Fake): boolean
			return a.Width0 < b.Width0
		end)
		local pool = carrier:FindFirstChild(StadiumRigNames.Pool)
		local fixture = byKey[name]
		assert(fixture ~= nil, "CoordHarnessStadiumRead: no manifest head binds " .. name)
		table.insert(
			heads,
			{ id = name, fixture = fixture.id, ring = fixture.ring, core = beams[1], carrier = carrier, pool = pool }
		)
		table.insert(ids[FAM.Heads], name)
	end
	local strobes = {}
	for _, name in sortedKeys(world.rig.bars) do
		table.insert(strobes, world.rig.bars[name]:FindFirstChild(R.Lens):FindFirstChildOfClass(CLASS.SurfaceLight))
		table.insert(ids[FAM.Strobes], name)
	end
	local index = CoordVenueLamps.stadiumIndex(world.show.coord.bound.ids, world.plan)
	local led = {}
	local others: { [string]: { Fake } } = {}
	for _, key in sortedKeys(world.rig.runs) do
		local parts = world.rig.runs[key]
		if index.strips[key] ~= nil then
			for _, p in parts do
				table.insert(led, p)
				table.insert(ids[FAM.Led], p.Name)
			end
		elseif key ~= SeoulRoom.BarDomain then
			others[key] = parts
		end
	end
	local w, steps = Kit.LightColorLed, Kit.Detail.BEAM_FADE_STEPS
	local function stepped(x: number): number
		return math.round(x * steps) / steps
	end
	return {
		venue = world.venueId,
		ids = ids,
		lasers = lasers,
		heads = heads,
		strobes = strobes,
		led = led,
		others = others,
		landingFolder = LandingLights.folderName(world.venueId),
		white = { w.R, w.G, w.B },
		headWhite = { stepped(w.R), stepped(w.G), stepped(w.B) },
		dim = Kit.Detail.LED_DIM,
	}
end

local function isWhite(c: Fake?, white: { number }): boolean
	return c ~= nil
		and math.abs(c.R - white[1]) <= WHITE_SLACK
		and math.abs(c.G - white[2]) <= WHITE_SLACK
		and math.abs(c.B - white[3]) <= WHITE_SLACK
end

local function firstValue(seq: any): any
	return if seq ~= nil and seq.Keypoints ~= nil then seq.Keypoints[1].Value else nil
end

local function unit(v: Fake): { number }
	local m = v.Magnitude
	return if m > 0 then { v.X / m, v.Y / m, v.Z / m } else { 0, 0, 0 }
end

function CoordHarnessStadiumRead.count(list: { boolean }): number
	local n = 0
	for _, on in list do
		n += if on then 1 else 0
	end
	return n
end

local function readLasers(census: Census, f: Frame)
	local lit, white = f.lit[FAM.Lasers], f.white[FAM.Lasers]
	for i, l in census.lasers do
		local on = l.beam.Enabled == true
		lit[i] = on
		white[i] = on and isWhite(firstValue(l.beam.Color), census.white)
		if on then
			f.aims[i] = unit(l.a1.Position - l.a0.Position)
			local at = l.lens.Position
			f.lensAt[i] = { at.X, at.Y, at.Z }
		end
	end
end

local function readHeads(census: Census, f: Frame)
	local lit, white = f.lit[FAM.Heads], f.white[FAM.Heads]
	for i, h in census.heads do
		local on = h.core ~= nil and h.core.Enabled == true
		lit[i] = on
		white[i] = on and isWhite(firstValue(h.core.Color), census.headWhite)
		if on then
			local t = firstValue(h.core.Transparency)
			f.opacity[i] = if type(t) == "number" then 1 - t else 0
			local a0, a1 = h.core.Attachment0, h.core.Attachment1
			f.heading[i] = unit(h.carrier.CFrame:VectorToWorldSpace(a1.Position - a0.Position))
			f.cones += 1
		end
		local pool = h.pool
		if pool ~= nil then
			local quad = pool:FindFirstChildOfClass(CLASS.Beam)
			f.pools += if quad ~= nil and quad.Enabled == true then 1 else 0
		end
	end
end

local function levelOf(part: Fake, dim: number): number
	local t = part.Transparency
	return if type(t) == "number" then math.clamp(1 - t / dim, 0, 1) else 0
end

local function readLeds(census: Census, f: Frame)
	local lit, white = f.lit[FAM.Led], f.white[FAM.Led]
	for i, p in census.led do
		local level = levelOf(p, census.dim)
		f.ledLevel[i] = level
		lit[i] = level > 0
		white[i] = level > 0 and isWhite(p.Color, census.white)
	end
	for key, parts in census.others do
		local sum = 0
		for _, p in parts do
			sum += levelOf(p, census.dim)
		end
		f.others[key] = sum / math.max(#parts, 1)
	end
end

function CoordHarnessStadiumRead.frame(census: Census, world: World, t: number): Frame
	local model = world.rig.model
	local attr = world.modules.CoordVenue.Attr
	local f: Frame = {
		t = t,
		pattern = model:GetAttribute(attr.Pattern),
		stage = model:GetAttribute(attr.Stage) or 0,
		lead = model:GetAttribute(attr.Lead),
		variant = model:GetAttribute(attr.Variant),
		reduce = world.env.service("Players").LocalPlayer:GetAttribute(world.kit.House.ReduceMotion) == true,
		lit = { [FAM.Lasers] = {}, [FAM.Heads] = {}, [FAM.Strobes] = {}, [FAM.Led] = {} },
		white = { [FAM.Lasers] = {}, [FAM.Heads] = {}, [FAM.Strobes] = {}, [FAM.Led] = {} },
		aims = {},
		lensAt = {},
		opacity = {},
		heading = {},
		ledLevel = {},
		others = {},
		lights = 0,
		pools = 0,
		cones = 0,
		owned = 0,
	}
	readLasers(census, f)
	readHeads(census, f)
	for i, light in census.strobes do
		local on = light ~= nil and light.Enabled == true
		f.lit[FAM.Strobes][i] = on
		-- a bar's strobe light is built white and only its Enabled is written (StadiumStrobes), so lit is white
		f.white[FAM.Strobes][i] = on
	end
	readLeds(census, f)
	local landing = world.env.workspace:FindFirstChild(census.landingFolder)
	if landing ~= nil then
		for _, d in landing:GetDescendants() do
			f.lights += if d.ClassName == CLASS.SpotLight and d.Enabled == true then 1 else 0
		end
	end
	return f
end

return table.freeze(CoordHarnessStadiumRead)
