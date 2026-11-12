--!strict
-- DeckOnAir: a venue's player DJ deck on air, on the server (brief 61 items 181 and 190): which DalbitMix venue entry a venue's
-- hold follows, and the deck its show is lit from as the club's Playing record, read off the decks' state attributes. Pure Luau,
-- no Roblox API: DalbitMix's functions come in as deps, so the offline test (studio/club/tests/deckonair.luau) drives it;
-- VenueDeckSource is the glue (HANMADANG's VenueHoldWire and ECLIPSE's ClubLifeHold read through it). Owns no module state.
--   DeckOnAir.indexOf(entries, view, show, zone) -> number?
--       the first of entries (DalbitMix's MixVenues entries, as MixVenues.enabled gives them) whose show id is show (when
--       given) or whose zone is zone, view(entry) giving its zone and show id (nil: no show); nil for none. A show venue's
--       entry matches by its show, ECLIPSE's (which has no show) by its zone
--   DeckOnAir.read(attributes, now, deps, warn, label?) -> Playing?
--       attributes: the decks' state Configuration's attributes (nil while it is missing: warned REASON.NoState with label);
--       the deck lit at now (deps.litAt over attributes[deps.names.ShowDeck] and [deps.names.ShowAt]: DalbitMix's
--       MixShowDeck.litAt over MixVenueNames.Attr) as deps.fromState gives it (DalbitMix's DeckPlaying.fromState, lengths
--       from deps.lengthOf), its speed with it; nil with no deck lit, and fromState's reason warned when it gives one
--   DeckOnAir.REASON
-- Types: Playing (ClubLifeMusic.Playing's shape, DalbitMix's DeckPlaying.Playing), Deps, Warn.
-- Mirror of studio/club/DeckOnAir.luau in the project folder.
export type Playing = {
	key: string,
	pos: number,
	now: number,
	paused: boolean,
	length: number,
	start: number,
	nextStart: unknown,
	speed: number?,
}
export type Deps = {
	names: { ShowDeck: string, ShowAt: string },
	litAt: (showDeck: unknown, showAt: unknown, now: number) -> string?,
	fromState: (
		attributes: { [string]: unknown },
		deckId: string,
		now: number,
		lengthOf: (key: string) -> number?
	) -> (Playing?, string?),
	lengthOf: (key: string) -> number?,
}
export type Warn = (reason: string, detail: string?) -> ()

local DeckOnAir = {}

DeckOnAir.REASON = table.freeze({
	NoState = "the decks' state Configuration is missing: no music on air",
})

function DeckOnAir.indexOf<E>(entries: { E }, view: (entry: E) -> (string, string?), show: string?, zone: string): number?
	for i, entry in entries do
		local entryZone, entryShow = view(entry)
		if (show ~= nil and entryShow == show) or entryZone == zone then
			return i
		end
	end
	return nil
end

function DeckOnAir.read(
	attributes: { [string]: unknown }?,
	now: number,
	deps: Deps,
	warn: Warn,
	label: string?
): Playing?
	if attributes == nil then
		warn(DeckOnAir.REASON.NoState, label)
		return nil
	end
	local deck = deps.litAt(attributes[deps.names.ShowDeck], attributes[deps.names.ShowAt], now)
	if deck == nil then
		return nil
	end
	local playing, why = deps.fromState(attributes, deck, now, deps.lengthOf)
	if why ~= nil then
		warn(why, label)
	end
	return playing
end

return table.freeze(DeckOnAir)
