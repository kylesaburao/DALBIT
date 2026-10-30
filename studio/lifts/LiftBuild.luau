-- The lifts' constructor (phase 5o; docs/detail-notes/5o/lifts.md): the six cars, and on every floor the lifts serve
-- the banks' call panels and the landing displays, into Workspace.<Kit.Lifts.Folder>, outside Workspace.Dalbit.Building
-- (the cars move, so the Building's snapshot never sees them). Lifts.start builds it at server start, so it always
-- matches the live code and the floors whose lobbies are built; LiftBuild.build can also be called in Edit (the joints
-- and locks gates). Nothing here is structural: the cars move, the panels and displays are fittings.
--
-- A car (Model CarName .. i, ModelStreamingMode Atomic, PrimaryPart its Cab) at its shaft behind door i (Lifts.shaft
-- s), its floor flush with the floor's lobby floor:
--   CarFloor       stone, behind the front wall, CarFloorT thick
--   CarSill        brass, in the doorway under the leaves, the front wall's depth
--   CarJamb (2)    the front wall beside the door, CarFront thick, floor slab to roof
--   CarHead        the front wall over the door
--   CarWall (2)    the side walls, CarWall thick, from the back to the front wall, floor to ceiling
--   CarBack        the back wall between them
--   CarCeiling     stone, CarCeilingT thick, DOOR_H + CarHead over the floor
--   CarDiffuser    a Glow panel under the ceiling, DiffuserInset in from the walls, with the LiftCar light
--   DiffuserFrame  its brass ring (Kit.trimRect, 4 members)
--   Handrail       brass along the side and back walls (Kit.trimRun, 3 members, the free ends butting the front wall)
--   CarPanel       the brass operating plate on the front wall's inner face beside the door
--   CarDoor (2)    the brass leaves in the front wall's middle (Walls.door, as the landing leaves); tagged LeafTag
--                  with LiftCar, LiftShut (their shut CFrame in the Cab's frame) and LiftSlide
--   Cab            invisible, no collision, touch, query or audio collision: the inside, door line to back wall,
--                  floor to ceiling; it carries the AudioEmitter (the lobby zone's roll-off) and the Hum and Chime
--                  AudioPlayers wired to it
-- A landing (Model Landing_<floor>), against each bank's lobby wall (Lifts.doors' faces) at the floor's level:
--   CallPanel      per bank, brass, centred between its first two doors at CallPanel.z, with a ProximityPrompt
--                  (PromptText) in an Attachment on its face; CallLamp, the button on it (brass; Lifts lights it Glow)
--   Display        per door, dark stone over the door head, as wide as the door, tagged DisplayTag with LiftCar; a
--                  SurfaceGui toward the lobby with the labels Arrow, Number, Ko and En that LiftClient fills
-- Mirror of studio/lifts/LiftBuild.luau in the project folder (ServerScriptService.DalbitLifts.LiftBuild).
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Walls = require(DalbitBuild:WaitForChild("Build"):WaitForChild("Walls"))

local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish
local L = Kit.Lifts

local LiftBuild = {}

-- the world offset that slides leaf fully open: its own width along axis, away from the door's middle mid
function LiftBuild.slide(leaf: BasePart, mid: Vector3, axis: Vector3): Vector3
	local side = if (leaf.Position - mid):Dot(axis) >= 0 then 1 else -1
	local along = leaf.CFrame:VectorToObjectSpace(axis)
	local width = math.abs(along.X) * leaf.Size.X + math.abs(along.Y) * leaf.Size.Y + math.abs(along.Z) * leaf.Size.Z
	return axis * side * width
end

local function wire(parent: Instance, from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = parent
end

-- the plan rect {x0, y0, x1, y1} between two x and two y in any order
local function rect(xa: number, ya: number, xb: number, yb: number): { number }
	return { math.min(xa, xb), math.min(ya, yb), math.max(xa, xb), math.max(ya, yb) }
end

-- Car i behind door (a Lifts.doors entry) in shaft s (Lifts.shaft), its floor at z, into folder. Returns its record:
-- { name, model, cab, leaves, hum, chime (nil without an asset), zone, zoneSize (the doorway, in the Cab's frame) }.
function LiftBuild.car(folder: Instance, i: number, door, s, z: number)
	local m, flush = Kit.chunk(L.CarName .. i)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local stone, brass = F.LobbyWall, F.LiftDoor
	local zBase = z - L.CarFloorT
	local zTop = z + Plan.DOOR_H + L.CarHead -- the ceiling's underside
	local zRoof = zTop + L.CarCeilingT
	-- the floor and the front wall: sill, jambs, head
	Kit.box(m, "CarFloor", s.back, s.y0, zBase, s.frontIn, s.y1, z, F.LobbyFloor)
	Kit.box(m, "CarSill", s.frontIn, door.a0, zBase, s.front, door.a1, z, brass)
	Kit.box(m, "CarJamb", s.frontIn, s.y0, zBase, s.front, door.a0, zRoof, stone)
	Kit.box(m, "CarJamb", s.frontIn, door.a1, zBase, s.front, s.y1, zRoof, stone)
	Kit.box(m, "CarHead", s.frontIn, door.a0, z + Plan.DOOR_H, s.front, door.a1, zRoof, stone)
	-- the side and back walls on the floor, the ceiling on them
	Kit.box(m, "CarWall", s.back, s.y0, z, s.frontIn, s.yIn0, zTop, stone)
	Kit.box(m, "CarWall", s.back, s.yIn1, z, s.frontIn, s.y1, zTop, stone)
	Kit.box(m, "CarBack", s.back, s.yIn0, z, s.backIn, s.yIn1, zTop, stone)
	Kit.box(m, "CarCeiling", s.back, s.y0, zTop, s.frontIn, s.y1, zRoof, stone)
	-- the ceiling diffuser in its brass ring, with the cab's light
	local inner = rect(s.backIn, s.yIn0, s.frontIn, s.yIn1)
	local inset, ring = L.DiffuserInset, L.DiffuserRing
	local zDiff = zTop - D.DIFFUSER_T
	local diffuser = Kit.box(m, "CarDiffuser", inner[1] + inset, inner[2] + inset, zDiff, inner[3] - inset,
		inner[4] - inset, zTop, P.Glow, { decor = true, CastShadow = false })
	Kit.light(diffuser, "LiftCar")
	Kit.trimRect(m, "DiffuserFrame", { inner[1] + inset - ring, inner[2] + inset - ring, inner[3] - inset + ring,
		inner[4] - inset + ring }, zDiff, zTop, ring, brass, { decor = true })
	-- the handrail round the side and back walls, its free ends on the front wall's inner face
	local c = L.RailSet + L.RailW / 2
	local zr = z + L.RailZ - L.RailW / 2
	local xb = s.backIn - s.out * c
	Kit.trimRun(m, "Handrail", {
		{ s.frontIn, s.yIn0 + c, zr }, { xb, s.yIn0 + c, zr }, { xb, s.yIn1 - c, zr }, { s.frontIn, s.yIn1 - c, zr },
	}, { 0, 0, 1 }, L.RailW, L.RailW, brass)
	-- the operating plate on the front wall's inner face, centred on the jamb beside the door's upper (y) edge
	local cp = L.CarPanel
	local py = (door.a1 + s.yIn1) / 2
	local pz = z + cp.z
	Kit.box(m, "CarPanel", s.frontIn, py - cp.w / 2, pz - cp.h / 2, s.frontIn + s.out * cp.t, py + cp.w / 2, pz + cp.h / 2,
		brass)
	-- the inside, and its sound
	local cab = Kit.box(m, "Cab", s.backIn, s.yIn0, z, s.frontIn, s.yIn1, zTop, P.Invisible, { decor = true })
	cab.CanQuery = false
	cab.AudioCanCollide = false
	m.PrimaryPart = cab
	local zone = Kit.Sound.Zones[L.HumZone]
	local emitter = Instance.new("AudioEmitter")
	emitter.DistanceAttenuationMode = zone.mode
	emitter.DistanceAttenuationBounds = NumberRange.new(zone.near, zone.far)
	emitter.Parent = cab
	local asset = Kit.Sound.Assets[L.Hum]
	local hum = Instance.new("AudioPlayer")
	hum.Name = "Hum"
	hum.Asset = "rbxassetid://" .. asset.id
	hum.Volume = asset.volume
	hum.Looping = true
	hum.Parent = cab
	wire(cab, hum, emitter)
	-- the chime's slot: an AudioPlayer that plays once b3 picks its asset (Kit.Lifts.Chime)
	local chime = Instance.new("AudioPlayer")
	chime.Name = "Chime"
	if L.Chime ~= 0 then
		chime.Asset = "rbxassetid://" .. L.Chime
	end
	chime.Parent = cab
	wire(cab, chime, emitter)
	-- the leaves, in the front wall's middle as the landing's are in theirs
	local axis = Kit.world(0, 1, 0) - Kit.world(0, 0, 0)
	local mid = Kit.world((s.front + s.frontIn) / 2, door.mid, z)
	local _, leaves = Walls.door(m, "CarDoor", "closed", { axis = "y", c0 = s.frontIn, c1 = s.front }, door.a0, door.a1,
		z, F.LiftDoor, { leaves = 2 })
	for _, leaf in leaves do
		leaf:SetAttribute("LiftCar", m.Name)
		leaf:SetAttribute("LiftShut", cab.CFrame:ToObjectSpace(leaf.CFrame))
		leaf:SetAttribute("LiftSlide", LiftBuild.slide(leaf, mid, axis))
		CollectionService:AddTag(leaf, L.LeafTag)
	end
	-- the doorway, from the door line to the lobby face, door high: where someone holds the doors
	local d = rect(s.frontIn, door.a0, door.face, door.a1)
	local zoneCentre = Kit.world((d[1] + d[3]) / 2, (d[2] + d[4]) / 2, z + Plan.DOOR_H / 2)
	local record = {
		name = m.Name,
		model = m,
		cab = cab,
		leaves = leaves,
		hum = hum,
		chime = if L.Chime ~= 0 then chime else nil,
		zone = cab.CFrame:ToObjectSpace(CFrame.new(zoneCentre)),
		zoneSize = Vector3.new(d[3] - d[1], Plan.DOOR_H, d[4] - d[2]),
	}
	flush(folder)
	return record
end

-- the labels of a display's SurfaceGui: name, x and width as shares of the display, top and height as shares
local function label(gui: SurfaceGui, name: string, x: number, w: number, y: number, h: number, text: string)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.BackgroundTransparency = P.Invisible.Transparency
	t.Font = D.SIGN_FONT
	t.TextScaled = true
	t.TextColor3 = F.LiftDoor[2]
	t.Text = text
	t.Parent = gui
	return t
end

-- The landing on floor (a key of Kit.Lifts.Floors) for doors (Lifts.doors), into folder. Returns
-- { panels = { [bank] = { part, lamp, prompt } } }.
function LiftBuild.landing(folder: Instance, floor: string, doors)
	local m, flush = Kit.chunk("Landing_" .. floor)
	local z = L.Floors[floor].z
	local out = { panels = {} }
	local stone, brass = F.LobbyWall, F.LiftDoor
	local home = L.Floors[L.MAIN]
	for b in L.Banks do
		local d1, d2 = doors[(b - 1) * Plan.LIFTS_PER_BANK + 1], doors[(b - 1) * Plan.LIFTS_PER_BANK + 2]
		local cp, lamp = L.CallPanel, L.Lamp
		local face, inward = d1.face, d1.inward
		local y = (d1.a1 + d2.a0) / 2
		local zc = z + cp.z
		local panel = Kit.box(m, "CallPanel", face, y - cp.w / 2, zc - cp.h / 2, face + inward * cp.t, y + cp.w / 2,
			zc + cp.h / 2, brass)
		local front = face + inward * cp.t
		local button = Kit.box(m, "CallLamp", front, y - lamp.w / 2, zc - lamp.w / 2, front + inward * lamp.t,
			y + lamp.w / 2, zc + lamp.w / 2, brass)
		local a = Instance.new("Attachment")
		a.Name = "Prompt"
		a.Position = panel.CFrame:PointToObjectSpace(Kit.world(front, y, zc))
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = L.PromptText
		prompt.RequiresLineOfSight = false
		prompt.Parent = a
		a.Parent = panel
		out.panels[b] = { part = panel, lamp = button, prompt = prompt }
	end
	local dp = L.Display
	for i, door in doors do
		local z0 = z + Plan.DOOR_H + dp.gap
		local plate = Kit.box(m, "Display", door.face, door.a0, z0, door.face + door.inward * dp.t, door.a1, z0 + dp.h,
			stone)
		plate:SetAttribute("LiftCar", L.CarName .. i)
		CollectionService:AddTag(plate, L.DisplayTag)
		local gui = Instance.new("SurfaceGui")
		gui.Face = if door.inward > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = D.WORDMARK_PPS
		gui.LightInfluence = D.WORDMARK_LIGHT
		local arrow, split = L.DisplayArrow, L.DisplaySplit
		label(gui, "Arrow", 0, arrow, 0, 1, "")
		label(gui, "Number", arrow, split - arrow, 0, 1, L.MAIN)
		label(gui, "Ko", split, 1 - split, 0, 1 / 2, home.ko)
		label(gui, "En", split, 1 - split, 1 / 2, 1 / 2, home.en)
		gui.Parent = plate
	end
	flush(folder)
	return out
end

-- Builds Workspace.<Folder> (replacing it) under parent: the cars at Kit.Lifts.MAIN and a landing per floor in floors.
-- doors: Lifts.doors(Plan); shafts[i]: Lifts.shaft for door i. Returns { folder, cars = { [i] = car record },
-- landings = { [floor] = landing record } }.
function LiftBuild.build(parent: Instance, floors: { string }, doors, shafts)
	local old = parent:FindFirstChild(L.Folder)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = L.Folder
	folder.Parent = parent
	local out = { folder = folder, cars = {}, landings = {} }
	local z = L.Floors[L.MAIN].z
	for i, door in doors do
		out.cars[i] = LiftBuild.car(folder, i, door, shafts[i], z)
	end
	for _, floor in floors do
		out.landings[floor] = LiftBuild.landing(folder, floor, doors)
	end
	return out
end

return LiftBuild
