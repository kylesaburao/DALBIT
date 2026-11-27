--!strict
-- The crossfade on each client (brief 61 item 44; 6c-design.md decision 12): when a zone whose DJ has set CROSSFADE
-- (SoundSync's Crossfade_<zone> seconds) changes track at its natural point, this client lays the old track's tail under
-- the new one, fading the old out as the new fades in (MusicFadeRules: equal power). The server starts the new track that
-- many seconds before the old one ends (Playlists), so on its player the old track is gone at once; the tail is a second
-- AudioPlayer made here, playing the old asset from where the shared clock stands, wired to what the zone's player is
-- wired to (through any filter or echo the DECKS pads put between: the tail skips those). The tail carries SoundSync's
-- TailTag, put on before its wires are made, so the Mixer files it under the music slider; it has not the playlist Tag,
-- which MusicSync and MusicState would take for a zone's player. The fade is on this client's
-- copies only: the zone's player keeps its replicated properties but for its Volume, which rises to the server's
-- value over the fade. A skip, pick or any change that is not at the old track's end is a hard cut as before, a pause
-- or a further change ends a fade at once, and a client that joins mid-overlap just hears the new track.
-- No state of its own beyond the instance MusicFade.new makes; every connection is its own and ends with the fade or forget.
--   MusicFade.new(config) -> Fade   config: ReplicatedStorage.SoundSync
--   MusicFade.outputs(player) -> { Instance }  the instances the player's sound ends in (its wires' targets, through the pads' effects)
--   fade.observe(player)            what MusicSync calls on every sync of a zone's player: remembers its track, and on a
--                                   change starts the fade when it is a natural one
--   fade.forget(player)             the player left this client: its fade ends, its memory goes
-- Types: Fade.
-- ModuleScript at ReplicatedStorage.DalbitSound.MusicFade. Mirror of studio/sound/client/MusicFade.luau in the project
-- folder.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local ListenerClock = require("../DalbitMix/ListenerClock")
local N = require("./SoundNames")
local Rules = require("./MusicFadeRules")

local MusicFade = {}

export type Fade = {
	observe: (player: AudioPlayer) -> (),
	forget: (player: AudioPlayer) -> (),
}

-- Roblox's class names the tail's wiring reads
local CLASS = table.freeze({ Wire = "Wire", AudioFilter = "AudioFilter", AudioEcho = "AudioEcho" })
local EFFECTS = table.freeze({ [CLASS.AudioFilter] = true, [CLASS.AudioEcho] = true })
local READY = "IsReady"

-- a zone's player as last seen: its asset, TrackStart, length (0 until loaded) and volume
type Seen = { asset: string, start: number, length: number, volume: number }
-- a fade under way
type Running = {
	ghost: AudioPlayer,
	t0: number,
	outSeconds: number,
	inSeconds: number,
	volumeOld: number,
	volumeNew: number,
	ready: RBXScriptConnection?,
}

-- the instances a player's sound ends in: the targets of the wires leaving it, followed through the pads' effects
local function terminals(player: AudioPlayer): { Instance }
	local home = player.Parent
	if home == nil then
		return {}
	end
	local from: { [Instance]: boolean } = { [player] = true }
	local ends: { [Instance]: boolean } = {}
	local grew = true
	while grew do
		grew = false
		for _, w in home:GetChildren() do
			if w:IsA(CLASS.Wire) then
				local wire = w :: Wire
				local source: Instance?, target: Instance? = wire.SourceInstance, wire.TargetInstance
				if source ~= nil and target ~= nil and from[source] == true then
					if EFFECTS[target.ClassName] == true then
						if from[target] ~= true then
							from[target] = true
							grew = true
						end
					else
						ends[target] = true
					end
				end
			end
		end
	end
	local out = {}
	for target in ends do
		table.insert(out, target)
	end
	return out
end

MusicFade.outputs = terminals -- what DecksCheer wires the cheer to: the zone's emitters, as the tail's

function MusicFade.new(config: Instance): Fade
	local seen: { [AudioPlayer]: Seen } = {}
	local running: { [AudioPlayer]: Running } = {}
	local beat: RBXScriptConnection? = nil

	local function finish(player: AudioPlayer)
		local r = running[player]
		if r == nil then
			return
		end
		running[player] = nil
		if r.ready ~= nil then
			r.ready:Disconnect()
		end
		r.ghost:Destroy()
		player.Volume = r.volumeNew
	end

	local function step()
		local now = ListenerClock.now()
		for player, r in table.clone(running) do
			local age = now - r.t0
			local out = Rules.gains(age, r.outSeconds)
			local _, into = Rules.gains(age, r.inSeconds)
			r.ghost.Volume = r.volumeOld * out
			player.Volume = r.volumeNew * into
			if age >= math.max(r.outSeconds, r.inSeconds) then
				finish(player)
			end
		end
		if next(running) == nil and beat ~= nil then
			beat:Disconnect()
			beat = nil
		end
	end

	-- the old track's tail under the new one, from where the shared clock stands in the old track
	local function start(player: AudioPlayer, last: Seen, tail: Rules.Tail, fade: number, now: number)
		local home = player.Parent
		if home == nil then
			return
		end
		local ghost = Instance.new("AudioPlayer")
		ghost.Asset = last.asset
		ghost.Volume = last.volume
		local tailTag = config:GetAttribute(N.Attr.TailTag)
		if type(tailTag) == "string" then
			CollectionService:AddTag(ghost, tailTag)
		end
		ghost.Parent = home
		for _, target in terminals(player) do
			local wire = Instance.new("Wire")
			wire.SourceInstance = ghost
			wire.TargetInstance = target
			wire.Parent = ghost
		end
		local r: Running = {
			ghost = ghost,
			t0 = now,
			outSeconds = tail.remaining,
			inSeconds = fade,
			volumeOld = last.volume,
			volumeNew = player.Volume,
			ready = nil,
		}
		running[player] = r
		player.Volume = 0
		local function launch()
			ghost.TimePosition = math.max(0, ListenerClock.now() - last.start)
			ghost:Play()
		end
		if ghost.IsReady then
			launch()
		else
			r.ready = ghost:GetPropertyChangedSignal(READY):Connect(function()
				if ghost.IsReady and r.ready ~= nil then
					r.ready:Disconnect()
					r.ready = nil
					launch()
				end
			end)
		end
		if beat == nil then
			beat = RunService.Heartbeat:Connect(step)
		end
	end

	local function observe(player: AudioPlayer)
		local last = seen[player]
		local asset = player.Asset
		local trackStart = player:GetAttribute(N.Attr.TrackStart)
		local zone = player:GetAttribute(N.Attr.Zone)
		if player:GetAttribute(N.Attr.PausedAt) ~= nil then
			finish(player)
		end
		local changed = last ~= nil and last.asset ~= asset and asset ~= ""
		if changed and last ~= nil and type(zone) == "string" then
			finish(player)
			local fade = Rules.seconds(config:GetAttribute(N.Prefix.Crossfade .. zone), last.length)
			local tolerance = config:GetAttribute(N.Attr.Tolerance)
			local tail = if type(tolerance) == "number"
				then Rules.tail(last, ListenerClock.now(), fade, tolerance)
				else nil
			if tail ~= nil then
				start(player, last, tail, fade, ListenerClock.now())
			end
		end
		-- remembered: while a fade runs the player's Volume is ours, so the volume kept is the fade's target
		local r = running[player]
		local volume = if r ~= nil then r.volumeNew else player.Volume
		if last ~= nil and not changed then
			last.start = if type(trackStart) == "number" then trackStart else last.start
			last.length = if player.TimeLength > 0 then player.TimeLength else last.length
			last.volume = volume
		else
			seen[player] = {
				asset = asset,
				start = if type(trackStart) == "number" then trackStart else 0,
				length = player.TimeLength,
				volume = volume,
			}
		end
	end

	local function forget(player: AudioPlayer)
		finish(player)
		seen[player] = nil
	end

	return { observe = observe, forget = forget }
end

return table.freeze(MusicFade)
