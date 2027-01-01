--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Check the installed contacts in each furniture frame, including the
-- island's oblique front. The aggregate test checks travel and circulation.
local Room = require("../Build/Residence93Names").Room
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))
local FIELD = table.freeze({
	east = "East",
	island = "Island",
	hall = "HallCorners",
	cook = "CookAndServe",
	social = "EastRooms",
	returns = "Returns",
	centre = "Centre",
	cuff = "Cuff",
	stem = "CutStem",
	flute = "FlutedBack",
	sofa = "Sofa",
	piping = "PipedBack",
})

local function household(c: Kit, source: Instance, trim: Instance, tol: number)
	local prep = c.one(c.one(source, Room.Prep), "PrepBlock")
	local grain = c.part(prep, "EndGrain")
	local daily = c.one(c.one(source, Room.Kitchen), FIELD.island)
	local back = c.part(daily, "Back")
	local shorts, fronts = 0, 0
	for _, p in c.parts(trim, "Veneer") do
		local q = grain.CFrame:PointToObjectSpace(p.Position)
		if math.abs(q.X) < tol and math.abs(q.Y) < tol then
			assert(math.abs(math.abs(q.Z) - (p.Size.Y + grain.Size.Z) / 2) < tol, "prep end")
			shorts += 1
		else
			q = back.CFrame:PointToObjectSpace(p.Position)
			assert(math.abs(q.Z + (back.Size.Z + p.Size.Y) / 2) < tol, "fixed island panel")
			assert(
				math.abs(q.X) + p.Size.X / 2 < back.Size.X / 2 and math.abs(q.Y) + p.Size.Z / 2 < back.Size.Y / 2,
				"back outline"
			)
			assert((p.CFrame.RightVector - back.CFrame.RightVector).Magnitude < tol, "island axes")
			fronts += 1
		end
	end
	assert(shorts == 2 and fronts == 3, "two island ends and three long bays")
	local board, knife = c.part(prep, "Board"), c.part(prep, "Knife")
	local blade = board.CFrame:PointToObjectSpace(knife.Position)
	for _, p in c.parts(trim, "Slice") do
		local q = board.CFrame:PointToObjectSpace(p.Position)
		local r = p.Size.Z / 2
		assert(math.abs(q.Y - (p.Size.X + board.Size.Y) / 2) < tol, "slice on cutting board")
		assert(math.abs(q.X) + r < board.Size.X / 2 and math.abs(q.Z) + r < board.Size.Z / 2, "board edge")
		assert(q.X - r > blade.X + knife.Size.X / 2, "blade clearance")
	end
	local pantry = c.one(source, Room.Pantry)
	local counter = c.part(c.one(pantry, "China"), "Counter")
	local rack = c.part(trim, "PlateBox")
	local pos = counter.CFrame:PointToObjectSpace(rack.Position)
	assert(math.abs(pos.Y - (rack.Size.Y + counter.Size.Y) / 2) < tol, "platter support")
	local lamp = c.part(c.one(pantry, "Lantern"), "Shade")
	local edge = counter.CFrame:PointToObjectSpace(lamp.Position).X + lamp.Size.Z / 2
	assert(
		pos.X - rack.Size.X / 2 > edge and math.abs(pos.Z) + rack.Size.Z / 2 < counter.Size.Z / 2,
		"pantry lamp and edge"
	)
	for _, plate in c.parts(pantry, "GiltEdge") do
		local left = counter.CFrame:PointToObjectSpace(plate.Position).X - plate.Size.Z / 2
		assert(pos.X + rack.Size.X / 2 < left, "clear of stacked plates")
	end
	assert(#c.parts(trim, FIELD.cuff) == 4, "breakfast counter")
end

local function social(c: Kit, source: Instance, trim: Instance, tol: number)
	local everyday = c.one(source, Room.Everyday)
	local machine = c.part(everyday, "Espresso").CFrame
	local surrounds = c.parts(trim, "GaugeSurround")
	for _, gauge in c.parts(everyday, "Pressure") do
		local centre = machine:PointToObjectSpace(gauge.Position)
		local depth = math.min(gauge.Size.X, gauge.Size.Y)
		local paired = false
		for i, surround in surrounds do
			local q = machine:PointToObjectSpace(surround.Position) - centre
			if math.abs(q.X) < tol and math.abs(q.Y) < tol then
				assert(math.abs(q.Z + (surround.Size.X + depth) / 2) < tol, "espresso front")
				assert((surround.CFrame.RightVector + machine.LookVector).Magnitude < tol, "bezel normal")
				table.remove(surrounds, i)
				paired = true
				break
			end
		end
		assert(paired, "unframed espresso gauge")
	end
	assert(#surrounds == 0, "unmounted gauge surround")
	local dining = c.one(c.one(source, Room.Dining), "SupperForTwelve")
	local runner = c.part(dining, "Runner")
	local lip = c.part(c.one(dining, "MoonJar"), "Mouth")
	local stalks = 0
	for _, stem in c.parts(trim, FIELD.stem) do
		local q = runner.CFrame:PointToObjectSpace(stem.Position)
		assert(math.abs(q.X) < runner.Size.X / 2 and math.abs(q.Z) < runner.Size.Z / 2, "within runner")
		if stem.Position.Y < lip.Position.Y then
			local p = lip.CFrame:PointToObjectSpace(stem.Position)
			assert(math.abs(p.Y) < tol and math.abs(p.Z) < tol and p.X + stem.Size.X / 2 > 0, "stem through mouth")
			stalks += 1
		end
	end
	assert(stalks == 1 and #c.parts(trim, "PedestalShoe") == 2, "supper table")
	assert(#c.parts(trim, FIELD.cuff) == 12 + 6, "supper and daily table")
end

local function upholstery(c: Kit, source: Instance, trim: Instance, tol: number)
	local backs = 0
	for _, model in source:GetDescendants() do
		if model.Name == FIELD.sofa then
			backs += #c.parts(model, FIELD.flute)
		end
	end
	local welts = c.parts(trim, FIELD.piping)
	assert(#welts == backs, "one piping profile per back panel")
	local sofa = c.one(c.one(source, Room.MorningBooth), FIELD.sofa)
	local n = c.parts(sofa, FIELD.flute)[1]
	for _, welt in welts do
		local q = n.CFrame:PointToObjectSpace(welt.Position)
		if math.abs(q.X) < tol and math.abs(q.Z) < tol then
			assert(math.abs(q.Y - (n.Size.Y + welt.Size.Y) / 2) < tol, "back contact")
			assert(welt.Size.X < n.Size.X and welt.Size.Z < n.Size.Z, "inside fluted panel")
			return
		end
	end
	error("morning booth backing")
end

local function planting(c: Kit, source: Instance, trim: Instance, tol: number)
	local tray = c.one(source, "ReflectingTray")
	local water = c.part(tray, "StillWater")
	local islands = c.parts(tray, FIELD.island)
	local roots = 0
	for _, stem in c.parts(trim, FIELD.stem) do
		local base = stem.Position - stem.CFrame.RightVector * (stem.Size.X / 2)
		local matched = false
		for i, island in islands do
			local pos = island.CFrame:PointToObjectSpace(base)
			if math.abs(pos.X) < tol and math.abs(pos.Z) < tol then
				assert(pos.Y < island.Size.Y / 2 and base.Y > water.Position.Y + water.Size.Y / 2, "island root")
				roots += 1
				matched = true
				table.remove(islands, i)
				break
			end
		end
		if not matched then
			local bed = c.one(source, "LinkGarden")
			local field = c.parts(bed, FIELD.centre)
			local lawn = if field[1].Position.Y > field[2].Position.Y then field[1] else field[2]
			local p = lawn.CFrame:PointToObjectSpace(base)
			assert(
				math.abs(p.X) < lawn.Size.X / 2 and math.abs(p.Z) < lawn.Size.Z / 2 and math.abs(p.Y) < lawn.Size.Y / 2,
				"link garden root"
			)
		end
	end
	assert(roots == 3 and #c.parts(trim, FIELD.stem) == 5, "rooted iris groups")
end

local function check(root: Instance, n: Native, c: Kit)
	local east = c.one(c.hosts(root).fitout, FIELD.east)
	local craft = c.one(c.one(root, "Craft"), FIELD.east)
	local tol = n.Kit.Detail.JOINT_TOL
	household(c, c.one(east, FIELD.cook), c.one(craft, FIELD.cook), tol)
	social(c, c.one(east, FIELD.social), c.one(craft, FIELD.social), tol)
	planting(c, c.one(c.one(east, "Conservatory"), Room.Garden), c.one(craft, Room.Garden), tol)
	local hall = c.one(craft, FIELD.hall)
	upholstery(c, c.one(east, FIELD.hall), hall, tol)
	local case = c.part(c.one(craft, FIELD.returns), "DispatchFolio")
	local trays = c.one(c.one(root, "ReceivingDetail"), FIELD.returns)
	local seated = false
	for _, tray in c.parts(trays, "TrayFloor") do
		local q = tray.CFrame:PointToObjectSpace(case.Position)
		if math.abs(q.X) < tol and math.abs(q.Z) < tol then
			if math.abs(q.Y - (tray.Size.Y + case.Size.Y) / 2) < tol then
				seated = true
			end
		end
	end
	assert(seated, "return shelf")
	assert(#c.parts(hall, "DrumGrip") == 4 and #c.parts(hall, "SilkLoop") == 2, "laundry fittings")
	assert(c.part(hall, "Decanter"):IsA("UnionOperation"), "hollow carafe")
	local total, unions = 0, 0
	for _, p in craft:GetDescendants() do
		if p:IsA("Model") then
			continue
		end
		assert(p:IsA("BasePart") and p.Anchored and not p.Locked and not p.CastShadow, p.Name)
		assert(not p.CanTouch and not p.CanCollide and not p.CanQuery, p.Name)
		assert(next(p:GetAttributes()) == nil and next(p:GetTags()) == nil, "fixed trim only")
		total += 1
		if p:IsA("UnionOperation") then
			unions += 1
		end
	end
	print(`PASS residence93 east craft {total} parts, {unions} unions`)
end

return table.freeze({ check = check })
