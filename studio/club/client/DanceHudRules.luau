--!strict
-- The DANCE HUD's rules (DanceHud): pure Luau on plain values, so DanceHudLook and DanceHudDance decide with them and the
-- offline test (studio/club/tests/dancehud.luau) drives them.
--
--   DanceHudRules.ChipState.<s>  a chip's states, named as the shared HudNames.State's keys: Rest, Lit, Unavailable
--   DanceHudRules.chipState(active, ready) -> ChipState
--       a chip's state (the look takes HudNames.State's of that name): Unavailable when not ready (a shop dance the
--       player may not use, RANDOM with nothing to pick, THROW in its cooldown), else Lit while active (the playing
--       dance, random mode on), else Rest; a chip is filled with the accent exactly while Lit
--   DanceHudRules.randomPool(slices) -> { Slice }   the dances random mode draws from: every solo anim dance (the pair
--                                                   needs a partner)
--   DanceHudRules.choices(pool, playable) -> { Slice }   those of the pool the player may play
--   DanceHudRules.others(choices, playing) -> { Slice }  the choices other than the dance playing
--   DanceHudRules.tabOf(tabs, playing) -> number?   the tab holding the dance playing (nil when none plays or no tab
--                                                   holds it)
--   DanceHudRules.nameOf(slice, mirror) -> string?  the name a slice's dance plays under (DancePlay's): the pair's
--                                                   partner half when mirror, an anim dance's key, or a default
--                                                   dance's emote
--   DanceHudRules.canDance(health, seated) -> boolean   a dance may start now: a character's Humanoid is there (health
--                                                   not nil), alive (health above 0) and not seated
--   DanceHudRules.isActive(panelOpen, dancing, sticksOn) -> boolean   the disc is lit: its panel open, a dance playing
--                                                   or glowsticks on
--   DanceHudRules.switchFix(shown, real) -> boolean?   the value a switch is set back to when it differs from the real
--                                                   state; nil when they match
--   DanceHudRules.breathLevel(glowMin, swell) -> number?   the disc's breath (EdgeDisc.level) with the club's swell,
--                                                   as the halo's glow: the halo's own GlowMin at no swell, 1 at full
--                                                   swell, held to 0..1; nil (no breath) while either is unknown
--   DanceHudRules.showThrow(inVenue, sticksOn) -> boolean   the THROW pill shows: in a show venue with glowsticks on
--       (DanceHudLook passes DanceVenueHere being set: the server's ClubThrow takes throws in any show venue)
--   DanceHudRules.venueRig(rigs, id, venueOf) -> rig?   the first of rigs whose venue (venueOf(rig)) is id: the rig
--       the disc breathes with in a venue other than ECLIPSE; nil with none streamed in
--   DanceHudRules.venueAttributes(showVenues, venue) -> { [name]: boolean }
--       each Kit.ShowVenues entry's Names.InVenue, true for the entry whose key is venue (nil: outside them all)
--   DanceHudRules.throwReady(lastPress, now, gap) -> boolean   the THROW pill is ready (display only; the server keeps
--                                                   the real gap): never pressed, or gap seconds or more since; ready
--                                                   when the gap is unknown (nil)
--   DanceHudRules.timesText(value, decimals, suffix) -> string   a slider's readout or rail label: the value to
--                                                   `decimals` places at most, trailing zeros and a bare point dropped,
--                                                   then suffix ("0X", "0.8X", "1X", "1.5X")
--   DanceHudRules.percentText(value, suffix) -> string   the shake slider's readout: the value as a whole percent of
--                                                   the tuned shake (1 is 100), then suffix ("0%", "40%", "200%")
--   DanceHudRules.spans(slice, playable) -> boolean  a dance's chip spans the grid's row: a shop dance the player may
--                                                   not use (its name, lock and price on one row)
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudRules. Mirror of studio/club/client/DanceHudRules.luau in the
-- project folder.
local DanceHudRules = {}

-- A dance on the panel: an entry of Kit.Emotes.List as Emotes.server publishes it (EmotePages' slice).
export type Slice = {
	name: string,
	group: string?,
	key: string?, -- an anim dance's key
	emote: string?, -- a default dance's emote (a StringValue in the Animate script)
	id: number?, -- an anim dance's uploaded id
	pair: string?, -- the pair entry's partner half's key
	pairId: number?, -- the partner half's uploaded id
	dance: boolean, -- an anim dance on a DANCE tab, the one the server is told of
	loop: boolean,
	item: string?, -- a shop dance's catalogue item
	price: number?, -- a shop dance's price
}
export type Tab = { group: { key: string, name: string }, slices: { Slice } }
-- a chip's state, by the shared HudChips states' names (HudNames.State's keys)
export type ChipState = "Rest" | "Lit" | "Unavailable"
DanceHudRules.ChipState = table.freeze({
	Rest = "Rest" :: ChipState,
	Lit = "Lit" :: ChipState,
	Unavailable = "Unavailable" :: ChipState,
})

function DanceHudRules.chipState(active: boolean, ready: boolean): ChipState
	local states = DanceHudRules.ChipState
	return if not ready then states.Unavailable elseif active then states.Lit else states.Rest
end

function DanceHudRules.randomPool(slices: { Slice }): { Slice }
	local pool = {}
	for _, slice in slices do
		if slice.dance == true and slice.pair == nil then
			table.insert(pool, slice)
		end
	end
	return pool
end

function DanceHudRules.choices(pool: { Slice }, playable: (Slice) -> boolean): { Slice }
	local out = {}
	for _, slice in pool do
		if playable(slice) then
			table.insert(out, slice)
		end
	end
	return out
end

function DanceHudRules.others(choices: { Slice }, playing: Slice?): { Slice }
	local out = {}
	for _, slice in choices do
		if slice ~= playing then
			table.insert(out, slice)
		end
	end
	return out
end

function DanceHudRules.tabOf(tabs: { Tab }, playing: Slice?): number?
	if playing == nil then
		return nil
	end
	local found = nil
	for i, tab in tabs do
		if table.find(tab.slices, playing) ~= nil then
			found = i
		end
	end
	return found
end

function DanceHudRules.nameOf(slice: Slice, mirror: boolean): string?
	return if mirror then slice.pair elseif slice.key ~= nil then slice.key else slice.emote
end

function DanceHudRules.canDance(health: number?, seated: boolean): boolean
	return health ~= nil and health > 0 and not seated
end

function DanceHudRules.isActive(panelOpen: boolean, dancing: boolean, sticksOn: boolean): boolean
	return panelOpen or dancing or sticksOn
end

function DanceHudRules.switchFix(shown: boolean, real: boolean): boolean?
	return if shown ~= real then real else nil
end

function DanceHudRules.venueRig<R>(rigs: { R }, id: string, venueOf: (rig: R) -> unknown): R?
	for _, rig in rigs do
		if venueOf(rig) == id then
			return rig
		end
	end
	return nil
end

function DanceHudRules.breathLevel(glowMin: number?, swell: number?): number?
	if glowMin == nil or swell == nil then
		return nil
	end
	return math.clamp(glowMin + (1 - glowMin) * swell, 0, 1)
end

function DanceHudRules.showThrow(inVenue: boolean, sticksOn: boolean): boolean
	return inVenue and sticksOn
end

-- the part of a Kit.ShowVenues entry venueAttributes reads
export type VenueEntry = { Names: { InVenue: string? }? }

function DanceHudRules.venueAttributes(showVenues: { [string]: VenueEntry }, venue: string?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for id, entry in showVenues do
		local names = entry.Names
		local name = if names ~= nil then names.InVenue else nil
		if name ~= nil then
			out[name] = id == venue
		end
	end
	return out
end

function DanceHudRules.throwReady(lastPress: number?, now: number, gap: number?): boolean
	return lastPress == nil or gap == nil or now - lastPress >= gap
end

function DanceHudRules.timesText(value: number, decimals: number, suffix: string): string
	local text = string.format("%." .. tostring(decimals) .. "f", value)
	if string.find(text, ".", 1, true) ~= nil then
		text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
	end
	if text == "-0" then
		text = "0" -- a value a hair under zero rounds to no sign
	end
	return text .. suffix
end

-- a value of 1 is a hundred percent: the unit's definition, not a tunable
local PERCENT = 100

function DanceHudRules.percentText(value: number, suffix: string): string
	return DanceHudRules.timesText(value * PERCENT, 0, suffix)
end

function DanceHudRules.spans(slice: Slice, playable: boolean): boolean
	return slice.item ~= nil and not playable
end

return table.freeze(DanceHudRules)
