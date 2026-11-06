--!strict
-- The stadium heads' drawn light cones and floor patches (brief 44 answers 2 to 5), for StadiumRig when the venue's
-- Beams set every cone value (VenueBeams.hasCones). Roblox glue over ConeShape's maths; client-side, nothing replicates.
-- Each bound head with a lens and a core beam gets, once per bind of its model (kept across a rebind of the same model):
-- a carrier part in one client Folder under workspace (StadiumRigNames.ConesFolder, outside the rig, so the rig's
-- DescendantAdded watch and StadiumHeads' lens beams never see it), anchored, with no collision, query, touch or shadow
-- and fully transparent, carried at the lens by StadiumHeads.carry (moved with the Tilt in the frame's one BulkMoveTo).
-- It holds 2N Attachments and N Beams (N the venue's coneBeams, FaceCamera off, one segment, no curve, Brightness the
-- venue's coneBrightness, LightEmission, LightInfluence, ZOffset and texture the built core beam's): the ribbons round
-- the cone's surface (ConeShape.ribbons), each facing outward by FACE_AXIS, from the lens's radius (half the core's
-- Width0) opening at the venue's head angle. The cone's axis is the built core beam's Attachment0 to Attachment1, in the lens's own space. It
-- also holds the patch: a core disc (StadiumRigNames.Patch.Core, Neon) and a soft halo disc (Patch.Halo, Neon, its
-- radius the core's times patchHaloScale) lying on the surface hit, a part each with a PATCH_MESH SpecialMesh filling
-- its Size, lifted patchLift (the core a further patchThick above the halo, so they never fight), patchThick thick,
-- the core's radius the cone's far radius, both stretched along the beam's lean (ConeShape.stretch and lean).
--   StadiumCones.new(root, values, warn, bodies) -> Cones
--     the cones' folder made under workspace and the raycast's params: Exclude the rig root, that folder, every
--     character and the NPC body folders named by bodies (BeamCast.characters), so the cones end on whatever else the
--     axis hits first
--   StadiumCones.relist(cones)
--     the params' list built again (a character or body folder arrived: StadiumRig.watch)
--   StadiumCones.bind(cones, index, h)
--     the head h (StadiumHeads' record, manifest index index) given its cone: the one it had if its model is the same
--     (its carrier carried again on the new record), else a new one (the old destroyed). A head with no lens, core beam
--     or core attachments gets none, warned once per head. Its SpotLight's Range is held to the lens's height over the
--     floor (ConeShape.spotRange), since the built light casts no shadows and would light the levels below
--   StadiumCones.drop(cones, index)
--     that head's cone destroyed (it left the rig)
--   StadiumCones.update(cones, index, h, moved, dt, parts, frames, seq)
--     after StadiumHeads.step and light: the cone's light from h.lit (the ribbons on while lit, their Color the head's
--     colour and Transparency seq(coneT, level); the patch discs' Color the head's colour and their Transparency
--     ConeShape.transparency of patchT and patchHaloT at the level), each written only when the level step or colour
--     changes. While lit it casts workspace:Raycast from the lens along the axis for coneReach when the head moved
--     this frame (moved: StadiumHeads.step's answer) or coneRefresh seconds after its last cast or on its first lit
--     frame. Each ribbon has its own length, the smallest of coneReach, its stop on the plan's floor plane (world Y
--     floorY, normal up, always) and its stop on the axis hit's plane (when there is a hit), by ConeShape.planeLength at
--     its far edge's two corners, so no ribbon is drawn under either; a high-side ribbon runs on past the axis's length
--     to the plane. A ribbon's far attachment and width are written at once when its length is shorter than the one
--     written, so its far edge is never under a plane, and when longer only once it grew by coneStep or more. With
--     a hit the patch's frames go into parts and frames and its sizes are written when either diameter moved by coneStep
--     or more; with none the patch is hidden
--   StadiumCones.dark(cones, index)
--     the ribbons off and the patch hidden (the head is dark)
--   StadiumCones.close(cones, heads)
--     every cone destroyed, each carrier first taken off its head (heads: StadiumRig's by index), and the folder
-- Allocation per frame: none but the patches' and moved heads' frames; the colour sequence once per colour change.
-- State: each Cones record's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumCones.
-- Mirror of studio/club/client/StadiumCones.luau. Test: studio/club/tests/stadium_render.luau.
local BeamCast = require("./BeamCast")
local ConeShape = require("./ConeShape")
local FixturePose = require("./FixturePose")
local StadiumHeads = require("./StadiumHeads")
local StadiumRigNames = require("./StadiumRigNames")

type Head = StadiumHeads.Head

-- which attachment axis carries a ribbon's face normal (the cone's outward radial at its angle): Roblox doesn't
-- document which axis a FaceCamera-off Beam faces, so the choice is held here alone; the Y axis (the attachment's
-- UpVector, its SecondaryAxis). The Play run checks it: a wrong axis shows ribbons edge-on round the axis
local FACE_AXIS: ConeShape.Axis = ConeShape.Axis.Y
-- the patch discs' mesh: a SpecialMesh Sphere fills its part's Size on each axis (an ellipsoid), so a flat part reads as
-- an elliptic disc with no axis convention to get wrong (a Part's own Cylinder and Ball keep a round section). The
-- Play run checks it
local PATCH_MESH = Enum.MeshType.Sphere
local HIDDEN = 1 -- a part's Transparency when fully see-through (Roblox's top)
local NEVER = -1 -- a written level, channel or size no cone ever has, so the first write always lands
local UP = Vector3.new(0, 1, 0) -- the plan floor's normal

-- the venue's cone values (StadiumRig's deps.cones; VenueRigSession reads them from VenueBeams): angle the full opening
-- (degrees), count the ribbons, reach (studs) the length with no hit, refresh (seconds) a still head's casts, step
-- (studs) the least growth in a length, or change in a size, written, brightness the ribbons' Beam.Brightness, coneT, patchT
-- and haloT the ribbons', patch core's and halo's transparency at a full level, haloScale the halo's radius over the core's,
-- lift and thick (studs) the patch's lift
-- off the surface and its thickness, stretchMax the ellipse's stretch at most, floorY the world height of the venue's
-- plan floor
export type Values = {
	angle: number,
	count: number,
	reach: number,
	refresh: number,
	step: number,
	brightness: number,
	coneT: number,
	patchT: number,
	haloT: number,
	haloScale: number,
	lift: number,
	thick: number,
	stretchMax: number,
	floorY: number,
}
export type Cone = {
	model: Model,
	carrier: Part,
	offset: CFrame,
	far: { Attachment },
	beams: { Beam },
	radials: { Vector3 },
	-- each ribbon's corner radial in the lens's space (its edge shared with the previous ribbon; its other edge is the
	-- next ribbon's corner) and each corner's length this cast, reused so a cast allocates nothing
	corners: { Vector3 },
	limits: { number },
	-- the axis in the lens's space: its start at the lens and its unit direction
	origin: Vector3,
	dir: Vector3,
	r0: number,
	tanHalf: number,
	core: Part,
	halo: Part,
	-- what was last written: each ribbon's length, the core disc's diameters, the level, the colour, the discs' transparency
	lengths: { number },
	major: number,
	minor: number,
	level: number,
	r: number,
	g: number,
	b: number,
	coreT: number,
	haloT: number,
	hit: boolean,
	since: number,
	due: boolean,
}
export type Cones = {
	root: Instance,
	bodies: { string },
	folder: Folder,
	params: RaycastParams,
	values: Values,
	byIndex: { [number]: Cone },
	warn: StadiumHeads.Warn,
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
	local cones: Cones =
		{ root = root, bodies = bodies, folder = folder, params = params, values = values, byIndex = {}, warn = warn }
	StadiumCones.relist(cones)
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

-- a patch disc under the carrier: Neon, its mesh filling its Size
local function disc(carrier: Part, frame: CFrame, thick: number, name: string): Part
	local p = part(Vector3.new(thick, thick, thick), frame, name)
	p.Material = Enum.Material.Neon
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = PATCH_MESH
	mesh.Parent = p
	p.Parent = carrier
	return p
end

-- one ribbon: its two attachments at the lens's ring (its far one put by length) and its Beam, like the core
local function ribbon(c: Cone, core: Beam, r: ConeShape.Ribbon, k: number, values: Values)
	local radial = Vector3.new(r.radial.x, r.radial.y, r.radial.z)
	local x = Vector3.new(r.axis.x, r.axis.y, r.axis.z)
	local y = Vector3.new(r.secondary.x, r.secondary.y, r.secondary.z)
	local near = Instance.new("Attachment")
	near.CFrame = CFrame.fromMatrix(c.origin + radial * ConeShape.apothem(c.r0, values.count), x, y)
	near.Parent = c.carrier
	local far = Instance.new("Attachment")
	far.CFrame = CFrame.fromMatrix(c.origin + c.dir * values.reach, x, y)
	far.Parent = c.carrier
	local b = Instance.new("Beam")
	b.FaceCamera = false
	b.Segments = 1
	b.CurveSize0, b.CurveSize1 = 0, 0
	b.LightEmission, b.LightInfluence, b.Brightness, b.ZOffset =
		core.LightEmission, core.LightInfluence, values.brightness, core.ZOffset
	b.Texture, b.TextureLength, b.TextureMode, b.TextureSpeed =
		core.Texture, core.TextureLength, core.TextureMode, core.TextureSpeed
	b.Color, b.Transparency = core.Color, core.Transparency
	b.Width0 = ConeShape.chord(c.r0, values.count)
	b.Enabled = false
	b.Attachment0, b.Attachment1 = near, far
	b.Parent = c.carrier
	c.radials[k], c.far[k], c.beams[k] = radial, far, b
	c.corners[k], c.limits[k] = Vector3.new(r.corner.x, r.corner.y, r.corner.z), values.reach
end

-- ribbon k's far end at length: its far attachment on its centre line and its far width
local function lengthen(c: Cone, k: number, length: number, values: Values)
	c.lengths[k] = length
	local r1 = ConeShape.farRadius(c.r0, values.angle, length)
	c.far[k].Position = c.origin + c.dir * length + c.radials[k] * ConeShape.apothem(r1, values.count)
	c.beams[k].Width1 = ConeShape.chord(r1, values.count)
end

-- a new cone for h: its carrier at the lens, its ribbons and its patch, or nil (warned)
local function make(cones: Cones, h: Head): Cone?
	local lens, origin, dir, offset = axisOf(cones, h)
	local core = h.core
	if lens == nil or origin == nil or dir == nil or offset == nil or core == nil then
		return nil
	end
	local values = cones.values
	local frame = StadiumHeads.tiltFrame(h) * offset
	local carrier = part(lens.Size, frame, h.model.Name)
	local c: Cone = {
		model = h.model,
		carrier = carrier,
		offset = offset,
		far = table.create(values.count),
		beams = table.create(values.count),
		radials = table.create(values.count),
		corners = table.create(values.count),
		limits = table.create(values.count),
		origin = origin,
		dir = dir,
		r0 = core.Width0 / 2,
		tanHalf = ConeShape.tanHalf(values.angle),
		core = disc(carrier, frame, values.thick, StadiumRigNames.Patch.Core),
		halo = disc(carrier, frame, values.thick, StadiumRigNames.Patch.Halo),
		lengths = table.create(values.count),
		major = NEVER,
		minor = NEVER,
		level = NEVER,
		r = NEVER,
		g = NEVER,
		b = NEVER,
		coreT = HIDDEN,
		haloT = HIDDEN,
		hit = false,
		since = 0,
		due = true,
	}
	local shape = ConeShape.ribbons({ x = dir.X, y = dir.Y, z = dir.Z }, values.angle, values.count, FACE_AXIS)
	for k, r in shape do
		ribbon(c, core, r, k, values)
		lengthen(c, k, values.reach, values)
	end
	carrier.Parent = cones.folder
	return c
end

function StadiumCones.bind(cones: Cones, index: number, h: Head)
	local spot, spotLens = h.spot, h.lens
	if spot ~= nil and spotLens ~= nil then
		spot.Range = ConeShape.spotRange(spot.Range, spotLens.CFrame.Position.Y, cones.values.floorY)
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

-- the patch shown at the cone's level while it has a hit, else hidden; each disc written only when it changes
local function show(c: Cone, values: Values)
	local shown = c.hit and c.level > 0
	local coreT = if shown then ConeShape.transparency(values.patchT, c.level) else HIDDEN
	local haloT = if shown then ConeShape.transparency(values.haloT, c.level) else HIDDEN
	if coreT ~= c.coreT then
		c.coreT = coreT
		c.core.Transparency = coreT
	end
	if haloT ~= c.haloT then
		c.haloT = haloT
		c.halo.Transparency = haloT
	end
end

-- the ribbons' level and the head's colour on the ribbons and the patch, each written only when it moved a step
local function light(c: Cone, lit: FixturePose.Light, values: Values, seq: StadiumHeads.Seq)
	local level = if lit.on then lit.level else 0
	if level ~= c.level then
		c.level = level
		local on = level > 0
		for _, b in c.beams do
			b.Enabled = on
			if on then
				b.Transparency = seq(values.coneT, level)
			end
		end
	end
	if not lit.on or (lit.r == c.r and lit.g == c.g and lit.b == c.b) then
		return
	end
	c.r, c.g, c.b = lit.r, lit.g, lit.b
	local colour = Color3.new(lit.r, lit.g, lit.b)
	local s = ColorSequence.new(colour)
	for _, b in c.beams do
		b.Color = s
	end
	c.core.Color, c.halo.Color = colour, colour
end

-- the patch's sizes (when a diameter moved a step) and its two frames on the surface hit
local function patch(c: Cone, result: RaycastResult, dir: Vector3, parts: { BasePart }, frames: { CFrame }, v: Values)
	local n = result.Normal
	local stretch = ConeShape.stretch(dir.X, dir.Y, dir.Z, n.X, n.Y, n.Z, v.stretchMax)
	local minor = 2 * ConeShape.farRadius(c.r0, v.angle, result.Distance)
	local major = minor * stretch
	if math.abs(major - c.major) >= v.step or math.abs(minor - c.minor) >= v.step then
		c.major, c.minor = major, minor
		c.core.Size = Vector3.new(major, v.thick, minor)
		c.halo.Size = Vector3.new(major * v.haloScale, v.thick, minor * v.haloScale)
	end
	local lean = Vector3.new(ConeShape.lean(dir.X, dir.Y, dir.Z, n.X, n.Y, n.Z))
	-- the halo's middle half its thickness over the lift, the core's one thickness higher
	local base = result.Position + n * (v.lift + v.thick / 2)
	table.insert(parts, c.halo)
	table.insert(frames, CFrame.fromMatrix(base, lean, n))
	table.insert(parts, c.core)
	table.insert(frames, CFrame.fromMatrix(base + n * v.thick, lean, n))
end

-- each corner's length held to its stop on a plane: normal the plane's unit normal in the lens's space, gap and along
-- the plane's distance from the lens along it and the axis's run along it
local function clip(c: Cone, gap: number, along: number, normal: Vector3)
	for k, u in c.corners do
		local dot = u.X * normal.X + u.Y * normal.Y + u.Z * normal.Z
		c.limits[k] = math.min(c.limits[k], ConeShape.planeLength(gap, along, dot, c.r0, c.tanHalf))
	end
end

-- a world direction in the lens's space, from the lens's frame and the axis's start in the world and in that frame
local function inFrame(lens: CFrame, from: Vector3, origin: Vector3, direction: Vector3): Vector3
	return lens:PointToObjectSpace(from + direction) - origin
end

-- the ribbons' lengths from the floor's plane and the hit's: a shorter one written at once, a longer one after a step
local function fit(c: Cone, lens: CFrame, from: Vector3, dir: Vector3, result: RaycastResult?, v: Values)
	for k in c.limits do
		c.limits[k] = v.reach
	end
	clip(c, v.floorY - from.Y, dir.Y, inFrame(lens, from, c.origin, UP))
	if result ~= nil then
		local n = result.Normal
		local to = result.Position - from
		local gap = to.X * n.X + to.Y * n.Y + to.Z * n.Z
		clip(c, gap, dir.X * n.X + dir.Y * n.Y + dir.Z * n.Z, inFrame(lens, from, c.origin, n))
	end
	for k, a in c.limits do
		local length = ConeShape.ribbonLength(a, c.limits[k % v.count + 1])
		if length < c.lengths[k] or length - c.lengths[k] >= v.step then
			lengthen(c, k, length, v)
		end
	end
end

-- the ribbons' lengths and the patch from a cast along the axis this frame
local function cast(cones: Cones, c: Cone, h: Head, parts: { BasePart }, frames: { CFrame })
	local v = cones.values
	local lens = StadiumHeads.tiltFrame(h) * c.offset
	local from = lens * c.origin
	local dir = lens * (c.origin + c.dir) - from
	local result = workspace:Raycast(from, dir * v.reach, cones.params)
	fit(c, lens, from, dir, result, v)
	c.hit = result ~= nil
	if result ~= nil then
		patch(c, result, dir, parts, frames, v)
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
	seq: StadiumHeads.Seq
)
	local c = cones.byIndex[index]
	if c == nil then
		return
	end
	local values = cones.values
	light(c, h.lit, values, seq)
	if c.level > 0 then
		c.since += dt
		if moved or c.due or c.since >= values.refresh then
			c.since, c.due = 0, false
			cast(cones, c, h, parts, frames)
		end
	else
		c.due = true
	end
	show(c, values)
end

function StadiumCones.dark(cones: Cones, index: number)
	local c = cones.byIndex[index]
	if c == nil then
		return
	end
	if c.level ~= 0 then
		c.level = 0
		for _, b in c.beams do
			b.Enabled = false
		end
	end
	c.due = true
	show(c, cones.values)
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
