--!strict
-- A show venue's mix state for DjGear (VenueStage's contract): DjOnAir and DjMixEnd on the venue's Configuration, set on
-- the music tick by DjMix over its own cue clock and ClubLifeMusic.swapAt, as ClubLifeMusic's drop tick does for ECLIPSE; the
-- mix's end at the playing's speed (a player DJ's deck on air: VenueDance.onAir; the house's: 1). While a player holds the
-- decks (st.held) a backward move by the same key is no new track (DjOnAirChange) and the mix's end is published once per
-- track (DjMix.step's handed).
--
--   VenueStageMix.start(st): the mix published while the stage runs (its listener's removal on st.stops); with no
--       Configuration, warned, no mix state, so the headliner's mix never reads a player
-- No module state.
local D = require("./ClubLifeDeps")
local DjMix = require("./DjMix")
local DjOnAirChange = require("./DjOnAirChange")
local Music = require("./ClubLifeMusic")
local Parts = require("./VenueStageParts")

local C = D.Kit.ClubLife
local REASON = Parts.REASON

-- the mix's cue clock counts tracks alone
local NO_CUES: D.Cues = table.freeze({})

local VenueStageMix = {}

-- the mix's state on the venue's Configuration, on the music tick; warned with no Configuration
function VenueStageMix.start(st: Parts.Stage)
	local config = st.config
	if config == nil then
		st.warn(REASON.NoMix, st.entry.Id)
		return
	end
	local client = C.Client
	local mix = DjMix.new({
		players = Music.PLAYERS,
		onAir = Music.PLAYERS[1],
		names = { OnAir = client.DjOnAir, MixEnd = client.DjMixEnd },
		set = function(name: string, value: string | number)
			config:SetAttribute(name, value)
		end,
	})
	local venue: Music.MixVenue = { config = config, beatSource = st.dance.source, cues = {}, warned = {} }
	local clock = D.CueClock.new()
	table.insert(
		st.stops,
		Parts.subscribe(st.dance.onPlaying)(function(p: Music.Playing)
			local last, handed = clock.track, st.held
			local _, change = D.CueClock.step(clock, p.key, p.pos, p.now, p.paused, NO_CUES, client.SeekJump)
			if DjMix.step(mix, DjOnAirChange.of(change, last, p.key, handed), p.start, p.paused, handed) then
				local _, mixEnd = Music.swapAt(venue, p)
				DjMix.publishEnd(mix, p.start, mixEnd, p.speed)
			end
		end)
	)
end

return table.freeze(VenueStageMix)
