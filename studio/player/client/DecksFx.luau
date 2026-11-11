--!strict
-- The hall DJ's pads, heard on every client (6c-design.md decision 12; WorkConfig.Decks): FILTER sweeps a low-pass down
-- and back and ECHO adds its repeats, on this client's copy of the deck zone's music, for Client.PadSeconds.
-- Which: the server fires a pad by setting ReplicatedStorage.SoundSync's attribute Client.PadAttribute .. zone .. "_" ..
-- pad to the server time; the zones are the deck chips' (WorkConfig.Chips' deck) and the pads Client.Pads. A firing
-- inside PadSeconds of now (DeckRules.fired: a late joiner's old time is not a firing) starts the pad. RISER has no sound.
-- How: an AudioFilter and an AudioEcho made here (bypassed between pads) sit between the zone's player (MusicState.find)
-- and the rest of its chain: the chunk's Wires from the player are re-pointed from the echo, which a local Wire feeds
-- from the filter and that from the player. The player itself is untouched, so ClubRig's analyzer reads the music as it
-- plays; the Mixer's group faders sit at the chain's end, after these. A change to a replicated Wire stays on this
-- client; a chunk that streams out and in is taken again at the next pad. The sweep runs on a Heartbeat that is
-- connected only while a pad plays.
--   DecksFx.new(state, scope)    watch the pads' attributes for the client's life (the scope's)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.DecksFx. Mirror of studio/player/client/DecksFx.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DeckRules = require("../DalbitWork/DeckRules")
local Scope = require("../DalbitShared/Scope")
local WorkNames = require("../DalbitWork/WorkNames")
local MusicState = require("../DalbitSound/MusicState")
local SoundNames = require("../DalbitSound/SoundNames")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")

local DecksFx = {}

type ZoneFx = {
	player: AudioPlayer,
	filter: AudioFilter,
	echo: AudioEcho,
	filterAt: number?,
	echoAt: number?,
}

local FX, PAD, AUDIO, CLASS = WorkClientNames.Fx, WorkClientNames.Pad, WorkClientNames.Audio, WorkClientNames.Class
local SYNC_WAIT = 30 -- seconds to wait for SoundSync before saying it is missing (the music system makes it at start)

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = to
end

function DecksFx.new(state: WorkState.State, scope: Scope.Scope)
	local T, config = state.T, state.config
	local prefix = WorkNames.Prefix.Fx
	local seconds: number = T.PadSeconds
	local high: number, low: number = T[prefix .. FX.FilterHigh], T[prefix .. FX.FilterLow]
	local zones: { [string]: ZoneFx } = {}
	local beat: RBXScriptConnection? = nil

	local function filterType(): Enum.AudioFilterType
		local item = Enum.AudioFilterType:FromName(T[prefix .. FX.FilterType])
		if item == nil then
			warn(WorkClientNames.Warn .. "DecksFx: no filter type named " .. tostring(T[prefix .. FX.FilterType]))
			return Enum.AudioFilterType.Lowpass24dB
		end
		return item :: Enum.AudioFilterType
	end

	-- the zone's filter and echo laid between its player and its chain (made once per player, re-pointing the chunk's
	-- Wires from the player each time, for a chunk streamed back in)
	local function insert(zone: string): ZoneFx?
		local p = MusicState.find(zone)
		if p == nil or p.Parent == nil then
			warn(WorkClientNames.Warn .. "DecksFx: " .. zone .. "'s music isn't on this client, its pad isn't heard")
			return nil
		end
		local home = p.Parent
		local f = zones[zone]
		if f == nil or f.player ~= p or f.filter.Parent ~= home or f.echo.Parent ~= home then
			if f ~= nil then
				f.filter:Destroy()
				f.echo:Destroy()
			end
			local filter = Instance.new("AudioFilter")
			filter.Name = AUDIO.Filter
			filter.FilterType = filterType()
			filter.Frequency = high
			filter.Bypass = true
			filter.Parent = home
			local echo = Instance.new("AudioEcho")
			echo.Name = AUDIO.Echo
			echo.DelayTime = T[prefix .. FX.EchoDelay]
			echo.Feedback = T[prefix .. FX.EchoFeedback]
			echo.WetLevel = T[prefix .. FX.EchoWet]
			echo.Bypass = true
			echo.Parent = home
			wire(p, filter)
			wire(filter, echo)
			f = { player = p, filter = filter, echo = echo, filterAt = nil, echoAt = nil }
			zones[zone] = f
		end
		for _, w in home:GetChildren() do
			if w:IsA(CLASS.Wire) and (w :: Wire).SourceInstance == p then
				(w :: Wire).SourceInstance = f.echo
			end
		end
		return f
	end

	-- one frame of the running pads: FILTER's sweep, and each pad bypassed again at its end; true while any still runs
	local function step(): boolean
		local now = workspace:GetServerTimeNow()
		local running = false
		for _, f in zones do
			local at = f.filterAt
			if at ~= nil then
				local age = DeckRules.fired(at, now, seconds)
				if age ~= nil then
					f.filter.Frequency = DeckRules.sweep(age, seconds, high, low)
					running = true
				else
					f.filterAt = nil
					f.filter.Frequency = high
					f.filter.Bypass = true
				end
			end
			local echoAt = f.echoAt
			if echoAt ~= nil then
				if DeckRules.fired(echoAt, now, seconds) ~= nil then
					running = true
				else
					f.echoAt = nil
					f.echo.Bypass = true
				end
			end
		end
		return running
	end
	local function beatOn()
		if beat ~= nil then
			return
		end
		beat = RunService.Heartbeat:Connect(function()
			if not step() and beat ~= nil then
				beat:Disconnect()
				beat = nil
			end
		end)
	end
	scope:add(function()
		if beat ~= nil then
			beat:Disconnect()
		end
		for _, f in zones do
			f.filter:Destroy()
			f.echo:Destroy()
		end
	end)

	local function fired(zone: string, pad: string, at: unknown)
		if type(at) ~= "number" or DeckRules.fired(at, workspace:GetServerTimeNow(), seconds) == nil then
			return
		end
		local f = if pad == PAD.Filter or pad == PAD.Echo then insert(zone) else nil
		if f == nil then
			return -- RISER has no sound
		end
		if pad == PAD.Filter then
			f.filterAt = at
			f.filter.Bypass = false
		else
			f.echoAt = at
			f.echo.Bypass = false
		end
		beatOn()
	end

	-- the pads' attributes, once SoundSync is there
	task.spawn(function()
		local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync, SYNC_WAIT)
		if sync == nil then
			warn(WorkClientNames.Warn .. "DecksFx: SoundSync isn't there, the DJ's pads aren't heard")
			return
		end
		for _, chip in config.Chips do
			local zone = chip.deck
			if zone ~= nil then
				for _, pad in string.split(T.Pads, ",") do
					local name = T.PadAttribute .. zone .. WorkClientNames.PadSeparator .. pad
					scope:add(sync:GetAttributeChangedSignal(name):Connect(function()
						fired(zone, pad, sync:GetAttribute(name))
					end))
					fired(zone, pad, sync:GetAttribute(name))
				end
			end
		end
	end)
end

return DecksFx
