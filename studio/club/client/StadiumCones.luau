--!strict
-- The stadium heads' drawn light cones and floor patches (brief 44 answers 2 to 5, brief 46 item 66), for StadiumRig when
-- the venue's Beams set every cone value (VenueBeams.hasCones). Roblox glue over ConeShape's maths; client-side, nothing replicates.
-- Each bound head with a lens and a core beam gets, once per bind of its model (kept across a rebind of the same model):
-- a carrier part in one client Folder under workspace (StadiumRigNames.ConesFolder, outside the rig, so the rig's
-- DescendantAdded watch and StadiumHeads' lens beams never see it), anchored, with no collision, query, touch or shadow
-- and fully transparent, carried at the lens by StadiumHeads.carry (moved with the Tilt in the frame's one BulkMoveTo).
-- It holds two Attachments, at the axis's start and at the cone's length along it, and two Beams between them, ECLIPSE's
-- way of drawing a head (ClubRigHeads, Build/Club's headBeams): a core and a wider glow, FaceCamera on, look.segments
-- segments, no curve, Brightness the venue's coneBrightness, LightEmission, LightInfluence, ZOffset and texture the built
-- core beam's, the glow instead showing the venue's glowTexture once over its length. The core's Width0 is the lens's
-- diameter (the built core's Width0) and its Width1 ConeShape.farWidth at its length, opening at the venue's head angle up
-- to look.widthCap studs; the glow's are those times glowWidth. The core's opacity at the lens is ConeShape.coreOpacity at
-- the head's level, the glow's ConeShape.glowOpacity of that, both times the share left near the viewer
-- (ConeShape.closeShare, in look.closeSteps steps). Each fades by ConeShape.fadeTransparency over ConeShape.FADE_POINTS to
-- ConeShape.SHAFT_END_T at the far end, so no far edge shows. The cone's axis is the built core beam's Attachment0 to
-- Attachment1, in the lens's own space. It
-- also holds the pool, one soft gradient where the axis lands on an upward face: a see-through part (StadiumRigNames.Pool,
-- patchThick across) lying on the surface hit, lifted patchLift, its X along the beam's lean and its Y the surface's
-- normal, holding two Attachments on its X and one Beam between them, a flat quad over the pool's whole ellipse. The quad
-- shows the venue's image (values.image, a white radial gradient) once over its length and width (TextureMode Stretch),
-- so the image's own alpha is the falloff. A Beam, not a Decal or a SurfaceGui: LightEmission POOL_EMISSION adds it to the
-- dark floor and LightInfluence POOL_INFLUENCE keeps the scene's light off it, Color tints the white image, and a new size
-- is two attachments and a width, with no part to resize (FaceCamera off, lying flat by POOL_FACE, Segments POOL_SEGMENTS,
-- Brightness the venue's patchBrightness). Its rim radius is the cone's far radius times patchHaloScale, stretched
-- along the lean (ConeShape.stretch and lean). Its Transparency is uniform: seq(patchT, level), the level held at a full
-- one as the beams' is, so a flash's boost never makes a pool brighter than its peak. With no image the cones
-- draw no pools, warned once.
--   StadiumCones.poolAxes() -> (x, y)
--     a pool attachment's X and Y in its part's space: X along the part's and Y across the floor, the Beam's width
--   StadiumCones.new(root, values, warn, bodies) -> Cones
--     the cones' folder made under workspace and the raycast's params: Exclude the rig root, that folder, every
--     character and the NPC body folders named by bodies (BeamCast.characters), so the cones end on whatever else the
--     axis hits first. No values.image warns once through warn: no cone gets a pool
--   StadiumCones.relist(cones)
--     the params' list built again (a character or body folder arrived: StadiumRig.watch)
--   StadiumCones.bind(cones, index, h)
--     the head h (StadiumHeads' record, manifest index index) given its cone: the one it had if its model is the same
--     (its carrier carried again on the new record), else a new one (the old destroyed). A head with no lens, core beam
--     or core attachments gets none, warned once per head. Its SpotLight is off from now on (StadiumHeads.light keeps it
--     off with values.cones)
--   StadiumCones.drop(cones, index)
--     that head's cone destroyed, its beams and pool with its carrier (it left the rig)
--   StadiumCones.update(cones, index, h, moved, dt, parts, frames, seq, look)
--     after StadiumHeads.step and light: the cone's light from h.lit (both beams on while lit, their Color the head's
--     colour, their Brightness coneBrightness at any level; the pool's quad's Color the
--     head's colour and its Transparency seq(patchT, level) at the peak's level at most, which the viewer's distance never
--     touches), each written only
--     when the level step or colour changes, and both beams' Transparency written only when the level step or the
--     viewer's close step changes. The viewer is workspace.CurrentCamera, read once per sweep of the cones; with no camera
--     a beam doesn't dim, warned once. While lit it casts workspace:Raycast from the lens along the axis for coneReach when the head moved
--     this frame (moved: StadiumHeads.step's answer) or coneRefresh seconds after its last cast or on its first lit
--     frame. The cone has one length, the smallest of coneReach, its stop on the plan's floor plane (world Y floorY plus
--     lift, normal up, always, so its far ring never reaches the floor's surface) and its stop on the axis hit's plane
--     (when there is a hit), each by ConeShape.planeStop with the cone's true radius, which is never under the drawn
--     width's, so a leaning cone stops short of its axis's hit and fades out above the floor. The far attachment and both
--     Width1s are written at once when the length is shorter than the one written, so the far ring is never under a plane,
--     and when longer only once it grew by coneStep or more. With
--     a hit on an upward face (ConeShape.landsOn at ConeShape.LAND_MIN_NY) the pool's frame goes into parts and frames and
--     its quad's size is written when either diameter moved by coneStep or more; with no hit or any other face the quad
--     is disabled and the pool stays where it was. look (nil, the ordinary path: none) is a special moment's
--     (ConeShape.PoolLook; StadiumMoments): the pool's Transparency seq(look.patchT, level) in place of patchT, written also
--     when that strength moves, and both its diameters times ConeShape.poolScale, a cast due when its blend moves, so a still
--     head follows it. With no look the pool is the ordinary one again
--   StadiumCones.feed(cones, landing)
--     every lit cone that landed on an upward face fed to the landing light (LandingRig.add, keyed by its head's index):
--     the hit of its last cast, the cone's own radius there (its pool's halo is wider), the axis's start at the lens,
--     its level and colour
--   StadiumCones.landed(cones, landing, seq)
--     after LandingRig.commit: a cone whose spot holds a real light draws no pool (its quad off); a lit cone without one
--     keeps its pool at LandingRig.tone of its strength; written only when either changes. Never called with the landing
--     light off, so every pool is then the ordinary one
--   StadiumCones.dark(cones, index)
--     both beams and the pool's quad off (the head is dark)
--   StadiumCones.close(cones, heads)
--     every cone destroyed, each carrier first taken off its head (heads: StadiumRig's by index), and the folder
-- Allocation per frame: none but the camera's one frame, the pools' and moved heads' frames and a quad's two positions when
-- its size moved a step; the colour sequence once per colour change; the beams' fades once per level and close step in a
-- Cones record's cache.
-- State: each Cones record's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumCones.
-- Mirror of studio/club/client/StadiumCones.luau. Test: studio/club/tests/stadium_render_heads.luau.
local BeamCast = require("./BeamCast")
local ConeShape = require("./ConeShape")
local FixturePose = require("./FixturePose")
local LandingRig = require("./LandingRig")
local StadiumHeads = require("./StadiumHeads")
local StadiumRigNames = require("./StadiumRigNames")

type Head = StadiumHeads.Head

-- which attachment axis carries the pool's face normal: a FaceCamera-off Beam's width runs along its attachments' Y (Play
-- showed it, and Roblox doesn't document it), so the normal goes on Z and the width lies in the floor
local POOL_FACE: ConeShape.Axis = ConeShape.Axis.Z
local HIDDEN = 1 -- a part's Transparency when fully see-through (Roblox's top)
local NEVER = -1 -- a written level, channel or size no cone ever has, so the first write always lands
local POOL_IMAGE_WARNING = "pool:image" -- the once-only key of the warning that the venue has no pool image
local CAMERA_WARNING = "cones:camera" -- the once-only key of the warning that there is no camera to dim the beams for
-- a pool's normal and its X in its own part's space: the part's Y is the surface's normal, its X the beam's lean
local POOL_NORMAL: ConeShape.Vec = table.freeze({ x = 0, y = 1, z = 0 })
local POOL_LEAN: ConeShape.Vec = table.freeze({ x = 1, y = 0, z = 0 })
-- what makes a stretched image lie once along a Beam (TextureLength under TextureMode Stretch: the Beam reference's meaning)
local STRETCHED_ONCE = 1
-- what makes a pool's Beam one lit, unshaded quad of the whole image (the Beam reference's meanings, so not Kit's looks):
local POOL_EMISSION = 1 -- LightEmission's top: its colour adds to what is behind it
local POOL_INFLUENCE = 0 -- LightInfluence's bottom: the scene's light doesn't shade it
local POOL_SEGMENTS = 1 -- one straight quad
local POOL_SCROLL = 0 -- TextureSpeed: the image stays still

-- the beams' look: restT and peakT the core's transparency at the lens at restLevel and at a full level, fadePower the
-- power its opacity falls by along the length, segments each beam's Beam.Segments, widthCap (studs) the length past which
-- the width stops growing, closeNear and closeFar (studs) a viewer's distance at which a beam dims to closeMin and at which
-- it doesn't dim, in closeSteps steps
export type Look = {
	restT: number,
	peakT: number,
	restLevel: number,
	fadePower: number,
	segments: number,
	widthCap: number,
	closeNear: number,
	closeFar: number,
	closeMin: number,
	closeSteps: number,
}
-- the venue's cone values (StadiumRig's deps.cones; RigStadium reads them from VenueBeams): angle the full opening
-- (degrees), reach (studs) the length with no hit, refresh (seconds) a still head's casts, step (studs) the least growth in
-- a length, or change in a size, written, brightness the two beams' Beam.Brightness, coreT and glowT the transparencies
-- whose opacities' ratio sets the glow against the core, glowWidth the glow's widths over the core's, look the beams' look,
-- glowTexture the glow's texture, patchT the pool's transparency, patchBrightness its Beam.Brightness, image its
-- Beam.Texture (nil: no pools), haloScale its rim radius over the cone's own, lift and thick (studs) its lift off the
-- surface (and the cone's stop off the plan floor) and its part's size, stretchMax the ellipse's stretch at most, floorY
-- the world height of the venue's plan floor
export type Values = {
	angle: number,
	reach: number,
	refresh: number,
	step: number,
	brightness: number,
	coreT: number,
	glowT: number,
	glowWidth: number,
	look: Look,
	glowTexture: string,
	patchT: number,
	patchBrightness: number,
	image: string?,
	haloScale: number,
	lift: number,
	thick: number,
	stretchMax: number,
	floorY: number,
}
-- a cone's floor pool: its part, its one quad and the quad's two ends
export type Pool = {
	part: Part,
	quad: Beam,
	near: Attachment,
	far: Attachment,
}
export type Cone = {
	model: Model,
	carrier: Part,
	offset: CFrame,
	far: Attachment,
	core: Beam,
	glow: Beam,
	-- the axis in the lens's space: its start at the lens and its unit direction
	origin: Vector3,
	dir: Vector3,
	r0: number,
	tanHalf: number,
	-- nil when the venue has no image
	pool: Pool?,
	-- the last landed cast's hit and the cone's own radius there (the landing light's spot; the drawn pool's halo is
	-- wider)
	at: Vector3,
	radius: number,
	-- the landing light's say on the pool: a real light owns the spot (no pool), else the share of its strength it keeps
	owned: boolean,
	tone: number,
	-- the axis in the world at the last cast, which a moving head makes every frame and a lit one before its first fade
	from: Vector3,
	along: Vector3,
	-- what was last written: the cone's length, the pool's cone-radius diameters and strength, the moment's blend they
	-- stand at, the level, the fades' level and close step, the colour and whether the pool's quad is on
	length: number,
	major: number,
	minor: number,
	patchT: number,
	blend: number,
	level: number,
	fadeLevel: number,
	closeStep: number,
	r: number,
	g: number,
	b: number,
	shown: boolean,
	hit: boolean,
	since: number,
	due: boolean,
	-- the sweep this cone last asked for the viewer in
	sweep: number,
}
-- a level and close step's two fades
type Fade = { core: NumberSequence, glow: NumberSequence }
export type Cones = {
	root: Instance,
	bodies: { string },
	folder: Folder,
	params: RaycastParams,
	values: Values,
	byIndex: { [number]: Cone },
	warn: StadiumHeads.Warn,
	-- the beams' fades by level (a boost's held at a full one) and close step, made once
	fades: { [number]: { [number]: Fade } },
	-- the sweep's count, moved on by the first cone to ask a second time, and the viewer's place read for it
	sweep: number,
	viewer: Vector3?,
}

local StadiumCones = {}

function StadiumCones.relist(cones: Cones)
	local list: { Instance } = { cones.root, cones.folder }
	BeamCast.characters(list, cones.bodies)
	cones.params.FilterDescendantsInstances = list
end

function StadiumCones.new(root: Instance, values: Values, warn: StadiumHeads.Warn, bodies: { string }): Cones
	local folder = Instance.new("Folder")
	folder.Name = StadiumRigNames.ConesFolder
	folder.Parent = workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local cones: Cones = {
		root = root,
		bodies = bodies,
		folder = folder,
		params = params,
		values = values,
		byIndex = {},
		warn = warn,
		fades = {},
		sweep = 0,
		viewer = nil,
	}
	StadiumCones.relist(cones)
	if values.image == nil then
		warn(POOL_IMAGE_WARNING, "the venue's Beams has no PatchImage; its cones draw no floor pools")
	end
	return cones
end

-- an attachment's place in the lens's own space
local function inLens(lens: BasePart, a: Attachment): Vector3
	if a.Parent == lens then
		return a.Position
	end
	return lens.CFrame:PointToObjectSpace(a.WorldPosition)
end

-- the head's lens, its core beam's axis in the lens's space and the lens's offset from the Tilt, or nil (warned)
local function axisOf(cones: Cones, h: Head): (BasePart?, Vector3?, Vector3?, CFrame?)
	local lens, core, offset = h.lens, h.core, StadiumHeads.lensOffset(h)
	local a0 = if core ~= nil then core.Attachment0 else nil
	local a1 = if core ~= nil then core.Attachment1 else nil
	if lens == nil or core == nil or offset == nil or a0 == nil or a1 == nil then
		cones.warn(
			h.model.Name .. ":cone",
			"head " .. h.model.Name .. " has no lens with a core beam between two attachments; it draws no cone"
		)
		return nil, nil, nil, nil
	end
	local from = inLens(lens, a0)
	return lens, from, (inLens(lens, a1) - from).Unit, offset
end

-- a part outside the rig that nothing hits, touches or shadows
local function part(size: Vector3, frame: CFrame, name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = HIDDEN
	p.Size = size
	p.CFrame = frame
	return p
end

-- a new Beam dressed as the core beam, at brightness, one that stays off until lit
local function dressed(core: Beam, brightness: number): Beam
	local b = Instance.new("Beam")
	b.FaceCamera = false
	b.CurveSize0, b.CurveSize1 = 0, 0
	b.LightEmission, b.LightInfluence, b.Brightness, b.ZOffset =
		core.LightEmission, core.LightInfluence, brightness, core.ZOffset
	b.Texture, b.TextureLength, b.TextureMode, b.TextureSpeed =
		core.Texture, core.TextureLength, core.TextureMode, core.TextureSpeed
	b.Color, b.Transparency = core.Color, core.Transparency
	b.Enabled = false
	return b
end

-- an attachment on the carrier at position, in the carrier's space
local function endAt(carrier: Part, position: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = position
	a.Parent = carrier
	return a
end

-- one of the cone's camera-facing beams between its two ends, width0 at the lens; its Width1 comes with the length
local function shaftBeam(core: Beam, values: Values, near: Attachment, far: Attachment, width0: number): Beam
	local b = dressed(core, values.brightness)
	b.FaceCamera = true
	b.Segments = values.look.segments
	b.Width0 = width0
	b.Attachment0, b.Attachment1 = near, far
	return b
end

-- the cone's far end at length: its far attachment on the axis and both beams' far widths
local function lengthen(c: Cone, length: number, values: Values)
	c.length = length
	local width = ConeShape.farWidth(c.r0, values.angle, length, values.look.widthCap)
	c.far.Position = c.origin + c.dir * length
	c.core.Width1, c.glow.Width1 = width, width * values.glowWidth
end

function StadiumCones.poolAxes(): (ConeShape.Vec, ConeShape.Vec)
	return ConeShape.faceAxes(POOL_FACE, POOL_NORMAL, POOL_LEAN)
end

-- an attachment on the pool's part, at its centre until spread, on StadiumCones.poolAxes
local function poolEnd(pool: Part): Attachment
	local ax, ay = StadiumCones.poolAxes()
	local a = Instance.new("Attachment")
	a.CFrame = CFrame.fromMatrix(Vector3.new(0, 0, 0), Vector3.new(ax.x, ax.y, ax.z), Vector3.new(ay.x, ay.y, ay.z))
	a.Parent = pool
	return a
end

-- the pool's see-through part under the carrier, holding its quad of the image, off until the cone lands
local function poolOn(carrier: Part, core: Beam, frame: CFrame, values: Values, image: string): Pool
	local thick = values.thick
	local pool = part(Vector3.new(thick, thick, thick), frame, StadiumRigNames.Pool)
	local near, far = poolEnd(pool), poolEnd(pool)
	local b = dressed(core, values.patchBrightness)
	b.LightEmission, b.LightInfluence = POOL_EMISSION, POOL_INFLUENCE
	b.Segments = POOL_SEGMENTS
	b.Texture, b.TextureMode, b.TextureLength, b.TextureSpeed =
		image, Enum.TextureMode.Stretch, STRETCHED_ONCE, POOL_SCROLL
	b.Width0, b.Width1 = 0, 0
	b.Attachment0, b.Attachment1 = near, far
	b.Parent = pool
	pool.Parent = carrier
	return { part = pool, quad = b, near = near, far = far }
end

-- a new cone for h: its carrier at the lens, its two beams and its patch, or nil (warned)
local function make(cones: Cones, h: Head): Cone?
	local lens, origin, dir, offset = axisOf(cones, h)
	local core = h.core
	if lens == nil or origin == nil or dir == nil or offset == nil or core == nil then
		return nil
	end
	local values = cones.values
	local frame = StadiumHeads.tiltFrame(h) * offset
	local carrier = part(lens.Size, frame, h.model.Name)
	local image = values.image
	local pool = if image ~= nil then poolOn(carrier, core, frame, values, image) else nil
	local near = endAt(carrier, origin)
	local far = endAt(carrier, origin + dir * values.reach)
	local coreBeam = shaftBeam(core, values, near, far, core.Width0)
	local glow = shaftBeam(core, values, near, far, core.Width0 * values.glowWidth)
	glow.Texture, glow.TextureMode, glow.TextureLength = values.glowTexture, Enum.TextureMode.Stretch, STRETCHED_ONCE
	coreBeam.Parent = carrier
	glow.Parent = carrier
	local c: Cone = {
		model = h.model,
		carrier = carrier,
		offset = offset,
		far = far,
		core = coreBeam,
		glow = glow,
		origin = origin,
		dir = dir,
		r0 = core.Width0 / 2,
		tanHalf = ConeShape.tanHalf(values.angle),
		pool = pool,
		at = frame.Position,
		radius = 0,
		owned = false,
		tone = 1,
		from = frame.Position,
		along = dir,
		length = values.reach,
		major = NEVER,
		minor = NEVER,
		patchT = NEVER,
		blend = 0,
		level = NEVER,
		fadeLevel = NEVER,
		closeStep = NEVER,
		r = NEVER,
		g = NEVER,
		b = NEVER,
		shown = false,
		hit = false,
		since = 0,
		due = true,
		sweep = cones.sweep,
	}
	lengthen(c, values.reach, values)
	carrier.Parent = cones.folder
	return c
end

function StadiumCones.bind(cones: Cones, index: number, h: Head)
	if h.spot ~= nil then
		h.spot.Enabled = false
	end
	local old = cones.byIndex[index]
	local same = old ~= nil and old.model == h.model
	if old ~= nil and not same then
		cones.byIndex[index] = nil
		old.carrier:Destroy()
	end
	local c = if old ~= nil and same then old else make(cones, h)
	if c == nil then
		return
	end
	cones.byIndex[index] = c
	StadiumHeads.carry(h, c.carrier, c.offset)
	c.due = true
end

function StadiumCones.drop(cones: Cones, index: number)
	local c = cones.byIndex[index]
	if c ~= nil then
		cones.byIndex[index] = nil
		c.carrier:Destroy()
	end
end

-- the pool's quad on while the cone is lit and landed on an upward face, else off; written only when it changes
local function show(c: Cone)
	local pool = c.pool
	local shown = c.hit and c.level > 0 and not c.owned
	if pool ~= nil and shown ~= c.shown then
		c.shown = shown
		pool.quad.Enabled = shown
	end
end

-- a beam's fade from its opacity at the lens to none at its far end
local function fadeOf(opacity: number, power: number): NumberSequence
	local points = table.create(#ConeShape.FADE_POINTS)
	for k, t in ConeShape.FADE_POINTS do
		points[k] = NumberSequenceKeypoint.new(t, ConeShape.fadeTransparency(opacity, t, power))
	end
	return NumberSequence.new(points)
end

-- the two beams' fades at a level and a close step, made once
local function fades(cones: Cones, level: number, step: number): Fade
	local byStep = cones.fades[level]
	if byStep == nil then
		byStep = {}
		cones.fades[level] = byStep
	end
	local found: Fade? = byStep[step]
	if found ~= nil then
		return found
	end
	local v, look = cones.values, cones.values.look
	local share = ConeShape.stepShare(step, look.closeMin, look.closeSteps)
	local core = ConeShape.coreOpacity(level, look.restLevel, look.restT, look.peakT)
	local made: Fade = {
		core = fadeOf(core * share, look.fadePower),
		glow = fadeOf(ConeShape.glowOpacity(core, v.coreT, v.glowT) * share, look.fadePower),
	}
	byStep[step] = made
	return made
end

-- the viewer's place, read once a frame: StadiumRig updates the cones one by one with no call for the frame, so the first
-- cone to ask a second time since the last read starts a new sweep. Nil with no camera, warned once
local function viewerOf(cones: Cones, c: Cone): Vector3?
	if c.sweep == cones.sweep then
		cones.sweep += 1
		local camera: Camera? = workspace.CurrentCamera
		if camera ~= nil then
			cones.viewer = camera.CFrame.Position
		else
			cones.viewer = nil
			cones.warn(CAMERA_WARNING, "there is no current camera; the cones' beams don't dim near the viewer")
		end
	end
	c.sweep = cones.sweep
	return cones.viewer
end

-- a level held at a full one: a flash's boost makes neither the beams nor the pool brighter than their peak
local function peak(level: number): number
	return math.min(level, 1)
end

-- the beams' fades at the level and the viewer's close step, written only when either moved a step; a boost's level is
-- held at a full one (peak), as its opacity is
local function dim(cones: Cones, c: Cone)
	local look = cones.values.look
	local share = 1
	local viewer = viewerOf(cones, c)
	if viewer ~= nil then
		local o, d = c.from, c.along
		local distance = ConeShape.axisDistance(viewer.X, viewer.Y, viewer.Z, o.X, o.Y, o.Z, d.X, d.Y, d.Z, c.length)
		share = ConeShape.closeShare(distance, look.closeNear, look.closeFar, look.closeMin)
	end
	local level = peak(c.level)
	local step = ConeShape.closeStep(share, look.closeMin, look.closeSteps)
	if level ~= c.fadeLevel or step ~= c.closeStep then
		c.fadeLevel, c.closeStep = level, step
		local fade = fades(cones, level, step)
		c.core.Transparency, c.glow.Transparency = fade.core, fade.glow
	end
end

-- the beams' on, the pool's quad's level and the head's colour on them, each written only when it moved a step
local function light(cones: Cones, c: Cone, lit: FixturePose.Light, seq: StadiumHeads.Seq, look: ConeShape.PoolLook?)
	local level = if lit.on then lit.level else 0
	local patchT = if look ~= nil then look.patchT else cones.values.patchT
	local pool = c.pool
	local on = level > 0
	if on and pool ~= nil and (level ~= c.level or patchT ~= c.patchT) then
		c.patchT = patchT
		pool.quad.Transparency = seq(patchT, peak(level) * c.tone)
	end
	if level ~= c.level then
		c.level = level
		c.core.Enabled, c.glow.Enabled = on, on
	end
	if not lit.on or (lit.r == c.r and lit.g == c.g and lit.b == c.b) then
		return
	end
	c.r, c.g, c.b = lit.r, lit.g, lit.b
	local colour = Color3.new(lit.r, lit.g, lit.b)
	local s = ColorSequence.new(colour)
	c.core.Color, c.glow.Color = s, s
	if pool ~= nil then
		pool.quad.Color = s
	end
end

-- the quad over the ellipse of the rim's semi-axes a (along the pool's X) and b
local function spread(pool: Pool, a: number, b: number)
	pool.near.Position = Vector3.new(-a, 0, 0)
	pool.far.Position = Vector3.new(a, 0, 0)
	pool.quad.Width0, pool.quad.Width1 = 2 * b, 2 * b
end

-- the quad's size (when a diameter moved a step) and the pool's frame on the surface hit
local function patch(
	c: Cone,
	pool: Pool,
	result: RaycastResult,
	dir: Vector3,
	parts: { BasePart },
	frames: { CFrame },
	v: Values,
	look: ConeShape.PoolLook?
)
	local n = result.Normal
	local stretch = ConeShape.stretch(dir.X, dir.Y, dir.Z, n.X, n.Y, n.Z, v.stretchMax)
	local minor = 2 * ConeShape.farRadius(c.r0, v.angle, result.Distance)
	local major = minor * stretch
	if look ~= nil then
		local scale = ConeShape.poolScale(major * v.haloScale, look.width, look.blend)
		major, minor = major * scale, minor * scale
	end
	if math.abs(major - c.major) >= v.step or math.abs(minor - c.minor) >= v.step then
		c.major, c.minor = major, minor
		spread(pool, major * v.haloScale / 2, minor * v.haloScale / 2)
	end
	local lean = Vector3.new(ConeShape.lean(dir.X, dir.Y, dir.Z, n.X, n.Y, n.Z))
	table.insert(parts, pool.part)
	table.insert(frames, CFrame.fromMatrix(result.Position + n * v.lift, lean, n))
end

-- the cone's one length from the floor's plane and the hit's: a shorter one written at once, a longer one after a step
local function fit(c: Cone, from: Vector3, dir: Vector3, result: RaycastResult?, v: Values)
	local length = math.min(v.reach, ConeShape.planeStop(v.floorY + v.lift - from.Y, dir.Y, c.r0, c.tanHalf))
	if result ~= nil then
		local n = result.Normal
		local to = result.Position - from
		local gap = to.X * n.X + to.Y * n.Y + to.Z * n.Z
		length = math.min(length, ConeShape.planeStop(gap, dir.X * n.X + dir.Y * n.Y + dir.Z * n.Z, c.r0, c.tanHalf))
	end
	if length < c.length or length - c.length >= v.step then
		lengthen(c, length, v)
	end
end

-- the cone's length and the pool from a cast along the axis this frame; the cone stops on any hit's plane, the pool
-- lands only on an upward face
local function cast(cones: Cones, c: Cone, h: Head, parts: { BasePart }, frames: { CFrame }, look: ConeShape.PoolLook?)
	local v = cones.values
	local lens = StadiumHeads.tiltFrame(h) * c.offset
	local from = lens * c.origin
	local dir = lens * (c.origin + c.dir) - from
	c.from, c.along = from, dir
	local result = workspace:Raycast(from, dir * v.reach, cones.params)
	fit(c, from, dir, result, v)
	local landed = result ~= nil and ConeShape.landsOn(result.Normal.Y, ConeShape.LAND_MIN_NY)
	local pool = c.pool
	c.hit = landed
	if result ~= nil and landed then
		c.at, c.radius = result.Position, ConeShape.farRadius(c.r0, v.angle, result.Distance)
	end
	if result ~= nil and landed and pool ~= nil then
		patch(c, pool, result, dir, parts, frames, v, look)
	end
end

function StadiumCones.update(
	cones: Cones,
	index: number,
	h: Head,
	moved: boolean,
	dt: number,
	parts: { BasePart },
	frames: { CFrame },
	seq: StadiumHeads.Seq,
	look: ConeShape.PoolLook?
)
	local c = cones.byIndex[index]
	if c == nil then
		return
	end
	local values = cones.values
	light(cones, c, h.lit, seq, look)
	local blend = if look ~= nil then look.blend else 0
	if blend ~= c.blend then
		c.blend, c.due = blend, true
	end
	if c.level > 0 then
		c.since += dt
		if moved or c.due or c.since >= values.refresh then
			c.since, c.due = 0, false
			cast(cones, c, h, parts, frames, look)
		end
		dim(cones, c)
	else
		c.due = true
	end
	show(c)
end

function StadiumCones.feed(cones: Cones, landing: LandingRig.Rig)
	for index, c in cones.byIndex do
		if c.hit and c.level > 0 then
			LandingRig.add(landing, index, c.at, c.from, c.radius, peak(c.level), c.r, c.g, c.b)
		end
	end
end

function StadiumCones.landed(cones: Cones, landing: LandingRig.Rig, seq: StadiumHeads.Seq)
	for index, c in cones.byIndex do
		local owned = LandingRig.owns(landing, index)
		local tone = if c.level > 0 and not owned then LandingRig.tone(landing) else 1
		if owned ~= c.owned or tone ~= c.tone then
			c.owned, c.tone = owned, tone
			local pool = c.pool
			if pool ~= nil and c.level > 0 and c.patchT ~= NEVER then
				pool.quad.Transparency = seq(c.patchT, peak(c.level) * tone)
			end
			show(c)
		end
	end
end

function StadiumCones.dark(cones: Cones, index: number)
	local c = cones.byIndex[index]
	if c == nil then
		return
	end
	if c.level ~= 0 then
		c.level = 0
		c.core.Enabled, c.glow.Enabled = false, false
	end
	c.due = true
	show(c)
end

function StadiumCones.close(cones: Cones, heads: { [number]: Head })
	for index, c in cones.byIndex do
		local h = heads[index]
		if h ~= nil then
			StadiumHeads.uncarry(h, c.carrier)
		end
		c.carrier:Destroy()
	end
	table.clear(cones.byIndex)
	cones.folder:Destroy()
end

return table.freeze(StadiumCones)
