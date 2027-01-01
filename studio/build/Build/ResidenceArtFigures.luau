--!strict
-- Coordinates are metres across the panel and above the finished floor.
local N = require("./ResidenceNative")
local Drawing = require("./ResidenceArtFiguresPlan")
local Cities = require("./ResidenceArtCities")
local P = N.P
local M = N.MetresPerStud
local LEAF = N.Kit.Detail.SEAM_W * M / 2
local DECOR = table.freeze({ decor = true, CastShadow = false })
local BLACK = P.Hood
local INK = P.BlackStone
local GARMENT = Drawing.names.cloth
local SILHOUETTE = Drawing.names.cutout
local MEDALLION = "Medallion"

type Profile = Drawing.Profile
type Inlay = {
	sheet: (number, Profile, N.Finish) -> (),
	disc: (number, number, number, number, N.Finish) -> (),
	line: (number, number, number, number, number, number, N.Finish) -> (),
}

-- Z toward the broad edge of each triangular return, Y toward the narrow
-- end. The wedge's local X is normal to the artwork.
type Stock = (number, number) -> (number, number)
local function stock(thickness: number, layer: number): (number, number)
	return layer * thickness, thickness
end

local function cuts(leaf: (string, Vector3, CFrame, N.Finish) -> (), plane: Stock): Inlay
	local function line(layer: number, x: number, h: number, a: number, b: number, width: number, finish: N.Finish)
		local dx, dy = a - x, b - h
		local depth, gauge = plane(LEAF, layer)
		local pose = CFrame.new((a + x) / (2 * M), (h + b) / (2 * M), -depth / M)
			* CFrame.Angles(0, 0, math.atan2(dy, dx))
		leaf(Drawing.names.fillet, Vector3.new(math.sqrt(dx * dx + dy * dy), width, gauge), pose, finish)
	end
	local function disc(layer: number, x: number, h: number, radius: number, finish: N.Finish)
		local depth, gauge = plane(LEAF, layer)
		local pose = CFrame.new(x / M, h / M, -depth / M) * CFrame.Angles(0, math.pi / 2, 0)
		leaf(MEDALLION, Vector3.new(gauge, radius * 2, radius * 2), pose, finish)
	end
	local function sheet(layer: number, profile: Profile, finish: N.Finish)
		local depth, gauge = plane(LEAF, layer)
		for i = 2, #profile do
			local a, b = profile[i - 1], profile[i]
			local bottom, top = a[1], b[1]
			local left, right = math.max(a[2], b[2]), math.min(a[3], b[3])
			local function centre(x: number)
				return CFrame.new(x / M, (bottom + top) / (2 * M), -depth / M)
			end
			if right > left then
				local size = Vector3.new(right - left, top - bottom, gauge)
				leaf(GARMENT, size, centre((left + right) / 2), finish)
			end
			for side = 2, 3 do
				local width = math.abs(a[side] - b[side])
				if width > 0 then
					local yaw = if side == 2 then math.pi / 2 else -math.pi / 2
					local topWide = if side == 2 then b[side] < a[side] else b[side] > a[side]
					local pose = centre((a[side] + b[side]) / 2) * CFrame.Angles(0, yaw, if topWide then math.pi else 0)
					leaf(SILHOUETTE, Vector3.new(gauge, top - bottom, width), pose, finish)
				end
			end
		end
	end
	return { sheet = sheet, disc = disc, line = line }
end

local function inlay(m: Model, frame: CFrame, plane: Stock): Inlay
	return cuts(function(name, size, pose, finish)
		local part: BasePart = if name == SILHOUETTE then Instance.new("WedgePart") else Instance.new("Part")
		if part:IsA("Part") and name == MEDALLION then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Name = name
		part.Size = size / M
		part.CFrame = frame * pose
		N.Kit.finish(part, finish, DECOR)
		part.Parent = m
	end, plane)
end

local function halo(p: Inlay)
	p.disc(0, 0, 6.36, 1.18, P.Brass)
	p.disc(1, 0, 6.36, 1.12, P.Fin)
	p.disc(Drawing.mount.haloLayer, 0, 6.36, 1.04, P.Oak)
end

-- Selectors for the saved oak-floor installation only. Reuse the cut
-- arithmetic to survey its exact dimensions without creating any parts.
local KNOT = table.freeze({ 7.02, 6.62, 6.79, 7.1 })
local function savedHead(p: Inlay, index: number)
	p.sheet(3, { { 5.75, -0.27, 0.19 }, { 6.26, -0.15, 0.13 }, { 6.64, -0.21, 0.15 } }, BLACK)
	p.disc(4, -0.04, 6.77, 0.404, BLACK)
	p.disc(5, -0.35, KNOT[index], 0.225, BLACK)
	p.sheet(6, {
		{ 6.27, 0.08, 0.25 },
		{ 6.48, -0.18, 0.32 },
		{ 6.54, -0.19, 0.41 },
		{ 6.72, -0.18, 0.30 },
		{ 6.92, 0.12, 0.26 },
	}, INK)
	p.disc(7, -0.07, 6.55, 0.055, P.Brass)
	p.disc(8, -0.07, 6.44, 0.04, P.Ceramic)
end

local function heels(p: Inlay)
	for _, offset in { -0.26, 0.34 } do
		p.sheet(3, {
			{ 0.91, offset - 0.1, offset + 0.42 },
			{ 1.03, offset - 0.11, offset + 0.29 },
			{ 1.22, offset - 0.08, offset + 0.08 },
			{ 2.7, offset - 0.16, offset + 0.14 },
		}, BLACK)
	end
end

local function garment(p: Inlay)
	p.sheet(4, { { 1.12, -0.6, -0.04 }, { 3.63, -0.53, 0.08 }, { 4.48, -0.4, 0.05 } }, BLACK)
	p.sheet(5, { { 1.12, 0.11, 0.68 }, { 3.65, 0.02, 0.54 }, { 4.48, -0.03, 0.42 } }, INK)
	p.sheet(7, { { 3.82, -0.62, 0.59 }, { 4.65, -0.39, 0.42 }, { 5.84, -0.74, 0.67 }, { 6, -0.26, 0.2 } }, BLACK)
	p.sheet(8, { { 4.83, -0.06, 0.02 }, { 6, -0.24, 0.2 } }, P.Paving)
	p.sheet(9, { { 3.43, -0.94, -0.7 }, { 4.6, -0.94, -0.56 }, { 5.84, -0.74, -0.41 } }, INK)
	p.sheet(9, { { 4.3, 0.52, 0.98 }, { 5.84, 0.4, 0.67 } }, INK)
end

local function suit(p: Inlay)
	heels(p)
	garment(p)
	p.sheet(10, { { 2.46, -1.42, -0.55 }, { 3.21, -1.33, -0.61 } }, P.Fin)
	p.disc(11, -0.91, 3.31, 0.2, BLACK)
	p.disc(Drawing.mount.handleLayer, -0.91, 3.31, 0.126, P.Brass)
end

local function skirt(p: Inlay)
	heels(p)
	p.sheet(6, { { 1.63, -1.23, 1.25 }, { 2.72, -0.84, 0.96 }, { 4.61, -0.37, 0.44 } }, BLACK)
	p.sheet(7, { { 1.63, -1.13, -0.07 }, { 3.4, -0.48, 0.09 }, { 4.55, -0.18, -0.08 } }, INK)
	p.sheet(7, { { 4.58, -0.42, 0.45 }, { 5.67, -0.69, 0.66 }, { 5.97, -0.24, 0.19 } }, INK)
	p.sheet(8, { { 4.54, -0.42, 0.48 }, { 4.66, -0.45, 0.5 } }, P.Brass)
	p.sheet(9, { { 4.46, -0.82, -0.52 }, { 5.36, -1.01, -0.56 }, { Drawing.mount.shoulder, -0.6, -0.34 } }, BLACK)
	p.sheet(10, { { 4.37, -0.67, -0.13 }, { 4.67, -0.92, 0.19 } }, INK)
	p.sheet(9, { { 3.73, 0.71, 0.96 }, { 5.48, 0.49, 0.98 }, { Drawing.mount.shoulder, 0.34, 0.56 } }, BLACK)
end

local function coat(p: Inlay)
	heels(p)
	p.sheet(6, { { 2.04, -1.34, 0.73 }, { 4.38, -0.47, 0.56 }, { 5.83, -0.76, 0.68 }, { 6.09, -0.31, 0.24 } }, BLACK)
	p.sheet(7, { { 2.04, -1.21, -0.16 }, { 4.38, -0.43, 0.12 }, { 5.81, -0.5, 0.05 } }, INK)
	p.sheet(8, { { 4.44, -0.18, 0.14 }, { 5.64, -0.1, 0.49 }, { Drawing.mount.highCollar, 0.1, 0.24 } }, P.Fin)
	p.sheet(9, { { 4.35, -0.54, 0.58 }, { 4.51, -0.51, 0.58 } }, P.Fin)
	p.sheet(10, { { 3.42, -1.17, -0.81 }, { 4.71, -0.99, -0.47 }, { 5.83, -0.76, -0.32 } }, BLACK)
	p.sheet(10, { { 3.85, 0.38, 0.77 }, { 4.98, 0.27, 0.81 }, { 5.83, 0.33, 0.68 } }, INK)
	for _, h in { 3.21, 3.68, 4.15, 4.85, 5.32 } do
		p.disc(11, 0.05, h, 0.047, P.Brass)
	end
end

local function jacket(p: Inlay)
	heels(p)
	p.sheet(6, { { 2, -0.46, 0.6 }, { 3.72, -0.56, 0.58 }, { 4.61, -0.39, 0.37 } }, INK)
	p.sheet(7, { { 4.12, -0.75, 0.72 }, { 4.75, -0.39, 0.4 }, { 5.84, -0.96, 0.8 }, { 6.08, -0.23, 0.13 } }, BLACK)
	p.sheet(8, { { 4.66, -0.06, 0.34 }, { 5.58, -0.93, 0.27 }, { 6.07, -0.64, -0.12 } }, P.Fin)
	p.sheet(9, { { 3.7, -0.8, -0.53 }, { 5.18, -1.08, -0.56 }, { 5.84, -0.96, -0.35 } }, INK)
	p.sheet(9, { { 4.12, 0.53, 0.88 }, { 5.2, 0.45, 1.06 }, { 5.84, 0.38, 0.8 } }, INK)
	p.sheet(10, { { 3.83, 0.28, 1.31 }, { 4.35, 0.21, 1.24 } }, P.Fin)
	p.disc(11, 0.76, 4.21, 0.05, P.Brass)
	p.disc(11, 0.12, 5.57, 0.12, P.Brass)
end

local SERIES = table.freeze({ suit, skirt, coat, jacket })

local function brush(p: Inlay, palette: (string) -> N.Finish): Drawing.Brush
	return {
		line = function(layer, x, h, a, b, width, ink)
			p.line(layer, x, h, a, b, width, palette(ink))
		end,
		sheet = function(layer, profile, ink)
			p.sheet(layer, profile, palette(ink))
		end,
		disc = function(layer, x, h, radius, ink)
			p.disc(layer, x, h, radius, palette(ink))
		end,
	}
end

local function pigment(key: string): N.Finish
	return { BLACK[1], P[key][2] }
end

local function textile(key: string): N.Finish
	return P[key]
end

local function drawInlay(m: Model, frame: CFrame, index: number)
	local detail = Instance.new("Model")
	detail.Name = Drawing.names.inlay
	local p = inlay(detail, frame, Drawing.depth)
	Drawing.draw(index, brush(p, textile), brush(p, pigment))
	detail.Parent = m
end

local function embellish(m: Model, frame: CFrame, index: number)
	Cities.build(m, frame, index)
	drawInlay(m, frame, index)
end

local function build(m: Model, frame: CFrame, index: number)
	local p = inlay(m, frame, stock)
	halo(p)
	SERIES[index](p)
	embellish(m, frame, index)
end

-- The installed diffuser already carries the world transform. Its lower
-- edge rests on the bed, one leaf behind the first medallion's centre.
local function selectCuts(figure: Model, frame: CFrame, index: number, plane: Stock, removed: { BasePart }): Inlay
	local original = figure:GetChildren()
	local tol = N.Kit.Detail.JOINT_TOL
	return cuts(function(name, size, pose, finish)
		local cf = frame * pose
		local match: BasePart? = nil
		for _, part in original do
			if not part:IsA("BasePart") or part.Name ~= name or (part.Position - cf.Position).Magnitude > tol then
				continue
			end
			local shape = if name == SILHOUETTE
				then part:IsA("WedgePart")
				else part:IsA("Part") and part.Shape == (if name == MEDALLION
					then Enum.PartType.Cylinder
					else Enum.PartType.Block)
			assert(
				match == nil
					and shape
					and part.Anchored
					and not part.CanCollide
					and not part.Locked
					and part.Material == (finish[1] :: Enum.Material)
					and (part.Color == (finish[2] :: Color3) or part.Color:ToHex() == (finish[2] :: Color3):ToHex())
					and (part.Size - size / M).Magnitude <= tol
					and (part.CFrame.RightVector - cf.RightVector).Magnitude <= tol
					and (part.CFrame.UpVector - cf.UpVector).Magnitude <= tol,
				Drawing.titles[index] .. " altered " .. name
			)
			match = part
		end
		assert(match ~= nil and table.find(removed, match) == nil, Drawing.titles[index] .. " missing " .. name)
		table.insert(removed, match)
	end, plane)
end

local function survey(figure: Model, frame: CFrame, index: number): { BasePart }
	local removed: { BasePart } = {}
	savedHead(selectCuts(figure, frame, index, stock, removed), index)
	return removed
end

local function installed(parent: Instance, title: string): (Model, CFrame)
	local panel = assert(parent:FindFirstChild(title), title)
	local figure = panel:FindFirstChild(Drawing.names.portrait)
	local opal = panel:FindFirstChild(Drawing.names.opal)
	assert(figure ~= nil and figure:IsA("Model") and opal ~= nil and opal:IsA("BasePart"), title .. " incomplete")
	local drop = opal.Size.Y / 2 + N.Plan.Core.baseTop / M
	return figure, opal.CFrame * CFrame.new(0, -drop, -opal.Size.Z / 2 - LEAF / M)
end

local ARCHIVE = "ResidenceArtFigures: expected empty archive"

local function footing(parent: Instance): (CFrame, { BasePart }, Model)
	local figure, frame = installed(parent, Drawing.titles[1])
	local removed: { BasePart } = {}
	heels(selectCuts(figure, frame, 1, stock, removed))
	assert(#removed == 18, "ResidenceArtFigures: incomplete stock")
	return frame, removed, figure
end

local function tailoring(parent: Instance): (CFrame, { BasePart })
	local frame, removed, portrait = footing(parent)
	local detail = portrait:FindFirstChild(Drawing.names.inlay)
	assert(detail and detail:IsA("Model"), "Commuter inlay")
	garment(selectCuts(portrait, frame, 1, stock, removed))
	local p = brush(selectCuts(detail, frame, 1, Drawing.depth, removed), textile)
	for _, side in { -1, 1 } do
		Drawing.piping(p, side)
	end
	return frame, removed
end

local function refine(parent: Instance, backup: Instance)
	assert(#backup:GetChildren() == 0, ARCHIVE)
	local panels: { { portrait: Model, frame: CFrame, removed: { BasePart } } } = {}
	for i, title in Drawing.titles do
		local figure, frame = installed(parent, title)
		assert(figure:FindFirstChild(Drawing.names.inlay) == nil, title .. " already refined")
		panels[i] = { portrait = figure, frame = frame, removed = survey(figure, frame, i) }
	end
	for index, panel in panels do
		for _, part in panel.removed do
			part.Parent = backup
		end
		embellish(panel.portrait, panel.frame, index)
	end
end

local EDITION = table.freeze({ [4] = 568 })
local function replace(parent: Instance, backup: Instance)
	assert(#backup:GetChildren() == 0, ARCHIVE)
	local panels: { { portrait: Model, frame: CFrame, artwork: Model } } = {}
	for i, size in EDITION do
		local title = Drawing.titles[i]
		local figure, frame = installed(parent, title)
		local artwork: Model? = nil
		for _, child in figure:GetChildren() do
			if child.Name == Drawing.names.inlay then
				assert(artwork == nil and child:IsA("Model"), title .. " ambiguous inlay")
				artwork = child
			end
		end
		assert(artwork ~= nil and #artwork:GetChildren() == size, title .. " unexpected inlay")
		for _, piece in artwork:GetDescendants() do
			assert(
				piece.Parent == artwork
					and piece:IsA("BasePart")
					and piece.Anchored
					and not piece.CanCollide
					and not piece.Locked,
				title .. " unexpected piece"
			)
		end
		panels[i] = { portrait = figure, frame = frame, artwork = artwork }
	end
	for i, panel in panels do
		panel.artwork.Parent = backup
		drawInlay(panel.portrait, panel.frame, i)
	end
end

return table.freeze({
	build = build,
	refine = refine,
	replace = replace,
	titles = Drawing.titles,
	names = Drawing.names,
	mount = Drawing.mount,
	footing = footing,
	tailoring = tailoring,
})
