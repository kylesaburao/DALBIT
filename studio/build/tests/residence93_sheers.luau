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
type Span = Interval & { front: number, back: number, bottom: number, top: number }
local A, SHEER, SHADE = R.Attr, R.Slide.Sheer, R.Slide.Blackout
local cf = Mock.load("return CFrame.new", "hem", {})

local function target(button: BasePart): Model
	local ref = button:FindFirstChild(R.Ref.Target)
	assert(button:HasTag(R.Tag.Button) and ref and ref:IsA("ObjectValue"), "unbound rocker")
	local m = ref.Value
	assert(m and m:IsA("Model") and m.Name == button:GetAttribute(A.Kind) and m.Parent == button.Parent, "wrong course")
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
local function unfold(button: BasePart, head: BasePart, height: number, n: Native, datum: number, zone: string): Span?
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
	local front, back, low, high = math.huge, -math.huge, math.huge, -math.huge
	local sheer = button:GetAttribute(A.Kind) == SHEER
	local join = datum + Upper.level / n.MetresPerStud - head.Position.Y
	local top = if zone == Room.Garden then join else -head.Size.Y / 2
	local bottom = if zone == Room.GardenUpper then join else -head.Size.Y / 2 - height
	for _, p in folds do
		assert(p:IsA("UnionOperation") and p.Anchored and not p.CanCollide and p.UsePartColor, "pleat")
		assert(p.Material == n.P.Fabric[1] and not p.CastShadow, "cloth finish")
		if sheer then
			assert(p.Color == n.P.Black[2] and p.Transparency > 0 and p.Transparency < 1, "translucent black")
		else
			assert(p.Color == n.P.CharcoalWool[2] and p.Transparency == 0, "opaque wool")
		end
		local q = axis:ToObjectSpace(p.CFrame)
		low, high = math.min(low, q.Position.Y - p.Size.Y / 2), math.max(high, q.Position.Y + p.Size.Y / 2)
		front, back = math.min(front, q.Position.Z - p.Size.Z / 2), math.max(back, q.Position.Z + p.Size.Z / 2)
		assert(
			math.abs(q.Position.Y - p.Size.Y / 2 - low) < tol and math.abs(q.Position.Y + p.Size.Y / 2 - high) < tol,
			"uneven drop"
		)
		assert(low <= bottom + tol and high >= top - tol, "incomplete drop")
		if zone == Room.Garden then
			assert(math.abs(high - join) <= tol, "lower track")
		end
		if zone == Room.GardenUpper then
			assert(math.abs(low - join) <= tol, "upper hem")
		end
		assert(back < Rooms.wall / (2 * n.MetresPerStud), "touches exterior glass")
		assert(math.abs(q.RightVector.X - 1) <= tol, "pleat orientation")
		fixed = math.max(fixed, sign * q.Position.X + p.Size.X / 2)
	end
	local widths: { Interval } = {}
	local coreLow, coreHigh = -math.huge, math.huge
	for _, p in folds do
		assert(p:IsA("BasePart"), "fabric")
		local q = axis:PointToObjectSpace(p.Position)
		local at = q.X
		coreLow = math.max(coreLow, q.Z - p.Size.Z / 2)
		coreHigh = math.min(coreHigh, q.Z + p.Size.Z / 2)
		local shift, width = Rules.fabric(fixed - sign * at, p.Size.X, 1)
		local mid = at - sign * shift
		table.insert(widths, { lo = mid - width / 2, hi = mid + width / 2 })
	end
	local lo, hi = sorted(widths, tol)
	assert(math.abs(hi - lo - travel.Magnitude) <= tol, "short travel")
	assert(coreLow < coreHigh, "oblique gap between neighbouring folds")
	return { lo = lo, hi = hi, front = front, back = back, bottom = low, top = high }
end

-- Test a clear standing position and line to each control on its room
-- side. The silhouette has the avatar height and upper torso width.
local function reach(button: BasePart, solids: { BasePart }, n: Native, datum: number, zone: string): string?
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
	if zone == Room.Suite01 then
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

local function blackout(button: BasePart): BasePart
	local pocket = assert(button.Parent, "missing curtain pocket")
	local found: BasePart? = nil
	for _, key in pocket:GetDescendants() do
		if key:IsA("BasePart") and key:GetAttribute(A.Kind) == SHADE then
			assert(not found and target(key) ~= target(button), "duplicate or shared motor")
			found = key
		end
	end
	assert(found, "missing individual blackout")
	return found
end

-- A light lying inside the frame is sealed by its own sill, jambs and
-- head. A suite lane standing proud needs connected returns on all sides.
local function returns(
	pocket: Instance,
	head: BasePart,
	shade: Span,
	seals: { Interval },
	drapes: typeof(require("../Build/Residence93SuitesDrapery")),
	tol: number
)
	local face = -head.Size.Z / 2
	local guides = pocket:FindFirstChild(drapes.guideName)
	if not guides then
		assert(shade.front > face, "unshielded gap behind curtain")
		return
	end
	local left, right, hem, rail = false, false, false, false
	local crowns: { Interval } = {}
	for _, seal in seals do
		-- The hearth partition is itself the fixed-end guide.
		right = right or math.abs(seal.lo - shade.hi) < tol
	end
	for _, piece in guides:GetChildren() do
		assert(piece:IsA("BasePart") and piece.Transparency == 0, "opaque return")
		local q = head.CFrame:PointToObjectSpace(piece.Position)
		local half = piece.Size / 2
		local a, b = q.X - half.X, q.X + half.X
		assert(math.abs(q.Z + half.Z - face) < tol and q.Z - half.Z < shade.back, "open back of guide")
		if math.abs(q.Y - half.Y - shade.top) < tol then
			table.insert(crowns, { lo = a, hi = b })
		elseif math.abs(q.Y + half.Y - shade.bottom) < tol then
			hem = a <= shade.lo + tol and b >= shade.hi - tol
		else
			assert(q.Y - half.Y <= shade.bottom + tol and q.Y + half.Y >= shade.top - tol, "short edge guide")
			left = left or math.abs(b - shade.lo) < tol
			right = right or math.abs(a - shade.hi) < tol
		end
	end
	for _, runner in pocket:GetChildren() do
		if runner:IsA("BasePart") and runner.Name == drapes.track then
			local q = head.CFrame:PointToObjectSpace(runner.Position)
			if q.Z >= shade.front and q.Z <= shade.back then
				rail = math.abs(q.Y - runner.Size.Y / 2 - shade.top) < tol
			end
		end
	end
	local a, b = sorted(crowns, tol)
	assert(
		left and right and hem and rail and a <= shade.lo + tol and b >= shade.hi - tol,
		"open guide at " .. pocket:GetFullName()
	)
end

local function coverage(root: Folder, n: Native, modules: { [string]: unknown })
	local shell = modules.ResidenceShell :: typeof(require("../Build/ResidenceShell"))
	local arch = modules.Residence93Architecture :: typeof(require("../Build/Residence93Architecture"))
	local drapes = modules.Residence93SuitesDrapery :: typeof(require("../Build/Residence93SuitesDrapery"))
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local origin = frame.cframe(n.Kit.Building, n.Kit.Y0) * n.cf(0, 0, 0)
	local datum = origin.Position.Y
	local tol = n.Kit.Detail.JOINT_TOL
	local survey = modules.Residence93FitoutSurvey :: Survey
	local frames = survey.one(survey.one(root, survey.names.shell), shell.frames)
	local selectors: { [string]: BasePart } = {}
	local zones: { [BasePart]: string } = {}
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
			zones[p] = key
			sizes[key] = (sizes[key] or 0) + 1
		elseif p:GetAttribute(A.Kind) == R.RoomSheers then
			local key = p:GetAttribute(A.Room)
			assert(type(key) == "string" and not selectors[key] and p:HasTag(R.Tag.Button), "invalid group key")
			selectors[key] = p
			zones[p] = key
		end
		if p.CanCollide and p.Position.Y + p.Size.Magnitude / 2 > datum + n.Kit.Plan.AVATAR_H / 2 then
			table.insert(solids, p)
		end
	end
	assert(#heads == #shell.views() and #heads == 24 and #bars == 48 and #seals == 4, "installed openings")
	local matched: { [BasePart]: boolean } = {}
	local shades: { BasePart } = {}
	local layerGap, glassGap = math.huge, math.huge
	local folds = 0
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
		local partitions = table.clone(spans)
		for _, button in controls do
			local zone = zones[button]
			local course = unfold(button, head, height, n, datum, zone)
			if course then
				local key = blackout(button)
				local shade = assert(unfold(key, head, height, n, datum, zone), "blackout off aperture")
				returns(assert(button.Parent, "pocket"), head, shade, partitions, drapes, tol)
				assert(not matched[key] and course.back < shade.front, "wrong order or intersecting courses")
				assert(math.abs(course.lo - shade.lo) < tol and math.abs(course.hi - shade.hi) < tol, "uncovered edge")
				assert(
					math.abs(course.bottom - shade.bottom) < tol and math.abs(course.top - shade.top) < tol,
					"short blackout"
				)
				assert(
					(button.Position - key.Position).Magnitude > (button.Size.X + key.Size.X) / 2,
					"overlapping keys"
				)
				layerGap = math.min(layerGap, shade.front - course.back)
				glassGap = math.min(glassGap, Rooms.wall / (2 * n.MetresPerStud) - shade.back)
				folds += #target(key):GetChildren()
				table.insert(shades, key)
				zones[key], matched[key] = zone, true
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
	assert(#shades == 31, "independent blackouts")
	for _, key in shades do
		table.insert(controls, key)
	end
	local failures: { string } = {}
	for _, button in controls do
		assert(matched[button], "curtain off exterior")
		local zone = zones[button]
		local floor = if zone == Room.GardenUpper then Upper.level else Floor.top
		local blocked = reach(button, solids, n, datum + floor / n.MetresPerStud + tol, zone)
		if blocked then
			local p = origin:PointToObjectSpace(button.Position) * n.MetresPerStud
			table.insert(failures, `{p.X},{-p.Z} blocked by {blocked}`)
		end
	end
	assert(#failures == 0, table.concat(failures, " / "))
	print("PASS 24 exterior openings, 31 reachable pairs, nine sheer keys and independent conservatory levels")
	print(
		"Blackout folds, minimum layer and glass clearances (m)",
		folds,
		layerGap * n.MetresPerStud,
		glassGap * n.MetresPerStud
	)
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
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local origin = frame.cframe(n.Kit.Building, n.Kit.Y0) * n.cf(0, 0, 0)
	local reference = Mock.new("Folder")
	for _, m in one(fitout, suites.Name):GetDescendants() do
		if m.Name == drapes.pocket then
			m:Clone().Parent = reference
			local copy = m:Clone()
			copy.Parent = suites
			one(copy, drapes.guideName):Destroy()
			for _, layer in { SHEER, SHADE } do
				for _, p in one(copy, layer):GetChildren() do
					assert(p:IsA("UnionOperation"), "fold")
					local east = origin:ToObjectSpace(p.CFrame).RightVector.Z < -0.99
					local delta = if east then -drapes.eastHem else 0
					local depth = if layer == SHEER then drapes.spacing else -drapes.spacing
					p.CFrame *= cf(delta / n.MetresPerStud, 0, depth / n.MetresPerStud)
					if layer == SHEER then
						p.Color = n.P.Fabric[2] :: Color3
					end
				end
			end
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
	local expected = Snapshot.take(reference)
	reference:Destroy()
	root.Parent = nil
	old.Parent = home
	local before = Snapshot.rows(old, false)
	local plan = api.prepare(old, survey.total(before))
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	assert(#plan.pages > 0 and plan.stage.Parent == nil and Snapshot.rows(old, false) == before, "detached preview")
	local staged = one(one(plan.stage, fit:GetFullName()), api.group)
	local rocker = one(staged:GetChildren()[1], "Rocker")
	local link = one(rocker, R.Ref.Target)
	assert(link:IsA("ObjectValue"), "control")
	local course = link.Value
	link.Value = nil
	assert(not pcall(plan.install, backup) and #backup:GetChildren() == 0, "lost link")
	link.Value = course
	assert(survey.total(plan.install(backup)) == plan.after, "forecast")
	for p, parent in retained do
		assert(p.Parent == parent, "blackout or hardware changed")
	end
	local installed = Snapshot.rows(old, false)
	local group = one(fit, api.group)
	for _, p in fit:GetDescendants() do
		if p.Name ~= drapes.pleat then
			retained[p] = assert(p.Parent, "missing retained item")
		end
	end
	local function rehearse()
		local journal = Mock.new("Folder")
		journal.Parent = Mock.ServerStorage
		local trial = api.prepareBlackouts(old, survey.total(installed))
		assert(
			trial.stage.Parent == nil and #trial.pages > 0 and Snapshot.rows(old, false) == installed,
			"blackout preview"
		)
		local pocket = assert(group:FindFirstChild(drapes.pocket))
		local button = one(pocket, "Rocker")
		local travel = button:GetAttribute(A.Travel)
		button:SetAttribute(A.Travel, nil)
		assert(not pcall(trial.install, journal) and #journal:GetChildren() == 0, "stale sheer accepted")
		button:SetAttribute(A.Travel, travel)
		local after = trial.install(journal)
		assert(survey.total(after) == trial.after, "blackout forecast")
		assert(Snapshot.take(suites) == expected and Snapshot.take(group) == Snapshot.take(fresh), "fresh equivalence")
		assert(not pcall(api.prepareBlackouts, old, trial.after), "duplicate blackout")
		for p, parent in retained do
			assert(p.Parent == parent, "retained part or control moved")
		end
		assert(not pcall(api.restoreBlackouts, old, backup), "accepted original sheer journal")
		print(
			"Blackout journal preview / pages / before / after",
			survey.total(trial.rows),
			#trial.pages,
			plan.after,
			trial.after
		)
		assert(api.restoreBlackouts(old, journal) == installed, "failed blackout reversal")
		return journal
	end
	local first = rehearse()
	rehearse():Destroy()
	first:Destroy()
	assert(api.restore(old, backup) == before, "restore")
	backup:Destroy()
	old:Destroy()
	root.Parent = home
	print("PASS detached sheers, intact controls, blackout exchange, reversal and retry")
end

type Sweep = {
	u: number,
	v: number,
	c: number,
	s: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	round: boolean,
}

-- The closed envelope contains every reversal. Pass the measured sweep
-- through the furnished-room grid, including all extended drawer strokes.
local function contacts(fit: Instance, n: Native, clear: (Instance, Sweep?) -> ())
	local origin, scale = n.cf(0, 0, 0), n.MetresPerStud
	local checked = 0
	for _, p in fit:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local host = p.Parent
		if host and (host.Name == "BlackoutGuides" or host.Name == "Lining") then
			clear(p, nil)
		end
		if p:GetAttribute(A.Kind) ~= SHEER then
			continue
		end
		for _, key in { p, blackout(p) } do
			local sheet = target(key)
			local travel = key.CFrame:VectorToWorldSpace(key:GetAttribute(A.Travel) :: Vector3)
			local first = sheet:GetChildren()[1]
			assert(first:IsA("BasePart"), "missing cloth")
			local axis = first.CFrame
			local sign = math.sign(axis:VectorToObjectSpace(travel).X)
			local fixed, front, back = -math.huge, math.huge, -math.huge
			for _, fold in sheet:GetChildren() do
				assert(fold:IsA("BasePart"), "missing fold")
				local at = axis:PointToObjectSpace(fold.Position)
				fixed = math.max(fixed, sign * at.X + fold.Size.X / 2)
				front = math.min(front, at.Z - fold.Size.Z / 2)
				back = math.max(back, at.Z + fold.Size.Z / 2)
			end
			local half = travel.Magnitude / 2
			local centre = axis * cf(sign * (fixed - half), 0, (back + front) / 2)
			local localFrame = origin:ToObjectSpace(centre)
			local a, x = localFrame.Position * scale, localFrame.RightVector
			clear(sheet, {
				u = a.X,
				v = -a.Z,
				c = x.X,
				s = -x.Z,
				w = half * scale,
				d = (back - front) * scale / 2,
				lo = a.Y - first.Size.Y * scale / 2,
				hi = a.Y + first.Size.Y * scale / 2,
				round = false,
			})
			checked += 1
		end
	end
	assert(checked == 62, "missing curtain sweep")
	print(checked, "full curtain sweeps checked against furnishings, controls and tracks")
end

return table.freeze({ check = check, contacts = contacts })
