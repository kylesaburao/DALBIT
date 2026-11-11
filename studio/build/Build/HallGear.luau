--!strict
-- The entrance hall booth's gear (brief 61 item 118; docs/detail-notes/61/cdj-booth.md): Build's thin glue over
-- HallGearLayout's pieces. Each unit (two players, the mixer, the cables behind them, the headphones) is a Model of its
-- own, named from Kit.HallGear.Names.Model and filled with parts named from Names.Part, on the console's top. A piece
-- that carries a screen (Layout's gui) gets a SurfaceGui named from Names.Gui, lit by itself (Kit.HallGear's
-- GuiLightInfluence), with a black Frame (Names.Backing) filling it for a client to draw over; no Neon, no light.
-- Every part is decor: no collision, no touch, no shadow.
--   HallGear.site() -> HallGearLayout.Site          -- the console, the DJ's spot and the prompt's point, from Plan
--   HallGear.elements() -> {HallGearLayout.Element}  -- the units, placed against their keep-out volumes (pure)
--   HallGear.build(f)                                -- one chunk per unit into folder f
-- Replaces Props.djGear in PropZones.Main.Hall; ECLIPSE's Club.djGear is separate. ModuleScript at
-- ServerStorage.DalbitBuild.Build.HallGear. Mirror of studio/build/Build/HallGear.luau. Test:
-- studio/build/tests/hall_gear.luau.
local Kit = require("../Kit")
local Layout = require("./HallGearLayout")

local Plan, P, G = Kit.Plan, Kit.Palette, Kit.HallGear
local ROLE, SHAPE, FACE = Layout.Role, Layout.Shape, Layout.Face

local DECOR = table.freeze({ decor = true, CastShadow = false })
-- each role's palette entry
local FINISH = table.freeze({
	[ROLE.Body] = P.Hood,
	[ROLE.Plate] = P.Grate,
	[ROLE.Face] = P.Hood,
	[ROLE.Cap] = P.Hood,
	[ROLE.Rim] = P.Brass,
	[ROLE.Platter] = P.Grate,
	[ROLE.Slot] = P.Grate,
	[ROLE.Pointer] = P.Brass,
	[ROLE.Cable] = P.Hood,
})
local FACES = table.freeze({
	[FACE.Top] = Enum.NormalId.Top,
	[FACE.Back] = Enum.NormalId.Back,
})

local HallGear = {}

function HallGear.site(): Layout.Site
	return Layout.siteOf(Plan)
end

function HallGear.elements(): { Layout.Element }
	local site = HallGear.site()
	return Layout.place(site, G, Layout.reserve(site, G))
end

-- A screen on `part`: a SurfaceGui lit by itself, a black Frame filling it.
local function screen(part: BasePart, gui: Layout.Gui)
	local face = FACES[gui.face]
	assert(face ~= nil, "HallGear: no face named " .. gui.face)
	local sg = Instance.new("SurfaceGui")
	sg.Name = gui.name
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = G.GuiPPS
	sg.LightInfluence = G.GuiLightInfluence
	local backing = Instance.new("Frame")
	backing.Name = G.Names.Backing
	backing.Size = UDim2.fromScale(1, 1)
	backing.BorderSizePixel = 0
	backing.BackgroundColor3 = Kit.Display.PlateSolid
	backing.BackgroundTransparency = Kit.Display.PlateSolidTransparency
	backing.Parent = sg
	sg.Parent = part
end

local function part(m: Instance, p: Layout.Piece): BasePart
	local finish = FINISH[p.role]
	assert(finish ~= nil, "HallGear: no finish for the role " .. p.role)
	local made: BasePart
	if p.shape == SHAPE.Disc then
		made = Kit.cylinder(m, p.name, p.x, p.y, p.z - p.sz / 2, p.z + p.sz / 2, p.sa / 2, finish, DECOR) :: BasePart
	else
		made = Kit.boxAt(m, p.name, p.x, p.y, p.z, p.sa, p.sb, p.sz, 0, finish, DECOR) :: BasePart
	end
	if p.pitch ~= 0 then
		made.CFrame = made.CFrame * CFrame.Angles(math.rad(p.pitch), 0, 0)
	end
	if p.gui ~= nil then
		screen(made, p.gui)
	end
	return made
end

function HallGear.build(f: Instance): { Instance }
	local out: { Instance } = {}
	for _, e in HallGear.elements() do
		local m, flush = Kit.chunk(e.name)
		for _, p in e.pieces do
			part(m, p)
		end
		table.insert(out, flush(f))
	end
	return out
end

return HallGear
