-- The shared client motion script (item 19.4; README section 13): slow, small ambient motion on each client, never on
-- the server, so nothing replicates and the snapshot stays stable. Build.motion clones it once into a Building's
-- root, sets every Kit.Motion value as an attribute on it and enables it (RunContext Client). It finds the moving
-- pieces under its parent by their CollectionService tags (the attributes FlickerTag, FanTag, SwayTag, SteamTag),
-- follows them as they stream in and out (GetInstanceAddedSignal / GetInstanceRemovedSignal), assumes no parent
-- model, keeps each piece's rest state and moves only those within the Range attribute of the camera, putting a
-- piece back at rest when the camera leaves its range. Per effect:
--   Flicker  fire lights (Brightness) and ember parts (Color) dim to between FlickerMin and 1 of their rest value,
--            along a smooth noise FlickerRate steps a second; a light and its ember part share the noise, so they
--            flicker together. A grill's ember bed (a FlickerTag part named EmberName) and its light are the Ember
--            effect's instead
--   Ember    (brief 22 item 20) a grill's ember bed, the grill tables' and the communal trench's: it takes EmberColor
--            as its rest colour whatever it was built with. While lit (anyone sits at its table, found by the
--            SeatedAttribute attribute on the table's model; an ember with no table is lit) and the player's reduce
--            motion is off, it eases in over EmberEase seconds: the colour drifts toward EmberDriftColor along a
--            slow noise (EmberDriftRate steps a second, a random phase per ember), its light dips by up to
--            EmberLightDip along another (EmberLightRate), and a ParticleEmitter made here rises EmberSparkRate
--            fleck-sized sparks a second that fade out before the grate's top. Not lit, or reduce motion on (the
--            player attribute ReduceMotion names): a steady glow at rest, no sparks
--   Fan      a fan's Blades model turns about its Pivot attribute at FanSpeed degrees a second
--   Sway     each tree-canopy part leans about its tree's Pivot attribute, SwayAngle either way over SwayPeriod
--   Steam    a stone pot's steam ParticleEmitter takes the Steam values and runs
--   Smoke    (phase 5c3, by the SmokeTag attribute) a grill's smoke ParticleEmitter takes the Smoke values and runs
--   Ripple   (phase 5c3, by the RippleTag attribute) a channel's ripple sheet bobs RippleAmplitude and tilts
--            RippleTilt degrees about its long axis, a quarter period apart, over RipplePeriod
-- A piece's place in plan sets its phase, so neighbouring pieces don't move in step. Phase 5c3 extends it.
-- Mirror of studio/build/Build/Ambient.client.luau in the project folder.
local RunService = game:GetService("RunService")
if not RunService:IsClient() then
	return
end
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local TURN = 2 * math.pi -- a full turn, in radians
local root = script.Parent
-- the Kit.Motion values, read live from the script's attributes (so they can be tuned in Play)
local M = setmetatable({}, {
	__index = function(_, name)
		return script:GetAttribute(name)
	end,
})

-- each moving part's CFrame in its piece's Pivot frame, taken the first time it is seen: only this script moves it
-- and only on this client, so a part first seen (built, or streamed in) is at rest
local offsetOf = setmetatable({}, { __mode = "k" })

-- put piece's parts (the piece itself when it is a part, else the parts under it, which may stream in one by one) at
-- `turn`, a rotation about the CFrame `pivot`; CFrame.identity puts them back at rest
local function turnAbout(piece, pivot, turn)
	local function place(part)
		local offset = offsetOf[part]
		if not offset then
			offset = pivot:ToObjectSpace(part.CFrame)
			offsetOf[part] = offset
		end
		part.CFrame = pivot * turn * offset
	end
	if piece:IsA("BasePart") then
		place(piece)
	else
		for _, d in piece:GetDescendants() do
			if d:IsA("BasePart") then
				place(d)
			end
		end
	end
end

-- a flicker's level at time t for a piece at `at`: FlickerMin to 1
local function flicker(at, t)
	local n = math.clamp(math.noise(t * M.FlickerRate, at.X, at.Z) + 1 / 2, 0, 1)
	return M.FlickerMin + (1 - M.FlickerMin) * n
end

-- a grill's ember bed: a part named EmberName (the tag is the Flicker effect's, FlickerTag)
local function isEmber(piece)
	return piece:IsA("BasePart") and piece.Name == M.EmberName
end

-- whether the local player has reduce motion on (the player attribute ReduceMotion names, set from Kit.Settings)
local function reduced()
	local name = M.ReduceMotion
	return name ~= nil and Players.LocalPlayer:GetAttribute(name) == true
end

-- the grill table's model above an ember: the one carrying the SeatedAttribute attribute, else nil (the trench's)
local function tableOf(piece)
	local m = piece.Parent
	while m and m ~= root and m ~= workspace do
		if m:GetAttribute(M.SeatedAttribute) ~= nil then
			return m
		end
		m = m.Parent
	end
	return nil
end

-- a table model's Seats, kept as parts of it stream in and out
local seatsOf = setmetatable({}, { __mode = "k" })
local function seatsIn(model)
	local seats = seatsOf[model]
	if not seats then
		seats = {}
		for _, d in model:GetDescendants() do
			if d:IsA("Seat") then
				table.insert(seats, d)
			end
		end
		model.DescendantAdded:Connect(function(d)
			if d:IsA("Seat") then
				table.insert(seats, d)
			end
		end)
		seatsOf[model] = seats
	end
	return seats
end

-- whether anyone sits at a table model (a Seat streamed out is dropped)
local function occupied(model)
	local seats = seatsIn(model)
	for i = #seats, 1, -1 do
		local s = seats[i]
		if not s.Parent then
			table.remove(seats, i)
		elseif s.Occupant then
			return true
		end
	end
	return false
end

local function approach(value, target, step)
	if value < target then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

-- the face of a part that points most nearly up (a Kit.cylinder's runs along its local X, a Kit.box's is Top)
local function upFace(part)
	local best, bestUp = Enum.NormalId.Top, -math.huge
	for _, face in Enum.NormalId:GetEnumItems() do
		local up = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(face)).Y
		if up > bestUp then
			best, bestUp = face, up
		end
	end
	return best
end

-- an ember's spark emitter, made here (client side only) the first time it is wanted
local function sparksOf(piece, rest)
	local e = rest.sparks
	if e and e.Parent == piece then
		return e
	end
	e = Instance.new("ParticleEmitter")
	e.Name = "Sparks"
	e.EmissionDirection = upFace(piece)
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface -- from the bed's top face, not from inside it
	e.Enabled = false
	e.Rate = M.EmberSparkRate
	e.Lifetime = NumberRange.new(M.EmberSparkLife)
	e.Speed = NumberRange.new(M.EmberSparkSpeed)
	e.SpreadAngle = Vector2.new(M.EmberSparkSpread, M.EmberSparkSpread)
	e.Size = NumberSequence.new(M.EmberSparkSize)
	e.Color = ColorSequence.new(M.EmberSparkColor)
	e.LightEmission = 1
	e.LightInfluence = 0
	-- opaque for the first half of its life, then fading out
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1 / 2, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = piece
	rest.sparks = e
	return e
end

-- a steam or smoke emitter's look, from the values named prefix .. Rate, Life, Speed, Size and Transparency
-- (prefix "Steam" or "Smoke"): puffs that grow to twice their Size as they rise, fading in to their Transparency
-- halfway through their life and out again
local function puffLook(e, prefix)
	local size = M[prefix .. "Size"]
	e.Rate = M[prefix .. "Rate"]
	e.Lifetime = NumberRange.new(M[prefix .. "Life"])
	e.Speed = NumberRange.new(M[prefix .. "Speed"])
	e.Size = NumberSequence.new(size, 2 * size)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1 / 2, M[prefix .. "Transparency"]),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- one effect: the tag attribute naming its pieces; rest(piece), what to keep of a piece at rest; step(piece, rest,
-- t, at), how to move it at time t (seconds) when it is at `at` within range; stop(piece, rest), back to rest
local effects = {
	Flicker = {
		tag = "FlickerTag",
		-- not a grill's ember bed or the light on it (the Ember effect's)
		accepts = function(piece)
			return not isEmber(piece) and not (piece:IsA("Light") and piece.Parent ~= nil and isEmber(piece.Parent))
		end,
		rest = function(piece)
			return {
				brightness = if piece:IsA("Light") then piece.Brightness else nil,
				color = if piece:IsA("BasePart") then piece.Color else nil,
			}
		end,
		step = function(piece, rest, t, at)
			local k = flicker(at, t)
			if rest.brightness then
				piece.Brightness = rest.brightness * k
			elseif rest.color then
				piece.Color = rest.color:Lerp(Color3.new(), 1 - k)
			end
		end,
		stop = function(piece, rest)
			if rest.brightness then
				piece.Brightness = rest.brightness
			elseif rest.color then
				piece.Color = rest.color
			end
		end,
	},
	-- a grill's ember bed (brief 22 item 20): its light is found on it, a child Light; it is set to EmberColor when first
	-- seen, so a bed built with an older Palette glows the same
	Ember = {
		tag = "FlickerTag",
		accepts = isEmber,
		rest = function(piece)
			if typeof(M.EmberColor) == "Color3" then
				piece.Color = M.EmberColor
			end
			return { phase = math.random() * 1000, level = 0, model = tableOf(piece) or false }
		end,
		step = function(piece, rest, t)
			local dt = math.min(t - (rest.last or t), 0.1)
			rest.last = t
			local lit = not reduced() and (rest.model == false or occupied(rest.model))
			if lit then
				sparksOf(piece, rest).Enabled = true
			elseif rest.sparks and rest.sparks.Parent == piece then
				rest.sparks.Enabled = false
			end
			rest.level = approach(rest.level, if lit then 1 else 0, dt / M.EmberEase)
			if rest.level == 0 and rest.settled then
				return
			end
			rest.settled = rest.level == 0
			local light = rest.light
			if not light or light.Parent ~= piece then
				light = piece:FindFirstChildWhichIsA("Light")
				rest.light = light
				rest.lightRest = light and light.Brightness
			end
			local drift = math.clamp(math.noise(t * M.EmberDriftRate, rest.phase, 0) + 1 / 2, 0, 1)
			piece.Color = M.EmberColor:Lerp(M.EmberDriftColor, drift * rest.level)
			if light then
				local dip = math.clamp(math.noise(t * M.EmberLightRate, rest.phase + 1 / 3, 1 / 2) + 1 / 2, 0, 1)
				light.Brightness = rest.lightRest * (1 - M.EmberLightDip * dip * rest.level)
			end
		end,
		stop = function(piece, rest)
			rest.last, rest.level, rest.settled = nil, 0, false
			piece.Color = M.EmberColor
			if rest.light and rest.light.Parent == piece then
				rest.light.Brightness = rest.lightRest
			end
			if rest.sparks and rest.sparks.Parent == piece then
				rest.sparks.Enabled = false
			end
		end,
	},
	Fan = {
		tag = "FanTag",
		rest = function(piece)
			return { pivot = piece:GetAttribute("Pivot") }
		end,
		step = function(piece, rest, t)
			turnAbout(piece, rest.pivot, CFrame.Angles(0, math.rad(M.FanSpeed) * t, 0))
		end,
		stop = function(piece, rest)
			turnAbout(piece, rest.pivot, CFrame.identity)
		end,
	},
	Sway = {
		tag = "SwayTag",
		rest = function(piece)
			local pivot = piece:GetAttribute("Pivot")
			return { pivot = pivot, phase = pivot.X + pivot.Z }
		end,
		step = function(piece, rest, t)
			local lean = math.rad(M.SwayAngle) * math.sin(TURN * t / M.SwayPeriod + rest.phase)
			turnAbout(piece, rest.pivot, CFrame.Angles(lean, 0, 0))
		end,
		stop = function(piece, rest)
			turnAbout(piece, rest.pivot, CFrame.identity)
		end,
	},
	Steam = {
		tag = "SteamTag",
		rest = function(_piece)
			return {}
		end,
		-- an emitter that is off (as built, or streamed back in) takes the look and starts
		step = function(piece)
			if not piece.Enabled then
				puffLook(piece, "Steam")
				piece.Enabled = true
			end
		end,
		stop = function(piece)
			piece.Enabled = false
		end,
	},
	-- phase 5c3: a grill's smoke emitter (Furniture.grill with opts.motion), as the steam with the Smoke values
	Smoke = {
		tag = "SmokeTag",
		rest = function(_piece)
			return {}
		end,
		step = function(piece)
			if not piece.Enabled then
				puffLook(piece, "Smoke")
				piece.Enabled = true
			end
		end,
		stop = function(piece)
			piece.Enabled = false
		end,
	},
	-- phase 5c3: a ripple sheet over a channel's water bobs and tilts about its rest CFrame (Kit.box parts: their local
	-- Z runs along plan y, the channel's length)
	Ripple = {
		tag = "RippleTag",
		rest = function(piece)
			return { cframe = piece.CFrame, phase = piece.Position.X + piece.Position.Z }
		end,
		step = function(piece, rest, t)
			local a = TURN * t / M.RipplePeriod + rest.phase
			local bob = M.RippleAmplitude * math.sin(a)
			local tilt = math.rad(M.RippleTilt) * math.cos(a)
			piece.CFrame = rest.cframe * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, tilt)
		end,
		stop = function(piece, rest)
			piece.CFrame = rest.cframe
		end,
	},
}

-- a piece's place: its Pivot attribute's, a part's, else its parent part's (a light's, an emitter's)
local function where(piece)
	local pivot = piece:GetAttribute("Pivot")
	if typeof(pivot) == "CFrame" then
		return pivot.Position
	elseif piece:IsA("BasePart") then
		return piece.Position
	end
	local p = piece:FindFirstAncestorWhichIsA("BasePart")
	return p and p.Position
end

-- tracked pieces per effect (piece -> its rest state) while they are in this client's DataModel; a piece's rest
-- state outlives a stream-out, so it is taken only once
local tracked = {}
local restOf = setmetatable({}, { __mode = "k" })
local connections = {}
local function watch(name, effect)
	local tag = M[effect.tag]
	if type(tag) ~= "string" then
		return
	end
	tracked[name] = {}
	local function add(piece)
		if piece:IsDescendantOf(root) and (effect.accepts == nil or effect.accepts(piece)) then
			restOf[piece] = restOf[piece] or effect.rest(piece)
			tracked[name][piece] = restOf[piece]
		end
	end
	for _, piece in CollectionService:GetTagged(tag) do
		add(piece)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(tag):Connect(function(piece)
		tracked[name][piece] = nil
	end))
end

for name, effect in effects do
	watch(name, effect)
end

local start = os.clock()
table.insert(connections, RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local t = os.clock() - start
	for name, pieces in tracked do
		local effect = effects[name]
		for piece, rest in pieces do
			local at = where(piece)
			local near = at ~= nil and (at - eye).Magnitude <= M.Range
			if near then
				effect.step(piece, rest, t, at)
			elseif rest.near then
				effect.stop(piece, rest)
			end
			rest.near = near
		end
	end
end))

script.Destroying:Connect(function()
	for _, c in connections do
		c:Disconnect()
	end
end)
