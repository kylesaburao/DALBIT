--!strict
-- The shell's face stations cover only exterior glass. Each glazing return
-- divides the visible width into independently operable lights. The blackout
-- exchange keeps every installed pocket, sheet owner, key and journal target.
local N = require("./ResidenceNative")
local Shell = require("./ResidenceShell")
local Rooms = require("./ResidenceRooms")
local Plan = require("./Residence93Plan")
local Upper = require("./Residence93StructurePlan")
local Architecture = require("./Residence93Architecture")
local Drapes = require("./Residence93SuitesDrapery")
local F = require("./ResidenceFurniture")
local R = require("./Residence93Names")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local Swap = require("./Residence93FitoutSwap")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local K, M = N.Kit, N.MetresPerStud
local GROUP = "ExteriorSheers"
local SHEER, SHADE = R.Slide.Sheer, R.Slide.Blackout
local Room, r = R.Room, Plan.rooms
local TOL = K.Detail.JOINT_TOL * M
local one = Survey.one
-- Installed inventory shared by the two sequential Edit exchanges.
local INVENTORY = table.freeze({ suites = 7, suiteFolds = 196, spans = 31, exterior = 33 })
type Course = { button: BasePart, sheet: Model, travel: Vector3, kind: string }
type Bay = { u: number, v: number, yaw: number, axis: CFrame }
type Zones = { [BasePart]: string }

-- Face stations reverse on the north and west runs. Identify the room
-- on the actual side of the return, even for the short sidelights.
local function room(face: number, x: number): string
	if face == 1 then
		if x < r.Cinema.u0 then
			return Room.Spa
		end
		if x < r.Cinema.u1 then
			return Room.Cinema
		end
		return if x < r.Dining.u0 then Room.Alcove else Room.Dining
	elseif face == 2 then
		return Room.Dining
	elseif face == 3 then
		if x < r.Dining.v1 then
			return Room.Dining
		end
		if x < r.Garden.v0 then
			return Room.Salon
		end
		if x < r.Garden.v1 then
			return Room.Garden
		end
		return if x < r.Sitting.v0 then Room.Everyday else Room.Sitting
	elseif face == 4 then
		return Room.Primary
	elseif face == 5 then
		if -x < r.Writing.u1 then
			return Room.Suite03
		end
		if -x < r.Reading.u1 then
			return Room.Snug
		end
		if -x < r.Suite04.u1 then
			return Room.Suite04
		end
		if -x < r.Library.u1 then
			return Room.Library
		end
		if -x < r.StudioB.u1 then
			return Room.StudioB
		end
		return if -x < r.BathPrimary.u1 then Room.PrimaryBath else Room.Primary
	end
	assert(face == 7, "Residence93Sheers: unmapped face")
	if -x < r.Gym.v0 then
		return Room.Spa
	end
	if -x < r.Gym.v1 then
		return Room.Gym
	end
	return if -x < r.Suite02.v0 then Room.Suite01 else Room.Suite02
end

local function bay(face: number, frame: CFrame): Bay
	local ring = Rooms.innerGlass
	local a, b = ring[face], ring[face % #ring + 1]
	local u, v = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
	local yaw = math.deg(math.atan2(b[2] - a[2], b[1] - a[1]))
	return { u = u, v = v, yaw = yaw, axis = frame * N.cf(u, v, 0, yaw) }
end

local function check(c: Course)
	local button, sheet = c.button, c.sheet
	local link = one(button, R.Ref.Target)
	assert(link:IsA("ObjectValue") and link.Value == sheet, "Residence93Sheers: broken link")
	assert(button:HasTag(R.Tag.Button) and button:GetAttribute(R.Attr.Kind) == c.kind, "Residence93Sheers: key")
	assert(sheet.Name == c.kind and sheet.Parent == button.Parent, "Residence93Sheers: wrong sheet")
	assert(button:GetAttribute(R.Attr.Travel) == c.travel, "Residence93Sheers: changed stroke")
end

local function course(m: Instance, kind: string): Course
	local sheet = one(m, kind)
	assert(sheet:IsA("Model"), "Residence93Sheers: expected pleated fabric")
	local found: Course? = nil
	for _, button in m:GetChildren() do
		if button:GetAttribute(R.Attr.Kind) == kind then
			local travel = button:GetAttribute(R.Attr.Travel)
			assert(not found and button:IsA("BasePart") and typeof(travel) == "Vector3", "Residence93Sheers: rocker")
			found = { button = button, sheet = sheet, travel = travel, kind = kind }
		end
	end
	local c = assert(found, "Residence93Sheers: missing rocker")
	check(c)
	return c
end

local function suites(fitout: Instance): { Course }
	local paired = {}
	for _, m in one(fitout, "Suites"):GetDescendants() do
		if m.Name == Drapes.pocket then
			assert(one(m, SHADE):IsA("Model"), "Residence93Sheers: unpaired pocket")
			table.insert(paired, course(m, SHEER))
		end
	end
	assert(#paired == INVENTORY.suites, "Residence93Sheers: unexpected suite inventory")
	return paired
end

-- The cinema's vertical blackout parks in front of the entire reveal.
-- Keep the key beside its projection controls on the return wall.
local function cinema(): { u: number, v: number, yaw: number, elevation: number? }
	for _, w in Plan.walls do
		if w.name == "SoundLobby" then
			return { u = w.at - w.depth / 2, v = -39.26, yaw = 90 }
		end
	end
	error("Residence93Sheers: missing cinema wall")
end

local function fit(frame: CFrame, paired: { Course }, blackout: boolean): (Folder, Course, Zones)
	local group = Instance.new("Folder")
	group.Name = GROUP
	local first: { [string]: CFrame } = {}
	local grouped: { [string]: boolean } = {}
	local zones: Zones = {}
	local function register(button: BasePart, zone: string, cf: CFrame)
		zones[button] = zone
		local start: CFrame? = first[zone]
		if start == nil then
			first[zone] = cf
		elseif not grouped[zone] then
			grouped[zone] = true
			zones[Drapes.groupKey(group, start, zone)] = zone
		end
	end
	local seen: { [Model]: boolean } = {}
	local east: Course? = nil
	local function span(b: Bay, w: Shell.Window, lo: number, hi: number)
		if hi - lo <= TOL then
			return
		end
		-- The open-plan breakfast room and garden share a light.
		if w.face == 3 and lo < r.Garden.v1 and hi > r.Garden.v1 then
			span(b, w, lo, r.Garden.v1)
			span(b, w, r.Garden.v1, hi)
			return
		end
		local mid = (lo + hi) / 2
		local zone = room(w.face, mid)
		for _, c in paired do
			local p = b.axis:PointToObjectSpace(c.button.Position) * M
			if math.abs(p.Z) < 1 and p.X >= lo - Shell.jamb and p.X <= hi + Shell.jamb then
				assert(not seen[c.sheet], "Residence93Sheers: duplicate window")
				seen[c.sheet] = true
				register(c.button, zone, frame:ToObjectSpace(c.button.CFrame))
				if w.face == 3 then
					east = c
				end
				return
			end
		end
		local u, v = F.offset(b.u, b.v, b.yaw, mid, 0)
		local remote = if zone == Room.Cinema then cinema() else nil
		-- Separate the east keys at each return. In the primary bath
		-- the dry approach to the west jamb stays clear of the towel case.
		local sign = if w.face == 3 and hi < w.hi then -1 else 1
		local head = if zone == Room.Garden then Upper.level else w.head
		local button = Drapes.inset(group, u, v, b.yaw, hi - lo, w.sill, head, sign, remote, blackout)
		button:SetAttribute(R.Attr.Room, zone)
		register(button, zone, button.CFrame)
		if zone == Room.Garden then
			-- Reach the clerestories from the bridge. The three controls
			-- follow the order of the bays and sit on the walnut rail cap.
			local bridge = Upper.decks.garden
			local rail = {
				u = bridge[3] - (Upper.guard - 0.07) / 2,
				v = math.sign(mid) * K.Residence.LoggiaWidth / 2,
				yaw = 90,
				elevation = Upper.level + N.Plan.Ring.guardTop - N.Plan.Arrival + 0.044,
			}
			local upper = Drapes.inset(group, u, v, b.yaw, hi - lo, head, w.head, sign, rail, blackout)
			upper:SetAttribute(R.Attr.Room, Room.GardenUpper)
			register(upper, Room.GardenUpper, upper.CFrame)
		end
	end
	for _, w in Shell.views() do
		local b = bay(w.face, frame)
		local cursor = w.lo
		for _, wall in Plan.walls do
			local cut = Architecture.seal(wall, w)
			if cut then
				assert(cut.lo >= cursor, "Residence93Sheers: unordered returns")
				span(b, w, cursor, cut.lo)
				cursor = cut.hi
			end
		end
		span(b, w, cursor, w.hi)
	end
	for _, c in paired do
		assert(seen[c.sheet], "Residence93Sheers: unmatched suite")
	end
	return group, assert(east, "Residence93Sheers: missing east curtain"), zones
end

local function build(fitout: Instance)
	assert(not fitout:IsDescendantOf(game), "Residence93Sheers: detached fit-out required")
	assert(not fitout:FindFirstChild(GROUP), "Residence93Sheers: already fitted")
	local paired = suites(fitout)
	local group, _, zones = fit(CFrame.new(), paired, true)
	for _, c in paired do
		c.button:SetAttribute(R.Attr.Room, zones[c.button])
	end
	group.Parent = fitout
end

local function exchange(c: Course, shift: number): Course
	local button, sheet = c.button:Clone(), c.sheet:Clone()
	local link = one(button, R.Ref.Target)
	assert(link:IsA("ObjectValue"), "Residence93Sheers: missing link")
	link.Value = sheet
	for _, p in sheet:GetChildren() do
		assert(p:IsA("UnionOperation") and p.UsePartColor and p.Anchored and not p.CanCollide, p.Name)
		assert(#p:GetChildren() == 0 and #p:GetTags() == 0, "Residence93Sheers: attached hardware")
		assert(p.Material == N.P.Fabric[1] and p.Color == N.P.Fabric[2], "Residence93Sheers: unexpected fabric")
		assert(p.Transparency == Drapes.black.Transparency, "Residence93Sheers: opacity")
		p.Color = Drapes.black[2] :: Color3
		if shift ~= 0 then
			p.CFrame *= CFrame.new(shift / M, 0, 0)
		end
	end
	return { button = button, sheet = sheet, travel = c.travel, kind = c.kind }
end

local function assemble(root: Instance): Detail.Plan
	local fitout = one(root, Survey.names.group)
	assert(not fitout:FindFirstChild(GROUP), "Residence93Sheers: already fitted")
	local paired = suites(fitout)
	local group, east, zones = fit(Frame.cframe(K.Building, K.Y0), paired, false)
	OnFrame.set(group, K.Building, K.Y0)
	local installed: { Course } = {}
	for _, pocket in group:GetChildren() do
		if pocket.Name == Drapes.pocket then
			table.insert(installed, course(pocket, SHEER))
		end
	end
	local removed: { Instance } = {}
	local added: { Swap.Addition } = { { item = group, home = fitout } }
	local pleats = 0
	for _, c in paired do
		local home = assert(c.sheet.Parent, "Residence93Sheers: detached suite")
		local replacement = exchange(c, if c == east then Drapes.eastHem else 0)
		replacement.button:SetAttribute(R.Attr.Room, zones[c.button])
		zones[replacement.button] = zones[c.button]
		zones[c.button] = nil
		pleats += #c.sheet:GetChildren()
		table.insert(installed, replacement)
		table.insert(removed, c.button)
		table.insert(removed, c.sheet)
		table.insert(added, { item = replacement.button :: Instance, home = home })
		table.insert(added, { item = replacement.sheet :: Instance, home = home })
	end
	assert(pleats == INVENTORY.suiteFolds, "Residence93Sheers: incomplete original pleats")
	local function validate()
		assert(not fitout:FindFirstChild(GROUP), "Residence93Sheers: stale plan")
		assert(
			#installed == INVENTORY.spans and #group:GetChildren() == INVENTORY.exterior,
			"Residence93Sheers: incomplete rooms"
		)
		for button, zone in zones do
			assert(
				button:HasTag(R.Tag.Button) and button:GetAttribute(R.Attr.Room) == zone,
				"Residence93Sheers: changed group"
			)
		end
		for _, c in paired do
			check(c)
		end
		for _, c in installed do
			check(c)
		end
	end
	return { target = fitout, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, assemble)
end

local function restore(root: Instance, backup: Folder): string
	local fitout = one(root, Survey.names.group)
	assert(Swap.replaces(backup, fitout), "Residence93Sheers: wrong journal")
	return Detail.restore(root, backup, fitout)
end

-- Resolve the two suite runners in their own axes, independent of the
-- order of identically named parts in the saved place.
local function rearTrack(pocket: Instance): BasePart
	local tracks: { BasePart } = {}
	for _, p in pocket:GetChildren() do
		if p.Name == Drapes.track and p:IsA("BasePart") then
			table.insert(tracks, p)
		end
	end
	assert(#tracks == 2 and not pocket:FindFirstChild(Drapes.guideName), "Residence93Sheers: suite tracks")
	local distance = tracks[1].CFrame:PointToObjectSpace(tracks[2].Position).Z * M
	assert(math.abs(math.abs(distance) - Drapes.spacing) < TOL, "Residence93Sheers: track separation")
	return if distance > 0 then tracks[2] else tracks[1]
end

local function refit(plan: Detail.Plan, c: Course, runner: BasePart, east: boolean)
	local sheer = c.kind == SHEER
	local stock = if sheer then Drapes.black else N.P.CharcoalWool
	local shift = if east and not sheer then Drapes.eastHem else 0
	local delta = CFrame.new(shift / M, 0, (if sheer then -1 else 1) * Drapes.spacing / M)
	local folds = c.sheet:GetChildren()
	assert(#folds > 0, "Residence93Sheers: empty course")
	local pitch = c.travel.Magnitude * R.CurtainStack / #folds
	for _, p in folds do
		assert(p:IsA("UnionOperation") and p.Name == Drapes.pleat and p.UsePartColor, "Residence93Sheers: pleat")
		assert(
			p.Anchored and not p.CanCollide and not p.CastShadow and #p:GetChildren() == 0 and #p:GetTags() == 0,
			p.Name
		)
		assert(p.Material == stock[1] and p.Color == stock[2] and p.Transparency == (stock.Transparency or 0), p.Name)
		local at = runner.CFrame:PointToObjectSpace(p.Position)
		local lane = if sheer then 0 else Drapes.spacing
		assert(math.abs(at.Z * M + lane) < p.Size.Z * M / 2, "Residence93Sheers: wrong source track")
		assert(math.abs(p.Size.X - pitch) <= K.Detail.JOINT_TOL, "Residence93Sheers: changed fold width")
		local replacement = p:Clone()
		replacement.CFrame *= delta
		table.insert(plan.removed, p)
		table.insert(plan.added, { item = replacement :: Instance, home = c.sheet :: Instance })
	end
end

-- Match installed pockets by the control on the actual jamb, bridge or
-- cinema wall. Stage just the opaque course and its separate switch.
local function insets(group: Instance, fresh: Folder, plan: Detail.Plan, controls: { Course }, zones: Zones)
	local available: { [BasePart]: Course } = {}
	for _, m in group:GetChildren() do
		if m.Name == Drapes.pocket then
			assert(
				not m:FindFirstChild(Drapes.lining) and not m:FindFirstChild(SHADE),
				"Residence93Sheers: already paired"
			)
			local c = course(m, SHEER)
			available[c.button] = c
		end
	end
	for _, pocket in fresh:GetChildren() do
		if pocket.Name ~= Drapes.pocket then
			continue
		end
		local expected = course(pocket, SHEER)
		local match: Course? = nil
		for button, c in available do
			if (expected.button.Position - button.Position).Magnitude <= K.Detail.JOINT_TOL then
				assert(match == nil, "Residence93Sheers: ambiguous switch")
				match = c
			end
		end
		local c = assert(match, "Residence93Sheers: missing installed switch")
		local home = assert(c.button.Parent, "Residence93Sheers: missing pocket")
		local lining = one(pocket, Drapes.lining)
		local rear = course(lining, SHADE)
		assert((expected.travel - c.travel).Magnitude <= K.Detail.JOINT_TOL, "Residence93Sheers: changed stroke")
		assert(#c.sheet:GetChildren() == #rear.sheet:GetChildren(), "Residence93Sheers: missing folds")
		zones[c.button] = expected.button:GetAttribute(R.Attr.Room) :: string
		available[c.button] = nil
		lining.Parent = nil
		table.insert(plan.added, { item = lining, home = home })
		table.insert(controls, c)
		table.insert(controls, rear)
	end
	assert(next(available) == nil, "Residence93Sheers: unmatched inset")
end

local function blackouts(root: Instance): Detail.Plan
	local fitout = one(root, Survey.names.group)
	local group = one(fitout, GROUP)
	local paired = suites(fitout)
	local fresh, east, zones = fit(Frame.cframe(K.Building, K.Y0), paired, true)
	OnFrame.set(fresh, K.Building, K.Y0)
	local controls: { Course } = {}
	local function validate()
		assert(
			#controls == 2 * INVENTORY.spans and #group:GetChildren() == INVENTORY.exterior,
			"Residence93Sheers: changed inventory"
		)
		for _, c in controls do
			check(c)
			if c.kind == SHEER then
				assert(c.button:GetAttribute(R.Attr.Room) == zones[c.button], "Residence93Sheers: changed room")
			end
		end
	end
	local plan: Detail.Plan = { target = fitout, removed = {}, added = {}, validate = validate }
	insets(group, fresh, plan, controls, zones)
	fresh:Destroy()
	for _, c in paired do
		local pocket = assert(c.sheet.Parent, "Residence93Sheers: missing suite pocket")
		local opaque = course(pocket, SHADE)
		local runner = rearTrack(pocket)
		assert((c.travel - opaque.travel).Magnitude <= K.Detail.JOINT_TOL, "Residence93Sheers: unmatched stroke")
		assert(#c.sheet:GetChildren() == #opaque.sheet:GetChildren(), "Residence93Sheers: missing suite folds")
		for _, layer in { c, opaque } do
			table.insert(controls, layer)
			refit(plan, layer, runner, c == east)
		end
		table.insert(plan.added, { item = Drapes.guides(runner, c == east) :: Instance, home = pocket })
	end
	assert(#plan.removed == 2 * INVENTORY.suiteFolds, "Residence93Sheers: suite fold inventory")
	return plan
end

local function prepareBlackouts(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, blackouts)
end

local function restoreBlackouts(root: Instance, backup: Folder): string
	local fitout = one(root, Survey.names.group)
	local pocket = one(fitout, GROUP):FindFirstChild(Drapes.pocket)
	assert(pocket and Swap.replaces(backup, pocket), "Residence93Sheers: wrong blackout journal")
	return Detail.restore(root, backup, fitout)
end

return table.freeze({
	build = build,
	prepare = prepare,
	restore = restore,
	prepareBlackouts = prepareBlackouts,
	restoreBlackouts = restoreBlackouts,
	group = GROUP,
})
