-- Dalbit district buildings (phase 5o, step B): the shophouse rows, the back buildings, the edge frontage and
-- the sunken market's shopfronts (DistrictPlan.BUILDINGS), the six enterable shops (DistrictPlan.SHOPS), the near
-- towers' street lobbies (DistrictPlan.LOBBIES) and Dalbit's G lobby hall inside the own tower's podium
-- (DistrictPlan.PLAZAS.lobby_hall). Dimensions come from DistrictPlan.DETAIL_BUILDINGS (district_plan.py's step B
-- block); finishes from Kit.Palette, Kit.Finish and Context.Finish; the G lift lobby from Build.Core.
-- District.build calls Shophouse.build(parentAt, folder): parentAt(x, y) is the block Model that holds plan point
-- (x, y), and every building's chunk Models flush there; the own tower's podium is one Persistent Model in folder.
-- Structure (masses, facades, glass, slabs, awnings, unlit signs, the lobbies' and the hall's shells) is locked
-- (Kit.structural); props, outdoor units, light boxes, glow panels, open door leaves and furniture are not. The light
-- boxes' faces, the glow behind the shopfronts, the lobbies' glow and lights, the hall's ceiling glow and the canopy's
-- strips are tagged lit all day (Kit.dayNight, Kit.Atmosphere.DayNight.allDay).
-- Mirror of studio/context/Shophouse.luau in the project folder.
local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit)
local BuildModules = DalbitBuild.Build
local Core = require(BuildModules.Core)
local Walls = require(BuildModules.Walls)
local Surfaces = require(BuildModules.Surfaces)
local Circulation = require(BuildModules.Circulation)
local Hall = require(BuildModules.Hall)
local Fitout = require(BuildModules.Fitout)
local Furniture = require(BuildModules.Furniture)
local Props = require(BuildModules.Props)
local Context = require(script.Parent.Context)
local StreetKit = require(script.Parent.StreetKit)
local CP = require(script.Parent.ContextPlan)
local DP = require(script.Parent.DistrictPlan)
local Plan, P, D, F, CF = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish, Context.Finish

local Shophouse = {}

local B = DP.DETAIL_BUILDINGS
local X = DP.DETAIL_POLISH                     -- 5g's polish values (district_plan.py's step 5g SHOPS block)
local XF = X.front
local S = B.sign
local G = DP.GROUND_Z                          -- the street's world height; every z below is above the street
local H0, FL = DP.STOREY.ground, DP.STOREY.upper
local GT, MD, MW = D.GLASS_T, D.MULLION_D, D.MULLION
local FT, DT = D.FINISH_T, D.DIFFUSER_T
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lit faces' and lights' OnAt: lit at every hour (Kit.dayNight)

-- facade finishes by name: a Kit palette entry or a Context finish
local function finishOf(name)
	return P[name] or CF[name]
end
-- painted panels: {panel, letters}; banners and awnings: fabric
local PAINTED = { { P.Stone, P.Hood }, { P.Oak, P.Hood }, { F.Upholstery, P.Walnut }, { P.Charcoal, P.Stone },
	{ P.Fin, P.Stone } }
local BANNER = { { F.Upholstery, P.Walnut }, { P.Charcoal, P.Stone }, { P.CharcoalWool, P.Oak } }
local AWNING = { P.Fabric, P.CharcoalWool, F.Upholstery, P.Charcoal }
-- the G hall's runner field: the dark stone's slate in the Charcoal walls' colour (no new colour, as District's road),
-- a mid-dark stone that reads as stone under the hall's warm light
local RUNNER = { P.BlackStone[1], P.Charcoal[2] }
-- goods on shelves, in turn: colour from the goods (README section 7)
local GOODS = { P.Kimchi, P.Greens, P.Oak, F.Upholstery, P.Walnut, P.Brass, P.Pork, P.Ceramic, P.Stainless, P.Bark,
	P.Charcoal }

-- ---------------------------------------------------------------- parts
local made = 0                                 -- parts made by this module (chunk sizes)
local function add(p, lock)
	made += 1
	if lock then
		Kit.structural(p)
	end
	return p
end

-- Kit.box at heights above the street
local function box(m, name, x0, y0, z0, x1, y1, z1, fin, lock, opts)
	return add(Kit.box(m, name, x0, y0, G + z0, x1, y1, G + z1, fin, opts), lock)
end

local function pick(rng, list)
	return list[rng:NextInteger(1, #list)]
end

-- A building's local frame on plan rect r: a along its street face (left to right seen from the street), d inward
-- from the face, z above the street. out: the street face's NormalId on an unturned part; along, back: the faces
-- looking toward +a and -a.
local N = Enum.NormalId
local OUT = { S = N.Back, N = N.Front, W = N.Left, E = N.Right }
local ALONG = { S = N.Right, N = N.Left, W = N.Back, E = N.Front }
local BACK = { S = N.Left, N = N.Right, W = N.Front, E = N.Back }
local function frame(r, front)
	local x0, y0, x1, y1 = r[1], r[2], r[3], r[4]
	local f = { front = front, out = OUT[front], along = ALONG[front], back = BACK[front] }
	if front == "S" then
		f.W, f.D = x1 - x0, y1 - y0
		function f.pt(a, d)
			return x0 + a, y0 + d
		end
	elseif front == "N" then
		f.W, f.D = x1 - x0, y1 - y0
		function f.pt(a, d)
			return x1 - a, y1 - d
		end
	elseif front == "W" then
		f.W, f.D = y1 - y0, x1 - x0
		function f.pt(a, d)
			return x0 + d, y1 - a
		end
	else
		f.W, f.D = y1 - y0, x1 - x0
		function f.pt(a, d)
			return x1 - d, y0 + a
		end
	end
	return f
end

-- a box in frame f from (a0, d0, z0) to (a1, d1, z1)
local function fbox(f, m, name, a0, d0, z0, a1, d1, z1, fin, lock, opts)
	local xa, ya = f.pt(a0, d0)
	local xb, yb = f.pt(a1, d1)
	return box(m, name, math.min(xa, xb), math.min(ya, yb), z0, math.max(xa, xb), math.max(ya, yb), z1, fin, lock,
		opts)
end

-- a vertical prism in frame f on the right triangle A, B, C ({a, d}, the right angle at A) from z0 to z1, as a
-- WedgePart (as District's prism: its right-angle edge is the back-bottom one; local X vertical, +Y from A toward
-- C, -Z from A toward B)
local function fprism(f, m, name, A, B, C, z0, z1, fin, lock)
	local ax, ay = f.pt(A[1], A[2])
	local bx, by = f.pt(B[1], B[2])
	local cx, cy = f.pt(C[1], C[2])
	local ly = Vector3.new(cx - ax, 0, ay - cy)
	local lz = Vector3.new(ax - bx, 0, by - ay)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = Vector3.new(z1 - z0, ly.Magnitude, lz.Magnitude)
	p.CFrame = CFrame.fromMatrix(Kit.world((bx + cx) / 2, (by + cy) / 2, G + (z0 + z1) / 2), ly.Unit:Cross(lz.Unit),
		ly.Unit, lz.Unit)
	Kit.finish(p, fin)
	p.Parent = m
	return add(p, lock)
end

-- a plate t thick across a0..a1 in frame f whose middle runs from (d0, z0) to (d1, z1): a sloped awning
local function slope(f, m, name, a0, a1, d0, z0, d1, z1, t, fin, lock)
	local am = (a0 + a1) / 2
	local xa, ya = f.pt(am, d0)
	local xb, yb = f.pt(am, d1)
	local pa, pb = Kit.world(xa, ya, G + z0), Kit.world(xb, yb, G + z1)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(a1 - a0, t, (pb - pa).Magnitude)
	p.CFrame = CFrame.lookAt((pa + pb) / 2, pb)
	Kit.finish(p, fin)
	p.Parent = m
	return add(p, lock)
end

-- a vertical cylinder at frame point (a, d)
local function fcyl(f, m, name, a, d, z0, z1, r, fin, lock, opts)
	local x, y = f.pt(a, d)
	return add(Kit.cylinder(m, name, x, y, G + z0, G + z1, r, fin, opts), lock)
end

-- ---------------------------------------------------------------- lettering
-- SurfaceGui text on a part's face: lines = {{text, share of the face's height}, ...} from the top inside the
-- margin S.pad, each scaled to fit its line. lit: the sign lights itself (a light box), so the world's light
-- does not dim it.
local function lettering(part, face, lines, colour, font, lit)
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
local function twoLines(name)
	return { { name[1], S.kr }, { name[2], S.en } }
end

-- the Korean name stacked one syllable a line, for blades and banners
local function stacked(name)
	local out = {}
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
local function sign(f, m, a0, a1, z0, z1, d0, style, name, rng)
	local lines = twoLines(name)
	if style == "lit" then
		fbox(f, m, "SignBox", a0, d0 - S.box_d, z0, a1, d0, z1, P.Fin)
		local face = fbox(f, m, "SignLight", a0 + MW, d0 - S.box_d - DT, z0 + MW, a1 - MW, d0 - S.box_d, z1 - MW, P.Glow,
			false, { CastShadow = false })
		lettering(face, f.out, lines, P.Hood[2], D.SIGN_FONT, true)
		Kit.dayNight(face, ALL_DAY)
		return face
	end
	local fin, ink, font = P.BlackStone, P.Brass, D.SIGN_FONT
	if style ~= "brass" then
		local pair = pick(rng, PAINTED)
		fin, ink, font = pair[1], pair[2], Enum.Font[S.font_painted]
	end
	local p = fbox(f, m, "Sign", a0, d0 - S.t, z0, a1, d0, z1, fin, true)
	lettering(p, f.out, lines, ink[2], font, false)
	return p
end

-- A vertical sign standing out from the street face at a (its middle), from the face's plane out `out` past an arm
-- gap `arm`, z0..z1, w deep from the face (along d) and t thick (along a), with the Korean name stacked on both
-- faces; two bronze arms hold it. lit: a bronze blade with Glow faces (a light box); fabric: a banner.
local function blade(f, m, a, z0, z1, w, t, arm, name, rng, kind)
	local a0, a1 = a - t / 2, a + t / 2
	for _, z in { z0 + MW, z1 - 2 * MW } do
		fbox(f, m, "SignArm", a - MW / 2, -arm, z, a + MW / 2, 0, z + MW, P.Fin, true)
	end
	local lines = stacked(name)
	if kind == "lit" then
		fbox(f, m, "SignBlade", a0, -arm - w, z0, a1, -arm, z1, P.Fin)
		for _, s in { -1, 1 } do
			local face = fbox(f, m, "SignLight", s > 0 and a1 or a0 - DT, -arm - w + MW, z0 + MW, s > 0 and a1 + DT or a0,
				-arm - MW, z1 - MW, P.Glow, false, { CastShadow = false })
			lettering(face, s > 0 and f.along or f.back, lines, P.Hood[2], D.SIGN_FONT, true)
			Kit.dayNight(face, ALL_DAY)
		end
		return
	end
	local fin, ink, font = P.BlackStone, P.Brass, D.SIGN_FONT
	if kind == "fabric" then
		local pair = pick(rng, BANNER)
		fin, ink, font = pair[1], pair[2], Enum.Font[S.font_painted]
	elseif kind == "painted" then
		local pair = pick(rng, PAINTED)
		fin, ink, font = pair[1], pair[2], Enum.Font[S.font_painted]
	end
	local p = fbox(f, m, "SignBlade", a0, -arm - w, z0, a1, -arm, z1, fin, true)
	lettering(p, f.along, lines, ink[2], font, false)
	lettering(p, f.back, lines, ink[2], font, false)
end

-- ---------------------------------------------------------------- shopfronts
-- A brass pull bar (I4) at a on a glass leaf whose face is the plane d = dFace, standing toward s (+1: +d, -1: -d)
-- on two standoffs, centred at counter height over the floor z0. Unlocked, as the house's door hardware.
local function pull(f, m, a, dFace, s, z0)
	local r, zc, hl, set = D.DOOR_PULL_R, z0 + Plan.COUNTER_Z, D.DOOR_PULL_L / 2, D.DOOR_PULL_SET
	local function at(o0, o1)
		return math.min(dFace + s * o0, dFace + s * o1), math.max(dFace + s * o0, dFace + s * o1)
	end
	local b0, b1 = at(set, set + 2 * r)
	fbox(f, m, "DoorPull", a - r, b0, zc - hl, a + r, b1, zc + hl, F.ArchTrim)
	local s0, s1 = at(0, set)
	for _, e in { -1, 1 } do
		local zs = zc + e * (hl - D.DOOR_PULL_IN)
		fbox(f, m, "PullStandoff", a - r, s0, zs - r, a + r, s1, zs + r, F.ArchTrim)
	end
end

-- Shopfront glazing in frame f across a0..a1 with its glass on d = gd..gd + GLASS_T: a stall riser from z0 up to zs,
-- glass up to the head zh, bronze mullions (MULLION wide, MULLION_D deep, centred on the glass) at bay edges about
-- `bay` apart, the end mullions flush with a0 and a1; a door opening da0..da1 from z0 up to its head bar at zd and a
-- transom light over it (zd = zh: the door runs up to the head, with neither). open: a pair of glass leaves slid open behind the glass beside the opening (unlocked);
-- otherwise one closed glass leaf standing on the threshold, a brass pull bar on standoffs on its street face (I4,
-- unlocked as the house's door hardware). A brass threshold across the opening (I9) and a dark-stone sill cap on each
-- stall riser, proud of the mullions both ways (I10).
local function glazing(f, m, a0, a1, gd, z0, zs, zh, da0, da1, zd, bay, riser, open)
	local m0, m1 = gd + GT / 2 - MD / 2, gd + GT / 2 + MD / 2
	local function mullion(a, zb)
		fbox(f, m, "Mullion", a - MW / 2, m0, zb, a + MW / 2, m1, zh, P.Fin, true)
	end
	local function run(s0, s1, c0, c1)
		-- a fixed run from s0 to s1 (its outer ends), mullions centred at c0 and c1 at its ends; the riser between
		-- the end mullions' faces
		if c1 - c0 - MW <= D.JOINT_TOL then
			return -- the end mullion and the jamb stand side by side
		end
		fbox(f, m, "Riser", c0 + MW / 2, m0, z0, c1 - MW / 2, m1, zs, riser, true)
		local sl = XF.sill
		-- inside, half as proud: clear of an open door's parked leaves' faces
		fbox(f, m, "Sill", c0 + MW / 2, m0 - sl.proj, zs - sl.t / 2, c1 - MW / 2, m1 + sl.proj / 2, zs + sl.t / 2, F.Sill,
			true)
		local n = math.max(1, math.floor((s1 - s0) / bay + 1 / 2))
		for k = 0, n do
			local c = c0 + (c1 - c0) * k / n
			if k > 0 and k < n then
				mullion(c, zs)
			end
			if k < n then
				fbox(f, m, "ShopGlass", c, gd, zs, c0 + (c1 - c0) * (k + 1) / n, gd + GT, zh, P.Glass, true)
			end
		end
	end
	-- the end mullions and the door jambs stand on z0
	mullion(a0 + MW / 2, z0)
	mullion(a1 - MW / 2, z0)
	mullion(da0 - MW / 2, z0)
	mullion(da1 + MW / 2, z0)
	run(a0, da0 - MW, a0 + MW / 2, da0 - MW / 2)
	run(da1 + MW, a1, da1 + MW / 2, a1 - MW / 2)
	if zd < zh then
		fbox(f, m, "DoorHead", da0, m0, zd, da1, m1, zd + MW, P.Fin, true)
		fbox(f, m, "Transom", da0, gd, zd + MW, da1, gd + GT, zh, P.Glass, true)
	end
	local zt0 = z0 + D.THRESHOLD_T
	fbox(f, m, "Threshold", da0, m0, z0, da1, m1, zt0, F.ArchTrim, true)
	if open then
		local w = (da1 - da0) / 2
		-- the parked leaves stand COPLANAR_SET over z0, off the floor finish laid inside; without a head they stop
		-- under the interior's ceiling finish
		local zt = zd < zh and zd or zh - FT
		fbox(f, m, "DoorLeaf", da0 - w, m1, z0 + D.COPLANAR_SET, da0, m1 + D.LEAF_T, zt, P.Glass)
		fbox(f, m, "DoorLeaf", da1, m1, z0 + D.COPLANAR_SET, da1 + w, m1 + D.LEAF_T, zt, P.Glass)
		-- each parked leaf's pull on its room face at its leading edge
		pull(f, m, da0 - D.DOOR_PULL_IN, m1 + D.LEAF_T, 1, z0)
		pull(f, m, da1 + D.DOOR_PULL_IN, m1 + D.LEAF_T, 1, z0)
	else
		local l0 = gd + GT / 2 - D.LEAF_T / 2
		fbox(f, m, "DoorLeaf", da0, l0, zt0, da1, l0 + D.LEAF_T, zd, P.Glass, true)
		-- the pull at the leaf's free end (away from the jamb nearer the frontage's middle)
		local ap = (da0 + da1) / 2 < (a0 + a1) / 2 and da0 + D.DOOR_PULL_IN or da1 - D.DOOR_PULL_IN
		pull(f, m, ap, l0, -1, z0)
	end
end

-- Shelves against the plane d = d1 (their backs) from a0 to a1: a carcass shelf_d deep and h tall in `fin`, and
-- `tiers` rows of goods on its front, each split into `split` blocks of goods colours.
local function shelving(f, m, a0, a1, d1, z0, h, depth, tiers, split, fin, rng)
	fbox(f, m, "Shelf", a0, d1 - depth / 2, z0, a1, d1, z0 + h, fin)
	local tier = h / tiers
	for k = 0, tiers - 1 do
		local zb = z0 + k * tier
		fbox(f, m, "ShelfBoard", a0, d1 - depth, zb, a1, d1 - depth / 2, zb + MW, fin)
		local w = (a1 - a0) / split
		for j = 0, split - 1 do
			fbox(f, m, "Goods", a0 + j * w + MW, d1 - depth + MW, zb + MW, a0 + (j + 1) * w - MW, d1 - depth / 2,
				zb + tier - MW, pick(rng, GOODS))
		end
	end
end

-- the plan side facing into a frame's building from its street face, and a piece's yaw facing it (Fitout.FACING)
local INTO = { S = "N", N = "S", W = "E", E = "W" }

-- the plan point of frame point (a, d)
local fxy = function(f, a, d)
	return f.pt(a, d)
end

-- The front room's kinds beyond the shelves, the counter and the tables (DistrictPlan.DETAIL_POLISH.front), each
-- in the room a0..a1, d0..back (the back wall's face) on the floor zf, built from the house's Props, Furniture and
-- Fitout pieces (unlocked furniture).
local READS = {}
-- a café: the back counter with an espresso machine and cups on it, two standing tables in the room
function READS.cafe(f, m, a0, a1, d0, back, zf, rng)
	local q, c = B.props, XF.cafe
	local zt = zf + Plan.COUNTER_Z
	fbox(f, m, "Counter", a0, back - q.counter_d, zf, a1, back, zt, pick(rng, { P.Oak, P.Walnut, P.BlackStone }))
	local mw, md, mh = c.machine[1], c.machine[2], c.machine[3]
	local am = a0 + q.counter_d
	fbox(f, m, "CoffeeMachine", am, back - md, zt, am + mw, back, zt + mh, P.Stainless)
	for _, a in Props.spread(am + mw, a1, c.cups) do
		local x, y = fxy(f, a, back - q.counter_d / 2)
		Props.waterCup(m, x, y, G + zt)
	end
	local dm = (d0 + back - q.counter_d) / 2
	for _, a in Props.spread(a0, a1, c.tables) do
		local x, y = fxy(f, a, dm)
		Fitout.standingTable(m, x, y, G + zf)
	end
end
-- a salon: mirrors on the back wall over a ledge of bottles, a chair facing each
function READS.salon(f, m, a0, a1, d0, back, zf, rng)
	local c = XF.salon
	local mw, mh = c.mirror[1], c.mirror[2]
	local zl = zf + c.z
	local ledge = B.props.shelf_d
	for _, a in Props.spread(a0, a1, c.chairs) do
		fbox(f, m, "Mirror", a - mw / 2, back - MW, zl, a + mw / 2, back, zl + mh, F.HallMirror)
		fbox(f, m, "Ledge", a - mw / 2, back - ledge, zl - MW, a + mw / 2, back, zl, P.Walnut)
		for _, b in Props.spread(a - mw / 2, a + mw / 2, c.bottles) do
			local x, y = fxy(f, b, back - ledge / 2)
			Props.bottle(m, x, y, G + zl, pick(rng, { F.BarSoju, F.BarBrown }))
		end
		local x, y = fxy(f, a, (d0 + back) / 2)
		Furniture.chair(m, "Chair", x, y, Fitout.FACING[INTO[f.front]], G + zf, G + zf + Plan.SEAT_Z,
			G + zf + Plan.COUNTER_Z, pick(rng, { P.Walnut, P.Oak }))
	end
end
-- a tailor: a cutting table with bolts of cloth on it, coat racks of garments behind
function READS.tailor(f, m, a0, a1, d0, back, zf, rng)
	local c = XF.tailor
	local tw, td = c.table[1], c.table[2]
	local am, dm = (a0 + a1) / 2, d0 + (back - d0) / 2 - td / 2
	local zt = zf + Plan.COUNTER_Z
	fbox(f, m, "CuttingTable", am - tw / 2, dm - td / 2, zt - Plan.TABLE_TOP_T, am + tw / 2, dm + td / 2, zt, P.Oak)
	for _, s in { -1, 1 } do
		local a = am + s * (tw / 2 - MW)
		fbox(f, m, "TableLeg", a - MW / 2, dm - td / 2, zf, a + MW / 2, dm + td / 2, zt - Plan.TABLE_TOP_T, P.Walnut)
	end
	for _, a in Props.spread(am - tw / 2, am + tw / 2, c.bolts) do
		local xa, ya = fxy(f, a, dm - td / 2 + c.bolt)
		local xb, yb = fxy(f, a, dm + td / 2 - c.bolt)
		Kit.tube(m, "ClothBolt", xa, ya, G + zt + c.bolt, xb, yb, G + zt + c.bolt, c.bolt, pick(rng, BANNER)[1])
	end
	-- the garment rail along the back wall: two posts, a brass rail at a standing avatar's height, coats on it
	local dr = back - D.COAT_W / 2
	local zr = zf + D.COAT_RACK_H
	for _, a in { a0 + MW, a1 - MW } do
		fbox(f, m, "RailPost", a - MW / 2, dr - MW / 2, zf, a + MW / 2, dr + MW / 2, zr, P.Walnut)
	end
	fbox(f, m, "GarmentRail", a0 + MW + MW / 2, dr - MW / 2, zr - MW / 2, a1 - MW - MW / 2, dr + MW / 2, zr, P.Brass)
	for i, a in Props.spread(a0 + MW * 2, a1 - MW * 2, c.garments) do
		fbox(f, m, "Coat", a - D.COAT_T / 2, dr - D.COAT_W / 2, zr - MW / 2 - D.COAT_L, a + D.COAT_T / 2, dr + D.COAT_W / 2,
			zr - MW / 2, F.Coats[(i - 1) % #F.Coats + 1])
	end
end

-- The lit interior read behind a shopfront (not enterable): a floor, a back wall panel, a dark ceiling with one warm
-- glow strip recessed in it across the room's middle (README section 7's hidden glow, no light), and the room's
-- kind (DETAIL_POLISH.front.kinds, or `kind` given: a café front gets the tables), between a0..a1 and d0..d1 under
-- the ceiling plane z1.
local function interiorRead(f, m, a0, a1, d0, d1, z0, z1, rng, kind)
	local fin = finishOf(pick(rng, B.interiors))
	local q = B.props
	local zc = z1 - XF.ceil_t
	fbox(f, m, "ShopFloor", a0, d0, z0, a1, d1, z0 + FT, fin, true)
	fbox(f, m, "ShopWall", a0, d1 - FT, z0 + FT, a1, d1, zc, fin, true)
	local sm, sw = (d0 + d1 - FT) / 2, XF.strip_w / 2
	local ceil = finishOf(XF.ceiling)
	fbox(f, m, "ShopCeiling", a0, d0, zc, a1, sm - sw, z1, ceil, true)
	fbox(f, m, "ShopCeiling", a0, sm + sw, zc, a1, d1, z1, ceil, true)
	Kit.dayNight(fbox(f, m, "ShopGlow", a0, sm - sw, z1 - DT, a1, sm + sw, z1, P.Glow, false, { CastShadow = false }),
		ALL_DAY)
	local zf, back = z0 + FT, d1 - FT
	kind = kind or pick(rng, XF.kinds)
	if READS[kind] then
		READS[kind](f, m, a0, a1, d0, back, zf, rng)
	elseif kind == "shelves" then
		shelving(f, m, a0, a1, back, zf, q.shelf_h, q.shelf_d * 2, 2, 2, P.Walnut, rng)
	elseif kind == "counter" then
		local mid = (a0 + a1) / 2
		fbox(f, m, "Counter", a0, back - q.shelf_d - q.counter_d * 2, zf, mid, back - q.shelf_d - q.counter_d,
			zf + Plan.COUNTER_Z, pick(rng, { P.Oak, P.Walnut, P.BlackStone }))
		shelving(f, m, a0, a1, back, zf, q.shelf_h, q.shelf_d, 2, 1, P.Oak, rng)
	else
		local t = q.table / 2
		for k = 1, q.tables do
			local c = a0 + (a1 - a0) * k / (q.tables + 1)
			local dc = (d0 + back) / 2
			fbox(f, m, "Table", c - t, dc - t, zf + Plan.TABLE_TOP_Z - Plan.TABLE_TOP_T, c + t, dc + t,
				zf + Plan.TABLE_TOP_Z, P.Oak)
			fbox(f, m, "TableLeg", c - MW, dc - MW, zf, c + MW, dc + MW, zf + Plan.TABLE_TOP_Z - Plan.TABLE_TOP_T,
				P.Fin)
		end
		fbox(f, m, "Counter", a0, back - q.counter_d, zf, a1, back, zf + Plan.COUNTER_Z, P.Walnut)
	end
end

-- The shade pocket in a shopfront's head reveal (I10): a bronze box under the fascia from a mullion's width behind
-- the street face back to the glass at gd, across a0..a1 (between the piers), XF.reveal.h deep under the head zh.
local function shadePocket(f, m, a0, a1, gd, zh)
	fbox(f, m, "ShadePocket", a0, MW, zh - XF.reveal.h, a1, gd, zh, F.ShadePocket, true)
end

-- the fronts STREET spills café tables in front of (DP.GROUND.street.cafes: DP.BUILDINGS ids): a tables room
-- and a café or food name
local CAFES = {}
for _, i in (DP.GROUND and DP.GROUND.street and DP.GROUND.street.cafes) or {} do
	CAFES[i] = true
end

-- the vista faces per building (DistrictPlan.DETAIL_POLISH.vista: {building id, face})
local VISTA = {}
for _, v in X.vista or {} do
	VISTA[v[1]] = VISTA[v[1]] or {}
	table.insert(VISTA[v[1]], v[2])
end

-- a building's facade finish and its tone (brick-like runs of the house's toned concrete)
local function facade(rng)
	local fin = finishOf(pick(rng, B.finishes))
	return fin, { color = Kit.tone(fin[2], pick(rng, B.tones)) }
end

-- ---------------------------------------------------------------- upper storeys and roofs
-- The window rhythm across a facade W wide: {a0, a1} per window, evenly spaced or in pairs (seeded).
local function windows(W, rng)
	local ww = rng:NextNumber(B.win_w[1], B.win_w[2])
	local gap = B.win_gap
	local out = {}
	local paired = rng:NextNumber() < 1 / 2 and W >= 2 * (2 * ww + gap) + gap * 2
	if paired then
		local pw = 2 * ww + gap
		local k = math.max(1, math.floor((W - gap * 2) / (pw + gap * 2)))
		local pier = (W - k * pw) / (k + 1)
		for j = 0, k - 1 do
			local a = pier + j * (pw + pier)
			table.insert(out, { a, a + ww })
			table.insert(out, { a + ww + gap, a + pw })
		end
	else
		local k = math.max(1, math.floor((W - gap) / (ww + gap)))
		local pier = (W - k * ww) / (k + 1)
		for j = 0, k - 1 do
			local a = pier + j * (ww + pier)
			table.insert(out, { a, a + ww })
		end
	end
	return out
end

-- One upper storey's punched facade at floor z0 in frame f: spandrel and lintel bands, piers between the windows,
-- the glass (or drawn curtains) set back win_reveal behind the face, a stone sill under each window.
local function punched(f, m, z0, wins, fin, fo, rng, bal)
	local W, rv = f.W, B.win_reveal
	local zs, zh = z0 + B.win[1], z0 + B.win[2]
	fbox(f, m, "Spandrel", 0, 0, z0, W, rv, zs, fin, true, fo)
	fbox(f, m, "Lintel", 0, 0, zh, W, rv, z0 + FL, fin, true, fo)
	local prev = 0
	for _, w in wins do
		fbox(f, m, "Pier", prev, 0, zs, w[1], rv, zh, fin, true, fo)
		fbox(f, m, "Sill", w[1] - MW, -MW, zs, w[2] + MW, rv - GT, zs + MW, CF.SlabEdge, true)
		-- the head over the opening, standing COPLANAR_SET proud of the lintel (off a corner neighbour's side)
		fbox(f, m, "WindowHead", w[1] - MW, -MW - D.COPLANAR_SET, zh - MW, w[2] + MW, -D.COPLANAR_SET, zh, CF.SlabEdge,
			true)
		local pane = rng:NextNumber() < B.curtain and F.Upholstery or CF.TowerGlass
		fbox(f, m, "Window", w[1], rv - GT, zs + MW, w[2], rv, zh, pane, true)
		local c = (w[1] + w[2]) / 2
		fbox(f, m, "WindowMullion", c - MW / 2, rv - GT - MW, zs + MW, c + MW / 2, rv - GT, zh, P.Fin, true)
		prev = w[2]
	end
	fbox(f, m, "Pier", prev, 0, zs, W, rv, zh, fin, true, fo)
	-- the floor line: a string course standing COPLANAR_SET proud of the face (off the faces it passes: a corner
	-- neighbour's side, the slab band), level with the neighbours' (every row shares the storeys),
	-- stopping at a balcony's slab (bal: its a0, a1), which carries the line there
	local runs = bal and { { 0, bal[1] }, { bal[2], W } } or { { 0, W } }
	for _, r in runs do
		if r[2] > r[1] then
			fbox(f, m, "StringCourse", r[1], -MW - D.COPLANAR_SET, z0 - MW, r[2], -D.COPLANAR_SET, z0, CF.SlabEdge,
				true)
		end
	end
end

-- One upper storey of a glass facade: a bronze band at the floor, the glass set back, bronze mullions every bay.
local function curtainWall(f, m, z0)
	local W, rv = f.W, B.win_reveal
	local zb = z0 + B.band
	fbox(f, m, "Band", 0, 0, z0, W, rv, zb, P.Fin, true)
	fbox(f, m, "Window", 0, rv - GT, zb, W, rv, z0 + FL, CF.TowerGlass, true)
	local n = math.max(1, math.floor(W / B.bay + 1 / 2))
	for k = 0, n do
		local a = math.clamp(k * W / n, MW / 2, W - MW / 2)
		fbox(f, m, "Mullion", a - MW / 2, 0, zb, a + MW / 2, rv - GT, z0 + FL, P.Fin, true)
	end
end

-- A balcony at floor z0 across a0..a1 in front of the face: its slab, glass guards on three sides and a bronze top
-- rail run through the shared corner points (Kit.trimRun), meeting the facade.
local function balcony(f, m, a0, a1, z0)
	local q = B.balcony
	fbox(f, m, "BalconySlab", a0, -q.proj, z0 - q.t, a1, 0, z0, CF.SlabEdge, true)
	local zr = z0 + q.rail - q.post
	fbox(f, m, "BalconyGuard", a0, -q.proj, z0, a0 + GT, 0, zr, P.Glass, true)
	fbox(f, m, "BalconyGuard", a1 - GT, -q.proj, z0, a1, 0, zr, P.Glass, true)
	fbox(f, m, "BalconyGuard", a0 + GT, -q.proj, z0, a1 - GT, -q.proj + GT, zr, P.Glass, true)
	local h = q.post / 2
	local pts = {}
	for _, ad in { { a0 + h, 0 }, { a0 + h, -q.proj + h }, { a1 - h, -q.proj + h }, { a1 - h, 0 } } do
		local x, y = f.pt(ad[1], ad[2])
		table.insert(pts, { x, y, G + zr + h })
	end
	for _, p in Kit.trimRun(m, "BalconyRail", pts, { 0, 0, 1 }, q.post, q.post, P.Fin) do
		add(p, true)
	end
end

-- An outdoor air-conditioning unit under a window: its casing and a grille face (unlocked: it runs).
local function acUnit(f, m, a, zt)
	local q = B.ac
	fbox(f, m, "AcUnit", a - q.w / 2, -q.d, zt - q.h, a + q.w / 2, 0, zt, P.Ceramic)
	fbox(f, m, "AcGrille", a - q.w / 2 + MW, -q.d - DT, zt - q.h + MW, a + q.w / 2 - MW, -q.d, zt - MW, P.Grate)
end

-- The rects of every building (Shophouse.build sets it): runs round a building stop where another stands by it.
local allRects = {}

-- Runs round plan rect r (building self) on a centre line `off` outside its faces (negative: inside), as Kit.run
-- points: {pts, closed}. A face with another building within B.well of it is covered (against it, or across a light
-- well) and gets no run: the whole ring when no face is covered, else open runs over the uncovered faces, whose ends
-- stop on the mass's corner where the covering building touches it and B.well / 2 short of it across a light well
-- (so a run never meets the neighbour's across the well, within the joints gate's reach).
local function ringRuns(r, self, off)
	-- the faces counter-clockwise from the south: {start corner, end corner, outward normal}
	local faces = {
		{ { r[1], r[2] }, { r[3], r[2] }, { 0, -1 } },
		{ { r[3], r[2] }, { r[3], r[4] }, { 1, 0 } },
		{ { r[3], r[4] }, { r[1], r[4] }, { 0, 1 } },
		{ { r[1], r[4] }, { r[1], r[2] }, { -1, 0 } },
	}
	local function near(fc, w)
		local n = fc[3]
		local s = {
			math.min(fc[1][1], fc[2][1]) + math.min(n[1], 0) * w, math.min(fc[1][2], fc[2][2]) + math.min(n[2], 0) * w,
			math.max(fc[1][1], fc[2][1]) + math.max(n[1], 0) * w, math.max(fc[1][2], fc[2][2]) + math.max(n[2], 0) * w,
		}
		for j, o in allRects do
			if j ~= self and o[1] < s[3] and o[3] > s[1] and o[2] < s[4] and o[4] > s[2] then
				return true
			end
		end
		return false
	end
	local free, touch = {}, {}
	for i, fc in faces do
		free[i] = not near(fc, B.well)
		touch[i] = near(fc, D.JOINT_TOL)
	end
	local function corner(i)
		-- the centre line's corner at the start of face i (between faces i - 1 and i)
		local q, n0, n1 = faces[i][1], faces[(i - 2) % #faces + 1][3], faces[i][3]
		return { q[1] + (n0[1] + n1[1]) * off, q[2] + (n0[2] + n1[2]) * off }
	end
	-- an open end on face i at its corner q (sgn +1 at its start, -1 at its end), beside covered face c
	local function stop(i, q, sgn, c)
		local fc = faces[i]
		local len = math.abs(fc[2][1] - fc[1][1]) + math.abs(fc[2][2] - fc[1][2])
		local u = { (fc[2][1] - fc[1][1]) / len, (fc[2][2] - fc[1][2]) / len }
		local back = touch[c] and 0 or B.well / 2
		return { q[1] + fc[3][1] * off + sgn * u[1] * back, q[2] + fc[3][2] * off + sgn * u[2] * back }
	end
	local runs = {}
	if free[1] and free[2] and free[3] and free[4] then
		table.insert(runs, { closed = true, pts = { corner(1), corner(2), corner(3), corner(4) } })
		return runs
	end
	local k = 1
	while free[k] do
		k += 1
	end
	local run
	for s = 1, #faces do
		local i = (k + s - 1) % #faces + 1
		local fc = faces[i]
		if free[i] then
			local prev, nxt = (i - 2) % #faces + 1, i % #faces + 1
			if not run then
				run = { pts = { stop(i, fc[1], 1, prev) } }
			else
				table.insert(run.pts, corner(i))
			end
			if not free[nxt] then
				table.insert(run.pts, stop(i, fc[2], -1, nxt))
				table.insert(runs, run)
				run = nil
			end
		end
	end
	return runs
end

-- The roof of plan rect r (building self) at z: a parapet (ringRuns, its outer faces on r) in the slab-edge finish, a coping apart from the
-- facade finishes so it reads as its own member over the top storey, a water tank on its stand, a condenser box and, on
-- some, the stair head; placed in the roof's middle away from the parapet.
local function roof(m, r, z, fin, fo, rng, self)
	local pt = B.parapet_t
	local section = { across = pt, z0 = G + z, z1 = G + z + B.parapet }
	for _, rn in ringRuns(r, self, -pt / 2) do
		for _, q in Kit.run(m, "Parapet", rn.pts, section, CF.SlabEdge, { closed = rn.closed }) do
			add(q, true)
		end
	end
	local tk, pl, hut = B.tank, B.plant, B.hut
	local x0, y0, x1, y1 = r[1] + pt, r[2] + pt, r[3] - pt, r[4] - pt
	local wide = x1 - x0 >= y1 - y0
	-- the tank at one end of the roof's long axis, the plant at the other
	local tx = wide and (rng:NextNumber() < 1 / 2 and x0 + tk.r or x1 - tk.r) or (x0 + x1) / 2
	local ty = wide and (y0 + y1) / 2 or (rng:NextNumber() < 1 / 2 and y0 + tk.r or y1 - tk.r)
	box(m, "TankStand", tx - tk.r, ty - tk.r, z, tx + tk.r, ty + tk.r, z + tk.stand, P.Fin, true)
	add(Kit.cylinder(m, "Tank", tx, ty, G + z + tk.stand, G + z + tk.stand + tk.h, tk.r, P.Stainless), true)
	local px = wide and x0 + x1 - tx or (x0 + x1) / 2
	local py = wide and (y0 + y1) / 2 or y0 + y1 - ty
	local hw, hd = pl.w / 2, pl.d / 2
	if not wide then
		hw, hd = hd, hw
	end
	box(m, "Plant", px - hw, py - hd, z, px + hw, py + hd, z + pl.h, P.Stainless)
	for _, s in { -1, 1 } do
		local vx = wide and px or px + s * (hw + B.vent.r)
		local vy = wide and py + s * (hd + B.vent.r) or py
		add(Kit.cylinder(m, "Vent", vx, vy, G + z, G + z + B.vent.h, B.vent.r, P.Stainless), true)
	end
	local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
	if rng:NextNumber() < hut.share and math.min(x1 - x0, y1 - y0) > hut.w + tk.r * 2 then
		box(m, "StairHead", cx - hut.w / 2, cy - hut.d / 2, z, cx + hut.w / 2, cy + hut.d / 2, z + hut.h, fin, true, fo)
	end
	-- the aerial mast in a roof corner opposite the tank
	local ax = tx < cx and x1 - B.mast.r * 2 or x0 + B.mast.r * 2
	local ay = ty < cy and y1 - B.mast.r * 2 or y0 + B.mast.r * 2
	add(Kit.cylinder(m, "Mast", ax, ay, G + z, G + z + B.mast.h, B.mast.r, P.Fin), true)
end

-- plan rect of frame f between (a0, d0) and (a1, d1)
local function frect(f, a0, d0, a1, d1)
	local xa, ya = f.pt(a0, d0)
	local xb, yb = f.pt(a1, d1)
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end

-- whether plan rect r overlaps a deck stair or escalator (DistrictPlan.STAIRS, DistrictPlan.GROUND.escalators)
local function overStair(r)
	local rects = {}
	for _, s in DP.STAIRS do
		table.insert(rects, s.rect)
	end
	for _, e in DP.GROUND.escalators do
		table.insert(rects, e.rect)
	end
	for _, q in rects do
		if r[1] < q[3] and r[3] > q[1] and r[2] < q[4] and r[4] > q[2] then
			return true
		end
	end
	return false
end

-- whether building b's street face stands against another building (the row behind it built hard against it): it
-- has no street, so it is built as a back building
local function frontCovered(b)
	local f = frame(b.rect, b.front)
	local r = frect(f, 0, -2 * D.JOINT_TOL, f.W, 0)
	for j, o in allRects do
		if j ~= b.i and o[1] < r[3] - D.JOINT_TOL and o[3] > r[1] + D.JOINT_TOL and o[2] < r[4] - D.JOINT_TOL
			and o[4] > r[2] + D.JOINT_TOL then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- the families
-- A shophouse: the ground storey (a lit shopfront under a fascia sign and the first floor's slab band, an awning, on
-- some a fixed canopy over the sign), the upper storeys (punched windows in a seeded rhythm with balconies, outdoor
-- units and stacked signs, or a glass facade), blade signs and banners, and the roof. shop: the enterable shop's
-- record when this building holds one (its ground storey is then built by the shop).
local enterableShell -- defined with the enterable shops below
local function shophouse(m, b, rng, name, shop)
	local f = frame(b.rect, b.front)
	local W, Dp = f.W, f.D
	local n = b.storeys
	local top = H0 + (n - 1) * FL
	local fin, fo = facade(rng)
	local pr, gd = B.pier, B.reveal
	local idp = gd + GT + B.interior
	local zb = H0 - B.band
	local bannerA
	if not shop then
		fbox(f, m, "Mass", 0, idp, 0, W, Dp, B.shop_h, fin, true, fo)
		fbox(f, m, "ShopPier", 0, 0, 0, pr, idp, B.shop_h, fin, true, fo)
		fbox(f, m, "ShopPier", W - pr, 0, 0, W, idp, B.shop_h, fin, true, fo)
		fbox(f, m, "Fascia", 0, 0, B.shop_h, W, Dp, zb, fin, true, fo)
		fbox(f, m, "SlabBand", 0, 0, zb, W, Dp, H0, CF.SlabEdge, true)
		-- the door at the middle or at one end
		local dw = B.door_w
		local spots = { (W - dw) / 2, pr + MW * 2, W - pr - MW * 2 - dw }
		local da0 = pick(rng, spots)
		glazing(f, m, pr, W - pr, gd, 0, B.stall, B.shop_h, da0, da0 + dw, Plan.DOOR_H, B.bay, P.BlackStone)
		shadePocket(f, m, pr, W - pr, gd, B.shop_h)
		interiorRead(f, m, pr, W - pr, gd + MD, idp, 0, B.shop_h, rng, CAFES[b.i] and "tables" or nil)
		-- the fascia sign: the building's light box, else brass or painted
		local style = b.sign == "lit" and "lit" or pick(rng, S.styles)
		sign(f, m, pr + S.inset, W - pr - S.inset, B.shop_h + S.inset, zb - S.inset, 0,
			style == "lit" and "lit" or (style == "brass" and "brass" or "painted"), name, rng)
		local aw = B.awning
		if rng:NextNumber() < aw.share then
			local fab = pick(rng, AWNING)
			local zl = B.shop_h - aw.drop
			slope(f, m, "Awning", pr, W - pr, 0, B.shop_h, -aw.proj, zl, aw.t, fab, true)
			fbox(f, m, "AwningValance", pr, -aw.proj - aw.t, zl - aw.valance, W - pr, -aw.proj, zl, fab, true)
		end
		-- no canopy where a deck stair or escalator climbs past the front (its steps would cut through it)
		if rng:NextNumber() < B.canopy.share and not overStair(frect(f, 0, -B.canopy.proj, W, 0)) then
			fbox(f, m, "Canopy", 0, -B.canopy.proj, zb - B.canopy.t, W, 0, zb, P.Fin, true)
		end
		if style == "banner" then
			local q = S.banner
			bannerA = da0 > W / 2 and pr / 2 or W - pr / 2
			-- hung under the next floor's string course, clear of it
			local zt = H0 + FL - MW * 2
			blade(f, m, bannerA, zt - q.h, zt, q.w, MW, MW, name, rng, "fabric")
		end
	else
		enterableShell(m, b, f, shop, fin, fo, rng, name)
	end
	if n < 2 then
		roof(m, b.rect, H0, fin, fo, rng, b.i)
		return
	end
	-- upper storeys
	fbox(f, m, "Mass", 0, B.win_reveal, H0, W, Dp, top, fin, true, fo)
	local glass = rng:NextNumber() < B.glass_share
	local wins = windows(W, rng)
	local upper = rng:NextNumber() < S.upper.share
	for s = 2, n do
		local z0 = H0 + (s - 2) * FL
		if glass then
			curtainWall(f, m, z0)
		else
			local stacked = upper and s <= 1 + S.upper.storeys
			-- a balcony over one window (not on a storey with a stacked sign, whose plate spans the windows)
			local bal
			if s > 2 and not stacked and rng:NextNumber() < B.balcony.share then
				local w = pick(rng, wins)
				bal = { math.max(0, w[1] - B.win_gap / 2), math.min(W, w[2] + B.win_gap / 2) }
			end
			punched(f, m, z0, wins, fin, fo, rng, bal)
			local zs = z0 + B.win[1]
			if stacked then
				-- a stacked sign across the spandrel: another business upstairs
				sign(f, m, wins[1][1], wins[#wins][2], zs - MW - S.upper.h, zs - MW, 0, "painted", pick(rng, B.names), rng)
			else
				for _, w in wins do
					if rng:NextNumber() < B.ac.share / #wins then
						acUnit(f, m, (w[1] + w[2]) / 2, zs - MW)
					end
				end
			end
			if bal then
				balcony(f, m, bal[1], bal[2], z0)
			end
		end
	end
	-- the blank end walls that close a walkway's axis (DETAIL_POLISH.vista): a glass band per upper storey with its
	-- sill and bronze mullions, as the edge frontage's
	-- where two meet at a corner, the north or south face's band and sill run on over the other's ends
	local vfaces = {}
	for _, face in VISTA[b.i] or {} do
		vfaces[face] = true
	end
	-- the faces at a north or south face's a = 0 and a = W ends
	local ENDS = { S = { "W", "E" }, N = { "E", "W" } }
	for _, face in VISTA[b.i] or {} do
		local fs = frame(b.rect, face)
		local Wf = fs.W
		local nm = math.max(1, math.floor(Wf / B.bay + 1 / 2))
		local e = ENDS[face]
		local over0, over1 = e and vfaces[e[1]], e and vfaces[e[2]]
		for s = 2, n do
			local z0 = H0 + (s - 2) * FL
			local zs, zh = z0 + B.win[1], z0 + B.win[2]
			fbox(fs, m, "WindowBand", over0 and -GT or 0, -GT, zs, over1 and Wf + GT or Wf, 0, zh, CF.TowerGlass, true)
			fbox(fs, m, "Sill", over0 and -GT - MW or 0, -GT - MW, zs - MW, over1 and Wf + GT + MW or Wf, 0, zs,
				CF.SlabEdge, true)
			for k = 1, nm - 1 do
				local a = k * Wf / nm
				fbox(fs, m, "Mullion", a - MW / 2, -GT - MW, zs, a + MW / 2, -GT, zh, P.Fin, true)
			end
		end
	end
	-- a downpipe from the roof to the slab band at the right-hand end of the facade
	fcyl(f, m, "Downpipe", W - MW, -MW, H0, top, MW / 2, CF.SlabEdge, true)
	-- a blade sign on the upper floors at one end of the facade
	local q = S.blade
	if rng:NextNumber() < q.share then
		local h = math.min(rng:NextNumber(q.h[1], q.h[2]), top - H0 - MW * 2)
		-- the arms clear every storey's string course (punched's z0 - MW .. z0, z0 = H0 + k FL) by MW: the bottom arm
		-- (H0 + 2 MW up) by its height; the top arm (H0 + h - MW .. H0 + h) hangs MW under a course it would reach
		local k = math.floor(h / FL + 1 / 2)
		if math.abs(h - k * FL) < MW * 2 then
			h = k * FL - MW * 2
		end
		local a = rng:NextNumber() < 1 / 2 and pr / 2 or W - pr / 2
		if bannerA then
			-- the other end from the banner
			a = W - bannerA
		end
		local kind = b.sign == "lit" and "lit" or pick(rng, { "brass", "painted" })
		blade(f, m, a, H0 + MW, H0 + MW + h, q.w, q.t, q.arm, name, rng, kind)
	end
	roof(m, b.rect, top, fin, fo, rng, b.i)
end

-- A back building in a block's interior: a mass with a band of windows per storey round the faces seen over the
-- rows (ringRuns: Kit.run on a centre line half a band out from the mass, round the building or over its uncovered
-- faces), and its roof.
local function backBuilding(m, b, rng, self)
	local r = b.rect
	local fin, fo = facade(rng)
	local top = H0 + (b.storeys - 1) * FL
	box(m, "Mass", r[1], r[2], 0, r[3], r[4], top, fin, true, fo)
	local runs = ringRuns(r, self, GT / 2)
	for s = 1, b.storeys do
		local z0 = s == 1 and 0 or H0 + (s - 2) * FL
		local section = { across = GT, z0 = G + z0 + B.win[1], z1 = G + z0 + B.win[2] }
		for _, rn in runs do
			for _, q in Kit.run(m, "WindowBand", rn.pts, section, CF.TowerGlass, { closed = rn.closed }) do
				add(q, true)
			end
		end
	end
	roof(m, r, top, fin, fo, rng, self)
end

-- An edge-frontage building (the outer side of the edge streets): a glazed ground storey with a painted fascia sign
-- and, on some, an awning; banded upper windows with bronze mullions; a parapet and a tank.
local function edgeBuilding(m, b, rng, name)
	local f = frame(b.rect, b.front)
	local W, Dp = f.W, f.D
	local fin, fo = facade(rng)
	local top = H0 + (b.storeys - 1) * FL
	local pr, gd = B.pier, B.reveal
	fbox(f, m, "Mass", 0, gd + GT, 0, W, Dp, H0, fin, true, fo)
	if top > H0 then
		fbox(f, m, "Mass", 0, 0, H0, W, Dp, top, fin, true, fo)
	end
	fbox(f, m, "ShopPier", 0, 0, 0, pr, gd + GT, B.shop_h, fin, true, fo)
	fbox(f, m, "ShopPier", W - pr, 0, 0, W, gd + GT, B.shop_h, fin, true, fo)
	fbox(f, m, "Fascia", 0, 0, B.shop_h, W, gd + GT, H0, fin, true, fo)
	fbox(f, m, "ShopGlass", pr, gd, B.stall, W - pr, gd + GT, B.shop_h, CF.TowerGlass, true)
	fbox(f, m, "Riser", pr, gd, 0, W - pr, gd + GT, B.stall, P.BlackStone, true)
	sign(f, m, pr + S.inset, W - pr - S.inset, B.shop_h + S.inset, H0 - B.band - S.inset, 0,
		b.sign == "lit" and "lit" or "painted", name, rng)
	local aw = B.awning
	if rng:NextNumber() < aw.share then
		slope(f, m, "Awning", pr, W - pr, 0, B.shop_h, -aw.proj, B.shop_h - aw.drop, aw.t, pick(rng, AWNING), true)
	end
	local nm = math.max(1, math.floor(W / B.bay + 1 / 2))
	for s = 2, b.storeys do
		local z0 = H0 + (s - 2) * FL
		local zs, zh = z0 + B.win[1], z0 + B.win[2]
		fbox(f, m, "WindowBand", 0, -GT, zs, W, 0, zh, CF.TowerGlass, true)
		fbox(f, m, "Sill", 0, -GT - MW, zs - MW, W, 0, zs, CF.SlabEdge, true)
		for k = 1, nm - 1 do
			local a = k * W / nm
			fbox(f, m, "Mullion", a - MW / 2, -GT - MW, zs, a + MW / 2, -GT, zh, P.Fin, true)
		end
	end
	fbox(f, m, "Parapet", 0, 0, top, W, B.parapet_t, top + B.parapet, CF.SlabEdge, true)
	local tk = B.tank
	local a = rng:NextNumber(tk.r * 2, W - tk.r * 2)
	fcyl(f, m, "Tank", a, Dp / 2, top, top + tk.h, tk.r, P.Stainless, true)
end

-- ---------------------------------------------------------------- the enterable shops' shells
-- Shops.luau (5o-shops) builds the six walk-in interiors into the shell's chunk; without it the shell stands empty.
local okShops, Shops = pcall(function()
	return require(script.Parent.Shops)
end)

-- parts under a model
local function partsIn(m)
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local shopParts = 0                            -- parts of the shops' shells and interiors (their own family)
local pendingShops = {}                        -- {chunk, parent} per enterable shop, flushed after the rows

-- the interior's volume and door for Shops.build, in frame(s.rect, s.front) terms
local function callShops(m, s, inner)
	if okShops then
		Shops.build(m, s, inner)
	else
		warn("Shophouse: Shops.luau did not load; the " .. s.kind .. "'s shell stands empty: " .. tostring(Shops))
	end
end

-- An enterable shop's shell in its building's ground storey: the building's ground mass round the shop rect, and
-- in the shop rect (frame f = frame(s.rect, s.front)) the side walls (the piers, full depth), the back wall, the
-- fascia and slab band over the ceiling, the shopfront glazing with the door opening per the plan's door (two
-- glass leaves slid open), the fascia sign and the awning. The interior volume is left for Shops.build.
enterableShell = function(_, b, bf, s, fin, fo, rng, _name)
	local m, flush = Kit.chunk("Shop_" .. string.gsub(s.kind, " ", ""))
	local before = made
	for _, q in Surfaces.minus(b.rect, { s.rect }) do
		box(m, "Mass", q[1], q[2], 0, q[3], q[4], H0 - B.band, fin, true, fo)
		box(m, "SlabBand", q[1], q[2], H0 - B.band, q[3], q[4], H0, CF.SlabEdge, true)
	end
	local f = frame(s.rect, s.front)
	local W, Dd = f.W, f.D
	local pr, gd, ceil = B.pier, B.reveal, B.shop.ceil
	local zb = H0 - B.band
	fbox(f, m, "ShopPier", 0, 0, 0, pr, Dd, ceil, fin, true, fo)
	fbox(f, m, "ShopPier", W - pr, 0, 0, W, Dd, ceil, fin, true, fo)
	fbox(f, m, "ShopBackWall", pr, Dd - B.shop.wall, 0, W - pr, Dd, ceil, fin, true, fo)
	fbox(f, m, "Fascia", 0, 0, ceil, W, Dd, zb, fin, true, fo)
	fbox(f, m, "SlabBand", 0, 0, zb, W, Dd, H0, CF.SlabEdge, true)
	-- the door: centred on the plan's door point, two shop doors wide
	local dx, dy = s.door[1], s.door[2]
	local mid
	for _, a in { 0, W } do
		local x, y = f.pt(a, 0)
		if mid == nil then
			mid = (s.front == "S" or s.front == "N") and math.abs(dx - x) or math.abs(dy - y)
		end
	end
	local da0, da1 = mid - B.door_w, mid + B.door_w
	glazing(f, m, pr, W - pr, gd, 0, B.stall, ceil, da0, da1, Plan.DOOR_H, B.bay, P.BlackStone, true)
	shadePocket(f, m, pr, W - pr, gd, ceil)
	local style = b.sign == "lit" and "lit" or pick(rng, { "brass", "painted" })
	sign(f, m, pr + S.inset, W - pr - S.inset, ceil + S.inset, zb - S.inset, 0, style, B.shops[s.kind], rng)
	local aw = B.awning
	local fab = pick(rng, AWNING)
	local zl = ceil - aw.drop
	slope(f, m, "Awning", pr, W - pr, 0, ceil, -aw.proj, zl, aw.t, fab, true)
	fbox(f, m, "AwningValance", pr, -aw.proj - aw.t, zl - aw.valance, W - pr, -aw.proj, zl, fab, true)
	made = before
	callShops(m, s, {
		a0 = pr, a1 = W - pr, d0 = gd + GT / 2 + MD / 2, d1 = Dd - B.shop.wall, z0 = 0, z1 = ceil,
		door = { da0, da1 }, zd = Plan.DOOR_H,
	})
	table.insert(pendingShops, { m = m, flush = flush, parent = b.parent })
end

-- A sunken-market unit's shopfront in its opening (the unit rect's front face; District builds the unit's side
-- walls, back wall, floor and ceiling): glazing between the side walls up to the ceiling with a door, a lit
-- interior read (not for the tea shop, whose interior Shops.build makes), and a blade sign hung from the ceiling on
-- a side wall's end. shop: the tea shop's record.
local function marketFront(m, b, rng, name, shop)
	local f = frame(b.rect, b.front)
	local W, Dd = f.W, f.D
	local GD = DP.GROUND
	local z0, ceil, wall = DP.SUNKEN.z, GD.unit_ceiling_z, GD.D.market.unit_wall
	local gd = B.reveal
	local da0, da1 = W / 2 - B.door_w / 2, W / 2 + B.door_w / 2
	if shop then
		da0, da1 = W / 2 - B.door_w, W / 2 + B.door_w
		name = B.shops[shop.kind]
	end
	-- the door runs up to the unit's ceiling: a transom over a door head would be too shallow to read
	glazing(f, m, wall, W - wall, gd, z0, z0 + B.stall, ceil, da0, da1, ceil, B.bay, P.BlackStone, shop ~= nil)
	if shop then
		callShops(m, shop, {
			a0 = wall, a1 = W - wall, d0 = gd + GT / 2 + MD / 2, d1 = Dd - GD.D.market.wall, z0 = z0, z1 = ceil,
			door = { da0, da1 }, zd = ceil,
		})
	else
		-- a street-food alley's fronts: small restaurants and food counters
		shadePocket(f, m, wall, W - wall, gd, ceil)
		interiorRead(f, m, wall, W - wall, gd + MD, gd + GT + B.interior, z0, ceil, rng, pick(rng, XF.market_kinds))
	end
	local q = S.blade
	blade(f, m, wall / 2, ceil - S.upper.h, ceil, q.w, q.t, q.arm, name, rng, b.sign == "lit" and "lit" or "painted")
	-- a shop with a fascia sign (its kind's `fascia`, DETAIL_SHOPS: the boutique's, decision 27): Shops.fascia's lit
	-- box across the front between the unit's walls (an inset in), on the unit ceiling's face from fascia.drop under
	-- the ceiling to fascia.top under the plaza's edge
	local fa = shop and DP.DETAIL_SHOPS.kinds[shop.kind].fascia
	if fa and okShops then
		Shops.fascia(m, shop, wall + S.inset, W - wall - S.inset, ceil - fa.drop, -fa.top, name)
	end
end

-- ---------------------------------------------------------------- the near towers' street lobbies
-- the house's small tree with foliage (the main hall's head planters' spec), seeded by i, solid up to a body's height
-- over zFloor; finish: its foliage (default the house's)
local function headTree(i, zFloor, finish)
	return {
		height = D.HEAD_TREE_H, trunk = D.HEAD_TREE_TRUNK, stems = D.HEAD_TREE_STEMS, levels = D.HEAD_TREE_LEVELS,
		lean = D.HEAD_TREE_LEAN, kink = D.HEAD_TREE_KINK, branch = D.HEAD_TREE_BRANCH,
		branchLen = D.HEAD_TREE_BRANCH_LEN, taper = D.HEAD_TREE_TAPER, seed = D.HEAD_TREE_SEED + i, finish = P.Bark,
		collideBelow = zFloor + Plan.AVATAR_H, foliage = { finish = finish or P.Foliage, size = D.HEAD_TREE_FOLIAGE },
	}
end


-- A glazed lobby pavilion against a tower's lobby face (frame f: d = 0 its street front, d = proj the tower face):
-- a stone floor, a roof slab running on as a canopy with a bronze fascia, the tower's name in brass on a dark-stone
-- plate on the canopy, a glazed front with a pair of glass doors slid open, glass sides, a dark-stone back wall on
-- the tower face, a lit ceiling, a concierge desk and two planters. With a cheek (DistrictPlan.LOBBY_CHEEKS: the
-- glass's depth behind the back in the sides' outer plane, and how much nearer it comes per stud inward), the side
-- walls run on back from the back corners to the slanting glass as stone cheeks, the back wall's finish, thickness
-- and height, each ending on the glass in a wedge.
local function pavilion(f, m, names, cheek)
	local q = B.lobby
	local W, Dd, h, t = f.W, f.D, q.h, q.t
	-- the floor stops at the back wall, which stands on the ground as the cheeks do (their corners meet at one height)
	fbox(f, m, "LobbyFloor", 0, 0, 0, W, Dd - t, FT, P.Stone, true)
	fbox(f, m, "LobbyRoof", 0, -q.canopy, h, W, Dd, h + t, CF.SlabEdge, true)
	fbox(f, m, "LobbyFascia", -MW, -q.canopy - MW, h, W + MW, -q.canopy, h + t, P.Fin, true)
	fbox(f, m, "LobbyFascia", -MW, -q.canopy, h, 0, Dd, h + t, P.Fin, true)
	fbox(f, m, "LobbyFascia", W, -q.canopy, h, W + MW, Dd, h + t, P.Fin, true)
	local p = fbox(f, m, "SignTower", W / 2 - q.bay, -q.canopy, h + t, W / 2 + q.bay, -q.canopy + S.t, h + t + S.upper.h,
		P.BlackStone, true)
	lettering(p, f.out, twoLines(names), P.Brass[2], D.SIGN_FONT, false)
	glazing(f, m, 0, W, 0, FT, FT + B.stall, h, W / 2 - q.door / 2, W / 2 + q.door / 2, FT + Plan.DOOR_H, q.bay,
		P.BlackStone, true)
	local m1 = GT / 2 + MD / 2
	-- the sides: a riser and glass at the front's heights, so the glass meets the front's at one head and sill
	local zs = FT + B.stall
	for _, a in { 0, W - GT } do
		fbox(f, m, "LobbyRiser", a, m1, FT, a + GT, Dd - t, zs, P.BlackStone, true)
		fbox(f, m, "LobbyGlass", a, m1, zs, a + GT, Dd - t, h, P.Glass, true)
	end
	fbox(f, m, "LobbyWall", 0, Dd - t, 0, W, Dd, h, P.BlackStone, true)
	if cheek then
		local out, slope = cheek[1], cheek[2]
		local inner = Dd + out - t * slope       -- where the glass meets the cheek's inner face
		for _, e in { { 0, t }, { W, W - t } } do
			fbox(f, m, "LobbyCheek", e[1], Dd, 0, e[2], inner, h, P.BlackStone, true)
			fprism(f, m, "LobbyCheek", { e[1], inner }, { e[2], inner }, { e[1], Dd + out }, 0, h, P.BlackStone, true)
		end
	end
	local glow = fbox(f, m, "LobbyGlow", GT, m1, h - DT, W - GT, Dd - t, h, P.Glow, false, { CastShadow = false })
	Kit.light(glow, "LobbyCeiling")
	Kit.dayNight(glow, ALL_DAY)
	-- the desk against the back wall beside the east planter, off the axis the walkers take to the lobby point, its
	-- brass line toward the doors; planters at the back corners
	local cd = B.props.counter_d
	local pl = B.hall.planter / 2
	local da = W - GT - pl - q.bay
	Fitout.block(m, "Desk", frect(f, da, Dd - t - cd * 2, da + q.bay, Dd - t), G + FT,
		G + FT + Plan.COUNTER_Z, P.BlackStone, { kick = { [f.front] = true }, brass = f.front })
	-- a planter pair inside the front corners with the house's small tree (Fitout.planter, as the lobbies')
	local X5, m1f = X.pavilion, GT / 2 + MD / 2
	local pv = X5.planter
	for i, a in { GT, W - GT - pv } do
		Fitout.planter(m, frect(f, a, m1f, a + pv, m1f + pv), G + FT,
			{ box = F.PlanterBox, lip = F.PlanterLip, soil = F.PlanterSoil }, headTree(i, G + FT))
	end
	-- a lounge bench of two seats against the back wall west of the axis, facing the doors
	local bl, bd = X5.bench[1], X5.bench[2]
	Fitout.bench(m, frect(f, GT + D.KICK_D, Dd - t - bd, GT + D.KICK_D + bl, Dd - t), G + FT, G + FT + Plan.SEAT_Z,
		Fitout.FACING[f.front], P.BlackStone)
	-- the directory on the back wall on the axis: brass letters on a dark-stone plate (unlit)
	local dw, dh, dz = X5.directory[1], X5.directory[2], X5.directory[3]
	local plate = fbox(f, m, "Directory", W / 2 - dw / 2, Dd - t - S.t, FT + dz, W / 2 + dw / 2, Dd - t, FT + dz + dh,
		P.BlackStone, true)
	-- the tower's name over its entries, a line each in equal shares
	local share = (1 - 2 * S.pad) / (#X5.entries + 2)
	local lines = { { names[1], share }, { names[2], share } }
	for _, e in X5.entries do
		table.insert(lines, { e, share })
	end
	lettering(plate, f.out, lines, P.Brass[2], D.SIGN_FONT, false)
	-- the door mat in a brass ring inside the doors (the house's entrance mat)
	local ma0, ma1 = W / 2 - q.door / 2, W / 2 + q.door / 2
	local mr = frect(f, ma0, m1f, ma1, m1f + D.ENTRANCE_MAT_D)
	for _, part in Kit.trimRect(m, "MatLine", mr, G, G + FT + D.INLAY_STEP, D.INLAY_LINE, F.ArchTrim) do
		add(part, true)
	end
	local l = D.INLAY_LINE
	box(m, "Mat", mr[1] + l, mr[2] + l, 0, mr[3] - l, mr[4] - l, FT + D.INLAY_STEP, F.Mat)
end

function Shophouse.lobbies(parentAt)
	local q = B.lobby
	local hw = q.w / 2
	for name, pt in DP.LOBBIES do
		local face = q.faces[name]
		if face then
			local x, y = pt[1], pt[2]
			local r
			if face == "S" then
				r = { x - hw, y - q.proj, x + hw, y }
			elseif face == "N" then
				r = { x - hw, y, x + hw, y + q.proj }
			elseif face == "W" then
				r = { x - q.proj, y - hw, x, y + hw }
			else
				r = { x, y - hw, x + q.proj, y + hw }
			end
			local m, flush = Kit.chunk("Lobby_" .. name)
			pavilion(frame(r, face), m, B.towers[name], DP.LOBBY_CHEEKS[name])
			flush(parentAt(x, y))
		end
	end
end

-- ---------------------------------------------------------------- Dalbit's G lobby hall and the podium
-- The own tower's podium (Persistent, as the tower above it): the tower's two storeys round the G hall in the
-- tower's own language (Context.segment's): the dark glass mass inside the glass line less the hall and the core,
-- bronze fins every FIN_STEP on every face (Context's fin positions, so they run on into the Base segment above)
-- except in front of the hall, the corner piers, and the slab edge at the hall's top where the Base segment starts.
-- Unlike the skyline it is in reach, so it collides.
local function podium(folder)
	local m, flush = Kit.chunk("OwnTowerPodium")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local L, gi = Plan.PLATE, Plan.GLASS_IN
	local hr = DP.PLAZAS.lobby_hall
	local zt = DP.PLAZAS.lobby_h
	local e = CP.DETAIL.floor.edge
	local pw = gi * 2
	local piers = {}
	for _, x in { 0, L - pw } do
		for _, y in { 0, L - pw } do
			table.insert(piers, { x, y, x + pw, y + pw })
		end
	end
	for _, r in Surfaces.minus({ gi, gi, L - gi, L - gi }, { hr, Plan.CORE, table.unpack(piers) }) do
		box(m, "Glass", r[1], r[2], 0, r[3], r[4], zt - e, CF.TowerGlass, true)
	end
	-- the fins stop on the glass line (the tower's run on into its glass, where the podium's glass meets them)
	local n = math.floor(L / Plan.FIN_STEP + 1 / 2)
	local fw, fd = D.FIN_T / 2, math.min(Plan.FIN_DEPTH, gi)
	for i = 1, n - 1 do
		-- a fin beside a corner pier stops on the pier's face (the part inside it is the pier's)
		local a = i * L / n
		local a0, a1 = math.max(a - fw, pw), math.min(a + fw, L - pw)
		if a < hr[1] or a > hr[3] then
			box(m, "Fin", a0, 0, 0, a1, fd, zt, P.Fin, true)
		end
		box(m, "Fin", a0, L - fd, 0, a1, L, zt, P.Fin, true)
		box(m, "Fin", 0, a0, 0, fd, a1, zt, P.Fin, true)
		box(m, "Fin", L - fd, a0, 0, L, a1, zt, P.Fin, true)
	end
	for _, q in piers do
		box(m, "Pier", q[1], q[2], 0, q[3], q[4], zt, P.Concrete, true)
	end
	local so = CP.OWN.slab_out
	box(m, "SlabEdge", -so, -so, zt - e, L + so, L + so, zt + e, CF.SlabEdge, true)
	flush(folder)
	return m
end

-- I2 and I3 on a side wall of the G hall: its face at x = xw, the room toward s (+1 east, -1 west), over y0..y1 (a bay
-- between pilasters): a dark-stone skirting, a dark backing and walnut slats PANELLING_PITCH apart with a brass line in
-- each gap up to zl (the hall's brass line caps them), and an oak crown under the ceiling zc. Wall cladding: locked.
local SLAT_D = D.PANELLING_D / 2                -- a slat's depth and the backing's (as Build/Architecture's)
local function panelling(m, xw, s, y0, y1, zf, zl, zc)
	local function across(o0, o1)
		return math.min(xw + s * o0, xw + s * o1), math.max(xw + s * o0, xw + s * o1)
	end
	local zs = zf + D.SKIRTING_H
	local a, b = across(0, D.SKIRTING_D)
	box(m, "Skirting", a, y0, zf, b, y1, zs, F.Skirting, true)
	a, b = across(0, SLAT_D)
	box(m, "PanelBacking", a, y0, zs, b, y1, zl, F.PanelBack, true)
	local n = math.max(1, math.floor((y1 - y0) / D.PANELLING_PITCH + 1 / 2))
	local pitch = (y1 - y0) / n
	local sa, sb = across(SLAT_D, D.PANELLING_D)
	local ra, rb = across(SLAT_D, SLAT_D + SLAT_D / 2)
	for k = 1, n do
		local y = y0 + (k - 1 / 2) * pitch
		box(m, "PanelSlat", sa, y - D.PANELLING_SLAT / 2, zs, sb, y + D.PANELLING_SLAT / 2, zl, F.PanelSlat, true)
		if k < n then
			local yr = y + pitch / 2
			box(m, "PanelReveal", ra, yr - D.PANELLING_REVEAL / 2, zs, rb, yr + D.PANELLING_REVEAL / 2, zl, F.ArchTrim,
				true)
		end
	end
	a, b = across(0, D.CROWN_D)
	box(m, "Crown", a, y0, zc - D.CROWN_H, b, y1, zc, F.Crown, true)
end

-- A coffer of the G hall over a0..a1, b0..b1 under the ceiling zc: an unlit cove (Fitout.cove, its strip glowing all
-- day) along its north face and, but for the front row (south: the glass), its south face, and X.hall.services
-- ceiling services (I6, HWA's kinds and finishes) on its middle line under the glow panel.
local HALL_SERVICE = { trim = F.HwaTrim, body = P.Hood, grille = P.Grate }
local serviceN = 0
local function coffer(m, a0, b0, a1, b1, zc, south)
	for _, e in { { b1, -1 }, south and { b0, 1 } or nil } do
		-- the ledge and lip are fixed to the ceiling (locked); the strip glows (not)
		local cm = Instance.new("Model")
		cm.Name = "Cove"
		local _, glow = Fitout.cove(cm, "x", a0, a1, e[1], e[2], G + zc, CF.SlabEdge, { light = false })
		Kit.dayNight(glow, ALL_DAY)
		for _, p in cm:GetChildren() do
			if p ~= glow then
				add(p, true)
			end
		end
		cm.Parent = m
	end
	for _, x in Props.spread(a0, a1, X.hall.services) do
		serviceN += 1
		local kinds = X.shop.services
		Fitout.ceilingService(m, kinds[(serviceN - 1) % #kinds + 1], x, (b0 + b1) / 2, G + zc - DT, HALL_SERVICE)
	end
end

-- The G hall's concourse (brief 17 answer 5) into the hall's chunk m and the block parent, on the floor G + FT: the
-- trees in planters (the street tree at the hall's scale; the lounges' two Korean maples), the water channels with stepping cubes
-- and seokdeung (the main hall's, on a low kerb), two lounge groups (the main floor's Main/Lounge recipe), the coffee
-- counter with stools and its menu, the newsstand, the concierge desk's props and the hanji moon on the core's south
-- face (Build/Hall's). Everything stays out of the aisle from the lift lobby to the doors (district_plan.py's check).
local function concourse(parent, m, desk, zc, zbm)
	local X5 = X.hall
	local zF = G + FT
	-- planters with trees
	local hp = DP.DETAIL_BUILDINGS.hall.planter / 2
	local ST = DP.GROUND.street
	local maple = {}
	for k, i in X5.maples do
		maple[i] = ST.hall_maples[k]
	end
	for i, c in X5.planters do
		local zSoil = Fitout.planter(m, { c[1] - hp, c[2] - hp, c[1] + hp, c[2] + hp }, zF,
			{ box = P.BlackStone, lip = P.Brass, soil = P.Bark })
		-- each tree its own chunk (furniture, unlocked), keeping the hall's under the chunk size
		local tm, flush = Kit.chunk("HallTree_" .. i)
		if maple[i] then
			StreetKit.maple(tm, maple[i], zSoil, D.PLANTER_GRASS_DROP)
		else
			StreetKit.tree(tm, c[1], c[2], zSoil, D.TREE_SEED + i, ST.D.tree.hall, ST.hall_crowns[i])
		end
		flush(parent)
	end
	-- water channels on a low kerb (the slab under the hall has no recess), cubes and seokdeung
	local zK = zF + X5.rill
	local zWater = zK + X5.coping.t - Plan.CHANNEL_DROP   -- the house's drop under the visible edge: the coping's top
	local hc = X5.cube / 2
	for k, ch in X5.channels do
		local cm, flush = Kit.chunk("WaterChannel_" .. k)
		local cubes = {}
		for _, c in X5.cubes do
			if c[1] > ch[1] and c[1] < ch[3] then
				table.insert(cubes, { c[1] - hc, c[2] - hc, c[1] + hc, c[2] + hc })
			end
		end
		-- the channel stands on the floor: structure, locked, its cubes included; a pale stone coping on its kerb, proud
		-- of the kerb's outer faces, its ring's inner faces on the kerb's
		local Cp = X5.coping
		local o = Cp.over
		Kit.trimRect(cm, "Coping", { ch[1] - o, ch[2] - o, ch[3] + o, ch[4] + o }, zK, zK + Cp.t, D.KERB + o, P.Paving)
		Kit.structural(Fitout.channel(cm, ch, zK, zWater, G, cubes))
		flush(parent)
	end
	for k, c in X5.lanterns do
		local sm, flush = Kit.chunk("Seokdeung_" .. k)
		local _, fire = Hall.seokdeung(sm, c, zK, X5.lantern, zWater - D.WATER_T)
		Kit.dayNight(fire, ALL_DAY)
		flush(parent)
	end
	-- two lounge groups as the main floor's (Build Zones.Main.Lounge): facing sofas across an oak table with a lamp,
	-- on a rug
	local tx = Plan.LOUNGE_TABLE_X
	local tc = (tx[1] + tx[2]) / 2
	local sx = Plan.LOUNGE_SOFA_X
	local backs = { "W", "E" }
	for k, g in X5.lounges do
		local lm, flush = Kit.chunk("LoungeGroup_" .. k)
		local gx, gy = g[1], g[2]
		local h, th = Plan.LOUNGE_SOFA_HALF, Plan.LOUNGE_TABLE_HALF
		for i, q in sx do
			local sofa = Instance.new("Model")
			sofa.Name = "Sofa_" .. backs[i]
			Fitout.sofa(sofa, { gx + q[1] - tc, gy - h, gx + q[2] - tc, gy + h }, backs[i], zF, zF + Plan.SEAT_Z,
				zF + Plan.LOUNGE_SOFA_H, F.MainSeat)
			sofa.Parent = lm
		end
		local zTable = zF + Plan.LOUNGE_TABLE_H
		Fitout.loungeTable(lm, { gx + tx[1] - tc, gy - th, gx + tx[2] - tc, gy + th }, zF, zTable)
		Fitout.lamp(lm, gx, gy + th - D.LAMP_INSET, zTable)
		local rug = Instance.new("Model")
		rug.Name = "Rug"
		Fitout.rug(rug, (sx[#sx][2] - sx[1][1]) / 2, zF, { field = F.MainSeat, band = F.Upholstery, line = F.RugLine })
		Fitout.place(rug, gx, gy, 0)
		rug.Parent = lm
		flush(parent)
	end
	-- the coffee counter in the north-west alcove: the back counter with the machine, cups and a crock, the menu over
	-- it, the front counter with a brass foot rail and stools
	local co = X5.coffee
	local km, kflush = Kit.chunk("CoffeeCounter")
	local zt = zF + Plan.COUNTER_Z
	Fitout.counter(km, "CoffeeBack", co.back, zF, zt, P.Walnut, { kick = { S = true } })
	local q = XF.cafe.machine
	local b = co.back
	Kit.box(km, "CoffeeMachine", b[1] + q[1], b[4] - q[2], zt, b[1] + 2 * q[1], b[4], zt + q[3], P.Stainless)
	local ym = (b[2] + b[4]) / 2
	for _, x in Props.spread(b[1] + 2 * q[1], b[3], XF.cafe.cups) do
		Props.waterCup(km, x, ym, zt)
	end
	Props.crock(km, b[1] + q[1] / 2, ym, zt)
	local mw, mh = co.menu[1], co.menu[2]
	local mx = (b[1] + b[3]) / 2
	local zm = zt + Plan.COUNTER_Z
	local menu = Kit.box(km, "Menu", mx - mw / 2, b[4] - S.t, zm, mx + mw / 2, b[4], zm + mh, P.Oak)
	lettering(menu, OUT.S, { { "커피  차  빵", S.kr }, { "COFFEE  TEA  PASTRY", S.en } }, P.Walnut[2],
		Enum.Font[S.font_painted], false)
	Fitout.counter(km, "CoffeeFront", co.front, zF, zt, P.Walnut, { kick = { S = true } })
	Fitout.footRail(km, co.front, "S", zF + Plan.FOOTREST_Z, P.Brass)
	local fr = co.front
	for i, x in Props.spread(fr[1], fr[3], co.stools) do
		Furniture.stool(km, "Stool_" .. i, x, fr[2] - Plan.BAR_STOOL_SET, Fitout.FACING.N, zF, zF + Plan.BAR_SEAT_Z,
			"counter", { seat = F.MainSeat, piping = F.DiningPiping, frame = F.DiningFrame, trim = F.DiningTrim },
			{ back = true, swivel = true })
	end
	kflush(parent)
	-- the newsstand in the north-east alcove: the kiosk counter, a stepped magazine rack on the wall, a stand of
	-- papers in stacks
	local nw = X5.news
	local nm, nflush = Kit.chunk("Newsstand")
	Fitout.block(nm, "Kiosk", nw.kiosk, zF, zt, P.Walnut, { kick = { S = true, W = true, E = true }, brass = "S" })
	local tones = F.Books
	local r = nw.rack
	local dd = (r[4] - r[2]) / nw.tiers
	local k = 0
	for tier = 0, nw.tiers - 1 do
		local y0 = r[2] + tier * dd
		local zs = zF + (tier + 1) * nw.rise
		Kit.box(nm, "RackStep", r[1], y0, zF, r[3], y0 + dd, zs, P.Walnut)
		local n = math.max(1, math.floor((r[3] - r[1]) / D.BOOK_D / 2))
		for _, x in Props.spread(r[1], r[3], n) do
			k += 1
			Kit.box(nm, "Magazine", x - D.BOOK_D / 2 + MW / 2, y0 + MW, zs, x + D.BOOK_D / 2 - MW / 2, y0 + 2 * MW,
				zs + nw.rise, tones[(k - 1) % #tones + 1], { decor = true })
		end
	end
	local st = nw.stand
	Fitout.block(nm, "PaperStand", st, zF, zF + Plan.TABLE_TOP_Z, P.Walnut, { kick = { S = true, N = true } })
	local n = math.max(1, math.floor((st[3] - st[1]) / D.BOOK_D))
	for _, x in Props.spread(st[1], st[3], n) do
		Props.stack(nw.tiers, zF + Plan.TABLE_TOP_Z, function(z)
			return Props.block(nm, "Papers", x, (st[2] + st[4]) / 2, z, D.BOOK_D - MW, st[4] - st[2] - 2 * MW, MW, 0,
				F.Upholstery)
		end)
	end
	nflush(parent)
	-- the concierge desk's props: a stainless tray with a celadon vase, a tablet and a brass bell
	local dm, dflush = Kit.chunk("DeskProps")
	local zd = zF + Plan.COUNTER_Z
	local dy = (desk[2] + desk[4]) / 2
	local spots = Props.spread(desk[1], desk[3], X5.props)
	Props.tray(dm, spots[1], dy, zd, D.BOOK_D, D.BOOK_D, 0)
	Props.disc(dm, "Vase", spots[2], dy, zd, D.CUP_R, D.BOTTLE_H, F.Vase)
	Props.block(dm, "Tablet", spots[3], dy, zd, D.BOOK_D, D.BOOK_D / 2, MW / 2, 0, P.Hood)
	Props.disc(dm, "Bell", spots[4], dy, Props.disc(dm, "BellBase", spots[4], dy, zd, D.CUP_R, MW / 2, P.Brass),
		D.CUP_R / 2, MW, P.Brass)
	dflush(parent)
	-- the backlit hanji field and the moon on the core's south face (Build/Hall), under the coffer beams
	local zTop = G + zbm - X5.moon_gap
	Hall.moonField(parent, zF, zTop, zTop - X5.moon_gap - D.MOON_D)
end

-- Dalbit's G lobby hall (Q7) in the podium: a double-height stone hall from the glass front on the tower's glass
-- line to the core, with the G lift lobby (Build.Core, as the 150 and 151 lobbies, so the lift doors match), a
-- dark-stone floor border and axis runner with brass lines, stone side walls with dark-stone pilasters and a brass
-- line at the lift lobby's ceiling height, a coffered ceiling with glow panels (six lit), a glazed front with one
-- clear door opening (glass leaves slid open) and transoms at the door head and the canopy, the concierge desk with the
-- wordmark (as the main floor's host desk), the core's wordmark, two stone benches, two trees in planters, and the
-- entrance canopy over the plaza.
function Shophouse.hall(parentAt, folder)
	local H = B.hall
	local hr = DP.PLAZAS.lobby_hall
	local x0, y0, x1, y1 = hr[1], hr[2], hr[3], hr[4]
	local zt = DP.PLAZAS.lobby_h
	local zc = zt - CP.DETAIL.floor.edge         -- the ceiling: the podium slab's underside
	local doors = DP.PLAZAS.lobby_doors
	local ax = (doors[1] + doors[2]) / 2
	local parent = parentAt((Plan.CORE[1] + Plan.CORE[3]) / 2, (Plan.CORE[2] + Plan.CORE[4]) / 2)
	podium(folder)
	-- the G lift lobby: the core's walls up to the hall's ceiling, its lift lobby, the closed service and fire doors
	-- on the north face (as the lower floor's)
	local zF = G + FT
	local sv, fi = Plan.SVC_DOOR_LOWER, Plan.FIRE_DOOR_LOWER
	-- whole board bands from the floor (as the 150 and 151 cores', so the door heads fall on band lines), the last
	-- cut at the podium slab
	local zBands = zF + D.BAND * math.floor((G + zc - zF) / D.BAND + 1 / 2)
	local coreG = Core.floor(parent, "CoreG", zF, G, G + zc, Walls.bands(zF, zBands, G, G + zc), {
		south = { Plan.CORE_DOOR },
		service = { face = "north", sv[1], sv[2] },
		fire = { face = "north", fi[1], fi[2] },
	}, B.seed, Kit.Lifts.STREET)
	-- the lift lobby's fittings as 150's (Circulation.lobby: the architraves, benches, the console with its flowers,
	-- the planters, the directory and the floor plate), without its call panels and indicators (the lifts' landing
	-- has them at G)
	local fittings = Instance.new("Model")
	fittings.Name = "LobbyFittings"
	Circulation.lobby(fittings, "lower", { zF = zF, plate = X.lift.plate })
	fittings.Parent = coreG
	local m, flush = Kit.chunk("Hall")
	local f = frame(hr, "S")
	local w = H.wall
	-- floor
	for _, p in Kit.trimRect(m, "FloorBorder", hr, G, G + FT, H.border, P.BlackStone) do
		add(p, true)
	end
	local ix0, iy0, ix1, iy1 = x0 + H.border, y0 + H.border, x1 - H.border, y1 - H.border
	local rx0, rx1 = ax - H.runner / 2, ax + H.runner / 2
	local X5 = X.hall
	-- the door mat in a brass ring across the doors' opening inside the border (the house's entrance mat)
	local mat = { doors[1], iy0, doors[2], iy0 + X5.mat }
	for _, p in Kit.trimRect(m, "MatLine", mat, G, G + FT + D.INLAY_STEP, D.INLAY_LINE, F.ArchTrim) do
		add(p, true)
	end
	local l = D.INLAY_LINE
	box(m, "Mat", mat[1] + l, mat[2] + l, 0, mat[3] - l, mat[4] - l, FT + D.INLAY_STEP, F.Mat)
	-- stone slabs with joints (X5.tile), the channels and the mat cut out; the runner from the mat to the core: a field
	-- of mid-dark slate paving inlaid in a dark-stone border as wide as the hall's, between brass edges
	local holes = { { rx0, iy0, rx1, iy1 }, mat }
	for _, ch in X5.channels do
		table.insert(holes, ch)
	end
	Surfaces.tileField(m, "HallFloor", { ix0, iy0, ix1, iy1 }, G + FT, P.Stone, B.seed, "rows", holes, false, X5.tile)
	Surfaces.tileField(m, "Runner", { rx0 + MW + H.border, mat[4], rx1 - MW - H.border, iy1 }, G + FT, RUNNER, B.seed,
		"rows", {}, false)
	box(m, "RunnerBorder", rx0 + MW, mat[4], 0, rx0 + MW + H.border, iy1, FT, P.BlackStone, true)
	box(m, "RunnerBorder", rx1 - MW - H.border, mat[4], 0, rx1 - MW, iy1, FT, P.BlackStone, true)
	box(m, "RunnerBrass", rx0, mat[4], 0, rx0 + MW, iy1, FT, P.Brass, true)
	box(m, "RunnerBrass", rx1 - MW, mat[4], 0, rx1, iy1, FT, P.Brass, true)
	-- walls: the side walls behind the glass front's mullions, the north wall either side of the core
	local yf = y0 + GT / 2 + MD / 2
	box(m, "Wall", x0, yf, FT, x0 + w, y1, zc, P.Stone, true)
	box(m, "Wall", x1 - w, yf, FT, x1, y1, zc, P.Stone, true)
	box(m, "Wall", x0 + w, y1 - w, FT, Plan.CORE[1], y1, zc, P.Stone, true)
	box(m, "Wall", Plan.CORE[3], y1 - w, FT, x1 - w, y1, zc, P.Stone, true)
	-- pilasters every `pitch` from the north wall, and the brass line between them
	local zl = FT + Plan.LOBBY_H
	for _, side in { { x0 + w, 1 }, { x1 - w, -1 } } do
		local xw, s = side[1], side[2]
		local xa, xb = math.min(xw, xw + s * w), math.max(xw, xw + s * w)
		local xla, xlb = math.min(xw, xw + s * MW), math.max(xw, xw + s * MW)
		local prev = y1 - w
		local yp = y1 - w - H.pitch
		local bays = {}
		while yp - H.pilaster / 2 > yf + H.pitch / 2 do
			box(m, "Pilaster", xa, yp - H.pilaster / 2, FT, xb, yp + H.pilaster / 2, zc, P.BlackStone, true)
			box(m, "WallBrass", xla, yp + H.pilaster / 2, zl, xlb, prev, zl + MW, P.Brass, true)
			table.insert(bays, { yp + H.pilaster / 2, prev })
			prev = yp - H.pilaster / 2
			yp -= H.pitch
		end
		box(m, "WallBrass", xla, yf, zl, xlb, prev, zl + MW, P.Brass, true)
		table.insert(bays, { yf, prev })
		-- I2 and I3 in each bay: walnut slats on a dark backing with a brass line in each gap, from the skirting up
		-- to the brass line, and an oak crown under the ceiling
		for _, bay in bays do
			panelling(m, xw, s, bay[1], bay[2], FT, zl, zc)
		end
	end
	-- coffered ceiling: beams across and along, a glow panel in each coffer, lights in the lit ones
	local nx, ny = H.coffers[1], H.coffers[2]
	local cx0, cx1, cy0, cy1 = x0 + w, x1 - w, yf, y1 - w
	local zbm = zc - H.beam_d
	local hb = H.beam / 2
	local function cx(i)
		return cx0 + (cx1 - cx0) * i / nx
	end
	local function cy(j)
		return cy0 + (cy1 - cy0) * j / ny
	end
	for i = 1, nx - 1 do
		box(m, "Beam", cx(i) - hb, cy0, zbm, cx(i) + hb, cy1, zc, CF.SlabEdge, true)
	end
	local lit = {}
	for _, li in { { H.lit[1], nx, "x" }, { H.lit[2], ny, "y" } } do
		lit[li[3]] = {}
		for k = 0, li[1] - 1 do
			lit[li[3]][math.round(1 + (li[2] - 1) * k / (li[1] - 1))] = true
		end
	end
	for j = 1, ny do
		for i = 1, nx do
			local a0 = i == 1 and cx0 or cx(i - 1) + hb
			local a1 = i == nx and cx1 or cx(i) - hb
			if j < ny then
				box(m, "Beam", a0, cy(j) - hb, zbm, a1, cy(j) + hb, zc, CF.SlabEdge, true)
			end
			local b0 = j == 1 and cy0 or cy(j - 1) + hb
			local b1 = j == ny and cy1 or cy(j) - hb
			coffer(m, a0, b0, a1, b1, zc, j > 1)
			local glow = box(m, "CeilingGlow", a0 + H.beam, b0 + H.beam, zc - DT, a1 - H.beam, b1 - H.beam, zc, P.Glow,
				false, { CastShadow = false })
			if lit.x[i] and lit.y[j] then
				Kit.light(glow, "Soffit")
			end
			Kit.dayNight(glow, ALL_DAY)
		end
	end
	-- the glass front on the glass line: mullions at bay edges either side of the door opening, its jambs at the
	-- opening's edges and no post inside it; transoms at the door head and at the canopy; panes between; the opening's
	-- leaves stacked open behind the glass at both its ends
	local zd, zk = FT + Plan.DOOR_H, DP.PLAZAS.canopy_z
	local m0, m1 = GT / 2 - MD / 2, GT / 2 + MD / 2
	local W = x1 - x0
	local da0, da1 = doors[1] - x0, doors[2] - x0
	local centres = {}
	local function run(s0, s1)
		local k = math.max(1, math.floor((s1 - s0) / H.front_bay + 1 / 2))
		for i = 0, k do
			table.insert(centres, s0 + (s1 - s0) * i / k)
		end
	end
	run(MW / 2, da0 - MW / 2)
	run(da1 + MW / 2, W - MW / 2)
	for _, c in centres do
		fbox(f, m, "Mullion", c - MW / 2, m0, FT, c + MW / 2, m1, zc, P.Fin, true)
	end
	local rows = { { FT, zd - MW / 2 }, { zd + MW / 2, zk - MW / 2 }, { zk + MW / 2, zc } }
	for k = 1, #centres - 1 do
		local c0, c1 = centres[k], centres[k + 1]
		local door = c0 >= da0 - MW and c1 <= da1 + MW
		for r, row in rows do
			if not (door and r == 1) then
				fbox(f, m, "HallGlass", c0, 0, row[1], c1, GT, row[2], P.Glass, true)
			end
		end
		for _, z in { zd, zk } do
			fbox(f, m, "Transom", c0 + MW / 2, m0, z - MW / 2, c1 - MW / 2, m1, z + MW / 2, P.Fin, true)
		end
		if door then
			-- H.leaves leaves stacked open behind the glass beyond each jamb; together they close the opening
			local lw = (c1 - c0) / (2 * H.leaves)
			for _, e in { { c0, -1 }, { c1, 1 } } do
				local edge, out = e[1], e[2]
				for t = 0, H.leaves - 1 do
					local dl = m1 + t * D.LEAF_T
					fbox(f, m, "DoorLeaf", edge + out * MW / 2, dl, FT, edge + out * (MW / 2 + lw), dl + D.LEAF_T,
						zd - MW / 2, P.Glass)
				end
			end
		end
	end
	-- the concierge desk east of the axis, its front toward the doors, and the wordmarks
	local cz = Plan.CORE[2]
	local desk = { ax + H.desk_off, cz - H.desk_set - H.desk[2], ax + H.desk_off + H.desk[1], cz - H.desk_set }
	Fitout.block(m, "Desk", desk, G + FT, G + FT + Plan.COUNTER_Z, P.BlackStone,
		{ kick = { S = true, W = true, E = true, N = true }, brass = "S" })
	Fitout.wordmark(m, "Wordmark", (desk[1] + desk[3]) / 2, desk[2], G + FT + D.WORDMARK_DESK_Z, -1)
	local wm = Plan.WORDMARK
	Fitout.wordmark(m, "Wordmark", (wm[1] + wm[3]) / 2, cz, G + FT + D.WORDMARK_CORE_Z, -1)
	-- stone benches facing each other across the hall, before the pilasters
	local ym, bl, bd = (y0 + y1) / 2, H.bench[1] / 2, H.bench[2]
	Fitout.bench(m, { x0 + w * 2, ym - bl, x0 + w * 2 + bd, ym + bl }, G + FT, G + FT + Plan.SEAT_Z, -90, P.BlackStone)
	Fitout.bench(m, { x1 - w * 2 - bd, ym - bl, x1 - w * 2, ym + bl }, G + FT, G + FT + Plan.SEAT_Z, 90, P.BlackStone)
	-- the concourse: the trees in planters, the water channels, the lounges, the coffee counter, the newsstand, the
	-- desk's props, the hanji moon on the core
	concourse(parent, m, desk, zc, zbm)
	-- the entrance canopy over the plaza: a slab with a brass edge on its three free sides, two glow strips with
	-- lights under it, and two bronze rods hanging it from the podium's face at the hall's top
	local c = DP.PLAZAS.canopy
	local zk1 = DP.PLAZAS.canopy_z
	local zk0 = zk1 - H.canopy_t
	box(m, "Canopy", c[1], c[2], zk0, c[3], c[4], zk1, CF.SlabEdge, true)
	box(m, "CanopyBrass", c[1] - MW, c[2] - MW, zk0, c[3] + MW, c[2], zk1, P.Brass, true)
	box(m, "CanopyBrass", c[1] - MW, c[2], zk0, c[1], c[4], zk1, P.Brass, true)
	box(m, "CanopyBrass", c[3], c[2], zk0, c[3] + MW, c[4], zk1, P.Brass, true)
	for k = 1, H.strips do
		local yc = c[2] + (c[4] - c[2]) * k / (H.strips + 1)
		local strip = box(m, "CanopyGlow", c[1] + H.border, yc - D.GLOW_W / 2, zk0 - DT, c[3] - H.border,
			yc + D.GLOW_W / 2, zk0, P.Glow, false, { CastShadow = false })
		Kit.light(strip, "Soffit")
		Kit.dayNight(strip, ALL_DAY)
	end
	for _, xr in { c[1] + H.border, c[3] - H.border } do
		add(Kit.tube(m, "CanopyRod", xr, c[2] + H.border, G + zk1, xr, -CP.OWN.slab_out, G + zc, H.rod, P.Fin), true)
	end
	flush(parent)
end

-- ---------------------------------------------------------------- entry
-- Builds every family into chunk Models flushed into parentAt(x, y)'s Model (the podium into folder); returns the
-- part counts per family.
function Shophouse.build(parentAt, folder)
	made = 0
	shopParts = 0
	pendingShops = {}
	local counts = {}
	local shops = {}
	for _, s in DP.SHOPS do
		shops[s.building] = s
	end
	-- chunks per family and block: a new chunk when the block changes or the chunk is full
	local open, serial = {}, {}
	local function chunkFor(family, parent)
		local c = open[family]
		if c and (c.parent ~= parent or made - c.start >= B.chunk) then
			c.flush(c.parent)
			c = nil
		end
		if not c then
			serial[family] = (serial[family] or 0) + 1
			local m, flush = Kit.chunk(family .. "_" .. serial[family])
			c = { m = m, flush = flush, parent = parent, start = made }
			open[family] = c
		end
		return c.m
	end
	local function count(family, n)
		counts[family] = (counts[family] or 0) + n
	end
	-- buildings, grouped by their block so each chunk fills from one block; each is known by its id (BUILDING_FIELDS'
	-- last: its seed, and the key SHOPS, the cafes and the vista faces name it by)
	local order = {}
	allRects = {}
	for _, row in DP.BUILDINGS do
		local r = { row[1], row[2], row[3], row[4] }
		local id = row[10]
		allRects[id] = r
		local b = { i = id, rect = r, front = row[5], storeys = row[6], sign = row[7], level = row[8], tag = row[9] }
		b.parent = parentAt((r[1] + r[3]) / 2, (r[2] + r[4]) / 2)
		table.insert(order, b)
	end
	table.sort(order, function(a, b)
		if a.parent ~= b.parent then
			return a.parent.Name < b.parent.Name
		end
		return a.i < b.i
	end)
	for _, b in order do
		local rng = Random.new(B.seed + b.i)
		local name = pick(rng, B.names)
		if CAFES[b.i] or (b.tag == "market" and not shops[b.i]) then
			name = XF.cafe_names[(b.i - 1) % #XF.cafe_names + 1]
		end
		local before = made
		local family
		if b.tag == "back" or (b.tag ~= "edge" and b.tag ~= "market" and not shops[b.i] and frontCovered(b)) then
			if not DP.TRIM_BACK then
				family = "Back"
				backBuilding(chunkFor(family, b.parent), b, rng, b.i)
			end
		elseif b.tag == "edge" then
			if not DP.TRIM_BACK then
				family = "Edge"
				edgeBuilding(chunkFor(family, b.parent), b, rng, name)
			end
		elseif b.tag == "market" then
			if shops[b.i] then
				local m, flush = Kit.chunk("Shop_" .. string.gsub(shops[b.i].kind, " ", ""))
				marketFront(m, b, rng, name, shops[b.i])
				made = before
				table.insert(pendingShops, { m = m, flush = flush, parent = b.parent })
			else
				family = "Market"
				marketFront(chunkFor(family, b.parent), b, rng, name)
			end
		else
			family = "Shophouses"
			shophouse(chunkFor(family, b.parent), b, rng, name, shops[b.i])
		end
		if family then
			count(family, made - before)
		end
	end
	for _, c in open do
		c.flush(c.parent)
	end
	for _, s in pendingShops do
		count("Shops", partsIn(s.m))
		s.flush(s.parent)
	end
	-- the lobbies and the hall hold Fitout and Core pieces: count their models
	local n0 = partsIn(folder)
	Shophouse.lobbies(parentAt)
	Shophouse.hall(parentAt, folder)
	local lobbies, hall = 0, 0
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") and (string.find(d.Name, "^Lobby_") ~= nil) then
			lobbies += partsIn(d)
		elseif d:IsA("Model") and (d.Name == "Hall" or d.Name == "CoreG" or d.Name == "OwnTowerPodium") then
			hall += partsIn(d)
		end
	end
	count("Lobbies", lobbies)
	count("Hall", hall)
	return counts, n0
end

return Shophouse
