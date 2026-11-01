--!strict
-- The DANCE HUD's rules (DanceHud): pure Luau on plain values, so DanceHudLook and DanceHudDance decide with them and the
-- offline test (studio/club/tests/dancehud.luau) drives them.
--
--   DanceHudRules.pillLook(active, ready, roles, alphas) -> Look
--       a pill's look: active (the accent ring at full, its fill at ActiveFillTransparency, its words Primary), resting
--       (the LED hairline at HairlineTransparency, no fill, Secondary) or unavailable (the hairline at
--       DisabledTransparency, no fill, Disabled); `roles` names the three text roles, `alphas` the transparencies
--   DanceHudRules.randomPool(slices) -> { Slice }   the dances random mode draws from: every solo anim dance (the pair
--                                                   needs a partner)
--   DanceHudRules.choices(pool, playable) -> { Slice }   those of the pool the player may play
--   DanceHudRules.others(choices, playing) -> { Slice }  the choices other than the dance playing
--   DanceHudRules.tabOf(tabs, playing) -> number?   the tab holding the dance playing (nil when none plays or no tab
--                                                   holds it)
--   DanceHudRules.nameOf(slice, mirror) -> string?  the name a slice's dance plays under (DancePlay's): the pair's
--                                                   partner half when mirror, an anim dance's key, or a default
--                                                   dance's emote
--   DanceHudRules.isActive(panelOpen, dancing, sticksOn) -> boolean   the disc is lit: its panel open, a dance playing
--                                                   or glowsticks on
--   DanceHudRules.showThrow(inClub, sticksOn) -> boolean   the THROW pill shows: in the club with glowsticks on
--   DanceHudRules.throwReady(lastPress, now, gap) -> boolean   the THROW pill is ready (display only; the server keeps
--                                                   the real gap): never pressed, or gap seconds or more since; ready
--                                                   when the gap is unknown (nil)
--   DanceHudRules.breathAlpha(glowMin, swell) -> number   the lit rim's transparency with the club's swell: the halo's
--                                                   GlowMin of full at no swell, full at full swell; full (0) while
--                                                   either is unknown
--   DanceHudRules.timesText(value, decimals, suffix) -> string   a slider's readout or rail label: the value to
--                                                   `decimals` places at most, trailing zeros and a bare point dropped,
--                                                   then suffix ("0X", "0.8X", "1X", "1.5X")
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
export type Roles = { Primary: string, Secondary: string, Disabled: string }
export type Alphas = { hairline: number, disabled: number, activeFill: number }
export type Look = { lit: boolean, ringAlpha: number, fillAlpha: number, role: string }

function DanceHudRules.pillLook(active: boolean, ready: boolean, roles: Roles, alphas: Alphas): Look
	local ringAlpha = if active then 0 elseif ready then alphas.hairline else alphas.disabled
	local role = if not ready then roles.Disabled elseif active then roles.Primary else roles.Secondary
	return {
		lit = active,
		ringAlpha = ringAlpha,
		fillAlpha = if active then alphas.activeFill else 1,
		role = role,
	}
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

function DanceHudRules.isActive(panelOpen: boolean, dancing: boolean, sticksOn: boolean): boolean
	return panelOpen or dancing or sticksOn
end

function DanceHudRules.showThrow(inClub: boolean, sticksOn: boolean): boolean
	return inClub and sticksOn
end

function DanceHudRules.throwReady(lastPress: number?, now: number, gap: number?): boolean
	return lastPress == nil or gap == nil or now - lastPress >= gap
end

function DanceHudRules.breathAlpha(glowMin: number?, swell: number?): number
	if glowMin ~= nil and swell ~= nil then
		return (1 - glowMin) * (1 - swell)
	end
	return 0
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

function DanceHudRules.spans(slice: Slice, playable: boolean): boolean
	return slice.item ~= nil and not playable
end

return table.freeze(DanceHudRules)
