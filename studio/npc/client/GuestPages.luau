--!strict
-- DiningWindow pages for the desk and party controllers. Supply the live room and
-- guest lists on change. A newer offer, dismissal or expiry invalidates old replies.
-- Party prompts, world markers and distance checks stay with their existing owners.
local Desk = require("./DeskRows")
type Pages = typeof(require("../DalbitFood/DiningPage"))
type Page = typeof(require("../DalbitFood/DiningPage").new(""))
local GuestPages = {}
export type Room = { id: string, name: string, by: number? }
export type Guest = { id: number, name: string }
export type State = { serial: number, release: string?, invite: number? }
export type Words = {
	DeskTitle: string,
	FreeText: string,
	BookedText: string,
	BookedYouText: string,
	BookText: string,
	ReleaseText: string,
	JoinTitle: string,
	InviteFormat: string,
	NoPlayersText: string,
	JoinText: string,
	NotNowText: string,
	CancelText: string,
}
export type Adapter = { live: (() -> boolean)?, pages: Pages, words: Words, refresh: () -> (), close: () -> () }
function GuestPages.new(): State
	return { serial = 0, release = nil, invite = nil }
end
function GuestPages.clear(state: State)
	state.serial += 1
	state.release, state.invite = nil, nil
end
local function start(state: State, adapter: Adapter): (() -> boolean, () -> ())
	state.serial += 1
	local serial = state.serial
	local function live(): boolean
		return serial == state.serial and (adapter.live == nil or adapter.live())
	end
	return live, function()
		if live() then
			GuestPages.clear(state)
			adapter.close()
		end
	end
end
local function holds(rooms: { Room }, me: number): boolean
	local bys: { unknown } = {}
	for _, room in rooms do
		table.insert(bys, room.by or 0)
	end
	return Desk.holds(bys, me)
end
function GuestPages.allowed(rooms: { Room }, me: number, action: string, id: string): boolean
	for _, room in rooms do
		if room.id == id then
			return Desk.row(room.by, me, holds(rooms, me)).send == action
		end
	end
	return false
end
function GuestPages.desk(state: State, a: Adapter, rooms: { Room }, me: number, send: (string, string) -> ()): Page
	local make, w = a.pages, a.words
	local live = start(state, a)
	local releasing: Room? = nil
	for _, r in rooms do
		if state.release == r.id and r.by == me then
			releasing = r
		end
	end
	local function cancel()
		if live() then
			GuestPages.clear(state)
			a.refresh()
		end
	end
	if releasing ~= nil then
		local id = releasing.id
		local confirm = make.new(w.ReleaseText .. " " .. releasing.name .. "?", cancel)
		make.row(confirm, releasing.name, w.BookedYouText)
		make.action(confirm, w.CancelText, cancel)
		make.action(confirm, w.ReleaseText, function()
			if live() then
				GuestPages.clear(state)
				a.refresh()
				send(Desk.Action.Release, id)
			end
		end).danger =
			true
		return confirm
	end
	state.release = nil
	local page = make.new(w.DeskTitle)
	local holding = holds(rooms, me)
	for _, r in rooms do
		local rule = Desk.row(r.by, me, holding)
		local own = rule.action == Desk.Action.Release
		local row = make.row(
			page,
			r.name,
			if own then w.BookedYouText elseif rule.status == Desk.Status.Free then w.FreeText else w.BookedText
		)
		row.key = r.id
		row.action = {
			text = if own then w.ReleaseText else w.BookText,
			danger = own,
			disabled = rule.send == nil,
			run = function()
				if not live() or rule.send == nil then
					return
				end
				if own then
					state.release = r.id
					a.refresh()
				else
					send(Desk.Action.Book, r.id)
				end
			end,
		}
	end
	return page
end
function GuestPages.picker(state: State, a: Adapter, guests: { Guest }, location: string, send: (number) -> ()): Page
	local make, w = a.pages, a.words
	local live, close = start(state, a)
	local chosen: Guest? = nil
	for _, g in guests do
		if g.id == state.invite then
			chosen = g
		end
	end
	if chosen ~= nil then
		local id = chosen.id
		local function back()
			if live() then
				GuestPages.clear(state)
				a.refresh()
			end
		end
		local page = make.new("INVITE " .. chosen.name .. "?", back)
		make.row(page, "YOUR TABLE", location)
		make.action(page, w.CancelText, back)
		make.action(page, "SEND INVITE", function()
			if live() then
				close()
				send(id)
			end
		end, true)
		return page
	end
	state.invite = nil
	local page = make.new(w.JoinTitle)
	page.grid = true
	if #guests == 0 then
		make.row(page, w.NoPlayersText)
	end
	for _, g in guests do
		local row = make.row(page, g.name)
		row.key = tostring(g.id)
		row.pick = function()
			if live() then
				state.invite = g.id
				a.refresh()
			end
		end
	end
	make.action(page, w.CancelText, close)
	return page
end
-- The caller schedules expire with Kit.Party.CardTimeout on its own lifetime.
function GuestPages.offer(
	state: State,
	a: Adapter,
	id: number,
	words: string,
	reply: (number, boolean) -> ()
): (Page, () -> ())
	GuestPages.clear(state)
	local live, close = start(state, a)
	local function answer(join: boolean)
		if live() then
			close()
			reply(id, join)
		end
	end
	local function expire()
		answer(false)
	end
	local page = a.pages.new("TABLE INVITATION", expire)
	-- HostDesk sends one formatted string. Keep the sender intact and let
	-- DiningLayout stack the invitation beneath it when both cannot fit.
	local joiner = string.format(a.words.InviteFormat, "", "")
	local split = string.find(words, joiner, 1, true)
	if split ~= nil and split > 1 then
		a.pages.row(page, string.sub(words, 1, split - 1), (string.sub(words, split):gsub("^%s+", "")))
	else
		a.pages.row(page, words)
	end
	a.pages.action(page, a.words.NotNowText, expire)
	a.pages.action(page, a.words.JoinText, function()
		answer(true)
	end, true)
	return page, expire
end
return table.freeze(GuestPages)
