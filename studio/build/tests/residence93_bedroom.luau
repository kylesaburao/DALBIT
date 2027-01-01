--!strict
-- Run with the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Check the actual fitted room and the focused, reversible Edit installation.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local N = require("../Build/Residence93Names")
local Reel = require("../Build/Residence93Reel")
local Plan = require("../Build/Residence93Plan")
local OLED = Reel.name
local vector = Mock.load("return Vector3.new", "dimensions", {})
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))

-- Conservative extents in the bed or hearth axes, including inclined stock.
local function bounds(frame: CFrame, part: BasePart): (Vector3, Vector3)
	local relative = frame:ToObjectSpace(part.CFrame)
	local x = relative.RightVector * part.Size.X
	local y = relative.UpVector * part.Size.Y
	local z = relative.LookVector * part.Size.Z
	local function reach(a: number, b: number, d: number)
		return (math.abs(a) + math.abs(b) + math.abs(d)) / 2
	end
	local half = vector(reach(x.X, y.X, z.X), reach(x.Y, y.Y, z.Y), reach(x.Z, y.Z, z.Z))
	return relative.Position - half, relative.Position + half
end

local function clearance(room: Instance, n: Native, c: Kit, fire: Instance, tv: Instance, trim: Instance)
	local m, tolerance = n.MetresPerStud, n.Kit.Detail.JOINT_TOL
	local aisle = n.Kit.Plan.CLEAR_AISLE
	local king, sofa = c.one(room, "King"), c.one(room, "Sofa")
	local bed, panel = c.part(king, "Recess"), c.part(tv, OLED.panel)
	local axis = bed.CFrame:ToObjectSpace(panel.CFrame)
	assert(
		math.abs(axis.Position.X) < tolerance and axis.LookVector.Z > 1 - tolerance and axis.Position.Z < 0,
		"TV faces the bed"
	)
	assert(panel:HasTag(N.Tag.Fabric) and panel.Size.Y * m <= Reel.leader + tolerance * m, "parked OLED")
	assert(not panel.CanCollide and not panel.CanTouch and not panel.CastShadow, "non-contact display")
	local bar, plate = c.part(tv, OLED.bar), c.part(tv, OLED.mount)
	local _, top = bounds(plate.CFrame, plate)
	local bottom = bounds(plate.CFrame, bar)
	assert(math.abs((top.Y - bottom.Y) * m - Reel.casing) < tolerance * m, "bar flush")
	local _, endAt = bounds(panel.CFrame, bed)
	assert(endAt.Z < 0, "in front of bed")
	local foot, drape = math.huge, math.huge
	for _, p in room:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local a, b = bounds(panel.CFrame, p)
		if p:IsDescendantOf(king) then
			foot = math.min(foot, -b.Z - bar.Size.Z / 2)
		elseif p.Parent ~= nil and p.Parent.Name == "CurtainPocket" and a.Z > 0 and math.abs(a.X) < panel.Size.X then
			drape = math.min(drape, a.Z - bar.Size.Z / 2)
		end
	end
	assert(foot >= aisle and drape >= aisle and drape < math.huge, "aisles clear both sides of deployed TV")
	local cinema = c.part(tv, OLED.movie)
	local blackouts, lamps = 0, 0
	for _, item in room:GetDescendants() do
		if item:HasTag(N.Tag.Button) and item:GetAttribute(N.Attr.Kind) == N.Slide.Blackout then
			blackouts += 1
		elseif item:IsDescendantOf(king) and item:HasTag(N.Tag.Light) then
			lamps += 1
		end
	end
	assert(blackouts == 3 and lamps == 3, "north, east, diagonal and both lamps plus the headboard strip")
	for _, seat in c.parts(king, "Rest") do
		local distance = math.huge
		for _, key in c.parts(tv, OLED.power) do
			distance = math.min(distance, (seat.Position - key.Position).Magnitude)
		end
		assert(distance < n.Kit.Seats.Distance, "bedside reach")
		assert((seat.Position - cinema.Position).Magnitude < n.Kit.Seats.Distance, "shared cinema key reach")
	end
	local coals = c.part(fire, "Coals")
	local centre = 0
	for _, seat in sofa:GetChildren() do
		if seat:IsA("Seat") then
			local point = coals.CFrame:PointToObjectSpace(seat.Position)
			assert(
				point.Z < 0 and coals.CFrame:ToObjectSpace(seat.CFrame).LookVector.Z > 0,
				"mutual hearth / sofa view"
			)
			if math.abs(point.X) < seat.Size.X / 2 then
				centre += 1
			end
		end
	end
	assert(centre == 1, "aim at centre cushion")
	local surround, back = c.part(trim, "Surround"), c.part(fire, "Back")
	local joint = back.CFrame:PointToObjectSpace(surround.Position)
	assert(math.abs(joint.Z - (back.Size.Z + surround.Size.Y) / 2) < tolerance, "applied panelling follows back")
	local stone = c.part(fire, "Stone")
	local bedside = math.huge
	local function offset(frame: CFrame, p: BasePart): number
		local a, b = bounds(frame, p)
		local lo, hi = bounds(frame, stone)
		local dx = math.max(0, a.X - hi.X, lo.X - b.X)
		local dz = math.max(0, a.Z - hi.Z, lo.Z - b.Z)
		return math.sqrt(dx ^ 2 + dz ^ 2)
	end
	for _, p in king:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local gap = math.max(offset(stone.CFrame, p), offset(bed.CFrame, p))
		bedside = math.min(bedside, gap)
	end
	local ground = n.cf(0, 0, 0)
	local rear = math.huge
	for _, group in { fire, trim } do
		for _, p in group:GetChildren() do
			if p:IsA("BasePart") and (group == fire or p == surround) then
				local _, b = bounds(ground, p)
				rear = math.min(rear, -b.Z * m - Plan.rooms.Sitting.v1 - Plan.typical / 2)
			end
		end
	end
	print("Bedroom aisles (m) bed-TV / curtain-TV / wall-hearth / bed-hearth", foot * m, drape * m, rear, bedside * m)
	assert(rear >= aisle * m and bedside >= aisle, "dressing and bedside turns")
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, craft: Instance)
	local api = modules.Residence93BedroomSwap :: typeof(require("../Build/Residence93BedroomSwap"))
	local c = modules.Residence93CraftKit :: Kit
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local r = modules.Residence93 :: typeof(require("../Build/Residence93"))
	local group = c.one(c.one(c.hosts(root).fitout, "Suites"), "Suites")
	local room = c.one(c.one(group, N.Room.Primary), "Bedchamber")
	local trim = c.one(c.one(craft, "Suites"), N.Room.Primary)
	local fire, tv = c.one(room, "LinearHearth"), c.one(room, OLED.unit)
	-- Exercise just these two branches against the real Edit entrypoint.
	local sample = Mock.new("Folder")
	local world = root.Parent
	root.Parent = nil
	sample.Name, sample.Parent = root.Name, world
	local folder = n.Kit.folder
	local fit = folder(folder(folder(sample, survey.names.group), "Suites"), "Suites")
	local originalRoom, originalCraft = room.Parent, trim.Parent
	room.Parent = folder(fit, N.Room.Primary)
	trim.Parent = folder(folder(sample, craft.Name), "Suites")
	local expected = Snapshot.rows(sample, false)
	local protect = c.one(room, "King")
	-- Supply only the outgoing survey shape. The two real output tags
	-- and references are required. Retain all the unrelated desk pegs.
	tv.Parent = nil
	local extra: { BasePart } = {}
	local function part(name: string): BasePart
		local p = Mock.new("Part")
		p.Anchored, p.Name, p.Parent = true, name, fire
		p.CFrame = c.part(fire, "Back").CFrame
		table.insert(extra, p)
		return p
	end
	part("MediaFrame")
	r.device(part(OLED.power), part("GalleryDisplay"), N.Device.TV, N.Room.Primary)
	-- Populate the original full-width stone tray from the Edit count.
	for _ = #fire:GetChildren() + 1, 41 do
		part("Pebble")
	end
	local baseline = Snapshot.rows(sample, false)
	local p = api.prepare(sample, survey.total(baseline))
	local staged = c.one(p.stage, room:GetFullName())
	local panel = c.part(c.one(staged, OLED.unit), OLED.panel)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	panel:RemoveTag(N.Tag.Fabric)
	assert(not pcall(p.install, backup) and #backup:GetChildren() == 0, "reject disabled feed before transfer")
	panel:AddTag(N.Tag.Fabric)
	local rows = p.install(backup)
	assert(c.one(room, "King") == protect and fire:IsDescendantOf(backup), "keep bed and archive hearth")
	assert(rows == expected and survey.total(rows) == p.after, "installed geometry matches fresh")
	assert(c.one(room, OLED.unit) == panel.Parent and #p.pages > 0, "staged assembly identity")
	assert(api.restore(sample, backup) == baseline and fire.Parent == room, "restore fitted wall and trim")
	assert(c.one(trim, "Surround").Parent == trim and not pcall(api.restore, sample, backup), "journal single use")
	local nextBackup = Mock.new("Folder")
	nextBackup.Parent = Mock.ServerStorage
	local second = api.prepare(sample, survey.total(baseline))
	assert(second.install(nextBackup) == expected and fire:IsDescendantOf(nextBackup), "bedroom reinstall")
	assert(api.restore(sample, nextBackup) == baseline and fire.Parent == room, "bedroom second restore")
	nextBackup:Destroy()
	for _, piece in extra do
		piece:Destroy()
	end
	tv.Parent, room.Parent, trim.Parent = room, originalRoom, originalCraft
	backup:Destroy()
	sample:Destroy()
	root.Parent = world
	print("PASS reversible bedroom stage, forecast, powered TV and hearth")
end

local function geometry(root: Folder, n: Native, c: Kit, craft: Instance)
	local fit = c.hosts(root).fitout
	local suites = c.one(c.one(fit, "Suites"), "Suites")
	local room = c.one(c.one(suites, N.Room.Primary), "Bedchamber")
	local trim = c.one(c.one(craft, "Suites"), N.Room.Primary)
	local tv, fire = c.one(room, OLED.unit), c.one(room, "LinearHearth")
	clearance(room, n, c, fire, tv, trim)
	require("./residence93_views").check(c.one(suites, N.Room.Primary), trim, n, c)
	local mount = c.part(tv, OLED.mount)
	local nearest = math.huge
	local finishes = c.one(fit, "Finishes")
	for _, p in c.one(finishes, "Lights"):GetDescendants() do
		if p:IsA("BasePart") then
			local a, b = bounds(mount.CFrame, p)
			local dx = math.max(0, a.X - mount.Size.X / 2, -b.X - mount.Size.X / 2)
			local dz = math.max(0, a.Z - mount.Size.Z / 2, -b.Z - mount.Size.Z / 2)
			nearest = math.min(nearest, math.sqrt(dx ^ 2 + dz ^ 2))
		end
	end
	assert(nearest > 0 and nearest < math.huge, "cassette fouls overhead lighting")
	local seated = false
	for _, face in c.one(finishes, "Ceilings"):GetDescendants() do
		if face:IsA("BasePart") then
			local contact = face.CFrame:PointToObjectSpace(mount.Position)
			if
				math.abs(contact.X) <= face.Size.X / 2
				and math.abs(contact.Z) <= face.Size.Z / 2
				and math.abs(contact.Y + (mount.Size.Y + face.Size.Y) / 2) < n.Kit.Detail.JOINT_TOL
			then
				seated = true
			end
		end
	end
	assert(seated, "mount meets ceiling")
	print(
		"Bedroom TV and fire parts / overhead clearance (m)",
		#tv:GetChildren(),
		#fire:GetChildren(),
		nearest * n.MetresPerStud
	)
end
return table.freeze({ check = check, geometry = geometry })
