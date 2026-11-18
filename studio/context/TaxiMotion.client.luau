-- Air-taxi motion, on each client (a Script with RunContext Client, cloned into the Taxis model
-- by Context.taxis). Every craft glides along its route, a closed Catmull-Rom loop through the
-- route's waypoints, at the route's constant speed, placed by the server clock so every player
-- sees the same sky. The server's craft stay where the build parked them. Routes, speeds,
-- slots and the bank and bob values are attributes the build wrote on the Taxis model.
-- Each craft also gets its hum here (DECISIONS 5d-12), so the context build and its snapshot stay
-- as they are: a looping AudioPlayer wired to an emitter in its body, which moves with it. The craft
-- of a route take the hums HumAsset<i> (at HumVolume<i>) in turn by slot, rolling off by HumMode
-- between HumNear and HumFar (Kit.Sound.TaxiHum, attributes the build wrote on the model).
-- Mirror of studio/context/TaxiMotion.client.luau in the project folder.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the one place this script spells them: the street sound's folder and its names table, which names the rest
local SOUND_FOLDER = "DalbitSound"
local NAMES_MODULE = "StreetSoundNames"
type StreetSoundNamesT = typeof(require(ReplicatedStorage.DalbitSound.StreetSoundNames))
local N = require(ReplicatedStorage:WaitForChild(SOUND_FOLDER):WaitForChild(NAMES_MODULE)) :: StreetSoundNamesT

local model = script.Parent
local SAMPLES = 24              -- arc-length samples per spline segment
local LOOK = 4                  -- studs ahead and behind for the heading and the turn rate
-- motion values from ContextPlan.TAXI, written on the model by the build
local BANK_MAX = math.rad(model:GetAttribute("bank_max"))
local BANK_GAIN = model:GetAttribute("bank_gain")
local BOB = model:GetAttribute("bob")
local BOB_RATE = model:GetAttribute("bob_rate")

local function catmull(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

-- A closed route sampled into points with their cumulative arc lengths.
local function sampleRoute(folder)
	local pts = {}
	while folder:GetAttribute(string.format("P%02d", #pts + 1)) do
		table.insert(pts, folder:GetAttribute(string.format("P%02d", #pts + 1)))
	end
	local n = #pts
	local samples, lengths = {}, {}
	local total, prev = 0, nil
	for i = 1, n do
		local p0, p1, p2, p3 = pts[(i - 2) % n + 1], pts[i], pts[i % n + 1], pts[(i + 1) % n + 1]
		for s = 0, SAMPLES - 1 do
			local p = catmull(p0, p1, p2, p3, s / SAMPLES)
			if prev then
				total += (p - prev).Magnitude
			end
			table.insert(samples, p)
			table.insert(lengths, total)
			prev = p
		end
	end
	total += (samples[1] - prev).Magnitude
	return { samples = samples, lengths = lengths, total = total }
end

-- The point at arc length d along a route (wrapped round the loop).
local function at(route, d)
	d %= route.total
	local L, S = route.lengths, route.samples
	local lo, hi = 1, #L
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if L[mid] <= d then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local lb = (lo == #L) and route.total or L[lo + 1]
	return S[lo]:Lerp(S[lo % #S + 1], (d - L[lo]) / math.max(lb - L[lo], 1e-6))
end

local routes = {}
for _, f in model.Routes:GetChildren() do
	routes[f.Name] = { path = sampleRoute(f), speed = f:GetAttribute("Speed"), craft = f:GetAttribute("Craft") }
end

local hums = 0
while model:GetAttribute(N.Prefix.HumAsset .. hums + 1) do
	hums += 1
end

local function hum(craft, slot)
	local body = craft.PrimaryPart
	if hums == 0 or not body then
		return
	end
	local i = (slot - 1) % hums + 1
	local player = Instance.new(N.Class.AudioPlayer)
	player.Name = N.Prefix.Hum
	player.Asset = model:GetAttribute(N.Prefix.HumAsset .. i)
	player.Volume = model:GetAttribute(N.Prefix.HumVolume .. i)
	player.Looping = true
	player.AutoPlay = true
	player.Parent = craft
	local e = Instance.new(N.Class.AudioEmitter)
	e.Name = N.Inst.HumEmitter
	e.DistanceAttenuationMode = Enum.DistanceAttenuationMode[model:GetAttribute(N.Attr.HumMode)]
	e.DistanceAttenuationBounds = NumberRange.new(model:GetAttribute(N.Attr.HumNear), model:GetAttribute(N.Attr.HumFar))
	e.Parent = body
	local w = Instance.new("Wire")
	w.SourceInstance = player
	w.TargetInstance = e
	w.Parent = player
	player:Play()
end

local fleet = {}
for _, m in model:GetChildren() do
	if m:IsA("Model") and m:GetAttribute("Route") then
		local r = routes["Route" .. m:GetAttribute("Route")]
		local slot = m:GetAttribute(N.Attr.Slot)
		table.insert(fleet, { model = m, route = r, offset = (slot - 1) / r.craft * r.path.total, phase = slot })
		hum(m, slot)
	end
end

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	for _, c in fleet do
		local r = c.route
		local d = now * r.speed + c.offset
		local p = at(r.path, d)
		local ahead, behind = at(r.path, d + LOOK) - p, p - at(r.path, d - LOOK)
		-- heading change over 2 * LOOK studs, wrapped to -pi..pi; positive is a left turn
		local turn = (math.atan2(ahead.X, ahead.Z) - math.atan2(behind.X, behind.Z) + math.pi) % (2 * math.pi) - math.pi
		local bank = math.clamp(turn / (2 * LOOK / r.speed) * BANK_GAIN, -BANK_MAX, BANK_MAX)
		local pos = p + Vector3.new(0, BOB * math.sin(now * BOB_RATE + c.phase), 0)
		-- craft are built nose along +X; lookAt points -Z forward, so turn +X onto it, rolled by bank
		c.model:PivotTo(CFrame.lookAt(pos, pos + ahead) * CFrame.Angles(0, 0, bank) * CFrame.Angles(0, math.pi / 2, 0))
	end
end)
