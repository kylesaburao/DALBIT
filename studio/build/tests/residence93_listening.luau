--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93_south.luau.
-- Measure the fitted room, then exercise the real Edit preview and journal
-- against the same room with straight monitor platforms.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local Plan = require("../Build/Residence93Plan")
local Motion = require("../Build/ResidenceDoorsPlan")
local Door = require("../ResidenceDoor")
type Native = typeof(require("../Build/ResidenceNative"))
type Listening = typeof(require("../Build/Residence93SouthListening"))
type Key = typeof(require("../Build/Residence93SouthListening").names)
type Craft = typeof(require("../Build/Residence93CraftKit"))
type Modules = { [string]: unknown }

local function seals(n: Native, c: Craft, group: Instance)
	local scale, tol = n.MetresPerStud, n.Kit.Detail.JOINT_TOL * n.MetresPerStud
	local count = 0
	for _, w in Plan.walls do
		for _, d in w.doors do
			if d.sound ~= Plan.sound.Listening then
				continue
			end
			local aperture = n.cf(d.centre, w.at, w.base)
			local m = c.one(group, d.name .. "Seal")
			local lo, hi = Plan.recess(d)
			local half = d.width / 2
			local panels = Motion.leaves(d.width, d.centre - half - lo, hi - d.centre - half)
			assert(#c.parts(m, "PocketPile") == #panels and #c.parts(m, "JambBulb") == 2, d.name)
			for _, part in m:GetChildren() do
				assert(part:IsA("BasePart") and not part.CanCollide and not part.CanQuery, part.Name)
				local pose = aperture:ToObjectSpace(part.CFrame)
				local p, r = pose.Position * scale, part.Size * (scale / 2)
				local a, b, f = pose.RightVector, pose.UpVector, pose.LookVector
				local dx = math.abs(a.X) * r.X + math.abs(b.X) * r.Y + math.abs(f.X) * r.Z
				local dy = math.abs(a.Y) * r.X + math.abs(b.Y) * r.Y + math.abs(f.Y) * r.Z
				local dz = math.abs(a.Z) * r.X + math.abs(b.Z) * r.Y + math.abs(f.Z) * r.Z
				-- Reserve the entire head course for the marker and reader.
				assert(
					math.abs(p.X) - dx >= half - tol or p.Y - dy >= d.head + n.Kit.Detail.BRASS_LINE * scale - tol,
					"seal across " .. d.name
				)
				for _, leaf in panels do
					assert(
						p.Y - dy >= d.head or p.Z - dz >= leaf.depth / 2 - leaf.offset + Motion.gap - tol,
						"seal across travel " .. part.Name
					)
				end
			end
			count += 1
		end
	end
	assert(count == 2, "both acoustic doors")
end

-- The runtime tests the segment from character root to prompt against
-- colliders. Use the oriented bounding boxes, including rounded stock.
local function blocks(p: BasePart, origin: Vector3, delta: Vector3): boolean
	local a, b = p.CFrame:PointToObjectSpace(origin), p.CFrame:VectorToObjectSpace(delta)
	local r = p.Size / 2
	local lo, hi = 0, 1
	local function slab(x: number, d: number, half: number): boolean
		if d == 0 then
			return math.abs(x) <= half
		end
		local s, t = (-half - x) / d, (half - x) / d
		lo, hi = math.max(lo, math.min(s, t)), math.min(hi, math.max(s, t))
		return lo <= hi
	end
	return slab(a.X, b.X, r.X) and slab(a.Y, b.Y, r.Y) and slab(a.Z, b.Z, r.Z)
end

local function seating(room: Instance, n: Native, c: Craft, key: Key, group: Instance)
	local main = c.part(c.one(group, key.sofa), key.dial)
	local corner = c.part(c.one(group, key.chaise), key.dial)
	local aligned: Seat? = nil
	local near, reached, worst = math.huge, 0, 0
	local all = room:GetDescendants()
	for _, seat in all do
		if not seat:IsA("Seat") then
			continue
		end
		-- Nominal R15 weld height used by residence93_support.
		local origin = seat.Position + seat.CFrame.UpVector * (seat.Size.Y / 2 + 1.5)
		local distance = (main.Position - origin).Magnitude
		if distance < near then
			near, aligned = distance, seat
		end
		local dial = if distance < (corner.Position - origin).Magnitude then main else corner
		local delta = dial.Position - origin
		assert(delta.Magnitude <= n.Kit.Seats.Distance, seat:GetFullName() .. " out of reach")
		for _, piece in all do
			if piece:IsA("BasePart") and piece.CanCollide and piece.Parent ~= dial.Parent then
				assert(not blocks(piece, origin, delta), "blocked dial " .. piece:GetFullName())
			end
		end
		reached += 1
		worst = math.max(worst, delta.Magnitude)
	end
	assert(reached == 7 and aligned ~= nil, "listening seats")
	print("Seated volume", reached, "worst reach m", worst * n.MetresPerStud)
	local top = c.part(c.one(room, "ListeningDesk"), "Walnut")
	for _, model in room:GetChildren() do
		if model.Name == key.tower then
			local base = c.part(model, key.foot)
			local aim = base.CFrame:PointToObjectSpace(aligned.Position)
			assert(math.abs(aim.X) <= n.Kit.Detail.JOINT_TOL and aim.Z < 0, "platform misses centre cushion")
			assert(#c.parts(model, "IsolationCollar") == #c.parts(model, key.coupler), "isolated platform")
			local localBase = top.CFrame:ToObjectSpace(base.CFrame)
			local half = (
				math.abs(localBase.RightVector.X) * base.Size.X + math.abs(localBase.LookVector.X) * base.Size.Z
			) / 2
			assert(math.abs(localBase.Position.X) > top.Size.X / 2 + half, "stand intersects console")
			for _, dome in c.parts(model, "Dome") do
				local p = base.CFrame:PointToObjectSpace(dome.Position)
				assert(math.abs(p.X) <= n.Kit.Detail.JOINT_TOL and p.Z < 0, "driver off axis")
			end
		end
	end
end

local function geometry(room: Instance, n: Native, c: Craft, key: Key)
	local group = c.one(room, key.care)
	seals(n, c, group)
	seating(room, n, c, key, group)
	local counter = c.part(c.one(c.one(room, "BassGallery"), "Sideboard"), "Counter")
	local cleaner = c.one(group, key.cleaner)
	local tray = c.part(cleaner, "CareTray")
	local pos = counter.CFrame:PointToObjectSpace(tray.Position)
	assert(math.abs(pos.Y - (tray.Size.Y + counter.Size.Y) / 2) <= n.Kit.Detail.JOINT_TOL, "cleaner off worktop")
	assert(
		2 * math.abs(pos.X) + tray.Size.X < counter.Size.X and 2 * math.abs(pos.Z) + tray.Size.Z < counter.Size.Z,
		"tray overhang"
	)
	for _, item in { "WashPlatter", "SuctionArm", "WetRecord", "BrushGrip", "CleaningFluid", "DryRecord" } do
		c.part(cleaner, item)
	end
	local island = c.one(room, "RecordIsland")
	local cabinet = c.part(island, "Carcass")
	local shelves = c.one(group, key.shelves)
	local highest, lowest = -math.huge, math.huge
	for _, bin in island:GetChildren() do
		if bin.Name == "RecordBin" then
			local sleeve = c.part(bin, "Sleeve")
			highest = math.max(highest, sleeve.Position.Y + sleeve.Size.Y / 2)
		end
	end
	for _, shelf in c.parts(shelves, "WalnutShelf") do
		local rel = cabinet.CFrame:PointToObjectSpace(shelf.Position)
		assert(rel.Z - shelf.Size.Z / 2 >= -cabinet.Size.Z / 2, "shelf intrudes into browsing space")
		lowest = math.min(lowest, shelf.Position.Y - shelf.Size.Y / 2)
	end
	assert(highest > -math.huge and lowest > highest, "shelf hits record bins")
	assert(#c.parts(shelves, "BoundAlbum") > 0 and #c.parts(shelves, "Gatefold") > 0, "empty shelving")
	assert(#c.parts(shelves, "WoolBed") > 0 and #c.parts(shelves, "DiffuserFin") > 0, "missing absorption")
end

local function exchange(room: Instance, n: Native, modules: Modules, listening: Listening, c: Craft)
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local swap = modules.Residence93ListeningSwap :: typeof(require("../Build/Residence93ListeningSwap"))
	local onFrame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	local k, key = n.Kit, listening.names
	local root = k.folder(k.folder(Mock.workspace, k.WorldRoots.Dalbit), k.Residence.Root)
	room.Parent = k.folder(k.folder(root, survey.names.group), "South")
	local mt = assert(getmetatable(Mock.new("Model")))
	local previous = rawget(mt, "GetPivot")
	rawset(mt, "GetPivot", function()
		return n.cf(0, 0, 0)
	end)
	local run = Mock.new("RunService")
	run.IsStudio = function()
		return true
	end
	run.IsRunning = function()
		return false
	end
	run.Parent = Mock.game
	onFrame.set(room, k.Building, k.Y0)
	local expected = Snapshot.take(room)
	local fresh = Mock.new("Folder")
	for _, item in room:GetChildren() do
		if item.Name == key.tower or item.Name == key.care then
			item.Parent = fresh
		end
	end
	local desk = c.one(room, "ListeningDesk")
	local originals = listening.pair(room)
	-- The model mock has no Clone. Give the diff its own matching pair.
	local copies = listening.pair(Mock.new("Folder"))
	for index, model in originals do
		onFrame.set(model, k.Building, k.Y0)
		onFrame.set(copies[index], k.Building, k.Y0)
		local mock = (model :: unknown) :: { [string]: unknown }
		rawset(mock, "Clone", function()
			return copies[index]
		end)
	end
	local baseline = Snapshot.rows(root, false)
	local plan = swap.prepare(root, survey.total(baseline))
	assert(
		plan.stage.Parent == nil and #plan.pages > 0 and Snapshot.rows(root, false) == baseline,
		"preview mutated room"
	)
	assert(Snapshot.take(plan.stage) == Snapshot.take(fresh), "framed exchange differs from fitted room")
	local backup = k.folder(Mock.ServerStorage, "ListeningBackup")
	local link = Mock.new("ObjectValue")
	link.Value = c.part(originals[1], key.foot)
	link.Parent = Mock.ServerStorage
	assert(not pcall(plan.install, backup) and #backup:GetChildren() == 0, "accepted live reference")
	link:Destroy()
	local group = c.one(c.one(plan.stage, room:GetFullName()), key.care)
	local dial = c.part(c.one(group, key.sofa), key.dial)
	dial:RemoveTag(Names.Tag.Button)
	assert(not pcall(plan.install, backup), "accepted missing seat dial")
	dial:AddTag(Names.Tag.Button)
	assert(survey.total(plan.install(backup)) == plan.after and Snapshot.take(room) == expected, "installed forecast")
	assert(c.one(room, desk.Name) == desk, "replaced player")
	assert(swap.restore(root, backup) == baseline, "recovery snapshot")
	for _, speaker in originals do
		assert(speaker.Parent == room, "lost original speaker")
	end
	print(
		"PASS listening swap",
		survey.inventory(fresh),
		"installed parts replacing",
		survey.inventory(originals[1]) * #originals
	)
	rawset(mt, "GetPivot", previous)
	run:Destroy()
end

local function check(
	room: Instance,
	n: Native,
	form: typeof(require("../Build/Residence93Form")),
	listening: Listening,
	...: string
)
	local modules: Modules = {
		["../Kit"] = n.Kit,
		["../Snapshot"] = Snapshot,
		["../BuildNames"] = require("../BuildNames"),
		["../ResidenceDoor"] = Door,
		ResidenceNative = n,
		Residence93Names = Names,
		Residence93Form = form,
		Residence93SouthListening = listening,
		ResidenceRooms = require("../Build/ResidenceRooms"),
		-- The whole-apartment preflight has no role in a detail forecast.
		ResidenceArt = {},
		ResidenceShell = {},
		ResidenceCeilings = {},
		ResidenceLights = {},
		ResidenceGallery = {},
		ResidenceGalleryPlan = {},
	}
	local sources = { ... }
	for i, name in
		{
			"../BuildingFrame",
			"OnFrame",
			"Residence93FitoutSurvey",
			"Residence93CraftKit",
			"Residence93FitoutSwap",
			"Residence93DetailSwap",
			"Residence93ListeningSwap",
		}
	do
		modules[name] = Mock.load(sources[i], name, modules)
	end
	local c = modules.Residence93CraftKit :: Craft
	geometry(room, n, c, listening.names)
	exchange(room, n, modules, listening, c)
end

return table.freeze({ check = check })
