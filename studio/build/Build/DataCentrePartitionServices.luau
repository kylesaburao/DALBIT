--!strict
-- Services.blend installed transfer, in metres. Stamp hollow cassettes and
-- glands on the actual network centres. The mains and saddles stay intact.
-- Each die is drawn looking out of the wall (+V) from the skin at depth zero.
local N = require("./DataCentreNative")
local Network = require("./DataCentreNetworkLayout")
local Layout = require("./DataCentrePartitionLayout")
local Services = require("./DataCentrePartitionServiceLayout")
local Union = require("./DataCentreUnion")
local Rack = require("./DataCentreKitRacks")
local K, P, M = N.Kit, N.P, N.MetresPerStud
local S, Main, Stock = Network.Service, Network.Main, Services.Stock
local BOTH = Rack.Sides
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local HALF = Layout.HalfDepth
local FACE = 0.018 -- faceplate, behind the gland lips
local LIP = 0.036
local PLATE = Stock.PlateWidth
local APERTURE = Stock.PlateHeight
local GLAND = PLATE - 0.004 -- open seam to the recessed conduit below
local BORE = Main.pipe + 0.006 -- running clearance over the pipe tracer
local FIT = 0.012 -- extra width and height for dry tracers
local SHOE = 0.060
local BOSS = 0.044
local SEAL = 0.050
local PACK = 0.055
local BACKING = 0.060
local FLANGE = 0.071
local SCREWS = 8
local FACETS = SCREWS * 3
local LABEL = 0.141
local RELIEF = K.Detail.COPLANAR_SET * M
local BROW = 0.204 - RELIEF -- drop the hood to clear the sloping pickup at the visor lip
local HEAD = 0.006
local BOLT_CIRCLE = 0.059
local key: { [string]: N.Finish } = table.freeze({
	[S.A] = P.Stainless,
	[S.B] = P.Brass,
	[S.Fibre] = P.Celadon,
	[S.Supply] = P.Ceramic,
	[S.Return] = P.Brass,
})
type Die = { BasePart }
type Stockroom = { [string]: Die }
type Pin = { x: number, z: number }

local function block(
	name: string,
	metal: N.Finish,
	x: number,
	z: number,
	w: number,
	h: number,
	a: number,
	b: number
): BasePart
	local p = K.boxAt(nil, name, x / M, (a + b) / (2 * M), z / M, w / M, (b - a) / M, h / M, 0, metal, DETAIL)
	p.CanQuery = false
	return p
end

-- Four bars stop at the common bore edges. The unequal jamb and sill
-- sections let the same stock surround both the tray and round ferrules.
local function frame(
	die: Die,
	name: string,
	metal: N.Finish,
	w: number,
	h: number,
	innerW: number,
	innerH: number,
	a: number,
	b: number
)
	local bars: Die = {}
	for _, side in BOTH do
		table.insert(bars, block(name, metal, 0, side * (h + innerH) / 4, w, (h - innerH) / 2, a, b))
		table.insert(bars, block(name, metal, side * (w + innerW) / 4, 0, (w - innerW) / 2, innerH, a, b))
	end
	table.insert(die, Union.join(bars))
end

-- No cylinder cap across the coolant. Each strip is tangent to the
-- open bore, extending to meet its neighbour at the outer polygon.
local function annulus(die: Die, name: string, metal: N.Finish, radius: number, a: number, b: number, split: boolean)
	local parts: Die = {}
	local span = 2 * radius * math.tan(math.pi / FACETS)
	for i = 1, FACETS do
		local angle = 2 * math.pi * (i - 0.5) / FACETS
		-- Stop the first and last tangent of each half short of the
		-- joint, leaving two independent clamp halves on the backing ring.
		local index = (i - 1) % (FACETS / 2)
		local skip = 0
		if split and (index == 0 or index == FACETS / 2 - 1) then
			skip = span / 2 - BORE * math.tan(math.pi / FACETS) + HEAD / 4
		end
		local shift = if index == 0 then skip / 2 else -skip / 2
		local bar = block(name, metal, (radius + BORE) / 2, 0, radius - BORE, span - skip, a, b)
		bar.CFrame = CFrame.Angles(0, 0, angle) * CFrame.new(0, shift / M, 0) * bar.CFrame
		table.insert(parts, bar)
	end
	table.insert(die, Union.join(parts))
end

local function bolts(die: Die, pins: { Pin }, lift: number)
	local function array(name: string, finish: N.Finish, r: number, a: number, b: number)
		local parts: Die = {}
		for _, p in pins do
			local pin = K.tube(nil, name, p.x / M, a / M, p.z / M, p.x / M, b / M, p.z / M, r / M, finish, DETAIL)
			pin.CanQuery = false
			table.insert(parts, pin)
		end
		table.insert(die, Union.join(parts))
	end
	local washer = lift + HEAD / 2
	local cap = washer + HEAD
	array("SeatWasher", P.Black, HEAD * 1.35, lift, washer)
	array("SocketCap", P.Stainless, HEAD, washer, cap)
	array("Socket", P.Hood, HEAD / 2, cap, cap + HEAD / 2)
end

local function wet(die: Die, finish: N.Finish)
	local bore = 2 * BORE
	frame(die, "WetGland", P.Fin, GLAND, APERTURE, bore, bore, FACE, LIP)
	annulus(die, "ThreadedBoss", P.Hood, 0.067, LIP, BOSS, false)
	annulus(die, "SealLip", finish, 0.055, BOSS, SEAL, false)
	annulus(die, "Gasket", P.Black, 0.061, SEAL, PACK, false)
	annulus(die, "BackingRing", P.Brass, 0.060, PACK, BACKING, false)
	local seat = Stock.Projection - 2 * HEAD
	annulus(die, "CompressionFlange", P.Stainless, FLANGE, BACKING, seat, true)
	annulus(die, "Shoulder", P.Fin, 0.049, seat, Stock.Projection, true)
	local pins: { Pin } = {}
	for i = 1, SCREWS do
		local angle = 2 * math.pi * (i - 0.5) / SCREWS
		table.insert(pins, { x = BOLT_CIRCLE * math.cos(angle), z = BOLT_CIRCLE * math.sin(angle) })
	end
	bolts(die, pins, seat)
end

local function dry(die: Die, id: string, w: number, h: number)
	local sleeveW, sleeveH = w + FIT, h + FIT
	local band = if id == S.B then P.Brass else P.Stainless
	frame(die, "DryGland", P.Fin, GLAND, APERTURE, sleeveW, sleeveH, FACE, LIP)
	frame(die, "Pack", P.Black, sleeveW, sleeveH, w, h, FACE, SHOE)
	frame(die, "LockingBand", band, sleeveW + FIT, sleeveH + FIT, w, h, SHOE, SHOE + FIT)
	frame(die, "RolledShoulder", P.Hood, sleeveW, sleeveH, w, h, SHOE + FIT, Stock.Projection)
end

local function gland(id: string, w: number, h: number): Die
	local die: Die = {}
	if id == S.Supply or id == S.Return then
		wet(die, key[id])
	else
		dry(die, id, w, h)
	end
	local pins: { Pin } = {}
	for _, x in BOTH do
		for _, z in BOTH do
			table.insert(pins, { x = x * 0.074, z = z * 0.063 })
		end
	end
	bolts(die, pins, LIP)
	return die
end

local function casing(width: number): Die
	local die: Die = {}
	local mouth = width - 2 * Stock.Margin
	local fold = 0.009
	local trimW, trimH = width - 0.064, Stock.Height - 0.04
	local panelW, panelH = trimW - 2 * fold, trimH - 2 * fold
	frame(die, "FoldedTrim", P.Stainless, trimW, trimH, panelW, panelH, 0, fold)
	frame(die, "Cassette", P.Grate, panelW, panelH, mouth, APERTURE, 0, FACE)
	frame(die, "RecessLiner", P.Hood, mouth + 0.04, APERTURE + 0.04, mouth, APERTURE, FACE, FACE + fold)
	local pins: { Pin } = {}
	for _, x in BOTH do
		for _, z in { -1, 0, 1 } do
			table.insert(pins, { x = x * (panelW / 2 - 0.032), z = z * 0.194 })
		end
	end
	bolts(die, pins, FACE)

	local slots: Die = {}
	for j = -5, 5 do
		table.insert(slots, block("Vent", P.Black, j * 0.019, -0.158, 0.006, 0.042, FACE, FACE + HEAD / 2))
	end
	table.insert(die, Union.join(slots))
	return die
end

local function stamp(parent: Instance, cf: CFrame, die: Die)
	for _, part in die do
		local p = part:Clone()
		p.CFrame = cf * part.CFrame
		p.Parent = parent
	end
end

local function place(parent: Instance, cf: CFrame, part: BasePart)
	part.CFrame = cf * part.CFrame
	part.Parent = parent
end

local function canopy(parent: Instance, cf: CFrame, mouth: number, hood: number)
	local breadth = mouth + 0.025
	local thickness = 0.022
	local lens = 0.004
	place(parent, cf, block("TaskHood", P.Fin, 0, BROW, breadth, thickness, FACE, hood))
	place(parent, cf, block("Diffuser", P.Glow, 0, BROW - (thickness + lens) / 2, mouth, lens, FACE, hood))
	place(parent, cf, block("Visor", P.Grate, 0, BROW - lens / 2, breadth, thickness + lens, hood, hood + RELIEF))
end

local function legend(parent: Instance, cf: CFrame, id: string)
	local width = PLATE - 0.023
	local plate = block("Circuit", P.Hood, 0, LABEL, width, 0.053, FACE, FACE + HEAD)
	local d = K.Display
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Legend"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local row = d.Unit * Rack.Ink.UnitCount
	gui.PixelsPerStud = row / plate.Size.Y
	gui.MaxDistance = 2 * Rack.Height / M
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Text = string.upper(id)
	text.FontFace = Font.new(d.LabelFont, (assert(Enum.FontWeight:FromName(d.LabelFontWeight), "Missing label weight")))
	text.TextColor3 = d.Led
	K.fitLine(text, row - 2 * d.Unit * Rack.Ink.Padding, row)
	text.Parent = gui
	gui.Parent = plate
	place(parent, cf, plate)
	place(
		parent,
		cf,
		block("CircuitKey", key[id], width / 2 - HEAD, LABEL, HEAD, 0.035, FACE + HEAD, FACE + HEAD + RELIEF)
	)
end

local function pose(run: Layout.Run, station: number, h: number, face: number): CFrame
	local u, v = Layout.uv(run, station, face * HALF)
	local angle = if run.alongU then 0 else 90
	return N.cf(u, v, h, if face < 0 then angle + 180 else angle)
end

local function lane(parent: Instance, dies: Stockroom, run: Layout.Run, line: Services.Lane)
	local id = line.id
	local wetLine = id == S.Supply or id == S.Return
	local w = if wetLine then 2 * BORE else (if id == S.Fibre then Main.ladder else Main.bus) + FIT
	local h = if wetLine then 2 * BORE else Main.depth + FIT
	local through = id .. "Channel"
	if not dies[id] then
		local sleeve: Die = {}
		frame(sleeve, "Sleeve", P.Black, PLATE, APERTURE, w, h, -HALF - FACE, HALF + FACE)
		dies[through] = sleeve
		dies[id] = gland(id, w, h)
	end
	local m = N.model(parent, id)
	stamp(m, pose(run, line.station, line.height, 0), dies[through])
	for _, face in BOTH do
		local cf = pose(run, line.station, line.height, face)
		stamp(m, cf, dies[id])
		legend(m, cf, id)
	end
end

local function cassette(parent: Instance, dies: Stockroom, run: Layout.Run, group: Services.Cassette)
	local centre = group.station
	local identity = string.format("%s %.2f", run.name, centre)
	assert(parent:FindFirstChild(identity) == nil, "Duplicate service cassette " .. identity)
	local m = N.model(parent, identity)
	local width = group.cut.hi - group.cut.lo
	local shell = string.format("Shell%.3f", width)
	if not dies[shell] then
		local conduit: Die = {}
		frame(conduit, "Conduit", P.Black, width, Stock.Height, width - 2 * Stock.Margin, APERTURE, -HALF, HALF)
		dies[shell] = conduit
	end
	stamp(m, pose(run, centre, group.height, 0), dies[shell])
	for _, face in BOTH do
		-- The south pickup rod climbs across the brow. Recess its
		-- visor against the diffuser and keep the throat at full depth.
		local hood = if not run.alongU and centre < 0 and face > 0 then FACE + 0.004 else Stock.Projection - RELIEF
		local name = shell .. "Face"
		if not dies[name] then
			dies[name] = casing(width)
		end
		local cf = pose(run, centre, group.height, face)
		stamp(m, cf, dies[name])
		canopy(m, cf, width - 2 * Stock.Margin, hood)
	end
	local edge = group.cut.lo + Stock.Margin
	for _, line in group.lanes do
		local start = line.station - PLATE / 2
		if start - edge > K.Detail.JOINT_TOL * M then
			local spacer = block("Spacer", P.Grate, 0, 0, start - edge, APERTURE, -HALF - FACE, HALF + FACE)
			place(m, pose(run, (start + edge) / 2, group.height, 0), spacer)
		end
		lane(m, dies, run, line)
		edge = line.station + PLATE / 2
	end
end

local function install(root: Instance, sets: { { Layout.Run } })
	local dies: Stockroom = {}
	for _, runs in sets do
		for _, run in runs do
			for _, group in Services.cassettes(run) do
				cassette(root, dies, run, group)
			end
		end
	end
	for _, die in dies do
		for _, p in die do
			p:Destroy()
		end
	end
end

local function build(parent: Instance)
	install(N.model(parent, "Services"), { Layout.runs, Services.extensions })
end

-- Incremental construction receives the five existing cassettes in their
-- construction frame. Only the inner continuations need new hardware.
local function extensions(existingServices: Instance)
	install(existingServices, { Services.extensions })
end

return table.freeze({ build = build, extensions = extensions })
