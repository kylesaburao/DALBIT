--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_wellness.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/Residence93Relief.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau studio/build/Build/Residence93Bath.luau studio/build/Build/ResidenceShellSkin.luau studio/build/Build/ResidenceShell.luau studio/build/Build/ResidenceGallery.luau studio/build/Build/Residence93WellnessKit.luau studio/build/Build/Residence93WellnessGym.luau studio/build/Build/Residence93WellnessDeck.luau studio/build/Build/Residence93WellnessPools.luau studio/build/Build/Residence93Wellness.luau
-- Fit sheet 09 with the real shared constructors, checking positions and
-- bindings in the saved building frame. Live player motion is outside this test.
local sources = { ... }
local formSrc = sources[6]
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(sources[1], sources[2], sources[3], sources[4], sources[5])
local Form = require("./residence_form_fixture").load(formSrc, N)
local Names = require("../Build/Residence93Names")
local Frame = require("../BuildingFrame")
local Snapshot = require("../Snapshot")
local Plan = require("../Build/Residence93Plan")
local Structure = require("../Build/Residence93StructurePlan")
local deps: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Form = Form,
	Residence93FinishesCut = require("../Build/Residence93FinishesCut"),
	Residence93Names = Names,
	Residence93Plan = Plan,
	Residence93StructurePlan = Structure,
	ResidenceRooms = require("../Build/ResidenceRooms"),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
	ResidenceGalleryPlan = require("../Build/ResidenceGalleryPlan"),
	ResidenceGalleryEdition = require("../Build/ResidenceGalleryEdition"),
	ResidenceShellPlan = require("../Build/ResidenceShellPlan"),
}
local modules = {
	"Residence93Relief",
	"ResidenceFurniture",
	"ResidencePlumbing",
	"ResidenceSocialDecor",
	"Residence93",
	"Residence93SuitesFit",
	"Residence93EastDetails",
	"Residence93EastCabinets",
	"Residence93Bath",
	"ResidenceShellSkin",
	"ResidenceShell",
	"ResidenceGallery",
	"Residence93WellnessKit",
	"Residence93WellnessGym",
	"Residence93WellnessDeck",
	"Residence93WellnessPools",
	"Residence93Wellness",
}
for i, name in modules do
	deps[name] = Mock.load(sources[6 + i], name, deps)
end
local Wellness = deps.Residence93Wellness :: typeof(require("../Build/Residence93Wellness"))
local W = deps.Residence93WellnessKit :: typeof(require("../Build/Residence93WellnessKit"))
local root = Mock.new("Folder")
Wellness.build(root)
local origin = N.cf(0, 0, 0)
local scale = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale
local tag, attr, room, ref = Names.Tag, Names.Attr, Names.Room, Names.Ref
local function near(a: number, b: number)
	assert(math.abs(a - b) <= tol, `{a} expected {b}`)
end

local function position(p: BasePart): (number, number, number)
	local pos = origin:PointToObjectSpace(p.Position) * scale
	return pos.X, -pos.Z, pos.Y
end

local function unique(parent: Instance, key: string): Instance
	local result: Instance? = nil
	for _, p in parent:GetDescendants() do
		if p.Name == key then
			assert(result == nil, key .. " duplicated")
			result = p
		end
	end
	return assert(result, key .. " missing")
end

local function part(parent: Instance, key: string): BasePart
	local p = unique(parent, key)
	assert(p:IsA("BasePart"), p:GetFullName())
	return p
end

local function target(owner: Instance, key: string): BasePart
	local obj = owner:FindFirstChild(key)
	assert(obj and obj:IsA("ObjectValue") and obj.Value and obj.Value:IsA("BasePart"), owner:GetFullName())
	return obj.Value
end

local function count(parent: Instance, key: string): number
	local total = 0
	for _, p in parent:GetDescendants() do
		if p.Name == key then
			total += 1
		end
	end
	return total
end

local function tagged(parent: Instance, key: string, action: string?): number
	local n = 0
	for _, piece in parent:GetDescendants() do
		if piece:HasTag(key) and (action == nil or piece:GetAttribute(attr.Kind) == action) then
			n += 1
		end
	end
	return n
end

local function checkChiller(m: Instance)
	local door = unique(m, "ChillerDoor")
	local key, leaf, fixed = part(door, "Pull"), part(door, "Leaf"), part(m, "Glass")
	local link = assert(key:FindFirstChild(ref.Target), "chiller pull target")
	assert(link:IsA("ObjectValue") and link.Value == door, "pull travels with the leaf")
	local stroke = key.CFrame:VectorToWorldSpace(key:GetAttribute(attr.Travel) :: Vector3)
	local travel = leaf.CFrame:VectorToObjectSpace(stroke)
	near(travel.Y, 0)
	near(travel.Z, 0)
	local function localCentre(p: BasePart): Vector3
		return leaf.CFrame:PointToObjectSpace(p.Position)
	end
	local pane = localCentre(fixed)
	near(travel.X, pane.X)
	assert(pane.Z > (fixed.Size.Z + leaf.Size.Z) / 2, "fixed pane clears sliding leaf")
	assert(localCentre(key).Z + key.Size.Z / 2 <= -leaf.Size.Z / 2 + Kit.Detail.JOINT_TOL, "pull on outside")
	local checked = false
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Tray" and math.abs(localCentre(p).Y) < leaf.Size.Y / 2 then
			assert(localCentre(p).Z - p.Size.Z / 2 > pane.Z + fixed.Size.Z / 2, "shelf behind both tracks")
			checked = true
		end
	end
	assert(checked, "chiller middle shelf")
end

-- In the offline fixture, UnionOperation records the actual choice of a
-- rounded profile or a cut-through rim. Live CSG still owns the triangles.
local function profiles(parent: Instance, expected: { [string]: number })
	for _, p in parent:GetDescendants() do
		local n = expected[p.Name]
		if n then
			assert(p:IsA("UnionOperation"), p:GetFullName())
			expected[p.Name] = n - 1
		end
	end
	for name, remaining in expected do
		assert(remaining == 0, `{parent.Name}.{name} quantity off by {remaining}`)
	end
end

local function textiles()
	for _, key in { "FreeWeights", "TeaCourt", "EveningTea" } do
		local rug = unique(unique(root, key), "BoundRug")
		profiles(rug, { BoundEdge = 3, WovenField = 1 })
		assert(#rug:GetChildren() == 4, "segmented rug")
		local field = part(rug, "WovenField")
		for _, edge in rug:GetChildren() do
			assert(
				edge:IsA("BasePart") and edge.CFrame == field.CFrame and edge.Size.Y == field.Size.Y,
				"rug alignment"
			)
			near(edge.Size.X - field.Size.X, edge.Size.Z - field.Size.Z)
		end
	end
	profiles(root, { Fold = 52, Curl = 52, StillWater = 4, SeatCover = 25 })
	for _, skin in root:GetDescendants() do
		if skin:IsA("BasePart") and skin.Name == "SeatCover" then
			local match = false
			for _, seat in assert(skin.Parent, "loose cover"):GetChildren() do
				if seat:IsA("Seat") and seat.CFrame == skin.CFrame then
					assert(seat.Transparency == 1 and not skin.CanCollide, "fabric over working seat")
					near((skin.Size - seat.Size).Magnitude, 0)
					match = true
				end
			end
			assert(match, skin:GetFullName())
		end
	end
end

local function checkGym()
	local gym = unique(root, room.Gym)
	local weights = unique(gym, "FreeWeights")
	local bar = part(weights, "Bar")
	local u, v = position(bar)
	near(u, -53.62)
	near(v, -14.64)
	assert(count(weights, "Upright") == 2 and count(weights, "Plate") == 2, "bar cradle and plate set")
	for _, p in weights:GetDescendants() do
		if p:IsA("BasePart") then
			local a, b = position(p)
			if p.Name == "Upright" or p.Name == "Plate" then
				near(math.abs(a - u), if p.Name == "Plate" then 0.95 else 0.77)
				near(b, v)
			end
		end
	end
	-- With the bar at +Z behind the hips, upright faces out, the head
	-- lies under the rack, and the entire sit-up arc fits below the bar.
	local press = part(weights, "PressPad")
	local head = part(weights, "HeadPad")
	local function relative(seat: BasePart, p: BasePart)
		local c = seat.CFrame:PointToObjectSpace(p.Position) * scale
		near(c.X, 0)
		return c.Z, c.Y - seat.Size.Y * scale / 2
	end
	local behind, above = relative(press, bar)
	near(behind, 0.98)
	near(above, 0.938)
	near(bar.Size.Y * scale / 2, 0.038)
	near(origin:ToObjectSpace(press.CFrame).LookVector.Z, 1)
	near(origin:ToObjectSpace(head.CFrame).LookVector.Z, 1)
	local headZ, headY = relative(press, head)
	near(headY + head.Size.Y * scale / 2, 0)
	assert(headZ - head.Size.Z * scale / 2 >= press.Size.Z * scale / 2, "extension behind head")
	assert(press:GetAttribute(attr.Kind) == Names.Pose.Lie, "press along pad axis")
	for _, key in { "Cycle", "Rower" } do
		local machine = unique(gym, key)
		local seat = part(machine, if key == "Cycle" then "Saddle" else "Carriage")
		assert(seat:IsA("Seat") and seat:GetAttribute(attr.Kind) == Names.Pose.Sit, "upright cardio")
		assert(relative(seat, part(machine, "Grip")) < 0, "feet toward grips")
		assert(relative(seat, part(machine, "MonitorBezel")) < 0, "face the screen")
	end
	local carriage = unique(gym, "Pilates")
	local pilates = part(carriage, "Pad")
	assert(relative(pilates, part(carriage, "Footbar")) < -1, "feet toward reformer bar")
	assert(press.Size.Z * scale >= 2 and pilates.Size.Z * scale >= 2, "lying support length")
	profiles(gym, {
		MonitorBezel = 3,
		FlywheelRim = 4,
		BellRim = 16,
		Stack = 20,
		GlassFrame = 1,
		Mat = 2,
		Binding = 2,
		CardioMat = 1,
		HeelCup = 2,
	})
	assert(count(gym, "Mat") == 2, "parallel stretching space")
	checkChiller(unique(gym, "TowelChiller"))
	for _, key in { "Treadmill", "Rower", "Cycle", "CableCrossover", "Pilates" } do
		unique(gym, key)
	end
end

local function checkFurniture(spa: Instance)
	local pieces, seats, links = 0, 0, 0
	local settings: { [string]: boolean } = { Chair = true, Bench = true, Sofa = true, Daybed = true }
	local towels: { [string]: boolean } = { Roll = true, Selvedge = true, Hem = true, Fold = true, Curl = true }
	for _, home in { unique(spa, "SpaArrival"), unique(spa, "TeaCourt"), unique(spa, "EveningTea"), spa } do
		for _, item in home:GetChildren() do
			if not settings[item.Name] then
				continue
			end
			pieces += 1
			local slats = 0
			for _, p in item:GetChildren() do
				if not p:IsA("BasePart") then
					continue
				end
				if p.Name == "DeckSlat" or p.Name == "BackSlat" then
					assert(p:IsA("UnionOperation") and p.Color == N.P.Oak[2], "eased oak slats")
					slats += 1
				elseif p:IsA("Seat") then
					assert(p.Material == N.P.CognacLeather[1] and p:HasTag(tag.Seat), "leather seat")
					if p:FindFirstChild(ref.Partner) then
						local peer = target(p, ref.Partner)
						assert(peer.Parent == item and target(peer, ref.Partner) == p, "paired within frame")
						links += 1
					end
					if item.Name == "Daybed" then
						assert(p:GetAttribute(attr.LongPad) == 0, "flat leg rest")
					else
						assert(p:GetAttribute(attr.Kind) == Names.Pose.Sit, "sitting pose")
					end
					seats += 1
				else
					assert(towels[p.Name] or p.Material ~= N.P.OatmealLinen[1], "dry seating textile " .. p.Name)
				end
			end
			assert(slats >= 4 and count(item, "Throw") == 0, item.Name .. " deck")
			if item.Name == "Sofa" or item.Name == "Chair" then
				assert(count(item, "BackSlat") >= 3, "open wooden backs")
			end
		end
	end
	assert(pieces == 8 and seats == 17 and links == 14, "pool seating inventory")
end

local function checkDeck()
	local spa = unique(root, room.Spa)
	checkFurniture(spa)
	local shoe = unique(spa, "Footwear")
	local seat = part(shoe, "Seat")
	assert(tagged(shoe, tag.Seat, Names.Pose.Sit) == 1 and count(shoe, "ShoeSlat") == 9, "shoe bench")
	local _, seatV = position(seat)
	near(origin:ToObjectSpace(seat.CFrame).LookVector.Z, 1)
	local toe = seatV - Kit.Plan.AVATAR_H * scale / 3
	assert(toe - Structure.rim(Structure.basins.lap)[4] >= 2, "occupied footwear bench aisle")
	profiles(unique(spa, "UsedTowels"), { Liner = 1, Mouth = 1, Gather = 3, Drape = 2 })
	assert(count(spa, "Daybed") == 2, "paired daybed count")
	local centres: { number } = {}
	for _, m in spa:GetDescendants() do
		if m.Name == "Daybed" then
			local x, v = position(part(m, "RecessedToe"))
			table.insert(centres, x)
			near(v, -35.16)
			assert(count(m, "Roll") == 3 and count(m, "StillWater") == 1, "stocked towel ledge")
			assert(tagged(m, tag.Seat, Names.Pose.Recline) == 2, "paired reclining pads")
			profiles(m, { PillowTop = 2, Piping = 2, HeadCushion = 2, LegCushion = 2, BolsterWelt = 4 })
			for _, p in m:GetChildren() do
				if p:IsA("Seat") then
					for _, pad in m:GetChildren() do
						if pad:IsA("BasePart") and pad.Name == "Bolster" then
							local offset = p.CFrame:PointToObjectSpace(pad.Position)
							assert(offset.Z * scale - 0.13 > 1, "bolster behind head")
						end
					end
				end
			end
			for _, p in m:GetDescendants() do
				if p:IsA("Seat") then
					local partner = target(p, ref.Partner)
					assert(target(partner, ref.Partner) == p and partner.Parent == p.Parent, "partner order")
					near(origin:ToObjectSpace(p.CFrame).LookVector.Z, -1)
				end
			end
		end
	end
	table.sort(centres)
	near(centres[1], -53.15)
	near(centres[2], -48.23)
	near(centres[2] - centres[1] - 2.76, 2.16)
	profiles(unique(spa, "EveningTea"), { Cup = 4, Dish = 4, PlateFoot = 4, GiltEdge = 4, Teapot = 1, PotHandle = 1 })
	assert(count(unique(spa, "TeaCourt"), "Chair") == 2, "angled court chairs")
	profiles(unique(spa, "TeaCourt"), { Cup = 2, Dish = 2, PlateFoot = 2, GiltEdge = 2 })
end

local function waterFlags(p: BasePart, steam: boolean)
	assert(p.Name == "Water" and p:IsA("Part") and #p:GetChildren() == 0, "bare water sheet")
	assert(
		p.Anchored and not p.Locked and not p.CanTouch and not p.CanCollide and p.CanQuery and not p.CastShadow,
		"water flags"
	)
	assert(
		p:HasTag(tag.Water)
			and #p:GetTags() == 1
			and p:GetAttribute(attr.Room) == room.Spa
			and p:GetAttribute(attr.Steam) == steam,
		"water binding"
	)
end

-- Rehearse the narrow exchange against the original fitted glass, in the
-- final frame. The emitter, sheen and immersion all use this exact pose.
local function exchange(p: BasePart, steam: boolean)
	assert(p:IsA("Part"), "plain spa sheet")
	local cf = Mock.load("return CFrame", "pose", {})
	local v = p.Position
	local x, y, z = Frame.plateToWorld(Kit.Building, v.X, -v.Z, v.Y - Kit.Y0)
	local world = cf.new(x, y, z) * Kit.yaw(Kit.Building.yaw) * cf.new(v):ToObjectSpace(p.CFrame)
	local group = Mock.new("Model")
	group.Name, group.Parent = assert(p.Parent, "water host").Name, Mock.workspace
	local old = Mock.new("Part")
	old.Name, old.Size, old.CFrame = p.Name, p.Size, world
	Kit.finish(old, N.P.Glass, { decor = true, Reflectance = N.P.Water.Reflectance })
	old.CanQuery, old.Parent = true, group
	old:AddTag(tag.Water)
	old:SetAttribute(attr.Room, room.Spa)
	old:SetAttribute(attr.Steam, steam)
	local before = Snapshot.take(group)
	local stage = Mock.new("Folder")
	assert(not pcall(W.stageWater, group, old), "reject mounted destination")
	local preview = W.stageWater(stage, old)
	assert(
		#stage:GetChildren() == 1 and preview.Parent == stage and preview ~= old and old.Parent == group,
		"one detached sheet"
	)
	assert(preview.CFrame == world and preview.Size == p.Size and preview.Shape == p.Shape, "keep installed envelope")
	assert(
		preview.Color == p.Color
			and preview.Material == p.Material
			and preview.Transparency == p.Transparency
			and preview.Reflectance == p.Reflectance,
		"match canonical water"
	)
	waterFlags(preview, steam)
	assert(Snapshot.take(group) == before, "no change to original")
	old.Parent, preview.Parent = nil, group
	assert(part(group, p.Name) == preview, "mount once")
	preview.Parent, old.Parent = stage, group
	waterFlags(old, steam)
	assert(part(group, p.Name) == old and before == Snapshot.take(group), "identity and geometry recovery")
	group:Destroy()
end

local function checkBasin(name: string, b: Structure.Basin, stairs: number, steam: boolean)
	local group = unique(root, name)
	profiles(group, {
		Nosing = stairs,
		Grip = stairs,
		StepBezel = 2,
		Socket = 2,
		LensTrim = count(group, "SubmergedLens"),
		LensSeal = count(group, "SubmergedLens"),
	})
	assert(count(group, "Tread") == stairs and count(group, "StepLight") == 2, "approach treads and independent lights")
	local surface = part(group, "Water")
	local u, v, h = position(surface)
	local size = surface.Size * scale
	near(u - size.X / 2, b.u0)
	near(u + size.X / 2, b.u1)
	near(v - size.Z / 2, b.v0)
	near(v + size.Z / 2, b.v1)
	near(h + size.Y / 2, b.water)
	near(size.Y, 0.02)
	waterFlags(surface, steam)
	local tower = Kit.SeoulTowers.Finish
	assert(surface.Color == tower.TowerWater[2] and surface.Material == tower.TowerClearGlass[1], "cool clear water")
	assert(
		surface.Transparency == N.P.SmokedBronze.Transparency and surface.Reflectance == N.P.SmokedBronze.Reflectance,
		"half transmission and quiet sheen"
	)
	exchange(surface, steam)
	local seats = 0
	for _, p in group:GetDescendants() do
		if p:IsA("Seat") then
			local _, _, z = position(p)
			local contact = z + p.Size.Y * scale / 2
			local pose = p:GetAttribute(attr.Kind)
			assert(p:HasTag(tag.Seat) and (pose == Names.Pose.Soak or pose == Names.Pose.Recline), "raised bath prompt")
			assert(
				contact < b.water - size.Y and contact + 2 * Kit.Seats.PromptHeight * scale > b.water,
				"immersed seat, offer above surface"
			)
			seats += 1
		elseif p:IsA("BasePart") and p.Name == "LaneMark" then
			local _, _, z = position(p)
			assert(z + p.Size.Y * scale / 2 < b.water - size.Y, "lane stripe below water")
			near(z - p.Size.Y * scale / 2, -b.depth)
		elseif p:IsA("BasePart") and p.Name == "Tread" then
			local _, _, z = position(p)
			near(z - p.Size.Y * scale / 2, -b.depth)
			assert(p.Locked and p.CanCollide and z + p.Size.Y * scale / 2 < b.water, "immersed structural tread")
		end
	end
	assert(seats == (if steam then 8 elseif name == "ColdPlunge" then 1 else 0), "all submerged seats")
end

local function checkJets()
	local tub = unique(root, "JetBath")
	profiles(tub, { JetRing = 8, JetLip = 8, JetNozzle = 8, IntakeRing = 8, Strainer = 40, Shoulder = 8 })
	local b = Structure.basins.hot
	local centre = (b.u0 + b.u1) / 2
	local seats = 0
	for _, m in tub:GetChildren() do
		if m.Name == "JetSeat" or m.Name == "BathRecliner" then
			local seat, switch = part(m, "SoakSeat"), part(m, "JetButton")
			local u, v, h = position(seat)
			local recline = m.Name == "BathRecliner"
			local nozzle = target(switch, ref.Target)
			assert(nozzle == part(m, "JetNozzle") and nozzle:HasTag(tag.Device), "unique outlet")
			assert(switch:HasTag(tag.Button) and switch:GetAttribute(attr.Kind) == Names.Device.Jet, "local jet toggle")
			assert(
				seat:GetAttribute(attr.Kind) == (if recline then Names.Pose.Recline else Names.Pose.Soak),
				"bathing pose"
			)
			near(origin:ToObjectSpace(seat.CFrame).LookVector.X, math.sign(centre - u))
			near(b.water - h - seat.Size.Y * scale / 2, if recline then 0.45 else 0.65)
			local _, _, switchH = position(switch)
			local _, jetV, jetH = position(nozzle)
			assert(switchH > b.water and jetH + nozzle.Size.Y * scale / 2 < b.water, "dry switch and submerged outlet")
			local _, intakeV = position(part(m, "Intake"))
			near((jetV + intakeV) / 2, v)
			assert(jetV ~= intakeV, "separate intake and outlet")
			seats += 1
		end
	end
	assert(
		seats == 8 and count(tub, "BathRecliner") == 4 and tagged(tub, tag.Device, Names.Device.Jet) == seats,
		"individual hot tub places"
	)
end

local parts, seats, lights = 0, 0, 0
local panels: { [string]: number } = {}
local nearest = math.huge
local bays = unique(root, "ChangingBays")
for _, piece in root:GetDescendants() do
	if piece:IsA("BasePart") then
		local p = piece
		local size = p.Size * scale
		assert(p.Anchored and math.min(size.X, size.Y, size.Z) > 0, p:GetFullName())
		parts += 1
		if p:IsA("Seat") then
			assert(p.CanCollide and p.CanTouch and p:HasTag(tag.Seat), p:GetFullName())
			seats += 1
		end
		if p:GetAttribute(attr.Kind) == Names.Control.Scene then
			local key = p:GetAttribute(attr.Room) :: string
			panels[key] = (panels[key] or 0) + 1
		end
		if not p.CanCollide then
			continue
		end
		local u, v, h = position(p)
		local frame = origin:ToObjectSpace(p.CFrame)
		local x, y, z = frame.RightVector, frame.UpVector, frame.LookVector
		local function span(a: number, b: number, c: number)
			return (math.abs(a) * size.X + math.abs(b) * size.Y + math.abs(c) * size.Z) / 2
		end
		local dx, dy = span(x.X, y.X, z.X), span(x.Z, y.Z, z.Z)
		-- Check clear travel through the two measured returns and by A1/A2.
		for _, pier in N.Plan.Piers do
			local a, b = math.max(math.abs(u - pier.u) - dx, 0), math.max(math.abs(v - pier.v) - dy, 0)
			local clearance = math.sqrt(a * a + b * b) - pier.r
			nearest = math.min(nearest, clearance)
			assert(clearance + tol >= Kit.Plan.CLEAR_COLUMN * scale, `{p:GetFullName()} {clearance} from {pier.name}`)
		end
		local function clear(a: number, b: number, c: number, d: number)
			assert(u + dx <= a + tol or v + dy <= b + tol or u - dx >= c - tol or v - dy >= d - tol, p:GetFullName())
		end
		if h > 0 then
			clear(-57, 3.1, -55, 5)
			clear(-53.9, -1, -48, 1)
			clear(-51.77, -37.06, -49.61, -33.26)
			clear(-49.7, -20.27, -47.90, -17.38)
			clear(-45.82, -22.65, -44.02, -18.6)
			if p:IsDescendantOf(bays) then
				clear(-52, -26.85, -41, -24.85)
				clear(-50.20, -26.85, -48.80, -23.80)
			else
				clear(-52, -26.85, -41, -23.91)
			end
			clear(-39.55, -23.8, -37.24, -5)
			clear(-37.7, -33.12, -28, -31.15)
		end
	elseif piece:IsA("Light") then
		lights += 1
	end
end

for _, name in { room.West, room.Plant, room.Gym, room.WC4, room.Changing, room.Sauna, room.Spa } do
	assert(panels[name] == 1, name .. " scene/brightness control")
end
textiles()
profiles(unique(root, "DryPlant"), { Wheel = 4, ServiceFrame = 3, DialBezel = 3 })
profiles(unique(root, "WaterGarden"), { StoneLip = 1, RillReveal = 1, Cascade = 1 })
profiles(unique(root, room.Sauna), { Scoop = 1, Pail = 1, Bail = 1, Crown = 1, HeaterBand = 3 })
assert(count(root, "SubmergedLens") == 15, "light bays")
assert(count(root, "Leaflet") == 26 * 7 * 6, "paired fern leaves")
checkGym()
checkDeck()
local rill = part(unique(root, "WaterGarden"), "Water")
assert(
	rill.Material == N.P.Glass[1]
		and rill.Color == N.P.Glass[2]
		and rill.Transparency == N.P.Glass.Transparency
		and rill.Reflectance == N.P.Water.Reflectance,
	"original garden rill"
)
assert(
	rill:GetAttribute(attr.Room) == room.West and not pcall(W.stageWater, Mock.new("Folder"), rill),
	"exclude rill from pool exchange"
)
assert(
	tagged(unique(root, room.Spa), tag.Water) == 3 and count(root, "LaneMark") == 19,
	"three pool sheets, complete lap markings"
)
checkBasin("LapPool", Structure.basins.lap, 6, false)
checkBasin("ColdPlunge", Structure.basins.plunge, 5, false)
checkBasin("JetBath", Structure.basins.hot, 5, true)
checkJets()
assert(count(unique(root, "HarvestMoon"), "Star") == 7, "HarvestMoon edition")
assert(
	tagged(root, tag.Device, Names.Device.Shower) == 3 and tagged(root, tag.Button, Names.Slide.ShowerDoor) == 3,
	"enclosed showers with operable doors"
)
assert(tagged(root, tag.Seat, Names.Pose.WC) == 1 and tagged(root, tag.Mirror) == 1, "WC4 fittings")
assert(tagged(unique(root, room.Sauna), tag.Seat) == 8, "tiered sauna")
assert(count(root, "Filter") == 3 and count(root, "DrainConnection") == 1, "plant filters and drain")
print(`PASS residence93_wellness {parts} parts {seats} seats {lights} lights. Nearest solid to a pier {nearest} m`)
