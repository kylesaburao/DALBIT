--!strict
-- The food loop's word to one player (bug triage 2026-10-31, bug 1, the user: "no silent refusals"): an order or a
-- check the MENU refuses, an order the house can't deliver, and a move that takes their orders along each show the
-- player a short toast, as does a sip or a swig the hand refuses because the glass or bottle is empty (the user, "Keep
-- it, show a hint": the empty one stays in hand and the toast says how to put it back). Pure: the words, the clock and
-- the sending are passed in (Food.server sends through the MOON toast, Kit.Profile.Client.Toast; the offline tests
-- through a stand-in).
--
--   FoodNotice.REASON              the reasons this module names (the MENU's refusals are MenuRules.Reason's and
--                                  MenuData.Reason's): NoKitchen, NotServed, Followed, FoodStays, NotFollowed,
--                                  EmptyGlass, EmptyBottle
--   FoodNotice.FALLBACK            the words' key for a reason with no words of its own (Refused)
--   FoodNotice.forHand(why) -> reason?   the reason to tell for a hand act's refusal (Remotes.HandResult's reason, an
--                                  EatNames.WHY): EmptyGlass for emptyGlass, EmptyBottle for emptyBottle, nil for every
--                                  other refusal (those stay the hand's own sounds)
--   FoodNotice.new(deps) -> Notice
--       deps { words: { [reason]: string } (Kit.Food.Menu.Notice), gap: number (Kit.Food.Menu.NoticeGap: seconds one
--       reason stays quiet for one player after it shows), now: () -> number, send: (player, words) -> boolean (false
--       when it could not be sent), say: (key, why) -> () (a warning, once per key: FoodWire.sayOnce) }
--   notice.tell(player, reason) -> boolean   shows the reason's words (FALLBACK's for a reason with none); false when
--       the same reason showed that player within gap (quiet: the toast is still up) or the send failed (warned)
--   notice.forget(player)                    drops the player's record (leaving)
-- Types: Deps, Notice.
local EatNames = require("./EatNames")

local FoodNotice = {}

FoodNotice.REASON = table.freeze({
	NoKitchen = "NoKitchen", -- no kitchen is running (FoodBus.order is not set)
	NotServed = "NotServed", -- the kitchen took no ticket: the table is at no place the house serves now
	Followed = "Followed", -- the player's drinks went with them to their new table
	FoodStays = "FoodStays", -- some of their order (not a drink) stays where they ordered it
	NotFollowed = "NotFollowed", -- an order that should have followed them could not
	EmptyGlass = "EmptyGlass", -- a sip from a held glass with nothing left in it: it stays in hand
	EmptyBottle = "EmptyBottle", -- a swig or a pour from a held bottle with nothing left in it: it stays in hand
})

FoodNotice.FALLBACK = "Refused"

-- the hand's refusals (EatNames.WHY) the player is told, by the reason told
local HAND: { [string]: string } = table.freeze({
	[EatNames.WHY.emptyGlass] = FoodNotice.REASON.EmptyGlass,
	[EatNames.WHY.emptyBottle] = FoodNotice.REASON.EmptyBottle,
})

function FoodNotice.forHand(why: string): string?
	return HAND[why]
end

export type Deps = {
	words: { [string]: string },
	gap: number,
	now: () -> number,
	send: (player: any, words: string) -> boolean,
	say: (key: string, why: string) -> (),
}

export type Notice = {
	tell: (player: any, reason: string) -> boolean,
	forget: (player: any) -> (),
}

local MODULE = "FoodNotice: "
-- the warnings' keys (FoodWire.sayOnce warns once per key), before the reason
local SAY = table.freeze({ NoWords = "NoWords:", NoSend = "NoSend:" })

function FoodNotice.new(deps: Deps): Notice
	-- player -> reason -> when it last showed
	local shown: { [any]: { [string]: number } } = {}

	local function tell(player: any, reason: string): boolean
		local now = deps.now()
		local mine = shown[player]
		if mine == nil then
			mine = {}
			shown[player] = mine
		end
		local last = mine[reason]
		if last ~= nil and now - last < deps.gap then
			return false
		end
		local words = deps.words[reason]
		if words == nil then
			words = deps.words[FoodNotice.FALLBACK]
			deps.say(SAY.NoWords .. reason, MODULE .. "no words for " .. reason .. ": the player sees the fallback")
		end
		if words == nil then
			deps.say(FoodNotice.FALLBACK, MODULE .. "no fallback words: " .. reason .. " is not shown")
			return false
		end
		if not deps.send(player, words) then
			deps.say(SAY.NoSend .. reason, MODULE .. "the toast could not be sent: " .. reason .. " is not shown")
			return false
		end
		mine[reason] = now
		return true
	end

	local function forget(player: any)
		shown[player] = nil
	end

	return table.freeze({ tell = tell, forget = forget })
end

return table.freeze(FoodNotice)
