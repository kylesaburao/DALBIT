-- Ground traffic motion, on each client (a Script with RunContext Client, cloned into the district's
-- Traffic model by Traffic.build, beside copies of CarModel and DistrictPlan). Every car within
-- TRAFFIC.car_range of the camera is placed from workspace:GetServerTimeNow() by CarModel's smooth
-- pose (the plan's car model: leader profile, platoon delay and back offset, the rear axle trailing
-- the front), turned along its axles, its spokes turned by the distance it has run; every signal lamp
-- (tag TRAFFIC.lamp_tag, built by District) within TRAFFIC.signal_range follows the phase schedule
-- (CarModel.signals: DistrictPlan.SIGNALS, each node's offset). Distant cars hide and mute. Distant lamps retain their state. The
-- server's cars stay where the build parked them.
-- Mirror of studio/context/CarMotion.client.luau in the project folder.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the one place this script spells them: the street sound's folder and its names table, which names the rest
local SOUND_FOLDER = "DalbitSound"
local NAMES_MODULE = "StreetSoundNames"
type StreetSoundNamesT = typeof(require(ReplicatedStorage.DalbitSound.StreetSoundNames))
local N = require(ReplicatedStorage:WaitForChild(SOUND_FOLDER):WaitForChild(NAMES_MODULE)) :: StreetSoundNamesT

local model = script.Parent
local DP = require(model:WaitForChild(N.Module.DistrictPlan))
local CarModel = require(model:WaitForChild(N.Module.CarModel))
local TR = DP.TRAFFIC
local cm = CarModel.new(DP)
local CAR_R2 = TR.car_range * TR.car_range
local SIG_R2 = TR.signal_range * TR.signal_range
local ROAD_Y = DP.GROUND_Z + DP.GROUND.road_z
local BULK = Enum.BulkMoveMode.FireCFrameChanged

-- cars: every part with its offset from the car's frame (the pivot the build set); spokes also
-- split into their place and turn, so a spin goes between them
local function show(c, visible: boolean)
	for _, part in c.parts do
		part.LocalTransparencyModifier = if visible then 0 else 1
	end
	c.model:SetAttribute(N.Attr.InRange, visible)
end

local function place(c, x, y, h, s)
	local frame = CarModel.frame(DP, x, y, h, c.len)
	local cfs, offs = c.cfs, c.offs
	for k = 1, #offs do
		cfs[k] = frame * offs[k]
	end
	-- rolling forward along +x turns a wheel's top toward +x: a negative turn about z
	local spin = CFrame.Angles(0, 0, -(s % (2 * math.pi * c.r)) / c.r)
	for _, k in c.spokes do
		cfs[k] = frame * c.spokeAt[k] * spin * c.spokeTurn[k]
	end
	workspace:BulkMoveTo(c.parts, cfs, BULK)
end

local fleet = {}
for _, m in model:GetDescendants() do
	if m:IsA("Model") and m:GetAttribute(N.Attr.Loop) then
		local i = cm:index(m:GetAttribute(N.Attr.Loop), m:GetAttribute(N.Attr.Slot))
		if i then
			local frame0 = m:GetPivot()
			local parts, offs, spokes, spokeAt, spokeTurn = {}, {}, {}, {}, {}
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					local off = frame0:ToObjectSpace(p.CFrame)
					table.insert(parts, p)
					table.insert(offs, off)
					if p.Name == "Spoke" then
						table.insert(spokes, #parts)
						spokeAt[#parts] = CFrame.new(off.Position)
						spokeTurn[#parts] = off.Rotation
					end
				end
			end
			local car = {
				model = m,
				i = i,
				len = cm.cars[i].len,
				r = TR.shapes[cm.cars[i].type].r,
				parts = parts,
				offs = offs,
				cfs = table.clone(offs),
				spokes = spokes,
				spokeAt = spokeAt,
				spokeTurn = spokeTurn,
			}
			show(car, false)
			car.visible = false
			table.insert(fleet, car)
		end
	end
end

-- signals: the phase schedule (CarModel.signals); lamps by part, kept in a list for the hot loop
local SIG = CarModel.signals(DP)
local PHASE, OFFSET = SIG.phases, SIG.offsets
local lamps, slotOf = {}, {}

local function addLamp(p)
	if slotOf[p] or not p:IsA("BasePart") then
		return
	end
	local off, ph = OFFSET[p:GetAttribute(N.Attr.Node)], PHASE[p:GetAttribute(N.Attr.Phase)]
	local colour, litColor = p:GetAttribute("Colour"), p:GetAttribute("LitColor")
	if not (off and ph and colour and typeof(litColor) == "Color3") then
		warn("CarMotion: signal lamp " .. p:GetFullName() .. " lacks a known Node or Phase, a Colour or a LitColor")
		return
	end
	table.insert(lamps, {
		part = p,
		pos = p.Position,
		off = off,
		ph = ph,
		colour = colour,
		litColor = litColor,
		material = p.Material,
		color = p.Color,
		on = false,
	})
	slotOf[p] = #lamps
end

local function removeLamp(p)
	local k = slotOf[p]
	if not k then
		return
	end
	local last = lamps[#lamps]
	lamps[k] = last
	slotOf[last.part] = k
	lamps[#lamps] = nil
	slotOf[p] = nil
end

for _, p in CollectionService:GetTagged(TR.lamp_tag) do
	addLamp(p)
end
CollectionService:GetInstanceAddedSignal(TR.lamp_tag):Connect(addLamp)
CollectionService:GetInstanceRemovedSignal(TR.lamp_tag):Connect(removeLamp)

-- Whether a lamp is lit at t: car heads green (or an arrow) in their phase's green, amber in its
-- amber, red otherwise; pedestrian heads as Seoul's: the green walker steady in the P green and
-- flashing in its amber (the flash window), the red walker dark then and steady otherwise.
local function lit(l, t): boolean
	local state, rel = CarModel.phase(SIG, l.off, l.ph, t)
	local c = l.colour
	if c == "green" or c == "arrow" then
		return state == "green"
	elseif c == "amber" then
		return state == "amber"
	elseif c == "walk" then
		return state == "green" or (state == "amber" and math.floor(2 * rel * TR.flash_hz) % 2 == 0)
	elseif c == "red" or c == "dont" then
		return state == "red"
	end
	return false
end

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	local cp = workspace.CurrentCamera.CFrame.Position
	local px, py, pz = cp.X, cp.Y, cp.Z
	for _, c in fleet do
		local x, y, h, s = cm:pose(c.i, now, true)
		local dx, dy, dz = x - px, ROAD_Y - py, -y - pz
		CarModel.present(c, dx * dx + dy * dy + dz * dz <= CAR_R2, place, show, x, y, h, s)
	end
	for _, l in lamps do
		local q = l.pos
		local dx, dy, dz = q.X - px, q.Y - py, q.Z - pz
		if dx * dx + dy * dy + dz * dz <= SIG_R2 then
			local on = lit(l, now)
			if on ~= l.on then
				l.on = on
				l.part.Material = if on then Enum.Material.Neon else l.material
				l.part.Color = if on then l.litColor else l.color
			end
		end
	end
end)
