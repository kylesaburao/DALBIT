--!strict
-- ECLIPSE's lasers on the laser engine (brief 55 items 5, 10, 11, 12 and 14; brief 51 items 45, 77 and 81): Build's thin
-- glue over ClubLaserLayout's pieces. Each laser is a Model named its emitter's id (Kit.LaserRigNames.Set's name and
-- its place in the set's plan list, as RigRows.eclipseId names it: Booth1-4, Walls1-6, Stacks1-2), holding the Lens
-- (BuildNames.Rig.Lens) with an Attachment Origin (BuildNames.Rig.Origin) on its front face and, per beam of its set
-- (Kit.ShowVenues.eclipse.Rig.Sets' Beams), an Attachment BuildNames.Rig.TargetPrefix .. k and a Beam from Origin to it,
-- built dark: the binding EclipseLasers and LaserFan read. The targets fan level over LASER_FAN, each LASER_MAX_REACH
-- (the club box's diagonal) from the lens, so a beam's cast reaches any wall; the engine aims and lights them.
--   ClubLasers.dims() -> ClubLaserLayout.Dims        -- the layout's sizes from Kit.Detail (ClubLaserLayout.dimsOf)
--   ClubLasers.make(name, pieces, beams) -> Model     -- a laser from its pieces, with its lens's Origin, targets and beams
--   ClubLasers.eclipse(m, zStack, zCeil)
--     the twelve lasers into model m, each with its mount, the booth's and the walls' the bar unit (brief 51 item 48;
--     ClubLaserLayout.barUnit, a lens per beam of its set) and the stacks' the yoke unit: the booth's four
--     (Plan.CLUB_LASERS_BOOTH) hung under one slim
--     bar (a part of m, LaserBar) between the speaker stacks' inner faces (Plan.DJ_CLUB_SPEAKERS) through the units'
--     centres, its top at zStack (the stacks' tops), each on its own hang bolt; the
--     wall set's six (Plan.CLUB_LASERS_WALL), the north glass's pair hung on pendants from the ceiling at zCeil and the
--     others standing on stand-off brackets Plan.CLUB_LASER_STANDOFF behind their lenses; the stacks' two
--     (Plan.CLUB_LASERS) standing on the stacks' tops at zStack, each centred on its stack and aimed at the floor's centre
--     (Plan.CLUB_LASER_FLOOR). Every lens's centre is its plan tuple's point (the stacks': the set's Kit Lens over the
--     club's floor). Errors when a booth tuple isn't aimed along the stacks' line's normal
-- Every part: Housing in ClubFixture, Metal ClubMetal, every lens (the Lens and a bar's row-mates) ClubBlue and the Cable
-- ClubCable (decor, no shadow), the Cup ClubCable and the Grip ClubHalo, the halo's hanger's finishes. ModuleScript at
-- ServerStorage.DalbitBuild.Build.ClubLasers. Mirror of studio/build/Build/ClubLasers.luau. Test (the layout and the
-- names): studio/build/tests/club_lasers.luau.
local BuildNames = require("../BuildNames")
local ClubLaserLayout = require("./ClubLaserLayout")
local Kit = require("../Kit")

type Piece = ClubLaserLayout.Piece
type Point = ClubLaserLayout.Point

local Plan, D, F = Kit.Plan, Kit.Detail, Kit.Finish
local RN = BuildNames.Rig
local SHAPE, ROLE = ClubLaserLayout.Shape, ClubLaserLayout.Role
local SETS = Kit.LaserRigNames.Set
local RIG = Kit.ShowVenues.eclipse.Rig

-- the decor of Club.laser's lens and the halo's cable: no collision, no touch, no shadow
local DECOR = table.freeze({ decor = true, CastShadow = false })
-- each role's finish and options (nil: Kit.finish's defaults)
local FINISH = table.freeze({
	[ROLE.Housing] = { finish = F.ClubFixture },
	[ROLE.Metal] = { finish = F.ClubMetal },
	[ROLE.Lens] = { finish = F.ClubBlue, opts = DECOR },
	[ROLE.Cable] = { finish = F.ClubCable, opts = DECOR },
	[ROLE.Cup] = { finish = F.ClubCable },
	[ROLE.Grip] = { finish = F.ClubHalo },
})
-- the wall whose lasers hang on pendants: the north glass (its inner face looks south), which carries no bracket
local PENDANT_FACE = Plan.FACE_S
-- a tuple's fields (RigTypes.TUPLE: x, y, z, yaw; the wall set's face sixth)
local X, Y, Z, YAW, FACE = 1, 2, 3, 4, 6

local ClubLasers = {}

function ClubLasers.dims(): ClubLaserLayout.Dims
	return ClubLaserLayout.dimsOf(D)
end

-- the lens's Origin on its front face and, per beam, a target and a dark Beam (Club.laser's look)
local function beamsOn(lens: BasePart, beams: number)
	local face = Vector3.new(D.CLUB_LINE / 2, 0, 0)
	local origin = Instance.new("Attachment")
	origin.Name = RN.Origin
	origin.Position = face
	origin.Parent = lens
	local fan = math.rad(D.LASER_FAN)
	for k = 1, beams do
		local phi = if beams > 1 then fan * (k - 1) / (beams - 1) - fan / 2 else 0
		local target = Instance.new("Attachment")
		target.Name = RN.TargetPrefix .. tostring(k)
		-- the lens's X is its aim and its -Z plan left (Kit.yaw)
		target.Position = face + Vector3.new(math.cos(phi), 0, -math.sin(phi)) * D.LASER_MAX_REACH
		target.Parent = lens
		local beam = Instance.new("Beam")
		beam.Attachment0 = origin
		beam.Attachment1 = target
		beam.Color = ColorSequence.new(Kit.LightColorBlue)
		beam.Width0 = D.LASER_WIDTH
		beam.Width1 = D.LASER_WIDTH
		beam.Transparency = NumberSequence.new(D.LASER_T)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = lens
	end
end

-- the part of piece p in model m
local function partOf(m: Instance, p: Piece): BasePart
	local look = FINISH[p.role]
	if p.shape == SHAPE.Post then
		return Kit.cylinder(m, p.name, p.x, p.y, p.z - p.sz / 2, p.z + p.sz / 2, p.sa / 2, look.finish, look.opts)
	end
	return Kit.boxAt(m, p.name, p.x, p.y, p.z, p.sa, p.sb, p.sz, p.yaw, look.finish, look.opts)
end

function ClubLasers.make(name: string, pieces: { Piece }, beams: number): Model
	local m = Instance.new("Model")
	m.Name = name
	local lens: BasePart? = nil
	for _, p in pieces do
		local part = partOf(m, p)
		if p.name == RN.Lens then
			lens = part
		end
	end
	assert(lens ~= nil, "ClubLasers.make: laser " .. name .. " has no lens piece")
	beamsOn(lens, beams)
	return m
end

local function point(t: { number }): Point
	return { x = t[X], y = t[Y], z = t[Z] }
end

-- the booth: one bar between the stacks' inner faces through the units' centres, the units hung under it
local function booth(m: Model, d: ClubLaserLayout.Dims, zTop: number)
	local rows = Plan.CLUB_LASERS_BOOTH
	local lenses: { Point } = {}
	for _, t in rows do
		assert(t[YAW] == rows[1][YAW], "ClubLasers: the booth's lasers don't share one aim")
		table.insert(lenses, point(t))
	end
	local yaw = rows[1][YAW]
	assert(math.abs(math.sin(math.rad(yaw))) < 1e-9, "ClubLasers: the booth's lasers don't aim across the stacks' line")
	local beams = RIG.Sets[SETS.Booth].Beams
	local u = ClubLaserLayout.barUnit(d, beams)
	local x = ClubLaserLayout.centreOf(u, lenses[1], yaw)
	local south, north = Plan.DJ_CLUB_SPEAKERS[1], Plan.DJ_CLUB_SPEAKERS[2]
	local bar, units = ClubLaserLayout.bar(d, u, lenses, yaw, { x, south[4] }, { x, north[2] }, zTop)
	partOf(m, bar)
	for k, pieces in units do
		ClubLasers.make(SETS.Booth .. tostring(k), pieces, beams).Parent = m
	end
end

function ClubLasers.eclipse(m: Model, zStack: number, zCeil: number)
	local d = ClubLasers.dims()
	booth(m, d, zStack)
	local wallBeams = RIG.Sets[SETS.Walls].Beams
	local u = ClubLaserLayout.barUnit(d, wallBeams)
	for k, t in Plan.CLUB_LASERS_WALL do
		local pieces = if t[FACE] == PENDANT_FACE
			then ClubLaserLayout.pendant(d, u, point(t), t[YAW], zCeil)
			else ClubLaserLayout.bracket(d, u, point(t), t[YAW], Plan.CLUB_LASER_STANDOFF)
		ClubLasers.make(SETS.Walls .. tostring(k), pieces, wallBeams).Parent = m
	end
	local floor = Plan.CLUB_LASER_FLOOR
	for k, q in Plan.CLUB_LASERS do
		local yaw = math.deg(math.atan2(floor[Y] - q[Y], floor[X] - q[X]))
		local pieces = ClubLaserLayout.onTop(d, q[X], q[Y], zStack, yaw)
		ClubLasers.make(SETS.Stacks .. tostring(k), pieces, RIG.Sets[SETS.Stacks].Beams).Parent = m
	end
end

return table.freeze(ClubLasers)
