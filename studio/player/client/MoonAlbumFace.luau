--!strict
-- The MOON panel's ALBUM cards and HOLD as data (brief 36 panel 08; README section 30): pure Luau on MoonRules' cards,
-- so MoonAlbumTab draws from it and the offline tests (studio/player/tests/moon_album.luau) drive it. `T` is
-- Kit.MoonPanel, read by name (its words).
--   MoonAlbumFace.face(card, flipped, T) -> Face
--       a card as drawn: Missing (not collected: no glass, the Unavailable state, its Missing glyph large in
--       Disabled), Front (collected, face up: the glass, the Rest state, the star mark, its name over its group) or
--       Back (a flipped collected card: the glass, the Lit state's full ring, the crescent over Collected and its day)
--   MoonAlbumFace.picked(sections, id) -> Card?
--       the selected card `id` among the album's collected cards; nil when none
--   MoonAlbumFace.shown(sections, id) -> Card?
--       the card the pane shows: the selected one, else the first collected card in the album's order; nil when none
--       is collected
--   MoonAlbumFace.hold(picked) -> HudNames.State
--       HOLD's state: Unavailable with no collected card tapped, Lit while the tapped card is in hand, else Rest
--   MoonAlbumFace.gridLiving(card, known) -> Living?
--       a grid card's living photocard (LivingCard, the user's answers 7 and 15): { back, live }, always its front and
--       still (the cursor's hover moves it, MoonAlbumFace.live); nil for a missing card or a star LivingCard doesn't
--       know (`known` false), which keep the face's words
--   MoonAlbumFace.paneLiving(card, flipped, known) -> Living?
--       the pane's (the phone's large) card: its painted back while flipped (else its front), always live; nil as above
--   MoonAlbumFace.live(cap, hasPane, hovered) -> Live
--       the live budget (MoonPreviewRules.arbiter at `cap` previews: the pane first, then the hovered card): { pane,
--       hover } for whether the pane's card moves and whether a hovered card does. `hover` with the pane shown tells
--       whether grid cards mount hover-capable (Wide: the pane and one hovered card; Compact: the pane alone)
--   MoonAlbumFace.role(starId, stars) -> string?
--       the star's role in its group (Kit.Celeb.Stars' `role`, item 110); nil for a solo star or an unknown id
--   MoonAlbumFace.headings(sections, T) -> { Heading }
--       each section's heading words and set: a group's (its name and SetFormat) or the solo stars' (T.AlbumStars and
--       their own SetFormat)
--   MoonAlbumFace.lanes(panelW, V) -> Lanes
--       the wide ALBUM's two lanes at panel width `panelW`: the grid's width and the pane's (PaneWidth), PanelPadding
--       each side and ColumnGap between
--   MoonAlbumFace.pane(card, role, T) -> Pane
--       the pane's words for a collected card: its name, group (Tag) and role (Body), COLLECTED and its day, FLIP and
--       HOLD (HOLD lit while the card is in hand)
--   MoonAlbumFace.kept(sections, known) -> { [string]: true }
--       the star ids whose living cards the album keeps: its collected cards whose star is in `known` (Kit.Celeb.Stars)
--   MoonAlbumFace.dropped(cached, kept) -> { string }
--       the ids in `cached` (the album's living cards by star id) no longer kept, sorted
-- A card's and HOLD's states are HudNames.State's. Names (frozen): MoonAlbumFace.Kind (Missing, Front, Back) and the
-- HudText text role names a face uses (.Role), written here so the module stays free of the Roblox API.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumFace. Mirror of studio/player/client/MoonAlbumFace.luau in
-- the project folder.
local HudNames = require("./HudNames")
local MoonPreviewRules = require("./MoonPreviewRules")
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
export type Live = { pane: boolean, hover: boolean }
export type Heading = { words: string, set: string }
export type Lanes = { grid: number, pane: number }
export type Pane = {
	name: string,
	tag: string?,
	role: string?,
	collected: string,
	date: string?,
	flip: string,
	hold: string,
	holdState: HudNames.State,
}
export type StarInfo = { role: string? }
-- Kit.MoonPanel's lane tokens, as far as the lanes read them
export type LaneTokens = { PanelPadding: number, PaneWidth: number, ColumnGap: number }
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

function MoonAlbumFace.shown(sections: { MoonRules.AlbumSection }, id: string?): Card?
	local picked = MoonAlbumFace.picked(sections, id)
	if picked ~= nil then
		return picked
	end
	for _, s in sections do
		for _, c in s.cards do
			if c.collected then
				return c
			end
		end
	end
	return nil
end

function MoonAlbumFace.gridLiving(card: Card, known: boolean): Living?
	if not card.collected or not known then
		return nil
	end
	return { back = false, live = false }
end

function MoonAlbumFace.paneLiving(card: Card, flipped: boolean, known: boolean): Living?
	if not card.collected or not known then
		return nil
	end
	return { back = flipped, live = true }
end

local PANE_ID, HOVER_ID = "pane", "hover"

function MoonAlbumFace.live(cap: number, hasPane: boolean, hovered: boolean): Live
	local arbiter = MoonPreviewRules.arbiter(cap)
	if hasPane then
		arbiter.want(PANE_ID, MoonPreviewRules.Role.Pane, true)
	end
	if hovered then
		arbiter.want(HOVER_ID, MoonPreviewRules.Role.Card, true)
	end
	return { pane = arbiter.isLive(PANE_ID), hover = arbiter.isLive(HOVER_ID) }
end

function MoonAlbumFace.role(starId: string, stars: { [string]: StarInfo }): string?
	local star = stars[starId]
	if star == nil then
		return nil
	end
	return star.role
end

function MoonAlbumFace.headings(sections: { MoonRules.AlbumSection }, T: Words): { Heading }
	local out: { Heading } = {}
	for i, s in sections do
		if s.group ~= nil and s.set ~= nil then
			out[i] = { words = s.group, set = s.set }
		else
			local have = 0
			for _, c in s.cards do
				have += if c.collected then 1 else 0
			end
			out[i] = { words = T.AlbumStars, set = string.format(T.SetFormat, have, #s.cards) }
		end
	end
	return out
end

function MoonAlbumFace.lanes(panelW: number, V: LaneTokens): Lanes
	return { grid = panelW - 2 * V.PanelPadding - V.PaneWidth - V.ColumnGap, pane = V.PaneWidth }
end

function MoonAlbumFace.pane(card: Card, role: string?, T: Words): Pane
	return {
		name = card.name,
		tag = card.group,
		role = role,
		collected = T.Collected,
		date = card.date,
		flip = T.Flip,
		hold = T.Hold,
		holdState = MoonAlbumFace.hold(card),
	}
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
