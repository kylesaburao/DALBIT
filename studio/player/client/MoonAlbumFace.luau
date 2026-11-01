--!strict
-- The MOON panel's ALBUM cards and HOLD as data (brief 36 panel 08; README section 30): pure Luau on MoonRules' cards,
-- so MoonAlbumTab draws from it and the offline tests (studio/player/tests/moon_album.luau) drive it. `T` is
-- Kit.MoonPanel, read by name (its words).
--   MoonAlbumFace.face(card, flipped, T) -> Face
--       a card as drawn: Missing (not collected: no glass, the Unavailable state, its Missing glyph large in
--       Disabled), Front (collected, face up: the glass, the Rest state, the star mark, its name over its group) or
--       Back (a flipped collected card: the glass, the Lit state's full ring, the crescent over Collected and its day)
--   MoonAlbumFace.picked(sections, id) -> Card?
--       the tapped card `id` (MoonHudState's pickedCard) among the album's collected cards; nil when none
--   MoonAlbumFace.hold(picked) -> HudNames.State
--       HOLD's state: Unavailable with no collected card tapped, Lit while the tapped card is in hand, else Rest
--   MoonAlbumFace.living(card, flipped, pickedId, known) -> Living?
--       a collected card's living photocard (LivingCard, the user's answers 7 and 15): { back, live }, its painted back
--       shown while flipped (else its front) and live (the person moves) for the tapped card alone; nil for a missing
--       card or a star LivingCard doesn't know (`known` false), which keep the face's words
--   MoonAlbumFace.kept(sections, known) -> { [string]: true }
--       the star ids whose living cards the album keeps: its collected cards whose star is in `known` (Kit.Celeb.Stars)
--   MoonAlbumFace.dropped(cached, kept) -> { string }
--       the ids in `cached` (the album's living cards by star id) no longer kept, sorted
-- A card's and HOLD's states are HudNames.State's. Names (frozen): MoonAlbumFace.Kind (Missing, Front, Back) and the
-- HudText text role names a face uses (.Role), written here so the module stays free of the Roblox API.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumFace. Mirror of studio/player/client/MoonAlbumFace.luau in
-- the project folder.
local HudNames = require("./HudNames")
local MoonRules = require("./MoonRules")

local MoonAlbumFace = {}

MoonAlbumFace.Kind = table.freeze({ Missing = "Missing", Front = "Front", Back = "Back" })
-- HudText.Role's names
MoonAlbumFace.Role = table.freeze({ Primary = "Primary", Secondary = "Secondary", Disabled = "Disabled" })

export type Words = { [string]: any }
export type Card = MoonRules.Card
-- one line of a card's words: its role, and `large` for the missing card's one glyph
export type Line = { words: string, role: string, large: boolean }
-- a collected card's living photocard: the side shown and whether the person moves
export type Living = { back: boolean, live: boolean }
export type Face = {
	kind: string,
	state: HudNames.State, -- its ring's strength
	glass: boolean, -- the card's glass fill (a missing card is its ring alone)
	star: boolean, -- the star mark at its top right
	crescent: boolean, -- the crescent over its words
	lines: { Line },
}

local KIND, ROLE, STATE = MoonAlbumFace.Kind, MoonAlbumFace.Role, HudNames.State

local function line(words: string, role: string): Line
	return { words = words, role = role, large = false }
end

function MoonAlbumFace.face(card: Card, flipped: boolean, T: Words): Face
	if not card.collected then
		return {
			kind = KIND.Missing,
			state = STATE.Unavailable,
			glass = false,
			star = false,
			crescent = false,
			lines = { { words = T.Missing, role = ROLE.Disabled, large = true } },
		}
	end
	local lines: { Line } = {}
	if flipped then
		table.insert(lines, line(T.Collected, ROLE.Primary))
		if card.date ~= nil then
			table.insert(lines, line(card.date, ROLE.Secondary))
		end
		return { kind = KIND.Back, state = STATE.Lit, glass = true, star = false, crescent = true, lines = lines }
	end
	table.insert(lines, line(card.name, ROLE.Primary))
	if card.group ~= nil then
		table.insert(lines, line(card.group, ROLE.Secondary))
	end
	return { kind = KIND.Front, state = STATE.Rest, glass = true, star = true, crescent = false, lines = lines }
end

function MoonAlbumFace.picked(sections: { MoonRules.AlbumSection }, id: string?): Card?
	if id == nil then
		return nil
	end
	for _, s in sections do
		for _, c in s.cards do
			if c.id == id and c.collected then
				return c
			end
		end
	end
	return nil
end

function MoonAlbumFace.hold(picked: Card?): HudNames.State
	if picked == nil then
		return STATE.Unavailable
	end
	return if picked.held then STATE.Lit else STATE.Rest
end

function MoonAlbumFace.living(card: Card, flipped: boolean, pickedId: string?, known: boolean): Living?
	if not card.collected or not known then
		return nil
	end
	return { back = flipped, live = card.id == pickedId }
end

function MoonAlbumFace.kept(sections: { MoonRules.AlbumSection }, known: { [string]: any }): { [string]: true }
	local ids: { [string]: true } = {}
	for _, s in sections do
		for _, c in s.cards do
			if c.collected and known[c.id] ~= nil then
				ids[c.id] = true
			end
		end
	end
	return ids
end

function MoonAlbumFace.dropped<V>(cached: { [string]: V }, kept: { [string]: true }): { string }
	local ids: { string } = {}
	for id in cached do
		if kept[id] == nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

return table.freeze(MoonAlbumFace)
