--!strict
-- Edit-only electronic sand tables. Each console is built about the centre
-- of its footprint. The deck and the relief share a single finished datum.
local N = require("./DataCentreNative")
local T = require("./DataCentreKitTables")
local O = require("./DataCentreKitOperations")
local Rack = require("./DataCentreKitRacks")
local Rounded = require("./DataCentreRounded")
local Relief = require("./DataCentreRelief")
local P, Kit = N.P, N.Kit
local SIDES = table.freeze({ -1, 1 })
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local LED = table.freeze({ decor = true, CastShadow = false, color = Kit.Display.Led })
local UNDERSIDE = T.Deck - T.Fascia
local VIEW = Relief.View
local WEST = "서측 냉각수   WEST / COOLING SUPPLY"
local EAST = "동측 전력   EAST / POWER B"

-- A steel kick plate carries each walnut cheek. Both service faces open
-- below the shoulder, leaving the centre free for the recessed power chase.
local function pedestal(m: Model, x: number, depth: number)
	local w, t = T.Post, T.Plate
	local height = UNDERSIDE - T.Foot
	local foot = T.Foot - O.ToeLine
	N.boxAt(m, "Shoe", x, 0, foot / 2, w + 2 * t, depth + 2 * t, foot, 0, P.Grate)
	N.boxAt(m, "ToeLine", x, 0, T.Foot - O.ToeLine / 2, w - t, depth - t, O.ToeLine, 0, P.Glow, LED)
	N.boxAt(m, "Cheek", x, 0, T.Foot + height / 2, w, depth, height, 0, P.Walnut)
	local hatch = height - 2 * T.Foot
	local z = T.Foot + height / 2
	for _, side in SIDES do
		local face = side * (depth / 2 + t)
		N.boxAt(m, "Access", x, face - side * t / 2, z, w - 4 * t, t, hatch, 0, P.Fin, DETAIL)
		local y = face + side * t / 2
		for i = 1, T.Vents do
			local v = z - hatch / 2 + T.Foot + (i - 1) * T.VentPitch
			N.boxAt(m, "Louvre", x, y, v, w - 8 * t, t, t, 0, P.Stainless, DETAIL)
		end
		N.boxAt(m, "Pull", x, y, z + hatch / 2 - T.Foot, w / 2, t, 2 * t, 0, P.Brass, DETAIL)
	end
end

local function housing(m: Model, site: T.Site)
	local x = site.width / 2 - T.Setback
	for _, side in SIDES do
		pedestal(m, side * x, site.depth - T.Setback)
	end
	local chase = T.Fascia
	N.boxAt(m, "PowerChase", 0, 0, UNDERSIDE - chase / 2, 2 * x - T.Post, chase, chase, 0, P.Grate)
	local z = UNDERSIDE
	local function course(name: string, h: number, inset: number, finish: N.Finish, opts: N.Options?)
		local w, d = site.width - 2 * inset, site.depth - 2 * inset
		local part = Rounded.stock(name, w, d, h, T.Corner - inset, finish, opts)
		part.CFrame = N.cf(0, 0, z + h / 2)
		part.Parent = m
		z += h
	end
	course("Tray", T.Fascia - O.UnderEdge - O.Inlay - O.WritingPad, 2 * T.Plate, P.Grate, nil)
	course("Diffuser", O.UnderEdge, T.Plate, P.Glow, LED)
	course("Binding", O.Inlay, 0, P.Brass, DETAIL)
	course("Deck", O.WritingPad, T.Plate, P.Black, DETAIL)
end

-- Lay the plate's back face flat, text running along the reader's right.
local function legend(m: Model, x: number, y: number, w: number, text: string, color: Color3)
	local part = N.boxAt(m, "Legend", 0, 0, 0, w, T.Plate, T.Legend, 0, P.Hood, DETAIL)
	part.CFrame = N.cf(x, y, T.Deck + T.Plate / 2) * CFrame.Angles(-math.pi / 2, 0, 0)
	local d = Kit.Display
	local row = d.Unit * Rack.Ink.UnitCount
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = row / part.Size.Y
	gui.MaxDistance = 2 * Rack.Height / N.MetresPerStud
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace =
		Font.new(d.LabelFont, (assert(Enum.FontWeight:FromName(d.LabelFontWeight), "Missing label weight")))
	label.TextColor3 = color
	Kit.fitLine(label, row - 2 * d.Unit * Rack.Ink.Padding, row)
	label.Parent = gui
	gui.Parent = part
end

local function key(m: Model, site: T.Site, view: string)
	local y = (site.depth + site.fieldDepth) / 4
	local pitch = site.fieldWidth / 3
	local w = pitch - T.Plate
	local led = Kit.Display.Led
	if view == VIEW.Command then
		legend(m, -pitch, -y, w, WEST, led)
		legend(m, 0, -y, w, "관제   COMMAND / WALKWAYS", led)
		legend(m, pitch, -y, w, EAST, led)
	else
		legend(m, -pitch / 2, -y, w + pitch, if view == VIEW.West then WEST else EAST, led)
		legend(m, pitch, -y, w, "북   ← +V      동   ↑ +U", led)
	end
	legend(m, -pitch, y, w, "서버   RACKS", P.Stainless[2])
	legend(m, 0, y, w, "◆   현위치   YOU ARE HERE", P.Brass[2])
	legend(m, pitch, y, w, "설비   PLANT / CORE", P.Brass[2])
end

local function assemble(parent: Instance, site: T.Site, view: string)
	local m = N.model(parent, "SandTable" .. view)
	m.WorldPivot = N.cf(0, 0, 0)
	housing(m, site)
	key(m, site, view)
	Relief.build(m, view, site.fieldWidth, site.fieldDepth, T.Deck, site.u, site.v)
	m:PivotTo(N.cf(site.u, site.v, site.h, site.yaw))
end

local Tables = {}
function Tables.build(parent: Instance, room: Model)
	assemble(room, T.Command, VIEW.Command)
	assemble(parent, T.West, VIEW.West)
	assemble(parent, T.East, VIEW.East)
end

return table.freeze(Tables)
