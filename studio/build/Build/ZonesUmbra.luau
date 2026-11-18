--!strict
-- UMBRA's fit-out (F17, U1-U9; phase 5c2; split from Build/init): zone Lower.Umbra, built from UmbraParts. Owned by
-- the Build's owner (studio/build).
--   ZonesUmbra.zones: Common.Registry   its part of Build.ZONES; Build/init merges it
-- ModuleScript at ServerStorage.DalbitBuild.Build.ZonesUmbra. Mirror of studio/build/Build/ZonesUmbra.luau in the project
-- folder.
local Kit = require("../Kit")
local BuildNames = require("../BuildNames")
local Fitout = require("./Fitout")
local Walls = require("./Walls")
local Common = require("./Common")
local Sound = require("./Sound")
local ZonesLowerBars = require("./ZonesLowerBars")
local UmbraParts = require("./UmbraParts")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local child, F, PLATE, DOOR_SWING, MULLION_IN, inMullions, zL, FACING =
	Common.child,
	Common.F,
	Common.PLATE,
	Common.DOOR_SWING,
	Common.MULLION_IN,
	Common.inMullions,
	Common.zL,
	Common.FACING
local clubDoor = Sound.clubDoor
local lowerBars, lowerBar, booth = ZonesLowerBars.lowerBars, ZonesLowerBars.lowerBar, ZonesLowerBars.booth
local UMBRA_SEATING, UMBRA_BOOTH, bookcases, umbraDoorCasing, umbraDoorHardware, banquettes, clusterSeats, underChandelier, isCardTable, clusterSeatFinishes, umbraWalls, clubSeat, clubTable, cardTable, umbraPiano, libraryRuns, shelfGlow, glazingDetail, cofferReveals =
	UmbraParts.UMBRA_SEATING,
	UmbraParts.UMBRA_BOOTH,
	UmbraParts.bookcases,
	UmbraParts.umbraDoorCasing,
	UmbraParts.umbraDoorHardware,
	UmbraParts.banquettes,
	UmbraParts.clusterSeats,
	UmbraParts.underChandelier,
	UmbraParts.isCardTable,
	UmbraParts.clusterSeatFinishes,
	UmbraParts.umbraWalls,
	UmbraParts.clubSeat,
	UmbraParts.clubTable,
	UmbraParts.cardTable,
	UmbraParts.umbraPiano,
	UmbraParts.libraryRuns,
	UmbraParts.shelfGlow,
	UmbraParts.glazingDetail,
	UmbraParts.cofferReveals

local Zones: Common.Registry = { Lower = {} }

-- UMBRA (F17, U1-U9; phase 5c2): dense, teal and gold. The lacquered bulkhead round the room with its gold
-- reveal, the coffer beams (Plan.UMBRA_COFFERS, centre lines, UMBRA_COFFER_W wide) with their gold reveal lines
-- (cofferReveals) under the lacquered ceiling, the chandeliers (Plan.UMBRA_CHANDELIERS) and the wicker fans in the
-- coffer bays (Plan.UMBRA_FANS); the clusters (Plan.UMBRA_CLUSTERS): a small round A7 table (cluster 1's the square
-- card table) and its club chairs and sofa (clubSeat), an inlaid rug turned with the cluster under each one with a
-- chandelier; the banquette runs (A12) with their small tables and club chairs, a low back with a shelf on the
-- tinted glass, a booth-high back with a shelf and a backlit panel over each table's bay on a wall; the booths on
-- the glass (A11, UMBRA_BOOTH); the bar, gold edge and foot rail, teal stools, the lacquered back-bar with walnut
-- shelves; the potted trees (Plan.UMBRA_PLANTS) in the glazed south corners; the piano corner in the foyer
-- (umbraPiano); the library wall on the west wall (Plan.UMBRA_LIBRARY, libraryRuns) with its rolling ladder and the
-- fireplace set into it (Plan.UMBRA_FIREPLACE); the humidor on the partition (Plan.UMBRA_HUMIDOR); the gramophone's
-- console on the east glass (Plan.UMBRA_GRAMOPHONE); pilasters and sconces on the walls where nothing covers them;
-- the I10 detail on the tinted glazing (glazingDetail); the brass threshold in the HWA door's opening; the two
-- bookcase doors, each its own Model built parked open with the DoorSwing script, the HWA one with its lit shelf
-- (shelfGlow).
function Zones.Lower.Umbra(f)
	local zC = Plan.Z_LOWER_CEIL
	local iw = Plan.INT_X + Plan.INT_WALL
	local room = { iw, MULLION_IN, PLATE - MULLION_IN, Plan.PARTITION_Y }
	local zSoffit = zC - D.UMBRA_SOFFIT_DROP
	-- ceiling: bulkhead, coffer beams and their reveals, chandeliers, fans
	local m, flush = Kit.chunk("Ceiling")
	Fitout.soffit(m, room, D.UMBRA_SOFFIT_W, zSoffit, zC, F.UmbraFrame, F.UmbraGold)
	local w = Plan.UMBRA_COFFER_W / 2
	for _, c in Plan.UMBRA_COFFERS do
		if c[2] == c[4] then
			Kit.box(m, "Coffer", c[1], c[2] - w, zC - D.COFFER_D, c[3], c[2] + w, zC, F.UmbraFrame)
		else
			Kit.box(m, "Coffer", c[1] - w, c[2], zC - D.COFFER_D, c[1] + w, c[4], zC, F.UmbraFrame)
		end
	end
	cofferReveals(m, zC)
	-- the bulkhead, coffers and their reveals are ceiling architecture: structure, locked
	Kit.structural(m)
	flush(f)
	for i, c in Plan.UMBRA_CHANDELIERS do
		m, flush = Kit.chunk("Chandelier_" .. i)
		Fitout.chandelier(m, c[1], c[2], zL + D.CHANDELIER_Z, zC, F.UmbraGold, P.Crystal, P.Glow)
		flush(f)
	end
	for i, c in Plan.UMBRA_FANS do
		m, flush = Kit.chunk("Fan_" .. i)
		Fitout.ceilingFan(m, c[1], c[2], zC, { frame = F.UmbraGold, blade = F.UmbraWicker })
		flush(f)
	end
	-- clusters, each in its velvet (clusterSeatFinishes), with its rug when it has a chandelier: the rug square
	-- reaches RUG_MARGIN past the farthest seat's outer edge (dist + CLUB_CHAIR_HALF), its field in the cluster's
	-- velvet, matching its seats, its band and gold lines as every UMBRA rug's
	local rugFinish = { field = F.UmbraSeat, band = F.Upholstery, line = F.UmbraGold }
	local velvets = clusterSeatFinishes()
	for k, c in Plan.UMBRA_CLUSTERS do
		m, flush = Kit.chunk("Cluster_" .. k)
		if isCardTable(c) then
			cardTable(m, c[1], c[2])
		else
			clubTable(m, c[1], c[2])
		end
		for j, s in clusterSeats(c) do
			clubSeat(m, "ClubSeat_" .. j, s.x, s.y, s.yaw, s.n, velvets[k])
		end
		if underChandelier(c[1], c[2]) then
			local reach = 0
			for _, s in c[4] do
				reach = math.max(reach, s[2] + Plan.CLUB_CHAIR_HALF)
			end
			local rug = Instance.new("Model")
			rug.Name = "Rug"
			Fitout.rug(
				rug,
				reach + D.RUG_MARGIN,
				zL,
				{ field = velvets[k], band = rugFinish.band, line = rugFinish.line }
			)
			Fitout.place(rug, c[1], c[2], c[3])
			rug.Parent = m
		end
		flush(f)
	end
	-- banquette runs (A12, Fitout.loungeBanquette): two Seats to a table over its span, SEAT_PITCH either side of it,
	-- a plain cushion between the spans; an arm at an end where one fits clear of the spans; tufted, a throw on each
	-- Seat's back cushion, a shelf with a gold inlay on the back; on the glass low (LOUNGE_BACK_H), on a wall booth
	-- high with a backlit panel over each table's bay on the wall behind
	for i, b in banquettes() do
		m, flush = Kit.chunk("Banquette_" .. i)
		local alongX = b.facing == "N" or b.facing == "S"
		local lo, hi = alongX and b.r[1] or b.r[2], alongX and b.r[3] or b.r[4]
		local spans = {}
		for _, t in b.tables do
			table.insert(spans, { t.a - Plan.SEAT_PITCH, t.a + Plan.SEAT_PITCH })
		end
		table.sort(spans, function(p, q)
			return p[1] < q[1]
		end)
		local zBack = zL + (b.glass and D.LOUNGE_BACK_H or D.BOOTH_BACK_H)
		Fitout.loungeBanquette(m, b.r, FACING[b.facing], zL, #spans, UMBRA_SEATING, {
			backD = Plan.CLUB_BANQUETTE_BACK,
			backH = zBack - zL,
			spans = spans,
			tuft = true,
			throws = true,
			shelf = true,
			lo = spans[1][1] - lo >= D.SOFA_ARM_W and "arm" or nil,
			hi = hi - spans[#spans][2] >= D.SOFA_ARM_W and "arm" or nil,
		})
		for j, t in b.tables do
			clubTable(m, t.tableAt[1], t.tableAt[2])
			clubSeat(m, "ClubSeat_" .. j, t.chairAt[1], t.chairAt[2], FACING[b.back], 1)
		end
		if not b.glass then
			local face = ({ S = b.r[2], N = b.r[4], W = b.r[1], E = b.r[3] })[b.back]
			local out = (b.back == "N" or b.back == "E") and -1 or 1
			local z0 = zBack + D.BACKLIT_GAP
			for _, t in b.tables do
				Fitout.backlitPanel(
					m,
					alongX and "x" or "y",
					t.a - Plan.SEAT_PITCH + D.BACKLIT_GAP,
					t.a + Plan.SEAT_PITCH - D.BACKLIT_GAP,
					face,
					out,
					z0,
					z0 + D.BACKLIT_H,
					F.UmbraGold,
					F.Screen,
					P.Glow
				)
			end
		end
		flush(f)
	end
	for _, x0 in Plan.UMBRA_BOOTH_X do
		m, flush = Kit.chunk("Booth_" .. x0)
		Fitout.booth(m, inMullions(booth(x0, Plan.UMBRA_BOOTH_Y)), "S", zL, UMBRA_BOOTH)
		flush(f)
	end
	lowerBar(f, "UmbraBar", lowerBars().Umbra)
	-- potted trees: a lacquered pot UMBRA_POT square at each plant, inside the mullions where it
	-- stands on the glass, and a slim angular tree from the pot's middle, its canopy swaying
	local hp = Plan.UMBRA_POT / 2
	local pots = {}
	for i, c in Plan.UMBRA_PLANTS do
		m, flush = Kit.chunk("PottedTree_" .. i)
		local pot = inMullions({ c[1] - hp, c[2] - hp, c[1] + hp, c[2] + hp })
		table.insert(pots, pot)
		local zPot = zL + D.UMBRA_POT_H
		Kit.box(m, "Pot", pot[1], pot[2], zL, pot[3], pot[4], zPot, F.UmbraFrame)
		Fitout.tree(m, (pot[1] + pot[3]) / 2, (pot[2] + pot[4]) / 2, zPot, {
			height = D.UMBRA_TREE_H,
			trunk = D.PLANTER_TREE_TRUNK,
			stems = D.PLANTER_TREE_STEMS,
			levels = D.PLANTER_TREE_LEVELS,
			lean = D.UMBRA_TREE_LEAN,
			kink = D.UMBRA_TREE_KINK,
			branch = D.UMBRA_TREE_BRANCH,
			branchLen = D.UMBRA_TREE_BRANCH_LEN,
			taper = D.PLANTER_TREE_TAPER,
			seed = D.UMBRA_TREE_SEED + i,
			finish = P.Bark,
			collideBelow = zL + Plan.AVATAR_H,
			foliage = { finish = P.Foliage, size = D.UMBRA_FOLIAGE },
			sway = true,
		})
		flush(f)
	end
	-- the piano corner: the black lacquer baby grand with its gold casters and teal bench, a reading lamp beside the
	-- bench reaching over it, on an inlaid rug from the tail to two chair depths past the keyboard (rect, as the
	-- clusters' rugs)
	local pc = umbraPiano()
	m, flush = Kit.chunk("PianoCorner")
	local rug = Instance.new("Model")
	rug.Name = "Rug"
	local rr = pc.rug
	Fitout.rug(rug, { (rr[3] - rr[1]) / 2, (rr[4] - rr[2]) / 2 }, zL, rugFinish)
	Fitout.place(rug, (rr[1] + rr[3]) / 2, (rr[2] + rr[4]) / 2, 0)
	rug.Parent = m
	Fitout.piano(
		m,
		pc.x,
		pc.y,
		pc.yaw,
		zL,
		{ case = F.UmbraFrame, keys = P.Ceramic, trim = F.UmbraGold, seat = F.UmbraSeat, piping = F.UmbraPiping }
	)
	local l, bn = pc.lamp, pc.bench
	local lx, ly = (l[1] + l[3]) / 2, (l[2] + l[4]) / 2
	Fitout.floorLamp(
		m,
		lx,
		ly,
		zL,
		{ frame = F.UmbraFrame, trim = F.UmbraGold, shade = F.Screen },
		math.deg(math.atan2((bn[2] + bn[4]) / 2 - ly, (bn[1] + bn[3]) / 2 - lx))
	)
	flush(f)
	-- the library wall: walnut shelving from the floor to the bulkhead, UMBRA_LIBRARY_D deep, its rolling ladder parked
	-- on the run north of the fireplace (clear of the spine by cluster 5); the fireplace between the runs, its hearth
	-- UMBRA_HEARTH_D out, its stone surround, hearth and walnut mantel structure (Fitout.fireplace); the mantel's ends
	-- run into the runs' end uprights. Over each shelf bay a BookcaseSpot (5c3-28) grazing down the shelves, on a hidden
	-- carrier (CARRIER_T square, not queryable) under the bulkhead, its back on the shelves' front
	local runs = libraryRuns()
	local t = D.CARRIER_T
	for i, run in runs do
		m, flush = Kit.chunk("Library_" .. i)
		local opts = { depth = Plan.UMBRA_LIBRARY_D }
		Fitout.wallShelves(m, "y", run[1], run[2], iw, 1, zL, zSoffit, { frame = F.Bookcase, board = F.Bookcase }, {
			depth = opts.depth,
			ladder = i == #runs and { a = (run[1] + run[2]) / 2, frame = F.Bookcase, trim = F.UmbraGold } or nil,
		})
		local x = iw + opts.depth
		for _, bay in Fitout.wallShelvesLayout(run[1], run[2], zL, zSoffit, opts).bays do
			local a = (bay[1] + bay[2]) / 2
			local carrier = Kit.box(
				m,
				"BookSpot",
				x,
				a - t / 2,
				zSoffit - t,
				x + t,
				a + t / 2,
				zSoffit,
				P.Invisible,
				{ decor = true, CastShadow = false }
			)
			carrier.CanQuery = false
			Kit.light(carrier, "BookcaseSpot")
		end
		flush(f)
	end
	local fp = Plan.UMBRA_FIREPLACE
	m, flush = Kit.chunk("Fireplace")
	Fitout.fireplace(
		m,
		"y",
		fp[2],
		fp[4],
		iw,
		1,
		zL,
		{ hearth = P.BlackStone, surround = P.BlackStone, firebox = P.Hood, mantel = F.Bookcase, log = P.Bark },
		{ depth = Plan.UMBRA_LIBRARY_D, hearth = Plan.UMBRA_HEARTH_D }
	)
	flush(f)
	-- the humidor and whisky case: a lit glass vitrine on the partition, as high as the back-bar beside it
	m, flush = Kit.chunk("Humidor")
	Fitout.vitrine(
		m,
		Plan.UMBRA_HUMIDOR,
		"N",
		zL,
		zL + Plan.DOOR_H,
		{ frame = F.UmbraFrame, back = F.Bookcase, glass = P.Glass, shelf = P.Walnut, glow = P.Glow },
		"CaseGlow",
		{ shelves = D.HUMIDOR_SHELVES }
	)
	flush(f)
	-- the gramophone's record console against the east glass, inside the mullions
	local console = inMullions(Plan.UMBRA_GRAMOPHONE)
	m, flush = Kit.chunk("GramophoneConsole")
	Fitout.sideboard(
		m,
		console,
		"E",
		zL,
		zL + D.SIDEBOARD_H,
		{ body = F.UmbraFrame, top = P.BlackStone, trim = F.UmbraGold, pull = F.UmbraGold },
		{ legs = true }
	)
	flush(f)
	-- the walls: pilasters about PILASTER_STEP apart up to the bulkhead, a sconce in the middle of each
	-- bay, none where something covers the face
	m, flush = Kit.chunk("WallDetail")
	for _, face in umbraWalls() do
		local len = face.a1 - face.a0
		local n = math.max(1, math.round(len / D.PILASTER_STEP))
		local bay = len / n
		local function clear(a: number, half: number): boolean
			for _, c in face.covers do
				if a + half > c[1] and a - half < c[2] then
					return false
				end
			end
			return true
		end
		for i = 1, n do
			local a = face.a0 + (i - 1) * bay
			if face.pilasters and i > 1 and clear(a, D.PILASTER_W / 2) then
				Fitout.pilaster(m, face.axis, a, face.c, face.out, zL, zSoffit, F.UmbraFrame, F.UmbraGold)
			end
			local s = a + bay / 2
			if clear(s, D.SCONCE_W / 2) then
				Fitout.sconce(m, face.axis, s, face.c, face.out, zL + D.SCONCE_Z, F.UmbraGold, P.Glow)
			end
		end
	end
	flush(f)
	-- I10 on the tinted glazing: sills clear of what stands against the glass
	m, flush = Kit.chunk("Glazing")
	local covers = { console }
	for _, x0 in Plan.UMBRA_BOOTH_X do
		table.insert(covers, inMullions(booth(x0, Plan.UMBRA_BOOTH_Y)))
	end
	for _, b in banquettes() do
		table.insert(covers, b.r)
	end
	for _, pot in pots do
		table.insert(covers, pot)
	end
	glazingDetail(m, zSoffit, covers)
	flush(f)
	-- the threshold in the HWA bookcase door's opening through the bar-lounge wall: brass, flush with both floors, as
	-- the flush door's (structure, locked); the leaf swings over it
	local ud = Plan.UMBRA_DOOR
	m, flush = Kit.chunk("Threshold")
	Kit.box(m, "Threshold", Plan.INT_X, ud[1], zL - D.FINISH_T, iw, ud[2], zL, F.HwaTrim)
	Kit.structural(m)
	flush(f)
	for _, b in bookcases() do
		local leaf, flushLeaf = Kit.chunk(b.name)
		local back = Fitout.bookcase(leaf, b.r, b.face, zL, zL + Plan.DOOR_H, F.Bookcase, F.BookcaseInside)
		umbraDoorHardware(leaf, b)
		if b.hint then
			shelfGlow(leaf, b)
		end
		Walls.park(leaf, b.hinge[1], b.hinge[2], DOOR_SWING)
		Walls.swing(
			leaf,
			b.hinge[1],
			b.hinge[2],
			zL,
			b.width,
			DOOR_SWING,
			{ (b.r[1] + b.r[3]) / 2, (b.r[2] + b.r[4]) / 2 },
			back,
			"Bookcase"
		)
		flushLeaf(f)
		-- its UMBRA face read as a door (5c3-29): the casing on the fixed wall; and its shut face lit (item 30), a
		-- DoorFaceSpot on a hidden carrier under the bulkhead DOOR_H out into UMBRA, turned to the face's middle
		m, flush = Kit.chunk(b.name .. "Casing")
		umbraDoorCasing(m, b)
		local a = (b.a0 + b.a1) / 2
		local q = b.c + b.out * Plan.DOOR_H
		local function at(u, v, z)
			return b.axis == "x" and Kit.world(u, v, z) or Kit.world(v, u, z)
		end
		local carrier = Kit.boxAt(m, "DoorSpot", 0, 0, 0, t, t, t, 0, P.Invisible, { decor = true, CastShadow = false })
		carrier.CFrame = CFrame.lookAt(at(a, q, zSoffit - t / 2), at(a, b.c, zL + Plan.DOOR_H / 2))
		carrier.CanQuery = false
		Kit.light(carrier, "DoorFaceSpot")
		flush(f)
		if b.club then
			-- a door into ECLIPSE: MusicRooms lets the set spill into UMBRA by it while it is open (built after
			-- Systems.Sound, so the zone adds the reference, replacing a rebuilt zone's)
			clubDoor(
				child(
					child(
						assert(f.Parent, "Zones.Lower.Umbra: a zone outside its system").Parent,
						BuildNames.Sound.Folder
					),
					BuildNames.Templates.MusicRooms
				),
				b.name,
				leaf,
				"Umbra",
				{ (b.r[1] + b.r[3]) / 2, (b.r[2] + b.r[4]) / 2 }
			)
		end
	end
end

return {
	zones = Zones,
}
