--!strict
-- Applied joinery and textiles in construction space. Read only fixed faces,
-- leaving the sleeping surfaces, cabinet travel and screens in their own frames.
local N = require("./ResidenceNative")
local Primary = require("./Residence93SuitesPrimary").name
local C = require("./Residence93CraftKit")
local Form = require("./Residence93Form")
local Room = require("./Residence93Names").Room
local P, M, D = N.P, N.MetresPerStud, N.Kit.Detail
local SIDES = require("./Residence93SuitesFit").sides
local BOARD, WELT = D.BOARD_T * M, D.WELT_D * M
local FACE = CFrame.Angles(math.pi / 2, 0, 0)
local END = CFrame.Angles(0, math.pi / 2, 0) * FACE
local NAME = table.freeze({
	suites = "Suites",
	desk = "Table",
	low = "LacquerTable",
	shelves = "Shelving",
	leg = "Leg",
	lattice = "Lattice",
	pin = "Peg",
})

local parts = C.parts

local function peg(m: Model, base: CFrame, diameter: number)
	C.solid(m, NAME.pin, C.offset(base, 0, WELT / 2, 0), diameter, diameter, WELT, diameter / 2, P.Brass)
end

-- A pair of turned fields meets across a dark centre joint. Keep the
-- shallow panel on the room side of the back, below its stone or timber cap.
local function panelling(m: Model, board: BasePart, frame: CFrame)
	local a = board.Size * M
	local back = C.offset(frame, 0, 0, a.Z / 2) * FACE
	local width, rise = a.X - 4 * BOARD, a.Y - 4 * BOARD
	local lip = BOARD / 2
	local wood = if board.Color == P.Walnut[2] then P.Oak else P.Walnut
	C.rim(m, "Surround", C.offset(back, 0, lip / 2, 0), width, rise, lip, rise / 6, BOARD, wood)
	local field = (width - 3 * BOARD) / 2
	for _, sign in SIDES do
		local x = sign * (field + WELT) / 2
		local fieldCF = C.offset(back, x, WELT / 2, 0)
		C.solid(m, "Veneer", fieldCF, field, rise - 3 * BOARD, WELT, rise / 8, wood)
		for _, edge in SIDES do
			peg(m, C.offset(back, x, WELT, edge * (rise / 2 - 3 * BOARD)), BOARD)
		end
	end
end

-- Make the turn down each side with the throw's own cloth. The stitched
-- edge lies outside the mattress and the rolled fold stays below the top.
local function bed(m: Model, hosts: C.Hosts, room: Instance)
	local king = C.one(room, "King")
	local cover = C.part(king, "Coverlet")
	local centre = hosts.cf(cover)
	local seam = parts(king, "Hem")[1]
	local piping: N.Finish = { seam.Material, seam.Color }
	local cloth: N.Finish = { cover.Material, cover.Color }
	for _, drop in parts(king, "Drop") do
		local cf = hosts.cf(drop)
		local side = math.sign(centre:PointToObjectSpace(cf.Position).X)
		local a = drop.Size * M
		local fold = C.offset(cf, side * a.X / 2, 0, 0) * CFrame.Angles(0, 0, -side * math.pi / 2)
		local w, h = a.Z - WELT, a.Y - WELT
		local r = BOARD
		C.solid(m, "TurnDown", C.offset(fold, 0, WELT, 0), h, w, 2 * WELT, r, cloth)
		C.rim(m, "Binding", C.offset(fold, 0, 2.5 * WELT, 0), h - 2 * WELT, w - 2 * WELT, WELT, r - WELT, WELT, piping)
		local roll = C.offset(fold, -side * (h / 2 - 1.5 * r), 2 * WELT, 0) * FACE
		C.solid(m, "Rollover", roll, r, r, w - 2 * r, r / 2, cloth)
	end
	local layers = parts(king, "Centre")
	table.sort(layers, function(a, b)
		return hosts.cf(a).Position.Y > hosts.cf(b).Position.Y
	end)
	-- The linen mattress lies one layer below the fitted sheet.
	local mattress = layers[2]
	local front = C.offset(hosts.cf(mattress), 0, 0, -(mattress.Size.Z * M + WELT) / 2) * FACE
	C.solid(m, "FootWelt", front, mattress.Size.X * M * 0.83, WELT, WELT, WELT / 2, piping)
	if room.Name == Room.Suite01 or room.Name == Room.Suite02 then
		local board = C.part(king, "Backboard")
		panelling(m, board, hosts.cf(board))
	end
end

local function divan(m: Model, hosts: C.Hosts, retreat: Instance)
	for _, roll in parts(retreat, "Roll") do
		local a = roll.Size * M
		local face = C.offset(hosts.cf(roll), 0, (a.Y + WELT) / 2, 0)
		C.rim(m, "SaddleStitch", face, a.X - 2 * BOARD, a.Z - 2 * BOARD, WELT, BOARD * 2, WELT, P.OatmealLinen)
	end
	for _, arm in parts(retreat, "Arm") do
		local a = arm.Size * M
		local top = C.offset(hosts.cf(arm), 0, a.Y / 2, 0)
		local w = a.X - 2 * WELT
		C.solid(m, "ArmCap", C.offset(top, 0, WELT, 0), w, a.Z - 2 * BOARD, 2 * WELT, w / 2, P.CognacLeather)
		peg(m, C.offset(top, 0, 2 * WELT, BOARD * 2 - a.Z / 2), BOARD)
	end
end

-- Span the actual clear opening between each pair of legs. A pierced
-- stretcher locks into the flat of the posts, below the desk's apron.
local function stretchers(m: Model, hosts: C.Hosts, desk: Instance)
	local top = hosts.cf(C.part(desk, "Worktop"))
	local legs = parts(desk, NAME.leg)
	assert(#legs == 4, "Four desk legs")
	for _, side in SIDES do
		local a, b = math.huge, -math.huge
		local x, y = 0, 0
		for _, leg in legs do
			local cf = hosts.cf(leg)
			local p = top:PointToObjectSpace(cf.Position) * M
			if side * p.X > 0 then
				local pin = C.offset(cf, side * leg.Size.X * M / 2, 0, 0) * CFrame.Angles(0, 0, -side * math.pi / 2)
				peg(m, pin, BOARD)
				x, y = p.X, p.Y
				a = math.min(a, p.Z + leg.Size.Z * M / 2)
				b = math.max(b, p.Z - leg.Size.Z * M / 2)
			end
		end
		assert(b > a, "Desk legs must face one another across an opening")
		local brace = C.offset(top, x, y, (a + b) / 2) * END
		-- Stretch a single die between the posts, keeping the horizontal
		-- rails a board thick on writing, drafting and atlas desks alike.
		local rail = C.rim(m, "ThroughRail", brace, BOARD * 16, BOARD * 5, BOARD - WELT, BOARD * 2, BOARD, P.Oak)
		rail.Size = Vector3.new((b - a) / M, rail.Size.Y, rail.Size.Z)
	end
end

-- Oak keys at the centre of the two broad faces stay beneath the existing
-- overhang. The dark core shows at each side of the rounded shoulders.
local function keys(m: Model, hosts: C.Hosts, low: Instance)
	local plinth = C.part(low, "Plinth")
	local a = plinth.Size * M
	local cf = hosts.cf(plinth)
	local along = if a.X < a.Z then cf * CFrame.Angles(0, math.pi / 2, 0) else cf
	for _, side in SIDES do
		local seat = C.offset(along, 0, 0, side * math.min(a.X, a.Z) / 2) * CFrame.Angles(side * math.pi / 2, 0, 0)
		C.solid(m, "Tenon", C.offset(seat, 0, WELT, 0), BOARD * 3, a.Y, 2 * WELT, BOARD, P.Oak)
		peg(m, C.offset(seat, 0, 2 * WELT, 0), BOARD)
	end
end

-- One unlettered slip at the central shelf of each bookcase. Register it
-- below the volumes, between the radiused ends of the shelf board.
local function keeper(m: Model, hosts: C.Hosts, case: Instance)
	local spine = hosts.cf(C.part(case, "Backing"))
	local closest = math.huge
	local choice: BasePart? = nil
	for _, shelf in parts(case, "Shelf") do
		local p = spine:PointToObjectSpace(hosts.cf(shelf).Position)
		local score = math.abs(p.X) + math.abs(p.Y)
		-- For an even grid favour the top right of the central cross.
		if p.X >= -D.JOINT_TOL and p.Y >= -D.JOINT_TOL and score < closest then
			closest, choice = score, shelf
		end
	end
	local shelf = assert(choice, "No centre shelf for " .. case:GetFullName())
	local front = C.offset(hosts.cf(shelf), 0, 0, -shelf.Size.Z * M / 2) * CFrame.Angles(-math.pi / 2, 0, 0)
	local h = BOARD - WELT / 2
	local width = 8 * h
	local lip = WELT / 2
	C.rim(m, "CardSlot", C.offset(front, 0, WELT, 0), width, h, 2 * WELT, h / 3, lip, P.Brass)
	C.solid(m, "Slip", C.offset(front, 0, lip, 0), width - 2 * lip, h - 2 * lip, WELT, h / 3 - lip, P.OatmealLinen)
end

-- Shape a folding fan from an annulus between two radial planes. One
-- detached leaf and rib assembly supplies both faces of both paper screens.
local HALF = math.rad(51)
local function mould(holder: Model, radius: number): (BasePart, BasePart)
	local origin = CFrame.new()
	local blank = C.rim(holder, "Silk", origin, radius * 2, radius * 2, WELT, radius, radius * 0.56, P.Ceramic)
	local cuts = {}
	for _, side in SIDES do
		local clip = C.offset(CFrame.Angles(0, side * HALF, 0), -side * radius, 0, 0)
		table.insert(cuts, C.solid(holder, "Saw", clip, radius * 2, radius * 4, BOARD, 0, P.Oak))
	end
	local leaf = Form.combine(holder, "FanLeaf", { blank }, cuts, P.Ceramic, C.DECOR)
	local ribs = {}
	local reach, pitch = radius * 0.94, 3
	for i = -pitch, pitch do
		local cf = C.offset(CFrame.Angles(0, i * HALF / (pitch + 0.25), 0), 0, 0, -reach / 2)
		table.insert(ribs, C.solid(holder, "Bamboo", cf, 2 * WELT, reach, WELT, WELT, P.Oak))
	end
	local sticks = Form.combine(holder, "FanRibs", ribs, {}, P.Oak, C.DECOR)
	return leaf, sticks
end

local function fans(m: Model, hosts: C.Hosts, screen: Instance, leaf: BasePart, sticks: BasePart)
	local body = hosts.cf(C.part(screen, "Screen"))
	for _, ring in parts(screen, NAME.lattice) do
		-- Round Form stock has its extrusion on X. The lattice starts on
		-- the paper. Reuse its centre, outside face and both local axes.
		local rel = body:PointToObjectSpace(hosts.cf(ring).Position) * M
		local side = math.sign(rel.Y)
		local radius = ring.Size.Y * M / 2
		local base = C.offset(body, rel.X, rel.Y - side * ring.Size.X * M / 2, rel.Z)
		local normal = if side > 0 then base else base * CFrame.Angles(0, 0, math.pi)
		local ivory = (rel.X < 0) == (m.Name == Room.StudioA)
		local turn = if ivory then -10 else 7
		local cf = C.offset(normal, 0, 0, radius * 0.42) * CFrame.Angles(0, math.rad(turn), 0)
		C.stamp(m, leaf, C.offset(cf, 0, WELT / 2, 0), if ivory then P.Ceramic else P.TealVelvet)
		C.stamp(m, sticks, C.offset(cf, 0, 1.5 * WELT, 0), if ivory then P.Walnut else P.Brass)
		C.solid(m, "Rivet", C.offset(cf, 0, 1.25 * WELT, 0), BOARD * 2, BOARD * 2, 2.5 * WELT, BOARD, P.Brass)
	end
end

local function workroom(m: Model, hosts: C.Hosts, group: Instance)
	for _, item in group:GetChildren() do
		if item.Name == NAME.desk then
			stretchers(m, hosts, item)
		elseif item.Name == NAME.low then
			keys(m, hosts, item)
		elseif item.Name == NAME.shelves then
			keeper(m, hosts, item)
		end
	end
end

local function studios(parent: Instance, hosts: C.Hosts, north: Instance)
	local holder = Instance.new("Model")
	local a, b = C.one(north, Room.StudioA), C.one(north, Room.StudioB)
	local screen = "PaperScreen"
	local ring = parts(C.one(a, screen), NAME.lattice)[1]
	local leaf, ribs = mould(holder, ring.Size.Y * M / 2)
	for _, room in { a, b } do
		local m = N.model(parent, room.Name)
		workroom(m, hosts, room)
		fans(m, hosts, C.one(room, screen), leaf, ribs)
	end
	holder:Destroy()
end

local function study(m: Model, hosts: C.Hosts, room: Instance)
	workroom(m, hosts, room)
	workroom(m, hosts, C.one(room, "ReferenceShelf"))
end

local function build(parent: Instance, hosts: C.Hosts)
	local suites = C.one(C.one(hosts.fitout, NAME.suites), NAME.suites)
	for _, name in { Room.Suite01, Room.Suite02, Room.Suite03, Room.Suite04 } do
		local group = C.one(suites, name)
		local m = N.model(parent, name)
		bed(m, hosts, group)
		workroom(m, hosts, group)
		if name == Room.Suite02 then
			workroom(m, hosts, C.one(group, "FernStudy"))
		elseif name == Room.Suite03 then
			workroom(m, hosts, C.one(group, "WritingBay"))
		end
	end
	for _, name in { Room.Snug, Room.Lounge } do
		workroom(N.model(parent, name), hosts, C.one(suites, name))
	end
	local primary = C.one(suites, Room.Primary)
	local m = N.model(parent, Room.Primary)
	local chamber = C.one(primary, Primary.chamber)
	bed(m, hosts, chamber)
	local board = C.part(C.one(chamber, Primary.hearth), Primary.back)
	panelling(m, board, hosts.cf(board))
	divan(m, hosts, C.one(primary, "Retreat"))
	for _, group in { chamber, C.one(primary, "Study"), C.one(primary, "Sitting") } do
		workroom(m, hosts, group)
	end
	local north = C.one(C.one(hosts.fitout, "East"), "NorthRooms")
	local library = C.one(north, Room.Library)
	local stacks = N.model(parent, Room.Library)
	for _, name in { "MoonJarNiche", "WindowReading", "WestReading", "AtlasTable", "UpperReadingRoom" } do
		workroom(stacks, hosts, C.one(library, name))
	end
	study(stacks, hosts, C.one(library, "SharedStudy"))
	studios(parent, hosts, north)
end

return table.freeze({ build = build, panelling = panelling, workroom = workroom, study = study })
