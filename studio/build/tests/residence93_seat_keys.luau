--!strict
-- Run the bundled residence93.luau command. Check the original floor-level
-- screening room, retained controls and recovery of both journal generations.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local Pose = require("../../services/ReplicatedStorage/DalbitShared/Residence93Pose")
local crosses = require("./residence93_views").intersects
local axes = Mock.load("return {up = Vector3.yAxis, cf = CFrame.new, vector=Vector3.new}", "viewAxes", {})
local up: Vector3 = axes.up
local Room, A, Tag = Names.Room, Names.Attr, Names.Tag
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))

local function eye(n: Native, seat: BasePart, reclined: boolean): Vector3
	local k, rig = n.Kit, n.Kit.Profile.Display.Rig
	local height = k.Plan.AVATAR_H - k.ClubLife.StrideHipHeight - rig.Head.Y / 2
	local angle = 0
	local shift = rig.UpperTorso.Z / 3
	if reclined then
		local pad = seat:GetAttribute(A.LongPad)
		assert(type(pad) == "number", Names.Pose.Recline)
		local pose = assert(Pose.targets(Names.Pose.Recline, 0, rig.UpperTorso.Z, pad))
		angle, shift = math.rad(pose.pitch - pose.bend), pose.forward
	end
	local span = height - rig.LeftUpperLeg.Z
	return seat.Position
		+ up * (seat.Size.Y / 2 + height - span * (1 - math.cos(angle)))
		+ seat.CFrame.LookVector * (shift - span * math.sin(angle))
end

local function reachable(
	n: Native,
	seat: BasePart,
	keys: Instance,
	kind: string,
	room: Instance,
	origin: Vector3
): number
	local nearest: BasePart? = nil
	local best = math.huge
	for _, p in keys:GetDescendants() do
		if p:IsA("BasePart") and p:HasTag(Tag.Button) and p:GetAttribute(A.Kind) == kind then
			local distance = math.max((seat.Position - p.Position).Magnitude, (origin - p.Position).Magnitude)
			if distance < best then
				nearest, best = p, distance
			end
		end
	end
	assert(nearest and best < n.Kit.Seats.Distance, "unreachable " .. kind)
	local root = seat.Position + up * (seat.Size.Y / 2 + n.Kit.Profile.Display.Rig.LeftUpperLeg.Z)
	for _, p in room:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide and p ~= seat then
			assert(not crosses(p, root, nearest.Position), kind .. " blocked by " .. p:GetFullName())
		end
	end
	return best * n.MetresPerStud
end

local function cinema(n: Native, c: Kit, room: Instance, keys: Instance, origin: CFrame)
	local distance, count = 0, 0
	local actions: { string } = { Names.Device.Cinema, Names.Slide.Screen, Names.Slide.Blackout, Names.Control.Volume }
	local expected = {}
	for _, u in { -25.274, -23.970, -22.630, -21.326 } do
		for _, v in { -36.682, -40.482 } do
			expected[string.format("%.3f/%.3f", u, v)] = true
		end
	end
	for _, seat in room:GetDescendants() do
		if not seat:IsA("Seat") then
			continue
		end
		local at = origin:PointToObjectSpace(seat.Position) * n.MetresPerStud
		local id = string.format("%.3f/%.3f", at.X, -at.Z)
		assert(expected[id] and math.abs(at.Y - 0.4405) < 0.00001, "seat axis " .. id)
		expected[id] = nil
		assert(origin:VectorToObjectSpace(seat.CFrame.LookVector).Z > 0.99999, "facing screen")
		count += 1
		for _, reclined in { false, true } do
			for _, kind in actions do
				distance = math.max(distance, reachable(n, seat, keys, kind, room, eye(n, seat, reclined)))
			end
		end
	end
	-- The full-width crossing stays clear between the two deployed banks.
	local half = n.Kit.Plan.CLEAR_AISLE * n.MetresPerStud / 2
	for _, p in room:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			for _, v in { -38.64 - half, -38.64, -38.64 + half } do
				for _, h in { 0.15, 0.35, 0.7, 1.1, 1.5 } do
					local a = c.offset(origin, -26.5, h, -v)
					local b = c.offset(origin, -19.735, h, -v)
					assert(not crosses(p, a.Position, b.Position), "crossing blocked by " .. p:GetFullName())
				end
			end
		end
	end
	local panel = c.part(c.one(room, "Projection"), "ProjectionSurface")
	local size = panel.Size * n.MetresPerStud
	local at = origin:PointToObjectSpace(panel.Position) * n.MetresPerStud
	assert(math.abs(size.X - 6.32) < 0.00001 and math.abs(size.Y - 2.868) < 0.00001, "sheet")
	assert(math.abs(at.Y - size.Y / 2 - 0.432) < 0.00001 and math.abs(at.Z - 43.98) < 0.00001, "drop")
	assert(count == 8 and next(expected) == nil, "complete seating")
	print("Screening seats, max control m", count, distance)
end

local function storage(): Folder
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	return backup
end

-- Reproduce the compound exchange, including its 33 live member links.
-- Use the fitted pieces as templates so the test also covers existing
-- upholstery, button orientation, paired seats and receiver references.
local function compound(
	root: Folder,
	n: Native,
	modules: { [string]: unknown },
	room: Instance,
	trim: Instance,
	keys: Instance,
	origin: CFrame
)
	local c = modules.Residence93CraftKit :: Kit
	local swap = modules.Residence93FitoutSwap :: typeof(require("../Build/Residence93FitoutSwap"))
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local theatre = modules.Residence93Theatre :: typeof(require("../Build/Residence93Theatre"))
	local removed: { Instance } = {}
	local added: { { item: Instance, home: Instance } } = {}
	local mates: { [Instance]: Instance } = {}
	local function replace(source: Instance): Instance
		table.insert(removed, source)
		local p = source:Clone()
		table.insert(added, { item = p, home = assert(source.Parent, source.Name) })
		return p
	end
	local rise = 1.302 / n.MetresPerStud
	local function rear(part: BasePart): boolean
		return origin:PointToObjectSpace(part.Position).Z * n.MetresPerStud < 38.64
	end
	local function lift(p: BasePart)
		p.CFrame = axes.cf(0, rise, 0) * p.CFrame
	end
	for _, chair in room:GetChildren() do
		if chair.Name == "Recliner" and rear(c.part(chair, "Seat")) then
			local copy = replace(chair)
			mates[c.part(chair, "Seat")] = c.part(copy, "Seat")
			for _, p in copy:GetChildren() do
				if p:IsA("BasePart") then
					lift(p)
				end
			end
		end
	end
	for _, seat in mates do
		local ref = c.one(seat, Names.Ref.Partner)
		assert(ref:IsA("ObjectValue") and ref.Value, "seat pair")
		ref.Value = assert(mates[ref.Value], "missing partner")
	end
	for _, p in trim:GetChildren() do
		if p:IsA("BasePart") and table.find({ "Boss", "HingeCap", "PocketFold", "FeltPocket" }, p.Name) and rear(p) then
			lift(replace(p) :: BasePart)
		end
	end
	local station = c.one(room, "Projection")
	local panel = replace(c.part(station, "ProjectionSurface")) :: BasePart
	local size = panel.Size
	local height = 2.46 / n.MetresPerStud
	panel.Size = axes.vector(size.X * height / size.Y, height, size.Z)
	panel.CFrame = axes.cf(0, (size.Y - height) / 2, 0) * panel.CFrame
	local controls = keys:Clone()
	local function retarget(p: BasePart)
		local ref = c.one(p, Names.Ref.Target)
		assert(ref:IsA("ObjectValue"))
		ref.Value = panel
		if p:GetAttribute(A.Kind) == Names.Slide.Screen then
			p:SetAttribute(A.Travel, (p:GetAttribute(A.Travel) :: Vector3) * (height / size.Y))
		end
	end
	for _, name in { "Roll", "Show" } do
		retarget(replace(c.part(station, name)) :: BasePart)
	end
	for _, p in c.one(controls, Room.Cinema):GetDescendants() do
		if p:IsA("BasePart") then
			if rear(p) then
				lift(p)
			end
			if p.Name == "Roll" or p.Name == "Show" then
				retarget(p)
			end
		end
	end
	local tier = n.model(Mock.new("Folder"), theatre.tier)
	for i = 1, 7 do
		local top = rise * n.MetresPerStud * i / 7
		n.boxAt(tier, "Tread", -23.3, -39.4 + i * 0.235, top / 2, 5.32, 0.235, top, 0, n.P.Walnut)
		n.boxAt(tier, "Nosing", -23.3, -39.4 + i * 0.235, top, 5.32, 0.018, 0.004, 0, n.P.Brass)
		n.boxAt(tier, "Reveal", -23.3, -39.4 + i * 0.235, top - 0.039, 5.32, 0.006, 0.026, 0, n.P.Fin)
	end
	table.insert(added, { item = tier :: Instance, home = room })
	table.insert(added, { item = controls, home = root :: Instance })
	assert(#removed == 31 and #added == 33, "compound inventory")
	local backup = storage()
	local baseline = Snapshot.rows(root, false)
	swap.apply(root, backup, survey.total(baseline), removed, added, function()
		return Snapshot.rows(root, false)
	end)
	return backup, tier, controls, panel, baseline
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, craft: Instance)
	local c = modules.Residence93CraftKit :: Kit
	local api = modules.Residence93SeatKeys :: typeof(require("../Build/Residence93SeatKeys"))
	local theatre = modules.Residence93Theatre :: typeof(require("../Build/Residence93Theatre"))
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local fit = c.hosts(root).fitout
	local suite = c.one(c.one(fit, "Suites"), "Suites")
	local keys = c.one(root, api.root)
	local room, trim = c.one(c.one(fit, "South"), Room.Cinema), c.one(c.one(craft, "South"), Room.Cinema)
	local count, worst = 0, 0
	for _, id in { Room.Suite01, Room.Suite02, Room.Suite03, Room.Suite04, Room.Primary } do
		local main = id == Room.Primary
		local space = if main then c.one(c.one(suite, id), "Bedchamber") else c.one(suite, id)
		local furniture = c.one(space, if main then "Sofa" else Names.Bed)
		for _, p in furniture:GetChildren() do
			if p:IsA("Seat") then
				local kind = if main then Names.Device.Fire else Names.Device.TV
				worst = math.max(worst, reachable(n, p, c.one(keys, id), kind, space, eye(n, p, false)))
				count += 1
			end
		end
	end
	assert(count == 11, "guest beds and sofa")
	print("Beds and sofa seated max control m", worst)
	local origin = frame.cframe(n.Kit.Building, n.Kit.Y0) * n.cf(0, 0, 0)
	assert(room:FindFirstChild(theatre.tier) == nil, "unexpected riser")
	local floor = c.one(c.one(c.one(fit, "Finishes"), "Floors"), Room.Cinema)
	local function fresh(group: Instance)
		return Snapshot.take(room) .. Snapshot.take(trim) .. Snapshot.take(floor) .. Snapshot.take(group)
	end
	local expected = fresh(keys)
	cinema(n, c, room, c.one(keys, Room.Cinema), origin)
	keys.Parent = nil
	local parent, tier, controls, panel, flat = compound(root, n, modules, room, trim, keys, origin)
	local before = Snapshot.rows(root, false)
	local function exchange(interrupted: boolean)
		local backup = storage()
		local stage = theatre.prepare(root, survey.total(before))
		local first = c.parts(tier, "Tread")[1]
		local ref = Mock.new("ObjectValue")
		ref.Value, ref.Parent = first, parent
		assert(not pcall(stage.install, backup) and #backup:GetChildren() == 0, "referenced tread")
		ref:Destroy()
		local changed = stage.install(backup)
		assert(survey.total(changed) == stage.after and fresh(controls) == expected, "theatre parity")
		assert(#tier:GetChildren() == 0 and c.one(room, theatre.tier) == tier, "preserve tier owner")
		assert(c.one(root, api.root) == controls and panel:IsDescendantOf(room), "retained links")
		cinema(n, c, room, c.one(controls, Room.Cinema), origin)
		print("Theatre", stage.pages[1]:match("rows changed [^\n]+"))
		if not interrupted then
			for _, attr in { "OriginalTravel", "OriginalSize" } do
				local found = false
				for _, entry in backup:GetChildren() do
					local original = entry:GetAttribute(attr)
					if original ~= nil then
						entry:SetAttribute(attr, nil)
						assert(not pcall(theatre.restore, root, backup), "incomplete " .. attr)
						entry:SetAttribute(attr, original)
						found = true
						break
					end
				end
				assert(found, attr)
			end
		end
		if interrupted then
			first.Parent = tier
			backup:SetAttribute("State", "Moving")
		end
		assert(theatre.restore(root, backup) == before and first.Parent == tier, "theatre restore")
		return backup
	end
	local first = exchange(false)
	local second = exchange(true)
	local retry = theatre.prepare(root, survey.total(before))
	assert(retry.stage.Parent == nil, "retry after interrupted restore")
	retry.stage:Destroy()
	assert(api.restore(root, parent) == flat, "compound journal recovery")
	first:Destroy()
	second:Destroy()
	parent:Destroy()
	local addition = api.prepare(root, survey.total(flat))
	local backup = storage()
	addition.install(backup)
	assert(fresh(c.one(root, api.root)) == expected, "control-only parity")
	assert(api.restore(root, backup) == flat, "control-only recovery")
	backup:Destroy()
	keys.Parent = root
	print("PASS seat controls, level theatre, retained targets, recovery and retry")
end

return table.freeze({ check = check })
