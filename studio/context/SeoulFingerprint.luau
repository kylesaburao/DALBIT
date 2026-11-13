--!strict
-- The fingerprint of one section (brief 47; SeoulGraft's header says what a section can be): compares a live section with a sibling kit section and names the chunks
-- that differ, seeing what Snapshot can't (tags, Locked, attributes, attachments, beams, emitters, signs, prompts and the
-- rest of FIELDS). Read-only and pure: it writes nothing and uses no service, so it runs on
-- studio/context/tests/seoul_mock.luau as in Studio. Run in Edit through execute_luau from a fresh clone of
-- DalbitContext, as Build5o's builds; nothing requires it at server start and nothing runs at require time. Nothing Build
-- reads changes.
--   Deps { Snapshot, cap }: studio/build/Snapshot.luau from the caller's fresh clone, and the chunk value of the plan the
--     section is built from.
--   SeoulFingerprint.take(section, deps) -> Print { root, cap, instances, parts, refs, gaps }: the tree of hashes. It
--     yields with task.wait() after every YIELD_EVERY instances, so a Studio call stays short.
--   SeoulFingerprint.compare(livePrint, kitPrint) -> Comparison { changed, onlyLive, onlyKit, unknownClasses, total,
--     crossReferences, partners, unitRoots, equal }. It errors when the two prints' caps differ. It doesn't yield.
--     changed: { path, reason, partsLive, partsKit, loose, parent, live, kit, parentLive }, sorted by path; reason is a
--       SeoulFingerprint.Reason. live and kit are the unit's two instances; parentLive is the instance of the live unit's
--       parent, nil when the section itself is the unit. A unit is addressed by these, since twins share a path.
--     onlyLive, onlyKit: { path, parts, loose, parent, gap, live, kit, parentLive }, the units with no partner. live or kit
--       is the one instance, and parentLive the live container of the pair it hangs under, on either side; gap says the
--       unit holds something unreadable.
--     unknownClasses: sorted names of what the fingerprint can't read, from both prints: a class FIELDS doesn't know, or
--       <class>.<field> for a property that couldn't be read or an attribute or field whose value type ENCODE doesn't know.
--     total: { live, kit }: how many units each side has.
--     crossReferences: { side, from, field, to, holder, target }, each reference (a REFS field or a target outside the
--       section) whose target isn't in its own unit. side is a SeoulFingerprint.Side; holder and target are the instances
--       (SeoulRewire keeps these right across a graft).
--     partners: each matched pair's two instances, both ways: every unit with a partner, every descended container and the
--       two roots.
--     unitRoots: the instance of every unit, on both sides, one-sided ones included.
--     equal: no unit on one side only and no changed unit, other than one whose only reason is Reason.Union.
-- A node's own line: ClassName, Name, Snapshot.line(d) where there is one, Locked, sorted tags, sorted attributes with
-- typed values, then FIELDS' values for its class and its references. A reference is written as its target's path from the
-- section, class and own values and its parent's Snapshot line, so a repeated name can't hide which target it means; a
-- target outside the section is written by its full name. Numbers round to NUMBER_FORMAT, as Snapshot's.
-- The root's section versions (SeoulNames.Attr.SectionVersion) sit above the section, so no print of a section reads them.
-- No print reads the swap stamp (SwapStamp.Attr) either: it isn't built output, and a section that is itself a root (the
-- district's, the Building) carries it, so reading it would make every later graft of that root its own changed unit.
-- A node's hash: Snapshot.sum over its own line and its children's (name, hash) entries, sorted, so order never matters.
-- A gap never passes as equal: a class FIELDS doesn't know, an unreadable property (GUARDED fields, read in pcall) or a
-- value of a type ENCODE doesn't know makes its unit changed, even against itself, and names itself in unknownClasses.
-- A union's geometry can't be read: its Snapshot line holds only the bounding box, so a new cut inside it could read as
-- equal. So a unit holding a UnionOperation, equal in everything readable, is listed in changed with Reason.Union and always
-- swaps, and that row alone doesn't stop equal: the union itself is proved only by the new kit's bounding box.
-- Units are this module's own chunks, walked over both trees together, because a chunk can cross the cap between live and
-- kit: a pair of containers (Model or Folder) descends when either holds more than cap parts and both hold containers;
-- anything else is one unit. Each child of a descended pair is matched by name; same-name siblings pair by sorted hash, so
-- equal twins match first and only the rest are listed. A descended pair whose own lines differ is a changed unit itself,
-- moved whole, and isn't entered.
-- A path is SeoulTree.child's: for reading, never split, and shared by twins.
-- ModuleScript at ServerStorage.DalbitContext.SeoulFingerprint. Mirror of studio/context/SeoulFingerprint.luau in the
-- project folder.
-- Test: studio/context/tests/seoul_fingerprint.luau, and on demand studio/context/tests/seoul_fingerprint_replay.py.
local SeoulTree = require("./SeoulTree")
local SwapStamp = require(script.Parent.Parent.DalbitBuild.SwapStamp)

type SnapshotApi = SeoulTree.SnapshotApi

export type Deps = { Snapshot: SnapshotApi, cap: number }

export type Node = {
	name: string,
	instance: Instance,
	-- the sum of the own line alone
	own: number,
	hash: number,
	-- the parts in this subtree, itself included
	parts: number,
	isContainer: boolean,
	holdsContainers: boolean,
	-- a gap in the own line, and anywhere in the subtree
	ownGap: boolean,
	gap: boolean,
	-- a UnionOperation anywhere in the subtree
	union: boolean,
	-- a kept container's children; anything under a non-container is in its holder's hash and isn't kept
	children: { Node },
	parent: Node?,
}

-- A reference in the section: its holder and target as kept nodes, to nil for a target outside the section, and as the
-- instances themselves, which may sit below a kept node.
export type Ref = {
	from: Node,
	fromPath: string,
	field: string,
	to: Node?,
	toPath: string,
	holder: Instance,
	target: Instance,
}

export type Print = {
	root: Node,
	cap: number,
	instances: number,
	parts: number,
	refs: { Ref },
	-- what couldn't be read, by name, with how many times
	gaps: { [string]: number },
}

export type Changed = {
	path: string,
	reason: string,
	partsLive: number,
	partsKit: number,
	-- not a container, and so a loose unit of its descended parent
	loose: boolean,
	parent: string?,
	live: Instance,
	kit: Instance,
	-- nil when the section itself is the unit
	parentLive: Instance?,
}

export type OneSided = {
	path: string,
	parts: number,
	loose: boolean,
	parent: string?,
	gap: boolean,
	live: Instance?,
	kit: Instance?,
	parentLive: Instance,
}

export type CrossReference = {
	side: string,
	from: string,
	field: string,
	to: string,
	holder: Instance,
	target: Instance,
}

export type Comparison = {
	changed: { Changed },
	onlyLive: { OneSided },
	onlyKit: { OneSided },
	unknownClasses: { string },
	total: { live: number, kit: number },
	crossReferences: { CrossReference },
	partners: { [Instance]: Instance },
	unitRoots: { [Instance]: boolean },
	equal: boolean,
}

type FieldSet = {
	-- values read as they are
	values: { string },
	-- Instance references
	refs: { string },
	-- values read in pcall: a property that may be closed to execute_luau's capability
	guarded: { string },
}

type Walk = {
	section: Instance,
	snapshot: SnapshotApi,
	kept: { [Instance]: Node },
	pendingRefs: { { from: Instance, field: string, target: Instance } },
	instances: number,
	gaps: { [string]: number },
}

type Partition = {
	cap: number,
	changed: { Changed },
	onlyLive: { OneSided },
	onlyKit: { OneSided },
	units: { [Node]: boolean },
	partners: { [Instance]: Instance },
	unitRoots: { [Instance]: boolean },
	totalLive: number,
	totalKit: number,
}

local YIELD_EVERY = 2000
-- Snapshot's rounding of a number; -0 reads as 0
local NUMBER_FORMAT = "%.3f"
local NEGATIVE_ZERO = "-0.000"
local ZERO = "0.000"
-- Between a line's fields, and between records: neither appears in a name or a Snapshot line.
local FIELD_JOIN = "\0"
local RECORD_JOIN = "\1"
local VALUE_JOIN = ","
local GAP_JOIN = "."
local NO_LINE = "-"
local LOCKED = "locked"
local UNLOCKED = "unlocked"
local UNREADABLE = "unreadable"
local OUTSIDE = "outside "

local Class = table.freeze({
	Model = "Model",
	Folder = "Folder",
	BasePart = "BasePart",
	Union = "UnionOperation",
})

local Reason = table.freeze({
	Content = "content",
	OwnLine = "own line",
	Unknown = "unknown class or field",
	Union = "holds a union",
})

local Side = table.freeze({ Live = "live", Kit = "kit" })

local function fieldSet(values: { string }, refs: { string }?, guarded: { string }?): FieldSet
	return table.freeze({
		values = table.freeze(values),
		refs = table.freeze(refs or {}),
		guarded = table.freeze(guarded or {}),
	})
end

local NONE = fieldSet({})
-- What Snapshot's part line doesn't read and a constructor sets: Kit.finish's surfaces, Kit.Audio.carrier's
-- AudioCanCollide, CanQuery as Kit's lift pieces set it, PivotOffset as Traffic's cars set it. Locked is in every
-- BasePart's own line.
local PART_VALUES = table.freeze({ "TopSurface", "BottomSurface", "AudioCanCollide", "CanQuery", "PivotOffset" })

-- A part class's fields: every part's, and the one its own class adds.
local function partFields(extra: string?): FieldSet
	local values = table.clone(PART_VALUES)
	if extra ~= nil then
		table.insert(values, extra)
	end
	return fieldSet(values)
end

local PART = partFields()
-- Snapshot's light line reads the rest of what SeoulRows and Kit.light set.
local LIGHT = fieldSet({ "Enabled" })

-- Every class a constructor in Build, Kit or the context makes, Kit.light, Kit.Audio, Kit.fitLine, Kit.tabletPlace,
-- Kit.tabletSeat, StreetKit and Walls.swing included, with what each sets that Snapshot.line doesn't read.
local FIELDS: { [string]: FieldSet } = table.freeze({
	Model = fieldSet({ "ModelStreamingMode" }, { "PrimaryPart" }),
	Folder = NONE,
	Part = PART,
	WedgePart = PART,
	-- Kit.subtract's result: UsePartColor is in Snapshot's part line
	UnionOperation = PART,
	Seat = partFields("Disabled"),
	SpawnLocation = partFields("Duration"),
	PointLight = LIGHT,
	SpotLight = LIGHT,
	SurfaceLight = LIGHT,
	Attachment = fieldSet({ "Position", "Orientation" }),
	Beam = fieldSet({
		"Width0",
		"Width1",
		"LightEmission",
		"LightInfluence",
		"Segments",
		"FaceCamera",
		"Color",
		"Transparency",
		"Enabled",
		"Brightness",
		"Texture",
		"TextureMode",
		"TextureLength",
	}, { "Attachment0", "Attachment1" }),
	ParticleEmitter = fieldSet({
		"Shape",
		"ShapeStyle",
		"Rate",
		"Lifetime",
		"Speed",
		"SpreadAngle",
		"Size",
		"Rotation",
		"RotSpeed",
		"Transparency",
		"Color",
		"LightEmission",
		"LightInfluence",
		"Brightness",
		"Texture",
		"Enabled",
		"EmissionDirection",
	}),
	SurfaceGui = fieldSet({ "Face", "SizingMode", "PixelsPerStud", "LightInfluence" }),
	TextLabel = fieldSet({
		"BackgroundTransparency",
		"Text",
		"Font",
		"FontFace",
		"TextColor3",
		"TextScaled",
		"Size",
		"Position",
		"TextSize",
		"LineHeight",
		"TextXAlignment",
		"Rotation",
	}),
	-- the sign panels' row and column boxes
	Frame = fieldSet({ "Size", "Position", "BackgroundTransparency" }),
	UITextSizeConstraint = fieldSet({ "MaxTextSize" }),
	ProximityPrompt = fieldSet({ "ActionText", "RequiresLineOfSight", "ObjectText", "MaxActivationDistance" }),
	ObjectValue = fieldSet({}, { "Value" }),
	-- Snapshot's audio line reads what Kit.Audio sets on these, and a Wire's ends only by what they are
	AudioPlayer = NONE,
	AudioEmitter = NONE,
	AudioFader = NONE,
	AudioFilter = NONE,
	Wire = fieldSet({}, { "SourceInstance", "TargetInstance" }),
	-- the clones of the script templates, Walls.swing's DoorSwing among them
	Script = fieldSet({ "Enabled", "RunContext" }, nil, { "Source" }),
	-- the modules Traffic clones beside their scripts
	ModuleScript = fieldSet({}, nil, { "Source" }),
})

local SeoulFingerprint = {}

SeoulFingerprint.YIELD_EVERY = YIELD_EVERY
SeoulFingerprint.Reason = Reason
SeoulFingerprint.Side = Side
SeoulFingerprint.Fields = FIELDS

-- ---------------------------------------------------------------- values
local function number(v: number): string
	local s = string.format(NUMBER_FORMAT, v)
	return if s == NEGATIVE_ZERO then ZERO else s
end

local function numbers(list: { number }): string
	local out = table.create(#list)
	for i, v in list do
		out[i] = number(v)
	end
	return table.concat(out, VALUE_JOIN)
end

local function encodeVector3(v: Vector3): string
	return numbers({ v.X, v.Y, v.Z })
end

local function encodeColor(c: Color3): string
	return numbers({ c.R, c.G, c.B })
end

local function encodeEnum(e: EnumItem): string
	return e.Name
end

-- each Roblox type's text, by typeof's name; a value of any other type is a gap
local ENCODE: { [string]: (any) -> string } = table.freeze({
	["nil"] = function(): string
		return NO_LINE
	end,
	string = function(s: string): string
		return s
	end,
	number = number,
	boolean = function(b: boolean): string
		return tostring(b)
	end,
	EnumItem = encodeEnum,
	Vector3 = encodeVector3,
	Vector2 = function(v: Vector2): string
		return numbers({ v.X, v.Y })
	end,
	CFrame = function(c: CFrame): string
		return table.concat({
			encodeVector3(c.Position),
			encodeVector3(c.RightVector),
			encodeVector3(c.UpVector),
			encodeVector3(c.LookVector),
		}, VALUE_JOIN)
	end,
	Color3 = encodeColor,
	UDim2 = function(u: UDim2): string
		return numbers({ u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset })
	end,
	Rect = function(r: Rect): string
		return numbers({ r.Min.X, r.Min.Y, r.Max.X, r.Max.Y })
	end,
	NumberRange = function(r: NumberRange): string
		return numbers({ r.Min, r.Max })
	end,
	NumberSequence = function(s: NumberSequence): string
		local out = {}
		for _, k in s.Keypoints do
			table.insert(out, numbers({ k.Time, k.Value, k.Envelope }))
		end
		return table.concat(out, RECORD_JOIN)
	end,
	ColorSequence = function(s: ColorSequence): string
		local out = {}
		for _, k in s.Keypoints do
			table.insert(out, number(k.Time) .. VALUE_JOIN .. encodeColor(k.Value))
		end
		return table.concat(out, RECORD_JOIN)
	end,
	Font = function(f: Font): string
		return table.concat({ f.Family, encodeEnum(f.Weight), encodeEnum(f.Style) }, VALUE_JOIN)
	end,
})

local function noteGap(walk: Walk, name: string)
	walk.gaps[name] = (walk.gaps[name] or 0) + 1
end

-- value's text, or nil when its type is unknown
local function encode(value: unknown): string?
	local encoder = ENCODE[typeof(value)]
	if encoder == nil then
		return nil
	end
	return encoder(value)
end

local function readField(d: Instance, field: string): unknown
	return ((d :: unknown) :: { [string]: unknown })[field]
end

-- ---------------------------------------------------------------- one instance's own line
local function sortedTags(d: Instance): string
	local tags = d:GetTags()
	table.sort(tags)
	return table.concat(tags, FIELD_JOIN)
end

-- The sorted attributes with their types, and whether one couldn't be encoded. The swap stamp isn't read (header).
local function sortedAttributes(d: Instance, walk: Walk): (string, boolean)
	local out = {}
	local gap = false
	for name, value in d:GetAttributes() do
		if name == SwapStamp.Attr then
			continue
		end
		local text = encode(value)
		if text == nil then
			noteGap(walk, d.ClassName .. GAP_JOIN .. name)
			gap = true
			text = UNREADABLE
		end
		table.insert(out, table.concat({ name, typeof(value), text :: string }, FIELD_JOIN))
	end
	table.sort(out)
	return table.concat(out, RECORD_JOIN), gap
end

-- The class's plain and guarded fields as text, and whether one couldn't be read.
local function fieldValues(d: Instance, set: FieldSet, walk: Walk): (string, boolean)
	local out = {}
	local gap = false
	local function add(field: string, value: unknown)
		local text = encode(value)
		if text == nil then
			noteGap(walk, d.ClassName .. GAP_JOIN .. field)
			gap = true
			text = UNREADABLE
		end
		table.insert(out, text :: string)
	end
	for _, field in set.values do
		add(field, readField(d, field))
	end
	for _, field in set.guarded do
		local ok, value = pcall(readField, d, field)
		if ok then
			add(field, value)
		else
			noteGap(walk, d.ClassName .. GAP_JOIN .. field)
			gap = true
		end
	end
	return table.concat(out, FIELD_JOIN), gap
end

-- target's path from the section, or nil when it's outside.
local function relativePath(target: Instance, section: Instance): string?
	local chain = {}
	local at: Instance? = target
	while at ~= nil and at ~= section do
		table.insert(chain, 1, at.Name)
		at = at.Parent
	end
	if at == nil then
		return nil
	end
	local path = section.Name
	for _, name in chain do
		path = SeoulTree.child(path, name)
	end
	return path
end

-- A reference's text: where it points and what it points at, so twins' references can't be mistaken.
local function refText(target: Instance, walk: Walk): string
	local path = relativePath(target, walk.section)
	if path == nil then
		return OUTSIDE .. target:GetFullName()
	end
	local holder = target.Parent
	local set = FIELDS[target.ClassName]
	local values = if set ~= nil then select(1, fieldValues(target, set, walk)) else NO_LINE
	return table.concat({
		path,
		target.ClassName,
		walk.snapshot.line(target) or NO_LINE,
		values,
		if holder ~= nil then walk.snapshot.line(holder) or NO_LINE else NO_LINE,
	}, FIELD_JOIN)
end

local function fieldRefs(d: Instance, set: FieldSet, walk: Walk): string
	local out = {}
	for _, field in set.refs do
		local target = readField(d, field)
		if target == nil then
			table.insert(out, NO_LINE)
		else
			local instance = target :: Instance
			table.insert(walk.pendingRefs, { from = d, field = field, target = instance })
			table.insert(out, refText(instance, walk))
		end
	end
	return table.concat(out, RECORD_JOIN)
end

-- d's own line, and whether it holds a gap.
local function ownLine(d: Instance, walk: Walk): (string, boolean)
	local class = d.ClassName
	local attributes, attributeGap = sortedAttributes(d, walk)
	local set = FIELDS[class]
	local values, refs = NO_LINE, NO_LINE
	local fieldGap = false
	if set == nil then
		noteGap(walk, class)
	else
		values, fieldGap = fieldValues(d, set, walk)
		refs = fieldRefs(d, set, walk)
	end
	local locked = if d:IsA(Class.BasePart) then (if (d :: BasePart).Locked then LOCKED else UNLOCKED) else NO_LINE
	local line = table.concat({
		class,
		d.Name,
		walk.snapshot.line(d) or NO_LINE,
		locked,
		sortedTags(d),
		attributes,
		values,
		refs,
	}, RECORD_JOIN)
	return line, set == nil or attributeGap or fieldGap
end

-- ---------------------------------------------------------------- take
local function isContainer(d: Instance): boolean
	return d:IsA(Class.Model) or d:IsA(Class.Folder)
end

-- d's node. keep says whether its node stays reachable from the print: a container's child does, and whatever is under a
-- non-container is only a hash in its holder's.
local function visit(d: Instance, parent: Node?, keep: boolean, walk: Walk): Node
	walk.instances += 1
	if walk.instances % YIELD_EVERY == 0 then
		task.wait()
	end
	local line, ownGap = ownLine(d, walk)
	local own = walk.snapshot.sum(line)
	local node: Node = {
		name = d.Name,
		instance = d,
		own = own,
		hash = own,
		parts = if d:IsA(Class.BasePart) then 1 else 0,
		isContainer = isContainer(d),
		holdsContainers = false,
		ownGap = ownGap,
		gap = ownGap,
		union = d.ClassName == Class.Union,
		children = {},
		parent = parent,
	}
	if keep then
		walk.kept[d] = node
	end
	local keepChildren = keep and node.isContainer
	local entries = {}
	for _, c in d:GetChildren() do
		local child = visit(c, if keepChildren then node else nil, keepChildren, walk)
		table.insert(entries, c.Name .. FIELD_JOIN .. tostring(child.hash))
		node.parts += child.parts
		node.gap = node.gap or child.gap
		node.union = node.union or child.union
		node.holdsContainers = node.holdsContainers or child.isContainer
		if keepChildren then
			table.insert(node.children, child)
		end
	end
	if #entries > 0 then
		table.sort(entries)
		node.hash = walk.snapshot.sum(line .. RECORD_JOIN .. table.concat(entries, RECORD_JOIN))
	end
	return node
end

-- the nearest kept node at or above d; the section's root is always kept
local function keptAt(d: Instance, walk: Walk): Node?
	local at: Instance? = d
	while at ~= nil do
		local node = walk.kept[at]
		if node ~= nil then
			return node
		end
		at = at.Parent
	end
	return nil
end

local function resolveRefs(walk: Walk): { Ref }
	local out: { Ref } = {}
	for _, r in walk.pendingRefs do
		local from = keptAt(r.from, walk)
		assert(from ~= nil, "SeoulFingerprint: a reference's holder is outside its own section")
		local toPath = relativePath(r.target, walk.section)
		local fromPath = relativePath(r.from, walk.section)
		table.insert(out, {
			from = from,
			fromPath = fromPath or r.from:GetFullName(),
			field = r.field,
			to = if toPath ~= nil then keptAt(r.target, walk) else nil,
			toPath = toPath or r.target:GetFullName(),
			holder = r.from,
			target = r.target,
		})
	end
	return out
end

function SeoulFingerprint.take(section: Instance, deps: Deps): Print
	assert(type(deps.cap) == "number", "SeoulFingerprint: deps.cap must be SeoulPlan.Root.chunk")
	local walk: Walk = {
		section = section,
		snapshot = deps.Snapshot,
		kept = {},
		pendingRefs = {},
		instances = 0,
		gaps = {},
	}
	local root = visit(section, nil, true, walk)
	return {
		root = root,
		cap = deps.cap,
		instances = walk.instances,
		parts = root.parts,
		refs = resolveRefs(walk),
		gaps = walk.gaps,
	}
end

-- ---------------------------------------------------------------- compare
local function isLoose(node: Node): boolean
	return not node.isContainer
end

local function byHash(a: Node, b: Node): boolean
	return a.hash < b.hash
end

local function noteChanged(p: Partition, a: Node, b: Node, path: string, parent: string?, reason: string)
	local holder = a.parent
	table.insert(p.changed, {
		path = path,
		reason = reason,
		partsLive = a.parts,
		partsKit = b.parts,
		loose = isLoose(a) or isLoose(b),
		parent = parent,
		live = a.instance,
		kit = b.instance,
		parentLive = if holder ~= nil then holder.instance else nil,
	})
end

local function notePartners(p: Partition, a: Node, b: Node)
	p.partners[a.instance] = b.instance
	p.partners[b.instance] = a.instance
end

local function addUnit(p: Partition, a: Node, b: Node)
	p.units[a] = true
	p.units[b] = true
	p.unitRoots[a.instance] = true
	p.unitRoots[b.instance] = true
	notePartners(p, a, b)
	p.totalLive += 1
	p.totalKit += 1
end

local function oneSided(node: Node, path: string, parent: string, parentLive: Instance, side: string): OneSided
	return {
		path = path,
		parts = node.parts,
		loose = isLoose(node),
		parent = parent,
		gap = node.gap,
		live = if side == Side.Live then node.instance else nil,
		kit = if side == Side.Kit then node.instance else nil,
		parentLive = parentLive,
	}
end

local function shouldDescend(a: Node, b: Node, cap: number): boolean
	return a.isContainer
		and b.isContainer
		and a.holdsContainers
		and b.holdsContainers
		and (a.parts > cap or b.parts > cap)
end

local function byName(children: { Node }): { [string]: { Node } }
	local out: { [string]: { Node } } = {}
	for _, c in children do
		local list = out[c.name]
		if list == nil then
			out[c.name] = { c }
		else
			table.insert(list, c)
		end
	end
	return out
end

local function sortedNames(x: { [string]: { Node } }, y: { [string]: { Node } }): { string }
	local names = {}
	for name in x do
		table.insert(names, name)
	end
	for name in y do
		if x[name] == nil then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

-- Twins' pairs: equal hashes first, then what's left in hash order; and each side's surplus.
local function pairTwins(x: { Node }, y: { Node }): ({ { Node } }, { Node }, { Node })
	table.sort(x, byHash)
	table.sort(y, byHash)
	local pairs_: { { Node } } = {}
	local restX, restY = {}, {}
	local i, j = 1, 1
	while i <= #x and j <= #y do
		if x[i].hash == y[j].hash then
			table.insert(pairs_, { x[i], y[j] })
			i += 1
			j += 1
		elseif x[i].hash < y[j].hash then
			table.insert(restX, x[i])
			i += 1
		else
			table.insert(restY, y[j])
			j += 1
		end
	end
	table.move(x, i, #x, #restX + 1, restX)
	table.move(y, j, #y, #restY + 1, restY)
	for k = 1, math.min(#restX, #restY) do
		table.insert(pairs_, { restX[k], restY[k] })
	end
	local surplusX = table.move(restX, #restY + 1, #restX, 1, {})
	local surplusY = table.move(restY, #restX + 1, #restY, 1, {})
	return pairs_, surplusX, surplusY
end

local function partition(a: Node, b: Node, path: string, parent: string?, p: Partition)
	if not shouldDescend(a, b, p.cap) then
		addUnit(p, a, b)
		if a.gap or b.gap then
			noteChanged(p, a, b, path, parent, Reason.Unknown)
		elseif a.hash ~= b.hash then
			noteChanged(p, a, b, path, parent, Reason.Content)
		elseif a.union or b.union then
			noteChanged(p, a, b, path, parent, Reason.Union)
		end
		return
	end
	if a.ownGap or b.ownGap or a.own ~= b.own then
		addUnit(p, a, b)
		noteChanged(p, a, b, path, parent, if a.ownGap or b.ownGap then Reason.Unknown else Reason.OwnLine)
		return
	end
	notePartners(p, a, b)
	local left, right = byName(a.children), byName(b.children)
	for _, name in sortedNames(left, right) do
		local childPath = SeoulTree.child(path, name)
		local matched, onlyA, onlyB = pairTwins(left[name] or {}, right[name] or {})
		for _, m in matched do
			partition(m[1], m[2], childPath, path, p)
		end
		for _, n in onlyA do
			p.units[n] = true
			p.unitRoots[n.instance] = true
			p.totalLive += 1
			table.insert(p.onlyLive, oneSided(n, childPath, path, a.instance, Side.Live))
		end
		for _, n in onlyB do
			p.units[n] = true
			p.unitRoots[n.instance] = true
			p.totalKit += 1
			table.insert(p.onlyKit, oneSided(n, childPath, path, a.instance, Side.Kit))
		end
	end
end

-- The unit holding node, or nil at a descended container (above every unit).
local function unitOf(node: Node, units: { [Node]: boolean }): Node?
	local at: Node? = node
	while at ~= nil do
		if units[at] == true then
			return at
		end
		at = at.parent
	end
	return nil
end

local function crossReferences(print_: Print, side: string, units: { [Node]: boolean }, out: { CrossReference })
	for _, ref in print_.refs do
		local fromUnit = unitOf(ref.from, units)
		local to = ref.to
		local toUnit = if to ~= nil then unitOf(to, units) else nil
		if fromUnit == nil or toUnit == nil or fromUnit ~= toUnit then
			table.insert(out, {
				side = side,
				from = ref.fromPath,
				field = ref.field,
				to = ref.toPath,
				holder = ref.holder,
				target = ref.target,
			})
		end
	end
end

local function gapNames(x: { [string]: number }, y: { [string]: number }): { string }
	local names = {}
	for name in x do
		table.insert(names, name)
	end
	for name in y do
		if x[name] == nil then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

local function pathBefore(x: { path: string }, y: { path: string }): boolean
	return x.path < y.path
end

function SeoulFingerprint.compare(live: Print, kit: Print): Comparison
	assert(live.cap == kit.cap, `SeoulFingerprint.compare: the prints' caps differ, {live.cap} and {kit.cap}`)
	local p: Partition = {
		cap = live.cap,
		changed = {},
		onlyLive = {},
		onlyKit = {},
		units = {},
		partners = {},
		unitRoots = {},
		totalLive = 0,
		totalKit = 0,
	}
	partition(live.root, kit.root, live.root.name, nil, p)
	table.sort(p.changed, pathBefore)
	table.sort(p.onlyLive, pathBefore)
	table.sort(p.onlyKit, pathBefore)
	local refs: { CrossReference } = {}
	crossReferences(live, Side.Live, p.units, refs)
	crossReferences(kit, Side.Kit, p.units, refs)
	local unionOnly = true
	for _, row in p.changed do
		unionOnly = unionOnly and row.reason == Reason.Union
	end
	return {
		changed = p.changed,
		onlyLive = p.onlyLive,
		onlyKit = p.onlyKit,
		unknownClasses = gapNames(live.gaps, kit.gaps),
		total = { live = p.totalLive, kit = p.totalKit },
		crossReferences = refs,
		partners = p.partners,
		unitRoots = p.unitRoots,
		equal = unionOnly and #p.onlyLive == 0 and #p.onlyKit == 0,
	}
end

return table.freeze(SeoulFingerprint)
