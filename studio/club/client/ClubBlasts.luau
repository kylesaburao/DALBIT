--!strict
-- ECLIPSE's blasts (README "ECLIPSE blasts", b4 features item 2): the CO2 jets that shoot up from the DJ console's pit
-- face and the confetti that falls over the pit, as particles on this client only. ClubBlastsWire (a client Script) fires the jets on
-- every peak drop and the confetti on an event night's; the staff's CONFETTI cue (ClubLights) calls confetti().
--   ClubBlasts.start()    -- makes the nozzles and the confetti box (invisible, anchored, non-colliding parts in a
--                         -- client folder in Workspace, placed from Plan by ClubBlastsLayout) and their emitters; waits
--                         -- for ReplicatedStorage.ClubLife; a second call does nothing
--   ClubBlasts.stop()     -- ends any blast, disconnects, destroys what start made
--   ClubBlasts.co2()      -- one blast from every nozzle, Co2.Seconds long (a blast still running starts again)
--   ClubBlasts.co2Nozzles(ids) -- one blast, Co2.Seconds long, from each named nozzle only (ids are
--                         -- ClubBlastsLayout.nozzleIds'): a named nozzle still blasting starts again, every other
--                         -- nozzle keeps its own blast, so a staggered sequence's later step never cuts off an earlier one.
--                         -- An id no nozzle has warns once and is skipped; before start() it warns and does nothing
--   ClubBlasts.confetti() -- one confetti fall over the pit, Confetti.Seconds long; before start() it warns and does
--                         -- nothing
-- The confetti falls in two colours: the club's white (Kit.LightColorLed) and the wash colour ClubRig publishes on
-- ClubLife (the attribute ClubLife's StickWashAttribute names: violet, or red on a red peak), followed as it changes;
-- until ClubRig has published one, Kit.LightColorUv (the club's violet), with one warning. While the player's reduce
-- motion is on (the player attribute ClubLife's ReduceMotion names) every rate and the jets' speed run at ReduceShare;
-- nothing here flashes or emits light. Each nozzle's blast state is ClubBlastsJets' (one per nozzle; co2() blasts them
-- all), its part named by ClubBlastsLayout.nozzleId. Values are ClubBlastsConfig's, names ClubBlastsNames' and
-- ClubClientNames'.
-- State: this module owns its client's one blasts record (state, below): start() makes it, stop() clears it, and every
-- connection, delayed thread and part it makes belongs to it. Nothing it makes replicates.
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
local warnOnce = ClubWarn.new(MODULE, warn)

type State = {
	life: Instance, -- ReplicatedStorage.ClubLife
	folder: Folder,
	jets: { ParticleEmitter }, -- in ClubBlastsLayout.nozzleIds' order (left to right as the pit sees them)
	blaster: Jets.Jets, -- each nozzle's blast state, over jets
	white: ParticleEmitter,
	accent: ParticleEmitter,
	violet: Color3, -- the accent until ClubRig publishes its wash
	connections: { RBXScriptConnection },
	confettiOff: thread?,
}
local state: State? = nil

-- a part each emitter sits on: invisible, anchored, touching and blocking nothing
local function carrier(name: string, size: Vector3, at: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(at)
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
local function jet(parent: Part, color: Color3, texture: string): ParticleEmitter
	local C = Config.Co2
	local e = Instance.new("ParticleEmitter")
	e.Name = N.Made.Jet
	e.Enabled = false
	e.Texture = texture
	e.Color = ColorSequence.new(color)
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
local function confettiEmitter(name: string, parent: Part, color: Color3, life: number): ParticleEmitter
	local C = Config.Confetti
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

-- the share of every rate kept now: ReduceShare under the player's reduce motion, else all
local function share(s: State): number
	local name = s.life:GetAttribute(CN.Config.ReduceMotion)
	local calm = type(name) == "string" and Players.LocalPlayer:GetAttribute(name) == true
	return if calm then Config.ReduceShare else 1
end

-- the confetti's accent: ClubRig's wash now, else the club's violet (with one warning)
local function paintAccent(s: State)
	local name = s.life:GetAttribute(CN.Config.StickWashAttribute)
	local wash = if type(name) == "string" then s.life:GetAttribute(name) else nil
	if typeof(wash) == "Color3" then
		s.accent.Color = ColorSequence.new(wash)
	else
		warnOnce("no wash colour from ClubRig yet", "confetti accent in the club's violet")
		s.accent.Color = ColorSequence.new(s.violet)
	end
end

-- emitters on for seconds, then off; after: called as they go off. Returns the thread that turns them off
local function burst(emitters: { ParticleEmitter }, rate: number, seconds: number, after: () -> ()): thread
	for _, e in emitters do
		e.Rate = rate
		e.Enabled = true
	end
	return task.delay(seconds, function()
		for _, e in emitters do
			e.Enabled = false
		end
		after()
	end)
end

-- the started jets on, at the share of their rate and speed kept now (ClubBlastsJets ends each one)
local function turnOn(s: State, started: Jets.Started)
	local C = Config.Co2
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

-- the parts and emitters, from Plan (ReplicatedStorage.DalbitShared)
local function make(life: Instance): State
	local Kit = require(ReplicatedStorage.DalbitShared.Kit)
	local Plan = require(ReplicatedStorage.DalbitShared.Plan)
	local folder = Instance.new("Folder")
	folder.Name = N.Made.Folder
	local white = Kit.LightColorLed
	local byId: { [string]: ParticleEmitter } = {}
	local part = Vector3.one * Config.Co2.PartSize
	for i, p in Layout.nozzles(Plan.DJ_CLUB, Plan.Z_LOWER, Config.Co2) do
		local id = Layout.nozzleId(N.Made.NozzlePrefix, i)
		local nozzle = carrier(id, part, Kit.world(p.x, p.y, p.z), folder)
		byId[id] = jet(nozzle, white, Kit.Detail.HAZE_TEXTURE)
	end
	local ids = Layout.nozzleIds(N.Made.NozzlePrefix, Config.Co2)
	local jets: { ParticleEmitter } = {}
	for _, id in ids do
		table.insert(jets, byId[id])
	end
	local blaster = Jets.new(ids, {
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
	local box = Layout.confetti(Plan.DANCE, Plan.CLUB_RIG_MIN_Z, Plan.Z_LOWER - Plan.PIT_DEPTH, Config.Confetti)
	local size = Vector3.new(box.sizeX, box.sizeZ, box.sizeY) -- plan x, z, y in the world's X, Y, Z
	local fall = carrier(N.Made.Confetti, size, Kit.world(box.x, box.y, box.z), folder)
	local s: State = {
		life = life,
		folder = folder,
		jets = jets,
		blaster = blaster,
		white = confettiEmitter(N.Made.ConfettiWhite, fall, white, box.life),
		accent = confettiEmitter(N.Made.ConfettiAccent, fall, Kit.LightColorUv, box.life),
		violet = Kit.LightColorUv,
		connections = {},
		confettiOff = nil,
	}
	folder.Parent = workspace
	return s
end

function ClubBlasts.start()
	if state ~= nil then
		return
	end
	local life = ReplicatedStorage:WaitForChild(CN.Inst.ClubLife)
	if state ~= nil then -- started by another caller while this one waited
		return
	end
	local s = make(life)
	state = s
	-- the accent follows ClubRig's wash as it changes
	local name = life:GetAttribute(CN.Config.StickWashAttribute)
	if type(name) == "string" then
		table.insert(
			s.connections,
			life:GetAttributeChangedSignal(name):Connect(function()
				paintAccent(s)
			end)
		)
	else
		warnOnce("ClubLife has no StickWashAttribute", "confetti accent stays the club's violet")
	end
end

function ClubBlasts.stop()
	local s = state
	if s == nil then
		return
	end
	state = nil
	for _, c in s.connections do
		c:Disconnect()
	end
	s.blaster.stop()
	cancel(s.confettiOff)
	s.folder:Destroy()
end

function ClubBlasts.co2()
	local s = state
	if s == nil then
		warnOnce("co2 before start", "blast skipped")
		return
	end
	turnOn(s, s.blaster.all(Config.Co2.Seconds))
end

function ClubBlasts.co2Nozzles(ids: { string })
	local s = state
	if s == nil then
		warnOnce("co2Nozzles before start", "blast skipped")
		return
	end
	local started = s.blaster.blast(ids, Config.Co2.Seconds)
	for _, id in started.unknown do
		warnOnce("no nozzle has this id, its blast skipped", tostring(id))
	end
	turnOn(s, started)
end

function ClubBlasts.confetti()
	local s = state
	if s == nil then
		warnOnce("confetti before start", "fall skipped")
		return
	end
	local C = Config.Confetti
	paintAccent(s)
	cancel(s.confettiOff)
	s.confettiOff = burst({ s.white, s.accent }, C.Rate * share(s), C.Seconds, function()
		s.confettiOff = nil
	end)
end

return table.freeze(ClubBlasts)
