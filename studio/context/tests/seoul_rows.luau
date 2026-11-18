--!strict
-- Offline test of the Seoul 2100 part rows' builder (brief 42): SeoulRows and SeoulRowsRead on seoul_mock with the real
-- Kit, building a hand-made encoded table set (docs/detail-notes/seoul/rows.md "Encoding": all-number rows, a Strings
-- list) with a row of every key. It checks the instance classes and sizes; the yawed, pitched, rolled and upright
-- parts' CFrames against an independent mirror of seoul_rows.py's composition (roll about X, then pitch about Z, then
-- yaw about Y); the wedge's class; Meta's attributes, tags and attributes of every AttrKind on parts and models (a
-- CFrame attribute's position and axes by the same composition, a Color3's components on fromRGB's scale); the model
-- pivot; the structural lock only on "s"; P:, F:, K: and toned finishes; lights (a kit: light's Shadows its Kit kind's
-- whatever its row says, a plain light's the row's), attachments, beams, the gate (through a stand-in Walls), the haze,
-- both sign styles, the interior and the tablet place and seat; the parenting; the yields
-- (one per Root.chunk writes, counted across models, against a small chunk); that Parts rows with a non-positive size
-- still build, that size at SeoulRowsRead.PartSize.Least, with one warning naming SeoulRows, the count and the first
-- row; that a nonatomic model streams Nonatomic; that a 17-cell Models row's world pivot decodes by the same
-- composition into the read record and the built model's WorldPivot, while 10 and 11-cell rows set none; and that bad
-- rows (an index, a shape, a finish, a tone, a Strings index, a boolean, a face, a beam's attachment or transparency, a
-- gate's width of 0, a gate with no Walls, an unknown attribute kind, an attribute row shorter or longer than its
-- kind's width, a Color3 cell past Rgb.Most or not whole, a Models row wider than 11 cells but not 17, a TabletPlaces
-- row with part of its offset) error naming SeoulRows and the row, building nothing; that a tablet place without an
-- offset stands at its part's CFrame and one with TabletPlaceTail's offset at it, in the part's plan axes, both parented
-- to the part, the posed one tagged with its Place, Key, title and four seats.
-- Rings and marks: a ring row with its RingBores row builds one Locked UnionOperation (Rows.Ring.Union) at the
-- outer cylinder's size and CFrame, cut by one coaxial bore its diameter across and CSG_OVERRUN past each end, its
-- CollisionFidelity Box when decor; AttachTags, AttachAttrs, LightTags and LightAttrs land on their Attachment and
-- Light; a ring without a bore, a bore on another shape, a second bore, a bore not under the outer diameter, a ring
-- flagged a Seat and a mark naming no row each error naming SeoulRows, building nothing.
-- Scripts rows: a SkyGlow row clones the allowlist's scripts into its model in order (the Script enabled, the templates
-- left as they are) and puts Kit.SkyArt's values on it as attributes; SeoulRowsRead.kitAttrs gives exactly the
-- attribute set SkyCeilingGlow reads; a set without Scripts rows never reads the source folder and builds as before; an unknown
-- key, a model past Models or a missing source script errors naming SeoulRows, building nothing.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_rows.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc,
	"pass Kit, SeoulParts, SeoulRowsRead and SeoulRows (see the header)"
)
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SeoulRowsRead =
	Mock.load(readSrc, "SeoulRowsRead", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan })
local SeoulRows = Mock.load(rowsSrc, "SeoulRows", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulPlan = SeoulPlan,
})
local kit = Mock.seoulKit(kitSrc)
local Kit = kit.Kit
local R = SeoulNames.Rows
local K, C, A, B = R.Key, R.Columns, R.AttrKind, R.Bool
local Z = SeoulPlan.Root.z
local EPS = 1e-6

-- a Kit table with finishes, as a section's Kit block (Kit.SeoulTowers) will have
local PROBE_TABLE, PROBE_ENTRY = "SeoulRowsProbe", "Probe"
Kit[PROBE_TABLE] = { [R.FinishTable] = { [PROBE_ENTRY] = Kit.Palette.Brass } }

-- Walls' stand-in: records its calls
local wallCalls = 0
local parked: { target: unknown, yaw: number }? = nil
local swung: { target: unknown, z: number, carrierParent: unknown, sound: string }? = nil
kit.Walls = {
	park = function(target, _hx: number, _hy: number, yaw: number)
		wallCalls += 1
		parked = { target = target, yaw = yaw }
	end,
	swing = function(
		target,
		_hx: number,
		_hy: number,
		z: number,
		_w: number,
		_yaw: number,
		_centre,
		carrier,
		sound: string
	)
		wallCalls += 1
		swung = { target = target, z = z, carrierParent = carrier.Parent, sound = sound }
	end,
}

-- ---------------------------------------------------------------- the encoded table set
local strings: { string } = {}
local function s(text: string): number
	for i, v in strings do
		if v == text then
			return i
		end
	end
	table.insert(strings, text)
	return #strings
end

-- a row of key from its fields by name (SeoulNames.Rows.Columns); a field left out is 0
local function row(key: string, fields: { [string]: number }): { number }
	local cols = C[key]
	local width = 0
	for _, pos in cols do
		width = math.max(width, pos)
	end
	local out = table.create(width, 0)
	for name, v in fields do
		assert(cols[name] ~= nil, `seoul_rows test: {key} has no column {name}`)
		out[cols[name]] = v
	end
	return out
end

-- an attribute row of key (ModelAttrs or PartAttrs) from its fields by name, its value cells from the value column on
local function attr(key: string, fields: { [string]: number }, cells: { number }): { number }
	local out = row(key, fields)
	local at = C[key].value
	for i, v in cells do
		out[at + i - 1] = v
	end
	return out
end

local function part(shape: string, fields: { [string]: number }, finish: string, flags: string): { number }
	fields.shape, fields.finish = s(shape), s(finish)
	fields.flags = if flags == "" then R.NoString else s(flags)
	return row(K.Parts, fields)
end

local P, ST, F = R.Shape, R.Stream, R.Finish
local STONE = F.Palette .. "Stone"
local LED = F.Palette .. "LedWhite"
-- a Kit.Light kind with shadows (Kit.light's default) and one whose entry turns them off: a kit row's light takes its
-- kind's Shadows whatever the row says
local KIT_SHADOWED, KIT_UNSHADOWED = "Soffit", "GardenStep"
local function kitShadows(kind: string): boolean
	return Kit.Light[kind].Shadows ~= false
end
assert(kitShadows(KIT_SHADOWED) and not kitShadows(KIT_UNSHADOWED), "seoul_rows test: the two kinds' Kit Shadows")
local CERAMIC = F.Palette .. "Ceramic"
local TONE = 5
-- the CFrame and Color3 attributes' names and values: a pivot {x, y, z, yaw, pitch, roll} and {r, g, b}
local SPOT, GLOW = "Spot", "Glow"
local SPOT_AT: { number } = { 3, 4, 5, 30, 20, 10 }
local GLOW_RGB: { number } = { 255, 128, 0 }
-- a table set: row lists, Strings and a section-level key
type Set = { [string]: { { number } } | { string } | number }
local function base(): Set
	local t: Set = {}
	t[K.Models] = {
		row(K.Models, {
			name = s("Deck"),
			stream = s(ST.Persistent),
			pivotAttr = s("Origin"),
			px = 10,
			py = 20,
			pz = 3,
			pyaw = 90,
		}),
		row(K.Models, { name = s("Gate"), parent = 1, stream = s(ST.Atomic) }),
	}
	t[K.ModelAttrs] = {
		row(K.ModelAttrs, { model = 1, name = s("Level"), kind = A.Number, value = 2 }),
		row(K.ModelAttrs, { model = 1, name = s("Open"), kind = A.Boolean, value = B.True }),
		row(K.ModelAttrs, { model = 1, name = s("Kind"), kind = A.String, value = s("deck") }),
		attr(K.ModelAttrs, { model = 1, name = s(SPOT), kind = A.CFrame }, SPOT_AT),
		attr(K.ModelAttrs, { model = 1, name = s(GLOW), kind = A.Color3 }, GLOW_RGB),
	}
	t[K.ModelTags] = { row(K.ModelTags, { model = 1, tag = s("SeoulDeck") }) }
	t[K.Meta] = {
		row(K.Meta, {
			sourceId = s("house.deck.slab.001"),
			group = s("deck"),
			component = s("slab"),
			placement = s("deck"),
		}),
	}
	t[K.Parts] = {
		part(P.Box, { cx = 10, cy = 20, cz = 3, sx = 4, sy = 2, sz = 1, yaw = 90, meta = 1, model = 1 }, STONE, "s"),
		part(
			P.Box,
			{ cz = 10, sx = 4, sy = 2, sz = 1, yaw = 45, pitch = 30, roll = 20, model = 1 },
			`K:{PROBE_TABLE}.{PROBE_ENTRY}`,
			""
		),
		part(P.Wedge, { sx = 2, sy = 2, sz = 2, model = 1 }, F.Context .. "Glass", "dn"),
		part(P.Cyl, { sx = 6, sy = 2, sz = 3, model = 1 }, `{STONE}{R.ToneSeparator}{TONE}`, R.Flag.Seat),
		part(P.Ball, { sx = 2, sy = 1, sz = 1 }, STONE, ""),
		part(P.Box, { sx = 4, sy = 0.2, sz = 8, model = 2 }, STONE, ""),
		part(P.Box, { sx = 4, sy = 0.2, sz = 1, model = 1 }, STONE, ""),
		part(P.Box, { sx = 10, sy = 10, sz = 4, model = 1 }, STONE, ""),
		part(P.Box, { sx = 1, sy = 1, sz = 1, model = 1 }, STONE, ""),
		part(P.Box, { cx = 5, cy = 5, sx = 2, sy = 1, sz = 1, yaw = 90, pitch = 90 }, STONE, ""),
		part(P.Box, { sx = 4, sy = 0.2, sz = 1, model = 1 }, STONE, ""),
	}
	t[K.PartNames] = { row(K.PartNames, { part = 1, name = s("Slab") }) }
	t[K.PartTags] = { row(K.PartTags, { part = 1, tag = s("SeoulSlab") }) }
	t[K.PartAttrs] = {
		row(K.PartAttrs, { part = 1, name = s("Load"), kind = A.Number, value = 5 }),
		row(K.PartAttrs, { part = 1, name = s("Label"), kind = A.String, value = s("deck") }),
		row(K.PartAttrs, { part = 1, name = s("Lit"), kind = A.Boolean, value = B.False }),
		attr(K.PartAttrs, { part = 1, name = s(SPOT), kind = A.CFrame }, SPOT_AT),
		attr(K.PartAttrs, { part = 1, name = s(GLOW), kind = A.Color3 }, GLOW_RGB),
	}
	t[K.Lights] = {
		row(K.Lights, {
			part = 2,
			class = s(R.Light.Spot),
			face = s("Bottom"),
			range = 12,
			angle = 60,
			brightness = 2,
			colour = s(LED),
			enabled = B.True,
		}),
		row(K.Lights, { part = 5, class = s(R.Light.Kit .. KIT_SHADOWED), shadows = B.False, enabled = B.False }),
		row(K.Lights, {
			part = 5,
			class = s(R.Light.Point),
			range = 8,
			brightness = 1,
			colour = s(LED),
			shadows = B.True,
			enabled = B.True,
		}),
		row(K.Lights, { part = 2, class = s(R.Light.Kit .. "GardenBollard"), shadows = B.False, enabled = B.True }),
		row(K.Lights, { part = 2, class = s(R.Light.Kit .. KIT_UNSHADOWED), shadows = B.True, enabled = B.True }),
	}
	t[K.Attachments] = {
		row(K.Attachments, { part = 2, name = s("A0"), ox = 1, oy = 2, oz = 3 }),
		row(K.Attachments, { part = 5, name = s("A1") }),
	}
	t[K.Beams] = {
		row(K.Beams, {
			part0 = 2,
			att0 = 1,
			part1 = 5,
			att1 = 2,
			width0 = 0.2,
			width1 = 0.4,
			emission = 1,
			segments = 8,
			faceCamera = B.True,
			enabled = B.False,
			colour = s(LED),
			transparency = Kit.Detail.BEAM_T,
		}),
	}
	t[K.Gates] = {
		row(K.Gates, { model = 2, width = 4, cx = 2, openYaw = 90, carrier = 6, sound = s("Flush") }),
	}
	t[K.Emitters] = { row(K.Emitters, { part = 5, kind = s(R.Emitter.Haze), enabled = B.False }) }
	t[K.Signs] = {
		row(K.Signs, {
			part = 7,
			face = s("Front"),
			text = s("EXIT"),
			font = s("LabelFont"),
			colour = s(CERAMIC),
			style = s(R.Sign.Exit),
		}),
		row(K.Signs, {
			part = 11,
			face = s("Front"),
			text = s("BAR"),
			font = s("Gotham"),
			colour = s(CERAMIC),
			style = s(R.Sign.Plate),
		}),
	}
	t[K.Interiors] = { row(K.Interiors, { part = 8, entry = s("LiftHall") }) }
	t[K.TabletPlaces] = {
		row(K.TabletPlaces, { part = 9, place = s("bar"), key = s("seoul.bar.1"), name = s("BAR"), tablet = B.True }),
	}
	t[K.TabletSeats] = { row(K.TabletSeats, { list = 1, seat = 4, name = s("1") }) }
	t[K.Strings] = strings
	t.Lowest = 0 -- a section-level key, left alone
	return t
end

-- ---------------------------------------------------------------- building
local section = Mock.new("Model")
Mock.waits = 0
local counts = SeoulRows.build(section, base(), SeoulPlan, kit)
check(
	counts.parts == 11 and counts.lights == 5 and counts.models == 2,
	`counts {counts.parts}, {counts.lights}, {counts.models}`
)
check(Mock.waits == 1, `under Root.chunk writes it yields once, at the end ({Mock.waits} waits)`)

local deck = section:FindFirstChild("Deck")
local gate = deck ~= nil and deck:FindFirstChild("Gate") or nil
check(deck ~= nil and deck.Parent == section, "a top model goes into the section")
check(gate ~= nil and gate.Parent == deck, "a nested model goes into its parent model")
local parts = {}
for _, d in section:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(parts, d)
	end
end
check(#parts == 11, `every part built ({#parts})`)
-- the parts by their row: find each by an identifying property
local slab = deck:FindFirstChild("Slab")
check(slab ~= nil and slab.ClassName == "Part", "a part named by PartNames, a Part")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < EPS
end
local function vnear(v, x: number, y: number, z: number): boolean
	return near(v.X, x) and near(v.Y, y) and near(v.Z, z)
end

-- rows.md's composition as seoul_rows.py writes it: roll about X, then pitch about Z, then yaw about Y
local function rot(v: { number }, yaw: number, pitch: number, roll: number): { number }
	local function rx(p: { number }, d: number)
		local c, sn = math.cos(math.rad(d)), math.sin(math.rad(d))
		return { p[1], p[2] * c - p[3] * sn, p[2] * sn + p[3] * c }
	end
	local function ry(p: { number }, d: number)
		local c, sn = math.cos(math.rad(d)), math.sin(math.rad(d))
		return { p[1] * c + p[3] * sn, p[2], -p[1] * sn + p[3] * c }
	end
	local function rz(p: { number }, d: number)
		local c, sn = math.cos(math.rad(d)), math.sin(math.rad(d))
		return { p[1] * c - p[2] * sn, p[1] * sn + p[2] * c, p[3] }
	end
	return ry(rz(rx(v, roll), pitch), yaw)
end
local function axesMatch(cf, yaw: number, pitch: number, roll: number): boolean
	local x, y, z =
		rot({ 1, 0, 0 }, yaw, pitch, roll), rot({ 0, 1, 0 }, yaw, pitch, roll), rot({ 0, 0, 1 }, yaw, pitch, roll)
	return vnear(cf.RightVector, x[1], x[2], x[3])
		and vnear(cf.UpVector, y[1], y[2], y[3])
		and vnear(cf.LookVector, -z[1], -z[2], -z[3])
end

-- sizes and transforms
check(vnear(slab.Size, 4, 1, 2), "Size is (sx, sz, sy)")
check(vnear(slab.CFrame.Position, 10, Z + 3, -20), "the centre is Kit.world(cx, cy, Root.z + cz)")
check(vnear(slab.CFrame.RightVector, 0, 0, -1), "yaw 90 sends local +X to plan +y (world -Z)")
local byClass: { [string]: typeof(parts) } = {}
for _, p in parts do
	byClass[p.ClassName] = byClass[p.ClassName] or {}
	table.insert(byClass[p.ClassName], p)
end
local tilted, upright
for _, p in parts do
	if near(p.CFrame.Position.Y, Z + 10) then
		tilted = p
	elseif near(p.CFrame.Position.X, 5) and near(p.CFrame.Position.Z, -5) then
		upright = p
	end
end
check(
	tilted ~= nil and axesMatch(tilted.CFrame, 45, 30, 20),
	"a yawed, pitched and rolled part's axes match the composition"
)
check(
	upright ~= nil and vnear(upright.CFrame.RightVector, 0, 1, 0),
	"yaw 90 then pitch 90 stands the box up (sx vertical)"
)
check(upright ~= nil and axesMatch(upright.CFrame, 90, 90, 0), "the upright part's axes match the composition")

-- classes and shapes
local wedge = byClass.WedgePart and byClass.WedgePart[1]
check(wedge ~= nil and #byClass.WedgePart == 1, "a wedge is a WedgePart")
local seat = byClass.Seat and byClass.Seat[1]
check(seat ~= nil and tostring(seat.Shape) == "Enum.PartType.Cylinder", "an S cyl is a Seat, Shape Cylinder")
check(seat ~= nil and vnear(seat.Size, 6, 2, 2), "a cyl's size is (sx, d, d), d = min(sy, sz)")
local ball
for _, p in parts do
	if tostring(p.Shape) == "Enum.PartType.Ball" then
		ball = p
	end
end
check(
	ball ~= nil and vnear(ball.Size, 2, 2, 2) and ball.Parent == section,
	"a ball is sx across, in the section (model 0)"
)

-- flags and finishes
check(wedge ~= nil and wedge.CanCollide == false and wedge.CanTouch == false, "d: no collide, no touch")
check(wedge ~= nil and wedge.CastShadow == false, "n: no shadow")
check(slab.Locked == true and slab:GetAttribute(Kit.STRUCTURAL) == true, "s: structural and locked")
local lockedOthers = 0
for _, p in parts do
	if p ~= slab and p.Locked == true then
		lockedOthers += 1
	end
end
check(lockedOthers == 0, "nothing but s is locked")
check(
	tilted ~= nil and tilted.Color == Kit.Palette.Brass[2],
	"a K:<table>.<entry> finish resolves to Kit[table].Finish[entry]"
)
check(slab.Color == Kit.Palette.Stone[2] and slab.Material == Kit.Palette.Stone[1], "a P: finish is Kit.Palette's")
local toned = Kit.tone(Kit.Palette.Stone[2], TONE)
check(seat ~= nil and near(seat.Color.R, toned.R) and seat.Material == Kit.Palette.Stone[1], "an @step finish is toned")
check(wedge ~= nil and wedge.Material ~= nil, "an F: finish is Context.Finish's")

-- attributes and tags
local AT = SeoulNames.Attr
check(
	slab:GetAttribute(AT.SourceObjectId) == "house.deck.slab.001" and slab:GetAttribute(AT.PlacementGroup) == "deck",
	"Meta's attributes"
)
check(slab:HasTag("SeoulSlab"), "PartTags")
check(
	slab:GetAttribute("Load") == 5 and slab:GetAttribute("Label") == "deck" and slab:GetAttribute("Lit") == false,
	"PartAttrs by kind"
)
-- a CFrame attribute: the pivot's composition at Root.z; a Color3: {r, g, b} on fromRGB's scale
local function spotMatches(cf): boolean
	local p = SPOT_AT
	return cf ~= nil and vnear(cf.Position, p[1], Z + p[3], -p[2]) and axesMatch(cf, p[4], p[5], p[6])
end
local function glowMatches(c): boolean
	local g, most = GLOW_RGB, R.Rgb.Most
	return c ~= nil and near(c.R, g[1] / most) and near(c.G, g[2] / most) and near(c.B, g[3] / most)
end
check(spotMatches(slab:GetAttribute(SPOT)), "a part's CFrame attribute composes as a pivot, at Root.z")
check(glowMatches(slab:GetAttribute(GLOW)), "a part's Color3 attribute is Color3.fromRGB(r, g, b)")
check(spotMatches(deck:GetAttribute(SPOT)), "a model's CFrame attribute composes as a pivot, at Root.z")
check(glowMatches(deck:GetAttribute(GLOW)), "a model's Color3 attribute is Color3.fromRGB(r, g, b)")
check(deck:HasTag("SeoulDeck"), "ModelTags")
check(
	deck:GetAttribute("Level") == 2 and deck:GetAttribute("Open") == true and deck:GetAttribute("Kind") == "deck",
	"ModelAttrs by kind"
)
check(tostring(deck.ModelStreamingMode) == "Enum.ModelStreamingMode.Persistent", "a persistent model's streaming")
local pivot = deck:GetAttribute("Origin")
check(
	pivot ~= nil and vnear(pivot.Position, 10, Z + 3, -20) and vnear(pivot.RightVector, 0, 0, -1),
	"the pivot attribute's CFrame"
)

-- lights, attachments, beams
local spot = tilted ~= nil and tilted:FindFirstChild("SpotLight") or nil
check(
	spot ~= nil and spot.Range == 12 and spot.Angle == 60 and tostring(spot.Face) == "Enum.NormalId.Bottom",
	"a spot light"
)
check(spot ~= nil and spot.Shadows == false, "a plain light's Shadows are the row's (off)")
local shadowed = ball ~= nil and ball:FindFirstChild(KIT_SHADOWED) or nil
check(
	shadowed ~= nil and shadowed.Enabled == false and shadowed.Shadows == kitShadows(KIT_SHADOWED),
	"a kit: light through Kit.light, Enabled as the row, Shadows its kind's (on) though the row's are off"
)
local unshadowed = tilted ~= nil and tilted:FindFirstChild(KIT_UNSHADOWED) or nil
check(
	unshadowed ~= nil and unshadowed.Shadows == kitShadows(KIT_UNSHADOWED),
	"a kit: light's Shadows are its kind's (off) though the row's are on"
)
local DAY_NIGHT = Kit.Atmosphere.DayNight.tag
check(
	tilted ~= nil and tilted:FindFirstChild("GardenBollard") ~= nil and tilted:HasTag(DAY_NIGHT),
	"a kit: light of a DayNight kind tags its part for the sky's DayNight"
)
check(ball ~= nil and not ball:HasTag(DAY_NIGHT), "a kit: light of any other kind leaves its part untagged")
local point = ball ~= nil and ball:FindFirstChild("PointLight") or nil
check(point ~= nil and point.Range == 8 and point.Color == Kit.Palette.LedWhite[2], "a point light")
check(point ~= nil and point.Shadows == true, "a plain light's Shadows are the row's (on)")
local a0 = tilted ~= nil and tilted:FindFirstChild("A0") or nil
check(a0 ~= nil and vnear(a0.Position, 1, 3, -2), "an attachment's offset (ox, oy, oz) is Position (ox, oz, -oy)")
local beam = tilted ~= nil and tilted:FindFirstChild("Beam") or nil
check(beam ~= nil and beam.Attachment0 == a0 and beam.LightInfluence == 0 and beam.Segments == 8, "a beam on part0")
check(beam ~= nil and beam.Transparency.Keypoints[1].Value == Kit.Detail.BEAM_T, "a beam's transparency is the row's")

-- gate, haze, signs, interior, tablet
check(
	wallCalls == 2 and parked ~= nil and parked.target == gate and parked.yaw == 90,
	"a gate parks its leaf model open"
)
check(
	swung ~= nil and swung.target == gate and swung.z == Z and swung.carrierParent == gate and swung.sound == "Flush",
	"then swings it at Root.z + hz on its carrier"
)
local haze = ball ~= nil and ball:FindFirstChild(R.HazeEmitter) or nil
check(
	haze ~= nil and haze.Enabled == false and near(haze.Rate, Kit.Detail.HAZE_WASH_DENSITY * 4),
	"a haze emitter, rate by plan area"
)
local exitGui, plateGui
for _, p in parts do
	local g = p:FindFirstChild("SurfaceGui")
	if g ~= nil then
		local label = g:FindFirstChild("TextLabel")
		if label.Text == "EXIT" then
			exitGui = g
		elseif label.Text == "BAR" then
			plateGui = g
		end
	end
end
check(exitGui ~= nil and exitGui.LightInfluence == 0, "an exit sign is self-lit")
check(
	exitGui ~= nil and exitGui:FindFirstChild("TextLabel").FontFace.Family == Kit.Display.LabelFont,
	"a Kit.Display font family"
)
check(plateGui ~= nil and plateGui.LightInfluence == Kit.Detail.WORDMARK_LIGHT, "a plate sign is lit as the wordmark")
check(plateGui ~= nil and tostring(plateGui:FindFirstChild("TextLabel").Font) == "Enum.Font.Gotham", "an Enum.Font")
local I = Kit.Atmosphere.Interiors
local zone
for _, p in parts do
	if p:GetAttribute(I.Attribute) ~= nil then
		zone = p
	end
end
check(zone ~= nil and zone:GetAttribute(I.Attribute) == "LiftHall" and zone:HasTag(I.Tag), "an interior zone")
check(
	zone ~= nil and zone.Transparency == Kit.Palette.Invisible.Transparency and zone.CanCollide == false,
	"decor and invisible"
)
local TP = Kit.Food.Table
local place
for _, p in parts do
	if p:FindFirstChild(TP.TabletPlaceName) ~= nil then
		place = p:FindFirstChild(TP.TabletPlaceName)
	end
end
check(place ~= nil and place:GetAttribute(TP.TabletPlaceAttribute) == "bar", "a tablet place")
local list = place ~= nil and place:FindFirstChild(Kit.Grills.SeatList) or nil
local ref = list ~= nil and list:FindFirstChild("1") or nil
check(ref ~= nil and ref.Value == seat, "a tablet seat names its Seat")
-- the section holds Deck and the two model-0 parts, nothing from its section-level key (Lowest)
check(#section:GetChildren() == 3, `the section holds its model and model-0 parts only ({#section:GetChildren()})`)

-- the yields under a small chunk: one per `cap` writes, counted across models and passes, then the parts under each
-- top model as it goes into the section, then one at the end for any left
local CAP = 5
do
	local t = base()
	local writes = 0
	for _, key in { K.Models, K.Parts, K.Lights, K.Attachments, K.Beams, K.Emitters, K.Signs, K.Interiors } do
		writes += #(t[key] :: { { number } })
	end
	for _, key in { K.TabletPlaces, K.TabletSeats, K.Gates } do
		writes += #(t[key] :: { { number } })
	end
	local under = 0
	for _, r in t[K.Parts] :: { { number } } do
		if r[C.Parts.model] ~= 0 then
			under += 1
		end
	end
	local n, want = 0, 0
	for _ = 1, writes do
		n += 1
		if n >= CAP then
			n, want = 0, want + 1
		end
	end
	n += under
	if n >= CAP then
		n, want = 0, want + 1
	end
	if n > 0 then
		want += 1
	end
	local small = table.clone(SeoulPlan)
	small.Root = table.clone(SeoulPlan.Root)
	small.Root.chunk = CAP
	Mock.waits = 0
	SeoulRows.build(Mock.new("Model"), t, small, kit)
	check(Mock.waits == want, `one yield per {CAP} writes across models: {Mock.waits} waits, want {want}`)
end

-- a non-positive part size: the row builds at the engine's least size, and the read warns once
do
	local t = base()
	local rows = t[K.Parts] :: { { number } }
	rows[1][C.Parts.sz] = 0
	rows[3][C.Parts.sx] = -1
	local target = Mock.new("Model")
	Mock.clearWarnings()
	local built = SeoulRows.build(target, t, SeoulPlan, kit)
	local least = SeoulRowsRead.PartSize.Least
	local flatDeck = target:FindFirstChild("Deck")
	local flat = if flatDeck ~= nil then flatDeck:FindFirstChild("Slab") else nil
	check(
		built.parts == 11 and flat ~= nil and vnear(flat.Size, 4, least, 2),
		"a Parts row with a size of 0 builds, that size the engine's least, its name kept"
	)
	local said = Mock.warnings[1]
	check(
		#Mock.warnings == 1
			and string.find(said, "SeoulRows", 1, true) ~= nil
			and string.find(said, "2 Parts rows", 1, true) ~= nil
			and string.find(said, "row 1)", 1, true) ~= nil,
		`non-positive sizes warn once, with the count and the first row: {tostring(said)}`
	)
end

-- a nonatomic model; catches a stream table without Nonatomic, which the read rejects ("isn't one of the row's
-- choices") or the build leaves unmapped
do
	local t = base()
	local models = t[K.Models] :: { { number } }
	models[2][C.Models.stream] = s(ST.Nonatomic)
	local target = Mock.new("Model")
	SeoulRows.build(target, t, SeoulPlan, kit)
	local d = target:FindFirstChild("Deck")
	local nested = if d ~= nil then d:FindFirstChild("Gate") else nil
	check(
		nested ~= nil and tostring(nested.ModelStreamingMode) == "Enum.ModelStreamingMode.Nonatomic",
		"a nonatomic model's streaming is Nonatomic"
	)
end

-- a Models row's world pivot (rows.md "Encoding"): a 17-cell row decodes its ModelTail cells by the rows' composition
-- into the ModelRow's worldPivot and the built model's WorldPivot; a 10-cell and an 11-cell row set none
local WORLD_AT: { number } = { -7, 12, 4, 135, 25, -15 }
-- a ModelLevelOfDetail item name, as seoul-core writes one into an 11-cell row
local DETAIL = "Disabled"
local function pivotSet(): Set
	local T = R.ModelTail
	local plain = row(K.Models, { name = s("Plain"), stream = s(ST.Atomic) })
	local detailed = row(K.Models, { name = s("Detailed"), stream = s(ST.Atomic) })
	detailed[T.levelOfDetail] = s(DETAIL)
	local leaf = row(K.Models, { name = s("Leaf"), stream = s(ST.Atomic) })
	leaf[T.levelOfDetail] = R.NoString
	for i, v in WORLD_AT do
		leaf[T.worldPivot + i - 1] = v
	end
	local t: Set = {}
	t[K.Models] = { plain, detailed, leaf }
	t[K.Parts] = {
		part(P.Box, { cx = 1, sx = 1, sy = 1, sz = 1, model = 1 }, STONE, ""),
		part(P.Box, { cx = 2, sx = 1, sy = 1, sz = 1, model = 2 }, STONE, ""),
		part(P.Box, { cx = 3, sx = 1, sy = 1, sz = 1, yaw = 30, model = 3 }, STONE, ""),
	}
	t[K.Strings] = strings
	return t
end
local function worldMatches(cf): boolean
	local p = WORLD_AT
	return cf ~= nil and vnear(cf.Position, p[1], Z + p[3], -p[2]) and axesMatch(cf, p[4], p[5], p[6])
end
do
	local t = pivotSet()
	local widths = {}
	for i, m in t[K.Models] :: { { number } } do
		widths[i] = #m
	end
	local read = SeoulRowsRead.read(t, kit, SeoulPlan)
	local plain, detailed, leaf = read.models[1], read.models[2], read.models[3]
	check(
		widths[1] == C.Models.proll
			and widths[2] == R.ModelTail.levelOfDetail
			and widths[3] == R.ModelTail.worldPivot - 1 + R.PivotLength,
		`the rows are 10, 11 and 17 cells ({widths[1]}, {widths[2]}, {widths[3]})`
	)
	check(worldMatches(leaf.worldPivot), "a 17-cell Models row's world pivot decodes by the rows' composition")
	check(plain.worldPivot == nil and detailed.worldPivot == nil, "10 and 11-cell Models rows have no world pivot")
	check(
		plain.name == "Plain" and detailed.name == "Detailed" and leaf.name == "Leaf" and leaf.pivotAttr == "",
		"10, 11 and 17-cell Models rows read their columns alike"
	)
	local target = Mock.new("Model")
	SeoulRows.build(target, t, SeoulPlan, kit)
	local built = {
		plain = target:FindFirstChild("Plain"),
		detailed = target:FindFirstChild("Detailed"),
		leaf = target:FindFirstChild("Leaf"),
	}
	check(built.leaf ~= nil and worldMatches(built.leaf.WorldPivot), "a world pivot is the built model's WorldPivot")
	check(
		built.plain ~= nil
			and built.detailed ~= nil
			and built.plain.WorldPivot == nil
			and built.detailed.WorldPivot == nil,
		"10 and 11-cell Models rows leave WorldPivot unset"
	)
end

-- ---------------------------------------------------------------- Scripts rows
-- the allowlist's SkyGlow source, its scripts' stand-ins (Mock.allowlistScripts) in a source folder, and a base set with
-- a Scripts row on Deck
local GLOW_KEY = "SkyGlow"
local SKY_GLOW = SeoulNames.Scripts[GLOW_KEY]
local ART = Kit.SkyArt
local SCRIPT, MODULE_SCRIPT = "Script", "ModuleScript"
-- a folder holding the SkyGlow scripts but `skip` (by name)
local function sources(skip: string?): any
	local folder = Mock.new("Folder")
	for _, template in Mock.allowlistScripts(SKY_GLOW) do
		if template.Name ~= skip then
			template.Parent = folder
		end
	end
	return folder
end
local function withScripts(key: string, model: number): Set
	local t = base()
	t[K.Scripts] = { row(K.Scripts, { model = model, key = s(key) }) }
	t[K.Strings] = strings
	return t
end
check(SKY_GLOW ~= nil and SKY_GLOW.kit == "SkyArt", "SkyGlow is in the allowlist, with Kit.SkyArt's values")
check(SKY_GLOW.scripts[1] == ART.QueueModule, "SkyGlow's first script is the glow queue, Kit.SkyArt.QueueModule")
do
	local folder = sources(nil)
	local target = Mock.new("Model")
	SeoulRows.build(target, withScripts(GLOW_KEY, 1), SeoulPlan, kit, folder)
	local garden = target:FindFirstChild("Deck")
	local names, classes, enabled = {}, {}, true
	for _, c in garden:GetChildren() do
		if c.ClassName == SCRIPT or c.ClassName == MODULE_SCRIPT then
			table.insert(names, c.Name)
			table.insert(classes, c.ClassName)
			if c.ClassName == SCRIPT then
				enabled = enabled and c.Enabled == true
			end
		end
	end
	check(
		table.concat(names, ",") == table.concat(SKY_GLOW.scripts, ","),
		`a Scripts row clones its key's scripts into its model, in the allowlist's order ({table.concat(names, ",")})`
	)
	check(classes[1] == MODULE_SCRIPT and classes[2] == SCRIPT and enabled, "the Script clone is enabled")
	local templates = folder:GetChildren()
	check(
		#templates == #SKY_GLOW.scripts and templates[2].Enabled == false,
		"the templates stay in the source folder, disabled"
	)
	local attrs = SeoulRowsRead.kitAttrs(ART, "Kit.SkyArt")
	local same, count = true, 0
	for k, v in attrs do
		count += 1
		same = same and garden:GetAttribute(k) == v
	end
	check(same and count > 0, `the row's model takes Kit.SkyArt's values as attributes ({count})`)
	check(
		garden:GetAttribute("DayMaterial") == ART.DayMaterial.Name
			and garden:GetAttribute("NightNeon") == table.concat(ART.NightNeon, ART.ListSeparator)
			and garden:GetAttribute("Paper") == ART.Paper,
		"an EnumItem by its Name, a list joined by ListSeparator, a Color3 as it is"
	)
end
-- The attribute set SkyCeilingGlow reads off its model: every number, string and Color3 as it is, the two materials
-- by name and the two lists joined by ListSeparator
do
	local materials = { DayMaterial = true, NightMaterial = true }
	local lists = { NightNeon = true, GardenLights = true }
	local colour = getmetatable(ART.Paper)
	local expected = {}
	for k, v in ART do
		if materials[k] then
			expected[k] = v.Name
		elseif lists[k] then
			expected[k] = table.concat(v, ART.ListSeparator)
		elseif type(v) == "number" or type(v) == "string" or getmetatable(v) == colour then
			expected[k] = v
		end
	end
	local new = SeoulRowsRead.kitAttrs(ART, "Kit.SkyArt")
	local same = true
	for k, v in expected do
		same = same and new[k] == v
	end
	for k, v in new do
		same = same and expected[k] == v
	end
	check(same, "kitAttrs gives the Kit.SkyArt attributes SkyCeilingGlow reads, the same set")
end
do
	local folder = Mock.new("Folder")
	rawset(folder, "FindFirstChild", function()
		error("a set with no Scripts rows read the source folder")
	end)
	local target = Mock.new("Model")
	local ok, err = pcall(SeoulRows.build, target, base(), SeoulPlan, kit, folder)
	check(ok, `a set with no Scripts rows builds without reading the sources{if ok then "" else `: {err}`}`)
	local deck2 = target:FindFirstChild("Deck")
	local function attrCount(m: any): number
		local n = 0
		for _ in m:GetAttributes() do
			n += 1
		end
		return n
	end
	check(
		deck2 ~= nil and #deck2:GetChildren() == #deck:GetChildren() and attrCount(deck2) == attrCount(deck),
		"a set with no Scripts rows builds as before: no clones, no more attributes"
	)
end
-- a Scripts row that can't build: it errors naming SeoulRows and builds nothing
local function scriptFails(what: string, t: Set, folder: any)
	local target = Mock.new("Model")
	local ok, err = pcall(SeoulRows.build, target, t, SeoulPlan, kit, folder)
	local named = not ok and string.find(tostring(err), "SeoulRows", 1, true) ~= nil
	check(named and #target:GetChildren() == 0, `{what} errors naming SeoulRows, building nothing: {tostring(err)}`)
end
scriptFails("a Scripts key outside the allowlist", withScripts("Unlisted", 1), sources(nil))
scriptFails("a Scripts model past Models", withScripts(GLOW_KEY, 3), sources(nil))
scriptFails("a missing source script", withScripts(GLOW_KEY, 1), sources(SKY_GLOW.scripts[2]))

-- ---------------------------------------------------------------- a tablet place's offset
-- a table (a yawed box) with four Seats round it, a tablet place on it without an offset and one with
-- (TabletPlaceTail's offset cells), its seats the four Seats: the place without stands at the table's own CFrame, the
-- one with at the offset composed in the table's plan axes (independently: position (ox, oz, -oy), its axes by rot()),
-- both with the table as their Parent; the second is tagged, carries Place, Key and its title and lists four seats
local OFFSET: { number } = { 1.25, -0.5, 0.5, 180, 20, 10 }
do
	local t: Set = {}
	t[K.Models] = { row(K.Models, { name = s("Pavilion"), stream = s(ST.Atomic) }) }
	t[K.Parts] = {
		part(P.Box, { cx = 3, cy = 4, cz = 2, sx = 3, sy = 3, sz = 1, yaw = 30, model = 1 }, STONE, "s"),
	}
	for i = 1, 4 do
		table.insert(
			t[K.Parts] :: { { number } },
			part(P.Box, { cx = i, sx = 2, sy = 2, sz = 1, model = 1 }, STONE, R.Flag.Seat)
		)
	end
	local plain =
		row(K.TabletPlaces, { part = 1, place = s("bar"), key = s("plain.1"), name = s("PLAIN"), tablet = B.True })
	local posed =
		row(K.TabletPlaces, { part = 1, place = s("tea"), key = s("tea.1"), name = s("TEA"), tablet = B.True })
	for i, v in OFFSET do
		posed[R.TabletPlaceTail.offset + i - 1] = v
	end
	t[K.TabletPlaces] = { plain, posed }
	t[K.TabletSeats] = {}
	for i = 1, 4 do
		table.insert(
			t[K.TabletSeats] :: { { number } },
			row(K.TabletSeats, { list = 2, seat = 1 + i, name = s(tostring(i)) })
		)
	end
	t[K.Strings] = strings
	local set = SeoulRowsRead.read(t, kit, SeoulPlan)
	check(set.tabletPlaces[1].offset == nil and set.tabletPlaces[2].offset ~= nil, "a TabletPlaces row's offset reads")
	local target = Mock.new("Model")
	SeoulRows.build(target, t, SeoulPlan, kit)
	local TPn = Kit.Food.Table
	local table_ = target:FindFirstChild("Pavilion"):GetChildren()[1]
	local places = {}
	for _, a in table_:GetChildren() do
		if a.Name == TPn.TabletPlaceName then
			places[a:GetAttribute(TPn.TabletPlaceKeyAttribute)] = a
		end
	end
	local p0, p1 = places["plain.1"], places["tea.1"]
	check(
		p0 ~= nil and p0.Parent == table_ and vnear(p0.CFrame.Position, 0, 0, 0) and axesMatch(p0.CFrame, 0, 0, 0),
		"without an offset: the table's own CFrame"
	)
	local o = OFFSET
	check(
		p1 ~= nil
			and p1.Parent == table_
			and vnear(p1.CFrame.Position, o[1], o[3], -o[2])
			and axesMatch(p1.CFrame, o[4], o[5], o[6]),
		"with an offset: at it in the table's plan axes, on the table"
	)
	check(
		p1 ~= nil
			and p1:HasTag(TPn.TabletPlaceTag)
			and p1:GetAttribute(TPn.TabletPlaceAttribute) == "tea"
			and p1:GetAttribute(TPn.TabletPlaceTitleAttribute) == "TEA",
		"the posed place is tagged with its Place, Key and title"
	)
	local seats = p1 ~= nil and p1:FindFirstChild(Kit.Grills.SeatList) or nil
	check(seats ~= nil and #seats:GetChildren() == 4, "the posed place lists its four seats")
end

-- ---------------------------------------------------------------- bad rows
-- a base set changed by edit
local function failsAfter(what: string, edit: (Set) -> ())
	local t = base()
	edit(t)
	local target = Mock.new("Model")
	local ok, err = pcall(SeoulRows.build, target, t, SeoulPlan, kit)
	local named = not ok and string.find(tostring(err), "SeoulRows", 1, true) ~= nil
	check(named and #target:GetChildren() == 0, `{what} errors naming SeoulRows, building nothing: {tostring(err)}`)
end
-- a base set with one cell changed (key's first row, column col), or none
local function fails(what: string, key: string?, col: number?, value: number?)
	failsAfter(what, function(t: Set)
		if key ~= nil and col ~= nil and value ~= nil then
			local rows = t[key] :: { { number } }
			rows[1][col] = value
		end
	end)
end
-- the last row of key (the base set's Color3 attribute in ModelAttrs and PartAttrs)
local function lastRow(t: Set, key: string): { number }
	local rows = t[key] :: { { number } }
	return rows[#rows]
end
local PC = C.Parts
fails("a Parts meta index past Meta", K.Parts, PC.meta, 5)
fails("an unknown shape", K.Parts, PC.shape, s("hexagon"))
fails("an unknown finish key", K.Parts, PC.finish, s(F.Palette .. "NoSuchSwatch"))
fails("a bad tone step", K.Parts, PC.finish, s(`{STONE}{R.ToneSeparator}up`))
fails("a Strings index past Strings", K.PartNames, C.PartNames.name, #strings + 50)
fails("a boolean of 2", K.Emitters, C.Emitters.enabled, 2)
fails("a face that isn't an Enum.NormalId", K.Signs, C.Signs.face, s("front"))
fails("a beam attachment on another part", K.Beams, C.Beams.att0, 2)
fails("a beam transparency past 1", K.Beams, C.Beams.transparency, 2)
fails("a gate width of 0", K.Gates, C.Gates.width, 0)
fails("an attribute kind that isn't an AttrKind", K.PartAttrs, C.PartAttrs.kind, A.Color3 + 1)
fails("a CFrame kind on a one-cell attribute row (a short row)", K.ModelAttrs, C.ModelAttrs.kind, A.CFrame)
failsAfter("a number attribute row with an extra cell", function(t: Set)
	table.insert((t[K.PartAttrs] :: { { number } })[1], 0)
end)
failsAfter("a Color3 attribute row a cell short", function(t: Set)
	table.remove(lastRow(t, K.PartAttrs))
end)
failsAfter("a Color3 cell past Rgb.Most", function(t: Set)
	lastRow(t, K.ModelAttrs)[C.ModelAttrs.value] = R.Rgb.Most + 1
end)
failsAfter("a Models row a cell past levelOfDetail", function(t: Set)
	local m = (t[K.Models] :: { { number } })[1]
	table.insert(m, R.NoString)
	table.insert(m, 0)
end)
failsAfter("a Models row a cell short of its world pivot", function(t: Set)
	local m = (t[K.Models] :: { { number } })[1]
	for _ = 1, R.ModelTail.worldPivot + R.PivotLength - 2 - #m do
		table.insert(m, 0)
	end
end)
failsAfter("a TabletPlaces row with part of its offset", function(t: Set)
	table.insert((t[K.TabletPlaces] :: { { number } })[1], 0)
end)
failsAfter("a Color3 cell that isn't whole", function(t: Set)
	lastRow(t, K.PartAttrs)[C.PartAttrs.value + 1] = 0.5
end)

-- ---------------------------------------------------------------- rings and marks
local RING_OUTER, RING_BORE, RING_LONG = 4, 3, 0.2
local MARK_TAG, MARK_ATTR, MARK_VALUE = "SeoulMark", "Bay", "Moonlight"
-- the base set with a decor ring (its bore), and a tag and an attribute on its first attachment and its third light
local function marked(): Set
	local t = base()
	local ps = t[K.Parts] :: { { number } }
	table.insert(ps, part(P.Ring, { sx = RING_LONG, sy = RING_OUTER, sz = RING_OUTER, model = 1 }, STONE, "d"))
	t[K.RingBores] = { row(K.RingBores, { part = #ps, inner = RING_BORE }) }
	t[K.AttachTags] = { row(K.AttachTags, { attachment = 1, tag = s(MARK_TAG) }) }
	t[K.AttachAttrs] = {
		row(K.AttachAttrs, { attachment = 1, name = s(MARK_ATTR), kind = A.String, value = s(MARK_VALUE) }),
	}
	t[K.LightTags] = { row(K.LightTags, { light = 3, tag = s(MARK_TAG) }) }
	t[K.LightAttrs] = { row(K.LightAttrs, { light = 3, name = s(MARK_ATTR), kind = A.Number, value = 2 }) }
	return t
end
do
	local target = Mock.new("Model")
	local built = SeoulRows.build(target, marked(), SeoulPlan, kit)
	check(built.parts == 12, `a ring counts as one part ({built.parts})`)
	local ring = nil
	for _, d in target:GetDescendants() do
		if d.ClassName == "UnionOperation" then
			ring = d
		end
	end
	check(ring ~= nil and ring.Name == R.Ring.Union, "a ring builds as one UnionOperation named Rows.Ring.Union")
	if ring ~= nil then
		local cutters: { any } = rawget(ring, "Cutters") or {}
		local bore = cutters[1]
		check(ring.Locked == true, "the ring is Locked")
		check(
			tostring(ring.CollisionFidelity) == "Enum.CollisionFidelity.Box",
			"a decor ring's CollisionFidelity is Box"
		)
		check(vnear(ring.Size, RING_LONG, RING_OUTER, RING_OUTER), "the ring keeps its outer cylinder's size")
		check(bore ~= nil and #cutters == 1, "one cutter: the bore")
		if bore ~= nil then
			local long = RING_LONG + 2 * Kit.Detail.CSG_OVERRUN
			check(
				vnear(bore.Size, long, RING_BORE, RING_BORE),
				"the bore is RingBores across, CSG_OVERRUN past each end"
			)
			check(bore.CFrame == ring.CFrame, "the bore is coaxial with the ring")
		end
	end
	-- the tagged instances: the first attachment (A0) and the third light (the base set's point light)
	local tagged = {}
	for _, d in target:GetDescendants() do
		if d:HasTag(MARK_TAG) then
			tagged[d.ClassName] = d
		end
	end
	local att, light = tagged.Attachment, tagged.PointLight
	check(att ~= nil and att.Name == "A0" and att:GetAttribute(MARK_ATTR) == MARK_VALUE, "AttachTags and AttachAttrs")
	check(light ~= nil and light.Range == 8 and light:GetAttribute(MARK_ATTR) == 2, "LightTags and LightAttrs")
end
local function markFails(what: string, edit: (Set) -> ())
	local t = marked()
	edit(t)
	local target = Mock.new("Model")
	local ok, err = pcall(SeoulRows.build, target, t, SeoulPlan, kit)
	local named = not ok and string.find(tostring(err), "SeoulRows", 1, true) ~= nil
	check(named and #target:GetChildren() == 0, `{what} errors naming SeoulRows, building nothing: {tostring(err)}`)
end
markFails("a ring without a bore", function(t: Set)
	t[K.RingBores] = nil
end)
markFails("a bore on a box", function(t: Set)
	lastRow(t, K.RingBores)[C.RingBores.part] = 1
end)
markFails("a second bore", function(t: Set)
	local bores = t[K.RingBores] :: { { number } }
	table.insert(bores, table.clone(bores[1]))
end)
markFails("a bore as wide as the ring", function(t: Set)
	lastRow(t, K.RingBores)[C.RingBores.inner] = RING_OUTER
end)
markFails("a ring flagged a Seat", function(t: Set)
	lastRow(t, K.Parts)[C.Parts.flags] = s(R.Flag.Seat)
end)
markFails("an AttachTags row past Attachments", function(t: Set)
	lastRow(t, K.AttachTags)[C.AttachTags.attachment] = 9
end)
markFails("a LightAttrs row past Lights", function(t: Set)
	lastRow(t, K.LightAttrs)[C.LightAttrs.light] = 9
end)

local walls = kit.Walls
kit.Walls = nil
fails("a gate with no Walls", nil, nil, nil)
kit.Walls = walls

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
