-- Kitchen and portal (phase 5c3): the full kitchen (H2-H6), the terrace (heaters, string lights,
-- umbrellas, blankets, pines and herbs), the lawn game table, telescopes, lean rails and cabana dressing;
-- and the hall channels' ripple sheets (K2).
-- Every size comes from Kit.Detail, every finish from Kit.Finish, positions from Plan.
-- Service.Runs holds the geometry of every linear run that turns a corner (or runs between glass lines) as plain
-- points and sections, with no Roblox types, so studio/gates/tests/service_joints_test.luau proves it offline
-- through Kit.Joint.plan and Kit.Joint.audit; the constructors below build those same runs with Kit.run.
-- Mirror of studio/build/Build/Service.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Service = {}

local PROP = { decor = true, CastShadow = false }
-- the constructors' finish sets: the lawn's low tables (Fitout.soban), the floor cushions (Fitout.floorCushion), the
-- loungers' cushions (Furniture.cushion) and the cabana fans (Fitout.ceilingFan)
local LAWN_TABLE = { field = F.LawnTop, border = F.LawnTop, inlay = F.LawnTrim, frame = F.LawnTop }
local LAWN_CUSHION = { seat = F.LawnSeat, piping = F.LawnPiping, tassel = F.LawnTrim }
local LOUNGER_CUSHION = { seat = F.Upholstery, piping = F.LawnPiping }
local CABANA_FAN = { frame = F.CabanaFanFrame, blade = F.CabanaFanBlade }

-- a sibling module, required when first used, so the run geometry loads offline with Kit alone
local function sibling(name)
	return require(script.Parent[name])
end

-- BuildNames (the Pivot attribute), required when first used, so the offline gates load this module with Kit alone
local function buildNames()
	return require(script.Parent.Parent.BuildNames)
end

-- Plan point at (u, v) in the frame of a piece centred on (cx, cy) facing plan yaw `yaw`: v along its facing,
-- u to the right of someone facing that way.
local function local2(cx, cy, yaw, u, v)
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return cx + u * c - v * s, cy + u * s + v * c
end

-- n equal cells over a0..a1: their centres
local function spread(a0, a1, n)
	local out, w = {}, (a1 - a0) / n
	for i = 1, n do
		table.insert(out, a0 + (i - 1 / 2) * w)
	end
	return out
end

-- a part's sway: the client motion script leans it about the plan point (x, y, z), as every part sharing that point
local function sway(p, x, y, z)
	p:AddTag(Kit.Motion.SwayTag)
	p:SetAttribute(buildNames().Motion.Pivot, CFrame.new(Kit.world(x, y, z)))
	return p
end

-- a fire light and its glowing part flicker together (the client motion script)
local function flicker(part, light)
	part:AddTag(Kit.Motion.FlickerTag)
	light:AddTag(Kit.Motion.FlickerTag)
end

-- ---------------------------------------------------------------- run geometry (pure)
local Runs = {}
Service.Runs = Runs

-- A closed run of members `w` wide round plan rect r, their outer faces on r, from z0 to z1.
local function rectRun(r, w, z0, z1)
	local h = w / 2
	return {
		points = { { r[1] + h, r[2] + h }, { r[3] - h, r[2] + h }, { r[3] - h, r[4] - h }, { r[1] + h, r[4] - h } },
		section = { across = w, z0 = z0, z1 = z1 },
		opts = { closed = true },
	}
end
Runs.rect = rectRun

-- A U in the upright plane at plan y = c along plan x: legs with their outer faces at x0 and x1 from zEnd to the
-- bar, whose top is zBar; members w square.
local function uAlongX(x0, x1, c, zEnd, zBar, w)
	local h = w / 2
	local zb = zBar - h
	return {
		points = { { x0 + h, c, zEnd }, { x0 + h, c, zb }, { x1 - h, c, zb }, { x1 - h, c, zEnd } },
		section = { across = w, depth = w, normal = { 0, 1, 0 } },
		opts = {},
	}
end

-- The pass gantry (H2): two posts on the pass top GANTRY_IN in from its ends and a bar between them GANTRY_H over
-- it, centred over the pass. Returns the run and the bar's underside.
function Runs.passGantry(pass, zTop)
	local zBar = zTop + D.GANTRY_H
	return uAlongX(pass[1] + D.GANTRY_IN, pass[3] - D.GANTRY_IN, (pass[2] + pass[4]) / 2, zTop, zBar, D.GANTRY_W),
		zBar - D.GANTRY_W
end

-- The meat rail (H5) behind the butcher case over the aisle: MEAT_RAIL_OFF off the case's kitchen face, MEAT_RAIL_IN
-- in from its ends, hung from the raft's underside zRaft on its own two rods; its underside at zUnder.
function Runs.meatRail(butcher, zUnder, zRaft)
	return uAlongX(
		butcher[1] + D.MEAT_RAIL_IN,
		butcher[3] - D.MEAT_RAIL_IN,
		butcher[4] + D.MEAT_RAIL_OFF,
		zRaft,
		zUnder + D.MEAT_RAIL_W,
		D.MEAT_RAIL_W
	)
end

-- The pot rack's frame (H3) over the island, POT_RACK_IN in from its edges, its underside at zUnder.
function Runs.potRack(isl, zUnder)
	local i = D.POT_RACK_IN
	return rectRun({ isl[1] + i, isl[2] + i, isl[3] - i, isl[4] - i }, D.POT_RACK_W, zUnder, zUnder + D.POT_RACK_W)
end

-- The walk-in door's frame: jambs and a head on the wall face at plan x = xFace (standing WALKIN_FRAME_D off it toward
-- -x), its outer edges y0..y1, up to zHead from the floor zFloor.
function Runs.walkInFrame(xFace, y0, y1, zFloor, zHead)
	local h = D.WALKIN_FRAME_W / 2
	local x = xFace - D.WALKIN_FRAME_D / 2
	return {
		points = { { x, y0 + h, zFloor }, { x, y0 + h, zHead - h }, { x, y1 - h, zHead - h }, { x, y1 - h, zFloor } },
		section = { across = D.WALKIN_FRAME_W, depth = D.WALKIN_FRAME_D, normal = { 1, 0, 0 } },
		opts = {},
	}
end

-- The lean rail's oak ledge on a portal-end balustrade (Plan.LEAN_RAILS rect r): from the inner face of the glass
-- line at its west end to the one at its east end, and from the balustrade glass's inner face to r's inner edge,
-- its top BALUSTRADE_H over the floor.
function Runs.leanLedge(r, zFloor)
	local south = (r[2] + r[4]) / 2 < Plan.PLATE / 2
	local g = D.GLASS_T / 2
	local y0, y1 = r[2], r[4]
	if south then
		y0 += g
	else
		y1 -= g
	end
	local zTop = zFloor + Plan.BALUSTRADE_H
	local y = (y0 + y1) / 2
	return {
		points = { { r[1] + g, y }, { r[3] - g, y } },
		section = { across = y1 - y0, z0 = zTop - D.LEAN_LEDGE_T, z1 = zTop },
		opts = {},
	}
end

-- The string lights' span: from the west glass line's inner face to the east one's.
local function stringSpan()
	local g = D.GLASS_T / 2
	return Plan.INT_X + g, Plan.PORTAL_X1 - g
end

-- The wire's height at plan x: a parabola sagging STRING_SAG to its lowest point zLow at mid-span.
function Runs.stringZ(x, zLow)
	local x0, x1 = stringSpan()
	local t = (x - (x0 + x1) / 2) / ((x1 - x0) / 2)
	return zLow + D.STRING_SAG * t * t
end

-- A string of lights (J4) across the portal at plan y: the wire over the span in STRING_SEGS straight pieces.
function Runs.stringWire(y, zLow)
	local x0, x1 = stringSpan()
	local pts = {}
	for i = 0, D.STRING_SEGS do
		local x = x0 + i * (x1 - x0) / D.STRING_SEGS
		table.insert(pts, { x, y, Runs.stringZ(x, zLow) })
	end
	return { points = pts, section = { across = D.STRING_WIRE, depth = D.STRING_WIRE, normal = { 0, 1, 0 } }, opts = {} }
end

-- The lowest point of every light string: STRING_CLEAR over a door's height and over a cabana's top.
function Runs.stringLow()
	return Plan.Z_MAIN + math.max(Plan.DOOR_H, Plan.CABANA) + D.STRING_CLEAR
end

-- An umbrella's valance: a closed band round its canopy square UMBRELLA_S centred on (cx, cy), hanging from zTop.
function Runs.umbrellaValance(cx, cy, zTop)
	local h = D.UMBRELLA_S / 2
	return rectRun({ cx - h, cy - h, cx + h, cy + h }, D.VALANCE_T, zTop - D.VALANCE_H, zTop)
end

-- A lounger's frame: oak rails LOUNGER_RAIL wide round its rect r from zb to zc.
function Runs.loungerFrame(r, zb, zc)
	return rectRun(r, D.LOUNGER_RAIL, zb, zc)
end

-- The baduk board's border line, BADUK_BORDER_IN in from the edges of the board (BADUK_S square centred on (cx, cy)),
-- inlaid on its top zTop.
function Runs.badukBorder(cx, cy, zTop)
	local h = D.BADUK_S / 2 - D.BADUK_BORDER_IN
	return rectRun({ cx - h, cy - h, cx + h, cy + h }, D.BADUK_LINE, zTop, zTop + D.INLAY_STEP)
end

-- The herb box's oak edge board inside the trough walls of planter bay r, standing on the grass zGrass.
function Runs.herbEdge(r, zGrass)
	local t = D.PLANTER_WALL
	return rectRun({ r[1] + t, r[2] + t, r[3] - t, r[4] - t }, D.HERB_EDGE_T, zGrass, zGrass + D.HERB_EDGE_H)
end

-- The drinks cart's canopy frame (phase 6b2): its rect (Plan.CART_RECT, CART_FRAME_IN in from each edge), the eaves'
-- height (CART_HEADROOM over a standing head), the ridge's (CART_RISE over the eaves) and the ridge's plan x (the
-- rect's middle).
function Runs.cartFrame()
	local r, i = Plan.CART_RECT, D.CART_FRAME_IN
	local R = { r[1] + i, r[2] + i, r[3] - i, r[4] - i }
	local zEave = Plan.Z_MAIN + Plan.AVATAR_H + D.CART_HEADROOM
	return R, zEave, zEave + D.CART_RISE, (R[1] + R[3]) / 2
end

-- The plan y of the cart's two gable frames: one at each end of the frame's rect.
function Runs.cartGableYs()
	local R = Runs.cartFrame()
	local h = D.CART_POST / 2
	return { R[2] + h, R[4] - h }
end

-- A gable frame of the cart in the upright plane at plan y: a post up each long side from its brass shoe's top to the
-- eave, mitred into a rafter up to the ridge; members CART_POST square.
function Runs.cartGable(y)
	local R, zEave, zRidge, xR = Runs.cartFrame()
	local h = D.CART_POST / 2
	local zFoot = Plan.Z_MAIN + D.SABOT_H
	return {
		points = { { R[1] + h, y, zFoot }, { R[1] + h, y, zEave }, { xR, y, zRidge }, { R[3] - h, y, zEave },
			{ R[3] - h, y, zFoot } },
		section = { across = D.CART_POST, depth = D.CART_POST, normal = { 0, 1, 0 } },
		opts = {},
	}
end

-- A rail of the cart's frame along plan y at plan x, CART_RAIL square, its middle at height z, between the two gables'
-- inner faces: the eave rails and the ridge pole.
function Runs.cartRail(x, z)
	local R = Runs.cartFrame()
	local w, r = D.CART_POST, D.CART_RAIL / 2
	return { points = { { x, R[2] + w }, { x, R[4] - w } }, section = { across = 2 * r, z0 = z - r, z1 = z + r },
		opts = {} }
end

-- The cart frame's three rails: { x, z } of each: the eave rails on the eaves' centre lines and the ridge pole on the
-- ridge's, each meeting its gables at their turns.
function Runs.cartRails()
	local R, zEave, zRidge, xR = Runs.cartFrame()
	local h = D.CART_POST / 2
	return { { R[1] + h, zEave }, { R[3] - h, zEave }, { xR, zRidge } }
end

-- The cart's canopy: two FABRIC_T panels mitred at the ridge, lying on the rafters' tops, running CART_CANOPY_OVER
-- past the eaves down their slope and past both gables. Returns the run and the slope's angle (radians).
function Runs.cartCanopy()
	local R, zEave, zRidge, xR = Runs.cartFrame()
	local h, t, o = D.CART_POST / 2, D.FABRIC_T, D.CART_CANOPY_OVER
	local a = math.atan2(zRidge - zEave, xR - (R[1] + h))
	local lift = (h + t / 2) / math.cos(a)
	local dx, dz = o * math.cos(a), o * math.sin(a)
	local y = (R[2] + R[4]) / 2
	return {
		points = { { R[1] + h - dx, y, zEave - dz + lift }, { xR, y, zRidge + lift },
			{ R[3] - h + dx, y, zEave - dz + lift } },
		section = { across = t, depth = R[4] - R[2] + 2 * o, normal = { 0, 1, 0 } },
		opts = {},
	}, a
end

-- The canopy's valances: one under each eave's edge, FABRIC_T thick and CART_VALANCE_H deep, its outer face on the
-- canopy's lower outer corner and its top reaching the canopy's underside across its thickness, its ends COPLANAR_SET
-- short of the canopy's gable edges (its top meets the canopy there, so flush ends would share their faces); as plan
-- boxes { x0, y0, z0, x1, y1, z1 }.
function Runs.cartValances()
	local spec, a = Runs.cartCanopy()
	local t = D.FABRIC_T
	local pts = spec.points
	local yd = spec.section.depth / 2 - D.COPLANAR_SET
	local out = {}
	for _, e in { { pts[1], -1 }, { pts[#pts], 1 } } do
		local p, s = e[1], e[2]
		-- the end face is square to the slope: its lowest point is half the thickness down the top's normal
		local cx, cz = p[1] - s * math.sin(a) * t / 2, p[3] - math.cos(a) * t / 2
		local xi = cx - s * t
		table.insert(out, { math.min(cx, xi), p[2] - yd, cz - D.CART_VALANCE_H, math.max(cx, xi), p[2] + yd,
			cz + t * math.tan(a) })
	end
	return out
end

-- The cart counter's brass edge: a closed band CART_EDGE wide round the top, its outer faces on Plan.CART_COUNTER, as
-- deep as the top (CART_TOP_T) under the top's surface zTop.
function Runs.cartEdge(zTop)
	return rectRun(Plan.CART_COUNTER, D.CART_EDGE, zTop - D.CART_TOP_T, zTop)
end

-- Build a run spec into m (opts add Kit.finish options).
local function run(m, name, spec, finish, opts)
	local o = table.clone(spec.opts)
	for k, v in opts or {} do
		o[k] = v
	end
	return Kit.run(m, name, spec.points, spec.section, finish, o)
end

-- ---------------------------------------------------------------- kitchen
-- The cooking line's fittings on the counter `line` (its front on the east), its units {name, b0, b1, plate} and the
-- work top zTop: on every range RANGE_BURNERS burner rings in two columns on its plate, on every griddle a grease lip
-- along its front edge; knobs on the knob rail (one per burner, GRIDDLE_KNOBS on a griddle); and a temperature
-- display on each fridge bay's doors (bays {a0, a1}, the doors from zKick to zUnder). Returns the burners' top.
function Service.lineFittings(m, line, units, bays, zTop, zKick, zUnder)
	local zPlate = zTop - D.RECESS
	local zBurner = zPlate + D.RANGE_BURNER_H
	local zKnob = zTop - D.TOP_T - D.KNOB_RAIL_H / 2
	local xFace = line[3]
	for _, u in units do
		local p = u.plate
		local n
		if u.name == "Range" then
			n = D.RANGE_BURNERS
			for _, x in spread(p[1], p[3], 2) do
				for _, y in spread(p[2], p[4], n // 2) do
					Kit.cylinder(m, "Burner", x, y, zPlate, zBurner, D.RANGE_BURNER_R, P.Hood, { decor = true })
				end
			end
		else
			n = D.GRIDDLE_KNOBS
			Kit.box(
				m,
				"GreaseLip",
				p[3] - D.GREASE_W,
				p[2],
				zPlate,
				p[3],
				p[4],
				zPlate + D.GREASE_H,
				P.Stainless,
				{ decor = true }
			)
		end
		local g = D.SEAM_W / 2
		for _, y in spread(u.b0 + g, u.b1 - g, n) do
			Kit.boxAt(
				m,
				"Knob",
				xFace + D.LINE_KNOB_D / 2,
				y,
				zKnob,
				D.LINE_KNOB_D,
				D.LINE_KNOB,
				D.LINE_KNOB,
				0,
				P.Hood,
				{ decor = true }
			)
		end
	end
	local zd = (zKick + zUnder) / 2
	local xDoor = xFace - D.HANDLE_D -- the doors' faces (Fitout.doors)
	for _, b in bays do
		Kit.boxAt(
			m,
			"FridgeDisplay",
			xDoor + D.FRIDGE_DISPLAY_T / 2,
			(b[1] + b[2]) / 2,
			zd,
			D.FRIDGE_DISPLAY_T,
			D.FRIDGE_DISPLAY_W,
			D.FRIDGE_DISPLAY_H,
			0,
			P.Hood,
			{ decor = true }
		)
	end
	return zBurner
end

-- The island's butcher block (H5) over plan rect r on the work top zTop: end-grain oak in squares about BUTCHER_BLOCK_TILE
-- (alternate squares toned BUTCHER_BLOCK_TONE either way), BUTCHER_BLOCK_H high; on its east end a walnut knife block with CLEAVERS
-- cleaver handles and a steel standing in it. Returns the block's top.
function Service.butcherBlock(m, r, zTop)
	local zb = zTop + D.BUTCHER_BLOCK_H
	local nx = math.max(1, math.round((r[3] - r[1]) / D.BUTCHER_BLOCK_TILE))
	local ny = math.max(1, math.round((r[4] - r[2]) / D.BUTCHER_BLOCK_TILE))
	local sx, sy = (r[3] - r[1]) / nx, (r[4] - r[2]) / ny
	for i = 0, nx - 1 do
		for j = 0, ny - 1 do
			local tone = (i + j) % 2 == 0 and D.BUTCHER_BLOCK_TONE or -D.BUTCHER_BLOCK_TONE
			Kit.box(
				m,
				"ButcherBlock",
				r[1] + i * sx,
				r[2] + j * sy,
				zTop,
				r[1] + (i + 1) * sx,
				r[2] + (j + 1) * sy,
				zb,
				P.Oak,
				{ color = Kit.tone(P.Oak[2], tone) }
			)
		end
	end
	local kx = r[3] - D.KNIFE_BLOCK_IN - D.KNIFE_BLOCK_W / 2
	local ky = (r[2] + r[4]) / 2
	local zk = zb + D.KNIFE_BLOCK_H
	Kit.boxAt(
		m,
		"KnifeBlock",
		kx,
		ky,
		(zb + zk) / 2,
		D.KNIFE_BLOCK_W,
		D.KNIFE_BLOCK_D,
		D.KNIFE_BLOCK_H,
		0,
		P.Walnut,
		PROP
	)
	for _, y in spread(ky - D.KNIFE_BLOCK_D / 2, ky + D.KNIFE_BLOCK_D / 2, D.CLEAVERS) do
		Kit.boxAt(
			m,
			"CleaverHandle",
			kx,
			y,
			zk + D.CLEAVER_HANDLE / 2,
			D.CLEAVER_HANDLE_W,
			D.CLEAVER_HANDLE_W,
			D.CLEAVER_HANDLE,
			0,
			P.Hood,
			PROP
		)
	end
	Kit.cylinder(m, "Steel", kx + D.KNIFE_BLOCK_W / 2 - D.STEEL_R, ky, zk, zk + D.STEEL_L, D.STEEL_R, P.Stainless, PROP)
	return zb
end

-- The dish pit (H4) on the island's north half: a hood-type conveyor dishwasher (a body DISH_H high under its hood
-- DISH_HOOD_OVER wider, a dark strip curtain at each end where the racks pass, a control panel on its south face)
-- over plan rect dw on the work top zTop, and a stack of DISH_RACK_STACK racks (alternate racks toned) on each rect in
-- racks.
function Service.dishPit(m, dw, racks, zTop)
	local zb = zTop + D.DISH_H
	Kit.box(m, "Dishwasher", dw[1], dw[2], zTop, dw[3], dw[4], zb, P.Stainless)
	local o = D.DISH_HOOD_OVER
	Kit.box(
		m,
		"DishwasherHood",
		dw[1] - o,
		dw[2] - o,
		zb,
		dw[3] + o,
		dw[4] + o,
		zb + D.DISH_HOOD_H,
		P.Stainless,
		{ color = Kit.tone(P.Stainless[2], -D.DISH_RACK_TONE) }
	)
	local c = D.DISH_CURTAIN_IN
	for _, x in { dw[1] - D.DISH_CURTAIN_T, dw[3] } do
		Kit.box(m, "DishCurtain", x, dw[2] + c, zTop, x + D.DISH_CURTAIN_T, dw[4] - c, zb - c, P.Hood, { decor = true })
	end
	local mx = (dw[1] + dw[3]) / 2
	Kit.box(
		m,
		"DishPanel",
		mx - D.FRIDGE_DISPLAY_W / 2,
		dw[2] - D.FRIDGE_DISPLAY_T,
		zb - c - D.FRIDGE_DISPLAY_H,
		mx + D.FRIDGE_DISPLAY_W / 2,
		dw[2],
		zb - c,
		P.Hood,
		{ decor = true }
	)
	for _, r in racks do
		for k = 0, D.DISH_RACK_STACK - 1 do
			local z0 = zTop + k * D.DISH_RACK_H
			Kit.box(
				m,
				"DishRack",
				r[1],
				r[2],
				z0,
				r[3],
				r[4],
				z0 + D.DISH_RACK_H,
				P.Grate,
				{ color = Kit.tone(P.Grate[2], k % 2 == 0 and D.DISH_RACK_TONE or -D.DISH_RACK_TONE) }
			)
		end
	end
end

-- The meat rail (H5, Runs.meatRail) with MEAT_CUTS hooks along its bar, each with a cut (Beef and Pork in turn)
-- hanging under it, the cuts' bottoms at zClear (above head height).
function Service.meatRail(m, butcher, zClear, zRaft)
	local zUnder = zClear + D.MEAT_CUT_L + D.RACK_HOOK_L
	local spec = Runs.meatRail(butcher, zUnder, zRaft)
	run(m, "MeatRail", spec, P.Stainless, { decor = true })
	local y = spec.points[1][2]
	local w = D.MEAT_RAIL_W
	local hw = D.RACK_HOOK_W / 2
	local zc = zUnder - D.RACK_HOOK_L
	for i, x in spread(spec.points[1][1] + w, spec.points[4][1] - w, D.MEAT_CUTS) do
		Kit.box(m, "MeatHook", x - hw, y - hw, zc, x + hw, y + hw, zUnder, P.Stainless, PROP)
		Kit.box(
			m,
			"HangingCut",
			x - D.MEAT_CUT_W / 2,
			y - D.MEAT_CUT_D / 2,
			zc - D.MEAT_CUT_L,
			x + D.MEAT_CUT_W / 2,
			y + D.MEAT_CUT_D / 2,
			zc,
			i % 2 == 1 and P.Beef or P.Pork,
			PROP
		)
	end
end

-- The pot rack (H3, Runs.potRack) over the island: its frame on POT_RACK_ROD rods from its corners up to the raft's
-- underside zRaft, and POTS_PER_SIDE pots on hooks along each of its two sides along plan x (stainless bodies, two
-- sizes in turn, each with its handle pointing out from the rack), the pots' bottoms at zClear (above head height).
function Service.potRack(m, isl, zClear, zRaft)
	local zUnder = zClear + D.HANGING_POT_H + D.RACK_HOOK_L
	local spec = Runs.potRack(isl, zUnder)
	run(m, "PotRack", spec, P.Stainless, { decor = true })
	local hh = D.POT_RACK_ROD / 2
	local zFrame = spec.section.z1
	local pts = spec.points
	for _, p in pts do
		Kit.box(
			m,
			"PotRackRod",
			p[1] - hh,
			p[2] - hh,
			zFrame,
			p[1] + hh,
			p[2] + hh,
			zRaft,
			P.Stainless,
			{ decor = true }
		)
	end
	local w = D.POT_RACK_W
	local hw = D.RACK_HOOK_W / 2
	local zh = zUnder - D.RACK_HOOK_L
	for _, side in { { pts[1][2], -1 }, { pts[4][2], 1 } } do
		local y, out = side[1], side[2]
		for k, x in spread(pts[1][1] + w, pts[2][1] - w, D.POTS_PER_SIDE) do
			Kit.box(m, "PotHook", x - hw, y - hw, zh, x + hw, y + hw, zUnder, P.Stainless, PROP)
			local r = k % 2 == 0 and D.HANGING_POT_R or D.HANGING_POT_R_SMALL
			Kit.cylinder(m, "Pot", x, y, zh - D.HANGING_POT_H, zh, r, P.Stainless, PROP)
			local y0, y1 = y + out * r, y + out * (r + D.HANGING_POT_HANDLE)
			Kit.box(
				m,
				"PotHandle",
				x - hw,
				math.min(y0, y1),
				zh - D.HANGING_POT_HANDLE_T,
				x + hw,
				math.max(y0, y1),
				zh,
				P.Hood,
				PROP
			)
		end
	end
end

-- The pass (H2): the heat-lamp gantry (Runs.passGantry) with HEAT_LAMPS lamps under its bar, each a cord, a matte
-- black shade and a Glow lens HEAT_LAMP_WALL inside its rim under it, with its HeatLamp light; the ticket rail along the bar's kitchen face
-- (its -y side) with ORDER_TICKETS order tickets clipped under it; and the ticket printer on the pass top over plan rect
-- printer, a ticket feeding out of its kitchen side.
function Service.pass(m, pass, zTop, printer)
	local spec, zBar = Runs.passGantry(pass, zTop)
	run(m, "PassGantry", spec, P.Stainless)
	local w = D.GANTRY_W
	local x0, x1 = spec.points[1][1] + w / 2, spec.points[4][1] - w / 2
	local y = spec.points[1][2]
	local zShade = zBar - D.HEAT_LAMP_DROP
	local cord = D.HEAT_LAMP_CORD / 2
	for _, x in spread(x0, x1, D.HEAT_LAMPS) do
		Kit.box(m, "LampCord", x - cord, y - cord, zShade, x + cord, y + cord, zBar, P.Hood, { decor = true })
		local zb = zShade - D.HEAT_LAMP_H
		Kit.cylinder(m, "LampShade", x, y, zb, zShade, D.HEAT_LAMP_R, P.Hood, { decor = true, CastShadow = false })
		local lens = Kit.cylinder(
			m,
			"LampLens",
			x,
			y,
			zb - D.DIFFUSER_T,
			zb,
			D.HEAT_LAMP_R - D.HEAT_LAMP_WALL,
			P.Glow,
			{ decor = true, CastShadow = false }
		)
		Kit.light(lens, "HeatLamp")
	end
	local yr = y - w / 2
	local zr = zBar + w / 2
	Kit.box(m, "TicketRail", x0, yr - D.TICKET_RAIL_D, zr - D.TICKET_RAIL_H, x1, yr, zr, P.Stainless, { decor = true })
	local zt = zr - D.TICKET_RAIL_H
	for _, x in spread(x0, x1, D.ORDER_TICKETS) do
		Kit.boxAt(
			m,
			"Ticket",
			x,
			yr - D.TICKET_RAIL_D / 2,
			zt - D.ORDER_TICKET_H / 2,
			D.ORDER_TICKET_W,
			D.ORDER_TICKET_T,
			D.ORDER_TICKET_H,
			0,
			P.Ceramic,
			PROP
		)
	end
	local zp = zTop + D.PRINTER_H
	Kit.box(m, "Printer", printer[1], printer[2], zTop, printer[3], printer[4], zp, P.Hood, PROP)
	local px = (printer[1] + printer[3]) / 2
	Kit.box(
		m,
		"PrinterTicket",
		px - D.PRINTER_PAPER / 2,
		printer[2] - D.ORDER_TICKET_T,
		zp - D.PRINTER_PAPER_L,
		px + D.PRINTER_PAPER / 2,
		printer[2],
		zp,
		P.Ceramic,
		PROP
	)
end

-- The walk-in cooler's door on the east wall's inside face xFace, its frame's outer edges y0..y1: the stainless frame
-- (Runs.walkInFrame) up to zHead; inside it a dark panel (the cold room beyond) and a strip curtain of clear strips
-- CURTAIN_STRIP_W wide, about CURTAIN_STRIP_PITCH apart so they overlap, stepped alternately CURTAIN_STRIP_STEP off the panel; and the dummy
-- leaf parked open flat against the wall north of the opening (WALKIN_LEAF_T thick) with a kick plate, WALKIN_HINGES
-- hinges on its jamb edge and a big lever handle. Decor: the cooler it implies is not built (staff areas are phase
-- 6). Returns the parked leaf's north end.
function Service.walkIn(m, xFace, y0, y1, zFloor, zHead)
	run(m, "WalkInFrame", Runs.walkInFrame(xFace, y0, y1, zFloor, zHead), P.Stainless)
	local w = D.WALKIN_FRAME_W
	local i0, i1, zi = y0 + w, y1 - w, zHead - w
	Kit.box(m, "WalkInDark", xFace - D.WALKIN_DARK_T, i0, zFloor, xFace, i1, zi, P.Hood)
	local n = math.ceil((i1 - i0 - D.CURTAIN_STRIP_W) / D.CURTAIN_STRIP_PITCH) + 1
	local pitch = (i1 - i0 - D.CURTAIN_STRIP_W) / (n - 1)
	for k = 0, n - 1 do
		local x = xFace - D.WALKIN_DARK_T - D.CURTAIN_STRIP_T / 2 - (k % 2) * D.CURTAIN_STRIP_STEP
		Kit.boxAt(
			m,
			"StripCurtain",
			x,
			i0 + D.CURTAIN_STRIP_W / 2 + k * pitch,
			(zFloor + D.CURTAIN_STRIP_HEM + zi) / 2,
			D.CURTAIN_STRIP_T,
			D.CURTAIN_STRIP_W,
			zi - zFloor - D.CURTAIN_STRIP_HEM,
			0,
			P.Glass,
			{ decor = true }
		)
	end
	-- the leaf, hinged on the north jamb and parked flat along the wall to the north
	local l0, l1 = y1, y1 + (i1 - i0)
	local lx = xFace - D.WALKIN_LEAF_T
	local zl = zFloor + D.WALKIN_LEAF_GAP
	Kit.box(m, "WalkInLeaf", lx, l0, zl, xFace, l1, zi, P.Stainless)
	Kit.box(
		m,
		"WalkInKick",
		lx - D.WALKIN_KICK_T,
		l0,
		zl,
		lx,
		l1,
		zFloor + D.KICK_PLATE_H,
		P.Stainless,
		{ decor = true, color = Kit.tone(P.Stainless[2], -D.DISH_RACK_TONE) }
	)
	for _, z in spread(zl, zi, D.WALKIN_HINGES) do
		Kit.box(
			m,
			"WalkInHinge",
			lx - D.WALKIN_HINGE_D,
			l0,
			z - D.WALKIN_HINGE_H / 2,
			lx,
			l0 + D.WALKIN_HINGE_W,
			z + D.WALKIN_HINGE_H / 2,
			P.Hood,
			{ decor = true }
		)
	end
	local zh = zFloor + D.WALKIN_HANDLE_Z
	local hy = l1 - D.WALKIN_HANDLE_IN
	local hl = D.WALKIN_HANDLE_L / 2
	Kit.box(
		m,
		"WalkInHandleBase",
		lx - D.HANDLE_D,
		hy - D.HANDLE_H,
		zh - hl,
		lx,
		hy,
		zh + hl,
		P.Stainless,
		{ decor = true }
	)
	Kit.box(
		m,
		"WalkInHandle",
		lx - D.HANDLE_D - D.HANDLE_H,
		hy - D.HANDLE_H,
		zh - hl,
		lx - D.HANDLE_D,
		hy,
		zh + hl,
		P.Hood,
		{ decor = true }
	)
	return l1
end

-- A wall-hung hand sink on the wall face xFace over plan y y0..y1, HAND_SINK_D deep with its rim at zRim: a stainless
-- body HAND_SINK_H high, a darker basin set in its top, a tap block, and over it a soap dispenser and a paper towel
-- dispenser on the wall.
function Service.handSink(m, xFace, y0, y1, zRim)
	local x0 = xFace - D.HAND_SINK_D
	Kit.box(m, "HandSink", x0, y0, zRim - D.HAND_SINK_H, xFace, y1, zRim, P.Stainless)
	local e = D.HAND_SINK_RIM
	local zBasin = zRim - D.HAND_BASIN_D
	Kit.box(
		m,
		"HandBasin",
		x0 + e,
		y0 + e,
		zBasin,
		xFace - e,
		y1 - e,
		zBasin + D.TOP_T,
		P.Stainless,
		{ decor = true, color = Kit.tone(P.Stainless[2], -D.SINK_TONE) }
	)
	local ym = (y0 + y1) / 2
	Kit.box(
		m,
		"HandTap",
		xFace - e - D.TAP,
		ym - D.TAP / 2,
		zRim,
		xFace - e,
		ym + D.TAP / 2,
		zRim + D.TAP_H / 2,
		P.Stainless,
		{ decor = true }
	)
	local zs = zRim + D.HAND_DISPENSER_Z
	Kit.box(
		m,
		"SoapDispenser",
		xFace - D.HAND_DISPENSER_D,
		y0,
		zs,
		xFace,
		y0 + D.HAND_DISPENSER_W,
		zs + D.HAND_DISPENSER_H,
		P.Stainless,
		PROP
	)
	Kit.box(
		m,
		"TowelDispenser",
		xFace - D.HAND_DISPENSER_D,
		y1 - D.HAND_TOWEL_W,
		zs,
		xFace,
		y1,
		zs + D.HAND_TOWEL_H,
		P.Stainless,
		PROP
	)
end

-- A stockpot (H6) on plan (x, y) standing on z: a stainless body STOCKPOT_R round and STOCKPOT_H high, a rim band,
-- and the stock in it a foot below the rim (Kit.Finish.Stew), steaming (Props.steam). Returns the rim's top.
function Service.stockpot(m, x, y, z)
	local zt = z + D.STOCKPOT_H
	Kit.cylinder(m, "Stockpot", x, y, z, zt, D.STOCKPOT_R, P.Stainless, PROP)
	Kit.cylinder(m, "StockpotRim", x, y, zt - D.HANDLE_H, zt, D.STOCKPOT_R + D.COLLAR_D, P.Stainless, PROP)
	local zs = zt - D.FOOT_H
	sibling("Props").steam(
		Kit.cylinder(m, "Stock", x, y, zs, zs + D.FOOT_H / 2, D.STOCKPOT_R - D.FOOT_INSET, F.Stew, PROP)
	)
	return zt
end

-- A rice sack centred on plan (x, y) on z: a body RICE_SACK_W by RICE_SACK_D and RICE_SACK_H high in the sacking
-- finish, and its tied neck. Returns its top.
function Service.riceSack(m, x, y, z)
	local zt = z + D.RICE_SACK_H
	Kit.box(
		m,
		"RiceSack",
		x - D.RICE_SACK_W / 2,
		y - D.RICE_SACK_D / 2,
		z,
		x + D.RICE_SACK_W / 2,
		y + D.RICE_SACK_D / 2,
		zt,
		F.Sacking,
		PROP
	)
	local n = D.SACK_NECK / 2
	Kit.box(m, "RiceSackNeck", x - n, y - n, zt, x + n, y + n, zt + D.SACK_NECK_H, F.Sacking, PROP)
	return zt + D.SACK_NECK_H
end

-- ---------------------------------------------------------------- portal: terrace
-- A patio heater on plan (x, y) on the floor zFloor: a PEDESTAL_W square base plate, a post, the burner head (an
-- Embers core behind HEATER_BARS Grate bars on each side, with its fire-coloured PatioHeater light, both
-- flickering), a square reflector cap HEATER_CAP across and a brass finial.
function Service.heater(m, x, y, zFloor)
	local h = Plan.PEDESTAL_W / 2
	local zb = zFloor + D.HEATER_BASE_T
	Kit.box(m, "HeaterBase", x - h, y - h, zFloor, x + h, y + h, zb, P.Hood)
	local zh = zFloor + D.HEATER_HEAD_Z
	local p = D.HEATER_POST / 2
	Kit.box(m, "HeaterPost", x - p, y - p, zb, x + p, y + p, zh, P.Stainless)
	local zt = zh + D.HEATER_HEAD_H
	local c = D.HEATER_CORE / 2
	local core =
		Kit.box(m, "HeaterEmbers", x - c, y - c, zh, x + c, y + c, zt, P.Ember, { decor = true, CastShadow = false })
	flicker(core, Kit.light(core, "PatioHeater"))
	-- the grille: bars on each side, a bar's width off the core
	local b = D.HEATER_BAR
	local o = c + b
	for _, s in { -1, 1 } do
		for _, a in spread(-c, c, D.HEATER_BARS) do
			Kit.box(
				m,
				"HeaterBar",
				x + s * o - b / 2,
				y + a - b / 2,
				zh,
				x + s * o + b / 2,
				y + a + b / 2,
				zt,
				P.Grate,
				{ decor = true }
			)
			Kit.box(
				m,
				"HeaterBar",
				x + a - b / 2,
				y + s * o - b / 2,
				zh,
				x + a + b / 2,
				y + s * o + b / 2,
				zt,
				P.Grate,
				{ decor = true }
			)
		end
	end
	local k = D.HEATER_CAP / 2
	local zc = zt + D.HEATER_CAP_T
	Kit.box(m, "HeaterCap", x - k, y - k, zt, x + k, y + k, zc, P.Hood)
	Kit.box(m, "HeaterFinial", x - p, y - p, zc, x + p, y + p, zc + D.HEATER_FINIAL, P.Brass, { decor = true })
end

-- A string of lights across the portal at plan y (Runs.stringWire, its lowest point Runs.stringLow): the wire, a
-- brass eye plate on each glass line, and a Glow bulb in about every STRING_BULB_PITCH along it hanging STRING_BULB_DROP
-- under the wire; the bulb nearest plan x xLit carries the string's StringLight.
function Service.lightString(m, y, xLit)
	local zLow = Runs.stringLow()
	local spec = Runs.stringWire(y, zLow)
	run(m, "StringWire", spec, P.Hood, { decor = true, CastShadow = false })
	local pts = spec.points
	local x0, x1 = pts[1][1], pts[#pts][1]
	local e = D.STRING_PLATE / 2
	for _, q in { { x0, -1 }, { x1, 1 } } do
		local z = Runs.stringZ(q[1], zLow)
		local xa, xb = q[1], q[1] + q[2] * D.STRING_PLATE_T
		Kit.box(
			m,
			"StringPlate",
			math.min(xa, xb),
			y - e,
			z - e,
			math.max(xa, xb),
			y + e,
			z + e,
			P.Brass,
			{ decor = true }
		)
	end
	local n = math.max(1, math.floor((x1 - x0) / D.STRING_BULB_PITCH))
	local best, lit = math.huge, nil
	for _, x in spread(x0, x1, n) do
		local bulb = Kit.boxAt(
			m,
			"StringBulb",
			x,
			y,
			Runs.stringZ(x, zLow) - D.STRING_BULB_DROP,
			D.STRING_BULB,
			D.STRING_BULB,
			D.STRING_BULB,
			0,
			P.Glow,
			{ decor = true, CastShadow = false }
		)
		if math.abs(x - xLit) < best then
			best, lit = math.abs(x - xLit), bulb
		end
	end
	Kit.light(lit, "StringLight")
end

-- A folded throw over a chair's back (J4 blankets) for a chair centred on plan (cx, cy) facing yaw, the front face of
-- its back backFront from the chair's centre along its facing (negative: behind) and the back's top zTop: a fall
-- BLANKET_FALL down the back's front, the fold over the top and a fall BLANKET_FALL_BACK down behind the chair,
-- BLANKET_W wide and BLANKET_T thick, in the terrace throw.
function Service.blanket(m, cx, cy, yaw, backFront, zTop)
	local t, w = D.BLANKET_T, D.BLANKET_W
	local vBack = -Plan.CHAIR_DEPTH / 2 - t / 2
	local vFront = backFront + t / 2
	local x, y = local2(cx, cy, yaw, 0, vFront)
	Kit.boxAt(m, "Blanket", x, y, zTop - D.BLANKET_FALL / 2, w, t, D.BLANKET_FALL, yaw, F.TerraceThrow, PROP)
	x, y = local2(cx, cy, yaw, 0, vBack)
	Kit.boxAt(m, "Blanket", x, y, zTop - D.BLANKET_FALL_BACK / 2, w, t, D.BLANKET_FALL_BACK, yaw, F.TerraceThrow, PROP)
	x, y = local2(cx, cy, yaw, 0, (vFront + vBack) / 2)
	Kit.boxAt(m, "BlanketFold", x, y, zTop + t / 2, w, vFront - vBack + t, t, yaw, F.TerraceThrow, PROP)
end

-- ---------------------------------------------------------------- portal: garden
-- An oak lounger at the very rich tier over plan rect r (long axis along plan y), its back on the `back` side ("S" or
-- "N"), facing plan yaw `yaw`, on zFloor: the frame (Runs.loungerFrame) LOUNGER_RAIL_H deep on four legs LOUNGER_LEG
-- square on brass sabots; LOUNGER_SLATS slats across inside it; on them the seat cushion over the whole lounger
-- (Furniture.cushion, its top panel the lounger's one Seat with its top at zSeat); on the cushion the upholstered back
-- LOUNGER_BACK_D long up to zBack with a welt round it a welt's height under its top, and a rolled towel at its foot.
function Service.lounger(m, r, back, zFloor, zSeat, zBack, yaw)
	local Furniture = sibling("Furniture")
	local zc = zSeat - D.CUSHION_T
	local zs = zc - D.LOUNGER_SLAT_T
	local zb = zs - D.LOUNGER_RAIL_H
	run(m, "LoungerRail", Runs.loungerFrame(r, zb, zs), P.Oak)
	local w = D.LOUNGER_RAIL
	local l = D.LOUNGER_LEG / 2
	local s = l + D.COLLAR_D
	for _, x in { r[1] + w / 2, r[3] - w / 2 } do
		for _, y in { r[2] + w / 2, r[4] - w / 2 } do
			Kit.box(m, "LoungerLeg", x - l, y - l, zFloor + D.SABOT_H, x + l, y + l, zb, P.Oak)
			Kit.box(m, "LoungerSabot", x - s, y - s, zFloor, x + s, y + s, zFloor + D.SABOT_H, P.Brass)
		end
	end
	local inner = { r[1] + w, r[2] + w, r[3] - w, r[4] - w }
	local pitch = (inner[4] - inner[2]) / D.LOUNGER_SLATS
	local gap = D.LOUNGER_SLAT_GAP / 2
	for k = 0, D.LOUNGER_SLATS - 1 do
		local y0 = inner[2] + k * pitch
		Kit.box(m, "LoungerSlat", inner[1], y0 + gap, zs, inner[3], y0 + pitch - gap, zc, P.Oak)
	end
	local cx = (r[1] + r[3]) / 2
	Furniture.cushion(m, cx, (r[2] + r[4]) / 2, yaw, r[3] - r[1], r[4] - r[2], zc, zSeat, LOUNGER_CUSHION, true)
	local into = back == "S" and 1 or -1 -- from the back end toward the foot
	local yBack = back == "S" and r[2] or r[4]
	local yFoot = yBack + into * D.LOUNGER_BACK_D
	local b0, b1 = math.min(yBack, yFoot), math.max(yBack, yFoot)
	Kit.box(m, "LoungerBack", r[1], b0, zSeat, r[3], b1, zBack, F.Upholstery)
	Kit.box(
		m,
		"LoungerBackWelt",
		r[1] - D.WELT_D,
		b0 - D.WELT_D,
		zBack - 2 * D.WELT_H,
		r[3] + D.WELT_D,
		b1 + D.WELT_D,
		zBack - D.WELT_H,
		LOUNGER_CUSHION.piping,
		{ decor = true }
	)
	local ty = yFoot + into * D.LOUNGER_TOWEL_R
	Kit.tube(
		m,
		"LoungerTowel",
		r[1],
		ty,
		zSeat + D.LOUNGER_TOWEL_R,
		r[3],
		ty,
		zSeat + D.LOUNGER_TOWEL_R,
		D.LOUNGER_TOWEL_R,
		F.Upholstery,
		PROP
	)
end

-- A square umbrella (J4) on plan (cx, cy) on zFloor: a stone base, an oak pole, a brass collar half way up and a hub
-- under the canopy; the canopy (cabana fabric, UMBRELLA_S square, its underside UMBRELLA_Z over the floor), a smaller
-- crown over it and a brass finial; and its valance (Runs.umbrellaValance).
function Service.umbrella(m, cx, cy, zFloor)
	local hb = D.UMBRELLA_BASE / 2
	local zb = zFloor + D.UMBRELLA_BASE_T
	Kit.box(m, "UmbrellaBase", cx - hb, cy - hb, zFloor, cx + hb, cy + hb, zb, P.BlackStone)
	local zc = zFloor + D.UMBRELLA_Z
	local zCrown = zc + D.UMBRELLA_CROWN_H
	local p = D.UMBRELLA_POLE / 2
	Kit.box(m, "UmbrellaPole", cx - p, cy - p, zb, cx + p, cy + p, zCrown, P.Oak)
	local zm = (zb + zc) / 2
	local k = p + D.COLLAR_D
	Kit.box(
		m,
		"UmbrellaCollar",
		cx - k,
		cy - k,
		zm - D.UMBRELLA_COLLAR / 2,
		cx + k,
		cy + k,
		zm + D.UMBRELLA_COLLAR / 2,
		P.Brass,
		{ decor = true }
	)
	local hh = D.UMBRELLA_HUB / 2
	Kit.box(m, "UmbrellaHub", cx - hh, cy - hh, zc - D.UMBRELLA_HUB, cx + hh, cy + hh, zc, P.Brass, { decor = true })
	local s = D.UMBRELLA_S / 2
	local fabric = { decor = true, CastShadow = true }
	local zt = zc + D.FABRIC_T
	Kit.box(m, "UmbrellaCanopy", cx - s, cy - s, zc, cx + s, cy + s, zt, P.Fabric, fabric)
	local cr = D.UMBRELLA_CROWN / 2
	Kit.box(m, "UmbrellaCrown", cx - cr, cy - cr, zt, cx + cr, cy + cr, zCrown, P.Fabric, fabric)
	Kit.box(
		m,
		"UmbrellaFinial",
		cx - p,
		cy - p,
		zCrown,
		cx + p,
		cy + p,
		zCrown + D.UMBRELLA_FINIAL,
		P.Brass,
		{ decor = true }
	)
	run(m, "UmbrellaValance", Runs.umbrellaValance(cx, cy, zt), P.Fabric, fabric)
end

-- A pine (J4) on plan (x, y) growing from zBase: a Bark trunk PINE_H tall in PINE_TRUNK_SEGS sections, each PINE_TAPER
-- of the one below, and PINE_TIERS tiers of dark needles (Foliage toned PINE_TONE darker) from PINE_CROWN_Z of its
-- height up, each smaller than the one below and turned PINE_TWIST from it plus a seeded jitter, with a tuft on top.
-- The tiers sway about the trunk where the crown starts; trunk sections that start below collideBelow collide, the
-- rest is decor.
function Service.pine(m, x, y, zBase, seed, collideBelow)
	local rng = Random.new(seed)
	local n = D.PINE_TRUNK_SEGS
	local zTop = zBase + D.PINE_H
	local wTop = D.PINE_TRUNK
	for k = 0, n - 1 do
		local z0, z1 = zBase + k * D.PINE_H / n, zBase + (k + 1) * D.PINE_H / n
		wTop = D.PINE_TRUNK * D.PINE_TAPER ^ k
		local h = wTop / 2
		Kit.box(
			m,
			"PineTrunk",
			x - h,
			y - h,
			z0,
			x + h,
			y + h,
			z1,
			P.Bark,
			if z0 < collideBelow then nil else { decor = true }
		)
	end
	local zCrown = zBase + D.PINE_H * D.PINE_CROWN_Z
	local needles = { decor = true, color = Kit.tone(P.Foliage[2], -D.PINE_TONE) }
	local t = D.PINE_TIERS
	local rise = (zTop - zCrown) / t
	for k = 0, t - 1 do
		local s = D.PINE_SPREAD * (1 - k / t)
		local yaw = k * D.PINE_TWIST + rng:NextNumber(-D.PINE_JITTER, D.PINE_JITTER)
		sway(
			Kit.boxAt(
				m,
				"PineTier",
				x,
				y,
				zCrown + k * rise + D.PINE_TIER_H / 2,
				s,
				s,
				D.PINE_TIER_H,
				yaw,
				P.Foliage,
				needles
			),
			x,
			y,
			zCrown
		)
	end
	local tuft = wTop + D.PINE_TIER_H
	sway(
		Kit.boxAt(m, "PineTop", x, y, zTop + D.PINE_TIER_H / 2, tuft, tuft, D.PINE_TIER_H, 0, P.Foliage, needles),
		x,
		y,
		zCrown
	)
end

-- The herb garden box (J4) in planter bay r (its grass at zGrass): the oak edge board (Runs.herbEdge) and HERB_ROWS
-- rows of HERB_CLUMPS clumps along the bay inside it, in the herbs' greens in turn (Kit.Finish.Herbs), each turned
-- PINE_TWIST from the last and swaying about its root.
function Service.herbs(m, r, zGrass)
	run(m, "HerbEdge", Runs.herbEdge(r, zGrass), P.Oak, { decor = true })
	local e = D.PLANTER_WALL + D.HERB_EDGE_T
	local k = 0
	for _, x in spread(r[1] + e, r[3] - e, D.HERB_ROWS) do
		for _, y in spread(r[2] + e, r[4] - e, D.HERB_CLUMPS) do
			k += 1
			local f = F.Herbs[(k - 1) % #F.Herbs + 1]
			sway(
				Kit.boxAt(
					m,
					"Herb",
					x,
					y,
					zGrass + D.HERB_H / 2,
					D.HERB_S,
					D.HERB_S,
					D.HERB_H,
					k * D.PINE_TWIST,
					f,
					{ decor = true }
				),
				x,
				y,
				zGrass
			)
		end
	end
end

-- A viewing telescope on plan (x, y) on zFloor, looking out along plan y toward `out` (+1 north, -1 south): a
-- PEDESTAL_W square base, a brass column, a yoke, the barrel TELESCOPE_L long tilted TELESCOPE_TILT up about the yoke
-- (TELESCOPE_EYE over the floor), the eyepiece on its near end and a Glass lens on its far end.
function Service.telescope(m, x, y, zFloor, out)
	local h = Plan.PEDESTAL_W / 2
	local zb = zFloor + D.HEATER_BASE_T
	Kit.box(m, "TelescopeBase", x - h, y - h, zFloor, x + h, y + h, zb, P.Hood)
	local c = D.TELESCOPE_COLUMN / 2
	local zp = zFloor + D.TELESCOPE_EYE
	local zy = zp - D.TELESCOPE_YOKE
	Kit.box(m, "TelescopeColumn", x - c, y - c, zb, x + c, y + c, zy, P.Brass)
	local yk = D.TELESCOPE_YOKE / 2
	Kit.box(m, "TelescopeYoke", x - yk, y - c, zy, x + yk, y + c, zp, P.Brass)
	local tilt = math.rad(D.TELESCOPE_TILT)
	local cy, sz = out * math.cos(tilt), math.sin(tilt)
	local a = D.TELESCOPE_L / 2
	Kit.tube(m, "TelescopeBarrel", x, y - cy * a, zp - sz * a, x, y + cy * a, zp + sz * a, D.TELESCOPE_R, P.Brass)
	local e = a + D.EYEPIECE_L
	Kit.tube(m, "TelescopeEyepiece", x, y - cy * e, zp - sz * e, x, y - cy * a, zp - sz * a, D.EYEPIECE_R, P.Hood)
	local f = a + D.DIFFUSER_T
	Kit.tube(
		m,
		"TelescopeLens",
		x,
		y + cy * a,
		zp + sz * a,
		x,
		y + cy * f,
		zp + sz * f,
		D.TELESCOPE_R,
		P.Glass,
		{ decor = true }
	)
end

-- A lean rail on a portal-end balustrade (Plan.LEAN_RAILS rect r) on zFloor: the oak ledge (Runs.leanLedge) on brass
-- posts LEAN_POST square, about LEAN_POST_PITCH apart, between the balustrade's shoe and the ledge's inner edge, and
-- a brass foot rail through them LEAN_FOOT_Z up. The ledge carries its set-down anchors (Kit.setDowns, keyed by m's
-- name): a bare rail with no seats.
function Service.leanRail(m, r, zFloor)
	local spec = Runs.leanLedge(r, zFloor)
	for _, ledge in run(m, "LeanLedge", spec, P.Oak) do
		Kit.setDowns(ledge, m.Name)
	end
	local south = (r[2] + r[4]) / 2 < Plan.PLATE / 2
	local sign = south and 1 or -1
	local shoe = (south and r[2] or r[4]) + sign * D.SHOE_D / 2
	local py = (shoe + (south and r[4] or r[2])) / 2
	local x0, x1 = spec.points[1][1], spec.points[2][1]
	local p = D.LEAN_POST / 2
	for _, x in spread(x0, x1, math.max(1, math.round((x1 - x0) / D.LEAN_POST_PITCH))) do
		Kit.box(m, "LeanPost", x - p, py - p, zFloor, x + p, py + p, spec.section.z0, P.Brass)
	end
	local zf = zFloor + D.LEAN_FOOT_Z
	Kit.tube(m, "LeanFootRail", x0, py, zf, x1, py, zf, D.LEDGE_RAIL_R, P.Brass)
end

-- ---------------------------------------------------------------- portal: lawn
-- The lawn's low game table (a baduk board on a soban, item 8) on plan (cx, cy) on zLawn: an oak soban GAME_TABLE_S
-- square (Fitout.soban); on it the board BADUK_S square and BADUK_H thick with its border line (Runs.badukBorder) and
-- nine star points; a lidded walnut bowl of stones each side, BADUK_STONES stones of each colour on the board; and a
-- floor cushion on each side (Fitout.floorCushion), GAME_REACH out to its outer edge, facing the table.
function Service.gameTable(m, cx, cy, zLawn)
	local Fitout = sibling("Fitout")
	local h = Plan.GAME_TABLE_S / 2
	local g = Fitout.soban(m, { cx - h, cy - h, cx + h, cy + h }, zLawn, LAWN_TABLE)
	local zb = g.zTop + D.BADUK_H
	local s = D.BADUK_S / 2
	Kit.box(
		m,
		"BadukBoard",
		cx - s,
		cy - s,
		g.zTop,
		cx + s,
		cy + s,
		zb,
		P.Oak,
		{ color = Kit.tone(P.Oak[2], D.BUTCHER_BLOCK_TONE) }
	)
	run(m, "BadukLine", Runs.badukBorder(cx, cy, zb), P.Hood, PROP)
	local q = s - D.BADUK_BORDER_IN - D.BADUK_STAR_IN
	for _, u in { -1, 0, 1 } do
		for _, v in { -1, 0, 1 } do
			Kit.cylinder(m, "BadukStar", cx + u * q, cy + v * q, zb, zb + D.INLAY_STEP, D.BADUK_STAR, P.Hood, PROP)
		end
	end
	local zBowl = g.zTop + D.BADUK_BOWL_H
	for i, side in { -1, 1 } do
		local bx = cx + side * (s + D.BADUK_BOWL_R)
		Kit.cylinder(m, "BadukBowl", bx, cy, g.zTop, zBowl, D.BADUK_BOWL_R, P.Walnut, PROP)
		Kit.cylinder(m, "BadukLid", bx, cy, zBowl, zBowl + D.INLAY_STEP, D.BADUK_BOWL_R + D.COLLAR_D, P.Walnut, PROP)
		local stone = i == 1 and P.Hood or P.Ceramic
		for k = 1, D.BADUK_STONES do
			Kit.cylinder(
				m,
				"BadukStone",
				cx + side * q * k / (D.BADUK_STONES + 1),
				cy + side * q / 2,
				zb,
				zb + D.BADUK_STONE_H,
				D.BADUK_STONE,
				stone,
				PROP
			)
		end
	end
	local r = Plan.GAME_REACH - Plan.GAME_CUSHION / 2
	for _, c in { { 0, -1, 0 }, { 0, 1, 180 }, { -1, 0, -90 }, { 1, 0, 90 } } do
		Fitout.floorCushion(m, cx + c[1] * r, cy + c[2] * r, c[3], zLawn, LAWN_CUSHION)
	end
end

-- A cabana's dressing (J6) for the cabana (CABANA square) centred on plan (cx, cy) on the lawn zGround, its canopy's
-- underside zCanopy: on its west and east sides the drapes tied back to each post (a gathered fall from the canopy, a
-- brass tie band DRAPE_TIE_Z up and a flared skirt to the hem); a low table (Fitout.soban, CABANA_TABLE_S square) at
-- its middle with soju, two glasses, a teapot and two cups, and on it a lantern (a brass base and cap round a Glow
-- core in Glass, with its CabanaLantern light, flickering); a floor cushion on each side of the table; and a K5
-- ceiling fan under the canopy (Fitout.ceilingFan, its blades turning on each client).
function Service.cabanaDressing(m, cx, cy, zGround, zCanopy)
	local Fitout, Props = sibling("Fitout"), sibling("Props")
	local half, post = Plan.CABANA / 2, D.POST
	local zTie = zGround + D.DRAPE_TIE_Z
	local zHem = zGround + D.DRAPE_HEM
	local fabric = { decor = true, CastShadow = true }
	for _, sx in { -1, 1 } do
		local x = cx + sx * (half - post / 2)
		for _, sy in { -1, 1 } do
			local y = cy + sy * (half - post - D.DRAPE_BUNCH / 2)
			local zt = zTie + D.DRAPE_TIE
			Kit.boxAt(
				m,
				"DrapeFall",
				x,
				y,
				(zt + zCanopy) / 2,
				D.DRAPE_BUNCH_T,
				D.DRAPE_BUNCH,
				zCanopy - zt,
				0,
				P.Fabric,
				fabric
			)
			Kit.boxAt(
				m,
				"DrapeTie",
				x,
				y,
				zTie + D.DRAPE_TIE / 2,
				D.DRAPE_BUNCH_T + 2 * D.COLLAR_D,
				D.DRAPE_BUNCH + 2 * D.COLLAR_D,
				D.DRAPE_TIE,
				0,
				P.Brass,
				{ decor = true }
			)
			Kit.boxAt(
				m,
				"DrapeSkirt",
				x,
				y - sy * D.DRAPE_FLARE / 2,
				(zHem + zTie) / 2,
				D.DRAPE_BUNCH_T,
				D.DRAPE_BUNCH + D.DRAPE_FLARE,
				zTie - zHem,
				0,
				P.Fabric,
				fabric
			)
		end
	end
	local h = D.CABANA_TABLE_S / 2
	local g = Fitout.soban(m, { cx - h, cy - h, cx + h, cy + h }, zGround, LAWN_TABLE)
	local z = g.zTop
	local q = h / 2
	Props.bottle(m, cx - q, cy - q, z, P.SojuGlass)
	Props.tumbler(m, cx - q, cy + q, z)
	Props.tumbler(m, cx + q, cy + q, z)
	local zp = z + D.CABANA_TEAPOT_H
	Kit.cylinder(m, "Teapot", cx, cy, z, zp, D.CABANA_TEAPOT_R, F.Onggi, PROP)
	Kit.cylinder(m, "TeapotLid", cx, cy, zp, zp + D.CABANA_TEAPOT_LID_H, D.CABANA_TEAPOT_R / 2, F.Onggi, PROP)
	Kit.boxAt(
		m,
		"TeapotSpout",
		cx + D.CABANA_TEAPOT_R,
		cy,
		(z + zp) / 2,
		D.CABANA_TEAPOT_R,
		D.CABANA_TEAPOT_R / 2,
		D.CABANA_TEAPOT_R / 2,
		0,
		F.Onggi,
		PROP
	)
	for _, s in { -1, 1 } do
		Kit.cylinder(m, "TeaCup", cx + s * q, cy, z, z + D.CABANA_CUP_H, D.CABANA_CUP_R, F.Onggi, PROP)
	end
	-- the lantern on the table's south-east quarter
	local lx, ly = cx + q, cy - q
	local l = D.CABANA_LANTERN / 2
	local zl = z + D.CABANA_LANTERN_BASE
	local zLid = zl + D.CABANA_LANTERN_H
	Kit.box(m, "LanternBase", lx - l, ly - l, z, lx + l, ly + l, zl, P.Brass, PROP)
	local c = l - D.CABANA_LANTERN_GLASS
	local core = Kit.box(m, "LanternGlow", lx - c, ly - c, zl, lx + c, ly + c, zLid, P.Glow, PROP)
	flicker(core, Kit.light(core, "CabanaLantern"))
	Kit.box(m, "LanternGlass", lx - l, ly - l, zl, lx + l, ly + l, zLid, P.Glass, PROP)
	Kit.box(m, "LanternCap", lx - l, ly - l, zLid, lx + l, ly + l, zLid + D.CABANA_LANTERN_BASE, P.Brass, PROP)
	local r = h + Plan.CHAIR_GAP + Plan.FLOOR_CUSHION / 2
	for _, f in { { 0, -1, 0 }, { 0, 1, 180 }, { -1, 0, -90 }, { 1, 0, 90 } } do
		Fitout.floorCushion(m, cx + f[1] * r, cy + f[2] * r, f[3], zGround, LAWN_CUSHION)
	end
	Fitout.ceilingFan(m, cx, cy, zCanopy, CABANA_FAN)
end

-- ---------------------------------------------------------------- portal: the drinks cart (phase 6b2)
-- the cart's finish sets: its glass-front fridges (Fitout.vitrine) and its counter stools (Furniture.stool "counter")
local CART_FRIDGE = { frame = F.CartBody, back = F.CartBody, glass = P.Glass, shelf = P.Stainless, glow = P.Glow }
local CART_STOOL = { seat = F.CartSeat, piping = F.CartBody, frame = F.CartBody, trim = F.CartTrim }

-- The centres of as many seats as fit along a0..a1 at the pitch, centred on the run (render_plan.py's pitch_row).
local function pitchRow(a0, a1, pitch)
	local n = math.floor((a1 - a0) / pitch)
	local first = (a0 + a1) / 2 - (n - 1) * pitch / 2
	local out = {}
	for i = 0, n - 1 do
		table.insert(out, first + i * pitch)
	end
	return out
end

-- The drinks cart's layout (decisions 29, 59; Plan's CART_*), shared by Service.cart and the terrace's props: zTop (the
-- counter's top) and zUnder (the top's underside); body, the counter's black body between the fridges, CART_OVERHANG
-- in from the guest (west) face and CART_TOP_OVER in from the back and the fridges' ends; fridges, a glass-front
-- fridge CART_FRIDGE_D deep at each end under the top, its back on the body ({ rect, back, soju }: the north one soju,
-- toward the portal's door, the south one makgeolli) with fridgeOpts (Fitout.vitrine's); ware, CART_WARE centres in a
-- row along the top's back half (the broth pot in the middle, tea urns either side); stools, the stool centres on
-- CART_STOOL_X at STOOL_PITCH along CART_Y; tablet, the tablet foot's centre at the counter's north end on the guest
-- edge, the grills' HOST_TABLET_STAND / 2 in from the edge and HOST_TABLET_W in from the end (as the jeongja's);
-- zPad, the top of the tablet's brass pad, CART_TABLET_PAD over the top. Plain numbers only, so the offline gates read it
-- with no Roblox types; Service.cartTabletAt gives the tablet place's CFrame from it.
function Service.cartLayout()
	local cc, o, e = Plan.CART_COUNTER, D.CART_TOP_OVER, D.CART_EDGE
	local zTop = Plan.Z_MAIN + Plan.COUNTER_Z
	local x0, x1 = cc[1] + D.CART_OVERHANG, cc[3] - o
	local y0, y1 = cc[2] + o, cc[4] - o
	local fd = D.CART_FRIDGE_D
	local xb = cc[3] - (cc[3] - cc[1]) / 4
	local ware = {}
	for _, y in spread(y0 + fd, y1 - fd, D.CART_WARE) do
		table.insert(ware, { xb, y })
	end
	local tablet = { cc[1] + e + D.HOST_TABLET_STAND / 2, cc[4] - e - D.HOST_TABLET_W }
	local zPad = zTop + D.CART_TABLET_PAD
	local stools = {}
	for _, y in pitchRow(Plan.CART_Y[1], Plan.CART_Y[2], Plan.STOOL_PITCH) do
		table.insert(stools, { Plan.CART_STOOL_X, y })
	end
	return {
		zTop = zTop,
		zUnder = zTop - D.CART_TOP_T,
		body = { x0, y0 + fd, x1, y1 - fd },
		fridges = {
			{ rect = { x0, y0, x1, y0 + fd }, back = "N", soju = false },
			{ rect = { x0, y1 - fd, x1, y1 }, back = "S", soju = true },
		},
		fridgeOpts = { shelves = D.CART_FRIDGE_SHELVES, base = D.CART_FRIDGE_BASE },
		ware = ware,
		stools = stools,
		tablet = tablet,
		zPad = zPad,
	}
end

-- The cart's tablet place's world CFrame, from its layout L (Service.cartLayout): on the pad over the tablet foot,
-- turned as the stools' sitters face (east). Service.cart builds the place there and the terrace's ware on the top
-- keeps off its footprint (Props.offTablet).
function Service.cartTabletAt(L)
	return CFrame.new(Kit.world(L.tablet[1], L.tablet[2], L.zPad)) * Kit.yaw(Plan.FACE_E)
end

-- A tea urn on plan (x, y) on the counter top z: a brass foot ring, a brass body, a black lid with a brass knob, and a
-- brass tap toward the guests (plan -x) over a dark drip tray.
local function cartUrn(m, x, y, z)
	local r = D.CART_URN_R
	local zf = z + D.CART_URN_FOOT
	Kit.cylinder(m, "UrnFoot", x, y, z, zf, r + D.COLLAR_D, F.CartTrim, PROP)
	local zb = zf + D.CART_URN_H
	Kit.cylinder(m, "Urn", x, y, zf, zb, r, F.CartTrim, PROP)
	local zl = zb + D.CART_URN_LID_H
	Kit.cylinder(m, "UrnLid", x, y, zb, zl, r - D.COLLAR_D, F.CartBody, PROP)
	local k = D.CART_URN_KNOB / 2
	Kit.box(m, "UrnKnob", x - k, y - k, zl, x + k, y + k, zl + D.CART_URN_KNOB, F.CartTrim, PROP)
	local w, zt = D.CART_TAP_W / 2, zf + D.CART_TAP_Z
	local xt = x - r - D.CART_TAP_L
	Kit.box(m, "UrnTap", xt, y - w, zt - w, x - r, y + w, zt + w, F.CartTrim, PROP)
	Kit.box(m, "UrnTapHandle", xt, y - w, zt + w, xt + 2 * w, y + w, zt + w + D.CART_URN_KNOB, F.CartBody, PROP)
	local d = D.CART_DRIP_W / 2
	Kit.box(m, "UrnDrip", xt - d / 2, y - d, z, xt + d, y + d, z + D.CART_DRIP_T, P.Grate, PROP)
end

-- The broth pot on plan (x, y) on the counter top z (decision 44's ladling): a stainless pot with a brass band under its
-- rim, full to its rim with the pale broth (a thin disc inside the rim, steaming: Props.steam), and a stainless ladle
-- leaning out of it toward the back.
local function cartPot(m, x, y, z)
	local r, zt = D.CART_POT_R, z + D.CART_POT_H
	Kit.cylinder(m, "Pot", x, y, z, zt, r, P.Stainless, PROP)
	local b = D.CART_POT_BAND
	Kit.cylinder(m, "PotBand", x, y, zt - 2 * b, zt - b, r + D.COLLAR_D, F.CartTrim, PROP)
	local zs = zt + D.CART_BROTH_T
	local broth = Kit.cylinder(m, "Broth", x, y, zt, zs, r - D.COLLAR_D, F.CartBroth, PROP)
	sibling("Props").steam(broth)
	Kit.tube(m, "Ladle", x, y, zs, x + D.CART_LADLE_L, y, zs + D.CART_LADLE_RISE, D.CART_LADLE_R, P.Stainless,
		PROP)
end

-- The terrace drinks cart (decisions 25, 29, 59; brief 23 item 2) into m, from Service.cartLayout and Plan's CART_*: a
-- 2100 pojangmacha stall. CartBody (structure, Kit.structural): the black body (Fitout.block: kick front and back, a
-- brass line under the top on the guest face) between the fridges, its brass foot rail, the black-stone top in its
-- brass edge (Runs.cartEdge); the canopy frame, two gables (Runs.cartGable) on brass shoes with brass collars, two
-- eave rails and a ridge pole (Runs.cartRails), all black; the oatmeal canopy (Runs.cartCanopy) and its valances.
-- CartFridges: the two glass-front fridges (Fitout.vitrine, the bottles are the terrace's props). CartFittings: the tea
-- urns and the broth pot, the tablet's brass pad, and the canopy's hidden warm light (Kit.Light.CartCanopy) under the
-- ridge. CartStools: the counter stools (Furniture.stool "counter") on the guest side, facing the counter. The tablet
-- place (Kit.Food.Table's TabletPlace names, docs/detail-notes/6b2/interfaces.md item 16) on the top: an Attachment at the tablet foot,
-- turned as the stools' sitters face (east), with Kit.Cart's Place, Key and Name; Build.placeSeats names its seats (its
-- stools, Kit.Cart.Home).
function Service.cart(m)
	local Fitout, Furniture = sibling("Fitout"), sibling("Furniture")
	local L = Service.cartLayout()
	local zM, cc, e = Plan.Z_MAIN, Plan.CART_COUNTER, D.CART_EDGE
	local function part(name)
		local p = Instance.new("Model")
		p.Name = name
		p.Parent = m
		return p
	end
	local body, fridges, fittings, stools = part("CartBody"), part("CartFridges"), part("CartFittings"),
		part("CartStools")
	-- the counter
	local top = Kit.box(body, "CartTop", cc[1] + e, cc[2] + e, L.zUnder, cc[3] - e, cc[4] - e, L.zTop, F.CartTop)
	run(body, "CartEdge", Runs.cartEdge(L.zTop), F.CartTrim)
	Fitout.block(body, "CartCounter", L.body, zM, L.zUnder, F.CartBody,
		{ kick = { W = true, E = true }, brass = "W", lineFinish = F.CartTrim })
	Fitout.footRail(body, L.body, "W", zM + Plan.FOOTREST_Z, F.CartTrim)
	for _, f in L.fridges do
		Fitout.vitrine(fridges, f.rect, f.back, zM, L.zUnder, CART_FRIDGE, nil, L.fridgeOpts)
	end
	-- the canopy frame on its shoes, with its collars
	for _, y in Runs.cartGableYs() do
		run(body, "CartFrame", Runs.cartGable(y), F.CartBody)
	end
	for _, q in Runs.cartRails() do
		run(body, "CartRail", Runs.cartRail(q[1], q[2]), F.CartBody)
	end
	local R, _, zRidge, xR = Runs.cartFrame()
	local h = D.CART_POST / 2
	local s = h + D.COLLAR_D
	-- the work strip holds the path agent between the counter and the east shoes (Plan.CART_STRIP's width)
	assert(R[3] - h - s - cc[3] >= 2 * Kit.Npc.AgentRadius,
		"Service.cart: the frame's shoes pinch the work strip under the path agent's width")
	local zc = zM + D.CART_COLLAR_Z
	for _, x in { R[1] + h, R[3] - h } do
		for _, y in Runs.cartGableYs() do
			Kit.box(body, "CartShoe", x - s, y - s, zM, x + s, y + s, zM + D.SABOT_H, F.CartTrim)
			Kit.box(body, "CartCollar", x - s, y - s, zc, x + s, y + s, zc + D.CART_COLLAR_H, F.CartTrim,
				{ decor = true })
		end
	end
	-- the canopy and its valances
	run(body, "CartCanopy", (Runs.cartCanopy()), F.CartCanopy)
	for _, v in Runs.cartValances() do
		Kit.box(body, "CartValance", v[1], v[2], v[3], v[4], v[5], v[6], F.CartCanopy)
	end
	Kit.structural(body)
	-- the urns, the pot, the tablet's pad and the hidden light
	for i, w in L.ware do
		if 2 * i == #L.ware + 1 then
			cartPot(fittings, w[1], w[2], L.zTop)
		else
			cartUrn(fittings, w[1], w[2], L.zTop)
		end
	end
	local t = L.tablet
	local hs, hw = D.HOST_TABLET_STAND / 2, D.HOST_TABLET_W / 2
	Kit.box(fittings, "TabletPad", t[1] - hs, t[2] - hw, L.zTop, t[1] + hs, t[2] + hw, L.zPad, F.CartTrim, PROP)
	local c = D.CARRIER_T / 2
	local zl = zRidge - h - D.CART_LIGHT_DROP
	local yl = (R[2] + R[4]) / 2
	local carrier = Kit.box(fittings, "CartLight", xR - c, yl - c, zl - c, xR + c, yl + c, zl + c, P.Invisible, PROP)
	Kit.light(carrier, "CartCanopy")
	-- the stools, and the tablet place (its seats named by Build.placeSeats once the zones it serves are built)
	Kit.tabletPlace({
		part = top,
		foot = top.CFrame:ToObjectSpace(Service.cartTabletAt(L)),
		place = Kit.Cart.Place,
		key = Kit.Cart.Key,
		name = Kit.Cart.Name,
		class = Kit.Food.Table.Class.Open,
		surface = Kit.Cart.Key,
	})
	for i, q in L.stools do
		Furniture.stool(stools, "Stool_" .. i, q[1], q[2], Plan.FACE_E, zM, zM + Plan.BAR_SEAT_Z, "counter", CART_STOOL)
	end
	return m
end

-- ---------------------------------------------------------------- the hall's water (K2)
-- One thin ripple sheet over each water channel's water (Plan.CHANNELS, inside the kerbs) into f: RIPPLE_T thick, in
-- the ripple finish at RIPPLE_TRANSPARENCY, decor, tagged Kit.Motion.RippleTag. At rest it sits half way up
-- RIPPLE_REACH, so its bob (RippleAmplitude) and tilt (RippleTilt about its long axis) keep it between the water's
-- top and RIPPLE_REACH over it; the cubes and the lanterns pierce it.
function Service.ripples(f)
	local m, flush = Kit.chunk("ChannelRipples")
	local zc = Plan.Z_MAIN - Plan.CHANNEL_DROP + D.RIPPLE_REACH / 2
	local k = D.KERB
	for _, ch in Plan.CHANNELS do
		local p = Kit.box(
			m,
			"Ripple",
			ch[1] + k,
			ch[2] + k,
			zc - D.RIPPLE_T / 2,
			ch[3] - k,
			ch[4] - k,
			zc + D.RIPPLE_T / 2,
			F.Ripple,
			{ decor = true, CastShadow = false, Transparency = D.RIPPLE_TRANSPARENCY }
		)
		p:AddTag(Kit.Motion.RippleTag)
	end
	return flush(f)
end

return Service
