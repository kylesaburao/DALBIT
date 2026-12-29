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

local function assemble(groups: { R.Group }): Model
	local cabinet = Instance.new("Model")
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
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = id
	label.FontFace = Font.new(d.LabelFont, assert(Enum.FontWeight:FromName(d.LabelFontWeight)))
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
	local x = u + side * (skin + k.PlateDepth / 2)
	local base = R.Height - k.PlateHeight
	local plate = N.boxAt(
		parent,
		"Header",
		x,
		v,
		base + k.PlateHeight / 2,
		k.PlateDepth,
		R.Depth,
		k.PlateHeight,
		0,
		P.Fin,
		DETAIL
	)
	local face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
	code(plate, id, face)
	for _, edge in R.Sides do
		N.boxAt(
			parent,
			"Reveal",
			x,
			v + edge * (half - k.Border / 2),
			base / 2,
			k.PlateDepth,
			k.Border,
			base,
			0,
			P.Brass,
			DETAIL
		)
	end
	local pitch = (R.Depth - 2 * k.Border) / k.Slats
	for i = 1, k.Slats do
		N.boxAt(
			parent,
			"Louver",
			x,
			v - half + k.Border + (i - 0.5) * pitch,
			base / 2,
			k.PlateDepth,
			k.Louver,
			base - 2 * k.Border,
			0,
			P.Black,
			DETAIL
		)
	end
end

local function distribution(parent: Instance, u: number, stop: number, v: number, front: number)
	local k = R.End
	local rail = R.Rail
	local bottom = TOP - rail
	for i, side in R.Sides do
		local y = v + side * R.Shoulder
		local beam = N.box(
			parent,
			"Bus" .. R.Feed[i],
			u,
			y - rail / 2,
			bottom,
			stop,
			y + rail / 2,
			TOP,
			if side > 0 then P.Brass else P.Stainless,
			DETAIL
		)
		for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
			code(beam, R.Feed[i], face)
		end
		local x = if side > 0 then stop - k.Ring else u + k.Ring
		N.cylinder(parent, "EndFeeder", x, y, R.Height, bottom - k.Tongue, k.Tube, P.Hood, DETAIL)
		local roof = N.boxAt(
			parent,
			"RowNumber",
			x - side * R.Pitch / 2,
			v,
			R.Height + k.Tongue / 2,
			R.RoofLength,
			R.RoofLength,
			k.Tongue,
			0,
			P.Fin,
			DETAIL
		)
		code(roof, parent.Name, Enum.NormalId.Top)
		N.boxAt(
			parent,
			"CableSupport",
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
		N.cylinder(parent, "Stand", x, v, R.Height, bottom - k.Tongue, k.Tube, P.Fin, DETAIL)
	end
	N.box(
		parent,
		"OpticalTray",
		u,
		v + front * R.Tray - rail / 2,
		bottom,
		stop,
		v + front * R.Tray + rail / 2,
		TOP - 2 * R.OpticalRadius,
		P.Grate,
		DETAIL
	)
	for _, side in R.Sides do
		N.tube(
			parent,
			"Fibre",
			u,
			v + front * R.Tray + side * k.Tongue,
			TOP - R.OpticalRadius,
			stop,
			v + front * R.Tray + side * k.Tongue,
			TOP - R.OpticalRadius,
			R.OpticalRadius,
			P.Ceramic,
			DETAIL
		)
	end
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
	local id = string.format("C%03d", index)
	local model, flush = Kit.chunk(id)
	local run = R.run(rect, count)
	local v = run.middle
	local front = if v < 0 then 1 else -1
	local yaw = if front == 1 then 0 else 180
	local kinds = R.Kinds
	for i = 1, count do
		local kind = if sample then kinds[i] else family(i)
		local item = templates[kind]:Clone()
		item.Name = string.format("%s_%02d", kind, i)
		item:PivotTo(N.cf(run.start + (i - 0.5) * R.Pitch, v, 0, yaw))
		item.Parent = model
	end
	endPanel(model, id, run.start, v, run.cheek, -1)
	endPanel(model, id, run.stop, v, run.cheek, 1)
	distribution(model, run.start, run.stop, v, front)
	flush(parent)
end

local function build(parent: Instance, sample: boolean)
	local templates: { [string]: Model } = {}
	for _, kind in R.Kinds do
		templates[kind] = assemble(R.cabinet(kind, TOP))
	end
	if sample then
		local rect = table.clone(Plan.rows[1])
		local count = #R.Kinds
		rect[3] -= (Plan.counts[1] - count) * R.Pitch
		row(parent, 1, rect, count, templates, true)
	else
		for index, rect in Plan.rows do
			row(parent, index, rect, Plan.counts[index], templates, false)
		end
		Plant.build(parent)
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
