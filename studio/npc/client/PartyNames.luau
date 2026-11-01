--!strict
-- The party HUD's and the DESK panel's names (PartyHud, DeskPanel, PartyLook, PartyLayout, DeskRows): the look's states,
-- chip kinds, icon names and icon sizes, keyed as the shared HUD components' HudNames (docs/detail-notes/36/
-- hud-components.md), so moving PartyLook onto HudChips and HudIcons maps each name one to one; and the instances the
-- two clients make. It owns the names only. Plain data that requires nothing, so the clients and the offline tests
-- (studio/npc/tests/partylayout.luau, deskrows.luau) read it alike.
--   PartyNames.State.<s>     Rest, Lit, Unavailable: a chip's state (ring and text)
--   PartyNames.ChipKind.<k>  Chip, RowAction, Footer, Cancel
--   PartyNames.Icon.<i>      user, table, door (the spec's ICONS names)
--   PartyNames.IconSize.<s>  S, M (the spec's 18 and 22 px icons)
--   PartyNames.Inst.<i>      the clients' instances: the PlayerGui, their ScreenGuis, the card and panel, the
--                            marker's parts, a glyph's strokes (Bar, Ring, Clip) and the divider (Rule)
-- ModuleScript at ReplicatedStorage.DalbitNpcs.PartyNames. Mirror of studio/npc/client/PartyNames.luau in the project
-- folder.

export type PartyNames = {
	State: { Rest: string, Lit: string, Unavailable: string },
	ChipKind: { Chip: string, RowAction: string, Footer: string, Cancel: string },
	Icon: { user: string, table: string, door: string },
	IconSize: { S: string, M: string },
	Inst: {
		PlayerGui: string,
		PartyCard: string,
		Card: string,
		Players: string,
		Buttons: string,
		Marker: string,
		Canvas: string,
		Chevron: string,
		Desk: string,
		Panel: string,
		Rooms: string,
		Glyph: string,
		Bar: string,
		Ring: string,
		Clip: string,
		Rule: string,
	},
}

local PartyNames: PartyNames = table.freeze({
	State = table.freeze({ Rest = "Rest", Lit = "Lit", Unavailable = "Unavailable" }),
	ChipKind = table.freeze({ Chip = "Chip", RowAction = "RowAction", Footer = "Footer", Cancel = "Cancel" }),
	Icon = table.freeze({ user = "user", table = "table", door = "door" }),
	IconSize = table.freeze({ S = "S", M = "M" }),
	Inst = table.freeze({
		PlayerGui = "PlayerGui",
		PartyCard = "DalbitPartyCard",
		Card = "Card",
		Players = "Players",
		Buttons = "Buttons",
		Marker = "DalbitPartyMarker",
		Canvas = "Canvas",
		Chevron = "Chevron",
		Desk = "DalbitDesk",
		Panel = "Panel",
		Rooms = "Rooms",
		Glyph = "Glyph",
		Bar = "Bar",
		Ring = "Ring",
		Clip = "Clip",
		Rule = "Rule",
	}),
})

return PartyNames
