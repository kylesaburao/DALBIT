--!strict
-- The sky car's template (brief 68 item 76; docs/detail-notes/68/runtime.md "The cars"): the accepted Lens car built
-- once at edit time from its recipes (docs/detail-notes/68/sky-car-lens-recipes.json, the artifact's own numbers,
-- which SkyCarRecipes carries verbatim, built and posed as the artifact's preview draws them) into the Model the
-- runtime (ServerScriptService.DalbitSkyCar.SkyCarBuild) clones for each Home pad. Every value is the recipes' or
-- Kit's and every name the recipes' or SkyCarNames'. The edit-time requires reach the sky car's modules by their
-- services, so a cloned DalbitBuild (docs/ops/build.md) finds them too.
--   SkyCar.template(parent) -> Model
--       the car as a Model named Kit.SkyCar.Names.Template, built outside the DataModel (Kit.chunk), yielding after
--       each element, then put under parent in place of an old one. It stands in Root's frame (SkyCarModel.fromRecipe,
--       as one CFrame: SkyCar.frame), its PrimaryPart Root, an invisible helper (Kit.SkyCar.RootSize) at the identity:
--       the recipes' ground under the car's centre, facing their +x. In Root: ThrustAt (an Attachment on the centre at
--       CruiseA's nozzle height) and each door's RideAt (the recipes' points, facing their `faces`). Then the
--       elements, each a recipe entry, in the recipes' order (the unions, then the parts):
--         - a union: its primitives made in order, then joined as the preview draws it, inside an add, outside every
--           negate and outside the cavity tool (the tool-adds less the tool-negates): the adds joined (UnionAsync),
--           the negates cut (SubtractAsync), then the tool, built whole, cut once;
--         - a primitive or a part: a Part of its shape, size, place and turn (the preview's Euler order, Y then X
--           then Z); a Ball or Cylinder with unequal axes, which a Part can't take, is that Part at its largest axis
--           made a one-part union and resized (a union scales unevenly);
--         - a door's gas strut (a part with `strut`): a cylinder of its diameter spanning its `a` to its `b` with the
--           doors shut, as the preview draws it, carrying StrutFrom and StrutTo;
--       each finished from its palette name (Kit.Palette, else Kit.Finish) in its recipe material, decor (it neither
--       collides, is touched nor is queried), with its Fingerprint. A union of the collision hull (SkyCarNames.Hull,
--       whose collision the runtime turns on at spawn, item 96) takes CollisionFidelity PreciseConvexDecomposition,
--       passed to every CSG call that makes it (the fidelity a union is made with is the one it keeps; a write to a
--       finished union's CollisionFidelity does not stick), so it collides as its final shape (item 97); the other
--       unions are made with the default fidelity, and parts collide as their own shapes. A piece of a moving rig (a hinge, swivel or
--       slide) goes in the rig's Model, named its group (Door1, PodAR, LegAR), which carries the rig's values in
--       Root's frame: RigPoint and RigAxis (SkyCarModel.fromRecipe and axisFromRecipe), a hinge's RigOpenDeg and a
--       swivel's RigRangeDeg, the recipes' openDeg and rangeDeg turned by SkyCarModel.turnFromRecipe (SkyCarNames'
--       sign rule: the preview turns a door by -openDeg and a pod by -rangeDeg times its share about the axis, and the
--       runtime applies the attribute right-handed as it is), and a slide's RigTravel, its travel (the preview raises
--       a leg by +travel in flight). Each seat is a Seat named as SkyCarNames.Part.Seats, invisible and solid, on its
--       union's first block (the cushion), facing the car's centre along the recipes' x, holding its union (renamed
--       its Shell: the recipes give the union the seat's name) and every piece of its group (the belt, the buckle, the
--       stitches). Any other piece stands in the car, a door's gas struts too (outside its rig). Errors on a recipe it
--       can't place: a rig, seat union, door point or op the recipes lack or don't use.
--       Then the additions (SkyCarAdditions.entries: the tail plates, the end lamps and the landing light), unions then
--       parts, each built, finished and stamped as a recipe element is (made with the default fidelity: none is in the
--       hull), loose in the car, and dressed (brief 69 item 72, the dark fleet car): each lamp's Head and Tail and the
--       landing Lens built unlit, at Transparency 1 with its lit Transparency in SkyCarNames.Attr.LitTransparency and
--       casting no shadow, carrying its light (SkyCarNames.Part: Head's SpotLight and the Lens's on their Right side,
--       Tail's PointLight) at Kit.SkyCar.Lamps' or .Landing's level-1 look, disabled; each plate's Face carrying its
--       SurfaceGui on its Right side, disabled, at Kit.SkyCar.Plate's Pps, self-lit, with its two sections (WordRow over
--       PilotRow, Plate's margin, pad and gap filling the face's height, else an error) and in each a TextLabel with no
--       text (Word in Kit.Display's TextBrass, Pilot in its Led, LabelFont) fitted by Kit.fitLine, its size cap named as
--       SkyCarNames.Part.Plates' WordFit or PilotFit.
--   SkyCar.frame() -> CFrame                 the recipes' frame in Root's: a recipes' point p is SkyCar.frame() * p
--   SkyCar.fingerprint(entry) -> number      the checksum (Snapshot.sum) of the entry's every field in a fixed order
-- ModuleScript at ServerStorage.DalbitBuild.Build.SkyCar. Mirror of studio/build/Build/SkyCar.luau. Test:
-- studio/build/tests/sky_car.luau.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require("../Kit")
local SkyCarAdditions = require("../SkyCarAdditions")
local SkyCarRecipes = require("../SkyCarRecipes")
local Snapshot = require("../Snapshot")
local SkyCarNames = require(ReplicatedStorage.DalbitSkyCar.SkyCarNames)
local SkyCarTypes = require(ReplicatedStorage.DalbitSkyCar.SkyCarTypes)
local SkyCarVec = require(ReplicatedStorage.DalbitSkyCar.SkyCarVec)
local SkyCarModel = require(ServerScriptService.DalbitSkyCar.SkyCarModel)

type Vec = SkyCarTypes.Vec
-- the recipes' records (the fields the build reads): a triple is (x, y, z) in the recipes' frame; a primitive is
-- SkyCarAdditions', the one record shape both lists share
type Triple = SkyCarAdditions.Triple
export type Prim = SkyCarAdditions.Prim
export type Union = {
	name: string,
	group: string,
	palette: string,
	material: string,
	rig: string?,
	prims: { Prim },
}
export type Strut = { a: Triple, b: Triple, door: string }
export type Part = {
	name: string,
	group: string,
	shape: string,
	size: Triple,
	pos: Triple,
	rot: Triple,
	palette: string,
	material: string,
	rig: string?,
	strut: Strut?,
}
export type Rig = { kind: string, point: Triple?, axis: Triple?, openDeg: number?, rangeDeg: number?, travel: number? }
export type Point = { name: string, pos: Triple, faces: Triple }
export type Recipes = {
	unions: { Union },
	parts: { Part },
	rigs: { [string]: Rig },
	points: { Point },
	ground: number,
	size: Triple,
}

-- the recipes, decoded once at edit time (JSONDecode parses locally: no HTTP)
local RECIPES: Recipes = HttpService:JSONDecode(SkyCarRecipes)
local C = Kit.SkyCar
local P, ATTR = SkyCarNames.Part, SkyCarNames.Attr
-- the collision fidelity a hull union is made with, and every other union
local PRECISE, DEFAULT = Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.CollisionFidelity.Default
-- the render fidelity every union is made with, the CSG calls' default
local RENDER = Enum.RenderFidelity.Automatic
-- the collision hull's names (SkyCarNames.Hull), as a set
local HULL: { [string]: boolean } = {}
for _, name in SkyCarNames.Hull do
	HULL[name] = true
end
table.freeze(HULL)
local MODULE = "Build/SkyCar: "
-- the recipes' vocabulary: a primitive's op and a shape (SkyCarAdditions'), a moving rig's kind
local OP, SHAPE = SkyCarAdditions.Op, SkyCarAdditions.Shape
local KIND = table.freeze({ Hinge = "hinge", Swivel = "swivel", Slide = "slide" })
-- what separates a recipe name's group from its piece (SkyCarNames.piece's)
local SEP = SkyCarNames.piece("", "")
-- every piece: no collision, no touch (Kit.finish's decor); no query is set beside it
local DECOR = table.freeze({ decor = true })
-- the additions (the trim: SkyCarAdditions), made once from the recipes' unions
local ADDED = SkyCarAdditions.entries((function(): { SkyCarAdditions.Cutter }
	local cutters: { SkyCarAdditions.Cutter } = {}
	for _, u in RECIPES.unions do
		table.insert(cutters, { name = u.name, prims = u.prims })
	end
	return cutters
end)())
-- an entry the build makes an element of: a recipe's or an addition's
type Entry = Union | Part | SkyCarAdditions.Union | SkyCarAdditions.Part
-- a lit trim part's Transparency as built: unseen (item 72: dark until the runtime lights it)
local UNLIT = 1

local SkyCar = {}

local function vecOf(t: Triple): Vec
	return SkyCarVec.new(t[1], t[2], t[3])
end

local function vector3(v: Vec): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

-- a recipes' point and direction in Root's frame
local function point(t: Triple): Vector3
	return vector3(SkyCarModel.fromRecipe(vecOf(t), RECIPES.ground))
end

local function axis(t: Triple): Vector3
	return vector3(SkyCarModel.axisFromRecipe(vecOf(t)))
end

local function axisOf(v: Vector3): Vector3
	return vector3(SkyCarModel.axisFromRecipe(SkyCarVec.new(v.X, v.Y, v.Z)))
end

local FRAME = CFrame.fromMatrix(
	vector3(SkyCarModel.fromRecipe(SkyCarVec.new(0, 0, 0), RECIPES.ground)),
	axisOf(Vector3.xAxis),
	axisOf(Vector3.yAxis),
	axisOf(Vector3.zAxis)
)

function SkyCar.frame(): CFrame
	return FRAME
end

-- a recipes' turn in degrees, in the preview's Euler order (three.js "YXZ": the Y turn outermost)
local function turned(rot: Triple): CFrame
	return CFrame.Angles(0, math.rad(rot[2]), 0)
		* CFrame.Angles(math.rad(rot[1]), 0, 0)
		* CFrame.Angles(0, 0, math.rad(rot[3]))
end

-- the canonical text of a recipe value: tables by sorted key, numbers to every digit
local function canonical(value: any): string
	if type(value) ~= "table" then
		return if type(value) == "number" then string.format("%.17g", value) else tostring(value)
	end
	local keys: { string } = {}
	local byKey: { [string]: any } = {}
	for k, v in value do
		local key = tostring(k)
		table.insert(keys, key)
		byKey[key] = v
	end
	table.sort(keys)
	local out: { string } = {}
	for _, key in keys do
		table.insert(out, key .. "=" .. canonical(byKey[key]))
	end
	return "{" .. table.concat(out, ",") .. "}"
end

function SkyCar.fingerprint(entry: Entry): number
	return Snapshot.sum(canonical(entry))
end

-- base joined with others (UnionAsync) or cut by them (SubtractAsync); CSG needs one part in the DataModel, so base
-- waits in ServerStorage while it runs, as Kit.subtract's does; the inputs are destroyed after. The result is made with
-- the collision fidelity given
local function join(base: BasePart, others: { BasePart }, cut: boolean, fidelity: Enum.CollisionFidelity): BasePart
	base.Parent = ServerStorage
	local u = if cut then base:SubtractAsync(others, fidelity, RENDER) else base:UnionAsync(others, fidelity, RENDER)
	base:Destroy()
	for _, o in others do
		o:Destroy()
	end
	return u
end

-- whether a Part can't take this size: a Ball with unequal axes, a Cylinder whose section isn't round
local function uneven(shape: string, s: Vector3): boolean
	if shape == SHAPE.Ball then
		return s.X ~= s.Y or s.Y ~= s.Z
	end
	return shape == SHAPE.Cylinder and s.Y ~= s.Z
end

type Placed = { shape: string, size: Triple, pos: Triple, rot: Triple }

-- one primitive or part: a Part of its shape at its place, or the one-part union resized, made with fidelity
local function primitive(p: Placed, fidelity: Enum.CollisionFidelity): BasePart
	local size = Vector3.new(p.size[1], p.size[2], p.size[3])
	local cf = FRAME * CFrame.new(p.pos[1], p.pos[2], p.pos[3]) * turned(p.rot)
	local part = Instance.new("Part")
	part.Shape = assert(Enum.PartType:FromName(p.shape), MODULE .. "no part shape " .. p.shape)
	part.CFrame = cf
	if not uneven(p.shape, size) then
		part.Size = size
		return part
	end
	local most = math.max(size.X, size.Y, size.Z)
	part.Size = Vector3.new(most, most, most)
	local resized = join(part, {}, false, fidelity)
	resized.Size = size
	resized.CFrame = cf
	return resized
end

-- the solid the adds make, less the negates, made with fidelity
local function solid(adds: { BasePart }, negates: { BasePart }, fidelity: Enum.CollisionFidelity): BasePart
	local base = table.remove(adds, 1)
	assert(base ~= nil, MODULE .. "a union with nothing to add")
	if #adds > 0 then
		base = join(base, adds, false, fidelity)
	end
	return if #negates > 0 then join(base, negates, true, fidelity) else base
end

-- the union named name of prims, its every CSG call made with fidelity
local function unionOf(name: string, prims: { Prim }, fidelity: Enum.CollisionFidelity): BasePart
	local stages: { [string]: { BasePart } } =
		{ [OP.Add] = {}, [OP.Negate] = {}, [OP.ToolAdd] = {}, [OP.ToolNegate] = {} }
	for _, p in prims do
		local list = stages[p.op]
		assert(list ~= nil, MODULE .. name .. " has an op the build doesn't know: " .. p.op)
		table.insert(list, primitive(p, fidelity))
	end
	local body = solid(stages[OP.Add], stages[OP.Negate], fidelity)
	if #stages[OP.ToolAdd] > 0 then
		body = join(body, { solid(stages[OP.ToolAdd], stages[OP.ToolNegate], fidelity) }, true, fidelity)
	end
	return body
end

-- a door's gas strut on its span, the doors shut: a cylinder (axis X) of the recipe's diameter from a to b
local function strutOf(p: Part, s: Strut): BasePart
	local a, b = point(s.a), point(s.b)
	local look = CFrame.lookAt((a + b) / 2, b)
	local part = Instance.new("Part")
	part.Shape = assert(Enum.PartType:FromName(p.shape), MODULE .. "no part shape " .. p.shape)
	part.Size = Vector3.new((b - a).Magnitude, p.size[2], p.size[3])
	part.CFrame = CFrame.fromMatrix(look.Position, look.LookVector, look.UpVector)
	part:SetAttribute(ATTR.StrutFrom, a)
	part:SetAttribute(ATTR.StrutTo, b)
	return part
end

-- a palette name's swatch: Kit.Palette's, else Kit.Finish's
local function swatchOf(name: string): any
	local swatch = Kit.Palette[name]
	if swatch == nil then
		swatch = Kit.Finish[name]
	end
	assert(swatch ~= nil, MODULE .. "no Kit.Palette or Kit.Finish entry " .. name)
	return swatch
end

-- an element finished, named and stamped
local function finish(p: BasePart, entry: Entry, name: string)
	local material = assert(Enum.Material:FromName(entry.material), MODULE .. "no material " .. entry.material)
	if p:IsA("UnionOperation") then
		(p :: UnionOperation).UsePartColor = true
	end
	Kit.finish(p, swatchOf(entry.palette), { material = material, decor = DECOR.decor })
	p.CanQuery = false
	p.Name = name
	p:SetAttribute(ATTR.Fingerprint, SkyCar.fingerprint(entry))
end

local function groupOf(name: string): string?
	local at = string.find(name, SEP, 1, true)
	return if at ~= nil then string.sub(name, 1, at - 1) else nil
end

-- a moving rig's Model, its values in Root's frame (the sign rule in the header)
local function rigModel(name: string, rig: Rig): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute(ATTR.RigAxis, axis((assert(rig.axis, MODULE .. name .. "'s rig has no axis"))))
	if rig.point ~= nil then
		local at = point(rig.point)
		m:SetAttribute(ATTR.RigPoint, at)
		m.WorldPivot = CFrame.new(at)
	end
	if rig.kind == KIND.Hinge then
		local openDeg = assert(rig.openDeg, MODULE .. name .. "'s hinge has no openDeg")
		m:SetAttribute(ATTR.RigOpenDeg, SkyCarModel.turnFromRecipe(openDeg))
	elseif rig.kind == KIND.Swivel then
		local rangeDeg = assert(rig.rangeDeg, MODULE .. name .. "'s swivel has no rangeDeg")
		m:SetAttribute(ATTR.RigRangeDeg, SkyCarModel.turnFromRecipe(rangeDeg))
	else
		m:SetAttribute(ATTR.RigTravel, (assert(rig.travel, MODULE .. name .. "'s slide has no travel")))
	end
	return m
end

local function moving(rig: string?): Rig?
	local r = if rig ~= nil then RECIPES.rigs[rig] else nil
	if r == nil then
		return nil
	end
	return if r.kind == KIND.Hinge or r.kind == KIND.Swivel or r.kind == KIND.Slide then r else nil
end

-- where each element goes: its rig's Model, its seat or the car; the rigs' Models and the Seats made here
type Homes = { rigs: { [string]: Model }, seats: { [string]: Seat }, shells: { [string]: string }, car: Model }

local function seatOf(names: SkyCarNames.SeatNames, model: Model): Seat
	local shell: Union? = nil
	for _, u in RECIPES.unions do
		if u.name == names.name then
			shell = u
		end
	end
	local cushion = assert(shell, MODULE .. "no seat union " .. names.name).prims[1]
	local at = vecOf(cushion.pos)
	local turn = CFrame.lookAt(Vector3.zero, Vector3.new(-math.sign(at.x), 0, 0))
	local s = turn:VectorToObjectSpace(Vector3.new(cushion.size[1], cushion.size[2], cushion.size[3]))
	local seat = Instance.new("Seat")
	seat.Name = names.name
	seat.Size = Vector3.new(math.abs(s.X), math.abs(s.Y), math.abs(s.Z))
	seat.CFrame = FRAME * CFrame.new(at.x, at.y, at.z) * turn
	Kit.finish(seat, Kit.Palette.Invisible, nil)
	seat.Parent = model
	return seat
end

-- the rig's Model for an entry of a moving rig, made with the rig's first entry (named its group)
local function rigFor(h: Homes, entry: Union | Part)
	local key = entry.rig
	local rig = moving(key)
	if key == nil or rig == nil then
		return
	end
	local made: Model? = h.rigs[key]
	if made == nil then
		local name = assert(groupOf(entry.name), MODULE .. entry.name .. " is in a rig but has no group")
		local m = rigModel(name, rig)
		m.Parent = h.car
		h.rigs[key] = m
	end
end

local function homes(model: Model): Homes
	local h: Homes = { rigs = {}, seats = {}, shells = {}, car = model }
	for _, u in RECIPES.unions do
		rigFor(h, u)
	end
	for _, p in RECIPES.parts do
		rigFor(h, p)
	end
	for _, names in P.Seats do
		h.seats[names.name] = seatOf(names, model)
		h.shells[names.name] = names.Shell
	end
	return h
end

-- an element's parent and name
local function place(h: Homes, entry: Union | Part): (Instance, string)
	local rig = if moving(entry.rig) ~= nil then h.rigs[entry.rig :: string] else nil
	if rig ~= nil then
		return rig, entry.name
	end
	local shell = h.shells[entry.name]
	if shell ~= nil then
		return h.seats[entry.name], shell
	end
	local group = groupOf(entry.name)
	local seat = if group ~= nil then h.seats[group] else nil
	return if seat ~= nil then seat else h.car, entry.name
end

-- Root, ThrustAt and the boarding points
local function root(model: Model): BasePart
	local r = Instance.new("Part")
	r.Name = P.Root
	r.Size = C.RootSize
	r.CFrame = CFrame.new(point({ 0, RECIPES.ground, 0 }))
	Kit.finish(r, Kit.Palette.Invisible, DECOR)
	r.CanQuery = false
	local nozzle: Part? = nil
	for _, p in RECIPES.parts do
		if p.name == P.Cruise[1].Nozzle then
			nozzle = p
		end
	end
	local thrust = Instance.new("Attachment")
	thrust.Name = P.ThrustAt
	thrust.CFrame = CFrame.new(point({ 0, assert(nozzle, MODULE .. "no " .. P.Cruise[1].Nozzle).pos[2], 0 }))
	thrust.Parent = r
	for _, door in P.Doors do
		local found: Point? = nil
		for _, pt in RECIPES.points do
			if pt.name == door.RideAt then
				found = pt
			end
		end
		local pt = assert(found, MODULE .. "no point " .. door.RideAt)
		local at = point(pt.pos)
		local a = Instance.new("Attachment")
		a.Name = door.RideAt
		a.CFrame = CFrame.lookAt(at, at + axis(pt.faces))
		a.Parent = r
	end
	r.Parent = model
	return r
end

-- ---------------------------------------------------------------- the trim's dressing
-- a light's look at level 1 (Kit.SkyCar.Lamps' and .Landing's); Angle a SpotLight's
type LightSpec = { Color: Color3, Brightness: number, Range: number, Shadows: boolean }
type SpotSpec = LightSpec & { Angle: number }
-- the plate's labels' face: Kit.Display's in-world displays'
local LABEL_WEIGHT = assert(
	Enum.FontWeight:FromName(Kit.Display.LabelFontWeight),
	MODULE .. "no font weight " .. Kit.Display.LabelFontWeight
)
-- one argument per name: assert also returns its message, which would land in Font.new's style
local LABEL_FACE = Font.new(Kit.Display.LabelFont, LABEL_WEIGHT)
-- the class Kit.fitLine caps a label's text size with
local FIT_CLASS = "UITextSizeConstraint"
-- the plate's canvas may differ from its sections' sum by float error only: under a pixel
local PIXEL = 1

-- the trim's built part named name
local function got(trim: { [string]: BasePart }, name: string): BasePart
	return assert(trim[name], MODULE .. "the additions built no " .. name)
end

-- a lit trim part built unlit: its lit Transparency kept in LitTransparency, then unseen, casting no shadow over the
-- light it carries
local function unlit(p: BasePart): BasePart
	p:SetAttribute(ATTR.LitTransparency, p.Transparency)
	p.Transparency = UNLIT
	p.CastShadow = false
	return p
end

-- a light's shared look, disabled (the runtime enables it above level 0), then parented to part
local function light(l: Light, name: string, spec: LightSpec, part: BasePart)
	l.Name = name
	l.Color = spec.Color
	l.Brightness = spec.Brightness
	l.Shadows = spec.Shadows
	l.Enabled = false
	l.Parent = part
end

-- a SpotLight on part's Right side (each lit piece's outward or downward face: SkyCarAdditions)
local function spotLight(part: BasePart, name: string, spec: SpotSpec)
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Right
	l.Range = spec.Range
	l.Angle = spec.Angle
	light(l, name, spec, part)
end

local function pointLight(part: BasePart, name: string, spec: LightSpec)
	local l = Instance.new("PointLight")
	l.Range = spec.Range
	light(l, name, spec, part)
end

-- a plate's section: a clear Frame across the canvas inside its margin, top px down, height px high
local function section(gui: SurfaceGui, name: string, margin: number, top: number, height: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = UDim2.fromOffset(margin, top)
	f.Size = UDim2.new(1, -2 * margin, 0, height)
	f.BackgroundTransparency = Kit.Palette.Invisible.Transparency
	f.Parent = gui
	return f
end

-- a section's one line, its text empty until the runtime writes it, textPx high inside the section's pad (Kit.fitLine
-- in a section rowPx high)
type Line = { name: string, fit: string, textPx: number, rowPx: number, color: Color3, transparency: number }
local function line(row: Frame, l: Line)
	local t = Instance.new("TextLabel")
	t.Name = l.name
	t.BackgroundTransparency = Kit.Palette.Invisible.Transparency
	t.FontFace = LABEL_FACE
	t.TextColor3 = l.color
	t.TextTransparency = l.transparency
	t.Text = ""
	Kit.fitLine(t, l.textPx, l.rowPx)
	local cap = assert(t:FindFirstChildWhichIsA(FIT_CLASS), MODULE .. "Kit.fitLine made no " .. FIT_CLASS)
	cap.Name = l.fit
	t.Parent = row
end

-- the plate's screen on its Face's Right side, disabled (lit only on a player's car, at the pilot's tail end): the word
-- (VIP or STAFF) in brass above the pilot's name in LED white, Kit.SkyCar.Plate's spacing, which fills the face's height
local function plateGui(face: BasePart, names: SkyCarNames.PlateNames)
	local K, D = C.Plate, Kit.Display
	local wordH, pilotH = K.WordLine + 2 * K.Pad, K.PilotLine + 2 * K.Pad
	assert(
		math.abs(2 * K.Margin + wordH + K.Gap + pilotH - face.Size.Y * K.Pps) < PIXEL,
		MODULE .. "Kit.SkyCar.Plate's sections don't fill " .. names.Face .. "'s height"
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = names.Gui
	gui.Face = Enum.NormalId.Right
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = K.Pps
	gui.LightInfluence = 0 -- self-lit, as the lift displays: lettering lit by the car's lamp, not the night
	gui.Enabled = false
	local word = section(gui, names.WordRow, K.Margin, K.Margin, wordH)
	line(word, {
		name = names.Word,
		fit = names.WordFit,
		textPx = K.WordLine,
		rowPx = wordH,
		color = D.TextBrass,
		transparency = D.TextBrassTransparency,
	})
	local pilot = section(gui, names.PilotRow, K.Margin, K.Margin + wordH + K.Gap, pilotH)
	line(pilot, {
		name = names.Pilot,
		fit = names.PilotFit,
		textPx = K.PilotLine,
		rowPx = pilotH,
		color = D.Led,
		transparency = D.TextPrimaryTransparency,
	})
	gui.Parent = face
end

-- the trim's lights, its lit parts built unlit, and the plates' screens
local function dress(trim: { [string]: BasePart })
	for _, lamp in P.Lamps do
		spotLight(unlit(got(trim, lamp.Head)), lamp.HeadLight, C.Lamps.Head)
		pointLight(unlit(got(trim, lamp.Tail)), lamp.TailLight, C.Lamps.Tail)
	end
	spotLight(unlit(got(trim, P.Landing.Lens)), P.Landing.Light, C.Landing.Light)
	for _, names in P.Plates do
		plateGui(got(trim, names.Face), names)
	end
end

-- the additions' elements, loose in the car (none in the hull), then dressed
local function additions(model: Model)
	local trim: { [string]: BasePart } = {}
	local function made(built: BasePart, entry: SkyCarAdditions.Union | SkyCarAdditions.Part)
		assert(HULL[entry.name] == nil, MODULE .. entry.name .. " is trim, never the hull")
		finish(built, entry, entry.name)
		built.Parent = model
		trim[entry.name] = built
		task.wait()
	end
	for _, u in ADDED.unions do
		made(unionOf(u.name, u.prims, DEFAULT), u)
	end
	for _, p in ADDED.parts do
		made(primitive(p, DEFAULT), p)
	end
	dress(trim)
end

function SkyCar.template(parent: Instance): Model
	local model, flush = Kit.chunk(C.Names.Template)
	model.PrimaryPart = root(model)
	local h = homes(model)
	for _, u in RECIPES.unions do
		local into, name = place(h, u)
		local built = unionOf(u.name, u.prims, if HULL[name] then PRECISE else DEFAULT)
		finish(built, u, name)
		built.Parent = into
		task.wait()
	end
	for _, p in RECIPES.parts do
		local into, name = place(h, p)
		local built = if p.strut ~= nil
			then strutOf(p, p.strut)
			else primitive(p, if HULL[name] then PRECISE else DEFAULT)
		finish(built, p, name)
		built.Parent = into
		task.wait()
	end
	additions(model)
	local old = parent:FindFirstChild(C.Names.Template)
	if old ~= nil then
		old:Destroy()
	end
	return flush(parent)
end

return table.freeze(SkyCar)
