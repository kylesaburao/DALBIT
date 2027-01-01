--!strict
-- Run via the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Measure against the independent door, stair and exhibition constructors.
-- CSG envelopes here do not attest to the engine's triangulation.
local Plan = require("../Build/Residence93Plan")
local Portraits = require("../Build/ResidenceArtFiguresPlan")
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))

local function heads(C: Kit, fitout: Instance, fixed: Instance, tol: number)
	local doors, mounts = C.one(fitout, "Doors"), C.one(fixed, "DoorHeads")
	local total = 0
	for _, wall in Plan.walls do
		for _, opening in wall.doors do
			local m = mounts:FindFirstChild(opening.name)
			if opening.concealed or (opening.leaves < 2 and not opening.glazed) then
				assert(m == nil, "exposed concealed door or changed single " .. opening.name)
				continue
			end
			local portal = C.one(doors, opening.name)
			assert(m and portal:IsA("Model") and portal.PrimaryPart, opening.name)
			local datum = portal.PrimaryPart
			local sides: { [number]: boolean } = {}
			for _, part in m:GetChildren() do
				assert(part:IsA("BasePart"), part.Name)
				local q = datum.CFrame:ToObjectSpace(part.CFrame)
				local d = q.Position
				assert(math.abs(d.X) + part.Size.X / 2 < datum.Size.X / 2, part:GetFullName())
				assert(d.Y - part.Size.Z / 2 >= datum.Size.Y / 2 - tol, opening.name .. " in travel")
				if part.Name == "Shoulder" then
					assert(not sides[math.sign(d.Z)] and part:IsA("UnionOperation"), opening.name)
					sides[math.sign(d.Z)] = true
				end
			end
			assert(sides[-1] and sides[1], opening.name .. " both faces")
			total += 1
		end
	end
	assert(total == #mounts:GetChildren(), "unassigned head")
	print("Gallery door heads", total)
end

local function guards(C: Kit, steps: Instance, fixed: Instance, tol: number)
	local total = 0
	for _, stair in steps:GetChildren() do
		local m = C.one(fixed, stair.Name)
		local rails = C.parts(stair, "CapRail")
		local seats = C.parts(m, "GripSeat")
		local flat = stair.Name == "Balcony"
		assert(#rails == #seats and #rails == #C.parts(m, "HandRest"), stair.Name)
		if flat then
			assert(#C.parts(stair, "Newel") == #C.parts(m, "Capital"), "arrival caps")
		else
			assert(#C.parts(m, "PierPanel") == 2, stair.Name .. " pier faces")
		end
		local matched: { [BasePart]: boolean } = {}
		for _, rail in rails do
			for _, p in seats do
				local cf = p.CFrame:ToObjectSpace(rail.CFrame)
				if math.abs(cf.Position.X) > tol or math.abs(cf.Position.Z) > tol then
					continue
				end
				local height = if flat then rail.Size.Y else rail.Size.Z
				local depth = if flat then rail.Size.Z else rail.Size.Y
				assert(not matched[rail], stair.Name .. " double grip")
				assert(p.CFrame.UpVector.Y > 0 and math.abs(1 - cf.RightVector.X) <= tol, stair.Name .. " pitch")
				assert(math.abs(cf.Position.Y + (height + p.Size.Y) / 2) <= tol, stair.Name .. " detached")
				assert(p.Size.X < rail.Size.X and p.Size.Z < depth, stair.Name .. " encroachment")
				matched[rail] = true
				total += 1
			end
			assert(matched[rail], stair.Name .. " missing grip")
		end
	end
	print("Gallery balcony and stair grips", total)
end

local function strings(C: Kit, fitout: Instance, fixed: Instance, tol: number)
	local total = 0
	for _, deck in C.one(fitout, "Structure"):GetChildren() do
		for _, stair in deck:GetChildren() do
			if not stair:IsA("Model") or not stair:FindFirstChild("Stringer") then
				continue
			end
			local group = C.one(fixed, stair.Name)
			local fields = C.parts(group, "LacquerField")
			local expected = if deck.Name == "PrivateRetreat" then 1 else 2
			assert(#fields == expected and #C.parts(group, "Eclipse") == expected, stair.Name)
			local pair = C.parts(stair, "Stringer")
			for _, field in fields do
				assert(field:IsA("WedgePart"), field.Name)
				local seat = false
				for i, host in pair do
					local t = host.CFrame:PointToObjectSpace(field.Position)
					local face = t.X - math.sign(t.X) * field.Size.X / 2
					if math.abs(math.abs(face) - host.Size.X / 2) > tol then
						continue
					end
					local other = host.CFrame:PointToObjectSpace(pair[3 - i].Position)
					assert(t.X * other.X < 0, stair.Name .. " inside the tread")
					local run = t.Z + host.Size.Z / 2
					local rise = t.Y + host.Size.Y / 2
					for _, hand in { -1, 1 } do
						local x, y = run + hand * field.Size.Z / 2, rise + hand * field.Size.Y / 2
						assert(
							x < host.Size.Z and y > 0 and y < x * host.Size.Y / host.Size.Z,
							stair.Name .. " off cheek"
						)
					end
					seat = true
				end
				assert(seat, stair.Name .. " unsupported field")
				total += 1
			end
		end
	end
	print("Gallery exposed stair cheeks", total)
end

local function art(C: Kit, root: Instance, collection: Instance, tol: number)
	local detail, retained = C.one(root, "Detail"), C.one(root, "Art")
	local light = C.one(C.one(detail, "Lighting"), "GrandHall")
	assert(#C.parts(collection, "Ferrule") == #C.parts(light, "Opal"), "every pendant")
	local hall = C.one(retained, "Promenade")
	assert(#C.parts(collection, "Scroll") == 2 * #C.parts(hall, "Felt"), "seasonal silk")
	local trees = 0
	for _, group in retained:GetChildren() do
		if group:FindFirstChild("RootBowl") then
			trees += 1
		end
	end
	assert(#C.parts(collection, "Chasing") == trees, "specimen borders")
	for _, title in Portraits.titles do
		local picture = C.one(retained, title)
		local foot = C.part(C.one(picture, "Mount"), "Shoe")
		local group = C.one(collection, title)
		local plate = C.part(group, "PlinthReveal")
		local at = foot.CFrame:PointToObjectSpace(plate.Position)
		assert(math.abs(at.Z + (foot.Size.Z + plate.Size.Y) / 2) <= tol, title .. " plinth seating")
		assert(plate.Size.X < foot.Size.X and plate.Size.Z < foot.Size.Y, title .. " show glass")
		assert(#C.parts(group, "Tie") == 2 * #C.parts(picture, "Stile"), title)
	end

	local count = 0
	local function checkPrint(picture: Instance)
		local shade = C.part(picture, "Shade")
		local mount = C.one(collection, picture.Name)
		local lip = C.part(mount, "Fold")
		local cf = shade.CFrame:ToObjectSpace(lip.CFrame)
		assert(math.abs(cf.Position.Z - (shade.Size.Z + lip.Size.Y) / 2) <= tol, picture.Name .. " shade")
		assert(math.abs(cf.Position.Y) + lip.Size.Z / 2 < shade.Size.Y / 2, picture.Name .. " wash blocked")
		local frames = C.parts(picture, "Mat")
		assert(#C.parts(mount, "ShadowFrame") == #frames, picture.Name .. " unbound")
		assert(#C.parts(mount, "Corner") == 4 * #frames, picture.Name .. " missing corners")
		for _, pin in C.parts(mount, "Pin") do
			for _, mat in frames do
				local pos = mat.CFrame:PointToObjectSpace(pin.Position)
				assert(math.abs(pos.X) > mat.Size.X / 2 and math.abs(pos.Y) > mat.Size.Y / 2, "art obscured")
			end
		end
		count += 1
	end
	for _, parent in { C.one(detail, "Gallery"), C.one(root, "Fitout") } do
		for _, host in parent:GetDescendants() do
			if host:IsA("Model") and host:FindFirstChild("Mat") and host:FindFirstChild("Shade") then
				checkPrint(host)
			end
		end
	end
	local landscapes = 0
	for _, host in collection:GetChildren() do
		if host.Name == "EveningOverHan" or host.Name == "InkHills" then
			local corners = C.parts(host, "Corner")
			assert(#corners == (if host.Name == "InkHills" then 2 else 4), host.Name)
			landscapes += 1
		end
	end
	local pictures = 0
	for _, host in C.one(root, "Fitout"):GetDescendants() do
		if host.Name == "HanRiver" or (host.Name == "Pass" and host.Parent and host.Parent.Name == "InkHills") then
			pictures += 1
		end
	end
	assert(landscapes == pictures and pictures > 0, "gallery landscapes")
	print("Gallery prints, landscapes and portraits", count, landscapes, #Portraits.titles)
end

local function grand(C: Kit, steps: Instance, fixed: Instance, tol: number)
	local flights, count = 0, 0
	for _, stair in steps:GetChildren() do
		if stair.Name == "Balcony" then
			continue
		end
		local trim = C.one(fixed, stair.Name .. "Flights")
		local centre = C.part(stair, "Pier")
		local out = math.sign(centre.CFrame:PointToObjectSpace(C.part(stair, "Foot").Position).X)
		local panels = C.parts(trim, "StringPanel")
		for _, stone in C.parts(stair, "String") do
			local sides: { [number]: boolean } = {}
			for _, p in panels do
				local q = stone.CFrame:ToObjectSpace(p.CFrame)
				if math.abs(q.Position.X) > tol or math.abs(q.Position.Z) > tol then
					continue
				end
				local hand = math.sign(q.Position.Y)
				assert(not sides[hand] and math.abs(q.RightVector.X - 1) <= tol, "string alignment")
				assert(math.abs(math.abs(q.Position.Y) - (stone.Size.Y + p.Size.Y) / 2) <= tol, "string seating")
				assert(p.Size.X < stone.Size.X and p.Size.Z < stone.Size.Z, "plumb joint")
				sides[hand] = true
			end
			assert(sides[-1] and sides[1], "both flight faces")
			flights += 1
		end
		local plates, rises = C.parts(trim, "KickPlate"), C.parts(stair, "Riser")
		assert(#plates == 2 * #rises and #rises == #C.parts(stair, "Tread"), "flight coverage")
		for _, riser in rises do
			local sides: { [number]: boolean } = {}
			for _, p in plates do
				local q = riser.CFrame:PointToObjectSpace(p.Position)
				if math.abs(q.Y) > tol then
					continue
				end
				local hand = math.sign(q.Z)
				assert(not sides[hand] and p.Size.X < riser.Size.Y, "tread or nose")
				assert(math.abs(out * q.X - (riser.Size.X + p.Size.Y) / 2) <= tol, "riser seating")
				assert(math.abs(q.Z) + p.Size.Z / 2 < riser.Size.Z / 2, "heel plate end")
				assert(math.abs(q.Z) - p.Size.Z / 2 > riser.Size.Z / 3, "central going")
				sides[hand] = true
			end
			assert(sides[-1] and sides[1], "paired heel plates")
			count += 1
		end
	end
	assert(flights == 4, "two flights each side")
	print("Grand hall stone flights and risers", flights, count)
end

local function benches(C: Kit, hall: Instance, collection: Instance, tol: number)
	local bays, places = 0, 0
	for _, bay in hall:GetChildren() do
		if bay.Name ~= "Bench" then
			continue
		end
		local cap = C.part(C.one(bay, "Marquetry"), "Cap")
		local found = false
		for _, trim in collection:GetChildren() do
			if trim.Name ~= bay.Name then
				continue
			end
			local apron = C.part(trim, "Apron")
			local at = cap.CFrame:PointToObjectSpace(apron.Position)
			if math.abs(at.X) > tol or math.abs(at.Z + (cap.Size.Z + apron.Size.Y) / 2) > tol then
				continue
			end
			assert(not found and math.abs(at.Y) <= tol and apron.Size.Z < cap.Size.Y, "cap mounting")
			found = true
			local rail = C.part(trim, "BackRail")
			local flutes = 0
			for _, oak in C.parts(hall, "Fluting") do
				local p = oak.CFrame:PointToObjectSpace(rail.Position)
				if math.abs(p.X) < rail.Size.X / 2 and math.abs(p.Z + (oak.Size.Z + rail.Size.Y) / 2) <= tol then
					assert(math.abs(p.Y) + rail.Size.Z / 2 < oak.Size.Y / 2, "board outside oak")
					flutes += 1
				end
			end
			assert(flutes > 1, "unsupported back")
			local pads = C.parts(trim, "Lumbar")
			assert(#pads == 3 and #pads == #C.parts(bay, "Seat"), "all three pads")
			for _, seat in C.parts(bay, "Seat") do
				local matches = 0
				for _, pad in pads do
					local q = seat.CFrame:PointToObjectSpace(pad.Position)
					if math.abs(q.X) > tol then
						continue
					end
					local contact = rail.CFrame:PointToObjectSpace(pad.Position)
					assert(math.abs(contact.Y + (rail.Size.Y + pad.Size.Y) / 2) <= tol, "bolster backing")
					assert(q.Z > 0 and q.Y - pad.Size.Z / 2 > seat.Size.Y / 2, "seat obstructed")
					matches += 1
				end
				assert(matches == 1, "seat coverage")
				places += 1
			end
		end
		assert(found, "missing bench")
		bays += 1
	end
	assert(bays == 4, "all promenade returns")
	print("Promenade bays and seat backs", bays, places)
end

local function check(root: Instance, N: Native, C: Kit)
	local gallery = C.one(C.one(root, "Craft"), "Gallery")
	local fixed = C.one(gallery, "ArchitecturalInlay")
	local trim = C.one(C.one(C.one(root, "Fitout"), "Architecture"), "RetainedTrim")
	local tol = N.Kit.Detail.JOINT_TOL
	assert(#C.parts(fixed, "Knot") == #C.parts(trim, "ArchKey"), "arch crests")
	assert(#C.parts(fixed, "RollerSeat") == #C.parts(trim, "BlindBracket"), "blind rollers")
	heads(C, C.one(root, "Fitout"), fixed, tol)
	guards(C, C.one(root, "Steps"), fixed, tol)
	grand(C, C.one(root, "Steps"), fixed, tol)
	benches(C, C.one(C.one(root, "Art"), "Promenade"), C.one(gallery, "Collection"), tol)
	strings(C, C.one(root, "Fitout"), fixed, tol)
	art(C, root, C.one(gallery, "Collection"), tol)
	local total, unions, locks = 0, 0, 0
	for _, p in gallery:GetDescendants() do
		if p:IsA("BasePart") then
			local locked = p:IsDescendantOf(fixed)
			assert(locked == (p.Locked == true) and locked == (p:GetAttribute(N.Kit.STRUCTURAL) == true), p.Name)
			assert(
				p.Anchored and not p.CanCollide and not p.CanTouch and p.CanQuery == false and p.CastShadow == false,
				p.Name
			)
			total += 1
			unions += if p:IsA("UnionOperation") then 1 else 0
			locks += if locked then 1 else 0
		else
			assert(p:IsA("Model"), p:GetFullName())
		end
	end
	print("PASS gallery parts, unions, structural locks", total, unions, locks)
end
return table.freeze({ check = check })
