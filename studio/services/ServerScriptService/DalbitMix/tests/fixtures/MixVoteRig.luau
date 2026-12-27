--!strict
-- Offline MixLine venue with an injected shift book and clock. Run from root:
-- luau studio/services/ServerScriptService/DalbitMix/tests/mix_vote_ownership.luau
local MixLineTypes = require("../../MixLineTypes")
local MixLine = require("../../MixLine")
local MixLineNames = require("../../../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLinePanel = require("../../../../ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLineView = require("../../../../ReplicatedStorage/DalbitMix/MixLineView")
local Deck = require("../../../../ReplicatedStorage/DalbitMix/MixNames").Deck
type Seen = {
	strip: MixLineView.Strip?,
	closed: { [number]: string },
	bumps: { MixLineTypes.Source },
	rated: { MixLineTypes.Source },
	renewals: number,
	mine: { [number]: MixLineView.Mine },
	panel: MixLinePanel.Published?,
}
export type Rig = { line: MixLine.MixLine, clock: { now: number }, seen: Seen, locked: { [number]: boolean } }

local JOB = 1
local CHIP = "ChipId"
local function new(
	candidate: MixLineTypes.Candidate?,
	clock: { now: number },
	hooks: MixLineTypes.Hooks?,
	pay: MixLineTypes.Pay?
): Rig
	local seen: Seen = { closed = {}, bumps = {}, rated = {}, renewals = 0, mine = {}, panel = nil }
	local locked: { [number]: boolean } = {}
	local decks: MixLine.Decks = {
		take = function(_self, _owner)
			return true
		end,
		apply = function(_self, _holds) end,
		fadeToHouse = function(_self) end,
		release = function(_self, _endsAt) end,
		endsAt = function(_self, _deckId)
			return nil
		end,
		louder = function(_self)
			return nil
		end,
		heldDeck = function(_self)
			return nil
		end,
		airDeck = function(_self)
			return Deck.A
		end,
		trackOf = function(_self, _deckId)
			return nil
		end,
		destroy = function(_self) end,
	}
	local line = MixLine.new({
		decks = decks,
		candidate = candidate,
		hooks = hooks or {
			seat = function(_id, _chipId, _retireNpc)
				assert(candidate == nil, "legacy seat")
				return true
			end,
			unseat = function(id, _lineWord, outcome)
				assert(candidate == nil, "legacy close")
				seen.closed[id] = outcome
			end,
			job = function(_id)
				return true
			end,
			busy = function(_id)
				return true
			end,
			may = function(id)
				return locked[id] ~= true
			end,
			renew = function(_id)
				seen.renewals += 1
				return true
			end,
		},
		pay = pay or {
			job = function(_id)
				return JOB
			end,
			shift = function(_id)
				return 1
			end,
		},
		outcomes = {
			Completed = MixLineNames.Outcome.Completed,
			Left = MixLineNames.Outcome.Left,
			Forfeit = MixLineNames.Outcome.Forfeit,
		},
		chipId = CHIP,
		lineWord = nil,
		now = function()
			return clock.now
		end,
		nameOf = function(id)
			return "P" .. id
		end,
		bump = function(_id, _stat, source)
			table.insert(seen.bumps, source)
			return true
		end,
		setRated = function(_id, _word, source)
			table.insert(seen.rated, source)
		end,
		crowd = function(_rating) end,
		distanceToSpot = function(_id)
			return nil
		end,
		publish = function(strip, mine, panel)
			seen.strip = strip
			seen.mine, seen.panel = mine, panel
		end,
		say = function(_reason, _message) end,
	})
	return { line = line, clock = clock, seen = seen, locked = locked }
end

return table.freeze({ new = new, chipId = CHIP, job = JOB })
