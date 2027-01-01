--!strict
-- Run with the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Use the assembled hosts to check joins in each piece's own axes.
local Room = require("../Build/Residence93Names").Room
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))

local function beds(suites: Instance, craft: Instance, c: Kit, tol: number)
	for _, name in { Room.Suite01, Room.Suite02, Room.Suite03, Room.Suite04, Room.Primary } do
		local owner = c.one(suites, name)
		local king = c.one(if name == Room.Primary then c.one(owner, "Bedchamber") else owner, "King")
		local detail = c.one(craft, name)
		local cover = c.part(king, "Coverlet")
		local folds = c.parts(detail, "TurnDown")
		assert(#folds == 2 and #c.parts(detail, "Binding") == #folds, name .. " bound throw")
		for _, drop in c.parts(king, "Drop") do
			local side = math.sign(cover.CFrame:PointToObjectSpace(drop.Position).X)
			local joined = 0
			for _, fold in folds do
				local p = drop.CFrame:PointToObjectSpace(fold.Position)
				if p.X * side > 0 then
					joined += 1
					assert(math.abs(p.X * side - (fold.Size.Y + drop.Size.X) / 2) < tol, name .. " fold seat")
					assert(fold.Color == cover.Color and fold.Material == cover.Material, name .. " cloth")
					assert(math.abs(p.Y) + fold.Size.X / 2 <= drop.Size.Y / 2, name .. " below sleeping plane")
					assert(math.abs(p.Z) + fold.Size.Z / 2 <= drop.Size.Z / 2, name .. " fitted width")
				end
			end
			assert(joined == 1, name .. " each side once")
		end
		local welt = c.part(detail, "FootWelt")
		local foot = cover.CFrame:PointToObjectSpace(welt.Position)
		assert(foot.Z < -cover.Size.Z / 2 and foot.Y < 0, name .. " mattress foot")
		if name == Room.Suite01 or name == Room.Suite02 then
			local back = c.part(king, "Backboard")
			local rim = c.part(detail, "Surround")
			local pos = back.CFrame:PointToObjectSpace(rim.Position)
			assert(math.abs(pos.Z - (back.Size.Z + rim.Size.Y) / 2) < tol, name .. " exposed reverse")
			assert(rim.Size.X < back.Size.X and rim.Size.Z < back.Size.Y, name .. " cap clear")
		end
	end
	local primary = c.one(craft, Room.Primary)
	assert(#c.parts(primary, "ArmCap") == 2 and #c.parts(primary, "SaddleStitch") == 2, "retreat divan")
end

local function desk(wood: Instance, room: Instance, c: Kit, tol: number)
	local rails = c.parts(wood, "ThroughRail")
	local count = 0
	for _, tableModel in room:GetDescendants() do
		if tableModel.Name ~= "Table" then
			continue
		end
		for _, leg in c.parts(tableModel, "Leg") do
			local joined = 0
			for _, rail in rails do
				local p = leg.CFrame:PointToObjectSpace(rail.Position)
				if math.abs(p.X) < tol and math.abs(p.Y) < tol then
					assert(math.abs(math.abs(p.Z) - (rail.Size.X + leg.Size.Z) / 2) < tol, "tenon joint")
					assert(rail.Size.Y < leg.Size.X and rail:IsA("UnionOperation"), "pierced rail")
					joined += 1
				end
			end
			assert(joined == 1, room.Name .. " leg")
			count += 1
		end
	end
	assert(count == 2 * #rails, room.Name .. " both ends supported")
end

local function fan(studio: Instance, detail: Instance, c: Kit, tol: number)
	local screen = c.one(studio, "PaperScreen")
	local rings = c.parts(screen, "Lattice")
	local pins = c.parts(detail, "Rivet")
	local leaves = c.parts(detail, "FanLeaf")
	assert(#pins == #rings and #leaves == #rings and #c.parts(detail, "FanRibs") == #rings, "front and back fans")
	for _, ring in rings do
		local held = 0
		for _, pin in pins do
			local p = ring.CFrame:PointToObjectSpace(pin.Position)
			if math.abs(p.X) <= tol and p.Y * p.Y + p.Z * p.Z < (ring.Size.Y / 2) ^ 2 then
				held += 1
				assert(pin.Size.X <= ring.Size.X + tol, "within moulding")
			end
		end
		assert(held == 1, studio.Name .. " one pivot inside each lattice")
	end
	local tones: { [Color3]: boolean } = {}
	local shades = 0
	for _, leaf in leaves do
		assert(leaf:IsA("UnionOperation"), "curved fan")
		if not tones[leaf.Color] then
			tones[leaf.Color] = true
			shades += 1
		end
	end
	assert(shades == 2, studio.Name .. " contrasting leaves")
end

local function check(root: Instance, n: Native, c: Kit)
	local own = "Suites"
	local craft = c.one(c.one(root, "Craft"), own)
	local fit = c.hosts(root).fitout
	local suites = c.one(c.one(fit, own), own)
	local north = c.one(c.one(fit, "East"), "NorthRooms")
	local tol = n.Kit.Detail.JOINT_TOL
	beds(suites, craft, c, tol)
	for _, name in { Room.Suite01, Room.Suite02, Room.Suite03, Room.Suite04, Room.Snug, Room.Primary } do
		desk(c.one(craft, name), c.one(suites, name), c, tol)
	end
	for _, name in { Room.StudioA, Room.StudioB } do
		local room, detail = c.one(north, name), c.one(craft, name)
		desk(detail, room, c, tol)
		fan(room, detail, c, tol)
	end
	local library = c.one(craft, Room.Library)
	desk(library, c.one(north, Room.Library), c, tol)
	local upper = c.one(c.one(north, Room.Library), "UpperReadingRoom")
	local cards = c.parts(library, "Slip")
	assert(#cards == #c.parts(library, "CardSlot"), "index card holders")
	for _, case in upper:GetChildren() do
		if case.Name == "Shelving" then
			local hits = 0
			for _, shelf in c.parts(case, "Shelf") do
				for _, card in cards do
					local p = shelf.CFrame:PointToObjectSpace(card.Position)
					if
						math.abs(p.X) < tol
						and math.abs(p.Y) < tol
						and math.abs(p.Z + (shelf.Size.Z + card.Size.Y) / 2) < tol
					then
						hits += 1
					end
				end
			end
			assert(hits == 1, "one index slip mounted on each upper bookcase")
		end
	end
	assert(#c.parts(c.one(craft, Room.Lounge), "Tenon") == 2, "lounge table keys")
	local total, unions = 0, 0
	for _, p in craft:GetDescendants() do
		if p:IsA("BasePart") then
			total += 1
			if p:IsA("UnionOperation") then
				unions += 1
			end
			assert(p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery and not p.CastShadow, p.Name)
		else
			assert(p:IsA("Model"), p.Name)
		end
	end
	print("PASS residence93 suite and library craft", total, "parts", unions, "unions")
end

return table.freeze({ check = check })
