-- A visiting DJ's guest set in ECLIPSE (6b2, docs/detail-notes/6b-design.md decisions 56 and 72): the celebrity visits'
-- way in to the club's booth, and the guest set's rules. Pure Luau, plain tables, so ClubLife (which plays the set) and
-- the celebrity runtime (ServerScriptService.DalbitCeleb's Celeb, which asks for it through a thin adapter) share one
-- board of requests on the server, and the offline tests (studio/club/tests/guest.luau) drive it. Values from
-- Kit.ClubLife.GuestSet and the star's Kit.Celeb.Stars[star].guestSet ({ tracks, rail }).
--
-- The entry point (the celebrity runtime's, through its adapter):
--   GuestSet.start(lookKey, starKey, opts)  -- asks for starKey's guest set, played by a body in CelebLookData.STARS'
--                                           -- lookKey look; true when asked, false when that star's is asked already.
--                                           -- opts (optional): model, a function giving the star's own body in the
--                                           -- house (its visit party's) or nil: the set begins once that body is in
--                                           -- the club (its ECLIPSE leg; with no model function, at once); rail, a
--                                           -- function giving the rail group's members visiting, { { star, look } }
--   GuestSet.stop(starKey)                  -- the visit is over: a request the club has not taken up is dropped, a
--                                           -- set the club took up ends (the deck handed back first); true when one
--                                           -- was asked for. A later start for that star waits behind the ending one
--   GuestSet.showing(starKey)               -- whether the club shows its own body for that star now (the guest at
--                                           -- the booth, a rail member at the rail): the house may keep its own out
--                                           -- of sight then
-- The set's end is the BindableEvent ServerStorage.<Kit.ClubLife.Event.folder>.<Kit.ClubLife.GuestSet.Ended> (made by
-- ClubLife when missing), fired (starKey, played) once per set the club took up: played true when it ran its tracks,
-- false when it was stopped or could not begin.
--
-- The club's side (ClubLife):
--   GuestSet.next()                         -- the oldest request on the board (one set at a time; a stopped one the
--                                           -- club took up stays its own to end), marked taken; or nil
--   GuestSet.show(starKey, on)              -- the club's body for that star is out (on) or gone
--   GuestSet.finish(req)                    -- the set is over: that request leaves the board
--   GuestSet.reset()                        -- an empty board (the tests)
-- The rules:
--   GuestSet.ready(req, inside)             -- whether req's set may begin: at once without opts.model, else once
--                                           -- opts.model() gives a body that inside(body) says is in the club
--   GuestSet.replaced(primary, n)           -- in the event, with the booth full, the B2B DJ the guest takes the place
--                                           -- of: the next B2B DJ due after primary (round-robin over djs 1..n, Hina
--                                           -- being 1, never Hina nor the one at the deck); nil when there is none
--   GuestSet.freeSide(held, preferred, sides) -- a waiting spot's side (1..sides) no one holds (held[side] true):
--                                           -- preferred when free, else the first free one; nil when both are held
--   GuestSet.handBack(changes, tracks, pos, swap) -- whether the guest hands the deck back: once it has mixed in
--                                           -- `tracks` new tracks (changes, counted on CueClock's "new" changes from
--                                           -- when it took the deck) and the last one's swap (B2B.swapAt: its mix
--                                           -- done; nil when the track ends first) is at or before pos
--   GuestSet.railList(members, max)         -- the rail members to show: members' entries with a look, each look once,
--                                           -- in order, at most max (the rail's spots)
--   GuestSet.railKey(i)                     -- rail spot i's key in Claims
-- The set (the user's proposal 5, brief 23 answer 8): outside the event the guest walks in by the B2B DJs' route from
-- the lower service lift to a free waiting spot and takes the deck at once, Hina stepping to a waiting spot to hype;
-- in the event the booth's three spots are full, so the guest takes the place of the next B2B DJ due, who walks out
-- for the set and back in after, and the B2B's rotation holds while the guest has the booth. The guest keeps the deck
-- for its tracks (handBack), then hands it back (to Hina outside the event, to the next in the rotation in it) and
-- walks out.
-- ModuleScript at ServerScriptService.DalbitClub.GuestSet. Mirror of studio/club/GuestSet.luau in the project folder.
local GuestSet = {}

export type Member = { star: string, look: string }
export type Opts = { model: (() -> any)?, rail: (() -> { Member })? }
export type Request = { look: string, star: string, opts: Opts, stopped: boolean, taken: boolean }

-- this server's board: the requests in the order asked, and the stars the club shows a body for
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

function GuestSet.start(look: string, star: string, opts: Opts?): boolean
	assert(type(look) == "string" and type(star) == "string", "GuestSet.start: a look key and a star key")
	if asked(star) then
		return false
	end
	table.insert(board.list, { look = look, star = star, opts = opts or {}, stopped = false, taken = false })
	return true
end

function GuestSet.stop(star: string): boolean
	local r, i = asked(star)
	if not r then
		return false
	end
	r.stopped = true
	if not r.taken then
		table.remove(board.list, i) -- the club never took it up: nothing to end
	end
	return true
end

function GuestSet.showing(star: string): boolean
	return board.shown[star] == true
end

function GuestSet.next(): Request?
	local r = board.list[1] -- the oldest: a stopped one the club took is still its own until it finishes it
	if r then
		r.taken = true
	end
	return r
end

function GuestSet.show(star: string, on: boolean)
	board.shown[star] = if on then true else nil
end

function GuestSet.finish(req: Request)
	local i = table.find(board.list, req)
	if i then
		table.remove(board.list, i)
	end
end

function GuestSet.reset()
	board.list, board.shown = {}, {}
end

function GuestSet.ready(req: Request, inside: (any) -> boolean): boolean
	local model = req.opts.model
	if not model then
		return true
	end
	local ok, body = pcall(model)
	return ok and body ~= nil and inside(body) == true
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
	if not held[preferred] then
		return preferred
	end
	for s = 1, sides do
		if not held[s] then
			return s
		end
	end
	return nil
end

function GuestSet.handBack(changes: number, tracks: number, pos: number, swap: number?): boolean
	return changes >= tracks and (swap == nil or pos >= swap)
end

function GuestSet.railList(members: { Member }?, max: number): { Member }
	local out, seen = {}, {}
	for _, m in members or {} do
		if #out >= max then
			break
		end
		if type(m) == "table" and type(m.look) == "string" and not seen[m.look] then
			seen[m.look] = true
			table.insert(out, m)
		end
	end
	return out
end

function GuestSet.railKey(i: number): string
	return "Rail:" .. i
end

return table.freeze(GuestSet)
