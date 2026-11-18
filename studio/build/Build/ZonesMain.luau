--!strict
-- The main floor's fit-out zones (split from Build/init): Main (Hall, Lounge, Dining, Kitchen, Water), EastWing
-- (Dining) and Portal (Terrace, Lawn, Garden). Owned by the Build's owner (studio/build).
--   ZonesMain.zones: Common.Registry   its part of Build.ZONES; Build/init merges it
--   ZonesMain.kitchenLayout()          the kitchen's layout, which its props read
-- ModuleScript at ServerStorage.DalbitBuild.Build.ZonesMain. Mirror of studio/build/Build/ZonesMain.luau in the project
-- folder.
local Kit = require("../Kit")
local Dining = require("./Dining")
local Fitout = require("./Fitout")
local Hall = require("./Hall")
local HallLights = require("./HallLights")
local Raft = require("./Raft")
local Service = require("./Service")
local Common = require("./Common")
local Systems = require("./Systems")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, PLATE, rect, Tables = Common.F, Common.PLATE, Common.rect, Common.Tables
local terraceGrill, cabana = Systems.terraceGrill, Systems.cabana

local Zones: Common.Registry = { Main = {}, EastWing = {}, Portal = {} }

-- The host desk's rect and top, against the core east of the core door.
local function hostDesk()
	return rect(Plan.HOST_DESK), Plan.Z_MAIN + Plan.COUNTER_Z
end

-- The DJ's plinth top, and the console's rect and top on it.
local function djConsole()
	local zP = Plan.Z_MAIN + Plan.DJ_PLINTH
	return zP, rect(Plan.DJ_CONSOLE), zP + Plan.COUNTER_Z
end

-- Entrance hall: host desk and wordmarks, DJ monolith, walkable water channels with their
-- stone cubes, standing tables; then phase 5c3's hall and host side (Build/Hall: the waiting
-- lounge, meat fridge, coffee bar, living and wine walls, head planters, vase plinths, seokdeung,
-- the hanji field with the moon, the hanji lantern).
function Zones.Main.Hall(f)
	local zM = Plan.Z_MAIN
	-- host desk against the core east of the core door, brass line and wordmark on its front
	local desk, flushDesk = Kit.chunk("HostDesk")
	local hd, zDesk = hostDesk()
	Fitout.block(desk, "Desk", hd, zM, zDesk, P.BlackStone, { kick = { S = true, W = true, E = true }, brass = "S" })
	Fitout.wordmark(desk, "Wordmark", (hd[1] + hd[3]) / 2, hd[2], zM + D.WORDMARK_DESK_Z, -1)
	flushDesk(f)
	-- the core's wordmark, on its south face west of the core door
	local mark, flushMark = Kit.chunk("CoreWordmark")
	local w = Plan.WORDMARK
	Fitout.wordmark(mark, "Wordmark", (w[1] + w[3]) / 2, Plan.CORE[2], zM + D.WORDMARK_CORE_Z, -1)
	flushMark(f)
	-- DJ: console on a plinth that also carries the DJ's spot behind it, brass line on its
	-- hall face; a speaker slab standing on the floor at each side
	local dj, flushDj = Kit.chunk("DjBooth")
	local zP, console, zConsole = djConsole()
	local b = Plan.DJ_BASE
	-- the plinth is a raised floor: structure, locked; the console and speakers are not
	Kit.structural(Kit.box(dj, "Plinth", b[1], b[2], zM, b[3], b[4], zP, P.BlackStone))
	Fitout.block(
		dj,
		"Console",
		console,
		zP,
		zConsole,
		P.BlackStone,
		{ kick = { S = true, N = true, W = true, E = true }, brass = "N" }
	)
	for _, s in Plan.DJ_SPEAKERS do
		Kit.box(dj, "Speaker", s[1], s[2], zM, s[3], s[4], zM + Plan.SPEAKER_H, P.Hood)
	end
	flushDj(f)
	-- water channels: the floor's tiles and the slab stop round them (Systems.Main, Structure)
	local zWater = zM - Plan.CHANNEL_DROP
	for _, ch in Plan.CHANNELS do
		local m, flush = Kit.chunk("WaterChannel_" .. ch[1])
		local cubes = {}
		for _, c in Plan.CHANNEL_CUBES do
			if c[1] >= ch[1] and c[3] <= ch[3] then
				table.insert(cubes, c)
			end
		end
		-- the channel sits in the slab's recess: structure, locked, its cubes included
		Kit.structural(Fitout.channel(m, rect(ch), zM, zWater, zWater - D.BASIN_D, cubes))
		flush(f)
	end
	for _, sx in Plan.STAND_X do
		for _, sy in Plan.STAND_Y do
			local m, flush = Kit.chunk("StandingTable_" .. sx .. "_" .. sy)
			Fitout.standingTable(m, sx, sy, zM)
			flush(f)
		end
	end
	Hall.build(f)
	HallLights.build(f)
end

-- Lounge: a group of facing low sofas across an oak table with a lamp on a rug, at each of
-- Plan.LOUNGE_Y (one: the restroom block stands where the north group was), and the bare tree on
-- its plinth north of it.
function Zones.Main.Lounge(f)
	local zM = Plan.Z_MAIN
	local backs = { "W", "E" } -- each sofa's back on the group's outer side
	local tx = Plan.LOUNGE_TABLE_X
	for _, ty in Plan.LOUNGE_Y do
		local m, flush = Kit.chunk("LoungeGroup_" .. ty)
		local h = Plan.LOUNGE_SOFA_HALF
		for i, sx in Plan.LOUNGE_SOFA_X do
			local sofa = Instance.new("Model")
			sofa.Name = "Sofa_" .. backs[i]
			Fitout.sofa(
				sofa,
				{ sx[1], ty - h, sx[2], ty + h },
				backs[i],
				zM,
				zM + Plan.SEAT_Z,
				zM + Plan.LOUNGE_SOFA_H,
				F.MainSeat
			)
			sofa.Parent = m
		end
		local th = Plan.LOUNGE_TABLE_HALF
		local zTable = zM + Plan.LOUNGE_TABLE_H
		Fitout.loungeTable(m, { tx[1], ty - th, tx[2], ty + th }, zM, zTable)
		Fitout.lamp(m, (tx[1] + tx[2]) / 2, ty + th - D.LAMP_INSET, zTable)
		-- the rug under the whole group, as the waiting lounge's (Build/Hall)
		local sx = Plan.LOUNGE_SOFA_X
		local rug = Instance.new("Model")
		rug.Name = "Rug"
		Fitout.rug(rug, (sx[#sx][2] - sx[1][1]) / 2, zM, { field = F.MainSeat, band = F.Upholstery, line = F.RugLine })
		Fitout.place(rug, (sx[1][1] + sx[#sx][2]) / 2, ty, 0)
		rug.Parent = m
		flush(f)
	end
	local m, flush = Kit.chunk("LoungeTree")
	local c, h = Plan.LOUNGE_TREE, Plan.LOUNGE_PLINTH / 2
	local zTop = zM + D.TREE_PLINTH_H
	Kit.box(m, "Plinth", c[1] - h, c[2] - h, zM, c[1] + h, c[2] + h, zTop, P.BlackStone)
	Fitout.tree(m, c[1], c[2], zTop, {
		height = D.TREE_H,
		trunk = D.TREE_TRUNK,
		stems = D.TREE_STEMS,
		levels = D.TREE_LEVELS,
		lean = D.TREE_LEAN,
		kink = D.TREE_KINK,
		branch = D.TREE_BRANCH,
		branchLen = D.TREE_BRANCH_LEN,
		taper = D.TREE_TAPER,
		seed = D.TREE_SEED,
		finish = P.Bark,
		collideBelow = zM + Plan.AVATAR_H,
	})
	flush(f)
end

-- The plan's raft cut-outs (Plan.RAFT_CUTOUTS) that lie inside raft rect r.
local function cutoutsIn(r)
	local out = {}
	for _, c in Plan.RAFT_CUTOUTS do
		if c[1] >= r[1] and c[2] >= r[2] and c[3] <= r[3] and c[4] <= r[4] then
			table.insert(out, c)
		end
	end
	return out
end

-- Oak raft over r at Z_RAFT with its cut-outs, and its lights (around the cut-outs).
local function zoneRaft(f, name, r)
	local cutouts = cutoutsIn(r)
	Raft.raft(f, "OakRaft_" .. name, r, Plan.Z_RAFT, Plan.Z_SOFFIT, cutouts)
	Raft.raftLights(f, "RaftLights_" .. name, r, Plan.Z_RAFT, D.CARRIER_T, cutouts)
end

-- Main-floor dining: the core-side and north rafts, then every dining piece west of the portal (Dining.zone):
-- the grill tables, 2-tops and booths, the north banquette, the floor-seating platform, the hall's window ledges and
-- the service stations.
function Zones.Main.Dining(f)
	zoneRaft(f, "CoreSide", Plan.CORE_RAFT)
	for i, r in Plan.NORTH_RAFTS do
		zoneRaft(f, "North" .. i, r)
	end
	Dining.zone(f, false)
end

-- East wing dining: the wing raft round C1-C3, then the wing's dining pieces (Dining.zone): the banquette on
-- the portal glass with its tables, the 2-tops down the middle, the window bar on the east glass, the station.
function Zones.EastWing.Dining(f)
	zoneRaft(f, "Wing", Plan.WING_RAFT)
	Dining.zone(f, true)
end

-- The open kitchen's layout: zTop, zWall (work tops, counter wall); xWall (the east wall's
-- inside face); clip(r) (a footprint stopped at that face and at the parked door leaf); pass;
-- line (the west counter), with cx, cy its centre and a0..a1 the run of its units, each
-- {name, b0, b1, plate, stock} (the appliance's span along the line, its plate, and on the
-- stockpot range stock = true), and bays, the fridge bays either side {a0, a1}; isl, ix, iy
-- (the island and its centre); block (the butcher block over its south half); dish, racks (the
-- dishwasher along its north edge and the rack stacks at its ends), sink, tap (the sink cut,
-- long along plan x, between the dishwasher and the island's middle, and the tap block);
-- butcher, butcherFront, zCase (the display case, the side it faces and its body's top);
-- shelves, each {rect, z0, z1}, from the lowest (the pantry); zClear (the underside of
-- anything hung over a walkway: above head height, as the lowest shelf); walkIn {y0, y1} (the
-- walk-in door's frame on the east wall, WALKIN_GAP north of the counter-wall piece) and
-- handSink {y0, y1} (between the walk-in's parked leaf and the kitchen door); printer (the
-- ticket printer on the pass); back (the upstand between the west facade and the kitchen,
-- standing inside the mullions).
local function kitchenLayout()
	local K = {}
	local zM = Plan.Z_MAIN
	K.zTop, K.zWall = zM + Plan.COUNTER_Z, zM + Plan.KITCHEN_COUNTER_H
	local k, d = Plan.KITCHEN, Plan.KITCHEN_DOOR
	local xWall = k[3] - Plan.ROOM_WALL
	K.xWall = xWall
	local leaf = { xWall - D.LEAF_T, d[2], xWall, d[2] + (d[2] - d[1]) }
	function K.clip(r)
		local x1 = math.min(r[3], xWall)
		if r[2] < leaf[4] and r[4] > leaf[2] then
			x1 = math.min(x1, leaf[1])
		end
		return { r[1], r[2], x1, r[4] }
	end
	local south = Plan.KITCHEN_SOUTH
	K.pass = K.clip(Plan.KITCHEN_PASS)
	local w = Plan.KITCHEN_WEST
	local line = { w[1], south[1][4], w[3], K.pass[2] }
	K.line = line
	-- the appliances centred along the west counter, LINE_UNIT each, from the south (the user's answer)
	local names = { "Griddle", "Range", "Range", "Griddle" }
	assert(#names == D.LINE_UNITS, "kitchenLayout: the line's units and Kit.Detail.LINE_UNITS disagree")
	local u = D.LINE_UNIT
	K.cx, K.cy = (line[1] + line[3]) / 2, (line[2] + line[4]) / 2
	K.a0, K.a1 = K.cy - #names * u / 2, K.cy + #names * u / 2
	K.units = {}
	local ranges = 0
	for i, name in names do
		local b0 = K.a0 + (i - 1) * u
		if name == "Range" then
			ranges += 1
		end
		table.insert(K.units, {
			name = name,
			b0 = b0,
			b1 = b0 + u,
			plate = Fitout.plate(line, "E", b0, b0 + u),
			stock = name == "Range" and ranges == 2, -- the second range carries the stockpots (H6)
		})
	end
	K.bays = { { line[2], K.a0 }, { K.a1, line[4] } }
	-- the island: the butcher block over its south half; along its north edge the dishwasher between
	-- two rack stacks; the sink between the dishwasher and the island's middle
	local isl = Plan.KITCHEN_ISLAND
	local ix, iy = (isl[1] + isl[3]) / 2, (isl[2] + isl[4]) / 2
	K.isl, K.ix, K.iy = isl, ix, iy
	local bi = D.BUTCHER_BLOCK_IN
	K.block = { isl[1] + bi, isl[2] + bi, isl[3] - bi, iy - bi }
	local dy1 = isl[4] - D.DISH_IN
	local dy0 = dy1 - D.DISH_D
	local rx0, rx1 = isl[1] + D.DISH_IN, isl[3] - D.DISH_IN
	K.racks = {
		{ rx0, dy1 - D.DISH_RACK_S, rx0 + D.DISH_RACK_S, dy1 },
		{ rx1 - D.DISH_RACK_S, dy1 - D.DISH_RACK_S, rx1, dy1 },
	}
	K.dish = { rx0 + D.DISH_RACK_S + D.DISH_GAP, dy0, rx1 - D.DISH_RACK_S - D.DISH_GAP, dy1 }
	local sy = (iy + dy0) / 2
	K.sink = { ix - D.SINK_L / 2, sy - D.SINK_W / 2, ix + D.SINK_L / 2, sy + D.SINK_W / 2 }
	K.tap = { K.sink[3], sy - D.TAP / 2, K.sink[3] + D.TAP, sy + D.TAP / 2 }
	K.butcher, K.butcherFront, K.zCase = rect(Plan.BUTCHER), "S", zM + D.BUTCHER_BODY_H
	K.zClear = zM + Plan.AVATAR_H + D.WALL_SHELF_CLEAR
	-- two wall shelves on the east wall's inside face, from the kitchen's south end to the door
	K.shelves = {}
	for i = 1, 2 do
		local z = K.zClear + (i - 1) * D.WALL_SHELF_STEP
		table.insert(
			K.shelves,
			{ rect = { xWall - D.WALL_SHELF_D, k[2], xWall, d[1] }, z0 = z, z1 = z + D.WALL_SHELF_T }
		)
	end
	-- the walk-in door north of the counter-wall piece, its leaf parked north of it; the hand sink
	-- centred between the leaf and the kitchen door
	local wy0 = 0
	for _, r in south do
		if r[3] >= xWall then
			wy0 = math.max(wy0, r[4])
		end
	end
	wy0 += D.WALKIN_GAP
	K.walkIn = { wy0, wy0 + D.WALKIN_W }
	local leafEnd = K.walkIn[2] + D.WALKIN_W - 2 * D.WALKIN_FRAME_W
	local hm = (leafEnd + d[1]) / 2
	K.handSink = { hm - D.HAND_SINK_W / 2, hm + D.HAND_SINK_W / 2 }
	-- the ticket printer at the pass's east end, inside the gantry's east post
	local px1 = K.pass[3] - D.GANTRY_IN - D.GANTRY_W - D.PRINTER_GAP
	local pm = (K.pass[2] + K.pass[4]) / 2
	K.printer = { px1 - D.PRINTER_W, pm - D.PRINTER_D / 2, px1, pm + D.PRINTER_D / 2 }
	local b = Plan.KITCHEN_BACK
	K.back = { b[1] + D.MULLION_D / 2, b[2], b[3], b[4] }
	return K
end

-- Open kitchen (F4, H1-H6): the kitchen raft; stainless counters on their plan footprints with
-- work tops at COUNTER_Z: the west counter as the cooking line (griddle, range, stockpot range,
-- griddle set in its top with burners, a grease lip, knob rails, knobs and doors under them,
-- fridge doors with displays either side) under a trough hood hung from the raft, the island
-- (the butcher block with its knife block over its south half; the dish pit's dishwasher, rack
-- stacks and sink over its north half) with doors on its west and east faces, the pass open to
-- north dining above its top with its heat-lamp gantry, ticket rail and printer; the glass
-- butcher case facing the hall between the KITCHEN_COUNTER_H counter-wall pieces with the meat
-- rail over the aisle behind it; a stainless upstand filling the strip between the west facade
-- and the kitchen up to KITCHEN_COUNTER_H, one part so its faces are flat (it closes the strip
-- behind the lounge sofas); on the east wall's inside face the two pantry shelves above head
-- height south of its door, the walk-in door with its strip curtain and parked leaf, and the
-- hand sink; the pot rack over the island. Where footprints overlap, the counter wall and the
-- pass keep the corners and the west counter runs between them; nothing passes the east wall's
-- inside face, and a counter that meets the wall where its door leaf is parked (Systems.Main)
-- stops at the leaf. The layout comes from kitchenLayout, shared with the kitchen's props.
function Zones.Main.Kitchen(f)
	local zM = Plan.Z_MAIN
	local K = kitchenLayout()
	local zTop, zWall = K.zTop, K.zWall
	local zKick, zUnder = zM + D.KICK_H, zTop - D.TOP_T
	local line, cx, cy = K.line, K.cx, K.cy
	zoneRaft(f, "Kitchen", Plan.KITCHEN_RAFT)
	-- cooking line: the appliances centred along the west counter, fridge doors in the bays
	-- either side
	local m, flush = Kit.chunk("WestCounter")
	local cuts = {}
	for _, unit in K.units do
		table.insert(cuts, { unit.plate, D.TOP_T })
	end
	Fitout.counter(
		m,
		"Counter",
		line,
		zM,
		zTop,
		P.Stainless,
		{ kick = { E = true }, fronts = { E = true }, cuts = cuts }
	)
	for _, unit in K.units do
		Fitout.appliance(m, unit.name, line, "E", unit.b0, unit.b1, zM, zTop)
	end
	for _, bay in K.bays do
		Fitout.doors(m, "FridgeDoor", line, "E", bay[1], bay[2], zKick, zUnder - D.SEAM_W, P.Stainless)
	end
	Service.lineFittings(m, line, K.units, K.bays, zTop, zKick, zUnder - D.SEAM_W)
	flush(f)
	-- the trough hood over the appliances, its hangers under the raft's west fascia where the
	-- hood's centreline lies west of the raft
	m, flush = Kit.chunk("TroughHood")
	local hx = math.max(cx, Plan.KITCHEN_RAFT[1] + D.FASCIA_T / 2)
	Fitout.troughHood(m, cx, cy, zTop + D.TROUGH_CLEAR, hx, Plan.Z_RAFT)
	flush(f)
	-- island: the sink in its north half with the tap block on the basin's east end
	m, flush = Kit.chunk("Island")
	local isl, sink, tap = K.isl, K.sink, K.tap
	Fitout.counter(m, "Island", isl, zM, zTop, P.Stainless, {
		kick = { S = true, N = true, W = true, E = true },
		fronts = { W = true, E = true },
		seams = { S = true, N = true },
		cuts = { { sink, D.SINK_D } },
	})
	local zSink = zTop - D.SINK_D
	Kit.box(
		m,
		"Basin",
		sink[1],
		sink[2],
		zSink,
		sink[3],
		sink[4],
		zSink + D.TOP_T,
		P.Stainless,
		{ color = Kit.tone(P.Stainless[2], -D.SINK_TONE) }
	)
	Kit.box(m, "Tap", tap[1], tap[2], zTop, tap[3], tap[4], zTop + D.TAP_H, P.Stainless)
	for _, side in { "W", "E" } do
		Fitout.doors(m, "Door", isl, side, isl[2], isl[4], zKick, zUnder - D.SEAM_W, P.Stainless)
	end
	flush(f)
	m, flush = Kit.chunk("ButcherBlock")
	Service.butcherBlock(m, K.block, zTop)
	flush(f)
	m, flush = Kit.chunk("DishPit")
	Service.dishPit(m, K.dish, K.racks, zTop)
	flush(f)
	m, flush = Kit.chunk("PotRack")
	Service.potRack(m, isl, K.zClear, Plan.Z_RAFT)
	flush(f)
	-- pass: panel seams on its dining face; the gantry, ticket rail and printer on it
	m, flush = Kit.chunk("Pass")
	Fitout.counter(m, "Pass", K.pass, zM, zTop, P.Stainless, { kick = { S = true, N = true }, seams = { N = true } })
	Service.pass(m, K.pass, zTop, K.printer)
	flush(f)
	-- butcher display facing the hall, between the counter-wall pieces; the meat rail behind it
	m, flush = Kit.chunk("ButcherDisplay")
	Fitout.displayCase(m, K.butcher, K.butcherFront, zM, K.zCase, zWall)
	flush(f)
	m, flush = Kit.chunk("MeatRail")
	Service.meatRail(m, K.butcher, K.zClear, Plan.Z_RAFT)
	flush(f)
	for _, r in Plan.KITCHEN_SOUTH do
		local c = K.clip(r)
		m, flush = Kit.chunk("CounterWall_" .. c[1])
		-- full height to zWall: structure, locked
		Kit.structural(Fitout.block(m, "CounterWall", c, zM, zWall, F.KitchenWall, { kick = { S = true, N = true } }))
		flush(f)
	end
	m, flush = Kit.chunk("BackUpstand")
	local b = K.back
	Kit.structural(Kit.box(m, "BackUpstand", b[1], b[2], zM, b[3], b[4], zWall, F.KitchenWall))
	flush(f)
	-- wall shelves on the east wall's inside face, from the kitchen's south end to the door
	m, flush = Kit.chunk("WallShelves")
	for _, s in K.shelves do
		local r = s.rect
		Kit.box(m, "WallShelf", r[1], r[2], s.z0, r[3], r[4], s.z1, P.Stainless)
	end
	flush(f)
	m, flush = Kit.chunk("WalkIn")
	Service.walkIn(m, K.xWall, K.walkIn[1], K.walkIn[2], zM, zM + D.WALKIN_H)
	flush(f)
	m, flush = Kit.chunk("HandSink")
	Service.handSink(m, K.xWall, K.handSink[1], K.handSink[2], zTop)
	flush(f)
end

-- The hall's water (K2): a ripple sheet over each channel (Service.ripples).
function Zones.Main.Water(f)
	Service.ripples(f)
end

-- Terrace: every terrace grill but the slice's (Systems.Portal); a patio heater at each of
-- Plan.HEATERS; a string of lights over each terrace grill's row from glass line to glass
-- line, its one real light over the grill (Service.lightString); and the drinks cart
-- (Service.cart, Plan's CART_*: phase 6b2).
function Zones.Portal.Terrace(f)
	for i, t in Tables.terrace() do
		if i > 1 then
			terraceGrill(f, t[2])
		end
	end
	for _, h in Plan.HEATERS do
		local m, flush = Kit.chunk("Heater_" .. h[2])
		Service.heater(m, h[1], h[2], Plan.Z_MAIN)
		flush(f)
	end
	for _, t in Tables.terrace() do
		local m, flush = Kit.chunk("LightString_" .. t[2])
		Service.lightString(m, t[2], t[1])
		flush(f)
	end
	local m, flush = Kit.chunk(Kit.Cart.Model)
	Service.cart(m)
	flush(f)
end

-- Lawn: every cabana but the slice's (Systems.Portal), and the low game table with its floor
-- cushions at Plan.GAME_TABLE.
function Zones.Portal.Lawn(f)
	for _, cy in Plan.CABANA_Y do
		if cy ~= Plan.CABANA_Y[1] then
			cabana(f, cy)
		end
	end
	local m, flush = Kit.chunk("GameTable")
	local g = Plan.GAME_TABLE
	Service.gameTable(m, g[1], g[2], Plan.Z_MAIN + Plan.LAWN_RISE)
	flush(f)
end

-- Garden (F8, F10, J4): in each planter bay a board-formed concrete trough with low grass and
-- one multi-stem angular tree (Bark stems, Foliage tips, its own seed per bay; segments that start
-- below head height collide, the rest are decor; its canopy sways), except the pine bays
-- (Plan.PINE_BAYS), which grow a pine, and the herb bay (Plan.HERB_BAY), which keeps its tree in an
-- oak-edged herb box; at each open end a row of very rich oak loungers (Service.lounger) with
-- two umbrellas in the gaps after the UMBRELLA_GAPS loungers and a long dark-stone bench, their backs
-- toward the portal's middle, facing out; on each end's balustrade a lean rail (with Kit.Room.Built up to the opening's
-- west gate post); and the telescopes (Plan.TELESCOPES; with Kit.Room.Built those outside the opening), looking out of
-- the nearer end.
function Zones.Portal.Garden(f)
	local zM = Plan.Z_MAIN
	local zRim = zM + Plan.PLANTER_H
	local zGrass = zRim - D.PLANTER_GRASS_DROP
	local collide = zM + Plan.AVATAR_H
	for i, r in Plan.PLANTER_BAYS do
		local m, flush = Kit.chunk("Planter_" .. r[2])
		Fitout.trough(m, rect(r), zM, zRim, zGrass, P.Concrete, P.Lawn)
		local x, y = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		-- PINE_BAYS and HERB_BAY are render_plan.py's 0-based bay indices: Luau's bay i is index i - 1
		if table.find(Plan.PINE_BAYS, i - 1) then
			Service.pine(m, x, y, zGrass, D.PLANTER_TREE_SEED + i, collide)
		else
			Fitout.tree(m, x, y, zGrass, {
				height = D.PLANTER_TREE_H,
				trunk = D.PLANTER_TREE_TRUNK,
				stems = D.PLANTER_TREE_STEMS,
				levels = D.PLANTER_TREE_LEVELS,
				lean = D.PLANTER_TREE_LEAN,
				kink = D.PLANTER_TREE_KINK,
				branch = D.PLANTER_TREE_BRANCH,
				branchLen = D.PLANTER_TREE_BRANCH_LEN,
				taper = D.PLANTER_TREE_TAPER,
				seed = D.PLANTER_TREE_SEED + i,
				finish = P.Bark,
				collideBelow = collide,
				foliage = { finish = P.Foliage, size = D.FOLIAGE },
				sway = true,
			})
		end
		if i - 1 == Plan.HERB_BAY then
			Service.herbs(m, rect(r), zGrass)
		end
		flush(f)
	end
	-- a row at the north end faces north (yaw 0) with its backs on the south side, and the
	-- other way round at the south end
	local function facing(row: { number })
		if (row[1] + row[2]) / 2 > PLATE / 2 then
			return "S", 0
		end
		return "N", 180
	end
	local h = Plan.LOUNGER_HALF
	local lx = Plan.LOUNGER_X
	for _, row in Plan.LOUNGER_ROWS do
		local back, yaw = facing(row)
		for _, x in lx do
			local m, flush = Kit.chunk("Lounger_" .. x .. "_" .. row[1])
			Service.lounger(
				m,
				{ x - h, row[1], x + h, row[2] },
				back,
				zM,
				zM + D.LOUNGER_Z + D.CUSHION_T,
				zM + D.LOUNGER_BACK_H,
				yaw
			)
			flush(f)
		end
		for _, g in D.UMBRELLA_GAPS do
			local ux = (lx[g] + lx[g + 1]) / 2
			local m, flush = Kit.chunk("Umbrella_" .. ux .. "_" .. row[1])
			Service.umbrella(m, ux, (row[1] + row[2]) / 2, zM)
			flush(f)
		end
	end
	-- a side table in each gap (Plan.LOUNGER_TABLE_X, at the row's middle), each its own chunk outside any lounger's
	-- Model so SeatServe finds its top for the loungers either side; an umbrella gap's pole stands through its middle
	local th = Plan.LOUNGER_TABLE_HALF
	for _, row in Plan.LOUNGER_ROWS do
		local ty = (row[1] + row[2]) / 2
		for _, tx in Plan.LOUNGER_TABLE_X do
			local m, flush = Kit.chunk("LoungerTable_" .. tx .. "_" .. row[1])
			Fitout.loungeTable(m, { tx - th, ty - th, tx + th, ty + th }, zM, zM + Plan.LOUNGE_TABLE_H, P.Oak, {
				legs = { frame = P.Oak, trim = P.Brass, joinery = P.Walnut },
			})
			flush(f)
		end
	end
	local bx = Plan.BENCH_X
	for _, row in Plan.BENCH_ROWS do
		local _, yaw = facing(row)
		local m, flush = Kit.chunk("Bench_" .. row[1])
		Fitout.bench(m, { bx[1], row[1], bx[2], row[2] }, zM, zM + Plan.SEAT_Z, yaw, P.BlackStone)
		flush(f)
	end
	-- with Kit.Room.Built, the corridor ends' opening (the user, 21.19: "Yes, drop and shorten"; Kit.Room.Gate, a
	-- frozen-Plan change on the user's word): a lean rail stops on the west gate post (Kit.Room.LeanRailEnd), one lying
	-- wholly east of it is not built, and a telescope standing inside the opening is not built
	local built, gate, railEnd = Kit.Room.Built, Kit.Room.Gate, Kit.Room.LeanRailEnd
	for _, r in Plan.LEAN_RAILS do
		if not built or r[1] < railEnd then
			local m, flush = Kit.chunk("LeanRail_" .. r[2])
			Service.leanRail(m, if built then { r[1], r[2], math.min(r[3], railEnd), r[4] } else r, zM)
			flush(f)
		end
	end
	for _, t in Plan.TELESCOPES do
		if not built or t[1] <= gate[1] or t[1] >= gate[2] then
			local m, flush = Kit.chunk("Telescope_" .. t[1] .. "_" .. t[2])
			Service.telescope(m, t[1], t[2], zM, if t[2] < PLATE / 2 then -1 else 1)
			flush(f)
		end
	end
end

return {
	zones = Zones,
	kitchenLayout = kitchenLayout,
}
