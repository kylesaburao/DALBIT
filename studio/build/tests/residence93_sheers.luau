--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Measure each installed light against the expanded cloth, without using
-- the curtain generator's schedule. Exercise a focused Edit journal too.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local R = require("../Build/Residence93Names")
local Rules = require("../../services/ReplicatedStorage/DalbitShared/Residence93Rules")
local Rooms = require("../Build/ResidenceRooms")
local Floor = require("../Build/ResidenceFloorsPlan")
local Upper = require("../Build/Residence93StructurePlan")
local Room = R.Room
type Native = typeof(require("../Build/ResidenceNative"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))
type Sheers = typeof(require("../Build/Residence93Sheers"))
type Interval = { lo: number, hi: number }
local A, SHEER = R.Attr, R.Slide.Sheer

local function target(button: BasePart): Model
	local ref = button:FindFirstChild(R.Ref.Target)
	assert(button:HasTag(R.Tag.Button) and ref and ref:IsA("ObjectValue"), "unbound rocker")
	local m = ref.Value
	assert(m and m:IsA("Model") and m.Name == SHEER and m.Parent == button.Parent, "wrong course")
	return m
end

local function sorted(intervals: { Interval }, tol: number): (number, number)
	table.sort(intervals, function(a, b)
		return a.lo < b.lo
	end)
	for i = 2, #intervals do
		assert(math.abs(intervals[i].lo - intervals[i - 1].hi) <= tol, "gap or overlap at a fold or return")
	end
	return intervals[1].lo, intervals[#intervals].hi
end

-- Use the same fixed edge as Residence93Motion and the runtime fold
-- equation. Every pleat covers from the top of the sill to the runner.
local function unfold(button: BasePart, head: BasePart, height: number, n: Native, datum: number): Interval?
	local folds = target(button):GetChildren()
	local axis, tol = head.CFrame, n.Kit.Detail.JOINT_TOL
	local first = folds[1]
	assert(first:IsA("UnionOperation"), "missing cloth")
	local near = axis:PointToObjectSpace(first.Position)
	if math.abs(near.X) > head.Size.X / 2 + Rooms.wall / n.MetresPerStud or math.abs(near.Z) > 1 / n.MetresPerStud then
		return nil
	end
	local travel = button.CFrame:VectorToWorldSpace(button:GetAttribute(A.Travel) :: Vector3)
	local stroke = axis:VectorToObjectSpace(travel)
	local sign, fixed = math.sign(stroke.X), -math.huge
	assert(math.abs(stroke.Y) + math.abs(stroke.Z) <= tol and sign ~= 0, "off-axis stroke")
	local zone = button:GetAttribute(A.Room)
	local join = datum + Upper.level / n.MetresPerStud - head.Position.Y
	local top = if zone == Room.Garden then join else -head.Size.Y / 2
	local bottom = if zone == Room.GardenUpper then join else -head.Size.Y / 2 - height
	for _, p in folds do
		assert(p:IsA("UnionOperation") and p.Anchored and not p.CanCollide and p.UsePartColor, "pleat")
		assert(p.Material == n.P.Fabric[1] and p.Color == n.P.Black[2], "black fabric")
		assert(p.Transparency > 0 and p.Transparency < 1 and not p.CastShadow, "translucent")
		local q = axis:ToObjectSpace(p.CFrame)
		local low, high = q.Position.Y - p.Size.Y / 2, q.Position.Y + p.Size.Y / 2
		assert(low <= bottom + tol and high >= top - tol, "incomplete drop")
		if zone == Room.Garden then
			assert(math.abs(high - join) <= tol, "lower track")
		end
		if zone == Room.GardenUpper then
			assert(math.abs(low - join) <= tol, "upper hem")
		end
		assert(q.Position.Z + p.Size.Z / 2 <= Rooms.wall / (2 * n.MetresPerStud), "through exterior glass")
		assert(math.abs(q.RightVector.X - 1) <= tol, "pleat orientation")
		fixed = math.max(fixed, sign * q.Position.X + p.Size.X / 2)
	end
	local widths: { Interval } = {}
	for _, p in folds do
		assert(p:IsA("BasePart"), "fabric")
		local at = axis:PointToObjectSpace(p.Position).X
		local shift, width = Rules.fabric(fixed - sign * at, p.Size.X, 1)
		local mid = at - sign * shift
		table.insert(widths, { lo = mid - width / 2, hi = mid + width / 2 })
	end
	local lo, hi = sorted(widths, tol)
	assert(math.abs(hi - lo - travel.Magnitude) <= tol, "short travel")
	return { lo = lo, hi = hi }
end

-- Test a clear standing position and line to each control on its room
-- side. The silhouette has the avatar height and upper torso width.
local function reach(button: BasePart, solids: { BasePart }, n: Native, datum: number): string?
	local k = n.Kit
	local radius = k.Profile.Display.Rig.UpperTorso.X / 2
	local half = k.Plan.AVATAR_H / 2
	local forward, side = button.CFrame.UpVector, button.CFrame.RightVector
	local lift = button.CFrame.LookVector * (button.Position.Y - datum - half)
	local obstruction = ""
	local positions: { Vector3 } = {}
	for _, offset in { 0, -radius, radius, -2 * radius, 2 * radius } do
		table.insert(positions, forward * (radius * 2) + side * offset + lift)
	end
	-- The Suite 01 planter occupies the near corner. Test the straight
	-- approach from the clear aisle beyond the pot, under the same range,
	-- full standing volume and line-of-sight requirements.
	if button:GetAttribute(A.Room) == Room.Suite01 then
		table.insert(positions, forward * (5 * radius) + lift)
	end
	for _, delta in positions do
		assert(Rules.permitted(delta.Magnitude, k.Seats.Distance, true, true), "outside prompt reach")
		local clear = true
		for _, p in solids do
			local start = p.CFrame:PointToObjectSpace(button.Position)
			local stop = p.CFrame:PointToObjectSpace(button.Position + delta)
			local vertical = p.CFrame:VectorToObjectSpace(button.CFrame.LookVector)
			local lo, hi = 0, 1
			local function blocked(a: number, b: number, up: number, size: number): boolean
				local ext = size / 2
				if a == b then
					if math.abs(a) > ext then
						hi = -1
					end
				else
					local t0, t1 = (-ext - a) / (b - a), (ext - a) / (b - a)
					lo, hi = math.max(lo, math.min(t0, t1)), math.min(hi, math.max(t0, t1))
				end
				local body = radius + (half - radius) * math.abs(up)
				return math.abs(b) < ext + body
			end
			local x = blocked(start.X, stop.X, vertical.X, p.Size.X)
			local y = blocked(start.Y, stop.Y, vertical.Y, p.Size.Y)
			local z = blocked(start.Z, stop.Z, vertical.Z, p.Size.Z)
			if (x and y and z) or lo <= hi then
				clear = false
				obstruction = p:GetFullName()
				break
			end
		end
		if clear then
			return nil
		end
	end
	return obstruction
end

local function coverage(root: Folder, n: Native, modules: { [string]: unknown })
	local shell = modules.ResidenceShell :: typeof(require("../Build/ResidenceShell"))
	local arch = modules.Residence93Architecture :: typeof(require("../Build/Residence93Architecture"))
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local origin = frame.cframe(n.Kit.Building, n.Kit.Y0) * n.cf(0, 0, 0)
	local datum = origin.Position.Y
	local tol = n.Kit.Detail.JOINT_TOL
	local survey = modules.Residence93FitoutSurvey :: Survey
	local frames = survey.one(survey.one(root, survey.names.shell), shell.frames)
	local selectors: { [string]: BasePart } = {}
	local sizes: { [string]: number } = {}
	local bars: { BasePart }, heads: { BasePart }, seals: { BasePart }, controls: { BasePart }, solids: { BasePart } =
		{}, {}, {}, {}, {}
	for _, p in root:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "GlazingBar" and p.Parent == frames then
			table.insert(bars, p)
		elseif p.Name == "BlindPocket" then
			table.insert(heads, p)
		elseif p.Name == arch.names.seal then
			table.insert(seals, p)
		elseif p:GetAttribute(A.Kind) == SHEER then
			table.insert(controls, p)
			local key = p:GetAttribute(A.Room)
			assert(type(key) == "string", "unassigned individual control")
			sizes[key] = (sizes[key] or 0) + 1
		elseif p:GetAttribute(A.Kind) == R.RoomSheers then
			local key = p:GetAttribute(A.Room)
			assert(type(key) == "string" and not selectors[key] and p:HasTag(R.Tag.Button), "invalid group key")
			selectors[key] = p
		end
		if p.CanCollide and p.Position.Y + p.Size.Magnitude / 2 > datum + n.Kit.Plan.AVATAR_H / 2 then
			table.insert(solids, p)
		end
	end
	assert(#heads == #shell.views() and #heads == 24 and #bars == 48 and #seals == 4, "installed openings")
	local matched: { [BasePart]: boolean } = {}
	local narrow = 0
	for _, head in heads do
		local ends: { Interval } = {}
		local height = 0
		for _, p in bars do
			local a = head.CFrame:PointToObjectSpace(p.Position)
			if math.abs(a.Z) < tol and math.abs(a.X) < head.Size.X / 2 then
				table.insert(ends, { lo = a.X - p.Size.X / 2, hi = a.X + p.Size.X / 2 })
				height = p.Size.Y
			end
		end
		assert(#ends == 2, "expected pair of jambs")
		local spans: { Interval } = {}
		for _, p in seals do
			local a = head.CFrame:PointToObjectSpace(p.Position)
			if math.abs(a.Z) < tol and math.abs(a.X) < head.Size.X / 2 then
				assert(math.abs(height - p.Size.Y) < tol, "partial return")
				table.insert(spans, { lo = a.X - p.Size.Z / 2, hi = a.X + p.Size.Z / 2 })
			end
		end
		local upper = table.clone(spans)
		for _, button in controls do
			local course = unfold(button, head, height, n, datum)
			if course then
				assert(not matched[button], "duplicate course")
				matched[button] = true
				if (course.hi - course.lo) * n.MetresPerStud < 1.2 + tol then
					narrow += 1
				end
				if button:GetAttribute(A.Room) ~= Room.GardenUpper then
					table.insert(spans, course)
				end
				if button:GetAttribute(A.Room) ~= Room.Garden then
					table.insert(upper, course)
				end
			end
		end
		for _, band in { spans, upper } do
			assert(#band > 0, "no curtain")
			local left, right = sorted(band, tol)
			assert(
				left <= math.min(ends[1].hi, ends[2].hi) + tol and right >= math.max(ends[1].lo, ends[2].lo) - tol,
				"exposed glass"
			)
		end
	end
	assert(#controls == 31 and narrow == 6, "including upper and lower sidelights")
	assert(sizes[Room.Primary] == 2 and sizes[Room.Sitting] == 2 and sizes[Room.PrimaryBath] == 1, "primary rooms")
	assert(sizes[Room.Garden] == 3 and sizes[Room.GardenUpper] == 3 and sizes[Room.Everyday] == 1, "conservatory")
	assert(sizes[Room.StudioB] == 2 and sizes[Room.Salon] == 1, "sidelights")
	for zone, size in sizes do
		assert((if selectors[zone] then true else false) == (size > 1), "room key missing " .. zone)
	end
	for zone, key in selectors do
		assert(sizes[zone] and sizes[zone] > 1, "redundant key")
		table.insert(controls, key)
		matched[key] = true
	end
	assert(#controls == 40, "nine room keys")
	local failures: { string } = {}
	for _, button in controls do
		assert(matched[button], "curtain off exterior")
		local floor = if button:GetAttribute(A.Room) == Room.GardenUpper then Upper.level else Floor.top
		local blocked = reach(button, solids, n, datum + floor / n.MetresPerStud + tol)
		if blocked then
			local p = origin:PointToObjectSpace(button.Position) * n.MetresPerStud
			table.insert(failures, `{p.X},{-p.Z} blocked by {blocked}`)
		end
	end
	assert(#failures == 0, table.concat(failures, " / "))
	print("PASS 24 exterior openings, 31 reachable sheers, nine group keys and independent conservatory levels")
end

local function check(root: Folder, n: Native, modules: { [string]: unknown })
	coverage(root, n, modules)
	local api = modules.Residence93Sheers :: Sheers
	local survey = modules.Residence93FitoutSurvey :: Survey
	local one = survey.one
	local fitout = one(root, survey.names.group)
	local old = Mock.new("Folder")
	old.Name = root.Name
	local fit = n.Kit.folder(old, fitout.Name)
	local suites = n.Kit.folder(fit, "Suites")
	local drapes = modules.Residence93SuitesDrapery :: typeof(require("../Build/Residence93SuitesDrapery"))
	local fresh = one(fitout, api.group)
	local retained: { [Instance]: Instance } = {}
	for _, m in one(fitout, suites.Name):GetDescendants() do
		if m.Name == drapes.pocket then
			local copy = m:Clone()
			copy.Parent = suites
			for _, p in copy:GetChildren() do
				local kind = p:GetAttribute(A.Kind)
				if type(kind) == "string" then
					p:SetAttribute(A.Room, nil)
					local ref = one(p, R.Ref.Target)
					assert(ref:IsA("ObjectValue"), "link")
					ref.Value = one(copy, kind)
				end
				if p.Name ~= SHEER and kind ~= SHEER then
					retained[p] = copy
				end
			end
		end
	end
	local home = assert(root.Parent, "missing world")
	root.Parent = nil
	old.Parent = home
	local expected = Snapshot.take(suites)
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local origin = frame.cframe(n.Kit.Building, n.Kit.Y0) * n.cf(0, 0, 0)
	local cf = Mock.load("return CFrame.new", "hem", {})
	-- Installed east runner ends at V31.39. The wall begins at V31.40.
	local correction = cf((31.39 - 31.40) / n.MetresPerStud, 0, 0)
	local east = 0
	for _, p in suites:GetDescendants() do
		if p:IsA("BasePart") and p.Parent and p.Parent.Name == SHEER then
			p.Color = n.P.Fabric[2] :: Color3
			local facing = origin:ToObjectSpace(p.CFrame)
			if facing.RightVector.Z < -0.99 then
				p.CFrame *= correction
				east += 1
			end
		end
	end
	assert(east == 23, "east stack")
	local before = Snapshot.rows(old, false)
	local plan = api.prepare(old, survey.total(before))
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	assert(#plan.pages > 0 and plan.stage.Parent == nil and Snapshot.rows(old, false) == before, "detached preview")
	local staged = one(one(plan.stage, fit:GetFullName()), api.group)
	assert(Snapshot.take(staged) == Snapshot.take(fresh), "changed fresh exterior")
	local rocker = one(staged:GetChildren()[1], "Rocker")
	local link = one(rocker, R.Ref.Target)
	assert(link:IsA("ObjectValue"), "control")
	local course = link.Value
	link.Value = nil
	assert(not pcall(plan.install, backup) and #backup:GetChildren() == 0, "lost link")
	link.Value = course
	assert(survey.total(plan.install(backup)) == plan.after, "forecast")
	assert(Snapshot.take(suites) == expected, "suite equivalence")
	for p, parent in retained do
		assert(p.Parent == parent, "blackout or hardware changed")
	end
	assert(api.restore(old, backup) == before, "restore")
	backup:Destroy()
	old:Destroy()
	root.Parent = home
	print("PASS detached sheers, intact blackout identities, install and recovery")
end

return table.freeze({ check = check })
