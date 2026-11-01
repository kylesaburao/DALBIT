--!strict
-- The DESK panel's rows (DeskPanel), pure: what each private room's row shows and what a press on its action sends,
-- from the room's booker (the Rooms Configuration's <id>By attribute: a UserId, 0 or nil when free), the local
-- player's UserId and whether they hold a booking (one per player). No Roblox API; the offline test drives it
-- (studio/npc/tests/deskrows.luau).
--   free room:            status Free, action Book, Rest (Unavailable and faint while the player holds another), sends
--                         Book
--   the player's own:     status BookedYou, glyph and status at full strength, action Release, Lit, sends Release
--   another player's:     status Booked, action Book, Unavailable and faint, sends nothing
-- A faint action is the desk's unavailable BOOK, drawn at Kit.Party.BookUnavailableTransparency over the Unavailable
-- state's look (DeskPanel).
--   DeskRows.isFree(by) -> boolean
--   DeskRows.holds(bys, me) -> boolean            whether any of the rooms' bookers is the player
--   DeskRows.row(by, me, holding) -> Row
-- Names: DeskRows.Status.<s> (Free, Booked, BookedYou), DeskRows.Action.<a> (Book, Release); a Row's state is a
-- PartyNames.State name. Types: Row.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.DeskRows. Mirror of studio/npc/client/DeskRows.luau in the project
-- folder.
local PartyNames = require("./PartyNames")

local DeskRows = {}

DeskRows.Status = table.freeze({ Free = "Free", Booked = "Booked", BookedYou = "BookedYou" })
DeskRows.Action = table.freeze({ Book = "Book", Release = "Release" })

export type Row = {
	status: string, -- a DeskRows.Status name
	action: string, -- a DeskRows.Action name: the row action's words
	state: PartyNames.State, -- the row action's look
	strong: boolean, -- the glyph and the status at full strength (the player's own booking)
	faint: boolean, -- the action is an unavailable BOOK, its text and ring at the desk's own strength
	send: string?, -- a DeskRows.Action name: what a press asks the server for; nil when the press does nothing
}

local STATE = PartyNames.State

function DeskRows.isFree(by: unknown): boolean
	return by == nil or by == 0
end

function DeskRows.holds(bys: { unknown }, me: number): boolean
	for _, by in bys do
		if by == me then
			return true
		end
	end
	return false
end

function DeskRows.row(by: unknown, me: number, holding: boolean): Row
	if by == me then
		return {
			status = DeskRows.Status.BookedYou,
			action = DeskRows.Action.Release,
			state = STATE.Lit,
			strong = true,
			faint = false,
			send = DeskRows.Action.Release,
		}
	elseif DeskRows.isFree(by) then
		return {
			status = DeskRows.Status.Free,
			action = DeskRows.Action.Book,
			state = if holding then STATE.Unavailable else STATE.Rest,
			strong = false,
			faint = holding,
			send = if holding then nil else DeskRows.Action.Book,
		}
	end
	return {
		status = DeskRows.Status.Booked,
		action = DeskRows.Action.Book,
		state = STATE.Unavailable,
		strong = false,
		faint = true,
		send = nil,
	}
end

return table.freeze(DeskRows)
