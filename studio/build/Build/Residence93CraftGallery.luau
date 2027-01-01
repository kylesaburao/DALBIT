--!strict
-- The residence's fitted metalwork and lacquer. Only the detached owner
-- receives parts. Support faces come from the finished assembly, including
-- the retained exhibition, the hall stair piers and the lanterns above.
local N = require("./ResidenceNative")
local C = require("./Residence93CraftKit")
local Form = require("./Residence93Form")
local Plan = require("./Residence93Plan")
local Cut = require("./Residence93FinishesCut")
local Survey = require("./Residence93FitoutSurvey")
local Art = require("./ResidenceArt")
local Figures = require("./ResidenceArtFiguresPlan")
local Prints = require("./ResidenceGalleryPlan")
local K, P, M = N.Kit, N.P, N.MetresPerStud
local D, ROOT = K.Detail, Survey.names
local BOTH = table.freeze({ -1, 1 })
local FACE = CFrame.Angles(math.pi / 2, 0, 0)
local UNTURN = CFrame.Angles(0, 0, -math.pi / 2)
local BACK = CFrame.Angles(0, math.pi, 0)
local LINE, GAP, EDGE = D.BRASS_LINE_D * M, D.PANELLING_REVEAL * M, D.BRASS_LINE * M
local LEAF = D.WELT_D * M / 2
local NAME = table.freeze({
	solid = "ArchitecturalInlay",
	architecture = "Architecture",
	structure = "Structure",
	primary = "PrivateRetreat",
	landing = "Cheek",
	wedge = "Stringer",
	door = "Transom",
	arch = "ArchKey",
	window = "BlindBracket",
	han = "EveningOverHan",
	hills = "InkHills",
	slip = "Fillet",
	shelf = "Shelf",
	cap = "Cap",
	stamp = "Eclipse",
	bowl = "RootBowl",
	balcony = "Balcony",
	bench = "Bench",
	stile = "Stile",
})
type Hosts = C.Hosts

-- Both custom dies preserve the outside bounds and orientation of
-- their stock. Reuse the cut geometry for all like fittings.
local function stamp(m: Model, die: BasePart, frame: CFrame, size: Vector3)
	local fitting = die:Clone()
	assert(fitting:IsA("UnionOperation"))
	fitting.Name = die.Name
	fitting.Size = size / M
	fitting.CFrame = frame * die.CFrame
	fitting.UsePartColor = true
	K.finish(fitting, P.Brass, C.DECOR)
	fitting.CanQuery = false
	fitting.Parent = m
end

-- An off-centre through cut produces a broad crescent tapering to a fine
-- thread on the uphill edge. The cutter stays inside the circumference so
-- both the complete rim and its centre survive reproportioning on each rake.
local EYE_X, EYE_Y = 0.086, 0.045
local function moonDie(): BasePart
	local stock = Instance.new("Folder")
	local disc = C.solid(stock, NAME.stamp, FACE, 1, 1, 1, 0.5, P.Brass)
	local eye = C.solid(stock, NAME.stamp, C.offset(CFrame.new(), EYE_X, EYE_Y, 0) * FACE, 0.74, 0.74, 2, 0.37, P.Fin)
	return Form.combine(stock, NAME.stamp, { disc }, { eye }, P.Brass, C.DECOR)
end

-- Face axes follow the horizontal going and the vertical rise. +Z faces
-- the observer on one cheek and -Z faces the observer on the other.
local function sky(m: Model, face: CFrame, side: number, d: number, die: BasePart)
	stamp(m, die, C.offset(face, 0, 0, side * LEAF / 2), Vector3.new(LEAF, d, d))

	local pearl = C.offset(face, d * EYE_X, d * EYE_Y, side * LEAF / 2)
	C.solid(m, "Moonstone", pearl * FACE, d * 0.61, d * 0.61, LEAF, d * 0.305, P.Celadon)
	-- The swept tails of the two clouds sit wholly on the lacquer.
	for _, sign in BOTH do
		local y = sign * d * 0.61
		local w = if sign > 0 then d * 0.64 else d * 1.62
		local x = if sign > 0 then d * 0.34 else -d * 0.48
		local cf = C.offset(face, x, y, side * LEAF / 2)
		C.solid(m, "Cloud", cf * FACE, w, d / 14, LEAF, d / 28, if sign > 0 then P.Brass else P.Celadon)
	end
end

-- Set all three margins measured perpendicular to the existing cut string.
-- The long gilt rake is parallel to its hypotenuse, inside both end stops.
local function cheek(m: Model, cf: CFrame, size: Vector3, side: number, die: BasePart)
	local shape = Cut.offset({ { 0, 0 }, { size.Z, 0 }, { size.Z, size.Y } }, EDGE)
	local w, h = shape[2][1] - shape[1][1], shape[3][2] - shape[2][2]
	local origin = C.offset(cf, side * size.X / 2, shape[1][2] - size.Y / 2, shape[1][1] - size.Z / 2)
	local field = Instance.new("WedgePart")
	field.Name = "LacquerField"
	field.Size = Vector3.new(LEAF, h, w) / M
	field.CFrame = C.offset(origin, side * LEAF / 2, h / 2, w / 2)
	K.finish(field, P.Lacquer, C.DECOR)
	field.CanQuery = false
	field.Parent = m
	local face = C.offset(origin, side * LEAF, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	local panel = C.offset(face, w / 2, h / 2, -side * LEAF / 2) * CFrame.Angles(0, 0, math.atan2(h, w))
	local rake = C.offset(panel, 0, -LINE, 0)
	C.solid(m, "Rake", rake * FACE, math.sqrt(w * w + h * h) - 4 * EDGE, LINE, LEAF, GAP, P.Brass)
	sky(m, C.offset(face, w * 0.73, h * 0.35, 0), -side, h * 0.39, die)
end

-- A plumb-cut string has its pitch on X, width on Y and depth on Z.
-- Stop the lacquer short of the wedge joints at the ends of each stone.
-- Keep the central going and every brass nosing clear. The short kick
-- plates attach to the vertical risers, wholly below the tread surfaces.
local function rakePanels(m: Model, hosts: Hosts, stair: Instance, die: BasePart)
	for _, stone in C.parts(stair, "String") do
		local s, cf = stone.Size * M, hosts.cf(stone)
		local w, h = s.X - 2 * EDGE, s.Z - 2 * LINE
		for _, side in BOTH do
			local field = C.offset(cf, 0, side * (s.Y + GAP) / 2, 0)
			C.solid(m, "StringPanel", field, w, h, GAP, h / 2, P.Lacquer)
			local crest = C.offset(field, 0, side * (GAP + LEAF) / 2, 0)
			C.rim(m, "StringBorder", crest, w - LINE, h - LINE, LEAF, (h - LINE) / 2, GAP, P.Brass)
			local face = C.offset(field, 0, side * GAP / 2, 0) * FACE
			sky(m, face, -side, h / 2, die)
			for _, hand in BOTH do
				local at = C.offset(crest, hand * (w - h) / 2, 0, 0)
				C.rim(m, "EndBoss", at, h / 3, h / 3, LEAF, h / 6, GAP, P.Brass)
				C.solid(m, "Agate", at, h / 6, h / 6, LEAF, h / 12, P.Celadon)
			end
		end
	end
	local centre = N.cf(0, 0, 0).Position
	for _, riser in C.parts(stair, "Riser") do
		local cf, s = hosts.cf(riser), riser.Size * M
		local out = -math.sign(cf:PointToObjectSpace(centre).X)
		local w, h = 3 * EDGE, s.Y - 2 * GAP
		for _, hand in BOTH do
			local z = hand * (s.Z / 2 - w / 2 - LINE)
			local at = C.offset(cf, out * (s.X + LEAF) / 2, 0, z) * CFrame.Angles(0, 0, -out * math.pi / 2)
			C.solid(m, "KickPlate", at, h, w, LEAF, h / 2, P.Brass)
			local pad = C.offset(at, 0, LEAF, hand * GAP)
			C.solid(m, "EnamelToe", pad, h - 2 * GAP, w - 3 * GAP, LEAF, (h - 2 * GAP) / 2, P.Lacquer)
		end
	end
end

local function flights(m: Model, hosts: Hosts)
	local die = moonDie()
	for _, stair in C.one(hosts.root, ROOT.steps):GetChildren() do
		if stair.Name ~= NAME.balcony then
			rakePanels(N.model(m, stair.Name .. "Flights"), hosts, stair, die)
		end
	end
	local structure = C.one(hosts.fitout, NAME.structure)
	for _, deck in structure:GetChildren() do
		for _, stair in deck:GetChildren() do
			if not stair:IsA("Model") then
				continue
			end
			local pair: { BasePart } = {}
			for _, p in stair:GetChildren() do
				if p.Name == NAME.wedge and p:IsA("WedgePart") then
					table.insert(pair, p)
				end
			end
			if #pair == 0 then
				continue
			end
			assert(#pair == 2, "Residence93CraftGallery: incomplete stair " .. stair.Name)
			local trim = N.model(m, stair.Name)
			for i, p in pair do
				local cf = hosts.cf(p)
				local side = -math.sign(cf:PointToObjectSpace(hosts.cf(pair[3 - i]).Position).X)
				-- The return stair doubles back. Both negative-X faces
				-- border the central divider and have no exposed cheek.
				if deck.Name ~= NAME.primary or side > 0 then
					cheek(trim, cf, p.Size * M, side, die)
				end
			end
		end
	end
	die:Destroy()
end

-- Two carved bosses and a long shadow joint seat directly on the exposed
-- stone at each landing. The outer face looks away from the stair centre.
local function ceremonial(m: Model, hosts: Hosts)
	local steps = C.one(hosts.root, ROOT.steps)
	local centre = N.cf(0, 0, 0).Position
	for _, stair in steps:GetChildren() do
		for _, p in stair:GetChildren() do
			if p.Name ~= NAME.landing or not p:IsA("BasePart") then
				continue
			end
			local cf, s = hosts.cf(p), p.Size * M
			local side = -math.sign(cf:PointToObjectSpace(centre).Z)
			local face = C.offset(cf, 0, 0, side * s.Z / 2)
			local w, h = s.X - 2 * EDGE, s.Y - 2 * EDGE
			local body = C.offset(face, 0, 0, side * GAP / 2)
			C.rim(m, "Recess", body * FACE, w, h, GAP, h / 2, LINE, P.Fin)
			local lip = C.offset(face, 0, 0, side * (GAP + LEAF / 2))
			C.rim(m, "Coping", lip * FACE, w - GAP, h - GAP, LEAF, (h - GAP) / 2, GAP, P.Brass)
			for _, hand in BOTH do
				local pad = C.offset(body, hand * (w - h) / 2, 0, 0)
				C.solid(m, "Boss", pad * FACE, h / 2, h / 2, GAP, h / 4, P.Fin)
				local pin = C.offset(pad, 0, 0, side * (GAP + LEAF) / 2)
				C.solid(m, "BossPin", pin * FACE, h / 4, h / 4, LEAF, h / 8, P.Brass)
			end
		end
	end
end

-- Arch keys face into the hall. The central boss stays inside the
-- existing open bezel. The two narrow wings sit on its outer margins.
local function arch(m: Model, cf: CFrame, s: Vector3)
	local side = math.sign(cf:PointToObjectSpace(N.cf(0, 0, 0).Position).Y)
	local face = C.offset(cf, 0, side * s.Y / 2, 0)
	local boss = C.offset(face, 0, side * GAP, 0)
	C.rim(m, "Knot", boss, EDGE, EDGE, LINE, EDGE / 2, GAP, P.Brass)
	C.solid(m, "Enamel", boss, LINE, LINE, LINE, LINE / 2, P.Celadon)
	for _, hand in BOTH do
		local wing = C.offset(face, hand * (s.X - EDGE) / 2, side * GAP / 2, 0)
		C.solid(m, "Wing", wing, LINE, s.Z - 2 * LINE, GAP, GAP, P.Brass)
	end
end

-- Fixed arch keys and the blind end brackets both carry their stock in
-- local X/Z. Brackets have their negative Y faces towards the interior.
local function reveals(m: Model, hosts: Hosts, walls: Instance)
	local retained = C.one(walls, "RetainedTrim")
	for _, p in retained:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == NAME.arch then
			arch(m, hosts.cf(p), p.Size * M)
		elseif p.Name == NAME.window then
			local width = p.Size.X * M - 2 * GAP
			local shoe = C.offset(hosts.cf(p), 0, -(p.Size.Y * M + LEAF) / 2, 0)
			C.rim(m, "RollerSeat", shoe, width, width, LEAF, width / 2, GAP, P.Brass)
			C.solid(m, "Spindle", shoe, width / 3, width / 3, LEAF, width / 6, P.Fin)
		end
	end
end

-- The metal escutcheon belongs to the fixed track, above the clear opening.
-- Use the sensor centre because a single pocket's beam is asymmetric.
local function shoulder(m: Model, face: CFrame, height: number, glass: boolean)
	local width = 7 * height
	local inset = height - 2 * LEAF
	local cf = C.offset(face, 0, 0, LEAF / 2)
	C.solid(m, "Shoulder", cf * FACE, width, inset, LEAF, inset / 2, P.Brass)
	local cap = C.offset(cf, 0, 0, LEAF)
	C.solid(m, "SensorBrow", cap * FACE, width - 2 * height, inset - LEAF, LEAF, (inset - LEAF) / 2, P.Fin)
	local eye = C.offset(cap, 0, 0, LEAF)
	local h = inset / 2
	C.solid(m, "Reader", eye * FACE, 2 * height, h, LEAF, h / 2, if glass then P.Celadon else P.Lacquer)
end

local function thresholds(m: Model, hosts: Hosts, walls: Instance)
	local doors = C.one(hosts.fitout, ROOT.doors)
	for _, w in Plan.walls do
		for _, d in w.doors do
			-- Keep blind seams and the plain single-leaf joinery continuous.
			if d.concealed or (d.leaves < 2 and not d.glazed) then
				continue
			end
			local sensor = C.one(doors, d.name)
			assert(sensor:IsA("Model") and sensor.PrimaryPart ~= nil, d.name)
			local cf = hosts.cf(sensor.PrimaryPart)
			local mount = N.model(m, d.name)
			for _, p in C.parts(C.one(walls, w.name), NAME.door) do
				local c = cf:ToObjectSpace(hosts.cf(p))
				if math.abs(c.Position.X) >= p.Size.X / 2 then
					continue
				end
				for _, sign in BOTH do
					local plane = cf * CFrame.new(0, c.Position.Y, sign * p.Size.Z / 2)
					shoulder(mount, if sign < 0 then plane * BACK else plane, p.Size.Y * M, d.glazed)
				end
			end
			assert(#mount:GetChildren() > 0, "Residence93CraftGallery: missing transom " .. d.name)
		end
	end
end

-- Turn two open ferrules against the top of each silk lantern. Keep the
-- full centre bore for the pendant stem and leave the luminous face below.
local function lanterns(m: Model, hosts: Hosts, detail: Instance)
	local hall = C.one(C.one(detail, ROOT.lighting), "GrandHall")
	for _, p in C.parts(hall, NAME.cap) do
		local s, cf = p.Size * M, hosts.cf(p) * UNTURN
		local cap = C.offset(cf, 0, s.X / 2, 0)
		local w = s.Y / 2
		local bore = 2 * LINE
		C.rim(m, "Crown", C.offset(cap, 0, LINE / 2, 0), w, w, LINE, w / 2, (w - bore) / 2, P.Brass)
		local neck = C.offset(cap, 0, LINE + EDGE / 2, 0)
		C.rim(m, "Neck", neck, w / 2, w / 2, EDGE, w / 4, (w / 2 - bore) / 2, P.Fin)
		local lip = C.offset(cap, 0, LINE + EDGE + GAP, 0)
		C.rim(m, "Ferrule", lip, w / 3, w / 3, LINE, w / 6, (w / 3 - bore) / 2, P.Brass)
	end
end

-- Below each monumental portrait leave the rear driver hatch untouched.
local function portrait(m: Model, hosts: Hosts, painting: Instance)
	local p = C.part(C.one(painting, "Mount"), "Shoe")
	local s = p.Size * M
	local face = C.offset(hosts.cf(p) * BACK, 0, 0, s.Z / 2)
	local w, h = s.X - 2 * s.Y, s.Y - 2 * EDGE
	local hollow = C.offset(face, 0, 0, LEAF / 2)
	C.rim(m, "PlinthReveal", hollow * FACE, w, h, LEAF, h / 2, LINE, P.Fin)
	local gilt = C.offset(hollow, 0, 0, LEAF)
	C.rim(m, "PlinthEdge", gilt * FACE, w - GAP, h - GAP, LEAF, (h - GAP) / 2, GAP, P.Brass)
	for _, sign in BOTH do
		local endAt = sign * (w - h) / 2
		local pad = C.offset(hollow, endAt, 0, 0)
		C.rim(m, "Keeper", pad * FACE, h / 2, h / 2, LEAF, h / 4, GAP, P.Brass)
		C.solid(m, "Pearl", pad * FACE, h / 4, h / 4, LEAF, h / 8, P.Celadon)
	end
	C.solid(m, "Spline", hollow * FACE, w - 2 * h, LINE, LEAF, GAP, P.Walnut)
	-- Captured ends follow the existing brass uprights. The clasp
	-- overhangs either side of the strip but remains inside its jamb.
	for _, upright in C.parts(painting, NAME.stile) do
		local post = upright.Size * M
		local stile = C.offset(hosts.cf(upright), 0, 0, -post.Z / 2)
		for _, side in BOTH do
			local y = side * (post.Y / 2 - h)
			local width = 2 * post.X
			local pad = C.offset(stile, 0, y, -LEAF / 2)
			C.solid(m, "Clasp", pad * FACE, width, h, LEAF, width / 2, P.Lacquer)
			local tie = C.offset(pad, 0, 0, -LEAF)
			C.solid(m, "Tie", tie * FACE, width / 2, h - EDGE, LEAF, width / 4, P.Brass)
		end
	end
end

-- The shelf and the wall-side felt give each seasonal paper its own
-- hanging rail, with a rolled timber edge and two projecting end buttons.
local function scrolls(m: Model, hosts: Hosts, hall: Instance)
	local centre = N.cf(0, 0, 0).Position
	for _, p in C.parts(hall, "Felt") do
		local s, cf = p.Size * M, hosts.cf(p)
		local out = -math.sign(cf:PointToObjectSpace(centre).Z)
		local drum = s.Z
		for _, hand in BOTH do
			local socket = C.offset(cf, hand * (s.X + LINE) / 2, 0, 0)
			C.solid(m, "RollerSocket", socket, LINE, drum, s.Y - 2 * EDGE, LEAF, P.Fin)
			local height = s.Y - 2 * LINE - 2 * EDGE
			local roller = C.offset(socket, 0, 0, out * drum)
			C.solid(m, "Scroll", roller, drum, drum, height, drum / 2, P.Walnut)
			for _, side in BOTH do
				local endAt = C.offset(roller, 0, side * (height + LINE) / 2, 0)
				C.solid(m, "ScrollEnd", endAt, drum, drum, LINE, drum / 2, P.Brass)
				local finial = C.offset(endAt, 0, side * LINE, 0)
				C.solid(m, "Finial", finial, drum / 2, drum / 2, LINE, drum / 4, P.Celadon)
			end
		end
	end
end

local function treeRims(m: Model, hosts: Hosts, art: Instance)
	for _, tree in art:GetChildren() do
		local bowl = tree:FindFirstChild(NAME.bowl)
		if bowl ~= nil then
			local cap = C.part(bowl, "Coping")
			local s = cap.Size * M
			local top = C.offset(hosts.cf(cap) * UNTURN, 0, s.X / 2, 0)
			local d = s.Y - GAP
			C.rim(m, "Flange", C.offset(top, 0, GAP / 2, 0), d, d, GAP, d / 2, LINE, P.Fin)
			local inset = C.offset(top, 0, GAP + LEAF / 2, 0)
			C.rim(m, "Chasing", inset, d - GAP, d - GAP, LEAF, (d - GAP) / 2, GAP, P.Brass)
		end
	end
end

-- The retained cap sits one glass thickness off the wall. Pick up the
-- fluting immediately behind it and span the gaps with a continuous back.
-- Use each seat's own frame so the lumbar pads stay centred on all returns.
local function bench(m: Model, hosts: Hosts, hall: Instance, bay: Instance)
	local fitted = C.one(bay, "Marquetry")
	local cap = C.part(fitted, NAME.cap)
	local cf, s = hosts.cf(cap), cap.Size * M
	local back = 0
	for _, flute in C.parts(hall, "Fluting") do
		local q = cf:PointToObjectSpace(hosts.cf(flute).Position) * M
		if math.abs(q.X) < s.X / 2 and q.Z > 0 and q.Z < s.Z then
			back = q.Z - flute.Size.Z * M / 2
			break
		end
	end
	assert(back > s.Z / 2 - LEAF, "Residence93CraftGallery: missing oak backing")
	local height = s.Z
	local lift = s.Y / 2 + D.CUSHION_T * M + EDGE + height / 2
	local base = C.offset(cf, 0, lift, back - GAP)
	C.solid(m, "BackRail", base * FACE, s.X, height + 2 * LINE, LINE, EDGE, P.Walnut)
	local band = C.offset(base, 0, 0, -GAP - LEAF / 2)
	C.rim(m, "BackReveal", band * FACE, s.X - GAP, height + 2 * LINE - GAP, LEAF, EDGE, LEAF, P.Brass)
	for _, seat in C.parts(bay, "Seat") do
		local width = seat.Size.X * M - LINE
		local face = C.offset(hosts.cf(seat), 0, seat.Size.Y * M / 2 + EDGE + height / 2, back - LINE)
		local centre = C.offset(face, 0, 0, -GAP)
		C.solid(m, "Lumbar", centre * FACE, width, height, LINE, EDGE, P.TealVelvet)
		local show = C.offset(face, 0, 0, -LINE - LEAF / 2)
		C.rim(m, "SaddleStitch", show * FACE, width - LINE, height - LINE, LEAF, EDGE - GAP, LEAF, P.OatmealLinen)
		for _, hand in BOTH do
			local eye = C.offset(show, hand * width / 4, 0, 0)
			C.rim(m, "Tuft", eye * FACE, 2 * LINE, 2 * LINE, LEAF, LINE, LEAF, P.CharcoalWool)
			local stud = C.offset(eye, 0, 0, -LEAF / 2)
			C.solid(m, "Button", stud * FACE, LINE, LINE, 2 * LEAF, GAP, P.CognacLeather)
		end
	end
	local lip = C.offset(cf, 0, 0, -(s.Z + LEAF) / 2)
	C.solid(m, "Apron", lip * FACE, s.X - 2 * EDGE, s.Y - 2 * LEAF, LEAF, GAP, P.Brass)
	for _, plinth in C.parts(fitted, "Plinth") do
		local size = plinth.Size * M
		local shoe = C.offset(hosts.cf(plinth), 0, 0, -(size.Z + LEAF) / 2)
		local width, h = size.X / 2, size.Y - 2 * GAP
		C.solid(m, "Sabot", shoe * FACE, width, h, LEAF, LINE, P.Walnut)
		C.rim(m, "ShoeEdge", C.offset(shoe, 0, 0, -LEAF) * FACE, width - GAP, h - GAP, LEAF, LINE, LEAF, P.Brass)
	end
end

local function shelves(m: Model, hosts: Hosts, hall: Instance)
	local centre = N.cf(0, 0, 0).Position
	for _, p in C.parts(hall, NAME.shelf) do
		local s, cf = p.Size * M, hosts.cf(p)
		local sign = -math.sign(cf:PointToObjectSpace(centre).Z)
		local face = C.offset(cf, 0, 0, sign * (s.Z + LEAF) / 2)
		local span = s.X / 2 - GAP
		for _, side in BOTH do
			local endAt = side * span / 2
			local fall = side * GAP / 3
			local slim = s.Y / 2
			local strip = C.offset(face, endAt, 0, 0) * CFrame.Angles(0, 0, math.atan2(fall, span / 2))
			C.solid(m, "ShelfBraid", strip * FACE, span - GAP, slim, LEAF, slim / 2, P.Brass)
		end
	end
end

-- A curved bronze angle with an inside return. Cut one full-thickness die
-- at the origin, stamp it at all four corners, then discard the mould.
-- Only the outermost edge of the backing supports the inside of the angle.
local ANGLE = 2 * EDGE
local function cornerDie(): BasePart
	local stock = Instance.new("Folder")
	local reach = LINE + LEAF
	local plate = C.solid(stock, "Plate", CFrame.new(), ANGLE, ANGLE, ANGLE, LINE, P.Brass)
	local cut = C.solid(stock, "Notch", C.offset(CFrame.new(), -reach, 0, -reach), ANGLE, ANGLE, 2 * ANGLE, LINE, P.Fin)
	return Form.combine(stock, "Corner", { plate }, { cut }, P.Brass, C.DECOR)
end

-- The pitch between paired papers is three lines. Each side receives
-- one, leaving a clear centre reveal. Ink landscapes have their own
-- projecting canopy above the sheet, so carry only the two upright stiles.
local function binding(m: Model, cf: CFrame, size: Vector3, die: BasePart, canopy: boolean, finish: N.Finish)
	local x, y = size.X / 2 + LINE, size.Y / 2 + LINE
	local front = C.offset(cf, 0, 0, size.Z / 2)
	local base = C.offset(front, 0, 0, -size.Z / 4)
	if canopy then
		for _, hand in BOTH do
			local side = C.offset(base, hand * (x - GAP), 0, 0)
			C.solid(m, NAME.stile, side * FACE, LINE, size.Y, size.Z / 2, GAP, finish)
		end
	else
		C.rim(m, "ShadowFrame", base * FACE, 2 * x, 2 * y, size.Z / 2, LINE, LINE, finish)
	end
	for _, sx in BOTH do
		for _, sy in BOTH do
			if canopy and sy > 0 then
				continue
			end
			local origin = C.offset(front, sx * (x - ANGLE / 2), sy * (y - ANGLE / 2), GAP)
			local turn = math.atan2(sy, sx) - math.pi / 4
			local elbow = origin * CFrame.Angles(0, 0, turn) * CFrame.Angles(-math.pi / 2, 0, 0)
			stamp(m, die, elbow, Vector3.new(ANGLE, LINE, ANGLE))
			local pin = C.offset(front, sx * (x - GAP), sy * (y - GAP), LINE + LEAF / 2)
			C.solid(m, "Pin", pin * FACE, GAP, GAP, LEAF, GAP / 2, P.Fin)
		end
	end
end

-- The new lip projects only from the audience side of a shade. Its
-- fasteners and return both sit above the wash, away from the opal.
local function shade(m: Model, hosts: Hosts, p: BasePart, reverse: boolean)
	local s = p.Size * M
	local cf = hosts.cf(p) * (if reverse then BACK else CFrame.new())
	local front = C.offset(cf, 0, 0, s.Z / 2)
	local h = s.Y - LEAF
	local width = s.X - 2 * EDGE
	local brow = C.offset(front, 0, 0, LEAF / 2)
	C.solid(m, "Fold", brow * FACE, width, h, LEAF, h / 2, P.Brass)
	local seam = C.offset(brow, 0, 0, LEAF)
	C.solid(m, "Burnish", seam * FACE, width - 2 * EDGE, h / 2, LEAF, h / 4, P.Fin)
end

local function gallery(m: Model, hosts: Hosts, printModel: Instance, die: BasePart)
	local group = N.model(m, printModel.Name)
	for _, p in C.parts(printModel, "Frame") do
		binding(group, hosts.cf(p), p.Size * M, die, false, P.Walnut)
	end
	shade(group, hosts, C.part(printModel, "Shade"), false)
	for _, arm in C.parts(printModel, "Arm") do
		local s = arm.Size * M
		local d = 2 * LINE
		local at = C.offset(hosts.cf(arm), 0, 0, (s.Z - LINE) / 2)
		C.rim(group, "Pivot", at * FACE, d, d, LINE, d / 2, GAP / 2, P.Fin)
	end
end

local function exhibition(m: Model, hosts: Hosts, detail: Instance)
	local die = cornerDie()
	local collection = C.one(detail, ROOT.gallery)
	local titles: { [string]: boolean } = {}
	for _, bay in Prints.bays do
		if Survey.prints[bay.name] then
			gallery(m, hosts, C.one(collection, bay.name), die)
		end
		titles[bay.name] = true
	end
	for _, group in hosts.fitout:GetDescendants() do
		if not group:IsA("Model") then
			continue
		end
		local hills = group.Name == NAME.hills
		if hills or group.Name == NAME.han then
			local picture = N.model(m, group.Name)
			local p = C.part(group, if hills then "LacquerFrame" else "Shadow")
			binding(picture, hosts.cf(p) * BACK, p.Size * M, die, hills, if hills then P.Walnut else P.Lacquer)
			shade(picture, hosts, C.part(group, if hills then "Canopy" else "PictureBar"), true)
		elseif titles[group.Name] and group:FindFirstChild(NAME.slip) ~= nil then
			gallery(m, hosts, group, die)
		end
	end
	die:Destroy()
end

-- Each span of the brass guard gets a housed timber grip. The curves
-- stop before the original plumb cuts, leaving the bronze elbows exposed.
-- Stair rails have a horizontal normal and a pitched Z axis. Balcony
-- rails are level, with Y up. In both frames X follows the hand.
local function grip(m: Model, cf: CFrame, size: Vector3, flat: boolean)
	local w = if flat then size.Z else size.Y
	local surface = if flat then cf else cf * CFrame.Angles(-math.sign(cf.LookVector.Y) * math.pi / 2, 0, 0)
	local top = if flat then size.Y / 2 else size.Z / 2
	local base = C.offset(surface, 0, top, 0)
	local length, width = size.X - w, w - LINE
	C.solid(m, "GripSeat", C.offset(base, 0, GAP / 2, 0), length, width, GAP, width / 2, P.Fin)
	local height = GAP + LINE / 2
	local timber = width - GAP
	C.solid(m, "HandRest", C.offset(base, 0, height, 0), length - GAP, timber, LINE, timber / 2, P.Walnut)
	for _, side in BOTH do
		local x = side * (length / 2 - width)
		local ferrule = C.offset(base, x, GAP + LINE + LEAF / 2, 0)
		C.solid(m, "KeeperBand", ferrule, LINE, timber - GAP, LEAF, LEAF, P.Brass)
	end
end

local function newel(m: Model, cf: CFrame, s: Vector3)
	local top = C.offset(cf, 0, s.Y / 2, 0)
	local w, d = s.X - LEAF, s.Z - LEAF
	C.solid(m, "Capital", C.offset(top, 0, LINE / 2, 0), w, d, LINE, LINE, P.Brass)
	C.solid(m, "Saddle", C.offset(top, 0, LINE + GAP, 0), w - GAP, d - GAP, LINE, GAP, P.Walnut)
	local knot = C.offset(top, 0, 2 * LINE + LEAF / 2, 0)
	C.rim(m, "Rose", knot, EDGE, EDGE, LEAF, EDGE / 2, GAP, P.Brass)
	C.solid(m, "Cloisonne", knot, LINE, LINE, LEAF, GAP, P.Celadon)
end

-- The central pier and the upper landing cheek share the same outer
-- face direction. Keep ornaments below the underside bearing.
local function pier(m: Model, cf: CFrame, s: Vector3)
	for _, side in BOTH do
		local face = C.offset(cf, 0, 0, side * s.Z / 2)
		local w, h = s.X - 2 * EDGE, s.Y - 2 * EDGE
		local slab = C.offset(face, 0, 0, side * GAP / 2)
		C.solid(m, "PierPanel", slab * FACE, w, h, GAP, EDGE, P.BlackStone)
		local slip = C.offset(slab, 0, 0, side * GAP)
		C.rim(m, "PierMoulding", slip * FACE, w - LINE, h - LINE, GAP, EDGE, LINE, P.Fin)
		local rise = C.offset(slip, 0, 0, side * (GAP + LEAF) / 2)
		C.rim(m, "PierSlip", rise * FACE, w - EDGE + GAP, h - EDGE + GAP, LEAF, EDGE / 2 + GAP / 2, LEAF, P.Brass)
		local d = w / 2
		C.rim(m, "Roundel", slip * FACE, d, d, GAP, d / 2, LINE, P.Brass)
		local ring = C.offset(slip, 0, 0, -side * (GAP - LEAF) / 2)
		for _, hand in BOTH do
			local loop = C.offset(ring, hand * d / 6, 0, 0)
			C.rim(m, "Link", loop * FACE, d / 3, d / 3, LEAF, d / 6, GAP, P.Celadon)
		end
	end
end

local function guards(m: Model, hosts: Hosts)
	local steps = C.one(hosts.root, ROOT.steps)
	for _, stair in steps:GetChildren() do
		local flat = stair.Name == NAME.balcony
		local rail = N.model(m, stair.Name)
		for _, p in C.parts(stair, "CapRail") do
			grip(rail, hosts.cf(p), p.Size * M, flat)
		end
		if flat then
			for _, p in C.parts(stair, "Newel") do
				newel(rail, hosts.cf(p), p.Size * M)
			end
		else
			local anchor = C.part(stair, "Pier")
			pier(rail, hosts.cf(anchor), anchor.Size * M)
		end
	end
end

local function build(parent: Instance, hosts: Hosts)
	local fixed, install = K.chunk(NAME.solid)
	local walls = C.one(hosts.fitout, NAME.architecture)
	reveals(fixed, hosts, walls)
	thresholds(N.model(fixed, "DoorHeads"), hosts, walls)
	flights(fixed, hosts)
	ceremonial(fixed, hosts)
	guards(fixed, hosts)
	K.structural(install(parent))

	local decoration, finish = K.chunk("Collection")
	local art = C.one(hosts.root, ROOT.art)
	local detail = C.one(hosts.root, ROOT.detail)
	for _, title in Figures.titles do
		portrait(N.model(decoration, title), hosts, C.one(art, title))
	end
	local hall = C.one(art, Art.promenade)
	for _, bay in hall:GetChildren() do
		if bay.Name == NAME.bench then
			bench(N.model(decoration, bay.Name), hosts, hall, bay)
		end
	end
	shelves(decoration, hosts, hall)
	scrolls(decoration, hosts, hall)
	treeRims(decoration, hosts, art)
	lanterns(decoration, hosts, detail)
	exhibition(decoration, hosts, detail)
	finish(parent)
end

return table.freeze({ build = build })
