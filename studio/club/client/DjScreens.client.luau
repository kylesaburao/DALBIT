--!strict
-- The DJ screens (brief 46 item 55), on each client: the existing screen parts at ECLIPSE's booth and the stadium's
-- counters show a beat-driven level meter or a scrolling waveform, on a SurfaceGui this script adds and removes;
-- nothing is added to the Building or the plan. Thin glue over the pure DjScreenLevels, whose header holds the rules,
-- the screens' names and how the flash limit (Kit.Detail.FLASH_CALM_RATE, the screens' meter stays on the floor) holds.
-- Screens: found as they stream in, under Workspace's Building (ECLIPSE) and the Seoul root's stadium section, by
-- CityRoots and DescendantAdded. Every Kit.DjScreens.Scan seconds each one within Kit.DjScreens.Near studs of the
-- camera gets its SurfaceGui and each further one, or streamed out, loses it, so only a screen near the player costs
-- anything. Players' screens show the waveform, the mixers' and ECLIPSE's laptop the meter.
-- The look: a backing of Kit.Display.Glass, one row of Kit.Display.Led bars inside its margin and padding
-- (Kit.DjScreens), unlit meter bars at Kit.Display.LedDim.
-- The signal: each venue's own set, built on first use in a spawned setup (VenueSets): its source
-- (ClubBeatPlace.source) and song (VenueMusic.song: the house AudioPlayer's key and song seconds, DanceTempo.track's,
-- or while a player DJ holds the venue's music the deck on air's key and TimePosition), the beats ClubBeat.beats' and
-- the energy ClubBeat.state's; the flash limit's pulse is DjScreenLevels.pulseBeats at the track's bpm times the song's
-- PlaybackSpeed (the deck's; 1 for the house), so it holds in wall time. With reduce motion on (the player attribute
-- ClubLife's ReduceMotion names, as ClubShake reads it) the meter holds steady and the waveform stands still. Paused
-- music (the house's PausedAt, a deck not playing) rests the screens. No AudioPlayer, no song position or no ClubBeat
-- Track rests them too, warned once each; so does a set that fails to build, for good.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.DjScreens. Mirror of
-- studio/club/client/DjScreens.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./ClubClientNames")
local ClubBeat = require("./ClubBeat")
local ClubBeatPlace = require("./ClubBeatPlace")
local ClubMusic = require("./ClubMusic")
local ClubWarn = require("./ClubWarn")
local DjScreenLevels = require("./DjScreenLevels")
local StadiumRigNames = require("./StadiumRigNames")
local VenueMusic = require("./VenueMusic")
local VenueNames = require("./VenueNames")
local VenueSets = require("./VenueSets")
local RoomTypes = require("./Show/RoomTypes")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

-- the sky client's folder and its root finder, found before their string require (it doesn't wait for replication)
local PLACE = table.freeze({ Sky = "DalbitSky", CityRoots = "CityRoots", Gui = "DjScreen" })
ReplicatedStorage:WaitForChild(PLACE.Sky):WaitForChild(PLACE.CityRoots)
local CityRoots = require("../DalbitSky/CityRoots")

local CFG: DjScreenLevels.Cfg & { Near: number, Scan: number, Stadium: string } = Kit.DjScreens
local LOOK = Kit.Display
local NAMES, KIND = DjScreenLevels.Names, DjScreenLevels.Kind
local MAX_RATE: number = Kit.Detail.FLASH_CALM_RATE
local ECLIPSE_PATH: CityRoots.Path = { N.Inst.Dalbit, N.Inst.Building }
local STADIUM_PATH: CityRoots.Path = { Kit.Atmosphere.Client.SeoulRoot, StadiumRigNames.StadiumSection }

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
local warnOnce = ClubWarn.new(script.Name, warn)
-- everything this script connects, and each venue's music watch, cleaned when it goes
local scope = Scope.new()

-- one venue's signal pieces (the header's set)
type Venue = {
	id: string,
	source: ClubBeat.Source,
	song: ClubMusic.Song,
	state: RoomTypes.SemanticState,
	signal: DjScreenLevels.Signal,
}

-- builds a venue's set once its folders have arrived (a string require does not wait for replication)
local function buildVenue(id: string): Venue
	ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer)
	return {
		id = id,
		source = ClubBeatPlace.source(id),
		song = VenueMusic.song(id, scope, warnOnce),
		state = ClubBeat.newState(),
		signal = DjScreenLevels.newSignal(),
	}
end
local venues = VenueSets.new(buildVenue, function(fn: () -> ())
	task.spawn(fn)
end, warnOnce, "a venue's beat pieces failed to build: its DJ screens rest")

-- a screen part known to this client, and while near what shows on it
type Known = { part: BasePart, spec: DjScreenLevels.Screen, venue: string, shown: Shown? }
type Shown = {
	gui: SurfaceGui,
	bars: { Frame },
	-- each bar's drawn state: a meter bar's lit, a waveform bar's height step
	drawn: { boolean | number },
	-- a waveform bar's Size for each height step, made once
	sizes: { UDim2 },
	stamp: number?,
}
local known: { [BasePart]: Known } = {}

-- a plain borderless Frame of colour
local function newFrame(colour: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = colour
	frame.BackgroundTransparency = transparency
	return frame
end

local function makeBar(layout: DjScreenLevels.Layout, i: number, field: Frame): Frame
	local x = layout.x0 + (i - 1) * layout.stride
	local bar = newFrame(LOOK.Led, 0)
	bar.AnchorPoint = Vector2.new(0, 0.5)
	bar.Position = UDim2.fromOffset(x, layout.y0 + layout.rowH / 2)
	bar.Size = UDim2.fromOffset(layout.barW, layout.rowH)
	bar.Parent = field
	return bar
end

-- the screen's SurfaceGui: the backing and its row of bars; nil when the row can't fit, warned
local function show(k: Known): Shown?
	local size = k.part.Size
	local count = if k.spec.kind == KIND.Meter then CFG.MeterBars else CFG.WaveBars
	local layout = DjScreenLevels.layout(size.X, size.Z, count, CFG)
	if layout == nil then
		warnOnce("a screen is too small for its row of bars: it stays as it is", k.part:GetFullName())
		return nil
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = PLACE.Gui
	gui.Face = if k.spec.under then Enum.NormalId.Bottom else Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(layout.canvasW, layout.canvasH)
	gui.LightInfluence = 0
	gui.Active = false
	local field = newFrame(LOOK.Glass, LOOK.GlassTransparency)
	field.Size = UDim2.fromScale(1, 1)
	field.Parent = gui
	local bars: { Frame } = table.create(count)
	for i = 1, count do
		bars[i] = makeBar(layout, i, field)
	end
	local sizes: { UDim2 } = table.create(CFG.WaveSteps)
	for step = 1, CFG.WaveSteps do
		sizes[step] = UDim2.fromOffset(layout.barW, math.max(1, math.round(step / CFG.WaveSteps * layout.rowH)))
	end
	gui.Parent = k.part
	-- nothing drawn yet: the first draw writes every bar
	return { gui = gui, bars = bars, drawn = {}, sizes = sizes, stamp = nil }
end

local function hide(k: Known)
	local shown = k.shown
	if shown ~= nil then
		shown.gui:Destroy()
		k.shown = nil
	end
end

local function drawMeter(s: Shown, sig: DjScreenLevels.Signal)
	if s.stamp == sig.meterStamp then
		return
	end
	s.stamp = sig.meterStamp
	for i, bar in s.bars do
		local lit = DjScreenLevels.barLit(i, CFG.MeterBars, sig.litHalf)
		if lit ~= s.drawn[i] then
			s.drawn[i] = lit
			bar.BackgroundTransparency = if lit then 0 else LOOK.LedDim
		end
	end
end

local function drawWave(s: Shown, sig: DjScreenLevels.Signal)
	if s.stamp == sig.waveStamp then
		return
	end
	s.stamp = sig.waveStamp
	for i, bar in s.bars do
		local step = DjScreenLevels.waveStep(sig, CFG, i)
		if step ~= s.drawn[i] then
			s.drawn[i] = step
			bar.Size = s.sizes[step]
		end
	end
end

-- rests the venue's signal, saying why once when there's a reason to
local function rest(sig: DjScreenLevels.Signal, reason: string?, detail: string?)
	if reason ~= nil then
		warnOnce(reason, detail)
	end
	DjScreenLevels.idle(sig)
end

-- the venue's signal this frame
local function readVenue(v: Venue, calm: boolean)
	local sig = v.signal
	local audio, key, seconds, speed, paused = v.song()
	if audio == nil then
		return rest(sig, "no AudioPlayer streamed in: its DJ screens rest", v.id)
	end
	if key == nil or seconds == nil then
		return rest(sig, "no song position: its DJ screens rest", v.id)
	end
	if paused then
		return rest(sig)
	end
	local track = v.source:track(key)
	local beats = if track ~= nil then ClubBeat.beats(track, seconds) else nil
	if track == nil or beats == nil then
		return rest(sig, "no ClubBeat track or beat: its DJ screens rest", key)
	end
	local pulse = DjScreenLevels.pulseBeats(track.bpm * speed, MAX_RATE)
	if DjScreenLevels.newPulse(sig, key, beats, pulse) then
		if ClubBeat.state(track, seconds, v.state) then
			sig.energy = v.state.energy
		else
			warnOnce("no energy at the song's position: the DJ screens draw none", key)
			sig.energy = 0
		end
	end
	DjScreenLevels.step(sig, CFG, beats, pulse, calm)
end

-- whether the local player has reduce motion on
local function calmNow(): boolean
	local name = life:GetAttribute(N.Config.ReduceMotion)
	return type(name) == "string" and player:GetAttribute(name) == true
end

-- the venues with a screen showing, set by the scan
local near: { [string]: boolean } = {}
local function onHeartbeat()
	local calm = calmNow()
	for id in near do
		local v = venues.get(id)
		if v ~= nil then
			readVenue(v, calm)
		end
	end
	for _, k in known do
		local s = k.shown
		local v = if s ~= nil then venues.get(k.venue) else nil
		if s ~= nil and v ~= nil then
			if k.spec.kind == KIND.Meter then
				drawMeter(s, v.signal)
			else
				drawWave(s, v.signal)
			end
		end
	end
end

-- each known screen near the camera shown, each other one hidden, each one streamed out forgotten
local function scan()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local from = camera.CFrame.Position
	table.clear(near)
	for part, k in known do
		if not part:IsDescendantOf(workspace) then
			hide(k)
			known[part] = nil
		elseif (part.Position - from).Magnitude > CFG.Near then
			hide(k)
		else
			if k.shown == nil then
				k.shown = show(k)
			end
			near[k.venue] = true
		end
	end
end

local function remember(part: BasePart, spec: DjScreenLevels.Screen?, venue: string)
	if spec ~= nil and known[part] == nil then
		known[part] = { part = part, spec = spec, venue = venue, shown = nil }
	end
end

-- a descendant of ECLIPSE's Building: a screen part in its gear's chunk
local function takeEclipse(inst: Instance)
	local parent = inst.Parent
	if parent ~= nil and inst:IsA(N.Class.BasePart) then
		remember(inst :: BasePart, DjScreenLevels.eclipseScreen(inst.Name, parent.Name), VenueNames.Default)
	end
end

-- a descendant of the stadium's section: a screen part by its ComponentType
local function takeStadium(inst: Instance)
	if inst:IsA(N.Class.BasePart) then
		remember(inst :: BasePart, DjScreenLevels.stadiumScreen(inst:GetAttribute(NAMES.ComponentType)), CFG.Stadium)
	end
end

CityRoots.watch(workspace :: Instance, { ECLIPSE_PATH, STADIUM_PATH }, {
	find = function(parent: Instance, name: string): Instance?
		return parent:FindFirstChild(name)
	end,
	onChild = function(parent: Instance, fn: (child: Instance) -> ()): () -> ()
		local c = parent.ChildAdded:Connect(fn)
		return function()
			c:Disconnect()
		end
	end,
	nameOf = function(node: Instance): string
		return node.Name
	end,
	found = function(root: Instance, path: CityRoots.Path)
		local take: (Instance) -> () = if path == ECLIPSE_PATH then takeEclipse else takeStadium
		for _, d in root:GetDescendants() do
			take(d)
		end
		scope:add(root.DescendantAdded:Connect(take))
	end,
	keep = function(disconnect: () -> ())
		scope:add(disconnect)
	end,
})

scope:add(RunService.Heartbeat:Connect(onHeartbeat))

local stopped = false
task.spawn(function()
	while not stopped do
		scan()
		task.wait(CFG.Scan)
	end
end)

-- destroyed (a script sync): the frame's work and the scan stop, and every SurfaceGui goes
local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	stopped = true
	scope:clean()
	for _, k in known do
		hide(k)
	end
end)
