--!strict
-- Apartment setting out, upper GUST metres. Wall ends are FINISHED ends,
-- including corner ownership. Door centres and pockets run along +U unless
-- alongV. Room bounds are study rectangles, not the perimeter of the glass.
local Shell = require("./ResidenceRooms")
local Tower = require("./DataCentreLayout")
local Upper = require("./Residence93StructurePlan")
local Sound = table.freeze({ Cinema = "Screen", Karaoke = "Microphones", Listening = "Decks" })
local upperU, upperV = Tower.perimeter[3][1], Tower.perimeter[5][2]
local glass = Shell.innerGlass
local faceU, faceV = glass[3][1] - Shell.wall, glass[5][2] - Shell.wall
local diagonal = glass[4][1] + glass[4][2] - Shell.wall * math.sqrt(2)
local typical, acoustic, thin = 0.2, 0.3, 0.08 -- partition, insulated twin lining and fixed pool glass
local half, seal = typical / 2, acoustic / 2
local ceiling, quiet, sauna = Shell.galleryCeiling, 3.45, 2.6
local hoist = Shell.byId.H01
local ringWidth = 4
local ring = {
	{ -35, 24 },
	{ 35, 24 },
	{ 47, 19 },
	{ 48, 9 },
	{ 48, -9 },
	{ 47, -19 },
	{ 35, -24 },
	{ 21, -24 },
	{ 11, -21.5 },
	{ -14, -21.5 },
	{ -17, -23 },
	{ -35, -23 },
}
for _, point in ring do
	table.freeze(point)
end
local westWalk = ring[1][1] + ringWidth / 2

export type Room = { u0: number, v0: number, u1: number, v1: number, ceiling: number }
local function room(u0: number, v0: number, u1: number, v1: number, top: number?): Room
	return table.freeze({ u0 = u0, v0 = v0, u1 = u1, v1 = v1, ceiling = top or ceiling })
end

local rooms = table.freeze({
	Suite01 = room(-upperU, 6, -48, 16),
	Bath01 = room(-52.8, 6, -48, 11.8),
	Walk01 = room(-51, 11.8, -48, 16),
	Suite02 = room(-upperU, 19, -48, 29),
	Bath02 = room(-52.8, 23.2, -48, 29),
	Walk02 = room(-51, 19, -48, 23.2),
	Fern = room(-upperU, 29, -54, 38.4),
	Suite03 = room(-54, 30.5, -46.6, upperV),
	Writing = room(-46.6, 40.6, -39, upperV),
	Bath03 = room(-54, 30.5, -49.6, 35.8),
	Walk03 = room(-49.6, 30.5, -46.6, 33.1),
	Reading = room(-36.5, 34, -28.5, upperV),
	Suite04 = room(-28.3, 34.4, -18.6, upperV),
	Bath04 = room(-23.2, 34.4, -18.6, 39.4),
	Walk04 = room(-21.8, 39.4, -18.6, 42.4),
	StudioA = room(-37, 27, -18.5, 32),
	Library = room(-18, 27, 18, upperV),
	StudioB = room(18.5, 27, 30, upperV),
	Primary = room(30, 27, upperU, upperV),
	Study = room(30, 27, 37.4, 31.4),
	DressingWest = room(37.4, 27, 42.5, 31.4),
	DressingEast = room(42.5, 27, 47.6, 31.4),
	BathPrimary = room(30, 34, 37.4, upperV),
	Sitting = room(48, 21.5, upperU, 31.5),
	-- The west partition sits between the walk and the room finishes.
	-- Its inside face sets out the vanity, bidet and privacy screen.
	ArrivalWC = room(westWalk + typical, 4, -27, 10),
	Coats = room(-27, 4, -24, 10),
	Laundry = room(-32.8, -13, -24, -4),
	Larder = room(24, 4, 28, 14),
	Prep = room(28, 4, 37, 14),
	DailyWC = room(26, 14, 33, 20),
	Wine = room(24, -10, 29.8, -4),
	PantryLink = room(29.8, -21, 32.2, -4),
	Daily = room(37, 10.2, upperU, 21.5),
	Garden = room(38, -10.2, upperU, 10.2),
	Salon = room(37, -25.5, upperU, -10.2),
	Dining = room(37, -upperV, upperU, -25.5),
	Plant = room(-59.6, -4, -54, 6),
	Gym = room(-59.6, -16.6, -47, -4),
	Change = room(-52, -23.8, -47, -16.6),
	SpaWC = room(-47, -23.8, -41, -16.6),
	Sauna = room(-32.3, -42, -28, -37.6, sauna),
	Bathhouse = room(-upperU, -upperV, -28, -25),
	Karaoke = room(-28, -33, -18.6, -25.4, quiet),
	Cinema = room(-28, -upperV, -18.6, -33, quiet),
	BarWC = room(-16, -31.4, -11.4, -26),
	Listening = room(-3, -upperV, 9.4, -35.2, quiet),
	Vestibule = room(4.6, -35.2, 9.4, -32.5),
	Bar = room(-3, -35.2, 9.4, -24),
	Hoist = room(hoist.u0, hoist.v0, hoist.u1, hoist.v1, hoist.ceiling),
	Pantry = room(29, -32, 37, -26.5),
})

export type Skin = "Oak" | "Walnut" | "Stone" | "Acoustic" | "Glass" | "Slatted"
export type Door = {
	name: string,
	centre: number,
	width: number,
	pocket: number,
	leaves: number,
	side: number,
	head: number,
	concealed: boolean,
	glazed: boolean,
	sound: string?,
}
export type Wall = {
	name: string,
	alongV: boolean,
	at: number,
	lo: number,
	hi: number,
	depth: number,
	base: number,
	top: number,
	skin: Skin,
	doors: { Door },
	startSlope: number,
	endSlope: number,
}
local walls: { Wall } = {}
local function wall(
	name: string,
	alongV: boolean,
	at: number,
	lo: number,
	hi: number,
	skin: Skin,
	doors: { Door }?,
	depth: number?,
	top: number?,
	startSlope: number?,
	endSlope: number?,
	base: number?
)
	local w: Wall = {
		name = name,
		alongV = alongV,
		at = at,
		lo = lo,
		hi = hi,
		skin = skin,
		doors = table.freeze(doors or {}),
		depth = depth or typical,
		top = top or ceiling,
		base = base or 0,
		startSlope = startSlope or 0,
		endSlope = endSlope or 0,
	}
	table.insert(walls, table.freeze(w))
end

-- The reservation includes an end stop beyond the fully parked stack.
local allowance = 0.15
local function opening(
	name: string,
	at: number,
	width: number,
	leaves: number,
	side: number,
	head: number,
	concealed: boolean?,
	glazed: boolean?,
	pocket: number?,
	sound: string?
): Door
	return table.freeze({
		name = name,
		centre = at,
		width = width,
		side = side,
		leaves = leaves,
		head = head,
		pocket = if leaves == 0 then 0 else pocket or width / leaves + allowance,
		concealed = concealed == true,
		glazed = glazed == true,
		sound = sound,
	})
end
local function arch(name: string, at: number, span: number): Door
	return opening(name, at, span, 0, 0, ceiling)
end
local function single(name: string, at: number, span: number, side: number, hidden: boolean?, pocket: number?): Door
	return opening(name, at, span, 1, side, 2.4, hidden, false, pocket)
end
local function pair(name: string, at: number): Door
	return opening(name, at, 2, 2, 0, Shell.doorHead)
end
local function stack(name: string, at: number, span: number, pocket: number, glazed: boolean): Door
	return opening(name, at, span, 4, 0, 4, false, glazed, pocket)
end

local r = rooms
local function westWing()
	local function suite(
		id: string,
		bedroom: Room,
		bath: Room,
		walk: Room,
		hand: number,
		entry: number,
		wc: number,
		closet: number,
		screen: number
	)
		local front = if hand == 1 then bedroom.v1 else bedroom.v0
		local side = if hand == 1 then bedroom.v0 else bedroom.v1
		local between = if hand == 1 then bath.v1 else bath.v0
		wall("Threshold" .. id, false, front, -faceU, bedroom.u1 + half, "Oak", { pair("Bedroom" .. id, entry) })
		wall(
			"Outer" .. id,
			false,
			side,
			-faceU,
			if hand == 1 then bedroom.u1 + half else r.Fern.u1,
			if hand == 1 then "Oak" else "Glass",
			if hand == 1 then nil else { opening("FernStudy", -58.38, 1.8, 1, 1, Shell.doorHead, false, true) }
		)
		wall("East" .. id, true, bedroom.u1, bedroom.v0 + half, bedroom.v1 - half, "Oak")
		wall(
			"Basin" .. id,
			true,
			bath.u0,
			bath.v0 + half,
			bath.v1 - half,
			"Stone",
			{ single("Bath" .. id, wc, 1.2, -hand) }
		)
		wall(
			"Dressing" .. id,
			true,
			walk.u0,
			walk.v0 + half,
			walk.v1 - half,
			"Walnut",
			{ single("Wardrobe" .. id, closet, 1.2, -hand) }
		)
		wall("Wet" .. id, false, between, bath.u0 - half, bath.u1 - half, "Stone")
		wall("Return" .. id, false, screen, bath.u0 + half, -50.2, "Stone")
	end
	suite("01", r.Suite01, r.Bath01, r.Walk01, 1, -53.5, 10.5, 14.2, 9.35)
	suite("02", r.Suite02, r.Bath02, r.Walk02, -1, -54.8, 24.5, 20.8, 25.65)
	-- Return to the diagonal reveal above the exterior study; stop on the
	-- north glass on either side of the writing bay, well outside A4.
	local three, bath, walk = r.Suite03, r.Bath03, r.Walk03
	wall("FernCourt", true, three.u0, r.Fern.v0 + half, diagonal + three.u0, "Oak", nil, nil, nil, nil, 1)
	wall("BathBack", false, r.Fern.v0, r.Fern.u1, r.Bath02.u1 + half, "Stone")
	wall("Plumbing", false, three.v0, three.u0 + half, three.u1 + half, "Walnut")
	wall("Threshold03", true, three.u1, three.v0 + half, r.Writing.v0 - half, "Oak", { pair("Bedroom03", 36) })
	wall("WritingBay", false, r.Writing.v0, three.u1 - half, r.Writing.u1 + half, "Oak")
	wall("WritingEnd", true, r.Writing.u1, r.Writing.v0 + half, faceV, "Oak")
	wall("Wet03", false, bath.v1, bath.u0 + half, bath.u1 + half, "Stone")
	wall("Basin03", true, bath.u1, bath.v0 + half, bath.v1 - half, "Stone", { single("Bath03", 35.05, 1.1, -1) })
	wall("Return03", false, 34.2, -51.65, bath.u1 - half, "Stone")
	wall(
		"Dressing03",
		false,
		walk.v1,
		walk.u0 + half,
		walk.u1 - half,
		"Walnut",
		{ single("Wardrobe03", -48.8, 1.2, 1) }
	)
	local four, wc, closet = r.Suite04, r.Bath04, r.Walk04
	wall("ReadingEnd", false, r.Reading.v0, r.Reading.u0 - half, r.Reading.u1 - half, "Oak")
	wall("ReadingSide", true, r.Reading.u0, r.Reading.v0 + half, faceV, "Oak", { arch("Snug", 40, 2) })
	wall(
		"SharedSpine",
		true,
		(four.u0 + r.Reading.u1) / 2,
		r.Reading.v0 - half,
		faceV,
		"Walnut",
		nil,
		four.u0 - r.Reading.u1 + typical
	)
	wall("Threshold04", false, four.v0, four.u0 + half, four.u1 + half, "Oak", { pair("Bedroom04", -25.5) })
	wall("East04", true, four.u1, four.v0 + half, faceV, "Oak")
	wall("Basin04", true, wc.u0, wc.v0 + half, wc.v1 - half, "Stone", { single("Bath04", 38.35, 1.2, -1) })
	wall("Wet04", false, wc.v1, wc.u0 - half, wc.u1 - half, "Stone")
	wall("Return04", false, 37.42, wc.u0 + half, -20.65, "Stone")
	wall("WalkIn04", true, closet.u0, closet.v0 + half, closet.v1 - half, "Walnut")
	wall(
		"Dressing04",
		false,
		closet.v1,
		closet.u0 - half,
		closet.u1 - half,
		"Walnut",
		{ single("Wardrobe04", -20.95, 1.2, 1) }
	)
end

local function north()
	local a, b = r.StudioA, r.StudioB
	wall("Ink", false, a.v0, a.u0 - half, a.u1 + half, "Oak", { pair("StudioA", -24) })
	wall("InkRear", false, a.v1, a.u0 - half, a.u1 + half, "Oak")
	wall("InkWest", true, a.u0, a.v0 + half, a.v1 - half, "Oak")
	wall("InkEast", true, a.u1, a.v0 + half, a.v1 - half, "Oak")
	wall("Drawing", false, b.v0, b.u0 - half, b.u1 - half, "Oak", { pair("StudioB", 23) })
	wall("DrawingWest", true, b.u0, b.v0 + half, faceV, "Oak")
	wall("DrawingEast", true, b.u1, b.v0 - half, faceV, "Oak")
	local bath, study, west, east, sitting = r.BathPrimary, r.Study, r.DressingWest, r.DressingEast, r.Sitting
	wall(
		"StudyFront",
		false,
		study.v0,
		study.u0 + half,
		sitting.u0 + half,
		"Walnut",
		{ single("StudyOuter", 33, 1.3, 1) }
	)
	wall("StudyRear", false, study.v1, study.u0 + half, east.u1 + half, "Walnut", {
		single("StudyInner", 33, 1.3, 1),
		single("DressingWest", 39.75, 1.2, 1),
		single("DressingEast", 44.85, 1.2, 1),
	})
	wall("StudySide", true, study.u1, study.v0 + half, study.v1 - half, "Walnut")
	wall("Clothes", true, west.u1, west.v0 + half, west.v1 - half, "Walnut")
	wall("Linen", true, east.u1, east.v0 + half, east.v1 - half, "Walnut")
	wall("PrimaryWet", false, bath.v0, bath.u0 + half, bath.u1 + half, "Stone", { pair("PrimaryBath", 33) })
	wall("PrimaryEast", true, bath.u1, bath.v0 + half, faceV, "Stone")
	wall("PrimaryReturn", false, 37.4, bath.u0 + half, 35.35, "Stone")
	wall("SittingWest", true, sitting.u0, sitting.v0 + half, study.v0 - half, "Oak")
	wall("PrimaryEntry", false, sitting.v0, sitting.u0 - half, faceU, "Oak", { pair("Primary", 54) })
	wall("Hearth", false, sitting.v1, east.u1 + half, faceU, "Walnut", { pair("Bedchamber", 55.3) })
end

local function hall()
	local arrival, laundry, coats = r.ArrivalWC, r.Laundry, r.Coats
	wall("WestArrival", false, arrival.v0, westWalk, arrival.u1 + half, "Oak", { single("WC1", -29.6, 1.2, 1) })
	wall("WestLinen", false, arrival.v1, westWalk, arrival.u1 + half, "Oak")
	wall("ArrivalWest", true, westWalk + half, arrival.v0 + half, arrival.v1 - half, "Oak")
	wall("ArrivalEast", true, arrival.u1, arrival.v0 + half, arrival.v1 - half, "Oak")
	wall("ArrivalReturn", false, 7.6, arrival.u0, -29.15, "Stone")
	wall("CoatBack", false, (coats.v0 + coats.v1) / 2, coats.u0 + half, coats.u1, "Walnut")
	wall(
		"LaundryEnd",
		true,
		laundry.u0,
		laundry.v0 + half,
		laundry.v1 - half,
		"Oak",
		{ single("Laundry", -9, 1.4, -1) }
	)
	wall("LaundryNorth", false, laundry.v1, laundry.u0 - half, laundry.u1, "Oak")
	wall("LaundrySouth", false, laundry.v0, laundry.u0 - half, -21, "Oak", nil, nil, nil, nil, -1)
	local p, l, wc = r.Prep, r.Larder, r.DailyWC
	wall("PrepSouth", false, p.v0, l.u0, p.u1 + half, "Oak", { single("Produce", 31, 1.5, 1, true) })
	wall("PrepEast", true, p.u1, p.v0 + half, p.v1 - half, "Oak")
	wall("Larder", true, p.u0, p.v0 + half, p.v1 - half, "Oak", { arch("LarderOpening", 12.4, 1.9) })
	wall("PrepNorth", false, p.v1, 20, p.u1 + half, "Oak", { single("Cook", 35.5, 1.5, -1) }, nil, nil, -1)
	wall("DailyFront", true, wc.u1, wc.v0 + half, wc.v1 - half, "Oak", { single("WC2", 16, 1.2, 1) })
	wall("DailyBack", true, wc.u0, wc.v0 + half, wc.v1 - half, "Oak")
	wall("DailyEnd", false, wc.v1, wc.u0 - half, wc.u1 + half, "Oak")
	wall("DailyReturn", false, 17.95, wc.u0 + half, 31, "Stone")
	local wine, link = r.Wine, r.PantryLink
	wall(
		"WineFront",
		false,
		wine.v0,
		wine.u0,
		wine.u1 - half,
		"Glass",
		{ opening("Wine", 27, 1.8, 2, 0, Shell.doorHead, false, true) }
	)
	wall("PassageNorth", false, link.v1, wine.u0, 33.4, "Walnut", { single("PantryCrossing", 31, 1.5, 1, true) })
	wall("PassageSouth", false, link.v0, 28.6, 33.4, "Walnut", { single("PantryCarry", 31, 1.5, 1, true) })
	wall("PassageEast", true, link.u1, link.v0 + half, link.v1 - half, "Oak")
	wall("PassageWest", true, link.u0, link.v0 + half, link.v1 - half, "Walnut")
end

local function east()
	local garden = r.Garden
	local function threshold(id: string, station: number)
		wall(id .. "Track", false, station, 50.15, 58.5, "Oak", { stack(id, 54.5, 5, 1.4, true) })
		wall(id .. "View", false, station, 58.5, faceU, "Glass", nil, thin)
	end
	threshold("Breakfast", garden.v1)
	threshold("Salon", garden.v0)
	local pantry, dining = r.Pantry, r.Dining
	wall("Plating", false, dining.v1, dining.u0 - half, faceU, "Oak", { stack("Dining", 48, 5.4, 1.6, false) })
	wall("DiningWest", true, dining.u0, -faceV, dining.v1 - half, "Oak", {
		stack("Dinner", -36, 4.2, 1.25, false),
		single("Serve", -29.4, 1.5, -1, true, 1.7),
	})
	wall("ServiceNorth", false, pantry.v1, 18.8, pantry.u1 - half, "Walnut", { single("Pantry", 31, 1.5, 1, true) })
	wall("ServiceSouth", false, pantry.v1 - 2.6, 18.8, pantry.u0 - half, "Walnut")
	wall("PantrySouth", false, pantry.v0, pantry.u0 - half, pantry.u1 - half, "Oak")
	wall(
		"PantryWest",
		true,
		pantry.u0,
		pantry.v0 + half,
		pantry.v1 - half,
		"Walnut",
		{ single("Replenish", -27.8, 1.4, -1, true) }
	)
	local reading = Upper.reading
	wall("ReadingRoom", false, reading.v, -reading.half, reading.half, "Glass", {
		opening("UpperReading", 0, reading.clear, 2, 0, reading.height, false, true),
	}, reading.depth, Upper.roof, nil, nil, Upper.level)
end

local function west()
	local plant, gym, spa, change = r.Plant, r.Gym, r.SpaWC, r.Change
	wall(
		"Equipment",
		true,
		plant.u1,
		plant.v0 + half,
		plant.v1 - half,
		"Walnut",
		{ opening("Plant", 0, 2, 2, 0, Shell.doorHead, true) }
	)
	wall("Supplies", false, 3, plant.u0, plant.u1 - half, "Walnut", { arch("Maintenance", -56, 2) })
	wall("GymBack", false, gym.v1, -faceU, plant.u1, "Stone")
	wall(
		"Training",
		false,
		gym.v1,
		plant.u1,
		gym.u1,
		"Glass",
		{ opening("Gym", -50, 2.2, 2, 0, Shell.doorHead, false, true) }
	)
	local glassAt = -37.2
	wall("PoolEntrance", false, gym.v1, gym.u1, glassAt + thin / 2, "Glass", { stack("Spa", -40.6, 4, 1.15, true) })
	local high = Shell.byId.W01
	wall("PoolView", true, glassAt, high.v1, gym.v1 - half, "Glass", nil, thin)
	wall("PoolReturn", true, glassAt, r.Bathhouse.v1, high.v1, "Glass", nil, thin, high.ceiling)
	-- Put the full four-centimetre corner on the wet side. The coping
	-- shoulder and the ring then both retain their clear widths.
	local corner = r.Bathhouse.v1 - thin / 4
	wall("PoolCorner", false, corner, glassAt - thin / 2, high.u1, "Glass", nil, thin / 2, high.ceiling)
	wall("PoolEnd", false, corner, high.u1, r.Bathhouse.u1, "Glass", nil, thin / 2)
	wall("TrainingEast", true, gym.u1, gym.v0 + half, gym.v1 - half, "Stone")
	wall("Shoulder", false, gym.v0 - 2, -faceU, change.u0 - half, "Stone")
	wall("RinseWest", true, change.u0, change.v0 + half, change.v1 - half, "Stone")
	wall("RinseEast", true, change.u1, change.v0 + half, change.v1 - half, "Stone")
	wall("ChangeNorth", false, change.v1, change.u0 - half, spa.u1 + half, "Stone")
	wall(
		"ChangeSouth",
		false,
		change.v0,
		change.u0 - half,
		spa.u1 + half,
		"Stone",
		{ single("Changing", -49.5, 1.4, 1) }
	)
	wall("SpaEntrance", true, spa.u1, spa.v0 + half, spa.v1 - half, "Stone", { single("WC4", -19.3, 1.4, 1) })
	wall("SpaReturn", true, -43.85, -21.55, spa.v1 - half, "Stone")
	local bath = r.Sauna
	wall("SaunaRear", false, bath.v0, bath.u0, bath.u1, "Walnut", nil, typical, sauna)
	wall("SaunaWest", true, bath.u0 + half, bath.v0 + half, bath.v1 - half, "Walnut", nil, typical, sauna)
	wall(
		"SaunaFront",
		false,
		bath.v1,
		bath.u0,
		bath.u1,
		"Walnut",
		{ opening("Sauna", -30.7, 1.4, 1, 1, 2.2, false, true) },
		typical,
		sauna
	)
end

local function south()
	local k, c, wc = r.Karaoke, r.Cinema, r.BarWC
	local h, bar, vest, music = r.Hoist, r.Bar, r.Vestibule, r.Listening
	wall("SoundBarrier", true, c.u0 + seal, -faceV, r.Bathhouse.v1, "Acoustic", nil, acoustic)
	wall("KaraokeNorth", false, k.v1, k.u0 + acoustic, k.u1 + seal, "Acoustic", nil, acoustic)
	wall("Screening", false, k.v0, k.u0 + acoustic, k.u1 - seal, "Acoustic", nil, acoustic)
	wall("SoundLobby", true, c.u1, -faceV, k.v1 - seal, "Acoustic", {
		opening("Cinema", -35.7, 2.2, 2, 0, Shell.doorHead, false, false, 1.3, Sound.Cinema),
		opening("Noraebang", -28.1, 2, 2, 0, Shell.doorHead, false, false, 1.2, Sound.Karaoke),
	}, acoustic)
	wall("PowderSouth", false, wc.v0, wc.u0 - half, wc.u1 + half, "Walnut")
	wall("PowderNorth", false, wc.v1, wc.u0 - half, wc.u1 + half, "Walnut")
	wall("PowderWest", true, wc.u0, wc.v0 + half, wc.v1 - half, "Walnut")
	wall(
		"PowderEast",
		true,
		wc.u1,
		wc.v0 + half,
		wc.v1 - half,
		"Walnut",
		{ single("WC3", -29.05, 1.3, -1, false, 1.5) }
	)
	wall("PowderReturn", false, -28.2, -13.3, wc.u1 - half, "Stone")
	wall("PowderScreen", true, -9.1, -30.55, h.v0 - half, "Slatted")
	-- Rebate the outside corner to the hoist reserve. The gallery is
	-- six metres clear right up to the art wall.
	wall("HoistNorth", false, h.v1 - half, h.u0 - half, h.u1, "Oak")
	wall("HoistReturn", true, h.u1 - half / 2, bar.v1 + half, h.v1 - typical, "Oak", nil, half)
	wall("HoistWest", true, h.u0, h.v0 + half, h.v1 - typical, "Oak")
	wall(
		"HoistSouth",
		false,
		h.v0,
		h.u0 - half,
		h.u1 - half,
		"Walnut",
		{ opening("Receiving", -5.5, Shell.doorMin, 2, 0, Shell.doorHead, true) }
	)
	wall("ArtWall", false, bar.v1, bar.u0 + half, bar.u1 + half, "Walnut", { pair("Lounge", 6.9) })
	wall("LoungeWest", true, bar.u0, music.v1 + seal, bar.v1 + half, "Walnut", { single("Records", -29.32, 1.8, -1) })
	wall("LoungeEast", true, bar.u1, music.v1 + seal, bar.v1 - half, "Walnut", { arch("Piano", -25.55, 2) })
	wall("LobbyScreen", false, -27, 1, bar.u1 - half, "Walnut")
	wall("HiddenEntry", false, vest.v1, vest.u0 - half, vest.u1 - half, "Walnut", {
		opening("Concealed", 5.5, 1.2, 1, 1, 2.4, true, false, 1.4, Sound.Listening),
	})
	wall("Buffer", true, vest.u0, music.v1 + seal, vest.v1 - half, "Acoustic")
	wall("ListeningNorth", false, music.v1, music.u0 - seal, music.u1 + seal, "Acoustic", {
		opening("Listening", 7.1, 1.8, 2, 0, Shell.doorHead, false, false, 1.05, Sound.Listening),
	}, acoustic)
	wall("ListeningWest", true, music.u0, -faceV, music.v1 - seal, "Acoustic", nil, acoustic)
	wall("ListeningEast", true, music.u1, -faceV, music.v1 - seal, "Acoustic", nil, acoustic)
end

westWing()
north()
hall()
east()
west()
south()

local function recess(d: Door): (number, number)
	local clear = d.width / 2
	return d.centre - clear - (if d.side > 0 then 0 else d.pocket),
		d.centre + clear + (if d.side < 0 then 0 else d.pocket)
end

return table.freeze({
	walls = table.freeze(walls),
	sound = Sound,
	rooms = rooms,
	ring = table.freeze(ring),
	ringWidth = ringWidth,
	recess = recess,
	faceU = faceU,
	faceV = faceV,
	typical = typical,
})
