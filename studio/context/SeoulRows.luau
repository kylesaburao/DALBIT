--!strict
-- The Seoul 2100 part rows' builder (brief 42): the one place a section's plan rows become instances, so every section
-- constructor (SeoulSite, SeoulStadium, SeoulProduction, SeoulTowers, SeoulBelow, SeoulRoof) builds its geometry the
-- same way. The schema is docs/detail-notes/seoul/rows.md; the Python writer is studio/context/seoul_rows.py; the names
-- (keys, column positions, shapes, flags, streams, finish prefixes, kinds) are SeoulNames.Rows.
--   SeoulRows.build(sectionModel, tables, plan, kit, sources?) -> Counts { parts, lights, models }: builds every row
--     key of `tables` (a SeoulPlan section table, or one a constructor built in memory: the same shape, each key a list
--     of rows, each row a flat list in its key's column order) into sectionModel. Other keys (Lowest, PlateOpenings, a
--     section's own data) are left alone. `sources` is where the Scripts rows' scripts are found by name (default
--     script.Parent, ServerStorage.DalbitContext); it is read only when a Scripts row is present.
-- First SeoulRowsRead.read checks every row (its header lists each error), then every Scripts row's scripts are found
-- in sources (each name the allowlist gives its key; one missing errors, naming SeoulRows, the row and the name), so a
-- bad set errors whole, naming SeoulRows, the key and the row, before anything is built; nothing is skipped. Then, in
-- order:
--   Models: a Model each, ModelStreamingMode from its stream (Atomic, Persistent, Default, Nonatomic), its attrs as
--     attributes (each the value SeoulRowsRead decoded: a number, string, boolean, CFrame or Color3), its tags
--     (Instance:AddTag), and pivotAttr (when not "") set to the CFrame of pivot {x, y, z, yaw, pitch, roll} by the
--     parts' composition (SeoulRowsRead.frame). A model with parent 0 stays outside the DataModel until the end; a
--     nested one goes into its parent model at once (a parent is always an earlier row).
--   Parts, in row order, into their model (0: sectionModel): a Part, a WedgePart for "wedge", a Seat when flagged
--     "S" (a cyl or ball sets its Shape to Cylinder or Ball). Size is SeoulRowsRead.sizeOf's; CFrame is
--     SeoulRowsRead.frame of {cx, cy, cz, yaw, pitch, roll} (rows.md "The exact transform"); finish through
--     Kit.finish ("d" decor, "n" CastShadow false); "s" Kit.structural after (nothing else is locked); meta through
--     SeoulParts.stamp. A ring is one UnionOperation (Rows.Ring.Union): its outer cylinder less a coaxial bore cylinder
--     its RingBores diameter across, the bore Kit.Detail.CSG_OVERRUN longer at each end, through Kit.subtract; the
--     union is Locked whatever its flags, its CollisionFidelity Box when decor and Default otherwise, and it is the
--     part every other row naming that Parts row reaches.
--   PartNames, PartTags, PartAttrs (each value as decoded, a CFrame or Color3 included); Lights (spot, surface, point:
--     Brightness, Range, Color from the colour finish, Shadows, Enabled, and a spot's or surface's Angle and Face;
--     "kit:<kind>" through Kit.light with the face (a kind in Kit.Atmosphere.DayNight.kinds also tags its part through
--     Kit.dayNight, so the sky's DayNight lights it by the hour), then Enabled as the row says, its Shadows the kind's);
--     Attachments (offsets in the part's own plan axes: ox along sx, oy along sy, oz up, so Position = (ox, oz, -oy) as
--     Size is (sx, sz, sy)); AttachTags and AttachAttrs on those Attachments, LightTags and LightAttrs on those Lights
--     (each value as decoded); Beams (Attachment0 and 1, widths, LightEmission, Segments, FaceCamera, Enabled, Color from
--     the colour finish, Transparency the row's, unlit by the scene, parented to part0, as Club's head beams); Emitters
--     ("haze": a ParticleEmitter named SeoulNames.Rows.HazeEmitter filling the part's box as ECLIPSE's wash haze does
--     (Club.hazeBox's shape, Kit.Detail's HAZE_* values, in LightColorUv; its rate HAZE_WASH_DENSITY times the part's
--     plan area), Enabled as given); Signs (a SurfaceGui on the face, PixelsPerStud WORDMARK_PPS, one TextLabel fitted
--     by Kit.fitLine at SeoulRowsRead.signLine's height: "plate" lit as the wordmark (WORDMARK_LIGHT), "exit" self-lit
--     as Circulation's exit signs; the font a Kit.Display key naming a family (LabelFont, at LabelFontWeight) or an
--     Enum.Font name); Interiors (the part made Kit.Palette.Invisible and decor, then Kit.interior with the
--     Kit.Atmosphere.Interiors entry of that name); TabletPlaces (Kit.tabletPlace or a seat-only Kit.tabletMarker on the part, at the part's own
--     CFrame, or at the row's offset from it when it has one: the row's part is the place's parent, the table the
--     food runtime reads) and TabletSeats (Kit.tabletSeat into that place's seat Folder);
--     Gates (kit.Walls.park(leaf model, hx, hy, openYaw), then kit.Walls.swing(leaf, hx, hy, Root.z + hz, width,
--     openYaw, {cx, cy}, carrier part, sound)).
--   Scripts: into the row's model, its attributes (SeoulRowsRead.kitAttrs of the source's Kit table), then a clone of
--     each script SeoulNames.Scripts names for its key, in that order, each a Script clone enabled (the templates sit
--     disabled in DalbitContext), a ModuleScript clone as it is.
--   Then each model whose row has a world pivot (SeoulRowsRead's worldPivot, the rows' composition) takes it as its
--     WorldPivot, after every pass that places its parts, so the built GetPivot() is the row's.
--   Last, each model with parent 0 goes into sectionModel.
-- Yields: one task.wait() after every Root.chunk writes, counted across models and passes (a part, a model, a light,
-- an attachment, a beam, an emitter, a sign, an interior, a tablet place or seat, a gate, a script clone each count
-- one; putting a top
-- model into sectionModel counts the parts under it), and one at the end, so no Studio call runs long. The model tree
-- is outside the DataModel while it builds (SeoulBuild builds its root unparented), so no write lands in the place
-- before the end.
-- Types: Counts; the row records and Tables are SeoulRowsRead's.
-- ModuleScript at ServerStorage.DalbitContext.SeoulRows. Mirror of studio/context/SeoulRows.luau in the project folder.
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")
local SeoulRowsRead = require("./SeoulRowsRead")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit
type PartOpts = SeoulParts.PartOpts
type Set = SeoulRowsRead.Set
type PartRow = SeoulRowsRead.PartRow
type LightRow = SeoulRowsRead.LightRow
type SignRow = SeoulRowsRead.SignRow
type Swatch = SeoulParts.Swatch

export type Counts = { parts: number, lights: number, models: number }

local R = SeoulNames.Rows
local S, F, L = R.Shape, R.Flag, R.Light
local hasFlag, fail, frame = SeoulRowsRead.hasFlag, SeoulRowsRead.fail, SeoulRowsRead.frame
local TURN = 2 * math.pi -- a full turn, in radians
-- The engine's ends of a 0..1 range, not tuned values: LightInfluence 0 is unlit by the scene (self-lit, as Club's
-- beams and Circulation's exit signs), LightEmission 1 full additive glow (as Club.hazeBox's puffs); a sequence runs
-- from time 0 to 1.
local ENGINE = table.freeze({ Unlit = 0, FullEmission = 1, SequenceStart = 0, SequenceEnd = 1 })

local STREAMING = table.freeze({
	[R.Stream.Atomic] = Enum.ModelStreamingMode.Atomic,
	[R.Stream.Persistent] = Enum.ModelStreamingMode.Persistent,
	[R.Stream.Default] = Enum.ModelStreamingMode.Default,
	[R.Stream.Nonatomic] = Enum.ModelStreamingMode.Nonatomic,
})

local SeoulRows = {}

-- yields once `cap` writes have built up since the last yield (add counts k, tick one), and on flush() when any are
-- pending
type Pacer = { add: (k: number) -> (), tick: () -> (), flush: () -> () }
local function pacer(cap: number): Pacer
	local n = 0
	local function flush()
		if n > 0 then
			n = 0
			task.wait()
		end
	end
	local function add(k: number)
		n += k
		if n >= cap then
			flush()
		end
	end
	return {
		add = add,
		tick = function()
			add(1)
		end,
		flush = flush,
	}
end

local function buildModels(set: Set, kit: SeoulKit, plan: SeoulPlan, pace: Pacer): { Model }
	local out: { Model } = {}
	for i, row in set.models do
		local m = Instance.new("Model")
		m.Name = row.name
		m.ModelStreamingMode = STREAMING[row.stream]
		for k, v in row.attrs do
			m:SetAttribute(k, v)
		end
		for _, t in row.tags do
			m:AddTag(t)
		end
		if row.pivotAttr ~= "" then
			m:SetAttribute(row.pivotAttr, frame(kit, plan, row.pivot))
		end
		if row.parent ~= 0 then
			m.Parent = out[row.parent]
		end
		out[i] = m
		pace.tick()
	end
	return out
end

-- each model's WorldPivot where its row sets one
local function placePivots(set: Set, models: { Model })
	for i, row in set.models do
		local pivot = row.worldPivot
		if pivot ~= nil then
			models[i].WorldPivot = pivot
		end
	end
end

local function newPart(row: PartRow): BasePart
	if row.shape == S.Wedge then
		return Instance.new("WedgePart")
	end
	local p: Part = if hasFlag(row.flags, F.Seat) then Instance.new("Seat") else Instance.new("Part")
	if row.shape == S.Cyl or row.shape == S.Ring then
		p.Shape = Enum.PartType.Cylinder
	elseif row.shape == S.Ball then
		p.Shape = Enum.PartType.Ball
	end
	return p
end

-- a ring's union (Rows.Ring): `base`, its outer cylinder, less a coaxial bore `inner` across and CSG_OVERRUN past each
-- end, finished as the row says, Locked, its collision as fine as its flags need
local function ring(kit: SeoulKit, base: BasePart, inner: number, swatch: Swatch, opts: PartOpts): BasePart
	local bore = Instance.new("Part")
	bore.Name = R.Ring.Bore
	bore.Shape = Enum.PartType.Cylinder
	bore.Size = Vector3.new(base.Size.X + 2 * kit.Kit.Detail.CSG_OVERRUN, inner, inner)
	bore.CFrame = base.CFrame
	local u: UnionOperation = kit.Kit.subtract(nil, R.Ring.Union, base, { bore }, swatch, opts)
	u.Locked = true
	if opts.decor == true then
		u.CollisionFidelity = Enum.CollisionFidelity.Box
	end
	return u
end

local function buildParts(set: Set, kit: SeoulKit, plan: SeoulPlan, into: { Model }, section: Model, pace: Pacer)
	local out: { BasePart } = {}
	for i, row in set.parts do
		local p = newPart(row)
		p.Size = SeoulRowsRead.sizeOf(row)
		p.CFrame = frame(kit, plan, { row.cx, row.cy, row.cz, row.yaw, row.pitch, row.roll })
		local opts: PartOpts = { decor = hasFlag(row.flags, F.Decor) }
		if hasFlag(row.flags, F.NoShadow) then
			opts.CastShadow = false
		end
		local bore = set.bores[i]
		if bore ~= nil then
			p = ring(kit, p, bore, set.swatches[row.finish], opts)
		else
			kit.Kit.finish(p, set.swatches[row.finish], opts)
		end
		if hasFlag(row.flags, F.Structural) then
			kit.Kit.structural(p)
		end
		if row.meta ~= 0 then
			local m = set.meta[row.meta]
			SeoulParts.stamp(p, m.sourceId, m.group, m.component, m.placement)
		end
		p.Parent = if row.model == 0 then section else into[row.model]
		out[i] = p
		pace.tick()
	end
	return out
end

local function colourOf(set: Set, key: string): Color3
	-- a swatch is { material, colour, ... } (SeoulParts.Swatch)
	return set.swatches[key][2] :: Color3
end

local function buildLight(set: Set, kit: SeoulKit, row: LightRow, part: BasePart): Light
	local f = if row.face == "" then nil else set.faces[row.face]
	if string.sub(row.class, 1, #L.Kit) == L.Kit then
		local kind = string.sub(row.class, #L.Kit + 1)
		-- Kit.light sets the kind's Shadows; the row's are for the plain classes only
		local l = kit.Kit.light(part, kind, f)
		l.Enabled = row.enabled
		if kit.Kit.Atmosphere.DayNight.kinds[kind] ~= nil then
			kit.Kit.dayNight(part)
		end
		return l
	end
	local l: Light
	if row.class == L.Spot then
		local spot = Instance.new("SpotLight")
		spot.Range, spot.Angle = row.range, row.angle
		if f ~= nil then
			spot.Face = f
		end
		l = spot
	elseif row.class == L.Surface then
		local surface = Instance.new("SurfaceLight")
		surface.Range, surface.Angle = row.range, row.angle
		if f ~= nil then
			surface.Face = f
		end
		l = surface
	else
		local point = Instance.new("PointLight")
		point.Range = row.range
		l = point
	end
	l.Brightness = row.brightness
	l.Color = colourOf(set, row.colour)
	l.Shadows = row.shadows
	l.Enabled = row.enabled
	l.Parent = part
	return l
end

-- the tags and attributes rows on their instances (an attachment's or a light's, `on` giving it by its row)
local function mark(on: (number) -> Instance, tags: { SeoulRowsRead.MarkTagRow }, attrs: { SeoulRowsRead.MarkAttrRow })
	for _, row in tags do
		on(row.on):AddTag(row.tag)
	end
	for _, row in attrs do
		on(row.on):SetAttribute(row.name, row.value)
	end
end

local function buildPartRows(set: Set, kit: SeoulKit, parts: { BasePart }, pace: Pacer)
	for _, row in set.names do
		parts[row.part].Name = row.name
	end
	for _, row in set.tags do
		parts[row.part]:AddTag(row.tag)
	end
	for _, row in set.attrs do
		parts[row.part]:SetAttribute(row.name, row.value)
	end
	local lights: { Light } = {}
	for i, row in set.lights do
		lights[i] = buildLight(set, kit, row, parts[row.part])
		pace.tick()
	end
	local atts: { Attachment } = {}
	for i, row in set.attachments do
		local a = Instance.new("Attachment")
		a.Name = row.name
		a.Position = Vector3.new(row.ox, row.oz, -row.oy)
		a.Parent = parts[row.part]
		atts[i] = a
		pace.tick()
	end
	mark(function(i: number): Instance
		return atts[i]
	end, set.attachTags, set.attachAttrs)
	mark(function(i: number): Instance
		return lights[i]
	end, set.lightTags, set.lightAttrs)
	for _, row in set.beams do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = atts[row.att0], atts[row.att1]
		b.Width0, b.Width1 = row.width0, row.width1
		b.LightEmission = row.emission
		b.LightInfluence = ENGINE.Unlit
		b.Segments = row.segments
		b.FaceCamera = row.faceCamera
		b.Color = ColorSequence.new(colourOf(set, row.colour))
		b.Transparency = NumberSequence.new(row.transparency)
		b.Enabled = row.enabled
		b.Parent = parts[row.part0]
		pace.tick()
	end
end

-- ECLIPSE's wash haze (Club.hazeBox) filling part's box, its rate by the part's plan area
local function haze(kit: SeoulKit, part: BasePart, enabled: boolean): ParticleEmitter
	local D = kit.Kit.Detail
	local e = Instance.new("ParticleEmitter")
	e.Name = R.HazeEmitter
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = D.HAZE_WASH_DENSITY * part.Size.X * part.Size.Z
	e.Lifetime = NumberRange.new(D.HAZE_LIFE / 2, D.HAZE_LIFE)
	e.Speed = NumberRange.new(0, D.HAZE_WASH_DRIFT)
	-- any direction: the puffs wander, they don't stream
	e.SpreadAngle = Vector2.new(math.deg(TURN / 2), math.deg(TURN / 2))
	e.Size = NumberSequence.new(D.HAZE_SIZE)
	e.Rotation = NumberRange.new(0, math.deg(TURN))
	e.RotSpeed = NumberRange.new(-D.HAZE_WASH_SPIN, D.HAZE_WASH_SPIN)
	local f, t, clear = D.HAZE_WASH_FADE, D.HAZE_WASH_T, kit.Kit.Palette.Invisible.Transparency
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(ENGINE.SequenceStart, clear),
		NumberSequenceKeypoint.new(f, t),
		NumberSequenceKeypoint.new(ENGINE.SequenceEnd - f, t),
		NumberSequenceKeypoint.new(ENGINE.SequenceEnd, clear),
	})
	e.Color = ColorSequence.new(kit.Kit.LightColorUv)
	e.LightEmission = ENGINE.FullEmission
	e.LightInfluence = ENGINE.Unlit
	e.Brightness = D.HAZE_WASH_BRIGHTNESS
	e.Texture = D.HAZE_TEXTURE
	e.Enabled = enabled
	e.Parent = part
	return e
end

-- the label's font: a Kit.Display family (at LabelFontWeight) or an Enum.Font (SeoulRowsRead checked it is one)
local function setFont(kit: SeoulKit, label: TextLabel, font: string)
	local Disp = kit.Kit.Display
	local family = ((Disp :: unknown) :: { [string]: unknown })[font]
	if type(family) == "string" then
		local weight = Enum.FontWeight:FromName(Disp.LabelFontWeight)
		if weight ~= nil then
			label.FontFace = Font.new(family, weight)
		else
			fail(font, `Kit.Display.LabelFontWeight {Disp.LabelFontWeight} isn't an Enum.FontWeight`)
		end
		return
	end
	local item = Enum.Font:FromName(font)
	if item ~= nil then
		label.Font = item
	else
		fail(font, "isn't an Enum.Font")
	end
end

local function sign(set: Set, kit: SeoulKit, row: SignRow, part: BasePart): SurfaceGui
	local D = kit.Kit.Detail
	local f = set.faces[row.face]
	local _, h = SeoulRowsRead.faceSize(part.Size, f)
	local pps = D.WORDMARK_PPS
	local g = Instance.new("SurfaceGui")
	g.Face = f
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = if row.style == R.Sign.Exit then ENGINE.Unlit else D.WORDMARK_LIGHT
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = kit.Kit.Palette.Invisible.Transparency
	label.Text = row.text
	setFont(kit, label, row.font)
	label.TextColor3 = colourOf(set, row.colour)
	kit.Kit.fitLine(label, SeoulRowsRead.signLine(kit, row.style, h) * pps, h * pps)
	label.Parent = g
	g.Parent = part
	return g
end

local function buildFixtures(set: Set, kit: SeoulKit, parts: { BasePart }, pace: Pacer)
	for _, row in set.emitters do
		haze(kit, parts[row.part], row.enabled)
		pace.tick()
	end
	for _, row in set.signs do
		sign(set, kit, row, parts[row.part])
		pace.tick()
	end
	local entries = kit.Kit.Atmosphere.Interiors.Entries
	for _, row in set.interiors do
		local part = parts[row.part]
		kit.Kit.finish(part, kit.Kit.Palette.Invisible, { decor = true })
		kit.Kit.interior(part, entries[row.entry])
		pace.tick()
	end
	local lists: { Folder } = {}
	for i, row in set.tabletPlaces do
		local part = parts[row.part]
		local at = if row.offset ~= nil then row.offset else CFrame.new()
		if row.key == kit.Kit.SkyGarden.Key then
			local _, list = kit.Kit.tabletPlace({
				part = part,
				foot = if row.tablet then at else nil,
				place = row.place,
				key = row.key,
				name = row.name,
				class = kit.Kit.Food.Table.Class.Open,
				surface = row.key,
			})
			lists[i] = list
		else
			assert(not row.tablet, "SeoulRows: unregistered tablet " .. row.key)
			local _, list = kit.Kit.tabletMarker({ part = part, place = row.place, key = row.key, name = row.name }, at)
			lists[i] = list
		end
		pace.tick()
	end
	for _, row in set.tabletSeats do
		kit.Kit.tabletSeat(lists[row.list], parts[row.seat], row.name)
		pace.tick()
	end
end

local function buildGates(set: Set, kit: SeoulKit, plan: SeoulPlan, models: { Model }, parts: { BasePart }, pace: Pacer)
	local W = kit.Walls
	if W == nil then
		if #set.gates > 0 then
			fail(R.Key.Gates, "the kit has no Walls (Build.Walls), which a gate needs")
		end
		return
	end
	for _, row in set.gates do
		local leaf = models[row.model]
		W.park(leaf, row.hx, row.hy, row.openYaw)
		local centre = { row.cx, row.cy }
		W.swing(
			leaf,
			row.hx,
			row.hy,
			plan.Root.z + row.hz,
			row.width,
			row.openYaw,
			centre,
			parts[row.carrier],
			row.sound
		)
		pace.tick()
	end
end

-- each Scripts row's source scripts in `sources`, by row: every name its key's allowlist entry gives, all found
local function findScripts(set: Set, sources: Instance?): { { LuaSourceContainer } }
	local out: { { LuaSourceContainer } } = {}
	if #set.scripts == 0 then
		return out
	end
	if sources == nil then
		return fail(R.Key.Scripts, "no folder to find the scripts in (SeoulRows has no parent)")
	end
	for i, row in set.scripts do
		local found: { LuaSourceContainer } = {}
		for j, name in row.scripts do
			local template = sources:FindFirstChild(name)
			if template == nil or not template:IsA("LuaSourceContainer") then
				return fail(`{R.Key.Scripts} row {i}`, `no script {name} in {sources:GetFullName()} for key {row.key}`)
			end
			found[j] = template :: LuaSourceContainer
		end
		out[i] = found
	end
	return out
end

local function buildScripts(set: Set, models: { Model }, templates: { { LuaSourceContainer } }, pace: Pacer)
	for i, row in set.scripts do
		local model = models[row.model]
		for k, v in row.attrs do
			model:SetAttribute(k, v)
		end
		for _, template in templates[i] do
			local clone = template:Clone()
			if clone:IsA("Script") then
				clone.Enabled = true
			end
			clone.Parent = model
			pace.tick()
		end
	end
end

-- the parts under each top model (parent 0), nested models' included, by its Models index
local function partsUnderTops(set: Set): { [number]: number }
	local top: { number } = {}
	local out: { [number]: number } = {}
	for i, row in set.models do
		top[i] = if row.parent == 0 then i else top[row.parent]
		out[top[i]] = 0
	end
	for _, row in set.parts do
		if row.model ~= 0 then
			local t = top[row.model]
			out[t] += 1
		end
	end
	return out
end

function SeoulRows.build(
	sectionModel: Model,
	tables: unknown,
	plan: SeoulPlan,
	kit: SeoulKit,
	sources: Instance?
): Counts
	if type(tables) ~= "table" then
		return fail(sectionModel.Name, "the table set must be a table")
	end
	local set = SeoulRowsRead.read(tables :: { [string]: unknown }, kit, plan)
	local templates = findScripts(set, if sources ~= nil then sources else script.Parent)
	local pace = pacer(plan.Root.chunk)
	local models = buildModels(set, kit, plan, pace)
	local parts = buildParts(set, kit, plan, models, sectionModel, pace)
	buildPartRows(set, kit, parts, pace)
	buildFixtures(set, kit, parts, pace)
	buildGates(set, kit, plan, models, parts, pace)
	buildScripts(set, models, templates, pace)
	placePivots(set, models)
	local under = partsUnderTops(set)
	for i, row in set.models do
		if row.parent == 0 then
			models[i].Parent = sectionModel
			pace.add(under[i])
		end
	end
	pace.flush()
	return { parts = #set.parts, lights = #set.lights, models = #set.models }
end

return table.freeze(SeoulRows)
