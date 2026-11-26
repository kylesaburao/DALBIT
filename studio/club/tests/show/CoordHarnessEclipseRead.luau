--!strict
-- CoordHarnessEclipseRead: what a player sees of the ECLIPSE harness's rig (CoordHarnessEclipseWorld), read off its
-- Instances after each frame's handlers, never off the pattern slot's resolved frame. Not a suite.
--   CoordHarnessEclipseRead.census(world, Kit) -> Census     the fixtures read, per family, in a fixed order
--   CoordHarnessEclipseRead.read(census, world, frame) -> Shot   one frame's view
--   CoordHarnessEclipseRead.run(h, world, from, to, census, reversed?) -> { Shot }
--       plays frames from..to (RaveMock.play, one at a time, its handlers in connection order or reversed) and reads each
--       after its handlers ran
--   CoordHarnessEclipseRead.samples(census, shots, reduce) -> { Sample }, RecipeCensus
--       the shots in the PlayKit recipe sampler's shape (PlayKitRecipeCoordRules v2's Sample, the recipe implementer's
--       message of 2026-11-25): one for each shot whose view differs from the last kept one
-- A family's character per fixture, as the recipe writes it: "0" dark, "1" lit, "2" lit white. What lit and white are,
-- per family (PlayKitRecipeCoordClient's header):
--   lasers   each engine laser's Beams (the laser model's, census id "<laser id>/<k>"): lit while Enabled and the
--            Transparency's least value is under 1; white when its ColorSequence's colour is Kit.LightColorLed. Its aim
--            is the unit direction Origin to its target in the lens's frame (the target attachment's Position less the
--            Origin's: the fake's frames carry no turn, so this is the laser's own frame)
--   heads    each head's lens SpotLight (its Enabled is the landing light's): lit while Brightness is over 0; white when
--            its Color is Kit.LightColorLed; its level the Brightness (headLevels). beams: its Core or Glow seen (as a laser's beam).
--            headAims: its light's direction in the world, the lens's CFrame turning the light's face
--   strobes  each lens's Light: lit while Enabled (unset reads as Roblox's true) with Brightness over 0
--   pars     each lens's Light (its Enabled is the landing light's, ClubRigPars.landed): lit while Brightness is over 0,
--            the level pars set whichever light carries it; a par's level its Brightness (parLevels)
--   led      the LED wall's panels (each part with a Col attribute): lit while Transparency is under Kit.Detail.LED_DIM
--   landing  the SpotLights lit in ECLIPSE's landing light Folder (LandingLights.folderName) in the workspace; landingForm
--            those of them in the landing form (PlayKitRecipeCoordLanding.formed on Kit.ShowCoord.Landing: shadowed, its Angle or
--            wider), formLights every lit SpotLight
--            in that form there or under the rig (a fixture's own light counts once it takes the form); owned the
--            heads lit with their own light disabled, parsOwned the pars lit so; a recipe Sample's owned is both
--            (PlayKitRecipeCoordLanding: one light a spot, heads and pars)
-- Shot.attrs is the rig's CoordVenue.Attr attributes (the pattern playing as the rig shows it).
local Landing = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLanding")
local LandingLights = require("../../client/Show/Coord/LandingLights")
local RaveRoblox = require("../RaveRoblox")
local VenueNames = require("../../client/VenueNames")
local World = require("./CoordHarnessEclipseWorld")
local BuildNames = require("../../../build/BuildNames")

local CoordHarnessEclipseRead = {}

local data = RaveRoblox.data
local methods = RaveRoblox.methods

-- the families, by the recipe's keys (PlayKitRecipeCoordRules' Fam)
local FAM = table.freeze({ Lasers = "lasers", Heads = "heads", Strobes = "strobes", Led = "led", Pars = "pars" })
local FAMILIES: { string } = table.freeze({ FAM.Lasers, FAM.Heads, FAM.Strobes, FAM.Led, FAM.Pars })
-- a fixture's character: dark, lit, lit white
local CHAR = table.freeze({ Dark = "0", Lit = "1", White = "2" })
-- the classes and properties read
local SPOT, LIGHT = "SpotLight", "Light"
local PROP = table.freeze({
	Enabled = "Enabled",
	Brightness = "Brightness",
	Color = "Color",
	Transparency = "Transparency",
	Position = "Position",
	CFrame = "CFrame",
	Angle = "Angle",
	Shadows = "Shadows",
	Face = "Face",
})
-- a colour channel's tolerance for white (the renderers write Kit's colour, or a lerp ending on it)
local WHITE_EPS = 1e-3
-- the recipe's aim record: a lit beam's direction is kept when it turns more than this many degrees (Rules.AimRecordDeg)
local AIM_RECORD_DEG = 0.1
-- a laser beam's id: its laser's id, the separator and its number
local BEAM_SEP = "/"
local NUMBER = "[%-%d%.e]+"
local DIGITS = "%d+"

export type Census = {
	venue: string,
	ids: { [string]: { string } },
	lasers: { { beam: any, origin: any, target: any } },
	heads: { { lens: any, face: any, number: number, spot: any, core: any, glow: any } },
	strobes: { any },
	pars: { any },
	led: { any },
	white: any,
	dim: number,
	landing: string,
	-- the landing light's form (PlayKitRecipeCoordLanding.form of Kit.ShowCoord.Landing)
	form: Landing.Form,
	-- every SpotLight under the rig at the census (a fixture's own light may take the landing form)
	rigSpots: { any },
}
export type Shot = {
	frame: number,
	t: number,
	attrs: { pattern: string?, stage: number, lead: string?, variant: string? },
	chars: { [string]: string },
	headLevels: { number },
	parLevels: { number },
	headBeams: number,
	-- each head's lens light's direction in the world, by census order (its lens's CFrame turning its light's face)
	headAims: { any },
	aims: { { number } },
	landing: number,
	-- the landing Folder's lit SpotLights in the landing form, and every lit SpotLight in the form under the rig or there
	landingForm: number,
	formLights: number,
	owned: number,
	parsOwned: number,
	-- a trace, never a verdict on the layer: each head's planned pan and tilt this frame, by its manifest index, (CoordVenueHeads' aim on the
	-- intent; nil while it drives none) and its rendered pan and tilt (ClubRig's phi and theta, which its poses carry), by the head's build number
	planned: { [number]: { number } },
	rendered: { { number } },
}
-- the recipe sampler's shape (PlayKitRecipeCoordRules v2)
export type Sample = {
	t: number,
	at: number,
	pattern: string?,
	stage: number,
	lead: string?,
	variant: string?,
	reduce: boolean?,
	fixtures: { [string]: string },
	peaks: string,
	aims: { [string]: { number } },
	heading: { [string]: { number } },
	lights: number,
	pools: number,
	cones: number,
	owned: number,
}
export type RecipeCensus = { venue: string, ids: { [string]: { string } } }

local function prop(o: any, k: string): any
	return data[o].props[k]
end

-- a fake Light is lit: Enabled (unset is Roblox's true) and Brightness over 0
local function lightLit(light: any): boolean
	local enabled, brightness = prop(light, PROP.Enabled), prop(light, PROP.Brightness)
	return enabled ~= false and type(brightness) == "number" and brightness > 0
end

local function isWhite(c: any, white: any): boolean
	return c ~= nil
		and math.abs(c.R - white.R) < WHITE_EPS
		and math.abs(c.G - white.G) < WHITE_EPS
		and math.abs(c.B - white.B) < WHITE_EPS
end

-- a fake NumberSequence's least value (one value, or its keypoints' in its text), 1 when none is set
local function leastOf(seq: any): number
	if seq == nil then
		return 1
	elseif type(seq) == "number" then
		return seq
	elseif seq.value ~= nil then
		return seq.value
	end
	local least = 1
	for n in string.gmatch(seq.text, NUMBER) do
		local v = tonumber(n)
		if v ~= nil then
			least = math.min(least, v)
		end
	end
	return least
end

-- a fake Beam is seen: Enabled with some keypoint of its Transparency under 1
local function beamLit(beam: any): boolean
	return prop(beam, PROP.Enabled) == true and leastOf(prop(beam, PROP.Transparency)) < 1
end

function CoordHarnessEclipseRead.census(world: World.World, Kit: any): Census
	local ids: { [string]: { string } } = {}
	for _, fam in FAMILIES do
		ids[fam] = {}
	end
	local lasers = {}
	for _, l in world.lasers do
		for k, beam in l.beams do
			table.insert(lasers, { beam = beam, origin = l.origin, target = l.targets[k] })
			table.insert(ids[FAM.Lasers], l.id .. BEAM_SEP .. k)
		end
	end
	local heads = {}
	for _, head in world.heads do
		local lens = methods.FindFirstChild(
			methods.FindFirstChild(methods.FindFirstChild(head, BuildNames.Rig.Pan), BuildNames.Rig.Tilt),
			BuildNames.Rig.Lens
		)
		local spot = methods.FindFirstChildOfClass(lens, SPOT)
		table.insert(heads, {
			lens = lens,
			face = world.faceOf(prop(spot, PROP.Face)),
			number = assert(tonumber(string.match(data[head].name, DIGITS) or ""), "a head's build number") :: number,
			spot = spot,
			core = methods.FindFirstChild(lens, BuildNames.Rig.Core),
			glow = methods.FindFirstChild(lens, BuildNames.Rig.Glow),
		})
		table.insert(ids[FAM.Heads], data[head].name)
	end
	local function lamps(lenses: { any }, fam: string): { any }
		local out = {}
		for _, lens in lenses do
			table.insert(out, methods.FindFirstChildWhichIsA(lens, LIGHT))
			table.insert(ids[fam], data[data[lens].parent].name)
		end
		return out
	end
	for _, p in world.ledPanels do
		table.insert(ids[FAM.Led], data[p].name .. BEAM_SEP .. tostring(#ids[FAM.Led] + 1))
	end
	local rigSpots = {}
	for _, d in methods.GetDescendants(world.rig) do
		if data[d].class == SPOT then
			table.insert(rigSpots, d)
		end
	end
	return {
		venue = Kit.ShowVenues.eclipse.Id,
		ids = ids,
		lasers = lasers,
		heads = heads,
		strobes = lamps(world.strobes, FAM.Strobes),
		pars = lamps(world.pars, FAM.Pars),
		led = world.ledPanels,
		white = Kit.LightColorLed,
		dim = Kit.Detail.LED_DIM,
		landing = LandingLights.folderName(VenueNames.Default),
		form = Landing.form(Kit.ShowCoord.Landing),
		rigSpots = rigSpots,
	}
end

-- the lamps' characters (Lights)
local function lampChars(lights: { any }, white: any, into: { string })
	table.clear(into)
	for k, light in lights do
		into[k] = if not lightLit(light)
			then CHAR.Dark
			elseif isWhite(prop(light, PROP.Color), white) then CHAR.White
			else CHAR.Lit
	end
end

-- a lit SpotLight in the landing light's form (the recipe's one definition, PlayKitRecipeCoordLanding.formed)
local function inForm(c: Census, spot: any): boolean
	local angle = prop(spot, PROP.Angle)
	local light =
		{ lit = true, angle = if type(angle) == "number" then angle else 0, shadows = prop(spot, PROP.Shadows) == true }
	return Landing.formed(light, c.form) == nil
end

-- the landing Folder's lit SpotLights, those of them in the landing form, and every lit SpotLight in the form under the
-- rig or in the Folder (wherever a landing light lives)
local function landingLit(c: Census, world: World.World): (number, number, number)
	local folder = methods.FindFirstChild(world.w.ws, c.landing)
	local lit, litForm, form = 0, 0, 0
	if folder ~= nil then
		for _, d in methods.GetDescendants(folder) do
			if data[d].class == SPOT and lightLit(d) then
				lit += 1
				if inForm(c, d) then
					litForm += 1
				end
			end
		end
	end
	form = litForm
	for _, spot in c.rigSpots do
		if lightLit(spot) and inForm(c, spot) then
			form += 1
		end
	end
	return lit, litForm, form
end

function CoordHarnessEclipseRead.read(c: Census, world: World.World, frame: number, t: number): Shot
	local white = c.white
	local laserChars, aims = {}, {}
	for k, e in c.lasers do
		local beam = e.beam
		local lit = beamLit(beam)
		local seq = prop(beam, PROP.Color)
		laserChars[k] = if not lit
			then CHAR.Dark
			elseif seq ~= nil and isWhite(seq.color, white) then CHAR.White
			else CHAR.Lit
		local d = prop(e.target, PROP.Position) - prop(e.origin, PROP.Position)
		local m = d.Magnitude
		aims[k] = if m > 0 then { d.X / m, d.Y / m, d.Z / m } else { 0, 0, 0 }
	end
	local headChars, levels, beams, owned = {}, {}, 0, 0
	local headAims: { any } = {}
	for k, e in c.heads do
		local brightness = prop(e.spot, PROP.Brightness)
		local level = if type(brightness) == "number" then brightness else 0
		levels[k] = level
		headChars[k] = if level <= 0
			then CHAR.Dark
			elseif isWhite(prop(e.spot, PROP.Color), white) then CHAR.White
			else CHAR.Lit
		if beamLit(e.core) or beamLit(e.glow) then
			beams += 1
		end
		local cf = prop(e.lens, PROP.CFrame)
		headAims[k] = if cf ~= nil then cf:VectorToWorldSpace(e.face) else nil
		if level > 0 and prop(e.spot, PROP.Enabled) == false then
			owned += 1
		end
	end
	local strobeChars, parChars, ledChars = {}, {}, {}
	lampChars(c.strobes, white, strobeChars)
	local parLevels, parsOwned = {}, 0
	for k, light in c.pars do
		local brightness = prop(light, PROP.Brightness)
		local level = if type(brightness) == "number" and brightness > 0 then brightness else 0
		parLevels[k] = level
		parChars[k] = if level <= 0
			then CHAR.Dark
			elseif isWhite(prop(light, PROP.Color), white) then CHAR.White
			else CHAR.Lit
		if level > 0 and prop(light, PROP.Enabled) == false then
			parsOwned += 1
		end
	end
	for k, p in c.led do
		local tr = prop(p, PROP.Transparency)
		ledChars[k] = if type(tr) ~= "number" or tr >= c.dim
			then CHAR.Dark
			elseif isWhite(prop(p, PROP.Color), white) then CHAR.White
			else CHAR.Lit
	end
	local planned: { [number]: { number } } = {}
	for n, p in world.taps.planned do
		if p.frame == frame then
			planned[n] = { p.pan, p.tilt }
		end
	end
	local rendered: { { number } } = {}
	local fx = world.taps.fixtures
	if fx ~= nil then
		for _, e in fx.heads do
			rendered[e.index] = { e.phi, e.theta }
		end
	end
	local landing, landingForm, formLights = landingLit(c, world)
	local attrs = data[world.rig].attrs
	local A = world.attr
	return {
		frame = frame,
		t = t,
		attrs = {
			pattern = attrs[A.Pattern],
			stage = attrs[A.Stage] or 0,
			lead = attrs[A.Lead],
			variant = attrs[A.Variant],
		},
		chars = {
			[FAM.Lasers] = table.concat(laserChars),
			[FAM.Heads] = table.concat(headChars),
			[FAM.Strobes] = table.concat(strobeChars),
			[FAM.Pars] = table.concat(parChars),
			[FAM.Led] = table.concat(ledChars),
		},
		headLevels = levels,
		parLevels = parLevels,
		headBeams = beams,
		headAims = headAims,
		aims = aims,
		landing = landing,
		landingForm = landingForm,
		formLights = formLights,
		owned = owned,
		parsOwned = parsOwned,
		planned = planned,
		rendered = rendered,
	}
end

function CoordHarnessEclipseRead.run(
	h: World.Harness,
	world: World.World,
	from: number,
	to: number,
	c: Census,
	reversed: boolean?
): { Shot }
	local shots: { Shot } = {}
	local dt = h.mock.DT
	for f = from, to do
		world.taps.frame = f
		h.mock.play(world.w, f, 1, reversed)
		table.insert(shots, CoordHarnessEclipseRead.read(c, world, f, f * dt))
	end
	return shots
end

-- the heads' peaks: "0" dark, "1" lit at the lowest lit level, "2" lit brighter
local function peaksOf(levels: { number }): string
	local low = math.huge
	for _, v in levels do
		if v > 0 then
			low = math.min(low, v)
		end
	end
	local out = table.create(#levels)
	for k, v in levels do
		out[k] = if v <= 0 then CHAR.Dark elseif v > low + WHITE_EPS then CHAR.White else CHAR.Lit
	end
	return table.concat(out)
end

local function turnedDeg(a: { number }, b: { number }): number
	local dot = math.clamp(a[1] * b[1] + a[2] * b[2] + a[3] * b[3], -1, 1)
	return math.deg(math.acos(dot))
end

function CoordHarnessEclipseRead.samples(c: Census, shots: { Shot }, reduce: boolean): ({ Sample }, RecipeCensus)
	local out: { Sample } = {}
	local lastKey: string? = nil
	local reported: { [number]: { number } } = {}
	local wasLit: { [number]: boolean } = {}
	for _, s in shots do
		local aims: { [string]: { number } } = {}
		local laserChars = s.chars[FAM.Lasers]
		for k, dir in s.aims do
			local lit = string.sub(laserChars, k, k) ~= CHAR.Dark
			local last = reported[k]
			if lit and (not wasLit[k] or last == nil or turnedDeg(last, dir) > AIM_RECORD_DEG) then
				aims[tostring(k)] = dir
				reported[k] = dir
			end
			wasLit[k] = lit
		end
		local peaks = peaksOf(s.headLevels)
		local key = table.concat({
			tostring(s.attrs.pattern),
			tostring(s.attrs.stage),
			tostring(s.attrs.lead),
			tostring(s.attrs.variant),
			laserChars,
			s.chars[FAM.Heads],
			s.chars[FAM.Strobes],
			s.chars[FAM.Led],
			s.chars[FAM.Pars],
			peaks,
			tostring(s.landing),
			tostring(s.owned + s.parsOwned),
		}, BEAM_SEP)
		if key ~= lastKey or next(aims) ~= nil then
			lastKey = key
			table.insert(out, {
				t = s.t,
				at = s.t,
				pattern = s.attrs.pattern,
				stage = s.attrs.stage,
				lead = s.attrs.lead,
				variant = s.attrs.variant,
				reduce = reduce,
				fixtures = table.clone(s.chars),
				peaks = peaks,
				aims = aims,
				heading = {},
				lights = s.formLights,
				pools = 0,
				cones = 0,
				owned = s.owned + s.parsOwned,
			})
		end
	end
	return out, { venue = c.venue, ids = c.ids }
end

CoordHarnessEclipseRead.Fam = FAM
CoordHarnessEclipseRead.Families = FAMILIES
CoordHarnessEclipseRead.Char = CHAR

return table.freeze(CoordHarnessEclipseRead)
