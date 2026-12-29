--!strict
-- Edit-only millwork, instrument hardware and fixed equipment labels. All
-- coordinates are metres within the owning room or console. Screens stay blank.
local N = require("./DataCentreNative")
local K = require("./DataCentreKitRooms")
local O = require("./DataCentreKitOperations")
local Rounded = require("./DataCentreRounded")
local Union = require("./DataCentreUnion")
local Circulation = require("./Circulation")
local P, Kit, SCALE = N.P, N.Kit, N.MetresPerStud
local WORK = Kit.Plan.TABLE_TOP_Z * SCALE
local BOTH = table.freeze({ -1, 1 })
local TRIM = table.freeze({ decor = true, CastShadow = false })
local CUSHION = Kit.Detail.CUSHION_T * SCALE
local OPS = {}

-- Detached die for each finish. Clone at the measured pivot, preserving
-- GeometryService's local frame even when it differs from the first operand.
local function die(folder: Folder, batches: { O.Batch }): Model
	local model = N.model(folder, batches[1].name)
	model.WorldPivot = N.cf(0, 0, 0)
	for _, b in batches do
		local parts: { BasePart } = {}
		for _, p in b.blocks do
			local part = N.boxAt(folder, b.name, p.x, p.y, p.z, p.w, p.d, p.h, 0, P[b.finish], TRIM)
			part.CanQuery = false
			table.insert(parts, part)
		end
		Union.join(parts).Parent = model
	end
	return model
end

export type Dies = {
	keys: Model,
	patch: Model,
	vents: Model,
	louvres: Model,
	baffles: Model,
	arms: Model,
	flutes: Model,
	toe: BasePart,
	line: BasePart,
	chair: BasePart,
	seat: BasePart,
	bench: BasePart,
	base: BasePart,
	oak: BasePart,
}
function OPS.dies(folder: Folder): Dies
	local function blank(name: string, w: number, d: number, h: number, r: number, finish: N.Finish): BasePart
		local part = Rounded.stock(name, w, d, h, r, finish, TRIM)
		part.Parent = folder
		return part
	end
	local w, d = K.SetteeWidth, K.SetteeDepth
	local deck = Kit.Plan.SEAT_Z * SCALE - CUSHION
	return {
		arms = die(folder, O.arms(CUSHION)),
		flutes = die(folder, O.setteeFront(deck)),
		toe = blank("Toe", 2.244, 0.55, O.Toe, O.PlinthRadius, P.Grate),
		line = blank("ToeDiffuser", O.ToeWidth, O.ToeDepth, O.ToeLine, O.PlinthRadius, P.Glow),
		chair = blank("Shell", K.ChairWidth, K.ChairDepth, O.ChairSkirt, O.SeatRadius, P.Walnut),
		seat = blank("SeatPad", K.ChairWidth, K.ChairDepth, CUSHION, O.SeatRadius, P.OatmealLinen),
		bench = blank("BenchPad", w / K.SetteeSeats - K.Seam, d, CUSHION, O.SeatRadius, P.OatmealLinen),
		base = blank("Kick", w - 0.1, d - 0.1, deck - O.ChairSkirt - O.Toe - O.ToeLine, O.PlinthRadius, P.Grate),
		oak = blank("OakFrame", w, d, O.ChairSkirt, O.PlinthRadius, P.Oak),
		keys = die(folder, O.keyboard()),
		patch = die(folder, O.patch()),
		vents = die(folder, O.vents()),
		louvres = die(folder, O.cooling()),
		baffles = die(folder, O.baffles()),
	}
end

function OPS.place(m: Model, source: BasePart, x: number, y: number, z: number)
	local copy = source:Clone()
	copy.CFrame = N.cf(x, y, z)
	copy.Parent = m
end

function OPS.stamp(m: Model, source: Model, x: number, y: number, z: number)
	local copy = source:Clone()
	copy:PivotTo(N.cf(x, y, z))
	copy.Parent = m
end

function OPS.wainscot(m: Model, x: number, y: number, z: number)
	local folder = Instance.new("Folder")
	local skirt = die(folder, O.flutes())
	skirt:PivotTo(N.cf(x, y, z))
	skirt.Parent = m
	folder:Destroy()
end

-- Keep the padded rear face inside the original back plane at the passage.
function OPS.back(m: Model, x: number, h: number)
	local front = -K.ChairDepth / 2
	local rear = front - O.BackDepth
	local base = h + O.PadLift - O.PadHeight / 2
	local edge = rear + O.BackInset
	N.boxAt(m, "Back", x, (edge + front) / 2, h + 0.2, K.ChairWidth, front - edge, O.BackHeight, 0, P.Walnut)
	N.boxAt(
		m,
		"Pad",
		x,
		front + O.PadThickness / 2,
		h + O.PadLift,
		O.PadWidth,
		O.PadThickness,
		O.PadHeight,
		0,
		P.OatmealLinen,
		TRIM
	)
	N.boxAt(
		m,
		"OuterPad",
		x,
		(rear + edge) / 2,
		h + O.PadLift,
		O.PadWidth,
		O.BackInset,
		O.PadHeight,
		0,
		P.OatmealLinen,
		TRIM
	)
	N.boxAt(
		m,
		"LeatherWelt",
		x,
		(rear + edge) / 2,
		base - O.Piping / 2,
		O.PadWidth,
		O.BackInset,
		O.Piping,
		0,
		P.CognacLeather,
		TRIM
	)
	local hinge = h - CUSHION - O.ChairSkirt
	N.cylinder(m, "PivotCuff", x, 0, hinge - O.Cuff, hinge, O.FootRing, P.Brass, TRIM)
end

function OPS.patchBase(m: Model, x: number, face: number)
	local out = face + O.TrunkDepth
	-- All leads end on the lid. Vertical cheeks support the combs at both ends.
	N.boxAt(
		m,
		"CableTrunk",
		x,
		(face + out) / 2,
		O.TrunkTop / 2,
		O.TrunkWidth,
		O.TrunkDepth,
		O.TrunkTop,
		0,
		P.Grate,
		TRIM
	)
	local y = face + O.LeadPlane - O.CombDepth / 3
	for _, h in { O.TrunkTop + O.CombHeight / 2, O.CombUpper } do
		N.boxAt(m, "Comb", x, y, h, O.TrunkWidth - 2 * O.CombHeight, O.CombDepth, O.CombHeight, 0, P.Fin, TRIM)
	end
	for _, s in BOTH do
		local u = x + s * (O.TrunkWidth / 2 - O.CombHeight / 2)
		local top = O.CombUpper + O.CombHeight / 2
		N.boxAt(
			m,
			"CableStay",
			u,
			y,
			(O.TrunkTop + top) / 2,
			O.CombHeight,
			O.CombDepth,
			top - O.TrunkTop,
			0,
			P.Brass,
			TRIM
		)
	end
end

function OPS.dials(m: Model, x: number, y: number)
	local u, bottom = x + O.DialOffset, WORK + O.WellRise
	for _, s in BOTH do
		-- High guard ears flank the selector pair. The keyed caps identify
		-- supply and return without an illuminated or simulated reading.
		N.boxAt(m, "GuardEar", u + s * O.DialGuard, y, bottom + 0.04, 0.015, 0.32, 0.08, 0, P.Stainless, TRIM)
		local v = y + s * 0.09
		N.cylinder(m, "Selector", u, v, bottom, bottom + 0.045, O.DialRadius, P.Brass, TRIM)
		N.cylinder(
			m,
			"DialCap",
			u,
			v,
			bottom + 0.045,
			bottom + 0.066,
			O.DialRadius,
			if x < 0 then P.Grate else P.Celadon,
			TRIM
		)
		N.boxAt(m, "Index", u, v + 0.035, bottom + 0.07, 0.012, 0.035, 0.008, 0, P.Ceramic, TRIM)
	end
end

local function sign(m: Model, x: number, y: number, z: number, yaw: number, width: number, line: number, text: string)
	local plate = Circulation.sign(
		m,
		"Legend",
		"x",
		0,
		0,
		1,
		0,
		width / SCALE,
		text,
		line / SCALE,
		{ plate = P.Hood, color = P.Ceramic }
	)
	plate.CFrame = N.cf(x, y, z, yaw)
end

-- Paired risers sit on brush seals at the rear spine. The top cleat
-- bears on the back of the instrument bridge, clear of its vent block.
function OPS.risers(m: Model, y: number, side: number)
	local v = y + O.RiserY
	local first, last = O.RiserOffsets[1], O.RiserOffsets[2]
	local centre = side * (first + last) / 2
	local width = last - first + 2 * O.RiserRing
	local base = WORK - O.Worktop + O.Bead
	N.boxAt(m, "Brush", centre, v, base - O.Bead / 2, width, O.BrushDepth, O.Bead, 0, P.Black, TRIM)
	local inner = O.BridgeWidth / 2 - O.RiserRing
	local edge = last + O.RiserRing
	local reach = v + O.RiserRing - y - O.BridgeRear
	N.boxAt(
		m,
		"ClampSeat",
		side * (inner + edge) / 2,
		v + O.RiserRing - reach / 2,
		O.RiserTop + O.Bead / 2,
		edge - inner,
		reach,
		O.Bead,
		0,
		P.Fin,
		TRIM
	)
	for i, offset in O.RiserOffsets do
		local u = side * offset
		N.cylinder(m, "Riser", u, v, base, O.RiserTop, O.RiserRadius, if i == 1 then P.Grate else P.Stainless, TRIM)
		for _, h in { base, O.RiserTop - O.Cuff } do
			N.cylinder(m, "Gland", u, v, h, h + O.Cuff, O.RiserRing, P.Fin, TRIM)
		end
		for _, h in O.RiserClamps do
			N.cylinder(m, "Clamp", u, v, h, h + O.Bead, O.RiserRing, P.Brass, TRIM)
		end
	end
end

function OPS.bridge(m: Model, y: number, index: number, dies: Dies)
	local t = Kit.Detail.SIGN_T * SCALE
	local base = WORK + O.HoodBase
	local top = base + O.HoodHeight
	local front = y + O.HoodFront
	local eye = WORK + O.BridgeLift
	local plate = O.StationLine * Kit.Detail.SIGN_LEADING + 2 * Kit.Detail.SIGN_MARGIN * SCALE
	-- Facing the seated pair, two separate controls under a shared brow.
	for _, side in BOTH do
		local text = if side < 0 then "전력   POWER" else "냉각   COOLING"
		sign(m, side * O.PatchOffset, front - t / 2, top - plate / 2, 180, O.StationWidth, O.StationLine, text)
	end
	N.boxAt(
		m,
		"HoodLip",
		0,
		front + O.HoodTrim / 2,
		base - O.HoodTrim / 2,
		O.HoodWidth,
		O.HoodTrim,
		O.HoodTrim,
		0,
		P.Brass,
		TRIM
	)
	local rear = y + O.BridgeRear
	sign(
		m,
		0,
		rear + t / 2,
		eye + 0.052,
		0,
		O.BridgeWidth - 2 * O.RiserRing,
		O.StationLine,
		string.format("나래   NARAE    /    설비   ENGINEERING    %02d", index)
	)
	OPS.stamp(m, dies.louvres, 0, rear, eye - 0.124)
	OPS.stamp(m, dies.baffles, 0, y, base)
	for _, s in BOTH do
		N.boxAt(
			m,
			"ServiceRail",
			0,
			rear + O.HoodTrim / 2,
			eye + s * O.BridgeHeight / 3,
			O.BridgeWidth,
			O.HoodTrim,
			O.HoodTrim,
			0,
			P.Fin,
			TRIM
		)
	end
end

function OPS.crest(m: Model, y: number, z: number)
	local x = O.WallX + O.WallDepth / 2 + O.WallRelief
	local folder = Instance.new("Folder")
	local relief = die(folder, O.boardTrim())
	relief:PivotTo(N.cf(x, y, z - O.CaseLift))
	relief.Parent = m
	folder:Destroy()
	N.boxAt(m, "Crest", x + O.PlaqueDepth / 2, y, z, O.PlaqueDepth, O.PlaqueWidth, O.PlaqueHeight, 0, P.Hood, TRIM)
	local face = x + O.PlaqueDepth
	for _, s in BOTH do
		local text = if s > 0 then "바람   GUST" else "나래   NARAE"
		sign(
			m,
			face + Kit.Detail.SIGN_T * SCALE / 2,
			y,
			z + s * O.PlaqueHeight / 8,
			-90,
			O.PlaqueWidth,
			O.EquipmentLine,
			text
		)
	end
end

function OPS.cornice(m: Model, x: number, y: number, z: number, width: number, name: string)
	local edge = x + O.CorniceDepth
	local middle = z + O.Cornice / 2
	N.boxAt(m, "Valance", (x + edge) / 2, y, middle, O.CorniceDepth, width, O.Cornice, 0, P.Walnut, TRIM)
	N.boxAt(m, "Reveal", edge + O.Bead / 2, y, z + O.Bead / 2, O.Bead, width, O.Bead, 0, P.Brass, TRIM)
	sign(m, edge + Kit.Detail.SIGN_T * SCALE / 2, y, middle + O.Bead / 2, -90, O.StationWidth * 2, O.StationLine, name)
end

function OPS.leaf(m: Model, side: number, x: number, y: number, z: number, span: number)
	local face = y - side * (K.Glass + O.Bead) / 2
	local w = O.LeafStile
	local inner = x - math.sign(x) * (span - w) / 2
	N.boxAt(m, "MeetingStile", inner, face, z + K.Lintel / 2, w, O.Bead, K.Lintel, 0, P.Grate, TRIM)
	N.boxAt(m, "PushRail", x + math.sign(x) * w / 2, face, z + O.PullLift, span - w, O.Bead, O.LeafRail, 0, P.Fin, TRIM)
end

return table.freeze(OPS)
