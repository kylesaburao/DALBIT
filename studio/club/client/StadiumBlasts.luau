--!strict
-- The Seoul 2100 stadium's (한마당 CONVERGENCE) CO2 jets, fog and confetti on each client (brief 46 item 37): runtime glue
-- over StadiumBlastsPlan (where they stand), ClubBlasts (the parts and emitters), RoomBlasts and BlastsPeakStep (when they
-- fire). ECLIPSE's blasts, wire and LIGHTS script aren't touched by it; nothing it makes replicates.
--   StadiumBlasts.Names.ForceCo2At, ForcePuffAt: Play runs' test attributes on the venue's Config, a new server time
--     stamp firing one CO2 blast from every jet, or one puff from every fog point, on the handle's real calls. No player
--     or staff control writes them
--   StadiumBlasts.start(deps) -> Handle?
--     deps.venueId, deps.entry (the venue's Kit.ShowVenues entry: its Blasts, Haze, Show and Names.Config), deps.plan (the
--     venue's plan module, unknown until checked; deps.missing why there is none), deps.session (the venue's show
--     session, whose blastsSource RoomBlasts reads), deps.colours (the rig's VenueColours: the confetti's and the puffs'
--     accent is its wash, the club's violet (Kit.LightColorUv) while the wash is the rig's white, so the two colours stay
--     apart), deps.warn. An entry with no Blasts, no Haze or no plan warns once and returns nil: the stadium has no blasts.
--     It yields nothing: the venue's Config (ReplicatedStorage, deps.entry.Names.Config) and the stadium's own event
--     (Kit.ShowCrowd's Configuration, VenueCrowdRules.eventAttribute's Event_<id>) are taken as they arrive; a Config
--     not there on a frame warns once and the frame's blasts wait for it
--   StadiumBlasts.frame(h, music, track, calm, dt, puffs)
--     one frame with music (music its AudioPlayer, track its Track attribute's key, calm the player's reduce motion, puffs
--     the session frame's fired puffs): the show's events through RoomBlasts, today's peaks of the Config's CueMap_<key>
--     (BlastsPeakStep), and unless calm each puff blown by every fog point: the Rave.Haze Burst, PeakBurst times it at a
--     puff at least Kit.ClubLife.Show.Atmosphere.Puffs.PeakPuff intense, in white toned toward the accent by Rave.Haze.Tone
--   StadiumBlasts.idle(h): one frame with no music (BlastsPeakStep.idle)
--   StadiumBlasts.stop(h): its connections and thread off, every blast ended, its parts destroyed; later calls do nothing
-- Staff: the Config's ClubLightsNames.Attr ConfettiAt and FogAt (ClubLights, a STAFF press at the stadium) fire the fall
-- and the fog blast by ClubLightsRules' confetti and fog, read when the Config arrives too. Confetti's event night is
-- the stadium's own event. Reduce motion is ClubBlastsConfig.ReduceShare, as ECLIPSE's.
-- State: each handle's own; the module holds none. Test: the plan is StadiumBlastsPlan's
-- (studio/club/tests/show/stadium_blasts.luau) and the session's wiring studio/club/tests/stadium_render.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumBlasts. Mirror of studio/club/client/StadiumBlasts.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlastsPeakStep = require("./BlastsPeakStep")
local ClubBlasts = require("./ClubBlasts")
local ClubBlastsConfig = require("./ClubBlastsConfig")
local ClubBlastsNames = require("./ClubBlastsNames")
local ClubLightsConfig = require("./ClubLightsConfig")
local ClubLightsNames = require("./ClubLightsNames")
local ClubLightsRules = require("./ClubLightsRules")
local ClubWarn = require("./ClubWarn")
local RaveRigNames = require("./RaveRigNames")
local RoomBlasts = require("./RoomBlasts")
local RoomTypes = require("./Show/RoomTypes")
local StadiumBlastsPlan = require("./StadiumBlastsPlan")
local StadiumHaze = require("./StadiumHaze")
local VenueColours = require("./VenueColours")
local VenueShow = require("./VenueShow")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")

local MODULE = "StadiumBlasts"
local A = ClubLightsNames.Attr

-- the fields of a venue entry read here, the plan's cast once checked
export type Entry = {
	Show: unknown,
	Blasts: unknown?,
	Haze: unknown?,
	Names: { Config: string? },
}
export type Deps = {
	venueId: string,
	entry: Entry,
	plan: unknown?,
	missing: string?,
	session: VenueShow.Session,
	colours: VenueColours.Colours,
	warn: (message: string) -> (),
}
export type Handle = {
	blasts: ClubBlasts.Handle,
	events: RoomBlasts.RoomBlasts,
	peaks: BlastsPeakStep.Step,
	today: BlastsPeakStep.Today,
	scope: Scope.Scope,
	warnOnce: ClubWarn.Warner,
	config: Instance?,
	crowd: Instance?,
	eventAttribute: string,
	accent: () -> Color3,
	peakPuff: number,
	stopped: boolean,
}

local StadiumBlasts = {}

StadiumBlasts.Names = table.freeze({ ForceCo2At = "BlastsForceCo2At", ForcePuffAt = "BlastsForcePuffAt" })

local function world(p: StadiumBlastsPlan.Vec3): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function calmNow(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute(Kit.House.ReduceMotion) == true
end

-- the fog's values: where they stand, and the stadium haze's look at the venue's size
local function fogOf(nozzles: { StadiumBlastsPlan.Nozzle }, b: StadiumBlastsPlan.Values, haze: StadiumHaze.Values)
	local R = Kit.ClubLife.Rave.Haze
	local points: { Vector3 } = {}
	for _, n in nozzles do
		table.insert(points, world(n.at))
	end
	local fog: ClubBlasts.Fog = {
		points = points,
		rate = b.Fog.Rate,
		speed = ClubLightsConfig.FogSpeed,
		puffSpeed = R.PuffSpeed,
		puffDrag = R.PuffDrag,
		puffSpread = R.PuffSpread,
		size = b.Fog.Size,
		grow = R.PuffGrow,
		lifeMin = haze.LifeMin,
		lifeMax = haze.LifeMax,
		fade = haze.PuffFade,
		transparency = haze.ThickT,
		spin = haze.Spin,
		color = haze.Color,
		emission = haze.Emission,
		influence = haze.Influence,
		brightness = haze.Brightness,
		texture = haze.Texture,
	}
	return fog
end

local function specOf(
	plan: StadiumBlastsPlan.PlanInput,
	b: StadiumBlastsPlan.Values,
	haze: StadiumHaze.Values,
	accent: () -> Color3
): ClubBlasts.Spec
	local Cfg = ClubBlastsConfig
	local placed = StadiumBlastsPlan.jets(plan, b, Cfg.Co2.Height)
	local nozzles: { ClubBlasts.Nozzle } = {}
	for _, n in placed do
		table.insert(nozzles, { id = n.id, at = world(n.at) })
	end
	local confetti = StadiumBlastsPlan.confetti(plan, Cfg.Confetti, b)
	local falls: { ClubBlasts.Fall } = {}
	for _, f in StadiumBlastsPlan.falls(plan, Cfg.Confetti, b) do
		table.insert(falls, {
			cframe = CFrame.new(world(f.centre)) * CFrame.Angles(0, f.yaw, 0),
			size = world(f.size),
			rate = f.rate,
			life = f.life,
		})
	end
	return {
		folderName = StadiumBlastsPlan.Names.Folder,
		nozzles = nozzles,
		falls = falls,
		co2 = StadiumBlastsPlan.co2(Cfg.Co2, b),
		confetti = confetti,
		reduceShare = Cfg.ReduceShare,
		white = Kit.LightColorLed,
		jetTexture = Kit.Detail.HAZE_TEXTURE,
		calm = calmNow,
		startAccent = Kit.LightColorUv,
		accent = accent,
		fog = fogOf(placed, b, haze),
	}
end

-- the wash as the two colours' accent (the header's)
local function accentOf(colours: VenueColours.Colours): () -> Color3
	return function(): Color3
		local wash = colours.wash
		if wash == colours.palette.white then
			return Kit.LightColorUv
		end
		return Color3.new(wash.x, wash.y, wash.z)
	end
end

-- the puffs' colour: the white toned toward the accent
local function puffColor(h: Handle): Color3
	return Kit.LightColorLed:Lerp(h.accent(), Kit.ClubLife.Rave.Haze.Tone)
end

local function puffOne(h: Handle, peak: boolean)
	local R = Kit.ClubLife.Rave.Haze
	local share = if calmNow() then ClubBlastsConfig.ReduceShare else 1
	h.blasts.puff(StadiumBlastsPlan.puffCount(R.Burst, R.PeakBurst, peak, share), puffColor(h))
end

-- the Config's channels and Play's test stamps: readers of each attribute by name
local function hookConfig(h: Handle, config: Instance)
	h.config = config
	local seen: number? = nil
	local function serverNow(): number
		return workspace:GetServerTimeNow()
	end
	local function stamp(name: string): number?
		local at = config:GetAttribute(name)
		return if type(at) == "number" then at else nil
	end
	local function readConfetti()
		local at = stamp(A.ConfettiAt)
		if ClubLightsRules.confetti(seen, at, serverNow(), ClubLightsConfig) then
			seen = at
			h.blasts.confetti()
		end
	end
	local function readFog()
		local left = ClubLightsRules.fog(stamp(A.FogAt), serverNow(), ClubLightsConfig)
		if left ~= nil then
			h.blasts.fog(left)
		end
	end
	h.scope:add(config.AttributeChanged:Connect(function(name: string)
		if name == A.ConfettiAt then
			readConfetti()
		elseif name == A.FogAt then
			readFog()
		elseif name == StadiumBlasts.Names.ForceCo2At then
			h.blasts.co2()
		elseif name == StadiumBlasts.Names.ForcePuffAt then
			puffOne(h, false)
		end
	end))
	readConfetti()
	readFog()
end

-- the venue's Config and the crowd Configuration, each taken as it arrives, with no yield on start's thread
local function follow(h: Handle, configName: string)
	local function take(inst: Instance)
		if inst ~= h.config and inst.Name == configName then
			hookConfig(h, inst)
		end
	end
	h.scope:add(ReplicatedStorage.ChildAdded:Connect(take))
	local found = ReplicatedStorage:FindFirstChild(configName)
	if found ~= nil then
		take(found)
	end
	local waiting = task.spawn(function()
		local C = Kit.ShowCrowd
		h.crowd = ReplicatedStorage:WaitForChild(C.folder):WaitForChild(C.name)
	end)
	h.scope:add(function()
		task.cancel(waiting)
	end)
end

-- the venue's values, or nil and why
local function inputs(
	deps: Deps
): (StadiumBlastsPlan.Values?, StadiumHaze.Values?, StadiumBlastsPlan.PlanInput?, string?)
	local entry, plan = deps.entry, deps.plan
	if type(entry.Blasts) ~= "table" then
		return nil, nil, nil, "the venue has no Blasts table"
	end
	if type(entry.Haze) ~= "table" then
		return nil, nil, nil, "the venue has no Haze table"
	end
	if plan == nil then
		return nil, nil, nil, if deps.missing ~= nil then deps.missing else "the venue has no plan"
	end
	return entry.Blasts :: StadiumBlastsPlan.Values,
		entry.Haze :: StadiumHaze.Values,
		plan :: StadiumBlastsPlan.PlanInput,
		nil
end

function StadiumBlasts.start(deps: Deps): Handle?
	local entry = deps.entry
	local b, haze, plan, why = inputs(deps)
	local configName = entry.Names.Config
	if configName == nil then
		why = "the venue names no Config"
	end
	if b == nil or haze == nil or plan == nil or configName == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): " .. tostring(why) .. "; the venue has no blasts")
		return nil
	end
	local accent = accentOf(deps.colours)
	local blasts = ClubBlasts.new(specOf(plan, b, haze, accent))
	local handle: Handle = {
		blasts = blasts,
		events = RoomBlasts.new({
			show = entry.Show,
			source = deps.session.blastsSource(),
			fire = {
				co2Nozzles = blasts.co2Nozzles,
				confetti = function()
					task.defer(blasts.confetti)
				end,
			},
			warn = deps.warn,
		}),
		peaks = BlastsPeakStep.new(RaveRigNames.Life.CueMapPrefix, deps.warn),
		today = {
			co2 = blasts.co2,
			confetti = function()
				task.defer(blasts.confetti)
			end,
		},
		scope = Scope.new(),
		warnOnce = ClubWarn.new(MODULE, deps.warn),
		config = nil,
		crowd = nil,
		eventAttribute = VenueCrowdRules.eventAttribute(Kit.ShowCrowd, deps.venueId),
		accent = accent,
		peakPuff = Kit.ClubLife.Show.Atmosphere.Puffs.PeakPuff,
		stopped = false,
	}
	follow(handle, configName)
	return handle
end

function StadiumBlasts.frame(
	h: Handle,
	music: AudioPlayer,
	track: string?,
	calm: boolean,
	dt: number,
	puffs: { RoomTypes.RoomEvent }
)
	if h.stopped then
		return
	end
	local config = h.config
	if config == nil then
		h.warnOnce("the venue's Config isn't there yet", "its blasts wait for it")
		return
	end
	local seekJump = config:GetAttribute(ClubBlastsNames.Life.SeekJump)
	if type(seekJump) ~= "number" then
		h.warnOnce("the venue's Config has no SeekJump", "no blasts")
		return
	end
	local name = BlastsPeakStep.mapName(h.peaks, track)
	local map = if name ~= nil then config:GetAttribute(name) else nil
	local crowd = h.crowd
	BlastsPeakStep.step(h.peaks, h.events, h.today, {
		track = track,
		map = if type(map) == "string" then map else nil,
		pos = music.TimePosition,
		ran = if music.IsPlaying then dt * music.PlaybackSpeed else 0,
		seekJump = seekJump,
		reduceMotion = calm,
		eventNight = crowd ~= nil and crowd:GetAttribute(h.eventAttribute) == true,
	})
	if not calm then
		for _, puff in puffs do
			puffOne(h, puff.intensity >= h.peakPuff)
		end
	end
end

function StadiumBlasts.idle(h: Handle)
	if not h.stopped then
		BlastsPeakStep.idle(h.peaks, h.events)
	end
end

function StadiumBlasts.stop(h: Handle)
	if h.stopped then
		return
	end
	h.stopped = true
	h.scope:clean()
	h.blasts.stop()
end

return table.freeze(StadiumBlasts)
