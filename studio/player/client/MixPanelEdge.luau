--!strict
-- The hall DJ panel's place among the edge panels (EdgeSlot.panel, one open at a time by Kit.Display.EdgeOpenAttribute):
-- MixPanel's open state, under the DECKS disc's name (Kit.Display.EdgeDecks). Opening it closes whichever other edge
-- panel is open (MOON, EMOTE, settings, photo mode and the rest), and another opening closes it. It opens by itself when
-- the player takes a deck and closes when the player no longer owns one; between those the DECKS disc toggles it and
-- the panel's own close closes it. It holds no presence spec: the DECKS disc's presence attribute also goes while the
-- open panel draws its own DECKS button (the tabs layout), so the ownership given here closes it instead. Pure: it
-- touches a Player only through EdgeSlot.panel. Offline tests: studio/player/tests/edge.luau.
--   MixPanelEdge.new(player, attribute, name, changed) -> Edge
--     attribute   Kit.Display.EdgeOpenAttribute; name, Kit.Display.EdgeDecks
--     changed()   runs once per change of the open state, before the attribute names the panel (EdgeBox's contract)
--   Edge.owned(owns)   the player owns a deck now (called on every state change): taking one opens, losing one closes
--   Edge.toggle()      the DECKS disc's press; nothing while no deck is owned
--   Edge.close()       the panel's own close
--   Edge.isOpen()      it shows: a deck owned and the panel open
--   Edge.connections   the attribute connections, for the client's scope
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelEdge. Mirror of studio/player/client/MixPanelEdge.luau in the
-- project folder.
local EdgeSlot = require("./EdgeSlot")

local MixPanelEdge = {}

export type Edge = {
	owned: (owns: boolean) -> (),
	toggle: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	connections: { any },
}

function MixPanelEdge.new(player: any, attribute: string, name: string, changed: () -> ()): Edge
	local owns = false
	local panel = EdgeSlot.panel(player, attribute, nil, name, function(_open: boolean)
		changed()
	end)
	local edge = {} :: Edge
	function edge.owned(now: boolean)
		if now == owns then
			return
		end
		owns = now
		if now then
			panel.open()
		else
			panel.close()
		end
	end
	function edge.toggle()
		if owns then
			panel.toggle()
		end
	end
	function edge.close()
		panel.close()
	end
	function edge.isOpen(): boolean
		return owns and panel.isOpen()
	end
	edge.connections = panel.connections
	return edge
end

return MixPanelEdge
