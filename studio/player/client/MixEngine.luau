--!strict
-- MixEngine: the player DJ's audio on this client (docs/detail-notes/61/dj-workflow.md section 3), for the control venue and each
-- enabled venue with a scheduled or active public handoff. Each available Configuration gets one
-- local copy of both decks in the venue's chain folder (names.audio) and keeps it on the state: per deck an AudioPlayer,
-- AudioPitchShifter, AudioEqualizer, low-pass and high-pass AudioFilter, channel AudioFader and crossfader AudioFader, the
-- last wired to what the venue zone's player is wired to (MusicFade.outputs), so the zone's fader still scales the mix.
-- Only the control venue owns panel feedback, private monitoring, predictions and the clock mode.
-- Each deck also has a scrub one-shot player (MixScrubShot) wired into its channel fader, played from the merged deck's
-- scrubSerial and scrubKind: the DJ's predicted event and the published one share a serial, so each sounds once on any client.
-- Each chain wire lives under its target node, so the Channel-to-Crossfader wire is a child of the crossfader; the
-- crossfader's output wires are tracked apart (Chain.outs) and only they are rewired. No Configuration: nothing is built
-- and the venue's own music is untouched.
-- The DJ's own presses apply here at once (brief 61 item 193; docs/detail-notes/61/dj-latency-audit.md "Local-first
-- contract"): each built chain has one MixLocalSession (pure), keyed by its container (names.audio), the only shared state of
-- this module, written only here. A burst of the state's attribute changes is read in one deferred pass: the session decodes it,
-- echoes this player's MixNames.Echo at the published Rev, merges, the chain is applied, then MixEngine.changed fires. The
-- session's Context is the venue's analyses (MixBound.tracks), its MixVenues hype, the state's NextDj flags and the line strip's
-- CapEndsAt (names.line). Every reader of the DJ's mix (the panel, its input's verb choice, MixWave through the panel, the hall's
-- lights, the venue rig's on-air source) reads the merged state through this API. The rules are MixAudioRules (pure); this
-- module is the Roblox glue: it applies them on each burst, on each local press or value and on a Listener.CheckSeconds tick
-- that lives as long as the scope, and on a MixConfig.Brake.StepSeconds step while a deck winds down or spins up (a BRAKE and the PLAY
-- after it). The chain sits in a local Folder under SoundService; nothing here replicates.
--   MixEngine.start(scope)                  follow control and public venues for the scope's life
--   MixEngine.setHeadphone(deck, on, level) PHONES for a deck, local to this client: it is heard only while this player
--                                           owns the deck and it is on, as a branch from the shifter's output (after the
--                                           key-lock shifter, before the equalizer) to an AudioDeviceOutput. level is the
--                                           HEADPHONE LEVEL knob (0..1); the branch's gain is DeckMath.phonesGain of the deck's
--                                           track's asset volume, its key-lock makeup and the knob (the hall path's level at
--                                           the knob's top, whatever the channel fader and crossfader), set again on each apply.
--                                           While it is on, this client's own hall copy of the deck (its crossfader node, local
--                                           like the whole chain) is ducked by DeckMath.hallDuck, so cue plus hall never pass the
--                                           hall path's level; every other listener's copy is unchanged
--   MixEngine.loadAttribute(deck)           the attribute on the local Player holding that deck's MixNames.LoadStatus (Loading while a set
--                                           track is not ready, Failed for MixConfig.Load.FailedSeconds after it timed out or has no asset),
--                                           nil otherwise: what the panel's LOADING and LOAD FAILED read
--   MixEngine.errorAttribute(deck)          the attribute on the local Player holding that deck's error in ms (this copy's
--                                           TimePosition minus the target, set each tick while the deck plays and cleared
--                                           when it stops): what the two-client sync check reads
--   MixEngine.deckPlayer(deck, container)   the deck's local AudioPlayer in a venue's chain (SoundService's folder named
--                                           container, a MixVenues names.audio; the deck's folder, its Player node); nil
--                                           while that chain isn't built (no public or control demand, or the
--                                           state isn't there), and nil warned for no such deck: what the venue rig's
--                                           on-air source reads
--   MixEngine.press(container, request) -> Request?   a discrete press (every MixDecks verb) applied to that venue's merged
--                                           state and the chain at once: the request stamped with its MixNames.Field.Seq for
--                                           the caller to send, or nil (refused locally, warned once per reason, nothing sent)
--   MixEngine.set(container, request) -> string?   a continuous value (Tempo, Channel, Crossfader) applied at once and kept
--                                           unsent: nil when it applies, else the refusal (warned once per reason)
--   MixEngine.stamp(container, key) -> Request?   the throttled send of a control's latest unsent value (key: MixNames.controlKey)
--   MixEngine.configuration(container) -> Instance?   the current graph's published state source
--   MixEngine.state(container) -> MixState?  the merged state (MixLocalSession.state): the published state while nothing is
--                                           kept or the player owns no deck; nil while that venue's chain isn't built
--   MixEngine.playingTrack(container, deck)  the active transport key for the rig while a replacement is pending
--   MixEngine.flags(container) -> PanelFlags?   per deck LoadAgainUntil, SyncRefusedAt (the local presses' over the
--                                           published) and NextDj; nil while the chain isn't built
--   MixEngine.pending(container) -> number  the presses and values kept for their echo; 0 while the chain isn't built
--   MixEngine.trackOf(container, key) -> MixJudge.TrackInfo?   the venue's track as the session's Context reads it
--   MixEngine.changed                       RBXScriptSignal fired with the container after every change of its merged state:
--                                           a local press or value, a published burst, a session built or dropped
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixEngine. Mirror of studio/player/client/MixEngine.luau in the project
-- folder. Started by MixAudio.client.luau.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local DeckMath = require("../DalbitMix/DeckMath")
local Kit = require("../DalbitShared/Kit")
local ListenerClock = require("../DalbitMix/ListenerClock")
local MixAudioRules = require("../DalbitMix/MixAudioRules")
local MixBeat = require("../DalbitMix/MixBeat")
local MixBound = require("./MixBound")
local MixConfig = require("../DalbitMix/MixConfig")
local MixCrate = require("../DalbitMix/MixCrate")
local MixDeckFade = require("./MixDeckFade")
local MixFadeRules = require("../DalbitMix/MixFadeRules")
local MixJudge = require("../DalbitMix/MixJudge")
local MixLineView = require("../DalbitMix/MixLineView")
local MixLocal = require("../DalbitMix/MixLocal")
local MixLocalSession = require("../DalbitMix/MixLocalSession")
local MixNames = require("../DalbitMix/MixNames")
local MixScrubShot = require("./MixScrubShot")
local MixState = require("../DalbitMix/MixState")
local MusicBinding = require("../DalbitSound/MusicBinding")
local Transport = require("../DalbitSound/Transport")
local MusicFade = require("../DalbitSound/MusicFade")
local MusicState = require("../DalbitSound/MusicState")
local SoundNames = require("../DalbitSound/SoundNames")
local Scope = require("../DalbitShared/Scope")
local whenChild = require("./LineWhenChild")

local WARN = "DalbitPlayer.MixEngine: "

-- one built chain's local layer and the pass that applies it to the chain
type Live = { config: Instance, session: MixLocalSession.Session, apply: () -> () }
-- the shared state of the DJ's mix on this client (owner: MixEngine, its only writer): the built chain's session by container
local sessions: { [string]: Live } = {}
local control: string? = nil -- the only container with local input and panel feedback
local changedEvent = Instance.new("BindableEvent")
local refused: { [string]: boolean } = {} -- the refusals already warned of

local MixEngine = { changed = changedEvent.Event }
local READY = "IsReady" -- Roblox's property name on an AudioPlayer
local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
local Node, Action = MixAudioRules.Names.Node, MixAudioRules.Action

type Chain = {
	player: AudioPlayer,
	shifter: AudioPitchShifter,
	low: AudioEqualizer,
	lowpass: AudioFilter,
	highpass: AudioFilter,
	channel: AudioFader,
	crossfader: AudioFader,
	track: string,
	level: number,
	startedAt: number?, -- the clock time the current track was set while it is still loading
	failedAt: number?, -- the clock time the current track failed to load
	phones: { fader: AudioFader, out: AudioDeviceOutput }?,
	shot: MixScrubShot.Shot, -- the deck's scrub one-shot (MixScrubShot), wired into channel
	outs: { Wire }, -- the crossfader's wires to the venue zone's outputs, replaced whenever route() rewires
	fade: MixFadeRules.Fade, -- the micro-fade around a seek, start or stop (MixDeckFade)
	base: number, -- the channel's volume before the fade
}

function MixEngine.errorAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.ErrorAttribute)
end

function MixEngine.loadAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.LoadAttribute)
end

function MixEngine.deckPlayer(deck: string, container: string): AudioPlayer?
	if table.find(MixNames.Deck.Ids, deck) == nil then
		warn(WARN .. "deckPlayer: no deck " .. tostring(deck))
		return nil
	end
	local folder = SoundService:FindFirstChild(container)
	local chain = if folder ~= nil then folder:FindFirstChild(deck) else nil
	local player = if chain ~= nil then chain:FindFirstChild(Node.Player) else nil
	return if player ~= nil and player:IsA("AudioPlayer") then player else nil
end

local function warnRefused(reason: string)
	if not refused[reason] then
		refused[reason] = true
		warn(WARN .. reason)
	end
end

local function live(container: string, what: string): Live?
	local found = if control == container then sessions[container] else nil
	if found == nil then
		warnRefused(what .. " for " .. container .. " without an active control session: nothing was applied or sent")
	end
	return found
end

function MixEngine.configuration(container: string): Instance?
	local found = sessions[container]
	return if found ~= nil then found.config else nil
end

-- a local change applied: the chain at once, then the change signal
local function changed(container: string, found: Live)
	found.apply()
	changedEvent:Fire(container)
end

function MixEngine.press(container: string, request: MixLocal.Wire): MixLocal.Wire?
	local found = live(container, "a press")
	if found == nil then
		return nil
	end
	local stamped, refusal = MixLocalSession.press(found.session, request, workspace:GetServerTimeNow())
	if stamped == nil then
		warnRefused("a press refused here, as the server would (" .. tostring(refusal) .. "): nothing was sent")
		return nil
	end
	changed(container, found)
	return stamped
end

function MixEngine.set(container: string, request: MixLocal.Wire): string?
	local found = live(container, "a value")
	if found == nil then
		return MixLocalSession.Refusal.NoState
	end
	local refusal = MixLocalSession.set(found.session, request, workspace:GetServerTimeNow())
	if refusal ~= nil then
		warnRefused("a value refused here, as the server would (" .. refusal .. "): it was not applied or sent")
		return refusal
	end
	changed(container, found)
	return nil
end

function MixEngine.stamp(container: string, key: string): MixLocal.Wire?
	local found = if control == container then sessions[container] else nil
	return if found ~= nil then MixLocalSession.stamp(found.session, key, workspace:GetServerTimeNow()) else nil
end

function MixEngine.state(container: string): MixState.MixState?
	local found = sessions[container]
	return if found ~= nil then MixLocalSession.state(found.session) else nil
end

function MixEngine.playingTrack(container: string, deck: string): string?
	local found = sessions[container]
	local active = if found ~= nil then found.session.transport[deck] else nil
	return if active ~= nil and active.track ~= MixNames.Encoding.NoTrack then active.track else nil
end

function MixEngine.flags(container: string): MixLocalSession.PanelFlags?
	local found = if control == container then sessions[container] else nil
	return if found ~= nil then MixLocalSession.flags(found.session) else nil
end

function MixEngine.pending(container: string): number
	local found = if control == container then sessions[container] else nil
	return if found ~= nil then MixLocalSession.pending(found.session) else 0
end

function MixEngine.trackOf(container: string, key: string): MixJudge.TrackInfo?
	local found = sessions[container]
	return if found ~= nil then found.session.ctx.trackOf(key) else nil
end

-- a venue's analyses (MixBound.tracks) read as MixJudge.TrackInfo through MixBeat.track, cached per key; onBad(key, reason)
-- once for one that can't be read
local function trackReader(
	entry: MixBound.Entry,
	onBad: (key: string, reason: string) -> ()
): (key: string) -> MixJudge.TrackInfo?
	local cache: { [string]: MixJudge.TrackInfo } = {}
	local bad: { [string]: boolean } = {}
	return function(key: string): MixJudge.TrackInfo?
		if cache[key] ~= nil or bad[key] == true then
			return cache[key]
		end
		local analysis = MixBound.tracks(entry)[key]
		if analysis == nil then
			return nil
		end
		local curves = analysis.curves
		local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
		local reason = MixBeat.check(track)
		if reason ~= nil then
			bad[key] = true
			onBad(key, reason)
			return nil
		end
		local info: MixJudge.TrackInfo = { analysis = track, duration = analysis.duration }
		cache[key] = info
		return info
	end
end

local function phonesAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.PhonesAttribute)
end

local function phonesLevelAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.PhonesLevelAttribute)
end

function MixEngine.setHeadphone(deck: string, on: boolean, level: number)
	local player = Players.LocalPlayer
	if table.find(MixNames.Deck.Ids, deck) == nil or level ~= level then
		warn(WARN .. "setHeadphone ignored: no deck " .. tostring(deck) .. " or a NaN level")
		return
	end
	player:SetAttribute(phonesLevelAttribute(deck), math.clamp(level, 0, 1))
	player:SetAttribute(phonesAttribute(deck), on)
end

-- an instance named and parented last, handed back with its own type
local function placed<T>(item: T & Instance, name: string, parent: Instance): T
	item.Name = name
	item.Parent = parent
	return item
end

-- a wire from source to target, parented to `home` (an instance of ours, so it goes when ours does)
local function wire(source: Instance, target: Instance, home: Instance): Wire
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	w.Parent = home
	return w
end

local function build(id: string, folder: Folder, windowSize: Enum.AudioWindowSize): Chain
	local deck = placed(Instance.new("Folder"), id, folder)
	local channel = placed(Instance.new("AudioFader"), Node.Channel, deck)
	local chain: Chain = {
		player = placed(Instance.new("AudioPlayer"), Node.Player, deck),
		shifter = placed(Instance.new("AudioPitchShifter"), Node.Shifter, deck),
		low = placed(Instance.new("AudioEqualizer"), Node.Equalizer, deck),
		lowpass = placed(Instance.new("AudioFilter"), Node.Lowpass, deck),
		highpass = placed(Instance.new("AudioFilter"), Node.Highpass, deck),
		channel = channel,
		crossfader = placed(Instance.new("AudioFader"), Node.Crossfader, deck),
		track = MixNames.Encoding.NoTrack,
		level = 1,
		startedAt = nil,
		failedAt = nil,
		phones = nil,
		shot = MixScrubShot.attach(deck, channel),
		outs = {},
		fade = MixFadeRules.new(),
		base = 1,
	}
	chain.player.Looping = false
	chain.shifter.WindowSize = windowSize
	chain.low.MidRange = NumberRange.new(MixConfig.Audio.EqMid.Min, MixConfig.Audio.EqMid.Max)
	for _, filter in { chain.lowpass, chain.highpass } do
		filter.Q = MixConfig.Audio.FilterQ
	end
	local order: { Instance } =
		{ chain.player, chain.shifter, chain.low, chain.lowpass, chain.highpass, chain.channel, chain.crossfader }
	for i = 1, #order - 1 do
		wire(order[i], order[i + 1], order[i + 1])
	end
	return chain
end

local function filterType(name: string): Enum.AudioFilterType?
	return Enum.AudioFilterType:FromName(name)
end

-- the nodes set from a target and its playback; duck: DeckMath.hallDuck on this client's hall copy of the deck
local function setNodes(chain: Chain, target: MixAudioRules.DeckTarget, playback: MixAudioRules.Playback, duck: number)
	chain.player.PlaybackSpeed = playback.rate
	chain.shifter.Pitch = playback.pitch
	chain.low.LowGain, chain.low.MidGain, chain.low.HighGain = target.eq.lowDb, target.eq.midDb, target.eq.highDb
	chain.lowpass.Bypass, chain.lowpass.Frequency = target.lowpass.bypass, target.lowpass.hz
	chain.highpass.Bypass, chain.highpass.Frequency = target.highpass.bypass, target.highpass.hz
	chain.crossfader.Volume = target.crossGain * duck
end

function MixEngine.start(scope: Scope.Scope)
	local windowSize = Enum.AudioWindowSize:FromName(MixConfig.KeyLock.WindowSize)
	local lowType, highType =
		filterType(MixConfig.Audio.FilterTypes.Lowpass), filterType(MixConfig.Audio.FilterTypes.Highpass)
	if windowSize == nil or lowType == nil or highType == nil then
		warn(WARN .. "MixConfig names an unknown shifter window or filter type; no venue's mix is built")
		return
	end
	local warned: { [string]: boolean } = {}
	local function warnOnce(reason: string)
		if not warned[reason] then
			warned[reason] = true
			warn(WARN .. reason)
		end
	end

	local entries = MixBound.entries()
	local sync: Instance? = nil
	local function clearPanel()
		for _, id in MixNames.Deck.Ids do
			Players.LocalPlayer:SetAttribute(MixEngine.loadAttribute(id), nil)
			Players.LocalPlayer:SetAttribute(MixEngine.errorAttribute(id), nil)
		end
	end
	local function isDj(container: string): boolean
		local found = sessions[container]
		return found ~= nil and MixLocalSession.controls(found.session, control == container, nil)
	end
	local function refresh()
		local holds = control ~= nil and isDj(control)
		local server = sync
		if server ~= nil then
			for _, entry in entries do
				server:SetAttribute(
					SoundNames.Prefix.LocalDj .. entry.zone,
					if isDj(entry.names.audio) then true else nil
				)
			end
		end
		ListenerClock.setHoldsDeck(holds)
		for _, found in sessions do
			found.apply()
		end
	end
	local function run(config: Instance, entry: MixBound.Entry, current: () -> boolean): () -> ()
		local mine = Scope.new()
		local container = entry.names.audio
		local zone = MusicState.watch(entry.zone)
		local zoneSync = sync
		mine:add(function()
			zone.destroy()
		end)
		local folder = placed(Instance.new("Folder"), container, SoundService)
		mine:add(folder)
		local chains: { [string]: Chain } = {}
		for _, id in MixNames.Deck.Ids do
			chains[id] = build(id, folder, windowSize)
			chains[id].lowpass.FilterType, chains[id].highpass.FilterType = lowType, highType
		end
		local zonePlayer: AudioPlayer? = nil
		local outputs: { Instance } = {}
		-- the crossfaders are wired to the venue zone player's targets, again when its player or a target changes
		local function route(public: boolean)
			if zoneSync ~= sync then
				zone.destroy()
				zone = MusicState.watch(entry.zone)
				zoneSync = sync
			end
			local music = if public then zone.player() else nil
			local targets: { Instance } = {}
			if music ~= nil then
				for _, target in MusicFade.outputs(music) do
					if target.Parent ~= nil then
						table.insert(targets, target)
					end
				end
			end
			if public and #targets == 0 then
				warnOnce("the " .. entry.zone .. " zone has no live player outputs yet; the mix waits for them")
			end
			if MixAudioRules.routeIntact(music == zonePlayer, outputs, targets) then
				return
			end
			zonePlayer, outputs = music, targets
			for _, chain in chains do
				for _, w in chain.outs do
					w:Destroy()
				end
				table.clear(chain.outs)
				for _, target in outputs do
					table.insert(chain.outs, wire(chain.crossfader, target, chain.crossfader))
				end
			end
		end
		-- makeup: the key-lock makeup gain the deck's Channel applies this pass (MixAudioRules.playback); returns the
		-- HEADPHONE LEVEL knob while PHONES is on for the deck here, else nil
		local function phones(id: string, chain: Chain, owned: boolean, makeup: number): number?
			local local_ = Players.LocalPlayer
			local on = owned and local_:GetAttribute(phonesAttribute(id)) == true
			if on and chain.phones == nil then
				local fader = placed(Instance.new("AudioFader"), Node.Phones, chain.shifter)
				local out = placed(Instance.new("AudioDeviceOutput"), Node.PhonesOut, fader)
				out.Player = local_
				wire(chain.shifter, fader, fader)
				wire(fader, out, out)
				chain.phones = { fader = fader, out = out }
			elseif not on and chain.phones ~= nil then
				chain.phones.fader:Destroy()
				chain.phones = nil
			end
			if chain.phones == nil then
				return nil
			end
			local level = local_:GetAttribute(phonesLevelAttribute(id))
			local knob = if type(level) == "number" then level else MixConfig.Audio.HeadphoneLevel
			chain.phones.fader.Volume = DeckMath.phonesGain(chain.level, makeup, knob)
			return knob
		end
		local function reportError(id: string, value: number?)
			if control == container then
				Players.LocalPlayer:SetAttribute(MixEngine.errorAttribute(id), value)
			end
		end
		-- one deck: its track, its transport against the target, its nodes, its error
		local function deckStep(id: string, chain: Chain, target: MixAudioRules.DeckTarget, owned: boolean)
			local local_ = Players.LocalPlayer
			if target.track ~= chain.track then
				local asset = Kit.Sound.Assets[target.track]
				chain.track = target.track
				chain.player:Stop()
				MixDeckFade.reset(chain)
				chain.startedAt = if target.track ~= MixNames.Encoding.NoTrack then os.clock() else nil
				chain.failedAt = nil
				if asset == nil and chain.startedAt ~= nil then
					chain.failedAt, chain.startedAt = os.clock(), nil
				end
				if asset ~= nil then
					chain.player.Asset = ASSET_URI .. asset.id
					chain.level = asset.volume
				else
					chain.player.Asset = ""
					if target.track ~= MixNames.Encoding.NoTrack then
						warnOnce(
							"deck "
								.. id
								.. " has track "
								.. target.track
								.. ", which Kit.Sound.Assets doesn't list; it stays silent"
						)
					end
				end
			end
			local decision = MixAudioRules.sync(chain.player.TimePosition, target)
			local playback = MixAudioRules.playback(target, decision, chain.level)
			local knob = phones(id, chain, owned, playback.makeupGain)
			setNodes(chain, target, playback, DeckMath.hallDuck(knob))
			local clock = os.clock()
			MixDeckFade.apply(chain, clock, playback.volume)
			local ready = chain.player.IsReady and chain.player.TimeLength > 0
			if ready then
				chain.startedAt = nil
			elseif chain.startedAt ~= nil and MixAudioRules.loadFailed(chain.startedAt, true, clock) then
				chain.failedAt, chain.startedAt = clock, nil
			end
			if control == container then
				local_:SetAttribute(
					MixEngine.loadAttribute(id),
					MixAudioRules.loadStatus(chain.startedAt, chain.failedAt, ready, clock)
				)
			end
			if not ready or target.track == MixNames.Encoding.NoTrack then
				reportError(id, nil)
				return
			end
			if target.playing and target.position < chain.player.TimeLength then
				MixDeckFade.resume(chain, clock)
				if not chain.player.IsPlaying then
					MixDeckFade.gate(chain, clock)
					chain.player.TimePosition = target.position
					chain.player:Play()
				elseif decision.action == Action.Seek then
					MixDeckFade.gate(chain, clock)
					chain.player.TimePosition = decision.seekTo :: number
				end
				reportError(id, decision.errorMs)
				return
			end
			if chain.player.IsPlaying then
				MixDeckFade.stop(chain, clock) -- the frame step stops it at silence and applies again
				reportError(id, nil)
				return
			end
			if decision.action == Action.Seek then
				chain.player.TimePosition = decision.seekTo :: number
			end
			reportError(id, nil)
		end
		local mix = MixLocalSession.new(
			Players.LocalPlayer.UserId,
			trackReader(entry, function(key: string, reason: string)
				warnOnce(
					"track "
						.. key
						.. " of "
						.. entry.names.state
						.. " can't be read ("
						.. reason
						.. "); it is not judged"
				)
			end),
			entry.hype
		)
		-- the micro-fades' frame step (MixDeckFade): connected while a ramp runs or a stop waits on one
		local fadeBeat: RBXScriptConnection? = nil
		local stepFades: () -> ()
		local stepping = false
		local apply: () -> ()
		local handKey = SoundNames.Prefix.HandAt .. entry.zone
		local wake: thread? = nil
		local function cancelWake()
			if wake ~= nil then
				task.cancel(wake)
				wake = nil
			end
		end
		mine:add(cancelWake)
		-- While a deck winds down or spins up, its rate follows the ramp.
		local function stepWhileRamping(ramping: boolean)
			if not ramping or stepping then
				return
			end
			stepping = true
			task.delay(MixConfig.Brake.StepSeconds, function()
				stepping = false
				if current() then
					apply()
				end
			end)
		end
		function apply()
			if not current() then
				return
			end
			local durations: { [string]: number } = {}
			for id, chain in chains do
				if chain.player.TimeLength > 0 then
					durations[id] = chain.player.TimeLength
				end
			end
			local state = MixLocalSession.state(mix)
			local server = sync
			local handAt = if server ~= nil then server:GetAttribute(handKey) else nil
			local now = ListenerClock.now()
			local dj = isDj(container)
			route(Transport.handDelay(handAt, now, dj) == 0)
			local targets = MixLocalSession.targets(mix, now, durations, not dj, Transport.handAt(handAt))
			cancelWake()
			local at = mix.wakeAt
			if at ~= nil then
				wake = task.delay(at - now, function()
					wake = nil
					if current() then
						apply()
					end
				end)
			end

			if targets == nil or state == nil then
				return
			end
			local ramping = false
			for id, chain in chains do
				deckStep(id, chain, targets[id], MixLocalSession.controls(mix, control == container, id))
				local active = mix.transport[id]
				if active ~= nil then
					MixScrubShot.step(chain.shot, active.scrubSerial, active.scrubKind)
				end
				ramping = ramping or targets[id].ramping
			end
			if fadeBeat == nil then
				for _, chain in chains do
					if MixDeckFade.running(chain, os.clock()) then
						fadeBeat = RunService.Heartbeat:Connect(stepFades)
						break
					end
				end
			end
			stepWhileRamping(ramping)
		end
		stepFades = function()
			if not current() then
				return
			end
			local now, stopped, running = os.clock(), false, false
			for _, chain in chains do
				stopped = MixDeckFade.step(chain, now) or stopped
				running = MixDeckFade.running(chain, now) or running
			end
			if not running and fadeBeat ~= nil then
				fadeBeat:Disconnect()
				fadeBeat = nil
			end
			if stopped then
				apply()
			end
		end
		mine:add(function()
			if fadeBeat ~= nil then
				fadeBeat:Disconnect()
				fadeBeat = nil
			end
		end)
		-- one pass per burst of the state's attribute changes: decode and echo, merge, apply, then the change signal
		local dirty = false
		local function burst()
			dirty = false
			if not current() then
				return -- a deferred pass of a chain torn down since
			end
			local bad = MixLocalSession.publish(mix, config:GetAttributes(), ListenerClock.now())
			if bad ~= nil then
				warnOnce(
					"the "
						.. entry.names.state
						.. " state is unreadable ("
						.. bad
						.. "); the mix keeps its last settings"
				)
				return
			end
			if control == container then
				refresh()
			else
				apply()
			end
			changedEvent:Fire(container)
		end
		local own: Live = { config = config, session = mix, apply = apply }
		sessions[container] = own
		whenChild(ReplicatedStorage, entry.names.line, mine, function(line: Instance)
			local function read()
				local strip = MixLineView.stripOf(function(name: string): unknown
					return line:GetAttribute(name)
				end)
				MixLocalSession.setCap(mix, strip.capEndsAt, workspace:GetServerTimeNow())
			end
			read()
			mine:add(line.AttributeChanged:Connect(read))
		end)
		mine:add(config.AttributeChanged:Connect(function()
			if not dirty then
				dirty = true
				task.defer(burst)
			end
		end))
		for _, id in MixNames.Deck.Ids do
			for _, name in { phonesAttribute(id), phonesLevelAttribute(id) } do
				mine:add(Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(apply))
			end
		end
		for _, chain in chains do
			mine:add(chain.player:GetPropertyChangedSignal(READY):Connect(apply))
		end
		burst()
		task.spawn(function()
			while current() do
				task.wait(MixConfig.Listener.CheckSeconds)
				if current() then
					apply()
				end
			end
		end)
		return function()
			if sessions[container] == own then
				sessions[container] = nil
				if control == container then
					clearPanel()
				end
			end
			mine:clean()
			changedEvent:Fire(container)
		end
	end

	-- the bound venue's crate (the tracks its decks can load) preloaded when the player arrives, off the critical path, so a Load
	-- or a Play never waits on the download
	local function preload(entry: MixBound.Entry)
		local keys: { string } = {}
		for key in MixBound.tracks(entry) do
			table.insert(keys, key)
		end
		local uris = MixCrate.uris(keys, Kit.Sound.Assets, ASSET_URI)
		task.spawn(function()
			local ok, reason = pcall(ContentProvider.PreloadAsync, ContentProvider, uris)
			if not ok then
				warnOnce(
					"the "
						.. entry.names.state
						.. " crate's preload failed ("
						.. tostring(reason)
						.. "); its tracks load on demand"
				)
			end
		end)
	end

	local slots: { [string]: (Instance?, boolean, unknown) -> () } = {}
	for _, entry in entries do
		slots[entry.names.audio] = MusicBinding.venue(function(config: Instance, current)
			return run(config, entry, current)
		end)
	end
	local function reconcile()
		for _, entry in entries do
			local server = sync
			local name = entry.names.audio
			local hand = if server ~= nil then server:GetAttribute(SoundNames.Prefix.HandAt .. entry.zone) else nil
			local config = ReplicatedStorage:FindFirstChild(entry.names.state)
			slots[name](config, control == name, hand)
		end
		refresh()
	end
	local function configChanged(child: Instance)
		for _, entry in entries do
			if child.Name == entry.names.state then
				reconcile()
				return
			end
		end
	end
	scope:add(function()
		control = nil
		clearPanel()
		for _, set in slots do
			set(nil, false, nil)
		end
		refresh()
	end)
	scope:add(ReplicatedStorage.ChildAdded:Connect(configChanged))
	scope:add(ReplicatedStorage.ChildRemoved:Connect(configChanged))
	scope:add(MusicBinding.watchSync(function(sound, current)
		local watching = Scope.new()
		sync = sound
		for _, entry in entries do
			local key = SoundNames.Prefix.HandAt .. entry.zone
			watching:add(sound:GetAttributeChangedSignal(key):Connect(function()
				if current() then
					reconcile()
				end
			end))
		end
		reconcile()
		return function()
			watching:clean()
			if sync ~= sound then
				return
			end
			sync = nil
			for _, entry in entries do
				sound:SetAttribute(SoundNames.Prefix.LocalDj .. entry.zone, nil)
			end
			reconcile()
		end
	end))
	MixBound.watch(scope, function(entry: MixBound.Entry)
		local old = control
		control = entry.names.audio
		if old ~= nil then
			clearPanel()
			local previous = sessions[old]
			if previous ~= nil then
				MixLocalSession.release(previous.session, ListenerClock.now())
				previous.apply()
				changedEvent:Fire(old)
			end
		end
		reconcile()
		preload(entry)
	end)
end

return table.freeze(MixEngine)
