--!strict
-- Thunder after each lightning flash, on a client (brief 34 item 4; b5 note item 9, "Club stays sealed"). b5's storm
-- writes SkySync's FlashAt (the flash's server time) and FlashStrength (0..1) per flash (SkyNames.Attr); on each new
-- FlashAt this plays the thunder WeatherSoundRules.thunderDelay after the flash (a stronger flash is closer: sooner),
-- unless its time passed more than Config.Thunder.late ago (a late join hears no old thunder). It plays where the
-- listener is then (the character, else the camera): full in the portal, the Sky Garden, the street and the open air;
-- muffled through a low-pass inside the main floor and under cover (the stadium's roof, the sky mask's); faint on the lower floor and in UMBRA;
-- nothing in ECLIPSE (WeatherSoundRules.thunder, Config.Thunder's places and roofed). Two takes, the close roll and the far one, each a local
-- AudioPlayer in `folder` wired through one AudioFilter to the device output, not placed in the world. An asset not
-- loaded after Config.Thunder.loadTimeout gives way to the fallback, warned. A FlashAt or FlashStrength that isn't a
-- number warns (once per kind) and plays nothing; FlashAt unset is no storm, silent.
--   ThunderSound.start(deps) -> stop
-- ModuleScript at ReplicatedStorage.DalbitSound.ThunderSound. Mirror of studio/sound/client/ThunderSound.luau in the
-- project folder.
local RunService = game:GetService("RunService")
local TowerSound = require("../DalbitShared/TowerSound")
local SkyNames = require("../DalbitSky/SkyNames")
local Config = require("./WeatherSoundConfig")
local N = require("./WeatherSoundNames")
local Rules = require("./WeatherSoundRules")
local WeatherAudio = require("./WeatherAudio")

local T = Config.Thunder
local SKY = SkyNames.Attr
-- the low-pass a muffled thunder goes through, as the club's music through its doors (Kit.Sound.Muffle's filter type)
local FILTER = Enum.AudioFilterType.Lowpass24dB

export type Deps = {
	sync: Instance, -- ReplicatedStorage.SkySync
	folder: Instance, -- the client's local weather folder, under SoundService
	areaAt: (p: Vector3) -> (string?, boolean),
	roofedAt: (p: Vector3) -> boolean,
	listener: () -> Vector3?,
}

local ThunderSound = {}

local function makeChain(folder: Instance): (AudioPlayer, AudioPlayer, AudioFilter)
	local filter = Instance.new("AudioFilter")
	filter.Name = N.Inst.ThunderFilter
	filter.FilterType = FILTER
	filter.Bypass = true
	filter.Parent = folder
	local out = Instance.new("AudioDeviceOutput")
	out.Name = N.Inst.ThunderOut
	out.Parent = folder
	local near = WeatherAudio.player(folder, N.Inst.ThunderNear, T.near, T.volume, false)
	local far = WeatherAudio.player(folder, N.Inst.ThunderFar, T.far, T.volume, false)
	WeatherAudio.wire(folder, near, filter)
	WeatherAudio.wire(folder, far, filter)
	WeatherAudio.wire(folder, filter, out)
	-- the fallback for a take that hasn't loaded in time (one try: the fallback is a long-standing library asset)
	for _, take in { near, far } do
		task.delay(T.loadTimeout, function()
			if take.Parent ~= nil and not take.IsReady then
				warn("DalbitSound.ThunderSound: " .. take.Name .. " hasn't loaded; it plays the fallback thunder")
				take.Asset = Config.AssetPrefix .. T.fallback
			end
		end)
	end
	return near, far, filter
end

function ThunderSound.start(deps: Deps): () -> ()
	local near, far, filter = makeChain(deps.folder)
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] == nil then
			warned[key] = true
			warn("DalbitSound.ThunderSound: " .. message)
		end
	end

	local pending: thread? = nil
	local function silence()
		if pending ~= nil then
			task.cancel(pending)
			pending = nil
		end
		near:Stop()
		far:Stop()
	end

	-- A flash may be waiting on its travel delay, or either take may
	-- already be rolling when the listener crosses into the tower.
	local function sheltered(p: Vector3?): boolean
		if p ~= nil and TowerSound.at(p).noThunder then
			silence()
			return true
		end
		return false
	end
	local function play(strength: number)
		local p = deps.listener()
		if sheltered(p) then
			return
		end
		local area: string?, ready, roofed = nil, true, false
		if p ~= nil then
			area, ready = deps.areaAt(p)
			roofed = deps.roofedAt(p)
		end
		if not ready then
			warnOnce("place", "the places aren't published yet; thunder plays as in the open")
		end
		local heard = Rules.thunder(T, strength, area, roofed)
		if heard == nil then
			return -- not heard here (ECLIPSE, or a flash of strength 0)
		end
		local take = if heard.asset == Rules.NEAR then near else far
		local other = if take == near then far else near
		other:Stop()
		filter.Bypass = heard.cutoff == nil
		if heard.cutoff ~= nil then
			filter.Frequency = heard.cutoff
		end
		take.Volume = heard.volume
		take.TimePosition = 0
		take:Play()
	end

	local function onFlash()
		if sheltered(deps.listener()) then
			return
		end
		local at, strength = deps.sync:GetAttribute(SKY.FlashAt), deps.sync:GetAttribute(SKY.FlashStrength)
		if at == nil then
			return -- no flash yet (no storm): nothing to play
		end
		if type(at) ~= "number" or type(strength) ~= "number" then
			warnOnce("type", "SkySync's FlashAt or FlashStrength isn't a number; no thunder")
			return
		end
		local due = Rules.thunderDue(T, at, strength, workspace:GetServerTimeNow())
		if due == nil then
			return -- its time passed long ago (seen on joining): an old flash makes no thunder
		end
		if pending ~= nil then
			task.cancel(pending)
		end
		pending = task.delay(due, function()
			pending = nil
			play(strength)
		end)
	end

	local connection = deps.sync:GetAttributeChangedSignal(SKY.FlashAt):Connect(onFlash)
	local crossing = RunService.PostSimulation:Connect(function()
		if pending ~= nil or near.IsPlaying or far.IsPlaying then
			sheltered(deps.listener())
		end
	end)
	return function()
		connection:Disconnect()
		crossing:Disconnect()
		silence()
		near:Destroy()
		far:Destroy()
		filter:Destroy()
	end
end

return table.freeze(ThunderSound)
