-- The street's sound on each client (phase 5o; docs/detail-notes/5o-atmos/design.md): a Script with RunContext
-- Client, cloned into the district's Traffic model by DistrictSound.build beside CarMotion and the copies of CarModel
-- and DistrictPlan, with Kit's values as its attributes (it can't require Kit).
-- Cars: one looping player per hum (HumAsset<i>, HumVolume<i>), made here, and an emitter on every car's body (its
-- PrimaryPart, which CarMotion moves) rolling off by HumMode between HumNear and HumFar, fed by the hums in turn by
-- the car's place in CARS; the roll-off is the pass-by. DistrictSound asserts HumFar is inside TRAFFIC.car_range, so
-- a car parked beyond CarMotion's reach is never heard.
-- Crossings: every carrier tagged CrossingTag (DistrictSound; per signalled node, its Node and its walk Phase) is
-- found as it streams in. Its node's player beeps while that phase is green, every CrossingSteady seconds from the
-- green's start, and while it flashes (amber), once at each change of the walk lamp, as CarMotion flashes it
-- (TRAFFIC.flash_hz). The beats come from workspace:GetServerTimeNow() and the phase schedule (CarModel.signals), so
-- every client beeps together. Nothing here replicates.
-- Mirror of studio/context/StreetSound.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local model = script.Parent
local DP = require(model:WaitForChild("DistrictPlan"))
local CarModel = require(model:WaitForChild("CarModel"))
local TR = DP.TRAFFIC
local SIG = CarModel.signals(DP)
local STEADY = script:GetAttribute("CrossingSteady")

-- ---------------------------------------------------------------- the cars' hum
local hums = {}
while script:GetAttribute("HumAsset" .. #hums + 1) do
	local i = #hums + 1
	local player = Instance.new("AudioPlayer")
	player.Name = "Hum" .. i
	player.Asset = script:GetAttribute("HumAsset" .. i)
	player.Volume = script:GetAttribute("HumVolume" .. i)
	player.Looping = true
	player.Parent = script
	table.insert(hums, player)
end

if #hums > 0 then
	local cm = CarModel.new(DP)
	local mode = Enum.DistanceAttenuationMode[script:GetAttribute("HumMode")]
	local bounds = NumberRange.new(script:GetAttribute("HumNear"), script:GetAttribute("HumFar"))
	for _, m in model:GetDescendants() do
		local i = m:IsA("Model") and m:GetAttribute("Loop") and cm:index(m:GetAttribute("Loop"), m:GetAttribute("Slot"))
		if i and m.PrimaryPart then
			local e = Instance.new("AudioEmitter")
			e.Name = "HumEmitter"
			e.DistanceAttenuationMode = mode
			e.DistanceAttenuationBounds = bounds
			e.Parent = m.PrimaryPart
			local w = Instance.new("Wire")
			w.SourceInstance = hums[(i - 1) % #hums + 1]
			w.TargetInstance = e
			w.Parent = e
		end
	end
	for _, player in hums do
		player:Play()
	end
end

-- ---------------------------------------------------------------- the crossings
local nodes = {} -- player -> {off, ph, carriers = {carrier -> true}, beat}

local function addCarrier(c)
	local player = c.Parent and c.Parent:FindFirstChildOfClass("AudioPlayer")
	local off, ph = SIG.offsets[c:GetAttribute("Node")], SIG.phases[c:GetAttribute("Phase")]
	if not (player and off and ph) then
		warn("StreetSound: crossing " .. c:GetFullName() .. " lacks its player, a known Node or a known Phase")
		return
	end
	local n = nodes[player]
	if not n then
		n = { off = off, ph = ph, carriers = {}, beat = nil }
		nodes[player] = n
	end
	n.carriers[c] = true
end

local function removeCarrier(c)
	for player, n in nodes do
		n.carriers[c] = nil
		if next(n.carriers) == nil then
			nodes[player] = nil
		end
	end
end

local tag = script:GetAttribute("CrossingTag")
for _, c in CollectionService:GetTagged(tag) do
	addCarrier(c)
end
CollectionService:GetInstanceAddedSignal(tag):Connect(addCarrier)
CollectionService:GetInstanceRemovedSignal(tag):Connect(removeCarrier)

-- the beat a node's walk is on at t: a steady tick through the green, a lamp change through the flash, none else
local function beatAt(n, t)
	local state, rel = CarModel.phase(SIG, n.off, n.ph, t)
	if state == "green" then
		return math.floor(rel / STEADY)
	elseif state == "amber" then
		-- negative, so it never meets a green beat: CarMotion's flash index, rel from the phase's start
		return -1 - math.floor(2 * rel * TR.flash_hz)
	end
	return nil
end

RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	for player, n in nodes do
		local beat = beatAt(n, now)
		if beat ~= n.beat then
			n.beat = beat
			if beat then
				player.TimePosition = 0
				player:Play()
			end
		end
	end
end)
