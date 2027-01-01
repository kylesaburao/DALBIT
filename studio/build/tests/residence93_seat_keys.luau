--!strict
-- Run the bundled residence93.luau command. Measure seated sightlines in
-- both postures, then compare a fresh build with an installed refit.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local Plan = require("../Build/Residence93Plan")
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

local function cinema(n: Native, c: Kit, room: Instance, keys: Instance, trim: Instance)
	local panel = c.part(c.one(room, "Projection"), "ProjectionSurface")
	local rig = n.Kit.Profile.Display.Rig
	local seats: { BasePart } = {}
	for _, p in room:GetDescendants() do
		if p:IsA("Seat") then
			table.insert(seats, p)
		end
	end
	assert(#seats == 8, "screening capacity")
	local distance, rays, clearance = 0, 0, math.huge
	assert(math.abs(panel.Size.X / panel.Size.Y - 6.32 / 2.868) < 0.00001, "screen aspect")
	for _, seat in seats do
		for _, reclined in { false, true } do
			local origin = eye(n, seat, reclined)
			local actions: { string } =
				{ Names.Device.Cinema, Names.Slide.Screen, Names.Slide.Blackout, Names.Control.Volume }
			for _, kind in actions do
				distance = math.max(distance, reachable(n, seat, keys, kind, room, origin))
			end
			for _, x in { -0.48, 0, 0.48 } do
				for _, y in { -0.5, -0.25, 0, 0.48 } do
					local aim = panel.Position
						+ panel.CFrame.RightVector * (x * panel.Size.X)
						+ up * (y * panel.Size.Y)
						+ panel.CFrame.LookVector * (panel.Size.Z / 2)
					for _, list in { room, trim, keys } do
						for _, p in list:GetDescendants() do
							if p:IsA("BasePart") and p.Transparency < 1 and p ~= panel then
								assert(not crosses(p, origin, aim), "screen blocked by " .. p:GetFullName())
							end
						end
					end
					for _, other in seats do
						if other == seat then
							continue
						end
						for _, lean in { false, true } do
							local head = eye(n, other, lean)
							-- At the far edge of each front head, even a ray
							-- along exactly the same axis must clear the top.
							local localHead = panel.CFrame:PointToObjectSpace(head)
							local depth = panel.CFrame:PointToObjectSpace(origin).Z
							local otherDepth = localHead.Z + rig.Head.Z / 2
							if
								panel.CFrame:PointToObjectSpace(other.Position).Z
									- panel.CFrame:PointToObjectSpace(seat.Position).Z
								> rig.Head.Z
							then
								local t = (otherDepth - depth) / (-panel.Size.Z / 2 - depth)
								local margin = origin.Y + t * (aim.Y - origin.Y) - head.Y - rig.Head.Y / 2
								clearance = math.min(clearance, margin * n.MetresPerStud)
								assert(margin > 0, `occupied sightline margin {margin} at {t}`)
							end
							local ray = aim - origin
							local along = math.clamp(
								(head.Y - origin.Y) * ray.Y + (head.X - origin.X) * ray.X + (head.Z - origin.Z) * ray.Z,
								0,
								ray.Magnitude ^ 2
							)
							local gap = (origin + ray * (along / ray.Magnitude ^ 2) - head).Magnitude
							assert(gap > rig.Head.Y / 2, "front head obscures screen")
						end
					end
					rays += 1
				end
			end
		end
	end
	print("Screening room rays, max control m, min head clearance m", rays, distance, clearance)
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, craft: Instance)
	local c = modules.Residence93CraftKit :: Kit
	local api = modules.Residence93SeatKeys :: typeof(require("../Build/Residence93SeatKeys"))
	local south = modules.Residence93SouthWest :: typeof(require("../Build/Residence93SouthWest"))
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
	cinema(n, c, room, c.one(keys, Room.Cinema), trim)
	local tier = c.one(room, south.tier)
	local treads = c.parts(tier, "Tread")
	table.sort(treads, function(a, b)
		return a.Size.Y < b.Size.Y
	end)
	assert(#treads == 7, "riser count")
	local height = 0
	for _, p in treads do
		assert(p.CanCollide and p.Size.Y - height < n.Kit.Profile.Display.Rig.LeftUpperLeg.Z, "unwalkable tread")
		height = p.Size.Y
	end
	assert((height + n.Kit.Plan.AVATAR_H) * n.MetresPerStud < Plan.rooms.Cinema.ceiling, "standing headroom")
	local expected = Snapshot.take(room) .. Snapshot.take(trim) .. Snapshot.take(keys)
	local seam = frame.cframe(n.Kit.Building, n.Kit.Y0) * n.cf(0, south.divide, 0)
	local saved: { [BasePart]: CFrame } = {}
	local function lower(p: BasePart)
		saved[p] = p.CFrame
		p.CFrame = axes.cf(0, -height, 0) * p.CFrame
	end
	for _, chair in room:GetChildren() do
		if chair.Name == south.chair and seam:PointToObjectSpace(c.part(chair, "Seat").Position).Z < 0 then
			for _, p in chair:GetChildren() do
				if p:IsA("BasePart") then
					lower(p)
				end
			end
		end
	end
	for _, p in trim:GetChildren() do
		if
			p:IsA("BasePart")
			and seam:PointToObjectSpace(p.Position).Z < 0
			and table.find({ "HingeCap", "Boss", "PocketFold", "FeltPocket" }, p.Name)
		then
			lower(p)
		end
	end
	local station = c.one(room, "Projection")
	local panel, roll = c.part(station, "ProjectionSurface"), c.part(station, "Roll")
	local size, sheetFrame, travel = panel.Size, panel.CFrame, roll:GetAttribute(A.Travel) :: Vector3
	panel.Size = axes.vector(6.32 / n.MetresPerStud, 2.868 / n.MetresPerStud, size.Z)
	panel.CFrame = axes.cf(0, (size.Y - panel.Size.Y) / 2, 0) * sheetFrame
	roll:SetAttribute(A.Travel, travel * (panel.Size.Y / size.Y))
	keys.Parent, tier.Parent = nil, nil
	local before = Snapshot.rows(root, false)
	local stage = api.prepare(root, survey.total(before))
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local changed = stage.install(backup)
	assert(survey.total(changed) == stage.after, "seat forecast")
	assert(
		Snapshot.take(room) .. Snapshot.take(trim) .. Snapshot.take(c.one(root, api.root)) == expected,
		"seat stage equivalence"
	)
	assert(api.restore(root, backup) == before, "seat journal restore")
	for p, cf in saved do
		assert(p:IsDescendantOf(root), "missing original")
		p.CFrame = cf
	end
	assert(panel.Parent == station and roll.Parent == station, "projection restore")
	panel.Size, panel.CFrame = size, sheetFrame
	roll:SetAttribute(A.Travel, travel)
	keys.Parent, tier.Parent = root, room
	backup:Destroy()
	print("PASS seat controls and tier", stage.pages[1]:match("rows changed [^\n]+"))
end

return table.freeze({ check = check })
