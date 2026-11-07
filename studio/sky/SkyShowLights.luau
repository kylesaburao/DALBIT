--!strict
-- The show venues' LIGHTS and LASERS requests (brief 54 item 2; README section 15): a staff request's target for each,
-- taking the venue the STAFF panel's VENUE chips chose. A request's value is a word alone ("Strobe", the venue the
-- player stands in, as /lights and an older client send it) or the venue's id and the word, `separator` apart
-- ("hanmadang Strobe", VenueCrowdRules.value's shape), the id one of `ids` (Kit.ShowVenues' ids) and the word one of
-- `words` (ClubLightsNames.KINDS, or Laser.LEVELS); anything else is refused (nil). Pure Luau on plain values, no Roblox
-- API: ServerScriptService.DalbitSky.Sky hands each target the call that applies it (ClubLights.request or laser, with
-- ClubLights.venueOf(player) where the value names no venue), and the offline test (studio/sky/tests/showlights.luau)
-- drives it. Nothing the client sends is trusted: the id is checked here, and the venue's Configuration by ClubLights.
--   SkyShowLights.target(words, ids, own, separator, apply) -> Target
--     own: the words that run on their own channel (LIGHTS' FOG BLAST and CONFETTI), each their own control; the other
--     words share one. A press's control is its venue's id with its own-channel word, so one venue's press never waits
--     on another's; a value with neither keeps the request's one control (nil). apply(word, venueId?, player) applies a
--     value read; venueId nil where the value names none.
--   SkyShowLights.read(value, words, ids, separator) -> (string?, string?)   a value's word and venue id (nil, nil when
--     it is no request; the word and nil for a word alone)
-- Types: Target<P> (the shape of Sky's request targets, P the requesting player).
-- ModuleScript at ServerScriptService.DalbitSky.SkyShowLights. Mirror of studio/sky/SkyShowLights.luau in the project
-- folder.
local StaffRules = require("./StaffRules")

local SkyShowLights = {}

-- a staff request's target, as ServerScriptService.DalbitSky.Sky reads it (P: the requesting player, Sky's Player)
export type Target<P> = {
	ok: (string) -> string?,
	chat: (string) -> string?,
	set: (string, P) -> (),
	control: ((string) -> string?)?,
}

function SkyShowLights.read(value: string, words: { string }, ids: { string }, separator: string): (string?, string?)
	local alone = StaffRules.cue(words, value)
	if alone ~= nil then
		return alone, nil
	end
	local id, word = StaffRules.venue(value, ids, words, separator)
	if id == nil or word == nil then
		return nil, nil
	end
	return word, id
end

function SkyShowLights.target<P>(
	words: { string },
	ids: { string },
	own: { string },
	separator: string,
	apply: (word: string, venueId: string?, player: P) -> ()
): Target<P>
	local function ok(value: string): string?
		return if SkyShowLights.read(value, words, ids, separator) ~= nil then value else nil
	end
	return {
		ok = ok,
		-- a chat command names a word only: the venue the player stands in
		chat = function(rest: string): string?
			return StaffRules.word(words, rest)
		end,
		control = function(value: string): string?
			local word, id = SkyShowLights.read(value, words, ids, separator)
			local parts: { string } = {}
			if id ~= nil then
				table.insert(parts, id)
			end
			if word ~= nil and table.find(own, word) ~= nil then
				table.insert(parts, word)
			end
			return if #parts > 0 then table.concat(parts, separator) else nil
		end,
		set = function(value: string, player: P)
			local word, id = SkyShowLights.read(value, words, ids, separator)
			if word ~= nil then
				apply(word, id, player)
			end
		end,
	}
end

return table.freeze(SkyShowLights)
