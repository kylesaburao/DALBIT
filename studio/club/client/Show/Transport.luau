--!strict
-- Transport: song position from the authoritative transport (brief 41 item 2), a port of the archive's psc/clock.py
-- Transport. A snapshot anchors song time to server time: songAnchor + (serverTime - serverAnchor) * rate, or
-- songAnchor while paused (ShowTypes.TransportSnapshot). A snapshot is valid when both anchors and the rate are finite,
-- the rate is positive, and the epoch and revision are whole numbers >= 0. Musical beats stay musical (I04): the
-- beat at a server time comes from the track's BeatMap at the song position, and nothing here changes the tempo or
-- the beat numbering. A rate scales song time, so it changes the heard tempo with it. Pure Luau: no Roblox API, no
-- Kit.
--
--   Transport.validate(snapshot: TransportSnapshot) -> Outcome<TransportSnapshot>
--       the snapshot itself, or Reason.InvalidInput
--   Transport.position(snapshot: TransportSnapshot, serverTime: number) -> number?
--       the song position at a server time; nil when the snapshot is invalid or serverTime is non-finite
--   Transport.beatAt(snapshot: TransportSnapshot, map: BeatMap, serverTime: number) -> number?
--       the beat at a server time (BeatMap.beatAt at the position); nil as position
-- position and beatAt check the snapshot on every call and allocate nothing, so they are safe per frame.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Transport. Mirror of studio/club/client/Show/Transport.luau.
local BeatMap = require("./BeatMap")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type TransportSnapshot = ShowTypes.TransportSnapshot
type BeatMap = BeatMap.BeatMap

local Transport = {}

local function isCount(x: number): boolean
	return BeatMap.isFinite(x) and x >= 0 and math.floor(x) == x
end

local function isValid(snapshot: TransportSnapshot): boolean
	return BeatMap.isFinite(snapshot.serverAnchor)
		and BeatMap.isFinite(snapshot.songAnchor)
		and BeatMap.isFinite(snapshot.rate)
		and snapshot.rate > 0
		and isCount(snapshot.epoch)
		and isCount(snapshot.revision)
end

function Transport.validate(snapshot: TransportSnapshot): Outcome<TransportSnapshot>
	if not isValid(snapshot) then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	return { ok = true, value = snapshot }
end

function Transport.position(snapshot: TransportSnapshot, serverTime: number): number?
	if not BeatMap.isFinite(serverTime) or not isValid(snapshot) then
		return nil
	end
	if snapshot.paused then
		return snapshot.songAnchor
	end
	return snapshot.songAnchor + (serverTime - snapshot.serverAnchor) * snapshot.rate
end

function Transport.beatAt(snapshot: TransportSnapshot, map: BeatMap, serverTime: number): number?
	local position = Transport.position(snapshot, serverTime)
	if position == nil then
		return nil
	end
	return BeatMap.beatAt(map, position)
end

return table.freeze(Transport)
