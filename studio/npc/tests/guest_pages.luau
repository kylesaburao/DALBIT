--!strict
-- luau studio/npc/tests/guest_pages.luau
local Views = require("../client/GuestPages")
local Page = require("../../services/ReplicatedStorage/DalbitFood/DiningPage")
local Desk = require("../client/DeskRows")
local state = Views.new()
local words = {
	DeskTitle = "ROOMS",
	FreeText = "OPEN",
	BookedText = "HELD",
	BookedYouText = "MINE",
	BookText = "TAKE",
	ReleaseText = "DROP",
	JoinTitle = "PEOPLE",
	InviteFormat = "%s WELCOMES YOU TO %s",
	NoPlayersText = "EMPTY",
	JoinText = "YES",
	NotNowText = "NO",
	CancelText = "BACK",
}
local function noop() end
local adapter: Views.Adapter = { pages = Page, words = words, close = noop, refresh = noop }
local rooms: { Views.Room } =
	{ { id = "a", name = "A", by = 7 }, { id = "b", name = "B" }, { id = "c", name = "C", by = 1 } }
local bookings: { string } = {}
local function desk()
	return Views.desk(state, adapter, rooms, 7, function(verb, id)
		table.insert(bookings, verb .. id)
	end)
end
local function press(i: number)
	local row = desk().rows[i]
	assert(row.action, "room").run()
end
assert(Views.allowed(rooms, 7, Desk.Action.Release, "a"), "owned room")
assert(not Views.allowed(rooms, 7, Desk.Action.Release, "c"), "other owner")
assert(not Views.allowed(rooms, 7, Desk.Action.Book, "b"), "one booking")
assert(not Views.allowed(rooms, 7, Desk.Action.Book, "missing"), "unknown room")
press(2)
press(3)
assert(#bookings == 0, "unavailable")
press(1)
local stale = desk()
rooms[1].by = 9
press(2)
stale.actions[2].run()
assert(#bookings == 1 and bookings[1] == Desk.Action.Book .. "b", "booking changed")
rooms[1].by = 7
press(1)
desk().actions[2].run()
assert(bookings[2] == Desk.Action.Release .. "a", "release after confirmation")
press(1)
local old = desk()
Views.clear(state)
old.actions[2].run()
assert(#bookings == 2, "walk away")
local guests: { Views.Guest } = { { id = 7, name = "JO" } }
local sent: { number } = {}
local function picker()
	return Views.picker(state, adapter, guests, "HOME", function(id)
		table.insert(sent, id)
	end)
end
assert(picker().rows[1].pick, "guest")()
local ask = picker()
table.clear(guests)
assert(picker().rows[1].name == words.NoPlayersText, "guest left")
ask.actions[2].run()
assert(#sent == 0, "lost target")
table.insert(guests, { id = 8, name = "M" })
assert(picker().rows[1].pick, "recipient")()
local confirm = picker()
adapter.live = function()
	return false
end
confirm.actions[2].run()
assert(#sent == 0, "menu replaced")
adapter.live = nil
picker().actions[2].run()
assert(sent[1] == 8, "send once")
table.clear(sent)
local function reply(id: number, join: boolean)
	table.insert(sent, if join then id else -id)
end
local sender = string.rep("W", 20)
local message = string.format(words.InviteFormat, sender, "THEIR PRIVATE ROOM")
local wide = Views.offer(state, adapter, 1, message, reply)
local invitation = wide.rows[1]
assert(invitation.name == sender and invitation.detail ~= nil, "full sender on an independent line")
assert(invitation.name .. " " .. invitation.detail == message, "full invitation preserved")
local offer, expire = Views.offer(state, adapter, 3, "FIRST", reply)
assert(offer.rows[1].name == "FIRST", "unformatted words retained")
local nextOffer, timeout = Views.offer(state, adapter, 4, "NEXT", reply)
expire()
offer.actions[2].run()
timeout()
nextOffer.actions[2].run()
assert(#sent == 1 and sent[1] == -4, "decline exactly once")
local latest, later = Views.offer(state, adapter, 5, "JOIN", reply)
latest.actions[2].run()
later()
assert(#sent == 2 and sent[2] == 5, "accept once")
print("PASS guest_pages")
