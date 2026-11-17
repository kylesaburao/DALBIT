--!strict
-- The district buildings' shared pieces (Shophouse and its siblings ShopFronts, ShophouseUpper, ShophouseFamilies,
-- ShophouseShells, ShophouseLobbies, ShophouseHall and ShophouseConcourse): their finishes, the counted and locked
-- part helpers at heights above the street (GroundParts; every part made through add counts in ShophouseState's
-- made), a building's local frame, and the signs' lettering.
--
-- Contract:
--   ShophouseParts.finishOf(name) -> Finish     a facade finish by name: a Kit palette entry or a Context finish
--   ShophouseParts.PAINTED, BANNER, AWNING, GOODS   the signs', banners', awnings' and the shelves' finishes
--   ShophouseParts.PAINTED_FONT                 the painted signs' and banners' font
--   ShophouseParts.add(p, lock?) -> p           counts a part made (ShophouseState.state.made), locked when lock
--   ShophouseParts.box(m, name, x0, y0, z0, x1, y1, z1, fin, lock?, opts?) -> BasePart   GroundParts.box, added
--   ShophouseParts.pick(rng, list) -> item       one of list, drawn from rng
--   ShophouseParts.OUT                           the street face's NormalId per frontage
--   ShophouseParts.frame(r, front) -> Frame      a building's local frame on plan rect r: a along its street face
--                                               (left to right seen from the street), d inward from the face, z above
--                                               the street
--   ShophouseParts.fbox, fprism, slope, fcyl     a box, a vertical prism, a sloped plate and a cylinder in a frame
--   ShophouseParts.frect(f, a0, d0, a1, d1) -> Rect   the plan rect of a frame's box
--   ShophouseParts.lettering(part, face, lines, colour, font, lit) -> SurfaceGui   lines of text on a part's face
--   ShophouseParts.twoLines(name), stacked(name) -> { Line }   a name Korean over English, or stacked a syllable a line
--   ShophouseParts.sign(f, m, a0, a1, z0, z1, d0, style, name, rng) -> BasePart   a sign on a frame's street face
--   ShophouseParts.blade(f, m, a, z0, z1, w, t, arm, name, rng, kind)   a blade sign standing out from the face
-- ModuleScript at ServerStorage.DalbitContext.ShophouseParts. Mirror of studio/context/ShophouseParts.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Context = require("./Context")
local DP = require("./DistrictPlan")
local GroundParts = require("./GroundParts")
local ShophouseState = require("./ShophouseState")

export type Finish = GroundParts.Finish
export type Opts = GroundParts.Opts
export type Rect = { number }
-- a name, Korean then English
export type Name = { string }
-- a line of lettering: its text and its share of the face's height
export type Line = { any }
-- a building's local frame (frame): its frontage, the faces looking out, along +a and back along -a, its width W
-- along the street face and depth D, and the plan point of a frame point
export type Frame = {
	front: string,
	out: Enum.NormalId,
	along: Enum.NormalId,
	back: Enum.NormalId,
	W: number,
	D: number,
	pt: (number, number) -> (number, number),
}

local P = Kit.Palette
local D = Kit.Detail
local F = Kit.Finish
local CF = Context.Finish
local S = DP.DETAIL_BUILDINGS.sign
local MW = D.MULLION
local DT = D.DIFFUSER_T
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lit faces' and lights' OnAt: lit at every hour (Kit.dayNight)
local state = ShophouseState.state
-- the painted signs' and banners' lettering (DETAIL_BUILDINGS.sign.font_painted)
local PAINTED_FONT = Enum.Font:FromName(S.font_painted) :: Enum.Font

local ShophouseParts = {}

-- facade finishes by name: a Kit palette entry or a Context finish
local function finishOf(name: string): Finish
	return P[name] or CF[name]
end
-- painted panels: {panel, letters}; banners and awnings: fabric
local PAINTED =
	{ { P.Stone, P.Hood }, { P.Oak, P.Hood }, { F.Upholstery, P.Walnut }, { P.Charcoal, P.Stone }, { P.Fin, P.Stone } }
local BANNER = { { F.Upholstery, P.Walnut }, { P.Charcoal, P.Stone }, { P.CharcoalWool, P.Oak } }
local AWNING = { P.Fabric, P.CharcoalWool, F.Upholstery, P.Charcoal }
-- goods on shelves, in turn: colour from the goods (README section 7)
local GOODS =
	{ P.Kimchi, P.Greens, P.Oak, F.Upholstery, P.Walnut, P.Brass, P.Pork, P.Ceramic, P.Stainless, P.Bark, P.Charcoal }

-- ---------------------------------------------------------------- parts
local function add<T>(p: T, lock: boolean?): T
	state.made += 1
	if lock then
		Kit.structural(p)
	end
	return p
end

-- GroundParts.box (Kit.box at heights above the street), counted and locked when lock
local function box(
	m: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	fin: Finish,
	lock: boolean?,
	opts: Opts?
): BasePart
	return add(GroundParts.box(m, name, x0, y0, z0, x1, y1, z1, fin, opts), lock)
end

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- A building's local frame on plan rect r: a along its street face (left to right seen from the street), d inward
-- from the face, z above the street. out: the street face's NormalId on an unturned part; along, back: the faces
-- looking toward +a and -a.
local N = Enum.NormalId
local OUT = { S = N.Back, N = N.Front, W = N.Left, E = N.Right }
local ALONG = { S = N.Right, N = N.Left, W = N.Back, E = N.Front }
local BACK = { S = N.Left, N = N.Right, W = N.Front, E = N.Back }
local function frame(r: Rect, front: string): Frame
	local x0, y0, x1, y1 = r[1], r[2], r[3], r[4]
	local wide, deep, pt
	if front == "S" then
		wide, deep = x1 - x0, y1 - y0
		function pt(a: number, d: number): (number, number)
			return x0 + a, y0 + d
		end
	elseif front == "N" then
		wide, deep = x1 - x0, y1 - y0
		function pt(a: number, d: number): (number, number)
			return x1 - a, y1 - d
		end
	elseif front == "W" then
		wide, deep = y1 - y0, x1 - x0
		function pt(a: number, d: number): (number, number)
			return x0 + d, y1 - a
		end
	else
		wide, deep = y1 - y0, x1 - x0
		function pt(a: number, d: number): (number, number)
			return x1 - d, y0 + a
		end
	end
	return { front = front, out = OUT[front], along = ALONG[front], back = BACK[front], W = wide, D = deep, pt = pt }
end

-- a box in frame f from (a0, d0, z0) to (a1, d1, z1)
local function fbox(
	f: Frame,
	m: Instance,
	name: string,
	a0: number,
	d0: number,
	z0: number,
	a1: number,
	d1: number,
	z1: number,
	fin: Finish,
	lock: boolean?,
	opts: Opts?
): BasePart
	local xa, ya = f.pt(a0, d0)
	local xb, yb = f.pt(a1, d1)
	return box(m, name, math.min(xa, xb), math.min(ya, yb), z0, math.max(xa, xb), math.max(ya, yb), z1, fin, lock, opts)
end

-- a vertical prism in frame f on the right triangle A, B, C ({a, d}, the right angle at A) from z0 to z1, as a
-- WedgePart (as District's prism: its right-angle edge is the back-bottom one; local X vertical, +Y from A toward
-- C, -Z from A toward B)
local function fprism(
	f: Frame,
	m: Instance,
	name: string,
	A: { number },
	B: { number },
	C: { number },
	z0: number,
	z1: number,
	fin: Finish,
	lock: boolean?
): WedgePart
	local ax, ay = f.pt(A[1], A[2])
	local bx, by = f.pt(B[1], B[2])
	local cx, cy = f.pt(C[1], C[2])
	local ly = Vector3.new(cx - ax, 0, ay - cy)
	local lz = Vector3.new(ax - bx, 0, by - ay)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = Vector3.new(z1 - z0, ly.Magnitude, lz.Magnitude)
	p.CFrame = CFrame.fromMatrix(
		GroundParts.world((bx + cx) / 2, (by + cy) / 2, (z0 + z1) / 2),
		ly.Unit:Cross(lz.Unit),
		ly.Unit,
		lz.Unit
	)
	Kit.finish(p, fin)
	p.Parent = m
	return add(p, lock)
end

-- a plate t thick across a0..a1 in frame f whose middle runs from (d0, z0) to (d1, z1): a sloped awning
local function slope(
	f: Frame,
	m: Instance,
	name: string,
	a0: number,
	a1: number,
	d0: number,
	z0: number,
	d1: number,
	z1: number,
	t: number,
	fin: Finish,
	lock: boolean?
): Part
	local am = (a0 + a1) / 2
	local xa, ya = f.pt(am, d0)
	local xb, yb = f.pt(am, d1)
	local pa, pb = GroundParts.world(xa, ya, z0), GroundParts.world(xb, yb, z1)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(a1 - a0, t, (pb - pa).Magnitude)
	p.CFrame = CFrame.lookAt((pa + pb) / 2, pb)
	Kit.finish(p, fin)
	p.Parent = m
	return add(p, lock)
end

-- a vertical cylinder at frame point (a, d)
local function fcyl(
	f: Frame,
	m: Instance,
	name: string,
	a: number,
	d: number,
	z0: number,
	z1: number,
	r: number,
	fin: Finish,
	lock: boolean?,
	opts: Opts?
): BasePart
	local x, y = f.pt(a, d)
	return add(GroundParts.cylinder(m, name, x, y, z0, z1, r, fin, opts), lock)
end

-- ---------------------------------------------------------------- lettering
-- SurfaceGui text on a part's face: lines = {{text, share of the face's height}, ...} from the top inside the
-- margin S.pad, each scaled to fit its line. lit: the sign lights itself (a light box), so the world's light
-- does not dim it.
local function lettering(
	part: BasePart,
	face: Enum.NormalId,
	lines: { Line },
	colour: Color3,
	font: Enum.Font,
	lit: boolean
): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = S.pps
	gui.LightInfluence = lit and 0 or 1
	local y = S.pad
	for _, line in lines do
		local l = Instance.new("TextLabel")
		l.Position = UDim2.fromScale(S.pad, y)
		l.Size = UDim2.fromScale(1 - 2 * S.pad, line[2])
		l.BackgroundTransparency = P.Invisible.Transparency
		l.Text = line[1]
		l.Font = font
		l.TextScaled = true
		l.TextColor3 = colour
		l.Parent = gui
		y += line[2]
	end
	gui.Parent = part
	return gui
end

-- Korean over English
local function twoLines(name: Name): { Line }
	return { { name[1], S.kr }, { name[2], S.en } }
end

-- the Korean name stacked one syllable a line, for blades and banners
local function stacked(name: Name): { Line }
	local out: { string } = {}
	for _, c in utf8.codes(name[1]) do
		local ch = utf8.char(c)
		if ch ~= " " then
			table.insert(out, ch)
		end
	end
	return { { table.concat(out, "\n"), 1 - 2 * S.pad } }
end

-- A sign on the street face of frame f over a0..a1 and z0..z1, its back on the plane d = d0 and standing toward the
-- street: "brass" (brass letters on a dark-stone plate), "painted" (a painted panel) or "lit" (a bronze light box
-- with a backlit Glow face: unlocked, as it lights).
local function sign(
	f: Frame,
	m: Instance,
	a0: number,
	a1: number,
	z0: number,
	z1: number,
	d0: number,
	style: string,
	name: Name,
	rng: Random
): BasePart
	local lines = twoLines(name)
	if style == "lit" then
		fbox(f, m, "SignBox", a0, d0 - S.box_d, z0, a1, d0, z1, P.Fin)
		local face = fbox(
			f,
			m,
			"SignLight",
			a0 + MW,
			d0 - S.box_d - DT,
			z0 + MW,
			a1 - MW,
			d0 - S.box_d,
			z1 - MW,
			P.Glow,
			false,
			{ CastShadow = false }
		)
		lettering(face, f.out, lines, P.Hood[2], D.SIGN_FONT, true)
		Kit.dayNight(face, ALL_DAY)
		return face
	end
	local fin, ink, font = P.BlackStone, P.Brass, D.SIGN_FONT
	if style ~= "brass" then
		local pair = pick(rng, PAINTED)
		fin, ink, font = pair[1], pair[2], PAINTED_FONT
	end
	local p = fbox(f, m, "Sign", a0, d0 - S.t, z0, a1, d0, z1, fin, true)
	lettering(p, f.out, lines, ink[2], font, false)
	return p
end

-- A vertical sign standing out from the street face at a (its middle), from the face's plane out `out` past an arm
-- gap `arm`, z0..z1, w deep from the face (along d) and t thick (along a), with the Korean name stacked on both
-- faces; two bronze arms hold it. lit: a bronze blade with Glow faces (a light box); fabric: a banner.
local function blade(
	f: Frame,
	m: Instance,
	a: number,
	z0: number,
	z1: number,
	w: number,
	t: number,
	arm: number,
	name: Name,
	rng: Random,
	kind: string
)
	local a0, a1 = a - t / 2, a + t / 2
	for _, z in { z0 + MW, z1 - 2 * MW } do
		fbox(f, m, "SignArm", a - MW / 2, -arm, z, a + MW / 2, 0, z + MW, P.Fin, true)
	end
	local lines = stacked(name)
	if kind == "lit" then
		fbox(f, m, "SignBlade", a0, -arm - w, z0, a1, -arm, z1, P.Fin)
		for _, s in { -1, 1 } do
			local face = fbox(
				f,
				m,
				"SignLight",
				s > 0 and a1 or a0 - DT,
				-arm - w + MW,
				z0 + MW,
				s > 0 and a1 + DT or a0,
				-arm - MW,
				z1 - MW,
				P.Glow,
				false,
				{ CastShadow = false }
			)
			lettering(face, s > 0 and f.along or f.back, lines, P.Hood[2], D.SIGN_FONT, true)
			Kit.dayNight(face, ALL_DAY)
		end
		return
	end
	local fin, ink, font = P.BlackStone, P.Brass, D.SIGN_FONT
	if kind == "fabric" then
		local pair = pick(rng, BANNER)
		fin, ink, font = pair[1], pair[2], PAINTED_FONT
	elseif kind == "painted" then
		local pair = pick(rng, PAINTED)
		fin, ink, font = pair[1], pair[2], PAINTED_FONT
	end
	local p = fbox(f, m, "SignBlade", a0, -arm - w, z0, a1, -arm, z1, fin, true)
	lettering(p, f.along, lines, ink[2], font, false)
	lettering(p, f.back, lines, ink[2], font, false)
end

-- plan rect of frame f between (a0, d0) and (a1, d1)
local function frect(f: Frame, a0: number, d0: number, a1: number, d1: number): Rect
	local xa, ya = f.pt(a0, d0)
	local xb, yb = f.pt(a1, d1)
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end

ShophouseParts.finishOf = finishOf
ShophouseParts.PAINTED, ShophouseParts.BANNER, ShophouseParts.AWNING = PAINTED, BANNER, AWNING
ShophouseParts.GOODS = GOODS
ShophouseParts.PAINTED_FONT = PAINTED_FONT
ShophouseParts.add = add
ShophouseParts.box = box
ShophouseParts.pick = pick
ShophouseParts.OUT = OUT
ShophouseParts.frame = frame
ShophouseParts.fbox, ShophouseParts.fprism, ShophouseParts.slope, ShophouseParts.fcyl = fbox, fprism, slope, fcyl
ShophouseParts.frect = frect
ShophouseParts.lettering, ShophouseParts.twoLines, ShophouseParts.stacked = lettering, twoLines, stacked
ShophouseParts.sign, ShophouseParts.blade = sign, blade

return table.freeze(ShophouseParts)
