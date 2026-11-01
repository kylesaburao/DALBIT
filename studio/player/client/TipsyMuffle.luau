--!strict
-- Tipsy's muffle on the drinker's own sound (brief 37 answers 105 to 115), on each client: thin glue that the Mixer
-- (ReplicatedStorage.DalbitPlayer.Mixer) starts and feeds every Wire it sees. Only the tipsy player hears it: every
-- instance here is local.
--   - New audio API: in front of each AudioDeviceOutput, one chain (TipsyMuffleChains), a low-pass AudioFilter
--     (Kit.Sound.Muffle.filter, the walls' slope) into an AudioEcho into the output, parented under the output so it
--     goes with it. Every Wire into the output is re-pointed to the filter: the listener's (so every emitter, and voice
--     chat when it runs on the audio API), and chains wired straight to an output (the thunder).
--   - Legacy Sounds (the bite and sip, the hiccup, the classic character sounds: the Mixer's local SoundGroup): an
--     EqualizerSoundEffect whose band gains follow the cutoff's slope, and an EchoSoundEffect, both under that group.
-- Each frame while muffled or easing: TipsyMuffleRules.step toward the level's target (TipsyClient's level; clear under
-- REDUCE MOTION, the player attribute Kit.Food.Tipsy.ReduceMotion, and in photo mode, the LocalPlayer attribute
-- Kit.PhotoMode.Attribute), then breathe with the screen sway (TipsyFxRules.swayPhase), and the result is set on every
-- chain and the legacy effects (TipsyMuffleSound turns it into dB). A clear muffle bypasses the filter and echo and
-- disables the legacy effects; settled clear, the frame disconnects and nothing runs per frame. The frame builds no
-- tables or closures. Each echo (the chain's AudioEcho and the legacy EchoSoundEffect) gets its shape once, when made:
-- Kit.Food.Tipsy.Muffle.EchoDelay as its delay (seconds, which both classes take: AudioEcho.DelayTime and
-- EchoSoundEffect.Delay) and EchoFeedback as its feedback (the 0 to 1 share both classes take); each frame sets only
-- its wet level.
-- API:
--   start(legacy) -> Muffle     starts the muffle on the Mixer's legacy SoundGroup
--   muffle.wrap(wire)           puts the muffle in front of the output a Wire feeds (TipsyMuffleChains.wrap)
--   muffle.role(inst) -> ROLE?  the instance's part in a chain (TipsyMuffle.ROLE: Input, Inner) or nil
--   muffle.stop()               disconnects everything and leaves the sound clear
-- Its names: SettingsNames.Muffle. ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyMuffle (client only: it reads
-- Players.LocalPlayer). Mirror of studio/player/client/TipsyMuffle.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local PlayerNames = require("./PlayerNames")
local SettingsNames = require("./SettingsNames")
local TipsyClient = require("./TipsyClient")
local TipsyMuffleRules = require("./TipsyMuffleRules")
local TipsyMuffleSound = require("./TipsyMuffleSound")
local TipsyMuffleChains = require("./TipsyMuffleChains")
local TipsyFxRules = require("./TipsyFxRules")

local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT

local RULES = Kit.Food.Tipsy
local M = RULES.Muffle
local REDUCE: string = RULES.ReduceMotion
local PHOTO: string = Kit.PhotoMode.Attribute
local FILTER = Kit.Sound.Muffle.filter
local ENGINE = TipsyMuffleSound.ENGINE
local NAMES = SettingsNames.Muffle
-- keys that don't keep their instances alive
local WEAK = table.freeze({ __mode = "k" })
local SETTLED = 1e-4 -- a muffle this close to none (octaves, wet share) is clear (a float floor, not a look value)

local TipsyMuffle = {}

TipsyMuffle.ROLE = TipsyMuffleChains.ROLE

export type Muffle = {
	wrap: (wire: Instance) -> (),
	role: (inst: Instance) -> string?,
	stop: () -> (),
}

-- the legacy group's two effects
type Legacy = { eq: EqualizerSoundEffect, echo: EchoSoundEffect }

local function legacyEffects(group: SoundGroup): Legacy
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Name = NAMES.Equalizer
	eq.Enabled = false
	eq.Parent = group
	local echo = Instance.new("EchoSoundEffect")
	echo.Name = NAMES.LegacyEcho
	echo.Delay = M.EchoDelay
	echo.Feedback = M.EchoFeedback
	echo.WetLevel = ENGINE.MinDb
	echo.Enabled = false
	echo.Parent = group
	return { eq = eq, echo = echo }
end

local function wire(name: string, from: Instance, to: Instance, parent: Instance): Wire
	local w = Instance.new("Wire")
	w.Name = name
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = parent
	return w
end

-- the chains' instance API (TipsyMuffleChains.Api); `onBuild` sets a new chain's filter and echo before it is wired in
local function chainApi(onBuild: (filter: AudioFilter, echo: AudioEcho) -> ()): TipsyMuffleChains.Api<Instance>
	return {
		isOutput = function(inst: Instance): boolean
			return inst:IsA("AudioDeviceOutput")
		end,
		target = function(w: Instance): Instance?
			return if w:IsA("Wire") then w.TargetInstance else nil
		end,
		setTarget = function(w: Instance, inst: Instance)
			if w:IsA("Wire") then
				w.TargetInstance = inst
			end
		end,
		build = function(output: Instance): (Instance, { Instance })
			local filter = Instance.new("AudioFilter")
			filter.Name = NAMES.Filter
			filter.FilterType = FILTER
			local echo = Instance.new("AudioEcho")
			echo.Name = NAMES.Echo
			echo.DelayTime = M.EchoDelay
			echo.Feedback = M.EchoFeedback
			onBuild(filter, echo)
			local inner = wire(NAMES.Wire, filter, echo, echo)
			local out = wire(NAMES.Wire, echo, output, echo)
			return filter, { filter, echo, inner, out }
		end,
		attach = function(output: Instance, made: { Instance })
			for _, inst in made do
				if inst.Parent == nil then
					inst.Parent = output
				end
			end
		end,
	}
end

function TipsyMuffle.start(group: SoundGroup): Muffle
	local player = Players.LocalPlayer
	local legacy = legacyEffects(group)
	local slope = TipsyMuffleSound.slope(FILTER.Name)
	if slope == nil then
		warn(
			"DalbitPlayer.TipsyMuffle: Kit.Sound.Muffle.filter "
				.. FILTER.Name
				.. " has no slope; legacy Sounds stay clear"
		)
	end
	-- every chain's filter -> its echo, to set each frame
	local chainsShown: { [AudioFilter]: AudioEcho } = {}
	setmetatable(chainsShown, WEAK) -- a chain goes with its output
	local level = TipsyClient.level()
	local reduce, photo = false, false
	local hz, wet = M.ClearHz, 0 -- the eased muffle
	local shownHz: number, shownDb: number? = M.ClearHz, nil -- what the effects carry
	local start = os.clock()

	local function setChain(filter: AudioFilter, echo: AudioEcho)
		filter.Bypass = shownHz >= M.ClearHz
		filter.Frequency = shownHz
		echo.Bypass = shownDb == nil
		echo.WetLevel = if shownDb ~= nil then shownDb else ENGINE.MinDb
	end

	local function apply(cutoffHz: number, wetShare: number)
		shownHz, shownDb = math.min(cutoffHz, M.ClearHz), TipsyMuffleSound.wetDb(wetShare, ENGINE.MinDb)
		for filter, echo in pairs(chainsShown) do
			setChain(filter, echo)
		end
		local clear = shownHz >= M.ClearHz or slope == nil
		legacy.eq.Enabled = not clear
		if not clear and slope ~= nil then
			legacy.eq.LowGain, legacy.eq.MidGain, legacy.eq.HighGain =
				TipsyMuffleSound.bands(shownHz, M.ClearHz, slope, ENGINE)
		end
		legacy.echo.Enabled = shownDb ~= nil
		legacy.echo.WetLevel = if shownDb ~= nil then shownDb else ENGINE.MinDb
	end

	local chains = TipsyMuffleChains.new(chainApi(function(filter: AudioFilter, echo: AudioEcho)
		setChain(filter, echo)
		chainsShown[filter] = echo
	end))

	local heartbeat: RBXScriptConnection? = nil
	local function unbind()
		if heartbeat ~= nil then
			heartbeat:Disconnect()
			heartbeat = nil
		end
	end

	local function frame(dt: number)
		hz, wet = TipsyMuffleRules.step(RULES, hz, wet, level, reduce, photo, dt)
		local goalHz, goalWet = TipsyMuffleRules.target(RULES, level, reduce, photo)
		if goalHz >= M.ClearHz and goalWet <= 0 and TipsyMuffleSound.nearClear(M.ClearHz, hz, wet, SETTLED) then
			hz, wet = M.ClearHz, 0
			apply(hz, wet)
			unbind()
			return
		end
		apply(TipsyMuffleRules.breathe(RULES, hz, TipsyFxRules.swayPhase(RULES, os.clock() - start), reduce), wet)
	end

	local function refresh()
		reduce = player:GetAttribute(REDUCE) == true
		photo = player:GetAttribute(PHOTO) == true
		local goalHz, goalWet = TipsyMuffleRules.target(RULES, level, reduce, photo)
		local still = goalHz >= M.ClearHz and goalWet <= 0 and hz >= M.ClearHz and wet <= 0
		if heartbeat == nil and not still then
			heartbeat = RunService.Heartbeat:Connect(frame)
		end
	end

	local stopLevel = TipsyClient.changed(function(l: number)
		level = l
		refresh()
	end)
	local connections: { RBXScriptConnection } = {
		player:GetAttributeChangedSignal(REDUCE):Connect(refresh),
		player:GetAttributeChangedSignal(PHOTO):Connect(refresh),
	}
	refresh()

	local function stop()
		stopLevel()
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		unbind()
		hz, wet = M.ClearHz, 0
		apply(hz, wet)
	end

	return table.freeze({
		wrap = function(w: Instance)
			chains.wrap(w)
		end,
		role = chains.role,
		stop = stop,
	})
end

return table.freeze(TipsyMuffle)
