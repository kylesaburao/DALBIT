--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Check ornament against the fitted South hosts before the final world turn.
local R = require("../Build/Residence93Names").Room
type Native = typeof(require("../Build/ResidenceNative"))
type Craft = typeof(require("../Build/Residence93CraftKit"))

local function parts(root: Instance, label: string): { BasePart }
	local list: { BasePart } = {}
	for _, item in root:GetDescendants() do
		if item.Name == label and item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	assert(#list > 0, root:GetFullName() .. " missing " .. label)
	return list
end

local function count(root: Instance, label: string, class: string): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item.Name == label and item:IsA(class) then
			n += 1
		end
	end
	assert(n > 0, root:GetFullName() .. " missing " .. label)
	return n
end

local function check(root: Instance, N: Native, C: Craft)
	local host = C.one(C.hosts(root).fitout, "South")
	local trim = C.one(C.one(root, "Craft"), host.Name)
	local total, unions = 0, 0
	for _, m in trim:GetChildren() do
		local room = C.one(host, m.Name)
		assert(room.Name ~= R.WC3, "powder room belongs to the wellness package")
		local n = 0
		for _, part in m:GetDescendants() do
			assert(part:IsA("BasePart") and not part:IsA("Seat"), part:GetFullName())
			assert(part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery, part.Name)
			assert(not part.CastShadow and #part:GetTags() == 0, part.Name .. " casts or binds")
			if part:IsA("UnionOperation") then
				unions += 1
			end
			n += 1
		end
		print("South trim", room.Name, n)
		assert(n > 0, m.Name)
		total += n
		for _, item in room:GetDescendants() do
			if item.Name == "Sofa" then
				for _, arm in parts(item, "Arm") do
					local found = false
					for _, piece in parts(m, "SaddleLeather") do
						local delta = arm.CFrame:PointToObjectSpace(piece.Position)
						if math.abs(delta.X) < arm.Size.X / 2 and math.abs(delta.Z) < arm.Size.Z / 2 then
							assert(
								not found
									and math.abs(delta.Y - (arm.Size.Y + piece.Size.Y) / 2)
										<= N.Kit.Detail.JOINT_TOL,
								"arm contact"
							)
							assert(math.abs(delta.Z) + piece.Size.Z / 2 < arm.Size.Z / 2, "arm overhang")
							found = true
						end
					end
					assert(found, item:GetFullName() .. " arm")
				end
			end
		end
	end
	local function pair(key: string): (Instance, Instance)
		return C.one(host, key), C.one(trim, key)
	end
	local function same(a: number, b: number, what: string)
		assert(math.abs(a - b) <= N.Kit.Detail.JOINT_TOL, what .. " gap " .. (a - b))
	end
	local bar, service = pair(R.Bar)
	assert(#parts(service, "SwivelRace") == count(bar, "CounterChair", "Model"), "stool bearings")
	local stone = C.part(C.one(bar, "StoneCounter"), "StoneInlay")
	local tray = C.part(service, "ServiceTray")
	local landing = stone.CFrame:PointToObjectSpace(tray.Position)
	same(landing.Y, (tray.Size.Y - stone.Size.Y) / 2, "tray meets worktop")
	assert(
		math.abs(landing.X) + tray.Size.X / 2 < stone.Size.X / 2
			and math.abs(landing.Z) + tray.Size.Z / 2 < stone.Size.Z / 2,
		"tray footprint"
	)
	for _, switch in parts(bar, "Dimmer") do
		local p = tray.CFrame:PointToObjectSpace(switch.Position)
		assert(math.abs(p.Z) > (tray.Size.Z + switch.Size.Z) / 2, "dimmer covered")
	end
	local piano, straps = pair(R.Piano)
	assert(
		#parts(straps, "HingeLeaf") == #parts(piano, "Hinge") and #parts(straps, "Handwheel") == #parts(piano, "Plinth"),
		"piano hardware"
	)
	local cinema, seating = pair(R.Cinema)
	local chairs = count(cinema, "Recliner", "Model")
	local bosses = parts(seating, "Boss")
	assert(#parts(seating, "FeltPocket") == chairs and #bosses == 2 * chairs, "recliner trim")
	for i, a in bosses do
		for j = i + 1, #bosses do
			local b = bosses[j]
			local p = a.CFrame:PointToObjectSpace(b.Position)
			if math.sqrt(p.Y ^ 2 + p.Z ^ 2) < (a.Size.Y + b.Size.Y) / 2 then
				assert(math.abs(p.X) > (a.Size.X + b.Size.X) / 2, "paired recliner caps overlap")
			end
		end
	end
	local micRoom, singing = pair(R.Karaoke)
	assert(#parts(singing, "GripFerrule") == 2 * #parts(micRoom, "Microphone"), "microphone ferrules")
	assert(#parts(singing, "ButtonSurround") == #parts(micRoom, "SeatedQueue"), "remote access")
	for _, key in { R.Karaoke, R.Records } do
		local room, ends = pair(key)
		assert(#parts(ends, "BoundEnd") == 2 * count(room, "Crescent", "Model"), "all crescent returns")
	end
	for _, key in { R.Records, R.Listening } do
		local room, bin = pair(key)
		assert(#parts(bin, "JacketBand") == #parts(room, "Sleeve"), "record jacket coverage")
	end
	local room, music = pair(R.Listening)
	local panel = C.part(C.one(room, "UpholsteredReturn"), "Panel")
	local jacket = C.part(music, "Slipcase")
	local pos = panel.CFrame:PointToObjectSpace(jacket.Position)
	same(-pos.Z, (panel.Size.Z + jacket.Size.Y) / 2, "oak backing seats on return")
	assert(
		math.abs(pos.X) + jacket.Size.X / 2 < panel.Size.X / 2
			and math.abs(pos.Y) + jacket.Size.Z / 2 < panel.Size.Y / 2,
		"jacket footprint"
	)
	local lp = C.part(music, "Record")
	local centre = panel.CFrame:PointToObjectSpace(lp.Position)
	same(-centre.Z, (panel.Size.Z + lp.Size.X) / 2, "record seats on return")
	assert(
		math.abs(centre.X) + lp.Size.Y / 2 < panel.Size.X / 2 and math.abs(centre.Y) + lp.Size.Z / 2 < panel.Size.Y / 2,
		"record footprint"
	)
	local turntable = C.one(C.one(room, "ListeningDesk"), "Turntable")
	local foot = C.part(music, "CuePost")
	local base = C.part(turntable, "SuspendedBase")
	local point = base.CFrame:PointToObjectSpace(foot.Position)
	same(point.Y, (base.Size.Y + foot.Size.X) / 2, "cue lift meets plinth")
	local platter = C.part(turntable, "Rim")
	local gap = platter.CFrame:PointToObjectSpace(foot.Position)
	assert(math.sqrt(gap.Y ^ 2 + gap.Z ^ 2) > (foot.Size.Y + platter.Size.Y) / 2, "cue post blocks platter")
	local dial = C.part(turntable, "Start")
	local ring = C.part(music, "StartBezel")
	local dz = dial.CFrame:PointToObjectSpace(ring.Position)
	same(dz.Y, 0, "start bezel aligned")
	same(dz.Z, 0, "start bezel aligned")
	assert(ring.Size.X < dial.Size.X and ring.Size.Y > dial.Size.Y, "start key exposed")
	assert(#parts(music, "HornCap") == count(room, "Floorstander", "Model"), "speaker crowns")
	local wagashi, tasting = pair(R.Wagashi)
	local knives = parts(tasting, "BlackwoodKnife")
	local caddy = parts(wagashi, "TeaCaddy")[1]
	for _, knife in knives do
		same(knife.Position.Y - knife.Size.Y / 2, caddy.Position.Y - caddy.Size.X / 2, "knife meets table")
	end
	local displayed = 0
	for _, dish in parts(wagashi, "Dish") do
		if dish.Parent == caddy.Parent then
			displayed += 1
		end
	end
	assert(#knives == displayed, "only displayed sweets")
	local alcove, windows = pair(R.Alcove)
	assert(#parts(windows, "TeaMat") == #parts(alcove, "TeaTray"), "tea tables")
	print("PASS residence93 craft South", total, "parts", unions, "CSG")
end

return table.freeze({ check = check })
