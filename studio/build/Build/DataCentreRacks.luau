--!strict
-- Edit only. Build every reserved machine run and the two feeds, exchanger and service recess.
-- sample(parent) makes one short run with all cabinet families for a detached CSG trial.
local N = require("./DataCentreNative")
local R = require("./DataCentreKitRacks")
local Plant = require("./DataCentreRackPlant")
local P, Kit, Plan = N.P, N.Kit, N.Plan
local geometry = game:GetService("GeometryService")
local OPTIONS = table.freeze({ SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.Box })
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local TOP = Plan.heights.rows[2]
local CSG_TRIES = 2
local Racks = {}

-- Make one union per finish batch, then retain the union's reference frame through Model pivots.
-- Work wholly outside Workspace, including the temporary operands.
local function join(parts: { BasePart }): BasePart
	local first = table.remove(parts, 1)
	assert(first ~= nil, "Empty rack batch")
	if #parts == 0 then
		return first
	end
	local failure = ""
	for _ = 1, CSG_TRIES do
		local ok, result = pcall(function()
			return geometry:UnionAsync(first, parts, OPTIONS)
		end)
		if ok then
			assert(#result == 1, "Rack batch must stay grouped: " .. first.Name)
			local merged: BasePart = result[1]
			merged.Name = first.Name
			merged.Material = first.Material
			merged.Color = first.Color
			merged.Anchored = true
			merged.CanCollide = false
			merged.CanQuery = false
			merged.CanTouch = false
			merged.CastShadow = false
			return merged
		end
		failure = tostring(result)
	end
	error("Racks: cannot union " .. first.Name .. " " .. failure)
end

local function assemble(groups: { R.Group }, cabinet: Model): Model
	local stock = Instance.new("Folder")
	for _, group in groups do
		local parts: { BasePart } = {}
		local finish = P[group.finish]
		for _, p in group.parts do
			local piece: BasePart
			if p.r ~= nil then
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
					if #group.parts == 1 then nil else DETAIL
				)
			end
			table.insert(parts, piece)
		end
		join(parts).Parent = cabinet
	end
	stock:Destroy()
	cabinet.WorldPivot = N.cf(0, 0, 0)
	return cabinet
end

-- A face code is also visible from above, outside the busbars.
local function code(plate: BasePart, id: string, side: Enum.NormalId)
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
	Kit.fitLine(label, row - 2 * d.Unit * R.Ink.Padding, row)
	label.Parent = gui
	gui.Parent = plate
end

local function endPanel(parent: Instance, id: string, u: number, v: number, width: number, side: number)
	local k = R.End
	local half = R.Depth / 2
	local skin = width - k.PlateDepth
	N.boxAt(parent, "Cheek", u + side * skin / 2, v, R.Height / 2, skin, R.Depth, R.Height, 0, P.Grate)
	local x = u + side * (skin + k.Tongue / 2)
	local base = R.Height - k.PlateHeight
	local plate =
		N.boxAt(parent, "Header", x, v, base + k.PlateHeight / 2, k.Tongue, R.Depth, k.PlateHeight, 0, P.Fin, DETAIL)
	local face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
	code(plate, id, face)
	for _, edge in R.Sides do
		N.boxAt(
			parent,
			"Reveal",
			x,
			v + edge * (half - k.Border / 2),
			base / 2,
			k.Tongue,
			k.Border,
			base,
			0,
			P.Oak,
			DETAIL
		)
	end
	local gripU = u + side * (width - R.Grip / 2)
	local gripV = v + side * (half - k.Border)
	for _, s in R.Sides do
		N.boxAt(
			parent,
			"GuardSocket",
			(gripU + x + side * (k.Tongue - R.Grip) / 2) / 2,
			gripV,
			base / 2 + s * R.Shoulder,
			math.abs(gripU - x) - (R.Grip + k.Tongue) / 2,
			k.Border,
			k.Tongue,
			0,
			P.Stainless,
			DETAIL
		)
	end
	N.boxAt(parent, "EndGrip", gripU, gripV, base / 2, R.Grip, R.Grip, 2 * R.Shoulder + k.Ring, 0, P.Oak, DETAIL)
	N.boxAt(
		parent,
		"Brow",
		x + side * k.Tongue,
		v,
		R.Height - k.Border,
		k.Tongue,
		R.Depth - 2 * k.Border,
		R.Rim,
		0,
		P.Ceramic,
		DETAIL
	)
	local pitch = (R.Depth - 2 * k.Border) / k.Slats
	for i = 1, k.Slats do
		N.boxAt(
			parent,
			"Louver",
			x,
			v - half + k.Border + (i - 0.5) * pitch,
			base / 2,
			k.Tongue,
			k.Louver,
			base - 2 * k.Border,
			0,
			P.Black,
			DETAIL
		)
	end
end

local function distribution(parent: Instance, u: number, stop: number, v: number)
	local k = R.End
	local bottom = TOP - R.Rail
	for i, side in R.Sides do
		local y = v + side * R.Shoulder
		local beam = N.box(
			parent,
			"Bus" .. R.Feed[i],
			u,
			y - R.Rail / 2,
			bottom,
			stop,
			y + R.Rail / 2,
			TOP,
			if side > 0 then P.Brass else P.Stainless,
			DETAIL
		)
		for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
			code(beam, R.Feed[i], face)
		end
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
			0,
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
		N.boxAt(
			parent,
			"Crossbar",
			x,
			v,
			bottom - k.Tongue / 2,
			k.Ring,
			R.Depth - k.Border,
			k.Tongue,
			0,
			P.Grate,
			DETAIL
		)
		-- Stand the service strip on the same station as the suspended ladder.
		local inner = v + R.MaintenanceV - k.Tongue
		N.box(
			parent,
			"StripSeat",
			x - k.Tongue / 2,
			inner - k.Tongue,
			bottom,
			x + k.Tongue / 2,
			inner,
			TOP - R.Rim,
			P.Fin,
			DETAIL
		)
		N.cylinder(parent, "Stand", x, v, R.Height, bottom - k.Tongue, k.Tube, P.Fin, DETAIL)
		for _, s in R.Sides do
			N.cylinder(
				parent,
				"TrayDrop",
				x,
				v + R.Tray + s * R.Crown,
				R.LadderHeight,
				bottom - k.Tongue,
				R.Plate,
				P.Stainless,
				DETAIL
			)
		end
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

local function row(
	parent: Instance,
	index: number,
	rect: { number },
	count: number,
	templates: { [string]: Model },
	sample: boolean
)
	local id = R.id(index)
	local model, flush = Kit.chunk(id)
	local run = R.run(rect, count)
	local v = run.middle

	local kinds = R.Kinds
	for i = 1, count do
		local kind = if sample then kinds[i] else family(i)
		local item = templates[kind]:Clone()
		item.Name = string.format("%s_%02d", kind, i)
		item:PivotTo(N.cf(run.start + (i - 0.5) * R.Pitch, v, 0))
		item.Parent = model
	end
	endPanel(model, id, run.start, v, run.cheek, -1)
	endPanel(model, id, run.stop, v, run.cheek, 1)
	distribution(model, run.start, run.stop, v)
	flush(parent)
end

local function build(parent: Instance, sample: boolean)
	local templates: { [string]: Model } = {}
	local base = assemble(R.common(TOP), Instance.new("Model"))
	for _, kind in R.Kinds do
		local template = assemble(R.front(kind), base:Clone())
		legends(template, kind)
		templates[kind] = template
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
		Plant.build(parent, code)
	end
	for _, template in templates do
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
