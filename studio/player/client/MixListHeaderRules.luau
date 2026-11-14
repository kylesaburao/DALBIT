--!strict
-- MixListHeaderRules: the pure part of the DJ panel's list header (the LOAD list and the guest picker, MixPanelLists) and of
-- closing a list (brief 61 item 240). The header row is one line: the title at the left, the note after it, and the round close
-- button at the right end, each in its own box so no two share one.
--   MixListHeaderRules.header(inner, pad, rowH, noteWidth) -> Boxes
--       inner: the row's width; pad: the gap between boxes; rowH: the row's height and the close button's square side;
--       noteWidth: the note's own box width. Boxes { title, note, close }, each { x, w } from the row's left edge; the note is
--       cut to what the close button and the gap leave, and the title takes the rest.
--   MixListHeaderRules.closed(open) -> Open     the list state after a close: no deck list, no guest picker. It takes no deck
--       state and returns none, so a close never touches the track, playhead or what is loaded.
-- Types: Box, Boxes, Open.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixListHeaderRules. Mirror of studio/player/client/MixListHeaderRules.luau.
export type Box = { x: number, w: number }
export type Boxes = { title: Box, note: Box, close: Box }
export type Open = { deck: string?, picker: boolean }

local MixListHeaderRules = {}

function MixListHeaderRules.header(inner: number, pad: number, rowH: number, noteWidth: number): Boxes
	local closeW = math.min(rowH, math.max(0, inner))
	local closeX = inner - closeW
	local room = math.max(0, closeX - pad)
	local noteW = math.min(noteWidth, room)
	local noteX = closeX - pad - noteW
	if noteW <= 0 then
		noteX = closeX - pad
	end
	local titleW = math.max(0, noteX - pad)
	return {
		title = { x = 0, w = titleW },
		note = { x = math.max(0, noteX), w = noteW },
		close = { x = closeX, w = closeW },
	}
end

function MixListHeaderRules.closed(_open: Open): Open
	return { deck = nil, picker = false }
end

return table.freeze(MixListHeaderRules)
