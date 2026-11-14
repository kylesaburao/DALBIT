--!strict
-- MixScrubPredict: how the DJ's own scrub and everyone else's meet, pure (values passed in, no Roblox API); requires
-- MixConfig and MixNames (brief 61 items 205 to 208). The DJ's client plays a scrub at once: MixLocal replays its ScrubHold,
-- Scrub and ScrubRelease over the published state through DeckMath.reanchor, so the merged deck is the prediction, and a
-- listener's client reads the published deck. This module decides what each does with the difference.
--   MixScrubPredict.reconcile(predicted, published, tolerance?) -> (number, boolean)   the position the DJ's client keeps and
--                                                           whether it snapped: the predicted one while it is within
--                                                           tolerance (default MixConfig.Scrub.ToleranceSeconds) of the
--                                                           published one, else the published one (true)
--   MixScrubPredict.follow(shown, published, dt) -> number  a listener's shown position after dt seconds: it closes
--                                                           MixConfig.Scrub.FollowPerSecond x dt of its gap to the published
--                                                           position, and a gap over MixConfig.Scrub.JumpSeconds snaps at once
--   MixScrubPredict.advance(last, serial) -> (number, boolean)   one deck's scrub events as a client sees them: the highest serial
--                                                           seen so far and whether `serial` is a new event to play. The first
--                                                           reading (last nil) plays nothing, so joining mid-scrub is silent, and
--                                                           the DJ's predicted event and the published one share a serial, so
--                                                           an event plays once on any client
--   MixScrubPredict.shot(kind, scrub?) -> Shot?              the one-shot for an event kind (scrub: a config table, default MixConfig.Scrub): its asset id and volume
--                                                           (MixConfig.Scrub: the id, OneShotVolume, and ChopVolumeShare for
--                                                           a Chop); nil for None, for a kind with no asset id yet and for
--                                                           an unknown kind, so no sound is no error
-- Types: Shot. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_scrub_predict.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")

local Kind = MixNames.ScrubKind

export type Shot = { assetId: number, volume: number }

local MixScrubPredict = {}

function MixScrubPredict.reconcile(predicted: number, published: number, tolerance: number?): (number, boolean)
	local within = tolerance or MixConfig.Scrub.ToleranceSeconds
	if math.abs(predicted - published) <= within then
		return predicted, false
	end
	return published, true
end

function MixScrubPredict.follow(shown: number, published: number, dt: number): number
	local gap = published - shown
	if math.abs(gap) > MixConfig.Scrub.JumpSeconds then
		return published
	end
	return shown + gap * math.clamp(MixConfig.Scrub.FollowPerSecond * dt, 0, 1)
end

function MixScrubPredict.advance(last: number?, serial: number): (number, boolean)
	if last == nil then
		return serial, false
	end
	return math.max(last, serial), serial > last
end

function MixScrubPredict.shot(kind: string, scrubConfig: MixConfig.ScrubConfig?): Shot?
	local scrub = scrubConfig or MixConfig.Scrub
	if kind == Kind.Backspin and scrub.BackspinAssetId ~= nil then
		return { assetId = scrub.BackspinAssetId, volume = scrub.OneShotVolume }
	elseif kind == Kind.Chop and scrub.ChopAssetId ~= nil then
		return { assetId = scrub.ChopAssetId, volume = scrub.OneShotVolume * scrub.ChopVolumeShare }
	end
	return nil
end

return table.freeze(MixScrubPredict)
