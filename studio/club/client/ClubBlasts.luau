--!strict
-- A venue's blasts as particles on this client only (README "ECLIPSE blasts", b4 features item 2; brief 46 item 37): CO2
-- jets, confetti and, where a venue's spec gives fog points, fog. ClubBlasts.new makes one venue's emitters from a spec, so
-- each venue runs its own object (StadiumBlasts the stadium's). The module's own API is ECLIPSE's, over one default
-- handle: the jets shoot up from the DJ console's pit face and the confetti falls over the pit. ClubBlastsWire (a client
-- Script) fires the jets on every peak drop and the confetti on an event night's; the staff's CONFETTI cue (ClubLights)
-- calls confetti().
--   ClubBlasts.new(spec) -> Handle
--     makes the spec's nozzle parts and confetti boxes (invisible, anchored, non-colliding parts in a client folder in
--     Workspace named spec.folderName) and their emitters, spec.nozzles' order being the blaster's. A handle's co2(),
--     co2Nozzles(ids) and confetti() are as the module's below, at spec's values (each fall's rate its own). fog(seconds)
--     blows every fog point for seconds at spec.fog.rate and speed (a later call starts it again from there); puff(count,
--     color) has every fog point emit count puffs in color; both warn once and do nothing with no spec.fog. A blast's
--     stream takes spec.fog.emission as its LightEmission, the puffs spec.fog.puffEmission. stop() ends
--     any blast and destroys what new made; the confetti's accent is spec.startAccent, then spec.accent() at each fall and
--     at paintAccent(). While
--     spec.calm() is true every rate, the jets' speed and a fog blast's rate run at spec.reduceShare
--   ClubBlasts.start()    -- makes ECLIPSE's handle (placed from Plan by ClubBlastsLayout, through the building
--                         -- frame, BuildingFrame with Kit.Building: the nozzles' points, and the confetti box turned
--                         -- with it); waits for ReplicatedStorage.ClubLife; a second call does nothing
--   ClubBlasts.stop()     -- ends any blast, disconnects, destroys what start made
--   ClubBlasts.co2()      -- one blast from every nozzle, Co2.Seconds long (a blast still running starts again)
--   ClubBlasts.co2Nozzles(ids) -- one blast, Co2.Seconds long, from each named nozzle only (ids are
--                         -- ClubBlastsLayout.nozzleIds'): a named nozzle still blasting starts again, every other
--                         -- nozzle keeps its own blast, so a staggered sequence's later step never cuts off an earlier one.
--                         -- An id no nozzle has warns once and is skipped; before start() it warns and does nothing
--   ClubBlasts.confetti() -- one confetti fall over the pit, Confetti.Seconds long; before start() it warns and does
--                         -- nothing
-- ECLIPSE's confetti falls in two colours: the club's white (Kit.LightColorLed) and the wash colour ClubRig publishes on
-- ClubLife (the attribute ClubLife's StickWashAttribute names: violet, or red on a red peak), followed as it changes;
-- until ClubRig has published one, Kit.LightColorUv (the club's violet), with one warning. While the player's reduce
-- motion is on (the player attribute ClubLife's ReduceMotion names) every rate and the jets' speed run at ReduceShare;
-- nothing here flashes or emits light. Each nozzle's blast state is ClubBlastsJets' (one per nozzle; co2() blasts them
-- all), its part named by its id. ECLIPSE's values are ClubBlastsConfig's, names ClubBlastsNames' and ClubClientNames'.
-- State: this module owns its client's one default handle and its connections (below), start() making them and stop()
-- clearing them; every connection, delayed thread and part belongs to its handle. Nothing it makes replicates.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubBlasts. Mirror of studio/club/client/ClubBlasts.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require("./ClubBlastsConfig")
local Jets = require("./ClubBlastsJets")
local Layout = require("./ClubBlastsLayout")
local N = require("./ClubBlastsNames")
local CN = require("./ClubClientNames")
local ClubWarn = require("./ClubWarn")

local ClubBlasts = {}

local MODULE = "ClubBlasts"
local HALF_TURN = 180 -- degrees: a confetti piece starts at any angle
local PUFF_SLOW = 1 / 2 -- the slowest puff's share of the fastest's speed, as ECLIPSE's machines' puffs
local warnOnce = ClubWarn.new(MODULE, warn)

export type Nozzle = { id: string, at: Vector3 }
export type Fall = { cframe: CFrame, size: Vector3, rate: number, life: number }
export type Fog = {
	points: { Vector3 },
	rate: number,
	speed: number,
	puffSpeed: number,
	puffDrag: number,
	puffSpread: number,
	size: number,
	grow: number,
	lifeMin: number,
	lifeMax: number,
	fade: number,
	transparency: number,
	spin: number,
	color: Color3,
	emission: number,
	puffEmission: number,
	influence: number,
	brightness: number,
	texture: string,
}
export type Spec = {
	folderName: string,
	nozzles: { Nozzle },
	falls: { Fall },
	co2: Config.Co2,
	confetti: Config.Confetti,
	reduceShare: number,
	white: Color3,
	jetTexture: string,
	calm: () -> boolean,
	startAccent: Color3,
	accent: () -> Color3,
	fog: Fog?,
}
export type Handle = {
	co2: () -> (),
	co2Nozzles: (ids: { string }) -> (),
	confetti: () -> (),
	fog: (seconds: number) -> (),
	puff: (count: number, color: Color3) -> (),
	paintAccent: () -> (),
	stop: () -> (),
}

-- a confetti box's two emitters and its rate
type FallEmitters = { white: ParticleEmitter, accent: ParticleEmitter, rate: number }
-- a fog point's two emitters: the blast's stream and the puffs'
type FogEmitters = { blast: ParticleEmitter, puffs: ParticleEmitter }
type State = {
	spec: Spec,
	folder: Folder,
	jets: { ParticleEmitter }, -- in spec.nozzles' order
	blaster: Jets.Jets, -- each nozzle's blast state, over jets
	falls: { FallEmitters },
	fog: { FogEmitters },
	confettiOff: thread?,
	fogOff: thread?,
}
-- ECLIPSE's handle and what ties it to ClubLife
local default: Handle? = nil
local defaultConnections: { RBXScriptConnection } = {}

-- a part each emitter sits on: invisible, anchored, touching and blocking nothing
local function carrier(name: string, size: Vector3, at: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = parent
	return p
end

-- a jet's emitter (off until a blast)
local function jet(parent: Part, spec: Spec): ParticleEmitter
	local C = spec.co2
	local e = Instance.new("ParticleEmitter")
	e.Name = N.Made.Jet
	e.Enabled = false
	e.Texture = spec.jetTexture
	e.Color = ColorSequence.new(spec.white)
	e.EmissionDirection = Enum.NormalId.Top
	e.Speed = NumberRange.new(C.Speed[1], C.Speed[2])
	e.Drag = C.Drag
	e.SpreadAngle = Vector2.new(C.Spread, C.Spread)
	e.Lifetime = NumberRange.new(C.Life[1], C.Life[2])
	e.Size = NumberSequence.new(C.Size[1], C.Size[2])
	e.Transparency = NumberSequence.new(C.Transparency[1], C.Transparency[2])
	e.LightInfluence = C.LightInfluence
	e.LightEmission = 0
	e.Brightness = C.Brightness
	e.Rate = C.Rate
	e.Parent = parent
	return e
end

-- a confetti emitter in one colour (off until a fall), its pieces vanishing over the last Fade of their life
local function confettiEmitter(
	name: string,
	parent: Part,
	C: Config.Confetti,
	color: Color3,
	life: number
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Texture = C.Texture
	e.Color = ColorSequence.new(color)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Speed = NumberRange.new(C.Speed[1], C.Speed[2])
	e.SpreadAngle = Vector2.new(C.Spread, C.Spread)
	e.Lifetime = NumberRange.new(life)
	e.Size = NumberSequence.new(C.Size)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1 - C.Fade, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(-HALF_TURN, HALF_TURN)
	e.RotSpeed = NumberRange.new(-C.RotSpeed, C.RotSpeed)
	e.LightInfluence = C.LightInfluence
	e.LightEmission = 0
	e.Brightness = C.Brightness
	e.Rate = C.Rate
	e.Parent = parent
	return e
end

-- one fog emitter on a point (off: a blast enables it, a puff emits), fading in and out over fade of a puff's life
local function fogEmitter(name: string, parent: Part, F: Fog, emission: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Rate = F.rate
	e.Texture = F.texture
	e.Color = ColorSequence.new(F.color)
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime = NumberRange.new(F.lifeMin, F.lifeMax)
	e.Size = NumberSequence.new(F.size, F.size * F.grow)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(F.fade, F.transparency),
		NumberSequenceKeypoint.new(1 - F.fade, F.transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(-HALF_TURN, HALF_TURN)
	e.RotSpeed = NumberRange.new(-F.spin, F.spin)
	e.LightEmission = emission
	e.LightInfluence = F.influence
	e.Brightness = F.brightness
	e.Parent = parent
	return e
end

-- the share of every rate kept now: reduceShare under the player's reduce motion, else all
local function share(s: State): number
	return if s.spec.calm() then s.spec.reduceShare else 1
end

-- the confetti's accent from the spec
local function paintAccent(s: State)
	local color = ColorSequence.new(s.spec.accent())
	for _, f in s.falls do
		f.accent.Color = color
	end
end

-- the started jets on, at the share of their rate and speed kept now (ClubBlastsJets ends each one)
local function turnOn(s: State, started: Jets.Started)
	local C = s.spec.co2
	local k = share(s)
	local speed = NumberRange.new(C.Speed[1] * k, C.Speed[2] * k)
	for _, index in started.indices do
		local e = s.jets[index]
		e.Rate = C.Rate * k
		e.Speed = speed
		e.Enabled = true
	end
end

-- a pending burst's end, cancelled (each end clears its own field as it runs, so a field set is still pending)
local function cancel(t: thread?)
	if t ~= nil then
		task.cancel(t)
	end
end

-- the blaster over the jets
local function blasterOf(ids: { string }, jets: { ParticleEmitter }): Jets.Jets
	return Jets.new(ids, {
		off = function(index: number)
			jets[index].Enabled = false
		end,
		after = function(seconds: number, fn: () -> ()): thread
			return task.delay(seconds, fn)
		end,
		cancel = function(handle: thread)
			task.cancel(handle)
		end,
	})
end

-- the spec's parts and emitters
local function make(spec: Spec): State
	local folder = Instance.new("Folder")
	folder.Name = spec.folderName
	local part = Vector3.one * spec.co2.PartSize
	local ids: { string } = {}
	local jets: { ParticleEmitter } = {}
	for _, n in spec.nozzles do
		table.insert(ids, n.id)
		table.insert(jets, jet(carrier(n.id, part, CFrame.new(n.at), folder), spec))
	end
	local falls: { FallEmitters } = {}
	for _, f in spec.falls do
		local box = carrier(N.Made.Confetti, f.size, f.cframe, folder)
		table.insert(falls, {
			white = confettiEmitter(N.Made.ConfettiWhite, box, spec.confetti, spec.white, f.life),
			accent = confettiEmitter(N.Made.ConfettiAccent, box, spec.confetti, spec.startAccent, f.life),
			rate = f.rate,
		})
	end
	local fog: { FogEmitters } = {}
	local F = spec.fog
	if F ~= nil then
		for _, at in F.points do
			local point = carrier(N.Made.Fog, part, CFrame.new(at), folder)
			local blast = fogEmitter(N.Made.FogBlast, point, F, F.emission)
			blast.Speed = NumberRange.new(F.speed)
			blast.SpreadAngle = Vector2.new(F.puffSpread, F.puffSpread)
			local puffs = fogEmitter(N.Made.FogPuff, point, F, F.puffEmission)
			puffs.Speed = NumberRange.new(F.puffSpeed * PUFF_SLOW, F.puffSpeed)
			puffs.Drag = F.puffDrag
			puffs.SpreadAngle = Vector2.new(F.puffSpread, F.puffSpread)
			table.insert(fog, { blast = blast, puffs = puffs })
		end
	end
	folder.Parent = workspace
	return {
		spec = spec,
		folder = folder,
		jets = jets,
		blaster = blasterOf(ids, jets),
		falls = falls,
		fog = fog,
		confettiOff = nil,
		fogOff = nil,
	}
end

-- the confetti on for its Seconds, each box at its rate less the share
local function fall(s: State)
	local C = s.spec.confetti
	local k = share(s)
	paintAccent(s)
	cancel(s.confettiOff)
	for _, f in s.falls do
		f.white.Rate, f.accent.Rate = f.rate * k, f.rate * k
		f.white.Enabled, f.accent.Enabled = true, true
	end
	s.confettiOff = task.delay(C.Seconds, function()
		s.confettiOff = nil
		for _, f in s.falls do
			f.white.Enabled, f.accent.Enabled = false, false
		end
	end)
end

-- the fog points blowing for seconds
local function blowFog(s: State, seconds: number)
	local F = s.spec.fog
	if F == nil then
		warnOnce("a fog blast on a venue with no fog points", s.spec.folderName)
		return
	end
	cancel(s.fogOff)
	local rate = F.rate * share(s)
	for _, p in s.fog do
		p.blast.Rate = rate
		p.blast.Enabled = true
	end
	s.fogOff = task.delay(seconds, function()
		s.fogOff = nil
		for _, p in s.fog do
			p.blast.Enabled = false
		end
	end)
end

-- every fog point's puffs
local function puffFog(s: State, count: number, color: Color3)
	if s.spec.fog == nil then
		warnOnce("a puff on a venue with no fog points", s.spec.folderName)
		return
	end
	local sequence = ColorSequence.new(color)
	for _, p in s.fog do
		p.puffs.Color = sequence
		p.puffs:Emit(count)
	end
end

function ClubBlasts.new(spec: Spec): Handle
	local s = make(spec)
	return table.freeze({
		co2 = function()
			turnOn(s, s.blaster.all(spec.co2.Seconds))
		end,
		co2Nozzles = function(ids: { string })
			local started = s.blaster.blast(ids, spec.co2.Seconds)
			for _, id in started.unknown do
				warnOnce("no nozzle has this id, its blast skipped", tostring(id))
			end
			turnOn(s, started)
		end,
		confetti = function()
			fall(s)
		end,
		fog = function(seconds: number)
			blowFog(s, seconds)
		end,
		puff = function(count: number, color: Color3)
			puffFog(s, count, color)
		end,
		paintAccent = function()
			paintAccent(s)
		end,
		stop = function()
			s.blaster.stop()
			cancel(s.confettiOff)
			cancel(s.fogOff)
			s.folder:Destroy()
		end,
	})
end

-- ECLIPSE's spec, from Plan (ReplicatedStorage.DalbitShared) and ClubLife, placed on the building frame
local function eclipseSpec(life: Instance): Spec
	local Kit = require(ReplicatedStorage.DalbitShared.Kit)
	local Plan = require(ReplicatedStorage.DalbitShared.Plan)
	local BuildingFrame = require(ReplicatedStorage.DalbitShared.BuildingFrame)
	local frame = Kit.Building
	local atPoint: { [string]: Vector3 } = {}
	for i, p in Layout.nozzles(Plan.DJ_CLUB, Plan.Z_LOWER, Config.Co2) do
		atPoint[Layout.nozzleId(N.Made.NozzlePrefix, i)] = BuildingFrame.toWorld(frame, p.x, p.y, p.z)
	end
	local nozzles: { Nozzle } = {}
	for _, id in Layout.nozzleIds(N.Made.NozzlePrefix, Config.Co2) do
		table.insert(nozzles, { id = id, at = atPoint[id] })
	end
	local box = Layout.confetti(Plan.DANCE, Plan.CLUB_RIG_MIN_Z, Plan.Z_LOWER - Plan.PIT_DEPTH, Config.Confetti)
	return {
		folderName = N.Made.Folder,
		nozzles = nozzles,
		falls = {
			{
				cframe = CFrame.new(BuildingFrame.toWorld(frame, box.x, box.y, box.z))
					* CFrame.Angles(0, BuildingFrame.yawRadians(frame), 0),
				size = Vector3.new(box.sizeX, box.sizeZ, box.sizeY), -- plan x, z, y along the box's own X, Y, Z
				rate = Config.Confetti.Rate,
				life = box.life,
			},
		},
		co2 = Config.Co2,
		confetti = Config.Confetti,
		reduceShare = Config.ReduceShare,
		white = Kit.LightColorLed,
		jetTexture = Kit.Detail.HAZE_TEXTURE,
		calm = function(): boolean
			local name = life:GetAttribute(CN.Config.ReduceMotion)
			return type(name) == "string" and Players.LocalPlayer:GetAttribute(name) == true
		end,
		startAccent = Kit.LightColorUv,
		-- ClubRig's wash now, else the club's violet (with one warning)
		accent = function(): Color3
			local name = life:GetAttribute(CN.Config.StickWashAttribute)
			local wash = if type(name) == "string" then life:GetAttribute(name) else nil
			if typeof(wash) == "Color3" then
				return wash
			end
			warnOnce("no wash colour from ClubRig yet", "confetti accent in the club's violet")
			return Kit.LightColorUv
		end,
		fog = nil,
	}
end

function ClubBlasts.start()
	if default ~= nil then
		return
	end
	local life = ReplicatedStorage:WaitForChild(CN.Inst.ClubLife)
	if default ~= nil then -- started by another caller while this one waited
		return
	end
	local handle = ClubBlasts.new(eclipseSpec(life))
	default = handle
	-- the accent follows ClubRig's wash as it changes
	local name = life:GetAttribute(CN.Config.StickWashAttribute)
	if type(name) == "string" then
		table.insert(defaultConnections, life:GetAttributeChangedSignal(name):Connect(handle.paintAccent))
	else
		warnOnce("ClubLife has no StickWashAttribute", "confetti accent stays the club's violet")
	end
end

function ClubBlasts.stop()
	local handle = default
	if handle == nil then
		return
	end
	default = nil
	for _, c in defaultConnections do
		c:Disconnect()
	end
	table.clear(defaultConnections)
	handle.stop()
end

function ClubBlasts.co2()
	local handle = default
	if handle == nil then
		warnOnce("co2 before start", "blast skipped")
		return
	end
	handle.co2()
end

function ClubBlasts.co2Nozzles(ids: { string })
	local handle = default
	if handle == nil then
		warnOnce("co2Nozzles before start", "blast skipped")
		return
	end
	handle.co2Nozzles(ids)
end

function ClubBlasts.confetti()
	local handle = default
	if handle == nil then
		warnOnce("confetti before start", "fall skipped")
		return
	end
	handle.confetti()
end

return table.freeze(ClubBlasts)
