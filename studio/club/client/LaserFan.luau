--!strict
-- The stadium's aim on the one laser system (brief 46 item 11): for StadiumRig, each built laser bound over
-- LaserSystem.unit, and each room laser frame turned into LaserSystem's Shots. A laser is a fixture model whose part
-- BuildNames.Rig.Lens holds the attachment BuildNames.Rig.Origin and the beams from it to the attachments
-- StadiumRigNames.TargetPrefix .. k (k from 1), fanned across its aim; the laser has no moving parts. Its lens follows its
-- beams by ECLIPSE's rule (LaserAims' lens, on LaserSystem's Drive.lens).
--   LaserFan.new(deps) -> Fan
--     deps.values the laser values (Values), deps.seq a beam's Transparency by full transparency and level step,
--     deps.paramsFor a laser's raycast params by its model's name (StadiumLaserStops.paramsFor), deps.limit the streaming
--     limit (BeamLimit; nil: none), wrapped here once as the Drive's Limit, deps.ringOf the plan ring a laser hangs on by
--     its model's name (StadiumLaserStops.ringOf; nil: none), deps.plan the venue's plan (the rows' Aim by
--     BindingKey, the floor's centre and LaserWall); deps.warn says each reason once. With no values.scan or no plan it
--     warns once and every laser runs its built fan
--   LaserFan.looks(values, levels, club, widthScale, fanHalf, sweep) -> { [string]: Values }
--     each level's look over values, ECLIPSE's per-level beams (RaveRigRoom's beamValues), put in values.looks by the
--     caller, made once: levels and club give LaserT, LaserWidth and SweepScale (club Show.RoomClub's). A look's laserT is
--     its LaserT, its width its LaserWidth times widthScale, and its sweep (the share a scan window's pan takes) the
--     ECLIPSE span's growth over Club's: fanHalf + sweep * SweepScale over the same at club's scale. The brightnesses stay
--     values'
--   LaserFan.look(fan, level)
--     the look for this frame: values.looks[level], else (nil, or a level with none: Club) values itself. A change
--     rewrites each beam's Transparency on its next lit frame and casts it again at its new aim
--   LaserFan.bind(fan, model, old?) -> Laser?
--     the laser's record: its beams by their Attachment1's number, each one's built end as a plan yaw, a level reach and
--     a rise from the Origin (world studs), the fan from its first and last beams (FixturePose.fan), and its scan: the
--     bearing from its lens to the bowl's centre and its class's window (LaserScan), read here once. A laser whose row
--     has no class warns once and runs its built fan. nil (not a laser) when the model has no Lens with an Origin and a
--     first target; warned once when it has a target its beams don't reach in order. old is the record it replaces: the
--     lens and beams old holds keep the built values old read, so a bind during the show never takes the show's for built,
--     and the same lens keeps old's built origin and drop, so a bind mid-ride never takes a lowered lens for built
--   LaserFan.ride(fan, l, drop)
--     the laser's ring has fallen drop from its built height. Its aims hold their crossing of the wall (RingRipple.laserPitch
--     of each aim's pitch from the built origin), so nothing dips under the wall top: a lit beam's end moves now at its last
--     length, so a frame with no write (a held cue) keeps it; a dark one's on its next lit frame. A beam casts again when
--     the drop moved by values.step since its last cast
--   LaserFan.write(fan, l, f, colours, dt, gate?)
--     the room's laser frame f on the laser through LaserSystem.drive. With f.shape (RoomTypes.LaserShape) every beam takes the
--     shape in place of its ray: lit at FixturePose.level of the shape's level, the accent's colour (white on its white, as
--     a white ray is), its Transparency, Brightness and width as a ray's, aimed at its share of the fan up the column
--     TowerShapes picks from the plan's Pylons and the laser's row, at values.shapes, its length the aim's reach: no scan
--     window, reach or clip, only the cast. It casts when the offset moved, at the refresh, or on its first lit frame.
--     A laser with no tower, or a fan with no values.shapes, stays dark, warned once. Otherwise beam k from ray k: its level FixturePose.rayLevel,
--     through gate (nil: none; StadiumRig's turns, LaserGroups.level, for a frame neither shaped nor limited) where f has the ray, on while over 0. A lit beam's Transparency is seq(values.laserT, level), its Brightness values.brightness times f.brightness
--     (showing a colour, not the palette's white: values.brightnessColour where set, whatever f.brightness, as that cap is
--     what keeps the colour; the level's Transparency fades it), its width values.width times f.width, its colour VenueColours.ray of colours (a ColorSequence made
--     once per colour), with values.emission as its LightEmission where set. With a scan its line runs from the origin at
--     the yaw from the ray's x across the window's pan (times values.sweep, nil: 1) either side of the bearing (FixturePose.rayYaw) and the elevation
--     from the ray's y, from the lowest its yaw may aim (LaserScan.lowest: its line meets the plan's LaserWall at the wall's
--     height, so nothing fires into the floor) to the window's high (LaserScan.pitch), held under the band of the ring
--     the laser hangs on (BeamLimit.under from the built origin, with deps.limit), so no beam fires into its own ring, at most values.reach long (nil: as long as built), wherever
--     the lens faces: all of this is the end attachment's place in lens space, so no built part turns. It casts when x or
--     y changed, or values.refresh seconds (dt adds them up while lit; nil: only on a change) after its last cast, or on
--     its first lit frame; a dark beam doesn't cast. Its end moves when the aim changed or the length moved by
--     values.step. A cast only shortens the line, and rays ignore people, so a beam passes through one. A Speaker laser fires at this aim, not
--     at its speaker. With no scan its
--     line runs across the built fan at its built rise, as long as built, and y is not read. The lens: Transparency
--     values.dim * (1 - the brightest lit level), Color the accent while a lit beam shows it (with none lit, while any of
--     its rays' roles would), else the palette's white; each Color made once per colour
--   LaserFan.writeEngine(fan, l, beams, pair, colours, dt)
--     the laser engine's frame for this laser (brief 51; LaserEngine's Out.beams[i], i the laser's emitter): beam k from
--     engine beam k, lit while its bright gives a level over 0 (FixturePose.level at values.steps), its Transparency
--     seq(values.laserT, level), Brightness and width as a ray's at full (values.brightnessColour for a colour), its
--     colour VenueColours.laser of its role and pair (the track's LaserNames.ColourPair). It aims along the beam's plan
--     direction (dx, dy, dz) as the world's (dx, dz, -dy), held under the band of the ring the laser hangs on
--     (BeamLimit.under from the built origin, with deps.limit), cast from the lens as it stands (a ring laser's live mount),
--     at most BeamLimit.reach of deps.limit long (the bowl's longest line; with no limit values.reach, nil: as long as
--     built), to its first hit. It casts when the direction changed, at the
--     refresh, or on its first lit frame. An engine beam missing for beam k leaves it dark. The lens as write's
--   LaserFan.dark(fan, l)
--     every beam off, the ends kept; each casts again on its next lit frame. The lens at values.dim in white (as built
--     before any write)
--   LaserFan.rest(fan, l)
--     every beam off, each end, width and colour as built and its memos cleared; the lens's Transparency and Color as built
--   fan.drops: { number }?
--     each plan ring's drop (RingRipple's), read by deps.limit's cast (BeamLimit.allowed), which StadiumRig.carry sets
-- Allocation per frame: none beyond the raycast and a riding beam's aim. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.LaserFan. Mirror of studio/club/client/LaserFan.luau.
-- Test: studio/club/tests/show/laser_fan.luau.
local BeamCast = require("./BeamCast")
local BeamLimit = require("./BeamLimit")
local FixturePose = require("./FixturePose")
local LaserScan = require("./LaserScan")
local LaserSystem = require("./LaserSystem")
local RingRipple = require("./RingRipple")
local StadiumRigNames = require("./StadiumRigNames")
local TowerShapes = require("./TowerShapes")
local VenueColours = require("./VenueColours")
local LaserDraw = require("./Show/Laser/LaserDraw")
local LaserNames = require("./Show/Laser/LaserNames")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local BuildNames = require("../DalbitShared/BuildNames")

local R = BuildNames.Rig
local PREFIX = StadiumRigNames.TargetPrefix
local NO_RAY = math.huge -- a ray x and y no ray has (they run -1..1 and 0..1), so the first aim always lands
local NO_LEVEL = -1 -- a level no beam has, so a new look's Transparency lands whatever the beam's level
local NO_OFFSET = 0 -- an offset no shape asks for (the shapes' steps count from 1)

-- the values a laser reads: its beams' Transparency at full, the Brightness and width scales (brightnessColour, a
-- coloured beam's Brightness; nil: brightness), the level's steps, the lens's Transparency with no beam lit (dim),
-- their LightEmission (nil: the built one), a still beam's seconds between casts, the least length change written, the
-- classes' scans (nil: every laser's built fan), a scanning beam's longest length (nil: as long as built), the share of
-- a scan window's pan the look takes (nil: all of it), the tower shapes' fan (nil: none) and the levels' looks (nil: none)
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
	scan: LaserScan.Classes?,
	reach: number?,
	sweep: number?,
	shapes: TowerShapes.Values?,
	looks: { [string]: Values }?,
}
-- a level's beams (Kit's Rave.Levels entry, Show.RoomClub)
export type Look = { LaserT: number, LaserWidth: number, SweepScale: number }
export type Seq = (t: number, level: number) -> NumberSequence
export type Warn = (key: string, message: string) -> ()
-- ray k's level to show, from its own level q and whether it is valid
export type Gate = (k: number, q: number, valid: boolean) -> number
export type Deps = {
	values: Values,
	seq: Seq,
	paramsFor: (name: string) -> RaycastParams,
	limit: BeamLimit.Limit?,
	ringOf: ((name: string) -> number?)?,
	plan: LaserScan.Plan?,
	warn: Warn,
}
-- what the aim keeps per beam: the built reach, rise and length, the last x and y with their lens-local direction and
-- longest length (x and y NO_RAY while a shape's aim holds them, with its offset), and whether a cast is due
-- whatever the ray does
type FanBeam = {
	reach: number,
	rise: number,
	full: number,
	x: number,
	y: number,
	dir: Vector3?,
	max: number,
	due: boolean,
	offset: number,
	-- the look it last showed (the fan's era)
	era: number,
	-- the laser's drop its dir was aimed at, and its drop at its last cast
	drop: number,
	castDrop: number,
	-- the engine's world direction it last aimed along (nil: none)
	world: Vector3?,
}
-- a scanning laser's aim: the bearing to the bowl's centre, its class's window, the centre, and the wall (wallY a world height)
type Scan = {
	bearing: number,
	window: LaserScan.Window,
	centreX: number,
	centreY: number,
	wallR: number,
	wallY: number,
}
export type Laser = {
	name: string,
	unit: LaserSystem.Unit,
	beams: { FanBeam },
	centre: number,
	half: number,
	scan: Scan?,
	-- the origin in the world at the built height, and how far the laser's ring has fallen from it
	from: Vector3,
	drop: number,
	-- its row's tower (nil: none), and the target column for columnOffset (NO_OFFSET: none asked yet)
	tower: number?,
	-- the plan ring it hangs on (nil: none), whose band its scan stays under
	ring: number?,
	column: TowerShapes.Column?,
	columnOffset: number,
}
export type Fan = {
	warn: Warn,
	-- the look showing, and the values looks come from
	values: Values,
	base: Values,
	-- counts the look's changes
	era: number,
	plan: LaserScan.Plan?,
	-- each row's Aim by BindingKey, from the plan once
	aims: { [string]: string },
	-- the plan's towers, the height of its lowest aim and of the floor they stand on (0 with no plan, which has no towers),
	-- each row's tower by BindingKey, and the world height of plan z 0
	pylons: { TowerShapes.Pylon },
	wallZ: number,
	floorZ: number,
	towers: { [string]: number },
	rootZ: number,
	aim: LaserSystem.Aim,
	drive: LaserSystem.Drive,
	-- the one unit drive runs over, and what the aim reads during LaserFan.write
	one: { LaserSystem.Unit },
	laser: Laser?,
	frame: RoomTypes.LaserFrame?,
	-- the engine's beams for the laser being written (nil: a room frame or none), and the track's colour pair
	engine: { LaserDraw.BeamOut }?,
	pair: LaserNames.ColourPair?,
	colours: VenueColours.Colours?,
	dt: number,
	gate: Gate?,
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

-- the beam's world unit direction at the ray's x and y (y only with a scan), and its longest length
local function worldAt(fan: Fan, l: Laser, e: FanBeam, x: number, y: number): (Vector3, number)
	local scan = l.scan
	if scan == nil then
		local yaw = FixturePose.rayYaw(x, l.centre, l.half)
		return Vector3.new(e.reach * math.cos(yaw), e.rise, -e.reach * math.sin(yaw)).Unit, e.full
	end
	local window = scan.window
	local share = fan.values.sweep
	local yaw = FixturePose.rayYaw(x, scan.bearing, if share ~= nil then window.pan * share else window.pan)
	local from = l.from
	local low = LaserScan.lowest(from.X, from.Y, from.Z, yaw, scan.centreX, scan.centreY, scan.wallR, scan.wallY)
	local pitch = RingRipple.laserPitch(LaserScan.pitch(window, low, y), low, l.drop, scan.wallY - from.Y)
	local ring, limit = l.ring, fan.limit
	if ring ~= nil and limit ~= nil then
		-- the lens and its ring fall together, so the built origin under the built band holds at any drop
		pitch = BeamLimit.under(limit, ring, from.X, from.Y, from.Z, yaw, pitch)
	end
	local dx, dy, dz = LaserScan.direction(yaw, pitch)
	local reach = fan.values.reach
	return Vector3.new(dx, dy, dz), if reach ~= nil then reach else e.full
end

-- beam k's lens-local direction and longest length at the ray's x and y, kept until either changes
local function aimAt(fan: Fan, l: Laser, e: FanBeam, x: number, y: number): Vector3
	local dir = e.dir
	if dir ~= nil and x == e.x and y == e.y and e.drop == l.drop then
		return dir
	end
	local world, max = worldAt(fan, l, e, x, y)
	local made = l.unit.lens.CFrame:VectorToObjectSpace(world)
	e.dir = made
	e.max = max
	e.drop = l.drop
	return made
end

-- a lit beam's Shot at its level and colour, whichever aim it has
local function styleShot(
	fan: Fan,
	values: Values,
	seq: Seq,
	out: LaserSystem.Shot,
	f: RoomTypes.LaserFrame,
	colours: VenueColours.Colours,
	colour: ShowTypes.Vec3,
	q: number
)
	out.level = q
	out.t = seq(values.laserT, q)
	local tinted = values.brightnessColour
	out.brightness = if tinted ~= nil and colour ~= colours.palette.white
		then tinted
		else values.brightness * f.brightness
	out.width = values.width * f.width
	out.key = keyOf(fan, colour)
end

-- the laser's target column for this offset, found when the offset changes; nil, warned once, with no tower or column
local function columnFor(fan: Fan, l: Laser, offset: number): TowerShapes.Column?
	if l.columnOffset == offset then
		return l.column
	end
	local tower, from = l.tower, l.from
	local column = if tower ~= nil then TowerShapes.column(fan.pylons, tower, offset, from.X, -from.Z) else nil
	l.column, l.columnOffset = column, offset
	if column == nil then
		fan.warn(l.name .. ":tower", "laser " .. l.name .. " has no tower in the plan; it stays dark in a tower shape")
	end
	return column
end

-- beam k's aim at the shape, kept until its offset changes or a ray takes the beam; true when it moved
local function aimAtShape(
	fan: Fan,
	shapes: TowerShapes.Values,
	l: Laser,
	e: FanBeam,
	shape: RoomTypes.LaserShape,
	column: TowerShapes.Column,
	k: number
): boolean
	if e.dir ~= nil and e.x == NO_RAY and e.offset == shape.offset then
		return false
	end
	local from = l.from
	local z = TowerShapes.height(shapes, fan.floorZ, fan.wallZ, column.z, k, #l.beams)
	local x, y, w, reach = TowerShapes.aim(from.X, from.Y, from.Z, column, fan.rootZ + z, shapes.past)
	e.dir = l.unit.lens.CFrame:VectorToObjectSpace(Vector3.new(x, y, w))
	e.max = reach
	e.x, e.y, e.offset = NO_RAY, NO_RAY, shape.offset
	return true
end

-- the Shot for beam k of a laser whose frame has a shape
local function shootShape(
	fan: Fan,
	values: Values,
	seq: Seq,
	out: LaserSystem.Shot,
	u: LaserSystem.Unit,
	f: RoomTypes.LaserFrame,
	shape: RoomTypes.LaserShape,
	colours: VenueColours.Colours,
	l: Laser,
	k: number
)
	local e = l.beams[k]
	local colour = if shape.white then colours.palette.white else colours.accent
	out.accented = colour ~= colours.palette.white
	local shapes = values.shapes
	local column = columnFor(fan, l, shape.offset)
	if shapes == nil then
		fan.warn("shapes", "a tower shape's frame came with no values.shapes; its lasers stay dark")
	end
	local q = FixturePose.level(shape.level, values.steps)
	if shapes == nil or column == nil or q <= 0 then
		e.due = true
		return
	end
	local b = u.beams[k]
	b.since += fan.dt
	local refresh = values.refresh
	local moved = aimAtShape(fan, shapes, l, e, shape, column, k)
	local fire = e.due or moved or (refresh ~= nil and b.since >= refresh)
	if fire then
		b.since, e.due = 0, false
	end
	out.dir, out.max, out.fire = e.dir, e.max, fire
	styleShot(fan, values, seq, out, f, colours, colour, q)
end

-- the world direction of an engine beam, held under the band of the laser's ring
local function engineWorld(fan: Fan, l: Laser, b: LaserDraw.BeamOut): Vector3
	local ring, limit = l.ring, fan.limit
	if ring == nil or limit == nil then
		return Vector3.new(b.dx, b.dz, -b.dy)
	end
	local yaw = math.atan2(b.dy, b.dx)
	local pitch = math.atan2(b.dz, math.sqrt(b.dx * b.dx + b.dy * b.dy))
	local from = l.from
	local held = BeamLimit.under(limit, ring, from.X, from.Y, from.Z, yaw, pitch)
	if held == pitch then
		return Vector3.new(b.dx, b.dz, -b.dy)
	end
	return Vector3.new(LaserScan.direction(yaw, held))
end

-- the Shot for beam k of a laser written from the engine (LaserFan.writeEngine's)
local function shootEngine(
	fan: Fan,
	values: Values,
	seq: Seq,
	out: LaserSystem.Shot,
	u: LaserSystem.Unit,
	l: Laser,
	beams: { LaserDraw.BeamOut },
	colours: VenueColours.Colours,
	k: number
)
	local e = l.beams[k]
	local b = beams[k]
	local q = if b ~= nil and b.lit then FixturePose.level(b.bright, values.steps) else 0
	if b == nil or q <= 0 then
		e.due = true
		return
	end
	local colour = VenueColours.laser(colours, b.colour, fan.pair)
	out.accented = colour ~= colours.palette.white
	local beam = u.beams[k]
	beam.since += fan.dt
	local world = engineWorld(fan, l, b)
	local refresh = values.refresh
	local moved = e.world ~= world or e.dir == nil
	if moved then
		e.world = world
		e.dir = u.lens.CFrame:VectorToObjectSpace(world)
		local limit = fan.limit
		local reach = if limit ~= nil then BeamLimit.reach(limit) else values.reach
		e.max = if reach ~= nil then reach else e.full
		e.x, e.y = NO_RAY, NO_RAY
	end
	local fire = e.due or moved or (refresh ~= nil and beam.since >= refresh)
	if fire then
		beam.since, e.due = 0, false
	end
	out.dir, out.max, out.fire = e.dir, e.max, fire
	out.level = q
	out.t = seq(values.laserT, q)
	local tinted = values.brightnessColour
	out.brightness = if tinted ~= nil and colour ~= colours.palette.white then tinted else values.brightness
	out.width = values.width
	out.key = keyOf(fan, colour)
end

-- the Shot for beam k of the laser being written (LaserFan.write's or writeEngine's)
local function shoot(fan: Fan, values: Values, seq: Seq, out: LaserSystem.Shot, u: LaserSystem.Unit, k: number)
	local l, f, colours = fan.laser, fan.frame, fan.colours
	if l == nil or colours == nil then
		return
	end
	local e = l.beams[k]
	if e.era ~= fan.era then
		e.era, e.dir, e.due, e.world = fan.era, nil, true, nil
		u.beams[k].level = NO_LEVEL
	end
	local engine = fan.engine
	if engine ~= nil then
		shootEngine(fan, values, seq, out, u, l, engine, colours, k)
		return
	end
	if f == nil then
		return
	end
	local shape = f.shape
	if shape ~= nil then
		shootShape(fan, values, seq, out, u, f, shape, colours, l, k)
		return
	end
	local ray = f.rays[k]
	local colour = if ray ~= nil then VenueColours.ray(colours, ray.role) else colours.palette.white
	out.accented = colour ~= colours.palette.white
	local q = FixturePose.rayLevel(ray, values.steps)
	local gate = fan.gate
	if gate ~= nil and ray ~= nil then
		q = gate(k, q, ray.valid)
	end
	if ray == nil or q <= 0 then
		e.due = true
		return
	end
	local b = u.beams[k]
	b.since += fan.dt
	local refresh = values.refresh
	local y = if l.scan ~= nil then ray.y else e.y
	local step = values.step
	local fire = e.due
		or ray.x ~= e.x
		or y ~= e.y
		or (refresh ~= nil and b.since >= refresh)
		or (step ~= nil and math.abs(l.drop - e.castDrop) >= step)
	out.dir = aimAt(fan, l, e, ray.x, y)
	e.x, e.y = ray.x, y
	if fire then
		b.since, e.due, e.castDrop = 0, false, l.drop
	end
	out.max, out.fire = e.max, fire
	styleShot(fan, values, seq, out, f, colours, colour, q)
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

-- each row's Aim by BindingKey
local function aimsOf(plan: LaserScan.Plan?): { [string]: string }
	local aims: { [string]: string } = {}
	if plan ~= nil then
		for _, row in plan.Production.Fixtures do
			local aim = row.Aim
			if aim ~= nil then
				aims[row.BindingKey] = aim
			end
		end
	end
	return aims
end

-- each row's tower by BindingKey: the row's Pylon where one of the plan's towers has that Index
local function towersOf(plan: LaserScan.Plan?): { [string]: number }
	local towers: { [string]: number } = {}
	if plan ~= nil then
		local pylons = plan.Production.Pylons
		for _, row in plan.Production.Fixtures do
			if pylons[row.Pylon] ~= nil then
				towers[row.BindingKey] = row.Pylon
			end
		end
	end
	return towers
end

function LaserFan.new(deps: Deps): Fan
	local values, seq, paramsFor, limit, plan = deps.values, deps.seq, deps.paramsFor, deps.limit, deps.plan
	local fan: Fan
	local sequences: { [string]: ColorSequence } = {}
	local lensColours: { [string]: Color3 } = {}
	local step = values.step
	if plan == nil or values.scan == nil then
		deps.warn("scan", "the lasers have no scan values or no plan; each runs its built fan")
	end
	fan = {
		warn = deps.warn,
		values = values,
		base = values,
		era = 0,
		plan = plan,
		aims = aimsOf(plan),
		pylons = if plan ~= nil then plan.Production.Pylons else {},
		wallZ = if plan ~= nil then plan.Production.LaserWall.Z else 0,
		floorZ = if plan ~= nil then plan.Production.Spots.Floor.Centre.z else 0,
		towers = towersOf(plan),
		rootZ = if plan ~= nil then plan.Root.z else 0,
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
		frame = nil,
		engine = nil,
		pair = nil,
		colours = nil,
		dt = 0,
		gate = nil,
		drops = nil,
		limit = limit,
		ringOf = deps.ringOf,
		keys = {},
		sequences = sequences,
		lensColours = lensColours,
	}
	return fan
end

function LaserFan.looks(
	values: Values,
	levels: { [string]: Look },
	club: Look,
	widthScale: number,
	fanHalf: number,
	sweep: number
): { [string]: Values }
	local out: { [string]: Values } = {}
	local clubSpan = fanHalf + sweep * club.SweepScale
	for level, L in levels do
		local look = table.clone(values)
		look.laserT = L.LaserT
		look.width = L.LaserWidth * widthScale
		look.sweep = (fanHalf + sweep * L.SweepScale) / clubSpan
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

-- the laser's scan from a lens whose origin stands at from, or nil: the fan has none, or (warned) its row has no class
local function scanOf(fan: Fan, name: string, from: Vector3): Scan?
	local classes, plan = fan.values.scan, fan.plan
	if classes == nil or plan == nil then
		return nil
	end
	local aim: string? = fan.aims[name]
	local window = if aim ~= nil then LaserScan.window(classes, plan.Production.Names.LaserAim, aim) else nil
	if window == nil then
		fan.warn(name .. ":scan", "laser " .. name .. " has no scan class in the plan; it runs its built fan")
		return nil
	end
	local centre = plan.Production.Spots.Floor.Centre
	local wall = plan.Production.LaserWall
	return {
		bearing = LaserScan.bearing(from.X, from.Z, centre.x, centre.y),
		window = window,
		centreX = centre.x,
		centreY = centre.y,
		wallR = wall.R,
		wallY = plan.Root.z + wall.Z,
	}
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
	local drop = if old ~= nil and same then old.drop else 0
	local beams: { FanBeam } = {}
	local first, last = 0, 0
	for k, b in bound do
		local d = cf * b.target.Position - here
		-- world -Z is plan +y, so the plan yaw is atan2(-dZ, dX)
		local yaw = math.atan2(-d.Z, d.X)
		first = if k == 1 then yaw else first
		last = yaw
		beams[k] = {
			reach = math.sqrt(d.X * d.X + d.Z * d.Z),
			rise = d.Y,
			full = d.Magnitude,
			x = NO_RAY,
			y = NO_RAY,
			dir = nil,
			max = d.Magnitude,
			due = true,
			offset = NO_OFFSET,
			era = fan.era,
			drop = drop,
			castDrop = drop,
			world = nil,
		}
	end
	local centre, half = FixturePose.fan(first, last)
	local unit = LaserSystem.unit(lens, origin.Position, bound)
	if old ~= nil then
		keepBuilt(unit, old)
	end
	return {
		name = model.Name,
		unit = unit,
		beams = beams,
		centre = centre,
		half = half,
		scan = scanOf(fan, model.Name, from),
		from = from,
		drop = drop,
		tower = fan.towers[model.Name],
		ring = if fan.ringOf ~= nil then fan.ringOf(model.Name) else nil,
		column = nil,
		columnOffset = NO_OFFSET,
	}
end

function LaserFan.ride(fan: Fan, l: Laser, drop: number)
	if drop == l.drop then
		return
	end
	l.drop = drop
	local u = l.unit
	for k, e in l.beams do
		local b = u.beams[k]
		if e.dir ~= nil and e.x ~= NO_RAY and b.beam.Enabled then
			local dir = aimAt(fan, l, e, e.x, e.y)
			BeamCast.place(b.target, u.origin, dir, b.length)
			b.dir = dir
		end
	end
end

function LaserFan.write(
	fan: Fan,
	l: Laser,
	f: RoomTypes.LaserFrame,
	colours: VenueColours.Colours,
	dt: number,
	gate: Gate?
)
	fan.laser, fan.frame, fan.colours, fan.dt, fan.gate = l, f, colours, dt, gate
	fan.engine = nil
	fan.one[1] = l.unit
	LaserSystem.drive(fan.one, fan.aim, fan.drive)
end

function LaserFan.writeEngine(
	fan: Fan,
	l: Laser,
	beams: { LaserDraw.BeamOut },
	pair: LaserNames.ColourPair?,
	colours: VenueColours.Colours,
	dt: number
)
	fan.laser, fan.frame, fan.colours, fan.dt, fan.gate = l, nil, colours, dt, nil
	fan.engine, fan.pair = beams, pair
	fan.one[1] = l.unit
	LaserSystem.drive(fan.one, fan.aim, fan.drive)
	fan.engine = nil
end

function LaserFan.dark(fan: Fan, l: Laser)
	-- a drive with no frame: every beam's level 0 (its end kept), and the lens follows them
	fan.laser, fan.frame, fan.engine = l, nil, nil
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
	l.drop = 0
	for _, e in l.beams do
		e.x, e.y, e.dir, e.due, e.world = NO_RAY, NO_RAY, nil, true, nil
		e.drop, e.castDrop = 0, 0
	end
end

return table.freeze(LaserFan)
