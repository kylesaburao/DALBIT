--!strict
-- Ground schedule in upper GUST metres. The structural oak is the grouted
-- bed. All inlays, boards, stone and thresholds finish on Floors.top.
-- Pass a surveyed studio footprint to compare both sides of its floor joint.
local Floors = require("./ResidenceFloorsPlan")
local Rooms = require("./ResidenceRooms")
local Layout = require("./ResidenceLayout")
local Structure = require("./Residence93StructurePlan")
local Plan = require("./Residence93Plan")
local Cut = require("./Residence93FinishesCut")

type Path = Cut.Path
type Rect = Layout.Reserve
type Lay = (string, Path, number?, string?) -> ()
-- Keep every cut in the schedule for the survey and tone indices. An intact
-- repeated profile shares its three cuts as the pattern for a single die.
export type Panel = { part: Cut.Part, stock: string, index: number, pattern: { Cut.Part }? }
export type Schedule = { [string]: { Panel } }
type State = { masks: { Cut.Mask }, groups: Schedule, patterns: { [string]: { Cut.Part } } }
local rect, inside, box = Floors.rect, Floors.inside, Cut.rect
local R, S = Plan.rooms, Floors.stock
local OUTLINE = Cut.offset(Rooms.innerGlass, Rooms.wall)
local EXTENT = Cut.bounds(OUTLINE)
local JOINT = Floors.joint
local STRING = JOINT * 4 -- brass string between the solid frame and its field
local BORDER = Floors.stave
local OVERSIZE = Floors.stave * 2
local STOCK = table.freeze({
	chevron = "FrenchChevron",
	mosaic = "Mosaic",
	chip = "StoneChip",
	gravel = "Aggregate",
	stone = "Limestone",
	primary = "Marquetry",
	dark = "DarkHerringbone",
	spa = "HonedStone",
	grill = "TimberMat",
	cinema = "FittedCarpet",
	karaoke = "PlushCarpet",
	carpet = "AcousticPile",
	binding = "CarpetBinding",
	slat = "SaunaDuckboard",
	pier = "Collar",
	pierEdge = "CollarEdging",
	pierKey = "Keystone",
})
local NAME = table.freeze({
	ring = "Ring",
	axis = "Gallery",
	threshold = "Thresholds",
	piers = "Piers",
	dining = "Dining",
	salon = "Salon",
	fern = "Fern",
})

-- Cut.clip keeps the original points in order and creates a new point at
-- each intersection. A trimmed quadrilateral can still have four corners.
local function intact(source: Path, cut: Path): boolean
	if #source ~= #cut then
		return false
	end
	for i, point in source do
		if point ~= cut[i] then
			return false
		end
	end
	return true
end

local function field(state: State, name: string, region: Path): Lay
	local trim = Cut.claim(state.masks, OUTLINE, region)
	local list = state.groups[name] or {}
	state.groups[name] = list
	local index = #list
	return function(stock, path, yaw, key)
		index += 1
		local inlay = stock == S.String or stock == STOCK.pierEdge or stock == STOCK.binding
		local cuts = trim(path)
		for _, cut in cuts do
			local parts = Cut.parts(cut, yaw or 0, inlay)
			local pattern: { Cut.Part }? = nil
			if key ~= nil and #cuts == 1 and intact(path, cut) and #parts == 3 and parts[1].hand == 0 then
				local template = state.patterns[key] or parts
				state.patterns[key] = template
				pattern = template
			end
			for _, part in parts do
				table.insert(list, { stock = stock, part = part, index = index, pattern = pattern })
			end
		end
	end
end

-- Carry the upright floor borders around the four glazed chamfers. The
-- diagonal boards own both mitres and the room courses butt their inner edge.
local function chamfers(state: State)
	local edge = Cut.offset(OUTLINE, BORDER)
	local stringer = Cut.offset(OUTLINE, BORDER + STRING)
	for i = 2, #OUTLINE, 2 do
		local j = i % #OUTLINE + 1
		local a, b = OUTLINE[i], OUTLINE[j]
		local yaw = math.deg(math.atan2(b[2] - a[2], b[1] - a[1]))
		local lay = field(state, "Chamfers", { a, b, stringer[j], stringer[i] })
		lay(if i == #OUTLINE then S.Slate else S.Border, { a, b, edge[j], edge[i] }, yaw)
		lay(S.String, { edge[i], edge[j], stringer[j], stringer[i] }, yaw)
	end
end

local function planks(lay: Lay, r: Rect, stock: string, width: number, alongV: boolean)
	local span = if alongV then r.u1 - r.u0 else r.v1 - r.v0
	local run = if alongV then r.v1 - r.v0 else r.u1 - r.u0
	local count = math.max(1, math.round(span / width))
	local lengths = math.ceil(run / Floors.splice)
	local function plank(a: number, b: number, c: number, d: number)
		local board = if alongV
			then rect(r.u0 + c, r.v0 + a, r.u0 + d, r.v0 + b)
			else rect(r.u0 + a, r.v0 + c, r.u0 + b, r.v0 + d)
		lay(stock, box(inside(board, JOINT / 2)), if alongV then 90 else 0)
	end
	for i = 1, count do
		local c, d = span * (i - 1) / count, span * i / count
		local start = 0
		for j = 1, lengths do
			local finish = if j == lengths then run else run * (j + (i % 3 - 1) / 3) / lengths
			plank(start, finish, c, d)
			start = finish
		end
	end
end

-- Carry the grain through each return and bisect the corners. The four
-- mitres share the exact same inner rectangle as the adjacent field.
local function frame(lay: Lay, r: Rect, width: number, stock: string): Rect
	local core = inside(r, width)
	local outer, inner = box(r), box(core)
	for i, point in outer do
		local j = i % #outer + 1
		lay(stock, { point, outer[j], inner[j], inner[i] }, if i % 2 == 0 then 90 else 0)
	end
	return core
end

local function edged(lay: Lay, r: Rect): Rect
	return frame(lay, frame(lay, r, BORDER, S.Border), STRING, S.String)
end

-- Continue the same interlock around each bend of the ring. Pad the
-- bounding box to full staves, then cut the perimeter back to its mitres.
local function parquet(lay: Lay, r: Rect, stock: string, pitch: number)
	local function edge(x: number): number
		return math.floor(x / pitch) * pitch
	end
	local staves: { Floors.Piece } = {}
	Floors.weave(staves, rect(edge(r.u0), edge(r.v0), -edge(-r.u1), -edge(-r.v1)), stock, pitch)
	local outline = box(r)
	for _, p in staves do
		local clipped = Cut.clip(box(p), outline)
		if #clipped > 0 then
			lay(stock, clipped, if p.alongV then 90 else 0)
		end
	end
end

local function grid(lay: Lay, r: Rect, w: number, d: number, stock: string)
	local cols, rows = math.ceil((r.u1 - r.u0) / w), math.ceil((r.v1 - r.v0) / d)
	local du, dv = (r.u1 - r.u0) / cols, (r.v1 - r.v0) / rows
	-- Break the long joints of limestone and wet deck courses. The short
	-- starter and closer are a matched half slab, never a narrow infill.
	for j = 1, rows do
		local stagger = (stock == STOCK.spa or stock == STOCK.stone) and j % 2 == 0
		local offset = if stagger then du / 2 else 0
		for i = 1, cols + (if stagger then 1 else 0) do
			local a = math.max(r.u0, r.u0 + du * (i - 1) - offset)
			local b = math.min(r.u1, r.u0 + du * i - offset)
			local tile = rect(a, r.v0 + dv * (j - 1), b, r.v0 + dv * j)
			lay(stock, box(inside(tile, JOINT / 2)))
		end
	end
end

-- Each chip is a separate tessera. The side courses butt the two full ends.
local function mosaic(lay: Lay, r: Rect)
	local a = frame(lay, r, BORDER / 2, S.Slate)
	local b = inside(a, BORDER / 2)
	local function edge(p: Rect, along: boolean)
		local count = math.round((if along then p.v1 - p.v0 else p.u1 - p.u0) / (BORDER / 2))
		for i = 1, count do
			local x, y = (i - 1) / count, i / count
			local u, v = p.u1 - p.u0, p.v1 - p.v0
			local tile = if along
				then rect(p.u0, p.v0 + v * x, p.u1, p.v0 + v * y)
				else rect(p.u0 + u * x, p.v0, p.u0 + u * y, p.v1)
			local stock = if i % 4 == 0 then STOCK.chip elseif i % 2 == 0 then S.Slate else STOCK.mosaic
			lay(stock, box(inside(tile, JOINT / 2)))
		end
	end
	edge(rect(a.u0, a.v0, a.u1, b.v0), false)
	edge(rect(a.u0, b.v1, a.u1, a.v1), false)
	edge(rect(a.u0, b.v0, b.u0, b.v1), true)
	edge(rect(b.u1, b.v0, a.u1, b.v1), true)
	grid(lay, frame(lay, b, STRING, S.Slate), 1.8, 1.2, STOCK.stone)
end

-- Diagonal run of the dining rug and table. Alternate U- and V-grain ends
-- on the same 45-degree line, with half a joint along the mitred cuts.
local function chevron(lay: Lay, fieldRect: Rect)
	local r = edged(lay, fieldRect)
	local length = Floors.stave * Floors.length
	local bound = box(r)
	local first = math.floor((r.u0 - r.v1) / length)
	local last = math.ceil((r.u1 - r.v0) / length)
	local gap = JOINT / math.sqrt(2)
	for i = first, last - 1 do
		local across = i % 2 == 0
		local yaw = if across then 0 else 90
		local key = `{STOCK.chevron}/{yaw}`
		local lo, hi = if across then r.v0 else r.u0, if across then r.v1 else r.u1
		local function point(t: number, sign: number): { number }
			local run = (i + (1 + sign) / 2) * length - gap * sign
			return if across then { t + run, t } else { t, t - run }
		end
		for j = math.floor(lo / Floors.stave), math.ceil(hi / Floors.stave) - 1 do
			local a, b = j * Floors.stave + JOINT / 2, (j + 1) * Floors.stave - JOINT / 2
			local stave = { point(a, -1), point(a, 1), point(b, 1), point(b, -1) }
			local clipped = Cut.clip(stave, bound)
			if #clipped > 0 then
				lay(STOCK.chevron, clipped, yaw, if intact(stave, clipped) then key else nil)
			end
		end
	end
end

-- The ring separates two bays. Mitre a single border on each side of
-- the walk before the threshold and pier masks cut into the boards.
local function salonBay(lay: Lay, rim: Path, inset: number)
	local core = Cut.offset(rim, inset)
	local stations: { number } = {}
	for i, p in rim do
		local j = i % #rim + 1
		local q = rim[j]
		lay(S.Border, { p, q, core[j], core[i] }, math.deg(math.atan2(q[2] - p[2], q[1] - p[1])))
		table.insert(stations, core[i][2])
	end

	-- Set a joint at each turn of the ring. Between turns a full course
	-- has a straight cut at either end even in the concave eastern bay.
	table.sort(stations)
	local r = Cut.bounds(core)
	for i = 2, #stations do
		local a, b = stations[i - 1], stations[i]
		local count = math.round((b - a) / Floors.board)
		for j = 1, count do
			local lo, hi = a + (b - a) * (j - 1) / count, a + (b - a) * j / count
			local course = rect(r.u0, lo + JOINT / 2, r.u1, hi - JOINT / 2)
			lay(S.Oak, Cut.clip(core, box(course)))
		end
	end
end

local function salon(state: State, r: Rect)
	local bounds = box(r)
	local lay = field(state, NAME.salon, bounds)
	local half = Plan.ringWidth / 2
	local west = Cut.clip(Cut.offset(Plan.ring, -half), bounds)
	local east = Cut.clip(Cut.offset(Plan.ring, half), bounds)
	-- Both clips enclose the west side. Close the outer ring edge against
	-- the reveal instead, reversing the winding of that bay.
	for _, p in east do
		if p[1] == r.u0 then
			p[1] = r.u1
		end
	end
	salonBay(lay, west, -BORDER)
	salonBay(lay, east, BORDER)
end

-- Circumscribe each plinth. Radial staves and brass strings sit flush with
-- the surrounding boards. The hall itself retains every original surface.
local SIDES = 32 -- matching mitred sockets at the plinth and head
local function socket(pier: Layout.Pier, r: number): Path
	local step = math.pi * 2 / SIDES
	local radius = r / math.cos(step / 2)
	local path: Path = {}
	for i = 1, SIDES do
		local a = (i - 0.5) * step
		table.insert(path, { pier.u + radius * math.cos(a), pier.v + radius * math.sin(a) })
	end
	return path
end

local function piers(state: State, l: Layout.Layout)
	for _, pier in l.Piers do
		if math.abs(pier.u) < l.Hall[3][1] and math.abs(pier.v) < l.Hall[5][2] then
			continue
		end
		local outer = socket(pier, pier.r + BORDER + 2 * STRING)
		local lay = field(state, NAME.piers, outer)
		local inner = socket(pier, pier.r)
		local function band(nextRing: Path, stock: string)
			-- The two stone finishes alternate on the same sector profile.
			local profile = `{stock}/{pier.r}`
			for i = 1, SIDES do
				local j = i % SIDES + 1
				local key = if stock == STOCK.pier and i % 2 == 0 then STOCK.pierKey else stock
				lay(key, { inner[i], nextRing[i], nextRing[j], inner[j] }, 360 * i / SIDES + 90, profile)
			end
			inner = nextRing
		end
		band(socket(pier, pier.r + STRING), STOCK.pierEdge)
		band(socket(pier, pier.r + STRING + BORDER), STOCK.pier)
		band(outer, S.String)
	end
end

local function thresholds(state: State)
	for _, wall in Plan.walls do
		if wall.base ~= 0 then
			continue
		end
		if wall.name == Plan.salon.track then
			-- Continuous plinth through the floor rebate. Keep both the
			-- finished edge and the cut order of the adjoining boards.
			local foot, half = Plan.salon.foot, wall.depth / 2
			table.insert(state.masks, Cut.mask(box(rect(foot.lo, wall.at - half, foot.hi, wall.at + half))))
		end
		for _, door in wall.doors do
			local a, b = door.centre - door.width / 2, door.centre + door.width / 2
			local c, d = wall.at - wall.depth / 2, wall.at + wall.depth / 2
			local function strip(lo: number, hi: number, start: number, stop: number): Path
				return box(if wall.alongV then rect(lo, start, hi, stop) else rect(start, lo, stop, hi))
			end
			local lay = field(state, NAME.threshold, strip(c, d, a, b))
			local edge = math.min(STRING, wall.depth / 4)
			local channel = edge / 2
			local function shoe(start: number, stop: number)
				lay(S.String, strip(c, d, start, stop))
			end
			local function run(start: number, stop: number, stock: string)
				lay(stock, strip(start, stop, a + edge, b - edge), if wall.alongV then 90 else 0)
			end
			-- Solid end shoes close the twin recessed grip lines. Everything
			-- is flush, including the two rail ends beneath each door pocket.
			shoe(a, a + edge)
			shoe(b - edge, b)
			run(c, c + edge, S.String)
			run(c + edge, c + edge + channel, S.Slate)
			run(c + edge + channel, d - edge - channel, S.Sill)
			run(d - edge - channel, d - edge, S.Slate)
			run(d - edge, d, S.String)
		end
	end
end

-- Architectural extents carry the surveyed west, north, south and east
-- reveals behind the conservative study line to their actual inner faces.
local function extend(r: Rect): Rect
	local u, v = R.Primary.u1, R.Primary.v1
	return rect(
		if r.u0 == -u then -Plan.faceU else r.u0,
		if r.v0 == -v then -Plan.faceV else r.v0,
		if r.u1 == u then Plan.faceU else r.u1,
		if r.v1 == v then Plan.faceV else r.v1
	)
end

local function wallByName(name: string): Plan.Wall
	for _, wall in Plan.walls do
		if wall.name == name then
			return wall
		end
	end
	error(`Residence93FinishesPlan: missing wall {name}`)
end

local function services(state: State)
	local laundry, larder = R.Laundry, R.Larder
	local dry: { [string]: Rect } = {
		Laundry = rect(laundry.u0, laundry.v0, wallByName("LaundrySouth").hi, laundry.v1),
		Larder = rect(wallByName("PrepNorth").lo, larder.v0, larder.u1, larder.v1),
		Wine = R.Wine,
		PantryLink = R.PantryLink,
		Prep = R.Prep,
		Pantry = R.Pantry,
		Coats = R.Coats,
		Plant = rect(-Plan.faceU, R.Plant.v0, R.Plant.u1, R.Plant.v1),
		Service = rect(wallByName("ServiceSouth").lo, wallByName("ServiceSouth").at, R.Pantry.u0, R.Pantry.v1),
		Linen = rect(R.Bath03.u0, R.Suite02.v1, R.Suite02.u1, R.Bath03.v0),
	}
	for name, r in dry do
		local lay = field(state, name, box(r))
		grid(lay, frame(lay, r, Plan.typical, S.Slate), 1.2, 1.2, S.Tile)
	end
end

local function bathrooms(state: State)
	for name, room in
		{
			Bath01 = R.Bath01,
			Bath02 = R.Bath02,
			Bath03 = R.Bath03,
			Bath04 = R.Bath04,
			BathPrimary = R.BathPrimary,
			ArrivalWC = R.ArrivalWC,
			DailyWC = R.DailyWC,
			BarWC = R.BarWC,
			SpaWC = R.SpaWC,
			Change = R.Change,
		} :: { [string]: Rect }
	do
		local r = extend(room)
		mosaic(field(state, name, box(r)), r)
	end
end

local function bathing(state: State)
	local shoulder = wallByName("Shoulder")
	for name, r in
		{
			Gym = rect(-Plan.faceU, R.Gym.v0, R.Gym.u1, R.Gym.v1),
			Stretch = rect(-Plan.faceU, shoulder.at, shoulder.hi, R.Gym.v0),
		} :: { [string]: Rect }
	do
		local lay = field(state, name, box(r))
		planks(lay, frame(lay, r, Plan.typical, S.Walnut), S.Oak, Floors.board, true)
	end
	-- The daybeds' outer ledges extend on opposite hands (furnishing 09).
	for i, u in { -55.07, -49.61 } do
		local r = rect(u, -37.32, u + 3.3, -33.07)
		local lay = field(state, `Daybed{i}`, box(r))
		planks(lay, frame(lay, r, STRING, S.String), STOCK.grill, BORDER / 2, true)
	end
	local sauna = R.Sauna
	planks(field(state, "Sauna", box(sauna)), sauna, STOCK.slat, BORDER / 2, false)
	for name, r in
		{
			PoolDeck = extend(R.Bathhouse),
			DryDeck = rect(-Plan.faceU, R.Bathhouse.v1, wallByName("PoolView").at, R.Gym.v1),
		} :: { [string]: Rect }
	do
		local lay = field(state, name, box(r))
		grid(lay, r, 2.4, 1.2, STOCK.spa)
	end
end

local function entertainment(state: State)
	for _, room in { R.Cinema, R.Karaoke } do
		local cinema = room == R.Cinema
		local r = extend(room)
		local lay = field(state, if cinema then "Cinema" else "Karaoke", box(r))
		local cloth = if cinema then STOCK.cinema else STOCK.karaoke
		local hem = frame(lay, r, Plan.typical, STOCK.carpet)
		lay(cloth, box(frame(lay, hem, STRING, STOCK.binding)))
	end
	-- Bound pile under each of the two listening groups; timber continues
	-- through the acoustic return and to the glazing on the south.
	for i, r in { rect(-2.65, -43.2, 4.65, -36.6), rect(4.75, -43.7, 9.18, -37.62) } do
		local lay = field(state, `MusicCarpet{i}`, box(r))
		local edge = frame(lay, r, STRING, STOCK.binding)
		local centre = frame(lay, frame(lay, edge, BORDER / 3, STOCK.carpet), STRING, STOCK.binding)
		lay(STOCK.carpet, box(centre))
	end
	local music = extend(R.Listening)
	planks(field(state, "Listening", box(music)), music, S.Walnut, Floors.board, false)
	local bar = R.Bar
	local lay = field(state, "Bar", box(bar))
	parquet(lay, edged(lay, bar), STOCK.dark, Floors.stave)
end

local function circulation(state: State, l: Layout.Layout)
	local w = l.AxisWidth / 2
	local half = Plan.ringWidth / 2
	-- The short galleries end on the outside walnut line, leaving the
	-- oak field uninterrupted to the library and bar. The longer east and
	-- west walks pass through the ring to the glass and the plant wall.
	local outer = Cut.offset(Plan.ring, half)
	local function endLine(side: number)
		for i, a in outer do
			local b = outer[i % #outer + 1]
			if a[2] * side > 0 and a[2] == b[2] and math.min(a[1], b[1]) <= -w and math.max(a[1], b[1]) >= w then
				return a[2]
			end
		end
		error("no straight ring crossing")
	end
	for _, r in
		{
			rect(-w, l.Hall[5][2], w, endLine(1)),
			rect(-w, endLine(-1), w, l.Hall[1][2]),
			rect(l.Hall[3][1], -w, Plan.faceU, w),
			rect(R.Plant.u1, -w, l.Hall[7][1], w),
		}
	do
		local lay = field(state, NAME.axis, box(r))
		parquet(lay, edged(lay, r), S.Parquet, OVERSIZE)
	end

	-- Clockwise ring, left normal points out. Each pair of offsets shares
	-- the same corner bisectors, including the changes of bearing by H01.
	local function band(lo: number, hi: number, stock: string)
		local a, b = Cut.offset(Plan.ring, lo), Cut.offset(Plan.ring, hi)
		for i, p in a do
			local j = i % #a + 1
			local shape = { p, a[j], b[j], b[i] }
			local lay = field(state, NAME.ring, shape)
			if stock == S.Parquet then
				parquet(lay, Cut.bounds(shape), stock, OVERSIZE)
			else
				lay(stock, shape, math.deg(math.atan2(a[j][2] - p[2], a[j][1] - p[1])))
			end
		end
	end
	local edge = half - BORDER / 2
	band(-half, -edge, S.Border)
	band(-edge, -edge + STRING, S.String)
	band(-edge + STRING, edge - STRING, S.Parquet)
	band(edge - STRING, edge, S.String)
	band(edge, half, S.Border)
end

local function bedrooms(state: State, studio: Rect)
	local west = rect(R.Fern.u0, R.Fern.v0, R.Fern.u1, R.Primary.v1)
	local fern = extend(west)
	local lay = field(state, NAME.fern, box(fern))
	planks(lay, edged(lay, fern), S.Oak, Floors.board, true)
	for name, r in
		{
			Walk01 = R.Walk01,
			Walk02 = R.Walk02,
			Walk03 = R.Walk03,
			Walk04 = R.Walk04,
			DressingWest = R.DressingWest,
			DressingEast = R.DressingEast,
			Study = R.Study,
		} :: { [string]: Rect }
	do
		planks(field(state, name, box(r)), r, S.Walnut, Floors.board, true)
	end
	for name, room in
		{
			Suite01 = R.Suite01,
			Suite02 = R.Suite02,
			Suite03 = R.Suite03,
			Writing = R.Writing,
			Suite04 = R.Suite04,
			Reading = R.Reading,
			StudioA = studio,
			StudioB = R.StudioB,
			Library = R.Library,
		} :: { [string]: Rect }
	do
		local r = extend(room)
		local dark = room == R.Suite02 or room == R.Suite04 or room == R.Reading or room == R.StudioB
		local fit = field(state, name, box(r))
		local interior = frame(fit, r, Plan.typical, if dark then S.Border else S.Oak)
		local stock = if dark then S.Walnut else S.Oak
		planks(fit, frame(fit, interior, STRING, S.String), stock, Floors.board, room == R.Suite03 or room == R.Suite04)
	end
	for _, room in { R.Sitting, R.Primary } do
		local r = extend(room)
		local fit = field(state, if room == R.Primary then "Primary" else "Sitting", box(r))
		local core = edged(fit, edged(fit, r))
		parquet(fit, core, STOCK.primary, Floors.stave)
	end
end

-- Inlaid aggregate. Divide the exposed concrete ribbon into oblique pieces
-- with individual light and dark stone flecks, flush on both sides.
local function aggregate(lay: Lay, r: Rect)
	local core = inside(r, BORDER)
	local function run(band: Rect, alongV: boolean)
		local length = if alongV then band.v1 - band.v0 else band.u1 - band.u0
		local count = math.ceil(length / (BORDER * 2))
		local pitch = length / count
		local function point(x: number, y: number): { number }
			return if alongV then { band.u1 - y, band.v0 + x } else { band.u0 + x, band.v0 + y }
		end
		for i = 0, count - 1 do
			local x = pitch * i
			local start = if i == 0 then 0 else pitch / 6
			local stop = if i == count - 1 then 0 else pitch / 6
			local a, b = point(x, 0), point(x + start, BORDER)
			local c, d = point(x + pitch, 0), point(x + pitch + stop, BORDER)
			local fleck = { point(x + pitch / 3, 0), point(x + pitch / 2, 0), point(x + pitch * 2 / 3, BORDER) }
			lay(if i % 3 == 0 then S.Slate else STOCK.mosaic, fleck)
			lay(STOCK.gravel, { a, fleck[1], fleck[3], b })
			lay(STOCK.gravel, { fleck[2], c, d, fleck[3] })
		end
	end
	run(rect(r.u0, r.v0, r.u1, core.v0), false)
	run(rect(r.u0, core.v1, r.u1, r.v1), false)
	run(rect(r.u0, core.v0, core.u0, core.v1), true)
	run(rect(core.u1, core.v0, r.u1, core.v1), true)
	grid(lay, frame(lay, core, STRING, S.String), 1.8, 1.2, STOCK.stone)
end

local function entertaining(state: State)
	local dining = extend(R.Dining)
	chevron(field(state, NAME.dining, box(dining)), dining)
	salon(state, extend(rect(R.PantryLink.u1, R.Salon.v0, R.Salon.u1, R.Salon.v1)))
	local garden = extend(rect(R.Prep.u1, R.Garden.v0, R.Garden.u1, R.Garden.v1))
	local lay = field(state, "Garden", box(garden))
	aggregate(lay, garden)
	local daily = extend(rect(R.DailyWC.u1, R.Daily.v0, R.Daily.u1, R.Study.v0))
	parquet(field(state, "Daily", box(daily)), daily, S.Parquet, Floors.stave)
end

local function make(l: Layout.Layout, studio: Rect?): Schedule
	local state: State = { masks = { Cut.mask(l.Hall) }, groups = {}, patterns = {} }
	for _, basin in Structure.basins do
		local rim = Structure.rim(basin)
		table.insert(state.masks, Cut.mask(box(rect(rim[1], rim[2], rim[3], rim[4]))))
	end
	thresholds(state)
	table.insert(state.masks, Cut.mask(box(l.Service)))
	piers(state, l)
	chamfers(state)
	bathrooms(state)
	services(state)
	bathing(state)
	entertainment(state)
	circulation(state, l)
	bedrooms(state, studio or R.StudioA)
	entertaining(state)
	-- Open lounges, recessed seats beside the hall, and every unpartitioned
	-- transition carry staggered wide oak boards all the way to the reveals.
	planks(field(state, "OpenOak", OUTLINE), EXTENT, S.Oak, Floors.board, false)
	return state.groups
end

return table.freeze({ make = make, stock = STOCK, outline = OUTLINE, extend = extend, names = NAME, socket = socket })
