--!strict
-- The rules of NPC parties by sky car (brief 68 (b); docs/detail-notes/68/proposals.md (b)): which parties take a car,
-- a trip's steps for a party, the bays' staff postings, and the park's door point with the tea attendant's route's
-- keep-out. Pure Luau, no Roblox API: values, the trip's state names and the roster come in, so the offline tests drive
-- it (studio/npc/tests/skycarlife.luau). LifeSkyCar is its runtime glue.
--
--   hold(party, car, setup): publish the pending departure before setup can schedule its watcher.
--   release(party, car): finish a still-owned booking once. transfer gives it to the ride instead.
--   SkyCarPartyRules.takes(share, u) -> boolean  -- a party drawn u (0 to 1) takes a car at share (Kit.Npc.SkyCar's
--                                    -- ArriveShare or LeaveShare): u under share
--   SkyCarPartyRules.new(now) -> Ride            -- a trip's steps for a party, from booking: Board, since now
--   SkyCarPartyRules.step(ride, view, limits, states) -> Action -- one step: Board (walking to the board points) gives
--                                    -- Go once every guest stands at its point while the trip still Waits, and Back
--                                    -- when the trip is no longer Waiting or past limits.board; Ride (seated, go
--                                    -- called) gives Out on Landed, Back on Done before the car flew (its ride
--                                    -- refused), and Out on Done after it flew or past limits.ride (the glue's finish
--                                    -- sets the guests out at the far bay); Off and Back give Wait. states are the
--                                    -- trip's state names (SkyCarTrips.State)
--   SkyCarPartyRules.run(ride, view, limits, states, fx) -> Action -- a step with its effects: Go calls fx.go (seat
--                                    -- and go), and when it reports the ride refused (false) the step is taken again as
--                                    -- Done before the car flew (Back); then Back calls fx.back and Out fx.out
--   SkyCarPartyRules.link(link, load) -> (api?, boolean) -- another system's module found on first use: load (a
--                                    -- pcall'd find and require) runs once; its api is kept, and absent or failed it is
--                                    -- nil for good, with true returned on that first call alone (warn once)
--   SkyCarPartyRules.guarded(body, onError) -> (boolean, T?) -- body run under pcall: true and its result, or, when it
--                                    -- throws, onError(the error) and false (a booked trip's leg: its error finishes the
--                                    -- trip and sends the party to the lift)
--   SkyCarPartyRules.postings(found, roster, cfg) -> { Posting } -- the bays' staff: one per found post (by full name),
--                                    -- the first of each bay and role, of a role cfg names (Host, Bartender); each
--                                    -- takes the roster entry of its bay and role, else a copy of cfg.houseBay's entry
--                                    -- of that role (its uniform and work) for its bay, with no zones, so only the
--                                    -- house bay's roster bartender works a lane; none when nothing is found. Each
--                                    -- posting: { entry, source (the roster entry it is or copies), found (its index) }
--   SkyCarPartyRules.keepOut(points) -> { Leg }  -- the tea attendant's route (the park page's JEONGJA_ROUTE points, in
--                                    -- order) as its legs, every one walked or hopped
--   SkyCarPartyRules.clear(legs, a, b, margin) -> boolean -- whether the walk a to b keeps at least margin from every leg
--   SkyCarPartyRules.doorPoint(edges, at, margin) -> Point? -- the park's door point for a bay at plan point at (the
--                                    -- park's terms): on the park's guard edge (the page's EDGES) nearest at, at at's
--                                    -- place along it (held margin inside its ends), pulled margin inside it; nil with
--                                    -- no edge
--   SkyCarPartyRules.greetSpot(post, face, desk, behind, clear) -> Spot? -- where an arriving party stands at a bay's
--                                    -- host stand, in one frame (the plan's): post the host's point behind the stand,
--                                    -- face the direction it looks (toward the guests), desk the stand's desk point
--                                    -- (on its middle), behind how far the post stands behind the stand's back face
--                                    -- (Kit.Npc.AisleGap, the post's own offset), clear how far past the stand's front
--                                    -- face the spot lies. The front face is as far beyond the desk as the desk is past
--                                    -- the back face; the spot is on the post's line, clear past it, its rows stepping
--                                    -- away from the stand (dir). nil when face has no length or the desk is not past
--                                    -- the back face
-- Types: Point { x, y }, Leg { a, b }, Edge (the page's EDGES), Spot { at, dir }, Ride, Action, Effects, Link, Found,
-- Entry, Posting.
-- Values: none of its own (Kit.Npc.SkyCar's are passed in).
-- Mirror of studio/npc/SkyCarPartyRules.luau in the project folder.
local SkyCarPartyRules = {}

export type Point = { x: number, y: number }
export type Leg = { a: Point, b: Point }
-- a guard edge of the park's page: axis "x" runs along x at y = line (a0 to a1 its x), "y" along y at x = line; out
-- the outward sign
export type Edge = { axis: string, line: number, out: number, a0: number, a1: number }
export type Phase = "Board" | "Ride" | "Off" | "Back"
export type Action = "Wait" | "Go" | "Out" | "Back"
export type Ride = { phase: Phase, since: number, flew: boolean }
export type View = { now: number, state: string, atBoard: boolean }
export type Limits = { board: number, ride: number }
-- the trip's state names this reads (SkyCarTrips.State's)
export type States = { Waiting: string, Flying: string, Landed: string, Done: string }
-- a module found on first use (SkyCarPartyRules.link)
export type Link<T> = { tried: boolean, api: T? }
-- a step's effects (SkyCarPartyRules.run): go seats the guests and calls the car, false when its ride was refused
export type Effects = { go: () -> boolean, out: () -> (), back: () -> () }
-- where a party stands at a bay's host stand: the spot and the direction its rows step away from the stand
export type Spot = { at: Point, dir: Point }
-- a staff post found in the place: its bay and role (the Attachment's attributes) and full name
export type Found = { bay: string, role: string, name: string }
-- a roster entry (Kit.Npc.Staff's) as far as this reads it
export type Entry = {
	name: string,
	role: string,
	post: string?,
	pickup: string?,
	bay: string?,
	zones: { string }?,
	work: string?,
	look: string?,
}
export type PostCfg = { host: string, bartender: string, houseBay: string }
-- a posting: the roster entry (or its copy), the roster entry it is (or copies) and the index of its post in found
export type Posting = { entry: Entry, source: Entry, found: number }

local PHASE = table.freeze({
	Board = "Board" :: Phase,
	Ride = "Ride" :: Phase,
	Off = "Off" :: Phase,
	Back = "Back" :: Phase,
})
local ACTION = table.freeze({
	Wait = "Wait" :: Action,
	Go = "Go" :: Action,
	Out = "Out" :: Action,
	Back = "Back" :: Action,
})
-- the page's edge axes
local AXIS = table.freeze({ X = "x", Y = "y" })

SkyCarPartyRules.Phase = PHASE
SkyCarPartyRules.Action = ACTION

-- Parties are extensible Life records. The booking itself is the identity,
-- so a delayed cleanup cannot finish the next trip on the same vehicle.
type Party = { [string]: any }
export type Booking = { finish: () -> () }

function SkyCarPartyRules.transfer(party: Party, car: Booking): boolean
	if party.skyCarLeave ~= car then
		return false
	end
	party.skyCarLeave = false
	return true
end

function SkyCarPartyRules.release(party: Party, car: Booking)
	if SkyCarPartyRules.transfer(party, car) then
		car.finish()
	end
end

function SkyCarPartyRules.watch(party: Party, car: Booking, present: () -> boolean, step: () -> ())
	while party.skyCarLeave == car and present() do
		step()
	end
	SkyCarPartyRules.release(party, car)
end

function SkyCarPartyRules.hold(party: Party, car: Booking, setup: () -> boolean): boolean
	party.skyCarLeave = car
	local ok, started = pcall(setup)
	if not ok or not started then
		SkyCarPartyRules.release(party, car)
		if not ok then
			error(tostring(started))
		end
	end
	return party.skyCarLeave == car
end

function SkyCarPartyRules.takes(share: number, u: number): boolean
	return u < share
end

function SkyCarPartyRules.new(now: number): Ride
	return { phase = PHASE.Board, since = now, flew = false }
end

local function board(ride: Ride, view: View, limits: Limits, states: States): Action
	if view.state ~= states.Waiting or view.now - ride.since >= limits.board then
		ride.phase = PHASE.Back
		return ACTION.Back
	end
	if view.atBoard then
		ride.phase, ride.since = PHASE.Ride, view.now
		return ACTION.Go
	end
	return ACTION.Wait
end

local function riding(ride: Ride, view: View, limits: Limits, states: States): Action
	if view.state == states.Flying or view.state == states.Landed then
		ride.flew = true
	end
	if view.state == states.Landed then
		ride.phase = PHASE.Off
		return ACTION.Out
	end
	if view.state == states.Done and not ride.flew then
		ride.phase = PHASE.Back
		return ACTION.Back
	end
	if view.state == states.Done or view.now - ride.since >= limits.ride then
		ride.phase = PHASE.Off
		return ACTION.Out
	end
	return ACTION.Wait
end

function SkyCarPartyRules.step(ride: Ride, view: View, limits: Limits, states: States): Action
	if ride.phase == PHASE.Board then
		return board(ride, view, limits, states)
	elseif ride.phase == PHASE.Ride then
		return riding(ride, view, limits, states)
	end
	return ACTION.Wait
end

function SkyCarPartyRules.run(ride: Ride, view: View, limits: Limits, states: States, fx: Effects): Action
	local action: Action = SkyCarPartyRules.step(ride, view, limits, states)
	if action == ACTION.Go and not fx.go() then
		action = SkyCarPartyRules.step(ride, { now = view.now, state = states.Done, atBoard = true }, limits, states)
	end
	if action == ACTION.Back then
		fx.back()
	elseif action == ACTION.Out then
		fx.out()
	end
	return action
end

function SkyCarPartyRules.link<T>(link: Link<T>, load: () -> (boolean, T?)): (T?, boolean)
	if link.tried then
		return link.api, false
	end
	link.tried = true
	local ok, api = load()
	if ok and api ~= nil then
		link.api = api
		return api, false
	end
	return nil, true
end

function SkyCarPartyRules.guarded<T>(body: () -> T, onError: (unknown) -> ()): (boolean, T?)
	local ok, res = pcall(body)
	if ok then
		return true, res
	end
	onError(res)
	return false, nil
end

function SkyCarPartyRules.postings(found: { Found }, roster: { Entry }, cfg: PostCfg): { Posting }
	local order: { number } = {}
	for i in found do
		table.insert(order, i)
	end
	table.sort(order, function(a: number, b: number): boolean
		return found[a].name < found[b].name
	end)
	local seen: { [string]: boolean } = {}
	local out: { Posting } = {}
	for _, i in order do
		local f = found[i]
		local key = f.bay .. "\0" .. f.role
		if seen[key] or (f.role ~= cfg.host and f.role ~= cfg.bartender) then
			continue
		end
		local own: Entry?, house: Entry? = nil, nil
		for _, e in roster do
			if e.role == f.role and e.bay == f.bay then
				own = e
			elseif e.role == f.role and e.bay == cfg.houseBay then
				house = e
			end
		end
		if own ~= nil then
			seen[key] = true
			table.insert(out, { entry = own, source = own, found = i })
		elseif house ~= nil then
			local copy = table.clone(house)
			copy.name, copy.bay, copy.zones = house.name .. f.bay, f.bay, nil
			seen[key] = true
			table.insert(out, { entry = copy, source = house, found = i })
		end
	end
	return out
end

function SkyCarPartyRules.keepOut(points: { Point }): { Leg }
	local legs: { Leg } = {}
	for i = 2, #points do
		table.insert(legs, { a = points[i - 1], b = points[i] })
	end
	return legs
end

-- the distance from p to the segment a..b
local function toSegment(p: Point, a: Point, b: Point): number
	local dx, dy = b.x - a.x, b.y - a.y
	local len2 = dx * dx + dy * dy
	local t = if len2 > 0 then math.clamp(((p.x - a.x) * dx + (p.y - a.y) * dy) / len2, 0, 1) else 0
	local cx, cy = a.x + t * dx - p.x, a.y + t * dy - p.y
	return math.sqrt(cx * cx + cy * cy)
end

-- the sign of the turn a, b, c
local function turn(a: Point, b: Point, c: Point): number
	local v = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	return if v > 0 then 1 elseif v < 0 then -1 else 0
end

-- whether segments a..b and c..d cross
local function crosses(a: Point, b: Point, c: Point, d: Point): boolean
	return turn(a, b, c) * turn(a, b, d) < 0 and turn(c, d, a) * turn(c, d, b) < 0
end

function SkyCarPartyRules.clear(legs: { Leg }, a: Point, b: Point, margin: number): boolean
	for _, leg in legs do
		if crosses(a, b, leg.a, leg.b) then
			return false
		end
		local d = math.min(
			toSegment(leg.a, a, b),
			toSegment(leg.b, a, b),
			toSegment(a, leg.a, leg.b),
			toSegment(b, leg.a, leg.b)
		)
		if d < margin then
			return false
		end
	end
	return true
end

function SkyCarPartyRules.doorPoint(edges: { Edge }, at: Point, margin: number): Point?
	local best: Edge? = nil
	local bestD = math.huge
	for _, e in edges do
		local d = math.abs((if e.axis == AXIS.X then at.y else at.x) - e.line)
		if d < bestD then
			best, bestD = e, d
		end
	end
	if best == nil then
		return nil
	end
	local along = math.clamp(if best.axis == AXIS.X then at.x else at.y, best.a0 + margin, best.a1 - margin)
	local across = best.line - best.out * margin
	return if best.axis == AXIS.X then { x = along, y = across } else { x = across, y = along }
end

function SkyCarPartyRules.greetSpot(post: Point, face: Point, desk: Point, behind: number, clear: number): Spot?
	local length = math.sqrt(face.x ^ 2 + face.y ^ 2)
	if length == 0 then
		return nil
	end
	local dir: Point = { x = face.x / length, y = face.y / length }
	local toDesk = (desk.x - post.x) * dir.x + (desk.y - post.y) * dir.y
	if toDesk <= behind then
		return nil
	end
	-- the desk is on the stand's middle: the front face is as far beyond it as it is past the back face
	local out = 2 * toDesk - behind + clear
	return { at = { x = post.x + dir.x * out, y = post.y + dir.y * out }, dir = dir }
end

return table.freeze(SkyCarPartyRules)
