-- Glorious K-BBQ build kit: plan -> world mapping, palette, slice extents and part
-- helpers. Build code run through execute_luau requires this module; plan
-- coordinates come from the sibling Plan module (generated from render_plan.py).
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
	Oak = { M.Wood, rgb(196, 158, 110) },
	Walnut = { M.Wood, rgb(104, 74, 52) },
	Concrete = { M.Concrete, rgb(158, 153, 145) },      -- raw board-formed concrete
	BlackStone = { M.Slate, rgb(52, 49, 46) },
	Brass = { M.Metal, rgb(181, 146, 88) },
	Stainless = { M.Metal, rgb(176, 178, 178) },
	Glass = { M.Glass, rgb(196, 210, 214), Transparency = 0.75 },
	Fin = { M.Metal, rgb(92, 84, 74) },                 -- dark bronze
	Hood = { M.SmoothPlastic, rgb(26, 25, 24) },        -- matte black
	Lawn = { M.Grass, rgb(98, 124, 72) },
	Fabric = { M.Fabric, rgb(232, 224, 208) },          -- cabana cream
	Glow = { M.Neon, rgb(128, 106, 82) },               -- recessed diffusers only; low value so it never reads as neon
	Ember = { M.Neon, rgb(110, 52, 28) },               -- under a dark grate only
	Grate = { M.Metal, rgb(40, 38, 36) },
	Invisible = { M.SmoothPlastic, rgb(255, 255, 255), Transparency = 1 },
}

-- One warm colour temperature for every light; the seated hood warms toward the second.
Kit.LightColor = rgb(255, 196, 140)
Kit.LightColorSeated = rgb(255, 176, 112)

-- Slice detailing that the plan does not dimension.
Kit.Detail = {
	BAND = 2,          -- board-formed concrete: height of one board band
	TONE = 5,          -- board-formed concrete: +/- RGB step between alternate bands
	BRASS_LINE = 0.3,  -- recessed brass line in the deck edge band: height
	RECESS = 0.15,     -- depth of recessed lines / protrusion of brass rings
	RING_H = 0.3,      -- column brass ring height
	GLASS_T = 0.3,     -- glass thickness
	MULLION = 0.3,     -- mullion face width
	FIN_T = 0.6,       -- facade fin thickness
	JOINT = 0.1,       -- stone tile / paving joint width
	FINISH_T = 0.2,    -- floor finish (tiles, paving) thickness on top of the slab
}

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

-- opts: Transparency, Reflectance, CastShadow, CanCollide, decor (CanCollide/CanTouch
-- off for purely decorative pieces), color (override), material (override).
local function apply(p, finish, opts)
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
	apply(p, finish, opts)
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
	apply(p, finish, opts)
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
	apply(p, finish, opts)
	p.Parent = parent
	return p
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

-- Workspace.KBBQ.VerticalSlice.<system>, created on demand.
function Kit.folder(system)
	local function child(parent, name)
		local f = parent:FindFirstChild(name)
		if not f then
			f = Instance.new("Folder")
			f.Name = name
			f.Parent = parent
		end
		return f
	end
	local slice = child(child(workspace, "KBBQ"), "VerticalSlice")
	return system and child(slice, system) or slice
end

-- Chunked building: build into a Model outside the DataModel, then flush() parents it
-- into the system folder and yields, per the MCP chunking guidance.
function Kit.chunk(system, name)
	local m = Instance.new("Model")
	m.Name = name
	return m, function()
		m.Parent = Kit.folder(system)
		task.wait()
		return m
	end
end

return Kit
