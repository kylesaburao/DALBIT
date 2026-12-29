--!strict
-- Edit only. Build every reserved machine run and the two feeds, exchanger and service recess.
-- sample(parent) makes one short run with all cabinet families for a detached CSG trial.
local N = require("./DataCentreNative")
local R = require("./DataCentreKitRacks")
local Plant = require("./DataCentreRackPlant")
local P, Kit, Plan = N.P, N.Kit, N.Plan
local Union = require("./DataCentreUnion")
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local TOP = Plan.heights.rows[2]
local Racks = {}

local function assemble(groups: { R.Group }, cabinet: Model): Model
	local stock = Instance.new("Folder")
	for _, group in R.pack(groups) do
		local parts: { BasePart } = {}
		local finish = P[group.finish]
		for _, p in group.parts do
			local piece: BasePart
			if p.r == R.FibreRadius then
				-- Retain every chord of the fine optical strands. Use four flat faces
				-- along each jacket, leaving the larger sleeves and hoses round.
				piece = N.segment(
					stock,
					group.name,
					p.u,
					p.v,
					p.h,
					p.u + p.du,
					p.v + p.dv,
					p.h + p.dh,
					2 * R.FibreRadius,
					finish,
					DETAIL
				)
			elseif p.r ~= nil then
				piece =
					N.tube(stock, group.name, p.u, p.v, p.h, p.u + p.du, p.v + p.dv, p.h + p.dh, p.r, finish, DETAIL)
			else
				piece = N.boxAt(
					stock,
					group.name,
					p.u,
					p.v,
					p.h,
					p.du,
					p.dv,
					p.dh,
					0,
					finish,
					if group.name == R.Chassis then nil else DETAIL
				)
			end
			table.insert(parts, piece)
		end
		if group.name ~= R.Chassis then
			parts[1].CanQuery = false
		end
		Union.join(parts).Parent = cabinet
	end
	stock:Destroy()
	cabinet.WorldPivot = N.cf(0, 0, 0)
	return cabinet
end

-- A face code is also visible from above, outside the busbars.
local function code(plate: BasePart, id: string, side: Enum.NormalId, subtitle: string?)
	local d = Kit.Display
	local gui = Instance.new("SurfaceGui")
	gui.Name = "AssetCode"
	gui.Face = side
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local height = if side == Enum.NormalId.Top then plate.Size.X else plate.Size.Y
	local row = d.Unit * R.Ink.UnitCount
	gui.PixelsPerStud = row / height
	gui.MaxDistance = math.max(2 * R.Height / N.MetresPerStud, height * R.Ink.UnitCount * 2)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = id
	label.FontFace =
		Font.new(d.LabelFont, (assert(Enum.FontWeight:FromName(d.LabelFontWeight), "Missing label weight")))
	label.TextColor3 = d.Led
	local margin = d.Unit * R.Ink.Padding
	if subtitle ~= nil then
		-- The end signs face long cross aisles. Give the bilingual line its
		-- own band above the inlay and keep the large row ID under the brow.
		gui.MaxDistance = plate.Size.Z * R.Ink.UnitCount * 2
		local clear = R.Mains[1].y - R.Grommet
		local width = math.max(2 * margin, (plate.Size.Z - 2 * clear / N.MetresPerStud) * gui.PixelsPerStud)
		local band = Instance.new("TextLabel")
		band.BackgroundTransparency = 1
		band.Text = subtitle
		band.FontFace = label.FontFace
		band.TextColor3 = label.TextColor3
		band.TextScaled = true
		band.Size = UDim2.new(1, -width, 0, margin)
		band.Position = UDim2.fromOffset(width / 2, row - margin - d.Unit)
		band.Parent = gui
		label.TextScaled = true
		label.Size = UDim2.new(1, -width, 0, row - 2 * margin - 2 * d.Unit)
		label.Position = UDim2.fromOffset(width / 2, margin)
	else
		Kit.fitLine(label, row - 2 * margin, row)
	end
	label.Parent = gui
	gui.Parent = plate
end

local function endPanel(parent: Instance, trim: Model, id: string, u: number, v: number, width: number, side: number)
	local k = R.End
	local skin = width - k.PlateDepth
	N.boxAt(parent, "Cheek", u + side * skin / 2, v, R.Height / 2, skin, R.Depth, R.Height, 0, P.Grate)
	local x = u + side * (skin + k.Tongue / 2)
	local base = R.Height - k.PlateHeight
	local plate =
		N.boxAt(parent, "Header", x, v, base + k.PlateHeight / 2, k.Tongue, R.Depth, k.PlateHeight, 0, P.Fin, DETAIL)
	local face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
	code(plate, id, face, R.End.Legend)
	local endUnit = trim:Clone()
	endUnit:PivotTo(N.cf(u + side * skin, v, 0))
	endUnit.Parent = parent
end

local function distribution(parent: Instance, station: Model, u: number, stop: number, v: number)
	local k = R.End
	local bottom = TOP - R.Rail
	for i, side in R.FeedSides do
		local y = v + side * R.Shoulder
		local beam =
			N.box(parent, "Bus" .. R.Feed[i], u, y - R.Rail / 2, bottom, stop, y + R.Rail / 2, TOP, P.Grate, DETAIL)
		for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
			code(beam, R.Feed[i], face)
		end
		local edge = y + side * R.Rail / 2
		N.box(
			parent,
			"BusTracer" .. R.Feed[i],
			u,
			edge,
			TOP - R.TracerHeight,
			stop,
			edge + side * R.TracerWidth,
			TOP,
			if R.Feed[i] == "A" then P.Stainless else P.Brass,
			DETAIL
		)
	end
	-- Roof numbers and optical caps face the two U ends independently of the feed order.
	for _, side in R.Sides do
		local x = if side > 0 then stop else u
		local roof = N.boxAt(
			parent,
			"RowNumber",
			x - side * R.Pitch / 4,
			v,
			TOP - R.Plate / 2,
			R.Pitch / 2,
			2 * R.Shoulder - R.Rail,
			R.Plate,
			if side < 0 then 180 else 0,
			P.Fin,
			DETAIL
		)
		code(roof, parent.Name, Enum.NormalId.Top)
		local cap = N.boxAt(
			parent,
			"OpticalTermination",
			x + side * k.Tongue,
			v + R.Tray,
			R.LadderHeight + k.Ring,
			2 * k.Tongue,
			2 * R.Crown,
			R.Rail,
			0,
			P.Grate,
			DETAIL
		)
		code(cap, "OPT", if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
	end
	local count = math.round((stop - u) / R.Pitch)
	local stations = math.ceil(count / R.Station)
	for i = 0, stations do
		local x = u + math.min(i * R.Station, count) * R.Pitch
		local hanger = station:Clone()
		hanger:PivotTo(N.cf(x, v, 0))
		hanger.Parent = parent
	end
	local y = v + R.MaintenanceV
	local h = R.MaintenanceH
	N.box(parent, "MaintenanceRail", u, y - k.Tongue, h + R.Plate / 2, stop, y + k.Tongue, TOP, P.Grate, DETAIL)
	N.box(
		parent,
		R.StripName,
		u,
		y - k.Border / 2,
		h - R.Plate / 2,
		stop,
		y + k.Border / 2,
		h + R.Plate / 2,
		P.Ceramic,
		DETAIL
	)
end

-- The label carrier spans all ten combs. A single surface keeps their print aligned.
local function legends(cabinet: Model, kind: string)
	local d = Kit.Display
	local count = R.Drawers
	local delta = R.plane(1) - R.plane(2)
	local length = math.sqrt(R.Step ^ 2 + delta ^ 2) * count
	local carrier = N.boxAt(
		cabinet,
		R.CombName,
		R.TagU,
		(R.plane(1) + R.plane(count)) / 2 + R.Plate,
		(R.drawer(1) + R.drawer(count)) / 2,
		R.TagSize,
		R.Plate,
		length,
		0,
		P.Invisible,
		DETAIL
	)
	carrier.CFrame *= CFrame.Angles(-math.atan(delta / R.Step), 0, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(d.Unit * R.Ink.UnitCount, d.Unit * R.Ink.UnitCount * length / R.TagSize)
	gui.MaxDistance = R.Height * 2 / N.MetresPerStud
	local font = Font.new(d.LabelFont, (assert(Enum.FontWeight:FromName(d.LabelFontWeight), "Missing label weight")))
	for i = 1, count do
		local label = Instance.new("TextLabel")
		label.Text = string.format("%02d", i)
		label.FontFace = font
		label.TextColor3 = d.Led
		label.TextScaled = true
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, (i - 0.5) / count)
		label.Size = UDim2.fromScale(1 - R.Ink.Padding / R.Ink.UnitCount, R.TagSize / length)
		label.Parent = gui
	end
	gui.Parent = carrier
	local legend = if kind == R.Family.Network
		then "NET  01–08   /   09–20"
		elseif kind == R.Family.Storage then "STORAGE  01–04"
		else "LC   /   OPT  01–08"
	local plate = N.boxAt(cabinet, "TypePlate", 0, R.Face + 0.178, 2.407, 0.55, R.Plate, 0.066, 0, P.Grate, DETAIL)
	code(plate, legend, Enum.NormalId.Front)
end

local function family(index: number): string
	if (index - 1) % R.NetworkPeriod == 0 then
		return R.Family.Network
	elseif index % R.StoragePeriod == 0 then
		return R.Family.Storage
	end
	return R.Family.Compute
end

type Templates = { cabinets: { [string]: Model }, ends: { [number]: Model }, station: Model }
local function row(
	parent: Instance,
	index: number,
	rect: { number },
	count: number,
	templates: Templates,
	sample: boolean
)
	local id = R.id(index)
	local model, flush = Kit.chunk(id)
	local run = R.run(rect, count)
	local v = run.middle

	local kinds = R.Kinds
	for i = 1, count do
		local kind = if sample then kinds[i] else family(i)
		local item = templates.cabinets[kind]:Clone()
		item.Name = string.format("%s_%02d", kind, i)
		item:PivotTo(N.cf(run.start + (i - 0.5) * R.Pitch, v, 0))
		item.Parent = model
	end
	for _, side in R.Sides do
		endPanel(model, templates.ends[side], id, if side < 0 then run.start else run.stop, v, run.cheek, side)
	end
	distribution(model, templates.station, run.start, run.stop, v)
	flush(parent)
end

local function build(parent: Instance, sample: boolean)
	local templates: Templates = { cabinets = {}, ends = {}, station = assemble(R.station(TOP), Instance.new("Model")) }
	templates.station.Name = "Hanger"
	local cheek = R.run(Plan.rows[1], Plan.counts[1]).cheek
	for _, side in R.Sides do
		local trim = assemble(R.endTrim(side, cheek), Instance.new("Model"))
		trim.Name = "EndPanel"
		templates.ends[side] = trim
	end
	local base = assemble(R.common(TOP), Instance.new("Model"))
	for _, kind in R.Kinds do
		local template = assemble(R.front(kind), base:Clone())
		legends(template, kind)
		templates.cabinets[kind] = template
	end
	base:Destroy()
	if sample then
		local rect = table.clone(Plan.rows[1])
		local count = #R.Kinds
		rect[3] -= (Plan.counts[1] - count) * R.Pitch
		row(parent, 1, rect, count, templates, true)
	else
		for index, rect in Plan.rows do
			row(parent, index, rect, Plan.counts[index], templates, false)
		end
		Plant.build(parent, code, assemble)
	end
	templates.station:Destroy()
	for _, trim in templates.ends do
		trim:Destroy()
	end
	for _, template in templates.cabinets do
		template:Destroy()
	end
end

function Racks.sample(parent: Instance)
	build(parent, true)
end
function Racks.build(parent: Instance)
	build(parent, false)
end
return table.freeze(Racks)
