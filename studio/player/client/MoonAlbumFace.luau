--!strict
-- The MOON panel's ALBUM cards and HOLD as data (brief 36 panel 08; README section 30): pure Luau on MoonRules' cards,
-- so MoonAlbumTab draws from it and the offline tests (studio/player/tests/moon_album.luau) drive it. `T` is
-- Kit.MoonPanel, read by name (its words).
--   MoonAlbumFace.face(card, flipped, T) -> Face
--       a card as drawn: Missing (not collected: no glass, the Disabled ring, its Missing glyph large in Disabled),
--       Front (collected, face up: the glass, the resting ring, the star mark, its name over its group) or Back (a
--       flipped collected card: the glass, the full Lit ring, the crescent over Collected and its day)
--   MoonAlbumFace.picked(sections, id) -> Card?
--       the tapped card `id` (MoonHudState's pickedCard) among the album's collected cards; nil when none
--   MoonAlbumFace.hold(picked) -> Hold
--       HOLD's state: Unavailable with no collected card tapped, Lit while the tapped card is in hand, else Rest
-- Names (frozen): MoonAlbumFace.Kind (Missing, Front, Back), .Hold (Lit, Rest, Unavailable), and the HudText text and
-- ring role names a face uses (.Role, .Ring), written here so the module stays free of the Roblox API.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumFace. Mirror of studio/player/client/MoonAlbumFace.luau in
-- the project folder.
local MoonRules = require("./MoonRules")

local MoonAlbumFace = {}

MoonAlbumFace.Kind = table.freeze({ Missing = "Missing", Front = "Front", Back = "Back" })
MoonAlbumFace.Hold = table.freeze({ Lit = "Lit", Rest = "Rest", Unavailable = "Unavailable" })
-- HudText.Role's and HudText.RingRole's names
MoonAlbumFace.Role = table.freeze({ Primary = "Primary", Secondary = "Secondary", Disabled = "Disabled" })
MoonAlbumFace.Ring = table.freeze({ Rest = "Rest", Lit = "Lit", Disabled = "Disabled" })

export type Words = { [string]: any }
export type Card = MoonRules.Card
-- one line of a card's words: its role, and `large` for the missing card's one glyph
export type Line = { words: string, role: string, large: boolean }
export type Face = {
	kind: string,
	ring: string,
	glass: boolean, -- the card's glass fill (a missing card is its ring alone)
	star: boolean, -- the star mark at its top right
	crescent: boolean, -- the crescent over its words
	lines: { Line },
}

local KIND, ROLE, RING = MoonAlbumFace.Kind, MoonAlbumFace.Role, MoonAlbumFace.Ring

local function line(words: string, role: string): Line
	return { words = words, role = role, large = false }
end

function MoonAlbumFace.face(card: Card, flipped: boolean, T: Words): Face
	if not card.collected then
		return {
			kind = KIND.Missing,
			ring = RING.Disabled,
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
		return { kind = KIND.Back, ring = RING.Lit, glass = true, star = false, crescent = true, lines = lines }
	end
	table.insert(lines, line(card.name, ROLE.Primary))
	if card.group ~= nil then
		table.insert(lines, line(card.group, ROLE.Secondary))
	end
	return { kind = KIND.Front, ring = RING.Rest, glass = true, star = true, crescent = false, lines = lines }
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

function MoonAlbumFace.hold(picked: Card?): string
	if picked == nil then
		return MoonAlbumFace.Hold.Unavailable
	end
	return if picked.held then MoonAlbumFace.Hold.Lit else MoonAlbumFace.Hold.Rest
end

return table.freeze(MoonAlbumFace)
