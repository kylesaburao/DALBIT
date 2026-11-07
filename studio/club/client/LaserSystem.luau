--!strict
-- One laser system (brief 46 item 11): what a laser does on every venue. It binds a built laser's values, and each
-- frame aims and fires its beams, writes their level, colour, width and brightness and has the lens follow them; it
-- goes dark, rests and hands back. What differs by venue or mode comes in as an Aim (LaserAims, LaserFan) and a Drive.
-- Roblox glue over BeamCast.
--   LaserSystem.unit(lens, origin, beams) -> Unit
--     a unit's record, the built values read here: lens a BasePart, origin its firing point in the lens's space, beams
--       each beam with its end attachment. A beam's length starts as its built one (builtEnd to origin)
--   LaserSystem.shot() -> Shot
--     the one Shot a Drive reuses; a caller makes it once and keeps it as Drive.shot
--   LaserSystem.drive(units, aim, d)
--     one frame. Per unit: from = lens.CFrame * origin, safe = from.Y >= d.minY. Per beam: the Shot reset with
--       Shot.safe, aim called, q = Shot.level (the aim rounds it to its lit step; 0 unless safe); colour by Shot.key on a
--       change (with d.emission as its LightEmission when given); Enabled = q > 0 every drive; while q > 0, with a dir,
--       cast when Shot.fire and placed when the dir changed or the cast moved the length by d.step (d.step 0: every
--       cast), a Shot that doesn't fire placing at the last length. The t, brightness and width (w0 and w1 times
--       Shot.width) an aim gives land lit or dark: every time with d.rewrite, else on a change.
--       Then the lens, with d.lens: Transparency = dim * (1 - lit), lit the brightest q; its colour by lens.key(lit > 0,
--       toned, anyToned) on a change (toned: a lit accented beam; anyToned: any accented beam; a nil key leaves it).
--     d.endsFirst is ClubRig's order, which rave.luau's log compare reads index by index: every beam's end, then each
--       beam's colour, Enabled, brightness, t and widths. The aim is asked twice for a beam that frame, so it answers
--       the same both times
--   LaserSystem.cast(units, aim, d) and LaserSystem.show(units, aim, d)
--     drive in two halves, for a renderer that decides from the casts before anything shows (brief 51 item 92): cast
--       asks each beam and, while q > 0, casts and places it as drive does, writing nothing else; show asks each beam
--       again and writes its colour, Enabled, t, brightness and widths and the lens as drive does, with no cast. The aim
--       answers the same both times
--     d.hit (nil: none) hears every cast, in drive and cast alike: unit u's beam k, the ray's first hit (nil: none), the
--       ray's world start and unit direction and the beam's length
--   LaserSystem.colours(units, key, colourOf, lensOf?)
--     colours only, on a change: every beam's colourOf(key) and, with lensOf, every lens's lensOf(key)
--   LaserSystem.dark(units)
--     every beam off, the ends kept
--   LaserSystem.rest(units)
--     every beam off, each end at builtEnd, its length the built one, its level, brightness, width, dir and since
--       cleared (its colour key stays, for handBackColours)
--   LaserSystem.handBack(units, rest?)
--     the built widths; with rest, that Transparency on the beams and each lens's builtT
--   LaserSystem.handBackColours(units)
--     the built beam and lens colours where a key was written, the keys cleared
-- LaserBeam.since is the aim's own (when it last cast): 0 from unit and rest, never read here.
-- State: the records' own and the Drive's Shot; the module holds none. Allocation: drive makes nothing per frame; a ray,
-- and what the caller's d.colour and lens.colour make once per key. Test: studio/club/tests/show/laser_system.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.LaserSystem. Mirror of studio/club/client/LaserSystem.luau.
local BeamCast = require("./BeamCast")

local NEVER = -1 -- a written level, brightness or width no beam ever has, so the first write always lands

export type Bound = { beam: Beam, target: Attachment }
export type LaserBeam = {
	beam: Beam,
	target: Attachment,
	w0: number,
	w1: number,
	builtColour: ColorSequence,
	builtEnd: Vector3,
	colour: string?,
	level: number,
	width: number,
	brightness: number,
	length: number,
	dir: Vector3?,
	since: number,
}
export type Unit = {
	lens: BasePart,
	origin: Vector3,
	beams: { LaserBeam },
	builtColour: Color3,
	builtT: number,
	colour: string?,
}
-- what an aim says about one beam this frame; drive resets the one table before each call
export type Shot = {
	safe: boolean, -- set before the aim: the unit's origin stands at or over minY; the aim gives level 0 when it doesn't
	level: number, -- the lit step, 0..1, rounded by the aim; 0 is dark
	dir: Vector3?, -- lens-local unit direction; nil keeps the beam's end where it is
	max: number, -- longest length for this beam
	fire: boolean, -- cast this frame (when to cast is the mode's own)
	t: NumberSequence?, -- nil leaves Transparency alone
	brightness: number?, -- nil leaves it alone
	width: number?, -- nil leaves the widths alone; else w0 * width, w1 * width
	key: string?, -- colour key; nil leaves the colour alone
	accented: boolean, -- this beam shows the accent, for the lens rule
}
export type Aim = (out: Shot, i: number, u: Unit, k: number, n: number) -> ()
-- a cast heard (Drive.hit): unit u's beam k, the ray's first hit (nil: none), from and dir in the world, its length
export type Hit = (u: Unit, k: number, result: RaycastResult?, from: Vector3, dir: Vector3, length: number) -> ()
export type Lens = {
	dim: number,
	key: (lit: boolean, toned: boolean, anyToned: boolean) -> string?,
	colour: (key: string) -> Color3,
}
export type Drive = {
	shot: Shot, -- LaserSystem.shot(), made once
	minY: number, -- a unit whose origin stands under this stays dark (-math.huge: none)
	params: RaycastParams,
	paramsOf: ((u: Unit) -> RaycastParams)?, -- per-unit excludes; nil: params
	limit: BeamCast.Limit?,
	step: number, -- least length change written; 0 writes every cast
	rewrite: boolean, -- true writes the t, brightness and widths an aim gives every time; false only on a change
	endsFirst: boolean?, -- ClubRig's write order (the header)
	colour: (key: string) -> ColorSequence, -- made once per key by the caller's cache
	emission: number?, -- LightEmission written with each colour change; nil keeps the built one
	lens: Lens?, -- nil: the lens is not touched
	hit: Hit?, -- hears every cast; nil: none
}

local LaserSystem = {}

function LaserSystem.unit(lens: BasePart, origin: Vector3, beams: { Bound }): Unit
	local records: { LaserBeam } = {}
	for k, e in beams do
		local builtEnd = e.target.Position
		records[k] = {
			beam = e.beam,
			target = e.target,
			w0 = e.beam.Width0,
			w1 = e.beam.Width1,
			builtColour = e.beam.Color,
			builtEnd = builtEnd,
			level = NEVER,
			width = NEVER,
			brightness = NEVER,
			length = (builtEnd - origin).Magnitude,
			since = 0,
		}
	end
	return { lens = lens, origin = origin, beams = records, builtColour = lens.Color, builtT = lens.Transparency }
end

function LaserSystem.shot(): Shot
	return { safe = false, level = 0, max = 0, fire = false, accented = false }
end

-- the Shot reset and filled for beam k of unit i
local function ask(shot: Shot, safe: boolean, aim: Aim, i: number, u: Unit, k: number, n: number)
	shot.safe = safe
	shot.level, shot.dir, shot.max, shot.fire = 0, nil, 0, false
	shot.t, shot.brightness, shot.width, shot.key = nil, nil, nil, nil
	shot.accented = false
	aim(shot, i, u, k, n)
end

local function writeColour(b: LaserBeam, key: string, colourOf: (key: string) -> ColorSequence, emission: number?)
	if b.colour ~= key then
		b.colour = key
		b.beam.Color = colourOf(key)
		if emission ~= nil then
			b.beam.LightEmission = emission
		end
	end
end

local function writeLensColour(u: Unit, key: string, colourOf: (key: string) -> Color3)
	if u.colour ~= key then
		u.colour = key
		u.lens.Color = colourOf(key)
	end
end

-- beam b's colour by this Shot's key and its Enabled
local function writeLevel(b: LaserBeam, shot: Shot, q: number, d: Drive)
	local key = shot.key
	if key ~= nil then
		writeColour(b, key, d.colour, d.emission)
	end
	b.beam.Enabled = q > 0
end

-- beam b's cast and end: a changed dir always places, an unchanged one when the cast moved the length by d.step
local function aimBeam(
	b: LaserBeam,
	k: number,
	shot: Shot,
	u: Unit,
	cf: CFrame,
	from: Vector3,
	params: RaycastParams,
	d: Drive
)
	local dir = shot.dir
	if dir == nil then
		return
	end
	local length = b.length
	local moved = false
	if shot.fire then
		local world = cf:VectorToWorldSpace(dir)
		local result: RaycastResult?
		length, result = BeamCast.cast(from, world, shot.max, params, d.limit)
		moved = d.step == 0 or math.abs(length - b.length) >= d.step
		local hit = d.hit
		if hit ~= nil then
			hit(u, k, result, from, world, length)
		end
	end
	if moved or dir ~= b.dir then
		BeamCast.place(b.target, u.origin, dir, length)
		b.dir, b.length = dir, length
	end
end

local function writeT(b: LaserBeam, shot: Shot, q: number, rewrite: boolean)
	local t = shot.t
	if t ~= nil and (rewrite or q ~= b.level) then
		b.level = q
		b.beam.Transparency = t
	end
end

local function writeBrightness(b: LaserBeam, shot: Shot, rewrite: boolean)
	local brightness = shot.brightness
	if brightness ~= nil and (rewrite or brightness ~= b.brightness) then
		b.brightness = brightness
		b.beam.Brightness = brightness
	end
end

local function writeWidth(b: LaserBeam, shot: Shot, rewrite: boolean)
	local width = shot.width
	if width ~= nil and (rewrite or width ~= b.width) then
		b.width = width
		b.beam.Width0, b.beam.Width1 = b.w0 * width, b.w1 * width
	end
end

-- the unit's lens following its beams
local function followLens(u: Unit, lens: Lens, lit: number, toned: boolean, anyToned: boolean)
	u.lens.Transparency = lens.dim * (1 - lit)
	local key = lens.key(lit > 0, toned, anyToned)
	if key ~= nil then
		writeLensColour(u, key, lens.colour)
	end
end

-- unit i, one beam's writes at a time
local function driveInOrder(i: number, u: Unit, aim: Aim, d: Drive)
	local shot, rewrite = d.shot, d.rewrite
	local cf = u.lens.CFrame
	local from = cf * u.origin
	local safe = from.Y >= d.minY
	local paramsOf = d.paramsOf
	local params = if paramsOf ~= nil then paramsOf(u) else d.params
	local n = #u.beams
	local lit, toned, anyToned = 0, false, false
	for k, b in u.beams do
		ask(shot, safe, aim, i, u, k, n)
		local q = if safe then shot.level else 0
		writeLevel(b, shot, q, d)
		lit = math.max(lit, q)
		toned, anyToned = toned or (shot.accented and q > 0), anyToned or shot.accented
		if q > 0 then
			aimBeam(b, k, shot, u, cf, from, params, d)
		end
		writeT(b, shot, q, rewrite)
		writeBrightness(b, shot, rewrite)
		writeWidth(b, shot, rewrite)
	end
	local lens = d.lens
	if lens ~= nil then
		followLens(u, lens, lit, toned, anyToned)
	end
end

-- unit i's casts: each beam with q > 0 cast and placed, nothing else written
local function castUnit(i: number, u: Unit, aim: Aim, d: Drive)
	local shot = d.shot
	local cf = u.lens.CFrame
	local from = cf * u.origin
	local safe = from.Y >= d.minY
	local paramsOf = d.paramsOf
	local params = if paramsOf ~= nil then paramsOf(u) else d.params
	local n = #u.beams
	for k, b in u.beams do
		ask(shot, safe, aim, i, u, k, n)
		if safe and shot.level > 0 then
			aimBeam(b, k, shot, u, cf, from, params, d)
		end
	end
end

-- unit i's writes with no cast: drive's in-order write order, or with endsFirst ClubRig's (brightness before t)
local function showUnit(i: number, u: Unit, aim: Aim, d: Drive, endsFirst: boolean)
	local shot, rewrite = d.shot, d.rewrite
	local safe = (u.lens.CFrame * u.origin).Y >= d.minY
	local n = #u.beams
	local lit, toned, anyToned = 0, false, false
	for k, b in u.beams do
		ask(shot, safe, aim, i, u, k, n)
		local q = if safe then shot.level else 0
		writeLevel(b, shot, q, d)
		lit = math.max(lit, q)
		toned, anyToned = toned or (shot.accented and q > 0), anyToned or shot.accented
		if endsFirst then
			writeBrightness(b, shot, rewrite)
			writeT(b, shot, q, rewrite)
		else
			writeT(b, shot, q, rewrite)
			writeBrightness(b, shot, rewrite)
		end
		writeWidth(b, shot, rewrite)
	end
	local lens = d.lens
	if lens ~= nil then
		followLens(u, lens, lit, toned, anyToned)
	end
end

-- unit i in ClubRig's order: every end, then each beam's level and values
local function driveEndsFirst(i: number, u: Unit, aim: Aim, d: Drive)
	castUnit(i, u, aim, d)
	showUnit(i, u, aim, d, true)
end

function LaserSystem.drive(units: { Unit }, aim: Aim, d: Drive)
	for i, u in units do
		if d.endsFirst == true then
			driveEndsFirst(i, u, aim, d)
		else
			driveInOrder(i, u, aim, d)
		end
	end
end

function LaserSystem.cast(units: { Unit }, aim: Aim, d: Drive)
	for i, u in units do
		castUnit(i, u, aim, d)
	end
end

function LaserSystem.show(units: { Unit }, aim: Aim, d: Drive)
	for i, u in units do
		showUnit(i, u, aim, d, false)
	end
end

function LaserSystem.colours(
	units: { Unit },
	key: string,
	colourOf: (key: string) -> ColorSequence,
	lensOf: ((key: string) -> Color3)?
)
	for _, u in units do
		for _, b in u.beams do
			writeColour(b, key, colourOf, nil)
		end
		if lensOf ~= nil then
			writeLensColour(u, key, lensOf)
		end
	end
end

function LaserSystem.dark(units: { Unit })
	for _, u in units do
		for _, b in u.beams do
			if b.beam.Enabled then
				b.beam.Enabled = false
			end
		end
	end
end

function LaserSystem.rest(units: { Unit })
	for _, u in units do
		for _, b in u.beams do
			b.beam.Enabled = false
			b.target.Position = b.builtEnd
			b.level, b.brightness, b.width = NEVER, NEVER, NEVER
			b.length, b.dir, b.since = (b.builtEnd - u.origin).Magnitude, nil, 0
		end
	end
end

function LaserSystem.handBack(units: { Unit }, rest: NumberSequence?)
	for _, u in units do
		for _, b in u.beams do
			b.beam.Width0, b.beam.Width1 = b.w0, b.w1
			b.width = NEVER
			if rest ~= nil then
				b.beam.Transparency = rest
				b.level = NEVER
			end
		end
		if rest ~= nil then
			u.lens.Transparency = u.builtT
		end
	end
end

function LaserSystem.handBackColours(units: { Unit })
	for _, u in units do
		for _, b in u.beams do
			if b.colour ~= nil then
				b.beam.Color = b.builtColour
				b.colour = nil
			end
		end
		if u.colour ~= nil then
			u.lens.Color = u.builtColour
			u.colour = nil
		end
	end
end

return table.freeze(LaserSystem)
