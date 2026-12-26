--!strict
-- The DJ booth's rotation (ClubLife's B2B, brief 18 item 14; the schedule is B2B's): who is primary, who is upcoming,
-- and the scripted handovers between the booth's spots (Kit.ClubLife.B2B, from Plan, on the DJ_PLINTH: the deck's
-- centre, Hina's spot; a waiting spot each side of it, shoulder to shoulder; the back line a DJ sidesteps along behind
-- the others; the lane further back). State in the venue's ClubLifeState, S first in every call (S.djs: djs[1] is Hina, then the B2B DJs in rotation
-- order, each with its slot, Kit.ClubLife.Client.DjDeck or the index of its waiting spot, B.Wait; S.primary; S.guest).
--
--   ClubLifeBooth.guestIndex(S) -> number? -- the guest DJ's index in S.djs while it is in the booth for its set
--                                         -- (walking in, or at the deck), else nil
--   ClubLifeBooth.guestOn(S) -> boolean    -- whether a guest set holds the booth: its guest on the way in or in it for
--                                         -- the set (the rotation holds meanwhile)
--   ClubLifeBooth.freeSide(S) -> number    -- the waiting spot's side beside the player that is free (not on air):
--                                         -- side i stands by ClubLifeMusic.PLAYERS[i]
--   ClubLifeBooth.markNext(S)              -- the upcoming DJ (B2B.upcoming: the next in the rotation, none when solo)
--                                         -- carries DjNext for the clients' prep
--   ClubLifeBooth.handover(S, to)
--       -- hands the deck to S.djs[to], a short sidestep (B2B.handoverSlots): the outgoing DJ steps back to the back
--       -- line, then the incoming one sidesteps from its waiting spot to the deck while the outgoing one sidesteps along
--       -- the back line and in to the waiting spot just freed, all facing the crowd. The next upcoming DJ takes the
--       -- waiting spot beside the free player: when it stands on the other, it trades with the outgoing DJ,
--       -- sidestepping along the back line while the outgoing one steps back further, to the lane, and goes along that
--       -- to the spot it left. The event ending under it stops it where it is (eventEnded takes over). The outgoing DJ
--       -- says its set's end line as it steps back (ClubLifeSpeech.setEnd), unless it is the guest DJ (ClubLifeGuest
--       -- says the guest's at its hand-back). With no DJ at the deck (S.primary past S.djs) it hands nothing, warned
--       -- once; when the incoming DJ leaves the booth during it, the primary stays as it is (warned once)
--   ClubLifeBooth.leave(S, booth)
--       -- S.djs[booth] leaves the booth (B2B.leave): S.primary follows the list; when it was the primary (a lent body
--       -- the house took back mid-set), the DJ a handover under way is taking the deck to is primary, else Hina, at
--       -- once, walking from where she stands to the deck
--   ClubLifeBooth.eventEnded(S)
--       -- the event ends (B2B.primaryFor, B2B.eventOff): Hina is primary at once, whatever the rotation was, unless a
--       -- guest DJ holds the deck for its set (it keeps it, and Hina hypes); any handover under way stops where it is;
--       -- the B2B DJs are Leaving (a guest is not: its set runs on). Each DJ off its spot steps back to the back line
--       -- and sidesteps along it to its waiting spot, facing the crowd, while the one taking the deck sidesteps to it
--       -- once the deck's holder is clear of it, the deck's holder saying its set's end line (ClubLifeSpeech.setEnd);
--       -- then the B2B DJs' trips take them out
-- Mirror of studio/club/ClubLifeBooth.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Music = require("./ClubLifeMusic")
local Dj = require("./ClubLifeDj")
local Speech = require("./ClubLifeSpeech")

local Kit, NpcBody, B2B = D.Kit, D.NpcBody, D.B2B
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local PRIMARY, HYPE, LEAVING, DECK = CL.DjPrimary, CL.DjHype, CL.DjLeaving, CL.DjDeck
local PHASE = N.Phase

type S = State.State

local ClubLifeBooth = {}

function ClubLifeBooth.guestIndex(S: S): number?
	local g = S.guest
	if g == nil or g.npc == nil or not (g.phase == PHASE.In or g.phase == PHASE.Deck) then
		return nil
	end
	return table.find(S.djs, g.npc)
end

function ClubLifeBooth.guestOn(S: S): boolean
	local g = S.guest
	return g ~= nil and (g.phase == PHASE.In or g.phase == PHASE.Deck)
end

function ClubLifeBooth.freeSide(S: S): number
	return Rules.freeSide(Music.PLAYERS, S.onAir)
end

function ClubLifeBooth.markNext(S: S)
	local up = B2B.upcoming(S.eventOn, S.primary, #S.djs, ClubLifeBooth.guestIndex(S))
	for i, d in S.djs do
		local want = if i == up then true else nil
		if d.model:GetAttribute(CL.DjNext) ~= want then
			d.model:SetAttribute(CL.DjNext, want)
		end
	end
end

-- the handover's plan: each DJ's slot now and after, the next upcoming DJ, and the trader (it, when it changes side)
local function handoverPlan(S: S, to: number): ({ Rules.Slot }, { Rules.Slot }, number, State.Npc?)
	local slots: { Rules.Slot } = {}
	for i, d in S.djs do
		slots[i] = d.slot
	end
	local up = B2B.nextPrimary(to, #S.djs)
	local after = B2B.handoverSlots(slots, to, S.primary, up, ClubLifeBooth.freeSide(S), DECK)
	local trader = if up ~= to and up ~= S.primary and after[up] ~= slots[up] then S.djs[up] else nil
	return slots, after, up, trader
end

function ClubLifeBooth.handover(S: S, to: number)
	local inc, out = S.djs[to], S.djs[S.primary]
	if out == nil then
		if Rules.firstTime(S.warned, N.Warn.NoDeckHolder) then
			warn("ClubLifeBooth: no DJ at the deck (primary " .. S.primary .. " of " .. #S.djs .. "); no handover")
		end
		return
	end
	if inc == nil or inc == out then
		return
	end
	local incoming, outgoing = inc.guestRequest, out.guestRequest
	local gen = S.endGen
	local function interrupted(): boolean
		return gen ~= S.endGen or incoming ~= inc.guestRequest or outgoing ~= out.guestRequest
	end
	if S.primary ~= ClubLifeBooth.guestIndex(S) then
		Speech.setEnd(S, out)
	end
	if interrupted() then
		return
	end
	local slots, after, up, trader = handoverPlan(S, to)
	local deck, wait = B.Deck, B.Wait[slots[to]]
	local line = if trader ~= nil then B.Lane else B.Back
	local into = B.Wait[after[S.primary]]
	-- the slots first: each DJ's DjSlot shows its new one as its walk ends
	for i, d in S.djs do
		if d == out and trader ~= nil then
			d.slot = slots[to]
		elseif d ~= trader then
			d.slot = after[i]
		end
	end
	Dj.djWalk(S, out, { S.geo.djSpot(deck), S.geo.djSpot({ line, deck[2] }) }, S.geo.boothFacing)
	if interrupted() then
		return -- the event ended under it (eventEnded takes over)
	end
	-- a trading outgoing DJ waits on the lane for the trader to clear the back line, then steps forward
	local outPts = { S.geo.djSpot({ line, deck[2] }), S.geo.djSpot({ line, into[2] }) }
	if trader == nil then
		table.insert(outPts, S.geo.djSpot(into))
	end
	local walks: { Dj.Walk } = {
		{ npc = inc, pts = { S.geo.djSpot(wait), S.geo.djSpot(deck) }, face = S.geo.boothFacing },
		{ npc = out, pts = outPts, face = S.geo.boothFacing },
	}
	if trader ~= nil then
		-- Until this coordinated step the trader is still standing on its original side.
		out.slot = slots[up]
		trader.slot = after[up]
		local from, to2 = B.Wait[slots[up]], B.Wait[after[up]]
		local pts = {
			S.geo.djSpot(from),
			S.geo.djSpot({ B.Back, from[2] }),
			S.geo.djSpot({ B.Back, to2[2] }),
			S.geo.djSpot(to2),
		}
		local w: Dj.Walk = { npc = trader, pts = pts, face = S.geo.boothFacing }
		table.insert(walks, w)
	end
	Dj.djWalks(S, walks)
	if interrupted() then
		return
	end
	if trader ~= nil then
		Dj.djWalk(S, out, { S.geo.djSpot({ line, into[2] }), S.geo.djSpot(into) }, S.geo.boothFacing)
		if interrupted() then
			return
		end
	end
	-- by the DJ, not the index: a DJ may have left the booth during the walks (ClubLifeBooth.leave)
	local at = table.find(S.djs, inc)
	if at ~= nil then
		Dj.setRole(inc, PRIMARY)
		Dj.setRole(out, HYPE)
		S.primary = at
	elseif Rules.firstTime(S.warned, N.Warn.IncomingGone) then
		warn("ClubLifeBooth: the incoming DJ left the booth during a handover; the deck stays with its holder")
	end
	ClubLifeBooth.markNext(S)
end

-- a DJ's feet now, as plan (x, y)
local function feetPlan(S: S, npc: State.Npc): { number }
	local x, y = S.geo.planOf(npc.root.Position)
	return { x, y }
end

-- a DJ already on its spot: idle there
local function standStill(d: State.Npc)
	NpcBody.setBase(d, N.Base.Idle)
	d.moving = false
	Dj.showSlot(d)
end

-- every DJ but the lead to its waiting spot (after), each off its spot by the back line; the seconds until the deck's
-- holder is clear of the deck
local function clearDeck(S: S, slots: { Rules.Slot }, after: { Rules.Slot }, lead: State.Npc): number
	local clear = 0
	local stay = if S.guest ~= nil then S.guest.npc else nil
	for i, d in S.djs do
		if d ~= lead then
			Dj.setRole(d, if i > 1 and d ~= stay then LEAVING else HYPE)
			local at, wait = feetPlan(S, d), B.Wait[after[i]]
			if slots[i] == DECK then
				clear = math.abs(B.Back - at[1]) / C.WalkSpeed
				Speech.setEnd(S, d)
			end
			d.slot = after[i]
			if math.abs(at[1] - wait[1]) + math.abs(at[2] - wait[2]) > 0 then
				local pts = {
					S.geo.djSpot(at),
					S.geo.djSpot({ B.Back, at[2] }),
					S.geo.djSpot({ B.Back, wait[2] }),
					S.geo.djSpot(wait),
				}
				task.spawn(Dj.djWalk, S, d, pts, S.geo.boothFacing)
			else
				standStill(d)
			end
		end
	end
	return clear
end

-- the lead (the new primary, its slot the deck) to the deck from where it stands, after wait seconds (the deck's holder
-- clear of it), or idle there when it is on it
local function leadToDeck(S: S, lead: State.Npc, wait: number)
	local at = feetPlan(S, lead)
	if math.abs(at[1] - B.Deck[1]) + math.abs(at[2] - B.Deck[2]) > 0 then
		local request = lead.guestRequest
		lead.moving = true
		task.wait(wait)
		if request ~= lead.guestRequest or S.djs[S.primary] ~= lead then
			return
		end
		Dj.djWalk(S, lead, { S.geo.djSpot(at), S.geo.djSpot(B.Deck) }, S.geo.boothFacing)
	else
		standStill(lead)
	end
end

function ClubLifeBooth.leave(S: S, booth: number)
	local slots: { Rules.Slot } = {}
	for i, d in S.djs do
		slots[i] = d.slot
	end
	local held = booth == S.primary
	local incoming = slots[booth] == DECK
	local after, primary = B2B.leave(slots, S.primary, booth, DECK)
	table.remove(S.djs, booth)
	S.primary = primary
	local lead = S.djs[primary]
	if lead == nil or (not held and not incoming) then
		return
	end
	if lead.slot == DECK then
		-- The outgoing guest left mid-handover. The incoming walk may still be under way.
		Dj.setRole(lead, PRIMARY)
		if not lead.moving then
			task.spawn(leadToDeck, S, lead, 0)
		end
		return
	end
	-- the deck's holder gone: nobody to clear the deck, so the new primary walks to it at once
	Dj.cancelWalk(lead)
	lead.slot = if incoming then DECK else after[primary]
	Dj.setRole(lead, PRIMARY)
	task.spawn(leadToDeck, S, lead, 0)
end

function ClubLifeBooth.eventEnded(S: S)
	if #S.djs == 0 then
		return
	end
	local slots = {}
	for i, d in S.djs do
		slots[i] = d.slot
		Dj.cancelWalk(d)
	end
	local keep = ClubLifeBooth.guestIndex(S)
	if keep ~= nil and slots[keep] ~= DECK then
		keep = nil
	end
	local after = B2B.eventOff(slots, DECK, keep)
	S.primary = B2B.primaryFor(false, S.primary, #S.djs, keep)
	local lead = S.djs[S.primary]
	Dj.setRole(lead, PRIMARY)
	local clear = clearDeck(S, slots, after, lead)
	ClubLifeBooth.markNext(S)
	lead.slot = DECK
	leadToDeck(S, lead, clear)
end

return table.freeze(ClubLifeBooth)
