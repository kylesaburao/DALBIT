--!strict
-- Outer gallery hang in residence metres. Build once into Detail.Gallery
-- in construction space. The shell owns the substrate and window reveals.
-- On an existing hang call refine only, into an empty Gallery.Edition.
local N = require("./ResidenceNative")
local Plan = require("./ResidenceGalleryPlan")
local Edition = require("./ResidenceGalleryEdition")
local Shell = require("./ResidenceShell")
local Kit, P, M = N.Kit, N.P, N.MetresPerStud
local D = Kit.Detail
local SEAM = D.SEAM_W * M
local LEAF = SEAM / 2
local LINE = D.BRASS_LINE_D * M
local REBATE = D.ART_GAP * M
local LINING = D.FINISH_T * M
local MAT_BACK = LINING + LINE + LEAF
local EDITION = "Edition"
local DECOR = table.freeze({ decor = true, CastShadow = false })
local BOTH = table.freeze({ -1, 1 })
local NAMES = table.freeze({ layer = "Ridge", disc = "Roundel", fold = "Fold", strip = "Inlay", patch = "Patch" })
type Bay = Plan.Bay
type Finish = N.Finish
type Panel = { parent: Model, origin: CFrame }

-- Wall-local +X right, +Y up, +Z toward the viewer. Reliefs are made
-- from sheets laid face-to-face. The artwork datum is the face of the mat.
local function mount(p: Panel, name: string, part: BasePart, size: Vector3, pose: CFrame, finish: Finish): BasePart
	part.Name = name
	part.Size = size / M
	part.CFrame = p.origin * pose
	Kit.finish(part, finish, DECOR)
	part.Parent = p.parent
	return part
end

local function panel(
	p: Panel,
	name: string,
	x: number,
	y: number,
	back: number,
	w: number,
	h: number,
	depth: number,
	finish: Finish
): BasePart
	local centre = CFrame.new(x / M, y / M, (back + depth / 2) / M)
	return mount(p, name, Instance.new("Part"), Vector3.new(w, h, depth), centre, finish)
end

local function disc(p: Panel, x: number, y: number, layer: number, diameter: number, finish: Finish, name: string?)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	local pose = CFrame.new(x / M, y / M, (layer + 0.5) * LEAF / M) * CFrame.Angles(0, math.pi / 2, 0)
	mount(p, name or NAMES.disc, part, Vector3.new(LEAF, diameter, diameter), pose, finish)
end

-- The valley follows the eye down through three nested silhouettes.
-- Each strip shares the next strip's end height and the same baseline.
local DISTANT = table.freeze({ 0.66, 0.84, 0.72, 0.79, 0.61, 0.54, 0.43, 0.56, 0.67 })
local MIDDLE = table.freeze({ 0.4, 0.55, 0.44, 0.48, 0.32, 0.24, 0.33, 0.4, 0.52 })
local NEAR = table.freeze({ 0.26, 0.21, 0.15, 0.07, 0.1, 0.14, 0.19, 0.31, 0.28 })
local function ink(p: Panel, w: number, h: number, hand: number)
	local function ridge(points: { number }, layer: number, finish: Finish)
		local pitch = w / (#points - 1)
		for i = 2, #points do
			local x = hand * ((i - 1.5) * pitch - w / 2)
			local a, b = points[i - 1] * h, points[i] * h
			local low = math.min(a, b)
			local base = -h / 2
			panel(p, NAMES.layer, x, base + low / 2, layer * LEAF, pitch, low, LEAF, finish)
			local pose = CFrame.new(x / M, (base + (a + b) / 2) / M, (layer + 0.5) * LEAF / M)
				* CFrame.Angles(0, hand * math.sign(b - a) * math.pi / 2, 0)
			mount(p, NAMES.layer, Instance.new("WedgePart"), Vector3.new(LEAF, math.abs(a - b), pitch), pose, finish)
		end
	end
	ridge(DISTANT, 0, P.Concrete)
	ridge(MIDDLE, 1, P.Charcoal)
	ridge(NEAR, 2, P.Hood)
	disc(p, hand * w / 4, h / 4, 0, h / 4, P.Brass)
end

-- Unequal patches separated by the exposed seams of two linen grounds.
-- The colour sequence turns with the second leaf of the diptych.
local CLOTH = table.freeze({ P.TealVelvet, P.OatmealLinen, P.Oxblood, P.CharcoalWool, P.Fabric })
local function weave(p: Panel, w: number, h: number, hand: number)
	local function patch(x: number, w0: number, y0: number, y1: number, index: number)
		local finish = CLOTH[(index - 1) % #CLOTH + 1]
		panel(p, NAMES.patch, x, (y0 + y1) / 2, 0, w0 - LEAF, y1 - y0 - LEAF, LEAF, finish)
	end
	Edition.cloth(hand, w, h, function(x, pitch, split, index)
		patch(x, pitch, -h / 2, split, index)
		patch(x, pitch, split, h / 2, index + 1)
		panel(p, NAMES.fold, x, split + SEAM, LEAF, pitch - LEAF, LEAF, LEAF, P.OatmealLinen)
	end)
end

-- Small glazed slips in a rising double wave. The return crests are
-- individual white ceramic buttons over a dark textile bed.
local function tiles(p: Panel, w: number, h: number, hand: number)
	Edition.wave(hand, w, h, REBATE, function(x, pitch, top)
		panel(p, "Glaze", x, (top - h) / 2, 0, pitch - SEAM, top, LEAF, P.Celadon)
		disc(p, x, top - h / 2 + pitch / 2, 0, pitch - SEAM, P.Ceramic)
	end)
end

-- A brass balance with a dark lacquer weight and a stepped counterweight.
local function mobile(p: Panel, w: number, h: number, hand: number)
	local size = math.min(w, h)
	local y = h / 4
	panel(p, "Beam", 0, y, 0, w * 0.87, LINE, LEAF, P.Brass)
	for _, side in BOTH do
		local x, drop, length = Edition.weight(w, h, side, hand, LINE)
		panel(p, "Wire", x, y - (length + LINE) / 2, 0, LEAF, length, LEAF, P.Fin)
		if side == hand then
			disc(p, x, drop - size / 6, 0, size / 3, P.Lacquer)
			disc(p, x, drop - size / 6, 1, size / 7, P.Brass)
		else
			for i = 1, 3 do
				local step = size / 18
				panel(p, NAMES.strip, x, drop - step * (i - 0.5), 0, i * step * 2, step, LEAF, P.TealVelvet)
			end
		end
	end
end

-- West vista: moon above water, flanked by a pair of tapering reed beds.
local function moon(p: Panel, w: number, h: number, hand: number)
	local x, y, size = Edition.moon(w, h, hand)
	disc(p, x, y, 0, size * 0.6, P.Brass)
	disc(p, x + hand * LEAF, y, 1, size * 0.55, P.Ceramic)
	for i = 1, 5 do
		local width = size * (0.48 - i / 16)
		panel(p, NAMES.strip, x + LINE * math.sin(i), -h * (0.18 + i / 20), 0, width, LEAF, LEAF, P.Brass)
	end
	for _, side in BOTH do
		for i = 1, 6 do
			local station, height = Edition.reed(w, h, side, i)
			panel(p, "Reed", station, (height - h) / 2, 0, LEAF, height, LEAF, P.Oak)
		end
	end
end

local ART = table.freeze({
	ink = table.freeze({ draw = ink, ground = P.Ceramic, lining = P.OatmealLinen }),
	tiles = table.freeze({ draw = tiles, ground = P.TealVelvet, lining = P.Oak }),
	weave = table.freeze({ draw = weave, ground = P.CharcoalWool, lining = P.Oak }),
	mobile = table.freeze({ draw = mobile, ground = P.OatmealLinen, lining = P.Walnut }),
	moon = table.freeze({ draw = moon, ground = P.Lacquer, lining = P.Walnut }),
})

local function lining(p: Panel, bay: Bay)
	local bottom = D.SKIRTING_H * M
	local top = bay.centre + bay.height / 2 + 5 * REBATE
	local width = bay.span
	local height = top - bottom
	local mid = (bottom + top) / 2
	panel(p, "Shadow", 0, mid, 0, width, height, LEAF, P.Fin)
	local count = math.ceil(width / (D.ART_PITCH * M))
	local pitch = width / count
	for i = 1, count do
		local x = (i - 0.5) * pitch - width / 2
		panel(p, "Lining", x, mid, LEAF, pitch - LEAF, height, LINING - LEAF, ART[bay.medium].lining)
	end
	for _, side in BOTH do
		panel(p, NAMES.strip, 0, mid + side * (height - LINE) / 2, LINING, width, LINE, LEAF, P.Brass)
	end
end

-- A shallow bronze wash bar on twin stand-offs. Its diffuser faces down
-- across the frame and stays above head height.
local function wash(p: Panel, bay: Bay)
	local width = bay.width * 0.7
	local y = bay.centre + bay.height / 2 + 2 * REBATE
	local arm, plate, bar = D.PICTURE_ARM * M, D.PICTURE_PLATE * M, D.PICTURE_BAR * M
	for _, side in BOTH do
		local x = side * width / 3
		panel(p, "Socket", x, y, LINING, plate, plate, LINE, P.Fin)
		panel(p, "Arm", x, y, LINING + LINE, LINE, LINE, arm - LINE, P.Brass)
	end
	panel(p, "Shade", 0, y, LINING + arm, width, bar, bar, P.Fin)
	local depth = D.DIFFUSER_T * M
	local light = panel(p, "Lens", 0, y - (bar + depth) / 2, LINING + arm, width - 2 * bar, depth, bar, P.Glow)
	Kit.light(light, "CaseGlow")
end

local function surface(p: Panel, bay: Bay, paper: Edition.Paper): Panel
	local datum = p.origin * CFrame.new(paper.x / M, bay.centre / M, (MAT_BACK + LEAF) / M)
	return { parent = p.parent, origin = datum }
end

local function frame(p: Panel, bay: Bay, paper: Edition.Paper)
	local x, w = paper.x, paper.width
	local h = bay.height
	panel(p, "Frame", x, bay.centre, LINING, w, h, LINE, P.Fin)
	panel(p, "Fillet", x, bay.centre, LINING + LINE, w - SEAM, h - SEAM, LEAF, P.Brass)
	w, h = w - 2 * REBATE, h - 2 * REBATE
	local art = ART[bay.medium]
	panel(p, "Mat", x, bay.centre, MAT_BACK, w, h, LEAF, art.ground)
	art.draw(surface(p, bay, paper), paper.w, paper.h, paper.hand)
end

local function refine(parent: Instance)
	assert(#parent:GetChildren() == 0, "ResidenceGallery.refine requires an empty folder")
	for index, bay in Plan.bays do
		local m, flush = Kit.chunk(bay.name)
		local p = { parent = m, origin = N.cf(bay.u, bay.v, 0, bay.yaw) }
		for _, paper in Edition.papers(bay, index, REBATE) do
			local mat = surface(p, bay, paper)
			for _, mark in Edition.marks(bay, paper, LEAF, LINE, REBATE) do
				local finish = P[mark.colour]
				if mark.round then
					disc(mat, mark.x, mark.y, mark.layer, mark.w, finish, mark.name)
				else
					local pose = CFrame.new(mark.x / M, mark.y / M, (mark.layer + 0.5) * LEAF / M)
						* CFrame.Angles(0, 0, mark.angle)
					mount(mat, mark.name, Instance.new("Part"), Vector3.new(mark.w, mark.h, LEAF), pose, finish)
				end
			end
		end
		flush(parent)
	end
end

local function build(parent: Instance)
	for _, view in Shell.views() do
		Plan.checkView(view.face, view.lo - Shell.jamb, view.hi + Shell.jamb)
	end
	for index, bay in Plan.bays do
		local m, flush = Kit.chunk(bay.name)
		local p = { parent = m, origin = N.cf(bay.u, bay.v, 0, bay.yaw) }
		lining(p, bay)
		wash(p, bay)
		for _, paper in Edition.papers(bay, index, REBATE) do
			frame(p, bay, paper)
		end
		flush(parent)
	end
	refine(Kit.folder(parent, EDITION))
end

return table.freeze({ build = build, refine = refine, edition = EDITION })
