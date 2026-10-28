-- Dalbit build kit: plan -> world mapping, palette, finish details, slice extents and
-- part helpers. The Build module and build code run through execute_luau require this
-- module; plan coordinates come from the sibling Plan module (generated from
-- render_plan.py).
-- Mirror of studio/build/Kit.luau in the project folder.
local Plan = require(script.Parent.Plan)

local Kit = {}
Kit.Plan = Plan

-- World placement. Plan x -> world +X, plan y (north) -> world -Z, plan z -> world +Y.
-- The plate's south-west corner is at world (0, Y0, 0); Y0 is the world height of the
-- single height datum (lower finished floor, plan z = 0).
Kit.Y0 = 0

function Kit.world(x, y, z)
	return Vector3.new(x, Kit.Y0 + z, -y)
end

-- A yaw in plan terms (degrees, counter-clockwise from plan +x toward plan +y) is a
-- positive rotation about world +Y under this mapping.
function Kit.yaw(deg)
	return CFrame.Angles(0, math.rad(deg), 0)
end

-- Vertical-slice bay (plan coordinates). West edge: the east water channel's east
-- face. North edge of the interior strip: the cruciform column's south tip. The
-- portal strip runs on to the 4-stud grid line past the north parked panel of the
-- 14-wide sliding opening, so the opening is whole.
local door = Plan.PORTAL_DOOR
local grid = 4
Kit.SLICE = {
	x0 = Plan.CHANNELS[2][3],
	x1 = Plan.PORTAL_X1,
	y0 = 0,
	y1 = Plan.CROSS[2] - Plan.CROSS_SPAN / 2,
	portalY1 = math.ceil((door[2] + (door[2] - door[1]) / 2) / grid) * grid,
}

-- Finishes: built-in materials only. Values chosen for the vertical slice
-- (README section 7 records them).
local M = Enum.Material
local rgb = Color3.fromRGB
Kit.Palette = {
	Stone = { M.Limestone, rgb(214, 204, 186) },        -- warm stone floor
	Paving = { M.Limestone, rgb(200, 192, 178) },       -- portal paving
	Oak = { M.Wood, rgb(212, 188, 152) },              -- pale oak
	Walnut = { M.Wood, rgb(104, 74, 52) },
	Concrete = { M.Concrete, rgb(158, 153, 145) },      -- raw board-formed concrete
	BlackStone = { M.Slate, rgb(52, 49, 46) },
	Brass = { M.Metal, rgb(181, 146, 88) },
	Stainless = { M.Metal, rgb(176, 178, 178) },
	Glass = { M.Glass, rgb(196, 210, 214), Transparency = 0.75 },
	Fin = { M.Metal, rgb(92, 84, 74) },                 -- dark bronze
	Hood = { M.SmoothPlastic, rgb(26, 25, 24) },        -- matte black
	Lawn = { M.Grass, rgb(98, 124, 72) },
	Fabric = { M.Fabric, rgb(232, 224, 208), Transparency = 0.15 }, -- cabana cream
	Glow = { M.Neon, rgb(128, 106, 82) },               -- recessed diffusers only; low value so it never reads as neon
	Ember = { M.Neon, rgb(110, 52, 28) },               -- under a dark grate only
	Grate = { M.Metal, rgb(40, 38, 36) },
	Invisible = { M.SmoothPlastic, rgb(255, 255, 255), Transparency = 1 },
	Charcoal = { M.Concrete, rgb(86, 82, 78) },         -- lower floor (HWA, UMBRA) walls and ceiling
	Black = { M.SmoothPlastic, rgb(18, 18, 18) },       -- ECLIPSE walls, ceiling and floor: matte black
}
-- Which palette entry each piece uses, where the choice is a finish decision.
Kit.Finish = {
	GrillRim = Kit.Palette.Brass,
	LobbyFloor = Kit.Palette.BlackStone,      -- lift lobby: dark stone, brass lift doors
	LobbyWall = Kit.Palette.BlackStone,
	LiftDoor = Kit.Palette.Brass,
	CoreDoor = Kit.Palette.Brass,
	ServiceDoor = Kit.Palette.Stainless,
	FireDoor = Kit.Palette.Fin,
	KitchenWall = Kit.Palette.Stainless,
	StairConcrete = Kit.Palette.Concrete,
	-- light shaft: a cream lantern inside its glass skin; the palette's cream fabric without its
	-- transparency, because Roblox does not draw a transparent part behind Glass
	ShaftCore = { Kit.Palette.Fabric[1], Kit.Palette.Fabric[2] },
	ShaftSkin = Kit.Palette.Glass,
	HwaWall = Kit.Palette.Charcoal,           -- lower HWA: board-formed charcoal walls, charcoal ceiling
	HwaCeiling = Kit.Palette.Charcoal,
	HwaFloor = Kit.Palette.BlackStone,        -- lower HWA: dark slate tiles
	UmbraWall = Kit.Palette.Charcoal,         -- walnut panelling comes with fit-out
	UmbraCeiling = Kit.Palette.Charcoal,
	UmbraFloor = Kit.Palette.Walnut,
	EclipseWall = Kit.Palette.Black,
	EclipseCeiling = Kit.Palette.Black,
	EclipseFloor = Kit.Palette.Black,
	RoomWall = Kit.Palette.Walnut,            -- private rooms
	ClubDoor = Kit.Palette.Charcoal,          -- ECLIPSE flush door (HWA side)
	ClubInnerDoor = Kit.Palette.Black,
}

-- One warm colour temperature for every light; the seated hood warms toward the second.
-- Fire is the one exception: grill ember lights.
Kit.LightColor = rgb(255, 196, 140)
Kit.LightColorSeated = rgb(255, 176, 112)
Kit.LightColorEmber = rgb(255, 156, 84)

-- Detailing that the plan does not dimension. One entry per value.
Kit.Detail = {
	-- concrete and recessed lines
	BAND = 2,               -- board-formed concrete: height of one board band
	TONE = 5,               -- board-formed concrete: +/- RGB step between alternate bands
	BRASS_LINE = 0.3,       -- recessed brass line (deck edge, vent): height
	BRASS_LINE_D = 0.1,     -- deck edge brass line depth, centred on the band's back face
	RECESS = 0.15,          -- depth of recessed lines / protrusion of brass rings
	RING_H = 0.3,           -- column brass ring height
	-- glass, mullions, fins
	GLASS_T = 0.3,          -- glass thickness
	MULLION = 0.3,          -- mullion, frame, sill and head face width
	FIN_T = 0.6,            -- facade fin thickness
	SHOE_H = 0.5,           -- glass balustrade shoe height
	SHOE_D = 0.6,           -- glass balustrade shoe depth
	-- floors
	JOINT = 0.1,            -- stone tile / paving joint width
	FINISH_T = 0.2,         -- floor finish (tiles, paving) thickness on top of the slab
	TILE_TONE = 3,          -- tiles: +/- RGB range of the per-tile tone
	STONE_SEED = 1044,      -- interior stone floor tone seed
	PAVING_SEED = 144200,   -- portal paving tone seed
	KERB = 0.4,             -- lawn kerb width
	-- oak raft and soffit
	FASCIA_T = 0.6,         -- raft fascia thickness
	RAFT_SLAT_D = 0.7,      -- raft slat depth below the raft underside
	TOP_PANEL_T = 0.2,      -- raft top panel thickness
	DIFFUSER_T = 0.1,       -- glow diffuser and glow strip thickness
	HANGER = 0.2,           -- raft hanger section
	HANGER_INSET = 2,       -- raft hanger from the raft corner, each way
	CARRIER_T = 0.1,        -- hidden light carrier thickness
	GLOW_W = 0.3,           -- soffit glow strip and carrier width
	-- lights (brightness, range in studs)
	RAFT_DOWN_BRIGHTNESS = 1.2,
	RAFT_DOWN_RANGE = 25,
	RAFT_UP_BRIGHTNESS = 0.5,
	RAFT_UP_RANGE = 24,
	SOFFIT_BRIGHTNESS = 0.6,
	SOFFIT_RANGE = 52,
	HOOD_LIGHT_BRIGHTNESS = 1.5,
	HOOD_LIGHT_RANGE = 16,
	HOOD_LIGHT_ANGLE = 100, -- degrees
	EMBER_BRIGHTNESS = 0.8,
	EMBER_RANGE = 7,
	-- grill table, chairs, hood, vent
	PEDESTAL_D = 3,         -- table pedestal depth across the table
	SEAT_T = 0.4,           -- chair seat thickness
	BACK_T = 0.5,           -- chair back thickness
	BASE_INSET = 0.2,       -- chair base inset from the seat sides and front
	RIM_T = 0.2,            -- grill rim width
	EMBER_PIT = 0.5,        -- ember surface below the table top
	EMBER_T = 0.2,          -- ember bed thickness
	PAN_T = 0.1,            -- grill pan under the embers
	GRATE_BAR = 0.15,       -- grate bar section
	GRATE_PITCH = 0.4,      -- grate bar spacing
	GRATE_DROP = 0.1,       -- grate top below the table top
	HOOD_WALL = 0.3,        -- hood wall thickness
	HOOD_CAVITY = 0.8,      -- open cavity from the hood's bottom edge up to the diffuser top
	ROD = 0.3,              -- hood rod section
	CSG_OVERRUN = 0.1,      -- a subtracted shape runs this far past the faces it cuts
	-- seating response (Build.SeatResponse)
	HOOD_DROP = 0.8,        -- studs the hood lowers while anyone sits
	TWEEN_TIME = 2.5,       -- seconds
	-- cabana
	POST = 1,               -- cabana post section
	FABRIC_T = 0.1,         -- canopy and drape thickness
	DRAPE_HEM = 0.3,        -- drape bottom above the lawn
	PLEAT_W = 1,            -- drape pleat width
	PLEAT_STEP = 0.15,      -- alternate pleats step inward by this much
	-- full shell
	LEAF_T = 0.4,           -- door leaf thickness
	LOBBY_CEILING_T = 0.5,  -- lift lobby ceiling slab
	SHAFT_INSET = 1,        -- light shaft: glow core inset inside its glass skin
	PLANK = 4,              -- UMBRA walnut floor board width (boards run north-south)
	INTERIOR_SEED = 2044,   -- main-floor stone outside the slice bay
	WING_SEED = 2200,       -- east-wing stone
	PAVING_N_SEED = 2112,   -- portal paving north of the slice strip
	LOBBY_SEED = 2138,      -- lift lobby dark stone, main floor
	LOWER_LOBBY_SEED = 2118,
	HWA_SEED = 2005,        -- lower HWA slate
	-- temporary slice bounds
	BOUND_T = 0.5,          -- invisible bound wall thickness
	SPAWN = 6,              -- spawn pad side
}
-- Mullion, jamb, sill, head and panel frame depth: twice the glass.
Kit.Detail.MULLION_D = 2 * Kit.Detail.GLASS_T

-- Board-formed bands between z0 and z1: a list of {za, zb, tone} with tone +1/-1.
function Kit.bands(z0, z1)
	local n = math.max(1, math.floor((z1 - z0) / Kit.Detail.BAND + 0.5))
	local h = (z1 - z0) / n
	local out = {}
	for i = 0, n - 1 do
		table.insert(out, { z0 + i * h, z0 + (i + 1) * h, (i % 2 == 0) and 1 or -1 })
	end
	return out
end

function Kit.tone(color, step)
	local function c(v)
		return math.clamp(v * 255 + step, 0, 255)
	end
	return rgb(c(color.R), c(color.G), c(color.B))
end

-- Apply a palette finish to a part. opts: Transparency, Reflectance, CastShadow,
-- CanCollide, decor (CanCollide/CanTouch off for purely decorative pieces), color
-- (override), material (override).
function Kit.finish(p, finish, opts)
	opts = opts or {}
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = opts.material or finish[1]
	p.Color = opts.color or finish[2]
	p.Transparency = opts.Transparency or finish.Transparency or 0
	p.Reflectance = opts.Reflectance or 0
	if opts.CastShadow ~= nil then
		p.CastShadow = opts.CastShadow
	elseif p.Transparency > 0 then
		p.CastShadow = false
	end
	if opts.decor then
		p.CanCollide = false
		p.CanTouch = false
	elseif opts.CanCollide ~= nil then
		p.CanCollide = opts.CanCollide
	end
	return p
end

-- Axis-aligned box from plan extents.
function Kit.box(parent, name, x0, y0, z0, x1, y1, z1, finish, opts)
	local p = Instance.new((opts and opts.className) or "Part")
	p.Name = name
	p.Size = Vector3.new(math.abs(x1 - x0), math.abs(z1 - z0), math.abs(y1 - y0))
	p.CFrame = CFrame.new(Kit.world((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- Box by plan centre and size (sx along plan x, sy along plan y, sz vertical),
-- turned by a plan yaw in degrees.
function Kit.boxAt(parent, name, cx, cy, cz, sx, sy, sz, yawDeg, finish, opts)
	local p = Instance.new((opts and opts.className) or "Part")
	p.Name = name
	p.Size = Vector3.new(sx, sz, sy)
	p.CFrame = CFrame.new(Kit.world(cx, cy, cz)) * Kit.yaw(yawDeg or 0)
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- Vertical cylinder centred on plan (cx, cy) from z0 to z1.
function Kit.cylinder(parent, name, cx, cy, z0, z1, r, finish, opts)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(z1 - z0, 2 * r, 2 * r)
	p.CFrame = CFrame.new(Kit.world(cx, cy, (z0 + z1) / 2)) * CFrame.Angles(0, 0, math.pi / 2)
	Kit.finish(p, finish, opts)
	p.Parent = parent
	return p
end

-- base minus each cutter, as a union named `name` in parent, finished like a part
-- (the union keeps base's CFrame). base and the cutters are unparented parts; CSG needs
-- one of them in the DataModel, so base waits in ServerStorage while it is cut.
function Kit.subtract(parent, name, base, cutters, finish, opts)
	base.Parent = game:GetService("ServerStorage")
	local u = base:SubtractAsync(cutters)
	base:Destroy()
	for _, c in cutters do
		c:Destroy()
	end
	u.Name = name
	u.UsePartColor = true
	Kit.finish(u, finish, opts)
	u.Parent = parent
	return u
end

-- Hidden light carrier: a transparent, non-colliding, shadowless part with one light.
function Kit.light(part, className, props)
	local l = Instance.new(className)
	l.Color = Kit.LightColor
	l.Shadows = true
	for k, v in props or {} do
		l[k] = v
	end
	l.Parent = part
	return l
end

-- parent.<name> folder, created on demand.
function Kit.folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

-- Chunked building: build into a Model outside the DataModel, then flush(folder)
-- parents it and yields, per the MCP chunking guidance.
function Kit.chunk(name)
	local m = Instance.new("Model")
	m.Name = name
	return m, function(folder)
		m.Parent = folder
		task.wait()
		return m
	end
end

return Kit
