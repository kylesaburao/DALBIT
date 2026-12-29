--!strict
-- Edit-only lounge stock. One set of native moulds per Rooms.build, discarded
-- after the fifth bay. Seats and lamp emitters stay separate from their shells.
local N = require("./DataCentreNative")
local K = require("./DataCentreKitRooms")
local Rounded = require("./DataCentreRounded")
local Union = require("./DataCentreUnion")
local Kit, P, SCALE = N.Kit, N.P, N.MetresPerStud
local DECOR = table.freeze({ decor = true, CastShadow = false })
local BOTH = table.freeze({ -1, 1 })
local Joinery = {}

-- A C-shaped ceramic ear. Its origin sits at the foot of the cup and the
-- two short arms disappear into the wall at both ends.
local function handle(parent: Instance): Model
	local m = N.model(parent, "Ear")
	m.WorldPivot = N.cf(0, 0, 0)
	local x, z = 0.05, 0.056
	local members: { BasePart } = {}
	for _, s in BOTH do
		local endZ = z + s * 0.023
		table.insert(members, N.tube(m, "Handle", x, 0, endZ, x + K.CupHandle, 0, endZ, 0.008, P.Ceramic, DECOR))
	end
	table.insert(members, N.cylinder(m, "Bend", x + K.CupHandle, 0, z - 0.03, z + 0.03, 0.008, P.Ceramic, DECOR))
	members[1].CanQuery = false
	Union.join(members).Parent = m
	return m
end

-- UnionAsync retains the first operand's frame. Use the equator as the
-- origin so resizing the stock holds the sphere centre fixed.
local function ribs(): BasePart
	local stock = Instance.new("Folder")
	local parts: { BasePart } = {}
	local half = (K.LampBands - 1) / 2
	local function rib(i: number)
		local z = i / (half + 1)
		local r = math.sqrt(1 - z * z) + 0.012
		table.insert(parts, Kit.cylinder(stock, "Binding", 0, 0, z - 0.016, z + 0.016, r, P.Oak, DECOR))
	end
	rib(0)
	for i = 1, half do
		rib(i)
		rib(-i)
	end
	parts[1].CanQuery = false
	local result = Union.join(parts)
	stock:Destroy()
	return result
end

local function flutedFace(): BasePart
	local folder = Instance.new("Folder")
	local width = K.BarBaseWidth - 2 * K.PlinthRadius
	local pitch = width / K.BarFlutes
	local height = Kit.Plan.COUNTER_Z * SCALE - K.BarStone - K.BarEdge - K.Toe - 0.014
	local parts: { BasePart } = {}
	for i = 1, K.BarFlutes do
		local x = (i - (K.BarFlutes + 1) / 2) * pitch
		table.insert(
			parts,
			Kit.boxAt(
				folder,
				"BarFascia",
				x / SCALE,
				0,
				0,
				pitch * 0.72 / SCALE,
				K.BarRib / SCALE,
				height / SCALE,
				0,
				P.Oak,
				DECOR
			)
		)
	end
	parts[1].CanQuery = false
	local result = Union.join(parts)
	folder:Destroy()
	return result
end

function Joinery.new(parent: Instance)
	local function blank(w: number, d: number, r: number): BasePart
		local piece = Rounded.stock("Mould", w, d, K.Cap, r, P.Oak, DECOR)
		piece.Parent = parent
		return piece
	end
	local bands = ribs()
	bands.Parent = parent
	local fascia = flutedFace()
	fascia.Parent = parent
	return {
		desk = blank(K.LibraryWidth, K.LibraryDepth, K.LibraryRadius),
		blotter = blank(K.BlotterWidth, K.BlotterDepth, K.BlotterRadius),
		pad = blank(K.SeatDepth, K.SeatDepth, K.PadRadius),
		plinth = blank(2 * K.SeatDepth, K.SeatDepth, K.PlinthRadius),
		bar = blank(K.BarBaseWidth, K.BarBaseDepth, K.PlinthRadius),
		cabinet = blank(K.MachineWidth, K.MachineDepth, K.Station.Radius),
		bands = bands,
		fascia = fascia,
		handle = handle(parent),
	}
end
export type Stock = typeof(Joinery.new(Instance.new("Folder")))

function Joinery.binding(m: Model, stock: Stock, globe: BasePart)
	local bands = stock.bands:Clone()
	bands.Size = stock.bands.Size * (globe.Size.X / 2)
	bands.CFrame = globe.CFrame * stock.bands.CFrame
	bands.Parent = m
end

-- Face-up moulds have rounded corners in plan. Roll one onto its edge
-- to put the same profile in elevation on the upholstered backs.
local function place(
	m: Model,
	source: BasePart,
	name: string,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	finish: N.Finish,
	solid: boolean?
)
	local piece = source:Clone() :: UnionOperation
	piece.Name = name
	piece.Size = Vector3.new(w, h, d) / SCALE
	piece.CFrame = cf
	piece.UsePartColor = true
	piece.Color = finish[2] :: Color3
	piece.Material = finish[1] :: Enum.Material
	piece.CanCollide = solid == true
	piece.CanQuery = solid == true
	piece.CastShadow = solid == true
	piece.Parent = m
end
Joinery.place = place

-- Mount both sweeps to the footrest stock. Its pivot already travels with
-- the seat, so no union is recentered on its first chord.
function Joinery.wrap(m: Model, z: number)
	local function arc(
		name: string,
		inner: number,
		outer: number,
		start: number,
		lo: number,
		hi: number,
		finish: N.Finish
	)
		local points = {}
		local r = (inner + outer) / 2
		for i = 0, K.PerchFacets do
			local angle = start + (math.pi - 2 * start) * i / K.PerchFacets
			local x, y = N.xyz(r * math.cos(angle), r * math.sin(angle), 0)
			table.insert(points, { x, y })
		end
		local _, _, base = N.xyz(0, 0, z)
		local section = { across = (outer - inner) / SCALE, z0 = base + lo / SCALE, z1 = base + hi / SCALE }
		local parts = Kit.run(m, name, points, section, finish, DECOR)
		parts[1].CanQuery = false
		Union.join(parts).Parent = m
	end
	arc("Bentwood", 0.219, K.PerchRadius, 0.412, -0.08, 0.17, P.Oak)
	arc("Saddle", 0.192, 0.221, 0.46, 0.002, 0.138, P.TealVelvet)
end

function Joinery.library(m: Model, stock: Stock, x: number, y: number, z: number)
	local height = z - K.LibraryTop
	place(
		m,
		stock.desk,
		"Worktop",
		N.cf(x, y, z - K.LibraryTop / 2),
		K.LibraryWidth,
		K.LibraryDepth,
		K.LibraryTop,
		P.Oak,
		true
	)
	place(
		m,
		stock.blotter,
		"Blotter",
		N.cf(x, y, z + K.BlotterHeight / 2),
		K.BlotterWidth,
		K.BlotterDepth,
		K.BlotterHeight,
		P.TealVelvet
	)
	for _, side in BOTH do
		N.boxAt(m, "Post", x + side * 1.717, y, height / 2, 0.22, 1.039, height, 0, P.Fin)
	end
end

function Joinery.seat(m: Model, stock: Stock, b: K.Bench, x: number, y: number, h: number, cushion: number)
	local width = b.pitch - K.Seam
	place(m, stock.pad, "Linen", N.cf(x, b.y, h - cushion / 2), width, K.SeatDepth, cushion, P.OatmealLinen)
	local cf = N.cf(x, y, (h + K.BackTop) / 2) * CFrame.Angles(math.pi / 2, 0, 0)
	place(m, stock.pad, "BackPad", cf, width, K.BackTop - h - K.Seam, K.BackDepth - K.BackBoard, P.TealVelvet)
end

function Joinery.base(m: Model, stock: Stock, b: K.Bench, width: number, deck: number)
	local w, d = width - 2 * K.BaseInset, K.BaseDepth
	local function layer(name: string, low: number, high: number, inset: number, finish: N.Finish, solid: boolean?)
		place(m, stock.plinth, name, N.cf(b.x, b.y, (low + high) / 2), w - inset, d - inset, high - low, finish, solid)
	end
	layer("Toe", 0, K.Toe, 0.048, P.Grate, true)
	layer("ToeGlow", K.Toe, K.Toe + K.ToeLight, 0.04, P.Glow)
	layer("Base", K.Toe + K.ToeLight, deck - K.SeatRail, 0, P.Walnut, true)
	place(m, stock.plinth, "SeatRail", N.cf(b.x, b.y, deck - K.SeatRail / 2), width, K.SeatDepth, K.SeatRail, P.Oak)
end

-- Leave the mitred walnut core continuous. Its two faces carry the padded
-- lining and the oak staves, all tucked under the original cap.
function Joinery.clad(m: Model, at: K.Point, rear: number, core: number, deck: number)
	local mirror = math.sign(at.x)
	local half = math.rad(K.CrescentPitch / 4)
	local radius = rear * math.cos(half)
	local face = (core + K.FluteDepth) / 2
	local height = K.BackTop - deck
	local count = K.FlutesPerSeat / 2
	local pitch = 2 * radius * math.tan(half) / count
	local pads: { BasePart } = {}
	local staves: { BasePart } = {}
	for i = 1, 2 * K.CrescentCount do
		local angle = math.pi / 2 + (3 - 2 * i) * half
		local dx, dy = math.cos(angle), math.sin(angle)
		local function panel(name: string, r: number, t: number, width: number, finish: N.Finish): BasePart
			local x = at.x + mirror * (r * dx - t * dy)
			local y = at.y + r * dy + t * dx
			return N.boxAt(
				m,
				name,
				x,
				y,
				deck + height / 2,
				width,
				K.FluteDepth,
				height,
				mirror * (90 + math.deg(angle)),
				finish,
				DECOR
			)
		end
		local inside = radius - face - K.FluteDepth / 2
		table.insert(pads, panel("BentBack", radius - face, 0, 2 * inside * math.tan(half) - K.Seam, P.TealVelvet))
		for j = 1, count do
			local offset = (j - (count + 1) / 2) * pitch
			table.insert(staves, panel("BoothStave", radius + face, offset, 0.055, P.Oak))
		end
	end
	for _, parts in { pads, staves } do
		parts[1].CanQuery = false
		Union.join(parts).Parent = m
	end
end

function Joinery.counter(m: Model, stock: Stock, x: number, z: number)
	local y, w, d = K.BarY, K.BarBaseWidth, K.BarBaseDepth
	local top = z - K.BarStone - K.BarEdge
	place(m, stock.bar, "KickTrim", N.cf(x, y, K.Toe / 2), w - 0.08, d - 0.06, K.Toe, P.Grate, true)
	place(m, stock.bar, "BarApron", N.cf(x, y, (top + K.Toe) / 2), w, d, top - K.Toe, P.Walnut, true)
	place(m, stock.bar, "WristEdge", N.cf(x, y, top + K.BarEdge / 2), K.BarWidth, 0.67, K.BarEdge, P.Oak, true)
	place(
		m,
		stock.bar,
		"CounterStone",
		N.cf(x, y, z - K.BarStone / 2),
		K.BarWidth - 0.08,
		0.59,
		K.BarStone,
		P.BlackStone,
		true
	)
	local half = w / 2 - K.PlinthRadius
	for _, side in BOTH do
		local fascia = stock.fascia:Clone()
		-- The first slat is off-centre in the stock's local coordinates.
		fascia.CFrame = N.cf(x, y + side * ((d + K.BarRib) / 2), (top + K.Toe) / 2) * stock.fascia.CFrame
		fascia.Parent = m
	end
	local rail = y + d / 2 + 0.1
	for _, side in BOTH do
		local u = x + side * (half - 0.04)
		N.tube(m, "RailStand", u, y + d / 2, 0.21, u, rail, 0.21, 0.018, P.Fin, DECOR)
	end
	N.tube(m, "FootRail", x - half, rail, 0.21, x + half, rail, 0.21, 0.025, P.Brass, DECOR)
end

return table.freeze(Joinery)
