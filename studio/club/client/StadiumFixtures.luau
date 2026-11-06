--!strict
-- The stadium rig's drum washes and haze cabinets on the show's frame (brief 46 item 41), for VenueRigSession. Thin Roblox
-- glue over VenueLevel, with no state beyond each handle's. Both are bound by their fixture model's Name (the plan rows'
-- BindingKey, SeoulRoom.keys) through the session's RigWatch, as they stream in and out.
--   StadiumFixtures.new(deps) -> Fixtures
--     deps.venueId, deps.venue  the venue's id and entry: its Show.Families' Wash and Haze switches (either off: that family
--                               stays as built, unbound) and its Rave.Haze values
--     deps.keys                 the rows' keys (SeoulRoom.keys)
--     deps.watch                the session's RigWatch
--     deps.accents              each room accent's colour
--     deps.washRange            a lit wash's light Range (VenueBeams' washRange); nil keeps the built one, warned once
--     deps.warn                 Roblox's warn
--     A wash: its model's part named BuildNames.Rig.Lens and that lens's SpotLight (Kit.light's ClubPar, built off). A
--     cabinet: the ParticleEmitter named BuildNames.Rig.Haze on a part of its model (the Outlet; built off)
--   StadiumFixtures.write(f, frame, wash, level, calm)
--     this frame, ECLIPSE's rules (ClubRigPars.pars, RaveRigHaze):
--       - each wash at VenueLevel.breath of level, low under reduce motion or with no room row (BASELINE), over
--         Kit.Detail.HALO_GLOW_MIN: the lens's Transparency Kit.Detail.LED_DIM * (1 - breath) in the colour wash (the frame's
--         VenueColours wash, read here and not kept), its light on, Brightness Kit.Light.ClubPar.Brightness * breath,
--         Range deps.washRange;
--       - each cabinet on, Rate VenueLevel.hazeRate of the frame's energy (Rave.Haze's Burst and Base, Kit.Detail.HAZE_LIFE),
--         Brightness its built one * Rave.Haze.Glow * breath, LightEmission Rave.Haze.Emission, its colour Kit.LightColorLed
--         toned Rave.Haze.Tone toward frame.accent. Its shape, life, drift and size stay as built.
--     Warned once each: a family with no fixture bound at its first write, and a wash with no light then
--   StadiumFixtures.rest(f): every bound wash and cabinet back at the values it had when bound (off, as built). A fixture
--     that leaves goes back too, so one that returns is bound at its built values
--   StadiumFixtures.counts(f) -> (washes, cabinets): those bound
-- State: each handle's own; the module holds none. Nothing it sets replicates. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumFixtures. Mirror of studio/club/client/StadiumFixtures.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render.luau (its header has the sources).
local ClubWarn = require("./ClubWarn")
local RigWatch = require("./RigWatch")
local ShowTypes = require("./Show/ShowTypes")
local VenueLevel = require("./VenueLevel")
local VenueShow = require("./VenueShow")
local BuildNames = require("../DalbitShared/BuildNames")
local Kit = require("../DalbitShared/Kit")

local MODULE = "StadiumFixtures"
local LENS, EMITTER = BuildNames.Rig.Lens, BuildNames.Rig.Haze

-- the venue entry's fields read here (a Kit.ShowVenues entry's)
type Venue = {
	Show: { Families: { Wash: boolean?, Haze: boolean? } },
	Rave: { Haze: { Burst: number, Base: number, Glow: number, Emission: number, Tone: number } },
}
export type Deps = {
	venueId: string,
	venue: Venue,
	keys: { washes: { string }, cabinets: { string } },
	watch: RigWatch.Watch,
	accents: { [string]: Color3 },
	washRange: number?,
	warn: (message: string) -> (),
}
-- a wash's light and its built values
type WashLight = { light: SpotLight, enabled: boolean, brightness: number, color: Color3, range: number }
-- a wash's lens and its built values
type Wash = { lens: BasePart, transparency: number, color: Color3, lit: WashLight? }
-- a cabinet's emitter and its built values
type Cabinet = {
	e: ParticleEmitter,
	enabled: boolean,
	rate: number,
	color: ColorSequence,
	brightness: number,
	emission: number,
	tone: ColorSequence?,
}
export type Fixtures = {
	deps: Deps,
	washKeys: { [string]: boolean },
	cabinetKeys: { [string]: boolean },
	washes: { [BasePart]: Wash },
	cabinets: { [ParticleEmitter]: Cabinet },
	tones: { [string]: ColorSequence? },
	warnOnce: ClubWarn.Warner,
	written: boolean,
}

local StadiumFixtures = {}

local function setOf(keys: { string }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, key in keys do
		out[key] = true
	end
	return out
end

-- each accent's haze colour: white toned toward it, RaveRigHaze's
local function tonesOf(accents: { [string]: Color3 }, tone: number): { [string]: ColorSequence? }
	local white = Kit.LightColorLed
	local out: { [string]: ColorSequence? } = {}
	for accent, c in accents do
		out[accent] = ColorSequence.new(
			Color3.new(
				white.R + (c.R - white.R) * tone,
				white.G + (c.G - white.G) * tone,
				white.B + (c.B - white.B) * tone
			)
		)
	end
	return out
end

local function bindLight(wash: Wash, light: SpotLight)
	wash.lit = {
		light = light,
		enabled = light.Enabled,
		brightness = light.Brightness,
		color = light.Color,
		range = light.Range,
	}
end

local function restoreLight(wash: Wash)
	local lit = wash.lit
	if lit ~= nil then
		lit.light.Enabled, lit.light.Brightness, lit.light.Color = lit.enabled, lit.brightness, lit.color
		lit.light.Range = lit.range
	end
end

local function restoreWash(wash: Wash)
	wash.lens.Transparency, wash.lens.Color = wash.transparency, wash.color
	restoreLight(wash)
end

local function restoreCabinet(c: Cabinet)
	local e = c.e
	e.Enabled, e.Rate, e.Color = c.enabled, c.rate, c.color
	e.Brightness, e.LightEmission = c.brightness, c.emission
	c.tone = nil
end

local function takeWash(f: Fixtures, inst: Instance)
	if inst:IsA("SpotLight") then
		local parent = inst.Parent
		local wash = if parent ~= nil and parent:IsA("BasePart") then f.washes[parent] else nil
		if wash ~= nil and wash.lit == nil then
			bindLight(wash, inst)
		end
		return
	end
	local parent = inst.Parent
	if inst.Name ~= LENS or not inst:IsA("BasePart") or parent == nil or not f.washKeys[parent.Name] then
		return
	end
	local wash: Wash = { lens = inst, transparency = inst.Transparency, color = inst.Color, lit = nil }
	f.washes[inst] = wash
	for _, child in inst:GetChildren() do
		if child:IsA("SpotLight") then
			bindLight(wash, child)
			break
		end
	end
end

local function dropWash(f: Fixtures, inst: Instance)
	if inst:IsA("SpotLight") then
		local parent = inst.Parent
		local wash = if parent ~= nil and parent:IsA("BasePart") then f.washes[parent] else nil
		local lit = if wash ~= nil then wash.lit else nil
		if wash ~= nil and lit ~= nil and lit.light == inst then
			restoreLight(wash)
			wash.lit = nil
		end
	elseif inst:IsA("BasePart") and f.washes[inst] ~= nil then
		restoreWash(f.washes[inst])
		f.washes[inst] = nil
	end
end

local function takeCabinet(f: Fixtures, inst: Instance)
	if inst.Name ~= EMITTER or not inst:IsA("ParticleEmitter") then
		return
	end
	local part = inst.Parent
	local model = if part ~= nil then part.Parent else nil
	if model ~= nil and f.cabinetKeys[model.Name] then
		f.cabinets[inst] = {
			e = inst,
			enabled = inst.Enabled,
			rate = inst.Rate,
			color = inst.Color,
			brightness = inst.Brightness,
			emission = inst.LightEmission,
			tone = nil,
		}
	end
end

local function dropCabinet(f: Fixtures, inst: Instance)
	if inst:IsA("ParticleEmitter") and f.cabinets[inst] ~= nil then
		restoreCabinet(f.cabinets[inst])
		f.cabinets[inst] = nil
	end
end

function StadiumFixtures.new(deps: Deps): Fixtures
	local families = deps.venue.Show.Families
	local f: Fixtures = {
		deps = deps,
		washKeys = setOf(deps.keys.washes),
		cabinetKeys = setOf(deps.keys.cabinets),
		washes = {},
		cabinets = {},
		tones = tonesOf(deps.accents, deps.venue.Rave.Haze.Tone),
		warnOnce = ClubWarn.new(MODULE, deps.warn),
		written = false,
	}
	if families.Wash == true then
		RigWatch.add(deps.watch, function(inst: Instance)
			takeWash(f, inst)
		end, function(inst: Instance)
			dropWash(f, inst)
		end)
	end
	if families.Haze == true then
		RigWatch.add(deps.watch, function(inst: Instance)
			takeCabinet(f, inst)
		end, function(inst: Instance)
			dropCabinet(f, inst)
		end)
	end
	return f
end

-- what isn't bound at the first write, said once (the venue's own switches off expect none)
local function warnEmpty(f: Fixtures)
	local families = f.deps.venue.Show.Families
	local washes, cabinets = StadiumFixtures.counts(f)
	if families.Wash == true and f.deps.washRange == nil then
		f.warnOnce("the venue has no valid Beams.WashRange; the drum washes keep their built reach", f.deps.venueId)
	end
	if families.Wash == true and washes == 0 then
		f.warnOnce("no drum wash is bound yet (not streamed in, or built under other names)", f.deps.venueId)
	end
	if families.Haze == true and cabinets == 0 then
		f.warnOnce("no haze cabinet is bound yet (not streamed in, or built under other names)", f.deps.venueId)
	end
	for _, wash in f.washes do
		if wash.lit == nil then
			f.warnOnce("a drum wash's lens has no SpotLight yet; it shows the lens alone", wash.lens.Name)
		end
	end
end

function StadiumFixtures.write(f: Fixtures, frame: VenueShow.Frame, wash: ShowTypes.Vec3, level: number, calm: boolean)
	if not f.written then
		f.written = true
		warnEmpty(f)
	end
	local D = Kit.Detail
	local haze = f.deps.venue.Rave.Haze
	local breath = VenueLevel.breath(level, D.HALO_GLOW_MIN, calm or frame.row == nil)
	local colour = Color3.new(wash.x, wash.y, wash.z)
	local washRange = f.deps.washRange
	for _, w in f.washes do
		w.lens.Transparency, w.lens.Color = D.LED_DIM * (1 - breath), colour
		local lit = w.lit
		if lit ~= nil then
			lit.light.Enabled, lit.light.Color = true, colour
			lit.light.Brightness = Kit.Light.ClubPar.Brightness * breath
			if washRange ~= nil then
				lit.light.Range = washRange
			end
		end
	end
	local rate = VenueLevel.hazeRate(haze.Burst, haze.Base, D.HAZE_LIFE, frame.energy, calm)
	local tone = f.tones[frame.accent]
	for _, c in f.cabinets do
		local e = c.e
		e.Enabled, e.Rate = true, rate
		e.Brightness, e.LightEmission = c.brightness * haze.Glow * breath, haze.Emission
		if tone ~= nil and c.tone ~= tone then
			c.tone, e.Color = tone, tone
		end
	end
end

function StadiumFixtures.rest(f: Fixtures)
	for _, w in f.washes do
		restoreWash(w)
	end
	for _, c in f.cabinets do
		restoreCabinet(c)
	end
end

function StadiumFixtures.counts(f: Fixtures): (number, number)
	local washes, cabinets = 0, 0
	for _ in f.washes do
		washes += 1
	end
	for _ in f.cabinets do
		cabinets += 1
	end
	return washes, cabinets
end

return table.freeze(StadiumFixtures)
