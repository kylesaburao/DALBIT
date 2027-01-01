--!strict
-- The east rooms, hall furniture and H01 returns shelf. Fixed surfaces
-- supply every mount, including the two oblique islands and supper table.
-- The insert owns no moving stock, task lights or controls.
local N = require("./ResidenceNative")
local C = require("./Residence93CraftKit")
local Form = require("./Residence93Form")
local Names = require("./Residence93Names")
local Cases = require("./Residence93EastCabinets")
local Receiving = require("./Residence93Receiving").names
local P, M, Room = N.P, N.MetresPerStud, Names.Room
local offset, solid, rim, parts = C.offset, C.solid, C.rim, C.parts
local BOTH = table.freeze({ -1, 1 })
local FACE = CFrame.Angles(math.pi / 2, 0, 0)
local FLAT = CFrame.Angles(0, 0, -math.pi / 2)
local WELT = N.Kit.Detail.WELT_D * M
local BOARD = N.Kit.Detail.BOARD_T * M
local HOST = table.freeze({
	fold = "FoldedLinen",
	book = "Monograph",
	cover = "ClothCover",
	table = "LacquerTable",
	back = "FlutedBack",
	napkin = "Napkin",
	pear = "PearStem",
	door = "OvenSeal",
	dish = "GiltEdge",
	pedestal = "Pedestal",
	island = "Island",
	sofa = "Sofa",
	washer = "Washer",
	dryer = "Dryer",
	breakfast = "BreakfastSetting",
	supper = "Cover",
	centre = "Centre",
})
type Hosts = C.Hosts

local function surface(h: Hosts, p: BasePart): CFrame
	return h.cf(p) * CFrame.new(0, p.Size.Y / 2, 0)
end

-- A single folio case peeks over the rolled return tray. Pick the
-- upper, north bay by position, independent of the saved child order.
local function folio(m: Model, h: Hosts)
	local shelf = C.one(C.one(h.root, Receiving.root), Receiving.returns)
	local floors = parts(shelf, "TrayFloor")
	local selected = floors[1]
	local origin = h.cf(selected)
	for _, floor in floors do
		local delta = origin:PointToObjectSpace(h.cf(floor).Position)
		if delta.Y > N.Kit.Detail.JOINT_TOL or (math.abs(delta.Y) <= N.Kit.Detail.JOINT_TOL and delta.X > 0) then
			selected, origin = floor, h.cf(floor)
		end
	end
	local plane = surface(h, selected)
	local w, d = selected.Size.X * M * 0.72, selected.Size.Z * M * 0.73
	solid(m, "DispatchFolio", offset(plane, 0, 0.102, 0), w, d, 0.204, 0.034, P.CognacLeather)
	solid(m, "Wrap", offset(plane, 0, 0.222, 0), w + WELT, d + WELT, 0.036, 0.04, P.OatmealLinen)
	local tab = offset(plane, 0, 0.207, -d / 2 - WELT)
	solid(m, "LeatherTab", tab * FACE, 0.134, 0.058, WELT, 0.019, P.CognacLeather)
	solid(m, "Clasp", offset(tab, 0, -0.005, -WELT) * FACE, 0.066, 0.023, WELT, 0.0115, P.Brass)
end

local function linen(m: Model, h: Hosts, laundry: Instance)
	local stack = parts(laundry, HOST.fold)
	table.sort(stack, function(a, b)
		return a.Position.Y < b.Position.Y
	end)
	local high = stack[#stack]
	local width = high.Size.X * M
	local height = (h.cf(high).Position.Y - h.cf(stack[1]).Position.Y + high.Size.Y) * M
	local top = surface(h, high)
	local centre = offset(top, 0, WELT / 2, 0)
	solid(m, "Sash", centre, width + 2 * WELT, 0.156, WELT, WELT, P.TealVelvet)
	for _, side in BOTH do
		local drop = offset(top, side * (width + WELT) / 2, -height / 2, 0)
		solid(m, "BandEnd", drop, WELT, 0.156, height, WELT / 2, P.TealVelvet)
		local bow = top * CFrame.Angles(0, math.rad(side * 12), math.rad(side * 16))
		rim(m, "SilkLoop", offset(bow, side * 0.094, 0.043, 0) * FACE, 0.192, 0.063, 0.102, 0.0315, WELT, P.TealVelvet)
	end
	solid(m, "Knot", offset(top, 0, 0.047, 0), 0.087, 0.175, 0.07, 0.0435, P.OatmealLinen)
end

-- The door hinge and opposed grip land on the steel cheeks, outside
-- the entire bezel. The drum, dial, display and fascia stay clear.
local function appliance(m: Model, h: Hosts, machine: Instance)
	local door = C.part(machine, "Bezel")
	local case = C.part(machine, "Housing")
	local body = h.cf(case) * FACE:Inverse()
	local y = body:PointToObjectSpace(h.cf(door).Position).Y * M
	local edge = door.Size.Z * M / 2
	local side = (edge + case.Size.X * M / 2) / 2
	local front = offset(body, 0, y, -case.Size.Y * M / 2)
	local saddle = offset(front, -side, 0, -0.013)
	solid(m, "Saddle", saddle * FACE, 0.067, 0.197, 0.026, 0.032, P.Fin)
	solid(m, "Pivot", offset(front, -side, 0, -0.041), 0.03, 0.03, 0.164, 0.015, P.Stainless)
	rim(m, "DrumGrip", offset(front, side, 0, -0.025) * FACE, 0.072, 0.233, 0.05, 0.036, 0.017, P.Fin)
end

-- A low raised panel with mitred colour changes. Its curved field and
-- outer quirk meet on one section. The projection stays under the slab.
local function panel(m: Model, face: CFrame, w: number, d: number, finish: N.Finish)
	local corner = d / 4
	local recess = WELT * 2
	local cf = offset(face, 0, 0, -WELT / 2) * FACE
	rim(m, "Quirk", cf, w, d, WELT, corner, WELT, P.Fin)
	rim(m, "Filet", offset(cf, 0, -WELT / 2, 0), w - recess, d - recess, WELT * 2, corner - WELT, WELT, P.Brass)
	solid(m, "Veneer", cf, w - 2 * recess, d - 2 * recess, WELT, corner - recess, finish)
end

local function prep(m: Model, h: Hosts, block: Instance)
	local grain = C.part(block, "EndGrain")
	local size = grain.Size * M
	for _, sign in BOTH do
		local plane = h.cf(grain) * CFrame.Angles(0, if sign > 0 then math.pi else 0, 0)
		panel(m, offset(plane, 0, 0, -size.Z / 2), size.X - 9 * BOARD, size.Y - 3 * BOARD, P.Walnut)
	end

	-- One trimmed stalk, with the loose rings still on the free half of
	-- the chopping board, opposite the knife and its handle.
	local board = C.part(block, "Board")
	local mat = offset(surface(h, board), board.Size.X * M / 6, 0, 0) * CFrame.Angles(0, math.rad(-13), 0)
	local diameter = 0.079
	for i, finish in { P.Greens, P.Lawn } do
		local length = 0.328
		local stem = offset(mat, 0, diameter / 2, (i - 1) * length - 0.26)
		solid(m, "Scallion", stem * FACE, diameter, diameter, length, diameter / 2, finish)
	end
	for i, x in { 0.018, -0.074, 0.102, 0, -0.121 } do
		local p = offset(mat, x, 0.013, 0.291 + 0.051 * (i - 1))
		rim(m, "Slice", p, diameter, diameter, 0.026, diameter / 2, 0.019, P.Greens)
	end
end

local function kitchen(m: Model, h: Hosts, cook: Instance)
	local island = C.one(cook, HOST.island)
	local back = C.part(island, "Back")
	local size = back.Size * M
	local bay = size.X / 3
	for i = -1, 1 do
		panel(m, offset(h.cf(back), i * bay, 0, -size.Z / 2), bay - 2 * BOARD, size.Y - 3 * BOARD, P.Oak)
	end
	for _, door in parts(C.one(cook, "SteamOvens"), HOST.door) do
		local d = door.Size * M
		local line = offset(h.cf(door), 0, -d.Y / 2 - WELT / 2, 0)
		rim(m, "SteamBead", line, d.X, d.Z, WELT, d.Z / 10, WELT, P.Stainless)
	end
end

-- The plate box sits on unused stone between the task lamp and the
-- first stack. Showing platters upright keeps the front edge clear.
local function pantry(m: Model, h: Hosts, room: Instance)
	local top = C.part(C.one(room, Cases.Stock.China), Cases.coat.top)
	local plane = surface(h, top)
	local lamp = C.part(C.one(room, "Lantern"), "Shade")
	local low = plane:PointToObjectSpace(h.cf(lamp).Position).X + lamp.Size.Z / 2
	local high = math.huge
	for _, p in parts(room, HOST.dish) do
		high = math.min(high, plane:PointToObjectSpace(h.cf(p).Position).X - p.Size.Z / 2)
	end
	local width = 0.581
	assert((high - low) * M > width, "Pantry platter clearance")
	local base = offset(plane, (low + high) * M / 2, 0, 0)
	solid(m, "PlateBox", offset(base, 0, 0.028, 0), width, 0.261, 0.056, 0.039, P.Walnut)
	for i, finish in { P.Celadon, P.Ceramic, P.Oak } do
		local r = 0.137 + i * 0.039
		local centre = offset(base, 0, 0.056 + r, (i - 2) * 0.042)
		solid(m, "Platter", centre * FACE, 2 * r, 2 * r, 0.024, r, finish)
		rim(m, "RolledRim", offset(centre, 0, 0, -0.021) * FACE, 2 * r, 2 * r, 0.018, r, WELT, finish)
	end
	for _, s in BOTH do
		solid(m, "PlateStop", offset(base, s * 0.103, 0.134, 0.07), 0.032, 0.032, 0.156, 0.016, P.Brass)
		solid(m, "PlateToe", offset(base, s * 0.094, 0.08, -0.088), 0.032, 0.032, 0.048, 0.016, P.Brass)
	end
end

-- A cuff below the existing dinner clasp and a contrasting fold on the
-- breakfast linen. Turn the head places with their long edge.
local function napkins(m: Model, h: Hosts, set: Instance, cloth: N.Finish)
	for _, p in parts(set, HOST.napkin) do
		local size = p.Size * M
		local across = math.min(size.X, size.Z)
		local along = math.max(size.X, size.Z)
		local plane = surface(h, p) * CFrame.Angles(0, if size.X > size.Z then math.pi / 2 else 0, 0)
		local width = across * 0.9
		local crease = offset(plane, 0, WELT / 2, along * 0.304)
		solid(m, "Cuff", crease, width, along / 4, WELT, WELT, cloth)
		solid(m, "Stitch", offset(crease, 0, WELT * 0.75, -along * 0.07), width * 0.92, WELT, WELT / 2, WELT / 2, P.Fin)
	end
end

local function breakfast(m: Model, h: Hosts, everyday: Instance)
	local place = C.one(everyday, "Breakfast")
	napkins(m, h, place, P.TealVelvet)
	local bowl = h.cf(C.part(place, "FruitBowl")) * FLAT
	for _, stalk in parts(place, HOST.pear) do
		local pos = bowl:PointToObjectSpace(h.cf(stalk).Position)
		local angle = math.atan2(-pos.Z, pos.X) + math.rad(37)
		local leaf = bowl * CFrame.new(pos) * CFrame.Angles(0, angle, math.rad(21))
		solid(m, "PearLeaf", offset(leaf, 0.04, 0, 0), 0.091, 0.042, 0.008, 0.021, P.Lawn)
	end
	-- A circular gauge may be a cylinder or a rounded die. Reference
	-- the machine front so both shapes use the same facing.
	local body = h.cf(C.part(everyday, "Espresso"))
	for _, dial in parts(everyday, "Pressure") do
		local r = dial.Size.Z * M / 2
		local face = body * CFrame.new(body:PointToObjectSpace(h.cf(dial).Position)) * FACE
		local depth = math.min(dial.Size.X, dial.Size.Y) * M
		rim(m, "GaugeSurround", offset(face, 0, -(depth + WELT) / 2, 0), 2 * r, 2 * r, WELT, r, WELT / 2, P.Brass)
	end
end

-- Fluted backs face away from the occupants, on the local +Y side
-- of each upright panel. Keep the centre channel and reveal exposed.
local function upholstery(m: Model, h: Hosts, sofa: Instance)
	for _, p in parts(sofa, HOST.back) do
		local size = p.Size * M
		local face = offset(surface(h, p), 0, WELT / 2, 0)
		local finish = if p.Color == P.OatmealLinen[2] then P.CognacLeather else P.OatmealLinen
		rim(m, "PipedBack", face, size.X - 3 * WELT, size.Z - 3 * WELT, WELT, 0.084, WELT, finish)
	end
end

local function bookClasp(m: Model, h: Hosts, desk: Instance)
	local highest: BasePart? = nil
	for _, item in desk:GetChildren() do
		if item.Name == HOST.book then
			for _, board in parts(item, HOST.cover) do
				if highest == nil or board.Position.Y > highest.Position.Y then
					highest = board
				end
			end
		end
	end
	if highest ~= nil then
		local cf = surface(h, highest)
		local tab = offset(cf, highest.Size.X * M * 0.28, WELT / 2, 0)
		solid(m, "BookWrap", tab, 0.043, highest.Size.Z * M, WELT, 0.01, P.TealVelvet)
		rim(m, "BlindStamp", offset(cf, -0.029, WELT / 4, 0), 0.102, 0.102, WELT / 2, 0.051, WELT / 2, P.Brass)
	end
end

-- The tasting table has a task lamp at one end. Place the squat
-- aerator opposite it, leaving the bottle and two glasses in reach.
local function aerator(m: Model, h: Hosts, tasting: Instance)
	local tableTop = C.part(C.one(tasting, HOST.table), HOST.centre)
	local p = offset(surface(h, tableTop), 0, 0, tableTop.Size.Z * M * 0.28)
	solid(m, "Salver", offset(p, 0, 0.012, 0), 0.44, 0.44, 0.024, 0.22, P.Lacquer)
	rim(m, "Gallery", offset(p, 0, 0.032, 0), 0.44, 0.44, 0.016, 0.22, 0.013, P.Brass)
	-- Cut the bulb and throat as one hollow vessel. Work in radii at
	-- the origin to keep the wall and flat foot substantial during CSG.
	local mould = Instance.new("Model")
	local scale, rise = 0.158, 2.7
	local function turn(low: number, high: number, r: number)
		local cf = CFrame.new(0, (low + high) / (2 * M), 0)
		return solid(mould, "Blank", cf, r * 2, r * 2, high - low, r, P.Crystal)
	end
	local function orb(r: number)
		local centre = 1.02
		local sphere = turn(centre - r, centre + r, r)
		assert(sphere:IsA("Part"), "Decanter blank")
		sphere.Shape = Enum.PartType.Ball
		sphere.CFrame = CFrame.new(0, centre / M, 0)
		return sphere
	end
	local vessel = Form.combine(
		m,
		"Decanter",
		{ orb(1), turn(0, 0.13, 0.68), turn(1.92, rise, 0.35) },
		{ orb(0.94), turn(1.85, rise + 0.1, 0.283) },
		P.Crystal,
		C.DECOR
	)
	mould:Destroy()
	vessel.CanQuery = false
	vessel.Size *= scale
	vessel.CFrame = offset(p, 0, 0.024 + rise * scale / 2, 0)
	rim(m, "PourLip", offset(p, 0, 0.024 + rise * scale + 0.009, 0), 0.126, 0.126, 0.018, 0.063, 0.02, P.Brass)
end

-- A short stem returns its tip so branches, buds and paired falls
-- share a real junction regardless of the bearing of the support.
local function stem(m: Model, start: CFrame, span: number, r: number, finish: N.Finish): CFrame
	solid(m, "CutStem", offset(start, 0, span / 2, 0), 2 * r, 2 * r, span, r, finish)
	return offset(start, 0, span, 0)
end

-- A shallow spray in the existing bored mouth. Align the long
-- branch with the runner so diners can still see their neighbours.
local function supper(m: Model, h: Hosts, desk: Instance)
	for _, base in parts(desk, HOST.pedestal) do
		local size = base.Size * M
		local collar = offset(h.cf(base), 0, BOARD - size.Y / 2, 0)
		rim(m, "PedestalShoe", collar, size.X + 2 * WELT, size.Z + 2 * WELT, BOARD * 2, 0.21, WELT, P.Brass)
	end
	for _, place in desk:GetChildren() do
		if place.Name == HOST.supper then
			napkins(m, h, place, P.OatmealLinen)
		end
	end
	local mouth = C.part(C.one(desk, "MoonJar"), "Mouth")
	local run = h.cf(C.part(desk, "Runner"))
	local centre = run * CFrame.new(run:PointToObjectSpace(h.cf(mouth).Position))
	local fork = stem(m, offset(centre, 0, -0.24, 0), 0.255, 0.009, P.Bark)
	for i, bend in { 68, -46, -74 } do
		local branch = fork * CFrame.Angles(0, math.rad(12 * (i - 2)), math.rad(bend))
		local length = if i == 1 then 0.45 else 0.19
		local tip = stem(m, branch, length, 0.007, P.Bark)
		for j = 0, 2 do
			local knot = offset(tip, 0, -j * length * 0.31, 0)
			local turn = knot * CFrame.Angles(0, math.rad(98 * j), math.rad(-bend * 0.84))
			local bud = stem(m, turn, 0.062, 0.004, P.Bark)
			local cap = solid(m, "PlumBud", bud, 0.036, 0.036, 0.036, 0.018, P.Ceramic)
			assert(cap:IsA("Part"), "Plum bud")
			cap.Shape = Enum.PartType.Ball
			solid(m, "Sepal", offset(turn, 0.025, 0.024, 0), 0.066, 0.026, 0.01, 0.013, P.Greens)
		end
	end
end

-- The white standards stand above darker falls on a fan of low blades.
-- Reuse each capsule profile at the scale of its hummock.
local function iris(m: Model, root: CFrame, height: number)
	local calyx = stem(m, root, height, 0.009, P.Greens)
	for i = -2, 2 do
		local tilt = math.rad(17 * i)
		local blade = root * CFrame.Angles(0, math.rad(39 * i), tilt)
		local span = height * (0.94 - math.abs(i) * 0.127)
		solid(
			m,
			"SwordLeaf",
			offset(blade, 0, span / 2, 0) * FLAT,
			span,
			span / 6,
			WELT,
			span / 12,
			if i == 0 then P.Greens else P.Foliage
		)
	end
	for i = 0, 2 do
		local face = calyx * CFrame.Angles(0, math.rad(i * 120), 0)
		local upright = face * CFrame.Angles(0, 0, math.rad(64))
		local lip = face * CFrame.Angles(0, 0, math.rad(-23))
		solid(m, "Standard", offset(upright, 0.049, 0, 0), 0.118, 0.064, 0.02, 0.032, P.Ceramic)
		solid(m, "Fall", offset(lip, 0.063, 0, 0), 0.147, 0.066, 0.018, 0.033, P.RoyalVelvet)
	end
end

local function garden(m: Model, h: Hosts, room: Instance)
	local tray = C.one(room, "ReflectingTray")
	local pool = h.cf(C.part(tray, "StillWater"))
	-- The three eastern islets are free of the pine and recessed wells.
	-- Leave the submerged shingle and full stepping line exposed.
	local islands = parts(tray, HOST.island)
	table.sort(islands, function(a, b)
		return pool:PointToObjectSpace(h.cf(a).Position).X > pool:PointToObjectSpace(h.cf(b).Position).X
	end)
	for i = 1, 3 do
		local island = islands[i]
		local root = offset(surface(h, island), 0, -WELT, 0)
		iris(m, root, 0.269 + island.Size.X * M / 6)
	end
	local link = parts(C.one(room, "LinkGarden"), HOST.centre)
	table.sort(link, function(a, b)
		return a.Position.Y > b.Position.Y
	end)
	local bank = link[1]
	local size = bank.Size * M
	local plane = surface(h, bank)
	iris(m, offset(plane, size.X * 0.245, -WELT, size.Z * 0.168), 0.46)
	iris(m, offset(plane, size.X * 0.315, -WELT, size.Z * 0.132), 0.317)
end

-- These are the same double-bay cases throughout the household.
-- The fixed brass nosing stays on the front edge of the cap, above
-- both tracks. A wardrobe has its own lighting and cap detail.
local STOCK: { [string]: boolean } = table.freeze({
	[Cases.Stock.China] = true,
	[Cases.Stock.Supply] = true,
	[Cases.Stock.Glass] = true,
	[Cases.Stock.Towels] = true,
	[Cases.Stock.Tea] = true,
	[Cases.Stock.Wine] = true,
	[Cases.Stock.Spices] = true,
	[Cases.Stock.Chilled] = true,
})

local function dress(m: Model, h: Hosts, source: Instance)
	for _, item in source:GetChildren() do
		if STOCK[item.Name] and item:IsA("Model") then
			local cap = C.part(item, Cases.coat.top)
			local d = cap.Size * M
			local face = offset(h.cf(cap), 0, 0, -d.Z / 2) * FLAT
			solid(m, "CapBead", face, 2 * WELT, 2 * WELT, d.X - 3 * BOARD, WELT, P.Brass)
		elseif item.Name == HOST.sofa then
			upholstery(m, h, item)
		elseif item.Name == HOST.table then
			bookClasp(m, h, item)
		end
	end
end

local function hall(parent: Instance, h: Hosts, source: Instance)
	local m = N.model(parent, source.Name)
	local laundry = C.one(source, Room.Laundry)
	linen(m, h, laundry)
	for _, machine in laundry:GetChildren() do
		if machine.Name == HOST.dryer or machine.Name == HOST.washer then
			appliance(m, h, machine)
		end
	end
	aerator(m, h, C.one(source, Room.Tasting))
	for _, room in
		{
			"ArrivalReading",
			"LaundryLounge",
			Room.Laundry,
			"NorthWalk",
			Room.Wine,
			Room.Tasting,
			Room.MorningBooth,
			"CeramicWalk",
		}
	do
		dress(m, h, C.one(source, room))
	end
end

local function household(parent: Instance, h: Hosts, source: Instance)
	local m = N.model(parent, source.Name)
	local daily = C.one(source, Room.Kitchen)
	prep(m, h, C.one(C.one(source, Room.Prep), "PrepBlock"))
	kitchen(m, h, daily)
	pantry(m, h, C.one(source, Room.Pantry))
	for _, setting in C.one(daily, HOST.island):GetChildren() do
		if setting.Name == HOST.breakfast then
			napkins(m, h, setting, P.OatmealLinen)
		end
	end
	for _, room in { Room.Prep, Room.Kitchen, "Larder", Room.Pantry } do
		dress(m, h, C.one(source, room))
	end
end

local function social(parent: Instance, h: Hosts, source: Instance)
	local m = N.model(parent, source.Name)
	local salon = C.one(source, Room.Salon)
	local dining = C.one(source, Room.Dining)
	local daily = C.one(source, Room.Everyday)
	breakfast(m, h, daily)
	supper(m, h, C.one(dining, "SupperForTwelve"))
	for _, group in { daily, salon, C.one(salon, "QuieterEdge"), dining } do
		dress(m, h, group)
	end
end

local function build(parent: Instance, h: Hosts)
	local east = C.one(h.fitout, "East")
	folio(N.model(parent, Receiving.returns), h)
	hall(parent, h, C.one(east, "HallCorners"))
	household(parent, h, C.one(east, "CookAndServe"))
	social(parent, h, C.one(east, "EastRooms"))
	local room = C.one(C.one(east, "Conservatory"), Room.Garden)
	local m = N.model(parent, room.Name)
	garden(m, h, room)
	dress(m, h, room)
end

return table.freeze({ build = build })
