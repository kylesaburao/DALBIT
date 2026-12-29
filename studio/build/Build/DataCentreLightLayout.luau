--!strict
-- GUST.blend area sources in upper-tower metres. Invisible emitting faces
-- reproduce broad pools independently of the visible slats and open grates.
local A = require("./DataCentreLayout")
local Rooms = require("./DataCentreKitRooms")
local Suspension = require("./DataCentreKitSuspension")
local Deck = require("./DataCentreDeckLayout")
local TOP = A.walkwayLevels.top
local Preset =
	table.freeze({ hall = "Soffit", wash = "LobbyCeiling", task = "Trough", dock = "CaseGlow", globe = "Lamp" })
local Name = table.freeze({
	day = "Daylight",
	machine = "MachinePool",
	bench = "EngineeringWash",
	aisle = "Inspection",
	stair = "FlightWash",
	under = "WalkEdge",
	canopy = "CanopyWash",
	room = "WarmCove",
	lift = "Approach",
})
local Fixture =
	table.freeze({ Hanji = "Hanji", Opal = "Opal", TaskLight = "TaskLight", TaskStrip = "TaskStrip", Cove = "Cove" })

-- Local dimmer fractions and maximum throws in metres. The high array
-- reaches the machine floor. Each lower wash falls away just past its
-- work surface so adjacent aisles and pendants retain separate pools.
export type Trim = { gain: number, reach: number }
local function trim(gain: number, reach: number): Trim
	return table.freeze({ gain = gain, reach = reach })
end
local lantern = trim(0.45, 1.8)
local Output: { [string]: Trim } = table.freeze({
	[Name.day] = trim(0.64, 14.4),
	[Name.machine] = trim(0.52, 5.7),
	[Name.bench] = trim(0.44, 4.8),
	[Name.aisle] = trim(0.46, 5.4),
	[Name.under] = trim(0.36, 5.7),
	[Name.stair] = trim(0.72, 10.8),
	[Name.lift] = trim(0.55, 4.8),
	[Name.canopy] = trim(0.30, 4.5),
	[Name.room] = trim(0.38, 4.8),
	[Fixture.Hanji] = lantern,
	[Fixture.Opal] = lantern,
	[Fixture.TaskLight] = trim(0.50, 2.4),
	[Fixture.TaskStrip] = trim(0.60, 1.5),
	[Fixture.Cove] = trim(0.55, 3.6),
})
export type Face = {
	name: string,
	u: number,
	v: number,
	h: number,
	width: number,
	depth: number,
	preset: string,
	cool: boolean,
}
type Rect = Deck.Rect

-- Rows are ordered by V then U. One narrow inspection source covers
-- adjacent runs and the cross aisle between them. Split at the centre
-- bank to preserve the gaps around the core, stair and engineering area.
local function banks(): { Rect }
	local strips: { Rect } = {}
	for _, r in A.rows do
		local last = strips[#strips]
		local depth = r[4] - r[2]
		if last ~= nil and last[2] == r[4] and math.sign(last[1] + last[3]) == math.sign(r[1] + r[3]) then
			last[3] = r[3]
		else
			table.insert(strips, { r[1], r[4], r[3], r[4] + depth })
		end
	end
	return strips
end

local function build(apron: Rect): { Face }
	local faces: { Face } = {}
	local function add(
		name: string,
		u: number,
		v: number,
		h: number,
		w: number,
		d: number,
		preset: string,
		cool: boolean
	)
		table.insert(faces, { name = name, u = u, v = v, h = h, width = w, depth = d, preset = preset, cool = cool })
	end
	local function pool(name: string, rect: Rect, h: number, cool: boolean)
		add(
			name,
			(rect[1] + rect[3]) / 2,
			(rect[2] + rect[4]) / 2,
			h,
			rect[3] - rect[1],
			rect[4] - rect[2],
			Preset.wash,
			cool
		)
	end
	-- Daylight and Machine pool arrays from the full hall scene.
	for u = -50, 50, 20 do
		for v = -36, 36, 18 do
			add(Name.day, u, v, 13.35, 14, 13, Preset.hall, true)
		end
	end
	for u = -24, 24, 16 do
		add(Name.machine, u, A.gallery_origin[2], 4.04, 8, 2.9, Preset.wash, true)
	end
	for _, r in A.engineering do
		pool(Name.bench, r, 3.92, false)
	end
	-- Inspection wash across runs on a common pitch. Keep the light
	-- below suspended steel, above the feeds, and clear of the core.
	local inspection = (A.heights.rows[2] + A.walkwayLevels.lowest) / 2
	for _, r in banks() do
		pool(Name.aisle, r, inspection, true)
	end
	for _, r in A.walkwayDecks do
		local w, d = r[3] - r[1], r[4] - r[2]
		-- Short infill and approach pieces share the adjoining pool.
		if math.min(w, d) >= A.walkwayLevels.net then
			local along = w > d
			add(
				Name.under,
				if along then (r[1] + r[3]) / 2 else r[1],
				if along then r[2] else (r[2] + r[4]) / 2,
				A.walkwayLevels.lowest,
				if along then w else 0.1,
				if along then 0.1 else d,
				Preset.wash,
				true
			)
		end
	end
	local head = Rooms.Canopy
	for _, i in { 1, 3 } do
		local u, foot = A.landing[i], A.stairs[i]
		add(
			Name.stair,
			(u + foot) / 2,
			(A.stairs[2] + A.stairs[4]) / 2,
			TOP + head,
			math.abs(u - foot),
			A.stairs[4] - A.stairs[2],
			Preset.hall,
			true
		)
	end
	for _, h in { 0, TOP } do
		pool(Name.lift, apron, h + head, false)
	end
	pool(Name.lift, A.bridges[1], TOP + head, false)
	for _, c in A.cafes do
		local r = Deck.bounds(c.footprint)
		local inset = Rooms.CanopyInset
		pool(Name.canopy, { r[1] + inset, r[2] + inset, r[3] - inset, r[4] - inset }, TOP + head - 0.13, false)
	end
	-- Keep the emitter within the straight section of the elliptical
	-- lining and below the timber rafts, clear of the glazed corners.
	local ceiling = A.heights.room[2] - Rooms.Roof - Suspension.LiningDrop
	local raftDrop = 0.2
	add(
		Name.room,
		A.gallery_origin[1],
		A.gallery_origin[2],
		ceiling - raftDrop,
		Suspension.LiningWidth * Suspension.Stretch,
		Suspension.LiningLength - 2 * Suspension.LiningRadius,
		Preset.wash,
		false
	)
	return faces
end
return table.freeze({ build = build, Name = Name, Preset = Preset, Fixture = Fixture, Output = Output })
