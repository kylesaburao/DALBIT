--!strict
-- Operations fit-out in metres. Repeated reliefs use their mounting face as
-- origin, so the same shop patterns fit every desk and both engineering islands.
local K = require("./DataCentreKitRooms")

local O = {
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
	KeyboardWidth = 0.451,
	KeyboardDepth = 0.166,
	WellWidth = 1.25,
	WellDepth = 0.4,
	WellRise = 0.024,
	DialOffset = 0.49,
	DialRadius = 0.062,
	DialGuard = 0.087,
	PostSetback = 0.23,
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
	BridgeWidth = 2.6,
	BridgeHeight = 0.67,
	BridgeLift = 1,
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
}

export type Block = { x: number, y: number, z: number, w: number, d: number, h: number }
export type Batch = { name: string, finish: string, blocks: { Block } }

local function batch(name: string, finish: string): Batch
	return { name = name, finish = finish, blocks = {} }
end

local function block(b: Batch, x: number, y: number, z: number, w: number, d: number, h: number)
	table.insert(b.blocks, { x = x, y = y, z = z, w = w, d = d, h = h })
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
	local bronze, dark = batch(name, "Fin"), batch(name, "Grate")
	local height = 0.016
	for row = 1, O.KeyRows do
		local y = (row - (O.KeyRows + 1) / 2) * O.KeyStep
		local caps = if (row - 1) % 3 == 0 then bronze else dark
		for column = 1, O.KeyColumns do
			local offset = column - (O.KeyColumns + 1) / 2
			if row > 1 or math.abs(offset) > O.SpaceKeys / 2 then
				block(caps, offset * O.KeyPitch, y, height / 2, 0.027, 0.024, height)
			end
		end
		if row == 1 then
			block(caps, 0, y, height / 2, O.SpaceWidth, 0.024, height)
		end
	end
	return { bronze, dark }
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
