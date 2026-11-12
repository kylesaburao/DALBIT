--!strict
-- A visiting DJ's guest set in ECLIPSE (6b2, docs/detail-notes/6b-design.md decisions 56 and 72): the celebrity visits'
-- way in to the club's booth, and the guest set's rules. Pure Luau, plain tables, so ClubLife (which plays the set) and
-- the celebrity runtime (ServerScriptService.DalbitCeleb's Celeb, which asks for it through a thin adapter) share one
-- board of requests on the server, and the offline tests (studio/club/tests/guest.luau) drive it. Values from
-- Kit.ClubLife.GuestSet and the star's Kit.Celeb.Stars[star].guestSet ({ tracks, rail }).
--
-- One body per star (6b2 interfaces 15): the set is played by the star's own body, the one its visit party walks in
-- the house. The house (Life, as the celebrity runtime tells it) walks that body to the hand-over point
-- (Kit.ClubLife.GuestSet.Front, the B2B route's last navmesh point at the DJ front) and lends it to the club there;
-- the club walks it on through the route's scripted legs into the booth, and at the set's end back out to the
-- hand-over point, where it gives it back. The club spawns no body of its own for a visiting star, and none for the
-- rail group's members (the house walks them to the rail spots).
--
-- The entry point (the celebrity runtime's, through its adapter):
--   GuestSet.start(body, starKey, opts)     -- asks for starKey's guest set, played by body: the house's NPC for that
--                                           -- star (NpcBody's record: model, root, humanoid, animator...), standing at
--                                           -- the hand-over point and lent to the club from now on; true when asked,
--                                           -- false when that star's is asked already. opts (optional) is kept on the
--                                           -- request
--   GuestSet.stop(starKey)                  -- the visit is over: a request the club has not taken up is dropped (its
--                                           -- body given back where it stands), a set the club took up ends (the
--                                           -- deck handed back, the body walked out to the hand-over point and given
--                                           -- back); true when one was asked for. A later start for that star waits
--                                           -- behind the ending one
--   GuestSet.showing(starKey)               -- whether the club has that star's body: from start till the club gives it
--                                           -- back at the hand-over point; the house drives it again once false
-- The set's end is the BindableEvent ServerStorage.<Kit.ClubLife.Event.folder>.<Kit.ClubLife.GuestSet.Ended> (made by
-- ClubLife when missing), fired (starKey, played) once per set the club took up: played true when it ran its tracks,
-- false when it was stopped or could not begin.
--
-- The club's side (ClubLife):
--   GuestSet.next()                         -- the oldest request on the board (one set at a time; a stopped one the
--                                           -- club took up stays its own to end), marked taken; or nil
--   GuestSet.show(starKey, false)           -- the club gives that star's body back (at the hand-over point)
--   GuestSet.finish(req)                    -- the set is over: that request leaves the board
--   GuestSet.reset()                        -- an empty board (the tests)
-- The rules:
--   GuestSet.replaced(primary, n)           -- in the event, with the booth full, the B2B DJ the guest takes the place
--                                           -- of: the next B2B DJ due after primary (round-robin over djs 1..n, Hina
--                                           -- being 1, never Hina nor the one at the deck); nil when there is none
--   GuestSet.freeSide(held, preferred, sides) -- a waiting spot's side (1..sides) no one holds (held[side] true):
--                                           -- preferred when free, else the first free one; nil when both are held
--   GuestSet.handBack(changes, tracks, pos, swap) -- whether the guest hands the deck back: once it has mixed in
--                                           -- `tracks` new tracks (changes, counted on CueClock's "new" changes from
--                                           -- when it took the deck) and the last one's swap (B2B.swapAt: its mix
--                                           -- done; nil when the track ends first) is at or before pos
-- The set (the user's proposal 5, brief 23 answer 8): outside the event the guest walks on from the hand-over point
-- by the B2B DJs' route to a free waiting spot and takes the deck at once, Hina stepping to a waiting spot to hype,
-- unless a player DJ holds the decks (brief 61 item 192.2): then the guest waits at its waiting spot until the
-- release and Hina's return (ClubLifeAside.guestWaits, ClubLifeGuest.stepIn), and the DJ line stays paused meanwhile;
-- in the event the booth's three spots are full, so the guest takes the place of the next B2B DJ due, who walks out
-- for the set and back in after, and the B2B's rotation holds while the guest has the booth. The guest keeps the deck
-- for its tracks (handBack), then hands it back (to Hina outside the event, to the next in the rotation in it) and
-- walks out to the hand-over point.
-- ModuleScript at ServerScriptService.DalbitClub.GuestSet. Mirror of studio/club/GuestSet.luau in the project folder.
local GuestSet = {}

-- the star's body: the house's NPC (NpcBody's record), lent to the club; the board reads only its model, and the club
-- takes it on as one of its own NPCs
export type Body = { model: Model }
-- the caller's options, kept on the request as given: nothing on the board reads them
export type Opts = { [string]: unknown }
export type Request = { body: Body, star: string, opts: Opts, stopped: boolean, taken: boolean }

-- this server's board: the requests in the order asked, and the stars whose bodies the club has
local board: { list: { Request }, shown: { [string]: boolean } } = { list = {}, shown = {} }

-- the request for star still asked for (not stopped), and its place
local function asked(star: string): (Request?, number?)
	for i, r in board.list do
		if r.star == star and not r.stopped then
			return r, i
		end
	end
	return nil, nil
end

function GuestSet.start(body: Body, star: string, opts: Opts?): boolean
	-- checked as given: the celebrity runtime calls through a require found at run time, so nothing typed its arguments
	assert(
		type(body) == "table" and (body.model :: Model?) ~= nil and type(star) == "string",
		"GuestSet.start: the star's body (the house's NPC) and a star key"
	)
	if asked(star) ~= nil then
		return false
	end
	table.insert(
		board.list,
		{ body = body, star = star, opts = if opts ~= nil then opts else {}, stopped = false, taken = false }
	)
	board.shown[star] = true
	return true
end

function GuestSet.stop(star: string): boolean
	local r, i = asked(star)
	if r == nil then
		return false
	end
	r.stopped = true
	if r.taken == false then
		table.remove(board.list, i) -- the club never took it up: nothing to end, its body given back where it stands
		board.shown[star] = nil
	end
	return true
end

function GuestSet.showing(star: string): boolean
	return board.shown[star] == true
end

function GuestSet.next(): Request?
	local r = board.list[1] -- the oldest: a stopped one the club took is still its own until it finishes it
	if r ~= nil then
		r.taken = true
	end
	return r
end

function GuestSet.show(star: string, on: boolean)
	if on then
		board.shown[star] = true
	else
		board.shown[star] = nil
	end
end

function GuestSet.finish(req: Request)
	local i = table.find(board.list, req)
	if i ~= nil then
		table.remove(board.list, i)
	end
end

function GuestSet.reset()
	board.list, board.shown = {}, {}
end

local HINA = 1 -- djs[1], always (B2B's rotation)

function GuestSet.replaced(primary: number, n: number): number?
	for k = 1, n - 1 do
		local i = (primary - 1 + k) % n + 1
		if i ~= HINA and i ~= primary then
			return i
		end
	end
	return nil
end

function GuestSet.freeSide(held: { [number]: boolean }, preferred: number, sides: number): number?
	if held[preferred] ~= true then
		return preferred
	end
	for s = 1, sides do
		if held[s] ~= true then
			return s
		end
	end
	return nil
end

function GuestSet.handBack(changes: number, tracks: number, pos: number, swap: number?): boolean
	return changes >= tracks and (swap == nil or pos >= swap)
end

return table.freeze(GuestSet)
