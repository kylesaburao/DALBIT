--!strict
-- ECLIPSE's line hold, on the server (brief 61 items 146.3 and 190): whether the club's music zone is handed to a player DJ's
-- decks, and the deck on air while it is. Thin glue: read live at each call (DalbitSound's SoundSync and DalbitMix's decks'
-- state), so it keeps no state; ClubLifeAside holds the rules. State in the venue's ClubLifeState, S first in every call.
--   ClubLifeHold.handed(S) -> boolean
--       -- the venue has a player DJ entry (VenueDeckSource.entryOf by its id and zone: ECLIPSE's MixVenues entry, built
--       -- disabled, so false until it is on) and ReplicatedStorage.SoundSync's Handed_<zone> (DalbitSound's
--       -- SoundNames.Prefix.Handed) is true
--   ClubLifeHold.source(S) -> Playing?
--       -- the deck on air (VenueDeckSource.read: its key, place, speed), nil without an entry or a lit deck; each reason
--       -- warned once per venue (S.warned)
--   ClubLifeHold.onAir(S) -> (boolean, string?, number?, number?)
--       -- ClubDance's Options.onAir: while handed, true and the deck on air's key, seconds and speed (nil while none is
--       -- lit); else false
--   ClubLifeHold.start(S, changed)
--       -- ClubLifeVenues.run's: with an entry, waits for SoundSync (VenueDeckSource.SyncWaitSeconds; none: warned, no
--       -- hold) on a thread of its own and calls changed() on each change of the hand, so the booth hands over at once
--       -- (item 190.2); the connection is in S.connections. Without an entry, nothing
-- Mirror of studio/club/ClubLifeHold.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require("./ClubLifeRules")
local State = require("./ClubLifeState")
local VenueDeckSource = require("./VenueDeckSource")
local MixVenues = require(ReplicatedStorage.DalbitMix.MixVenues)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)

type S = State.State
export type Playing = VenueDeckSource.Playing

local MODULE = "ClubLifeHold"
local REASON = table.freeze({
	NoSync = "no SoundSync: the club never holds for a player DJ",
})

local ClubLifeHold = {}

local function entryOf(S: S): MixVenues.Entry?
	return VenueDeckSource.entryOf(S.venue.id, S.venue.zone)
end

local function handedName(entry: MixVenues.Entry): string
	return SoundNames.Prefix.Handed .. entry.zone
end

-- each reason once per venue
local function warnOnce(S: S): VenueDeckSource.Warn
	return function(reason: string, detail: string?)
		if Rules.firstTime(S.warned, MODULE .. reason) then
			warn(MODULE .. ": " .. reason .. (if detail ~= nil then " (" .. detail .. ")" else ""))
		end
	end
end

function ClubLifeHold.handed(S: S): boolean
	local entry = entryOf(S)
	if entry == nil then
		return false
	end
	local sync = ReplicatedStorage:FindFirstChild(SoundNames.Inst.SoundSync)
	return sync ~= nil and sync:GetAttribute(handedName(entry)) == true
end

function ClubLifeHold.source(S: S): Playing?
	local entry = entryOf(S)
	if entry == nil then
		return nil
	end
	return VenueDeckSource.read(entry, warnOnce(S))
end

function ClubLifeHold.onAir(S: S): (boolean, string?, number?, number?)
	if not ClubLifeHold.handed(S) then
		return false, nil, nil, nil
	end
	local p = ClubLifeHold.source(S)
	if p == nil then
		return true, nil, nil, nil
	end
	return true, p.key, p.pos, p.speed
end

local function listen(S: S, entry: MixVenues.Entry, changed: () -> ())
	local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync, VenueDeckSource.SyncWaitSeconds)
	if sync == nil then
		warnOnce(S)(REASON.NoSync, entry.zone)
		return
	end
	table.insert(S.connections, sync:GetAttributeChangedSignal(handedName(entry)):Connect(changed))
end

function ClubLifeHold.start(S: S, changed: () -> ())
	local entry = entryOf(S)
	if entry ~= nil then
		task.spawn(listen, S, entry, changed)
	end
end

return table.freeze(ClubLifeHold)
