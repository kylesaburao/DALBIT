--!strict
-- The stadium's lasers on the one laser system (brief 46 item 11; brief 51): for StadiumRig, each built laser bound over
-- LaserSystem.unit, and each frame of the laser engine (LaserEngine's Out) turned into LaserSystem's Shots. A laser is a
-- fixture model whose part BuildNames.Rig.Lens holds the attachment BuildNames.Rig.Origin and the beams from it to the
-- attachments StadiumRigNames.TargetPrefix .. k (k from 1); the laser has no moving parts, only each beam's end
-- attachment moves. Its lens follows its beams by ECLIPSE's rule (LaserAims' lens, on LaserSystem's Drive.lens).
--   LaserFan.new(deps) -> Fan
--     deps.values the laser values (Values), deps.seq a beam's Transparency by full transparency and level step,
--     deps.paramsFor a laser's raycast params by its model's name (StadiumLaserStops.paramsFor), deps.limit the streaming
--     limit (BeamLimit; nil: none), wrapped here once as the Drive's Limit, deps.ringOf the plan ring a laser hangs on by
--     its model's name (StadiumLaserStops.ringOf; nil: none), deps.place the venue's frame (VenueFrame.Place, the venue
--     hands it in: ECLIPSE's the building frame, the stadium's the site's at its plan's Root.z; nil: no plan, a ring laser
--     aims from its built mount, warned once); deps.warn says each reason once; deps.hit (nil:
--     none) hears each engine beam's cast (Hit: the laser, the beam's number, the ray's first hit, its world start and
--     unit direction, the beam's length), the renderer's hit test (brief 51 item 92)
--   LaserFan.looks(values, levels, widthScale) -> { [string]: Values }
--     each level's look over values (Rave and Event: Kit's Rave.Levels entries), put in values.looks by the caller, made
--     once: a look's laserT is its LaserT and its width its LaserWidth times widthScale. The brightnesses stay values'
--   LaserFan.look(fan, level)
--     the look for this frame: values.looks[level], else (nil, or a level with none: Club) values itself. A change
--     rewrites each beam's Transparency on its next lit frame and casts it again
--   LaserFan.bind(fan, model, old?) -> Laser?
--     the laser's record: its beams by their Attachment1's number and its origin in the world as built. nil (not a laser)
--     when the model has no Lens with an Origin and a first target; warned once when it has a target its beams don't
--     reach in order. old is the record it replaces: the lens and beams old holds keep the built values old read, so a
--     bind during the show never takes the show's for built, and the same lens keeps old's built origin, so a bind
--     mid-ride never takes a lowered lens for built
--   LaserFan.writeEngine(fan, l, beams, pair, colours, dt)
--     the laser engine's frame for this laser (LaserEngine's Out.beams[i], i the laser's emitter): beam k from engine beam
--     k, lit while its bright times its own level (BeamOut.level, nil 1: a calm fade, the starfield's flicker) gives a
--     level over 0 (FixturePose.level at values.steps), snapping fully on and off with the engine's frames (brief 76
--     item 9), its Transparency seq(values.laserT, level), its Brightness values.brightness (showing a colour, not the
--     palette's white: values.brightnessColour where set, as that cap is what keeps the colour; the level's Transparency
--     fades it), its width values.width, both scaled by a downbeat hit's flare (BeamOut.flare, nil 0: at 1 the
--     brightness times Kit.LaserEngine.Engine.Flare.Bright and the width times its WidthScale), its colour
--     VenueColours.laser of its role and pair (the track's LaserNames.ColourPair; a ColorSequence made once per colour),
--     with values.emission as its LightEmission where set. It aims along the beam's
--     plan direction (dx, dy, dz) carried into the world by the venue's frame (VenueFrame.toWorldVector; with no place
--     the world's (dx, dz, -dy)); a laser on a ring (deps.ringOf) with a place aims instead from its built origin lowered
--     by its ring's drop now (fan.drops) to the beam's target (x, y, z, a plan point: VenueFrame.toWorld), so the beam
--     still meets its shape; a beam that rides (BeamOut.ride, a still-aim figure's: brief 85 item 28) takes its target
--     down with its ring, so it aims from the built origin and its direction stays fixed in the ring's frame while the
--     ring drops; either held under its ring's band (BeamLimit.under from the built origin, with deps.limit, in the
--     world terms of the stadium's site, the one venue with a limit). It casts
--     from the lens as it stands, at most BeamLimit.reach of deps.limit long (the bowl's longest line; with no limit as
--     long as built), and stops at its first hit: it casts when the direction changed, values.refresh seconds (dt adds
--     them up while lit; nil: only on a change) after its last cast, or on its first lit frame; a dark beam doesn't cast.
--     Its end moves when the aim changed or the length moved by values.step. Rays ignore people, so a beam passes through
--     one. An engine beam missing for beam k leaves it dark. The lens: Transparency values.dim * (1 - the brightest lit
--     level), Color the accent while a lit beam shows a colour (with none lit, while any of its beams would), else the
--     palette's white; each Color made once per colour
--   LaserFan.castEngine(fan, l, beams, pair, colours, dt) and LaserFan.showEngine(fan, l, beams, pair, colours)
--     writeEngine in two halves, so a renderer decides from every laser's casts before any beam shows (item 92):
--     castEngine aims, casts and places each lit beam (deps.hit hears each cast) and writes nothing else; showEngine
--     writes the frame's level, Transparency, Brightness, width, colour and lens with no cast. writeEngine is the two in
--     turn
--   LaserFan.dark(fan, l)
--     every beam off, the ends kept; each casts again on its next lit frame. The lens at values.dim in white (as built
--     before any write)
--   LaserFan.rest(fan, l)
--     every beam off, each end, width and colour as built and its memos cleared; the lens's Transparency and Color as built
--   fan.drops: { number }?
--     each plan ring's drop (RingRipple's), read by deps.limit's cast (BeamLimit.allowed), which StadiumRig.carry sets
-- Allocation per frame: none beyond the raycast. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.LaserFan. Mirror of studio/club/client/LaserFan.luau.
-- Test: studio/club/tests/show/laser_fan.luau.
local BeamLimit = require("./BeamLimit")
local FixturePose = require("./FixturePose")
local LaserScan = require("./LaserScan")
local LaserSystem = require("./LaserSystem")
local StadiumRigNames = require("./StadiumRigNames")
local VenueColours = require("./VenueColours")
local VenueFrame = require("./VenueFrame")
local LaserDraw = require("./Show/Laser/LaserDraw")
local LaserNames = require("./Show/Laser/LaserNames")
local ShowTypes = require("./Show/ShowTypes")
local BuildNames = require("../DalbitShared/BuildNames")
local Kit = require("../DalbitShared/Kit")

local R = BuildNames.Rig
local PREFIX = StadiumRigNames.TargetPrefix
local NO_LEVEL = -1 -- a level no beam has, so a new look's Transparency lands whatever the beam's level
-- a downbeat hit's flare (brief 76 item 9): the beam's brightness and width at the flare's height, multiples of its own
local FLARE = Kit.LaserEngine.Engine.Flare

-- the values a laser reads: its beams' Transparency at full, the Brightness and width scales (brightnessColour, a
-- coloured beam's Brightness; nil: brightness), the level's steps, the lens's Transparency with no beam lit (dim),
-- their LightEmission (nil: the built one), a still beam's seconds between casts, the least length change written and
-- the levels' looks (nil: none)
export type Values = {
	laserT: number,
	brightness: number,
	brightnessColour: number?,
	width: number,
	steps: number,
	dim: number,
	emission: number?,
	refresh: number?,
	step: number?,
	looks: { [string]: Values }?,
}
-- a level's beams (Kit's Rave.Levels entry)
export type Look = { LaserT: number, LaserWidth: number }
export type Seq = (t: number, level: number) -> NumberSequence
export type Warn = (key: string, message: string) -> ()
-- an engine beam's cast: the laser, the beam's number, the ray's first hit (nil: none), its world start and unit
-- direction, and the beam's length
export type Hit = (l: Laser, k: number, result: RaycastResult?, from: Vector3, dir: Vector3, length: number) -> ()
export type Deps = {
	values: Values,
	seq: Seq,
	paramsFor: (name: string) -> RaycastParams,
	limit: BeamLimit.Limit?,
	ringOf: ((name: string) -> number?)?,
	place: VenueFrame.Place?,
	warn: Warn,
	hit: Hit?,
}
-- what the aim keeps per beam: its built length, its lens-local direction and longest length, the world direction it
-- last aimed along, the look it last showed (the fan's era) and whether a cast is due whatever the beam does
type FanBeam = {
	full: number,
	dir: Vector3?,
	max: number,
	world: Vector3?,
	era: number,
	due: boolean,
}
export type Laser = {
	name: string,
	unit: LaserSystem.Unit,
	beams: { FanBeam },
	-- the origin in the world at the built height
	from: Vector3,
	-- the plan ring it hangs on (nil: none), whose band its beams stay under
	ring: number?,
}
export type Fan = {
	warn: Warn,
	-- the look showing, and the values looks come from
	values: Values,
	base: Values,
	-- counts the look's changes
	era: number,
	-- the venue's frame (nil: no plan)
	place: VenueFrame.Place?,
	aim: LaserSystem.Aim,
	drive: LaserSystem.Drive,
	-- the one unit drive runs over, and what the aim reads during LaserFan.writeEngine
	one: { LaserSystem.Unit },
	laser: Laser?,
	engine: { LaserDraw.BeamOut }?,
	-- whether the aim is answering castEngine's half (aim and cast) or showEngine's (looks only)
	casting: boolean,
	pair: LaserNames.ColourPair?,
	colours: VenueColours.Colours?,
	dt: number,
	-- each plan ring's drop (nil: no ride), which the limit reads
	drops: { number }?,
	-- the limit (nil: none) and each laser's ring by its model's name (nil: none)
	limit: BeamLimit.Limit?,
	ringOf: ((name: string) -> number?)?,
	-- each colour's key, its ColorSequence and its Color3, made once
	keys: { [ShowTypes.Vec3]: string },
	sequences: { [string]: ColorSequence },
	lensColours: { [string]: Color3 },
}

local LaserFan = {}

-- the colour's key, its ColorSequence and Color3 made with it
local function keyOf(fan: Fan, colour: ShowTypes.Vec3): string
	local found: string? = fan.keys[colour]
	if found ~= nil then
		return found
	end
	local key = string.format("%f %f %f", colour.x, colour.y, colour.z)
	fan.keys[colour] = key
	local made = Color3.new(colour.x, colour.y, colour.z)
	fan.sequences[key] = ColorSequence.new(made)
	fan.lensColours[key] = made
	return key
end

-- the world direction of an engine beam: its own, or on a ring laser from its built origin lowered by its ring's drop this
-- frame (the ripple's live mount, whatever order the ring's parts move in) to the beam's target (a beam that rides: from
-- the built origin, its target dropping with the ring), held under the band of its ring
local function engineWorld(fan: Fan, l: Laser, b: LaserDraw.BeamOut): Vector3
	local ring, place = l.ring, fan.place
	if place == nil then
		return Vector3.new(b.dx, b.dz, -b.dy)
	end
	if ring == nil then
		return Vector3.new(VenueFrame.toWorldVector(place, b.dx, b.dy, b.dz))
	end
	local drops = fan.drops
	local drop = if b.ride == true or drops == nil then 0 else drops[ring]
	local d = Vector3.new(VenueFrame.toWorld(place, b.x, b.y, b.z)) - (l.from - Vector3.new(0, drop, 0))
	if d.Magnitude == 0 then
		return Vector3.new(VenueFrame.toWorldVector(place, b.dx, b.dy, b.dz))
	end
	local world = d.Unit
	local limit = fan.limit
	if limit == nil then
		return world
	end
	local yaw = math.atan2(-world.Z, world.X)
	local pitch = math.asin(math.clamp(world.Y, -1, 1))
	local built = l.from
	local held = BeamLimit.under(limit, ring, built.X, built.Y, built.Z, yaw, pitch)
	if held == pitch then
		return world
	end
	return Vector3.new(LaserScan.direction(yaw, held))
end

-- the cast half of beam k's Shot: its direction, longest length and whether it casts this frame
local function aimShot(
	fan: Fan,
	values: Values,
	out: LaserSystem.Shot,
	u: LaserSystem.Unit,
	k: number,
	l: Laser,
	b: LaserDraw.BeamOut
)
	local e = l.beams[k]
	local beam = u.beams[k]
	beam.since += fan.dt
	local world = engineWorld(fan, l, b)
	local moved = e.world ~= world or e.dir == nil
	if moved then
		e.world = world
		e.dir = u.lens.CFrame:VectorToObjectSpace(world)
		local limit = fan.limit
		e.max = if limit ~= nil then BeamLimit.reach(limit) else e.full
	end
	local refresh = values.refresh
	local fire = e.due or moved or (refresh ~= nil and beam.since >= refresh)
	if fire then
		beam.since, e.due = 0, false
	end
	out.dir, out.max, out.fire = e.dir, e.max, fire
end

-- the Shot for beam k of the laser being written: its looks, and while casting its aim
local function shoot(fan: Fan, values: Values, seq: Seq, out: LaserSystem.Shot, u: LaserSystem.Unit, k: number)
	local l, beams, colours, pair = fan.laser, fan.engine, fan.colours, fan.pair
	if l == nil or beams == nil or colours == nil or pair == nil then
		return
	end
	local e = l.beams[k]
	if e.era ~= fan.era then
		e.era, e.dir, e.world, e.due = fan.era, nil, nil, true
		u.beams[k].level = NO_LEVEL
	end
	local b = beams[k]
	local own = if b ~= nil and b.level ~= nil then b.level else 1
	local q = if b ~= nil and b.lit then FixturePose.level(b.bright * own, values.steps) else 0
	if b == nil or q <= 0 then
		e.due = true
		return
	end
	local colour = VenueColours.laser(colours, b.colour, pair)
	out.accented = colour ~= colours.palette.white
	if fan.casting then
		aimShot(fan, values, out, u, k, l, b)
	end
	out.level = q
	out.t = seq(values.laserT, q)
	local tinted = values.brightnessColour
	local flare = if b.flare ~= nil then b.flare else 0
	local bright = if tinted ~= nil and colour ~= colours.palette.white then tinted else values.brightness
	out.brightness = bright * (1 + (FLARE.Bright - 1) * flare)
	out.width = values.width * (1 + (FLARE.WidthScale - 1) * flare)
	out.key = keyOf(fan, colour)
end

-- the lens's colour key by ECLIPSE's rule (LaserAims' lensKey): the accent while a lit beam shows it, or with none lit
-- while any beam would; nil, the colour left alone, before any frame's colours
local function lensKey(fan: Fan, lit: boolean, toned: boolean, anyToned: boolean): string?
	local colours = fan.colours
	if colours == nil then
		return nil
	end
	local shows = if lit then toned else anyToned
	return keyOf(fan, if shows then colours.accent else colours.palette.white)
end

function LaserFan.new(deps: Deps): Fan
	local values, seq, paramsFor, limit, place = deps.values, deps.seq, deps.paramsFor, deps.limit, deps.place
	local onHit = deps.hit
	local fan: Fan
	local sequences: { [string]: ColorSequence } = {}
	local lensColours: { [string]: Color3 } = {}
	local step = values.step
	if place == nil then
		deps.warn("plan", "the lasers have no plan; a ring laser aims from its built mount")
	end
	fan = {
		warn = deps.warn,
		values = values,
		base = values,
		era = 0,
		place = place,
		aim = function(out: LaserSystem.Shot, _: number, u: LaserSystem.Unit, k: number, _: number)
			shoot(fan, fan.values, seq, out, u, k)
		end,
		drive = {
			shot = LaserSystem.shot(),
			minY = -math.huge,
			-- never read: paramsOf answers for every laser
			params = RaycastParams.new(),
			paramsOf = function(_: LaserSystem.Unit): RaycastParams
				local l = fan.laser
				return paramsFor(if l ~= nil then l.name else "")
			end,
			limit = if limit ~= nil
				then function(from: Vector3, dir: Vector3, max: number): number
					local line = dir * max
					return BeamLimit.allowed(
						limit,
						from.X,
						from.Y,
						from.Z,
						from.X + line.X,
						from.Y + line.Y,
						from.Z + line.Z,
						fan.drops
					)
				end
				else nil,
			step = if step ~= nil then step else 0,
			rewrite = false,
			colour = function(key: string): ColorSequence
				return sequences[key]
			end,
			emission = values.emission,
			hit = if onHit ~= nil
				then function(
					_: LaserSystem.Unit,
					k: number,
					result: RaycastResult?,
					from: Vector3,
					dir: Vector3,
					length: number
				)
					local l = fan.laser
					if l ~= nil then
						onHit(l, k, result, from, dir, length)
					end
				end
				else nil,
			lens = {
				dim = values.dim,
				key = function(lit: boolean, toned: boolean, anyToned: boolean): string?
					return lensKey(fan, lit, toned, anyToned)
				end,
				colour = function(key: string): Color3
					return lensColours[key]
				end,
			},
		},
		one = {},
		laser = nil,
		engine = nil,
		casting = true,
		pair = nil,
		colours = nil,
		dt = 0,
		drops = nil,
		limit = limit,
		ringOf = deps.ringOf,
		keys = {},
		sequences = sequences,
		lensColours = lensColours,
	}
	return fan
end

function LaserFan.looks(values: Values, levels: { [string]: Look }, widthScale: number): { [string]: Values }
	local out: { [string]: Values } = {}
	for level, L in levels do
		local look = table.clone(values)
		look.laserT = L.LaserT
		look.width = L.LaserWidth * widthScale
		look.looks = nil
		out[level] = look
	end
	return out
end

function LaserFan.look(fan: Fan, level: string?)
	local base = fan.base
	local looks = base.looks
	local found = if looks ~= nil and level ~= nil then looks[level] else nil
	local values = if found ~= nil then found else base
	if values ~= fan.values then
		fan.values = values
		fan.era += 1
	end
end

-- the beam's number from its target's name (TargetPrefix .. k), or nil
local function numberOf(beam: Beam): number?
	local a = beam.Attachment1
	if a == nil or string.sub(a.Name, 1, #PREFIX) ~= PREFIX then
		return nil
	end
	return tonumber(string.sub(a.Name, #PREFIX + 1))
end

-- the lens's beams in order, or nil: none, or a gap (warned)
local function boundOf(fan: Fan, model: Model, lens: Instance): { LaserSystem.Bound }?
	local byNumber: { [number]: LaserSystem.Bound } = {}
	local count = 0
	for _, c in lens:GetChildren() do
		local k = if c:IsA("Beam") then numberOf(c) else nil
		local target = if c:IsA("Beam") then c.Attachment1 else nil
		if c:IsA("Beam") and k ~= nil and target ~= nil then
			byNumber[k] = { beam = c, target = target }
			count = math.max(count, k)
		end
	end
	if count == 0 then
		return nil
	end
	local bound: { LaserSystem.Bound } = {}
	for k = 1, count do
		local b: LaserSystem.Bound? = byNumber[k]
		if b == nil then
			fan.warn(
				model.Name .. ":beams",
				"laser " .. model.Name .. " has no beam to " .. PREFIX .. k .. "; it stays dark"
			)
			return nil
		end
		bound[k] = b
	end
	return bound
end

-- the built values of the lens and beams old already holds, in place of what the show has written on them
local function keepBuilt(unit: LaserSystem.Unit, old: Laser)
	local was = old.unit
	if was.lens == unit.lens then
		unit.builtColour, unit.builtT = was.builtColour, was.builtT
	end
	for k, b in unit.beams do
		local o: LaserSystem.LaserBeam? = was.beams[k]
		if o ~= nil and o.beam == b.beam then
			b.w0, b.w1, b.builtColour, b.builtEnd = o.w0, o.w1, o.builtColour, o.builtEnd
			b.length = (b.builtEnd - unit.origin).Magnitude
		end
	end
end

function LaserFan.bind(fan: Fan, model: Model, old: Laser?): Laser?
	local lens = model:FindFirstChild(R.Lens)
	local origin = if lens ~= nil then lens:FindFirstChild(R.Origin) else nil
	if lens == nil or not lens:IsA("BasePart") or origin == nil or not origin:IsA("Attachment") then
		return nil
	end
	local bound = boundOf(fan, model, lens)
	if bound == nil then
		return nil
	end
	local cf = lens.CFrame
	local here = cf * origin.Position
	local same = old ~= nil and old.unit.lens == lens
	local from = if old ~= nil and same then old.from else here
	local beams: { FanBeam } = {}
	for k, b in bound do
		local full = (cf * b.target.Position - here).Magnitude
		beams[k] = { full = full, dir = nil, max = full, world = nil, era = fan.era, due = true }
	end
	local unit = LaserSystem.unit(lens, origin.Position, bound)
	if old ~= nil then
		keepBuilt(unit, old)
	end
	return {
		name = model.Name,
		unit = unit,
		beams = beams,
		from = from,
		ring = if fan.ringOf ~= nil then fan.ringOf(model.Name) else nil,
	}
end

function LaserFan.castEngine(
	fan: Fan,
	l: Laser,
	beams: { LaserDraw.BeamOut },
	pair: LaserNames.ColourPair,
	colours: VenueColours.Colours,
	dt: number
)
	fan.laser, fan.engine, fan.pair, fan.colours, fan.dt = l, beams, pair, colours, dt
	fan.one[1] = l.unit
	LaserSystem.cast(fan.one, fan.aim, fan.drive)
	fan.engine = nil
end

function LaserFan.showEngine(
	fan: Fan,
	l: Laser,
	beams: { LaserDraw.BeamOut },
	pair: LaserNames.ColourPair,
	colours: VenueColours.Colours
)
	fan.laser, fan.engine, fan.pair, fan.colours, fan.casting = l, beams, pair, colours, false
	fan.one[1] = l.unit
	LaserSystem.show(fan.one, fan.aim, fan.drive)
	fan.engine, fan.casting = nil, true
end

function LaserFan.writeEngine(
	fan: Fan,
	l: Laser,
	beams: { LaserDraw.BeamOut },
	pair: LaserNames.ColourPair,
	colours: VenueColours.Colours,
	dt: number
)
	LaserFan.castEngine(fan, l, beams, pair, colours, dt)
	LaserFan.showEngine(fan, l, beams, pair, colours)
end

function LaserFan.dark(fan: Fan, l: Laser)
	-- a drive with no frame: every beam's level 0 (its end kept), and the lens follows them
	fan.laser, fan.engine = l, nil
	fan.one[1] = l.unit
	LaserSystem.drive(fan.one, fan.aim, fan.drive)
	for _, e in l.beams do
		e.due = true
	end
end

function LaserFan.rest(fan: Fan, l: Laser)
	fan.one[1] = l.unit
	LaserSystem.rest(fan.one)
	LaserSystem.handBack(fan.one)
	LaserSystem.handBackColours(fan.one)
	l.unit.lens.Transparency = l.unit.builtT
	for _, e in l.beams do
		e.dir, e.world, e.due = nil, nil, true
	end
end

return table.freeze(LaserFan)
