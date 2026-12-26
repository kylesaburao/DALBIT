--!strict
-- Clocking in (phase 6c's job hooks; docs/detail-notes/6b/interfaces.md, "Jobs"; 6c2's WORK shifts): a player who clocks
-- in for a staff role stands in for one NPC, which leaves its post until the player clocks out. One ModuleScript of
-- shared functions; the house (DalbitNpcs.Life, LifeClock and LifeHost) fills the function slots at start (nil until
-- then). A taker is the player.
--
--   StaffBus.clockIn(taker, who)    -- retires a free staff NPC (a queue worker's jobs given back; a posted worker's loop
--                                   -- paused; walked to the kitchen's service door on its floor and parked out of sight,
--                                   -- skipped by dispatch) and returns its roster name; the one the taker holds already,
--                                   -- if any; nil when none is free. who is a role (a string: a server of that role, the
--                                   -- first form) or a set of roster names ({ [name] = true }: any staff NPC, the posted
--                                   -- ones and the host too, the WORK chips' form)
--   StaffBus.clockOut(taker)        -- brings the taker's NPC back to its post. A player leaving the game clocks out
--   StaffBus.greet(taker)           -- the taker stands in for the host: the next arrival still waiting is greeted (a
--                                   -- party gets its Greeted) and the line goes up over the taker's head on every
--                                   -- client (HostLine); returns the party's size, 0 for a player, nil for none or for a
--                                   -- taker who is not the host's stand-in. The bow is the caller's
--   StaffBus.unload(ticketId)       -- a player took a lower-floor tray at the service lift's pickup: off the car's rack
--   StaffBus.postOf(name)           -- a roster entry's post stand and pickup (world points; a posted worker's pickup is
--                                   -- its post), nil, nil for a name with no record
--   StaffBus.liftLoad()             -- where a Lift job loads the service lift on 151 (a world point), nil before the
--                                   -- house runs
--   StaffBus.lowerPickup()          -- the lower floor's tray pickup at the service lift (LifePlaces.landing of
--                                   -- Kit.Lifts.LOWER, a world point), nil before the house runs
-- A player's trays (brief 61 item 88, the TRAY; TrayCarry has the rules, LifeHands fills these and steps the hands):
--   StaffBus.carry(taker, ticketId) -> boolean   -- the ticket's set (TrayCarry.fill: a lower-floor tray's is the set
--                                   -- StaffBus.unload takes off the rack, never filled twice) held in the taker's grip
--                                   -- hand (the left for a LEFT-HANDED player), stacked as an NPC's, the CarryTray
--                                   -- animation playing; true when it is in hand now, false while it waits on the rack
--                                   -- (the next step takes it) or there is no such ticket (warned)
--   StaffBus.setDown(taker, ticketId) -> boolean?, Receipt? -- TrayCarry.setDown for that hand: FoodBus.setDown per board, the set
--                                   -- marked carried, so the ticket's delivery fires Delivered with carried = true; nil
--                                   -- when the hand holds no such set
--   StaffBus.stow(taker, tool)      -- the TRAY Tool put away: the held trays ride hidden inside tool (parented there,
--                                   -- welds kept) and the hand is not stepped while every set in it is still the job's
--   StaffBus.unstow(taker)          -- the TRAY out again: the trays back on the body and re-gripped at the hand
--   StaffBus.setPlayerTickets(fn)   -- DalbitWork's getter: fn(taker) -> (ticketIds, lift), the tickets the taker's Carry
--                                   -- or Lift holds now (lift true for a Lift's). Each Life tick steps each player's
--                                   -- hand with them, so a job that ended by any path lets its set go by TrayCarry's
--                                   -- rule; with no getter set every set is let go (warned)
--   StaffBus.playerTickets          -- the getter setPlayerTickets set, or nil
-- The bookkeeping is pure (the offline tests drive it): a book of which taker holds which NPC record.
--   StaffBus.new()                         -- an empty book
--   StaffBus.take(book, taker, records, who) -- the first record that who names (its entry's role, or its name in the
--                                          -- set) and is not held, now held by taker; the one taker already holds, if
--                                          -- any; nil when none is free
--   StaffBus.give(book, taker)             -- the record taker held, no longer held; nil when none
--   StaffBus.holder(book, record)          -- the taker holding the record, or nil
-- A player's hand, pure (the slots above over these; tests/staffbus.luau drives them with TrayCarry's Ops faked):
--   StaffBus.handOf(book, taker) -> Holder?        -- the taker's tray hand, or nil
--   StaffBus.hold(book, taker, ticket, step, sets, ops) -> boolean -- the taker's hand registered (once), the ticket's
--                                          -- set filled (TrayCarry.fill) and the hand stepped with step's tickets and
--                                          -- this one; whether the hand holds the ticket's set now
--   StaffBus.stepHand(book, taker, step, sets, ops) -- TrayCarry.handStep for the taker's hand. A stowed hand is skipped
--                                          -- while step still lists every set it holds; when a job of one ended, only
--                                          -- the ended sets are let go (it takes nothing while stowed)
--   StaffBus.lower(book, taker, id, ops) -> boolean?, Receipt? -- TrayCarry.setDown on the taker's hand; nil with no hand or set
--   StaffBus.stowHand(book, taker, tool)   -- the hand marked stowed in tool (the caller moves the trays)
--   StaffBus.unstowHand(book, taker)       -- the hand out again, marked to re-grip on its next step
--   StaffBus.bodyGone(book, taker, ops)    -- the taker's character removed: every tray of the hand loosed (ops.loose,
--                                          -- out of the body and out of a stowed TRAY Tool alike, so none dies with
--                                          -- them) and the hand unstowed (unstowHand), its sets kept: the next step
--                                          -- re-grips them at the new body. Nothing with no hand
--   StaffBus.release(book, taker, sets, ops) -- the taker gone: every set let go by TrayCarry's rule, the hand forgotten
--                                          -- (the Holder, for the caller's own cleanup, or nil)
-- Types: Book, Who, Holder (hand, stowed: the Tool while put away, and the runtime's track and connection, opaque here).
-- Mirror of studio/npc/StaffBus.luau in the project folder.
local TrayCarry = require("./TrayCarry")

local StaffBus = {}

export type Who = string | { [string]: boolean }
-- a player's tray hand: TrayCarry's hand; stowed the TRAY Tool while it is put away; track and link the runtime's
-- CarryTray track and its character connection (opaque here)
export type Holder = { hand: TrayCarry.Hand, stowed: any?, track: any?, link: any? }
export type Book = { byTaker: { [any]: any }, byRecord: { [any]: any }, hands: { [any]: Holder } }
-- DalbitWork's getter: the ticket ids the taker's Carry or Lift holds now, and whether they are a Lift's
export type PlayerTickets = (taker: any) -> ({ number }, boolean)

StaffBus.clockIn = nil :: ((taker: any, who: Who) -> string?)?
StaffBus.clockOut = nil :: ((taker: any) -> ())?
StaffBus.greet = nil :: ((taker: any) -> number?)?
StaffBus.unload = nil :: ((ticketId: number) -> ())?
StaffBus.postOf = nil :: ((name: string) -> (Vector3?, Vector3?))?
StaffBus.liftLoad = nil :: (() -> Vector3?)?
StaffBus.lowerPickup = nil :: (() -> Vector3?)?
StaffBus.carry = nil :: ((taker: any, ticketId: number) -> boolean)?
StaffBus.setDown = nil :: ((taker: any, ticketId: number) -> (boolean?, TrayCarry.Receipt?))?
StaffBus.stow = nil :: ((taker: any, tool: any) -> ())?
StaffBus.unstow = nil :: ((taker: any) -> ())?
StaffBus.playerTickets = nil :: PlayerTickets?

function StaffBus.setPlayerTickets(fn: PlayerTickets?)
	StaffBus.playerTickets = fn
end

function StaffBus.new(): Book
	return { byTaker = {}, byRecord = {}, hands = {} }
end

local function wants(record: any, who: Who): boolean
	if type(who) == "string" then
		return record.entry ~= nil and record.entry.role == who
	end
	return who[record.name] == true
end

function StaffBus.take(book: Book, taker: any, records: { any }, who: Who): any?
	local held = book.byTaker[taker]
	if held ~= nil then
		return held
	end
	for _, r in records do
		if wants(r, who) and book.byRecord[r] == nil then
			book.byTaker[taker] = r
			book.byRecord[r] = taker
			return r
		end
	end
	return nil
end

function StaffBus.give(book: Book, taker: any): any?
	local r = book.byTaker[taker]
	if r ~= nil then
		book.byTaker[taker] = nil
		book.byRecord[r] = nil
	end
	return r
end

function StaffBus.holder(book: Book, record: any): any?
	return book.byRecord[record]
end

function StaffBus.handOf(book: Book, taker: any): Holder?
	return book.hands[taker]
end

-- whether the hand holds a set of ticket id
local function holdsId(hand: TrayCarry.Hand, id: number): boolean
	for _, set in hand.sets do
		if set.id == id then
			return true
		end
	end
	return false
end

function StaffBus.stepHand(
	book: Book,
	taker: any,
	step: TrayCarry.Step,
	sets: { [number]: TrayCarry.Set },
	ops: TrayCarry.Ops
)
	local holder = book.hands[taker]
	if holder == nil then
		return
	end
	if holder.stowed == nil then
		TrayCarry.handStep(holder.hand, taker, step, sets, ops)
		return
	end
	-- stowed: the sets still the job's stay as they are; an ended one is let go (no new set is taken while put away)
	local listed: { [number]: boolean } = {}
	for _, ticket in step.tickets do
		listed[ticket.id] = true
	end
	local kept, ended = {}, false
	for _, set in holder.hand.sets do
		if listed[set.id] then
			table.insert(kept, set.ticket)
		else
			ended = true
		end
	end
	if ended then
		TrayCarry.handStep(holder.hand, taker, { tickets = kept, lift = step.lift, atPost = false }, sets, ops)
	end
end

function StaffBus.hold(
	book: Book,
	taker: any,
	ticket: any,
	step: TrayCarry.Step,
	sets: { [number]: TrayCarry.Set },
	ops: TrayCarry.Ops
): boolean
	if book.hands[taker] == nil then
		book.hands[taker] = { hand = TrayCarry.newHand(), stowed = nil, track = nil, link = nil }
	end
	TrayCarry.fill(sets, ticket, ops)
	local tickets = table.clone(step.tickets)
	local listed = false
	for _, t in tickets do
		if t.id == ticket.id then
			listed = true
		end
	end
	if not listed then
		table.insert(tickets, ticket)
	end
	StaffBus.stepHand(book, taker, { tickets = tickets, lift = step.lift, atPost = false }, sets, ops)
	return holdsId(book.hands[taker].hand, ticket.id)
end

function StaffBus.lower(book: Book, taker: any, id: number, ops: TrayCarry.Ops): (boolean?, TrayCarry.Receipt?)
	local holder = book.hands[taker]
	if holder == nil then
		return nil, nil
	end
	return TrayCarry.setDown(holder.hand, id, ops)
end

function StaffBus.stowHand(book: Book, taker: any, tool: any)
	local holder = book.hands[taker]
	if holder ~= nil then
		holder.stowed = tool
	end
end

function StaffBus.unstowHand(book: Book, taker: any)
	local holder = book.hands[taker]
	if holder ~= nil and holder.stowed ~= nil then
		holder.stowed = nil
		holder.hand.restack = true
	end
end

function StaffBus.bodyGone(book: Book, taker: any, ops: TrayCarry.Ops)
	local holder = book.hands[taker]
	if holder == nil then
		return
	end
	local trays = {}
	for _, set in holder.hand.sets do
		for _, tray in set.trays do
			table.insert(trays, tray)
		end
	end
	ops.loose(trays)
	StaffBus.unstowHand(book, taker)
end

function StaffBus.release(book: Book, taker: any, sets: { [number]: TrayCarry.Set }, ops: TrayCarry.Ops): Holder?
	local holder = book.hands[taker]
	if holder == nil then
		return nil
	end
	book.hands[taker] = nil
	TrayCarry.handStep(holder.hand, taker, { tickets = {}, lift = false, atPost = false }, sets, ops)
	return holder
end

return StaffBus
