--!strict
-- MixScrubShot: one deck's scrub one-shot on this client (brief 61 items 206 and 208): an AudioPlayer wired into the deck's
-- channel fader, so the backspin or chop passes the channel fader, the crossfader and the hall outputs as the deck does. MixEngine
-- owns one per deck chain and feeds it each deck's merged scrub serial; the rules are MixScrubPredict's.
--   MixScrubShot.attach(parent, channel) -> Shot   builds the player under `parent` wired to `channel` (an AudioFader)
--   MixScrubShot.step(shot, serial, kind)          reads the deck's scrub serial: plays the event's one-shot when `serial` is new
--                                                  (MixScrubPredict.advance); nothing for a kind with no asset id
-- Types: Shot. ModuleScript at ReplicatedStorage.DalbitPlayer.MixScrubShot. Tested through MixScrubPredict.
local MixScrubPredict = require("../DalbitMix/MixScrubPredict")

local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
local NAME = "ScrubShot"

export type Shot = { player: AudioPlayer, last: number? }

local MixScrubShot = {}

function MixScrubShot.attach(parent: Instance, channel: AudioFader): Shot
	local player = Instance.new("AudioPlayer")
	player.Name = NAME
	player.Looping = false
	player.Parent = parent
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = channel
	wire.Parent = channel
	return { player = player, last = nil }
end

function MixScrubShot.step(shot: Shot, serial: number, kind: string)
	local last, fresh = MixScrubPredict.advance(shot.last, serial)
	shot.last = last
	if not fresh then
		return
	end
	local one = MixScrubPredict.shot(kind)
	if one == nil then
		return
	end
	shot.player.Asset = ASSET_URI .. one.assetId
	shot.player.Volume = one.volume
	shot.player.TimePosition = 0
	shot.player:Play()
end

return table.freeze(MixScrubShot)
