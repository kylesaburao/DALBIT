--!strict
-- The party HUD's, the DESK panel's, the booking trail's and the seat client's names (PartyHud, DeskPanel, PartyLook,
-- DeskRows, HostTrail, TrailClient, SeatClient): the row action's states for the pure DeskRows, the instances the two HUD
-- clients make, the classes the trail and the seat client make, find or tell apart, and the properties they watch. It owns the names only. Plain data that requires nothing,
-- so the clients and the offline tests (studio/npc/tests/deskrows.luau) read it alike. The clients draw through the
-- shared HUD components and take every other component name from HudNames (docs/detail-notes/36/hud-components.md).
--   PartyNames.State.<s>     Rest, Lit, Unavailable: a row action's state. DeskRows is pure and can't reach HudNames in
--                            the place, so it names its states here; the State type is HudNames.State's, so a state
--                            passes to HudChips.state as it is
--   PartyNames.Inst.<i>      the clients' instances: the PlayerGui, their ScreenGuis, the card and panel, the
--                            picker's grid (Players) and its scroller, the pair of buttons, the marker's parts and
--                            the chevron's strokes (Bar)
--   PartyNames.Class.<c>     the Roblox classes the booking trail (HostTrail, TrailClient) and the seat client
--                            (SeatClient) make, find or tell apart, and the DESK panel's desk point and prompt (DeskPanel):
--                            Player, Humanoid, BasePart, Part, Folder, RemoteEvent, BindableEvent, ProximityPrompt,
--                            Attachment
--   PartyNames.Prop.<p>      the Roblox properties watched by name: SeatPart (a Humanoid's seat, SeatClient)
-- Types: State.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.PartyNames. Mirror of studio/npc/client/PartyNames.luau in the project
-- folder.

export type State = "Rest" | "Lit" | "Unavailable"

export type PartyNames = {
	State: { Rest: State, Lit: State, Unavailable: State },
	Inst: {
		PlayerGui: string,
		PartyCard: string,
		Card: string,
		Players: string,
		Scroller: string,
		Buttons: string,
		Marker: string,
		Canvas: string,
		Chevron: string,
		Desk: string,
		Panel: string,
		Rooms: string,
		Bar: string,
	},
	Class: {
		Player: string,
		Humanoid: string,
		BasePart: string,
		Part: string,
		Folder: string,
		RemoteEvent: string,
		BindableEvent: string,
		ProximityPrompt: string,
		Attachment: string,
	},
	Prop: {
		SeatPart: string,
	},
}

local PartyNames: PartyNames = table.freeze({
	State = table.freeze({ Rest = "Rest" :: State, Lit = "Lit" :: State, Unavailable = "Unavailable" :: State }),
	Inst = table.freeze({
		PlayerGui = "PlayerGui",
		PartyCard = "DalbitPartyCard",
		Card = "Card",
		Players = "Players",
		Scroller = "Scroller",
		Buttons = "Buttons",
		Marker = "DalbitPartyMarker",
		Canvas = "Canvas",
		Chevron = "Chevron",
		Desk = "DalbitDesk",
		Panel = "Panel",
		Rooms = "Rooms",
		Bar = "Bar",
	}),
	Class = table.freeze({
		Player = "Player",
		Humanoid = "Humanoid",
		BasePart = "BasePart",
		Part = "Part",
		Folder = "Folder",
		RemoteEvent = "RemoteEvent",
		BindableEvent = "BindableEvent",
		ProximityPrompt = "ProximityPrompt",
		Attachment = "Attachment",
	}),
	Prop = table.freeze({
		SeatPart = "SeatPart",
	}),
})

return PartyNames
