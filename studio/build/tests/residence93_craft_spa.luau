--!strict
-- Run the bundled command in studio/build/tests/residence93.luau.
-- Check the new silhouettes against the old fittings in their own frames.
-- The geometry mock preserves stock bounds under subtraction.
local Rooms = require("../Build/Residence93Names").Room
type Native = typeof(require("../Build/ResidenceNative"))
type Craft = typeof(require("../Build/Residence93CraftKit"))
local KEY = table.freeze({
	vanity = "LitVanity",
	basin = "WashBasin",
	glint = "Catchlight",
	surface = "Water",
})

local function pools(spa: Instance, wing: Instance, C: Craft, tol: number)
	local court = C.one(wing, Rooms.Spa)
	for _, name in { "LapPool", "ColdPlunge", "JetBath" } do
		local pool = C.one(court, name)
		local sheet = C.part(pool, KEY.surface)
		local trim = C.one(spa, name)
		local edge = C.part(trim, "Meniscus")
		local pos = sheet.CFrame:PointToObjectSpace(edge.Position)
		assert(edge:IsA("UnionOperation"), name .. " open water")
		assert(math.abs(pos.X) < tol and math.abs(pos.Z) < tol, name .. " centred shoreline")
		assert(math.abs(pos.Y - sheet.Size.Y / 2) < tol, name .. " level")
		assert(
			math.abs(edge.Size.X - sheet.Size.X) < tol and math.abs(edge.Size.Z - sheet.Size.Z) < tol,
			name .. " fit"
		)
		local curve = C.part(trim, KEY.glint)
		assert(curve:IsA("UnionOperation"), name .. " glint cut")
		local p = sheet.CFrame:PointToObjectSpace(curve.Position)
		assert(math.abs(p.Y - sheet.Size.Y / 2) < curve.Size.X / 2, name .. " touches surface")
		local contact = false
		for _, post in C.parts(pool, "Post") do
			local q = sheet.CFrame:PointToObjectSpace(post.Position)
			local distance = math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2)
			if math.abs(q.Y - sheet.Size.Y / 2) < post.Size.X / 2 then
				local r = curve.Size.Y / 2
				if distance > r and distance < r + post.Size.Y / 2 then
					contact = true
				end
			end
		end
		assert(contact, name .. " attached to rail")
	end
	local garden = C.one(C.one(C.one(wing, Rooms.West), "WestGallery"), "WaterGarden")
	local water = C.part(garden, KEY.surface)
	local glint = C.part(C.one(spa, garden.Name), KEY.glint)
	local face = C.part(garden, "Cascade")
	local strike = face.CFrame:PointToObjectSpace(glint.Position)
	assert(math.abs(strike.Z) < tol and strike.X - glint.Size.Y / 2 < face.Size.X / 2, "rill impact")
	assert(math.abs(glint.Position.Y - water.Position.Y - water.Size.Y / 2) < glint.Size.X / 2, "rill surface")
end

local function vanity(home: Instance, trim: Instance, C: Craft, tol: number)
	local top = C.part(home, "Counter")
	local base = top.Size.Y / 2
	local folded = C.parts(trim, "Fold")
	assert(#folded == 2, trim.Name .. " hand linen")
	local low = math.huge
	for _, layer in folded do
		local q = top.CFrame:PointToObjectSpace(layer.Position)
		assert(math.abs(q.X) + layer.Size.X / 2 < top.Size.X / 2, trim.Name .. " cloth sides")
		assert(math.abs(q.Z) + layer.Size.Y / 2 < top.Size.Z / 2, trim.Name .. " cloth front")
		low = math.min(low, q.Y - layer.Size.Z / 2)
		for _, item in home:GetChildren() do
			if item.Name == KEY.basin then
				local bowl = C.part(item, "RolledRim")
				local x = top.CFrame:PointToObjectSpace(bowl.Position).X
				assert(math.abs(q.X - x) > (bowl.Size.X + layer.Size.X) / 2, trim.Name .. " basin clear")
			end
		end
	end
	assert(math.abs(low - base) < tol, trim.Name .. " folded cloth supported")
	local tray = C.part(trim, "Toiletries")
	local p = top.CFrame:PointToObjectSpace(tray.Position)
	assert(math.abs(p.Y - tray.Size.Y / 2 - base) < tol, trim.Name .. " cosmetic tray supported")
	assert(math.abs(p.X) + tray.Size.X / 2 < top.Size.X / 2, trim.Name .. " tray within counter")
	for _, bottle in C.parts(home, "Essence") do
		local q = tray.CFrame:PointToObjectSpace(bottle.Position)
		assert(math.abs(q.X) + bottle.Size.Y / 2 < tray.Size.X / 2, trim.Name .. " cosmetics within rim")
		assert(math.abs(q.Z) + bottle.Size.Z / 2 < tray.Size.Z / 2, trim.Name .. " cosmetics within rim")
	end
	local cap = C.part(trim, "Cap")
	for _, mirror in C.parts(home, "Mirror") do
		assert(cap.Position.Y + cap.Size.Y / 2 < mirror.Position.Y - mirror.Size.Y / 2, trim.Name .. " mirror clear")
	end
end

local function equipment(spa: Instance, wing: Instance, C: Craft, N: Native)
	local tol = N.Kit.Detail.JOINT_TOL
	local press = C.one(C.one(wing, Rooms.Gym), "FreeWeights")
	local training = C.one(spa, "Training")
	local pad = C.part(press, "PressPad")
	local braces = C.parts(training, "Gusset")
	for _, foot in C.parts(press, "RackFoot") do
		local pair = 0
		for _, gusset in braces do
			local p = foot.CFrame:PointToObjectSpace(gusset.Position)
			if math.abs(p.X) < tol then
				pair += 1
				assert(math.abs(p.Y - (foot.Size.Y + gusset.Size.Y) / 2) < tol, "brace on foot")
				assert(math.abs(p.Z) + gusset.Size.Z / 2 < foot.Size.Z / 2, "brace contained")
				local x = pad.CFrame:PointToObjectSpace(gusset.Position).X
				assert(math.abs(x) > (pad.Size.X + gusset.Size.X) / 2, "pad clear")
			end
		end
		assert(pair == 2, "front and rear gussets")
	end
	local room = C.one(C.one(wing, Rooms.Spa), Rooms.Sauna)
	local rest = C.one(spa, "Backrest")
	local rig = N.Kit.Profile.Display.Rig
	local reach = math.max(rig.Head.Z, rig.UpperTorso.Z) / 2
	for _, seat in C.parts(room, "CedarSeat") do
		for _, slat in C.parts(rest, "CedarRest") do
			local p = seat.CFrame:PointToObjectSpace(slat.Position)
			assert(p.Z - slat.Size.Y / 2 > reach, "backrest clears seated body")
		end
	end
	local hooks = C.one(C.one(wing, Rooms.Changing), "ChangingSuite")
	local rail = C.part(C.one(spa, "BathSheet"), "Rail")
	local held = 0
	for _, stop in C.parts(hooks, "RobeStop") do
		local p = rail.CFrame:PointToObjectSpace(stop.Position)
		if math.abs(p.X) < (rail.Size.X + stop.Size.X) / 2 and math.abs(p.Y) + math.abs(p.Z) < tol then
			held += 1
		end
	end
	assert(held == 2, "rail joins two pins")
end

local function check(root: Instance, N: Native, C: Craft)
	local spa = C.one(C.one(root, "Craft"), "Spa")
	local fit = C.hosts(root).fitout
	local wing = C.one(fit, "Wellness")
	local trim = C.one(spa, "BathFittings")
	local tol = N.Kit.Detail.JOINT_TOL
	local sinks, count, csg = 0, 0, 0
	for _, home in fit:GetDescendants() do
		if home.Name == KEY.vanity then
			local room = assert(home.Parent, "bath owner")
			vanity(home, C.one(trim, room.Name), C, tol)
			sinks += 1
		end
	end
	assert(sinks == 9 and #C.parts(trim, "NicheReturn") == 8 and #C.parts(trim, "TapPlate") == 6, "wet rooms")
	pools(spa, wing, C, tol)
	equipment(spa, wing, C, N)
	assert(#C.parts(C.one(spa, "PressureVessels"), "Shoulder") == 3, "three filters")
	local welts = C.parts(C.one(spa, "Poolside"), "FootWelt")
	assert(#welts == 4, "paired daybed feet")
	for _, welt in welts do
		assert(welt.Material == N.P.CognacLeather[1], "leather edge at foot")
		local touches = 0
		for _, bed in C.one(wing, Rooms.Spa):GetChildren() do
			if bed.Name == "Daybed" then
				for _, pad in C.parts(bed, "LegCushion") do
					local p = pad.CFrame:PointToObjectSpace(welt.Position)
					if
						math.abs(p.X) < tol
						and math.abs(p.Y) < tol
						and math.abs(p.Z + (pad.Size.Z + welt.Size.Y) / 2) < tol
					then
						touches += 1
					end
				end
			end
		end
		assert(touches == 1, "foot welt follows the leg pad")
	end
	for _, item in spa:GetDescendants() do
		if item:IsA("BasePart") then
			count += 1
			if item:IsA("UnionOperation") then
				csg += 1
			end
			assert(item.Anchored and not item.Locked and not item.CastShadow, item:GetFullName())
			assert(not item.CanQuery and not item.CanCollide and not item.CanTouch, item:GetFullName())
		else
			assert(item:IsA("Model"), item:GetFullName())
		end
	end
	print(`PASS residence93 craft spa {count} parts, {csg} unions, {sinks} washrooms`)
end

return table.freeze({ check = check })
