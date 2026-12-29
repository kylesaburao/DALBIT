--!strict
-- Operations fit-out in metres. Repeated reliefs use their mounting face as
-- origin, so the same shop patterns fit every desk and both engineering islands.
local K = require("./DataCentreKitRooms")
local S = require("./DataCentreKitSuspension")

export type Top = { width: number, depth: number, pad: number, inset: number, radius: number, offset: number }
-- Engineering.blend bonded panel. The rim and post joint share the
-- remaining space inside the fixed upright centres.
local glassWidth, glassHeight, rim = 2.771, 1.09, 0.014

local O = {
	Dispatch = table.freeze({ width = 3.15, depth = 0.99, pad = 3.025, inset = 0.875, radius = 0.122, offset = 0 }),
	Engineering = table.freeze({
		width = 3.338,
		depth = 1.456,
		pad = 3.21,
		inset = 1.335,
		radius = 0.15,
		offset = -0.17,
	}),
	Inlay = 0.016,
	WritingPad = 0.016,
	UnderEdge = 0.016,
	Steel = 0.016,
	Toe = 0.052,
	ToeWidth = 2.273,
	ToeDepth = 0.573,
	ToeLine = 0.016,
	ArmRise = 0.18,
	ArmThickness = 0.06,
	ArmWidth = 0.052,
	ArmDepth = 0.5,
	ArmCentre = -0.11,
	TerminalAngle = 5,
	ExitWidth = 0.116,
	ExitFront = 0.22,
	ExitBack = 0.36,
	TerminalWidth = 1.35,
	TerminalDepth = 0.41,
	TerminalHeight = 0.127,
	TerminalY = 0.19,
	MixerY = -0.318,
	BridgePost = 1.455,
	FeedOffset = 0.03,
	FeedRadius = 0.026,

	RaftWidth = 8.08 * S.Stretch,
	RaftLength = 3.936,
	RaftDepth = 0.163,
	RaftLift = 8.674,
	FinWidth = 7.97 * S.Stretch,
	FinLength = 0.119,
	FinDepth = 0.112,
	FinLift = 8.555,
	FinPitch = 0.155,
	FinCount = 25,
	RibbonWidth = 7.81 * S.Stretch,
	RibbonDepth = 0.033,
	RibbonHeight = 0.027,
	RibbonLift = 8.502,
	CapLift = 8.552,
	CapHeight = 0.118,
	CapLength = 3.87,
	ReturnWidth = 6.49 * S.Stretch,
	ReturnLength = 1.17,
	ReturnOffset = 6.605,
	ReturnHeight = 0.14,
	ReturnLift = 8.686,
	BackDepth = 0.1,
	BackInset = 0.024, -- room for an upholstered outer face inside the chair envelope
	BackHeight = 0.66,
	PadWidth = K.ChairWidth - 0.08,
	PadHeight = 0.33,
	PadLift = 0.31,
	PadThickness = 0.044,
	Piping = 0.012,
	FootRing = 0.115,
	Cuff = 0.026,
	Mat = 0.015,
	MonitorLift = 0.57,
	MonitorFoot = 0.048,
	DispatchX = 3.15,
	MonitorOffset = 0.12,
	MonitorWidth = 1.166,
	PedestalWidth = 0.29,
	PedestalDepth = 0.651,
	RiserOffsets = table.freeze({ 1.368, 1.47 }),
	RiserY = 0.635,
	RiserTop = 1.768,
	RiserRadius = 0.021,
	BrushDepth = 0.14,
	Worktop = 0.08,
	RiserRing = 0.034,
	RiserClamps = table.freeze({ 0.73, 1.05, 1.46 }),
	SeatRadius = 0.086,
	PlinthRadius = 0.2,
	ChairSkirt = 0.04,
	WallRelief = 0.026,

	MonitorDepth = 0.061,
	MonitorHeight = 0.585,
	ScreenHeight = 0.54,
	ScreenDepth = 0.02,
	ScreenBorder = 0.025,
	KnurlHeight = 0.06,
	Keybed = 0.024,
	KeyboardSetback = 0.31,
	KeyboardWidth = 0.451,
	KeyboardDepth = 0.166,
	WellWidth = 1.25,
	WellDepth = 0.4,
	WellRise = 0.024,
	DialOffset = 0.49,
	DialRadius = 0.062,
	DialGuard = 0.087,
	PostSetback = 0.27,
	HatchFace = 0.339,
	HatchDepth = 0.008,
	HatchTop = 0.54,
	PatchOffset = 0.759,
	PatchWidth = 1.37,
	PatchDepth = 0.42,
	PatchRear = 1.19,
	JackPitch = 0.118,
	JackFace = 0.076,
	LeadPlane = 0.19,
	LeadDrop = 0.08,
	LeadRadius = 0.011,
	TrunkTop = 0.065,
	TrunkDepth = 0.232,
	TrunkWidth = 1.18,
	CombDepth = 0.09,
	CombHeight = 0.035,
	CombUpper = 0.25,
	GlassWidth = glassWidth,
	GlassHeight = glassHeight,
	GlassDepth = 0.019,
	PostWidth = 0.08,
	BridgeWidth = glassWidth + 2 * rim,
	BridgeHeight = glassHeight + 2 * rim,
	BridgeLift = 0.852,
	BridgeRear = 0.38,
	BridgeThickness = 0.14,
	HoodWidth = 2.96,
	HoodDepth = 0.52,
	HoodFront = -0.14,
	HoodBase = 1.46,
	HoodHeight = 0.08,
	HoodTrim = 0.018,
	StationLine = 0.07,
	StationWidth = 1.12,
	EquipmentLine = 0.102,
	Cornice = 0.24,
	CorniceDepth = 0.2,
	LeafStile = 0.045,
	LeafRail = 0.035,
	PullLift = 1.07,

	Bead = 0.018,
	PendantHead = 2.69,
	PendantBase = 2.45,
	BaffleRadius = 0.129,
	BaffleDrop = 0.012,
	WallX = -5.44,
	WallDepth = 0.312,
	WallSpan = 12.48,
	WallHeight = 3.286,
	WallSlats = 131,
	SillSpan = 5.38,
	SillDepth = 0.425,
	SillHeight = 0.092,
	SillLift = 0.569,
	VentOffset = 2.676,
	VentWidth = 0.071,
	VentHeight = 2.225,
	VentDepth = 0.145,
	VentFins = 16,
	CaseOffset = 3.35,
	CaseSpan = 5.267,
	CaseHeight = 2.26,
	CaseLift = 1.764,
	CaseDepth = 0.206,
	PlaqueWidth = 1.129,
	PlaqueDepth = 0.132,
	PlaqueHeight = 1.171,
	DisplayRim = 0.055,
	DisplayDepth = 0.03,

	BaffleCount = 21,
	LouvreCount = 25,

	-- All dispatch positions share a key layout.
	KeyColumns = 14,
	KeyRows = 5,
	SpaceKeys = 6,
	SpaceWidth = 0.178,
	KeyPitch = 0.0305,
	KeyStep = 0.029,
	KeyWidth = 0.024,
	KeyDepth = 0.022,
	KeyHeight = 0.020, -- centre row, measured up from the keybed
	KeyRise = 0.002,
}

export type Block = { x: number, y: number, z: number, w: number, d: number, h: number }
export type Batch = { name: string, finish: string, blocks: { Block } }

local function batch(name: string, finish: string): Batch
	return { name = name, finish = finish, blocks = {} }
end

local function block(b: Batch, x: number, y: number, z: number, w: number, d: number, h: number)
	table.insert(b.blocks, { x = x, y = y, z = z, w = w, d = d, h = h })
end

-- Rafts use the measured U stretch. Caps satisfy both sides of the
-- sawn ends and the four existing opal strips sit in the gaps between fins.
function O.acoustic(ceiling: number): { Batch }
	local backing, timber, strips = batch("Raft", "Black"), batch("Fin", "Oak"), batch("Slot", "Glow")
	local cap = (O.RaftWidth - O.FinWidth) / 2
	local seat = O.RaftLift + O.RaftDepth / 2 - O.Bead
	for i = 1, K.DeskCount do
		local y = (i - (K.DeskCount + 1) / 2) * K.DispatchPitch
		block(backing, 0, y, O.RaftLift, O.RaftWidth, O.RaftLength, O.RaftDepth)
		for _, s in { -1, 1 } do
			block(timber, s * (O.FinWidth + cap) / 2, y, O.CapLift, cap, O.CapLength, O.CapHeight)
			block(backing, s * O.FinWidth / 3, y, (seat + ceiling) / 2, 0.08, O.CapLength, ceiling - seat)
		end
		local half = (O.FinCount - 1) / 2
		for j = -half, half do
			local v = y + j * O.FinPitch
			block(timber, 0, v, O.FinLift, O.FinWidth, O.FinLength, O.FinDepth)
			if math.abs(j) == 3 or math.abs(j) == 9 then
				local pos = v + O.FinPitch / 2
				local top = O.RibbonLift + O.RibbonHeight / 2
				local mount = O.RaftLift - O.RaftDepth / 2 + O.Bead
				block(backing, 0, pos, (top + mount) / 2, O.RibbonWidth, O.RibbonDepth, mount - top)
				block(strips, 0, pos, O.RibbonLift, O.RibbonWidth, O.RibbonDepth, O.RibbonHeight)
			end
		end
	end
	for _, side in { -1, 1 } do
		local at = side * O.ReturnOffset
		block(timber, 0, at, O.ReturnLift, O.ReturnWidth, O.ReturnLength, O.ReturnHeight)
		local top = O.ReturnLift + O.ReturnHeight / 2 - O.Bead
		block(backing, 0, at, (top + ceiling) / 2, O.ReturnWidth - 0.2, O.ReturnLength - 0.2, ceiling - top)
	end
	return { backing, timber, strips }
end

function O.jackX(column: number): number
	return (column - (K.PatchColumns + 1) / 2) * O.JackPitch
end

function O.jackZ(row: number): number
	return 0.12 + row * 0.1
end

function O.patch(): { Batch }
	local rails, jacks, sockets = batch("StrainRelief", "Fin"), batch("Jack", "Stainless"), batch("Socket", "Black")
	local railDepth, jackDepth = 0.04, 0.024
	local socketDepth = O.JackFace - railDepth - jackDepth
	for row = 1, K.PatchRows do
		local z = O.jackZ(row)
		block(rails, 0, railDepth / 2, z, 1.22, railDepth, 0.075)
		for column = 1, K.PatchColumns do
			local x = O.jackX(column)
			block(jacks, x, railDepth + jackDepth / 2, z, 0.073, jackDepth, 0.039)
			block(sockets, x, O.JackFace - socketDepth / 2, z, 0.057, socketDepth, 0.029)
		end
	end
	return { rails, jacks, sockets }
end

function O.keyboard(): { Batch }
	local name = "Keycap"
	local steel, brass = batch(name, "Stainless"), batch(name, "Brass")
	for row = 1, O.KeyRows do
		local index = row - (O.KeyRows + 1) / 2
		local y = index * O.KeyStep
		local height = O.KeyHeight + index * O.KeyRise
		for column = 1, O.KeyColumns do
			local offset = column - (O.KeyColumns + 1) / 2
			if row > 1 or math.abs(offset) > O.SpaceKeys / 2 then
				local modifier = row == 1 and (column <= 2 or column > O.KeyColumns - 2)
				local caps = if modifier then brass else steel
				block(caps, offset * O.KeyPitch, y, height / 2, O.KeyWidth, O.KeyDepth, height)
			end
		end
		if row == 1 then
			block(brass, 0, y, height / 2, O.SpaceWidth, O.KeyDepth, height)
		end
	end
	return { steel, brass }
end

function O.vents(): { Batch }
	local fins = batch("Vent", "Grate")
	for i = 1, 10 do
		block(fins, 0, -0.008, 0.09 + i * 0.038, 0.11, 0.016, 0.016)
	end
	return { fins }
end

function O.flutes(): { Batch }
	local flutes = batch("WallFlute", "Walnut")
	local count = O.WallSlats
	local pitch = O.WallSpan / count
	for i = 1, count do
		block(
			flutes,
			O.WallRelief / 2,
			(i - (count + 1) / 2) * pitch,
			O.WallHeight / 2,
			O.WallRelief,
			0.045,
			O.WallHeight
		)
	end
	return { flutes }
end

-- One pair of slatted arms per chair. The slats key into the timber shell
-- and carry the existing elbow rails inside their original envelope.
function O.arms(cushion: number): { Batch }
	local oak, pins = batch("Arm", "Oak"), batch("ArmPin", "Brass")
	local low = -cushion - O.ChairSkirt / 2
	local high = O.ArmRise - O.ArmThickness / 2
	for _, s in { -1, 1 } do
		local x = s * K.ChairWidth / 2
		block(oak, x, O.ArmCentre, O.ArmRise, O.ArmWidth, O.ArmDepth, O.ArmThickness)
		for i = -1, 1 do
			local y = O.ArmCentre + i * 0.112
			block(oak, x - s * 0.004, y, (high + low) / 2, 0.043, 0.069, high - low)
			block(pins, x + s * 0.021, y, high - 0.036, 0.009, 0.021, 0.021)
		end
	end
	return { oak, pins }
end

function O.setteeFront(deck: number): { Batch }
	local front = batch("Flute", "Oak")
	local low = O.Toe + O.ToeLine
	local high = deck - O.ChairSkirt
	for i = 1, 16 do
		block(front, (i - 8.5) * 0.133, (K.SetteeDepth - 0.08) / 2, (low + high) / 2, 0.072, 0.02, high - low)
	end
	return { front }
end

-- Wall relief in the board frame. X starts at the face of the battens,
-- Y at the centre of the room and Z at the finished gallery floor.
function O.boardTrim(): { Batch }
	local cases, fins = batch("CaseVent", "Grate"), batch("VentFin", "Fin")
	local oak, wash = batch("Sill", "Oak"), batch("LowWash", "Glow")
	local crest = batch("CrestLine", "Brass")
	for _, s in { -1, 1 } do
		local y = s * O.CaseOffset
		block(oak, O.SillDepth / 2, y, O.SillLift, O.SillDepth, O.SillSpan, O.SillHeight)
		block(wash, O.SillDepth - 0.062, y, O.SillLift - (O.SillHeight + 0.023) / 2, 0.057, 5.304, 0.023)
		for _, edge in { -1, 1 } do
			local v = y + edge * O.VentOffset
			block(cases, O.VentDepth / 2, v, O.CaseLift, O.VentDepth, O.VentWidth, O.VentHeight)
			for i = 1, O.VentFins do
				local z = O.CaseLift + (i - (O.VentFins + 1) / 2) * 0.135
				block(fins, O.VentDepth + 0.019, v, z, 0.038, 0.057, 0.022)
			end
		end
	end
	for i = 0, 4 do
		block(crest, O.PlaqueDepth + 0.016, 0, O.CaseLift + 0.324 + i * 0.033, 0.032, 0.403 - i * 0.049, 0.015)
	end
	return { cases, fins, oak, wash, crest }
end

function O.cooling(): { Batch }
	local fins = batch("Louvre", "Grate")
	for i = 1, O.LouvreCount do
		block(fins, (i - (O.LouvreCount + 1) / 2) * 0.085, 0.016, 0, 0.04, 0.032, 0.09)
	end
	return { fins }
end

function O.baffles(): { Batch }
	local fins = batch("GlareBaffle", "Fin")
	for i = 1, O.BaffleCount do
		block(fins, (i - (O.BaffleCount + 1) / 2) * 0.125, 0.101, -0.042, 0.012, 0.08, 0.084)
	end
	return { fins }
end

return table.freeze(O)
