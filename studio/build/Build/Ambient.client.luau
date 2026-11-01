--!strict
-- The shared client motion script (item 19.4; README section 13): slow, small ambient motion on each client, never on
-- the server, so nothing replicates and the snapshot stays stable. Build.motion clones it once into a Building's
-- root, sets every Kit.Motion value as an attribute on it and enables it (RunContext Client). It finds the moving
-- pieces under its parent by their CollectionService tags (BuildNames.Motion.Tags), follows them as they stream in
-- and out (GetInstanceAddedSignal / GetInstanceRemovedSignal), assumes no parent model, keeps each piece's rest state
-- and moves only those within the Range attribute of the camera, putting a piece back at rest when the camera leaves
-- its range. Per effect:
--   Flicker  fire lights (Brightness) and ember parts (Color) dim to between FlickerMin and 1 of their rest value,
--            along a smooth noise FlickerRate steps a second; a light and its ember part share the noise, so they
--            flicker together. A grill's ember bed (a Flicker part named BuildNames.Motion.Ember) and its light are
--            the Ember effect's instead
--   Ember    (brief 22 item 20) a grill's ember bed, the grill tables' and the communal trench's: it takes EmberColor
--            as its rest colour whatever it was built with. While lit (anyone sits at its table, found by the
--            SizzleAt attribute on the table's model; an ember with no table is lit) and the player's reduce
--            motion is off, it eases in over EmberEase seconds: the colour drifts toward EmberDriftColor along a
--            slow noise (EmberDriftRate steps a second, a random phase per ember), its light dips by up to
--            EmberLightDip along another (EmberLightRate), and a ParticleEmitter made here rises EmberSparkRate
--            fleck-sized sparks a second that fade out before the grate's top. Not lit, or reduce motion on (the
--            player attribute ReduceMotion names): a steady glow at rest, no sparks
--   Fan      a fan's Blades model turns about its Pivot attribute at FanSpeed degrees a second
--   Sway     each tree-canopy part leans about its tree's Pivot attribute, SwayAngle either way over SwayPeriod
--   Steam    a stone pot's steam ParticleEmitter takes the Steam values and runs
--   Smoke    (phase 5c3) a grill's smoke ParticleEmitter takes the Smoke values and runs
--   Ripple   (phase 5c3) a channel's ripple sheet bobs RippleAmplitude and tilts
--            RippleTilt degrees about its long axis, a quarter period apart, over RipplePeriod
-- A piece's place in plan sets its phase, so neighbouring pieces don't move in step. Phase 5c3 extends it.
-- The tags, the Pivot attribute, the ember's name and the grill table's attribute come from BuildNames
-- (ReplicatedStorage.DalbitShared.BuildNames).
-- Mirror of studio/build/Build/Ambient.client.luau in the project folder.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the names this script needs before it has the names: the clients' shared folder (PlaceNames.Shared) and the build's
-- names module in it
local SHARED = "DalbitShared"
local BUILD_NAMES = "BuildNames"
type BuildNames = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))

if not RunService:IsClient() then
	return
end
local BuildNames = require(ReplicatedStorage:WaitForChild(SHARED):WaitForChild(BUILD_NAMES)) :: BuildNames
local MOTION = BuildNames.Motion
local TAGS = MOTION.Tags

local TURN = 2 * math.pi -- a full turn, in radians
local root = script.Parent :: Instance
-- the Kit.Motion values, read live from the script's attributes (so they can be tuned in Play); their types are
-- Kit.Motion's
type Values = { [string]: any }
local M = setmetatable({} :: Values, {
	__index = function(_, name: string): any
		return script:GetAttribute(name)
	end,
})

-- a piece's rest state: what an effect keeps of a piece at rest, and the effect's running state
type Rest = {
	brightness: number?,
	color: Color3?,
	pivot: CFrame?,
	cframe: CFrame?,
	phase: number?,
	level: number?,
	-- the Ember's table model (none for the communal trench's)
	model: Instance?,
	last: number?,
	settled: boolean?,
	light: Light?,
	lightRest: number?,
	sparks: ParticleEmitter?,
	near: boolean?,
}

-- one effect: the tag of its pieces; accepts(piece), whether a tagged piece is its (every one when nil); rest(piece),
-- what to keep of a piece at rest; step(piece, rest, t, at), how to move it at time t (seconds) when it is at `at`
-- within range; stop(piece, rest), back to rest
type Effect = {
	tag: string,
	accepts: ((Instance) -> boolean)?,
	rest: (Instance) -> Rest,
	step: (Instance, Rest, number, Vector3) -> (),
	stop: (Instance, Rest) -> (),
}

-- each moving part's CFrame in its piece's Pivot frame, taken the first time it is seen: only this script moves it
-- and only on this client, so a part first seen (built, or streamed in) is at rest
local offsetOf: { [BasePart]: CFrame } = {}
setmetatable(offsetOf, { __mode = "k" })

-- put piece's parts (the piece itself when it is a part, else the parts under it, which may stream in one by one) at
-- `turn`, a rotation about the CFrame `pivot`; CFrame.identity puts them back at rest
local function turnAbout(piece: Instance, pivot: CFrame, turn: CFrame)
	local function place(part: BasePart)
		local known: CFrame? = offsetOf[part]
		local offset = if known ~= nil then known else pivot:ToObjectSpace(part.CFrame)
		offsetOf[part] = offset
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
local function flicker(at: Vector3, t: number): number
	local n = math.clamp(math.noise(t * M.FlickerRate, at.X, at.Z) + 1 / 2, 0, 1)
	return M.FlickerMin + (1 - M.FlickerMin) * n
end

-- a grill's ember bed: a part named BuildNames.Motion.Ember (the tag is the Flicker effect's)
local function isEmber(piece: Instance): boolean
	return piece:IsA("BasePart") and piece.Name == MOTION.Ember
end

-- whether the local player has reduce motion on (the player attribute ReduceMotion names, set from Kit.Settings)
local function reduced(): boolean
	local name = M.ReduceMotion
	return name ~= nil and Players.LocalPlayer:GetAttribute(name) == true
end

-- the grill table's model above an ember: the one carrying the SizzleAt attribute, else nil (the trench's)
local function tableOf(piece: Instance): Instance?
	local m = piece.Parent
	while m ~= nil and m ~= root and m ~= workspace do
		if m:GetAttribute(BuildNames.GrillTables.SizzleAt) ~= nil then
			return m
		end
		m = m.Parent
	end
	return nil
end

-- a table model's Seats, kept as parts of it stream in and out
local seatsOf: { [Instance]: { Seat } } = {}
setmetatable(seatsOf, { __mode = "k" })
local function seatsIn(model: Instance): { Seat }
	local seats = seatsOf[model]
	if seats == nil then
		local list: { Seat } = {}
		for _, d in model:GetDescendants() do
			if d:IsA("Seat") then
				table.insert(list, d)
			end
		end
		model.DescendantAdded:Connect(function(d)
			if d:IsA("Seat") then
				table.insert(list, d)
			end
		end)
		seatsOf[model] = list
		seats = list
	end
	return seats
end

-- whether anyone sits at a table model (a Seat streamed out is dropped)
local function occupied(model: Instance): boolean
	local seats = seatsIn(model)
	for i = #seats, 1, -1 do
		local s = seats[i]
		if s.Parent == nil then
			table.remove(seats, i)
		elseif s.Occupant ~= nil then
			return true
		end
	end
	return false
end

local function approach(value: number, target: number, step: number): number
	if value < target then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

-- the face of a part that points most nearly up (a Kit.cylinder's runs along its local X, a Kit.box's is Top)
local function upFace(part: BasePart): Enum.NormalId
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
local function sparksOf(piece: BasePart, rest: Rest): ParticleEmitter
	local made = rest.sparks
	if made ~= nil and made.Parent == piece then
		return made
	end
	local e = Instance.new("ParticleEmitter")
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
local function puffLook(e: ParticleEmitter, prefix: string)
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

-- a puff emitter's effect (Steam, Smoke): an emitter that is off (as built, or streamed back in) takes the look
-- named prefix and starts
local function puffEffect(tag: string, prefix: string): Effect
	return {
		tag = tag,
		rest = function(_piece: Instance): Rest
			return {}
		end,
		step = function(piece: Instance)
			if piece:IsA("ParticleEmitter") and not piece.Enabled then
				puffLook(piece, prefix)
				piece.Enabled = true
			end
		end,
		stop = function(piece: Instance)
			if piece:IsA("ParticleEmitter") then
				piece.Enabled = false
			end
		end,
	}
end

-- a Fan's or Sway's pivot, which rest takes from the piece's Pivot attribute
local function pivotOf(rest: Rest): CFrame
	return rest.pivot :: CFrame
end

local effects: { [string]: Effect } = {
	Flicker = {
		tag = TAGS.Flicker,
		-- not a grill's ember bed or the light on it (the Ember effect's)
		accepts = function(piece: Instance): boolean
			local parent = piece.Parent
			return not isEmber(piece) and not (piece:IsA("Light") and parent ~= nil and isEmber(parent))
		end,
		rest = function(piece: Instance): Rest
			return {
				brightness = if piece:IsA("Light") then piece.Brightness else nil,
				color = if piece:IsA("BasePart") then piece.Color else nil,
			}
		end,
		step = function(piece: Instance, rest: Rest, t: number, at: Vector3)
			local k = flicker(at, t)
			local brightness, color = rest.brightness, rest.color
			if brightness ~= nil and piece:IsA("Light") then
				piece.Brightness = brightness * k
			elseif color ~= nil and piece:IsA("BasePart") then
				piece.Color = color:Lerp(Color3.new(), 1 - k)
			end
		end,
		stop = function(piece: Instance, rest: Rest)
			local brightness, color = rest.brightness, rest.color
			if brightness ~= nil and piece:IsA("Light") then
				piece.Brightness = brightness
			elseif color ~= nil and piece:IsA("BasePart") then
				piece.Color = color
			end
		end,
	},
	-- a grill's ember bed (brief 22 item 20): its light is found on it, a child Light; it is set to EmberColor when
	-- first seen, so a bed built with an older Palette glows the same
	Ember = {
		tag = TAGS.Flicker,
		accepts = isEmber,
		rest = function(piece: Instance): Rest
			if typeof(M.EmberColor) == "Color3" and piece:IsA("BasePart") then
				piece.Color = M.EmberColor
			end
			local model = tableOf(piece)
			return { phase = math.random() * 1000, level = 0, model = model }
		end,
		step = function(piece: Instance, rest: Rest, t: number)
			if not piece:IsA("BasePart") then
				return
			end
			local dt = math.min(t - (rest.last or t), 0.1)
			rest.last = t
			local model = rest.model
			local lit = not reduced() and (model == nil or occupied(model))
			local sparks = rest.sparks
			if lit then
				sparksOf(piece, rest).Enabled = true
			elseif sparks ~= nil and sparks.Parent == piece then
				sparks.Enabled = false
			end
			local level = approach(rest.level or 0, if lit then 1 else 0, dt / M.EmberEase)
			rest.level = level
			if level == 0 and rest.settled then
				return
			end
			rest.settled = level == 0
			local light = rest.light
			if light == nil or light.Parent ~= piece then
				light = piece:FindFirstChildWhichIsA("Light")
				rest.light = light
				rest.lightRest = if light ~= nil then light.Brightness else nil
			end
			local phase = rest.phase or 0
			local drift = math.clamp(math.noise(t * M.EmberDriftRate, phase, 0) + 1 / 2, 0, 1)
			piece.Color = M.EmberColor:Lerp(M.EmberDriftColor, drift * level)
			local lightRest = rest.lightRest
			if light ~= nil and lightRest ~= nil then
				local dip = math.clamp(math.noise(t * M.EmberLightRate, phase + 1 / 3, 1 / 2) + 1 / 2, 0, 1)
				light.Brightness = lightRest * (1 - M.EmberLightDip * dip * level)
			end
		end,
		stop = function(piece: Instance, rest: Rest)
			rest.last, rest.level, rest.settled = nil, 0, false
			if piece:IsA("BasePart") then
				piece.Color = M.EmberColor
			end
			local light, lightRest, sparks = rest.light, rest.lightRest, rest.sparks
			if light ~= nil and lightRest ~= nil and light.Parent == piece then
				light.Brightness = lightRest
			end
			if sparks ~= nil and sparks.Parent == piece then
				sparks.Enabled = false
			end
		end,
	},
	Fan = {
		tag = TAGS.Fan,
		rest = function(piece: Instance): Rest
			return { pivot = piece:GetAttribute(MOTION.Pivot) :: CFrame }
		end,
		step = function(piece: Instance, rest: Rest, t: number)
			turnAbout(piece, pivotOf(rest), CFrame.Angles(0, math.rad(M.FanSpeed) * t, 0))
		end,
		stop = function(piece: Instance, rest: Rest)
			turnAbout(piece, pivotOf(rest), CFrame.identity)
		end,
	},
	Sway = {
		tag = TAGS.Sway,
		rest = function(piece: Instance): Rest
			local pivot = piece:GetAttribute(MOTION.Pivot) :: CFrame
			return { pivot = pivot, phase = pivot.X + pivot.Z }
		end,
		step = function(piece: Instance, rest: Rest, t: number)
			local lean = math.rad(M.SwayAngle) * math.sin(TURN * t / M.SwayPeriod + (rest.phase or 0))
			turnAbout(piece, pivotOf(rest), CFrame.Angles(lean, 0, 0))
		end,
		stop = function(piece: Instance, rest: Rest)
			turnAbout(piece, pivotOf(rest), CFrame.identity)
		end,
	},
	Steam = puffEffect(TAGS.Steam, "Steam"),
	-- phase 5c3: a grill's smoke emitter (Furniture.grill with opts.motion), as the steam with the Smoke values
	Smoke = puffEffect(TAGS.Smoke, "Smoke"),
	-- phase 5c3: a ripple sheet over a channel's water bobs and tilts about its rest CFrame (Kit.box parts: their
	-- local Z runs along plan y, the channel's length)
	Ripple = {
		tag = TAGS.Ripple,
		rest = function(piece: Instance): Rest
			local part = piece :: BasePart
			return { cframe = part.CFrame, phase = part.Position.X + part.Position.Z }
		end,
		step = function(piece: Instance, rest: Rest, t: number)
			local a = TURN * t / M.RipplePeriod + (rest.phase or 0)
			local bob = M.RippleAmplitude * math.sin(a)
			local tilt = math.rad(M.RippleTilt) * math.cos(a)
			local part = piece :: BasePart
			part.CFrame = (rest.cframe :: CFrame) * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, tilt)
		end,
		stop = function(piece: Instance, rest: Rest)
			local part = piece :: BasePart
			part.CFrame = rest.cframe :: CFrame
		end,
	},
}

-- a piece's place: its Pivot attribute's, a part's, else its parent part's (a light's, an emitter's)
local function where(piece: Instance): Vector3?
	local pivot = piece:GetAttribute(MOTION.Pivot)
	if typeof(pivot) == "CFrame" then
		return pivot.Position
	elseif piece:IsA("BasePart") then
		return piece.Position
	end
	local p = piece:FindFirstAncestorWhichIsA("BasePart")
	return if p ~= nil then p.Position else nil
end

-- tracked pieces per effect (piece -> its rest state) while they are in this client's DataModel; a piece's rest
-- state outlives a stream-out, so it is taken only once
local tracked: { [string]: { [Instance]: Rest } } = {}
local restOf: { [Instance]: Rest } = {}
setmetatable(restOf, { __mode = "k" })
local connections: { RBXScriptConnection } = {}
local function watch(name: string, effect: Effect)
	local tag = effect.tag
	local pieces: { [Instance]: Rest } = {}
	tracked[name] = pieces
	local accepts = effect.accepts
	local function add(piece: Instance)
		if piece:IsDescendantOf(root) and (accepts == nil or accepts(piece)) then
			local rest = restOf[piece]
			if rest == nil then
				rest = effect.rest(piece)
				restOf[piece] = rest
			end
			pieces[piece] = rest
		end
	end
	for _, piece in CollectionService:GetTagged(tag) do
		add(piece)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(piece: Instance)
			pieces[piece] = nil
		end)
	)
end

for name, effect in effects do
	watch(name, effect)
end

local start = os.clock()
table.insert(
	connections,
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		local eye = camera.CFrame.Position
		local t = os.clock() - start
		for name, pieces in tracked do
			local effect = effects[name]
			for piece, rest in pieces do
				local at = where(piece)
				local near = at ~= nil and (at - eye).Magnitude <= M.Range
				if at ~= nil and near then
					effect.step(piece, rest, t, at)
				elseif rest.near then
					effect.stop(piece, rest)
				end
				rest.near = near
			end
		end
	end)
)

script.Destroying:Connect(function()
	for _, c in connections do
		c:Disconnect()
	end
end)
