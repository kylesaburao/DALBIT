--!strict
-- A visiting DJ's guest set in the club (ClubLife; 6b2, decisions 56 and 72; the rules GuestSet's, values
-- Kit.ClubLife.GuestSet and the star's Kit.Celeb.Stars[star].guestSet; ClubLife's header, "The guest set"). State in
-- ClubLifeState (S.guest, and the trips' books it shares with ClubLifeTrip).
--
--   ClubLifeGuest.step()
--       -- the guest set, each Tick. Phases (ClubLifeNames.Phase): Wait (its body lent at the hand-over point, no
--       -- waiting spot free yet), In (its body on its way to its waiting spot, then taking the deck), Deck (at the
--       -- deck, counting the tracks it mixes in; handing back at the last one's swap, ClubLifeMusic.swapAt), Out
--       -- (handed back, walking out to the hand-over point; the request leaves the board once it has left the booth
--       -- and its trip is over: the body given back). In the event, a
--       -- B2B DJ heading for a waiting spot Hina or the guest holds stays out (the event started mid-set); the benched
--       -- B2B DJs walk back in once the guest has left the booth. The guest DJ says its set's end line at its hand-back
--       -- (ClubLifeSpeech.setEnd; ClubLifeBooth.handover leaves the guest's to it)
--   ClubLifeGuest.heldSides() -> { [number]: boolean }
--       -- the waiting spots' sides held: by a DJ in the booth standing on one, or by a booth-bound trip not yet in it
-- Mirror of studio/club/ClubLifeGuest.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local S = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Music = require("./ClubLifeMusic")
local Booth = require("./ClubLifeBooth")
local Trip = require("./ClubLifeTrip")
local Speech = require("./ClubLifeSpeech")

local Kit, B2B, CueClock, GuestSet = D.Kit, D.B2B, D.CueClock, D.GuestSet
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local PHASE, WANT = N.Phase, N.Want

local ClubLifeGuest = {}

-- the star's guest set length in tracks (Kit.Celeb.Stars[star].guestSet), nil when it has none
local function tracksOf(star: string): number?
	local stars = if Kit.Celeb ~= nil then Kit.Celeb.Stars else nil
	local entry = if stars ~= nil then stars[star] else nil
	local set = if entry ~= nil then entry.guestSet else nil
	return if set ~= nil then set.tracks else nil
end

local function inBooth(npc: S.Npc?): boolean
	return npc ~= nil and table.find(S.djs, npc) ~= nil
end

function ClubLifeGuest.heldSides(): { [number]: boolean }
	local slots = {}
	for i, d in S.djs do
		slots[i] = d.slot
	end
	local pending = {}
	for key, side in S.tripSide do
		if S.trips[key] and Trip.wantedFor(key) == WANT.Booth and not inBooth(S.bodies[key]) then
			table.insert(pending, side)
		end
	end
	return Rules.heldSides(slots, pending)
end

-- the set is over, or never began: the guest walks out to the hand-over point (its trip) and is given back there, or,
-- with no trip under way, is given back where it stands; and the end is announced
local function endGuest(g: S.Guest, played: boolean)
	g.phase = PHASE.Out
	if not S.trips[g.key] then
		GuestSet.show(g.star, false)
	end
	S.guestEnded:Fire(g.star, played)
end

-- the board's next request taken up, or nil when there is none
local function begin(): S.Guest?
	local req = GuestSet.next()
	if req == nil then
		return nil
	end
	local g: S.Guest = {
		req = req,
		key = req.star,
		star = req.star,
		tracks = tracksOf(req.star),
		phase = PHASE.Wait,
		changes = 0,
		side = nil,
		npc = nil,
		clock = CueClock.new(), -- counted from once its body has the deck (toDeck)
	}
	S.guest = g
	if g.tracks == nil then
		warn("ClubLifeGuest: no guest set for " .. tostring(req.star) .. ": no guestSet tracks")
		endGuest(g, false)
	elseif req.body.model.Parent == nil then
		endGuest(g, false) -- its body gone before the club took it
	end
	return g
end

-- in the event with no waiting spot free: the one of the next B2B DJ due in the booth, else of one walking in; that
-- DJ is benched (walks out for the set)
local function benchFor(): number?
	local k = GuestSet.replaced(S.primary, #S.djs)
	local d = if k ~= nil then S.djs[k] else nil
	if d ~= nil and d.look ~= nil and type(d.slot) == "number" then
		S.benched[d.look] = true
		return d.slot
	end
	for look, s in S.tripSide do
		if S.trips[look] and S.kinds[look] == nil and not S.benched[look] then
			S.benched[look] = true
			return s
		end
	end
	return nil
end

-- Wait: a free waiting spot (or, in the event, a benched DJ's), then its trip in
local function stepWait(g: S.Guest)
	if g.req.stopped or g.req.body.model.Parent == nil then
		endGuest(g, false)
		return
	end
	local side = GuestSet.freeSide(ClubLifeGuest.heldSides(), Booth.freeSide(), #B.Wait)
	if side == nil and S.eventOn then
		side = benchFor()
	end
	if side ~= nil then
		g.side, g.phase = side, PHASE.In
		S.kinds[g.key] = { kind = N.TripKind.Guest, star = g.star }
		S.tripSide[g.key] = side
		S.trips[g.key] = true
		task.spawn(Trip.trip, g.key, side, g.req.body)
	end
end

local function toDeck(g: S.Guest)
	g.phase, g.clock, g.changes = PHASE.Deck, CueClock.new(), 0
end

-- In: once its body is in the booth and standing, the deck handed to it
local function stepIn(g: S.Guest)
	local body: S.Npc? = S.bodies[g.key]
	if body == nil then
		body = g.npc
	end
	g.npc = body
	if body ~= nil and S.djs[S.primary] == body then
		toDeck(g) -- (stopped meanwhile: the deck branch hands back)
	elseif g.req.stopped or not S.trips[g.key] then
		endGuest(g, false)
	elseif body ~= nil and inBooth(body) and not body.moving then
		Booth.handover(table.find(S.djs, body) :: number)
		if S.djs[S.primary] == body then
			toDeck(g)
		end
	end
end

-- Deck: its tracks counted on its own clock; the hand-back at the last one's swap (or once stopped), when its taker
-- stands on its spot (not walking, not aside for a laptop load)
local function stepDeck(g: S.Guest)
	local tracks = g.tracks :: number -- a set without tracks ends as it begins (begin), so never reaches Deck
	local body = g.npc
	local i = if body ~= nil then table.find(S.djs, body) else nil
	if i == nil or S.djs[S.primary] ~= body then
		-- off the deck another way (the event ended mid-hand-back: Hina took it; or its body gone)
		endGuest(g, g.changes >= tracks and not g.req.stopped)
		return
	end
	local p = Music.playing()
	if p ~= nil then
		local _, change = CueClock.step(g.clock, p.key, p.pos, p.now, p.paused, {}, CL.SeekJump)
		if change == N.Change.New then
			g.changes += 1
		end
	end
	local over = g.req.stopped
	if not over and p ~= nil and p.length > 0 then
		local swap = Music.swapAt(p)
		over = GuestSet.handBack(g.changes, tracks, p.pos, swap)
	end
	local taker = S.djs[if S.eventOn then B2B.nextPrimary(i, #S.djs) else 1]
	if over and taker ~= nil and not taker.moving and not taker.aside then
		if body ~= nil then
			Speech.setEnd(body)
		end
		Booth.handover(table.find(S.djs, taker) :: number)
		if S.djs[S.primary] ~= g.npc then
			endGuest(g, not g.req.stopped)
		end
	end
end

-- in the event, a B2B DJ heading for a waiting spot Hina or the guest holds stays out (the event started mid-set)
local function benchHeld(g: S.Guest)
	local mine = {}
	for _, d in S.djs do
		if (d == S.djs[1] or d == g.npc) and type(d.slot) == "number" then
			mine[d.slot] = true
		end
	end
	if g.phase == PHASE.In and not inBooth(g.npc) then
		mine[g.side :: number] = true
	end
	for look, side in S.tripSide do
		if
			S.trips[look]
			and S.kinds[look] == nil
			and not S.benched[look]
			and mine[side]
			and not inBooth(S.bodies[look])
		then
			S.benched[look] = true
		end
	end
end

-- Out: the benched B2B DJs walk back in once the guest has left the booth; the board is cleared once it is gone
local function stepOut(g: S.Guest)
	if not inBooth(g.npc) then
		table.clear(S.benched)
	end
	if not S.trips[g.key] then
		GuestSet.finish(g.req)
		S.guest = nil
	end
end

-- the guest set under way, or the board's next request taken up; nil when there is neither
local function current(): S.Guest?
	local g = S.guest
	if g ~= nil then
		return g
	end
	return begin()
end

function ClubLifeGuest.step()
	local g = current()
	if g == nil then
		return
	end
	if g.phase == PHASE.Wait then
		stepWait(g)
	elseif g.phase == PHASE.In then
		stepIn(g)
	elseif g.phase == PHASE.Deck then
		stepDeck(g)
	end
	if S.eventOn and (g.phase == PHASE.In or g.phase == PHASE.Deck) then
		benchHeld(g)
	end
	if g.phase == PHASE.Out then
		stepOut(g)
	end
end

return table.freeze(ClubLifeGuest)
